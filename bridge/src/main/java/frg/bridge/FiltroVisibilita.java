package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonObject;
import forge.card.CardStateName;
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
import java.util.HashMap;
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
 * Le creature a faccia in giù sul campo (metamorfosi, manifestazione...) stanno in mezzo: tutti vedono una 2/2 con
 * i suoi segnalini, solo chi la controlla sa che carta è. Per Forge «si possono mostrare a tutti», perché lascia
 * all'interfaccia il compito di disegnare il dorso ({@link CardView#canFaceDownBeShownTo}); il ponte invece manda agli
 * altri solo la faccia coperta, mai quella vera (Fase 9).
 *
 * Quando una carta diventa visibile, il ponte la manda come oggetto «nuovo» completo, con i
 * suoi stati; quando torna nascosta, la rimanda «nuova» con le sole proprietà pubbliche,
 * così il client dimentica ciò che sapeva. Deve girare sul thread di gioco.
 *
 * C'è un filtro per ogni client: in una partita fra più persone ognuno ha il suo, con i suoi giocatori.
 */
final class FiltroVisibilita {

    /** Proprietà di una carta che restano visibili anche quando è coperta. */
    private static final Set<TrackableProperty> PUBBLICHE = EnumSet.of(
            TrackableProperty.Owner, TrackableProperty.Controller, TrackableProperty.Zone,
            TrackableProperty.Tapped, TrackableProperty.Sickness, TrackableProperty.GamePieceType,
            TrackableProperty.FacedownImageKey);

    /**
     * Fra più persone, di una carta coperta in mano o nel grimorio: solo di chi è e dove sta. «Tappata» o «appena
     * arrivata», rimaste da prima, la distinguerebbero dalle altre del mucchio ({@link NumeriCarte}).
     */
    private static final Set<TrackableProperty> DEL_MUCCHIO = EnumSet.of(
            TrackableProperty.Owner, TrackableProperty.Controller, TrackableProperty.Zone);

    /** Quello che di una carta a faccia in giù sul campo vedono tutti. Un elenco di sì: il resto non esce. */
    private static final Set<TrackableProperty> DEL_DORSO = EnumSet.of(
            TrackableProperty.Owner, TrackableProperty.Controller, TrackableProperty.Zone,
            TrackableProperty.Tapped, TrackableProperty.Sickness, TrackableProperty.GamePieceType,
            TrackableProperty.FacedownImageKey, TrackableProperty.Facedown, TrackableProperty.CurrentState,
            TrackableProperty.Token, TrackableProperty.Attacking, TrackableProperty.Blocking,
            TrackableProperty.PhasedOut, TrackableProperty.Damage, TrackableProperty.AssignedDamage,
            TrackableProperty.LethalDamage, TrackableProperty.ShieldCount, TrackableProperty.Counters,
            TrackableProperty.AttachedCards, TrackableProperty.EntityAttachedTo, TrackableProperty.HauntedBy,
            TrackableProperty.PairedWith, TrackableProperty.MustBlockCards, TrackableProperty.ExertedThisTurn,
            TrackableProperty.Detained, TrackableProperty.HiddenId);

    /** Dello stato «a faccia in giù» di quella carta: la 2/2 e quello che gli effetti le aggiungono. */
    private static final Set<TrackableProperty> DELLA_FACCIA_COPERTA = EnumSet.of(
            TrackableProperty.Name, TrackableProperty.Type, TrackableProperty.Power, TrackableProperty.Toughness,
            TrackableProperty.Colors, TrackableProperty.Keywords, TrackableProperty.HasAnnihilator,
            TrackableProperty.HasWard, TrackableProperty.AbilityText, TrackableProperty.NonAbilityText,
            TrackableProperty.BlockAdditional, TrackableProperty.BlockAny, TrackableProperty.CantHaveKeyword,
            TrackableProperty.Loyalty, TrackableProperty.Defense);

    /**
     * Proprietà che non escono mai, nemmeno per carte visibili: testi scritti da Forge per il debug o per la sua
     * interfaccia, con dentro nomi di altre carte. «Remembered» di un effetto che esilia a faccia in giù (Spinerock
     * Knoll) dice a tutti che carta c'è sotto. Il client non le usa.
     */
    private static final Set<TrackableProperty> MAI = EnumSet.of(
            TrackableProperty.Remembered, TrackableProperty.PaperCardBackup, TrackableProperty.Dependencies);

    /**
     * Proprietà di un giocatore che vede solo chi lo controlla: «HasAvailableActions» dice se ha qualcosa da
     * giocare adesso (cioè se ha in mano una risposta), «Flashback» le carte che può giocare fuori dalla mano,
     * compresa la cima del grimorio se solo lui la può guardare.
     */
    private static final Set<TrackableProperty> SOLO_SUE = EnumSet.of(
            TrackableProperty.HasAvailableActions, TrackableProperty.Flashback);

    /** Quanto di una carta può vedere questo client. */
    enum Vista { NASCOSTA, DORSO, INTERA }

    /** I numeri delle carte per questo client; null = quelli di Forge (contro l'IA). */
    private final NumeriCarte numeri;
    private volatile Collection<PlayerView> osservatori = List.of();
    /** Le carte che il client conosce, intere o di dorso; quelle nascoste non ci sono. */
    private final Map<Integer, Vista> visteInviate = new HashMap<>();
    /** Carte mandate complete (con gli stati) nel pacchetto in costruzione. */
    private final Set<Integer> emesseComplete = new HashSet<>();

    FiltroVisibilita(final NumeriCarte numeri) {
        this.numeri = numeri;
    }

    void impostaOsservatori(final Collection<PlayerView> giocatori) {
        osservatori = giocatori == null ? List.of() : List.copyOf(giocatori);
    }

    /** Vero se questo client può sapere che carta è. */
    boolean visibile(final CardView carta) {
        return vista(carta, null) == Vista.INTERA;
    }

    /**
     * @param cambiate proprietà appena cambiate secondo Forge (o null). Contano più dell'oggetto vivo:
     *                 durante un'azione Forge rimanda la scrittura di alcune proprietà (la zona, per
     *                 esempio), quindi l'oggetto può ancora mostrare il valore vecchio.
     */
    Vista vista(final CardView carta, final Map<TrackableProperty, Object> cambiate) {
        final Map<TrackableProperty, Object> attuali = JsonValori.effettive(carta);
        final ZoneType zona = effettiva(TrackableProperty.Zone, cambiate, attuali) instanceof ZoneType z ? z : null;
        // La zona e «a faccia in giù» possono essere ancora in attesa: basta che uno dei due valori, quello scritto o
        // quello in arrivo, dica «a faccia in giù» per trattarla così
        final boolean inGiu = carta.isFaceDown()
                || Boolean.TRUE.equals(effettiva(TrackableProperty.Facedown, cambiate, attuali));
        final boolean pubblica = zona != null && !zona.isHidden() && !inGiu;
        final Collection<PlayerView> chi = osservatori;
        if (pubblica) {
            return Vista.INTERA;
        }
        if (chi.isEmpty()) {
            return Vista.NASCOSTA;
        }
        // Issue #59: canBeShownToAny di Forge guarda la zona dell'oggetto vivo, che durante uno spostamento
        // può essere ancora quella vecchia (una carta appena tornata in mano risultava ancora in campo,
        // quindi visibile a tutti). Se la zona effettiva è un'altra ed è nascosta, la regola è quella di
        // Forge per quella zona: la mano solo al suo proprietario, il resto solo a chi può guardarla.
        if (zona != null && zona != carta.getZone() && zona.isHidden()) {
            for (final PlayerView g : chi) {
                if (carta.mayPlayerLook(g)) {
                    return Vista.INTERA;
                }
                if (zona == ZoneType.Hand && carta.getOwner() != null && carta.getOwner().getId() == g.getId()) {
                    return Vista.INTERA;
                }
            }
            return Vista.NASCOSTA;
        }
        if (inGiu && !facciaVisibile(carta, zona, effettiva(TrackableProperty.Controller, cambiate, attuali), chi)) {
            // Sul campo e in pila la carta coperta è un oggetto di gioco per tutti; in esilio è solo un dorso
            return zona != null && !zona.isHidden() && zona != ZoneType.Exile ? Vista.DORSO : Vista.NASCOSTA;
        }
        return carta.canBeShownToAny(chi) ? Vista.INTERA : Vista.NASCOSTA;
    }

    /** Il valore appena cambiato secondo Forge, altrimenti quello dell'oggetto (con le scritture in attesa). */
    private static Object effettiva(final TrackableProperty prop, final Map<TrackableProperty, Object> cambiate,
                                    final Map<TrackableProperty, Object> attuali) {
        return cambiate != null && cambiate.containsKey(prop) ? cambiate.get(prop) : attuali.get(prop);
    }

    /**
     * Se uno degli osservatori può guardare sotto una carta a faccia in giù: la regola di
     * {@link CardView#canFaceDownBeShownTo}, con la zona e il controllore effettivi.
     */
    private static boolean facciaVisibile(final CardView carta, final ZoneType zona, final Object controllore,
                                          final Collection<PlayerView> chi) {
        final int idControllore = controllore instanceof Integer i ? i
                : controllore instanceof PlayerView p ? p.getId() : -1;
        final boolean suoOggetto = zona == ZoneType.Battlefield || zona == ZoneType.Stack || zona == ZoneType.Sideboard;
        for (final PlayerView g : chi) {
            if (carta.mayPlayerLook(g) || suoOggetto && g.getId() == idControllore) {
                return true;
            }
            // Chi controlla il turno di un altro (regola 720) vede quello che vede lui
            final PlayerView c = carta.getController();
            if (c != null && c.getId() != g.getId() && c.getMindSlaveMaster() != null
                    && c.getMindSlaveMaster().getId() == g.getId()
                    && (carta.mayPlayerLook(c) || suoOggetto && c.getId() == idControllore)) {
                return true;
            }
        }
        return false;
    }

    /** Le carte coperte in una mano o in un grimorio non si distinguono fra loro; altrove (esilio) si seguono. */
    private static ZoneType mucchio(final Vista vista, final Object zona) {
        return vista == Vista.NASCOSTA && zona instanceof ZoneType z && z.isHidden() ? z : null;
    }

    /** Le zone coperte di un giocatore che il client riceve come elenco di carte. */
    private static final Map<TrackableProperty, ZoneType> ELENCHI_COPERTI = Map.of(
            TrackableProperty.Hand, ZoneType.Hand, TrackableProperty.Library, ZoneType.Library,
            TrackableProperty.Sideboard, ZoneType.Sideboard);
    /** Gli ultimi elenchi mandati, per mucchio: «giocatore:zona» → carte. */
    private final Map<String, Set<Integer>> elencate = new HashMap<>();

    /** Le carte entrate o uscite da un elenco coperto di quel giocatore. */
    private Set<Integer> aggiornaElenchi(final int giocatore, final Map<TrackableProperty, Object> props) {
        final Set<Integer> toccate = new HashSet<>();
        for (final Map.Entry<TrackableProperty, ZoneType> z : ELENCHI_COPERTI.entrySet()) {
            if (!props.containsKey(z.getKey())) {
                continue;
            }
            final Set<Integer> adesso = new HashSet<>();
            if (props.get(z.getKey()) instanceof Iterable<?> elenco) {
                for (final Object o : elenco) {
                    adesso.add(o instanceof CardView c ? c.getId() : (Integer) o);
                }
            }
            final Set<Integer> prima = elencate.put(giocatore + ":" + z.getValue(), adesso);
            for (final int id : adesso) {
                if (prima == null || !prima.contains(id)) {
                    toccate.add(id);
                }
            }
            if (prima != null) {
                prima.stream().filter(id -> !adesso.contains(id)).forEach(toccate::add);
            }
        }
        return toccate;
    }

    private Set<TrackableProperty> pubbliche(final CardView carta, final Map<TrackableProperty, Object> cambiate) {
        return numeri != null && mucchio(Vista.NASCOSTA,
                effettiva(TrackableProperty.Zone, cambiate, JsonValori.effettive(carta))) != null ? DEL_MUCCHIO : PUBBLICHE;
    }

    /** Dove sta una carta per questo client, prima di mandargliela: da qui dipende il suo numero. */
    private NumeriCarte.Posto posto(final CardView carta, final Map<TrackableProperty, Object> cambiate) {
        final Map<TrackableProperty, Object> attuali = JsonValori.effettive(carta);
        final Object di = effettiva(TrackableProperty.Owner, cambiate, attuali);
        final int proprietario = di instanceof PlayerView p ? p.getId() : di instanceof Integer i ? i : -1;
        final Vista vista = vista(carta, cambiate);
        final ZoneType zona = mucchio(vista, effettiva(TrackableProperty.Zone, cambiate, attuali));
        // Sta nel mucchio solo se è anche nell'elenco: Forge aggiorna i due in momenti diversi, e un elenco già mandato
        // senza la carta non può contenere un numero che le verrebbe dato dopo
        final String mucchio = zona == null ? null : proprietario + ":" + zona;
        final boolean elencata = mucchio != null && elencate.getOrDefault(mucchio, Set.of()).contains(carta.getId());
        return new NumeriCarte.Posto(carta.getId(), proprietario, elencata ? mucchio : null,
                vista == Vista.INTERA, Boolean.TRUE.equals(effettiva(TrackableProperty.IsCommander, cambiate, attuali)));
    }

    /** Aggiorna i numeri per tutte le carte di un pacchetto, prima di scriverne una qualunque. */
    private void aggiornaNumeri(final DeltaPacket d, final GameView partita) {
        final List<Map<Integer, Map<TrackableProperty, Object>>> tutti = List.of(d.getNewObjects(), d.getObjectDeltas());
        final Set<Integer> spostate = new HashSet<>();
        for (final Map<Integer, Map<TrackableProperty, Object>> oggetti : tutti) {
            for (final Map.Entry<Integer, Map<TrackableProperty, Object>> e : oggetti.entrySet()) {
                if (DeltaPacket.getTypeFromDeltaKey(e.getKey()) == DeltaPacket.TYPE_PLAYER_VIEW) {
                    spostate.addAll(aggiornaElenchi(DeltaPacket.getIdFromDeltaKey(e.getKey()), e.getValue()));
                }
            }
        }
        final List<NumeriCarte.Posto> posti = new ArrayList<>();
        final Set<Integer> viste = new HashSet<>();
        for (final Map<Integer, Map<TrackableProperty, Object>> oggetti : tutti) {
            for (final Map.Entry<Integer, Map<TrackableProperty, Object>> e : oggetti.entrySet()) {
                final int id = DeltaPacket.getIdFromDeltaKey(e.getKey());
                if (DeltaPacket.getTypeFromDeltaKey(e.getKey()) != DeltaPacket.TYPE_CARD_VIEW || !viste.add(id)) {
                    continue;
                }
                final CardView carta = cerca(partita, id);
                if (carta != null) {
                    posti.add(posto(carta, e.getValue()));
                }
            }
        }
        for (final int id : spostate) {
            final CardView carta = viste.contains(id) ? null : cerca(partita, id);
            if (carta != null) {
                posti.add(posto(carta, null));
            }
        }
        numeri.aggiorna(posti);
    }

    /** Stato completo, filtrato. Azzera la memoria di ciò che il client conosce. */
    JsonArray statoCompleto(final GameView partita) {
        visteInviate.clear();
        final JsonArray oggetti = new JsonArray();
        final List<CardView> carte = new ArrayList<>();
        elencate.clear();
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
                carte.add(carta);
                aggiungiCarta(carta, null, vista(carta, null), oggetti);
            } else {
                if (o instanceof PlayerView g) {
                    aggiornaElenchi(g.getId(), JsonValori.effettive(g));
                }
                oggetti.add(oggetto(o, consentite(o)));
            }
        }
        if (numeri != null) {
            numeri.ricomincia();
            numeri.aggiorna(carte.stream().map(c -> posto(c, null)).toList());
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
        if (numeri != null) {
            aggiornaNumeri(d, partita);
        }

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
                // Non si trova più l'oggetto: senza sapere dov'è, solo quello che è pubblico (o già noto al client)
                (sonoNuovi ? nuovi : modificati).add(daRete("carta", id, e.getValue(),
                        visteInviate.get(id) == Vista.INTERA ? null : PUBBLICHE));
                continue;
            }
            final Vista ora = vista(carta, e.getValue());
            final Vista prima = visteInviate.getOrDefault(id, Vista.NASCOSTA);
            if (ora == Vista.INTERA && prima == ora) {
                (sonoNuovi ? nuovi : modificati).add(daRete("carta", id, e.getValue(), null));
            } else if (ora != prima || sonoNuovi) {
                // Sostituzione completa: se ora vede di meno, il client dimentica il resto
                aggiungiCarta(carta, e.getValue(), ora, nuovi);
            } else if (ora == Vista.DORSO) {
                final JsonObject o = daRete("carta", id, e.getValue(), DEL_DORSO);
                if (o.getAsJsonObject("proprieta").size() > 0) {
                    modificati.add(o);
                }
            } else {
                final JsonObject o = daRete("carta", id, e.getValue(), pubbliche(carta, e.getValue()));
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
                final Vista vista = visteInviate.get(idCarta);
                if (carta == null || vista == null) {
                    continue; // lo stato di una carta coperta non esce mai
                }
                if (emesseComplete.contains(idCarta)) {
                    continue; // già partito insieme alla carta completa
                }
                if (vista == Vista.DORSO) {
                    if (Math.floorMod(id, 16) == CardStateName.FaceDown.ordinal()) {
                        final JsonObject o = daRete("statoCarta", id, e.getValue(), DELLA_FACCIA_COPERTA);
                        if (o.getAsJsonObject("proprieta").size() > 0) {
                            uscita.add(o);
                        }
                    }
                    continue; // la faccia vera di una creatura a faccia in giù non esce mai
                }
            }
            final Set<TrackableProperty> solo = tipo == DeltaPacket.TYPE_PLAYER_VIEW && !mio(id) ? DEGLI_ALTRI : null;
            final JsonObject o = daRete(JsonValori.tipoDaChiave(e.getKey()), id, e.getValue(), solo);
            if (solo == null || o.getAsJsonObject("proprieta").size() > 0) {
                uscita.add(o);
            }
        }
    }

    /**
     * Aggiunge la carta completa (con i suoi stati) se visibile, altrimenti le sole proprietà pubbliche.
     * Le proprietà appena cambiate secondo Forge sostituiscono quelle dell'oggetto vivo.
     */
    private void aggiungiCarta(final CardView carta, final Map<TrackableProperty, Object> cambiate,
                               final Vista vista, final JsonArray uscita) {
        if (vista != Vista.NASCOSTA) {
            final Set<TrackableProperty> solo = vista == Vista.DORSO ? DEL_DORSO : null;
            final JsonObject o = oggetto(carta, solo);
            if (cambiate != null) {
                final JsonObject p = o.getAsJsonObject("proprieta");
                for (final Map.Entry<TrackableProperty, Object> e : cambiate.entrySet()) {
                    if (esce(e.getKey(), solo)) {
                        p.add(e.getKey().name(), JsonValori.daRete(e.getKey(), e.getValue()));
                    }
                }
            }
            uscita.add(o);
            for (final CardStateView s : stati(carta)) {
                if (vista == Vista.INTERA) {
                    uscita.add(oggetto(s, null));
                } else if (s.getState() == CardStateName.FaceDown) {
                    uscita.add(oggetto(s, DELLA_FACCIA_COPERTA));
                }
            }
            visteInviate.put(carta.getId(), vista);
            emesseComplete.add(carta.getId());
        } else {
            final JsonObject o = new JsonObject();
            o.addProperty("tipo", "carta");
            o.addProperty("id", carta.getId());
            final JsonObject p = new JsonObject();
            final Set<TrackableProperty> pubbliche = pubbliche(carta, cambiate);
            for (final Map.Entry<TrackableProperty, Object> e : JsonValori.effettive(carta).entrySet()) {
                if (pubbliche.contains(e.getKey())) {
                    p.add(e.getKey().name(), JsonValori.daRete(e.getKey(), JsonValori.versoRete(e.getKey(), e.getValue())));
                }
            }
            if (cambiate != null) {
                for (final Map.Entry<TrackableProperty, Object> e : cambiate.entrySet()) {
                    if (pubbliche.contains(e.getKey())) {
                        p.add(e.getKey().name(), JsonValori.daRete(e.getKey(), e.getValue()));
                    }
                }
            }
            p.addProperty("Nascosta", true);
            o.add("proprieta", p);
            uscita.add(o);
            visteInviate.remove(carta.getId());
        }
    }

    private static List<CardStateView> stati(final CardView carta) {
        final List<CardStateView> r = new ArrayList<>();
        if (carta.getCurrentState() != null) r.add(carta.getCurrentState());
        if (carta.getAlternateState() != null && carta.getAlternateState() != carta.getCurrentState()) r.add(carta.getAlternateState());
        return r;
    }

    /** Tutto quello che degli altri giocatori si può sapere. */
    private static final Set<TrackableProperty> DEGLI_ALTRI = EnumSet.complementOf(EnumSet.copyOf(SOLO_SUE));

    /** Le proprietà di un oggetto che non è una carta: null = tutte. */
    private Set<TrackableProperty> consentite(final TrackableObject o) {
        return o instanceof PlayerView g && !mio(g.getId()) ? DEGLI_ALTRI : null;
    }

    /** Vero se quel giocatore è controllato da questo client. */
    private boolean mio(final int idGiocatore) {
        for (final PlayerView g : osservatori) {
            if (g.getId() == idGiocatore) {
                return true;
            }
        }
        return false;
    }

    /** @param soloQueste le proprietà ammesse, null = tutte (tranne quelle che non escono {@link #MAI}) */
    private static boolean esce(final TrackableProperty prop, final Set<TrackableProperty> soloQueste) {
        return !MAI.contains(prop) && (soloQueste == null || soloQueste.contains(prop));
    }

    private static JsonObject oggetto(final TrackableObject o, final Set<TrackableProperty> soloQueste) {
        final JsonObject r = new JsonObject();
        r.addProperty("tipo", JsonValori.tipo(o));
        r.addProperty("id", JsonValori.idProtocollo(o));
        r.add("proprieta", JsonValori.proprieta(o, prop -> esce(prop, soloQueste)));
        return r;
    }

    private static JsonObject daRete(final String tipo, final int id, final Map<TrackableProperty, Object> props, final Set<TrackableProperty> soloQueste) {
        final JsonObject r = new JsonObject();
        r.addProperty("tipo", tipo);
        r.addProperty("id", id);
        final JsonObject p = new JsonObject();
        for (final Map.Entry<TrackableProperty, Object> e : props.entrySet()) {
            if (esce(e.getKey(), soloQueste)) {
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
