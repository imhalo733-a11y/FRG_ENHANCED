package frg.bridge;

import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Locale;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** L'invito al tavolo (Fase 9, Issue #138) e gli indirizzi che ci vanno dentro. */
class InvitoTest {

    private static final byte[] CHIAVE = {1, -2, 3, -4, 5, -6, 7, -8, 9, -10};

    @Test
    void siRileggeUgualeConQuattroIndirizziENonConUnSegnoCambiato() {
        for (int quanti = 1; quanti <= Invito.INDIRIZZI_MAX; quanti++) {
            final List<String> indirizzi = List.of("203.0.113.255", "192.168.1.20", "100.101.102.103", "10.0.0.1").subList(0, quanti);
            final String codice = new Invito(indirizzi, 41414, CHIAVE).codice();
            final Invito letto = Invito.leggi("  " + codice.toLowerCase(Locale.ROOT).replace("-", " - ") + "\n");
            assertEquals(indirizzi, letto.indirizzi());
            assertEquals(41414, letto.porta());
            assertArrayEquals(CHIAVE, letto.chiave());
            final char primo = codice.charAt(6);
            final String rotto = codice.substring(0, 6) + (primo == 'A' ? 'B' : 'A') + codice.substring(7);
            assertThrows(IllegalArgumentException.class, () -> Invito.leggi(rotto));
        }
    }

    @Test
    void unTestoQualsiasiNonEUnInvito() {
        for (final String s : List.of("", "ciao", "AAAA-AAAA", "CAAA-0000", "https://example.com")) {
            assertThrows(IllegalArgumentException.class, () -> Invito.leggi(s), s);
        }
    }

    /** Scritto per sbaglio in un registro, un invito non deve dire né la chiave né gli indirizzi. */
    @Test
    void nonSiMostraNeiRegistri() {
        final String s = new Invito(List.of("203.0.113.7"), 41414, CHIAVE).toString();
        assertFalse(s.contains("203") || s.contains("-2"), s);
    }

    @Test
    void riconosceTailscaleEGliIndirizziSbagliati() {
        assertTrue(Rete.diTailscale("100.64.0.1"));
        assertTrue(Rete.diTailscale("100.127.255.1"));
        assertFalse(Rete.diTailscale("100.128.0.1"));
        assertFalse(Rete.diTailscale("192.168.1.1"));
        assertTrue(Rete.valido("203.0.113.7"));
        assertFalse(Rete.valido("203.0.113.256"));
        assertFalse(Rete.valido("<html>"));
    }
}
