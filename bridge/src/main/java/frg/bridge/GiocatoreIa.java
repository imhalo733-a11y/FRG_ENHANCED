package frg.bridge;

import forge.LobbyPlayer;
import forge.ai.AiController;
import forge.ai.AiPlayDecision;
import forge.ai.AiProfileUtil;
import forge.ai.LobbyPlayerAi;
import forge.ai.PlayerControllerAi;
import forge.game.Game;
import forge.game.GameObject;
import forge.game.combat.Combat;
import forge.game.player.Player;
import forge.game.player.PlayerController;
import forge.game.spellability.SpellAbility;
import forge.localinstance.properties.ForgePreferences.FPref;
import forge.model.FModel;
import forge.player.GamePlayerUtil;

import java.util.ArrayList;
import java.util.List;

/**
 * L'IA di Forge, con tre aggiunte: una magia con bersagli impossibili non si prova (qui sotto), le condizioni che contano
 * carte si controllano una volta per decisione ({@link CondizioniFerme}) e la ricerca delle mosse si adatta al PC
 * ({@link RicercaSuMisura}).
 *
 * Partita del responsabile del 27/12/2026 (0.7.0-alpha.61): a fine turno dell'IA il gioco restava fermo 30 secondi,
 * cinque volte. In Forge {@code ParadoxOutcome.sureCast}, scritta per Paradoxical Outcome, scatta con ogni magia che fa
 * tornare in mano una tua carta (Life from the Loam, Disentomb, circa 60 carte) appena l'IA ha quattro permanenti che non
 * sono terre: come bersagli mette quei permanenti e salta la memoria dei lanci falliti. Forge rifiuta il lancio, l'IA lo
 * sceglie di nuovo, e si ferma dopo 999 volte per fase. Qui i bersagli si rifanno con il ragionamento normale dell'IA;
 * se non ce ne sono, quella magia si salta e l'IA sceglie altro.
 *
 * Da togliere quando il submodule include la correzione di Forge: lo dice GiocatoreIaTest, provato senza questa classe.
 */
final class GiocatoreIa extends LobbyPlayerAi {
    /** Quante magie sbagliate si saltano per una sola priorità; oltre, l'IA passa. */
    private static final int MAGIE_DA_SALTARE = 10;

    private GiocatoreIa(final String nome) {
        super(nome, null);
    }

    /** Un'IA come quella di {@link GamePlayerUtil#createAiPlayer(String)}: stesso profilo, stesso ritratto. */
    static LobbyPlayer crea(final String nome) {
        final LobbyPlayerAi modello = (LobbyPlayerAi) GamePlayerUtil.createAiPlayer(nome);
        final GiocatoreIa ia = new GiocatoreIa(nome);
        ia.setAiProfile(modello.getAiProfile());
        ia.setRotateProfileEachGame(AiProfileUtil.AI_PROFILE_RANDOM_DUEL.equals(
                FModel.getPreferences().getPref(FPref.UI_CURRENT_AI_PROFILE)));
        ia.setAvatarIndex(modello.getAvatarIndex());
        ia.setSleeveIndex(modello.getSleeveIndex());
        return ia;
    }

    @Override
    public Player createIngamePlayer(final Game game, final int id) {
        final Player ia = super.createIngamePlayer(game, id);
        ia.dangerouslySetController(new Prudente(game, ia, this));
        return ia;
    }

    @Override
    public PlayerController createMindSlaveController(final Player padrone, final Player schiavo) {
        return new Prudente(schiavo.getGame(), schiavo, this);
    }

    private static final class Prudente extends PlayerControllerAi {
        private final RicercaSuMisura ricerca = new RicercaSuMisura();

        Prudente(final Game game, final Player io, final LobbyPlayer lobby) {
            super(game, io, lobby);
        }

        @Override
        public void declareAttackers(final Player chi, final Combat combattimento) {
            ricerca.prima(getAi(), getGame());
            try (CondizioniFerme ferme = new CondizioniFerme(getGame())) {
                super.declareAttackers(chi, combattimento);
            }
            ricerca.dopo(getAi(), getGame());
        }

        @Override
        public void declareBlockers(final Player difensore, final Combat combattimento) {
            try (CondizioniFerme ferme = new CondizioniFerme(getGame())) {
                super.declareBlockers(difensore, combattimento);
            }
        }

        @Override
        public List<SpellAbility> chooseSpellAbilityToPlay() {
            ricerca.prima(getAi(), getGame());
            final List<SpellAbility> scelte = scegliMossa();
            ricerca.dopo(getAi(), getGame());
            return scelte;
        }

        private List<SpellAbility> scegliMossa() {
            final List<SpellAbility> saltate = new ArrayList<>();
            try (CondizioniFerme ferme = new CondizioniFerme(getGame())) {
                while (saltate.size() < MAGIE_DA_SALTARE) {
                    final List<SpellAbility> scelte = super.chooseSpellAbilityToPlay();
                    final SpellAbility impossibile = impossibile(scelte);
                    if (impossibile == null) {
                        return scelte;
                    }
                    impossibile.setSkip(true); // la prossima scelta non la guarda
                    saltate.add(impossibile);
                }
                return null;
            } finally {
                saltate.forEach(sa -> sa.setSkip(false));
            }
        }

        /** La prima mossa che Forge rifiuterebbe, o null se vanno tutte bene (anche dopo aver rifatto i bersagli). */
        private SpellAbility impossibile(final List<SpellAbility> scelte) {
            if (scelte == null) {
                return null;
            }
            for (final SpellAbility sa : scelte) {
                if (sa.isLandAbility() || sa.isCopied() || sa.isTrigger() || scegliUnAltro(sa)) {
                    continue;
                }
                final AiController cervello = getAi();
                if (cervello.hasFailedToCast(sa)) {
                    return sa;
                }
                if (!bersagliGiusti(sa)) {
                    sa.resetTargets();
                    if (cervello.canPlaySa(sa) != AiPlayDecision.WillPlay || !bersagliGiusti(sa)) {
                        return sa;
                    }
                }
            }
            return null;
        }

        /** I bersagli li sceglie un altro giocatore, durante il lancio: qui non ci sono ancora. */
        private static boolean scegliUnAltro(final SpellAbility sa) {
            for (SpellAbility a = sa; a != null; a = a.getSubAbility()) {
                if (a.hasParam("TargetingPlayer")) {
                    return true;
                }
            }
            return false;
        }

        /** Quanti ne servono (come guarda Forge prima del lancio) e tutti permessi (come guarda alla risoluzione). */
        private static boolean bersagliGiusti(final SpellAbility sa) {
            for (SpellAbility a = sa; a != null; a = a.getSubAbility()) {
                if (!a.isTargetNumberValid()) {
                    return false;
                }
                if (a.usesTargeting()) {
                    for (final GameObject bersaglio : a.getTargets()) {
                        if (!a.canTarget(bersaglio, true)) {
                            return false;
                        }
                    }
                }
            }
            return true;
        }
    }
}
