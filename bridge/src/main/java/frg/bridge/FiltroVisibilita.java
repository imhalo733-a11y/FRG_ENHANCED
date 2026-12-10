package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonObject;
import forge.game.GameView;
import forge.game.card.CardView.CardStateView;
import forge.game.card.CardView;
import forge.game.player.PlayerView;
import forge.game.zone.ZoneType;
import forge.gamemodes.net.DeltaPacket;
import forge.trackable.TrackableCollection;
import forge.trackable.TrackableObject;
import forge.trackable.TrackableProperty;
import forge.trackable.TrackableTypes;

import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Collection;
import java.util.Deque;
import java.util.EnumSet;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * Filtro delle informazioni nascoste (rischio R1 di docs/IGUIGAME.md).
 *
 * Forge manda tutto e lascia all'interfaccia la scelta di cosa mostrare. Il ponte invece
 * non manda mai al client i dati di una carta che il giocatore non può vedere: di una carta
 * coperta il client riceve solo id, proprietario, controllore, zona e poche proprietà pubbliche.
 *
 * Regola di visibilità:
 * - con giocatori controllati dal client: quella di Forge, {@link CardView#canBeShownToAny};
 * - da spettatore: solo le carte scoperte in zone pubbliche (campo, cimitero, esilio, pila...).
 *
 * Quando una carta diventa visibile, il ponte la manda come oggetto «nuovo» completo, con i
 * suoi stati; quando torna nascosta, la rimanda «nuova» con le sole proprietà pubbliche,
 * così il client dimentica ciò che sapeva. Deve girare sul thread di gioco.
 */
final class FiltroVisibilita {

    /** Proprietà di una carta che restano visibili anche quando è coperta. */
    private static final Set<TrackableProperty> PUBBLICHE = EnumSet.of(
            TrackableProperty.Owner, TrackableProperty.Controller, TrackableProperty.Zone,
            TrackableProperty.Tapped, TrackableProperty.Sickness, TrackableProperty.GamePieceType,
            TrackableProperty.FacedownImageKey);

    private volatile Collection<PlayerView> osservatori = List.of();
    private final Set<Integer> carteVisibiliInviate = new HashSet<>();
    /** Carte mandate complete (con gli stati) nel pacchetto in costruzione. */
    private final Set<Integer> emesseComplete = new HashSet<>();

    void impostaOsservatori(final Collection<PlayerView> giocatori) {
        osservatori = giocatori == null ? List.of() : List.copyOf(giocatori);
    }

    boolean visibile(final CardView carta) {
        return visibile(carta, null);
    }

    /**
     * @param cambiate proprietà appena cambiate secondo Forge (o null). Contano più dell'oggetto vivo:
     *                 durante un'azione Forge rimanda la scrittura di alcune proprietà (la zona, per
     *                 esempio), quindi l'oggetto può ancora mostrare il valore vecchio.
     */
    boolean visibile(final CardView carta, final Map<TrackableProperty, Object> cambiate) {
        final ZoneType zona;
        if (cambiate != null && cambiate.get(TrackableProperty.Zone) instanceof ZoneType z) {
            zona = z;
        } else if (JsonValori.effettive(carta).get(TrackableProperty.Zone) instanceof ZoneType z) {
            zona = z;
        } else {
            zona = carta.getZone();
        }
        final boolean pubblica = zona != null && !zona.isHidden() && !carta.isFaceDown();
        final Collection<PlayerView> chi = osservatori;
        if (!chi.isEmpty()) {
            if (pubblica) {
                return true;
            }
            // Issue #59: canBeShownToAny di Forge guarda la zona dell'oggetto vivo, che durante uno spostamento
            // può essere ancora quella vecchia (una carta appena tornata in mano risultava ancora in campo,
            // quindi visibile a tutti). Se la zona effettiva è un'altra ed è nascosta, la regola è quella di
            // Forge per quella zona: la mano solo al suo proprietario, il resto solo a chi può guardarla.
            if (zona != null && zona != carta.getZone() && zona.isHidden()) {
                for (final PlayerView g : chi) {
                    if (carta.mayPlayerLook(g)) {
                        return true;
                    }
                    if (zona == ZoneType.Hand && carta.getOwner() != null && carta.getOwner().getId() == g.getId()) {
                        return true;
                    }
                }
                return false;
            }
            return carta.canBeShownToAny(chi);
        }
        return pubblica;
    }

    /** Stato completo, filtrato. Azzera la memoria di ciò che il client conosce. */
    JsonArray statoCompleto(final GameView partita) {
        carteVisibiliInviate.clear();
        final JsonArray oggetti = new JsonArray();
        final Deque<TrackableObject> coda = new ArrayDeque<>();
        final Set<String> visti = new HashSet<>();
        coda.add(partita);
        while (!coda.isEmpty()) {
            final TrackableObject o = coda.poll();
            if (o instanceof CardStateView) {
                continue; // gli stati partono insieme alla loro carta, se visibile
            }
            if (!visti.add(JsonValori.tipo(o) + ":" + o.getId())) {
                continue;
            }
            for (final Object v : o.getProps().values()) {
                accoda(v, coda);
            }
            if (o instanceof CardView carta) {
                aggiungiCarta(carta, null, visibile(carta), oggetti);
            } else {
                oggetti.add(oggetto(o));
            }
        }
        return oggetti;
    }

    private static void accoda(final Object v, final Deque<TrackableObject> coda) {
        if (v instanceof TrackableObject t) {
            coda.add(t);
        } else if (v instanceof TrackableCollection<?> c) {
            for (final Object x : c) {
                if (x instanceof TrackableObject t) {
                    coda.add(t);
                }
            }
        }
    }

    /** Delta filtrato: {nuovi, modificati, eventi}. */
    JsonObject delta(final DeltaPacket d, final GameView partita) {
        final JsonArray nuovi = new JsonArray();
        final JsonArray modificati = new JsonArray();
        final Set<Integer> giaInviate = new HashSet<>();
        emesseComplete.clear();
        indicizza(partita);

        // Prima le carte, perché decidono cosa fare dei loro stati
        trattaCarte(d.getNewObjects(), true, partita, nuovi, modificati, giaInviate);
        trattaCarte(d.getObjectDeltas(), false, partita, nuovi, modificati, giaInviate);
        trattaAltri(d.getNewObjects(), partita, nuovi);
        trattaAltri(d.getObjectDeltas(), partita, modificati);

        final JsonArray eventi = new JsonArray();
        if (d.hasEvents()) {
            for (final Object e : d.getEvents()) {
                eventi.add(JsonValori.valore(e, 0));
            }
        }
        final JsonObject r = new JsonObject();
        r.add("nuovi", nuovi);
        r.add("modificati", modificati);
        r.add("eventi", eventi);
        return r;
    }

    private void trattaCarte(final Map<Integer, Map<TrackableProperty, Object>> oggetti, final boolean sonoNuovi,
                             final GameView partita, final JsonArray nuovi, final JsonArray modificati, final Set<Integer> giaInviate) {
        for (final Map.Entry<Integer, Map<TrackableProperty, Object>> e : oggetti.entrySet()) {
            if (DeltaPacket.getTypeFromDeltaKey(e.getKey()) != DeltaPacket.TYPE_CARD_VIEW) {
                continue;
            }
            final int id = DeltaPacket.getIdFromDeltaKey(e.getKey());
            if (!giaInviate.add(id)) {
                continue;
            }
            final CardView carta = cerca(partita, id);
            if (carta == null) {
                (sonoNuovi ? nuovi : modificati).add(daRete("carta", id, e.getValue(), null));
                continue;
            }
            final boolean ora = visibile(carta, e.getValue());
            final boolean prima = carteVisibiliInviate.contains(id);
            if (ora && !prima) {
                aggiungiCarta(carta, e.getValue(), true, nuovi);
            } else if (ora) {
                (sonoNuovi ? nuovi : modificati).add(daRete("carta", id, e.getValue(), null));
            } else if (prima || sonoNuovi) {
                aggiungiCarta(carta, e.getValue(), false, nuovi); // sostituzione completa con le sole proprietà pubbliche
            } else {
                final JsonObject o = daRete("carta", id, e.getValue(), PUBBLICHE);
                if (o.getAsJsonObject("proprieta").size() > 0) {
                    modificati.add(o);
                }
            }
        }
    }

    private void trattaAltri(final Map<Integer, Map<TrackableProperty, Object>> oggetti, final GameView partita,
                             final JsonArray uscita) {
        for (final Map.Entry<Integer, Map<TrackableProperty, Object>> e : oggetti.entrySet()) {
            final int tipo = DeltaPacket.getTypeFromDeltaKey(e.getKey());
            final int id = DeltaPacket.getIdFromDeltaKey(e.getKey());
            if (tipo == DeltaPacket.TYPE_CARD_VIEW) {
                continue;
            }
            if (tipo == DeltaPacket.TYPE_CSV) {
                final int idCarta = Math.floorDiv(id, 16);
                final CardView carta = cerca(partita, idCarta);
                if (carta == null || !carteVisibiliInviate.contains(idCarta)) {
                    continue; // lo stato di una carta coperta non esce mai
                }
                if (emesseComplete.contains(idCarta)) {
                    continue; // già partito insieme alla carta completa
                }
            }
            uscita.add(daRete(JsonValori.tipoDaChiave(e.getKey()), id, e.getValue(), null));
        }
    }

    /**
     * Aggiunge la carta completa (con i suoi stati) se visibile, altrimenti le sole proprietà pubbliche.
     * Le proprietà appena cambiate secondo Forge sostituiscono quelle dell'oggetto vivo.
     */
    private void aggiungiCarta(final CardView carta, final Map<TrackableProperty, Object> cambiate,
                               final boolean visibile, final JsonArray uscita) {
        if (visibile) {
            final JsonObject o = oggetto(carta);
            if (cambiate != null) {
                final JsonObject p = o.getAsJsonObject("proprieta");
                for (final Map.Entry<TrackableProperty, Object> e : cambiate.entrySet()) {
                    p.add(e.getKey().name(), JsonValori.daRete(e.getKey(), e.getValue()));
                }
            }
            uscita.add(o);
            for (final CardStateView s : stati(carta)) {
                uscita.add(oggetto(s));
            }
            carteVisibiliInviate.add(carta.getId());
            emesseComplete.add(carta.getId());
        } else {
            final JsonObject o = new JsonObject();
            o.addProperty("tipo", "carta");
            o.addProperty("id", carta.getId());
            final JsonObject p = new JsonObject();
            for (final Map.Entry<TrackableProperty, Object> e : JsonValori.effettive(carta).entrySet()) {
                if (PUBBLICHE.contains(e.getKey())) {
                    p.add(e.getKey().name(), JsonValori.daRete(e.getKey(), JsonValori.versoRete(e.getKey(), e.getValue())));
                }
            }
            if (cambiate != null) {
                for (final Map.Entry<TrackableProperty, Object> e : cambiate.entrySet()) {
                    if (PUBBLICHE.contains(e.getKey())) {
                        p.add(e.getKey().name(), JsonValori.daRete(e.getKey(), e.getValue()));
                    }
                }
            }
            p.addProperty("Nascosta", true);
            o.add("proprieta", p);
            uscita.add(o);
            carteVisibiliInviate.remove(carta.getId());
        }
    }

    private static List<CardStateView> stati(final CardView carta) {
        final List<CardStateView> r = new ArrayList<>();
        if (carta.getCurrentState() != null) r.add(carta.getCurrentState());
        if (carta.getAlternateState() != null && carta.getAlternateState() != carta.getCurrentState()) r.add(carta.getAlternateState());
        return r;
    }

    private static JsonObject oggetto(final TrackableObject o) {
        final JsonObject r = new JsonObject();
        r.addProperty("tipo", JsonValori.tipo(o));
        r.addProperty("id", JsonValori.idProtocollo(o));
        r.add("proprieta", JsonValori.proprietaComplete(o));
        return r;
    }

    private static JsonObject daRete(final String tipo, final int id, final Map<TrackableProperty, Object> props, final Set<TrackableProperty> soloQueste) {
        final JsonObject r = new JsonObject();
        r.addProperty("tipo", tipo);
        r.addProperty("id", id);
        final JsonObject p = new JsonObject();
        for (final Map.Entry<TrackableProperty, Object> e : props.entrySet()) {
            if (soloQueste == null || soloQueste.contains(e.getKey())) {
                p.add(e.getKey().name(), JsonValori.daRete(e.getKey(), e.getValue()));
            }
        }
        if ("statoCarta".equals(tipo)) {
            ImmaginiScryfall.aggiungi(p); // lo stato parte solo per carte visibili
        }
        r.add("proprieta", p);
        return r;
    }

    /** Carte «vere» per id, ricostruite a ogni pacchetto. */
    private final Map<Integer, CardView> indice = new java.util.HashMap<>();

    /**
     * Forge può tenere più copie di una stessa carta (per esempio quella ricordata da una rivelazione):
     * quella vera è la copia che sta in una zona di un giocatore, o in pila. Stesso criterio di
     * DeltaSyncManager.preScanZoneCollections.
     */
    private void indicizza(final GameView partita) {
        indice.clear();
        if (partita == null || partita.getPlayers() == null) {
            return;
        }
        for (final PlayerView giocatore : partita.getPlayers()) {
            for (final Object v : JsonValori.effettive(giocatore).values()) {
                if (v instanceof TrackableCollection<?> c) {
                    for (final Object x : c) {
                        if (x instanceof CardView cv) {
                            indice.putIfAbsent(cv.getId(), cv);
                        }
                    }
                }
            }
        }
        if (partita.getStack() != null) {
            for (final forge.game.spellability.StackItemView si : partita.getStack()) {
                if (si.getSourceCard() != null) {
                    indice.putIfAbsent(si.getSourceCard().getId(), si.getSourceCard());
                }
            }
        }
    }

    private CardView cerca(final GameView partita, final int id) {
        final CardView vera = indice.get(id);
        if (vera != null) {
            return vera;
        }
        if (partita == null || partita.getTracker() == null) {
            return null;
        }
        return partita.getTracker().getObj(TrackableTypes.CardViewType, id);
    }
}
