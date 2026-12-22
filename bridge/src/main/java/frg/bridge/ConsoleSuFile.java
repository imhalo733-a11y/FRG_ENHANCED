package frg.bridge;

import java.io.FileOutputStream;
import java.io.IOException;
import java.io.PrintStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;

/**
 * Console del ponte in un file (pacchetto per Windows, 16/12/2026).
 *
 * Nel pacchetto «clicchi e giochi» il ponte lo avvia GIOCA.exe con {@code javaw.exe}, senza finestra: quello che il
 * ponte scrive sulla console non lo vedrebbe nessuno. Con {@code -Dfrg.console=FILE} la console finisce in quel file
 * (di solito {@code registri/ponte-avvio.log}), da mandare se il ponte non parte o si chiude da solo: un errore prima
 * della partita, quando il registro della partita non è ancora aperto, resta solo lì.
 *
 * Il file dell'avvio precedente diventa {@code ponte-avvio-precedente.log}, così una seconda apertura non cancella
 * l'errore della prima. Senza la proprietà non cambia niente: GIOCA.bat e la CI usano la console di sempre.
 */
final class ConsoleSuFile {

    /** Vero quando la console va nel file: chi copia la console (Telemetria) deve scrivere in UTF-8 come lui. */
    private static volatile boolean attiva;

    private ConsoleSuFile() { }

    static boolean attiva() {
        return attiva;
    }

    /** Per le prove: dopo aver rimesso la console di prima. */
    static void spegni() {
        attiva = false;
    }

    /** Manda System.out e System.err nel file indicato da {@code -Dfrg.console}, se c'è. Restituisce il file, o null. */
    static Path installa() {
        final String p = System.getProperty("frg.console");
        if (p == null || p.isBlank()) {
            return null;
        }
        final Path file = Path.of(p).toAbsolutePath();
        try {
            if (file.getParent() != null) {
                Files.createDirectories(file.getParent());
            }
            if (Files.exists(file)) {
                final String nome = file.getFileName().toString();
                final int punto = nome.lastIndexOf('.');
                final String precedente = punto > 0
                        ? nome.substring(0, punto) + "-precedente" + nome.substring(punto)
                        : nome + "-precedente";
                Files.move(file, file.resolveSibling(precedente), StandardCopyOption.REPLACE_EXISTING);
            }
            final PrintStream uscita = new PrintStream(new FileOutputStream(file.toFile()), true, StandardCharsets.UTF_8);
            // La riga dell'avvio prima di spostare la console: così è sempre la prima del file, anche se un altro thread
            // (l'IA di Forge) sta scrivendo proprio adesso
            uscita.println("[ponte] Avvio del " + LocalDateTime.now().format(DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm:ss"))
                    + " · Java " + System.getProperty("java.version") + " (" + System.getProperty("java.vendor") + ")"
                    + " · " + System.getProperty("os.name") + " " + System.getProperty("os.version")
                    + " · memoria massima " + Runtime.getRuntime().maxMemory() / (1024 * 1024) + " MB");
            System.setOut(uscita);
            System.setErr(uscita);
            attiva = true;
            uscita.println("[ponte] Cartella di Forge: " + Ponte.forgeDir());
            return file;
        } catch (final IOException | RuntimeException e) {
            System.err.println("[ponte] Console non scrivibile in " + file + ": " + e);
            return null;
        }
    }
}
