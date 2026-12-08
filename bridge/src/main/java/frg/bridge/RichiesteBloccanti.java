package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import forge.game.GameEntityView;
import forge.game.card.CardView;
import forge.game.player.PlayerView;
import forge.game.spellability.SpellAbilityView;
import forge.gamemodes.net.event.GuiGameEvent;
import forge.gui.interfaces.IGuiGame;
import forge.trackable.TrackableObject;
import forge.util.FSerializableFunction;

import java.util.ArrayList;
import java.util.Collection;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.function.BiConsumer;
import java.util.function.Predicate;

/**
 * Le richieste bloccanti di Forge (Fase 4): il motore si ferma e aspetta una risposta precisa.
 *
 * Ogni richiesta diventa un messaggio «richiesta» con un elenco di opzioni scritte come testo,
 * oppure «assegnaDanno» per il danno da combattimento con più bloccanti. Il client risponde con
 * gli indici delle opzioni (o con i danni); il ponte controlla la risposta, la ritraduce negli
 * oggetti di Forge e sblocca il motore. Una risposta non valida fa ripartire la stessa richiesta.
 *
 * Il client non riceve mai oggetti Java: solo testi, id e numeri (rischio R3 di docs/IGUIGAME.md).
 * Gira sul thread di gioco, che resta fermo finché arriva la risposta.
 */
final class RichiesteBloccanti {

    private static final List<String> SI_NO = List.of("Sì", "No");

    private final BiConsumer<String, JsonObject> invio;
    private final Predicate<CardView> visibile;
    private final Runnable segnalaErrore;
    private final Map<Integer, CompletableFuture<JsonObject>> inAttesa = new ConcurrentHashMap<>();
    private final AtomicInteger contatore = new AtomicInteger();
    private final AtomicInteger nonGestite = new AtomicInteger();
    private final AtomicInteger gestite = new AtomicInteger();
    private volatile boolean chiuso;

    /**
     * @param invio         manda un messaggio al client (tipo, dati)
     * @param visibile      se il client può conoscere una carta (per non scriverne il nome nelle opzioni)
     * @param segnalaErrore avvisa il client che la risposta non era valida
     */
    RichiesteBloccanti(final BiConsumer<String, JsonObject> invio, final Predicate<CardView> visibile,
                       final Runnable segnalaErrore) {
        this.invio = invio;
        this.visibile = visibile;
        this.segnalaErrore = segnalaErrore;
    }

    int getNonGestite() {
        return nonGestite.get();
    }

    int getGestite() {
        return gestite.get();
    }

    /** Il client ha risposto: sblocca la richiesta con quel numero. Chiamato dal thread del WebSocket. */
    void risposta(final JsonObject dati) {
        final CompletableFuture<JsonObject> f = inAttesa.get(dati.get("richiesta").getAsInt());
        if (f != null) {
            f.complete(dati);
        }
    }

    /** Il client non c'è più: le richieste aperte e quelle future ricevono la scelta predefinita. */
    void chiudi() {
        chiuso = true;
        inAttesa.values().forEach(f -> f.complete(null));
    }

    /** Risponde a una richiesta bloccante di ProtocolGuiGame. */
    @SuppressWarnings("unchecked")
    Object rispondi(final GuiGameEvent ev) {
        final Object[] a = ev.getObjects();
        return switch (ev.getMethod()) {
            case getAbilityToPlay -> {
                final List<SpellAbilityView> abilita = (List<SpellAbilityView>) a[1];
                // Come l'interfaccia desktop di Forge senza clic del mouse (CMatchUI.getAbilityToPlay):
                // una sola abilità si usa senza chiedere
                if (abilita == null || abilita.isEmpty()) {
                    yield null;
                }
                if (abilita.size() == 1) {
                    yield abilita.get(0);
                }
                final List<Integer> s = scegli("getAbilityToPlay", "Che cosa vuoi fare con questa carta?", null,
                        (CardView) a[0], opzioni(abilita, null), 0, 1, List.of(0), List.of());
                yield s == null || s.isEmpty() ? null : abilita.get(s.get(0));
            }
            case confirm -> {
                final boolean si = (Boolean) a[2];
                yield conferma("confirm", (String) a[1], null, (CardView) a[0], (List<String>) a[3], si, List.of());
            }
            case confirmWithCards -> {
                final boolean si = (Boolean) a[3];
                yield conferma("confirmWithCards", (String) a[2], null, (CardView) a[0], (List<String>) a[4], si,
                        a[1] == null ? List.of() : (List<CardView>) a[1]);
            }
            case showConfirmDialog -> {
                final boolean si = (Boolean) a[4];
                yield conferma("showConfirmDialog", (String) a[0], (String) a[1], null,
                        List.of(testo(a[2], "Sì"), testo(a[3], "No")), si, List.of());
            }
            case showOptionDialog -> {
                final List<String> voci = (List<String>) a[3];
                final int predefinita = (Integer) a[4];
                if (voci == null || voci.isEmpty()) {
                    yield predefinita;
                }
                final List<Integer> s = scegli("showOptionDialog", (String) a[0], (String) a[1], null, opzioni(voci, null),
                        1, 1, valido(predefinita, voci.size()), List.of());
                yield s == null ? predefinita : s.get(0);
            }
            case showInputDialog -> {
                final List<String> voci = (List<String>) a[4];
                if (voci == null || voci.isEmpty()) {
                    yield nonGestita(ev, a[3]); // testo libero: Fase 5
                }
                final int predefinita = Math.max(0, voci.indexOf((String) a[3]));
                final List<Integer> s = scegli("showInputDialog", (String) a[0], (String) a[1], null, opzioni(voci, null),
                        1, 1, List.of(predefinita), List.of());
                yield s == null ? a[3] : voci.get(s.get(0));
            }
            case getChoices -> {
                final List<Object> voci = (List<Object>) a[3];
                // min e max a -1: Forge mostra soltanto (AbstractGuiGame.reveal), basta un OK senza scelte
                final boolean soloMostra = (Integer) a[1] < 0 || (Integer) a[2] < 0;
                final int min = soloMostra ? 0 : (Integer) a[1];
                final int max = soloMostra ? 0 : (Integer) a[2];
                final List<Object> gia = a[4] == null ? List.of() : (List<Object>) a[4];
                final List<Integer> predefinite = new ArrayList<>();
                for (final Object o : gia) {
                    final int i = voci.indexOf(o);
                    if (i >= 0) {
                        predefinite.add(i);
                    }
                }
                final List<Integer> s = scegli("getChoices", (String) a[0], null, null,
                        opzioni(voci, (FSerializableFunction<Object, String>) a[5]), min, max, predefinite, List.of());
                yield s == null ? primi(voci, min) : scelte(voci, s);
            }
            case chooseSingleEntityForEffect -> {
                final List<GameEntityView> voci = new ArrayList<>((List<? extends GameEntityView>) a[1]);
                final boolean facoltativa = (Boolean) a[3];
                final List<Integer> s = scegli("chooseSingleEntityForEffect", (String) a[0], null, null, opzioni(voci, null),
                        facoltativa ? 0 : 1, 1, List.of(), List.of());
                yield s == null ? (facoltativa || voci.isEmpty() ? null : voci.get(0)) : (s.isEmpty() ? null : voci.get(s.get(0)));
            }
            case chooseEntitiesForEffect -> {
                final List<GameEntityView> voci = new ArrayList<>((List<? extends GameEntityView>) a[1]);
                final int min = (Integer) a[2];
                final int max = (Integer) a[3];
                final List<Integer> s = scegli("chooseEntitiesForEffect", (String) a[0], null, null, opzioni(voci, null),
                        min, max, List.of(), List.of());
                yield s == null ? primi(voci, min) : scelte(voci, s);
            }
            case assignCombatDamage -> danno((CardView) a[0], (List<CardView>) a[1], (Integer) a[2],
                    (GameEntityView) a[3], (Boolean) a[4]);
            case order -> ordina(ev, a);
            // Fase 5, più avanti: divisioni generiche, manipolazione di elenchi. Scelta predefinita di Forge.
            case manipulateCardList -> {
                final List<CardView> carte = new ArrayList<>();
                ((Iterable<CardView>) a[1]).forEach(carte::add);
                yield nonGestita(ev, carte);
            }
            case assignGenericAmount -> {
                final Map<Object, Integer> bersagli = (Map<Object, Integer>) a[1];
                final Map<Object, Integer> r = new HashMap<>();
                if (!bersagli.isEmpty()) {
                    r.put(bersagli.keySet().iterator().next(), (Integer) a[2]);
                }
                yield nonGestita(ev, r);
            }
            default -> nonGestita(ev, null);
        };
    }

    /**
     * Ordinare tutti gli oggetti di un elenco (abilità innescate insieme, carte da mettere in cima al grimorio...).
     * Forge può mandarli in «sourceChoices» o, se ricorda un ordine già scelto, in «destChoices»: si uniscono.
     * Il primo dell'elenco è quello che Forge chiama «top» (per le abilità: si risolve per primo).
     * Le scelte di un sottoinsieme ordinato (remainingObjects diversi da 0, per esempio sfiancare) restano
     * alla scelta predefinita di Forge.
     */
    @SuppressWarnings("unchecked")
    private Object ordina(final GuiGameEvent ev, final Object[] a) {
        final List<Object> voci = new ArrayList<>();
        if (a[4] != null) {
            voci.addAll((List<Object>) a[4]);
        }
        if (a[5] != null) {
            voci.addAll((List<Object>) a[5]);
        }
        if ((Integer) a[2] != 0 || (Integer) a[3] != 0) {
            return nonGestita(ev, new IGuiGame.OrderResult<>(new ArrayList<>((List<Object>) a[4]), false));
        }
        if (voci.size() < 2) {
            return new IGuiGame.OrderResult<>(voci, false);
        }
        final List<Integer> predefinite = new ArrayList<>();
        for (int i = 0; i < voci.size(); i++) {
            predefinite.add(i);
        }
        final String testo = (a[1] == null ? "" : a[1] + ": ") + "il primo a sinistra";
        final List<Integer> s = scegli("order", testo, (String) a[0], (CardView) a[6], opzioni(voci, null),
                voci.size(), voci.size(), predefinite, List.of());
        return new IGuiGame.OrderResult<>(s == null ? voci : scelte(voci, s), false);
    }

    private Object nonGestita(final GuiGameEvent ev, final Object predefinita) {
        nonGestite.incrementAndGet();
        final JsonObject dati = new JsonObject();
        dati.addProperty("metodo", ev.getMethod().name());
        invio.accept("richiestaNonGestita", dati);
        System.err.println("[ponte] Richiesta non ancora gestita (fase successiva): " + ev.getMethod() + ", scelta predefinita");
        return predefinita;
    }

    private Boolean conferma(final String metodo, final String testo, final String titolo, final CardView carta,
                             final List<String> voci, final boolean predefinitoSi, final List<CardView> coinvolte) {
        final List<String> v = voci == null || voci.size() < 2 ? SI_NO : voci;
        final List<Integer> s = scegli(metodo, testo, titolo, carta, opzioni(v, null), 1, 1,
                List.of(predefinitoSi ? 0 : 1), coinvolte);
        return s == null ? predefinitoSi : s.get(0) == 0;
    }

    /**
     * Manda una richiesta di scelta e aspetta gli indici scelti. Ripete finché la risposta non è valida.
     * @return gli indici, oppure null se il client non c'è (vale la scelta predefinita)
     */
    private List<Integer> scegli(final String metodo, final String testo, final String titolo, final CardView carta,
                                 final JsonArray opzioni, final int min, final int max, final List<Integer> predefinite,
                                 final List<CardView> coinvolte) {
        final int massimo = Math.min(max, opzioni.size());
        final int minimo = Math.min(min, massimo);
        final JsonObject dati = new JsonObject();
        dati.addProperty("metodo", metodo);
        dati.addProperty("testo", testo == null ? "" : testo);
        dati.addProperty("titolo", titolo == null ? "" : titolo);
        if (carta != null) {
            dati.addProperty("carta", carta.getId());
        } else {
            dati.add("carta", null);
        }
        dati.add("opzioni", opzioni);
        dati.addProperty("min", minimo);
        dati.addProperty("max", massimo);
        final JsonArray pred = new JsonArray();
        predefinite.forEach(pred::add);
        dati.add("predefinite", pred);
        final JsonArray coinv = new JsonArray();
        coinvolte.forEach(c -> coinv.add(c.getId()));
        dati.add("coinvolte", coinv);
        while (true) {
            final JsonObject r = attendi("richiesta", dati);
            if (r == null) {
                return null;
            }
            final List<Integer> s = indici(r.get("scelte"), opzioni.size());
            if (s != null && s.size() >= minimo && s.size() <= massimo) {
                gestite.incrementAndGet();
                return s;
            }
            segnalaErrore.run();
        }
    }

    /** Indici distinti e nell'intervallo, oppure null se la risposta è malformata. */
    private static List<Integer> indici(final JsonElement e, final int quante) {
        if (e == null || !e.isJsonArray()) {
            return null;
        }
        final List<Integer> r = new ArrayList<>();
        final Set<Integer> visti = new HashSet<>();
        for (final JsonElement x : e.getAsJsonArray()) {
            final int i = x.getAsInt();
            if (i < 0 || i >= quante || !visti.add(i)) {
                return null;
            }
            r.add(i);
        }
        return r;
    }

    /** Manda la richiesta e blocca il thread di gioco fino alla risposta del client. */
    private JsonObject attendi(final String tipo, final JsonObject dati) {
        if (chiuso) {
            return null;
        }
        final int numero = contatore.incrementAndGet();
        final JsonObject d = dati.deepCopy();
        d.addProperty("richiesta", numero);
        final CompletableFuture<JsonObject> f = new CompletableFuture<>();
        inAttesa.put(numero, f);
        try {
            invio.accept(tipo, d);
            if (chiuso) {
                return null;
            }
            return f.get();
        } catch (final InterruptedException e) {
            Thread.currentThread().interrupt();
            return null;
        } catch (final ExecutionException e) {
            return null;
        } finally {
            inAttesa.remove(numero);
        }
    }

    // ------------------------------------------------------------ danno da combattimento (rischio R2)

    /**
     * Divisione del danno di un attaccante bloccato da più creature (o con travolgere).
     * Stessi controlli dell'interfaccia desktop di Forge (CMatchUI.assignCombatDamage, VAssignCombatDamage):
     * se il primo bloccante assorbe tutto non si chiede nulla; senza «ordine libero» un bloccante riceve
     * danno solo se quelli prima hanno già danno letale, e il giocatore solo se tutti i bloccanti ce l'hanno.
     * Al client si propone la divisione «letale in ordine», che può cambiare.
     */
    private Map<CardView, Integer> danno(final CardView attaccante, final List<CardView> bloccanti, final int danno,
                                         final GameEntityView difensore, final boolean ordineLibero) {
        final Map<CardView, Integer> r = new LinkedHashMap<>();
        if (danno <= 0 || bloccanti.isEmpty() && difensore == null) {
            return r;
        }
        final boolean toccoLetale = attaccante.getCurrentState() != null && attaccante.getCurrentState().hasDeathtouch();
        final int[] letale = new int[bloccanti.size()];
        for (int i = 0; i < letale.length; i++) {
            letale[i] = toccoLetale ? Math.min(1, Math.max(0, bloccanti.get(i).getLethalDamage()))
                    : Math.max(0, bloccanti.get(i).getLethalDamage());
        }
        if (!ordineLibero && !toccoLetale && !bloccanti.isEmpty() && letale[0] >= danno) {
            r.put(bloccanti.get(0), danno);
            return r;
        }
        final int[] proposta = proposta(letale, danno, difensore != null);

        final JsonObject dati = new JsonObject();
        dati.addProperty("attaccante", attaccante.getId());
        final JsonArray bl = new JsonArray();
        for (int i = 0; i < bloccanti.size(); i++) {
            final JsonObject b = new JsonObject();
            b.addProperty("carta", bloccanti.get(i).getId());
            b.addProperty("letale", letale[i]);
            bl.add(b);
        }
        dati.add("bloccanti", bl);
        dati.add("difensore", difensore == null ? null : JsonValori.valore(difensore, 0));
        dati.addProperty("danno", danno);
        dati.addProperty("ordineLibero", ordineLibero);
        final JsonArray pr = new JsonArray();
        for (final int x : proposta) pr.add(x);
        dati.add("proposta", pr);

        int[] scelta = null;
        while (scelta == null) {
            final JsonObject risposta = attendi("assegnaDanno", dati);
            if (risposta == null) {
                scelta = proposta;
                break;
            }
            scelta = dannoValido(risposta.get("danni"), letale, danno, difensore != null, ordineLibero);
            if (scelta == null) {
                segnalaErrore.run();
            } else {
                gestite.incrementAndGet();
            }
        }
        for (int i = 0; i < bloccanti.size(); i++) {
            if (scelta[i] > 0) {
                r.put(bloccanti.get(i), scelta[i]);
            }
        }
        if (difensore != null && scelta[bloccanti.size()] > 0) {
            r.put(null, scelta[bloccanti.size()]); // chiave vuota = il difensore (PlayerControllerHuman.assignCombatDamage)
        }
        return r;
    }

    /** Danno letale a ciascun bloccante in ordine; il resto al difensore se si può, altrimenti all'ultimo bloccante. */
    static int[] proposta(final int[] letale, final int danno, final boolean conDifensore) {
        final int[] p = new int[letale.length + (conDifensore ? 1 : 0)];
        int resto = danno;
        for (int i = 0; i < letale.length && resto > 0; i++) {
            final int x = Math.min(resto, letale[i]);
            p[i] = x;
            resto -= x;
        }
        if (resto > 0) {
            p[conDifensore ? letale.length : Math.max(0, letale.length - 1)] += resto;
        }
        return p;
    }

    /** Controlla una divisione del danno; null se non è valida. */
    static int[] dannoValido(final JsonElement e, final int[] letale, final int danno, final boolean conDifensore,
                             final boolean ordineLibero) {
        if (e == null || !e.isJsonArray() || e.getAsJsonArray().size() != letale.length + (conDifensore ? 1 : 0)) {
            return null;
        }
        final int[] d = new int[e.getAsJsonArray().size()];
        int somma = 0;
        for (int i = 0; i < d.length; i++) {
            d[i] = e.getAsJsonArray().get(i).getAsInt();
            if (d[i] < 0) {
                return null;
            }
            somma += d[i];
        }
        if (somma != danno) {
            return null;
        }
        if (!ordineLibero) {
            boolean precedentiLetali = true;
            for (int i = 0; i < letale.length; i++) {
                if (d[i] > 0 && !precedentiLetali) {
                    return null;
                }
                precedentiLetali &= d[i] >= letale[i];
            }
            if (conDifensore && d[letale.length] > 0 && !precedentiLetali) {
                return null;
            }
        }
        return d;
    }

    // ------------------------------------------------------------ opzioni

    private <T> JsonArray opzioni(final Collection<T> voci, final FSerializableFunction<T, String> testo) {
        final JsonArray r = new JsonArray();
        for (final T v : voci) {
            final JsonObject o = new JsonObject();
            o.addProperty("testo", etichetta(v, testo));
            if (v instanceof CardView || v instanceof PlayerView) {
                o.add("rif", JsonValori.valore(v, 0));
            } else if (v instanceof SpellAbilityView s && s.getHostCard() != null && visibile.test(s.getHostCard())) {
                // Abilità (per esempio innescate da ordinare): la carta da cui vengono, per mostrarla
                o.addProperty("carta", s.getHostCard().getId());
            }
            r.add(o);
        }
        return r;
    }

    private <T> String etichetta(final T v, final FSerializableFunction<T, String> testo) {
        if (v instanceof CardView c && !visibile.test(c)) {
            return "Carta coperta";
        }
        if (testo != null) {
            try {
                return testo.apply(v);
            } catch (final RuntimeException e) {
                // si ripiega sul testo dell'oggetto
            }
        }
        if (v instanceof CardView c) return c.getName();
        if (v instanceof PlayerView p) return p.getName();
        if (v instanceof SpellAbilityView s) return s.getDescription();
        if (v instanceof TrackableObject t) return String.valueOf(t);
        return String.valueOf(v);
    }

    private static String testo(final Object o, final String predefinito) {
        return o == null ? predefinito : o.toString();
    }

    private static List<Integer> valido(final int i, final int quante) {
        return i >= 0 && i < quante ? List.of(i) : List.of();
    }

    private static <T> List<T> scelte(final List<T> voci, final List<Integer> indici) {
        final List<T> r = new ArrayList<>();
        indici.forEach(i -> r.add(voci.get(i)));
        return r;
    }

    private static <T> List<T> primi(final List<T> voci, final int min) {
        return new ArrayList<>(voci.subList(0, Math.min(voci.size(), Math.max(0, min))));
    }
}
