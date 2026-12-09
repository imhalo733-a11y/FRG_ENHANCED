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
        assertEquals(new SceltaMazzi.Scelta(ARM, List.of(ARCANE)), s.getNow(null));
    }

    @Test
    void avversarioACasoMaiUgualeAlTuo() {
        for (int i = 0; i < 50; i++) {
            final CompletableFuture<SceltaMazzi.Scelta> s = new CompletableFuture<>();
            assertNull(SceltaMazzi.leggi(messaggio("commander", ARM, ""), voci, new Random(i), s));
            assertEquals(ARM, s.getNow(null).tu());
            assertEquals(1, s.getNow(null).avversari().size());
            assertNotEquals(ARM, s.getNow(null).avversari().get(0));
            assertNotNull(s.getNow(null).avversari().get(0));
        }
    }

    @Test
    void mazziSemplici() {
        final CompletableFuture<SceltaMazzi.Scelta> s = new CompletableFuture<>();
        assertNull(SceltaMazzi.leggi(messaggio("semplici", "", ""), voci, new Random(1), s));
        assertEquals(new SceltaMazzi.Scelta(null, List.of()), s.getNow(null));
    }

    @Test
    void treAvversariSceltiEACaso() {
        // Fase 6: il posto 2 scelto, gli altri a caso, tutti diversi fra loro e dal tuo
        for (int i = 0; i < 30; i++) {
            final CompletableFuture<SceltaMazzi.Scelta> s = new CompletableFuture<>();
            assertNull(SceltaMazzi.leggi(messaggioAPiu(3, "", ARCANE, ""), voci, new Random(i), s));
            final List<String> a = s.getNow(null).avversari();
            assertEquals(3, a.size());
            assertEquals(ARCANE, a.get(1));
            assertEquals(4, new java.util.HashSet<>(List.of(ARM, a.get(0), a.get(1), a.get(2))).size(), "mazzi: " + a);
        }
        // Meno nomi che avversari: i posti mancanti sono a caso
        final CompletableFuture<SceltaMazzi.Scelta> s = new CompletableFuture<>();
        assertNull(SceltaMazzi.leggi(messaggioAPiu(2, ARCANE), voci, new Random(1), s));
        assertEquals(2, s.getNow(null).avversari().size());
        assertEquals(ARCANE, s.getNow(null).avversari().get(0));
    }

    @Test
    void numeroDiAvversariNonValido() {
        final CompletableFuture<SceltaMazzi.Scelta> s = new CompletableFuture<>();
        assertNotNull(SceltaMazzi.leggi(messaggioAPiu(4, "", "", "", ""), voci, new Random(1), s));
        assertNotNull(SceltaMazzi.leggi(messaggioAPiu(0), voci, new Random(1), s));
        assertNotNull(SceltaMazzi.leggi(messaggioAPiu(2, "", "", ""), voci, new Random(1), s));
        assertNotNull(SceltaMazzi.leggi(messaggioAPiu(2, "", "Mazzo inventato"), voci, new Random(1), s));
        assertFalse(s.isDone());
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

    private static String messaggioAPiu(final int avversari, final String... ie) {
        final JsonObject d = new JsonObject();
        d.addProperty("formato", "commander");
        d.addProperty("tu", ARM);
        d.addProperty("avversari", avversari);
        final com.google.gson.JsonArray a = new com.google.gson.JsonArray();
        for (final String nome : ie) {
            a.add(nome);
        }
        d.add("ie", a);
        final JsonObject m = new JsonObject();
        m.addProperty("v", 1);
        m.addProperty("tipo", "nuovaPartita");
        m.add("dati", d);
        return m.toString();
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
