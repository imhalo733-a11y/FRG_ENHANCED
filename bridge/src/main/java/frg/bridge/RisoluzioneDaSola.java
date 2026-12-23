package frg.bridge;

import forge.game.Game;
import forge.game.ability.ApiType;
import forge.game.card.Card;
import forge.game.card.CardView;
import forge.game.player.Player;
import forge.game.spellability.SpellAbility;
import forge.game.spellability.SpellAbilityStackInstance;
import forge.gamemodes.match.input.Input;
import forge.gamemodes.match.input.InputPassPriority;
import forge.gui.GuiBase;
import forge.localinstance.properties.ForgePreferences.FPref;
import forge.player.PlayerControllerHuman;

import java.util.List;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.TimeUnit;

/**
 * Con la priorità «Automatica» le proprie magie e abilità si risolvono da sole, come in Arena (scelta del responsabile
 * del 23/12/2026: nei registri del beta tester, 271 «Risolvi» sulle proprie cose in 16 partite).
 *
 * Quando Forge chiede la priorità e in cima alla pila c'è una cosa di questo giocatore, dopo una pausa breve il ponte
 * passa la priorità una volta sola, come se avesse premuto «Risolvi». Non si usa {@code YieldUpdate.StackYield} di
 * Forge: passa finché la pila non è vuota, quindi salterebbe anche la risposta di un avversario. Così invece, se un
 * avversario risponde, in cima c'è la sua magia e il giocatore si ferma.
 *
 * Durante la pausa il giocatore può ancora giocare una carta: la richiesta di Forge cambia e il ponte non passa più.
 * Ci si ferma anche quando ha qualcosa che può copiare ciò che sta in cima: quello si può fare solo adesso.
 */
final class RisoluzioneDaSola {

    /** Il tempo per vedere che cosa sta per risolversi. */
    static final long PAUSA_MS = 1000;
    /** Tanti inneschi uguali in fila (Sheoldred con sette carte pescate): il primo si guarda, gli altri scorrono. */
    static final long PAUSA_UGUALI_MS = 300;
    /** Un «Risolvi» premuto proprio mentre la magia si risolve da sola arriva alla richiesta dopo: lì non vale. */
    static final long CLIC_IN_RITARDO_MS = 700;

    private static final ScheduledExecutorService OROLOGIO = Executors.newSingleThreadScheduledExecutor(r -> {
        final Thread t = new Thread(r, "risoluzione-da-sola");
        t.setDaemon(true);
        return t;
    });

    /** L'ultima cosa risolta da sola, quando, e se un OK può ancora essere per lei. Si leggono e si scrivono solo sul thread dell'interfaccia. */
    private String ultima = "";
    private long ultimaQuando;
    private boolean clicInRitardo;

    /** Da chiamare sul thread dell'interfaccia quando Forge mostra una richiesta al giocatore. */
    void forse(final PlayerControllerHuman controllo) {
        final Input richiesta = controllo.getInputProxy().getInput();
        final SpellAbility cima = miaInCima(controllo, richiesta);
        if (cima == null || puoCopiare(controllo, controllo.getPlayer(), cima)) {
            return;
        }
        final String nome = nome(cima);
        final boolean inFila = nome.equals(ultima) && System.currentTimeMillis() - ultimaQuando < 2 * PAUSA_MS;
        OROLOGIO.schedule(() -> GuiBase.getInterface().invokeInEdtLater(() -> {
            // Nel frattempo il giocatore può aver premuto «Risolvi», giocato una carta o scelto «Completa». Qui non si
            // cerca di nuovo fra le carte: se ha appena risposto, Forge sta già lavorando sul suo thread
            if (controllo.getInputProxy().getInput() == richiesta && miaInCima(controllo, richiesta) == cima) {
                ultima = nome;
                ultimaQuando = System.currentTimeMillis();
                clicInRitardo = true;
                System.out.println("[ponte] Si risolve da sola: " + nome);
                ((InputPassPriority) richiesta).passPriority();
            }
        }), inFila ? PAUSA_UGUALI_MS : PAUSA_MS, TimeUnit.MILLISECONDS);
    }

    /**
     * Il ponte ha appena passato al posto del giocatore. Un OK arrivato adesso era per la magia appena risolta: se
     * valesse per la richiesta nuova, chiuderebbe la fase principale senza volerlo. Sul thread dell'interfaccia.
     */
    boolean appenaFatta() {
        return clicInRitardo && System.currentTimeMillis() - ultimaQuando < CLIC_IN_RITARDO_MS;
    }

    /** Il giocatore ha fatto altro (per esempio ha lanciato una carta): il prossimo OK è per quello. */
    void altroComando() {
        clicInRitardo = false;
    }

    /** La magia o l'abilità in cima alla pila, se è di questo giocatore e «Automatica» è accesa; altrimenti null. */
    private static SpellAbility miaInCima(final PlayerControllerHuman controllo, final Input richiesta) {
        final Game partita = controllo.getGame();
        if (!(richiesta instanceof InputPassPriority) || partita == null || partita.isGameOver()
                || !controllo.getYieldController().getBoolPref(FPref.YIELD_AUTO_PASS_NO_ACTIONS)) {
            return null;
        }
        final SpellAbilityStackInstance cima = partita.getStack().peek();
        return cima != null && controllo.getPlayer().equals(cima.getActivatingPlayer()) ? cima.getSpellAbility() : null;
    }

    /** Fra le carte che Forge dà per giocabili adesso, ce n'è una che può copiare ciò che sta in cima alla pila? */
    private static boolean puoCopiare(final PlayerControllerHuman controllo, final Player io, final SpellAbility cima) {
        for (final CardView vista : controllo.getActionableCards(false, null)) {
            final Card carta = controllo.getCard(vista);
            if (carta == null) {
                continue;
            }
            for (final SpellAbility sa : carta.getAllPossibleAbilities(io, true)) {
                if (copia(sa, cima)) {
                    return true;
                }
            }
        }
        return false;
    }

    private static boolean copia(final SpellAbility sa, final SpellAbility cima) {
        if (sa.getApi() == ApiType.Charm) {
            // Magie a modalità («Return the Favor»): il bersaglio si sceglie dopo, basta che una modalità copi
            final List<? extends SpellAbility> modi = sa.getAdditionalAbilityList("Choices");
            return modi.stream().anyMatch(m -> m.getApi() == ApiType.CopySpellAbility);
        }
        for (SpellAbility parte = sa; parte != null; parte = parte.getSubAbility()) {
            if (parte.getApi() == ApiType.CopySpellAbility && parte.usesTargeting() && parte.canTargetSpellAbility(cima)) {
                return true;
            }
        }
        return false;
    }

    private static String nome(final SpellAbility sa) {
        return (sa.getHostCard() == null ? "" : sa.getHostCard().getName())
                + (sa.isTrigger() ? " (innesco)" : sa.isSpell() ? "" : " (abilità)");
    }
}
