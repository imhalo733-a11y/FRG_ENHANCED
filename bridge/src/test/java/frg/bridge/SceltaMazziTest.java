package frg.bridge;

import com.google.gson.JsonObject;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Random;
import java.util.concurrent.CompletableFuture;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** Schermata «Nuova partita» (Fase 5, Issue #21 parte 1): elenco dei mazzi e controllo della scelta. */
class SceltaMazziTest {

    private static final String ARM = "Arm for Battle [CMR] [2020]";
    private static final String ARCANE = "Arcane Maelstrom [C20] [2020]";
    private static List<MazziPrecostruiti.Voce> voci;

    @BeforeAll
    static void prepara() {
        Ponte.preparaForge();
        voci = MazziPrecostruiti.elenco(Ponte.forgeDir());
    }

    @Test
    void elencoDeiPrecostruiti() {
        assertTrue(voci.size() > 100, "mazzi letti: " + voci.size());
        // Dal più recente
        for (int i = 1; i < voci.size(); i++) {
            assertTrue(voci.get(i - 1).anno() >= voci.get(i).anno(), "ordine per anno");
        }
        final MazziPrecostruiti.Voce arm = voci.stream().filter(v -> v.nome().equals(ARM)).findFirst().orElseThrow();
        assertEquals("Arm for Battle", arm.titolo());
        assertEquals("CMR", arm.set());
        assertEquals("Commander Legends", arm.nomeSet());
        assertEquals(2020, arm.anno());
        assertEquals("RW", arm.colori());
        assertEquals(List.of("Wyleth, Soul of Steel"), arm.comandanti());
        assertEquals(100, arm.carte());
        final JsonObject c = arm.comandante();
        assertEquals("Wyleth, Soul of Steel", c.get("Name").getAsString());
        assertTrue(c.get("Type").getAsString().contains("Creature"));
        assertEquals("2", c.get("Power").getAsString());
        assertTrue(Illustrazione.valida(c.get(ImmaginiScryfall.PROPRIETA).getAsString()));
        // Il nome di ogni voce apre davvero il mazzo, come con --mazzo-umano
        assertNotNull(Ponte.caricaMazzo(voci.get(voci.size() - 1).nome()));
    }

    @Test
    void sceltaCommanderValida() {
        final CompletableFuture<SceltaMazzi.Scelta> s = new CompletableFuture<>();
        assertNull(SceltaMazzi.leggi(messaggio("commander", ARM, ARCANE), voci, new Random(1), s));
        assertEquals(new SceltaMazzi.Scelta(ARM, ARCANE), s.getNow(null));
    }

    @Test
    void avversarioACasoMaiUgualeAlTuo() {
        for (int i = 0; i < 50; i++) {
            final CompletableFuture<SceltaMazzi.Scelta> s = new CompletableFuture<>();
            assertNull(SceltaMazzi.leggi(messaggio("commander", ARM, ""), voci, new Random(i), s));
            assertEquals(ARM, s.getNow(null).tu());
            assertNotEquals(ARM, s.getNow(null).ia());
            assertNotNull(s.getNow(null).ia());
        }
    }

    @Test
    void mazziSemplici() {
        final CompletableFuture<SceltaMazzi.Scelta> s = new CompletableFuture<>();
        assertNull(SceltaMazzi.leggi(messaggio("semplici", "", ""), voci, new Random(1), s));
        assertEquals(new SceltaMazzi.Scelta(null, null), s.getNow(null));
    }

    @Test
    void sceltaNonValidaNonApreNiente() {
        final CompletableFuture<SceltaMazzi.Scelta> s = new CompletableFuture<>();
        assertNotNull(SceltaMazzi.leggi(messaggio("commander", "../../segreti", ""), voci, new Random(1), s));
        assertNotNull(SceltaMazzi.leggi(messaggio("commander", ARM, "Mazzo inventato"), voci, new Random(1), s));
        assertNotNull(SceltaMazzi.leggi(messaggio("vintage", ARM, ""), voci, new Random(1), s));
        assertNotNull(SceltaMazzi.leggi("non è json", voci, new Random(1), s));
        assertFalse(s.isDone());
        // Altri messaggi del client (per esempio un comando) si ignorano senza errore
        assertNull(SceltaMazzi.leggi("{\"v\":1,\"tipo\":\"comando\",\"dati\":{}}", voci, new Random(1), s));
        assertFalse(s.isDone());
    }

    private static String messaggio(final String formato, final String tu, final String ia) {
        final JsonObject d = new JsonObject();
        d.addProperty("formato", formato);
        d.addProperty("tu", tu);
        d.addProperty("ia", ia);
        final JsonObject m = new JsonObject();
        m.addProperty("v", 1);
        m.addProperty("tipo", "nuovaPartita");
        m.add("dati", d);
        return m.toString();
    }

    /** Stessa forma che il client accetta (Illustrazioni.valido in client/script/illustrazioni.gd). */
    private static final class Illustrazione {
        static boolean valida(final String percorso) {
            return percorso.matches("^[a-z0-9]+/[^/?#\\s]+/en\\?format=image&version=art_crop(&face=(front|back))?$");
        }
    }
}
