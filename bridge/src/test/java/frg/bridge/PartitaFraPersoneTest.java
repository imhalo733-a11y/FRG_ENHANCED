package frg.bridge;

import org.java_websocket.client.WebSocketClient;
import org.java_websocket.handshake.ServerHandshake;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

import java.net.ConnectException;
import java.net.ServerSocket;
import java.net.URI;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.function.BooleanSupplier;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Fase 9: più persone nella stessa partita con collegamenti veri, come li apre il client Godot. Qui si prova chi
 * entra, chi resta fuori e chi se ne va; cosa può vedere ognuno lo prova {@link FugheFraPersoneTest}.
 */
class PartitaFraPersoneTest {

    private final List<Client> client = new ArrayList<>();

    /** Un giocatore finto collegato al ponte. */
    private static final class Client extends WebSocketClient {
        private final PilotaProva pilota = new PilotaProva(this::manda);
        private final CountDownLatch chiuso = new CountDownLatch(1);
        private volatile int codice;

        Client(final int porta) {
            super(URI.create("ws://127.0.0.1:" + porta));
        }

        private void manda(final String m) {
            if (isOpen()) {
                send(m);
            }
        }

        int turno() {
            synchronized (pilota) {
                return pilota.oggetti.entrySet().stream().filter(e -> e.getKey().startsWith("partita:"))
                        .filter(e -> e.getValue().has("Turn")).mapToInt(e -> e.getValue().get("Turn").getAsInt()).max().orElse(0);
            }
        }

        @Override
        public void onOpen(final ServerHandshake s) {
        }

        @Override
        public void onMessage(final String m) {
            pilota.ricevi(m);
        }

        @Override
        public void onClose(final int code, final String motivo, final boolean remoto) {
            codice = code;
            chiuso.countDown();
        }

        @Override
        public void onError(final Exception e) {
            if (!(e instanceof ConnectException)) { // il ponte non è ancora in ascolto: collega() riprova
                System.out.println("[test] errore del client: " + e);
            }
        }
    }

    @AfterEach
    void chiudi() {
        client.forEach(c -> {
            c.pilota.chiudi();
            c.close();
        });
    }

    @Test
    @Timeout(value = 4, unit = TimeUnit.MINUTES)
    void duePersoneGiocanoFinoInFondoEUnaTerzaRestaFuori() throws Exception {
        final int porta = portaLibera();
        final CompletableFuture<Ponte.Esito> partita = apri(porta, 2, 0, List.of());
        final Client uno = collega(porta);
        final Client due = collega(porta);
        final Client terzo = collega(porta);
        assertTrue(terzo.chiuso.await(20, TimeUnit.SECONDS), "il terzo client viene chiuso fuori");
        assertEquals(ServerProtocollo.NESSUN_POSTO, terzo.codice);
        assertTrue(terzo.pilota.perTipo.isEmpty(), "e non ha visto niente: " + terzo.pilota.perTipo);

        final Ponte.Esito esito = partita.get(200, TimeUnit.SECONDS);
        System.out.println("[test] esito " + esito + " " + uno.pilota.perTipo + " " + due.pilota.perTipo);
        assertTrue(esito.finita());
        assertNotEquals(uno.pilota.io, due.pilota.io, "ognuno è un giocatore diverso");
        for (final Client c : List.of(uno, due)) {
            assertTrue(c.pilota.fine, "la fine arriva a tutti e due");
            assertTrue(c.pilota.carteGiocate > 2, "carte giocate: " + c.pilota.carteGiocate);
            assertEquals(1, c.pilota.perTipo.get("vista"));
            assertFalse(c.pilota.perTipo.containsKey("precaricaAvversari"), "il mazzo dell'altro è segreto");
        }
    }

    @Test
    @Timeout(value = 4, unit = TimeUnit.MINUTES)
    void chiSiScollegaPerdeELaltroVince() throws Exception {
        final int porta = portaLibera();
        final CompletableFuture<Ponte.Esito> partita = apri(porta, 2, 0, List.of());
        final Client uno = collega(porta);
        final Client due = collega(porta);
        attendi("il secondo turno", 90, () -> due.turno() >= 2);
        uno.pilota.fermo = true; // smette di rispondere: Forge resta ad aspettare lui
        Thread.sleep(1000);
        uno.close();
        final Ponte.Esito esito = partita.get(20, TimeUnit.SECONDS);
        assertTrue(esito.finita());
        assertEquals("Giocatore 2", esito.vincitore());
        assertTrue(due.pilota.fine);
    }

    @Test
    @Timeout(value = 5, unit = TimeUnit.MINUTES)
    void chiAbbandonaNonFermaGliAltri() throws Exception {
        final int porta = portaLibera();
        final CompletableFuture<Ponte.Esito> partita = apri(porta, 2, 1,
                List.of("Arm for Battle [CMR] [2020]", "Draconic Domination [C17] [2017]"));
        final Client uno = collega(porta);
        final Client due = collega(porta);
        attendi("il secondo turno", 120, () -> due.turno() >= 2);
        uno.pilota.fermo = true;
        Thread.sleep(1000);
        uno.manda(PilotaProva.messaggio("comando", PilotaProva.comando("abbandona", -1)));
        attendi("la fine per chi abbandona", 10, () -> uno.pilota.fine);
        assertFalse(due.pilota.fine, "per l'altro la partita continua");
        final int turno = due.turno();
        attendi("altri tre turni senza di lui", 90, () -> due.turno() >= turno + 3 || partita.isDone());
        assertFalse(partita.isDone(), "restano una persona e un'IA: si gioca ancora");
        due.close();
        assertTrue(partita.get(20, TimeUnit.SECONDS).finita(), "senza più persone la partita si chiude");
    }

    private static CompletableFuture<Ponte.Esito> apri(final int porta, final int umani, final int ia, final List<String> mazzi) {
        return CompletableFuture.supplyAsync(() -> {
            try {
                return Ponte.giocaFraPersone(porta, 7, 120, 180, umani, ia, mazzi, List.of());
            } catch (final Exception e) {
                throw new IllegalStateException(e);
            }
        });
    }

    /** Si collega quando il ponte è pronto: Forge ci mette un po' ad avviarsi. */
    private Client collega(final int porta) throws Exception {
        final long fine = System.currentTimeMillis() + 120_000;
        while (System.currentTimeMillis() < fine) {
            final Client c = new Client(porta);
            if (c.connectBlocking(5, TimeUnit.SECONDS)) {
                client.add(c);
                Thread.sleep(200); // i posti si danno in ordine di arrivo
                return c;
            }
            c.pilota.chiudi();
            Thread.sleep(300);
        }
        throw new AssertionError("il ponte non ha mai risposto sulla porta " + porta);
    }

    private static void attendi(final String cosa, final int secondi, final BooleanSupplier vero) throws InterruptedException {
        final long fine = System.currentTimeMillis() + secondi * 1000L;
        while (!vero.getAsBoolean()) {
            assertTrue(System.currentTimeMillis() < fine, "mai arrivato: " + cosa);
            Thread.sleep(50);
        }
    }

    private static int portaLibera() throws Exception {
        try (ServerSocket s = new ServerSocket(0)) {
            return s.getLocalPort();
        }
    }
}
