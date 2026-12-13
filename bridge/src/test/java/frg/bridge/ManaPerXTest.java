package frg.bridge;

import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;

/** Prova a 4 del 13/12/2026 (Leyline Tyrant): riconoscere quando Forge chiede X e di quale colore. */
class ManaPerXTest {

    @BeforeAll
    static void prepara() {
        Ponte.preparaForge(); // testi italiani di Forge, come nella partita
    }

    @Test
    void riconosceIlTitoloDellAnnuncio() {
        assertEquals("any amount of red mana to pay", ManaPerX.annuncio("Scegli any amount of red mana to pay per Leyline Tyrant"));
        assertEquals("X", ManaPerX.annuncio("Scegli X per Fireball"));
        assertNull(ManaPerX.annuncio("Scegli un numero"));
        assertNull(ManaPerX.annuncio(null));
    }

    @Test
    void coloreDiXColor() {
        assertEquals("R", ManaPerX.colore("R"));
        assertEquals("R", ManaPerX.colore("Red"));
        assertEquals("", ManaPerX.colore("BR"));
        assertEquals("", ManaPerX.colore(null));
    }

    @Test
    void senzaPartitaNienteMana() {
        assertNull(ManaPerX.calcola((forge.game.Game) null, null, "Scegli X per Fireball"));
    }
}
