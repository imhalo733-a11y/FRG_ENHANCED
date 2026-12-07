package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonNull;
import com.google.gson.JsonObject;
import com.google.gson.JsonPrimitive;
import forge.card.ColorSet;
import forge.card.mana.ManaCost;
import forge.game.GameEntityView;
import forge.game.GameView;
import forge.game.card.CardView.CardStateView;
import forge.game.card.CardView;
import forge.game.combat.CombatView;
import forge.game.player.PlayerView;
import forge.game.spellability.StackItemView;
import forge.gamemodes.net.DeltaPacket;
import forge.trackable.TrackableCollection;
import forge.trackable.TrackableObject;
import forge.trackable.TrackableProperty;
import forge.trackable.TrackableTypes.TrackableType;
import forge.trackable.TrackableTypes;
import forge.util.collect.FCollection;

import java.lang.reflect.RecordComponent;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

/**
 * Converte valori di Forge in JSON secondo protocol/README.md.
 *
 * Le proprietà degli oggetti seguono la stessa forma che Forge usa in rete
 * (DeltaSyncManager.toNetworkValue): riferimenti come id, collezioni come elenchi di id,
 * lo stato di una carta come numero d'ordine. Il resto diventa testo, numeri o strutture.
 */
final class JsonValori {

    private JsonValori() { }

    /** Nome del tipo di oggetto nel protocollo. */
    static String tipo(final Object o) {
        if (o instanceof CardStateView) return "statoCarta";
        if (o instanceof CardView) return "carta";
        if (o instanceof PlayerView) return "giocatore";
        if (o instanceof StackItemView) return "pila";
        if (o instanceof GameView) return "partita";
        return o == null ? "?" : o.getClass().getSimpleName();
    }

    static String tipoDaChiave(final int chiave) {
        return switch (DeltaPacket.getTypeFromDeltaKey(chiave)) {
            case DeltaPacket.TYPE_CARD_VIEW -> "carta";
            case DeltaPacket.TYPE_PLAYER_VIEW -> "giocatore";
            case DeltaPacket.TYPE_STACK_ITEM_VIEW -> "pila";
            case DeltaPacket.TYPE_GAME_VIEW -> "partita";
            case DeltaPacket.TYPE_CSV -> "statoCarta";
            default -> "?";
        };
    }

    /** Id con cui un oggetto compare nel protocollo (per lo stato carta: idCarta × 16 + stato). */
    static int idProtocollo(final TrackableObject o) {
        return DeltaPacket.getIdFromDeltaKey(DeltaPacket.makeDeltaKey(o));
    }

    /**
     * Proprietà attuali di un oggetto: quelle scritte più quelle che Forge ha messo in attesa.
     * Durante un'azione Forge «congela» alcune proprietà (la zona, per esempio) e le scrive dopo:
     * leggere solo l'oggetto darebbe valori vecchi. Stesso principio di DeltaSyncManager.mergeDelayedProps.
     */
    static Map<TrackableProperty, Object> effettive(final TrackableObject o) {
        final Map<TrackableProperty, Object> r = new java.util.EnumMap<>(TrackableProperty.class);
        r.putAll(o.getProps());
        if (o.getTracker() != null) {
            r.putAll(o.getTracker().getDelayedPropsFor(o));
        }
        return r;
    }

    /** Proprietà di un oggetto vivo, nella forma di rete di Forge. */
    static JsonObject proprietaComplete(final TrackableObject o) {
        final JsonObject p = new JsonObject();
        for (final Map.Entry<TrackableProperty, Object> e : effettive(o).entrySet()) {
            p.add(e.getKey().name(), daRete(e.getKey(), versoRete(e.getKey(), e.getValue())));
        }
        ImmaginiScryfall.aggiungi(p);
        return p;
    }

    /** Proprietà già nella forma di rete (come arrivano in un DeltaPacket). */
    static JsonObject proprietaDiRete(final Map<TrackableProperty, Object> props) {
        final JsonObject p = new JsonObject();
        for (final Map.Entry<TrackableProperty, Object> e : props.entrySet()) {
            p.add(e.getKey().name(), daRete(e.getKey(), e.getValue()));
        }
        return p;
    }

    /** Stessa trasformazione di DeltaSyncManager.toNetworkValue, che in Forge non è pubblica. */
    static Object versoRete(final TrackableProperty prop, final Object value) {
        if (value == null) return null;
        final TrackableType<?> type = prop.getType();
        if (type == TrackableTypes.CardViewType || type == TrackableTypes.PlayerViewType || type == TrackableTypes.StackItemViewType) {
            return ((TrackableObject) value).getId();
        }
        if (type == TrackableTypes.GameEntityViewType) {
            final GameEntityView entity = (GameEntityView) value;
            return new int[]{entity instanceof CardView ? 0 : 1, entity.getId()};
        }
        if (type == TrackableTypes.CardViewCollectionType || type == TrackableTypes.PlayerViewCollectionType || type == TrackableTypes.StackItemViewListType) {
            final List<Integer> ids = new ArrayList<>();
            for (final Object obj : (TrackableCollection<?>) value) {
                ids.add(obj == null ? -1 : ((TrackableObject) obj).getId());
            }
            return ids;
        }
        if (type == TrackableTypes.CardStateViewType) {
            return ((CardStateView) value).getState().ordinal();
        }
        if (type == TrackableTypes.CombatViewType) {
            return combattimento((CombatView) value);
        }
        return value;
    }

    /** Valore in forma di rete → JSON. */
    static JsonElement daRete(final TrackableProperty prop, final Object v) {
        if (v instanceof int[] ref && prop.getType() == TrackableTypes.GameEntityViewType && ref.length == 2) {
            return riferimento(ref[0] == 0 ? "carta" : "giocatore", ref[1]);
        }
        if (v instanceof DeltaPacket.CombatData c) {
            return combattimento(c);
        }
        return valore(v, 0);
    }

    static JsonObject riferimento(final String tipo, final int id) {
        final JsonObject r = new JsonObject();
        r.addProperty("rif", tipo);
        r.addProperty("id", id);
        return r;
    }

    /** Valore generico → JSON. Gli oggetti di Forge diventano riferimenti con tipo esplicito. */
    static JsonElement valore(final Object o, final int profondita) {
        if (o == null) return JsonNull.INSTANCE;
        if (profondita > 8) return new JsonPrimitive(String.valueOf(o));
        if (o instanceof TrackableObject t) return riferimento(tipo(t), idProtocollo(t));
        if (o instanceof Number n) return new JsonPrimitive(n);
        if (o instanceof Boolean b) return new JsonPrimitive(b);
        if (o instanceof CharSequence s) return new JsonPrimitive(s.toString());
        if (o instanceof Character c) return new JsonPrimitive(c);
        if (o instanceof Enum<?> e) return new JsonPrimitive(e.name());
        if (o instanceof ManaCost m) return new JsonPrimitive(m.toString());
        if (o instanceof ColorSet c) return new JsonPrimitive(c.toString());
        if (o instanceof DeltaPacket.CombatData c) return combattimento(c);
        if (o instanceof Map<?, ?> m) {
            final JsonObject r = new JsonObject();
            for (final Map.Entry<?, ?> e : m.entrySet()) {
                final Object k = e.getKey();
                final String chiave = k instanceof TrackableObject t ? tipo(t) + ":" + idProtocollo(t)
                        : k instanceof Enum<?> en ? en.name() : String.valueOf(k);
                r.add(chiave, valore(e.getValue(), profondita + 1));
            }
            return r;
        }
        if (o instanceof int[] a) {
            final JsonArray r = new JsonArray();
            for (final int x : a) r.add(x);
            return r;
        }
        if (o instanceof byte[] a) {
            final JsonArray r = new JsonArray();
            for (final byte x : a) r.add(x);
            return r;
        }
        if (o instanceof Object[] a) {
            final JsonArray r = new JsonArray();
            for (final Object x : a) r.add(valore(x, profondita + 1));
            return r;
        }
        if (o.getClass().isRecord()) {
            final JsonObject r = new JsonObject();
            r.addProperty("tipo", o.getClass().getSimpleName());
            for (final RecordComponent rc : o.getClass().getRecordComponents()) {
                try {
                    r.add(rc.getName(), valore(rc.getAccessor().invoke(o), profondita + 1));
                } catch (final ReflectiveOperationException ex) {
                    r.add(rc.getName(), JsonNull.INSTANCE);
                }
            }
            return r;
        }
        if (o instanceof Iterable<?> it && !(o instanceof Map<?, ?>)) {
            final JsonArray r = new JsonArray();
            for (final Object x : it) r.add(valore(x, profondita + 1));
            return r;
        }
        return new JsonPrimitive(String.valueOf(o));
    }

    @SuppressWarnings("unchecked")
    static DeltaPacket.CombatData combattimento(final CombatView combat) {
        final Map<TrackableProperty, Object> props = combat.getProps();
        final Map<FCollection<CardView>, GameEntityView> difensori =
                (Map<FCollection<CardView>, GameEntityView>) props.get(TrackableProperty.BandsWithDefenders);
        final Map<FCollection<CardView>, FCollection<CardView>> bloccanti =
                (Map<FCollection<CardView>, FCollection<CardView>>) props.get(TrackableProperty.BandsWithBlockers);
        final Map<FCollection<CardView>, FCollection<CardView>> previsti =
                (Map<FCollection<CardView>, FCollection<CardView>>) props.get(TrackableProperty.BandsWithPlannedBlockers);
        final List<List<Integer>> att = new ArrayList<>();
        final List<int[]> dif = new ArrayList<>();
        final List<List<Integer>> blo = new ArrayList<>();
        final List<List<Integer>> pre = new ArrayList<>();
        if (difensori != null) {
            for (final Map.Entry<FCollection<CardView>, GameEntityView> e : difensori.entrySet()) {
                att.add(ids(e.getKey()));
                dif.add(new int[]{e.getValue() instanceof CardView ? 0 : 1, e.getValue().getId()});
                blo.add(bloccanti == null ? null : ids(bloccanti.get(e.getKey())));
                pre.add(previsti == null ? null : ids(previsti.get(e.getKey())));
            }
        }
        return new DeltaPacket.CombatData(att, dif, blo, pre);
    }

    private static List<Integer> ids(final FCollection<CardView> carte) {
        if (carte == null || carte.isEmpty()) return null;
        final List<Integer> r = new ArrayList<>();
        for (final CardView c : carte) r.add(c.getId());
        return r;
    }

    /** Combattimento: un elemento per gruppo di attaccanti. */
    static JsonArray combattimento(final DeltaPacket.CombatData c) {
        final JsonArray bande = new JsonArray();
        for (int i = 0; i < c.bandAttackerIds.size(); i++) {
            final JsonObject b = new JsonObject();
            b.add("attaccanti", valore(c.bandAttackerIds.get(i), 1));
            final int[] d = c.bandDefenderRefs.get(i);
            b.add("difensore", riferimento(d[0] == 0 ? "carta" : "giocatore", d[1]));
            b.add("bloccanti", valore(c.bandBlockerIds.get(i), 1));
            b.add("bloccantiPrevisti", valore(c.bandPlannedBlockerIds.get(i), 1));
            bande.add(b);
        }
        return bande;
    }
}
