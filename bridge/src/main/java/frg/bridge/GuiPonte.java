package frg.bridge;

import forge.game.Game;
import forge.game.card.CardView;
import forge.game.player.PlayerView;
import forge.gamemodes.net.ProtocolGuiGame;
import forge.gui.control.GameEventForwarder;
import forge.interfaces.IGameController;
import forge.trackable.TrackableCollection;
import forge.util.ThreadUtil;

import java.util.function.Supplier;

/**
 * L'interfaccia di partita che il ponte dà a Forge.
 *
 * È ProtocolGuiGame di Forge così com'è; aggiunge solo ciò che serve a guardare una partita
 * da spettatori: Forge collega l'inoltro degli eventi solo ai giocatori umani, quindi qui lo
 * colleghiamo noi quando la partita si apre in modalità spettatore.
 */
public final class GuiPonte extends ProtocolGuiGame {

    private final Supplier<Game> partitaInCorso;
    private volatile IGameController spettatore;

    public GuiPonte(final JsonRemote remote, final Supplier<Game> partitaInCorso) {
        super(remote);
        this.partitaInCorso = partitaInCorso;
        remote.collegaPartita(this::getGameView);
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

    @Override
    public void openView(final TrackableCollection<PlayerView> myPlayers) {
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
}
