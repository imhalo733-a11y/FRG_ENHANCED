package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import forge.deck.Deck;
import forge.deck.io.DeckStorage;
import forge.util.storage.IStorage;
import forge.util.storage.StorageImmediatelySerialized;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

import java.io.File;
import java.nio.file.Path;
import java.util.List;
import java.util.Random;
import java.util.concurrent.CompletableFuture;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Editor dei mazzi lato ponte (Fase 7, Issue #22): elenco, apertura, ricerca, legalità, salvataggio ed eliminazione,
 * in una cartella temporanea per non toccare i mazzi veri.
 */
class EditorMazziTest {

    private static final String ARM = "Arm for Battle [CMR] [2020]";

    @TempDir
    Path cartella;

    private EditorMazzi editor;
    private File dir;

    @BeforeAll
    static void prepara() {
        Ponte.preparaForge();
    }

    @BeforeEach
    void nuovo() {
        dir = cartella.resolve("commander").toFile();
        dir.mkdirs();
        editor = new EditorMazzi(archivio(), Ponte.forgeDir());
    }

    private IStorage<Deck> archivio() {
        return new StorageImmediatelySerialized<>("prova", new DeckStorage(dir, cartella.toString() + File.separator));
    }

    private static JsonObject json(final String s) {
        return JsonParser.parseString(s).getAsJsonObject();
    }

    @Test
    void apreUnPrecostruitoComeCopiaDaModificare() {
        final EditorMazzi.Risposta r = editor.rispondi("apriMazzo", json("{\"nome\":\"" + ARM + "\",\"origine\":\"precostruito\"}"));
        assertEquals("mazzo", r.tipo());
        final JsonObject d = r.dati();
        assertEquals("Arm for Battle", d.get("nome").getAsString());
        assertEquals("precostruito", d.get("origine").getAsString());
        assertEquals("Wyleth, Soul of Steel", d.getAsJsonArray("comandanti").get(0).getAsJsonObject().get("Name").getAsString());
        assertEquals(100, d.get("totale").getAsInt());
        assertEquals("RW", d.get("colori").getAsString());
        assertFalse(d.has("problema"), "il precostruito è legale: " + d.get("problema"));
        // Statistiche: 8 valori di curva e le terre contate
        final JsonObject s = d.getAsJsonObject("statistiche");
        assertEquals(8, s.getAsJsonArray("curva").size());
        assertTrue(s.getAsJsonObject("tipi").get("Land").getAsInt() > 30);
        int quante = 0;
        for (final var e : d.getAsJsonArray("carte")) {
            quante += e.getAsJsonObject().get("quantita").getAsInt();
        }
        assertEquals(99, quante);
    }

    @Test
    void unNomeConPercorsoNonApreNiente() {
        assertEquals("messaggio", editor.rispondi("apriMazzo", json("{\"nome\":\"../../x\",\"origine\":\"precostruito\"}")).tipo());
        assertEquals("messaggio", editor.rispondi("apriMazzo", json("{\"nome\":\"Nessuno\"}")).tipo());
    }

    @Test
    void cercaConIlFiltroDiForgeEIColoriDelComandante() {
        // Sol Ring è incolore: va con ogni comandante
        JsonObject r = editor.cerca(json("{\"testo\":\"Sol Ring\",\"comandanti\":[\"Wyleth, Soul of Steel\"]}"));
        assertEquals("Sol Ring", nomi(r).get(0), "il nome identico viene per primo");
        // Una carta blu non è ammessa con un comandante rosso-bianco
        r = editor.cerca(json("{\"testo\":\"Counterspell\",\"comandanti\":[\"Wyleth, Soul of Steel\"]}"));
        assertFalse(nomi(r).contains("Counterspell"));
        r = editor.cerca(json("{\"testo\":\"Counterspell\"}"));
        assertTrue(nomi(r).contains("Counterspell"));
        // Solo comandanti
        r = editor.cerca(json("{\"testo\":\"Wyleth\",\"soloComandanti\":true}"));
        assertEquals(List.of("Wyleth, Soul of Steel"), nomi(r));
        // Paginazione: al massimo PER_PAGINA carte, il totale dice quante sono
        r = editor.cerca(json("{\"tipo\":\"Creature\",\"costo\":2}"));
        assertTrue(r.get("totale").getAsInt() > EditorMazzi.PER_PAGINA);
        assertEquals(EditorMazzi.PER_PAGINA, r.getAsJsonArray("carte").size());
        final JsonObject p2 = editor.cerca(json("{\"tipo\":\"Creature\",\"costo\":2,\"pagina\":1}"));
        assertFalse(nomi(r).get(0).equals(nomi(p2).get(0)));
        // Ogni carta ha ciò che serve al client per disegnarla
        final JsonObject c = r.getAsJsonArray("carte").get(0).getAsJsonObject();
        assertTrue(c.has("Name") && c.has("Type") && c.has("ManaCost") && c.has("set"));
    }

    @Test
    void catalogoSoloConCarteStampateSuCarta() {
        // Prova del 16/12/2026: i primi comandanti del catalogo erano tutti Alchemy «A-», che esistono solo su Arena
        JsonObject r = editor.cerca(json("{\"soloComandanti\":true}"));
        for (final String n : nomi(r)) {
            assertFalse(n.startsWith("A-"), "carta solo digitale nel catalogo: " + n);
        }
        assertTrue(nomi(editor.cerca(json("{\"testo\":\"Acererak the Archlich\",\"soloComandanti\":true}")))
                .contains("Acererak the Archlich"), "la versione su carta della stessa carta resta");
        // Unhinged è tutto «da ridere» (etichetta «Funny» di Forge)
        assertFalse(nomi(editor.cerca(json("{\"testo\":\"Hans, Run\"}"))).contains("\"Ach! Hans, Run!\""));
        assertTrue(nomi(editor.cerca(json("{\"testo\":\"Sol Ring\"}"))).contains("Sol Ring"));
    }

    private static List<String> nomi(final JsonObject r) {
        final List<String> l = new java.util.ArrayList<>();
        for (final var e : r.getAsJsonArray("carte")) {
            l.add(e.getAsJsonObject().get("Name").getAsString());
        }
        return l;
    }

    @Test
    void legalitaInItaliano() {
        // Due carte soltanto: troppo poche; e un'isola fuori dai colori
        final JsonObject m = json("{\"nome\":\"Prova\",\"comandanti\":[\"Wyleth, Soul of Steel\"],"
                + "\"carte\":[{\"nome\":\"Mountain\",\"quantita\":2}]}");
        EditorMazzi.Risposta r = editor.rispondi("verificaMazzo", m);
        assertEquals("verifica", r.tipo());
        assertEquals("Servono almeno 99 carte oltre al comandante.", r.dati().get("problema").getAsString());
        // Senza comandante
        r = editor.rispondi("verificaMazzo", json("{\"nome\":\"Prova\",\"carte\":[{\"nome\":\"Mountain\",\"quantita\":99}]}"));
        assertNotNull(r.dati().get("problema"));
        // Colori: un mazzo di 99 carte con un'isola
        r = editor.rispondi("verificaMazzo", json("{\"nome\":\"Prova\",\"comandanti\":[\"Wyleth, Soul of Steel\"],"
                + "\"carte\":[{\"nome\":\"Mountain\",\"quantita\":98},{\"nome\":\"Counterspell\",\"quantita\":1}]}"));
        assertTrue(r.dati().get("problema").getAsString().startsWith("Carte fuori dai colori del comandante:"),
                r.dati().get("problema").getAsString());
        assertTrue(r.dati().get("problema").getAsString().contains("Counterspell"));
        // Carta che non esiste
        r = editor.rispondi("verificaMazzo", json("{\"nome\":\"Prova\",\"carte\":[{\"nome\":\"Carta Inventata\"}]}"));
        assertEquals("messaggio", r.tipo());
    }

    @Test
    void traduzioni() {
        assertEquals("«Sol Ring»: al massimo 1 copia.", ProblemiMazzo.traduci("must not contain more than 1 copies of the card Sol Ring"));
        assertEquals("Troppi comandanti.", ProblemiMazzo.traduci("has too many commanders"));
        assertEquals("Forge: qualcosa di nuovo", ProblemiMazzo.traduci("qualcosa di nuovo"));
    }

    @Test
    void salvaRinominaEliminaNellaCartellaDiForge() {
        final String carte = "\"comandanti\":[\"Wyleth, Soul of Steel\"],\"carte\":[{\"nome\":\"Mountain\",\"quantita\":50},"
                + "{\"nome\":\"Plains\",\"quantita\":48},{\"nome\":\"Sol Ring\",\"set\":\"C21\",\"quantita\":1}]";
        EditorMazzi.Risposta r = editor.rispondi("salvaMazzo", json("{\"nome\":\"Il mio Wyleth\"," + carte + "}"));
        assertEquals("mazzoSalvato", r.tipo(), String.valueOf(r.dati()));
        assertFalse(r.dati().has("problema"), String.valueOf(r.dati().get("problema")));
        assertTrue(new File(dir, "Il mio Wyleth.dck").isFile());
        // Un archivio nuovo sulla stessa cartella (come Forge) lo rilegge uguale
        final Deck letto = archivio().get("Il mio Wyleth");
        assertEquals(99, letto.getMain().countAll());
        assertEquals("C21", letto.getMain().toFlatList().stream().filter(c -> c.getName().equals("Sol Ring")).findFirst().orElseThrow().getEdition());
        // Nell'elenco, con i colori e senza problemi
        final JsonArray elenco = editor.elenco().getAsJsonArray("mazzi");
        assertEquals(1, elenco.size());
        assertEquals("RW", elenco.get(0).getAsJsonObject().get("colori").getAsString());
        assertEquals(100, elenco.get(0).getAsJsonObject().get("carte").getAsInt());
        // Stesso nome senza «sovrascrivi»: rifiutato, il mazzo resta
        r = editor.rispondi("salvaMazzo", json("{\"nome\":\"Il mio Wyleth\",\"carte\":[]}"));
        assertEquals("messaggio", r.tipo());
        assertTrue(r.dati().get("esiste").getAsBoolean());
        assertEquals(99, archivio().get("Il mio Wyleth").getMain().countAll());
        // Rinominare: il vecchio file sparisce
        r = editor.rispondi("salvaMazzo", json("{\"nome\":\"Wyleth 2\",\"vecchioNome\":\"Il mio Wyleth\"," + carte + "}"));
        assertEquals("mazzoSalvato", r.tipo());
        assertFalse(new File(dir, "Il mio Wyleth.dck").exists());
        assertTrue(new File(dir, "Wyleth 2.dck").isFile());
        // Nomi che diventerebbero altri file
        for (final String cattivo : List.of("../fuori", "a/b", "", ".nascosto", "x".repeat(61))) {
            assertEquals("messaggio", editor.rispondi("salvaMazzo", json("{\"nome\":\"" + cattivo + "\"}")).tipo(), cattivo);
        }
        // Eliminare
        assertEquals("mazzoEliminato", editor.rispondi("eliminaMazzo", json("{\"nome\":\"Wyleth 2\"}")).tipo());
        assertFalse(new File(dir, "Wyleth 2.dck").exists());
        assertEquals("messaggio", editor.rispondi("eliminaMazzo", json("{\"nome\":\"Wyleth 2\"}")).tipo());
    }

    @Test
    void siGiocaConUnMazzoDelGiocatore() {
        editor.rispondi("salvaMazzo", json("{\"nome\":\"Mio\",\"comandanti\":[\"Wyleth, Soul of Steel\"],"
                + "\"carte\":[{\"nome\":\"Mountain\",\"quantita\":99}]}"));
        final List<MazziPrecostruiti.Voce> voci = MazziPrecostruiti.elenco(Ponte.forgeDir());
        final CompletableFuture<SceltaMazzi.Scelta> s = new CompletableFuture<>();
        assertNull(SceltaMazzi.leggi("{\"v\":1,\"tipo\":\"nuovaPartita\",\"dati\":{\"formato\":\"commander\",\"tu\":\"Mio\","
                + "\"origineTu\":\"utente\",\"ia\":\"" + ARM + "\"}}", voci, new Random(1), s, editor));
        assertEquals(new SceltaMazzi.Scelta(SceltaMazzi.UTENTE + "Mio", List.of(ARM)), s.getNow(null));
        // Un nome che non c'è fra i tuoi mazzi: rifiutato
        final CompletableFuture<SceltaMazzi.Scelta> s2 = new CompletableFuture<>();
        assertNotNull(SceltaMazzi.leggi("{\"v\":1,\"tipo\":\"nuovaPartita\",\"dati\":{\"formato\":\"commander\",\"tu\":\"Altro\","
                + "\"origineTu\":\"utente\"}}", voci, new Random(1), s2, editor));
        assertFalse(s2.isDone());
        // I messaggi dell'editor passano da SceltaMazzi.editor; gli altri no
        assertEquals("mazziUtente", SceltaMazzi.editor(editor, "{\"v\":1,\"tipo\":\"mazziUtente\"}").tipo());
        assertNull(SceltaMazzi.editor(editor, "{\"v\":1,\"tipo\":\"nuovaPartita\",\"dati\":{}}"));
        assertEquals("messaggio", SceltaMazzi.editor(editor, "{\"v\":1,\"tipo\":\"salvaMazzo\",\"dati\":{\"nome\":\"X\",\"carte\":[1]}}").tipo());
    }
}
