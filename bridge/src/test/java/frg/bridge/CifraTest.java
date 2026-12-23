package frg.bridge;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** Il canale cifrato fra chi ospita e un amico (Fase 9, Issue #138). */
class CifraTest {

    private final byte[] chiave = Invito.nuovaChiave();
    private final byte[] saleAmico = Cifra.nuovoSale();
    private final byte[] saleTavolo = Cifra.nuovoSale();
    private Cifra tavolo;
    private Cifra amico;

    @BeforeEach
    void collega() {
        tavolo = Cifra.tavolo(chiave, saleAmico, saleTavolo);
        amico = Cifra.amico(chiave, saleAmico, saleTavolo);
    }

    private static byte[] cifrato(final Cifra c, final String testo) {
        final List<byte[]> l = new ArrayList<>();
        c.invia(testo, l::add);
        return l.get(0);
    }

    @Test
    void siCapisconoNeiDueVersiAncheConUnMessaggioGrande() {
        final String grande = "{\"carta\":\"Città àèì\"}".repeat(20_000);
        final byte[] m = cifrato(tavolo, grande);
        assertTrue(m.length < grande.length() / 10, "compresso: " + m.length);
        assertEquals(grande, amico.apri(m));
        assertEquals("ciao", tavolo.apri(cifrato(amico, "ciao")));
        assertEquals("", tavolo.apri(cifrato(amico, "")));
    }

    @Test
    void ilTestoNonSiLeggeEDueVolteLoStessoMessaggioNonEUguale() {
        final byte[] uno = cifrato(tavolo, "la mano di chi ospita");
        final byte[] due = cifrato(tavolo, "la mano di chi ospita");
        assertFalse(new String(uno, StandardCharsets.ISO_8859_1).contains("mano"));
        assertFalse(Arrays.equals(uno, due));
    }

    @Test
    void conUnAltraChiaveNonSiApreNiente() {
        final Cifra estraneo = Cifra.amico(Invito.nuovaChiave(), saleAmico, saleTavolo);
        assertNull(tavolo.apri(cifrato(estraneo, "fammi entrare")));
        assertNull(estraneo.apri(cifrato(tavolo, "la mano di chi ospita")));
    }

    @Test
    void messaggiCambiatiRipetutiORimandatiIndietroNonValgono() {
        final byte[] m = cifrato(amico, "primo");
        final byte[] toccato = m.clone();
        toccato[20] ^= 1;
        assertNull(tavolo.apri(toccato));
        assertNull(amico.apri(m), "rimandato a chi l'ha scritto");
        assertEquals("primo", tavolo.apri(m));
        assertNull(tavolo.apri(m), "ripetuto");
        assertNull(tavolo.apri(new byte[5]));
    }
}
