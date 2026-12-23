package frg.bridge;

import com.google.gson.JsonObject;
import forge.StaticData;
import forge.deck.Deck;
import forge.game.Game;
import forge.game.GameRules;
import forge.game.ability.AbilityKey;
import forge.game.card.Card;
import forge.game.player.Player;
import forge.game.player.RegisteredPlayer;
import forge.game.zone.ZoneType;
import forge.gamemodes.match.HostedMatch;
import forge.gui.interfaces.IGuiGame;
import forge.item.IPaperCard;
import forge.model.FModel;
import forge.player.LobbyPlayerHuman;
import forge.util.MyRandom;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Random;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Fase 9, il rischio più grave: mostrare a una persona le carte nascoste dell'altra. Due persone finte giocano una
 * partita Commander vera, ognuna con la sua interfaccia e il suo filtro; la {@link SpiaFughe} confronta ogni messaggio
 * con la partita di Forge. I mazzi sono scelti apposta: tutti e due pieni di creature a faccia in giù.
 */
class FugheFraPersoneTest {

    private static final class Posto {
        GuiPonte gui;
        ComandiClient comandi;
        PilotaProva pilota;
        SpiaFughe spia;
        RegisteredPlayer registrato;
    }

    private static List<Posto> tavolo(final HostedMatch match, final Deck... mazzi) {
        final List<Posto> posti = new ArrayList<>();
        for (int i = 0; i < mazzi.length; i++) {
            final Posto p = new Posto();
            final List<Deck> altri = new ArrayList<>(List.of(mazzi));
            altri.remove(i);
            p.spia = new SpiaFughe(match::getGame, () -> p.gui == null || p.gui.getIo() == null ? -1 : p.gui.getIo().getId(),
                    mazzi[i], altri);
            p.pilota = new PilotaProva(testo -> p.comandi.ricevi(testo));
            final JsonRemote remote = new JsonRemote(testo -> {
                p.spia.controlla(testo);
                p.pilota.ricevi(testo);
            });
            p.gui = new GuiPonte(remote, match::getGame);
            p.comandi = new ComandiClient(p.gui, remote.getRichieste());
            p.registrato = RegisteredPlayer.forCommander(mazzi[i]);
            p.registrato.setPlayer(new LobbyPlayerHuman("Giocatore " + (i + 1)));
            posti.add(p);
        }
        return posti;
    }

    private static void apri(final HostedMatch match, final List<Posto> posti, final long seme) {
        MyRandom.setRandom(new Random(seme));
        final GameRules r = Ponte.regoleCommander();
        r.setWarnAboutAICards(false);
        final Map<RegisteredPlayer, IGuiGame> interfacce = new LinkedHashMap<>();
        posti.forEach(p -> interfacce.put(p.registrato, p.gui));
        match.startMatch(r, null, new ArrayList<>(interfacce.keySet()), interfacce, null);
    }

    @Test
    @Timeout(value = 6, unit = TimeUnit.MINUTES)
    void nessunMessaggioDiceLeCarteDellAltro() throws Exception {
        Ponte.preparaForge();
        final HostedMatch match = new HostedMatch();
        final List<Posto> posti = tavolo(match, Ponte.caricaMazzo("Faceless Menace [C19] [2019]"),
                Ponte.caricaMazzo("Deadly Disguise [MKC] [2024]"));
        apri(match, posti, 7);
        final Game partita = match.getGame();
        int coperteViste = 0;
        final long fine = System.currentTimeMillis() + 150_000;
        while (System.currentTimeMillis() < fine && !partita.isGameOver() && partita.getPhaseHandler().getTurn() < 24) {
            Thread.sleep(100);
            for (final Posto p : posti) {
                synchronized (p.pilota) {
                    coperteViste = Math.max(coperteViste, (int) p.pilota.oggetti.entrySet().stream()
                            .filter(e -> e.getKey().startsWith("carta:")).map(Map.Entry::getValue)
                            .filter(c -> vero(c, "Facedown") && "Battlefield".equals(testo(c, "Zone"))
                                    && c.get("Controller").getAsInt() != p.pilota.io).count());
                }
            }
        }
        System.out.println("[test] turno " + partita.getPhaseHandler().getTurn() + ", carte coperte dell'altro viste insieme "
                + coperteViste);
        for (final Posto p : posti) {
            System.out.println("[test] messaggi " + p.spia.messaggi + ", carte dell'altro viste " + p.spia.carteViste
                    + ", ancora segrete " + p.spia.quantiSegreti() + ", giocate " + p.pilota.carteGiocate
                    + ", attacchi " + p.pilota.attacchi + " " + p.pilota.perTipo);
            p.spia.fughe.forEach(f -> System.out.println("[test] FUGA " + f));
        }
        posti.get(0).comandi.ricevi(PilotaProva.messaggio("comando", PilotaProva.comando("abbandona", -1)));
        for (final Posto p : posti) {
            p.pilota.chiudi();
            assertEquals(List.of(), p.spia.fughe, "carte nascoste arrivate all'altra persona");
            assertTrue(p.spia.carteViste > 5, "la spia ha visto comparire carte dell'altro: il filtro non copre tutto");
            assertTrue(p.spia.quantiSegreti() > 20, "restano carte segrete da difendere");
        }
        assertTrue(coperteViste > 0, "in partita c'è stata almeno una creatura a faccia in giù");
    }

    /**
     * I casi in cui Forge sa una cosa e la scrive in un posto dove la vedrebbero tutti: una carta manifestata dal
     * grimorio, una esiliata a faccia in giù da un effetto che se la ricorda, una creatura scoperta che viene girata,
     * una carta del campo che torna in mano.
     */
    @Test
    @Timeout(value = 4, unit = TimeUnit.MINUTES)
    void unaCartaCopertaEUnDorsoPerGliAltriEUnaCartaPerChiLaControlla() throws Exception {
        Ponte.preparaForge();
        final HostedMatch match = new HostedMatch();
        final List<Posto> posti = tavolo(match, Ponte.caricaMazzo("Arm for Battle [CMR] [2020]"),
                Ponte.caricaMazzo("Draconic Domination [C17] [2017]"));
        final Posto a = posti.get(0);
        final Posto b = posti.get(1);
        apri(match, posti, 11);
        final Game partita = match.getGame();
        attendi("il secondo turno", 60, () -> partita.getPhaseHandler().getTurn() >= 2);
        posti.forEach(p -> p.pilota.fermo = true);
        Thread.sleep(500); // i piloti sono fermi: Forge aspetta, il tavolo non cambia
        final Player pb = partita.getRegisteredPlayers().get(1);
        final AtomicReference<Card[]> fatte = new AtomicReference<>();
        partita.getAction().invoke(() -> {
            final Card manifestata = pb.getZone(ZoneType.Library).get(0).manifest(pb, null, AbilityKey.newMap());
            // Una carta del grimorio esiliata a faccia in giù, ricordata da una carta scoperta sul campo
            final Card fonte = metti(pb, "Spinerock Knoll");
            Card nascosta = pb.getZone(ZoneType.Library).get(0);
            nascosta.turnFaceDown(true);
            nascosta = partita.getAction().exile(nascosta, null, null);
            nascosta.turnFaceDown(true);
            fonte.addRemembered(nascosta);
            final Card girata = metti(pb, "Shivan Dragon");
            girata.turnFaceDown(true);
            girata.updateStateForView();
            final Card tornata = metti(pb, "Serra Angel");
            partita.getAction().moveToHand(tornata, null);
            fatte.set(new Card[] {manifestata, nascosta, girata});
        });
        attendi("le carte coperte", 20, () -> fatte.get() != null);
        posti.forEach(p -> p.pilota.riprendi());
        final int turno = partita.getPhaseHandler().getTurn();
        attendi("altri due turni", 90, () -> partita.getPhaseHandler().getTurn() >= turno + 2 || partita.isGameOver());
        for (final Posto p : posti) {
            p.pilota.fermo = true;
            p.spia.fughe.forEach(f -> System.out.println("[test] FUGA " + f));
            assertEquals(List.of(), p.spia.fughe, "carte nascoste arrivate all'altra persona");
        }
        for (final int i : new int[] {0, 2}) {
            final Card c = fatte.get()[i];
            final String vero = c.getPaperCard().getName();
            final JsonObject perA = a.pilota.oggetti.get("carta:" + c.getId());
            assertNotNull(perA, "l'altro vede che sul campo c'è qualcosa");
            assertFalse(perA.has("Nascosta"), "sul campo è una creatura, non una carta in mano: " + perA);
            assertTrue(vero(perA, "Facedown"), perA.toString());
            assertNull(perA.get("AlternateState"), "la faccia vera non si nomina nemmeno: " + perA);
            final JsonObject faccia = a.pilota.oggetti.get("statoCarta:" + (c.getId() * 16 + 1));
            assertNotNull(faccia, "la 2/2 coperta arriva");
            assertEquals(2, faccia.get("Power").getAsInt());
            assertNull(a.pilota.oggetti.get("statoCarta:" + c.getId() * 16), "lo stato vero di " + vero);
            final JsonObject perB = b.pilota.oggetti.get("statoCarta:" + c.getId() * 16);
            assertNotNull(perB, "chi la controlla sa che carta è");
            assertEquals(vero, testo(perB, "Name"));
        }
        final JsonObject inEsilio = a.pilota.oggetti.get("carta:" + fatte.get()[1].getId());
        assertTrue(inEsilio.has("Nascosta"), "in esilio a faccia in giù è solo un dorso: " + inEsilio);
        a.comandi.ricevi(PilotaProva.messaggio("comando", PilotaProva.comando("abbandona", -1)));
        posti.forEach(p -> p.pilota.chiudi());
    }

    private static void attendi(final String cosa, final int secondi, final java.util.function.BooleanSupplier vero)
            throws InterruptedException {
        final long fine = System.currentTimeMillis() + secondi * 1000L;
        while (!vero.getAsBoolean()) {
            assertTrue(System.currentTimeMillis() < fine, "mai arrivato: " + cosa);
            Thread.sleep(50);
        }
    }

    private static Card metti(final Player p, final String nome) {
        IPaperCard carta = FModel.getMagicDb().getCommonCards().getCard(nome);
        if (carta == null) {
            StaticData.instance().attemptToLoadCard(nome);
            carta = FModel.getMagicDb().getCommonCards().getCard(nome);
        }
        final Card c = Card.fromPaperCard(carta, p);
        c.setGameTimestamp(p.getGame().getNextTimestamp());
        return p.getGame().getAction().moveToPlay(c, null, null);
    }

    private static boolean vero(final JsonObject o, final String k) {
        return o.has(k) && !o.get(k).isJsonNull() && o.get(k).getAsBoolean();
    }

    private static String testo(final JsonObject o, final String k) {
        return o.has(k) && !o.get(k).isJsonNull() ? o.get(k).getAsString() : null;
    }
}
