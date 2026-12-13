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

    @Test
    void senzaAvvisiIlNomeDiceOk() throws IOException {
        final Telemetria t = Telemetria.apri(8, "prova");
        final Path file = t.chiudi(null, "interrotta");
        assertTrue(file.getFileName().toString().endsWith("_seme8_ok.txt"), file.toString());
        assertTrue(Files.readString(file).contains("AVVISI: nessuno"));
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
}
