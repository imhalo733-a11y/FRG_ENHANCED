package frg.bridge;

import com.google.gson.Gson;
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
import forge.gui.GuiBase;
import forge.gui.interfaces.IGuiGame;
import forge.item.IPaperCard;
import forge.model.FModel;
import forge.player.LobbyPlayerHuman;
import forge.util.MyRandom;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Random;
import java.util.concurrent.CountDownLatch;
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
        /** Numeri come fra persone vere, ma con un caso che si ripete. */
        NumeriCarte numeri;
    }

    /** I posti della prova in corso: una prova fallita a metà non deve lasciare una partita accesa sotto quella dopo. */
    private static final List<Posto> APERTI = new ArrayList<>();

    @AfterEach
    void fermaIPiloti() {
        APERTI.forEach(p -> p.pilota.chiudi());
        APERTI.clear();
    }

    private static List<Posto> tavolo(final HostedMatch match, final Deck... mazzi) {
        final List<Posto> posti = new ArrayList<>();
        for (int i = 0; i < mazzi.length; i++) {
            final Posto p = new Posto();
            final List<Deck> altri = new ArrayList<>(List.of(mazzi));
            altri.remove(i);
            p.spia = new SpiaFughe(match::getGame, () -> p.gui == null || p.gui.getIo() == null ? -1 : p.gui.getIo().getId(),
                    mazzi[i], altri);
            p.numeri = new NumeriCarte(new Random(100 + i));
            p.pilota = new PilotaProva(testo -> p.comandi.ricevi(p.numeri.inArrivo(testo)));
            final JsonRemote remote = new JsonRemote(testo -> {
                p.spia.controlla(testo);
                p.pilota.ricevi(testo);
            }, p.numeri);
            p.gui = new GuiPonte(remote, match::getGame);
            p.comandi = new ComandiClient(p.gui, remote.getRichieste());
            p.registrato = RegisteredPlayer.forCommander(mazzi[i]);
            p.registrato.setPlayer(new LobbyPlayerHuman("Giocatore " + (i + 1)));
            posti.add(p);
            APERTI.add(p);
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
        // Vita alta: con 40 un pilota a volte moriva al turno 11, prima del controllo del turno 12 (CI del 23/12/2026)
        posti.forEach(p -> p.registrato.setStartingLife(400));
        apri(match, posti, 7);
        final Game partita = match.getGame();
        int coperteViste = 0;
        boolean numeriControllati = false;
        final long fine = System.currentTimeMillis() + 150_000;
        while (System.currentTimeMillis() < fine && !partita.isGameOver() && partita.getPhaseHandler().getTurn() < 24) {
            Thread.sleep(100);
            if (!numeriControllati && partita.getPhaseHandler().getTurn() >= 12) {
                numeriControllati = true;
                posti.forEach(p -> p.pilota.fermo = true);
                Thread.sleep(500); // Forge aspetta: il tavolo sta fermo
                for (final Posto p : posti) {
                    controllaNumeri(p, partita);
                }
                posti.forEach(p -> p.pilota.riprendi());
            }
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
        assertTrue(numeriControllati, "la partita è arrivata al turno 12");
        chiudi(posti, posti.get(0), partita);
        for (final Posto p : posti) {
            assertEquals(List.of(), p.spia.fughe, "carte nascoste arrivate all'altra persona");
            assertTrue(p.spia.carteViste > 2, "la spia ha visto comparire carte dell'altro: il filtro non copre tutto");
            assertTrue(p.spia.quantiSegreti() > 20, "restano carte segrete da difendere");
        }
        assertTrue(coperteViste > 0, "in partita c'è stata almeno una creatura a faccia in giù");
    }

    /**
     * I casi in cui Forge sa una cosa e la scrive in un posto dove la vedrebbero tutti: una carta manifestata dal
     * grimorio, una esiliata a faccia in giù da un effetto che se la ricorda, una creatura scoperta che viene girata,
     * una carta del campo che torna in mano, scoperta o a faccia in giù.
     */
    @Test
    @Timeout(value = 4, unit = TimeUnit.MINUTES)
    void unaCartaCopertaEUnDorsoPerGliAltriEUnaCartaPerChiLaControlla() throws Exception {
        Ponte.preparaForge();
        final HostedMatch match = new HostedMatch();
        final Deck mazzoA = Ponte.caricaMazzo("Arm for Battle [CMR] [2020]");
        final Deck mazzoB = Ponte.caricaMazzo("Draconic Domination [C17] [2017]");
        final List<Posto> posti = tavolo(match, mazzoA, mazzoB);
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
            Card nascosta = pb.getZone(ZoneType.Library).getCards().stream()
                    .filter(c -> a.spia.segreta(c.getName()))
                    .max(Comparator.comparing(c -> c.getName().contains("'"))).orElseThrow(); // meglio se con l'apostrofo
            nascosta.turnFaceDown(true);
            nascosta = partita.getAction().exile(nascosta, null, null);
            nascosta.turnFaceDown(true);
            fonte.addRemembered(nascosta);
            final Card girata = metti(pb, "Shivan Dragon");
            girata.turnFaceDown(true);
            girata.updateStateForView();
            final Card tornata = metti(pb, "Serra Angel");
            partita.getAction().moveToHand(tornata, null);
            final Card daRiprendere = pb.getZone(ZoneType.Library).getCards().stream()
                    .filter(c -> a.spia.segreta(c.getName())).findFirst().orElseThrow().manifest(pb, null, AbilityKey.newMap());
            fatte.set(new Card[] {manifestata, nascosta, girata, daRiprendere});
        });
        attendi("le carte coperte", 20, () -> fatte.get() != null);
        // Una carta coperta che lascia il campo si rivela a tutti (regola 708.9): segreta fino a quel momento, poi non più
        final Card ripresa = fatte.get()[3];
        final String nomeRipresa = ripresa.getPaperCard().getName();
        assertTrue(a.spia.segreta(nomeRipresa), "finché è coperta sul campo è un segreto: " + nomeRipresa);
        final int richieste = richieste(a);
        final CountDownLatch mostrata = new CountDownLatch(1);
        partita.getAction().invoke(() -> {
            partita.getAction().moveToHand(ripresa, null);
            mostrata.countDown(); // Forge aspetta l'OK dell'altro prima di arrivare qui
        });
        attendi("la spia che sa della carta uscita coperta: " + nomeRipresa, 20, () -> !a.spia.segreta(nomeRipresa));
        assertTrue(a.spia.segreta(fatte.get()[1].getPaperCard().getName()), "quella coperta in esilio resta un segreto");
        // Il ponte fa una domanda alla volta: se la pausa ha lasciato all'altro una domanda aperta, la carta arriva solo
        // dopo la sua risposta. Aspettarla con i piloti fermi bloccava la prova (CI del 23/12/2026)
        // Due turni senza giocare: con Swords to Plowshares un pilota esiliava la manifestata, che lasciando il campo si
        // scopre a tutti come da regole, e la prova la credeva una fuga (CI del 23/12/2026)
        posti.forEach(p -> p.pilota.passaSoltanto = true);
        posti.forEach(p -> p.pilota.riprendi());
        assertTrue(mostrata.await(20, TimeUnit.SECONDS), "Forge ha mostrato la carta e l'altro ha risposto");
        assertTrue(richieste(a) > richieste, "l'altro ha ricevuto la carta da guardare");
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
            final JsonObject perA = a.pilota.oggetti.get("carta:" + a.numeri.perClient(c.getId()));
            assertNotNull(perA, "l'altro vede che sul campo c'è qualcosa");
            assertFalse(perA.has("Nascosta"), "sul campo è una creatura, non una carta in mano: " + perA);
            assertTrue(vero(perA, "Facedown"), perA.toString());
            assertNull(perA.get("AlternateState"), "la faccia vera non si nomina nemmeno: " + perA);
            final JsonObject faccia = a.pilota.oggetti.get("statoCarta:" + (a.numeri.perClient(c.getId()) * 16 + 1));
            assertNotNull(faccia, "la 2/2 coperta arriva");
            assertEquals(2, faccia.get("Power").getAsInt());
            assertNull(a.pilota.oggetti.get("statoCarta:" + a.numeri.perClient(c.getId()) * 16), "lo stato vero di " + vero);
            final JsonObject perB = b.pilota.oggetti.get("statoCarta:" + b.numeri.perClient(c.getId()) * 16);
            assertNotNull(perB, "chi la controlla sa che carta è");
            assertEquals(vero, testo(perB, "Name"));
        }
        final JsonObject inEsilio = a.pilota.oggetti.get("carta:" + a.numeri.perClient(fatte.get()[1].getId()));
        assertTrue(inEsilio.has("Nascosta"), "in esilio a faccia in giù è solo un dorso: " + inEsilio);
        // La carta esiliata coperta è un segreto finché si gioca; quando qualcuno perde, Forge la mostra a tutti
        // (scritta con Gson come i messaggi veri: gli apostrofi dei nomi viaggiano codificati)
        final JsonObject domanda = new JsonObject();
        domanda.addProperty("testo", fatte.get()[1].getPaperCard().getName());
        final JsonObject busta = new JsonObject();
        busta.addProperty("tipo", "richiesta");
        busta.add("dati", domanda);
        final String rivelata = new Gson().toJson(busta);
        assertEquals(1, fughe(match, a, mazzoA, mazzoB, rivelata).size(), "a partita in corso è una fuga");
        // Lascia chi ha le carte coperte: Forge le mostra all'altro da due thread insieme, e deve poter rispondere a tutti e due
        chiudi(posti, b, partita);
        fatte.get()[1].turnFaceDown(true); // com'era mentre Forge la mostrava: subito dopo la gira
        assertEquals(List.of(), fughe(match, a, mazzoA, mazzoB, rivelata), "a partita finita la vedono tutti");
    }

    private static int richieste(final Posto p) {
        synchronized (p.pilota) {
            return p.pilota.perTipo.getOrDefault("richiesta", 0);
        }
    }

    /** Che cosa direbbe la spia se a questa persona arrivasse adesso quel messaggio. */
    private static List<String> fughe(final HostedMatch match, final Posto p, final Deck suo, final Deck altro, final String messaggio) {
        final SpiaFughe spia = new SpiaFughe(match::getGame, () -> p.pilota.io, suo, List.of(altro));
        spia.controlla(messaggio);
        return spia.fughe;
    }

    /**
     * Uno abbandona e la partita si chiude. I piloti restano svegli fino in fondo: a fine partita Forge mostra le carte
     * a faccia in giù e aspetta che l'altro prema OK, tenendo fermo il thread dell'interfaccia anche per la prova dopo.
     */
    private static void chiudi(final List<Posto> posti, final Posto chi, final Game partita) throws InterruptedException {
        // Rispondono e basta: una carta cliccata mentre si chiude apre una domanda a cui nessuno risponde più,
        // e il thread dell'interfaccia resta fermo anche per la prova dopo
        for (final Posto p : posti) {
            synchronized (p.pilota) {
                p.pilota.passaSoltanto = true;
            }
        }
        posti.forEach(p -> p.pilota.riprendi());
        if (!partita.isGameOver()) {
            chi.comandi.ricevi(PilotaProva.messaggio("comando", PilotaProva.comando("abbandona", -1)));
        }
        attendi("la fine della partita", 20, partita::isGameOver);
        final CountDownLatch libero = new CountDownLatch(1);
        GuiBase.getInterface().invokeInEdtLater(libero::countDown);
        assertTrue(libero.await(20, TimeUnit.SECONDS), "il thread dell'interfaccia è libero per la prova dopo");
        posti.forEach(p -> p.pilota.chiudi());
    }

    /**
     * Un client truccato che conosce le liste dei mazzi e l'ordine con cui Forge numera le carte: per ogni carta vista
     * guarda se il numero è quello che si aspettava. Senza numeri rimescolati indovina sempre.
     */
    private static void controllaNumeri(final Posto p, final Game partita) {
        int viste = 0;
        int indovinate = 0;
        for (final Player g : partita.getRegisteredPlayers()) {
            for (final ZoneType z : List.of(ZoneType.Battlefield, ZoneType.Graveyard, ZoneType.Hand)) {
                for (final Card c : g.getZone(z).getCards(false)) {
                    if (c.isToken() || c.isCommander() || z == ZoneType.Hand && g.getId() != p.pilota.io) {
                        continue;
                    }
                    final int n = p.numeri.perClient(c.getId());
                    viste++;
                    indovinate += n == c.getId() ? 1 : 0;
                    final JsonObject stato = p.pilota.oggetti.get("statoCarta:" + n * 16);
                    if (z != ZoneType.Battlefield) { // sul campo può essere una copia, o a faccia in giù
                        assertNotNull(stato, "la carta " + c + " è arrivata con il numero " + n);
                        assertEquals(c.getView().getCurrentState().getName(), testo(stato, "Name"), "numero " + n + " di " + c);
                    }
                }
            }
        }
        System.out.println("[test] numeri indovinati " + indovinate + " su " + viste);
        assertTrue(viste > 15, "carte viste: " + viste);
        assertTrue(indovinate * 5 < viste, "dal numero si ricava la carta: " + indovinate + " su " + viste);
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
