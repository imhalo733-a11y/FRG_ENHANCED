package frg.bridge;

import com.google.gson.JsonObject;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.stream.Stream;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNotSame;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** Il registro della partita senza partita: file, riepilogo in cima, avvisi contati una volta, pulizia. */
class TelemetriaTest {

    @TempDir
    Path cartella;
    private String prima;

    @BeforeEach
    void cartellaDiProva() {
        prima = System.getProperty("frg.registri");
        System.setProperty("frg.registri", cartella.toString());
    }

    @AfterEach
    void ripristina() {
        if (prima == null) {
            System.clearProperty("frg.registri");
        } else {
            System.setProperty("frg.registri", prima);
        }
    }

    @Test
    void registroConRiepilogoInCima() throws IOException {
        final Telemetria t = Telemetria.apri(7, "Rosso semplice contro Bianco semplice");
        assertTrue(t.attiva());
        assertTrue(Files.exists(t.fileInCorso()), "il file c'è già durante la partita");

        final JsonObject prompt = new JsonObject();
        prompt.addProperty("testo", "Priorità: Giocatore");
        t.inviato(1, "prompt", prompt);
        t.inviato(2, "attesa", new JsonObject());
        assertFalse(t.ricevuto("{\"v\":1,\"tipo\":\"comando\",\"dati\":{\"azione\":\"ok\"}}"), "un comando va ai comandi");
        final String errore = "{\"v\":1,\"tipo\":\"erroreClient\",\"dati\":{\"testo\":\"Indice fuori dai limiti\",\"dove\":\"res://script/tavolo.gd:12\"}}";
        assertTrue(t.ricevuto(errore), "un errore del client resta al registro");
        assertTrue(t.ricevuto(errore));
        // Un «controllo» senza partita non vale: si salta, senza falsi allarmi
        assertTrue(t.ricevuto("{\"v\":1,\"tipo\":\"controllo\",\"dati\":{\"n\":2,\"zone\":{},\"pila\":[],\"campo\":[]}}"));

        final Path file = t.chiudi(new Ponte.Esito(true, "IA", 12, 0, 3), null);
        assertNotNull(file);
        assertTrue(file.getFileName().toString().endsWith("_seme7_1-avvisi.txt"), file.toString());
        assertFalse(Files.exists(t.fileInCorso()), "il file «in corso» diventa quello finale");
        final List<String> righe = Files.readAllLines(file, StandardCharsets.UTF_8);
        assertTrue(righe.get(0).startsWith("=== FRG_ENHANCED"), "riepilogo in cima");
        final String testo = String.join("\n", righe);
        assertTrue(testo.contains("vince IA"), testo);
        assertTrue(testo.contains("AVVISI: 1"), testo);
        assertTrue(testo.contains("visto 2 volte"), "lo stesso avviso si conta, non si ripete: " + testo);
        assertTrue(testo.contains("0 confronti tavolo/Forge (1 saltati"), testo);
        assertEquals(1, righe.stream().filter(r -> r.contains("!! ATTENZIONE [")).count(), "una sola riga ATTENZIONE nella cronaca");
        assertTrue(testo.contains("→CLIENT   #1 prompt «Priorità: Giocatore»"), testo);
        assertFalse(testo.contains("#2 attesa"), "i messaggi senza informazioni non riempiono il registro");
        assertTrue(testo.contains("←CLIENT   comando"), testo);
    }

    /** Prova a 4 del 13/12/2026: le chiacchiere dell'IA di Forge sono note, non errori; un errore vero resta errore. */
    @Test
    void rumoreDellIaNonContaComeErrore() throws IOException {
        Telemetria.copiaConsole();
        final Telemetria t = Telemetria.apri(10, "prova");
        System.err.println("Warning: default (ie. inherited from base class) implementation of confirmAction is used by"
                + " Meren of Clan Nel Toth for forge.ai.ability.PermanentCreatureAi. Consider declaring an overloaded method");
        System.err.println("Flat Monte Carlo rollout failed, using the heuristic choice instead: java.lang.RuntimeException:"
                + " Couldn't map Meren of Clan Nel Toth (402)/891761660");
        System.err.println("\tat forge.ai.simulation.GameCopier$CopiedGameObjectMap.map(GameCopier.java:610)");
        System.err.println("\tat forge.ai.simulation.GameCopier.find(GameCopier.java:693)");
        System.err.println("AI Attack declaration invalid, defaulting to: {Wood Elves (400)=Giocatore}");
        System.err.println("hidden has neither ManaCost nor Color");
        System.err.println("Qualcosa di strano nel ponte");
        final String testo = Files.readString(t.chiudi(null, null), StandardCharsets.UTF_8);
        assertTrue(testo.contains("righe di errore del ponte: 1 · note di Forge (rumore noto dell'IA): 4"), testo);
        assertFalse(testo.contains("GameCopier"), "la traccia della simulazione fallita non riempie il registro");
        assertTrue(testo.contains("ERRORE    Qualcosa di strano nel ponte"), testo);
        assertEquals(null, Telemetria.rumoreDiForge("java.lang.NullPointerException"));
        // Prova sulla 0.7.0-alpha.18: 150 righe di avvisi degli script delle carte di Forge
        assertEquals("not found in ability, fallback to Card",
                Telemetria.rumoreDiForge("SVar 'X' not found in ability, fallback to Card (Maddening Hex). Ability is (   )"));
        assertEquals("' not defined in Card (", Telemetria.rumoreDiForge("SVar 'Result' not defined in Card (Neverwinter Hydra)"));
    }

    /** Registro del 27/12/2026: cinque blocchi di 30 secondi erano una nota fra le altre, con «AVVISI: nessuno» in cima. */
    @Test
    void lIaCheGiraAVuotoEUnAvviso() throws IOException {
        Telemetria.copiaConsole();
        final Telemetria t = Telemetria.apri(12, "prova");
        final String riga = "02:29:43 [WARN ] PhaseHandler: AI looped too much with: [Return up to three target land cards.]";
        System.err.println(riga);
        System.err.println(riga);
        final String testo = Files.readString(t.chiudi(null, null), StandardCharsets.UTF_8);
        assertTrue(testo.contains("AVVISI: 1 "), testo);
        assertTrue(testo.contains("[ia-a-vuoto] L'IA ha riprovato 999 volte la stessa mossa"), testo);
        assertTrue(testo.contains("Return up to three target land cards"), testo);
    }

    /** Registro del 23/12/2026: l'IA senza più tempo è un PC lento, non un errore. Le altre TimeoutException restano avvisi. */
    @Test
    void soloIlTempoScadutoDellIaDiventaUnaNota() throws IOException {
        Telemetria.copiaConsole();
        final Telemetria t = Telemetria.apri(11, "prova");
        System.err.println("java.util.concurrent.TimeoutException");
        System.err.println("\tat java.base/java.util.concurrent.FutureTask.get(Unknown Source)");
        System.err.println("\tat forge.ai.AiController.chooseSpellAbilitiesToPlayFromList(AiController.java:3488)");
        System.err.println("\tat forge.game.phase.PhaseHandler.mainLoopStep(PhaseHandler.java:1192)");
        System.err.println("17:54:02 [WARN ] AvailableActions: AvailableActions: heuristic timed out after 550ms; returning true.");
        System.err.println("java.util.concurrent.TimeoutException");
        System.err.println("\tat java.base/java.util.concurrent.FutureTask.get(Unknown Source)");
        System.err.println("\tat frg.bridge.Altro.aspetta(Altro.java:1)");
        final String testo = Files.readString(t.chiudi(null, null), StandardCharsets.UTF_8);
        assertTrue(testo.contains("righe di errore del ponte: 3 · note di Forge (rumore noto dell'IA): 2"), testo);
        assertTrue(testo.contains("finito il tempo per pensare 1 volte · carte giocabili non controllate tutte 1 volte"), testo);
        assertTrue(testo.contains("AVVISI: 1 "), testo);
        assertTrue(testo.contains("frg.bridge.Altro.aspetta"), testo);
        assertFalse(testo.contains("PhaseHandler"), testo);
    }

    /** Prova del 23/12/2026 su un portatile a 2 core: il registro dice quanto è fluido il gioco, e resta l'ultimo messaggio. */
    @Test
    void iTempiDelClientFinisconoNelRiepilogo() throws IOException {
        final Telemetria t = Telemetria.apri(9, "prova");
        final String tempi = "{\"v\":1,\"tipo\":\"tempi\",\"dati\":{\"ridisegni\":{\"n\":%d,\"medio\":12.5,\"p95\":31,\"max\":80.2},"
                + "\"movimento\":{\"n\":900,\"medio\":21.0,\"p95\":34,\"max\":140.0},\"scatti\":7,\"scattiTavolo\":5,\"peggiore\":140.0,\"finestra\":[1366,768],"
                + "\"processore\":\"AMD di prova\",\"core\":2,\"scheda\":\"Radeon di prova\",\"memoria\":3500}}";
        assertTrue(t.ricevuto(tempi.formatted(10)), "i tempi restano al registro");
        assertTrue(t.ricevuto(tempi.formatted(250)));
        final String testo = Files.readString(t.chiudi(null, null), StandardCharsets.UTF_8);
        assertTrue(testo.contains("Motore delle regole e IA: "), testo);
        assertTrue(testo.contains("aggiornarlo costa 12.5 ms in media, 95 volte su 100 sotto 31, al massimo 80.2 (250 misure)"), testo);
        assertFalse(testo.contains("(10 misure)"), "conta l'ultimo messaggio, che ha tutta la partita: " + testo);
        assertTrue(testo.contains("scatti oltre 50 ms: 7 (5 aggiornando il tavolo), il peggiore 140.0 ms"), testo);
        assertTrue(testo.contains("PC: AMD di prova, 2 core, 3500 MB · Radeon di prova · finestra 1366×768"), testo);
        assertTrue(testo.contains("AVVISI: nessuno"), "un PC lento non è un errore delle regole");
    }

    @Test
    void gliScattiPeggioriDiconoQuandoECheCosaSuccedeva() throws IOException {
        final Telemetria t = Telemetria.apri(9, "prova");
        assertTrue(t.ricevuto("{\"v\":1,\"tipo\":\"tempi\",\"dati\":{\"ridisegni\":{\"n\":10,\"medio\":12.5,\"p95\":31,\"max\":80.2},"
                + "\"movimento\":{\"n\":900,\"medio\":21.0,\"p95\":34,\"max\":140.0},\"scatti\":3,\"scattiTavolo\":1,\"peggiore\":140.5,"
                + "\"colpe\":{\"tavolo\":1,\"disegno\":2},\"peggiori\":["
                + "{\"ms\":140.5,\"fa\":0,\"turno\":3,\"fase\":\"MAIN1\",\"piano\":true,\"immagini\":2,\"costi\":{\"disegno\":90.5,\"immagini\":20.0}},"
                + "{\"ms\":60.0,\"fa\":999999999,\"turno\":1,\"fase\":\"UNTAP\",\"piano\":false,\"immagini\":0,\"costi\":{}}],"
                + "\"finestra\":[1366,768],\"processore\":\"AMD\",\"core\":2,\"scheda\":\"Radeon\",\"memoria\":3500}}"));
        final String testo = Files.readString(t.chiudi(null, null), StandardCharsets.UTF_8);
        assertTrue(testo.contains("Scatti, la parte più lunga: disegnare 2 · aggiornare il tavolo 1\n"), testo);
        assertTrue(testo.contains("T3 principale1: 140.5 ms (disegnare 90.5, leggere immagini 20.0, altro 30; immagini lette 2; piano ridipinto)"), testo);
        assertTrue(testo.contains("  00:00 T1 stap: 60.0 ms (altro 60)"), testo);
        assertTrue(testo.indexOf("T1 stap: 60.0") < testo.indexOf("T3 principale1: 140.5"), "in ordine di tempo: " + testo);
    }

    @Test
    void tempiRovinatiNonFermanoIlRegistro() throws IOException {
        final Telemetria t = Telemetria.apri(9, "prova");
        assertTrue(t.ricevuto("{\"v\":1,\"tipo\":\"tempi\",\"dati\":{\"scatti\":7}}"));
        assertTrue(Files.readString(t.chiudi(null, null), StandardCharsets.UTF_8).contains("tempi non leggibili"));
    }

    @Test
    void senzaAvvisiIlNomeDiceOk() throws IOException {
        final Telemetria t = Telemetria.apri(8, "prova");
        final Path file = t.chiudi(null, "interrotta");
        assertTrue(file.getFileName().toString().endsWith("_seme8_ok.txt"), file.toString());
        assertTrue(Files.readString(file).contains("AVVISI: nessuno"));
    }

    /**
     * Difetto della 0.7.0-alpha.51: con un client solo i messaggi partiti e quelli arrivati si contavano su due canali
     * diversi e ogni confronto con il tavolo era saltato. Il confronto vero lo pretende strumenti/prova-partite.sh.
     */
    @Test
    void unClientSoloUsaUnCanaleSolo() {
        final Telemetria t = Telemetria.apri(11, "prova");
        assertSame(t.canale(""), t.canale(""), "senza posto è sempre il canale di «ricevuto»");
        assertNotSame(t.canale(" 1"), t.canale(" 2"), "fra più persone ognuna ha il suo");
        t.chiudi(null, null);
    }

    @Test
    void cartellaVuotaSpegneIlRegistro() {
        System.setProperty("frg.registri", "");
        final Telemetria t = Telemetria.apri(9, "prova");
        assertFalse(t.attiva());
        t.inviato(1, "prompt", new JsonObject());
        assertTrue(t.ricevuto("{\"v\":1,\"tipo\":\"controllo\",\"dati\":{}}"), "anche spento, il controllo non va ai comandi");
        assertEquals(null, t.chiudi(null, null));
    }

    @Test
    void tieneSoloGliUltimiRegistri() throws IOException {
        for (int i = 0; i < Telemetria.REGISTRI_DA_TENERE + 5; i++) {
            Files.writeString(cartella.resolve(String.format("2026-12-%02d_10-00-00_seme1_ok.txt", i + 1)), "x");
        }
        Telemetria.pulisci(cartella);
        try (Stream<Path> s = Files.list(cartella)) {
            final List<String> rimasti = s.map(p -> p.getFileName().toString()).sorted().toList();
            assertEquals(Telemetria.REGISTRI_DA_TENERE, rimasti.size());
            assertEquals("2026-12-06_10-00-00_seme1_ok.txt", rimasti.get(0), "spariscono i più vecchi");
        }
    }

    @Test
    void terreOltreIlLimite() {
        // Prova sulla 0.7.0-alpha.18: due terre nello stesso turno con Ghirapur Orrery (limite 2) sono giuste
        assertEquals(null, Telemetria.esitoTerre(1, 1, false));
        assertEquals("nota", Telemetria.esitoTerre(2, 2, false));
        assertEquals("avviso", Telemetria.esitoTerre(2, 1, false));
        assertEquals("nota", Telemetria.esitoTerre(5, 1, true));
    }
}
