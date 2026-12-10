package frg.bridge;

import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Le frasi di legalità di {@code forge.deck.DeckFormat#getDeckConformanceProblem} sono in inglese e senza soggetto
 * («should have at least 99 cards»): qui diventano frasi italiane complete per l'editor dei mazzi (Fase 7, Issue #22).
 * Una frase che non conosciamo passa così com'è, preceduta da «Forge:», invece di sparire.
 */
final class ProblemiMazzo {

    private ProblemiMazzo() { }

    private static final Pattern ALMENO = Pattern.compile("^should have at least (\\d+) cards$");
    private static final Pattern AL_MASSIMO = Pattern.compile("^should have no more than (\\d+) cards$");
    private static final Pattern COPIE = Pattern.compile("^must not contain more than (\\d+) copies of the card (.+)$");
    private static final Pattern INESISTENTE = Pattern.compile("^contains the nonexisting card (.+)$");

    static String traduci(final String p) {
        final String t = p.trim();
        Matcher m = ALMENO.matcher(t);
        if (m.matches()) {
            return "Servono almeno " + m.group(1) + " carte oltre al comandante.";
        }
        m = AL_MASSIMO.matcher(t);
        if (m.matches()) {
            return "Al massimo " + m.group(1) + " carte oltre al comandante.";
        }
        m = COPIE.matcher(t);
        if (m.matches()) {
            return "«" + m.group(2) + "»: al massimo " + m.group(1) + (m.group(1).equals("1") ? " copia." : " copie.");
        }
        m = INESISTENTE.matcher(t);
        if (m.matches()) {
            return "Forge non conosce la carta «" + m.group(1) + "».";
        }
        if (t.startsWith("contains one or more cards that do not match the commanders color identity:")) {
            return "Carte fuori dai colori del comandante:" + elenco(t);
        }
        if (t.startsWith("contains the following illegal cards:")) {
            return "Carte non ammesse in Commander:" + elenco(t);
        }
        return switch (t) {
            case "has too many commanders" -> "Troppi comandanti.";
            case "has an illegal commander" -> "Questa carta non può essere il comandante.";
            case "has an illegal commander partnership" -> "Questi due comandanti non possono stare insieme.";
            case "is not selected" -> "Nessun mazzo.";
            default -> t.isEmpty() ? "" : (Character.isUpperCase(t.charAt(0)) ? t : "Forge: " + t);
        };
    }

    /** Le righe dopo i due punti, una carta per riga, in un elenco con i trattini. */
    private static String elenco(final String t) {
        final StringBuilder sb = new StringBuilder();
        final String[] righe = t.substring(t.indexOf(':') + 1).split("\n");
        for (final String r : righe) {
            if (!r.isBlank()) {
                sb.append("\n– ").append(r.trim());
            }
        }
        return sb.toString();
    }
}
