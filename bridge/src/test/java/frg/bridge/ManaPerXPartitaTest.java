package frg.bridge;

import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import forge.StaticData;
import forge.deck.Deck;
import forge.game.Game;
import forge.game.GameRules;
import forge.game.ability.AbilityFactory;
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
 * Prova a 4 di Dani del 13/12/2026: Leyline Tyrant muore, Forge chiede «quanto {R} vuoi pagare» con i numeri da 0 in
 * su e non dice quanto mana rosso hai. In una partita vera, con tre Mountain stappate e un'isola: l'abilità di
 * Leyline Tyrant che chiede X si riconosce, il rosso che puoi pagare è 3 (l'isola non conta), il mana qualunque 4.
 */
class ManaPerXPartitaTest {

    @Test
    @Timeout(180)
    void laSceltaDiXDiceQuantoRossoPuoiPagare() throws Exception {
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
        final AtomicReference<JsonObject> rosso = new AtomicReference<>();
        final AtomicReference<JsonObject> qualunque = new AtomicReference<>();
        final AtomicReference<SpellAbility> annuncio = new AtomicReference<>();
        final AtomicReference<JsonObject> magmaquake = new AtomicReference<>();
        final CountDownLatch calcolati = new CountDownLatch(1);
        game.getAction().invoke(() -> {
            // Via le terre e gli artefatti già in campo: contano solo quelli messi qui
            for (final Card c : io.getCardsIn(ZoneType.Battlefield)) {
                if (c.isLand() || c.isArtifact()) {
                    game.getAction().exile(c, null, null);
                }
            }
            for (int i = 0; i < 3; i++) {
                metti(io, "Mountain");
            }
            metti(io, "Island");
            final Card tiranno = metti(io, "Leyline Tyrant");
            // L'abilità che l'innescata «quando muore» fa giocare: è lei che chiede X, con XColor R
            final SpellAbility sa = AbilityFactory.getAbility(tiranno.getSVar("TrigImmediateTrig"), tiranno);
            annuncio.set(ManaPerX.abilitaConX(sa, "any amount of red mana to pay"));
            if (annuncio.get() != null) {
                rosso.set(ManaPerX.calcola(io, annuncio.get(), "any amount of red mana to pay"));
            }
            qualunque.set(ManaPerX.calcola(io, null, "X"));
            // Prova sulla 0.7.0-alpha.18: Magmaquake {X}{R}{R} con 3 Mountain, un'isola e Haven of the Spirit Dragon
            // (il suo mana colorato vale solo per i draghi, {C} per tutto). Forge chiede X con la carta già nella zona
            // Pila ma non ancora nella pila: il massimo è 5 fonti meno {R}{R} = 3, non 5.
            metti(io, "Haven of the Spirit Dragon");
            final Card magma = Card.fromPaperCard(FModel.getMagicDb().getCommonCards().getCard("Magmaquake"), io);
            magma.setGameTimestamp(game.getNextTimestamp());
            game.getAction().moveToHand(magma, null);
            final Card inLancio = game.getAction().moveToStack(magma, null);
            final SpellAbility magia = ManaPerX.magiaInLancio(io, ManaPerX.cartaDellAnnuncio(
                    forge.util.Localizer.getInstance().getMessage("lblChooseAnnounceForCard", "X", inLancio.getTranslatedName())));
            if (magia != null) {
                magmaquake.set(ManaPerX.calcolaMagia(io, magia));
            }
            game.getAction().exile(inLancio, null, null);
            calcolati.countDown();
        });
        // Tutti i calcoli, non solo i primi: su un computer carico il controllo su Magmaquake arrivava prima del suo calcolo
        assertTrue(calcolati.await(30, TimeUnit.SECONDS), "i calcoli nel filo di gioco non sono finiti");
        assertNotNull(annuncio.get(), "l'abilità di Leyline Tyrant che chiede X non è stata riconosciuta");
        assertNull(ManaPerX.abilitaConX(annuncio.get(), "X"), "un altro annuncio non è questa abilità");
        assertNotNull(rosso.get());
        assertEquals("R", rosso.get().get("colore").getAsString(), rosso.get().toString());
        assertEquals(3, rosso.get().get("puoi").getAsInt(), "tre Mountain, l'isola non conta: " + rosso.get());
        assertTrue(rosso.get().get("effetto").getAsString().contains("Leyline Tyrant deals that much damage"), rosso.get().toString());
        assertNotNull(qualunque.get());
        assertEquals("", qualunque.get().get("colore").getAsString());
        assertEquals(4, qualunque.get().get("puoi").getAsInt(), "X di una magia: tutto il mana, isola compresa: " + qualunque.get());
        assertNotNull(magmaquake.get(), "la magia Magmaquake in lancio non è stata trovata nella zona Pila");
        assertEquals(3, magmaquake.get().get("puoi").getAsInt(),
                "5 fonti (3 Mountain, isola, Haven solo {C}) meno {R}{R}: " + magmaquake.get());
        assertEquals("{R}{R}", magmaquake.get().get("fisso").getAsString());
        rispondi(comandi.get(), "comando", "abbandona", 0);
    }

    private static Card metti(final Player p, final String nome) {
        IPaperCard carta = FModel.getMagicDb().getCommonCards().getCard(nome);
        if (carta == null) {
            StaticData.instance().attemptToLoadCard(nome);
            carta = FModel.getMagicDb().getCommonCards().getCard(nome);
        }
        final Card c = Card.fromPaperCard(carta, p);
        c.setGameTimestamp(p.getGame().getNextTimestamp());
        p.getGame().getAction().moveToPlay(c, null, null);
        return c;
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
