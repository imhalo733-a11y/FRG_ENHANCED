package frg.bridge;

import forge.util.Localizer;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** Apostrofi nei testi italiani di Forge (Issue #38): «L'intelligenza», non «Lintelligenza». */
class TestiItalianiTest {

    @BeforeAll
    static void prepara() {
        Ponte.preparaForge(); // installa già la copia corretta dei testi
    }

    @Test
    void raddoppiaSoloGliApostrofiDaSoli() {
        assertEquals("lblTheRingTempts=L''anello tenta {0}", TestiItaliani.correggi("lblTheRingTempts=L'anello tenta {0}"));
        assertEquals("lblAICantPlayCards=AI can''t play these cards well",
                TestiItaliani.correggi("lblAICantPlayCards=AI can''t play these cards well"));
        assertEquals("x=segnalini ''{0}'' a {1}", TestiItaliani.correggi("x=segnalini '{0}' a {1}"));
        assertEquals("# commento con l'apostrofo", TestiItaliani.correggi("# commento con l'apostrofo"));
    }

    @Test
    void forgeMostraGliApostrofiEINomi() {
        final Localizer l = Localizer.getInstance();
        assertTrue(l.getMessage("lblAICantPlayCards").startsWith("L'intelligenza artificiale"),
                l.getMessage("lblAICantPlayCards"));
        assertEquals("L'anello tenta Dani", l.getMessage("lblTheRingTempts", "Dani"));
        // Le lettere accentate restano intatte
        assertTrue(l.getMessage("lblAICantPlayCards").contains("non è in grado"), l.getMessage("lblAICantPlayCards"));
        // L'inglese, lingua di riserva di Forge, resta com'era
        assertEquals("AI can't play these cards well", l.getEnglishMessage("lblAICantPlayCards"));
    }
}
