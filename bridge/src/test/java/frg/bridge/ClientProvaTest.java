package frg.bridge;

import org.junit.jupiter.api.Test;

import java.net.URI;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

class ClientProvaTest {

    /**
     * Il resoconto si stampa mentre arrivano ancora messaggi: è il rosso della Verifica del 23/12/2026 nella partita
     * fra quattro IA, finita bene ma chiusa con una ConcurrentModificationException.
     */
    @Test
    void ilResocontoSiStampaAncheMentreArrivanoMessaggi() throws Exception {
        final ClientProva c = new ClientProva(URI.create("ws://127.0.0.1:1"), false);
        final int messaggi = 1000;
        final CompletableFuture<Void> arrivi = CompletableFuture.runAsync(() -> {
            for (int n = 1; n <= messaggi; n++) {
                c.onMessage("{\"v\":" + JsonRemote.VERSIONE_PROTOCOLLO + ",\"n\":" + n + ",\"tipo\":\"tipo" + n + "\",\"dati\":{}}");
            }
        });
        while (!arrivi.isDone()) {
            c.resoconto();
        }
        arrivi.get(10, TimeUnit.SECONDS);
        assertNull(c.getRiepilogo().erroreFormato);
        assertTrue(c.resoconto().startsWith("Messaggi ricevuti: " + messaggi + " "));
    }
}
