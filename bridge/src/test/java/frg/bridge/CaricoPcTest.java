package frg.bridge;

import org.junit.jupiter.api.Test;

import java.util.ArrayList;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** Memoria libera e processore del PC nel registro: le frasi, il momento giusto, e una misura vera di questo sistema. */
class CaricoPcTest {

    @Test
    void diceComEraIlPcInQuelMomento() {
        final CaricoPc c = new CaricoPc(0, r -> { });
        assertEquals("", c.riepilogo(), "partita più corta di una misura");
        c.aggiungi(new CaricoPc.Misura(0, 5000, 900, 40, 30, 20));
        c.aggiungi(new CaricoPc.Misura(5000, 65000, 100, 98, 12, 9000));
        c.aggiungi(new CaricoPc.Misura(65000, 70000, 500, -1, -1, 0));
        assertEquals("memoria libera 900 MB, processore 40% di cui Java 30%", c.quando(1200));
        assertEquals("memoria libera 100 MB, processore 98% di cui Java 12%, Java libera la sua memoria per 9000 ms su 60000",
                c.quando(30000));
        assertEquals("memoria libera 500 MB", c.quando(66000), "un sistema che non dice il processore");
        assertEquals("", c.quando(80000), "dopo l'ultima misura non si inventa");
        assertEquals("Carico del PC: memoria libera 500 MB in media, minima 100 alle 01:05 · processore 69% in media, massimo 98%"
                + " · Java ha passato 9020 ms a liberare la sua memoria (3 misure)\n", c.riepilogo());
    }

    @Test
    void misuraDavveroESiFerma() throws InterruptedException {
        final List<String> righe = new ArrayList<>();
        final CaricoPc c = new CaricoPc(System.currentTimeMillis(), righe::add);
        c.avvia();
        final long fine = System.currentTimeMillis() + 4 * CaricoPc.OGNI_MS;
        while (c.riepilogo().isEmpty() && System.currentTimeMillis() < fine) {
            Thread.sleep(100);
        }
        c.ferma();
        final String testo = c.riepilogo();
        assertTrue(testo.matches("(?s)Carico del PC: memoria libera \\d+ MB in media, .*processore \\d+% in media.*\\(1 misure\\)\\n"), testo);
        assertTrue(righe.isEmpty(), "una riga di cronaca al minuto, non a ogni misura");
    }
}
