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

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** Le tappe dell'avvio nel registro che il client legge per riempire la rosa della schermata di caricamento. */
class AvvioTest {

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
    void leTappeVannoNelRegistroDAvvio() throws IOException {
        final Path file = cartella.resolve("ponte-avvio.log");
        System.setProperty("frg.console", file.toString());
        ConsoleSuFile.installa();
        final Avvio barra = new Avvio();
        barra.setMaximum(1000);
        barra.setValue(640);
        barra.setDescription("Caricamento delle carte");
        Avvio.segna("regole");
        System.out.close();
        final String testo = Files.readString(file, StandardCharsets.UTF_8);
        // È il formato che legge client/script/avanzamento.gd
        assertTrue(testo.lines().anyMatch(r -> r.matches("\\[avvio\\] carte 640 \\(\\d+ ms\\)")), testo);
        assertTrue(testo.lines().anyMatch(r -> r.matches("\\[avvio\\] regole \\(\\d+ ms\\)")), testo);
        assertFalse(testo.contains("Caricamento"), testo);
    }

    @Test
    void senzaRegistroNonScriveNiente() {
        final java.io.ByteArrayOutputStream console = new java.io.ByteArrayOutputStream();
        System.setOut(new PrintStream(console, true, StandardCharsets.UTF_8));
        new Avvio().setValue(640);
        Avvio.segna("regole");
        assertTrue(console.toString(StandardCharsets.UTF_8).isEmpty(), "GIOCA.bat e la CI non cambiano");
    }
}
