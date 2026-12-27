package frg.bridge;

import com.google.common.eventbus.Subscribe;
import forge.StaticData;
import forge.game.Game;
import forge.game.GameEndReason;
import forge.game.GameLogEntry;
import forge.game.GameRules;
import forge.game.GameType;
import forge.game.Match;
import forge.game.card.Card;
import forge.game.event.GameEventPlayerPriority;
import forge.game.phase.PhaseType;
import forge.game.player.Player;
import forge.game.player.RegisteredPlayer;
import forge.game.zone.ZoneType;
import forge.gamemodes.match.HostedMatch;
import forge.item.IPaperCard;
import forge.model.FModel;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

import java.util.HashMap;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Partita del responsabile del 27/12/2026 (0.7.0-alpha.61): a fine turno dell'IA il gioco restava fermo circa 30 secondi.
 * Con quattro permanenti non terra in campo, l'IA di Forge sceglie Life from the Loam con quei permanenti come bersagli:
 * il lancio è rifiutato e lei la sceglie di nuovo, 999 volte per fase. Lo stesso con Disentomb, che ha un bersaglio giusto.
 */
class GiocatoreIaTest {
    /** Le fasi normali di questa partita ne chiedono meno di trenta. */
    private static final int PRIORITA_MASSIME = 100;

    @Test
    @Timeout(180)
    void lIaNonRiprovaAllInfinitoUnaCartaCheNonPuoLanciare() {
        Ponte.preparaForge();
        final GameRules regole = HostedMatch.getDefaultRules(GameType.Constructed);
        regole.setGamesPerMatch(1);
        final Match match = new Match(regole, List.of(
                new RegisteredPlayer(Ponte.mazzoIa()).setPlayer(GiocatoreIa.crea("IA 1")),
                new RegisteredPlayer(Ponte.mazzoIa()).setPlayer(GiocatoreIa.crea("IA 2"))), "prova");
        final Game game = match.createGame();
        // Come nelle partite vere (HostedMatch): senza, l'IA ragiona in un altro modo e il difetto non si vede
        game.AI_FLAT_MONTE_CARLO = true;
        game.AI_FLAT_MONTE_CARLO_MAX = true;
        final Regista regista = new Regista(game);
        game.subscribeToEvents(regista);
        match.startGame(game);

        final int massimo = regista.perFase.values().stream().mapToInt(Integer::intValue).max().orElse(0);
        assertTrue(massimo <= PRIORITA_MASSIME, "l'IA gira a vuoto, priorità per fase: " + regista.perFase);
        final List<String> registro = game.getGameLog().getLogEntries(null).stream().map(GameLogEntry::toString).toList();
        // Se la lancia ora o più tardi lo decide un dado dell'IA: quando la lancia, il bersaglio è quello giusto
        assertTrue(registro.stream().filter(r -> r.contains("ha lanciato Disentomb")).allMatch(r -> r.contains("[Serra Angel")),
                "bersaglio impossibile: " + registro);
        assertTrue(registro.stream().noneMatch(r -> r.contains("AI did not cast")), "lancio impossibile provato: " + registro);
    }

    /** Prepara il campo al terzo turno, conta le priorità di ogni fase e dopo quel turno chiude la partita. */
    public static final class Regista {
        private final Map<String, Integer> perFase = new HashMap<>();
        private final Game game;
        private boolean pronto;

        Regista(final Game game) {
            this.game = game;
        }

        @Subscribe
        public void priorita(final GameEventPlayerPriority e) {
            final int turno = game.getPhaseHandler().getTurn();
            perFase.merge(turno + " " + game.getPhaseHandler().getPhase(), 1, Integer::sum);
            if (!pronto && turno == 3 && game.getPhaseHandler().is(PhaseType.UPKEEP)) {
                pronto = true;
                prepara(game.getPhaseHandler().getPlayerTurn());
            } else if (turno > 3 && !game.isGameOver()) {
                game.setGameOver(GameEndReason.Draw);
            }
        }

        private void prepara(final Player ia) {
            for (final String nome : List.of("Forest", "Forest", "Forest", "Swamp", "Swamp", "Swamp",
                    "Ornithopter", "Ornithopter", "Ornithopter", "Ornithopter")) {
                game.getAction().moveToPlay(carta(game, nome, ia), null, null);
            }
            game.getAction().moveToHand(carta(game, "Life from the Loam", ia), null);
            game.getAction().moveToHand(carta(game, "Disentomb", ia), null);
            game.getAction().moveToGraveyard(carta(game, "Serra Angel", ia), null);
            assertTrue(ia.getCardsIn(ZoneType.Hand).size() >= 2);
        }
    }

    /** Una carta vera di Forge, da mettere dove serve alla prova. */
    static Card carta(final Game game, final String nome, final Player di) {
        IPaperCard carta = FModel.getMagicDb().getCommonCards().getCard(nome);
        if (carta == null) {
            StaticData.instance().attemptToLoadCard(nome);
            carta = FModel.getMagicDb().getCommonCards().getCard(nome);
        }
        final Card c = Card.fromPaperCard(carta, di);
        c.setGameTimestamp(game.getNextTimestamp());
        return c;
    }
}
