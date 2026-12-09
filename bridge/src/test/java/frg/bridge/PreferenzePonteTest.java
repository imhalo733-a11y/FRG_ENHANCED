package frg.bridge;

import forge.localinstance.properties.ForgePreferences.FPref;
import forge.model.FModel;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertFalse;

/** Preferenze di Forge che il ponte imposta in memoria. */
class PreferenzePonteTest {

    /**
     * CI del 09/12/2026: in una partita a 4 è arrivata «manipulateCardList» (Profetizza con la finestra a
     * trascinamento del desktop), che il ponte non gestisce. Con questa preferenza spenta Forge usa le domande
     * che il ponte sa fare.
     */
    @Test
    void profetizzaSenzaLaFinestraDelDesktop() {
        Ponte.preparaForge();
        assertFalse(FModel.getPreferences().getPrefBoolean(FPref.UI_SELECT_FROM_CARD_DISPLAYS));
    }
}
