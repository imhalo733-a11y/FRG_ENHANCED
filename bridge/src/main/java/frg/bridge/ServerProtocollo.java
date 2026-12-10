package frg.bridge;

import org.java_websocket.WebSocket;
import org.java_websocket.handshake.ClientHandshake;
import org.java_websocket.server.WebSocketServer;

import java.net.InetSocketAddress;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.function.Consumer;

/**
 * Server WebSocket del ponte, solo su localhost. Manda a tutti i client collegati
 * i messaggi JSON del protocollo e consegna al ponte quelli che arrivano dal client
 * (comandi e risposte, dalla Fase 4).
 */
final class ServerProtocollo extends WebSocketServer {

    private final CountDownLatch primoClient = new CountDownLatch(1);
    private final CountDownLatch avviato = new CountDownLatch(1);
    private volatile Consumer<String> ricevitore = m -> System.out.println("[ponte] Messaggio dal client ignorato: " + m);
    private volatile Runnable allaChiusura = () -> { };
    private final java.util.concurrent.atomic.AtomicInteger collegamenti = new java.util.concurrent.atomic.AtomicInteger();

    ServerProtocollo(final int porta) {
        super(new InetSocketAddress("127.0.0.1", porta));
        setReuseAddr(true);
    }

    void invia(final String json) {
        broadcast(json);
    }

    /** Chi riceve i messaggi del client (sul thread del WebSocket). */
    void suMessaggio(final Consumer<String> r) {
        ricevitore = r;
    }

    /** Cosa fare quando un client si scollega. */
    void suChiusura(final Runnable r) {
        allaChiusura = r;
    }

    /** Quanti client si sono collegati finora: cambia quando un client si ricollega (Fase 7). */
    int collegamenti() {
        return collegamenti.get();
    }

    /** Vero se un client è collegato adesso. */
    boolean haClient() {
        return !getConnections().isEmpty();
    }

    boolean attendiClient(final long secondi) throws InterruptedException {
        return primoClient.await(secondi, TimeUnit.SECONDS);
    }

    boolean attendiAvvio(final long secondi) throws InterruptedException {
        return avviato.await(secondi, TimeUnit.SECONDS);
    }

    @Override
    public void onOpen(final WebSocket conn, final ClientHandshake handshake) {
        System.out.println("[ponte] Client collegato: " + conn.getRemoteSocketAddress());
        collegamenti.incrementAndGet();
        primoClient.countDown();
    }

    @Override
    public void onClose(final WebSocket conn, final int code, final String reason, final boolean remote) {
        System.out.println("[ponte] Client scollegato (" + code + ")");
        allaChiusura.run();
    }

    @Override
    public void onMessage(final WebSocket conn, final String message) {
        try {
            ricevitore.accept(message);
        } catch (final RuntimeException e) {
            System.err.println("[ponte] Messaggio del client non valido (" + e.getMessage() + "): "
                    + message.substring(0, Math.min(200, message.length())));
        }
    }

    @Override
    public void onError(final WebSocket conn, final Exception ex) {
        System.err.println("[ponte] Errore WebSocket: " + ex);
    }

    @Override
    public void onStart() {
        avviato.countDown();
    }
}
