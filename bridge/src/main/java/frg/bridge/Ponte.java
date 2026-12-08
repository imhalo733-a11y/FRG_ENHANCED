package frg.bridge;

import forge.deck.Deck;
import forge.deck.DeckSection;
import forge.deck.io.DeckSerializer;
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
import forge.player.LobbyPlayerHuman;
import forge.util.MyRandom;

import java.io.File;
import java.util.List;
import java.util.Random;

/**
 * Avvio del ponte.
 *
 * Uso: Ponte [--spettatore] [--porta 8765] [--seme N, predefinito a caso] [--veloce] [--attesa-client 600] [--durata-max 14400]
 *
 * Senza opzioni (Fase 4): partita Umano contro IA; l'umano gioca dal client.
 * Con --spettatore (Fasi 2 e 3): partita IA contro IA trasmessa in sola lettura; --veloce la accelera.
 *
 * Passi: prepara Forge senza finestre, apre il WebSocket su localhost, aspetta un client,
 * avvia la partita e la trasmette fino alla fine; poi manda il messaggio «fine» ed esce.
 */
public final class Ponte {

    /** Esito di una partita trasmessa, per chi avvia il ponte dal codice (i test). */
    public record Esito(boolean finita, String vincitore, int turno, int richiesteSenzaRisposta, int richiesteGestite) { }

    private Ponte() { }

    public static void main(final String[] args) throws Exception {
        int porta = 8765;
        Long seme = null; // senza --seme, uno nuovo a ogni partita (prova del 08/12/2026: mano sempre uguale)
        boolean veloce = false;
        boolean spettatore = false;
        long attesaClient = 600;
        long durataMax = -1;
        String mazzoUmano = null;
        String mazzoIa = null;
        for (int i = 0; i < args.length; i++) {
            if (args[i].isBlank()) {
                continue; // AVVIA_PONTE.bat senza opzioni passa un argomento vuoto
            }
            switch (args[i]) {
                case "--porta" -> porta = Integer.parseInt(args[++i]);
                case "--seme" -> seme = Long.valueOf(args[++i]);
                case "--veloce" -> veloce = true;
                case "--spettatore" -> spettatore = true;
                case "--attesa-client" -> attesaClient = Long.parseLong(args[++i]);
                case "--durata-max" -> durataMax = Long.parseLong(args[++i]);
                case "--mazzo-umano" -> mazzoUmano = args[++i];
                case "--mazzo-ia" -> mazzoIa = args[++i];
                default -> {
                    System.err.println("Argomento sconosciuto: " + args[i]);
                    System.exit(2);
                }
            }
        }
        if (seme == null) {
            seme = 1 + (long) new Random().nextInt(999_999_999); // corto, da poter riscrivere a mano
        }
        System.out.println("[ponte] Seme della partita: " + seme + " (per rigiocarla uguale: --seme " + seme + ")");
        if (durataMax < 0) {
            durataMax = spettatore ? 3600 : 4 * 3600; // una partita giocata da una persona può durare a lungo
        }
        final Esito esito = spettatore
                ? trasmettiPartita(porta, seme, veloce, attesaClient, durataMax)
                : partita(porta, seme, false, attesaClient, durataMax, false, mazzoUmano, mazzoIa,
                        mazzoUmano == null && mazzoIa == null);
        System.out.println("[ponte] Esito: " + esito);
        System.exit(esito.finita() ? 0 : 1);
    }

    static File forgeDir() {
        return new File(System.getProperty("frg.forge.dir", "../forge")).getAbsoluteFile();
    }

    /** Prepara Forge una volta sola per processo. */
    static synchronized void preparaForge() {
        if (GuiBase.getInterface() != null) {
            return;
        }
        final File forgeDir = forgeDir();
        final File assets = new File(forgeDir, "forge-gui");
        if (!new File(assets, "res").isDirectory()) {
            throw new IllegalStateException("Cartella di Forge non trovata: " + assets
                    + " (impostare -Dfrg.forge.dir oppure inizializzare il submodule)");
        }
        GuiBase.setInterface(new HeadlessGuiBase(assets.getPath() + File.separator, () -> SEGNAPOSTO.get()));
        // Preferenze solo in memoria: il ponte non salva nulla nella cartella utente di Forge
        FModel.initialize(null, prefs -> {
            prefs.setPref(FPref.ENFORCE_DECK_LEGALITY, false);
            prefs.setPref(FPref.UI_RECORD_REPLAYS, false);
            // Testi dei prompt in italiano (rischio R7); fasi e zone il client le traduce da sé
            prefs.setPref(FPref.UI_LANGUAGE, "it-IT");
            // Forge indica le carte su cui conviene agire: il client le evidenzia (PIANO, sezione 7)
            prefs.setPref(FPref.UI_SHOW_ACTIONABLE_HIGHLIGHTS, true);
            return null;
        });
        // Apostrofi italiani che Forge perde («Lintelligenza»): copia corretta dei testi (prova del 08/12/2026)
        TestiItaliani.installa(new File(assets, "res" + File.separator + "languages"), "it-IT");
    }

    /** Interfaccia della partita in corso: Forge la chiede alla base quando apre una partita da spettatore. */
    private static final Segnaposto SEGNAPOSTO = new Segnaposto();

    private static final class Segnaposto {
        private volatile GuiPonte gui;
        GuiPonte get() { return gui; }
        void set(final GuiPonte g) { gui = g; }
    }

    /** Mazzo dell'umano nella Fase 4: terre e creature senza abilità da scegliere. */
    static Deck mazzoUmano() {
        final Deck d = new Deck("Rosso semplice");
        d.getMain().add("Mountain", 17);
        d.getMain().add("Raging Goblin", 12);
        d.getMain().add("Gray Ogre", 11);
        return d;
    }

    /** Mazzo dell'IA nella Fase 4. */
    static Deck mazzoIa() {
        final Deck d = new Deck("Bianco semplice");
        d.getMain().add("Plains", 17);
        d.getMain().add("Savannah Lions", 12);
        d.getMain().add("Pearled Unicorn", 11);
        return d;
    }

    /** Fase 2 e 3: IA contro IA, il client guarda. */
    public static Esito trasmettiPartita(final int porta, final long seme, final boolean veloce,
                                         final long attesaClient, final long durataMax) throws Exception {
        return partita(porta, seme, veloce, attesaClient, durataMax, true);
    }

    /** Fase 4: Umano contro IA, l'umano gioca dal client. */
    public static Esito giocaPartita(final int porta, final long seme, final long attesaClient, final long durataMax)
            throws Exception {
        return giocaPartita(porta, seme, attesaClient, durataMax, null, null);
    }

    /**
     * Fase 5: Umano contro IA con mazzi scelti. Un mazzo è un file .dck di Forge oppure il nome di un mazzo
     * Commander precostruito di Forge (res/quest/commanderprecons). Se entrambi hanno un comandante,
     * si gioca con le regole Commander. Senza mazzi, i due mazzi semplici della Fase 4.
     */
    public static Esito giocaPartita(final int porta, final long seme, final long attesaClient, final long durataMax,
                                     final String mazzoUmano, final String mazzoIa) throws Exception {
        return partita(porta, seme, false, attesaClient, durataMax, false, mazzoUmano, mazzoIa, false);
    }

    private static Esito partita(final int porta, final long seme, final boolean veloce, final long attesaClient,
                                 final long durataMax, final boolean spettatore) throws Exception {
        return partita(porta, seme, veloce, attesaClient, durataMax, spettatore, null, null, false);
    }

    /**
     * Con {@code scelta} (Fase 5, Issue #21 parte 1) il ponte non sceglie i mazzi: manda al client l'elenco
     * («mazzi») e aspetta la sua «nuovaPartita». È quello che succede avviando il ponte senza --mazzo-umano
     * né --mazzo-ia: il client mostra la schermata «Nuova partita».
     */
    private static Esito partita(final int porta, final long seme, final boolean veloce, final long attesaClient,
                                 final long durataMax, final boolean spettatore, final String nomeMazzoUmano,
                                 final String nomeMazzoIa, final boolean scelta) throws Exception {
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
                return new Esito(false, null, 0, 0, 0);
            }
            final JsonRemote remote = new JsonRemote(server::invia);
            String mazzoTu = nomeMazzoUmano;
            String mazzoAvversario = nomeMazzoIa;
            if (scelta) {
                final SceltaMazzi.Scelta s = SceltaMazzi.chiedi(server, remote, forgeDir(), durataMax);
                if (s == null) {
                    return new Esito(false, null, 0, 0, 0);
                }
                mazzoTu = s.tu();
                mazzoAvversario = s.ia();
            }
            MyRandom.setRandom(new Random(seme));

            final HostedMatch match = new HostedMatch();
            final GuiPonte gui = new GuiPonte(remote, match::getGame);
            SEGNAPOSTO.set(gui);

            final GameRules regole = HostedMatch.getDefaultRules(GameType.Constructed);
            regole.setGamesPerMatch(1);
            if (spettatore) {
                final List<RegisteredPlayer> giocatori = List.of(
                        new RegisteredPlayer(mazzo("Rosso", "Mountain", "Raging Goblin")).setPlayer(GamePlayerUtil.createAiPlayer("IA Rossa")),
                        new RegisteredPlayer(mazzo("Bianco", "Plains", "Savannah Lions")).setPlayer(GamePlayerUtil.createAiPlayer("IA Bianca")));
                // Nessun giocatore umano: Forge apre la partita da spettatore con la nostra interfaccia
                match.startMatch(regole, null, giocatori, (RegisteredPlayer) null, (forge.gui.interfaces.IGuiGame) null);
            } else {
                final ComandiClient comandi = new ComandiClient(gui, remote.getRichieste());
                server.suMessaggio(comandi::ricevi);
                // Se il client si chiude a metà partita, il giocatore abbandona: nessuno risponderebbe più a Forge
                server.suChiusura(() -> abbandona(gui, remote));
                final Deck du = mazzoTu == null ? mazzoUmano() : caricaMazzo(mazzoTu);
                final Deck di = mazzoAvversario == null ? mazzoIa() : caricaMazzo(mazzoAvversario);
                final boolean commander = du.has(DeckSection.Commander) && di.has(DeckSection.Commander);
                final GameRules r = commander ? HostedMatch.getDefaultRules(GameType.Commander) : regole;
                r.setGamesPerMatch(1);
                // Niente elenco iniziale «L'intelligenza artificiale non è in grado di giocare bene queste carte»:
                // mostrava in anticipo carte del grimorio dell'avversario (nel client coperte) e non è una mossa
                // della partita. Prova del responsabile del 08/12/2026.
                r.setWarnAboutAICards(false);
                final RegisteredPlayer umano = (commander ? RegisteredPlayer.forCommander(du) : new RegisteredPlayer(du))
                        .setPlayer(new LobbyPlayerHuman("Giocatore"));
                final RegisteredPlayer ia = (commander ? RegisteredPlayer.forCommander(di) : new RegisteredPlayer(di))
                        .setPlayer(GamePlayerUtil.createAiPlayer("IA"));
                // Il client prepara subito le illustrazioni del tuo mazzo (solo il tuo: lo conosci già)
                remote.invia("precarica", ImmaginiScryfall.delMazzo(du));
                System.out.println("[ponte] Mazzi: " + du.getName() + " contro " + di.getName()
                        + (commander ? " (Commander)" : ""));
                match.startMatch(r, null, List.of(umano, ia), umano, gui);
            }

            final long fine = System.currentTimeMillis() + durataMax * 1000;
            boolean velocita = spettatore ? !veloce : true;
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
            if (!finita) {
                System.err.println("[ponte] Durata massima superata: la partita non è finita");
            }
            return new Esito(finita, finita ? gv.getWinningPlayerName() : null, gv == null ? 0 : gv.getTurn(),
                    remote.getRichiesteSenzaRisposta(), remote.getRichiesteGestite());
        } finally {
            server.stop(1000);
        }
    }

    /** Il client si è scollegato durante una partita con l'umano: si abbandona, e la partita finisce. */
    private static void abbandona(final GuiPonte gui, final JsonRemote remote) {
        final GameView gv = gui.getGameView();
        if (gv == null || gv.isGameOver() || gui.getIo() == null) {
            return;
        }
        System.out.println("[ponte] Il client si è scollegato: il giocatore abbandona la partita");
        remote.getRichieste().chiudi();
        final IGameController controllo = gui.getGameController(gui.getIo());
        if (controllo != null) {
            GuiBase.getInterface().invokeInEdtLater(controllo::concede);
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

    /** Un file .dck, oppure il nome di un mazzo Commander precostruito incluso in Forge. */
    static Deck caricaMazzo(final String nome) {
        File f = new File(nome);
        if (!f.isFile()) {
            f = new File(forgeDir(), MazziPrecostruiti.CARTELLA + "/" + nome + ".dck");
        }
        if (!f.isFile()) {
            throw new IllegalArgumentException("Mazzo non trovato: " + nome);
        }
        final Deck d = DeckSerializer.fromFile(f);
        if (d == null || d.getMain().isEmpty()) {
            throw new IllegalArgumentException("Mazzo vuoto o illeggibile: " + f);
        }
        return d;
    }

    private static Deck mazzo(final String nome, final String terra, final String creatura) {
        final Deck d = new Deck(nome);
        d.getMain().add(terra, 20);
        d.getMain().add(creatura, 20);
        return d;
    }
}
