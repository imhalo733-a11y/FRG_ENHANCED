package frg.bridge;

import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import org.java_websocket.client.WebSocketClient;
import org.java_websocket.handshake.ServerHandshake;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

import java.net.ServerSocket;
import java.net.URI;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Fase 7, menu iniziale (Issue #21): con la schermata «Nuova partita» il ponte non si chiude a fine partita.
 * Il client sceglie i mazzi, si arrende appena il motore gli chiede qualcosa, riceve «fine» e di nuovo «mazzi»,
 * gioca una seconda partita e poi si scollega: solo allora il ponte finisce.
 */
class PiuPartiteTest {

    /** Client minimo: sceglie i mazzi semplici e si arrende alla prima domanda del motore. */
    private static final class Arrendevole extends WebSocketClient {
        final AtomicInteger mazzi = new AtomicInteger();
        final AtomicInteger fini = new AtomicInteger();
        final CountDownLatch dueFini = new CountDownLatch(2);
        private volatile boolean arreso;
        private final int partiteDaGiocare;
        /** Chiude il collegamento appena finisce una partita, come il client che torna al menu ricaricandosi. */
        volatile boolean chiudiAllaFine;

        Arrendevole(final URI uri, final int partite) {
            super(uri);
            partiteDaGiocare = partite;
        }

        private void manda(final String tipo, final JsonObject dati) {
            final JsonObject m = new JsonObject();
            m.addProperty("v", JsonRemote.VERSIONE_PROTOCOLLO);
            m.addProperty("tipo", tipo);
            m.add("dati", dati);
            send(m.toString());
        }

        @Override
        public void onMessage(final String testo) {
            final JsonObject m = JsonParser.parseString(testo).getAsJsonObject();
            final String tipo = m.get("tipo").getAsString();
            switch (tipo) {
                case "mazzi" -> {
                    if (mazzi.incrementAndGet() <= partiteDaGiocare) {
                        arreso = false;
                        final JsonObject d = new JsonObject();
                        d.addProperty("formato", "semplici");
                        manda("nuovaPartita", d);
                    } else {
                        close(); // il giocatore chiude il gioco dal menu
                    }
                }
                case "prompt", "richiesta", "tocca" -> {
                    if (!arreso) {
                        arreso = true;
                        final JsonObject d = new JsonObject();
                        d.addProperty("azione", "abbandona");
                        manda("comando", d);
                    }
                }
                case "fine" -> {
                    fini.incrementAndGet();
                    dueFini.countDown();
                    if (chiudiAllaFine) {
                        close();
                    }
                }
                default -> { }
            }
        }

        @Override public void onOpen(final ServerHandshake h) { }
        @Override public void onClose(final int code, final String reason, final boolean remote) { }
        @Override public void onError(final Exception e) { System.err.println("[test] " + e); }
    }

    @Test
    @Timeout(value = 8, unit = TimeUnit.MINUTES)
    void duePartiteConUnSoloAvvio() throws Exception {
        final int porta;
        try (ServerSocket s = new ServerSocket(0)) {
            porta = s.getLocalPort();
        }
        final ExecutorService ex = Executors.newSingleThreadExecutor();
        try {
            final Future<Ponte.Esito> esitoFuturo = ex.submit(() -> Ponte.giocaConScelta(porta, 7, 300, 300));
            Arrendevole client = null;
            final long limite = System.currentTimeMillis() + 300_000;
            while (System.currentTimeMillis() < limite) {
                final Arrendevole c = new Arrendevole(URI.create("ws://127.0.0.1:" + porta), 2);
                if (c.connectBlocking(5, TimeUnit.SECONDS)) {
                    client = c;
                    break;
                }
                Thread.sleep(1000);
            }
            assertNotNull(client, "il client si collega al ponte");
            assertTrue(client.dueFini.await(4, TimeUnit.MINUTES), "due partite finite; fini: " + client.fini.get());
            // Dopo la seconda il ponte rimanda l'elenco: il client chiude e il ponte finisce
            final Ponte.Esito esito = esitoFuturo.get(2, TimeUnit.MINUTES);
            System.out.println("[test] Esito dell'ultima partita: " + esito + ", elenchi dei mazzi: " + client.mazzi.get());
            assertTrue(esito.finita(), "l'ultima partita è finita");
            assertEquals("IA", esito.vincitore(), "il giocatore si è arreso");
            assertEquals(3, client.mazzi.get(), "un elenco dei mazzi all'inizio e uno dopo ogni partita");
            assertEquals(2, client.fini.get(), "un messaggio di fine per partita");
        } finally {
            ex.shutdownNow();
        }
    }

    @Test
    @Timeout(value = 8, unit = TimeUnit.MINUTES)
    void ilClientSiRicollegaFraUnaPartitaELAltra() throws Exception {
        final int porta;
        try (ServerSocket s = new ServerSocket(0)) {
            porta = s.getLocalPort();
        }
        final ExecutorService ex = Executors.newSingleThreadExecutor();
        try {
            final Future<Ponte.Esito> esitoFuturo = ex.submit(() -> Ponte.giocaConScelta(porta, 7, 300, 300));
            final Arrendevole primo = collega(porta, 1);
            primo.chiudiAllaFine = true;
            final long limite = System.currentTimeMillis() + 240_000;
            while (primo.fini.get() < 1 && System.currentTimeMillis() < limite) {
                Thread.sleep(200);
            }
            assertEquals(1, primo.fini.get(), "la prima partita finisce");
            Thread.sleep(1500); // il client si ricarica
            final Arrendevole secondo = collega(porta, 1);
            while (secondo.mazzi.get() < 2 && System.currentTimeMillis() < limite) {
                Thread.sleep(200);
            }
            assertEquals(1, secondo.fini.get(), "il client ricollegato riceve l'elenco e gioca un'altra partita");
            assertEquals(2, secondo.mazzi.get(), "un elenco al ricollegamento e uno dopo la sua partita");
            final Ponte.Esito esito = esitoFuturo.get(2, TimeUnit.MINUTES);
            assertTrue(esito.finita(), "l'ultima partita è finita: " + esito);
        } finally {
            ex.shutdownNow();
        }
    }

    private static Arrendevole collega(final int porta, final int partite) throws Exception {
        final long limite = System.currentTimeMillis() + 300_000;
        while (System.currentTimeMillis() < limite) {
            final Arrendevole c = new Arrendevole(URI.create("ws://127.0.0.1:" + porta), partite);
            if (c.connectBlocking(5, TimeUnit.SECONDS)) {
                return c;
            }
            Thread.sleep(1000);
        }
        throw new AssertionError("il client non si collega al ponte");
    }
}
