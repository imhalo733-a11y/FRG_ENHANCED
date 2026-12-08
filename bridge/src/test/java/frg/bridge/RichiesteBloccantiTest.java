package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import forge.gamemodes.net.ProtocolMethod;
import forge.gamemodes.net.event.GuiGameEvent;
import forge.gui.interfaces.IGuiGame;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.function.Function;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;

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
                if (tipo.equals("richiesta") || tipo.equals("assegnaDanno")) {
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

    /** Scegliere un sottoinsieme ordinato (sfiancare, arruolare) resta alla scelta predefinita di Forge. */
    @Test
    void ordineParzialeNonGestito() {
        final ClientFinto c = new ClientFinto(d -> scelte(0));
        c.richieste.rispondi(new GuiGameEvent(ProtocolMethod.order,
                "Sfianca", "Sfiancati", 0, 2, List.of("a", "b"), null, null, false, false));
        assertEquals(1, c.richieste.getNonGestite());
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
        assertArrayEquals(new int[]{2, 2}, RichiesteBloccanti.dannoValido(JsonParser.parseString("[2,2]"), letale, 4, false, false));
        assertNull(RichiesteBloccanti.dannoValido(JsonParser.parseString("[2,1]"), letale, 4, false, false), "la somma deve essere il danno");
        assertNull(RichiesteBloccanti.dannoValido(JsonParser.parseString("[1,3]"), letale, 4, false, false),
                "il secondo bloccante non riceve danno prima che il primo abbia danno letale");
        assertArrayEquals(new int[]{1, 3}, RichiesteBloccanti.dannoValido(JsonParser.parseString("[1,3]"), letale, 4, false, true),
                "con l'ordine libero sì");
        assertNull(RichiesteBloccanti.dannoValido(JsonParser.parseString("[2,2,1]"), letale, 5, true, false),
                "al difensore solo dopo il letale a tutti i bloccanti");
        assertArrayEquals(new int[]{2, 3, 1}, RichiesteBloccanti.dannoValido(JsonParser.parseString("[2,3,1]"), letale, 6, true, false));
        assertNull(RichiesteBloccanti.dannoValido(JsonParser.parseString("[-1,5]"), letale, 4, false, true), "niente danni negativi");
    }
}
