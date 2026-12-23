package frg.bridge;

import org.java_websocket.WebSocket;
import org.java_websocket.drafts.Draft_6455;
import org.java_websocket.exceptions.WebsocketNotConnectedException;
import org.java_websocket.handshake.ClientHandshake;
import org.java_websocket.server.WebSocketServer;

import java.net.InetSocketAddress;
import java.nio.ByteBuffer;
import java.util.List;
import java.util.Timer;
import java.util.TimerTask;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;

/**
 * La porta da cui entrano gli amici (Fase 9). È un server a parte: quello del client di casa ({@link ServerProtocollo})
 * resta su localhost, questo ascolta su tutte le reti e perciò non si fida di nessuno. Finché un collegamento non ha
 * mandato un messaggio cifrato con la chiave dell'invito, riceve soltanto 16 byte a caso.
 */
final class ServerAmici extends WebSocketServer {

    /** Tavolo pieno, o partita già cominciata: lo stesso codice di {@link ServerProtocollo#NESSUN_POSTO}. */
    static final int PIENO = ServerProtocollo.NESSUN_POSTO;
    static final int VERSIONE_DIVERSA = 4002;
    static final int CHIAVE_SBAGLIATA = 4003;
    static final int TOLTO = 4004;
    static final int TAVOLO_CHIUSO = 4005;

    /** Un mazzo da 250 carte diverse sta sotto i 40 KB. */
    private static final int MESSAGGIO_MASSIMO = 256 * 1024;
    private static final int COLLEGAMENTI_MASSIMI = 32;
    private static final int INGRESSO_SECONDI = 10;
    /** Dopo quanto un amico sparito senza salutare si considera scollegato: fra questo tempo e una volta e mezzo. */
    private static final int SILENZIO_SECONDI = 20;

    /** Un collegamento dall'esterno: prima il sale, poi solo messaggi cifrati. */
    static final class Amico {
        private final WebSocket conn;
        private volatile Cifra cifra;
        private volatile boolean riconosciuto;

        private Amico(final WebSocket conn) {
            this.conn = conn;
        }

        void invia(final String json) {
            final Cifra c = cifra;
            if (c != null && conn.isOpen()) {
                try {
                    c.invia(json, conn::send);
                } catch (final WebsocketNotConnectedException e) {
                    // Scollegato proprio adesso: ci pensa onClose
                }
            }
        }

        void chiudi(final int codice) {
            conn.close(codice);
        }

        boolean aperto() {
            return conn.isOpen();
        }
    }

    /** Chi gestisce il tavolo. I messaggi arrivano già decifrati, nell'ordine in cui l'amico li ha mandati. */
    interface Ascolto {
        void messaggio(Amico a, String testo);

        void uscito(Amico a);
    }

    private final byte[] chiave;
    private final Ascolto ascolto;
    private final CountDownLatch pronto = new CountDownLatch(1);
    private final Timer ingressi = new Timer("ingressi-amici", true);
    private volatile boolean fallito;

    ServerAmici(final int porta, final byte[] chiave, final Ascolto ascolto) {
        super(new InetSocketAddress(porta), 2, List.of(new Draft_6455(List.of(), MESSAGGIO_MASSIMO)));
        this.chiave = chiave;
        this.ascolto = ascolto;
        setReuseAddr(true);
        setConnectionLostTimeout(SILENZIO_SECONDI);
        setDaemon(true);
    }

    /** Falso se la porta è occupata da un altro programma. */
    boolean avvia() throws InterruptedException {
        start();
        return pronto.await(10, TimeUnit.SECONDS) && !fallito;
    }

    void ferma() {
        ingressi.cancel();
        try {
            stop(1000);
        } catch (final InterruptedException e) {
            Thread.currentThread().interrupt();
        }
    }

    @Override
    public void onStart() {
        pronto.countDown();
    }

    @Override
    public void onOpen(final WebSocket conn, final ClientHandshake handshake) {
        if (getConnections().size() > COLLEGAMENTI_MASSIMI) {
            conn.close(PIENO);
            return;
        }
        final Amico a = new Amico(conn);
        conn.setAttachment(a);
        try {
            ingressi.schedule(new TimerTask() {
                @Override
                public void run() {
                    if (!a.riconosciuto) {
                        conn.close(CHIAVE_SBAGLIATA);
                    }
                }
            }, INGRESSO_SECONDI * 1000L);
        } catch (final IllegalStateException e) {
            conn.close(TAVOLO_CHIUSO); // il tavolo si sta chiudendo
        }
    }

    @Override
    public void onMessage(final WebSocket conn, final ByteBuffer messaggio) {
        final Amico a = conn.getAttachment();
        if (a == null) {
            return;
        }
        final byte[] b = new byte[messaggio.remaining()];
        messaggio.get(b);
        if (a.cifra == null) {
            if (b.length != Cifra.SALE) {
                conn.close(CHIAVE_SBAGLIATA);
                return;
            }
            final byte[] sale = Cifra.nuovoSale();
            conn.send(sale);
            a.cifra = Cifra.tavolo(chiave, b, sale);
            return;
        }
        final String testo = a.cifra.apri(b);
        if (testo == null) {
            conn.close(CHIAVE_SBAGLIATA);
            return;
        }
        a.riconosciuto = true;
        try {
            ascolto.messaggio(a, testo);
        } catch (final RuntimeException | StackOverflowError e) {
            // Un messaggio malformato non deve fermare il tavolo degli altri
            System.err.println("[ponte] Messaggio di un amico non valido: " + e.getClass().getSimpleName());
        }
    }

    @Override
    public void onMessage(final WebSocket conn, final String messaggio) {
        conn.close(CHIAVE_SBAGLIATA); // gli amici parlano solo cifrato
    }

    @Override
    public void onClose(final WebSocket conn, final int code, final String reason, final boolean remote) {
        final Amico a = conn.getAttachment();
        if (a != null && a.riconosciuto) {
            ascolto.uscito(a);
        }
    }

    @Override
    public void onError(final WebSocket conn, final Exception ex) {
        if (conn == null) {
            fallito = true; // la porta non si apre
            pronto.countDown();
        }
        System.err.println("[ponte] Errore nel collegamento con gli amici: " + ex.getClass().getSimpleName());
    }
}
