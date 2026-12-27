package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import forge.StaticData;
import forge.game.Game;
import forge.game.GameRules;
import forge.game.GameType;
import forge.game.card.Card;
import forge.game.mana.ManaCostBeingPaid;
import forge.game.phase.PhaseType;
import forge.game.player.Player;
import forge.game.player.RegisteredPlayer;
import forge.game.spellability.SpellAbility;
import forge.game.zone.ZoneType;
import forge.gamemodes.match.HostedMatch;
import forge.gamemodes.match.input.InputProxy;
import forge.model.FModel;
import forge.player.GamePlayerUtil;
import forge.player.LobbyPlayerHuman;
import forge.player.PlayerControllerHuman;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicReference;
import java.util.function.BooleanSupplier;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Il mana si paga da solo con «Automatica» (richiesta del responsabile del 26/12/2026), in una partita vera: per magie e
 * abilità, senza spendere il colore che serve alla carta dopo né un Tesoro di troppo. La richiesta di pagamento resta
 * con «Completa» e quando c'è qualcosa da decidere.
 */
class PagamentoDaSoloTest {

    private final ScheduledExecutorService filo = Executors.newSingleThreadScheduledExecutor(r -> {
        final Thread t = new Thread(r, "prova-pagamento");
        t.setDaemon(true);
        return t;
    });
    private final List<String> prompt = new CopyOnWriteArrayList<>();
    private final List<String> pagamenti = new CopyOnWriteArrayList<>();
    private final List<JsonObject> richieste = new CopyOnWriteArrayList<>();
    private ComandiClient comandi;
    private HostedMatch match;
    private volatile JsonObject pulsanti;
    private volatile long ultimo;
    private volatile boolean finito;
    private volatile boolean ultimaScelta;

    @AfterEach
    void chiudi() {
        finito = true;
        if (comandi != null) {
            manda("abbandona", -1);
        }
    }

    @Test
    @Timeout(300)
    void ilManaSiPagaDaSolo() throws Exception {
        Ponte.preparaForge();
        final JsonRemote remote = new JsonRemote(testo -> filo.execute(() -> ricevi(testo)));
        match = new HostedMatch();
        final GuiPonte gui = new GuiPonte(remote, match::getGame);
        comandi = new ComandiClient(gui, remote.getRichieste());
        final GameRules r = HostedMatch.getDefaultRules(GameType.Constructed);
        r.setGamesPerMatch(1);
        r.setWarnAboutAICards(false);
        final RegisteredPlayer umano = new RegisteredPlayer(Ponte.mazzoUmano()).setPlayer(new LobbyPlayerHuman("Giocatore"));
        match.startMatch(r, null, List.of(umano,
                new RegisteredPlayer(Ponte.mazzoIa()).setPlayer(GamePlayerUtil.createAiPlayer("IA"))), umano, gui);
        automatica(true);
        arrivaAllaMiaFasePrincipale();
        final Game g = match.getGame();
        final Player io = g.getPlayers().stream().filter(p -> !p.getController().isAI()).findFirst().orElseThrow();

        // --- Una magia: nessuna richiesta, e due «OK» premuti insieme al clic non pagano due volte
        svuota(g, io);
        crea(g, io, "Forest", "Forest", "Forest", "Forest", "Forest");
        lancia(g, io, "Grizzly Bears", true);
        manda("ok", -1);
        manda("ok", -1);
        aspetta("Grizzly Bears in campo", () -> quante(io, "Grizzly Bears", false) == 1);
        assertEquals(3, quante(io, "Forest", false), "{1}{G} usa due Foreste");
        assertEquals(List.of(), pagamenti, "nessuna richiesta di pagamento");

        // ...nemmeno se Forge mostra la stessa richiesta più volte (capita da sé, circa una partita su quattro)
        svuota(g, io);
        crea(g, io, "Forest", "Forest", "Forest");
        lancia(g, io, "Grizzly Bears", false);
        final InputProxy richiesta = ((PlayerControllerHuman) io.getController()).getInputProxy();
        for (int i = 0; i < 100; i++) {
            richiesta.update(null, null);
            Thread.sleep(2);
        }
        aspetta("Grizzly Bears in campo", () -> quante(io, "Grizzly Bears", false) == 1);
        assertEquals(1, quante(io, "Forest", false), "si paga una volta sola");
        assertEquals(List.of(), pagamenti, "la richiesta non deve nemmeno lampeggiare");

        // --- Un'abilità
        svuota(g, io);
        crea(g, io, "Grizzly Bears", "Mountain");
        final Card drago = crea(g, io, "Shivan Dragon", ZoneType.Battlefield);
        aspettaPriorita(g);
        manda("carta", drago.getId());
        aspetta("la Montagna usata", () -> quante(io, "Mountain", true) == 1);
        aspetta("il drago potenziato", () -> drago.getNetPower() == 6);
        assertEquals(List.of(), pagamenti);

        // --- La carta dopo: {2}{B}{B} con tre Paludi e due Pianure lascia una Palude per {B} della mano...
        svuota(g, io);
        crea(g, io, "Swamp", "Swamp", "Swamp", "Plains", "Plains");
        crea(g, io, "Vampire of the Dire Moon", ZoneType.Hand);
        lancia(g, io, "Twilight Prophet", true);
        aspetta("Twilight Prophet pagato", () -> tappate(io) == 4);
        assertEquals(1, quante(io, "Swamp", false), "una Palude resta per la carta in mano");
        // ...e i tre colori del comandante, che Forge da solo non guarda
        svuota(g, io);
        crea(g, io, "Plains", "Plains", "Command Tower", "Sunken Hollow", "Swamp", "Swamp");
        final AtomicReference<Card> comandante = new AtomicReference<>();
        sulGioco(g, () -> {
            final Card c = nuova(g, io, "Sefris of the Hidden Ways");
            io.addCommander(c);
            comandante.set(g.getAction().moveTo(ZoneType.Command, c, null, null));
        });
        lancia(g, io, "Hama Pashar, Ruin Seeker", true);
        aspetta("Hama Pashar pagato", () -> tappate(io) == 3);
        final AtomicReference<Object> resta = new AtomicReference<>();
        sulGioco(g, () -> {
            final SpellAbility sa = comandante.get().getFirstSpellAbility().copy(io);
            resta.set(PagamentoDaSolo.piano(io, sa, new ManaCostBeingPaid(comandante.get().getManaCost()), Set.of()));
            io.removeCommander(comandante.get());
        });
        assertNotNull(resta.get(), "il comandante {W}{U}{B} si può ancora lanciare");

        // --- Un artefatto che si consuma (Lotus Petal, come i Tesori) si tiene se si può, si usa se serve
        svuota(g, io);
        crea(g, io, "Forest", "Llanowar Elves");
        final Card petalo = crea(g, io, "Lotus Petal", ZoneType.Battlefield);
        sulGioco(g, () -> io.getCardsIn(ZoneType.Battlefield).forEach(c -> c.setSickness(false)));
        lancia(g, io, "Grizzly Bears", true);
        aspetta("pagato senza Lotus Petal", () -> tappate(io) == 2);
        assertTrue(petalo.isInZone(ZoneType.Battlefield), "Lotus Petal resta");
        aspetta("Grizzly Bears in campo", () -> quante(io, "Grizzly Bears", false) == 1);
        svuota(g, io);
        crea(g, io, "Forest");
        final Card serve = crea(g, io, "Lotus Petal", ZoneType.Battlefield);
        lancia(g, io, "Grizzly Bears", true);
        aspetta("pagato anche con Lotus Petal", () -> !io.getCardsIn(ZoneType.Battlefield).contains(serve));

        // --- Terre scelte a mano prima di lanciare, come in Arena: si usa quel mana
        svuota(g, io);
        crea(g, io, "Forest", "Forest");
        final Card scelta = crea(g, io, "Island", ZoneType.Battlefield);
        crea(g, io, "Runeclaw Bear", ZoneType.Hand);
        aspettaPriorita(g);
        manda("carta", scelta.getId());
        aspetta("il mana blu in riserva", () -> io.getManaPool().totalMana() == 1);
        lancia(g, io, "Grizzly Bears", true);
        aspetta("Grizzly Bears pagato", () -> tappate(io) == 2);
        assertTrue(scelta.isTapped() && io.getManaPool().totalMana() == 0, "l'Isola scelta a mano è stata usata");
        assertEquals(List.of(), pagamenti, "finora nessuna richiesta");

        // --- Un'aura che fa produrre più mana a una terra (vocale del beta tester, 27/12/2026: «mi targetta la terra
        // che è già tappata»): la terra scelta resta libera, qualunque sia delle quattro
        for (int i = 0; i < 4; i++) {
            svuota(g, io);
            final List<Card> foreste = terre(g, io, 4);
            lanciaSu(g, io, "Fertile Ground", foreste.get(i));
            aspetta("Fertile Ground pagato", () -> tappate(io) == 2);
            assertFalse(foreste.get(i).isTapped(), "la terra incantata resta libera (numero " + i + ")");
            aspetta("Fertile Ground in campo", () -> foreste.get(0).getGame().getStack().isEmpty() && quante(io, "Fertile Ground", false) == 1);
        }
        // ...ma se senza di lei non si paga, si usa
        svuota(g, io);
        final List<Card> due = terre(g, io, 2);
        lanciaSu(g, io, "Fertile Ground", due.get(1));
        aspetta("Fertile Ground pagato con tutte e due", () -> tappate(io) == 2);
        // ...e se la magia stappa la terra scelta, tenerla libera non serve: resta la scelta di Forge
        final SpellAbility stappa = nuova(g, io, "Burst of Strength").getFirstSpellAbility();
        stappa.setActivatingPlayer(io);
        stappa.getTargets().add(due.get(0));
        assertEquals(Set.of(), PagamentoDaSolo.bersagliDaTenere(io, stappa));
        assertEquals(List.of(), pagamenti, "nessuna richiesta di pagamento");

        // --- Qui decide il giocatore: una carta della mano da esiliare, il mana di Phyrexia, un'abilità a vuoto
        svuota(g, io);
        crea(g, io, "Simian Spirit Guide", ZoneType.Hand);
        chiede(g, io, "Raging Goblin", "Simian Spirit Guide");
        svuota(g, io);
        crea(g, io, "Plains", "Plains", "Plains");
        chiede(g, io, "Porcelain Legionnaire", "mana di Phyrexia");
        svuota(g, io);
        crea(g, io, "Mountain");
        final Card knoll = crea(g, io, "Spinerock Knoll", ZoneType.Battlefield);
        sulGioco(g, () -> knoll.setTapped(false));
        aspettaPriorita(g);
        ultimaScelta = true; // Forge chiede quale abilità: l'ultima è «gioca la carta esiliata»
        final int prima = pagamenti.size();
        manda("carta", knoll.getId());
        aspetta("l'avviso di Spinerock Knoll", () -> fermo() && pagamenti.size() > prima);
        ultimaScelta = false;
        assertEquals(0, quante(io, "Mountain", true), "un'abilità che non farebbe nulla non si paga da sola");
        manda("annulla", -1);
        // Con «Completa» si sceglie sempre a mano
        automatica(false);
        svuota(g, io);
        crea(g, io, "Forest", "Forest", "Forest");
        chiede(g, io, "Grizzly Bears", "Completa");
        // ...e anche il pulsante «Auto» lascia libera la terra scelta
        for (int i = 0; i < 4; i++) {
            svuota(g, io);
            final List<Card> foreste = terre(g, io, 4);
            final int richiestePrima = pagamenti.size();
            lanciaSu(g, io, "Fertile Ground", foreste.get(i));
            aspetta("la richiesta di pagamento", () -> fermo() && pagamenti.size() > richiestePrima);
            manda("ok", -1);
            manda("ok", -1);
            aspetta("Fertile Ground pagato con «Auto»", () -> tappate(io) == 2);
            assertFalse(foreste.get(i).isTapped(), "«Auto» lascia libera la terra incantata (numero " + i + ")");
            aspetta("Fertile Ground in pila", () -> fermo() && !g.getStack().isEmpty());
            manda("ok", -1);
            aspetta("Fertile Ground in campo", () -> quante(io, "Fertile Ground", false) == 1);
        }
    }

    private static List<Card> terre(final Game g, final Player io, final int quante) throws InterruptedException {
        final List<Card> r = new ArrayList<>();
        for (int i = 0; i < quante; i++) {
            r.add(crea(g, io, "Forest", ZoneType.Battlefield));
        }
        return r;
    }

    /** Lancia una carta che chiede un bersaglio e lo sceglie, come i due clic del giocatore. */
    private void lanciaSu(final Game g, final Player io, final String nome, final Card bersaglio) throws InterruptedException {
        final int prima = prompt.size();
        lancia(g, io, nome, false);
        aspetta("la scelta del bersaglio", () -> fermo() && prompt.size() > prima && !ultimoPrompt().startsWith("Priorità"));
        manda("carta", bersaglio.getId());
    }

    /** Lancia la carta e controlla che il pagamento lo chieda, senza usare niente; poi annulla. */
    private void chiede(final Game g, final Player io, final String nome, final String perche) throws InterruptedException {
        final int prima = pagamenti.size();
        lancia(g, io, nome, false);
        aspetta("la richiesta di pagamento (" + perche + ")", () -> fermo() && pagamenti.size() > prima);
        assertEquals(0, tappate(io), perche + ": non si paga niente da solo");
        manda("annulla", -1);
        aspettaPriorita(g);
    }

    private void lancia(final Game g, final Player io, final String nome, final boolean daSola) throws InterruptedException {
        final Card c = crea(g, io, nome, ZoneType.Hand);
        aspettaPriorita(g);
        manda("carta", c.getId());
        if (daSola) {
            aspetta(nome + " lanciata", () -> !io.getCardsIn(ZoneType.Hand).contains(c));
        }
    }

    private void aspettaPriorita(final Game g) throws InterruptedException {
        aspetta("la priorità con la pila vuota", () -> fermo() && miaFasePrincipale(g));
    }

    /** Pila risolta e campo vuoto; in mano resta solo un Ornithopter, che costa 0: così Forge non passa da solo la fase. */
    private void svuota(final Game g, final Player io) throws InterruptedException {
        aspettaPriorita(g);
        sulGioco(g, () -> {
            for (final ZoneType zona : List.of(ZoneType.Battlefield, ZoneType.Hand)) {
                List.copyOf(io.getCardsIn(zona)).forEach(c -> g.getAction().ceaseToExist(c, true));
            }
        });
        crea(g, io, "Ornithopter", ZoneType.Hand);
    }

    private static int quante(final Player io, final String nome, final boolean tappate) {
        return (int) io.getCardsIn(ZoneType.Battlefield).stream()
                .filter(c -> c.getName().equals(nome) && c.isTapped() == tappate).count();
    }

    private static int tappate(final Player io) {
        return (int) io.getCardsIn(ZoneType.Battlefield).stream().filter(Card::isTapped).count();
    }

    // ------------------------------------------------------------------------------- il client finto

    private void ricevi(final String testo) {
        if (finito) {
            return;
        }
        final JsonObject m = JsonParser.parseString(testo).getAsJsonObject();
        final JsonObject d = m.get("dati").isJsonObject() ? m.getAsJsonObject("dati") : new JsonObject();
        ultimo = System.currentTimeMillis();
        switch (m.get("tipo").getAsString()) {
            case "pulsanti" -> pulsanti = d;
            case "prompt" -> {
                prompt.add(d.get("testo").getAsString());
                if (d.has("pagamento")) {
                    pagamenti.add(d.get("testo").getAsString());
                }
            }
            case "attesa" -> pulsanti = null;
            case "richiesta" -> {
                richieste.add(d);
                final JsonObject risposta = new JsonObject();
                risposta.add("richiesta", d.get("richiesta"));
                final JsonArray scelte = new JsonArray();
                if (ultimaScelta) {
                    scelte.add(d.getAsJsonArray("opzioni").size() - 1);
                }
                for (int i = 0; !ultimaScelta && i < d.get("min").getAsInt(); i++) {
                    scelte.add(i);
                }
                risposta.add("scelte", scelte);
                comandi.ricevi(PilotaProva.messaggio("risposta", risposta));
            }
            default -> { }
        }
    }

    private boolean fermo() {
        return pulsanti != null && System.currentTimeMillis() - ultimo > 300;
    }

    private String ultimoPrompt() {
        return prompt.isEmpty() ? "" : prompt.get(prompt.size() - 1);
    }

    private void manda(final String azione, final int id) {
        comandi.ricevi(PilotaProva.messaggio("comando", PilotaProva.comando(azione, id)));
    }

    private void automatica(final boolean si) {
        final JsonObject d = new JsonObject();
        d.addProperty("azione", "passaggioAutomatico");
        d.addProperty("attivo", si);
        comandi.ricevi(PilotaProva.messaggio("comando", d));
    }

    // ------------------------------------------------------------------------------- la partita

    private void aspetta(final String cosa, final BooleanSupplier vero) throws InterruptedException {
        final long fine = System.currentTimeMillis() + 20_000;
        while (!vero.getAsBoolean()) {
            assertTrue(System.currentTimeMillis() < fine, "mai arrivato: " + cosa + " (ultimo prompt: " + ultimoPrompt() + ")");
            Thread.sleep(50);
        }
    }

    private void arrivaAllaMiaFasePrincipale() throws InterruptedException {
        final long fine = System.currentTimeMillis() + 60_000;
        while (!(fermo() && miaFasePrincipale(match.getGame()))) {
            assertTrue(System.currentTimeMillis() < fine, "mai arrivata la fase principale: " + ultimoPrompt());
            if (fermo()) {
                ultimo = System.currentTimeMillis();
                manda("ok", -1);
            }
            Thread.sleep(50);
        }
    }

    private boolean miaFasePrincipale(final Game g) {
        return ultimoPrompt().startsWith("Priorità") && g.getStack().isEmpty() && g.getPhaseHandler().getPhase() == PhaseType.MAIN1
                && !g.getPhaseHandler().getPlayerTurn().getController().isAI();
    }

    private static void sulGioco(final Game g, final Runnable cosa) throws InterruptedException {
        final CountDownLatch fatto = new CountDownLatch(1);
        final AtomicReference<Throwable> errore = new AtomicReference<>();
        g.getAction().invoke(() -> {
            try {
                cosa.run();
            } catch (final Throwable e) {
                errore.set(e);
            } finally {
                fatto.countDown();
            }
        });
        assertTrue(fatto.await(30, TimeUnit.SECONDS), "il thread di gioco non risponde");
        assertNull(errore.get());
    }

    private static void crea(final Game g, final Player chi, final String... inCampo) throws InterruptedException {
        for (final String nome : inCampo) {
            crea(g, chi, nome, ZoneType.Battlefield);
        }
    }

    private static Card nuova(final Game g, final Player chi, final String nome) {
        StaticData.instance().attemptToLoadCard(nome);
        final Card c = Card.fromPaperCard(FModel.getMagicDb().getCommonCards().getCard(nome), chi);
        c.setGameTimestamp(g.getNextTimestamp());
        return c;
    }

    private static Card crea(final Game g, final Player chi, final String nome, final ZoneType zona) throws InterruptedException {
        final AtomicReference<Card> creata = new AtomicReference<>();
        sulGioco(g, () -> {
            final Card c = nuova(g, chi, nome);
            creata.set(zona == ZoneType.Battlefield ? g.getAction().moveToPlay(c, null, null) : g.getAction().moveToHand(c, null));
            // Come farebbe la prossima priorità: abilità date da altre carte aggiornate, inneschi in pila
            g.getAction().checkStateEffects(true);
            g.getTriggerHandler().runWaitingTriggers();
            g.getStack().addAllTriggeredAbilitiesToStack();
        });
        return creata.get();
    }
}
