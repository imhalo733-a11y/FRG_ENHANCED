package frg.bridge;

import forge.deck.Deck;
import forge.game.Game;
import forge.game.Match;
import forge.game.player.RegisteredPlayer;
import forge.player.GamePlayerUtil;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.ConcurrentLinkedQueue;

import static org.junit.jupiter.api.Assertions.assertTrue;

/** L'interfaccia che il ponte dà a Forge: più thread insieme non devono fermare la partita. */
class GuiPonteTest {

    /**
     * Due persone alla stessa partita, due thread che mandano lo stato a tutte e due nello stesso momento, come succede
     * quando si finisce di pagare una magia. Senza il lucchetto di GuiPonte esce una ConcurrentModificationException.
     */
    @Test
    @Timeout(120)
    void piuThreadMandanoLoStatoInsieme() throws Exception {
        Ponte.preparaForge();
        final Deck mazzo = Ponte.caricaMazzo("Arm for Battle [CMR] [2020]");
        final List<RegisteredPlayer> giocatori = List.of(
                RegisteredPlayer.forCommander(mazzo).setPlayer(GamePlayerUtil.createAiPlayer("Uno")),
                RegisteredPlayer.forCommander(mazzo).setPlayer(GamePlayerUtil.createAiPlayer("Due")));
        final Game partita = new Match(Ponte.regoleCommander(), giocatori, "prova").createGame();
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
