package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import forge.StaticData;
import forge.game.Game;
import forge.game.GameRules;
import forge.game.GameType;
import forge.card.mana.ManaCost;
import forge.card.mana.ManaCostParser;
import forge.game.ability.AbilityFactory;
import forge.game.ability.AbilityUtils;
import forge.game.card.Card;
import forge.game.card.CardView;
import forge.game.mana.ManaCostBeingPaid;
import forge.game.phase.PhaseType;
import forge.game.player.Player;
import forge.game.player.RegisteredPlayer;
import forge.game.spellability.SpellAbility;
import forge.game.zone.ZoneType;
import forge.gamemodes.match.HostedMatch;
import forge.gamemodes.net.ProtocolMethod;
import forge.gamemodes.net.event.GuiGameEvent;
import forge.model.FModel;
import forge.player.GamePlayerUtil;
import forge.player.LobbyPlayerHuman;
import forge.util.Localizer;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicReference;
import java.util.function.BooleanSupplier;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Le due domande inutili del registro di Dani del 23/12/2026, in una partita vera: l'ordine delle carte in esilio
 * (Vault 75: Middle School) e il pagamento di Hellkite Charger quando il mana di sicuro non basta. Con il mana che
 * basta, o con una fonte che il ponte non sa contare, la domanda deve arrivare. In fondo, dal registro del 27/12/2026,
 * le carte coperte che Forge mostra quando qualcuno perde.
 */
class DomandeInutiliTest {

    private static final String PAGA = "{5}{R}{R}";

    private final ScheduledExecutorService filo = Executors.newSingleThreadScheduledExecutor(r -> {
        final Thread t = new Thread(r, "prova-domande");
        t.setDaemon(true);
        return t;
    });
    private final List<String> prompt = new CopyOnWriteArrayList<>();
    private final List<JsonObject> richieste = new CopyOnWriteArrayList<>();
    private ComandiClient comandi;
    private HostedMatch match;
    private volatile JsonObject pulsanti;
    private volatile long ultimo;
    private volatile boolean finito;

    @AfterEach
    void chiudi() {
        finito = true;
        if (comandi != null) {
            manda("abbandona", -1);
        }
    }

    @Test
    @Timeout(240)
    void siChiedeSoloSeServe() throws Exception {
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
        automatica();
        arrivaAllaMiaFasePrincipale();
        final Game g = match.getGame();
        final Player io = g.getPlayers().stream().filter(p -> !p.getController().isAI()).findFirst().orElseThrow();

        // --- Esilio: Vault 75 esilia due creature diverse e nessuno chiede in che ordine
        crea(g, io, "Craw Wurm");
        crea(g, io, "Air Elemental");
        final int domande = richieste.size();
        final Card vault = crea(g, io, "Vault 75: Middle School");
        sulGioco(g, () -> {
            // Il primo capitolo, com'è scritto sulla carta
            final SpellAbility capitolo = AbilityFactory.getAbility(vault.getSVar("DBExileAll"), vault);
            capitolo.setActivatingPlayer(io);
            AbilityUtils.resolve(capitolo);
        });
        assertEquals(2, io.getCardsIn(ZoneType.Exile).size(), "le due creature sono in esilio");
        assertEquals(domande, richieste.size(), "l'ordine in esilio non si chiede: " + richieste);
        // Per il cimitero e il grimorio la domanda resta
        final List<CardView> carte = io.getCardsIn(ZoneType.Exile).stream().map(Card::getView).toList();
        for (final String zona : List.of("Graveyard", "Library")) {
            final int prima = richieste.size();
            remote.getRichieste().rispondi(new GuiGameEvent(ProtocolMethod.order, Localizer.getInstance()
                    .getMessage("lblChooseOrderCardsPutInto" + zona), "Prima", 0, 0, carte, List.of(), null, false, true));
            assertEquals(prima + 1, richieste.size(), "per " + zona + " si chiede ancora");
        }
        aspetta("la priorità", () -> fermo() && miaFasePrincipale(g));

        // --- Il conto, un campo alla volta
        assertEquals(7, minimo(io, "5 R R"));
        assertEquals(2, minimo(io, "R2 R2"), "{2/R} si paga anche con un mana solo");
        assertEquals(0, minimo(io, "3 RP"), "il mana di Phyrexia si paga con la vita");
        sulGioco(g, () -> List.copyOf(io.getCardsIn(ZoneType.Battlefield)).forEach(c -> g.getAction().exile(c, null, null)));
        assertEquals(0, massimo(g, io), "campo vuoto; le terre in mano non contano");
        crea(g, io, "Mountain");
        crea(g, io, "Command Tower");
        assertEquals(2, massimo(g, io), "Command Tower conta uno anche senza comandante: è un massimo");
        crea(g, io, "Mountain");
        assertEquals(3, massimo(g, io));
        for (final String nonContabile : List.of("Sol Ring", "Treasonous Ogre", "Mana Flare", "Mana Reflection",
                "Wirewood Channeler", "Gruul Signet", "Simian Spirit Guide")) {
            final Card c = crea(g, io, nonContabile, nonContabile.startsWith("Simian") ? ZoneType.Hand : ZoneType.Battlefield);
            assertEquals(Integer.MAX_VALUE, massimo(g, io), "con " + nonContabile + " non si può dire: si chiede");
            sulGioco(g, () -> g.getAction().exile(c, null, null));
        }
        assertEquals(3, massimo(g, io), "tolte quelle si torna a contare");

        // --- Hellkite Charger: due attaccano insieme con 8 Mountain. La prima si può pagare e si chiede; pagata quella
        // resta una Mountain, e la seconda non si chiede
        for (int i = 0; i < 6; i++) {
            crea(g, io, "Mountain");
        }
        final Card primo = crea(g, io, "Hellkite Charger");
        final Card secondo = crea(g, io, "Hellkite Charger");
        aspetta("la priorità", () -> fermo() && miaFasePrincipale(g));
        manda("ok", -1);
        aspetta("gli attaccanti", () -> fermo() && g.getPhaseHandler().getPhase() == PhaseType.COMBAT_DECLARE_ATTACKERS);
        manda("carta", primo.getId());
        manda("carta", secondo.getId());
        aspetta("due attaccanti", () -> fermo() && g.getCombat() != null && g.getCombat().getAttackers().size() == 2);
        manda("ok", -1);
        aspetta("la domanda del primo", () -> fermo() && pagamenti() == 1);
        manda("ok", -1);
        aspetta("il primo pagato", () -> stappate(io) == 1);
        aspetta("tutti e due risolti", () -> fermo() && g.getStack().isEmpty());
        assertEquals(1, pagamenti(), "con una Mountain sola {5}{R}{R} non si chiede: " + prompt);
        assertEquals(1, stappate(io), "la Mountain rimasta non si tocca");
        assertNull(io.getPaidForSA(), "il pagamento è chiuso");
        assertTrue(!match.getGame().isGameOver(), "la partita va avanti");

        // --- Carte coperte in esilio (partita di Dani del 27/12/2026). A partita in corso si mostrano ancora; quando l'IA
        // perde la partita finisce senza la finestra dei dorsi, né per le sue né per le mie
        final Player ia = g.getPlayers().stream().filter(p -> p != io).findFirst().orElseThrow();
        esiliaCoperta(g, ia, "Craw Wurm");
        esiliaCoperta(g, io, "Air Elemental");
        final int prima = richieste.size();
        sulGioco(g, ia::revealFaceDownCards);
        assertEquals(prima + 1, richieste.size(), "a partita in corso le carte rivelate si vedono");
        g.getAction().invoke(() -> {
            ia.setLife(0, null);
            g.getAction().checkStateEffects(true);
        });
        aspetta("la fine della partita", g::isGameOver);
        assertEquals(prima + 1, richieste.size(), "a partita finita niente «Ho visto»: " + richieste);
    }

    private static void esiliaCoperta(final Game g, final Player chi, final String nome) throws InterruptedException {
        final Card c = crea(g, chi, nome, ZoneType.Hand);
        sulGioco(g, () -> g.getAction().exile(c, null, null).turnFaceDown(true));
        assertTrue(chi.getCardsIn(ZoneType.Exile).stream().anyMatch(Card::isRealFaceDown), nome + " è in esilio, coperta");
    }

    private long pagamenti() {
        return prompt.stream().filter(p -> p.contains(PAGA)).count();
    }

    private static int stappate(final Player io) {
        return (int) io.getCardsIn(ZoneType.Battlefield).stream()
                .filter(c -> c.getName().equals("Mountain") && !c.isTapped()).count();
    }

    private static int minimo(final Player io, final String costo) {
        return PagamentoImpossibile.minimo(new ManaCostBeingPaid(new ManaCost(new ManaCostParser(costo))), io);
    }

    private int massimo(final Game g, final Player io) throws InterruptedException {
        final AtomicReference<Integer> n = new AtomicReference<>();
        sulGioco(g, () -> n.set(PagamentoImpossibile.massimo(io)));
        return n.get();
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
            case "prompt" -> prompt.add(d.get("testo").getAsString());
            case "attesa" -> pulsanti = null;
            case "richiesta" -> {
                richieste.add(d);
                final JsonObject risposta = new JsonObject();
                risposta.add("richiesta", d.get("richiesta"));
                final JsonArray scelte = new JsonArray();
                for (int i = 0; i < d.get("min").getAsInt(); i++) {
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

    private void automatica() {
        final JsonObject d = new JsonObject();
        d.addProperty("azione", "passaggioAutomatico");
        d.addProperty("attivo", true);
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

    private static Card crea(final Game g, final Player chi, final String nome) throws InterruptedException {
        return crea(g, chi, nome, ZoneType.Battlefield);
    }

    private static Card crea(final Game g, final Player chi, final String nome, final ZoneType zona) throws InterruptedException {
        final AtomicReference<Card> creata = new AtomicReference<>();
        sulGioco(g, () -> {
            StaticData.instance().attemptToLoadCard(nome);
            final Card c = Card.fromPaperCard(FModel.getMagicDb().getCommonCards().getCard(nome), chi);
            c.setGameTimestamp(g.getNextTimestamp());
            creata.set(zona == ZoneType.Battlefield ? g.getAction().moveToPlay(c, null, null) : g.getAction().moveToHand(c, null));
            // Come farebbe la prossima priorità: abilità date da altre carte aggiornate, inneschi in pila
            g.getAction().checkStateEffects(true);
            g.getTriggerHandler().runWaitingTriggers();
            g.getStack().addAllTriggeredAbilitiesToStack();
        });
        return creata.get();
    }
}
