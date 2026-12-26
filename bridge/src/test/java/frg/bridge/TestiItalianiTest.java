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

    @Test
    void inizioPartitaEScartoInItaliano() {
        // Prova del 23/12/2026: «IA sta andando per primo. Giocatore, stai andando 2º.»
        final Localizer l = Localizer.getInstance();
        assertEquals("comincia", l.getMessage("lblIsGoingFirst"));
        assertEquals("giochi per", l.getMessage("lblYouAreGoing"));
        // «Seleziona altre1 card da scartare.» (Hazoret's Monument)
        assertEquals("Scegli 1 carta da scartare.",
                TestiItaliani.pronto(l.getMessage("lblSelectNMoreTargetTypeCardToDiscard", "1", "card")));
        assertEquals("Scegli 2 carte da scartare.",
                TestiItaliani.pronto(l.getMessage("lblSelectNMoreTargetTypeCardToDiscard", "2", "card")));
        final String due = String.format(l.getMessage("lblSelectNumTargetToAction", "permanent", "sacrifica"), 2);
        assertEquals("Sacrifica 2 permanenti.", TestiItaliani.pronto(due));
        assertEquals("Sacrifica 1 creatura.", TestiItaliani.pronto("Seleziona 1 creature/i per sacrifica."));
    }

    @Test
    void bloccoRifiutatoSpiegatoInItaliano() {
        // Prova del 23/12/2026: Kozilek ha minacciare e la risposta di Forge era in inglese
        assertEquals("Una creatura sola non può bloccare Kozilek, the Great Distortion: aggiungine un'altra o togli il blocco.",
                TestiItaliani.pronto("Kozilek, the Great Distortion (135) cannot be blocked with 1 creatures you've assigned"));
        assertEquals("3 creature non possono bloccare Orso: cambia quante ne usi.",
                TestiItaliani.pronto("Orso (5) cannot be blocked with 3 creatures you've assigned"));
        assertEquals("Orso deve bloccare anche Lupo.", TestiItaliani.pronto("Orso (5) must still block Lupo (7)."));
        assertEquals("Orso deve bloccare un attaccante.", TestiItaliani.pronto(
                "Orso (5) must block an attacker, but has not been assigned to block any."));
        assertEquals("Orso non può bloccare da sola: serve un'altra creatura che blocca.",
                TestiItaliani.pronto("Orso (5) can't block alone."));
        assertEquals("In questo combattimento possono bloccare al massimo 2 creature.",
                TestiItaliani.pronto("No more than 2 creatures can block each combat."));
        assertEquals("Scegli una carta", TestiItaliani.pronto("Scegli una carta"));
    }

    @Test
    void testiStortiDellePartiteAutomatiche() {
        // Issue #142: le frasi viste nei registri di 30 partite automatiche del 23/12/2026
        final Localizer l = Localizer.getInstance();
        assertEquals("Scegli le creature che bloccano Orso (7) oppure tocca un altro attaccante.",
                l.getMessage("lblSelectBlocker") + "Orso (7) " + l.getMessage("lblOrSelectBlockTarget"));
        assertEquals("Scegli una carta dal tuo grimorio",
                TestiItaliani.pronto(l.getMessage("lblSelectCardFromPlayerZone", "tu", "grimorio")));
        assertEquals("Scegli una carta dal cimitero di IA 2",
                TestiItaliani.pronto(l.getMessage("lblSelectCardFromPlayerZone", "IA 2", "cimitero")));
        assertEquals("Scegli 2 carte dalla tua mano",
                TestiItaliani.pronto(l.getMessage("lblSelectNumCardFromPlayerZone", "2", "tu", "mano")));
        assertEquals("Scegli 1 carta da scartare: a fine turno puoi tenere in mano al massimo 7 carte.",
                TestiItaliani.pronto(l.getMessage("lblSelectCardsToDiscardHandDownMaximum", "1", "7")));
        assertEquals("Stai guardando le carte nell'esilio di IA", TestiItaliani.pronto("Stai guardando le carte in esilio di IA"));
        assertEquals("Scegli la carta o le carte da mettere sul campo di battaglia",
                TestiItaliani.pronto("Scegli la carta o le carte da mettere in campo di battaglia"));
        assertEquals("Puoi selezionare fino a 1 carta in più.", TestiItaliani.pronto("Puoi selezionare fino a 1 carta/e in più."));
        assertEquals("Vuoi pescare una carta?", TestiItaliani.pronto(l.getMessage("lblDoYouWantDrawCards", "a  card")));
        assertEquals("Sacrifica 1 nontoken artifact.", TestiItaliani.pronto("Seleziona 1 nontoken artifact/i per sacrifica."));
        assertEquals("Vuoi pagare {E}{E}{E}?\n(Hai 7 {E})", TestiItaliani.pronto("Pay {E}{E}{E}?\n(Hai 7 {E})"));
        assertEquals("Vuoi pagare {2} per Offspring?", TestiItaliani.pronto("Pay for Offspring? {2}"));
        assertEquals("Quante volte vuoi pagare {1}{W} per Multikicker?", TestiItaliani.pronto("Choose Amount for Multikicker: {1}{W}"));
        assertEquals("Hai più permanenti leggendari di nome «Mizzix»: scegli quello che resta in campo, gli altri vanno nel cimitero.",
                TestiItaliani.pronto("You have multiple legendary permanents named \"Mizzix\" in play.\n\n"
                        + "Choose the one to stay on battlefield (the rest will be moved to graveyard)"));
        assertEquals("Scegli Blood token da sacrificare (da scegliere ancora: 2)", l.getMessage("lblSelectATargetToSacrifice", "Blood token", "2"));
        assertEquals("Vuoi cercare nel tuo grimorio?", TestiItaliani.pronto(l.getMessage("lblSearchPlayerZoneConfirm", "tu", "grimorio")));
        assertEquals("Metti Orso in cima o in fondo al tuo grimorio?", l.getMessage("lblPutCardOnTopOrBottomLibrary", "Orso"));
        // I testi delle carte restano in inglese
        assertEquals("Select target creature", TestiItaliani.pronto("Select target creature"));
    }

    @Test
    void laPilaSceltaStaInUnaRiga() {
        // Partita automatica con seme 40014: una carta per riga più un a capo in fondo, e l'avviso perdeva la fine
        assertEquals("Fact or Fiction (IA): IA sceglie la Pila 1: Guttersnipe, Worn Powerstone",
                TestiItaliani.pronto("Fact or Fiction (IA): IA sceglie la Pila 1:\nGuttersnipe\nWorn Powerstone\n"));
        assertEquals("Steam Augury (IA 1): IA 1 sceglie la Pila 1: (Pila vuota)",
                TestiItaliani.pronto("Steam Augury (IA 1): IA 1 sceglie la Pila 1:\n(Pila vuota)\n"));
    }

    @Test
    void votiLeggibiliSenzaRigheVuote() {
        assertEquals("IA vota Planeswalk\nVoti attuali: Planeswalk 2 (Giocatore, IA)",
                TestiItaliani.pronto("IA vota Planeswalk\r\nVoti attuali:{Planeswalk=[Giocatore, IA]}"));
        assertEquals("Voti attuali: Planeswalk 1 (IA 1); Chaos 2 (IA 2, IA 3)",
                TestiItaliani.pronto("Voti attuali:{Planeswalk=[IA 1], Chaos=[IA 2, IA 3]}"));
    }

    @Test
    void sceltaSenzaDomandaInItaliano() {
        // Partita del 26/12/2026: Outpost Siege chiedeva «Choose»
        assertEquals("Scegli", TestiItaliani.pronto("Choose"));
        // Le domande scritte sulla carta restano in inglese, come il resto del suo testo
        assertEquals("Choose an offer", TestiItaliani.pronto("Choose an offer"));
    }
}
