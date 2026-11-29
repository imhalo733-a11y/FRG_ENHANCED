package frg.bridge;

import forge.deck.Deck;
import forge.game.GameRules;
import forge.game.GameType;
import forge.game.GameView;
import forge.game.player.RegisteredPlayer;
import forge.gamemodes.match.HostedMatch;
import forge.gui.GuiBase;
import forge.gui.control.PlaybackSpeed;
import forge.interfaces.IGameController;
import forge.localinstance.properties.ForgePreferences.FPref;
import forge.model.FModel;
import forge.player.GamePlayerUtil;
import forge.util.MyRandom;

import java.io.File;
import java.util.List;
import java.util.Random;

/**
 * Avvio del ponte (Fase 2): una partita IA contro IA trasmessa in sola lettura.
 *
 * Uso: Ponte [--porta 8765] [--seme 7] [--veloce] [--attesa-client 600] [--durata-max 3600]
 *
 * Passi: prepara Forge senza finestre, apre il WebSocket su localhost, aspetta un client,
 * avvia la partita e trasmette tutto fino alla fine; poi manda il messaggio «fine» ed esce.
 */
public final class Ponte {

    /** Esito di una partita trasmessa, per chi avvia il ponte dal codice (i test). */
    public record Esito(boolean finita, String vincitore, int turno, int richiesteSenzaRisposta) { }

    private Ponte() { }

    public static void main(final String[] args) throws Exception {
        int porta = 8765;
        long seme = 7;
        boolean veloce = false;
        long attesaClient = 600;
        long durataMax = 3600;
        for (int i = 0; i < args.length; i++) {
            if (args[i].isBlank()) {
                continue; // AVVIA_PONTE.bat senza opzioni passa un argomento vuoto
            }
            switch (args[i]) {
                case "--porta" -> porta = Integer.parseInt(args[++i]);
                case "--seme" -> seme = Long.parseLong(args[++i]);
                case "--veloce" -> veloce = true;
                case "--attesa-client" -> attesaClient = Long.parseLong(args[++i]);
                case "--durata-max" -> durataMax = Long.parseLong(args[++i]);
                default -> {
                    System.err.println("Argomento sconosciuto: " + args[i]);
                    System.exit(2);
                }
            }
        }
        final Esito esito = trasmettiPartita(porta, seme, veloce, attesaClient, durataMax);
        System.out.println("[ponte] Esito: " + esito);
        System.exit(esito.finita() ? 0 : 1);
    }

    /** Prepara Forge una volta sola per processo. */
    static synchronized void preparaForge() {
        if (GuiBase.getInterface() != null) {
            return;
        }
        final File forgeDir = new File(System.getProperty("frg.forge.dir", "../forge")).getAbsoluteFile();
        final File assets = new File(forgeDir, "forge-gui");
        if (!new File(assets, "res").isDirectory()) {
            throw new IllegalStateException("Cartella di Forge non trovata: " + assets
                    + " (impostare -Dfrg.forge.dir oppure inizializzare il submodule)");
        }
        GuiBase.setInterface(new HeadlessGuiBase(assets.getPath() + File.separator, () -> SEGNAPOSTO.get()));
        FModel.initialize(null, prefs -> {
            prefs.setPref(FPref.ENFORCE_DECK_LEGALITY, false);
            prefs.setPref(FPref.UI_RECORD_REPLAYS, false);
            return null;
        });
    }

    /** Interfaccia della partita in corso: Forge la chiede alla base quando apre una partita da spettatore. */
    private static final Segnaposto SEGNAPOSTO = new Segnaposto();

    private static final class Segnaposto {
        private volatile GuiPonte gui;
        GuiPonte get() { return gui; }
        void set(final GuiPonte g) { gui = g; }
    }

    public static Esito trasmettiPartita(final int porta, final long seme, final boolean veloce,
                                         final long attesaClient, final long durataMax) throws Exception {
        preparaForge();
        final ServerProtocollo server = new ServerProtocollo(porta);
        server.start();
        if (!server.attendiAvvio(30)) {
            throw new IllegalStateException("Il server WebSocket non è partito sulla porta " + porta);
        }
        System.out.println("[ponte] In ascolto su ws://127.0.0.1:" + porta + ", in attesa del client...");
        try {
            if (!server.attendiClient(attesaClient)) {
                System.err.println("[ponte] Nessun client collegato entro " + attesaClient + " secondi");
                return new Esito(false, null, 0, 0);
            }
            MyRandom.setRandom(new Random(seme));

            final JsonRemote remote = new JsonRemote(server::invia);
            final HostedMatch match = new HostedMatch();
            final GuiPonte gui = new GuiPonte(remote, match::getGame);
            SEGNAPOSTO.set(gui);

            final GameRules regole = HostedMatch.getDefaultRules(GameType.Constructed);
            regole.setGamesPerMatch(1);
            final List<RegisteredPlayer> giocatori = List.of(
                    new RegisteredPlayer(mazzo("Rosso", "Mountain", "Raging Goblin")).setPlayer(GamePlayerUtil.createAiPlayer("IA Rossa")),
                    new RegisteredPlayer(mazzo("Bianco", "Plains", "Savannah Lions")).setPlayer(GamePlayerUtil.createAiPlayer("IA Bianca")));
            // Nessun giocatore umano: Forge apre la partita da spettatore con la nostra interfaccia
            match.startMatch(regole, null, giocatori, (RegisteredPlayer) null, (forge.gui.interfaces.IGuiGame) null);

            final long fine = System.currentTimeMillis() + durataMax * 1000;
            boolean velocita = !veloce;
            while (System.currentTimeMillis() < fine) {
                final GameView gv = gui.getGameView();
                if (gv != null && gv.isGameOver()) {
                    break;
                }
                if (!velocita) {
                    velocita = accelera(gui);
                }
                Thread.sleep(200);
            }
            final GameView gv = gui.getGameView();
            final boolean finita = gv != null && gv.isGameOver();
            Thread.sleep(500); // lascia che il thread di gioco chiuda la partita
            if (gui.getForwarder() != null) {
                gui.getForwarder().flush();
            }
            remote.inviaFine();
            Thread.sleep(500); // consegna degli ultimi messaggi
            return new Esito(finita, finita ? gv.getWinningPlayerName() : null, gv == null ? 0 : gv.getTurn(),
                    remote.getRichiesteSenzaRisposta());
        } finally {
            server.stop(1000);
        }
    }

    /** Porta la riproduzione a velocità rapida, con il pulsante «Annulla» dello spettatore come fa Forge. */
    private static boolean accelera(final GuiPonte gui) {
        final IGameController spettatore = gui.getSpettatore();
        if (spettatore == null || gui.getGameView() == null || gui.getGameView().getTurn() < 1) {
            return false;
        }
        if (gui.getGameSpeed() == PlaybackSpeed.FAST) {
            return true;
        }
        // Un solo tentativo ogni 2 secondi: il cambio è asincrono e un secondo clic passerebbe a «lento»
        final long ora = System.currentTimeMillis();
        if (gui.getGameSpeed() == PlaybackSpeed.NORMAL && ora - ultimoTentativo > 2000) {
            ultimoTentativo = ora;
            GuiBase.getInterface().invokeInEdtLater(spettatore::selectButtonCancel);
        }
        return false;
    }

    private static volatile long ultimoTentativo;

    private static Deck mazzo(final String nome, final String terra, final String creatura) {
        final Deck d = new Deck(nome);
        d.getMain().add(terra, 20);
        d.getMain().add(creatura, 20);
        return d;
    }
}
