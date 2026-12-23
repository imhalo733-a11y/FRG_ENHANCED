package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonNull;
import com.google.gson.JsonObject;
import forge.game.Game;
import forge.game.GameEntity;
import forge.game.card.Card;
import forge.game.combat.CombatUtil;
import forge.game.event.GameEvent;
import forge.game.event.GameEventTurnPhase;
import forge.game.keyword.Keyword;
import forge.game.phase.PhaseType;
import forge.game.player.Player;
import forge.game.player.PlayerView;
import forge.game.staticability.StaticAbility;
import forge.game.staticability.StaticAbilityCantAttackBlock;
import forge.game.zone.ZoneType;

import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

/**
 * Perché Forge salta il tuo attacco quando una tua creatura sembrava pronta (registro del beta tester, 20/12/2026: Blor
 * the Impervious, appena portato a 12/12, non poteva attaccare l'unico avversario rimasto per il segnalino di Promise
 * of Loyalty, e il gioco diceva solo «nessuna tua creatura può attaccare adesso»).
 *
 * Guarda solo le creature stappate, non appena entrate e senza Defender: le altre il client le spiega già da solo.
 */
final class AttaccoSaltato {

    private AttaccoSaltato() { }

    /** I dati di «attaccoSaltato» se in questi eventi comincia la tua dichiarazione degli attacchi e Forge la salta; altrimenti null. */
    static JsonObject negliEventi(final List<GameEvent> eventi, final Game partita, final PlayerView io) {
        if (partita == null || io == null) {
            return null;
        }
        for (final GameEvent e : eventi) {
            if (e instanceof GameEventTurnPhase f && f.phase() == PhaseType.COMBAT_DECLARE_ATTACKERS && io.equals(f.playerTurn())) {
                for (final Player p : partita.getPlayers()) {
                    if (p.getId() == io.getId()) {
                        return calcola(p);
                    }
                }
            }
        }
        return null;
    }

    /** Null se puoi attaccare, o se nessuna creatura è fermata da qualcosa di diverso dal tap e dalla debolezza da evocazione. */
    static JsonObject calcola(final Player io) {
        final List<Player> avversari = new ArrayList<>();
        for (final GameEntity d : CombatUtil.getAllPossibleDefenders(io)) {
            if (d instanceof Player p) {
                avversari.add(p);
            }
        }
        if (avversari.isEmpty()) {
            return null;
        }
        Card fermata = null;
        int altre = 0;
        for (final Card c : io.getCardsIn(ZoneType.Battlefield)) {
            if (!c.isCreature() || c.isTapped() || c.isPhasedOut()
                    || avversari.stream().allMatch(a -> CombatUtil.isAttackerSick(c, a) || fermaDaMuro(c, a))) {
                continue;
            }
            if (avversari.stream().anyMatch(a -> CombatUtil.canAttack(c, a))) {
                return null;
            }
            if (fermata == null) {
                fermata = c;
            } else {
                altre++;
                // Si nomina la più forte: è quella con cui si voleva attaccare
                if (c.getNetPower() > fermata.getNetPower()) {
                    fermata = c;
                }
            }
        }
        if (fermata == null) {
            return null;
        }
        final JsonObject r = new JsonObject();
        r.addProperty("carta", fermata.getId());
        r.addProperty("altre", altre);
        // Con un solo avversario rimasto si dice chi: contro un altro la creatura potrebbe attaccare
        r.add("avversario", avversari.size() == 1 ? new com.google.gson.JsonPrimitive(avversari.get(0).getId()) : JsonNull.INSTANCE);
        final JsonArray cause = new JsonArray();
        cause(fermata, avversari).forEach(cause::add);
        r.add("cause", cause);
        return r;
    }

    /** Una creatura con Defender non attacca mai: non c'è niente da spiegare, e l'avviso tornerebbe a ogni turno. */
    private static boolean fermaDaMuro(final Card creatura, final Player avversario) {
        final StaticAbility regola = StaticAbilityCantAttackBlock.findCantAttackAbility(creatura, avversario);
        return regola != null && regola.isKeyword(Keyword.DEFENDER);
    }

    /** I nomi delle carte che la fermano. Vuoto se Forge non sa dire quale, o se è una carta a faccia in giù. */
    private static Set<String> cause(final Card creatura, final List<Player> avversari) {
        final Set<String> nomi = new LinkedHashSet<>();
        for (final Player a : avversari) {
            final StaticAbility regola = StaticAbilityCantAttackBlock.findCantAttackAbility(creatura, a);
            if (regola == null) {
                continue;
            }
            // Un effetto che dura nel tempo sta su una carta finta («Promise of Loyalty's Effect»): conta chi l'ha creato
            final Card effetto = regola.getHostCard();
            final Card carta = effetto.getEffectSource() == null ? effetto : effetto.getEffectSource();
            if (!carta.isFaceDown()) {
                nomi.add(carta.getName());
            }
        }
        return nomi;
    }
}
