package frg.bridge;

import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import forge.deck.Deck;
import forge.game.Game;
import forge.game.GameRules;
import forge.game.GameType;
import forge.game.card.Card;
import forge.game.player.Player;
import forge.game.player.RegisteredPlayer;
import forge.game.zone.ZoneType;
import forge.gamemodes.match.HostedMatch;
import forge.player.GamePlayerUtil;
import forge.player.LobbyPlayerHuman;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

import java.util.List;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Seconda prova di Dani della Fase 7 (10/12/2026): il comandante morto restava nel cimitero senza la domanda
 * «zona di comando?». Con le regole Commander del ponte, il comandante distrutto fa arrivare al client la domanda
 * di Forge; il client risponde «Sì» e il comandante torna nella zona di comando.
 */
class ComandanteZonaComandoTest {

    @Test
    @Timeout(180)
    void laDomandaArrivaAlClient() throws Exception {
        Ponte.preparaForge();
        final AtomicReference<ComandiClient> comandi = new AtomicReference<>();
        final AtomicReference<GuiPonte> guiRef = new AtomicReference<>();
        final CountDownLatch primaPriorita = new CountDownLatch(1);
        final CountDownLatch domanda = new CountDownLatch(1);
        final AtomicBoolean ucciso = new AtomicBoolean();
        final AtomicReference<JsonObject> ultimiPulsanti = new AtomicReference<>();
        final JsonRemote remote = new JsonRemote(testo -> {
            final JsonObject m = JsonParser.parseString(testo).getAsJsonObject();
            final String tipo = m.get("tipo").getAsString();
            final JsonObject d = m.has("dati") && m.get("dati").isJsonObject() ? m.getAsJsonObject("dati") : new JsonObject();
            // Forge manda prima i pulsanti e poi il testo: si decide all'arrivo del testo
            if (tipo.equals("pulsanti")) {
                ultimiPulsanti.set(d);
                return;
            }
            final JsonObject pulsanti = ultimiPulsanti.get();
            if (!tipo.equals("prompt") || pulsanti == null || guiRef.get() == null || guiRef.get().getIo() == null
                    || pulsanti.get("giocatore").isJsonNull()
                    || pulsanti.get("giocatore").getAsInt() != guiRef.get().getIo().getId()
                    || !pulsanti.getAsJsonObject("ok").get("attivo").getAsBoolean()) {
                return;
            }
            final String p = d.get("testo").getAsString();
            if (ucciso.get() && p.contains("command zone")) {
                domanda.countDown();
            }
            if (p.startsWith("Priorità")) {
                primaPriorita.countDown();
                if (!ucciso.get()) {
                    return; // si ferma qui: il test distrugge il comandante
                }
            }
            // OK a tutto: tieni la mano, passa la priorità e, alla domanda, «Sì»
            final JsonObject c = new JsonObject();
            c.addProperty("v", JsonRemote.VERSIONE_PROTOCOLLO);
            c.addProperty("tipo", "comando");
            final JsonObject a = new JsonObject();
            a.addProperty("azione", "ok");
            c.add("dati", a);
            new Thread(() -> comandi.get().ricevi(c.toString())).start();
        });
        final HostedMatch match = new HostedMatch();
        final GuiPonte gui = new GuiPonte(remote, match::getGame);
        guiRef.set(gui);
        comandi.set(new ComandiClient(gui, remote.getRichieste()));
        final Deck du = Ponte.caricaMazzo("Arm for Battle [CMR] [2020]");
        final Deck di = Ponte.caricaMazzo("Arcane Maelstrom [C20] [2020]");
        final GameRules r = Ponte.regoleCommander();
        r.setWarnAboutAICards(false);
        final RegisteredPlayer umano = RegisteredPlayer.forCommander(du).setPlayer(new LobbyPlayerHuman("Giocatore"));
        final RegisteredPlayer ia = RegisteredPlayer.forCommander(di).setPlayer(GamePlayerUtil.createAiPlayer("IA"));
        match.startMatch(r, null, List.of(umano, ia), umano, gui);
        assertTrue(primaPriorita.await(90, TimeUnit.SECONDS), "nessuna priorità per il giocatore");
        final Game game = match.getGame();
        final Player io = game.getPlayers().stream().filter(p -> !p.getController().isAI()).findFirst().orElseThrow();
        final Card comandante = io.getCommanders().get(0);
        ucciso.set(true);
        game.getAction().invoke(() -> {
            game.getAction().moveToPlay(comandante, null, null);
            game.getAction().destroy(comandante, null, false, null);
            game.getAction().checkStateEffects(true);
        });
        assertTrue(domanda.await(30, TimeUnit.SECONDS), "la domanda sulla zona di comando non è arrivata al client");
        // Il client ha risposto «Sì»: il comandante torna nella zona di comando
        final long fine = System.currentTimeMillis() + 10_000;
        while (System.currentTimeMillis() < fine && !io.getCardsIn(ZoneType.Command).anyMatch(Card::isRealCommander)) {
            Thread.sleep(100);
        }
        assertTrue(io.getCardsIn(ZoneType.Command).anyMatch(Card::isRealCommander), "il comandante non è tornato nella zona di comando");
        // Fine: il giocatore abbandona, come quando il client si chiude
        comandi.get().ricevi("{\"v\":" + JsonRemote.VERSIONE_PROTOCOLLO + ",\"tipo\":\"comando\",\"dati\":{\"azione\":\"abbandona\"}}");
    }
}
