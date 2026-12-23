package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import forge.StaticData;
import forge.deck.Deck;
import forge.game.Game;
import forge.game.GameRules;
import forge.game.ability.AbilityUtils;
import forge.game.card.Card;
import forge.game.phase.PhaseHandler;
import forge.game.phase.PhaseType;
import forge.game.player.Player;
import forge.game.player.RegisteredPlayer;
import forge.game.spellability.SpellAbility;
import forge.game.trigger.Trigger;
import forge.game.zone.ZoneType;
import forge.gamemodes.match.HostedMatch;
import forge.item.IPaperCard;
import forge.model.FModel;
import forge.player.GamePlayerUtil;
import forge.player.LobbyPlayerHuman;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Partita del responsabile, 23/12/2026: Dragonhawk ha esiliato due carte giocabili e non se n'è accorto. In una partita
 * vera: il ponte elenca le carte che puoi giocare dall'esilio e fino a quando, come dice la carta che dà il permesso.
 */
class DallEsilioTest {

    @Test
    @Timeout(180)
    void diceQualiCarteGiochiDallEsilioEFinoAQuando() throws Exception {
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
        final Player avversario = game.getPlayers().stream().filter(p -> p != io).findFirst().orElseThrow();
        final Map<String, JsonArray> visti = new LinkedHashMap<>();
        final AtomicReference<Throwable> errore = new AtomicReference<>();
        final CountDownLatch calcolati = new CountDownLatch(1);
        game.getAction().invoke(() -> {
            try {
                final PhaseHandler fase = game.getPhaseHandler();
                fase.devModeSet(PhaseType.MAIN1, io, 5);
                svuotaEsilio(io);
                game.getAction().exile(io.getCardsIn(ZoneType.Library).get(0), null, null);
                visti.put("senza permesso", DallEsilio.calcola(io));

                svuotaEsilio(io);
                final Card drago = metti(io, "Dragonhawk, Fate's Tempest");
                final Trigger entra = drago.getTriggers().get(0);
                final SpellAbility innesco = entra.ensureAbility();
                innesco.setActivatingPlayer(io);
                AbilityUtils.resolve(innesco);
                game.getAction().checkStaticAbilities();
                visti.put("Dragonhawk", DallEsilio.calcola(io));
                visti.put("Dragonhawk, avversario", DallEsilio.calcola(avversario));
                fase.devModeSet(PhaseType.UPKEEP, avversario, 6);
                visti.put("Dragonhawk nel turno dell'avversario", DallEsilio.calcola(io));

                fase.devModeSet(PhaseType.MAIN1, io, 7);
                svuotaEsilio(io);
                risolvi(io, "Reckless Impulse");
                visti.put("Reckless Impulse", DallEsilio.calcola(io));
                fase.devModeSet(PhaseType.UPKEEP, avversario, 8);
                visti.put("Reckless Impulse, turno dell'avversario", DallEsilio.calcola(io));
                fase.devModeSet(PhaseType.MAIN1, io, 9);
                visti.put("Reckless Impulse, turno dopo", DallEsilio.calcola(io));

                svuotaEsilio(io);
                risolvi(io, "Act on Impulse");
                visti.put("Act on Impulse", DallEsilio.calcola(io));

                svuotaEsilio(io);
                final Card predetta = game.getAction().exile(io.getCardsIn(ZoneType.Library).get(0), null, null);
                predetta.setForetold(true);
                visti.put("predetta", DallEsilio.calcola(io));
                visti.put("predetta, avversario", DallEsilio.calcola(avversario));
            } catch (final Throwable t) {
                errore.set(t);
            } finally {
                calcolati.countDown();
            }
        });
        assertTrue(calcolati.await(30, TimeUnit.SECONDS), "i calcoli nel filo di gioco non sono finiti");
        assertNull(errore.get(), () -> "errore nel filo di gioco: " + errore.get());
        assertEquals(List.of(), scadenze(visti.get("senza permesso")));
        assertEquals(List.of(DallEsilio.QUESTO_TURNO), scadenze(visti.get("Dragonhawk")), "fino alla tua prossima sottofase finale: è questo turno");
        assertEquals(List.of(), scadenze(visti.get("Dragonhawk, avversario")), "il permesso è solo tuo");
        assertEquals(List.of(DallEsilio.ANCHE_PROSSIMO_TURNO), scadenze(visti.get("Dragonhawk nel turno dell'avversario")));
        final String anche = DallEsilio.ANCHE_PROSSIMO_TURNO;
        assertEquals(List.of(anche, anche), scadenze(visti.get("Reckless Impulse")));
        assertEquals(List.of(anche, anche), scadenze(visti.get("Reckless Impulse, turno dell'avversario")));
        assertEquals(List.of(DallEsilio.QUESTO_TURNO, DallEsilio.QUESTO_TURNO), scadenze(visti.get("Reckless Impulse, turno dopo")),
                "arrivato il turno dopo, resta solo quello");
        assertEquals(3, visti.get("Act on Impulse").size());
        assertEquals(DallEsilio.QUESTO_TURNO, scadenze(visti.get("Act on Impulse")).get(0));
        assertEquals(List.of(DallEsilio.SENZA_SCADENZA), scadenze(visti.get("predetta")));
        assertEquals(List.of(), scadenze(visti.get("predetta, avversario")), "una carta predetta è di chi l'ha predetta");
        rispondi(comandi.get(), "comando", "abbandona", 0);
    }

    private static List<String> scadenze(final JsonArray giocabili) {
        final List<String> r = new ArrayList<>();
        giocabili.forEach(o -> r.add(o.getAsJsonObject().get("scadenza").getAsString()));
        return r;
    }

    private static void svuotaEsilio(final Player p) {
        for (final Card c : List.copyOf(p.getCardsIn(ZoneType.Exile))) {
            p.getGame().getAction().moveToGraveyard(c, null);
        }
    }

    private static void risolvi(final Player p, final String magia) {
        final SpellAbility sa = Card.fromPaperCard(carta(magia), p).getFirstSpellAbility();
        sa.setActivatingPlayer(p);
        AbilityUtils.resolve(sa);
        p.getGame().getAction().checkStaticAbilities();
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
            final JsonArray scelte = new JsonArray();
            scelte.add(0);
            a.add("scelte", scelte);
        } else {
            a.addProperty("azione", chiave);
        }
        c.add("dati", a);
        new Thread(() -> comandi.ricevi(c.toString())).start();
    }
}
