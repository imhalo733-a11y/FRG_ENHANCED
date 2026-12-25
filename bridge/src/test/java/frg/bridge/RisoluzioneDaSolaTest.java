package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import forge.StaticData;
import forge.ai.ComputerUtil;
import forge.game.Game;
import forge.game.GameRules;
import forge.game.GameType;
import forge.game.card.Card;
import forge.game.card.CardView;
import forge.card.GamePieceType;
import forge.game.phase.PhaseType;
import forge.game.player.Player;
import forge.game.player.RegisteredPlayer;
import forge.game.spellability.SpellAbility;
import forge.game.zone.ZoneType;
import forge.gamemodes.match.HostedMatch;
import forge.gamemodes.net.ProtocolMethod;
import forge.gamemodes.net.event.GuiGameEvent;
import forge.gui.interfaces.IGuiGame;
import forge.model.FModel;
import forge.player.GamePlayerUtil;
import forge.player.LobbyPlayerHuman;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.function.BooleanSupplier;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Le conferme che non servono (scelta del responsabile del 23/12/2026), in una partita vera a tre: con «Automatica» le
 * proprie magie si risolvono da sole; ci si ferma con «Completa», se un avversario risponde e se si può copiare la
 * magia; «Poni 0 carte in fondo» non arriva mai; le pedine uguali non si mettono in ordine.
 */
class RisoluzioneDaSolaTest {

    /** Ben oltre la pausa: se doveva risolversi da sola, a questo punto l'ha fatto. */
    private static final long ATTESA_MS = 2 * RisoluzioneDaSola.PAUSA_MS + 500;

    private final ScheduledExecutorService filo = Executors.newSingleThreadScheduledExecutor(r -> {
        final Thread t = new Thread(r, "prova-risoluzione");
        t.setDaemon(true);
        return t;
    });
    private final List<String> prompt = new CopyOnWriteArrayList<>();
    private final AtomicInteger richieste = new AtomicInteger();
    private ComandiClient comandi;
    private HostedMatch match;
    private volatile JsonObject pulsanti;
    private volatile JsonObject pagamento;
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
    @Timeout(180)
    void leProprieMagieSiRisolvonoDaSole() throws Exception {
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
                new RegisteredPlayer(Ponte.mazzoIa()).setPlayer(GamePlayerUtil.createAiPlayer("IA 1")),
                new RegisteredPlayer(Ponte.mazzoIa()).setPlayer(GamePlayerUtil.createAiPlayer("IA 2"))), umano, gui);

        // In tre il primo mulligan è gratuito: dopo «Mulligan» arriva subito la mano nuova
        aspetta("la moneta o la mano iniziale", () -> fermo()
                && (ultimoPrompt().contains("moneta") || ultimoPrompt().contains("mano?")));
        if (ultimoPrompt().contains("moneta")) {
            manda("giocatore", gui.getIo().getId()); // chi vince la moneta sceglie chi inizia
        }
        aspetta("la mano iniziale", () -> fermo() && ultimoPrompt().contains("mano?"));
        final int primaDelMulligan = prompt.size();
        manda("annulla", -1);
        aspetta("la mano dopo il mulligan", () -> fermo() && prompt.size() > primaDelMulligan
                && ultimoPrompt().contains("mano?"));
        assertTrue(prompt.stream().noneMatch(p -> p.contains("in fondo")), "domanda senza scelta: " + prompt);
        manda("ok", -1);

        automatica(true);
        arrivaAllaMiaFasePrincipale();
        final Game g = match.getGame();
        final Player io = giocatore(g, false);

        // Con un istantaneo in mano Forge si ferma; il ponte passa da solo, senza nessun «ok» del client
        inMano(g, io, "Ornithopter", "Counterspell");
        for (int i = 0; i < 6; i++) {
            inCampo(g, io, "Island");
        }
        lancia(io, "Ornithopter");
        aspetta("Ornithopter in campo da solo", () -> quanti(io, "Ornithopter", ZoneType.Battlefield) == 1);
        // Un «Risolvi» premuto un attimo tardi non deve chiudere la fase principale
        aspetta("la priorità dopo la risoluzione", () -> pulsanti != null && ultimoPrompt().contains("Pila: Vuoto"));
        manda("ok", -1);
        Thread.sleep(500);
        assertTrue(miaFasePrincipale(g), "il clic in ritardo ha passato la fase: " + ultimoPrompt());
        assertTrue(ultimoPromptConPila(), "Forge doveva fermarsi con la magia in pila: " + prompt);

        // «Completa»: resta in pila finché non si dice di risolverla o si torna ad «Automatica»
        automatica(false);
        inMano(g, io, "Ornithopter");
        aspettaPrioritaVuota(g);
        lancia(io, "Ornithopter");
        aspetta("la seconda magia in pila", () -> fermo() && g.getStack().size() == 1);
        Thread.sleep(ATTESA_MS);
        assertEquals(1, g.getStack().size(), "con «Completa» non si risolve niente da solo");
        automatica(true);
        aspetta("la seconda magia risolta", () -> quanti(io, "Ornithopter", ZoneType.Battlefield) == 2);

        // Un avversario risponde: in cima c'è la sua magia e ci si ferma
        final Player ia = giocatore(g, true);
        inMano(g, io, "Ornithopter");
        inMano(g, ia, "Ornithopter");
        aspettaPrioritaVuota(g);
        lancia(io, "Ornithopter");
        aspetta("la terza magia in pila", () -> g.getStack().size() == 1);
        final SpellAbility risposta = trova(ia, "Ornithopter", ZoneType.Hand).getFirstSpellAbility();
        risposta.setActivatingPlayer(ia);
        g.getAction().invoke(() -> ComputerUtil.handlePlayingSpellAbility(ia, risposta, null));
        aspetta("la risposta dell'avversario in pila", () -> g.getStack().size() == 2);
        Thread.sleep(ATTESA_MS);
        assertEquals(2, g.getStack().size(), "davanti alla magia di un avversario ci si ferma");
        manda("ok", -1);
        aspetta("tutte e due risolte", () -> quanti(io, "Ornithopter", ZoneType.Battlefield) == 3
                && quanti(ia, "Ornithopter", ZoneType.Battlefield) == 1);

        // Con Twincast in mano la propria magia si può copiare: ci si ferma
        inMano(g, io, "Opt", "Twincast");
        aspettaPrioritaVuota(g);
        lancia(io, "Opt");
        aspetta("Opt in pila", () -> fermo() && pagamento == null && g.getStack().size() == 1);
        Thread.sleep(ATTESA_MS);
        assertEquals(1, g.getStack().size(), "chi può copiare la sua magia deve poterlo fare");

        // Pedine uguali non si mettono in ordine; se una è diversa, sì
        final List<CardView> pedine = new ArrayList<>();
        for (int i = 0; i < 3; i++) {
            final Card c = Card.fromPaperCard(FModel.getMagicDb().getCommonCards().getCard("Ornithopter"), io);
            c.setGamePieceType(GamePieceType.TOKEN);
            c.updateStateForView();
            pedine.add(c.getView());
        }
        final int domande = richieste.get();
        ordina(remote, pedine);
        assertEquals(domande, richieste.get(), "tre pedine uguali non si ordinano");
        final Card vera = Card.fromPaperCard(FModel.getMagicDb().getCommonCards().getCard("Ornithopter"), io);
        vera.updateStateForView();
        pedine.add(vera.getView());
        ordina(remote, pedine);
        assertEquals(domande + 1, richieste.get(), "con una carta vera in mezzo si chiede");
    }

    private static void ordina(final JsonRemote remote, final List<CardView> carte) {
        final Object esito = remote.getRichieste().rispondi(new GuiGameEvent(ProtocolMethod.order,
                "Ordina", "Metti per primo", 0, 0, carte, List.of(), null, false, true));
        assertEquals(carte, ((IGuiGame.OrderResult<?>) esito).ordered());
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
                pagamento = d.has("pagamento") ? d.getAsJsonObject("pagamento") : null;
            }
            case "attesa" -> pulsanti = null;
            case "richiesta" -> {
                richieste.incrementAndGet();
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
        return pulsanti != null && System.currentTimeMillis() - ultimo > 200;
    }

    private boolean okAttivo() {
        final JsonObject p = pulsanti;
        return p != null && p.getAsJsonObject("ok").get("attivo").getAsBoolean();
    }

    private String ultimoPrompt() {
        return prompt.isEmpty() ? "" : prompt.get(prompt.size() - 1);
    }

    private boolean ultimoPromptConPila() {
        return prompt.stream().anyMatch(p -> p.startsWith("Priorità") && !p.contains("Pila: Vuoto"));
    }

    private void manda(final String azione, final int id) {
        comandi.ricevi(PilotaProva.messaggio("comando", PilotaProva.comando(azione, id)));
    }

    private void automatica(final boolean attivo) {
        final JsonObject d = new JsonObject();
        d.addProperty("azione", "passaggioAutomatico");
        d.addProperty("attivo", attivo);
        comandi.ricevi(PilotaProva.messaggio("comando", d));
    }

    // ------------------------------------------------------------------------------- la partita

    private void aspetta(final String cosa, final BooleanSupplier vero) throws InterruptedException {
        final long fine = System.currentTimeMillis() + 60_000;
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
                // Senza terre in mano «Automatica» passa tutto il turno e a fine turno si scarta: qui «ok» è spento e la
                // prova restava ferma fino allo scadere (Verifica della PR #184, 25/12/2026)
                if (ultimoPrompt().contains("da scartare") && !okAttivo()) {
                    giocatore(match.getGame(), false).getCardsIn(ZoneType.Hand).stream().filter(c -> !c.isLand())
                            .findFirst().ifPresent(c -> manda("carta", c.getId()));
                } else {
                    manda("ok", -1);
                }
            }
            Thread.sleep(50);
        }
    }

    private boolean miaFasePrincipale(final Game g) {
        return ultimoPrompt().startsWith("Priorità") && g.getStack().isEmpty() && g.getPhaseHandler().getPhase() == PhaseType.MAIN1
                && !g.getPhaseHandler().getPlayerTurn().getController().isAI();
    }

    private void aspettaPrioritaVuota(final Game g) throws InterruptedException {
        aspetta("la priorità con la pila vuota", () -> fermo() && miaFasePrincipale(g));
    }

    /** Lancia una carta dalla mano e, se costa, la paga con «Auto». */
    private void lancia(final Player chi, final String nome) throws InterruptedException {
        final Card c = trova(chi, nome, ZoneType.Hand);
        manda("carta", c.getId());
        aspetta(nome + " lanciata o da pagare", () -> !c.isInZone(ZoneType.Hand) && (pagamento != null || !match.getGame().getStack().isEmpty()));
        if (pagamento != null) {
            aspetta("il pagamento", this::fermo);
            manda("ok", -1);
        }
    }

    private static Player giocatore(final Game g, final boolean ia) {
        return g.getPlayers().stream().filter(p -> p.getController().isAI() == ia).findFirst().orElseThrow();
    }

    private void inMano(final Game g, final Player chi, final String... nomi) throws InterruptedException {
        for (final String nome : nomi) {
            crea(g, chi, nome, ZoneType.Hand);
        }
    }

    private void inCampo(final Game g, final Player chi, final String nome) throws InterruptedException {
        crea(g, chi, nome, ZoneType.Battlefield);
    }

    private void crea(final Game g, final Player chi, final String nome, final ZoneType zona) throws InterruptedException {
        final int prima = quanti(chi, nome, zona);
        g.getAction().invoke(() -> {
            StaticData.instance().attemptToLoadCard(nome);
            final Card c = Card.fromPaperCard(FModel.getMagicDb().getCommonCards().getCard(nome), chi);
            c.setGameTimestamp(g.getNextTimestamp());
            if (zona == ZoneType.Battlefield) {
                g.getAction().moveToPlay(c, null, null);
            } else {
                g.getAction().moveToHand(c, null);
            }
        });
        aspetta(nome + " in " + zona, () -> quanti(chi, nome, zona) > prima);
    }

    private static int quanti(final Player chi, final String nome, final ZoneType zona) {
        return (int) chi.getCardsIn(zona).stream().filter(c -> c.getName().equals(nome)).count();
    }

    private static Card trova(final Player chi, final String nome, final ZoneType zona) {
        return chi.getCardsIn(zona).stream().filter(c -> c.getName().equals(nome)).findFirst().orElseThrow();
    }
}
