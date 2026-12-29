package frg.bridge;

import forge.ai.AiController;
import forge.ai.simulation.FlatMonteCarloPicker;
import forge.game.Game;

import java.util.List;
import java.util.Set;
import java.util.concurrent.TimeUnit;

/**
 * Quanto l'IA prova le mosse in anticipo (il «Monte Carlo» di Forge), secondo quello che il PC riesce a finire.
 *
 * Dopo aver scelto una mossa con il ragionamento normale, l'IA di Forge la confronta con altre giocandole su copie della
 * partita. Su un PC lento con il tavolo pieno non finisce nemmeno la prima copia: consuma i suoi 5 secondi senza aver
 * confrontato niente e, scaduto il tempo, passa e butta anche la mossa già scelta. Forge se ne accorge da solo in altri casi,
 * non in questo. Qui, quando una ricerca finisce senza confronto, o la decisione intera è durata troppo, la seguente è più
 * piccola e alla fine si spegne; dopo qualche turno si riprova un gradino più su. Dove il PC ce la fa non cambia niente.
 */
final class RicercaSuMisura {
    /** Le ricerche che hanno speso tempo senza confrontare due mosse. */
    private static final Set<String> A_VUOTO = Set.of("deadline", "too-slow", "no-time");
    private static final int PIENA = 0;
    private static final int PICCOLA = 1;
    private static final int SPENTA = 2;
    private static final List<String> NOMI = List.of("tutte", "poche", "nessuna");
    /** Dopo quanti turni (di tutti) si riprova la ricerca un gradino più grande. */
    static final int TURNI_PRIMA_DI_RIPROVARE = 8;

    /** Oltre, chi gioca aspetta troppo e il tempo dell'IA (5 secondi) sta per finire. Un PC veloce ne usa al massimo 3,3. */
    static final long TROPPO = TimeUnit.MILLISECONDS.toNanos(3500);

    private int misura = PIENA;
    private int cambiataAlTurno;
    private FlatMonteCarloPicker.Result ultima;
    private long inizio;

    /** Prima di una decisione. Nelle copie della partita la ricerca non c'è: non si tocca. */
    void prima(final AiController cervello, final Game partita) {
        if (!partita.getAIFlatMonteCarlo()) {
            return;
        }
        final int turno = partita.getPhaseHandler().getTurn();
        if (misura > PIENA && turno >= cambiataAlTurno + TURNI_PRIMA_DI_RIPROVARE) {
            cambia(misura - 1, turno);
        }
        // null: come decide la partita
        cervello.setFlatMonteCarloOverride(misura == SPENTA ? Boolean.FALSE : null);
        cervello.setFlatMonteCarloMaxOverride(misura == PIENA ? null : Boolean.FALSE);
        ultima = cervello.getLastFlatMonteCarloResult();
        inizio = System.nanoTime();
    }

    /** Dopo la decisione: se la ricerca è andata a vuoto o ci è voluto troppo, la prossima è più piccola. */
    void dopo(final AiController cervello, final Game partita) {
        if (!partita.getAIFlatMonteCarlo()) {
            return;
        }
        final FlatMonteCarloPicker.Result adesso = cervello.getLastFlatMonteCarloResult();
        final long durata = System.nanoTime() - inizio;
        final int prima = misura;
        esito(adesso == null || adesso == ultima ? "" : adesso.reason, durata, partita.getPhaseHandler().getTurn());
        if (durata > TROPPO || misura != prima) {
            // Nel registro della partita: dice se le pause dell'IA sono tornate, e se è il PC a non farcela
            System.out.println("[ponte] L'IA ha pensato " + TimeUnit.NANOSECONDS.toMillis(durata) + " ms; mosse provate in anticipo: "
                    + NOMI.get(misura));
        }
    }

    void esito(final String motivo, final long durata, final int turno) {
        if (misura < SPENTA && (A_VUOTO.contains(motivo) || durata > TROPPO)) {
            cambia(misura + 1, turno);
        }
    }

    private void cambia(final int nuova, final int turno) {
        misura = nuova;
        cambiataAlTurno = turno;
    }

    int misura() {
        return misura;
    }
}
