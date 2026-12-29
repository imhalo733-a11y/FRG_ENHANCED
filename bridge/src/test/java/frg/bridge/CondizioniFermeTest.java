package frg.bridge;

import forge.game.Game;
import forge.game.GameEndReason;
import forge.game.GameRules;
import forge.game.GameType;
import forge.game.Match;
import forge.game.card.Card;
import forge.game.event.GameEventPlayerPriority;
import forge.game.player.Player;
import forge.game.player.RegisteredPlayer;
import forge.game.trigger.Trigger;
import forge.game.trigger.TriggerType;
import forge.gamemodes.match.HostedMatch;
import com.google.common.eventbus.Subscribe;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

import java.util.List;
import java.util.Map;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Partita del responsabile del 27/12/2026: con Nogi, Draco-Zealot in campo l'IA pensava 5 secondi a ogni fase. La condizione
 * di Nogi («se controlli tre o più Draghi») si controlla una volta sola, e la risposta deve restare quella di Forge.
 */
class CondizioniFermeTest {
    @Test
    @Timeout(120)
    void laCondizioneDaLaStessaRispostaEPoiTornaComEra() throws Throwable {
        Ponte.preparaForge();
        final GameRules regole = HostedMatch.getDefaultRules(GameType.Constructed);
        regole.setGamesPerMatch(1);
        final Match match = new Match(regole, List.of(
                new RegisteredPlayer(Ponte.mazzoIa()).setPlayer(GiocatoreIa.crea("IA 1")),
                new RegisteredPlayer(Ponte.mazzoIa()).setPlayer(GiocatoreIa.crea("IA 2"))), "prova");
        final Game game = match.createGame();
        final Regista regista = new Regista(game);
        game.subscribeToEvents(regista);
        match.startGame(game);
        if (regista.errore != null) {
            throw regista.errore;
        }
        assertTrue(regista.provata);
    }

    public static final class Regista {
        private final Game game;
        private boolean provata;
        private Throwable errore;

        Regista(final Game game) {
            this.game = game;
        }

        @Subscribe
        public void priorita(final GameEventPlayerPriority e) {
            if (provata) {
                return;
            }
            provata = true;
            try {
                prova(game.getPhaseHandler().getPlayerTurn());
            } catch (final Throwable t) {
                errore = t; // Forge scrive e dimentica gli errori di chi ascolta i suoi eventi
            }
            game.setGameOver(GameEndReason.Draw);
        }

        private void prova(final Player ia) {
            final Card nogi = game.getAction().moveToPlay(GiocatoreIaTest.carta(game, "Nogi, Draco-Zealot", ia), null, null);
            final Trigger attacca = nogi.getTriggers().stream()
                    .filter(t -> t.getMode() == TriggerType.Attacks).findFirst().orElseThrow();
            controlla(attacca, false);
            for (int i = 0; i < 3; i++) {
                game.getAction().moveToPlay(GiocatoreIaTest.carta(game, "Shivan Dragon", ia), null, null);
            }
            controlla(attacca, true);
        }

        private void controlla(final Trigger attacca, final boolean attesa) {
            final Map<String, String> prima = Map.copyOf(attacca.getMapParams());
            assertEquals(attesa, attacca.requirementsCheck(game));
            try (CondizioniFerme ferme = new CondizioniFerme(game)) {
                assertNull(attacca.getParam("IsPresent"), "i Draghi si contano ancora a ogni domanda");
                assertEquals(attesa, attacca.requirementsCheck(game));
            }
            assertEquals(prima, attacca.getMapParams());
        }
    }

    @Test
    void laRicercaSiRiduceSoloSeIlPcNonCeLaFa() {
        final RicercaSuMisura ricerca = new RicercaSuMisura();
        final long veloce = TimeUnit.MILLISECONDS.toNanos(3300);
        for (final String motivo : List.of("", "kept-heuristic", "override", "hold", "wins", "single-candidate")) {
            ricerca.esito(motivo, veloce, 1);
        }
        assertEquals(0, ricerca.misura());
        ricerca.esito("deadline", veloce, 1);
        assertEquals(1, ricerca.misura());
        ricerca.esito("kept-heuristic", RicercaSuMisura.TROPPO + 1, 2);
        assertEquals(2, ricerca.misura());
        ricerca.esito("too-slow", veloce, 3);
        assertEquals(2, ricerca.misura());
    }
}
