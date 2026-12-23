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
 * Prova di Dani sulla 0.7.0-alpha.20 (15/12/2026): Spinerock Knoll attivata senza che un avversario avesse subito 7
 * danni (pagando non succede nulla) e «Annulla» che nel pagamento facoltativo di Hellkite Charger voleva dire «non
 * pago». In una partita vera: l'abilità di Spinerock Knoll senza danni ha la condizione non soddisfatta; con 7 danni
 * a un avversario sì; una magia in lancio è «magia»; un testo che non chiede mana non è un pagamento.
 *
 * (Leyline, sotto, è il commento della prova da cui questa è copiata: ManaPerXPartitaTest.)
 * Prova a 4 di Dani del 13/12/2026: Leyline Tyrant muore, Forge chiede «quanto {R} vuoi pagare» con i numeri da 0 in
 * su e non dice quanto mana rosso hai. In una partita vera, con tre Mountain stappate e un'isola: l'abilità di
 * Leyline Tyrant che chiede X si riconosce, il rosso che puoi pagare è 3 (l'isola non conta), il mana qualunque 4.
 */
class PagamentoPartitaTest {

    @Test
    @Timeout(180)
    void ilPagamentoDiceCheCosaStaiPagando() throws Exception {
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
        final AtomicReference<JsonObject> senzaDanni = new AtomicReference<>();
        final AtomicReference<JsonObject> conDanni = new AtomicReference<>();
        final AtomicReference<JsonObject> magia = new AtomicReference<>();
        final AtomicReference<JsonObject> nonPagamento = new AtomicReference<>();
        final AtomicReference<String> annullaMagia = new AtomicReference<>();
        final AtomicReference<String> annullaFuori = new AtomicReference<>("mai calcolato");
        final String paga = forge.util.Localizer.getInstance().getMessage("lblPayManaCost");
        game.getAction().invoke(() -> {
            final Card knoll = metti(io, "Spinerock Knoll");
            SpellAbility gioca = null;
            for (final SpellAbility sa : knoll.getSpellAbilities()) {
                if (sa.toString().contains("7 or more damage")) {
                    gioca = sa;
                }
            }
            assertNotNull(gioca, "abilità «gioca la carta esiliata» di Spinerock Knoll non trovata");
            gioca.setActivatingPlayer(io);
            // Il testo come lo scrive Forge (InputPayManaOfCostPayment.getMessage per un'abilità)
            final String testo = knoll + " - " + gioca + "\n\n" + paga + " {R}";
            senzaDanni.set(Pagamento.calcola(game, testo, knoll.getId()));
            final Player avversario = io.getOpponents().get(0);
            avversario.receiveDamage(org.apache.commons.lang3.tuple.Pair.of(7, false));
            conDanni.set(Pagamento.calcola(game, testo, knoll.getId()));
            final Card bolt = Card.fromPaperCard(FModel.getMagicDb().getCommonCards().getCard("Lightning Bolt"), io);
            bolt.setGameTimestamp(game.getNextTimestamp());
            game.getAction().moveToHand(bolt, null);
            final Card inLancio = game.getAction().moveToStack(bolt, null);
            annullaMagia.set(Pagamento.annullare(game, inLancio.getId()));
            annullaFuori.set(Pagamento.annullare(game, knoll.getId()));
            magia.set(Pagamento.calcola(game, "Lightning Bolt\n\n" + paga + " {R}", inLancio.getId()));
            nonPagamento.set(Pagamento.calcola(game, "Priorità: Giocatore", knoll.getId()));
            game.getAction().exile(inLancio, null, null);
        });
        final long fine = System.currentTimeMillis() + 30_000;
        while (magia.get() == null && System.currentTimeMillis() < fine) {
            Thread.sleep(100);
        }
        assertNotNull(senzaDanni.get());
        assertEquals("abilita", senzaDanni.get().get("tipo").getAsString(), senzaDanni.get().toString());
        assertTrue(senzaDanni.get().has("condizione") && senzaDanni.get().get("condizione").getAsString().contains("7 or more damage"),
                "senza danni la condizione di Spinerock Knoll non è soddisfatta: " + senzaDanni.get());
        assertNotNull(conDanni.get());
        assertEquals("abilita", conDanni.get().get("tipo").getAsString());
        assertTrue(!conDanni.get().has("condizione"), "con 7 danni a un avversario la condizione c'è: " + conDanni.get());
        assertNotNull(magia.get());
        assertEquals("magia", magia.get().get("tipo").getAsString(), magia.get().toString());
        assertNull(nonPagamento.get(), "un prompt di priorità non è un pagamento");
        // Prova del 23/12/2026: «Annulla» in una scelta di carte dice che cosa fa solo quando lo si sa
        assertEquals("magia", annullaMagia.get());
        assertNull(annullaFuori.get(), "fuori da un lancio e da una risoluzione resta la scritta di Forge");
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
