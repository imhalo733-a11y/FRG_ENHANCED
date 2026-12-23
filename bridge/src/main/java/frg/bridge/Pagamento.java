package frg.bridge;

import com.google.gson.JsonObject;
import forge.game.Game;
import forge.game.card.Card;
import forge.game.spellability.SpellAbility;
import forge.game.zone.ZoneType;
import forge.util.Localizer;

/**
 * Che cosa stai pagando quando Forge chiede «Paga il costo in mana» (prova di Dani sulla 0.7.0-alpha.20, 15/12/2026).
 *
 * Forge mostra sempre gli stessi pulsanti «Auto» e «Annulla», ma «Annulla» fa cose diverse:
 * - «magia»: stai lanciando una magia (la carta è già nella zona Pila ma non è ancora un oggetto della pila):
 *   Annulla la riporta in mano;
 * - «abilita»: stai attivando un'abilità: Annulla la toglie;
 * - «effetto»: Forge sta risolvendo qualcosa che ti chiede se vuoi pagare («you may pay {5}{R}{R}» di Hellkite
 *   Charger, «a meno che paghi» delle neutralizzazioni): Annulla vuol dire «non pago».
 * Il client usa «tipo» per scrivere sul pulsante che cosa fa davvero.
 *
 * Per le abilità controlla anche le condizioni di risoluzione (SpellAbilityCondition, «ConditionCheckSVar» di
 * Spinerock Knoll: «se un avversario ha subito 7 o più danni in questo turno»): se adesso non sono soddisfatte,
 * pagando non succederà nulla, e «condizione» riporta il testo dell'abilità per avvisare il giocatore.
 */
final class Pagamento {

    private Pagamento() {
    }

    /** null se il testo non è una richiesta di pagamento del mana o se manca la partita. */
    static JsonObject calcola(final Game partita, final String testo, final int idCarta) {
        if (partita == null || testo == null || !testo.contains(Localizer.getInstance().getMessage("lblPayManaCost"))) {
            return null;
        }
        final Card carta = idCarta < 0 ? null : partita.findById(idCarta);
        final JsonObject r = new JsonObject();
        if (partita.getStack().isResolving()) {
            r.addProperty("tipo", "effetto");
            return r;
        }
        if (carta != null && carta.isInZone(ZoneType.Stack) && partita.getStack().getSpellMatchingHost(carta) == null) {
            r.addProperty("tipo", "magia");
            return r;
        }
        r.addProperty("tipo", "abilita");
        final SpellAbility senzaEffetto = carta == null ? null : abilitaSenzaEffetto(carta, testo);
        if (senzaEffetto != null) {
            r.addProperty("condizione", senzaEffetto.toString());
        }
        return r;
    }

    /**
     * Che cosa fa «Annulla» quando Forge chiede di scegliere carte, non mana (prova di Dani del 23/12/2026: con
     * Hazoret's Monument «puoi scartare una carta» si rifiutava premendo «Annulla»):
     * - «effetto»: si sta risolvendo qualcosa, quindi dire no lascia tutto com'è e la partita va avanti;
     * - «magia»: la scelta è un costo della magia che stai lanciando, quindi il lancio si annulla.
     * null negli altri casi: il client lascia la scritta di Forge.
     */
    static String annullare(final Game partita, final int idCarta) {
        if (partita == null) {
            return null;
        }
        if (partita.getStack().isResolving()) {
            return "effetto";
        }
        final Card carta = idCarta < 0 ? null : partita.findById(idCarta);
        return carta != null && carta.isInZone(ZoneType.Stack) && partita.getStack().getSpellMatchingHost(carta) == null
                ? "magia" : null;
    }

    /**
     * L'abilità di «carta» che si sta pagando (Forge scrive «carta - testo dell'abilità» prima della richiesta,
     * InputPayManaOfCostPayment.getMessage) se ha condizioni di risoluzione che adesso non sono soddisfatte.
     */
    static SpellAbility abilitaSenzaEffetto(final Card carta, final String testo) {
        for (final SpellAbility sa : carta.getSpellAbilities()) {
            final String descrizione = sa.toString();
            if (descrizione == null || descrizione.isBlank() || !testo.contains(" - " + descrizione)) {
                continue;
            }
            // Senza chi la attiva Forge non sa valutare la condizione (e scrive un avviso): meglio tacere
            if (sa.getConditions() == null || sa.getActivatingPlayer() == null) {
                return null;
            }
            return sa.metConditions() ? null : sa;
        }
        return null;
    }
}
