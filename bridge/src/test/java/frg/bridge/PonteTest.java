package frg.bridge;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

import java.net.ServerSocket;
import java.net.URI;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Criterio di riuscita della Fase 2 (docs/PIANO.md): una partita IA contro IA scorre
 * dall'inizio al vincitore attraverso il ponte, senza errori e senza informazioni nascoste.
 */
class PonteTest {

    @Test
    @Timeout(value = 10, unit = TimeUnit.MINUTES)
    void partitaCompletaAttraversoIlPonte() throws Exception {
        final int porta;
        try (ServerSocket s = new ServerSocket(0)) {
            porta = s.getLocalPort();
        }
        final ExecutorService ex = Executors.newSingleThreadExecutor();
        try {
            final Future<Ponte.Esito> esitoFuturo = ex.submit(() -> Ponte.trasmettiPartita(porta, 7, true, 300, 480));

            // Il ponte prepara Forge prima di aprire la porta: si riprova finché il collegamento riesce
            ClientProva client = null;
            final long limite = System.currentTimeMillis() + 300_000;
            while (System.currentTimeMillis() < limite) {
                final ClientProva c = new ClientProva(URI.create("ws://127.0.0.1:" + porta), false);
                if (c.connectBlocking(5, TimeUnit.SECONDS)) {
                    client = c;
                    break;
                }
                Thread.sleep(1000);
            }
            assertNotNull(client, "il client si collega al ponte");

            final Ponte.Esito esito = esitoFuturo.get(9, TimeUnit.MINUTES);
            assertTrue(client.attendiFine(30), "il messaggio di fine arriva al client");
            final ClientProva.Riepilogo r = client.getRiepilogo();
            System.out.println("[test] Esito del ponte: " + esito);
            System.out.println("[test] Messaggi: " + r.messaggi + " " + r.perTipo + ", turno " + r.ultimoTurno + ", vite " + r.vite
                    + ", carte coperte " + r.carteNascosteRicevute + ", carte scoperte con nome " + r.carteInCampoConNome);

            assertNull(r.erroreFormato, "tutti i messaggi rispettano il protocollo");
            assertTrue(esito.finita(), "la partita arriva alla fine");
            assertNotNull(esito.vincitore(), "c'è un vincitore");
            assertTrue(r.statoCompletoRicevuto, "il client riceve lo stato completo");
            assertTrue(r.perTipo.getOrDefault("delta", 0) > 10, "il client riceve gli aggiornamenti");
            assertTrue(r.fineRicevuta && r.finita, "il client riceve la fine della partita");
            assertEquals(esito.vincitore(), r.vincitore, "il client conosce il vincitore");
            assertEquals(0, r.buchiNellaNumerazione, "nessun messaggio perso");
            assertTrue(r.carteNascosteRicevute > 0, "il filtro ha coperto le carte in mano e nel grimorio");
            assertTrue(r.carteInCampoConNome > 0, "le carte scoperte arrivano con il nome: il filtro non copre troppo");
            assertTrue(r.illustrazioni > 0, "le carte scoperte arrivano con l'indirizzo dell'illustrazione");
            assertTrue(r.illustratori > 0, "con l'illustrazione arriva il nome dell'illustratore");
            assertEquals(0, r.illustrazioniNonValide, "indirizzi Scryfall ben formati: " + r.primaIllustrazioneNonValida);
            assertEquals(0, r.discordanzeZone, "zona delle carte e elenchi dei giocatori coincidono");
            assertEquals(0, r.fughe, "nessuna informazione nascosta inviata: " + r.primaFuga);
            assertEquals(0, esito.richiesteSenzaRisposta(), "nessuna richiesta bloccante in una partita IA contro IA");
            assertEquals(1, r.perTipo.getOrDefault("fine", 0), "un solo messaggio di fine");
            assertEquals(esito.turno(), r.ultimoTurno, "il client ha seguito la partita fino all'ultimo turno");
            client.close();
        } finally {
            ex.shutdownNow();
        }
    }
}
