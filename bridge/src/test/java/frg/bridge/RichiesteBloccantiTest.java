package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import forge.game.Game;
import forge.game.GameType;
import forge.game.Match;
import forge.game.card.CardView;
import forge.game.player.Player;
import forge.game.player.PlayerView;
import forge.game.player.RegisteredPlayer;
import forge.gamemodes.match.HostedMatch;
import forge.gamemodes.net.ProtocolMethod;
import forge.gamemodes.net.event.GuiGameEvent;
import forge.gui.interfaces.IGuiGame;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.function.Function;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Le richieste bloccanti (Fase 4) senza avviare una partita: il ponte manda la richiesta,
 * un client finto risponde, e si controlla cosa riceve Forge. Copre anche le risposte non valide,
 * che devono far ripartire la richiesta, e i controlli sul danno da combattimento (rischio R2).
 */
class RichiesteBloccantiTest {

    /** Client finto: a ogni richiesta risponde subito, su un altro thread, con la risposta calcolata. */
    private static final class ClientFinto {
        final List<JsonObject> ricevute = new ArrayList<>();
        final AtomicInteger errori = new AtomicInteger();
        RichiesteBloccanti richieste;

        ClientFinto(final Function<JsonObject, JsonObject> risposta) {
            richieste = new RichiesteBloccanti((tipo, dati) -> {
                final JsonObject d = dati.deepCopy();
                d.addProperty("tipo", tipo);
                synchronized (ricevute) {
                    ricevute.add(d);
                }
                if (tipo.equals("richiesta") || tipo.equals("assegnaDanno") || tipo.equals("dividi")) {
                    final JsonObject r = risposta.apply(d);
                    r.addProperty("richiesta", d.get("richiesta").getAsInt());
                    new Thread(() -> richieste.risposta(r)).start();
                }
            }, c -> true, errori::incrementAndGet);
        }
    }

    private static JsonObject scelte(final int... indici) {
        final JsonObject r = new JsonObject();
        final JsonArray a = new JsonArray();
        for (final int i : indici) a.add(i);
        r.add("scelte", a);
        return r;
    }

    @Test
    @Timeout(10)
    void confermaSiNo() {
        final ClientFinto c = new ClientFinto(d -> scelte(1));
        final Object esito = c.richieste.rispondi(new GuiGameEvent(ProtocolMethod.showConfirmDialog,
                "Passare la priorità?", "Mana", "Sì", "No", true));
        assertEquals(Boolean.FALSE, esito, "l'indice 1 è «No»");
        final JsonObject r = c.ricevute.get(0);
        assertEquals("richiesta", r.get("tipo").getAsString());
        assertEquals(2, r.getAsJsonArray("opzioni").size());
        assertEquals(1, r.get("min").getAsInt());
        assertEquals(1, r.get("max").getAsInt());
        assertEquals(0, r.getAsJsonArray("predefinite").get(0).getAsInt(), "predefinito «Sì»");
        assertEquals(1, c.richieste.getGestite());
    }

    /**
     * Due thread di Forge chiedono insieme alla stessa persona. Come nel gioco, il client ricorda solo l'ultima domanda
     * arrivata e risponde a quella: la seconda deve aspettare la risposta alla prima.
     */
    @Test
    @Timeout(20)
    void dueDomandeInsiemeArrivanoUnaAllaVolta() throws Exception {
        final AtomicInteger aperta = new AtomicInteger(-1);
        final AtomicInteger coperte = new AtomicInteger();
        final RichiesteBloccanti[] r = new RichiesteBloccanti[1];
        r[0] = new RichiesteBloccanti((tipo, dati) -> {
            if (aperta.getAndSet(dati.get("richiesta").getAsInt()) >= 0) {
                coperte.incrementAndGet();
            }
        }, c -> true, () -> { });
        final List<Thread> forge = new ArrayList<>();
        for (int i = 0; i < 2; i++) {
            final Thread t = new Thread(() -> r[0].rispondi(new GuiGameEvent(ProtocolMethod.getChoices,
                    "Carte a faccia in giù", -1, -1, List.of("uno"), null, null)));
            t.setDaemon(true);
            t.start();
            forge.add(t);
        }
        for (int giro = 0; giro < 100 && forge.stream().anyMatch(Thread::isAlive); giro++) {
            Thread.sleep(50); // la persona ci mette un attimo a premere OK
            final int numero = aperta.getAndSet(-1);
            if (numero >= 0) {
                final JsonObject ok = scelte();
                ok.addProperty("richiesta", numero);
                r[0].risposta(ok);
            }
        }
        assertEquals(0, coperte.get(), "una domanda ne ha coperta un'altra ancora senza risposta");
        assertTrue(forge.stream().noneMatch(Thread::isAlive), "Forge aspetta ancora una risposta");
        assertEquals(2, r[0].getGestite());
    }

    @Test
    @Timeout(10)
    void rispostaNonValidaRipeteLaRichiesta() {
        final AtomicInteger tentativi = new AtomicInteger();
        // Prima un indice fuori elenco, poi due scelte quando ne è ammessa una, infine una valida
        final ClientFinto c = new ClientFinto(d -> switch (tentativi.incrementAndGet()) {
            case 1 -> scelte(7);
            case 2 -> scelte(0, 1);
            default -> scelte(2);
        });
        final Object esito = c.richieste.rispondi(new GuiGameEvent(ProtocolMethod.showOptionDialog,
                "Scegli", "Titolo", null, List.of("a", "b", "c"), 0));
        assertEquals(2, esito);
        assertEquals(3, c.ricevute.size(), "la richiesta riparte finché la risposta non è valida");
        assertEquals(2, c.errori.get(), "il client viene avvisato di ogni risposta non valida");
    }

    @Test
    @Timeout(10)
    void sceltaMultiplaDaElenco() {
        final ClientFinto c = new ClientFinto(d -> scelte(2, 0));
        final Object esito = c.richieste.rispondi(new GuiGameEvent(ProtocolMethod.getChoices,
                "Scegli due", 1, 2, List.of("uno", "due", "tre"), null, null));
        assertEquals(List.of("tre", "uno"), esito);
        final JsonObject r = c.ricevute.get(0);
        assertEquals("tre", r.getAsJsonArray("opzioni").get(2).getAsJsonObject().get("testo").getAsString());
    }

    /** Forge mostra soltanto (AbstractGuiGame.reveal, minimo e massimo -1): si chiude con OK, senza scelte.
     *  Prima della correzione la richiesta si ripeteva all'infinito e la partita Commander restava ferma all'avvio. */
    @Test
    @Timeout(10)
    void sceltaSoloDaVedere() {
        final ClientFinto c = new ClientFinto(d -> scelte());
        final Object esito = c.richieste.rispondi(new GuiGameEvent(ProtocolMethod.getChoices,
                "Carte rivelate", -1, -1, List.of("uno", "due"), null, null));
        assertEquals(List.of(), esito);
        final JsonObject r = c.ricevute.get(0);
        assertEquals(0, r.get("min").getAsInt());
        assertEquals(0, r.get("max").getAsInt());
        assertEquals(1, c.ricevute.size(), "una sola richiesta, senza ripetizioni");
        assertEquals(0, c.errori.get());
    }

    /** Fase 5: ordinare abilità innescate insieme. Il client manda l'ordine come elenco di indici. */
    @Test
    @Timeout(10)
    void ordinaTutti() {
        final ClientFinto c = new ClientFinto(d -> scelte(2, 0, 1));
        final Object esito = c.richieste.rispondi(new GuiGameEvent(ProtocolMethod.order,
                "Ordina le abilità", "Si risolve per prima", 0, 0, List.of("a", "b", "c"), List.of(), null, false, true));
        assertEquals(List.of("c", "a", "b"), ((IGuiGame.OrderResult<?>) esito).ordered());
        final JsonObject r = c.ricevute.get(0);
        assertEquals("order", r.get("metodo").getAsString());
        assertEquals(3, r.get("min").getAsInt(), "si ordinano tutti");
        assertEquals(3, r.get("max").getAsInt());
        assertEquals(3, r.getAsJsonArray("predefinite").size(), "proposta: l'ordine di Forge");
        assertEquals(0, c.richieste.getNonGestite());
    }

    /** Con un ordine già ricordato Forge mette gli oggetti nell'elenco di arrivo: valgono lo stesso. */
    @Test
    @Timeout(10)
    void ordinaConOrdineRicordato() {
        final ClientFinto c = new ClientFinto(d -> scelte(1, 0));
        final Object esito = c.richieste.rispondi(new GuiGameEvent(ProtocolMethod.order,
                "Riordina", "Prima", 0, 0, List.of(), List.of("x", "y"), null, false, true));
        assertEquals(List.of("y", "x"), ((IGuiGame.OrderResult<?>) esito).ordered());
    }

    /** Un ordine incompleto (due indici su tre) non vale: la richiesta riparte. */
    @Test
    @Timeout(10)
    void ordineIncompletoRipete() {
        final AtomicInteger tentativi = new AtomicInteger();
        final ClientFinto c = new ClientFinto(d -> tentativi.incrementAndGet() == 1 ? scelte(0, 1) : scelte(1, 2, 0));
        final Object esito = c.richieste.rispondi(new GuiGameEvent(ProtocolMethod.order,
                "Ordina", "Prima", 0, 0, List.of("a", "b", "c"), List.of(), null, false, false));
        assertEquals(List.of("b", "c", "a"), ((IGuiGame.OrderResult<?>) esito).ordered());
        assertEquals(1, c.errori.get());
    }

    // ------------------------------------------------------------ Fase 6, Issue #36: sottoinsieme ordinato

    /** Stremare gli attaccanti (Forge: order con 0 e 2 oggetti che restano): se ne sceglie quanti si vuole. */
    @Test
    @Timeout(10)
    void stremareUnSottoinsieme() {
        final ClientFinto c = new ClientFinto(d -> scelte(1));
        final Object esito = c.richieste.rispondi(new GuiGameEvent(ProtocolMethod.order,
                "Vuoi stremare gli attaccanti?", "Stremato", 0, 2, List.of("a", "b"), null, null, false, false));
        assertEquals(List.of("b"), ((IGuiGame.OrderResult<?>) esito).ordered());
        final JsonObject r = c.ricevute.get(0);
        assertEquals("order", r.get("metodo").getAsString());
        assertEquals("Stremato", r.get("gruppo").getAsString(), "il nome che Forge dà alle scelte");
        assertEquals(0, r.get("min").getAsInt());
        assertEquals(2, r.get("max").getAsInt());
        assertEquals(0, c.richieste.getNonGestite(), "non è più una scelta del ponte");
    }

    /** Profetizza 2 (Forge: many con -1, quindi order con -1 e -1): da nessuna a tutte in fondo, nell'ordine scelto.
     *  Prima della Fase 6 il ponte mandava tutte le carte in fondo senza chiedere. */
    @Test
    @Timeout(10)
    void profetizzaSceglieCosaVaInFondo() {
        final ClientFinto c = new ClientFinto(d -> scelte(1, 0));
        final Object esito = c.richieste.rispondi(new GuiGameEvent(ProtocolMethod.order,
                "Seleziona le carte da mettere in fondo", "In fondo", -1, -1, List.of("x", "y"), null, null, false, false));
        assertEquals(List.of("y", "x"), ((IGuiGame.OrderResult<?>) esito).ordered());
        assertEquals(0, c.ricevute.get(0).get("min").getAsInt());
        assertEquals(2, c.ricevute.get(0).get("max").getAsInt());
    }

    /** Scartare esattamente 2 carte su 3 (many con minimo e massimo 2): una sola scelta non vale e la richiesta riparte. */
    @Test
    @Timeout(10)
    void sottoinsiemeDiMisuraEsatta() {
        final AtomicInteger tentativi = new AtomicInteger();
        final ClientFinto c = new ClientFinto(d -> tentativi.incrementAndGet() == 1 ? scelte(0) : scelte(2, 0));
        final Object esito = c.richieste.rispondi(new GuiGameEvent(ProtocolMethod.order,
                "Scarta 2 carte", "Scartate", 1, 1, List.of("a", "b", "c"), null, null, false, false));
        assertEquals(List.of("c", "a"), ((IGuiGame.OrderResult<?>) esito).ordered());
        assertEquals(2, c.ricevute.get(0).get("min").getAsInt());
        assertEquals(2, c.ricevute.get(0).get("max").getAsInt());
        assertEquals(1, c.errori.get());
    }

    @Test
    void quanteSceltePossibili() {
        assertArrayEquals(new int[]{0, 3}, RichiesteBloccanti.sceltePossibili(3, -1, -1), "massimo negativo: quante si vuole");
        assertArrayEquals(new int[]{0, 2}, RichiesteBloccanti.sceltePossibili(2, 0, 2), "stremare: da 0 a tutte");
        assertArrayEquals(new int[]{2, 2}, RichiesteBloccanti.sceltePossibili(3, 1, 1), "ne resta esattamente una");
        assertArrayEquals(new int[]{3, 3}, RichiesteBloccanti.sceltePossibili(3, 0, 0), "ordinare tutte");
        assertArrayEquals(new int[]{0, 3}, RichiesteBloccanti.sceltePossibili(3, -1, 5), "minimo negativo: nessun limite sotto");
    }

    // ------------------------------------------------------------ Fase 6, Issue #36: numero oltre l'elenco e testo

    private static List<Object> numeriFinoA9EAltro() {
        final List<Object> voci = new ArrayList<>();
        for (int i = 0; i <= 9; i++) voci.add(i);
        voci.add("Altro...");
        return voci;
    }

    /** X oltre 9: il client sceglie «Altro...» con il numero; la domanda successiva di Forge non arriva al client. */
    @Test
    @Timeout(10)
    void numeroOltreLElenco() {
        final AtomicInteger tentativi = new AtomicInteger();
        final ClientFinto c = new ClientFinto(d -> {
            final JsonObject r = scelte(10);
            switch (tentativi.incrementAndGet()) {
                case 1 -> { } // «Altro...» senza numero: non vale
                case 2 -> r.addProperty("numero", 7); // non è oltre l'elenco: non vale
                default -> r.addProperty("numero", 12);
            }
            return r;
        });
        final Object scelta = c.richieste.rispondi(new GuiGameEvent(ProtocolMethod.getChoices,
                "Quanto vale X?", 0, 1, numeriFinoA9EAltro(), null, null));
        assertEquals(List.of("Altro..."), scelta);
        assertTrue(c.ricevute.get(0).get("altroNumero").getAsBoolean());
        assertEquals(2, c.errori.get());
        final Object numero = c.richieste.rispondi(new GuiGameEvent(ProtocolMethod.showInputDialog,
                "Inserisci un numero maggiore o uguale a 0:", "Quanto vale X?", null, "", null, true));
        assertEquals("12", numero, "Forge riceve il numero già scelto");
        assertEquals(3, c.ricevute.size(), "nessuna richiesta in più al client");
    }

    /** Un numero dell'elenco si sceglie come sempre, senza numero in sospeso. */
    @Test
    @Timeout(10)
    void numeroDellElenco() {
        final ClientFinto c = new ClientFinto(d -> d.has("altroNumero") ? scelte(4) : testo("3"));
        assertEquals(List.of(4), c.richieste.rispondi(new GuiGameEvent(ProtocolMethod.getChoices,
                "Quanto vale X?", 0, 1, numeriFinoA9EAltro(), null, null)));
        assertEquals("3", c.richieste.rispondi(new GuiGameEvent(ProtocolMethod.showInputDialog,
                "Inserisci un numero:", "X", null, "", null, true)), "senza numero in sospeso si chiede al client");
        assertEquals(2, c.ricevute.size());
    }

    private static JsonObject testo(final String t) {
        final JsonObject r = new JsonObject();
        r.addProperty("testo", t);
        return r;
    }

    /** Numero scritto: lettere o numeri negativi non valgono; null vuol dire Annulla. Prima il ponte rispondeva da solo. */
    @Test
    @Timeout(10)
    void numeroScritto() {
        final AtomicInteger tentativi = new AtomicInteger();
        final ClientFinto c = new ClientFinto(d -> switch (tentativi.incrementAndGet()) {
            case 1 -> testo("dodici");
            case 2 -> testo("-3");
            default -> testo(" 25 ");
        });
        assertEquals("25", c.richieste.rispondi(new GuiGameEvent(ProtocolMethod.showInputDialog,
                "Inserisci un numero compreso tra 0 e 30:", "Quante volte?", null, "", null, true)));
        final JsonObject r = c.ricevute.get(0);
        assertEquals("showInputDialog", r.get("metodo").getAsString());
        assertTrue(r.get("numerico").getAsBoolean());
        assertEquals(2, c.errori.get());
        assertEquals(0, c.richieste.getNonGestite());

        final ClientFinto annulla = new ClientFinto(d -> new JsonObject());
        assertNull(annulla.richieste.rispondi(new GuiGameEvent(ProtocolMethod.showInputDialog,
                "Nome?", "Titolo", null, "", null, false)), "senza testo: Annulla");
    }

    // ------------------------------------------------------------ Fase 6, Issue #36: dividere una quantità

    private static JsonObject quantita(final int... q) {
        final JsonObject r = new JsonObject();
        final JsonArray a = new JsonArray();
        for (final int x : q) a.add(x);
        r.add("quantita", a);
        return r;
    }

    /** Arc Lightning: 3 danni tra due bersagli, almeno 1 ciascuno. Prima il ponte metteva tutto sul primo. */
    @Test
    @Timeout(10)
    void dividereDanniTraBersagli() {
        final AtomicInteger tentativi = new AtomicInteger();
        final ClientFinto c = new ClientFinto(d -> switch (tentativi.incrementAndGet()) {
            case 1 -> quantita(3, 0); // il secondo bersaglio deve riceverne almeno 1
            case 2 -> quantita(2, 2); // la somma deve essere 3
            default -> quantita(1, 2);
        });
        final Map<Object, Integer> bersagli = new LinkedHashMap<>();
        bersagli.put("Sarkhan's Whelp", 3);
        bersagli.put("IA 3", 3);
        final Object esito = c.richieste.rispondi(new GuiGameEvent(ProtocolMethod.assignGenericAmount,
                null, bersagli, 3, true, "danno"));
        assertEquals(Map.of("Sarkhan's Whelp", 1, "IA 3", 2), esito);
        final JsonObject r = c.ricevute.get(0);
        assertEquals("dividi", r.get("tipo").getAsString());
        assertEquals(3, r.get("quantita").getAsInt());
        assertTrue(r.get("almenoUno").getAsBoolean());
        assertEquals("danno", r.get("etichetta").getAsString());
        assertEquals(2, r.getAsJsonArray("voci").size());
        assertEquals("IA 3", r.getAsJsonArray("voci").get(1).getAsJsonObject().get("testo").getAsString());
        assertEquals(3, r.getAsJsonArray("voci").get(1).getAsJsonObject().get("massimo").getAsInt());
        assertEquals("[2,1]", r.get("proposta").toString(), "1 a ciascuno, il resto al primo");
        assertEquals(2, c.errori.get());
        assertEquals(0, c.richieste.getNonGestite());
    }

    /** Mana di più colori, al massimo 1 per colore: ogni voce torna a Forge, anche con 0. */
    @Test
    @Timeout(10)
    void dividereConMassimi() {
        final ClientFinto c = new ClientFinto(d -> quantita(0, 1, 1));
        final Map<Object, Integer> colori = new LinkedHashMap<>();
        colori.put("bianco", 1);
        colori.put("rosso", 1);
        colori.put("verde", 1);
        final Object esito = c.richieste.rispondi(new GuiGameEvent(ProtocolMethod.assignGenericAmount,
                null, colori, 2, false, "mana"));
        assertEquals(Map.of("bianco", 0, "rosso", 1, "verde", 1), esito);
        assertEquals("[1,1,0]", c.ricevute.get(0).get("proposta").toString());
    }

    @Test
    void controlliSullaDivisione() {
        final int[] massimi = {3, 3};
        assertArrayEquals(new int[]{2, 1}, RichiesteBloccanti.propostaDivisione(massimi, 3, true));
        assertArrayEquals(new int[]{3, 0}, RichiesteBloccanti.propostaDivisione(massimi, 3, false));
        assertArrayEquals(new int[]{1, 1, 0}, RichiesteBloccanti.propostaDivisione(new int[]{1, 1, 1}, 2, false));
        assertArrayEquals(new int[]{1, 2}, RichiesteBloccanti.divisioneValida(JsonParser.parseString("[1,2]"), massimi, 3, true));
        assertNull(RichiesteBloccanti.divisioneValida(JsonParser.parseString("[3,0]"), massimi, 3, true), "almeno 1 a ciascuno");
        assertArrayEquals(new int[]{3, 0}, RichiesteBloccanti.divisioneValida(JsonParser.parseString("[3,0]"), massimi, 3, false));
        assertNull(RichiesteBloccanti.divisioneValida(JsonParser.parseString("[1,1]"), massimi, 3, false), "la somma è esatta");
        assertNull(RichiesteBloccanti.divisioneValida(JsonParser.parseString("[4,-1]"), massimi, 3, false), "niente negativi né oltre il massimo");
        assertNull(RichiesteBloccanti.divisioneValida(JsonParser.parseString("[1.5,1.5]"), massimi, 3, false), "solo interi");
        assertNull(RichiesteBloccanti.divisioneValida(JsonParser.parseString("[3]"), massimi, 3, false), "una voce per bersaglio");
    }

    @Test
    void riconoscereLElencoConAltro() {
        assertTrue(RichiesteBloccanti.numeriConAltro(numeriFinoA9EAltro()));
        assertEquals(false, RichiesteBloccanti.numeriConAltro(List.of(0, 1, 2)), "senza «Altro...»");
        assertEquals(false, RichiesteBloccanti.numeriConAltro(List.of(0, 2, "Altro...")), "numeri non consecutivi");
        assertEquals(false, RichiesteBloccanti.numeriConAltro(List.of("a", "b")), "non sono numeri");
    }

    @Test
    @Timeout(10)
    void clientAssenteDaLaSceltaPredefinita() {
        final ClientFinto c = new ClientFinto(d -> scelte(0));
        c.richieste.chiudi();
        assertEquals(Boolean.TRUE, c.richieste.rispondi(new GuiGameEvent(ProtocolMethod.showConfirmDialog,
                "?", "?", "Sì", "No", true)));
        assertEquals(0, c.ricevute.size(), "a client chiuso non parte nulla");
    }

    @Test
    void richiestaDiFaseSuccessivaSegnalata() {
        final ClientFinto c = new ClientFinto(d -> scelte(0));
        final Object esito = c.richieste.rispondi(new GuiGameEvent(ProtocolMethod.manipulateCardList,
                "Scry", List.of(), List.of(), null));
        assertNotNull(esito);
        assertEquals(1, c.richieste.getNonGestite());
        assertEquals("richiestaNonGestita", c.ricevute.get(0).get("tipo").getAsString());
    }

    // ------------------------------------------------------------ danno da combattimento

    @Test
    void propostaLetaleInOrdine() {
        // 5 danni su due bloccanti con letale 2 e 2: 2, poi 2, il resto all'ultimo
        assertArrayEquals(new int[]{2, 3}, RichiesteBloccanti.proposta(new int[]{2, 2}, 5, false));
        // con travolgere il resto va al difensore (ultima posizione)
        assertArrayEquals(new int[]{2, 2, 1}, RichiesteBloccanti.proposta(new int[]{2, 2}, 5, true));
        // danno insufficiente: tutto al primo
        assertArrayEquals(new int[]{1, 0}, RichiesteBloccanti.proposta(new int[]{2, 2}, 1, false));
    }

    @Test
    void controlliSulDanno() {
        final int[] letale = {2, 3};
        assertArrayEquals(new int[]{2, 2}, RichiesteBloccanti.dannoValido(JsonParser.parseString("[2,2]"), letale, 4, false, false, false));
        assertNull(RichiesteBloccanti.dannoValido(JsonParser.parseString("[2,1]"), letale, 4, false, false, false), "la somma deve essere il danno");
        assertNull(RichiesteBloccanti.dannoValido(JsonParser.parseString("[1,3]"), letale, 4, false, false, false),
                "il secondo bloccante non riceve danno prima che il primo abbia danno letale");
        assertArrayEquals(new int[]{1, 3}, RichiesteBloccanti.dannoValido(JsonParser.parseString("[1,3]"), letale, 4, false, true, false),
                "con l'ordine libero sì");
        assertNull(RichiesteBloccanti.dannoValido(JsonParser.parseString("[2,2,1]"), letale, 5, true, false, false),
                "al difensore solo dopo il letale a tutti i bloccanti");
        assertArrayEquals(new int[]{2, 3, 1}, RichiesteBloccanti.dannoValido(JsonParser.parseString("[2,3,1]"), letale, 6, true, false, false));
        assertNull(RichiesteBloccanti.dannoValido(JsonParser.parseString("[-1,5]"), letale, 4, false, true, false), "niente danni negativi");
        assertNull(RichiesteBloccanti.dannoValido(JsonParser.parseString("[0,0,6]"), letale, 6, true, true, false),
                "anche con l'ordine libero, chi travolge copre prima tutti i bloccanti");
        assertArrayEquals(new int[]{0, 0, 6}, RichiesteBloccanti.dannoValido(JsonParser.parseString("[0,0,6]"), letale, 6, true, true, true),
                "chi divide il danno come preferisce può");
    }

    /**
     * Partita del responsabile del 27/12/2026: Lathliss, volante, bloccata da due creature, ha fatto 1 danno al giocatore.
     * Il giocatore si offre solo a chi travolge; Forge manda comunque il difensore.
     */
    @Test
    @Timeout(120)
    void ilDannoPassaAlGiocatoreSoloSeTravolge() {
        Ponte.preparaForge();
        final Match match = new Match(HostedMatch.getDefaultRules(GameType.Constructed), List.of(
                new RegisteredPlayer(Ponte.mazzoIa()).setPlayer(GiocatoreIa.crea("IA 1")),
                new RegisteredPlayer(Ponte.mazzoIa()).setPlayer(GiocatoreIa.crea("IA 2"))), "prova");
        final Game game = match.createGame();
        final Player chiAttacca = game.getPlayers().get(0);
        final Player chiBlocca = game.getPlayers().get(1);
        final List<CardView> orsi = List.of(CardView.get(GiocatoreIaTest.carta(game, "Grizzly Bears", chiBlocca)),
                CardView.get(GiocatoreIaTest.carta(game, "Grizzly Bears", chiBlocca)));

        final ClientFinto volante = proponi();
        final Map<?, ?> senza = (Map<?, ?>) volante.richieste.rispondi(new GuiGameEvent(ProtocolMethod.assignCombatDamage,
                CardView.get(GiocatoreIaTest.carta(game, "Shivan Dragon", chiAttacca)), orsi, 5, PlayerView.get(chiBlocca), true, false));
        assertTrue(volante.ricevute.get(0).get("difensore").isJsonNull(), "il giocatore non si offre");
        assertEquals(Map.of(orsi.get(0), 2, orsi.get(1), 3), senza);

        final ClientFinto travolge = proponi();
        final Map<?, ?> con = (Map<?, ?>) travolge.richieste.rispondi(new GuiGameEvent(ProtocolMethod.assignCombatDamage,
                CardView.get(GiocatoreIaTest.carta(game, "Colossal Dreadmaw", chiAttacca)), orsi, 6, PlayerView.get(chiBlocca), true, false));
        assertEquals(2, con.get(null), "chi travolge passa il resto al giocatore");
    }

    /** Un client che accetta la divisione del danno proposta. */
    private static ClientFinto proponi() {
        return new ClientFinto(d -> {
            final JsonObject r = new JsonObject();
            r.add("danni", d.get("proposta"));
            return r;
        });
    }
}
