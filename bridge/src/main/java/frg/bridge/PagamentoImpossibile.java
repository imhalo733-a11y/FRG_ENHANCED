package frg.bridge;

import forge.card.mana.ManaCostShard;
import forge.game.Game;
import forge.game.ability.ApiType;
import forge.game.card.Card;
import forge.game.cost.CostPart;
import forge.game.cost.CostSacrifice;
import forge.game.cost.CostTap;
import forge.game.mana.ManaCostBeingPaid;
import forge.game.player.Player;
import forge.game.replacement.ReplacementEffect;
import forge.game.replacement.ReplacementType;
import forge.game.spellability.SpellAbility;
import forge.game.trigger.Trigger;
import forge.game.trigger.TriggerType;
import forge.game.trigger.WrappedAbility;
import forge.game.zone.ZoneType;
import forge.gamemodes.match.input.InputPayMana;

import java.util.List;

/**
 * «Puoi pagare {5}{R}{R}» quando non puoi (registro di Dani, 23/12/2026: Hellkite Charger con al massimo un mana).
 *
 * Risponde sì solo se è certo che il mana non basta. Conta il massimo che potresti avere, senza guardare i colori:
 * il mana in riserva più uno per ogni fonte semplice (si tappa o si sacrifica, e dà un mana). Appena c'è qualcosa che
 * non sa contare con certezza (una fonte che dà più mana, che costa vita o altro mana, una carta che raddoppia il mana,
 * un costo pagabile con i punti vita) risponde no e la domanda resta: una domanda in più è meglio di una giocata persa.
 *
 * Il costo è quello che Forge sta già facendo pagare, quindi con riduzioni e aumenti applicati.
 */
final class PagamentoImpossibile {

    /** Le zone da cui Forge lascia usare le fonti di mana mentre si paga (PlayerControllerHuman.ACTIONABLE_PAYMENT_ZONES). */
    private static final List<ZoneType> ZONE = List.of(ZoneType.Hand, ZoneType.Battlefield, ZoneType.Graveyard,
            ZoneType.Exile, ZoneType.Command);

    private PagamentoImpossibile() {
    }

    /** L'effetto in risoluzione chiede a «chi» del mana che di sicuro non può avere? Solo lettura. */
    static boolean certo(final Player chi) {
        final SpellAbility pagata = chi.getPaidForSA();
        if (pagata == null || !inRisoluzione(chi.getGame(), pagata)) {
            return false;
        }
        final int serve = minimo(pagata.getManaCostBeingPaid(), chi);
        return serve > 0 && serve > massimo(chi);
    }

    /**
     * Si paga per l'effetto che si sta risolvendo, non per una magia lanciata mentre se ne risolve un'altra: lì
     * «Annulla» rinuncia al lancio, e quella scelta resta al giocatore.
     */
    private static boolean inRisoluzione(final Game partita, final SpellAbility pagata) {
        SpellAbility r = partita.getStack().getResolvingAbility();
        if (r instanceof WrappedAbility w) {
            r = w.getWrappedAbility();
        }
        final SpellAbility p = pagata instanceof WrappedAbility w ? w.getWrappedAbility() : pagata;
        return r != null && r.getRootAbility() == p.getRootAbility();
    }

    /** Quanto mana serve come minimo; 0 se si può pagare anche in altro modo. */
    static int minimo(final ManaCostBeingPaid costo, final Player chi) {
        // Con K'rrik il nero si paga con i punti vita, come il mana di Phyrexia
        if (costo == null || costo.containsPhyrexianMana() || costo.getXcounter() > 0 || chi.hasKeyword("PayLifeInsteadOf:B")) {
            return 0;
        }
        int serve = 0;
        for (final ManaCostShard simbolo : costo.getDistinctShards()) {
            serve += costo.getUnpaidShards(simbolo); // {2/R} vale uno: basta un mana rosso
        }
        return serve;
    }

    /** Il mana che «chi» può avere al massimo, o Integer.MAX_VALUE se non si può dire con certezza. */
    static int massimo(final Player chi) {
        int fonti = 0;
        boolean incerte = false;
        for (final ZoneType zona : ZONE) {
            for (final Card c : chi.getCardsIn(zona).threadSafeIterable()) {
                final List<SpellAbility> usabili = InputPayMana.getAllManaAbilities(c, chi);
                if (!usabili.stream().allMatch(PagamentoImpossibile::semplice)) {
                    return Integer.MAX_VALUE;
                }
                if (!usabili.isEmpty()) {
                    fonti++; // usandone una la carta è tappata o sacrificata: le altre non contano
                }
                incerte |= potrebbeAccendersi(c, zona, usabili);
            }
        }
        for (final Player altro : chi.getGame().getPlayers()) {
            if (altro != chi && fonteDiTutti(altro)) {
                return Integer.MAX_VALUE;
            }
        }
        // Senza nessuna fonte da usare non può cambiare più niente: resta il mana in riserva
        if (fonti > 0 && (incerte || manaInPiu(chi.getGame()))) {
            return Integer.MAX_VALUE;
        }
        return chi.getManaPool().totalMana() + fonti;
    }

    /** Si tappa o si sacrifica, non costa altro, e dà un solo mana. */
    private static boolean semplice(final SpellAbility sa) {
        if (sa.getApi() != ApiType.Mana || sa.getSubAbility() != null || !"1".equals(sa.getParamOrDefault("Amount", "1"))) {
            return false;
        }
        final String mana = sa.getParamOrDefault("Produced", "").strip();
        if (mana.isEmpty() || mana.contains(" ") && !mana.startsWith("Combo ") || mana.startsWith("Special")) {
            return false;
        }
        final List<CostPart> costo = sa.getPayCosts().getCostParts();
        return !costo.isEmpty() && costo.stream().allMatch(p -> p instanceof CostTap
                || p instanceof CostSacrifice && p.payCostFromSource());
    }

    /**
     * Una fonte ora spenta che usandone un'altra potrebbe accendersi, per una condizione. Non quelle già tappate, e
     * non quelle che da questa zona non funzionano (le terre in mano).
     */
    private static boolean potrebbeAccendersi(final Card c, final ZoneType zona, final List<SpellAbility> usabili) {
        for (final SpellAbility sa : c.getManaAbilities()) {
            final boolean giaTappata = c.isTapped() && sa.getPayCosts().hasTapCost();
            if (!usabili.contains(sa) && !giaTappata && sa.getRestrictions().getZone() == zona) {
                return true;
            }
        }
        return false;
    }

    /** Un avversario ha una fonte che può usare chiunque (Mana Cache)? */
    private static boolean fonteDiTutti(final Player altro) {
        for (final Card c : altro.getCardsIn(ZoneType.Battlefield).threadSafeIterable()) {
            for (final SpellAbility sa : c.getManaAbilities()) {
                if (sa.hasParam("Activator")) {
                    return true;
                }
            }
        }
        return false;
    }

    /** C'è una carta che, quando si usa una fonte, può dare altro mana (Mirari's Wake, Wild Growth, Mana Reflection)? */
    private static boolean manaInPiu(final Game partita) {
        for (final Player p : partita.getPlayers()) {
            for (final ZoneType zona : List.of(ZoneType.Battlefield, ZoneType.Command, ZoneType.Graveyard, ZoneType.Exile)) {
                for (final Card c : p.getCardsIn(zona).threadSafeIterable()) {
                    for (final ReplacementEffect r : c.getReplacementEffects()) {
                        if (r.zonesCheck(p.getZone(zona))
                                && (r.getMode() == ReplacementType.ProduceMana || r.getMode() == ReplacementType.Tap)) {
                            return true;
                        }
                    }
                    for (final Trigger t : c.getTriggers()) {
                        if (t.zonesCheck(p.getZone(zona))
                                && (t.getMode() == TriggerType.TapsForMana || t.getMode() == TriggerType.ManaAdded
                                || t.getMode() == TriggerType.Taps || t.getMode() == TriggerType.TapAll)) {
                            return true;
                        }
                    }
                }
            }
        }
        return false;
    }
}
