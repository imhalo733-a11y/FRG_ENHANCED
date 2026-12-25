package frg.bridge;

import forge.gui.interfaces.IProgressBar;

/**
 * A che punto è l'avvio, per la schermata di caricamento del client (25/12/2026).
 *
 * Il collegamento con il client si apre solo quando Forge è pronto, quindi le tappe passano dal registro d'avvio
 * ({@link ConsoleSuFile}), che il client legge mentre aspetta: «[avvio] carte 640 (3906 ms)», «[avvio] regole (11328 ms)».
 * Il numero delle carte è quello che Forge dà alla barra della sua finestra di avvio ({@code FModel.initialize}): fino
 * a 800 le carte, fino a 900 le pedine, oltre le carte aggiunte dal giocatore. I millisecondi restano nel registro per
 * sapere quanto dura ogni tappa sul PC di chi gioca.
 *
 * Senza registro d'avvio (GIOCA.bat, CI) non scrive niente.
 */
final class Avvio implements IProgressBar {

    private static final long INIZIO = System.currentTimeMillis();

    private int massimo = 1000;

    static void segna(final String tappa) {
        if (ConsoleSuFile.attiva()) {
            System.out.println("[avvio] " + tappa + " (" + (System.currentTimeMillis() - INIZIO) + " ms)");
        }
    }

    @Override public void setValue(final int valore) {
        segna("carte " + valore);
    }

    @Override public int getMaximum() { return massimo; }
    @Override public void setMaximum(final int nuovo) { massimo = nuovo; }

    // Scritte e aspetto della barra di Forge: qui non c'è nessuna barra
    @Override public void setDescription(final String testo) { }
    @Override public void reset() { }
    @Override public void setShowETA(final boolean mostra) { }
    @Override public void setShowCount(final boolean mostra) { }
    @Override public void setPercentMode(final boolean percentuale) { }
}
