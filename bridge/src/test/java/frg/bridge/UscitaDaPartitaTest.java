package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import org.java_websocket.client.WebSocketClient;
import org.java_websocket.handshake.ServerHandshake;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;
import org.junit.jupiter.api.io.TempDir;

import java.io.IOException;
import java.net.ServerSocket;
import java.net.URI;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.TimeUnit;
import java.util.function.BooleanSupplier;
import java.util.function.Predicate;
import java.util.stream.Stream;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Uscire da una partita contro tre IA (registri del beta tester, 20 e 23/12/2026): il giocatore se ne va, ma in gioco
 * restano più IA e per Forge la partita continua. Il ponte la deve chiudere, dare «fine», scrivere il riepilogo del
 * registro e rimandare subito «mazzi»; prima restava fermo fino alla durata massima, cioè 4 ore.
 */
class UscitaDaPartitaTest {

    /** «Un paio di secondi» per chi gioca; qui di più, perché i computer della CI sono lenti. */
    private static final int SUBITO = 10;
    private static final String MAZZO_CORTO = "Mazzo corto";

    @TempDir
    Path cartella;

    private int porta;
    private Client client;
    private CompletableFuture<Ponte.Esito> ponte;

    /** Il client del giocatore: sceglie i mazzi quando glielo si dice e gioca da solo finché non esce. */
    private static final class Client extends WebSocketClient {
        private volatile PilotaProva pilota = new PilotaProva(this::manda);
        private volatile int elenchi;
        private volatile int fini;
        private volatile JsonObject ultimaFine;
        private volatile JsonObject mazzi;

        Client(final int porta) {
            super(URI.create("ws://127.0.0.1:" + porta));
        }

        private void manda(final String m) {
            if (isOpen()) {
                send(m);
            }
        }

        void nuovaPartita(final String mio, final boolean utente) {
            pilota.chiudi();
            pilota = new PilotaProva(this::manda);
            final JsonObject d = new JsonObject();
            d.addProperty("formato", "commander");
            d.addProperty("tu", utente ? mio : mazzi.getAsJsonArray("commander").get(0).getAsJsonObject().get("nome").getAsString());
            d.addProperty("origineTu", utente ? "utente" : "");
            d.addProperty("avversari", 3);
            d.add("ie", new JsonArray());
            manda(PilotaProva.messaggio("nuovaPartita", d));
        }

        void abbandona() {
            pilota.fermo = true;
            manda(PilotaProva.messaggio("comando", PilotaProva.comando("abbandona", -1)));
        }

        boolean vede(final Predicate<PilotaProva> cosa) {
            final PilotaProva p = pilota;
            synchronized (p) {
                return cosa.test(p);
            }
        }

        @Override
        public void onMessage(final String testo) {
            final JsonObject m = JsonParser.parseString(testo).getAsJsonObject();
            switch (m.get("tipo").getAsString()) {
                case "mazzi" -> {
                    mazzi = m.getAsJsonObject("dati");
                    elenchi++;
                }
                case "fine" -> {
                    ultimaFine = m.getAsJsonObject("dati");
                    fini++;
                    pilota.ricevi(testo);
                }
                default -> pilota.ricevi(testo);
            }
        }

        @Override public void onOpen(final ServerHandshake h) { }
        @Override public void onClose(final int code, final String reason, final boolean remote) { }
        @Override public void onError(final Exception e) { }
    }

    @BeforeEach
    void apri() throws Exception {
        final Path miei = Files.createDirectories(cartella.resolve("mazzi"));
        // Sette carte: tutte nella mano iniziale. Alla prima pescata il grimorio è vuoto e il giocatore è eliminato
        Files.writeString(miei.resolve(MAZZO_CORTO + ".dck"),
                "[metadata]\nName=" + MAZZO_CORTO + "\n[Commander]\n1 Krenko, Mob Boss\n[Main]\n7 Mountain\n");
        System.setProperty("frg.mazzi.dir", miei.toString());
        System.setProperty("frg.registri", cartella.resolve("registri").toString());
        try (ServerSocket s = new ServerSocket(0)) {
            porta = s.getLocalPort();
        }
        ponte = CompletableFuture.supplyAsync(() -> {
            try {
                return Ponte.giocaConScelta(porta, 7, 300, 600);
            } catch (final Exception e) {
                throw new IllegalStateException(e);
            }
        }, r -> {
            final Thread t = new Thread(r, "ponte-prova");
            t.setDaemon(true);
            t.start();
        });
        collega();
    }

    @AfterEach
    void chiudi() {
        System.clearProperty("frg.mazzi.dir");
        System.clearProperty("frg.registri");
        client.pilota.chiudi();
        client.close();
    }

    @Test
    @Timeout(value = 10, unit = TimeUnit.MINUTES)
    void chiEsceTornaSubitoAlMenu() throws Exception {
        // 1. Alla prima domanda, ancora prima del primo turno
        client.nuovaPartita("", false);
        client.pilota.fermo = true;
        attendi("la prima domanda", 120, () -> client.vede(p -> p.perTipo.containsKey("prompt") || p.perTipo.containsKey("richiesta")));
        esceEControlla(1);

        // 2. A metà partita, con Forge che aspetta il giocatore
        client.nuovaPartita("", false);
        attendi("il secondo turno del giocatore", 240, () -> client.vede(p -> turno(p) >= 5 && diTurno(p) == p.io));
        esceEControlla(2);

        // 3. Da eliminato, mentre le tre IA continuano a giocare
        client.nuovaPartita(MAZZO_CORTO, true);
        attendi("il giocatore eliminato", 240, () -> client.vede(UscitaDaPartitaTest::eliminato));
        assertEquals(2, client.fini, "le IA giocano ancora: la partita non è finita da sola");
        esceEControlla(3);

        // 4. Chiudendo il gioco a metà partita: il ponte se ne accorge da solo, e chi torna trova il menu
        client.nuovaPartita("", false);
        attendi("il primo turno", 240, () -> client.vede(p -> turno(p) >= 1));
        client.pilota.chiudi();
        client.closeBlocking();
        final long via = System.nanoTime();
        collega();
        System.out.println("[test] Menu di nuovo pronto dopo " + (System.nanoTime() - via) / 1_000_000 + " ms");
        assertTrue(registri().stream().noneMatch(f -> f.contains("in-corso")), "registri rimasti aperti: " + registri());
        assertEquals(4, registri().size(), "un registro per partita: " + registri());

        client.close();
        assertTrue(ponte.get(60, TimeUnit.SECONDS).finita(), "l'ultima partita è finita");
    }

    private void esceEControlla(final int partita) throws Exception {
        final int elenchi = client.elenchi;
        final long via = System.nanoTime();
        client.abbandona();
        attendi("«fine» dopo l'uscita dalla partita " + partita, SUBITO, () -> client.fini == partita);
        attendi("«mazzi» dopo l'uscita dalla partita " + partita, SUBITO, () -> client.elenchi == elenchi + 1);
        System.out.println("[test] Partita " + partita + ": menu pronto dopo " + (System.nanoTime() - via) / 1_000_000 + " ms");
        assertTrue(client.ultimaFine.get("finita").getAsBoolean(), "la partita è finita: " + client.ultimaFine);
        assertTrue(!client.ultimaFine.has("vincitore") || client.ultimaFine.get("vincitore").isJsonNull(),
                "con tre IA ancora in gioco non ha vinto nessuno: " + client.ultimaFine);
        assertEquals(partita, registri().size(), "un registro per partita: " + registri());
        for (final String nome : registri()) {
            assertFalse(nome.contains("in-corso"), "registro rimasto aperto: " + nome);
            final String testo = Files.readString(cartella.resolve("registri").resolve(nome));
            assertTrue(testo.startsWith("=== FRG_ENHANCED · REGISTRO DELLA PARTITA ==="), "manca il riepilogo in " + nome);
            assertTrue(testo.lines().limit(8).anyMatch(r -> r.contains("nessun vincitore")), "esito sbagliato in " + nome);
        }
    }

    private void collega() throws Exception {
        final long limite = System.currentTimeMillis() + 300_000;
        while (true) {
            client = new Client(porta);
            if (client.connectBlocking(5, TimeUnit.SECONDS)) {
                break;
            }
            assertTrue(System.currentTimeMillis() < limite, "il client non si collega al ponte");
            Thread.sleep(300);
        }
        attendi("l'elenco dei mazzi", 60, () -> client.elenchi > 0);
    }

    private List<String> registri() throws IOException {
        try (Stream<Path> f = Files.list(cartella.resolve("registri"))) {
            return f.map(p -> p.getFileName().toString()).sorted().toList();
        }
    }

    private static int turno(final PilotaProva p) {
        final JsonObject g = p.partita();
        return g.has("Turn") ? g.get("Turn").getAsInt() : 0;
    }

    private static int diTurno(final PilotaProva p) {
        final JsonObject g = p.partita();
        return g.has("PlayerTurn") && !g.get("PlayerTurn").isJsonNull() ? g.get("PlayerTurn").getAsInt() : -1;
    }

    private static boolean eliminato(final PilotaProva p) {
        final JsonObject io = p.oggetti.get("giocatore:" + p.io);
        return io != null && io.has("HasLost") && io.get("HasLost").getAsBoolean();
    }

    private static void attendi(final String cosa, final int secondi, final BooleanSupplier vero) throws InterruptedException {
        final long limite = System.currentTimeMillis() + secondi * 1000L;
        while (!vero.getAsBoolean()) {
            assertTrue(System.currentTimeMillis() < limite, "Non arriva: " + cosa);
            Thread.sleep(50);
        }
    }
}
