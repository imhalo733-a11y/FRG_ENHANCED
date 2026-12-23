package frg.bridge;

import com.google.gson.Gson;
import com.google.gson.GsonBuilder;
import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import forge.game.Game;
import forge.game.GameView;
import forge.game.player.PlayerView;
import forge.gamemodes.net.DeltaPacket;
import forge.gamemodes.net.IRemote;
import forge.gamemodes.net.event.GuiGameEvent;
import forge.gamemodes.net.event.IdentifiableNetEvent;
import forge.gamemodes.net.event.NetEvent;
import forge.gamemodes.match.Selection;
import forge.trackable.TrackableCollection;

import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.function.Consumer;
import java.util.function.Supplier;

/**
 * Il cuore del ponte: riceve i messaggi da ProtocolGuiGame di Forge e li trasforma
 * nei messaggi JSON di protocol/README.md (busta {v, n, tipo, dati}).
 *
 * Dalla Fase 4 traduce anche le richieste al giocatore: i prompt (testo, pulsanti, selezione)
 * diventano messaggi puliti; le richieste bloccanti passano da {@link RichiesteBloccanti}.
 */
public final class JsonRemote implements IRemote {

    public static final int VERSIONE_PROTOCOLLO = 1;

    private final Gson gson = new GsonBuilder().serializeNulls().create();
    private final Consumer<String> uscita;
    /** I numeri delle carte di questo client; null = quelli di Forge. */
    private final NumeriCarte numeri;
    private final FiltroVisibilita filtro;
    private final AtomicInteger numero = new AtomicInteger();
    private final RichiesteBloccanti richieste;
    private volatile Supplier<GameView> vista = () -> null;
    private volatile Supplier<Game> partita = () -> null;
    private volatile Telemetria.Canale telemetria;
    private volatile java.util.function.BiFunction<String, Integer, JsonObject> pagamento = (t, c) -> null;
    private volatile java.util.function.IntFunction<String> annullare = c -> null;

    /** @param uscita dove vanno i messaggi JSON già pronti (il server WebSocket) */
    public JsonRemote(final Consumer<String> uscita) {
        this(uscita, null);
    }

    /** @param numeri fra più persone, i numeri con cui questo client conosce le carte (null = quelli di Forge) */
    JsonRemote(final Consumer<String> uscita, final NumeriCarte numeri) {
        this.uscita = uscita;
        this.numeri = numeri;
        this.filtro = new FiltroVisibilita(numeri);
        this.richieste = new RichiesteBloccanti(this::invia, filtro::visibile, () -> invia("azioneNonValida", new JsonObject()));
    }

    /** Un messaggio di questo client, con i numeri delle carte di Forge. */
    String inArrivo(final String messaggio) {
        return numeri == null ? messaggio : numeri.inArrivo(messaggio);
    }

    void collegaPartita(final Supplier<GameView> vista, final Supplier<Game> partita) {
        this.vista = vista;
        this.partita = partita;
    }

    /** Che cosa si sta pagando quando Forge chiede il mana ({@link Pagamento}, prova del 15/12/2026). */
    /** Che cosa fa «Annulla» in una scelta di carte (Pagamento.annullare). */
    void collegaAnnullare(final java.util.function.IntFunction<String> calcolo) {
        this.annullare = calcolo;
    }

    void collegaPagamento(final java.util.function.BiFunction<String, Integer, JsonObject> calcolo) {
        this.pagamento = calcolo == null ? (t, c) -> null : calcolo;
    }

    /** Il registro della partita, che riceve in breve ogni messaggio inviato (13/12/2026). */
    void collegaTelemetria(final Telemetria.Canale t) {
        this.telemetria = t;
    }

    /** Richieste bloccanti di fasi successive, a cui il ponte ha dato la scelta predefinita di Forge. */
    public int getRichiesteSenzaRisposta() {
        return richieste.getNonGestite();
    }

    /** Richieste bloccanti a cui il client ha risposto. */
    public int getRichiesteGestite() {
        return richieste.getGestite();
    }

    RichiesteBloccanti getRichieste() {
        return richieste;
    }

    @Override
    @SuppressWarnings("unchecked")
    public void send(final NetEvent event) {
        final GuiGameEvent ev = (GuiGameEvent) event;
        final Object[] a = ev.getObjects();
        switch (ev.getMethod()) {
            case setGameView -> {
                final JsonObject dati = new JsonObject();
                dati.add("oggetti", filtro.statoCompleto((GameView) a[0]));
                invia("statoCompleto", dati);
            }
            case openView -> {
                final TrackableCollection<PlayerView> miei = (TrackableCollection<PlayerView>) a[0];
                final List<PlayerView> giocatori = miei == null ? List.of() : new ArrayList<>(miei);
                filtro.impostaOsservatori(giocatori);
                final JsonArray ids = new JsonArray();
                giocatori.forEach(p -> ids.add(p.getId()));
                final JsonObject dati = new JsonObject();
                dati.add("giocatori", ids);
                invia("vista", dati);
            }
            case applyDelta -> invia("delta", filtro.delta((DeltaPacket) a[0], vista.get()));
            case finishGame -> inviaFine();
            case showPromptMessage -> {
                final JsonObject dati = new JsonObject();
                dati.add("giocatore", id(a[0]));
                dati.addProperty("testo", a[1] == null ? "" : TestiItaliani.pronto((String) a[1]));
                dati.add("carta", id(a[2]));
                aggiungiPagamento(dati);
                invia("prompt", dati);
            }
            case updateButtons -> {
                final JsonObject dati = new JsonObject();
                dati.add("giocatore", id(a[0]));
                dati.add("ok", pulsante(a[1], a[3]));
                dati.add("annulla", pulsante(a[2], a[4]));
                dati.addProperty("evidenziato", (Boolean) a[5] ? "ok" : "annulla");
                invia("pulsanti", dati);
            }
            case setSelection -> invia("selezione", selezione((Selection) a[0]));
            case awaitNextInput -> invia("attesa", new JsonObject());
            case alertUser -> invia("tocca", new JsonObject());
            case flashIncorrectAction -> invia("azioneNonValida", new JsonObject());
            case message, showErrorDialog -> {
                final JsonObject dati = new JsonObject();
                dati.addProperty("testo", a[0] == null ? "" : TestiItaliani.pronto(String.valueOf(a[0])));
                dati.addProperty("titolo", a[1] == null ? "" : TestiItaliani.pronto(String.valueOf(a[1])));
                dati.addProperty("errore", ev.getMethod() == forge.gamemodes.net.ProtocolMethod.showErrorDialog);
                invia("messaggio", dati);
            }
            default -> {
                final JsonObject dati = new JsonObject();
                dati.add("argomenti", JsonValori.valore(a, 0));
                invia(ev.getMethod().name(), dati);
            }
        }
    }

    @Override
    public Object sendAndWait(final IdentifiableNetEvent event) {
        // Il thread di gioco resta fermo qui finché il client risponde
        return richieste.rispondi((GuiGameEvent) event);
    }

    private static JsonElement id(final Object o) {
        return o instanceof forge.trackable.TrackableObject t ? new com.google.gson.JsonPrimitive(t.getId()) : com.google.gson.JsonNull.INSTANCE;
    }

    private static JsonObject pulsante(final Object testo, final Object attivo) {
        final JsonObject p = new JsonObject();
        p.addProperty("testo", testo == null ? "" : String.valueOf(testo));
        p.addProperty("attivo", Boolean.TRUE.equals(attivo));
        return p;
    }

    /** Cosa si può toccare sul tavolo (Selection di Forge). */
    private static JsonObject selezione(final Selection s) {
        final JsonObject d = new JsonObject();
        d.add("carte", ids(s.cards()));
        d.addProperty("min", s.min());
        d.addProperty("max", s.max());
        d.add("bersagli", JsonValori.valore(s.targets(), 0));
        d.add("scelte", JsonValori.valore(s.chosen(), 0));
        d.add("agibili", ids(s.actionable()));
        return d;
    }

    private static JsonArray ids(final List<? extends forge.trackable.TrackableObject> elenco) {
        final JsonArray r = new JsonArray();
        if (elenco != null) {
            elenco.forEach(o -> r.add(o.getId()));
        }
        return r;
    }

    /** Messaggio finale: chi ha vinto, secondo lo stato di Forge. */
    JsonObject fine() {
        final JsonObject dati = new JsonObject();
        final GameView gv = vista.get();
        if (gv != null) {
            final Game g = partita.get();
            final boolean finita = Ponte.finita(g);
            dati.addProperty("finita", finita);
            dati.addProperty("turno", gv.getTurn());
            dati.addProperty("squadraVincitrice", finita ? g.getOutcome().getWinningTeam() : -1);
            dati.addProperty("vincitore", Ponte.vincitore(g));
        }
        return dati;
    }

    /** Manda «fine» una volta sola, sia che la chieda Forge sia che la chiuda il ponte. */
    synchronized void inviaFine() {
        if (!fineInviata) {
            fineInviata = true;
            invia("fine", fine());
        }
    }

    private boolean fineInviata;

    synchronized void invia(final String tipo, final JsonElement dati) {
        final JsonObject busta = new JsonObject();
        busta.addProperty("v", VERSIONE_PROTOCOLLO);
        final int n = numero.incrementAndGet();
        busta.addProperty("n", n);
        busta.addProperty("tipo", tipo);
        busta.add("dati", numeri == null ? dati : numeri.inUscita(dati));
        uscita.accept(gson.toJson(busta));
        final Telemetria.Canale t = telemetria;
        if (t != null) {
            t.inviato(n, tipo, dati);
        }
    }

    /** Aggiunge «pagamento» a un prompt che chiede il mana, «annullare» a una scelta di carte; un errore del calcolo non deve mai fermare la partita. */
    private void aggiungiPagamento(final JsonObject dati) {
        try {
            final JsonElement carta = dati.get("carta");
            final int id = carta == null || carta.isJsonNull() ? -1 : carta.getAsInt();
            final JsonObject p = pagamento.apply(dati.get("testo").getAsString(), id);
            if (p != null) {
                dati.add("pagamento", p);
                return;
            }
            final String no = annullare.apply(id);
            if (no != null) {
                dati.addProperty("annullare", no);
            }
        } catch (final RuntimeException e) {
            System.err.println("[ponte] pagamento non calcolato: " + e);
        }
    }
}
