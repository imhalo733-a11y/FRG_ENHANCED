package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import forge.StaticData;
import forge.deck.Deck;
import forge.deck.io.DeckStorage;
import forge.item.PaperCard;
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
    void leCartePortanoLaSpiegazioneDelleParoleChiave() {
        final JsonObject akroma = MazziPrecostruiti.carta(StaticData.instance().getCommonCards().getCard("Akroma, Angel of Wrath"));
        final JsonArray parole = akroma.getAsJsonArray("Keywords");
        assertEquals(7, parole.size());
        assertEquals("Flying", parole.get(0).getAsJsonObject().get("title").getAsString());
        assertTrue(parole.get(0).getAsJsonObject().get("reminderText").getAsString().contains("flying or reach"));
        final JsonObject stivali = MazziPrecostruiti.carta(StaticData.instance().getCommonCards().getCard("Swiftfoot Boots"));
        assertEquals("Equip {1}", stivali.getAsJsonArray("Keywords").get(0).getAsJsonObject().get("title").getAsString());
        assertFalse(MazziPrecostruiti.carta(StaticData.instance().getCommonCards().getCard("Sol Ring")).has("Keywords"));
        // Tutto il catalogo si legge: 16.600 parole spiegate il 23/12/2026
        int spiegate = 0;
        for (final PaperCard c : StaticData.instance().getCommonCards().getUniqueCards()) {
            for (final JsonElement e : MazziPrecostruiti.paroleChiave(c.getRules())) {
                assertFalse(e.getAsJsonObject().get("title").getAsString().isBlank(), c.getName());
                spiegate++;
            }
        }
        assertTrue(spiegate > 15000, "parole spiegate: " + spiegate);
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

    @Test
    void illustrazioniDeiMazziDelGiocatoreEDiTutteLeCarte() {
        editor.rispondi("salvaMazzo", json("{\"nome\":\"Mio\",\"comandanti\":[\"Wyleth, Soul of Steel\"],"
                + "\"carte\":[{\"nome\":\"Mountain\",\"quantita\":98},{\"nome\":\"Delver of Secrets\",\"quantita\":1}]}"));
        final EditorMazzi.Risposta r = SceltaMazzi.editor(editor, "{\"v\":1,\"tipo\":\"precaricaMazzi\"}");
        assertEquals("precaricaMazzi", r.tipo());
        final List<String> percorsi = r.dati().getAsJsonArray("illustrazioni").asList().stream().map(e -> e.getAsString()).toList();
        // Comandante, terra e le due facce di Delver of Secrets, senza doppioni
        assertEquals(4, percorsi.size(), percorsi.toString());
        assertTrue(percorsi.stream().anyMatch(p -> p.endsWith("&face=back")), percorsi.toString());
        for (final String p : percorsi) {
            assertTrue(p.matches("^[a-z0-9]+/[^/?#\\s]+/en\\?format=image&version=art_crop(&face=(front|back))?$"), p);
        }
        // Tutte le carte del catalogo: decine di migliaia di percorsi, nessuno doppio
        final JsonArray tutte = editor.rispondi("tutteLeCarte", new JsonObject()).dati().getAsJsonArray("illustrazioni");
        assertTrue(tutte.size() > 20000, "carte: " + tutte.size());
        assertEquals(tutte.size(), new java.util.HashSet<>(tutte.asList()).size());
    }

    // ---------------------------------------------------------------- lista incollata (Issue #97)

    private EditorMazzi.Risposta incolla(final String testo) {
        final JsonObject d = new JsonObject();
        d.addProperty("testo", testo);
        return editor.rispondi("importaLista", d);
    }

    private static List<String> nomi(final JsonArray a) {
        return a.asList().stream().map(e -> e.isJsonObject()
                ? (e.getAsJsonObject().has("carta") ? e.getAsJsonObject().getAsJsonObject("carta") : e.getAsJsonObject()).get("Name").getAsString()
                : e.getAsString()).toList();
    }

    private static int quante(final JsonObject mazzo, final String nome) {
        for (final var e : mazzo.getAsJsonArray("carte")) {
            final JsonObject o = e.getAsJsonObject();
            if (o.getAsJsonObject("carta").get("Name").getAsString().equals(nome)) {
                return o.get("quantita").getAsInt();
            }
        }
        return 0;
    }

    @Test
    void incollaLaPrimaCartaEIlComandante() {
        final EditorMazzi.Risposta r = incolla("1 Wyleth, Soul of Steel\n1 Sol Ring\n2 Mountain\n1 Carta Inventata FRG\n"
                + "Mountain\n\n// commento\nCreatures (1)\n");
        assertEquals("mazzoImportato", r.tipo(), String.valueOf(r.dati()));
        assertEquals(List.of("Wyleth, Soul of Steel"), nomi(r.dati().getAsJsonArray("comandanti")));
        assertEquals("prima", r.dati().get("comandanteDa").getAsString());
        assertEquals(1, quante(r.dati(), "Sol Ring"));
        assertEquals(3, quante(r.dati(), "Mountain"), "la stessa carta su due righe si somma");
        assertEquals(0, quante(r.dati(), "Wyleth, Soul of Steel"));
        assertEquals(List.of("Carta Inventata FRG"), nomi(r.dati().getAsJsonArray("nonRiconosciute")));
        assertEquals(5, r.dati().get("totale").getAsInt());
        assertFalse(r.dati().has("nome"));
        assertEquals(0, archivio().size(), "incollare non salva niente");
    }

    @Test
    void incollaConLaSezioneCommanderInFondo() {
        // Come Moxfield o Archidekt: il comandante in una sezione a parte, anche in fondo, e una riserva da lasciare fuori
        final EditorMazzi.Risposta r = incolla("Name: Il mio Wyleth\nDeck\n1 Sol Ring\n10 Mountain\n1 Akroma, Angel of Fury\n\n"
                + "Sideboard\n1 Lightning Bolt\n\nCommander\n1 Wyleth, Soul of Steel\n");
        assertEquals("mazzoImportato", r.tipo(), String.valueOf(r.dati()));
        assertEquals(List.of("Wyleth, Soul of Steel"), nomi(r.dati().getAsJsonArray("comandanti")));
        assertEquals("intestazione", r.dati().get("comandanteDa").getAsString());
        assertEquals("Il mio Wyleth", r.dati().get("nome").getAsString());
        assertEquals(1, quante(r.dati(), "Akroma, Angel of Fury"), "una leggendaria nel mazzo resta nel mazzo");
        assertEquals(List.of("Lightning Bolt"), nomi(r.dati().getAsJsonArray("fuori")));
        assertEquals(0, quante(r.dati(), "Lightning Bolt"));
        assertEquals(13, r.dati().get("totale").getAsInt());
    }

    @Test
    void incollaComandanteInFondoSenzaIntestazione() {
        // La prima carta non può essere comandante, l'ultima sì: è lei
        EditorMazzi.Risposta r = incolla("1 Sol Ring\n1 Mountain\n1 Wyleth, Soul of Steel");
        assertEquals("ultima", r.dati().get("comandanteDa").getAsString());
        assertEquals(List.of("Wyleth, Soul of Steel"), nomi(r.dati().getAsJsonArray("comandanti")));
        // La prima carta vince sempre quando può essere comandante, anche se lo è anche l'ultima
        r = incolla("1 Akroma, Angel of Fury\n1 Mountain\n1 Wyleth, Soul of Steel");
        assertEquals(List.of("Akroma, Angel of Fury"), nomi(r.dati().getAsJsonArray("comandanti")));
        assertEquals(1, quante(r.dati(), "Wyleth, Soul of Steel"));
    }

    @Test
    void incollaTestoCheNonEUnaLista() {
        assertEquals("messaggio", incolla("").tipo());
        final EditorMazzi.Risposta r = incolla("ciao come stai\nquesto non è un mazzo");
        assertEquals("messaggio", r.tipo());
        assertTrue(r.dati().get("testo").getAsString().contains("ciao come stai"), String.valueOf(r.dati()));
    }

    @Test
    void incollaLaListaDiUnPrecostruito() {
        // Il giro completo: la lista di un mazzo di Forge, comandante per primo, torna lo stesso mazzo
        final JsonObject arm = editor.rispondi("apriMazzo", json("{\"nome\":\"" + ARM + "\",\"origine\":\"precostruito\"}")).dati();
        final StringBuilder lista = new StringBuilder();
        for (final var c : arm.getAsJsonArray("comandanti")) {
            lista.append("1 ").append(c.getAsJsonObject().get("Name").getAsString()).append('\n');
        }
        for (final var e : arm.getAsJsonArray("carte")) {
            final JsonObject o = e.getAsJsonObject();
            lista.append(o.get("quantita").getAsInt()).append(' ').append(o.getAsJsonObject("carta").get("Name").getAsString()).append('\n');
        }
        final EditorMazzi.Risposta r = incolla(lista.toString());
        assertEquals("mazzoImportato", r.tipo());
        assertEquals(nomi(arm.getAsJsonArray("comandanti")), nomi(r.dati().getAsJsonArray("comandanti")));
        assertEquals(100, r.dati().get("totale").getAsInt());
        assertEquals(0, r.dati().getAsJsonArray("nonRiconosciute").size(), String.valueOf(r.dati().get("nonRiconosciute")));
        assertFalse(r.dati().has("problema"), String.valueOf(r.dati().get("problema")));
    }

    // ---------------------------------------------------------------- versioni grafiche (16/12/2026)

    @Test
    void versioniDiUnaCartaDallaPiuRecente() {
        final EditorMazzi.Risposta r = editor.rispondi("versioniCarta", json("{\"nome\":\"Sol Ring\"}"));
        assertEquals("versioni", r.tipo());
        assertEquals("Sol Ring", r.dati().get("nome").getAsString());
        final JsonArray stampe = r.dati().getAsJsonArray("stampe");
        assertTrue(stampe.size() > 30, "stampe di Sol Ring: " + stampe.size());
        final java.util.Set<String> viste = new java.util.HashSet<>();
        String annoPrima = "9999";
        for (final var e : stampe) {
            final JsonObject o = e.getAsJsonObject();
            assertEquals("Sol Ring", o.get("Name").getAsString());
            final String set = o.get("set").getAsString();
            final String numero = o.get("numero").getAsString();
            assertTrue(viste.add(set + "|" + numero), "doppione " + set + " " + numero);
            assertFalse(o.get("nomeSet").getAsString().isBlank());
            // Dalla più recente: l'anno non cresce mai scorrendo l'elenco
            final String anno = o.get("anno").getAsString();
            assertTrue(anno.compareTo(annoPrima) <= 0, anno + " dopo " + annoPrima);
            annoPrima = anno;
            // L'immagine è quella di questa stampa
            assertTrue(o.get("Scryfall").getAsString().startsWith(set.toLowerCase() + "/"), o.get("Scryfall").getAsString());
        }
        // Il mazzo dice quante versioni ha ogni carta (il numero sul pulsante dell'editor)
        final JsonObject v = editor.rispondi("verificaMazzo", json("{\"nome\":\"X\",\"comandanti\":[\"Wyleth, Soul of Steel\"],"
                + "\"carte\":[{\"nome\":\"Sol Ring\",\"quantita\":1}]}")).dati();
        assertEquals(stampe.size(), v.getAsJsonArray("carte").get(0).getAsJsonObject().get("versioni").getAsInt());
        assertEquals("messaggio", editor.rispondi("versioniCarta", json("{\"nome\":\"Carta Che Non Esiste\"}")).tipo());
    }

    @Test
    void laVersioneSceltaSiSalvaEArrivaAlTavolo() {
        // Una stampa che non è la prima del suo set (Secret Lair ha più Sol Ring): conta il numero, non solo il set
        final JsonArray stampe = editor.rispondi("versioniCarta", json("{\"nome\":\"Sol Ring\"}")).dati().getAsJsonArray("stampe");
        final java.util.Map<String, Integer> perSet = new java.util.HashMap<>();
        JsonObject scelta = null;
        for (final var e : stampe) {
            final String set = e.getAsJsonObject().get("set").getAsString();
            if (perSet.merge(set, 1, Integer::sum) == 2) {
                scelta = e.getAsJsonObject();
                break;
            }
        }
        assertNotNull(scelta, "nessun set con due Sol Ring");
        final String set = scelta.get("set").getAsString();
        final String numero = scelta.get("numero").getAsString();
        final JsonObject salvato = editor.rispondi("salvaMazzo", json("{\"nome\":\"Versioni\",\"comandanti\":[{\"nome\":\"Wyleth, Soul of Steel\",\"set\":\"C20\"}],"
                + "\"carte\":[{\"nome\":\"Sol Ring\",\"set\":\"" + set + "\",\"numero\":\"" + numero + "\",\"quantita\":1},"
                + "{\"nome\":\"Mountain\",\"quantita\":98}]}")).dati();
        final JsonObject anello = carta(salvato, "Sol Ring");
        assertEquals(set, anello.get("set").getAsString());
        assertEquals(numero, anello.get("numero").getAsString());
        // Riaperto dal disco: stessa stampa
        final JsonObject riaperto = editor.rispondi("apriMazzo", json("{\"nome\":\"Versioni\",\"origine\":\"utente\"}")).dati();
        assertEquals(numero, carta(riaperto, "Sol Ring").get("numero").getAsString());
        assertEquals(scelta.get("Scryfall").getAsString(), carta(riaperto, "Sol Ring").getAsJsonObject("carta").get("Scryfall").getAsString());
        // In partita la carta porta la chiave immagine di Forge (CardFactory: nome, set e indice): stessa illustrazione
        final Deck d = archivio().get("Versioni");
        forge.item.PaperCard p = null;
        for (final var e : d.getMain()) {
            if (e.getKey().getName().equals("Sol Ring")) {
                p = e.getKey();
            }
        }
        assertNotNull(p);
        assertEquals(scelta.get("Scryfall").getAsString(), ImmaginiScryfall.percorso(p.getImageKey(false)));
        // Copia e incolla con «(SET) numero» la tiene
        final JsonObject incollato = incolla("1 Wyleth, Soul of Steel\n1 Sol Ring (" + set + ") " + numero + "\n").dati();
        assertEquals(numero, carta(incollato, "Sol Ring").get("numero").getAsString());
        assertEquals(set, carta(incollato, "Sol Ring").get("set").getAsString());
    }

    private static JsonObject carta(final JsonObject mazzo, final String nome) {
        for (final var e : mazzo.getAsJsonArray("carte")) {
            if (e.getAsJsonObject().getAsJsonObject("carta").get("Name").getAsString().equals(nome)) {
                return e.getAsJsonObject();
            }
        }
        throw new AssertionError(nome + " non è nel mazzo");
    }
}
