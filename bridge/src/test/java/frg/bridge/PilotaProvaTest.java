package frg.bridge;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** Il giocatore finto delle prove: non deve restare a premere un pulsante che non fa niente. */
class PilotaProvaTest {

    private static String messaggio(final String tipo, final String dati) {
        return "{\"v\":1,\"tipo\":\"" + tipo + "\",\"dati\":" + dati + "}";
    }

    /** «Auto» non riesce a pagare e Forge richiede la stessa cosa: dopo cinque volte si annulla. */
    @Test
    @Timeout(value = 30, unit = TimeUnit.SECONDS)
    void annullaUnPagamentoCheAutoNonRiesceAFare() throws Exception {
        final List<String> azioni = new CopyOnWriteArrayList<>();
        final AtomicReference<PilotaProva> pilota = new AtomicReference<>();
        final Runnable chiedi = () -> {
            pilota.get().ricevi(messaggio("prompt", "{\"testo\":\"Paga {G}\",\"pagamento\":{}}"));
            pilota.get().ricevi(messaggio("pulsanti", "{\"giocatore\":0,\"ok\":{\"testo\":\"Auto\",\"attivo\":true},"
                    + "\"annulla\":{\"testo\":\"Annulla\",\"attivo\":true}}"));
        };
        pilota.set(new PilotaProva(testo -> {
            azioni.add(testo.contains("\"annulla\"") ? "annulla" : testo.contains("\"ok\"") ? "ok" : testo);
            chiedi.run();
        }));
        try {
            pilota.get().ricevi(messaggio("vista", "{\"giocatori\":[0]}"));
            chiedi.run();
            final long fine = System.currentTimeMillis() + 5_000;
            while (azioni.size() < 6 && System.currentTimeMillis() < fine) {
                Thread.sleep(10);
            }
            assertTrue(azioni.size() >= 6, "il pilota si è fermato: " + azioni);
            assertEquals(List.of("ok", "ok", "ok", "ok", "ok", "annulla"), List.copyOf(azioni).subList(0, 6));
        } finally {
            pilota.get().chiudi();
        }
    }
}
