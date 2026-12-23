package frg.bridge;

import forge.game.Game;
import forge.game.GameView;
import forge.game.event.GameEvent;
import forge.game.phase.PhaseType;
import forge.gamemodes.match.YieldUpdate;
import forge.localinstance.properties.ForgePreferences;
import forge.localinstance.properties.ForgePreferences.FPref;
import forge.model.FModel;
import forge.game.card.CardView;
import forge.game.player.PlayerView;
import forge.gamemodes.net.ProtocolGuiGame;
import forge.gui.control.GameEventForwarder;
import forge.interfaces.IGameController;
import forge.trackable.TrackableCollection;
import forge.util.ThreadUtil;

import java.util.List;
import java.util.function.Supplier;

/**
 * L'interfaccia di partita che il ponte dà a Forge.
 *
 * È ProtocolGuiGame di Forge così com'è, con tre aggiunte:
 * - da spettatori: Forge collega l'inoltro degli eventi solo ai giocatori umani, quindi qui lo
 *   colleghiamo noi quando la partita si apre in modalità spettatore;
 * - con un giocatore umano (Fase 4): ricorda chi è «io» e imposta gli stop di fase predefiniti di
 *   Forge. Con ProtocolGuiGame Forge li legge da una copia che di solito riempie il client di rete;
 *   senza, il giocatore dovrebbe premere OK in ogni singola fase;
 * - un thread per volta legge lo stato della partita ({@link #STATO}).
 */
public final class GuiPonte extends ProtocolGuiGame {

    /**
     * Forge prevede che lo stato da mandare al client lo raccolga solo il thread di gioco, ma quando un giocatore finisce
     * di pagare una magia lo fanno insieme quello di gioco e quello dell'interfaccia. A volte uno dei due si interrompeva
     * con una ConcurrentModificationException prima di svegliare la partita, che restava ferma per sempre (vista il
     * 23/12/2026 in PartitaFraPersoneTest). Il lucchetto è uno per tutti: le persone alla stessa partita segnano ciò che
     * hanno già ricevuto sugli stessi oggetti di Forge. Sotto il lucchetto si spedisce soltanto, non si aspetta nessuno.
     */
    private static final Object STATO = new Object();

    private final Supplier<Game> partitaInCorso;
    private volatile IGameController spettatore;
    private volatile PlayerView io;

    public GuiPonte(final JsonRemote remote, final Supplier<Game> partitaInCorso) {
        super(remote);
        this.partitaInCorso = partitaInCorso;
        remote.collegaPartita(this::getGameView);
        remote.getRichieste().collegaFonte(this::fonteInRisoluzione);
        remote.getRichieste().collegaManaPerX(titolo -> ManaPerX.calcola(partitaInCorso.get(), io, titolo));
        remote.collegaPagamento((testo, carta) -> Pagamento.calcola(partitaInCorso.get(), testo, carta));
        remote.collegaAnnullare(carta -> Pagamento.annullare(partitaInCorso.get(), carta));
    }

    /** La carta della magia o dell'abilità che Forge sta risolvendo adesso (MagicStack.getResolvingAbility). */
    private CardView fonteInRisoluzione() {
        final Game g = partitaInCorso.get();
        if (g == null) {
            return null;
        }
        final forge.game.spellability.SpellAbility sa = g.getStack().getResolvingAbility();
        return sa == null || sa.getHostCard() == null ? null : CardView.get(sa.getHostCard());
    }

    @Override
    public void updateGameView() {
        synchronized (STATO) {
            super.updateGameView();
        }
    }

    @Override
    public void handleGameEvents(final List<GameEvent> eventi) {
        synchronized (STATO) {
            super.handleGameEvents(eventi);
        }
    }

    @Override
    public void setGameView(final GameView stato) {
        synchronized (STATO) {
            super.setGameView(stato);
        }
    }

    @Override
    public void setSpectator(final IGameController spectator) {
        super.setSpectator(spectator);
        this.spettatore = spectator;
    }

    /** Il controllo dello spettatore: OK mette in pausa, Annulla cambia velocità (InputPlaybackControl di Forge). */
    public IGameController getSpettatore() {
        return spettatore;
    }

    // Da spettatore Forge collega anche il suo gestore di eventi locale (FControlGameEventHandler),
    // che chiama questi metodi dal thread dell'interfaccia. ProtocolGuiGame li inoltra dopo aver
    // percorso lo stato, cosa permessa solo dal thread di gioco: fuori da lì si scartano.
    // Le stesse informazioni arrivano comunque al client con gli aggiornamenti e gli eventi.
    @Override
    public void showCombat() {
        if (ThreadUtil.isGameThread()) {
            super.showCombat();
        }
    }

    @Override
    public void setCard(final CardView card) {
        if (ThreadUtil.isGameThread()) {
            super.setCard(card);
        }
    }

    @Override
    public void setPanelSelection(final CardView hostCard) {
        if (ThreadUtil.isGameThread()) {
            super.setPanelSelection(hostCard);
        }
    }

    /** Il giocatore controllato dal client, o null da spettatore. */
    public PlayerView getIo() {
        return io;
    }

    @Override
    public void openView(final TrackableCollection<PlayerView> myPlayers) {
        if (myPlayers != null && !myPlayers.isEmpty()) {
            io = myPlayers.get(0);
            impostaStopDiFase(io);
        }
        if (myPlayers == null && getForwarder() == null) {
            final Game partita = partitaInCorso.get();
            if (partita != null) {
                final GameEventForwarder inoltro = new GameEventForwarder(this);
                setForwarder(inoltro);
                partita.subscribeToEvents(inoltro);
            }
        }
        super.openView(myPlayers);
    }

    /**
     * Stop di fase come le preferenze di Forge (FPref.PHASES_HUMAN per il proprio turno, PHASES_AI per
     * quello dell'avversario): nelle fasi senza stop la priorità passa da sola se non succede nulla.
     */
    private void impostaStopDiFase(final PlayerView umano) {
        final IGameController controllo = getGameController(umano);
        if (controllo == null || getGameView() == null) {
            return;
        }
        final ForgePreferences prefs = FModel.getPreferences();
        final PhaseType[] fasi = PhaseType.values();
        for (final PlayerView diTurno : getGameView().getPlayers()) {
            final FPref[] stop = diTurno.equals(umano) ? FPref.PHASES_HUMAN : FPref.PHASES_AI;
            // FPref.PHASES_* segue l'ordine di PhaseType da UPKEEP a CLEANUP, senza UNTAP
            for (int i = 0; i < stop.length; i++) {
                final PhaseType fase = fasi[PhaseType.UPKEEP.ordinal() + i];
                controllo.sendYieldUpdate(new YieldUpdate.SkipPhase(diTurno, fase, !prefs.getPrefBoolean(stop[i])));
            }
            controllo.sendYieldUpdate(new YieldUpdate.SkipPhase(diTurno, PhaseType.UNTAP, true));
        }
    }
}
