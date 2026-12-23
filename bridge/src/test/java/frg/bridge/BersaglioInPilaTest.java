package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import forge.StaticData;
import forge.game.Game;
import forge.game.GameRules;
import forge.game.GameType;
import forge.game.card.Card;
import forge.game.phase.PhaseType;
import forge.game.player.Player;
import forge.game.player.RegisteredPlayer;
import forge.game.zone.ZoneType;
import forge.gamemodes.match.HostedMatch;
import forge.model.FModel;
import forge.player.GamePlayerUtil;
import forge.player.LobbyPlayerHuman;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

import java.util.List;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Issue #139: una contromagia si può usare. In una partita vera il giocatore lancia Ornithopter e risponde con
 * Counterspell: Forge offre l'oggetto della pila in «selezione.bersagli», il client lo sceglie con il comando «pila»
 * e Ornithopter finisce nel cimitero senza entrare in campo. Lo stesso per un'abilità (vocale del beta tester,
 * 23/12/2026): Ornithopter entra, Soul Warden si innesca e Stifle la neutralizza, quindi niente punto vita.
 */
class BersaglioInPilaTest {

    /** Un filo che non tiene vivo il programma: il ponte può mandare messaggi anche mentre la partita si chiude. */
    private final ScheduledExecutorService filo = Executors.newSingleThreadScheduledExecutor(r -> {
        final Thread t = new Thread(r, "prova-pila");
        t.setDaemon(true);
        return t;
    });
    private ComandiClient comandi;
    private GuiPonte gui;
    private HostedMatch match;
    private JsonObject pulsanti;
    private JsonObject selezione;
    private String prompt = "";
    private JsonObject pagamento;
    private long ultimo;
    private boolean preparato;
    private String risposta = "Counterspell";
    private volatile int scelteInPila;
    private volatile boolean finito;

    /** A prova finita la partita si chiude, se no resterebbe aperta mentre girano le altre prove. */
    @AfterEach
    void chiudi() {
        finito = true;
        if (comandi != null) {
            comandi.ricevi(PilotaProva.messaggio("comando", PilotaProva.comando("abbandona", -1)));
        }
    }

    @Test
    @Timeout(180)
    void unaContromagiaSceglieLaMagiaSullaPila() throws Exception {
        gioca("Counterspell");
        assertEquals(ZoneType.Graveyard, dove("Ornithopter"), "la contromagia non ha neutralizzato Ornithopter");
    }

    @Test
    @Timeout(180)
    void ancheUnAbilitaSiNeutralizza() throws Exception {
        gioca("Stifle");
        assertEquals(ZoneType.Battlefield, dove("Ornithopter"));
        assertEquals(20, io(match.getGame()).getLife(), "l'abilità di Soul Warden non è stata neutralizzata");
    }

    /** Lancia Ornithopter e risponde con la carta indicata, finché questa non si è risolta. */
    private void gioca(final String conCosa) throws Exception {
        risposta = conCosa;
        Ponte.preparaForge();
        final JsonRemote remote = new JsonRemote(testo -> filo.execute(() -> ricevi(testo)));
        match = new HostedMatch();
        gui = new GuiPonte(remote, match::getGame);
        comandi = new ComandiClient(gui, remote.getRichieste());
        final GameRules r = HostedMatch.getDefaultRules(GameType.Constructed);
        r.setGamesPerMatch(1);
        r.setWarnAboutAICards(false);
        final RegisteredPlayer umano = new RegisteredPlayer(Ponte.mazzoUmano()).setPlayer(new LobbyPlayerHuman("Giocatore"));
        final RegisteredPlayer ia = new RegisteredPlayer(Ponte.mazzoIa()).setPlayer(GamePlayerUtil.createAiPlayer("IA"));
        match.startMatch(r, null, List.of(umano, ia), umano, gui);
        filo.scheduleWithFixedDelay(this::agisci, 50, 50, TimeUnit.MILLISECONDS);
        final long fine = System.currentTimeMillis() + 120_000;
        while (System.currentTimeMillis() < fine && dove(risposta) != ZoneType.Graveyard) {
            Thread.sleep(100);
        }
        finito = true;
        assertTrue(scelteInPila > 0, "Forge non ha mai offerto l'oggetto sulla pila (ultimo prompt: " + prompt + ")");
        assertEquals(ZoneType.Graveyard, dove(risposta));
    }

    private void ricevi(final String testo) {
        if (finito) {
            return;
        }
        final JsonObject m = JsonParser.parseString(testo).getAsJsonObject();
        final JsonObject d = m.get("dati").isJsonObject() ? m.getAsJsonObject("dati") : new JsonObject();
        ultimo = System.currentTimeMillis();
        switch (m.get("tipo").getAsString()) {
            case "pulsanti" -> pulsanti = d;
            case "selezione" -> selezione = d;
            case "prompt" -> {
                prompt = d.get("testo").getAsString();
                pagamento = d.has("pagamento") ? d.getAsJsonObject("pagamento") : null;
            }
            case "attesa" -> pulsanti = null;
            case "richiesta" -> {
                final JsonObject risposta = new JsonObject();
                risposta.add("richiesta", d.get("richiesta"));
                final JsonArray scelte = new JsonArray();
                for (int i = 0; i < Math.max(1, d.get("min").getAsInt()) && i < d.getAsJsonArray("opzioni").size(); i++) {
                    scelte.add(i);
                }
                risposta.add("scelte", scelte);
                comandi.ricevi(PilotaProva.messaggio("risposta", risposta));
            }
            default -> { }
        }
    }

    /** Una mossa quando Forge è fermo da un attimo: nella propria fase principale prepara la mano, poi lancia e risponde. */
    private void agisci() {
        try {
            if (finito || pulsanti == null || gui.getIo() == null || System.currentTimeMillis() - ultimo < 200) {
                return;
            }
            ultimo = System.currentTimeMillis();
            for (final JsonElement b : selezione == null ? new JsonArray() : selezione.getAsJsonArray("bersagli")) {
                if (b.getAsJsonObject().get("rif").getAsString().equals("pila")) {
                    scelteInPila++;
                    manda("pila", b.getAsJsonObject().get("id").getAsInt());
                    return;
                }
            }
            final Game g = match.getGame();
            if (pagamento == null && prompt.startsWith("Priorità") && g.getPhaseHandler().getPhase() == PhaseType.MAIN1
                    && !g.getPhaseHandler().getPlayerTurn().getController().isAI()) {
                if (!preparato) {
                    preparato = true;
                    g.getAction().invoke(() -> prepara(g));
                    return;
                }
                // Stifle neutralizza solo abilità: con Ornithopter ancora in pila si passa
                final boolean aspetta = risposta.equals("Stifle") && !g.getStack().isEmpty() && g.getStack().peekAbility().isSpell();
                final Card c = aspetta ? null : trova(g.getStack().isEmpty() ? "Ornithopter" : risposta);
                if (c != null && c.isInZone(ZoneType.Hand)) {
                    manda("carta", c.getId());
                    return;
                }
            }
            manda("ok", -1);
        } catch (final RuntimeException e) {
            e.printStackTrace(); // la prova finisce per tempo scaduto e lo mostra
        }
    }

    private void manda(final String azione, final int id) {
        comandi.ricevi(PilotaProva.messaggio("comando", PilotaProva.comando(azione, id)));
    }

    private static Player io(final Game g) {
        return g.getPlayers().stream().filter(p -> !p.getController().isAI()).findFirst().orElseThrow();
    }

    private void prepara(final Game g) {
        final Player io = io(g);
        final List<String> inCampo = risposta.equals("Stifle") ? List.of("Island", "Soul Warden") : List.of("Island", "Island");
        for (final String nome : List.of(inCampo.get(0), inCampo.get(1), "Ornithopter", risposta)) {
            StaticData.instance().attemptToLoadCard(nome);
            final Card c = Card.fromPaperCard(FModel.getMagicDb().getCommonCards().getCard(nome), io);
            c.setGameTimestamp(g.getNextTimestamp());
            if (inCampo.contains(nome)) {
                g.getAction().moveToPlay(c, null, null);
            } else {
                g.getAction().moveToHand(c, null);
            }
        }
    }

    private Card trova(final String nome) {
        final Game g = match.getGame();
        return g == null ? null : g.getCardsInGame().stream().filter(c -> c.getName().equals(nome)).findFirst().orElse(null);
    }

    private ZoneType dove(final String nome) {
        final Card c = trova(nome);
        return c == null || c.getZone() == null ? null : c.getZone().getZoneType();
    }
}
