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
    private static final Pattern SEGNAPOSTO_C = Pattern.compile("%s");
    private static final Pattern SEGNAPOSTO_GRAFFE = Pattern.compile("\\{\\d+\\}");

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
     * Segnaposto «%s» della traduzione italiana dove l'inglese usa «{0}»: MessageFormat non li riempie
     * («%s, hai vinto il lancio della moneta» invece del nome; prova del 09/12/2026). Diventano {0}, {1}… in ordine.
     * Le righe che hanno già le graffe, o il cui inglese non le ha, restano com'erano.
     */
    static String segnaposti(final String riga, final java.util.Map<String, String> inglese) {
        final int uguale = riga.indexOf('=');
        if (uguale < 0 || !riga.contains("%s") || SEGNAPOSTO_GRAFFE.matcher(riga).find()) {
            return riga;
        }
        final String chiave = riga.substring(0, uguale).strip();
        final String en = inglese.get(chiave);
        if (en == null || !en.contains("{0}")) {
            return riga;
        }
        final java.util.regex.Matcher m = SEGNAPOSTO_C.matcher(riga.substring(uguale + 1));
        final StringBuilder valore = new StringBuilder();
        int n = 0;
        while (m.find()) {
            m.appendReplacement(valore, "{" + n++ + "}");
        }
        m.appendTail(valore);
        return riga.substring(0, uguale + 1) + valore.toString().strip();
    }

    /** Chiave → valore delle righe di un file .properties (senza commenti). */
    private static java.util.Map<String, String> valori(final String testo) {
        final java.util.Map<String, String> r = new java.util.HashMap<>();
        for (final String riga : testo.split("\n", -1)) {
            final int uguale = riga.indexOf('=');
            if (uguale > 0 && !riga.stripLeading().startsWith("#")) {
                r.put(riga.substring(0, uguale).strip(), riga.substring(uguale + 1));
            }
        }
        return r;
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
            final java.util.Map<String, String> inglese = valori(Files.readString(
                    new File(cartellaLingue, "en-US.properties").toPath(), StandardCharsets.ISO_8859_1));
            for (final String nome : new String[] {"en-US", lingua}) {
                final File origine = new File(cartellaLingue, nome + ".properties");
                // ISO-8859-1 legge e riscrive ogni byte così com'è: cambiano solo apostrofi e segnaposti (ASCII)
                final String testo = Files.readString(origine.toPath(), StandardCharsets.ISO_8859_1);
                final boolean tradotto = !"en-US".equals(nome);
                final java.util.Map<String, String> nostri = tradotto ? aggiunti() : java.util.Map.of();
                final StringBuilder corretto = new StringBuilder(testo.length() + 512);
                for (final String riga : testo.split("\n", -1)) {
                    if (corretto.length() > 0) {
                        corretto.append('\n');
                    }
                    corretto.append(correggi(tradotto ? segnaposti(sostituisci(riga, nostri), inglese) : riga));
                }
                // Chiavi che l'italiano non ha proprio: in fondo al file (altrimenti Forge userebbe l'inglese)
                final java.util.Map<String, String> presenti = valori(testo);
                for (final java.util.Map.Entry<String, String> e : nostri.entrySet()) {
                    if (!presenti.containsKey(e.getKey())) {
                        corretto.append('\n').append(correggi(e.getKey() + "=" + e.getValue()));
                    }
                }
                final Path file = dove.resolve(nome + ".properties");
                Files.writeString(file, corretto, StandardCharsets.ISO_8859_1);
                file.toFile().deleteOnExit();
            }
            // Forge ricarica i testi solo se la lingua cambia: prima l'inglese, poi quella scelta
            final String percorso = dove.toString() + File.separator;
            Localizer.getInstance().setLanguage("en-US", percorso);
            Localizer.getInstance().setLanguage(lingua, percorso);
            possessivoItaliano();
            return dove.toFile();
        } catch (final IOException | RuntimeException e) {
            System.err.println("[ponte] Testi con gli apostrofi non corretti: " + e);
            return null;
        }
    }

    /** Nostre traduzioni (file testi-it-aggiunti.properties, UTF-8), già nei byte che Forge si aspetta. */
    static java.util.Map<String, String> aggiunti() {
        final java.util.Map<String, String> r = new java.util.LinkedHashMap<>();
        try (java.io.InputStream in = TestiItaliani.class.getResourceAsStream("testi-it-aggiunti.properties")) {
            if (in == null) {
                return r;
            }
            final String testo = new String(in.readAllBytes(), StandardCharsets.UTF_8);
            for (final String riga : testo.split("\n")) {
                final int uguale = riga.indexOf('=');
                if (uguale > 0 && !riga.stripLeading().startsWith("#")) {
                    // Il file di Forge è UTF-8 letto come ISO-8859-1: si scrivono gli stessi byte
                    final String valore = riga.substring(uguale + 1).strip();
                    r.put(riga.substring(0, uguale).strip(),
                            new String(valore.getBytes(StandardCharsets.UTF_8), StandardCharsets.ISO_8859_1));
                }
            }
        } catch (final IOException e) {
            System.err.println("[ponte] Traduzioni aggiunte non lette: " + e);
        }
        return r;
    }

    /** La riga con la nostra traduzione al posto di quella di Forge, se la chiave è fra le nostre. */
    static String sostituisci(final String riga, final java.util.Map<String, String> nostri) {
        final int uguale = riga.indexOf('=');
        if (uguale <= 0 || riga.stripLeading().startsWith("#")) {
            return riga;
        }
        final String chiave = riga.substring(0, uguale).strip();
        final String nostro = nostri.get(chiave);
        return nostro == null ? riga : chiave + "=" + nostro;
    }

    /**
     * Possessivo italiano. Forge (LangItalian.getPossesive) aggiunge «'s» come in inglese, ma i testi italiani
     * dicono già «{1} di {0}»: «le carte in grimorio di IA 2's» (prova del 10/12/2026). Il ponte mette al suo
     * posto una lingua che restituisce il nome così com'è. {@code Lang} non ha un metodo per cambiarla: si usa la
     * riflessione sul suo campo privato, senza toccare forge/.
     */
    static void possessivoItaliano() {
        try {
            final java.lang.reflect.Field campo = forge.util.Lang.class.getDeclaredField("instance");
            campo.setAccessible(true);
            if (campo.get(null) instanceof forge.util.lang.LangItalian) {
                campo.set(null, new PossessivoItaliano());
            }
        } catch (final ReflectiveOperationException | RuntimeException e) {
            System.err.println("[ponte] Possessivo italiano non corretto: " + e);
        }
    }

    /** Il testo come arriva al client: «di tu» corretto, parole inglesi dei blocchi e delle carte in italiano. */
    static String pronto(final String testo) {
        return testo == null ? null : sacrifici(carteDaScartare(blocchi(diTu(testo))));
    }

    private static final Pattern CARD = Pattern.compile("\\b(\\d+) cards?\\b(?= da scartare)");

    /** «Scegli 1 card da scartare» → «Scegli 1 carta da scartare»: Forge mette il tipo del costo in inglese. */
    static String carteDaScartare(final String testo) {
        return CARD.matcher(testo).replaceAll(m -> m.group(1) + ("1".equals(m.group(1)) ? " carta" : " carte"));
    }

    private static final Pattern SACRIFICA = Pattern.compile("Seleziona (\\d+) (permanent|creature|land|artifact)/i per sacrifica\\.");
    private static final java.util.Map<String, String[]> TIPI = java.util.Map.of("permanent", new String[] {"permanente", "permanenti"},
            "creature", new String[] {"creatura", "creature"}, "land", new String[] {"terra", "terre"},
            "artifact", new String[] {"artefatto", "artefatti"});

    /** «Seleziona 2 permanent/i per sacrifica.» (Annichilatore, prova del 23/12/2026) → «Sacrifica 2 permanenti.» */
    static String sacrifici(final String testo) {
        return SACRIFICA.matcher(testo).replaceAll(m ->
                "Sacrifica " + m.group(1) + " " + TIPI.get(m.group(2))["1".equals(m.group(1)) ? 0 : 1] + ".");
    }

    private static final String CARTA = "(.+?)(?: \\(\\d+\\))?";
    private static final Pattern BLOCCO_QUANTI =
            Pattern.compile("^" + CARTA + " cannot be blocked with (\\d+) creatures you've assigned$");
    private static final Pattern BLOCCO_DEVE_ANCORA = Pattern.compile("^" + CARTA + " must still block " + CARTA + "\\.$");
    private static final Pattern BLOCCO_DEVE = Pattern.compile("^" + CARTA + " must block .*$");
    private static final Pattern BLOCCO_DA_SOLA = Pattern.compile("^" + CARTA + " can't block alone\\.$");
    private static final Pattern BLOCCO_MASSIMO =
            Pattern.compile("^No more than (\\d+) creatures can block each combat\\.$");

    /**
     * Perché Forge rifiuta i blocchi (CombatUtil.validateBlocks): frasi scritte in inglese nel codice, quindi
     * fuori dai file della lingua. Prova di Dani del 23/12/2026: due volte «Kozilek cannot be blocked with 1
     * creatures you've assigned» (minacciare) senza capire perché il blocco non partiva.
     */
    static String blocchi(final String testo) {
        java.util.regex.Matcher m = BLOCCO_QUANTI.matcher(testo);
        if (m.matches()) {
            return "1".equals(m.group(2))
                    ? "Una creatura sola non può bloccare " + m.group(1) + ": aggiungine un'altra o togli il blocco."
                    : m.group(2) + " creature non possono bloccare " + m.group(1) + ": cambia quante ne usi.";
        }
        m = BLOCCO_DEVE_ANCORA.matcher(testo);
        if (m.matches()) {
            return m.group(1) + " deve bloccare anche " + m.group(2) + ".";
        }
        m = BLOCCO_DEVE.matcher(testo);
        if (m.matches()) {
            return m.group(1) + " deve bloccare un attaccante.";
        }
        m = BLOCCO_DA_SOLA.matcher(testo);
        if (m.matches()) {
            return m.group(1) + " non può bloccare da sola: serve un'altra creatura che blocca.";
        }
        m = BLOCCO_MASSIMO.matcher(testo);
        return m.matches() ? "In questo combattimento possono bloccare al massimo " + m.group(1) + " creature." : testo;
    }

    /** Zone di Forge al maschile (al femminile le altre), come le scrive in minuscolo la traduzione italiana. */
    private static final java.util.Map<String, String> ZONE_DI_TU = java.util.Map.of(
            "grimorio", "tuo grimorio", "cimitero", "tuo cimitero", "campo di battaglia", "tuo campo di battaglia",
            "esilio", "tuo esilio", "mano", "tua mano", "comando", "tua zona di comando", "posta", "tua posta");
    private static final Pattern ZONA_DI_TU = Pattern.compile(
            "\\b(in )?(grimorio|cimitero|campo di battaglia|esilio|mano|comando|posta) di tu\\b");

    /**
     * «le carte in grimorio di tu» → «le carte nel tuo grimorio» (prova del 16/12/2026, Chaos Warp). Forge mette
     * «tu» al posto del nome quando la zona è tua, ma il testo italiano dice «{zona} di {giocatore}»: per gli
     * altri giocatori va bene («in grimorio di IA 2»), per te no. Si corregge il testo già pronto, prima di
     * mandarlo al client.
     */
    static String diTu(final String testo) {
        if (testo == null || !testo.contains(" di tu")) {
            return testo;
        }
        final java.util.regex.Matcher m = ZONA_DI_TU.matcher(testo);
        final StringBuilder r = new StringBuilder();
        while (m.find()) {
            final String tuo = ZONE_DI_TU.get(m.group(2));
            final String articolo = m.group(1) != null
                    ? (tuo.startsWith("tuo") ? "nel " : "nella ")
                    : (tuo.startsWith("tuo") ? "il " : "la ");
            m.appendReplacement(r, java.util.regex.Matcher.quoteReplacement(articolo + tuo));
        }
        m.appendTail(r);
        return r.toString();
    }

    /** «IA 2» resta «IA 2»: il «di» lo mette già il testo italiano. */
    static final class PossessivoItaliano extends forge.util.lang.LangItalian {
        @Override
        public String getPossesive(final String name) {
            return name;
        }
    }
}
