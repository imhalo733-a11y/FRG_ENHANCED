package frg.bridge;

import forge.localinstance.properties.ForgeConstants;
import forge.localinstance.properties.ForgePreferences.FPref;
import forge.model.FModel;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;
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

    /**
     * Registro del 23/12/2026 su un portatile lento: scaduto il tempo, Forge segnava giocabili anche carte che non si
     * potevano pagare. Il tempo è fisso e più lungo di quello che Forge calcola da solo (al massimo 1500 ms).
     */
    @Test
    void tempoPerCercareLeCarteGiocabili() {
        Ponte.preparaForge();
        assertEquals("2000", FModel.getPreferences().getPref(FPref.YIELD_AVAILABLE_ACTIONS_BUDGET_MS));
    }

    /** Seconda prova della Fase 7: le carte hanno sempre il nome originale, anche nei messaggi di Forge. */
    @Test
    void nomiDelleCarteInOriginale() {
        Ponte.preparaForge();
        assertEquals("Lathliss, Dragon Queen", forge.util.CardTranslation.getTranslatedName("Lathliss, Dragon Queen"));
    }

    /**
     * Prova a 4 del 13/12/2026: «Annulla» con la priorità riavvolgeva la partita (Dragon's Hoard già sul campo
     * tornata in mano). Il «Torna indietro» di Forge resta spento.
     */
    @Test
    void nienteTornaIndietroDopoUnaGiocata() {
        Ponte.preparaForge();
        assertEquals(ForgeConstants.UNDO_MODE_OFF, FModel.getPreferences().getPref(FPref.UI_UNDO_MODE));
    }

    /**
     * Richiesta del responsabile (16/12/2026): «Concludi il turno» non si interrompe più quando un'IA lancia una
     * magia o attacca. Le altre interruzioni di Forge restano spente come da sue preferenze predefinite.
     */
    @Test
    void concludiIlTurnoSenzaInterruzioni() {
        Ponte.preparaForge();
        assertFalse(FModel.getPreferences().getPrefBoolean(FPref.YIELD_INTERRUPT_ON_OPPONENT_SPELL));
        assertFalse(FModel.getPreferences().getPrefBoolean(FPref.YIELD_INTERRUPT_ON_ATTACKERS));
        assertFalse(FModel.getPreferences().getPrefBoolean(FPref.YIELD_INTERRUPT_ON_TARGETING));
        assertFalse(FModel.getPreferences().getPrefBoolean(FPref.YIELD_INTERRUPT_ON_TRIGGERS));
        assertFalse(FModel.getPreferences().getPrefBoolean(FPref.YIELD_INTERRUPT_ON_REVEAL));
        assertFalse(FModel.getPreferences().getPrefBoolean(FPref.YIELD_INTERRUPT_ON_MASS_REMOVAL));
    }

    /**
     * Partite del 26/12/2026: mazzi e mani iniziali sono sempre casuali, anche se sul PC c'è un Forge con queste
     * opzioni accese (il ponte legge le sue preferenze). La seconda si guarda dove la usa la partita.
     */
    @Test
    void mescolamentoSenzaAiuti() {
        Ponte.preparaForge();
        assertFalse(Ponte.regoleCommander().isAllowCheatShuffle());
        assertFalse(forge.StaticData.instance().getFilteredHandsEnabled());
    }
}
