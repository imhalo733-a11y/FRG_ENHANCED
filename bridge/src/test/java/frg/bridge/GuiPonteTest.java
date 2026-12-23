package frg.bridge;

import forge.deck.Deck;
import forge.game.Game;
import forge.game.GameEndReason;
import forge.game.Match;
import forge.game.player.RegisteredPlayer;
import forge.player.GamePlayerUtil;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.ConcurrentLinkedQueue;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** L'interfaccia che il ponte dà a Forge: più thread insieme non devono fermare la partita. */
class GuiPonteTest {

    /**
     * Il giocatore esce mentre Forge prova una mossa: la vista è ferma ({@code Tracker.freeze}) e ciò che cambia si
     * butta via ({@code clearDelayed}), «partita finita» compreso. Il ponte lo deve sapere lo stesso (UscitaDaPartitaTest
     * rossa il 23/12/2026: la partita era chiusa, e «fine» non arrivava mai).
     */
    @Test
    @Timeout(120)
    void laPartitaChiusaMentreForgeProvaUnaMossaRisultaFinita() throws Exception {
        final Game partita = partita();
        final JsonRemote remote = new JsonRemote(testo -> { });
        final GuiPonte gui = new GuiPonte(remote, () -> partita);
        gui.setGameView(partita.getView());
        assertFalse(remote.fine().get("finita").getAsBoolean(), "appena creata non è finita");

        partita.getTracker().freeze();
        partita.getPlayers().get(0).concede();
        partita.getPlayers().get(1).intentionalDraw();
        partita.setGameOver(GameEndReason.AllHumansLost);
        partita.getTracker().clearDelayed();
        partita.getTracker().unfreeze();

        assertFalse(partita.getView().isGameOver(), "la vista non lo sa: se Forge cambia, questa prova non serve più");
        assertTrue(Ponte.finita(partita));
        assertTrue(remote.fine().get("finita").getAsBoolean(), "il client riceve la fine vera: " + remote.fine());
        assertTrue(remote.fine().get("vincitore").isJsonNull(), "non ha vinto nessuno: " + remote.fine());
    }

    private static Game partita() throws Exception {
        Ponte.preparaForge();
        final Deck mazzo = Ponte.caricaMazzo("Arm for Battle [CMR] [2020]");
        final List<RegisteredPlayer> giocatori = List.of(
                RegisteredPlayer.forCommander(mazzo).setPlayer(GamePlayerUtil.createAiPlayer("Uno")),
                RegisteredPlayer.forCommander(mazzo).setPlayer(GamePlayerUtil.createAiPlayer("Due")));
        return new Match(Ponte.regoleCommander(), giocatori, "prova").createGame();
    }

    /**
     * Due persone alla stessa partita, due thread che mandano lo stato a tutte e due nello stesso momento, come succede
     * quando si finisce di pagare una magia. Senza il lucchetto di GuiPonte esce una ConcurrentModificationException.
     */
    @Test
    @Timeout(120)
    void piuThreadMandanoLoStatoInsieme() throws Exception {
        final Game partita = partita();
        final List<GuiPonte> persone = new ArrayList<>();
        for (int i = 0; i < 2; i++) {
            final GuiPonte gui = new GuiPonte(new JsonRemote(testo -> { }), () -> null);
            gui.setGameView(partita.getView());
            gui.openView(null);
            persone.add(gui);
        }
        final ConcurrentLinkedQueue<Throwable> errori = new ConcurrentLinkedQueue<>();
        final List<Thread> thread = new ArrayList<>();
        for (int i = 0; i < 4; i++) {
            final Thread t = new Thread(() -> {
                for (int giro = 0; giro < 3000 && errori.isEmpty(); giro++) {
                    for (final GuiPonte gui : persone) {
                        gui.setResyncPending(); // rimanda tutto: ogni giro riscrive l'elenco di ciò che il client ha
                        gui.updateGameView();
                    }
                }
            });
            t.setUncaughtExceptionHandler((chi, e) -> errori.add(e));
            thread.add(t);
            t.start();
        }
        for (final Thread t : thread) {
            t.join();
        }
        assertTrue(errori.isEmpty(), "lo stato si è interrotto: " + errori);
    }
}
