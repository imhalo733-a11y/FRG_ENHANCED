package frg.bridge;

import forge.util.Localizer;

import java.io.File;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.regex.Pattern;

/**
 * Apostrofi nei testi italiani di Forge.
 *
 * Forge passa ogni testo tradotto a {@code java.text.MessageFormat}, dove un apostrofo da solo apre una parte
 * «tra virgolette»: l'apostrofo sparisce («Lintelligenza artificiale») e un segnaposto che viene dopo non si
 * riempie più («Lanello tenta {0}» invece del nome del giocatore). Il file inglese scrive gli apostrofi
 * doppi («can''t»), quello italiano no.
 *
 * Finché Forge non unisce la sua correzione (Card-Forge/forge, PR #11913), il ponte copia i file della lingua
 * in una cartella temporanea con gli apostrofi raddoppiati e dice a Forge di leggere quelli. La cartella
 * {@code forge/} non si tocca.
 */
final class TestiItaliani {

    /** Un apostrofo che non fa già parte di una coppia «''». */
    private static final Pattern APOSTROFO_DA_SOLO = Pattern.compile("(?<!')'(?!')");

    private TestiItaliani() { }

    /** Raddoppia gli apostrofi da soli di una riga di un file {@code .properties}; i commenti restano com'erano. */
    static String correggi(final String riga) {
        final String inizio = riga.stripLeading();
        if (inizio.startsWith("#") || inizio.startsWith("!")) {
            return riga;
        }
        return APOSTROFO_DA_SOLO.matcher(riga).replaceAll("''");
    }

    /**
     * Scrive in una cartella temporanea l'inglese (la lingua di riserva di Forge) e la lingua scelta con gli
     * apostrofi raddoppiati e la fa caricare a Forge. Restituisce la cartella, o null se qualcosa va storto:
     * allora restano i testi originali.
     */
    static File installa(final File cartellaLingue, final String lingua) {
        try {
            final Path dove = Files.createTempDirectory("frg-lingue");
            dove.toFile().deleteOnExit();
            for (final String nome : new String[] {"en-US", lingua}) {
                final File origine = new File(cartellaLingue, nome + ".properties");
                // ISO-8859-1 legge e riscrive ogni byte così com'è: cambiano solo gli apostrofi (un byte ASCII)
                final String testo = Files.readString(origine.toPath(), StandardCharsets.ISO_8859_1);
                final StringBuilder corretto = new StringBuilder(testo.length() + 512);
                for (final String riga : testo.split("\n", -1)) {
                    if (corretto.length() > 0) {
                        corretto.append('\n');
                    }
                    corretto.append(correggi(riga));
                }
                final Path file = dove.resolve(nome + ".properties");
                Files.writeString(file, corretto, StandardCharsets.ISO_8859_1);
                file.toFile().deleteOnExit();
            }
            // Forge ricarica i testi solo se la lingua cambia: prima l'inglese, poi quella scelta
            final String percorso = dove.toString() + File.separator;
            Localizer.getInstance().setLanguage("en-US", percorso);
            Localizer.getInstance().setLanguage(lingua, percorso);
            return dove.toFile();
        } catch (final IOException | RuntimeException e) {
            System.err.println("[ponte] Testi con gli apostrofi non corretti: " + e);
            return null;
        }
    }
}
