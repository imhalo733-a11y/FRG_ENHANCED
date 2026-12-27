package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import forge.card.MagicColor;
import forge.game.GameEntityView;
import forge.game.card.CardView;
import forge.game.player.PlayerView;
import forge.game.spellability.SpellAbilityView;
import forge.gamemodes.net.ProtocolMethod;
import forge.gamemodes.net.event.GuiGameEvent;
import forge.gui.interfaces.IGuiGame;
import forge.trackable.TrackableObject;
import forge.trackable.TrackableProperty;
import forge.util.FSerializableFunction;
import forge.util.ITranslatable;
import forge.util.Localizer;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collection;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.locks.ReentrantLock;
import java.util.function.BiConsumer;
import java.util.function.Predicate;

/**
 * Le richieste bloccanti di Forge (Fase 4): il motore si ferma e aspetta una risposta precisa.
 *
 * Ogni richiesta diventa un messaggio «richiesta» con un elenco di opzioni scritte come testo,
 * oppure «assegnaDanno» per il danno da combattimento con più bloccanti, oppure «dividi» per una
 * quantità da dividere tra più voci (Fase 6). Il client risponde con gli indici delle opzioni (o con
 * i numeri); il ponte controlla la risposta, la ritraduce negli oggetti di Forge e sblocca il motore.
 * Una risposta non valida fa ripartire la stessa richiesta.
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
    /** Numero scelto con «Altro...» (oltre l'elenco di Forge): risponde alla domanda che Forge fa subito dopo. */
    private Integer numeroInSospeso;

    /**
     * @param invio         manda un messaggio al client (tipo, dati)
     * @param visibile      se il client può conoscere una carta (per non scriverne il nome nelle opzioni)
     * @param segnalaErrore avvisa il client che la risposta non era valida
     */
    private volatile java.util.function.Supplier<CardView> fonte = () -> null;

    RichiesteBloccanti(final BiConsumer<String, JsonObject> invio, final Predicate<CardView> visibile,
                       final Runnable segnalaErrore) {
        this.invio = invio;
        this.visibile = visibile;
        this.segnalaErrore = segnalaErrore;
    }

    /** Quanto mana puoi pagare quando Forge chiede X (ManaPerX); null se il titolo non è un annuncio. */
    private volatile java.util.function.Function<String, JsonObject> manaPerX = t -> null;

    void collegaManaPerX(final java.util.function.Function<String, JsonObject> calcolo) {
        this.manaPerX = calcolo == null ? t -> null : calcolo;
    }

    /** Aggiunge «mana» ai dati di una scelta di numeri; un errore del calcolo non deve mai fermare la partita. */
    private void aggiungiMana(final JsonObject dati, final String titolo) {
        try {
            final JsonObject mana = manaPerX.apply(titolo);
            if (mana != null) {
                dati.add("mana", mana);
            }
        } catch (final RuntimeException e) {
            System.err.println("ManaPerX: " + e);
        }
    }

    /** Chi sa dire quale carta si sta risolvendo adesso (il ponte la prende dalla pila di Forge). */
    void collegaFonte(final java.util.function.Supplier<CardView> fonte) {
        this.fonte = fonte == null ? () -> null : fonte;
    }

    private CardView fonteSicura() {
        try {
            final CardView c = fonte.get();
            return c != null && visibile.test(c) ? c : null;
        } catch (final RuntimeException e) {
            return null; // senza la carta la finestra funziona lo stesso
        }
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
        if (ev.getMethod() != ProtocolMethod.showInputDialog) {
            numeroInSospeso = null;
        }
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
                    yield scrivi((String) a[0], (String) a[1], (String) a[3], Boolean.TRUE.equals(a[5]));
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
                if (soloMostra && coperteDiFinePartita((String) a[0], voci)) {
                    System.out.println("[ponte] Carte coperte di chi esce dalla partita, non mostrate: " + voci.size());
                    yield List.of();
                }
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
                final JsonArray opz = opzioni(voci, (FSerializableFunction<Object, String>) a[5]);
                final List<Integer> s;
                if (max == 1 && numeriConAltro(voci)) {
                    // getInteger di Forge oltre la soglia: numeri fino a min+9 e «Altro...». Il client può
                    // scegliere un numero più grande: il ponte risponde «Altro...» e poi quel numero.
                    final JsonObject dati = dati("getChoices", (String) a[0], null, null, opz, min, max, predefinite, List.of());
                    dati.addProperty("altroNumero", true);
                    aggiungiMana(dati, (String) a[0]);
                    s = scegliNumero(dati, voci.size(), min, (Integer) voci.get(voci.size() - 2));
                } else if (max == 1 && soloNumeri(voci)) {
                    // chooseNumber di Forge (per esempio X di un costo obbligatorio): l'elenco intero dei numeri
                    final JsonObject dati = dati("getChoices", (String) a[0], null, null, opz, min, max, predefinite, List.of());
                    aggiungiMana(dati, (String) a[0]);
                    s = attendiScelte(dati, opz.size(), dati.get("min").getAsInt(), dati.get("max").getAsInt());
                } else {
                    s = scegli("getChoices", (String) a[0], null, null, opz, min, max, predefinite, List.of());
                }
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
            // manipulateCardList arriva solo con FPref.UI_SELECT_FROM_CARD_DISPLAYS, che il ponte spegne (Ponte.preparaForge)
            case manipulateCardList -> {
                final List<CardView> carte = new ArrayList<>();
                ((Iterable<CardView>) a[1]).forEach(carte::add);
                yield nonGestita(ev, carte);
            }
            case assignGenericAmount -> dividi((CardView) a[0], (Map<Object, Integer>) a[1], (Integer) a[2],
                    Boolean.TRUE.equals(a[3]), (String) a[4]);
            default -> nonGestita(ev, null);
        };
    }

    /**
     * Ordinare un elenco (Forge «order»). Con «oggetti che restano» a 0 e 0 si ordinano tutti (abilità innescate
     * insieme, carte da mettere in cima al grimorio...): Forge può mandarli in «sourceChoices» o, se ricorda un
     * ordine già scelto, in «destChoices»: si uniscono. Il primo dell'elenco è quello che Forge chiama «top»
     * (per le abilità: si risolve per primo).
     * Altrimenti (Fase 6, Issue #36) si sceglie un sottoinsieme, in ordine: carte da mettere in fondo dopo
     * «Profetizza», attaccanti da stremare o arruolare, «scegli fino a N carte» da una zona nascosta.
     */
    @SuppressWarnings("unchecked")
    private Object ordina(final GuiGameEvent ev, final Object[] a) {
        final List<Object> sorgente = a[4] == null ? List.of() : (List<Object>) a[4];
        final List<Object> arrivo = a[5] == null ? List.of() : (List<Object>) a[5];
        final List<Object> voci = new ArrayList<>(sorgente);
        voci.addAll(arrivo);
        if ((Integer) a[2] != 0 || (Integer) a[3] != 0) {
            return sottoinsieme(a, voci, sorgente.size());
        }
        if (voci.size() < 2 || pedineUguali(voci) || voci.get(0) instanceof CardView && inEsilio((String) a[0])) {
            return new IGuiGame.OrderResult<>(voci, false);
        }
        final List<Integer> predefinite = new ArrayList<>();
        for (int i = 0; i < voci.size(); i++) {
            predefinite.add(i);
        }
        final String testo = (a[1] == null ? "" : a[1] + ": ") + "la prima in alto";
        final List<Integer> s = scegli("order", testo, (String) a[0], (CardView) a[6], opzioni(voci, null),
                voci.size(), voci.size(), predefinite, List.of());
        return new IGuiGame.OrderResult<>(s == null ? voci : scelte(voci, s), false);
    }

    /**
     * L'ordine in esilio non conta (registro di Dani, 23/12/2026: 15 secondi per due carte di Vault 75): l'esilio non è
     * una zona ordinata e nessuna carta di Forge ne guarda l'ordine. Cimitero e grimorio invece restano una domanda.
     * Forge dice la zona solo nel titolo (PlayerControllerHuman.orderMoveToZoneList).
     */
    private static boolean inEsilio(final String titolo) {
        return Localizer.getInstance().getMessage("lblChooseOrderCardsPutIntoExile").equals(titolo);
    }

    /**
     * Quando qualcuno perde, Forge mostra le carte che aveva a faccia in giù (Game.onPlayerLost, regola 708.9) e aspetta
     * un «Ho visto»: serve a controllare che nessuno abbia barato, e qui le regole le tiene Forge. Nella partita di Dani
     * del 27/12/2026 era una finestra di quattro dorsi davanti alla vittoria. In due Forge mostra anche quelle di chi
     * vince: allora hanno perso tutti i suoi avversari. A partita in corso (Hauntwoods Shrieker) si mostra ancora.
     */
    private static boolean coperteDiFinePartita(final String titolo, final List<Object> voci) {
        if (titolo == null || voci.isEmpty() || !(voci.get(0) instanceof CardView c) || c.getOwner() == null
                || !titolo.startsWith(Localizer.getInstance().getMessage("lblRevealFaceDownCards").trim())) {
            return false;
        }
        return haPerso(c.getOwner()) || c.getOwner().getOpponents().stream().allMatch(RichiesteBloccanti::haPerso);
    }

    private static boolean haPerso(final PlayerView g) {
        return Boolean.TRUE.equals(JsonValori.effettive(g).get(TrackableProperty.HasLost));
    }

    /**
     * Pedine che nessuno distingue: ordinarle non cambia niente (registro del beta tester, 20/12/2026: 22 Goblin da
     * mettere in fila mentre andavano in esilio). Con forza, costituzione o segnalini diversi si chiede ancora.
     */
    private static boolean pedineUguali(final List<Object> voci) {
        if (!(voci.get(0) instanceof CardView prima)) {
            return false;
        }
        return voci.stream().allMatch(v -> v instanceof CardView c && c.isToken()
                && c.getCurrentState().getName().equals(prima.getCurrentState().getName())
                && c.getCurrentState().getPower() == prima.getCurrentState().getPower()
                && c.getCurrentState().getToughness() == prima.getCurrentState().getToughness()
                && Objects.equals(c.getCounters(), prima.getCounters()));
    }

    /**
     * Sottoinsieme ordinato. Le voci già nell'elenco di arrivo di Forge sono proposte come scelte; il client
     * manda gli indici scelti nell'ordine voluto e Forge riceve quell'elenco (le carte «da mettere in fondo»,
     * gli attaccanti «stremati»...). «gruppo» è il nome che Forge dà all'elenco delle scelte.
     */
    private Object sottoinsieme(final Object[] a, final List<Object> voci, final int inSorgente) {
        final int[] limiti = sceltePossibili(voci.size(), (Integer) a[2], (Integer) a[3]);
        if (limiti[1] == 0) {
            return new IGuiGame.OrderResult<>(new ArrayList<>(), false);
        }
        final List<Integer> predefinite = new ArrayList<>();
        for (int i = inSorgente; i < voci.size(); i++) {
            predefinite.add(i);
        }
        final JsonObject dati = dati("order", (String) a[0], null, (CardView) a[6], opzioni(voci, null),
                limiti[0], limiti[1], predefinite, List.of());
        dati.addProperty("gruppo", a[1] == null ? "" : (String) a[1]);
        final List<Integer> s = attendiScelte(dati, voci.size(), limiti[0], limiti[1]);
        if (s != null) {
            return new IGuiGame.OrderResult<>(scelte(voci, s), false);
        }
        // Client assente: le scelte già fatte se bastano, altrimenti le prime voci
        final boolean valide = predefinite.size() >= limiti[0] && predefinite.size() <= limiti[1];
        return new IGuiGame.OrderResult<>(valide ? scelte(voci, predefinite) : primi(voci, limiti[0]), false);
    }

    /**
     * Quante voci si possono scegliere, da «quanti oggetti devono restare» di Forge (DualListBox:
     * un massimo negativo vuol dire «quanti se ne vuole»).
     * @return {minimo, massimo} delle voci da scegliere
     */
    static int[] sceltePossibili(final int quante, final int restanoMin, final int restanoMax) {
        if (restanoMax < 0) {
            return new int[]{0, quante};
        }
        final int massimo = Math.max(0, quante - Math.max(0, restanoMin));
        final int minimo = Math.max(0, quante - restanoMax);
        return new int[]{Math.min(minimo, massimo), massimo};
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
        final JsonObject dati = dati(metodo, testo, titolo, carta, opzioni, min, max, predefinite, coinvolte);
        return attendiScelte(dati, opzioni.size(), dati.get("min").getAsInt(), dati.get("max").getAsInt());
    }

    /** I dati di un messaggio «richiesta». */
    private static JsonObject dati(final String metodo, final String testo, final String titolo, final CardView carta,
                                   final JsonArray opzioni, final int min, final int max, final List<Integer> predefinite,
                                   final List<CardView> coinvolte) {
        final int massimo = Math.min(max, opzioni.size());
        final int minimo = Math.min(min, massimo);
        final JsonObject dati = new JsonObject();
        dati.addProperty("metodo", metodo);
        dati.addProperty("testo", testo == null ? "" : TestiItaliani.pronto(testo));
        dati.addProperty("titolo", titolo == null ? "" : TestiItaliani.pronto(titolo));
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
        return dati;
    }

    /** Aspetta da 'minimo' a 'massimo' indici distinti su 'quante' opzioni; ripete finché la risposta non è valida. */
    private List<Integer> attendiScelte(final JsonObject dati, final int quante, final int minimo, final int massimo) {
        while (true) {
            final JsonObject r = attendi("richiesta", dati);
            if (r == null) {
                return null;
            }
            final List<Integer> s = indici(r.get("scelte"), quante);
            if (s != null && s.size() >= minimo && s.size() <= massimo) {
                gestite.incrementAndGet();
                return s;
            }
            segnalaErrore.run();
        }
    }

    // ------------------------------------------------------------ numeri oltre l'elenco e testo libero (Fase 6)

    /**
     * L'elenco di getInteger di Forge quando il numero può superare la soglia: numeri interi consecutivi,
     * poi una voce di testo («Altro...», AbstractGuiGame.getInteger).
     */
    /** Un elenco di soli numeri interi consecutivi (chooseNumber di Forge). */
    static boolean soloNumeri(final List<?> voci) {
        if (voci.isEmpty()) {
            return false;
        }
        for (int i = 0; i < voci.size(); i++) {
            if (!(voci.get(i) instanceof Integer n) || i > 0 && n != (Integer) voci.get(i - 1) + 1) {
                return false;
            }
        }
        return true;
    }

    static boolean numeriConAltro(final List<?> voci) {
        if (voci.size() < 2 || !(voci.get(voci.size() - 1) instanceof String)) {
            return false;
        }
        for (int i = 0; i < voci.size() - 1; i++) {
            if (!(voci.get(i) instanceof Integer n) || i > 0 && n != (Integer) voci.get(i - 1) + 1) {
                return false;
            }
        }
        return true;
    }

    /**
     * Come attendiScelte, ma scegliendo l'ultima voce («Altro...») il client manda anche «numero», più grande
     * dell'ultimo numero dell'elenco: resta in sospeso per la domanda che Forge fa subito dopo (scrivi).
     */
    private List<Integer> scegliNumero(final JsonObject dati, final int quante, final int minimo, final int ultimoNumero) {
        while (true) {
            final JsonObject r = attendi("richiesta", dati);
            if (r == null) {
                return null;
            }
            final List<Integer> s = indici(r.get("scelte"), quante);
            if (s != null && s.size() >= minimo && s.size() <= 1) {
                if (s.isEmpty() || s.get(0) < quante - 1) {
                    gestite.incrementAndGet();
                    return s;
                }
                final Integer n = intero(r.get("numero"));
                if (n != null && n > ultimoNumero) {
                    numeroInSospeso = n;
                    gestite.incrementAndGet();
                    return s;
                }
            }
            segnalaErrore.run();
        }
    }

    /**
     * Testo o numero scritto (showInputDialog senza voci): in partita è il numero dopo «Altro...». Se il client
     * lo ha già dato insieme ad «Altro...», si risponde subito. Il client risponde con «testo» (null = Annulla);
     * un numero deve essere fatto di sole cifre. Senza client si annulla, come la finestra di Forge.
     */
    private String scrivi(final String testo, final String titolo, final String iniziale, final boolean numerico) {
        if (numerico && numeroInSospeso != null) {
            final String n = String.valueOf(numeroInSospeso);
            numeroInSospeso = null;
            return n;
        }
        numeroInSospeso = null;
        final JsonObject dati = dati("showInputDialog", testo, titolo, null, new JsonArray(), 0, 0, List.of(), List.of());
        dati.addProperty("numerico", numerico);
        dati.addProperty("iniziale", iniziale == null ? "" : iniziale);
        while (true) {
            final JsonObject r = attendi("richiesta", dati);
            if (r == null) {
                return null;
            }
            final JsonElement t = r.get("testo");
            if (t == null || t.isJsonNull()) {
                gestite.incrementAndGet();
                return null;
            }
            final String scritto = t.getAsString().strip();
            if (!numerico || scritto.matches("[0-9]{1,9}")) {
                gestite.incrementAndGet();
                return scritto;
            }
            segnalaErrore.run();
        }
    }

    private static Integer intero(final JsonElement e) {
        if (e == null || !e.isJsonPrimitive() || !e.getAsJsonPrimitive().isNumber()) {
            return null;
        }
        final double d = e.getAsDouble();
        return d == Math.rint(d) && d >= 0 && d <= Integer.MAX_VALUE ? (int) d : null;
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

    /**
     * Una domanda alla volta: il client ne mostra una sola, e la seconda coprirebbe la prima, che resterebbe senza
     * risposta per sempre. Succede quando uno abbandona con carte a faccia in giù sul tavolo: Forge le mostra all'altro
     * dal thread di gioco e da quello dell'interfaccia insieme (Player.revealFaceDownCards).
     */
    private final ReentrantLock unaAllaVolta = new ReentrantLock();

    /** Manda la richiesta e blocca il thread di gioco fino alla risposta del client. */
    private JsonObject attendi(final String tipo, final JsonObject dati) {
        try {
            unaAllaVolta.lockInterruptibly();
        } catch (final InterruptedException e) {
            Thread.currentThread().interrupt();
            return null;
        }
        try {
            return mandaEAttendi(tipo, dati);
        } finally {
            unaAllaVolta.unlock();
        }
    }

    private JsonObject mandaEAttendi(final String tipo, final JsonObject dati) {
        if (chiuso) {
            return null;
        }
        final int numero = contatore.incrementAndGet();
        final JsonObject d = dati.deepCopy();
        d.addProperty("richiesta", numero);
        // La carta che sta causando la scelta (la magia o l'abilità che si sta risolvendo): il client la mostra
        // grande accanto alla finestra, come le carte vicine alle domande (prova del 10/12/2026)
        final CardView daChi = fonteSicura();
        if (daChi != null) {
            d.addProperty("fonte", daChi.getId());
        } else {
            d.add("fonte", null);
        }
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

    // ------------------------------------------------------------ dividere una quantità (Fase 6, Issue #36)

    /**
     * Dividere una quantità tra più voci (assignGenericAmount): danni o segnalini «divisi come preferisci» tra
     * i bersagli, scudi di prevenzione, mana di più colori. Stesse regole della finestra di Forge
     * (VAssignGenericAmount): la somma è esatta, ogni voce ha un massimo (il valore nella mappa di Forge) e,
     * con «almenoUno», ogni bersaglio riceve almeno 1. Ogni voce torna a Forge, anche con 0.
     */
    private Map<Object, Integer> dividi(final CardView fonte, final Map<Object, Integer> voci, final int quantita,
                                        final boolean almenoUno, final String etichetta) {
        final List<Object> chiavi = new ArrayList<>(voci.keySet());
        final Map<Object, Integer> r = new LinkedHashMap<>();
        if (chiavi.isEmpty()) {
            return r;
        }
        if (chiavi.size() == 1) {
            r.put(chiavi.get(0), quantita);
            return r;
        }
        final int[] massimi = new int[chiavi.size()];
        int somma = 0;
        for (int i = 0; i < massimi.length; i++) {
            final Integer m = voci.get(chiavi.get(i));
            massimi[i] = m == null ? quantita : Math.max(0, Math.min(m, quantita));
            somma += massimi[i];
        }
        if (somma < quantita) {
            Arrays.fill(massimi, quantita); // massimi impossibili da rispettare: valgono solo somma e minimo
        }
        final boolean minimoUno = almenoUno && chiavi.size() <= quantita;
        final int[] proposta = propostaDivisione(massimi, quantita, minimoUno);

        final JsonObject dati = new JsonObject();
        if (fonte != null) {
            dati.addProperty("carta", fonte.getId());
        } else {
            dati.add("carta", null);
        }
        dati.addProperty("etichetta", etichetta == null ? "" : etichetta);
        dati.addProperty("danno", eDanno(etichetta));
        dati.addProperty("quantita", quantita);
        dati.addProperty("almenoUno", minimoUno);
        final JsonArray elenco = opzioni(chiavi, null);
        for (int i = 0; i < chiavi.size(); i++) {
            final JsonObject o = elenco.get(i).getAsJsonObject();
            o.addProperty("massimo", massimi[i]);
            if (chiavi.get(i) instanceof CardView c && visibile.test(c)) {
                o.addProperty("letale", Math.max(0, c.getLethalDamage()));
            }
            if (chiavi.get(i) instanceof MagicColor.Color colore) {
                o.addProperty("mana", colore.getShortName()); // il client disegna l'icona del mana (W, U, B, R, G)
            }
        }
        dati.add("voci", elenco);
        final JsonArray pr = new JsonArray();
        for (final int x : proposta) pr.add(x);
        dati.add("proposta", pr);

        int[] scelta = null;
        while (scelta == null) {
            final JsonObject risposta = attendi("dividi", dati);
            if (risposta == null) {
                scelta = proposta;
                break;
            }
            scelta = divisioneValida(risposta.get("quantita"), massimi, quantita, minimoUno);
            if (scelta == null) {
                segnalaErrore.run();
            } else {
                gestite.incrementAndGet();
            }
        }
        for (int i = 0; i < chiavi.size(); i++) {
            r.put(chiavi.get(i), scelta[i]);
        }
        return r;
    }

    /** Se la quantità da dividere è danno (l'etichetta di Forge è «danno»): il client segna il danno letale. */
    private static boolean eDanno(final String etichetta) {
        try {
            return etichetta != null && etichetta.equalsIgnoreCase(Localizer.getInstance().getMessage("lblDamage"));
        } catch (final RuntimeException e) {
            return false; // lingue di Forge non caricate (prove del ponte)
        }
    }

    /** Il minimo a tutti (1 con «almenoUno»), poi il resto in ordine fino al massimo di ogni voce. */
    static int[] propostaDivisione(final int[] massimi, final int quantita, final boolean almenoUno) {
        final int[] p = new int[massimi.length];
        int resto = quantita;
        if (almenoUno) {
            for (int i = 0; i < p.length && resto > 0; i++) {
                p[i] = 1;
                resto--;
            }
        }
        for (int i = 0; i < p.length && resto > 0; i++) {
            final int x = Math.min(resto, Math.max(0, massimi[i] - p[i]));
            p[i] += x;
            resto -= x;
        }
        return p;
    }

    /** Controlla una divisione; null se non è valida. */
    static int[] divisioneValida(final JsonElement e, final int[] massimi, final int quantita, final boolean almenoUno) {
        if (e == null || !e.isJsonArray() || e.getAsJsonArray().size() != massimi.length) {
            return null;
        }
        final int[] d = new int[massimi.length];
        int somma = 0;
        for (int i = 0; i < d.length; i++) {
            final Integer x = intero(e.getAsJsonArray().get(i));
            if (x == null || x > massimi[i] || almenoUno && x < 1) {
                return null;
            }
            d[i] = x;
            somma += x;
        }
        return somma == quantita ? d : null;
    }

    // ------------------------------------------------------------ danno da combattimento (rischio R2)

    /**
     * Divisione del danno di un attaccante bloccato da più creature (o con travolgere).
     * Stessi controlli dell'interfaccia desktop di Forge (CMatchUI.assignCombatDamage, VAssignCombatDamage):
     * se il primo bloccante assorbe tutto non si chiede nulla; senza «ordine libero» un bloccante riceve
     * danno solo se quelli prima hanno già danno letale, e il giocatore solo se tutti i bloccanti ce l'hanno.
     * Forge dice sempre chi è il difensore: tocca a noi offrirlo solo a chi travolge, o a chi divide il danno
     * come preferisce (partita del responsabile del 27/12/2026: Lathliss, bloccata, faceva danno al giocatore).
     * Al client si propone la divisione «letale in ordine», che può cambiare.
     */
    private Map<CardView, Integer> danno(final CardView attaccante, final List<CardView> bloccanti, final int danno,
                                         final GameEntityView difensore, final boolean ordineLibero) {
        final Map<CardView, Integer> r = new LinkedHashMap<>();
        if (danno <= 0 || bloccanti.isEmpty() && difensore == null) {
            return r;
        }
        final CardView.CardStateView stato = attaccante.getCurrentState();
        final boolean toccoLetale = stato.hasDeathtouch();
        final boolean aScelta = ordineLibero && stato.hasDivideDamage();
        final boolean alDifensore = difensore != null && (stato.hasTrample() || aScelta);
        final int[] letale = new int[bloccanti.size()];
        for (int i = 0; i < letale.length; i++) {
            letale[i] = letale(bloccanti.get(i), toccoLetale);
        }
        if (!ordineLibero && !toccoLetale && !bloccanti.isEmpty() && letale[0] >= danno) {
            r.put(bloccanti.get(0), danno);
            return r;
        }
        final int[] proposta = proposta(letale, danno, alDifensore);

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
        dati.add("difensore", alDifensore ? JsonValori.valore(difensore, 0) : null);
        dati.addProperty("danno", danno);
        dati.addProperty("ordineLibero", ordineLibero);
        dati.addProperty("aScelta", aScelta);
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
            scelta = dannoValido(risposta.get("danni"), letale, danno, alDifensore, ordineLibero, aScelta);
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
        if (alDifensore && scelta[bloccanti.size()] > 0) {
            r.put(null, scelta[bloccanti.size()]); // chiave vuota = il difensore (PlayerControllerHuman.assignCombatDamage)
        }
        return r;
    }

    /** Il danno che basta per una creatura, o per un planeswalker (VAssignCombatDamage.getDamageToKill). */
    private static int letale(final CardView carta, final boolean toccoLetale) {
        if (carta.getCurrentState().isPlaneswalker()) {
            return Integer.parseInt(carta.getCurrentState().getLoyalty());
        }
        final int letale = Math.max(0, carta.getLethalDamage());
        return toccoLetale ? Math.min(1, letale) : letale;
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

    /**
     * Controlla una divisione del danno; null se non è valida. Con l'ordine libero i bloccanti si scelgono come si
     * vuole, ma il difensore riceve danno solo dopo che tutti hanno quello letale; con «a scelta» non c'è nessun vincolo.
     */
    static int[] dannoValido(final JsonElement e, final int[] letale, final int danno, final boolean conDifensore,
                             final boolean ordineLibero, final boolean aScelta) {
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
        if (aScelta) {
            return d;
        }
        boolean precedentiLetali = true;
        for (int i = 0; i < letale.length; i++) {
            if (!ordineLibero && d[i] > 0 && !precedentiLetali) {
                return null;
            }
            precedentiLetali &= d[i] >= letale[i];
        }
        return conDifensore && d[letale.length] > 0 && !precedentiLetali ? null : d;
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
        if (v instanceof ITranslatable t) return t.getTranslatedName(); // per esempio i colori del mana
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
