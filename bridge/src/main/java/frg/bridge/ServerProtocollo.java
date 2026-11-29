package frg.bridge;

import org.java_websocket.WebSocket;
import org.java_websocket.handshake.ClientHandshake;
import org.java_websocket.server.WebSocketServer;

import java.net.InetSocketAddress;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;

/**
 * Server WebSocket del ponte, solo su localhost. Manda a tutti i client collegati
 * i messaggi JSON del protocollo. In Fase 2 i messaggi dal client vengono solo registrati.
 */
final class ServerProtocollo extends WebSocketServer {

    private final CountDownLatch primoClient = new CountDownLatch(1);
    private final CountDownLatch avviato = new CountDownLatch(1);

    ServerProtocollo(final int porta) {
        super(new InetSocketAddress("127.0.0.1", porta));
        setReuseAddr(true);
    }

    void invia(final String json) {
        broadcast(json);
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
        primoClient.countDown();
    }

    @Override
    public void onClose(final WebSocket conn, final int code, final String reason, final boolean remote) {
        System.out.println("[ponte] Client scollegato (" + code + ")");
    }

    @Override
    public void onMessage(final WebSocket conn, final String message) {
        System.out.println("[ponte] Messaggio dal client ignorato in Fase 2: " + message);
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
