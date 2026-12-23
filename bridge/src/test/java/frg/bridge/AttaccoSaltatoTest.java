package frg.bridge;

import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import forge.StaticData;
import forge.deck.Deck;
import forge.game.Game;
import forge.game.GameRules;
import forge.game.ability.AbilityUtils;
import forge.game.card.Card;
import forge.game.player.Player;
import forge.game.player.RegisteredPlayer;
import forge.game.spellability.SpellAbility;
import forge.game.zone.ZoneType;
import forge.gamemodes.match.HostedMatch;
import forge.item.IPaperCard;
import forge.model.FModel;
import forge.player.GamePlayerUtil;
import forge.player.LobbyPlayerHuman;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

import java.util.List;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Registro del beta tester, 20/12/2026: Blor the Impervious non poteva attaccare per il segnalino di Promise of Loyalty e
 * il gioco non diceva perché. In una partita vera: il ponte nomina la carta che ferma la creatura, e tace quando la
 * spiegazione è un'altra (tappata, appena entrata) o quando puoi attaccare.
 */
class AttaccoSaltatoTest {

    @Test
    @Timeout(180)
    void diceQualeCartaFermaLaCreatura() throws Exception {
        Ponte.preparaForge();
        final AtomicReference<ComandiClient> comandi = new AtomicReference<>();
        final AtomicReference<GuiPonte> guiRef = new AtomicReference<>();
        final CountDownLatch primaPriorita = new CountDownLatch(1);
        final AtomicReference<JsonObject> ultimiPulsanti = new AtomicReference<>();
        final JsonRemote remote = new JsonRemote(testo -> {
            final JsonObject m = JsonParser.parseString(testo).getAsJsonObject();
            final String tipo = m.get("tipo").getAsString();
            final JsonObject d = m.has("dati") && m.get("dati").isJsonObject() ? m.getAsJsonObject("dati") : new JsonObject();
            if (tipo.equals("richiesta")) {
                rispondi(comandi.get(), "risposta", "richiesta", d.get("richiesta").getAsInt());
                return;
            }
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
            if (d.get("testo").getAsString().startsWith("Priorità")) {
                primaPriorita.countDown();
                return; // si ferma qui: il test prepara il campo e calcola
            }
            rispondi(comandi.get(), "comando", "ok", 0);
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
        final AtomicReference<JsonObject> libera = new AtomicReference<>();
        final AtomicReference<JsonObject> promessa = new AtomicReference<>();
        final AtomicReference<JsonObject> due = new AtomicReference<>();
        final AtomicReference<JsonObject> conMuro = new AtomicReference<>();
        final AtomicReference<JsonObject> tappata = new AtomicReference<>();
        final AtomicReference<JsonObject> appenaEntrata = new AtomicReference<>();
        final AtomicReference<Integer> orso = new AtomicReference<>();
        final AtomicReference<Throwable> errore = new AtomicReference<>();
        final CountDownLatch calcolati = new CountDownLatch(1);
        final Player avversario = game.getPlayers().stream().filter(p -> p != io).findFirst().orElseThrow();
        game.getAction().invoke(() -> {
            try {
                for (final Card c : io.getCreaturesInPlay()) {
                    game.getAction().exile(c, null, null);
                }
                final Card creatura = metti(io, "Grizzly Bears");
                orso.set(creatura.getId());
                creatura.setSickness(true);
                appenaEntrata.set(AttaccoSaltato.calcola(io));
                creatura.setSickness(false);
                libera.set(AttaccoSaltato.calcola(io));
                // La magia vera, lanciata dall'avversario: mette il segnalino e crea l'effetto che ferma la creatura
                final Card magia = Card.fromPaperCard(carta("Promise of Loyalty"), avversario);
                final SpellAbility sa = magia.getFirstSpellAbility();
                sa.setActivatingPlayer(avversario);
                AbilityUtils.resolve(sa);
                game.getAction().checkStaticAbilities();
                promessa.set(AttaccoSaltato.calcola(io));
                final Card muro = metti(io, "Wall of Omens");
                muro.setSickness(false);
                conMuro.set(AttaccoSaltato.calcola(io));
                final Card goblin = metti(io, "Bloodcrazed Goblin");
                goblin.setSickness(false);
                due.set(AttaccoSaltato.calcola(io));
                creatura.setTapped(true);
                goblin.setTapped(true);
                tappata.set(AttaccoSaltato.calcola(io));
            } catch (final Throwable t) {
                errore.set(t);
            } finally {
                calcolati.countDown();
            }
        });
        assertTrue(calcolati.await(30, TimeUnit.SECONDS), "i calcoli nel filo di gioco non sono finiti");
        assertNull(errore.get(), () -> "errore nel filo di gioco: " + errore.get());
        assertNull(appenaEntrata.get(), "appena entrata: lo spiega già il client");
        assertNull(libera.get(), "può attaccare: niente da spiegare");
        assertNotNull(promessa.get(), "il segnalino di Promise of Loyalty ferma la creatura");
        assertEquals(orso.get(), promessa.get().get("carta").getAsInt());
        assertEquals(0, promessa.get().get("altre").getAsInt());
        assertEquals(avversario.getId(), promessa.get().get("avversario").getAsInt());
        assertEquals("[\"Promise of Loyalty\"]", promessa.get().get("cause").toString());
        assertEquals(0, conMuro.get().get("altre").getAsInt(), "un muro con Defender non attacca mai: non si conta");
        assertEquals(orso.get(), due.get().get("carta").getAsInt(), "a pari forza si nomina la prima");
        assertEquals(1, due.get().get("altre").getAsInt());
        assertNull(tappata.get(), "tutte tappate, resta solo il muro: niente da spiegare");
        rispondi(comandi.get(), "comando", "abbandona", 0);
    }

    private static IPaperCard carta(final String nome) {
        IPaperCard carta = FModel.getMagicDb().getCommonCards().getCard(nome);
        if (carta == null) {
            StaticData.instance().attemptToLoadCard(nome);
            carta = FModel.getMagicDb().getCommonCards().getCard(nome);
        }
        return carta;
    }

    private static Card metti(final Player p, final String nome) {
        final Card c = Card.fromPaperCard(carta(nome), p);
        c.setGameTimestamp(p.getGame().getNextTimestamp());
        p.getGame().getAction().moveToPlay(c, null, null);
        return p.getGame().getCardState(c);
    }

    /** Un messaggio del client: «comando» con l'azione, o «risposta» con la prima voce. */
    private static void rispondi(final ComandiClient comandi, final String tipo, final String chiave, final int numero) {
        final JsonObject c = new JsonObject();
        c.addProperty("v", JsonRemote.VERSIONE_PROTOCOLLO);
        c.addProperty("tipo", tipo);
        final JsonObject a = new JsonObject();
        if (tipo.equals("risposta")) {
            a.addProperty("richiesta", numero);
            final com.google.gson.JsonArray scelte = new com.google.gson.JsonArray();
            scelte.add(0);
            a.add("scelte", scelte);
        } else {
            a.addProperty("azione", chiave);
        }
        c.add("dati", a);
        new Thread(() -> comandi.ricevi(c.toString())).start();
    }
}
