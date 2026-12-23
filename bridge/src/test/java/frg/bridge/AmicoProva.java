package frg.bridge;

import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import org.java_websocket.client.WebSocketClient;
import org.java_websocket.handshake.ServerHandshake;

import java.net.URI;
import java.nio.ByteBuffer;
import java.util.concurrent.CountDownLatch;
import java.util.function.Consumer;

/** Un amico finto che entra con l'invito, come fa client/script/connessione_online.gd: due sali, poi solo messaggi cifrati. */
final class AmicoProva extends WebSocketClient {

    private final byte[] chiave;
    private final byte[] sale = Cifra.nuovoSale();
    private final JsonObject ingresso;
    private final Consumer<String> ascolto;
    private volatile Cifra cifra;
    final CountDownLatch chiuso = new CountDownLatch(1);
    volatile int codice;
    volatile JsonObject tavolo;
    volatile JsonObject avviso;

    AmicoProva(final Invito invito, final String nome, final String versione, final Consumer<String> ascolto) {
        super(URI.create("ws://127.0.0.1:" + invito.porta()));
        chiave = invito.chiave();
        ingresso = new JsonObject();
        ingresso.addProperty("nome", nome);
        ingresso.addProperty("versione", versione);
        this.ascolto = ascolto;
    }

    void manda(final String tipo, final JsonObject dati) {
        mandaTesto(TavoloOnline.busta(tipo, dati));
    }

    void mandaTesto(final String testo) {
        if (isOpen()) {
            cifra.invia(testo, this::send);
        }
    }

    /** I nomi dei seduti, con «pronto» per chi ha un mazzo. */
    static String posti(final JsonObject tavolo) {
        final StringBuilder s = new StringBuilder();
        if (tavolo != null) {
            tavolo.getAsJsonArray("posti").forEach(e -> {
                final JsonObject p = e.getAsJsonObject();
                final String chi = p.get("chi").getAsString();
                s.append(s.isEmpty() ? "" : ", ").append(chi.equals("libero") ? "-" : p.get("nome").getAsString())
                        .append(p.get("pronto").getAsBoolean() ? "+" : "");
            });
        }
        return s.toString();
    }

    @Override
    public void onOpen(final ServerHandshake h) {
        send(sale);
    }

    @Override
    public void onMessage(final ByteBuffer m) {
        final byte[] b = new byte[m.remaining()];
        m.get(b);
        if (cifra == null) {
            cifra = Cifra.amico(chiave, sale, b);
            manda("entra", ingresso);
            return;
        }
        final String testo = cifra.apri(b);
        if (testo == null) {
            throw new AssertionError("messaggio del tavolo illeggibile");
        }
        final JsonObject o = JsonParser.parseString(testo).getAsJsonObject();
        if (o.get("tipo").getAsString().equals("tavolo")) {
            tavolo = o.getAsJsonObject("dati");
        } else if (o.get("tipo").getAsString().equals("messaggio")) {
            avviso = o.getAsJsonObject("dati");
        }
        ascolto.accept(testo);
    }

    @Override
    public void onMessage(final String m) {
        throw new AssertionError("un messaggio in chiaro dal tavolo: " + m);
    }

    @Override
    public void onClose(final int code, final String motivo, final boolean remoto) {
        codice = code;
        chiuso.countDown();
    }

    @Override
    public void onError(final Exception e) {
        System.out.println("[test] errore dell'amico: " + e);
    }
}
