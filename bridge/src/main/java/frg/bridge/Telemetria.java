package frg.bridge;

import com.google.common.eventbus.Subscribe;
import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import forge.game.Game;
import forge.game.GameLog;
import forge.game.GameLogEntry;
import forge.game.card.Card;
import forge.game.card.CardView;
import forge.game.event.GameEventPlayerPriority;
import forge.game.keyword.Keyword;
import forge.game.player.Player;
import forge.game.spellability.SpellAbilityStackInstance;
import forge.game.zone.ZoneType;

import java.io.BufferedWriter;
import java.io.IOException;
import java.io.OutputStream;
import java.io.PrintStream;
import java.io.UnsupportedEncodingException;
import java.nio.charset.Charset;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.time.Duration;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.TreeMap;
import java.util.stream.Stream;

/**
 * Registro di una partita (13/12/2026, richiesta del responsabile): un file di testo per partita nella cartella
 * {@code registri} accanto al progetto, da leggere a fine partita per scovare errori, anomalie e regole sbagliate.
 *
 * Dentro: la cronaca di Forge (il suo GameLog: lanci, danni, morti, cambi di zona), i messaggi fra ponte e client
 * in breve, gli errori stampati dal ponte e quelli degli script del client. In più, dei controlli automatici
 * scrivono una riga «ATTENZIONE» quando qualcosa non torna:
 * - a ogni priorità (dopo le azioni di stato, regola 117.3): una creatura con danno letale o costituzione 0 ancora
 *   in campo, con lo stesso criterio di GameAction.checkStateEffects di Forge; la vista di Forge (quello che il
 *   ponte manda) diversa dallo stato vero delle carte;
 * - quando Forge aspetta te (messaggio «tocca»): quello che il tavolo mostra (zone, righe della pila, forza,
 *   costituzione, danno) confrontato con Forge. Il confronto vale solo se nel frattempo non è cambiato niente,
 *   altrimenti si salta: meglio un controllo in meno che un falso allarme.
 *
 * In cima al file, a partita finita, un riepilogo con gli avvisi; il nome del file dice se ce ne sono.
 * Il registro resta sul PC: non contiene dati personali, solo la partita.
 */
final class Telemetria {

    /** Quanti registri tenere: i più vecchi si cancellano. */
    static final int REGISTRI_DA_TENERE = 30;
    /** Righe di errore del ponte scritte per partita, oltre si contano soltanto (una partita impazzita non riempie il disco). */
    private static final int MAX_RIGHE_ERRORE = 3000;
    private static final String UNICA_FONTE =
            "CARDNAME can't be destroyed by lethal damage unless lethal damage dealt by a single source is marked on it.";
    private static final List<ZoneType> ZONE_CONFRONTATE =
            List.of(ZoneType.Hand, ZoneType.Battlefield, ZoneType.Graveyard, ZoneType.Exile, ZoneType.Command);
    private static final Map<String, String> ZONE_ITALIANE = Map.of("Hand", "Mano", "Battlefield", "Campo",
            "Graveyard", "Cimitero", "Exile", "Esilio", "Command", "Comando", "Library", "Grimorio", "Stack", "Pila",
            "Pila", "Pila (in lancio)");

    /** Il registro della partita in corso: lo usa la copia delle uscite di console. */
    private static volatile Telemetria corrente;

    private final BufferedWriter out;
    private final Path inCorso;
    private final Path cartella;
    private final String nomeBase;
    private final long inizio = System.currentTimeMillis();
    private final String intestazione;
    private long ultimoFlush;

    private volatile Game partita;
    private volatile int giaScritteDelLog;

    private int confronti;
    private int confrontiSaltati;
    private int controlliRegole;
    private int righeErrore;
    private int erroriClient;
    private final Map<String, Avviso> avvisi = new LinkedHashMap<>();
    /** L'ultimo messaggio «tempi» di ogni client: quanto è fluido il gioco sul suo PC. */
    private final Map<String, JsonObject> tempi = new TreeMap<>();
    /** Tempo di processore già usato da questo Java quando la partita comincia. */
    private final Duration processoreAllInizio = processoreUsato();
    /** Memoria libera e processore del PC durante la partita. */
    private final CaricoPc carico = new CaricoPc(inizio, testo -> riga("PC", testo, false));
    /** Il canale della partita con un client solo (Telemetria.inviato e ricevuto). */
    private final Canale unico = new Canale("");
    private boolean chiuso;
    private boolean saltaTraccia;
    private int righeRumore;
    /** Una TimeoutException di cui non si sa ancora chi l'ha avuta: lo dice la sua traccia, nelle righe dopo. */
    private final List<String> timeoutInDubbio = new ArrayList<>();
    private int tempoScadutoIa;
    private int giocabiliIncerte;

    /**
     * Righe di Forge che non dicono nulla della partita (la stessa idea di FlatMonteCarloVetoSweep.QuietStream nei
     * test di Forge): l'IA che usa l'implementazione predefinita di una decisione, la dichiarazione d'attacco dell'IA
     * corretta da Forge, una carta coperta senza costo né colore, una simulazione dell'IA fallita e sostituita
     * dalla scelta normale (FlatMonteCarloPicker: stampa l'eccezione e la traccia, ma la partita va avanti).
     */
    static final String ROLLOUT_FALLITO = "Flat Monte Carlo rollout failed";
    /** Forge non ha finito di guardare quali carte puoi giocare e dà per buone le altre (Ponte.preparaForge). */
    static final String GIOCABILI_INCERTE = "AvailableActions: heuristic timed out";
    /** L'IA ha riprovato la stessa mossa 999 volte in una fase: regole giuste, ma il gioco resta fermo (27/12/2026). */
    static final String IA_A_VUOTO = "AI looped too much with";
    private static final String TIMEOUT = "java.util.concurrent.TimeoutException";
    private static final int RIGHE_IN_DUBBIO = 6;
    private static final List<String> RUMORE_DI_FORGE = List.of(
            "Warning: default (ie. inherited from base class) implementation of",
            "AI Attack declaration invalid, defaulting to",
            "has neither ManaCost nor Color",
            " Did not have activator set in ",
            "Moving spell to Library",
            // Avvisi degli script delle carte di Forge (prova a 4 del 13/12/2026: Maddening Hex, Neverwinter Hydra,
            // Wild Endeavor, 150 righe): Forge ripiega da solo sulla variabile della carta e la partita è giusta
            "not found in ability, fallback to Card",
            "' not defined in Card (",
            // L'IA prova una magia senza bersagli validi: Forge la ferma e si va avanti (partite automatiche del
            // 23/12/2026: Comet Storm)
            "Couldn't add to stack, failed to target",
            "No AI assigned for API:",
            GIOCABILI_INCERTE,
            ROLLOUT_FALLITO);

    /** Il pezzo di rumore noto contenuto nella riga, o null se la riga va contata come errore. */
    static String rumoreDiForge(final String testo) {
        for (final String r : RUMORE_DI_FORGE) {
            if (testo.contains(r)) {
                return r;
            }
        }
        return null;
    }

    private static final class Avviso {
        final String codice;
        final String testo;
        final String quando;
        int volte = 1;

        Avviso(final String codice, final String testo, final String quando) {
            this.codice = codice;
            this.testo = testo;
            this.quando = quando;
        }
    }

    private Telemetria(final BufferedWriter out, final Path cartella, final Path inCorso, final String nomeBase,
                       final String intestazione) {
        this.out = out;
        this.cartella = cartella;
        this.inCorso = inCorso;
        this.nomeBase = nomeBase;
        this.intestazione = intestazione;
    }

    /** Registro spento (cartella non scrivibile, o -Dfrg.registri= vuoto): tutti i metodi non fanno nulla. */
    private static final Telemetria SPENTA = new Telemetria(null, null, null, null, "");

    /** La cartella dei registri: {@code -Dfrg.registri}, altrimenti {@code registri} accanto alla cartella forge. */
    static Path cartella() {
        final String p = System.getProperty("frg.registri");
        if (p != null) {
            return p.isBlank() ? null : Path.of(p).toAbsolutePath();
        }
        return Ponte.forgeDir().getParentFile().toPath().resolve("registri");
    }

    /**
     * Apre il registro di una nuova partita. Non lancia mai: se la cartella non si può scrivere, la partita
     * si gioca lo stesso, senza registro.
     */
    static Telemetria apri(final long seme, final String mazzi) {
        final Path dir = cartella();
        if (dir == null) {
            return SPENTA;
        }
        try {
            Files.createDirectories(dir);
            final LocalDateTime ora = LocalDateTime.now();
            final String nome = ora.format(DateTimeFormatter.ofPattern("yyyy-MM-dd_HH-mm-ss")) + "_seme" + seme;
            final Path file = dir.resolve(nome + "_in-corso.txt");
            final BufferedWriter w = Files.newBufferedWriter(file, StandardCharsets.UTF_8);
            final String testa = "FRG_ENHANCED " + versione() + " · seme " + seme + " (per rigiocarla: --seme " + seme + ")"
                    + " · iniziata il " + ora.format(DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm:ss")) + "\n"
                    + "Mazzi: " + mazzi + "\n";
            final Telemetria t = new Telemetria(w, dir, file, nome, testa);
            w.write("=== CRONACA (riepilogo e avvisi in cima quando la partita finisce) ===\n");
            w.write(testa);
            w.flush();
            corrente = t;
            t.carico.avvia();
            return t;
        } catch (final IOException | RuntimeException e) {
            System.err.println("[ponte] Registro della partita non scrivibile in " + dir + ": " + e);
            return SPENTA;
        }
    }

    private static String versione() {
        try {
            return Files.readString(Ponte.forgeDir().getParentFile().toPath().resolve("VERSION")).strip();
        } catch (final IOException | RuntimeException e) {
            return "(versione sconosciuta)";
        }
    }

    boolean attiva() {
        return out != null;
    }

    // ------------------------------------------------------------------------------------------- scrittura

    private synchronized void riga(final String etichetta, final String testo, final boolean subito) {
        if (out == null || chiuso) {
            return;
        }
        try {
            out.write(prefisso());
            out.write(String.format("%-9s ", etichetta));
            out.write(testo.replace("\r", "").replace("\n", "\n" + " ".repeat(28)));
            out.write('\n');
            final long ora = System.currentTimeMillis();
            if (subito || ora - ultimoFlush > 1000) {
                out.flush();
                ultimoFlush = ora;
            }
        } catch (final IOException e) {
            // Disco pieno o file tolto: la partita continua
        }
    }

    /** «mm:ss T5 MAIN1»: da quanto dura la partita, turno e fase secondo Forge. */
    private String prefisso() {
        final long s = (System.currentTimeMillis() - inizio) / 1000;
        String turno = "";
        final Game g = partita;
        if (g != null) {
            try {
                final var ph = g.getPhaseHandler();
                turno = "T" + ph.getTurn() + " " + (ph.getPhase() == null ? "" : FASI.getOrDefault(ph.getPhase().name(), ph.getPhase().name()));
            } catch (final RuntimeException e) {
                turno = "";
            }
        }
        return String.format("%02d:%02d %-15s ", s / 60, s % 60, turno);
    }

    private static final Map<String, String> FASI = Map.ofEntries(Map.entry("UNTAP", "stap"),
            Map.entry("UPKEEP", "mantenimento"), Map.entry("DRAW", "pescata"), Map.entry("MAIN1", "principale1"),
            Map.entry("COMBAT_BEGIN", "inizio-comb"), Map.entry("COMBAT_DECLARE_ATTACKERS", "attaccanti"),
            Map.entry("COMBAT_DECLARE_BLOCKERS", "bloccanti"), Map.entry("COMBAT_FIRST_STRIKE_DAMAGE", "danno-primo"),
            Map.entry("COMBAT_DAMAGE", "danno-comb"), Map.entry("COMBAT_END", "fine-comb"),
            Map.entry("MAIN2", "principale2"), Map.entry("END_OF_TURN", "finale"), Map.entry("CLEANUP", "pulizia"));

    private void avviso(final String codice, final Object chiave, final String testo) {
        final String k = codice + ":" + chiave;
        synchronized (this) {
            final Avviso a = avvisi.get(k);
            if (a != null) {
                a.volte++;
                return; // già scritto: si conta soltanto, il riepilogo dice quante volte
            }
            avvisi.put(k, new Avviso(codice, testo, prefisso().strip()));
        }
        riga("!! " + "ATTENZIONE", "[" + codice + "] " + testo, true);
    }

    // ------------------------------------------------------------------------------- collegamento a Forge

    /** Da chiamare appena Forge ha creato la partita: cronaca di Forge e controlli a ogni priorità. */
    void collega(final Game g) {
        if (out == null || g == null) {
            return;
        }
        partita = g;
        final StringBuilder chi = new StringBuilder();
        for (final Player p : g.getRegisteredPlayers()) {
            chi.append(chi.length() == 0 ? "" : ", ").append(p.getName()).append(" (id ").append(p.getId()).append(")");
        }
        riga("PARTITA", "Giocatori: " + chi, true);
        final GameLog log = g.getGameLog();
        log.addObserver((o, arg) -> scriviLog(log));
        scriviLog(log);
        g.subscribeToEvents(this);
    }

    private void scriviLog(final GameLog log) {
        final List<GameLogEntry> tutte = log.getAllEntries();
        final List<GameLogEntry> nuove;
        synchronized (this) {
            if (tutte.size() < giaScritteDelLog) {
                riga("GIOCO", "(Forge ha annullato le ultime " + (giaScritteDelLog - tutte.size()) + " voci: azione annullata)", false);
                giaScritteDelLog = tutte.size();
                return;
            }
            nuove = new ArrayList<>(tutte.subList(giaScritteDelLog, tutte.size()));
            giaScritteDelLog = tutte.size();
        }
        for (final GameLogEntry e : nuove) {
            riga("GIOCO", "[" + tipoLog(e) + "] " + e.message(), false);
        }
    }

    private static String tipoLog(final GameLogEntry e) {
        return switch (e.type()) {
            case ZONE_CHANGE -> "zona";
            case DAMAGE -> "danno";
            case LIFE -> "vita";
            case STACK_ADD -> "in pila";
            case STACK_RESOLVE -> "si risolve";
            case COMBAT -> "combattimento";
            case TURN -> "turno";
            case PHASE -> "fase";
            case MANA -> "mana";
            case LAND -> "terra";
            case DISCARD -> "scarta";
            case MULLIGAN -> "mulligan";
            case EFFECT_REPLACED -> "sostituzione";
            case PLAYER_CONTROL -> "controllo";
            case GAME_OUTCOME, MATCH_RESULTS -> "esito";
            default -> e.type().name().toLowerCase();
        };
    }

    /**
     * Forge dà la priorità a un giocatore solo dopo le azioni di stato (regola 117.3, PhaseHandler.mainLoopStep):
     * qui una creatura con danno letale o costituzione 0 non può più essere in campo. Gira sul thread di gioco,
     * quindi lo stato è fermo mentre lo si guarda.
     */
    @Subscribe
    public void priorita(final GameEventPlayerPriority evento) {
        final Game g = partita;
        if (g == null || g.isGameOver() || g.getTracker().isFrozen()) {
            return;
        }
        try {
            controllaRegole(g);
        } catch (final RuntimeException e) {
            riga("ERRORE", "Controllo delle regole non riuscito: " + e, true);
        }
    }

    /** Per giocatore: il turno e il limite di terre più alto visto in quel turno (vedi controllaTerre). */
    private final Map<Integer, int[]> limiteTerre = new HashMap<>();

    /**
     * Terre giocate oltre il limite (prova a 4 del 13/12/2026: due terre nello stesso turno, giuste per Ghirapur
     * Orrery di IA 3). Stesso criterio di Player.canPlayLand: terre giocate in questo turno contro il limite (1 più gli
     * AdjustLandPlays degli effetti statici), niente limite con «terre illimitate». Il limite che conta è il più alto
     * visto nel turno: se l'effetto lascia il campo dopo la seconda terra, la terra resta giusta.
     * Una terra in più consentita da un effetto si scrive come nota, con le carte che la permettono.
     */
    private void controllaTerre(final Game g, final Player p) {
        final int turno = g.getPhaseHandler().getTurn();
        final int limite = p.getMaxLandPlays();
        final int[] visto = limiteTerre.computeIfAbsent(p.getId(), k -> new int[] {-1, 0, 0});
        if (visto[0] != turno) {
            visto[0] = turno;
            visto[1] = limite;
            visto[2] = 0;
        } else {
            visto[1] = Math.max(visto[1], limite);
        }
        final int giocate = p.getLandsPlayedThisTurn();
        if (giocate <= visto[2]) {
            return; // già controllata
        }
        visto[2] = giocate;
        final String esito = esitoTerre(giocate, visto[1], p.getMaxLandPlaysInfinite());
        if (esito == null) {
            return;
        }
        if (esito.equals("avviso")) {
            avviso("terre-oltre-limite", p.getId() + ":" + turno, p.getName() + " ha giocato " + giocate
                    + " terre nel turno " + turno + ", ma il limite è " + visto[1] + " (nessun effetto ne permette di più).");
        } else {
            riga("NOTA", p.getName() + " gioca la terra n. " + giocate + " del turno: consentito, limite " + visto[1]
                    + (fontiTerreInPiu(g).isEmpty() ? "" : " per " + fontiTerreInPiu(g)) + ".", true);
        }
    }

    /** «avviso» se le terre giocate superano il limite, «nota» se una terra in più è consentita, null se è la prima. */
    static String esitoTerre(final int giocate, final int limite, final boolean illimitate) {
        if (giocate <= 1) {
            return null;
        }
        return !illimitate && giocate > limite ? "avviso" : "nota";
    }

    /** Le carte in campo con un effetto che dà terre in più (AdjustLandPlays), per la nota. */
    private static String fontiTerreInPiu(final Game g) {
        final List<String> fonti = new ArrayList<>();
        for (final Card c : g.getCardsIn(ZoneType.Battlefield)) {
            for (final forge.game.staticability.StaticAbility st : c.getStaticAbilities()) {
                if (st.hasParam("AdjustLandPlays") && !fonti.contains(c.getName() + " di " + c.getController().getName())) {
                    fonti.add(c.getName() + " di " + c.getController().getName());
                }
            }
        }
        return String.join(", ", fonti);
    }

    private void controllaRegole(final Game g) {
        synchronized (this) {
            controlliRegole++;
        }
        for (final Player p : g.getPlayers()) {
            controllaTerre(g, p);
            if (p.getView().getLife() != p.getLife()) {
                avviso("vista-vita", p.getId(), p.getName() + ": il ponte manda vita " + p.getView().getLife()
                        + ", per Forge è " + p.getLife() + " (errore nella vista di Forge o del ponte).");
            }
            for (final Card c : p.getZone(ZoneType.Battlefield).getCards(false)) {
                if (!c.isCreature() || c.isPhasedOut()) {
                    continue;
                }
                final int forza = c.getNetPower();
                final int costituzione = c.getNetToughness();
                final int danno = c.getDamage();
                // Stesso criterio di GameAction.checkStateEffects (regole 704.5f, 704.5g, 704.5h)
                if (costituzione <= 0) {
                    avviso("costituzione-zero", c.getId(), nome(c) + " di " + p.getName() + " ha costituzione "
                            + costituzione + " ed è ancora in campo: le regole la mettono nel cimitero.");
                } else if (!c.hasKeyword(Keyword.INDESTRUCTIBLE) && !c.hasKeyword(UNICA_FONTE)
                        && danno > 0 && c.getLethal() <= danno) {
                    avviso("danno-letale", c.getId(), nome(c) + " di " + p.getName() + " è " + forza + "/" + costituzione
                            + " con " + danno + " danni ed è ancora in campo, senza indistruttibile: le regole la"
                            + " distruggono (a meno che un effetto l'abbia sostituito).");
                }
                final CardView v = c.getView();
                final CardView.CardStateView s = v.getCurrentState();
                if (s != null && (s.getPower() != forza || s.getToughness() != costituzione || v.getDamage() != danno)) {
                    avviso("vista-carta", c.getId(), nome(c) + ": il ponte manda " + s.getPower() + "/" + s.getToughness()
                            + " con " + v.getDamage() + " danni, per le regole di Forge è " + forza + "/" + costituzione
                            + " con " + danno + " danni.");
                }
            }
        }
    }

    private String nome(final Card c) {
        return c.getName() + " (" + c.getId() + ")";
    }

    // --------------------------------------------------------------------------- messaggi ponte ↔ client

    void inviato(final int n, final String tipo, final JsonElement dati) {
        unico.inviato(n, tipo, dati);
    }

    boolean ricevuto(final String testo) {
        return unico.ricevuto(testo);
    }

    /**
     * I messaggi di un solo client. In una partita fra più persone (Fase 9) ognuno ha la sua numerazione, i suoi
     * «tocca» e i suoi comandi: mescolarli renderebbe falso il confronto fra il tavolo e Forge.
     *
     * @param posto "" con un client solo, altrimenti il numero del posto («→CLIENT 2»)
     */
    Canale canale(final String posto) {
        // Con un client solo è lo stesso canale di «ricevuto»: se no il confronto con il tavolo si salterebbe sempre
        return posto.isEmpty() ? unico : new Canale(posto);
    }

    /** Vedi {@link #canale}. Lo stato è protetto dallo stesso lucchetto del registro. */
    final class Canale {

        private final String posto;
        // Per capire se il confronto con il tavolo è valido (vedi controllo)
        private int ultimoN;
        private int ultimoStato;
        private int ultimoTocca;
        private int comandiDopoTocca;
        private int buchiVisti;
        private int fugheViste;
        private final Map<Integer, String> nomi = new HashMap<>();

        private Canale(final String posto) {
            this.posto = posto;
        }

        /** Un messaggio partito verso il client (da JsonRemote.invia). */
        void inviato(final int n, final String tipo, final JsonElement dati) {
            if (out == null) {
                return;
            }
            synchronized (Telemetria.this) {
                ultimoN = n;
                if (tipo.equals("delta") || tipo.equals("statoCompleto")) {
                    ultimoStato = n;
                } else if (tipo.equals("tocca")) {
                    ultimoTocca = n;
                    comandiDopoTocca = 0;
                }
                if (dati != null && dati.isJsonObject()) {
                    ricordaNomi(dati.getAsJsonObject());
                }
            }
            final String breve = Riassunto.uscita(tipo, dati, nomi);
            if (breve != null) {
                riga("→CLIENT" + posto, "#" + n + " " + breve, tipo.equals("fine"));
            }
        }

        /**
         * Un messaggio arrivato dal client. Restituisce true se era per il registro («controllo», «erroreClient», «tempi»)
         * e non va passato ai comandi.
         */
        boolean ricevuto(final String testo) {
            if (out == null) {
                return testo.contains("\"controllo\"") || testo.contains("\"erroreClient\"") || testo.contains("\"tempi\"");
            }
            final JsonObject m;
            try {
                m = com.google.gson.JsonParser.parseString(testo).getAsJsonObject();
            } catch (final RuntimeException e) {
                riga("←CLIENT" + posto, Riassunto.taglia(testo, 300), false);
                return false;
            }
            final String tipo = m.has("tipo") ? m.get("tipo").getAsString() : "";
            final JsonObject dati = m.has("dati") && m.get("dati").isJsonObject() ? m.getAsJsonObject("dati") : new JsonObject();
            switch (tipo) {
                case "controllo" -> {
                    controllo(dati);
                    return true;
                }
                case "erroreClient" -> {
                    erroreClient(dati);
                    return true;
                }
                case "tempi" -> {
                    mettiOra(dati);
                    synchronized (Telemetria.this) {
                        tempi.put(posto, dati);
                    }
                    return true;
                }
                default -> {
                    synchronized (Telemetria.this) {
                        comandiDopoTocca++;
                    }
                    riga("←CLIENT" + posto, Riassunto.taglia(tipo + " " + dati, 300), false);
                    return false;
                }
            }
        }

        private void ricordaNomi(final JsonObject dati) {
            for (final String chiave : List.of("oggetti", "nuovi", "modificati")) {
                if (!dati.has(chiave) || !dati.get(chiave).isJsonArray()) {
                    continue;
                }
                for (final JsonElement e : dati.getAsJsonArray(chiave)) {
                    final JsonObject o = e.getAsJsonObject();
                    if (!"statoCarta".equals(Riassunto.testo(o.get("tipo"))) || !o.has("proprieta")) {
                        continue;
                    }
                    final JsonObject p = o.getAsJsonObject("proprieta");
                    if (p.has("Name") && p.get("Name").isJsonPrimitive()) {
                        nomi.put(o.get("id").getAsInt() / 16, p.get("Name").getAsString());
                    }
                }
            }
        }

        /**
         * Quello che il tavolo mostra, mandato dal client dopo un «tocca» (protocol/README.md, «controllo»).
         * Vale solo se il client ha applicato tutti i messaggi, l'ultimo cambio di stato è arrivato prima del «tocca»
         * (Forge è fermo ad aspettare il giocatore) e nessun comando è partito nel frattempo; lo si ricontrolla
         * dopo il confronto. Altrimenti si salta.
         */
        private void controllo(final JsonObject d) {
            final Game g = partita;
            final int n = d.has("n") ? d.get("n").getAsInt() : -1;
            final int statoPrima;
            synchronized (Telemetria.this) {
                final boolean valido = g != null && !g.isGameOver() && n == ultimoN && ultimoTocca > ultimoStato
                        && n >= ultimoTocca && comandiDopoTocca == 0;
                if (!valido) {
                    confrontiSaltati++;
                    return;
                }
                statoPrima = ultimoStato;
            }
            final List<String[]> trovate;
            try {
                trovate = confronta(g, d);
            } catch (final RuntimeException e) {
                riga("ERRORE", "Confronto con il tavolo non riuscito: " + e, true);
                return;
            }
            synchronized (Telemetria.this) {
                if (ultimoStato != statoPrima || comandiDopoTocca != 0) {
                    confrontiSaltati++;
                    return;
                }
                confronti++;
            }
            for (final String[] t : trovate) {
                avviso(t[0], t[1], t[2]);
            }
            final int buchi = d.has("buchi") ? d.get("buchi").getAsInt() : 0;
            final int fughe = d.has("fughe") ? d.get("fughe").getAsInt() : 0;
            synchronized (Telemetria.this) {
                if (buchi > buchiVisti) {
                    buchiVisti = buchi;
                    avviso("messaggi-persi", buchi, "Il client ha visto " + buchi + " buchi nella numerazione dei messaggi:"
                            + " qualcosa del ponte non è arrivato.");
                }
                if (fughe > fugheViste) {
                    fugheViste = fughe;
                    avviso("informazione-nascosta", fughe, "Il client ha ricevuto " + fughe + " informazioni che dovevano restare coperte.");
                }
            }
        }
    }

    private void erroreClient(final JsonObject d) {
        synchronized (this) {
            erroriClient++;
        }
        final String testo = d.has("testo") ? d.get("testo").getAsString() : "?";
        final String dove = d.has("dove") ? d.get("dove").getAsString() : "";
        avviso("errore-client", dove + " " + testo, "Errore nel client: " + testo + (dove.isEmpty() ? "" : " (" + dove + ")"));
    }

    // ------------------------------------------------------------------------------ confronto con il tavolo

    /** Le differenze fra tavolo e Forge: {codice, chiave per non ripetersi, testo}. */
    static List<String[]> confronta(final Game g, final JsonObject d) {
        final List<String[]> r = new ArrayList<>();
        final Map<Integer, String> zonaForge = new HashMap<>();
        final Map<Integer, Card> carte = new HashMap<>();
        final Set<Integer> inPartita = new HashSet<>();
        final Set<Integer> nelGrimorio = new HashSet<>();
        for (final Player p : g.getPlayers()) {
            inPartita.add(p.getId());
            for (final ZoneType z : ZONE_CONFRONTATE) {
                for (final Card c : p.getZone(z).getCards(false)) {
                    zonaForge.put(c.getId(), z.name());
                    carte.put(c.getId(), c);
                }
            }
            for (final Card c : p.getZone(ZoneType.Library).getCards()) {
                nelGrimorio.add(c.getId());
            }
        }
        final List<Integer> pilaForge = new ArrayList<>();
        final List<String> nomiPila = new ArrayList<>();
        for (final SpellAbilityStackInstance si : g.getStack()) {
            final Card c = si.getSourceCard();
            pilaForge.add(c == null ? -1 : c.getId());
            nomiPila.add(c == null ? "?" : c.getName());
            if (c != null) {
                carte.putIfAbsent(c.getId(), c);
            }
        }

        // Zone: ogni carta che il tavolo mostra è dove dice Forge
        final Map<Integer, String> zonaTavolo = new HashMap<>();
        final JsonObject zone = d.has("zone") && d.get("zone").isJsonObject() ? d.getAsJsonObject("zone") : new JsonObject();
        for (final Map.Entry<String, JsonElement> e : zone.entrySet()) {
            final int id = Integer.parseInt(e.getKey());
            final JsonArray v = e.getValue().getAsJsonArray();
            final String zona = v.get(0).getAsString();
            final int chi = v.size() > 1 ? v.get(1).getAsInt() : -1;
            if (zona.equals("Library") || !inPartita.contains(chi)) {
                continue; // grimorio: solo coperte; giocatori eliminati: Forge ha tolto le loro carte dal gioco
            }
            zonaTavolo.put(id, zona);
            final String nomeT = nomeCarta(id, carte);
            if (zona.equals("Pila")) {
                if (!pilaForge.contains(id)) {
                    r.add(new String[] {"pila-fantasma", String.valueOf(id), nomeT + " è nella pila del tavolo come carta"
                            + " «in lancio», ma per Forge non è in pila (è in " + dove(id, zonaForge, nelGrimorio, pilaForge) + ")."});
                }
                continue;
            }
            final String f = zonaForge.get(id);
            if (!zona.equals(f)) {
                r.add(new String[] {"zona", id + ">" + zona, nomeT + ": il tavolo la mostra in " + it(zona)
                        + ", per Forge è in " + dove(id, zonaForge, nelGrimorio, pilaForge) + "."});
            }
        }
        // ...e ogni carta che per Forge è in una zona visibile si vede sul tavolo. Non gli effetti tecnici di Forge
        // («Commander Effect», immutabili): Forge non li mette fra le carte che il client riceve.
        for (final Map.Entry<Integer, String> e : zonaForge.entrySet()) {
            if (!zonaTavolo.containsKey(e.getKey()) && !carte.get(e.getKey()).isImmutable()) {
                r.add(new String[] {"manca", e.getKey() + "<" + e.getValue(), nomeCarta(e.getKey(), carte) + " è in "
                        + it(e.getValue()) + " per Forge, ma il tavolo non la mostra."});
            }
        }

        // Pila: stesse righe, nello stesso ordine
        final List<Integer> pilaTavolo = new ArrayList<>();
        if (d.has("pila") && d.get("pila").isJsonArray()) {
            d.getAsJsonArray("pila").forEach(x -> pilaTavolo.add(x.getAsInt()));
        }
        if (d.has("pila") && d.get("pila").isJsonArray() && !pilaTavolo.equals(pilaForge)) {
            final List<String> nomiTavolo = pilaTavolo.stream().map(id -> nomeCarta(id, carte)).toList();
            r.add(new String[] {"pila", pilaTavolo + "|" + pilaForge, "La pila del tavolo ha " + pilaTavolo.size()
                    + " righe " + nomiTavolo + ", quella di Forge " + pilaForge.size() + " " + nomiPila + "."});
        }

        // Forza, costituzione e danno delle creature in campo
        if (d.has("campo") && d.get("campo").isJsonArray()) {
            for (final JsonElement e : d.getAsJsonArray("campo")) {
                final JsonArray v = e.getAsJsonArray();
                final int id = v.get(0).getAsInt();
                final Card c = carte.get(id);
                if (c == null || !"Battlefield".equals(zonaForge.get(id)) || !c.isCreature()) {
                    continue;
                }
                final Integer forza = v.get(1).isJsonNull() ? null : v.get(1).getAsInt();
                final Integer costituzione = v.get(2).isJsonNull() ? null : v.get(2).getAsInt();
                final int danno = v.get(3).isJsonNull() ? 0 : v.get(3).getAsInt();
                if (!Objects.equals(forza, c.getNetPower()) || !Objects.equals(costituzione, c.getNetToughness())
                        || danno != c.getDamage()) {
                    final CardView vista = c.getView();
                    r.add(new String[] {"numeri", id + ":" + forza + "/" + costituzione + "/" + danno + ">"
                            + c.getNetPower() + "/" + c.getNetToughness() + "/" + c.getDamage(),
                            c.getName() + " (" + id + "): il tavolo mostra " + forza + "/" + costituzione + " con " + danno
                            + " danni, per Forge è " + c.getNetPower() + "/" + c.getNetToughness() + " con " + c.getDamage()
                            + " danni (il ponte ha mandato " + vista.getCurrentState().getPower() + "/"
                            + vista.getCurrentState().getToughness() + " con " + vista.getDamage() + " danni)."});
                }
            }
        }
        return r;
    }

    private static String nomeCarta(final int id, final Map<Integer, Card> carte) {
        final Card c = carte.get(id);
        return (c == null ? "Carta" : c.getName()) + " (" + id + ")";
    }

    private static String dove(final int id, final Map<Integer, String> zonaForge, final Set<Integer> nelGrimorio,
                               final List<Integer> pila) {
        if (zonaForge.containsKey(id)) {
            return it(zonaForge.get(id));
        }
        if (pila.contains(id)) {
            return "Pila";
        }
        return nelGrimorio.contains(id) ? "Grimorio" : "nessuna zona (fuori dal gioco)";
    }

    private static String it(final String zona) {
        return ZONE_ITALIANE.getOrDefault(zona, zona);
    }

    // --------------------------------------------------------------------------------------- console

    private void console(final boolean errore, final String testo) {
        if (out == null || testo.isBlank()) {
            return;
        }
        if (!errore) {
            if (testo.startsWith("[ponte]")) {
                riga("PONTE", testo.substring(7).strip(), false);
            }
            return;
        }
        // Rumore noto di Forge, non della partita: le traduzioni italiane mancanti (Localizer) stampano
        // l'eccezione con tutta la traccia; resta solo la riga «Translation missing», come nota.
        synchronized (this) {
            if (testo.contains("MissingResourceException")) {
                saltaTraccia = true;
                return;
            }
            if (saltaTraccia && (testo.startsWith("\t") || testo.startsWith("Caused by") || testo.strip().startsWith("..."))) {
                return;
            }
            saltaTraccia = false;
            if (testo.startsWith(TIMEOUT)) {
                erroriInDubbio();
                timeoutInDubbio.add(testo);
                return;
            }
            if (!timeoutInDubbio.isEmpty()) {
                // L'IA che non finisce di pensare in tempo (AiController) rinuncia a giocare e la partita va avanti: PC
                // lento, non un errore. Qualunque altra TimeoutException resta un avviso (registro del 23/12/2026).
                if (testo.startsWith("\t") && testo.contains("forge.ai.AiController")) {
                    timeoutInDubbio.clear();
                    tempoScadutoIa++;
                    righeRumore++;
                    saltaTraccia = true;
                    riga("NOTA", "Tempo scaduto per l'IA: in questo momento rinuncia a giocare", false);
                    return;
                }
                if (testo.startsWith("\t") && timeoutInDubbio.size() < RIGHE_IN_DUBBIO) {
                    timeoutInDubbio.add(testo);
                    return;
                }
                erroriInDubbio();
            }
        }
        if (testo.contains("Translation missing")) {
            riga("NOTA", testo, false);
            return;
        }
        final int aVuoto = testo.indexOf(IA_A_VUOTO);
        if (aVuoto >= 0) {
            final String mossa = testo.substring(aVuoto + IA_A_VUOTO.length()).replaceFirst("^: *", "");
            avviso("ia-a-vuoto", mossa, "L'IA ha riprovato 999 volte la stessa mossa e il gioco è rimasto fermo: " + mossa);
            return;
        }
        // Prova a 4 del 13/12/2026: 68 righe «ERRORE», tutte chiacchiere dell'IA di Forge e nessuna della partita.
        // Diventano note (contate nel riepilogo); di un'eccezione già gestita dall'IA resta solo la prima riga.
        final String rumore = rumoreDiForge(testo);
        if (rumore != null) {
            synchronized (this) {
                righeRumore++;
                saltaTraccia = rumore.equals(ROLLOUT_FALLITO);
                giocabiliIncerte += rumore.equals(GIOCABILI_INCERTE) ? 1 : 0;
            }
            riga("NOTA", testo, false);
            return;
        }
        errore(testo);
    }

    /** La TimeoutException in attesa non era dell'IA: va nel registro come ogni altro errore. */
    private synchronized void erroriInDubbio() {
        final List<String> righe = List.copyOf(timeoutInDubbio);
        timeoutInDubbio.clear();
        righe.forEach(this::errore);
    }

    private void errore(final String testo) {
        final boolean grave = testo.startsWith("Exception") || testo.matches("^[\\w.$]+(Exception|Error)\\b.*")
                || testo.startsWith("[ponte] Errore") || testo.startsWith("[ponte] Richiesta non ancora gestita");
        synchronized (this) {
            righeErrore++;
            if (righeErrore > MAX_RIGHE_ERRORE) {
                return;
            }
        }
        if (grave) {
            avviso("errore-ponte", testo.length() > 160 ? testo.substring(0, 160) : testo, "Errore nel ponte: " + testo);
        } else {
            riga("ERRORE", testo, false);
        }
    }

    /**
     * Copia nel registro le righe stampate dal ponte (System.out: solo «[ponte] …») e tutti gli errori
     * (System.err, comprese le eccezioni di Forge), lasciandole anche nella finestra del ponte. Una volta sola.
     */
    static synchronized void copiaConsole() {
        if (System.err instanceof Copia || System.out instanceof Copia) {
            return;
        }
        try {
            System.setOut(new Copia(System.out, false));
            System.setErr(new Copia(System.err, true));
        } catch (final UnsupportedEncodingException e) {
            // Resta la console normale
        }
    }

    /** Una PrintStream che manda i byte alla console di prima e le righe intere al registro corrente. */
    private static final class Copia extends PrintStream {
        Copia(final PrintStream prima, final boolean errore) throws UnsupportedEncodingException {
            super(new Righe(prima, errore), true, codifica().name());
        }
    }

    /** Stessa codifica della console di Java (JDK 17: sun.stdout.encoding o quella del sistema; dal 18: stdout.encoding). */
    private static Charset codifica() {
        if (ConsoleSuFile.attiva()) {
            return StandardCharsets.UTF_8; // pacchetto per Windows: la console è un file in UTF-8
        }
        try {
            final String c = System.getProperty("stdout.encoding", System.getProperty("sun.stdout.encoding"));
            return c == null ? Charset.defaultCharset() : Charset.forName(c);
        } catch (final RuntimeException e) {
            return Charset.defaultCharset();
        }
    }

    private static final class Righe extends OutputStream {
        private final PrintStream prima;
        private final boolean errore;
        private final java.io.ByteArrayOutputStream riga = new java.io.ByteArrayOutputStream();

        Righe(final PrintStream prima, final boolean errore) {
            this.prima = prima;
            this.errore = errore;
        }

        @Override
        public synchronized void write(final int b) {
            prima.write(b);
            if (b == '\n') {
                fine();
            } else {
                riga.write(b);
            }
        }

        @Override
        public synchronized void write(final byte[] b, final int off, final int len) {
            prima.write(b, off, len);
            for (int i = off; i < off + len; i++) {
                if (b[i] == '\n') {
                    fine();
                } else {
                    riga.write(b[i]);
                }
            }
        }

        @Override
        public void flush() {
            prima.flush();
        }

        private void fine() {
            final String testo = riga.toString(codifica()).replace("\r", "");
            riga.reset();
            final Telemetria t = corrente;
            if (t != null) {
                t.console(errore, testo);
            }
        }
    }

    // ---------------------------------------------------------------------------------------- chiusura

    /**
     * Fine della partita: riepilogo in cima, nome del file con l'esito degli avvisi, registri vecchi cancellati.
     * @return il file finale, o null se il registro è spento
     */
    Path chiudi(final Ponte.Esito esito, final String nota) {
        if (out == null) {
            return null;
        }
        final Game g = partita;
        if (g != null) {
            scriviLog(g.getGameLog());
        }
        erroriInDubbio();
        carico.ferma();
        final String riepilogo;
        final int quanti;
        synchronized (this) {
            if (chiuso) {
                return null;
            }
            chiuso = true;
            if (corrente == this) {
                corrente = null;
            }
            quanti = avvisi.size();
            riepilogo = riepilogo(esito, nota);
            try {
                out.close();
            } catch (final IOException e) {
                // Si prova comunque a comporre il file finale
            }
        }
        final Path fine = cartella.resolve(nomeBase + (quanti == 0 ? "_ok" : "_" + quanti + "-avvisi") + ".txt");
        try {
            final Path tmp = cartella.resolve(nomeBase + "_tmp.txt");
            try (BufferedWriter w = Files.newBufferedWriter(tmp, StandardCharsets.UTF_8)) {
                w.write(riepilogo);
                w.write('\n');
                try (Stream<String> righe = Files.lines(inCorso, StandardCharsets.UTF_8)) {
                    for (final String r : (Iterable<String>) righe::iterator) {
                        w.write(r);
                        w.write('\n');
                    }
                }
            }
            Files.move(tmp, fine, StandardCopyOption.REPLACE_EXISTING);
            Files.deleteIfExists(inCorso);
        } catch (final IOException | RuntimeException e) {
            System.err.println("[ponte] Riepilogo del registro non scritto: " + e);
            return inCorso;
        }
        pulisci(cartella);
        System.out.println("[ponte] Registro della partita: " + fine + (quanti == 0 ? " (nessun avviso)" : " (" + quanti + " avvisi)"));
        return fine;
    }

    private String riepilogo(final Ponte.Esito esito, final String nota) {
        final long s = (System.currentTimeMillis() - inizio) / 1000;
        final StringBuilder b = new StringBuilder();
        b.append("=== FRG_ENHANCED · REGISTRO DELLA PARTITA ===\n");
        b.append(intestazione);
        b.append("Durata: ").append(s / 60).append(" min ").append(s % 60).append(" s");
        if (esito != null) {
            b.append(" · turni ").append(esito.turno()).append(" · ")
                    .append(!esito.finita() ? "partita non finita"
                            : esito.vincitore() == null ? "nessun vincitore" : "vince " + esito.vincitore());
        }
        if (nota != null && !nota.isBlank()) {
            b.append(" · ").append(nota);
        }
        b.append('\n');
        b.append("Controlli fatti: ").append(controlliRegole).append(" delle regole (a ogni priorità), ")
                .append(confronti).append(" confronti tavolo/Forge (").append(confrontiSaltati)
                .append(" saltati perché la partita stava cambiando)\n");
        b.append("Errori del client: ").append(erroriClient).append(" · righe di errore del ponte: ").append(righeErrore)
                .append(righeErrore > MAX_RIGHE_ERRORE ? " (scritte solo le prime " + MAX_RIGHE_ERRORE + ")" : "")
                .append(" · note di Forge (rumore noto dell'IA): ").append(righeRumore).append('\n');
        if (tempoScadutoIa > 0 || giocabiliIncerte > 0) {
            b.append("PC lento: l'IA ha finito il tempo per pensare ").append(tempoScadutoIa)
                    .append(" volte · carte giocabili non controllate tutte ").append(giocabiliIncerte).append(" volte\n");
        }
        b.append(velocita(s));
        b.append('\n');
        if (avvisi.isEmpty()) {
            b.append("AVVISI: nessuno. I controlli non hanno trovato niente di strano.\n");
        } else {
            b.append("AVVISI: ").append(avvisi.size()).append(" (cerca «ATTENZIONE» nella cronaca qui sotto per il contesto)\n");
            final Map<String, Integer> perCodice = new TreeMap<>();
            avvisi.values().forEach(a -> perCodice.merge(a.codice, 1, Integer::sum));
            b.append("Per tipo: ").append(perCodice).append('\n');
            int i = 0;
            final List<Avviso> elenco = new ArrayList<>(avvisi.values());
            elenco.sort(Comparator.comparing((Avviso a) -> a.codice));
            for (final Avviso a : elenco) {
                b.append(String.format("%3d. [%s] %s%s (prima volta: %s)%n", ++i, a.codice, a.testo,
                        a.volte > 1 ? " · visto " + a.volte + " volte" : "", a.quando));
            }
        }
        b.append('\n');
        b.append(LEGENDA);
        return b.toString();
    }

    private static Duration processoreUsato() {
        return ProcessHandle.current().info().totalCpuDuration().orElse(Duration.ZERO);
    }

    /**
     * Le righe sulla velocità: quanto lavora Java (regole e IA) e quanto è fluido il tavolo di ogni client. Servono a capire
     * se un PC lento lo è per il disegno o per l'IA (prova del responsabile del 23/12/2026 su un portatile a 2 core).
     */
    private String velocita(final long secondi) {
        final StringBuilder b = new StringBuilder();
        final long lavoro = processoreUsato().minus(processoreAllInizio).toSeconds();
        b.append("Motore delle regole e IA: ").append(lavoro).append(" s di processore in ").append(secondi)
                .append(" s di partita · memoria ").append(Runtime.getRuntime().totalMemory() >> 20).append(" MB\n");
        b.append(carico.riepilogo());
        tempi.forEach((posto, d) -> {
            b.append("Tavolo").append(posto).append(": ");
            try {
                // Solo con un client solo, che gira su questo PC: online gli altri giocano su un altro
                b.append(tavolo(d, posto.isEmpty() ? carico : null));
            } catch (final RuntimeException e) {
                b.append("tempi non leggibili (").append(e).append(')');
            }
            b.append('\n');
        });
        return b.toString();
    }

    /** Il client dice quanti millisecondi fa è stato ogni scatto: qui diventa il «mm:ss» della cronaca. */
    private void mettiOra(final JsonObject dati) {
        if (!dati.has("peggiori") || !dati.get("peggiori").isJsonArray()) {
            return;
        }
        final long adesso = System.currentTimeMillis() - inizio;
        for (final JsonElement e : dati.getAsJsonArray("peggiori")) {
            if (e.isJsonObject() && e.getAsJsonObject().has("fa")) {
                final JsonObject o = e.getAsJsonObject();
                o.addProperty("alle", Math.max(0, adesso - o.get("fa").getAsLong()));
            }
        }
    }

    /** Gli scatti peggiori in ordine di tempo, con quello che succedeva: si confrontano con la cronaca allo stesso minuto. */
    private static String scatti(final JsonObject d, final CaricoPc carico) {
        if (!d.has("peggiori") || d.getAsJsonArray("peggiori").isEmpty()) {
            return ""; // client fino alla 0.7.0-alpha.57, o nessuno scatto
        }
        final StringBuilder b = new StringBuilder("\nScatti, la parte più lunga:");
        d.getAsJsonObject("colpe").entrySet().stream()
                .sorted(Comparator.comparing((Map.Entry<String, JsonElement> e) -> -e.getValue().getAsInt()))
                .forEach(e -> b.append(' ').append(PARTI.getOrDefault(e.getKey(), e.getKey())).append(' ')
                        .append(e.getValue().getAsInt()).append(" ·"));
        b.setLength(b.length() - 2);
        b.append("\nScatti peggiori, in ordine di tempo:");
        final List<JsonObject> peggiori = new ArrayList<>();
        d.getAsJsonArray("peggiori").forEach(e -> peggiori.add(e.getAsJsonObject()));
        peggiori.sort(Comparator.comparing(o -> -o.get("fa").getAsLong()));
        for (final JsonObject o : peggiori) {
            final long s = o.get("alle").getAsLong() / 1000;
            final String fase = o.get("fase").getAsString();
            b.append(String.format("\n  %02d:%02d T%d %s: %s ms (", s / 60, s % 60, o.get("turno").getAsInt(),
                    FASI.getOrDefault(fase, fase), o.get("ms").getAsString()));
            double resto = o.get("ms").getAsDouble();
            for (final Map.Entry<String, JsonElement> c : o.getAsJsonObject("costi").entrySet()) {
                resto -= c.getValue().getAsDouble();
                b.append(PARTI.getOrDefault(c.getKey(), c.getKey())).append(' ').append(c.getValue().getAsString()).append(", ");
            }
            b.append("altro ").append(Math.max(0, Math.round(resto)));
            if (o.get("immagini").getAsInt() > 0) {
                b.append("; immagini lette ").append(o.get("immagini").getAsInt());
            }
            final String pc = carico == null ? "" : carico.quando(o.get("alle").getAsLong());
            b.append(o.get("piano").getAsBoolean() ? "; piano ridipinto" : "").append(pc.isEmpty() ? "" : "; " + pc).append(')');
        }
        return b.toString();
    }

    private static final Map<String, String> PARTI = Map.of("tavolo", "aggiornare il tavolo", "messaggi", "leggere i messaggi",
            "immagini", "leggere immagini", "disegno", "disegnare", "altro", "altro (Windows, Java, altri programmi)");

    private static String tavolo(final JsonObject d, final CaricoPc carico) {
        final JsonArray finestra = d.getAsJsonArray("finestra");
        return "aggiornarlo costa " + serie(d.getAsJsonObject("ridisegni")) + " · un fotogramma disegnato mentre il piano si ridipinge "
                + serie(d.getAsJsonObject("movimento")) + " · scatti oltre 50 ms: " + d.get("scatti").getAsInt()
                + (d.has("scattiTavolo") ? " (" + d.get("scattiTavolo").getAsInt() + " aggiornando il tavolo)" : "")
                + ", il peggiore " + d.get("peggiore").getAsString() + " ms\n"
                + "PC: " + Riassunto.taglia(d.get("processore").getAsString(), 80) + ", " + d.get("core").getAsInt() + " core, "
                + d.get("memoria").getAsInt() + " MB · " + Riassunto.taglia(d.get("scheda").getAsString(), 80) + " · finestra "
                + finestra.get(0).getAsInt() + "×" + finestra.get(1).getAsInt() + scatti(d, carico);
    }

    private static String serie(final JsonObject m) {
        return m.get("medio").getAsString() + " ms in media, 95 volte su 100 sotto " + m.get("p95").getAsInt()
                + ", al massimo " + m.get("max").getAsString() + " (" + m.get("n").getAsInt() + " misure)";
    }

    private static final String LEGENDA = """
            Come leggere la cronaca: «mm:ss turno fase» poi la fonte.
              GIOCO      registro di Forge (lanci, danni, morti, cambi di zona)
              →CLIENT    messaggio del ponte al client, in breve (#numero)
              ←CLIENT    comando o risposta del giocatore
              PC         memoria libera e processore di tutto il computer, una riga al minuto
              PONTE      note del ponte · ERRORE righe di errore del ponte o di Forge · NOTA rumore noto di Forge
              !! ATTENZIONE  un controllo automatico ha trovato qualcosa che non torna
            Codici degli avvisi: danno-letale, costituzione-zero = una creatura che le regole dovevano togliere;
            terre-oltre-limite = più terre giocate in un turno di quante le regole e gli effetti in campo permettono;
            vista-carta, vista-vita = quello che il ponte manda è diverso dallo stato vero di Forge;
            zona, manca, pila, pila-fantasma, numeri = il tavolo mostra qualcosa di diverso da Forge;
            ia-a-vuoto = l'IA ha riprovato 999 volte la stessa mossa, e intanto il gioco era fermo;
            messaggi-persi, informazione-nascosta, errore-client, errore-ponte = problemi tecnici.
            """;

    /** Tiene i REGISTRI_DA_TENERE registri più recenti. */
    static void pulisci(final Path dir) {
        try (Stream<Path> s = Files.list(dir)) {
            final List<Path> registri = s.filter(p -> p.getFileName().toString().endsWith(".txt"))
                    .sorted(Comparator.comparing((Path p) -> p.getFileName().toString()).reversed()).toList();
            for (int i = REGISTRI_DA_TENERE; i < registri.size(); i++) {
                Files.deleteIfExists(registri.get(i));
            }
        } catch (final IOException | RuntimeException e) {
            // Non importa: si riprova alla prossima partita
        }
    }

    /** Solo per i test: il file in scrittura. */
    Path fileInCorso() {
        return inCorso;
    }

}
