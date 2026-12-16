package frg.bridge;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

import java.io.IOException;
import java.io.PrintStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** La console del ponte in un file, per il pacchetto Windows: righe nel file, avvio precedente conservato. */
class ConsoleSuFileTest {

    @TempDir
    Path cartella;
    private PrintStream out;
    private PrintStream err;

    @BeforeEach
    void ricorda() {
        out = System.out;
        err = System.err;
    }

    @AfterEach
    void ripristina() {
        System.setOut(out);
        System.setErr(err);
        System.clearProperty("frg.console");
        ConsoleSuFile.spegni();
    }

    @Test
    void senzaProprietaNonCambiaNiente() {
        System.clearProperty("frg.console");
        assertNull(ConsoleSuFile.installa());
        assertTrue(System.out == out && System.err == err, "GIOCA.bat e la CI tengono la console di sempre");
    }

    @Test
    void consoleNelFileEAvvioPrecedenteConservato() throws IOException {
        final Path file = cartella.resolve("registri").resolve("ponte-avvio.log");
        System.setProperty("frg.console", file.toString());

        assertEquals(file, ConsoleSuFile.installa());
        assertTrue(ConsoleSuFile.attiva(), "il registro della partita copia la console in UTF-8 come il file");
        System.out.println("[ponte] prima apertura àèì");
        System.err.println("[ponte] un errore della prima apertura");
        String testo = Files.readString(file, StandardCharsets.UTF_8);
        assertTrue(testo.startsWith("[ponte] Avvio del "), testo);
        assertTrue(testo.contains("Java " + System.getProperty("java.version")), testo);
        assertTrue(testo.contains("prima apertura àèì"), "accenti in UTF-8: " + testo);
        assertTrue(testo.contains("un errore della prima apertura"), "anche System.err: " + testo);

        System.out.close();
        assertEquals(file, ConsoleSuFile.installa());
        System.out.println("[ponte] seconda apertura");
        testo = Files.readString(file, StandardCharsets.UTF_8);
        assertTrue(testo.contains("seconda apertura") && !testo.contains("prima apertura"), testo);
        final String precedente = Files.readString(file.resolveSibling("ponte-avvio-precedente.log"), StandardCharsets.UTF_8);
        assertTrue(precedente.contains("un errore della prima apertura"), "l'errore della prima volta resta: " + precedente);
        System.out.close();
    }
}
