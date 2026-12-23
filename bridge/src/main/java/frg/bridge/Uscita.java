package frg.bridge;

import forge.game.Game;
import forge.game.GameEndReason;
import forge.game.player.Player;
import forge.gamemodes.match.DrawOfferCoordinator;
import forge.gamemodes.match.HostedMatch;
import forge.gui.GuiBase;
import forge.player.PlayerControllerHuman;

/**
 * Il giocatore esce da una partita contro sole IA («Menu principale», «Abbandona», gioco chiuso): la partita finisce,
 * qualunque sia il numero di IA ancora in gioco.
 *
 * Arrendersi non basta: con due o più IA rimaste {@code GameAction.checkGameOverCondition} toglie solo il giocatore, e
 * chi è già eliminato non ha più niente da cui arrendersi. Il ponte restava in quella partita fino alla durata massima
 * e il menu non riceveva i mazzi (registri del beta tester, 20 e 23/12/2026). Forge ha lo stesso caso in
 * {@code AbstractGuiGame.concede}: chiude la partita con {@code GameEndReason.AllHumansLost}.
 *
 * Fra più persone non si usa: lì chi esce lascia continuare gli altri ({@link Persona}).
 */
final class Uscita {

    private final GuiPonte gui;
    private final RichiesteBloccanti richieste;
    private final HostedMatch match;
    private volatile boolean chiesta;

    Uscita(final GuiPonte gui, final RichiesteBloccanti richieste, final HostedMatch match) {
        this.gui = gui;
        this.richieste = richieste;
        this.match = match;
    }

    /** Il giocatore se ne va. Si può chiamare più volte e da qualunque thread. */
    void esci() {
        chiesta = true;
        // Prima si sbloccano le domande in attesa (per esempio la mano iniziale): una può tenere fermo proprio il
        // thread dell'interfaccia, e la resa non arriverebbe mai
        richieste.chiudi();
        insisti();
    }

    /**
     * Da chiamare ogni tanto finché si gioca: se il giocatore è uscito quando la partita non era ancora pronta (per
     * esempio ha chiuso il gioco durante il caricamento), si riprova.
     */
    void insisti() {
        if (chiesta) {
            GuiBase.getInterface().invokeInEdtLater(this::chiudi);
        }
    }

    private void chiudi() {
        final Game partita = match.getGame();
        if (partita == null || partita.isGameOver() || gui.getIo() == null
                || !(gui.getGameController(gui.getIo()) instanceof PlayerControllerHuman controllo)) {
            return;
        }
        final Player io = controllo.getPlayer();
        if (Persona.restanoDopo(partita, io) > 1) {
            partita.getAction().invoke(() -> chiudiSenzaVincitore(partita, io));
        } else if (io.getOutcome() == null) {
            controllo.concede(); // resta un avversario solo: ha vinto lui, e Forge chiude la partita da sé
        }
    }

    /**
     * Più IA ancora in gioco: nessuna ha vinto. Senza dirlo prima, Forge a partita chiusa le segnerebbe tutte
     * vincitrici ({@code Player.onGameOver}).
     */
    private static void chiudiSenzaVincitore(final Game partita, final Player io) {
        if (partita.isGameOver()) {
            return;
        }
        if (io.getOutcome() == null) {
            io.concede();
        }
        for (final Player p : partita.getPlayers()) {
            if (p.getOutcome() == null) {
                p.intentionalDraw();
            }
        }
        partita.setGameOver(GameEndReason.AllHumansLost);
        DrawOfferCoordinator.releaseInputQueues(partita);
    }
}
