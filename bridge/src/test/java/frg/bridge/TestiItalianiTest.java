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
    void segnapostiAllItalianaDiventanoGraffe() {
        final java.util.Map<String, String> en = java.util.Map.of("a", "{0}, you have won the coin toss.",
                "b", "Select %s", "c", "{0} and {1}");
        assertEquals("a={0}, hai vinto il lancio della moneta.",
                TestiItaliani.segnaposti("a= %s, hai vinto il lancio della moneta.", en));
        assertEquals("b=Seleziona %s", TestiItaliani.segnaposti("b=Seleziona %s", en)); // l'inglese non usa {0}
        assertEquals("c={0} e {1}", TestiItaliani.segnaposti("c=%s e %s", en));
        assertEquals("c={1} e {0}", TestiItaliani.segnaposti("c={1} e {0}", en));
    }

    @Test
    void forgeScriveIlNomeDiChiVinceLaMoneta() {
        assertEquals("Dani, hai vinto il lancio della moneta.",
                Localizer.getInstance().getMessage("lblYouHaveWonTheCoinToss", "Dani"));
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

    @Test
    void testiRimastiInIngleseSonoInItaliano() {
        // Prova del 10/12/2026: il riquadro «Tocca a te» mostrava la spiegazione in inglese
        final String t = Localizer.getInstance().getMessage("lblWhyAttackSick", "Reggente Squarciatuono");
        assertTrue(t.startsWith("Reggente Squarciatuono non può attaccare"), t);
        assertTrue(Localizer.getInstance().getMessage("lblWhyAttackTapped", "Orso").contains("è tappata"));
        // Una chiave che l'italiano di Forge non ha proprio
        assertEquals("Vuoi concludere la fase di combattimento?",
                Localizer.getInstance().getMessage("lblDoYouWantEndCombat"));
        // Seconda prova del 10/12/2026: «Giocatore ha attivato X - Scegli una modalità» diventa «Hai attivato X»
        assertEquals("Hai attivato Atsushi: scegli una modalità",
                Localizer.getInstance().getMessage("lblPlayerActivatedCardChooseMode", "Giocatore", "Atsushi"));
    }

    @Test
    void possessivoSenzaApostrofoEsse() {
        // «Stai guardando le carte in grimorio di IA 2's» (prova del 10/12/2026)
        final String t = Localizer.getInstance().getMessage("lblLookCardInPlayerZone",
                forge.util.Lang.getInstance().getPossesive("IA 2"), "grimorio");
        assertEquals("Stai guardando le carte in grimorio di IA 2", t);
    }

    @Test
    void zonaDiTuDiventaTua() {
        // «Stai guardando le carte in grimorio di tu» (prova del 16/12/2026, Chaos Warp)
        final String t = Localizer.getInstance().getMessage("lblLookCardInPlayerZone",
                forge.util.Lang.getInstance().getPossesive("tu"), "grimorio");
        assertEquals("Stai guardando le carte nel tuo grimorio", TestiItaliani.diTu(t));
        assertEquals("Non ci sono carte nella tua mano", TestiItaliani.diTu(Localizer.getInstance()
                .getMessage("lblThereNoCardInPlayerZone", "tu", "mano")));
        assertEquals("Non ci sono carte in cimitero di IA 2", Localizer.getInstance()
                .getMessage("lblThereNoCardInPlayerZone", "IA 2", "cimitero"));
        assertEquals("il tuo campo di battaglia", TestiItaliani.diTu("campo di battaglia di tu"));
        // Gli altri testi restano com'erano
        assertEquals("in grimorio di IA 2", TestiItaliani.diTu("in grimorio di IA 2"));
        assertEquals("Il mazzo di tuo fratello", TestiItaliani.diTu("Il mazzo di tuo fratello"));
    }
}
