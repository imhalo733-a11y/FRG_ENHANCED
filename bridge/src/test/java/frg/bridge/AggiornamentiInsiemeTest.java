package frg.bridge;

import forge.game.GameRules;
import forge.game.GameType;
import forge.game.event.GameEventSnapshotRestored;
import forge.game.player.RegisteredPlayer;
import forge.gamemodes.match.HostedMatch;
import forge.player.GamePlayerUtil;
import forge.player.LobbyPlayerHuman;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

import java.util.List;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicReference;
import java.util.stream.IntStream;

import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Issue #111: a fine partita il ponte e Forge aggiornavano il client da due fili insieme, e l'elenco degli oggetti già
 * mandati (DeltaSyncManager di Forge, pensato per un filo solo) si rompeva: ConcurrentModificationException, Verifica
 * rossa a caso. Qui la partita è ferma sulla mano iniziale e quattro fili rimandano tutto da capo nello stesso momento.
 */
class AggiornamentiInsiemeTest {

    @Test
    @Timeout(120)
    void dueFiliNonAggiornanoIlClientNelloStessoMomento() throws Exception {
        Ponte.preparaForge();
        final AtomicReference<ComandiClient> comandi = new AtomicReference<>();
        final CountDownLatch manoIniziale = new CountDownLatch(1);
        final JsonRemote remote = new JsonRemote(testo -> {
            if (testo.contains("\"tipo\":\"prompt\"")) {
                manoIniziale.countDown();
            }
        });
        final HostedMatch match = new HostedMatch();
        final GuiPonte gui = new GuiPonte(remote, match::getGame);
        comandi.set(new ComandiClient(gui, remote.getRichieste()));
        final GameRules r = HostedMatch.getDefaultRules(GameType.Constructed);
        r.setGamesPerMatch(1);
        r.setWarnAboutAICards(false);
        final RegisteredPlayer umano = new RegisteredPlayer(Ponte.mazzoUmano()).setPlayer(new LobbyPlayerHuman("Giocatore"));
        final RegisteredPlayer ia = new RegisteredPlayer(Ponte.mazzoIa()).setPlayer(GamePlayerUtil.createAiPlayer("IA"));
        match.startMatch(r, null, List.of(umano, ia), umano, gui);
        assertTrue(manoIniziale.await(60, TimeUnit.SECONDS), "la partita non è partita");
        Thread.sleep(300);
        try {
            CompletableFuture.allOf(IntStream.range(0, 4).mapToObj(filo -> CompletableFuture.runAsync(() -> {
                for (int i = 0; i < 200; i++) {
                    // Per Forge dopo un «annulla» il client va rifatto da capo: la strada che cambia di più l'elenco
                    gui.handleGameEvents(List.of(new GameEventSnapshotRestored(false)));
                    gui.updateGameView();
                }
            })).toArray(CompletableFuture[]::new)).get(60, TimeUnit.SECONDS);
        } finally {
            comandi.get().ricevi(PilotaProva.messaggio("comando", PilotaProva.comando("abbandona", -1)));
        }
    }
}
