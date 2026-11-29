package frg.bridge;

import com.google.gson.Gson;
import com.google.gson.GsonBuilder;
import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import forge.game.GameView;
import forge.game.player.PlayerView;
import forge.gamemodes.net.DeltaPacket;
import forge.gamemodes.net.IRemote;
import forge.gamemodes.net.event.GuiGameEvent;
import forge.gamemodes.net.event.IdentifiableNetEvent;
import forge.gamemodes.net.event.NetEvent;
import forge.trackable.TrackableCollection;

import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.function.Consumer;
import java.util.function.Supplier;

/**
 * Il cuore del ponte: riceve i messaggi da ProtocolGuiGame di Forge e li trasforma
 * nei messaggi JSON di protocol/README.md (busta {v, n, tipo, dati}).
 */
public final class JsonRemote implements IRemote {

    public static final int VERSIONE_PROTOCOLLO = 0;

    private final Gson gson = new GsonBuilder().serializeNulls().create();
    private final Consumer<String> uscita;
    private final FiltroVisibilita filtro = new FiltroVisibilita();
    private final AtomicInteger numero = new AtomicInteger();
    private final AtomicInteger richiesteSenzaRisposta = new AtomicInteger();
    private volatile Supplier<GameView> partita = () -> null;

    /** @param uscita dove vanno i messaggi JSON già pronti (il server WebSocket) */
    public JsonRemote(final Consumer<String> uscita) {
        this.uscita = uscita;
    }

    void collegaPartita(final Supplier<GameView> partita) {
        this.partita = partita;
    }

    /** Richieste bloccanti arrivate senza un client capace di rispondere (in Fase 2 devono restare zero). */
    public int getRichiesteSenzaRisposta() {
        return richiesteSenzaRisposta.get();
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
            case applyDelta -> invia("delta", filtro.delta((DeltaPacket) a[0], partita.get()));
            case finishGame -> inviaFine();
            default -> {
                final JsonObject dati = new JsonObject();
                dati.add("argomenti", JsonValori.valore(a, 0));
                invia(ev.getMethod().name(), dati);
            }
        }
    }

    @Override
    public Object sendAndWait(final IdentifiableNetEvent event) {
        // Fase 2: nessun giocatore umano, quindi nessuna richiesta bloccante attesa.
        // Se arriva lo stesso, la si segnala e si lascia la scelta predefinita di Forge.
        richiesteSenzaRisposta.incrementAndGet();
        final GuiGameEvent ev = (GuiGameEvent) event;
        final JsonObject dati = new JsonObject();
        dati.addProperty("metodo", ev.getMethod().name());
        invia("richiestaNonGestita", dati);
        return null;
    }

    /** Messaggio finale: chi ha vinto, secondo lo stato di Forge. */
    JsonObject fine() {
        final JsonObject dati = new JsonObject();
        final GameView gv = partita.get();
        if (gv != null) {
            dati.addProperty("finita", gv.isGameOver());
            dati.addProperty("turno", gv.getTurn());
            dati.addProperty("squadraVincitrice", gv.getWinningTeam());
            dati.addProperty("vincitore", gv.isGameOver() ? gv.getWinningPlayerName() : null);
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

    private synchronized void invia(final String tipo, final JsonElement dati) {
        final JsonObject busta = new JsonObject();
        busta.addProperty("v", VERSIONE_PROTOCOLLO);
        busta.addProperty("n", numero.incrementAndGet());
        busta.addProperty("tipo", tipo);
        busta.add("dati", dati);
        uscita.accept(gson.toJson(busta));
    }
}
