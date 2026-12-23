package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonObject;
import forge.game.card.Card;
import forge.game.card.CardPlayOption;
import forge.game.phase.PhaseType;
import forge.game.player.Player;
import forge.game.spellability.SpellAbility;
import forge.game.zone.ZoneType;

import java.util.List;

/**
 * Le carte in esilio che un giocatore ha il permesso di giocare, e fino a quando (partita del responsabile del
 * 23/12/2026: Dragonhawk aveva esiliato due carte giocabili e non se n'era accorto). Il client le mette accanto alla mano.
 *
 * Il permesso c'è anche quando adesso non le puoi pagare o non è il momento: se la carta si può giocare subito lo dice
 * «agibili», come per la mano. La scadenza viene dalla durata scritta nella carta che dà il permesso.
 */
final class DallEsilio {

    /** Finisce con il turno in corso. */
    static final String QUESTO_TURNO = "questoTurno";
    /** Vale ancora durante il tuo prossimo turno, poi finisce. */
    static final String ANCHE_PROSSIMO_TURNO = "ancheProssimoTurno";
    /** Finisce quando comincia il tuo prossimo turno. */
    static final String FINO_AL_PROSSIMO_TURNO = "finoAlProssimoTurno";
    /** Dura finché resta in esilio, o finché dura la carta che dà il permesso: non c'è un turno da dire. */
    static final String SENZA_SCADENZA = "";

    private static final List<String> DALLA_PIU_CORTA =
            List.of(QUESTO_TURNO, FINO_AL_PROSSIMO_TURNO, ANCHE_PROSSIMO_TURNO, SENZA_SCADENZA);

    private DallEsilio() { }

    /** {@code [{"carta": id, "scadenza": "..."}]}, nell'ordine in cui sono state esiliate. */
    static JsonArray calcola(final Player io) {
        final JsonArray r = new JsonArray();
        // Anche le carte di un altro giocatore: stanno nel suo esilio, ma il permesso può essere tuo
        for (final Player p : io.getGame().getPlayers()) {
            for (final Card c : p.getCardsIn(ZoneType.Exile)) {
                final String scadenza = scadenza(c, io);
                if (scadenza != null) {
                    final JsonObject o = new JsonObject();
                    o.addProperty("carta", c.getId());
                    o.addProperty("scadenza", scadenza);
                    r.add(o);
                }
            }
        }
        return r;
    }

    /** Null se non la puoi giocare. Con più permessi vale quello che dura di più. */
    private static String scadenza(final Card c, final Player io) {
        // Permessi che la carta ha da sé: predetta, tramata, in avventura
        if (io.equals(c.getOwner()) && (c.isForetold() || c.isPlotted() || c.isOnAdventure())) {
            return SENZA_SCADENZA;
        }
        String migliore = null;
        for (final CardPlayOption permesso : c.mayPlay(io)) {
            if (!permesso.grantsZonePermissions()) {
                continue;
            }
            final String s = durata(permesso.getHost(), c, io);
            if (migliore == null || DALLA_PIU_CORTA.indexOf(s) > DALLA_PIU_CORTA.indexOf(migliore)) {
                migliore = s;
            }
        }
        return migliore;
    }

    /** La durata di un effetto (EffectEffect di Forge): senza «Duration» finisce con il turno. */
    private static String durata(final Card fonte, final Card esiliata, final Player io) {
        final SpellAbility sa = fonte.getEffectSourceAbility();
        if (sa == null || !fonte.isInZone(ZoneType.Command)) {
            return SENZA_SCADENZA; // una carta in campo che dà il permesso finché c'è
        }
        final var fase = io.getGame().getPhaseHandler();
        final boolean mioTurno = fase.isPlayerTurn(io);
        return switch (sa.getParamOrDefault("Duration", "EOT")) {
            case "EOT", "EndOfTurn", "UntilEndOfTurn", "UntilHostLeavesPlayOrEOT", "UntilEndOfCombat" -> QUESTO_TURNO;
            case "UntilYourNextEndStep" -> mioTurno && fase.getPhase().isBefore(PhaseType.END_OF_TURN) ? QUESTO_TURNO : ANCHE_PROSSIMO_TURNO;
            // Dato nel tuo turno vale anche nel prossimo; quando il prossimo è arrivato, resta solo quello.
            // Il turno del permesso è quello in cui la carta è finita in esilio: degli effetti Forge non lo segna
            case "UntilTheEndOfYourNextTurn", "UntilEndOfCombatYourNextTurn" ->
                    mioTurno && esiliata.getTurnInZone() < fase.getTurn() ? QUESTO_TURNO : ANCHE_PROSSIMO_TURNO;
            case "UntilYourNextTurn", "UntilYourNextUpkeep" -> FINO_AL_PROSSIMO_TURNO;
            default -> SENZA_SCADENZA;
        };
    }
}
