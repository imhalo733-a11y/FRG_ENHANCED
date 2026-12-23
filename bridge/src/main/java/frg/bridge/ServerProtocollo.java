package frg.bridge;

import org.java_websocket.WebSocket;
import org.java_websocket.exceptions.WebsocketNotConnectedException;
import org.java_websocket.handshake.ClientHandshake;
import org.java_websocket.server.WebSocketServer;

import java.net.InetSocketAddress;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.function.Consumer;

/**
 * Server WebSocket del ponte, solo su localhost. Manda ai client i messaggi JSON del protocollo e consegna al
 * ponte quelli che arrivano (comandi e risposte, dalla Fase 4).
 *
 * Posti (Fase 9): in una partita fra più persone ogni client occupa un posto, il primo libero in ordine di arrivo,
 * e riceve solo i messaggi di quel posto; i suoi comandi valgono solo per quel posto. Chi arriva a posti finiti, o
 * a partita cominciata, viene chiuso fuori: entrando al posto di un altro ne vedrebbe la mano.
 * Con un posto solo (tutte le partite contro l'IA) resta com'era: ogni client collegato vale per quel posto, così un
 * client che si ricarica può tornare anche prima che il vecchio collegamento sia caduto.
 */
final class ServerProtocollo extends WebSocketServer {

    /** Codice di chiusura (4000-4999: riservati alle applicazioni) per chi non trova un posto. */
    static final int NESSUN_POSTO = 4001;

    /** Un posto della partita: chi lo occupa e chi ascolta i suoi messaggi. */
    private static final class Posto {
        private volatile WebSocket client;
        private volatile Consumer<String> ricevitore = m -> System.out.println("[ponte] Messaggio dal client ignorato: " + m);
        private volatile Runnable allaChiusura = () -> { };
    }

    private final Posto[] posti;
    private boolean ingressiChiusi;
    private final CountDownLatch primoClient = new CountDownLatch(1);
    private final CountDownLatch avviato = new CountDownLatch(1);
    private final AtomicInteger collegamenti = new AtomicInteger();

    ServerProtocollo(final int porta) {
        this(porta, 1);
    }

    /** @param quantiPosti quante persone giocano, ognuna dal suo client */
    ServerProtocollo(final int porta, final int quantiPosti) {
        super(new InetSocketAddress("127.0.0.1", porta));
        setReuseAddr(true);
        posti = new Posto[quantiPosti];
        for (int i = 0; i < quantiPosti; i++) {
            posti[i] = new Posto();
        }
    }

    /** Un messaggio per chi occupa quel posto, e per nessun altro. Se il posto è vuoto il messaggio va perso. */
    void invia(final int posto, final String json) {
        if (posti.length == 1) {
            broadcast(json);
            return;
        }
        final WebSocket c = posti[posto].client;
        if (c != null && c.isOpen()) {
            try {
                c.send(json);
            } catch (final WebsocketNotConnectedException e) {
                // Scollegato proprio adesso: ci pensa onClose
            }
        }
    }

    void invia(final String json) {
        invia(0, json);
    }

    /** Chi riceve i messaggi del client di quel posto (sul thread del WebSocket). */
    void suMessaggio(final int posto, final Consumer<String> r) {
        posti[posto].ricevitore = r;
    }

    void suMessaggio(final Consumer<String> r) {
        suMessaggio(0, r);
    }

    /** Cosa fare quando il client di quel posto si scollega. */
    void suChiusura(final int posto, final Runnable r) {
        posti[posto].allaChiusura = r;
    }

    void suChiusura(final Runnable r) {
        suChiusura(0, r);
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

    /**
     * Aspetta che ogni posto abbia il suo client, poi chiude gli ingressi. Chi se ne va prima dell'inizio libera il
     * posto per un altro.
     */
    boolean attendiTutti(final long secondi) throws InterruptedException {
        final long limite = System.nanoTime() + TimeUnit.SECONDS.toNanos(secondi);
        synchronized (posti) {
            while (occupati() < posti.length) {
                final long resta = TimeUnit.NANOSECONDS.toMillis(limite - System.nanoTime());
                if (resta <= 0) {
                    return false;
                }
                posti.wait(resta);
            }
            ingressiChiusi = true;
            return true;
        }
    }

    private int occupati() {
        int n = 0;
        for (final Posto p : posti) {
            if (p.client != null) {
                n++;
            }
        }
        return n;
    }

    /** Vero se il client di quel posto è ancora collegato. */
    boolean presente(final int posto) {
        return posti[posto].client != null;
    }

    boolean attendiAvvio(final long secondi) throws InterruptedException {
        return avviato.await(secondi, TimeUnit.SECONDS);
    }

    @Override
    public void onOpen(final WebSocket conn, final ClientHandshake handshake) {
        if (posti.length == 1) {
            conn.setAttachment(posti[0]);
            posti[0].client = conn;
            System.out.println("[ponte] Client collegato: " + conn.getRemoteSocketAddress());
        } else {
            synchronized (posti) {
                int libero = -1;
                for (int i = 0; i < posti.length && libero < 0 && !ingressiChiusi; i++) {
                    if (posti[i].client == null) {
                        libero = i;
                    }
                }
                if (libero < 0) {
                    System.out.println("[ponte] Client respinto, nessun posto libero: " + conn.getRemoteSocketAddress());
                    conn.close(NESSUN_POSTO, "nessun posto libero");
                    return;
                }
                conn.setAttachment(posti[libero]);
                posti[libero].client = conn;
                System.out.println("[ponte] Client collegato al posto " + (libero + 1) + " di " + posti.length + ": "
                        + conn.getRemoteSocketAddress());
                posti.notifyAll();
            }
        }
        collegamenti.incrementAndGet();
        primoClient.countDown();
    }

    @Override
    public void onClose(final WebSocket conn, final int code, final String reason, final boolean remote) {
        final Posto p = conn.getAttachment();
        if (p == null) {
            return; // non aveva un posto: la sua uscita non riguarda la partita
        }
        System.out.println("[ponte] Client scollegato (" + code + ")");
        synchronized (posti) {
            if (p.client == conn) {
                p.client = null;
            }
        }
        p.allaChiusura.run();
    }

    @Override
    public void onMessage(final WebSocket conn, final String message) {
        final Posto p = conn.getAttachment();
        if (p == null) {
            return; // respinto: i suoi messaggi non valgono per nessuno
        }
        try {
            p.ricevitore.accept(message);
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
