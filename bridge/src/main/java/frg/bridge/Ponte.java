package frg.bridge;

import forge.LobbyPlayer;
import forge.deck.Deck;
import forge.deck.DeckSection;
import forge.deck.io.DeckSerializer;
import forge.game.Game;
import forge.game.GameEndReason;
import forge.game.GameRules;
import forge.game.GameType;
import forge.game.player.RegisteredPlayer;
import forge.gamemodes.match.HostedMatch;
import forge.gui.GuiBase;
import forge.gui.control.PlaybackSpeed;
import forge.gui.interfaces.IGuiGame;
import forge.interfaces.IGameController;
import forge.localinstance.properties.ForgePreferences.FPref;
import forge.model.FModel;
import forge.player.GamePlayerUtil;
import forge.player.LobbyPlayerHuman;
import forge.localinstance.properties.ForgeConstants;
import forge.util.CardTranslation;
import forge.util.MyRandom;

import java.io.File;
import java.io.IOException;
import java.nio.file.Files;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Random;

/**
 * Avvio del ponte.
 *
 * Uso: Ponte [--spettatore] [--porta 8765] [--seme N, predefinito a caso] [--veloce] [--attesa-client 600] [--durata-max 14400]
 *            [--mazzo-umano NOME[;NOME...]] [--mazzo-ia NOME[;NOME...]] [--avversari 1-3] [--umani 2-4]
 *
 * Senza opzioni (Fase 4): partita Umano contro IA; l'umano gioca dal client.
 * Con --spettatore (Fasi 2 e 3): partita IA contro IA trasmessa in sola lettura; --veloce la accelera.
 * Con --avversari 3 (Fase 6): Commander a 4, tu contro tre IA (da spettatore: quattro IA) con mazzi precostruiti;
 * i mazzi delle IA non indicati con --mazzo-ia sono scelti a caso, diversi fra loro.
 * Con --umani 2 (Fase 9): due persone nella stessa partita, ognuna dal suo client; --avversari aggiunge le IA
 * (da 0, fino a quattro giocatori in tutto). Senza mazzi e senza IA, due persone giocano con i mazzi semplici.
 *
 * Passi: prepara Forge senza finestre, apre il WebSocket su localhost, aspetta un client,
 * avvia la partita e la trasmette fino alla fine; poi manda il messaggio «fine» ed esce.
 */
public final class Ponte {

    /** Esito di una partita trasmessa, per chi avvia il ponte dal codice (i test). */
    public record Esito(boolean finita, String vincitore, int turno, int richiesteSenzaRisposta, int richiesteGestite) { }

    private Ponte() { }

    public static void main(final String[] args) throws Exception {
        // Regole e IA lavorano un gradino sotto il client: su un PC con 2 core, mentre l'IA pensa, il gioco che si
        // disegna passa avanti (prova del responsabile del 23/12/2026). I thread nati da qui ereditano la priorità.
        // Vale su Windows; Linux la ignora.
        Thread.currentThread().setPriority(Thread.NORM_PRIORITY - 1);
        // Pacchetto per Windows: senza finestra la console va nel file -Dfrg.console (registri/ponte-avvio.log)
        ConsoleSuFile.installa();
        int porta = 8765;
        Long seme = null; // senza --seme, uno nuovo a ogni partita (prova del 08/12/2026: mano sempre uguale)
        boolean veloce = false;
        boolean spettatore = false;
        long attesaClient = 600;
        long durataMax = -1;
        String mazzoUmano = null;
        String mazzoIa = null;
        int avversari = -1;
        int umani = 1;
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
                case "--avversari" -> avversari = Integer.parseInt(args[++i]);
                case "--umani" -> umani = Integer.parseInt(args[++i]);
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
        if (avversari < 0) {
            avversari = umani > 1 ? 0 : 1;
        }
        if (umani < 1 || umani > 4 || umani > 1 && spettatore) {
            System.err.println("--umani va da 1 a 4, senza --spettatore: " + umani);
            System.exit(2);
        }
        if (umani == 1 ? avversari < 1 || avversari > 3 : umani + avversari > 4) {
            System.err.println("--avversari va da 1 a 3, e con le persone fa al massimo 4 giocatori: " + avversari);
            System.exit(2);
        }
        final List<String> mazziIa = mazzoIa == null ? List.of() : List.of(mazzoIa.split(";"));
        final Esito esito = umani > 1
                ? giocaFraPersone(porta, seme, attesaClient, durataMax, umani, avversari,
                        mazzoUmano == null ? List.of() : List.of(mazzoUmano.split(";")), mazziIa)
                : spettatore
                ? (avversari > 1
                        ? trasmettiPartitaCommander(porta, seme, veloce, attesaClient, durataMax, avversari + 1)
                        : trasmettiPartita(porta, seme, veloce, attesaClient, durataMax))
                : partita(porta, seme, false, attesaClient, durataMax, false, mazzoUmano, mazziIa,
                        mazzoUmano == null && mazzoIa == null, avversari);
        System.out.println("[ponte] Esito: " + esito);
        System.exit(esito.finita() ? 0 : 1);
    }

    static File forgeDir() {
        return new File(System.getProperty("frg.forge.dir", "../forge")).getAbsoluteFile();
    }

    /**
     * La versione del gioco (Fase 9: chi entra a un tavolo deve avere la stessa di chi ospita). Il file VERSION sta
     * accanto alla cartella di Forge, nello zip come nel repository.
     */
    static String versione() {
        try {
            return Files.readString(new File(forgeDir().getParentFile(), "VERSION").toPath()).strip();
        } catch (final IOException e) {
            System.err.println("[ponte] File VERSION illeggibile: " + e);
            return "";
        }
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
        // Preferenze solo in memoria: il ponte non salva preferenze nella cartella utente di Forge (solo i mazzi
        // dell'editor, Fase 7, nella cartella dei mazzi Commander di Forge)
        FModel.initialize(new Avvio(), prefs -> {
            prefs.setPref(FPref.ENFORCE_DECK_LEGALITY, false);
            prefs.setPref(FPref.UI_RECORD_REPLAYS, false);
            // Testi dei prompt in italiano (rischio R7); fasi e zone il client le traduce da sé
            prefs.setPref(FPref.UI_LANGUAGE, "it-IT");
            // Forge indica le carte su cui conviene agire: il client le evidenzia (PIANO, sezione 7)
            prefs.setPref(FPref.UI_SHOW_ACTIONABLE_HIGHLIGHTS, true);
            // Forge cerca le carte giocabili entro 50 ms per carta; scaduto il tempo dà per giocabili tutte quelle non
            // ancora guardate. Sul portatile del responsabile (registro del 23/12/2026) è successo 6 volte: al turno 6
            // Lathliss era accesa con 4 mana su 6. È solo un tetto: chi finisce prima non aspetta.
            prefs.setPref(FPref.YIELD_AVAILABLE_ACTIONS_BUDGET_MS, "2000");
            // Senza questa, Forge chiede Profetizza e Sorveglia con «manipulateCardList» (la finestra a trascinamento
            // dell'interfaccia desktop), che il ponte non gestisce: tutte le carte restavano in cima senza chiedere.
            // Così Forge usa le domande normali (carta per carta, o la scelta delle carte da mettere in fondo).
            prefs.setPref(FPref.UI_SELECT_FROM_CARD_DISPLAYS, false);
            // Prova a 4 del 13/12/2026: con la priorità, «Annulla» di Forge è il suo «Torna indietro»
            // (UndoManager, modo «Free»), che riavvolge la partita fino all'ultimo segreto rivelato: Dragon's Hoard,
            // già risolta e sul campo, è tornata in mano. A un tavolo vero una magia risolta non si riprende, e in
            // una partita online (Fase 9) sarebbe un imbroglio: il ponte lo spegne. Annullare un lancio mentre lo
            // paghi resta possibile: quello è un altro «Annulla» di Forge (InputPayMana), non passa di qui.
            prefs.setPref(FPref.UI_UNDO_MODE, ForgeConstants.UNDO_MODE_OFF);
            // Richiesta del responsabile (16/12/2026): «Concludi il turno» conclude il turno e basta. Forge per
            // difetto interrompe il passaggio fino a fine turno quando un avversario lancia una magia o ti attacca:
            // a 4 giocatori succedeva di continuo e la partita si fermava di nuovo a ogni magia delle IA. Spente
            // queste due interruzioni il passaggio arriva alla fine del turno; le cose obbligatorie (bloccanti,
            // bersagli, scelte che le regole ti chiedono) sono richieste a parte e si fermano lo stesso. «Lascia
            // risolvere» (OK) passa una volta sola e non cambia.
            prefs.setPref(FPref.YIELD_INTERRUPT_ON_OPPONENT_SPELL, false);
            prefs.setPref(FPref.YIELD_INTERRUPT_ON_ATTACKERS, false);
            // Partite del 26/12/2026 (Sol Ring al primo turno tre volte di fila): il mescolamento è casuale, ma il ponte
            // legge le preferenze di un Forge installato sullo stesso PC. Con queste due accese là, anche qui l'IA
            // avrebbe le terre sistemate nel mazzo e ogni mano iniziale sarebbe la migliore di due.
            prefs.setPref(FPref.UI_ENABLE_AI_CHEATS, false);
            prefs.setPref(FPref.FILTERED_HANDS, false);
            // Pacchetto per il beta tester (16/12/2026): su un PC senza Forge il nome del giocatore è vuoto e alla
            // prima partita Forge lo chiede con una finestra (HostedMatch → GamePlayerUtil.setPlayerName), che il
            // ponte non mostra: due righe ERRORE nel primo registro e le preferenze scritte in %APPDATA%\Forge.
            // Il nome vero al tavolo lo dà già il ponte («Giocatore»): basta che non sia vuoto.
            final String nome = prefs.getPref(FPref.PLAYER_NAME);
            if (nome == null || nome.isBlank()) {
                prefs.setPref(FPref.PLAYER_NAME, "Giocatore");
            }
            return null;
        });
        // Apostrofi italiani che Forge perde («Lintelligenza»): copia corretta dei testi (prova del 08/12/2026)
        TestiItaliani.installa(new File(assets, "res" + File.separator + "languages"), "it-IT");
        // Criterio per le carte (seconda prova della Fase 7, 10/12/2026: nomi metà in italiano e metà in inglese):
        // il gioco parla italiano, le carte restano come sono stampate in originale, in inglese: nome, tipo e testo.
        // Prima Forge traduceva i nomi solo nei suoi messaggi (e non per tutte le carte), mentre il tavolo li
        // mostrava in inglese. Così tavolo, pila, finestre e messaggi dicono lo stesso nome.
        CardTranslation.preloadTranslation("en-US", ForgeConstants.LANG_DIR);
        Avvio.segna("regole");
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

    /**
     * Fase 6: partita Commander fra {@code giocatori} IA (da 2 a 4) con mazzi precostruiti scelti a caso dal seme,
     * diversi fra loro, trasmessa in sola lettura.
     */
    public static Esito trasmettiPartitaCommander(final int porta, final long seme, final boolean veloce,
                                                  final long attesaClient, final long durataMax, final int giocatori)
            throws Exception {
        return partita(porta, seme, veloce, attesaClient, durataMax, true, null, List.of(), false, giocatori);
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
        return partita(porta, seme, false, attesaClient, durataMax, false, mazzoUmano,
                mazzoIa == null ? List.of() : List.of(mazzoIa), false, 1);
    }

    /**
     * Come con GIOCA.bat: il ponte manda l'elenco dei mazzi e aspetta «nuovaPartita»; finita una partita ne aspetta
     * un'altra finché il client resta collegato (Fase 7). Restituisce l'esito dell'ultima partita.
     */
    static Esito giocaConScelta(final int porta, final long seme, final long attesaClient, final long durataMax)
            throws Exception {
        return partita(porta, seme, false, attesaClient, durataMax, false, null, List.of(), true, 1);
    }

    /**
     * Fase 9, primo pezzo: più persone nella stessa partita, tutto sullo stesso PC. Il ponte aspetta un client per
     * persona, poi apre la partita; ogni client riceve solo quello che il suo giocatore può vedere.
     * I mazzi mancanti sono precostruiti a caso, diversi fra loro; due persone senza IA e senza mazzi giocano con i
     * mazzi semplici della Fase 4.
     */
    static Esito giocaFraPersone(final int porta, final long seme, final long attesaClient, final long durataMax,
                                 final int umani, final int ia, final List<String> mazziUmani, final List<String> mazziIa)
            throws Exception {
        if (mazziUmani.size() > umani || mazziIa.size() > ia) {
            throw new IllegalArgumentException("Più mazzi che giocatori");
        }
        preparaForge();
        Telemetria.copiaConsole();
        final List<Deck> deiGiocatori = new ArrayList<>();
        if (umani == 2 && ia == 0 && mazziUmani.isEmpty()) {
            deiGiocatori.add(mazzoUmano());
            deiGiocatori.add(mazzoIa());
        } else {
            final List<String> scelti = new ArrayList<>(mazziUmani);
            scelti.addAll(mazziIa);
            final List<String> aCaso = MazziPrecostruiti.aCasoDiversi(MazziPrecostruiti.elenco(forgeDir()), scelti,
                    umani + ia - scelti.size(), new Random(seme));
            final List<String> nomi = new ArrayList<>(mazziUmani);
            nomi.addAll(aCaso.subList(0, umani - mazziUmani.size()));
            nomi.addAll(mazziIa);
            nomi.addAll(aCaso.subList(umani - mazziUmani.size(), aCaso.size()));
            for (final String nome : nomi) {
                deiGiocatori.add(caricaMazzo(nome));
            }
        }
        final boolean commander = deiGiocatori.stream().allMatch(d -> d.has(DeckSection.Commander));
        if (deiGiocatori.size() > 2 && !commander) {
            throw new IllegalArgumentException("In più di due si gioca solo a Commander: servono mazzi con il comandante");
        }
        final ServerProtocollo server = new ServerProtocollo(porta, umani);
        server.start();
        try {
            if (!server.attendiAvvio(30)) {
                throw new IllegalStateException("Il server WebSocket non è partito sulla porta " + porta);
            }
            System.out.println("[ponte] In ascolto su ws://127.0.0.1:" + porta + ", in attesa di " + umani + " giocatori...");
            if (!server.attendiTutti(attesaClient)) {
                System.err.println("[ponte] Non sono arrivati tutti i giocatori entro " + attesaClient + " secondi");
                return new Esito(false, null, 0, 0, 0);
            }
            MyRandom.setRandom(new Random(seme));
            final List<TavoloOnline.Seduto> seduti = new ArrayList<>();
            for (int i = 0; i < deiGiocatori.size(); i++) {
                seduti.add(i < umani ? new TavoloOnline.Seduto("Giocatore " + (i + 1), deiGiocatori.get(i), i)
                        : new TavoloOnline.Seduto(ia == 1 ? "IA" : "IA " + (i - umani + 1), deiGiocatori.get(i), -1));
            }
            return partitaRegistrata(server, seme, durataMax, seduti, commander);
        } finally {
            server.stop(1000);
        }
    }

    /**
     * Fase 9: la partita con gli amici seduti al tavolo di chi ospita ({@link TavoloOnline}). Alla fine il tavolo si
     * chiude; per giocare ancora se ne apre un altro, con un invito nuovo.
     */
    private static Esito partitaOnline(final TavoloOnline tavolo, final long seme, final long durataMax) throws Exception {
        try {
            return partitaRegistrata(tavolo, seme, durataMax, tavolo.seduti(new Random(seme)), true);
        } finally {
            tavolo.close();
        }
    }

    private static Esito partitaRegistrata(final Posti posti, final long seme, final long durataMax,
                                           final List<TavoloOnline.Seduto> seduti, final boolean commander) throws Exception {
        MyRandom.setRandom(new Random(seme));
        final long umani = seduti.stream().filter(s -> s.posto() >= 0).count();
        final String mazzi = String.join(" contro ", seduti.stream().map(s -> s.mazzo().getName()).toList())
                + (commander ? " (Commander)" : "");
        System.out.println("[ponte] Mazzi: " + mazzi + ", " + umani + " persone e " + (seduti.size() - umani) + " IA");
        final Telemetria registro = Telemetria.apri(seme, umani + " persone: " + mazzi);
        Esito esito = null;
        try {
            esito = partitaFraPersone(posti, registro, durataMax, seduti, commander);
            return esito;
        } finally {
            if (posti instanceof TavoloOnline tavolo) {
                // Prima del registro: chiuso quello, il client di casa può spegnere il ponte, e la porta del router
                // resterebbe aperta
                tavolo.close();
            }
            registro.chiudi(esito, esito == null ? "interrotta da un errore del ponte"
                    : esito.finita() ? null : "durata massima superata, partita non finita");
        }
    }

    private static Esito partitaFraPersone(final Posti posti, final Telemetria registro, final long durataMax,
                                           final List<TavoloOnline.Seduto> seduti, final boolean commander)
            throws Exception {
        final HostedMatch match = new HostedMatch();
        final List<Persona> persone = new ArrayList<>();
        final List<RegisteredPlayer> giocatori = new ArrayList<>();
        final Map<RegisteredPlayer, IGuiGame> interfacce = new LinkedHashMap<>();
        for (final TavoloOnline.Seduto s : seduti) {
            final RegisteredPlayer g = commander ? RegisteredPlayer.forCommander(s.mazzo()) : new RegisteredPlayer(s.mazzo());
            if (s.posto() >= 0) {
                final Persona p = new Persona(s.posto(), s.nome(), s.mazzo(), posti, match, registro);
                persone.add(p);
                interfacce.put(g.setPlayer(new LobbyPlayerHuman(p.nome())), p.gui());
                // Solo le sue carte: l'elenco di quelle degli altri («precaricaAvversari») fra persone non si manda
                p.remote().invia("precarica", ImmaginiScryfall.delMazzo(p.mazzo()));
            } else {
                g.setPlayer(GamePlayerUtil.createAiPlayer(s.nome()));
            }
            giocatori.add(g);
        }
        final GameRules regole = commander ? regoleCommander() : HostedMatch.getDefaultRules(GameType.Constructed);
        regole.setGamesPerMatch(1);
        regole.setWarnAboutAICards(false);
        match.startMatch(regole, null, giocatori, interfacce, null);
        registro.collega(match.getGame());
        persone.forEach(Persona::seguiCollegamento);

        final Game partita = match.getGame();
        final long fine = System.currentTimeMillis() + durataMax * 1000;
        while (!partita.isGameOver() && System.currentTimeMillis() < fine) {
            if (Persona.tutteUscite(persone)) {
                System.out.println("[ponte] Non è rimasta nessuna persona: la partita si chiude");
                partita.setGameOver(GameEndReason.Draw);
            } else if (posti instanceof TavoloOnline tavolo && persone.get(0).uscita()) {
                // La partita è sul PC di chi ospita: se va via lui finisce per tutti. Se restava un solo avversario ha
                // già vinto: Forge ha qualche istante per dirlo
                Thread.sleep(1000);
                if (!partita.isGameOver()) {
                    System.out.println("[ponte] Chi ospita se n'è andato: la partita si chiude per tutti");
                    tavolo.congeda();
                    partita.setGameOver(GameEndReason.Draw);
                    persone.forEach(Persona::lascia);
                }
            }
            persone.forEach(Persona::liberaMotore);
            Thread.sleep(200);
        }
        final boolean finita = partita.isGameOver();
        persone.forEach(Persona::liberaMotore);
        Thread.sleep(500); // lascia che il thread di gioco chiuda la partita
        int senzaRisposta = 0;
        int gestite = 0;
        for (final Persona p : persone) {
            if (p.gui().getForwarder() != null) {
                p.gui().getForwarder().flush();
            }
            p.remote().inviaFine();
            senzaRisposta += p.remote().getRichiesteSenzaRisposta();
            gestite += p.remote().getRichiesteGestite();
        }
        Thread.sleep(500); // consegna degli ultimi messaggi
        if (!finita) {
            System.err.println("[ponte] Durata massima superata: la partita non è finita");
        }
        return new Esito(finita, vincitore(partita), partita.getView().getTurn(), senzaRisposta, gestite);
    }

    private static Esito partita(final int porta, final long seme, final boolean veloce, final long attesaClient,
                                 final long durataMax, final boolean spettatore) throws Exception {
        return partita(porta, seme, veloce, attesaClient, durataMax, spettatore, null, List.of(), false, 1);
    }

    /**
     * Con {@code scelta} (Fase 5, Issue #21 parte 1) il ponte non sceglie i mazzi: manda al client l'elenco
     * («mazzi») e aspetta la sua «nuovaPartita». È quello che succede avviando il ponte senza --mazzo-umano
     * né --mazzo-ia: il client mostra la schermata «Nuova partita».
     */
    /**
     * Con {@code avversari} maggiore di 1 (Fase 6) si gioca a Commander contro più IA: i mazzi delle IA non indicati
     * in {@code nomiMazziIa} sono precostruiti scelti a caso dal seme. Da spettatore {@code avversari} è il numero
     * di IA in partita, tutte con mazzi precostruiti a caso.
     */
    private static Esito partita(final int porta, final long seme, final boolean veloce, final long attesaClient,
                                 final long durataMax, final boolean spettatore, final String nomeMazzoUmano,
                                 final List<String> nomiMazziIa, final boolean scelta, final int avversari)
            throws Exception {
        preparaForge();
        Telemetria.copiaConsole();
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
            // Fase 7: con la schermata «Nuova partita», finita una partita il ponte non si chiude: rimanda l'elenco dei
            // mazzi e aspetta la prossima scelta, finché il client resta collegato (il menu sostituisce GIOCA.bat)
            Esito ultimo = null;
            long semePartita = seme;
            for (int numero = 1; ; numero++) {
                if (numero > 1) {
                    semePartita = 1 + (long) new Random().nextInt(999_999_999);
                    System.out.println("[ponte] Partita finita: aspetto la scelta della partita " + numero + " (seme " + semePartita + ")");
                }
                final Esito esito = unaPartita(server, semePartita, veloce, durataMax, spettatore, nomeMazzoUmano,
                        nomiMazziIa, scelta, avversari);
                if (esito == null) {
                    // Il client si è scollegato (o non ha scelto) prima di una nuova partita
                    return ultimo != null ? ultimo : new Esito(false, null, 0, 0, 0);
                }
                if (!scelta) {
                    return esito;
                }
                ultimo = esito;
            }
        } finally {
            server.stop(1000);
        }
    }

    /**
     * Una partita, a client già collegato. Null se, con {@code scelta}, il client si scollega prima di scegliere i mazzi.
     */
    private static Esito unaPartita(final ServerProtocollo server, final long seme, final boolean veloce,
                                    final long durataMax, final boolean spettatore, final String nomeMazzoUmano,
                                    final List<String> nomiMazziIa, final boolean scelta, final int avversari)
            throws Exception {
        final JsonRemote remote = new JsonRemote(server::invia);
        String mazzoTu = nomeMazzoUmano;
        final List<String> mazziAvversari = new ArrayList<>(nomiMazziIa);
        if (scelta) {
            final SceltaMazzi.Scelta s = SceltaMazzi.chiedi(server, remote, forgeDir(), durataMax);
            if (s == null) {
                return null;
            }
            if (s.tavolo() != null) {
                return partitaOnline(s.tavolo(), seme, durataMax);
            }
            mazzoTu = s.tu();
            mazziAvversari.clear();
            mazziAvversari.addAll(s.avversari());
        }
        // Dalla schermata «Nuova partita» il numero di avversari lo sceglie il giocatore (Fase 6)
        final int quanti = scelta ? Math.max(1, mazziAvversari.size()) : avversari;
        if (spettatore ? quanti >= 2 : quanti > 1) {
            // Commander a più giocatori: i mazzi mancanti sono precostruiti a caso, diversi fra loro
            final int servono = quanti;
            if (!spettatore && mazzoTu == null) {
                mazzoTu = MazziPrecostruiti.aCasoDiversi(MazziPrecostruiti.elenco(forgeDir()), mazziAvversari, 1,
                        new Random(seme)).get(0);
            }
            final List<String> esclusi = new ArrayList<>(mazziAvversari);
            if (mazzoTu != null) {
                esclusi.add(mazzoTu);
            }
            if (mazziAvversari.size() < servono) {
                mazziAvversari.addAll(MazziPrecostruiti.aCasoDiversi(MazziPrecostruiti.elenco(forgeDir()), esclusi,
                        servono - mazziAvversari.size(), new Random(seme + 1)));
            }
        }
        MyRandom.setRandom(new Random(seme));

        // Registro della partita (13/12/2026): un file per partita nella cartella «registri», da leggere a fine partita
        final String descrizioneMazzi = (spettatore ? "da spettatore, " : "")
                + (mazzoTu != null ? mazzoTu : spettatore ? "IA" : "Rosso semplice") + " contro "
                + (mazziAvversari.isEmpty() ? (spettatore ? "IA" : "Bianco semplice") : String.join(", ", mazziAvversari));
        final Telemetria registro = Telemetria.apri(seme, descrizioneMazzi);
        remote.collegaTelemetria(registro.canale(""));
        Esito esito = null;
        try {
            esito = unaPartitaRegistrata(server, remote, registro, seme, veloce, durataMax, spettatore, mazzoTu, mazziAvversari);
            return esito;
        } finally {
            registro.chiudi(esito, esito == null ? "interrotta da un errore del ponte"
                    : esito.finita() ? null : "durata massima superata, partita non finita");
        }
    }

    /** La partita vera e propria, con il registro già aperto. */
    private static Esito unaPartitaRegistrata(final ServerProtocollo server, final JsonRemote remote, final Telemetria registro,
                                              final long seme, final boolean veloce, final long durataMax,
                                              final boolean spettatore, final String mazzoTu,
                                              final List<String> mazziAvversari) throws Exception {
        final HostedMatch match = new HostedMatch();
        final GuiPonte gui = new GuiPonte(remote, match::getGame);
        final Uscita uscita = new Uscita(gui, remote.getRichieste(), match);
        SEGNAPOSTO.set(gui);

        final GameRules regole = HostedMatch.getDefaultRules(GameType.Constructed);
        regole.setGamesPerMatch(1);
        if (spettatore && mazziAvversari.size() > 1) {
            final List<RegisteredPlayer> giocatori = new ArrayList<>();
            for (int i = 0; i < mazziAvversari.size(); i++) {
                giocatori.add(RegisteredPlayer.forCommander(caricaMazzo(mazziAvversari.get(i)))
                        .setPlayer(GamePlayerUtil.createAiPlayer("IA " + (i + 1))));
            }
            System.out.println("[ponte] Mazzi: " + String.join(" contro ", mazziAvversari) + " (Commander, spettatore)");
            match.startMatch(regoleCommander(), null, giocatori, (RegisteredPlayer) null, (forge.gui.interfaces.IGuiGame) null);
        } else if (spettatore) {
            final List<RegisteredPlayer> giocatori = List.of(
                    new RegisteredPlayer(mazzo("Rosso", "Mountain", "Raging Goblin")).setPlayer(GamePlayerUtil.createAiPlayer("IA Rossa")),
                    new RegisteredPlayer(mazzo("Bianco", "Plains", "Savannah Lions")).setPlayer(GamePlayerUtil.createAiPlayer("IA Bianca")));
            // Nessun giocatore umano: Forge apre la partita da spettatore con la nostra interfaccia
            match.startMatch(regole, null, giocatori, (RegisteredPlayer) null, (forge.gui.interfaces.IGuiGame) null);
        } else {
            final ComandiClient comandi = new ComandiClient(gui, remote.getRichieste(), uscita::esci);
            // I messaggi per il registro («controllo», «erroreClient», «tempi») non sono comandi
            server.suMessaggio(m -> {
                if (!registro.ricevuto(m)) {
                    comandi.ricevi(m);
                }
            });
            // Se il client si chiude a metà partita, il giocatore abbandona: nessuno risponderebbe più a Forge
            server.suChiusura(() -> {
                if (!finita(match.getGame())) {
                    System.out.println("[ponte] Il client si è scollegato: il giocatore abbandona la partita");
                    uscita.esci();
                }
            });
            final Deck du = mazzoTu == null ? mazzoUmano() : caricaMazzo(mazzoTu);
            final List<Deck> di = new ArrayList<>();
            for (final String nome : mazziAvversari) {
                di.add(caricaMazzo(nome));
            }
            if (di.isEmpty()) {
                di.add(mazzoIa());
            }
            final boolean commander = du.has(DeckSection.Commander)
                    && di.stream().allMatch(d -> d.has(DeckSection.Commander));
            if (di.size() > 1 && !commander) {
                throw new IllegalArgumentException("Con più avversari si gioca solo a Commander: servono mazzi con il comandante");
            }
            final GameRules r = commander ? regoleCommander() : regole;
            // Niente elenco iniziale «L'intelligenza artificiale non è in grado di giocare bene queste carte»:
            // mostrava in anticipo carte del grimorio dell'avversario (nel client coperte) e non è una mossa
            // della partita. Prova del responsabile del 08/12/2026.
            r.setWarnAboutAICards(false);
            final RegisteredPlayer umano = (commander ? RegisteredPlayer.forCommander(du) : new RegisteredPlayer(du))
                    .setPlayer(new LobbyPlayerHuman("Giocatore"));
            final List<RegisteredPlayer> giocatori = new ArrayList<>();
            giocatori.add(umano);
            for (int i = 0; i < di.size(); i++) {
                // Con un solo avversario resta «IA», come nelle fasi precedenti
                giocatori.add((commander ? RegisteredPlayer.forCommander(di.get(i)) : new RegisteredPlayer(di.get(i)))
                        .setPlayer(GamePlayerUtil.createAiPlayer(di.size() == 1 ? "IA" : "IA " + (i + 1))));
            }
            // Il client prepara subito le illustrazioni del tuo mazzo e di quelli delle IA (richiesta del responsabile,
            // 16/12/2026). Per le IA è un elenco unico in ordine di nome, senza id e senza dire di chi è ogni carta:
            // non rivela il grimorio di nessuno, solo quali carte ci sono, come la lista pubblica del mazzo
            // precostruito che si riconosce dal comandante. In una partita online (Fase 9) andrà tolto.
            remote.invia("precarica", ImmaginiScryfall.delMazzo(du));
            if (commander) {
                remote.invia("precaricaAvversari", ImmaginiScryfall.deiMazzi(di));
            }
            System.out.println("[ponte] Mazzi: " + du.getName() + " contro "
                    + String.join(", ", di.stream().map(Deck::getName).toList()) + (commander ? " (Commander)" : ""));
            match.startMatch(r, null, giocatori, umano, gui);
        }
        if (spettatore) {
            server.suMessaggio(registro::ricevuto); // da spettatore il client manda solo i suoi errori
        }
        // Tenuta da parte: da spettatore, a fine partita, HostedMatch la dimentica
        final Game partita = match.getGame();
        registro.collega(partita);

        final long fine = System.currentTimeMillis() + durataMax * 1000;
        boolean velocita = spettatore ? !veloce : true;
        while (!finita(partita) && System.currentTimeMillis() < fine) {
            if (!velocita) {
                velocita = accelera(gui);
            }
            uscita.insisti();
            Thread.sleep(200);
        }
        final boolean finita = finita(partita);
        Thread.sleep(500); // lascia che il thread di gioco chiuda la partita
        if (gui.getForwarder() != null) {
            gui.getForwarder().flush();
        }
        remote.inviaFine();
        Thread.sleep(500); // consegna degli ultimi messaggi
        if (!finita) {
            System.err.println("[ponte] Durata massima superata: la partita non è finita");
        }
        return new Esito(finita, vincitore(partita), partita.getView().getTurn(),
                remote.getRichiesteSenzaRisposta(), remote.getRichiesteGestite());
    }

    /**
     * La partita è finita, e si sa com'è andata. Lo si chiede alla partita e non alla sua vista ({@code
     * GameView.isGameOver}): mentre prova una mossa Forge tiene ferma la vista ({@code Tracker.freeze}) e poi butta via
     * ciò che è cambiato nel frattempo ({@code Tracker.clearDelayed}). Se il giocatore usciva proprio in quell'istante,
     * la vista non diceva mai «finita» e il ponte restava in quella partita ({@link Uscita}).
     */
    static boolean finita(final Game partita) {
        return partita != null && partita.isGameOver() && partita.getOutcome() != null;
    }

    /** Chi ha vinto; null se la partita è ancora in corso o non ha vinto nessuno. */
    static String vincitore(final Game partita) {
        final LobbyPlayer chi = finita(partita) ? partita.getOutcome().getWinningLobbyPlayer() : null;
        return chi == null || chi.getName() == null || chi.getName().isBlank() ? null : chi.getName();
    }

    /**
     * Regole di una partita Commander. Il tipo di partita da solo non basta: Forge applica le regole del
     * Commander (comandante che torna nella zona di comando, 21 danni da comandante) solo se Commander è anche
     * fra le «varianti applicate», come fa la sua schermata delle varianti. Senza, il comandante morto restava nel
     * cimitero senza domanda (seconda prova di Dani della Fase 7, 10/12/2026).
     */
    static GameRules regoleCommander() {
        final GameRules r = HostedMatch.getDefaultRules(GameType.Commander);
        r.addAppliedVariant(GameType.Commander);
        r.setGamesPerMatch(1);
        return r;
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
        if (nome.startsWith(SceltaMazzi.UTENTE)) {
            // Fase 7: un mazzo del giocatore, dalla stessa cartella dell'editor di Forge
            final Deck d = new EditorMazzi(EditorMazzi.archivio(), forgeDir()).mazzo(nome.substring(SceltaMazzi.UTENTE.length()));
            if (d == null || d.getMain().isEmpty()) {
                throw new IllegalArgumentException("Mazzo vuoto o non trovato: " + nome);
            }
            return d;
        }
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
