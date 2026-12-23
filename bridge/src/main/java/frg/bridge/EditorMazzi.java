package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import forge.StaticData;
import forge.card.CardDb;
import forge.card.CardEdition;
import forge.card.CardRules;
import forge.card.CardType;
import forge.card.ColorSet;
import forge.card.mana.ManaCostShard;
import forge.deck.CardPool;
import forge.deck.Deck;
import forge.deck.DeckFormat;
import forge.deck.DeckRecognizer;
import forge.deck.DeckSection;
import forge.deck.io.DeckStorage;
import forge.item.IPaperCard;
import forge.item.PaperCard;
import forge.itemmanager.SFilterUtil;
import forge.localinstance.properties.ForgeConstants;
import forge.model.FModel;
import forge.util.storage.IStorage;
import forge.util.storage.StorageImmediatelySerialized;

import java.io.File;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.function.Predicate;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Editor dei mazzi (Fase 7, Issue #22), lato ponte: la logica è tutta di Forge, il client disegna soltanto.
 *
 * <ul>
 *   <li>i mazzi Commander del giocatore sono quelli dell'editor di Forge: stessa cartella
 *       ({@link ForgeConstants#DECK_COMMANDER_DIR}, letta e scritta con {@link DeckStorage}), quindi un mazzo salvato
 *       qui si apre anche in Forge e viceversa;</li>
 *   <li>la ricerca usa il filtro di testo dell'editor di Forge ({@link SFilterUtil#buildTextFilter}) e il filtro delle
 *       carte ammesse con quei comandanti ({@link DeckFormat#isLegalCardForCommanderPredicate});</li>
 *   <li>la legalità è quella di {@link DeckFormat#getDeckConformanceProblem}, con le frasi tradotte in italiano;</li>
 *   <li>una lista incollata dagli appunti (Issue #97) si legge riga per riga con il lettore di liste dell'importazione
 *       di Forge ({@link DeckRecognizer}); qui si decide solo chi è il comandante.</li>
 * </ul>
 *
 * Il client non sa le regole: manda nomi di carte e quantità, il ponte risponde con il mazzo come Forge lo vede.
 */
final class EditorMazzi {

    /** Carte per pagina di ricerca: abbastanza per una griglia piena, poche per il peso del messaggio. */
    static final int PER_PAGINA = 60;
    static final int NOME_MAX = 60;
    /** Caratteri che Forge toglie dal nome del file: il nome li rifiuta, così nome del mazzo e del file coincidono. */
    private static final Pattern NOME_VIETATO = Pattern.compile("[\\\\/:*?\"<>|]");

    private static final DeckFormat FORMATO = DeckFormat.Commander;

    private final IStorage<Deck> archivio;
    private final File forgeDir;
    private List<PaperCard> uniche;

    /** Una risposta da mandare al client. */
    record Risposta(String tipo, JsonObject dati) { }

    EditorMazzi(final IStorage<Deck> archivio, final File forgeDir) {
        this.archivio = archivio;
        this.forgeDir = forgeDir;
    }

    /**
     * L'archivio dei mazzi Commander del giocatore. Con -Dfrg.mazzi.dir (i test) un'altra cartella, per non toccare
     * i mazzi veri; altrimenti la cartella di Forge.
     */
    static IStorage<Deck> archivio() {
        final String altra = System.getProperty("frg.mazzi.dir");
        if (altra == null || altra.isBlank()) {
            return FModel.getDecks().getCommander();
        }
        final File dir = new File(altra);
        dir.mkdirs();
        return new StorageImmediatelySerialized<>("Mazzi Commander", new DeckStorage(dir, dir.getParent() + File.separator));
    }

    /** Risponde a un messaggio dell'editor; null se il tipo non è dell'editor. */
    Risposta rispondi(final String tipo, final JsonObject d) {
        return switch (tipo) {
            case "mazziUtente" -> new Risposta("mazziUtente", elenco());
            case "apriMazzo" -> apri(testo(d, "nome"), "precostruito".equals(testo(d, "origine")));
            case "cercaCarte" -> new Risposta("carte", cerca(d));
            case "verificaMazzo" -> verifica(d);
            case "salvaMazzo" -> salva(d);
            case "eliminaMazzo" -> elimina(testo(d, "nome"));
            case "importaLista" -> importa(testo(d, "testo"));
            case "versioniCarta" -> versioni(testo(d, "nome"));
            case "precaricaMazzi" -> new Risposta("precaricaMazzi", ImmaginiScryfall.deiMazzi(tuttiIMazzi()));
            case "tutteLeCarte" -> new Risposta("tutteLeCarte", ImmaginiScryfall.delleCarte(uniche()));
            default -> null;
        };
    }

    boolean contiene(final String nome) {
        return !nome.isEmpty() && archivio.contains(nome);
    }

    /** Un mazzo del giocatore per giocarci; null se non c'è. */
    Deck mazzo(final String nome) {
        return contiene(nome) ? archivio.get(nome) : null;
    }

    /** Tutti i mazzi Commander del giocatore: le loro carte si scaricano in sottofondo all'avvio del gioco. */
    private List<Deck> tuttiIMazzi() {
        final List<Deck> mazzi = new ArrayList<>();
        for (final Deck d : archivio) {
            mazzi.add(d);
        }
        return mazzi;
    }

    // ---------------------------------------------------------------- elenco

    /** Dati di «mazziUtente»: i mazzi Commander del giocatore in ordine di nome. */
    JsonObject elenco() {
        final List<Deck> mazzi = new ArrayList<>();
        for (final Deck d : archivio) {
            mazzi.add(d);
        }
        mazzi.sort(Comparator.comparing(Deck::getName, String.CASE_INSENSITIVE_ORDER));
        final JsonArray a = new JsonArray();
        for (final Deck d : mazzi) {
            final JsonObject o = new JsonObject();
            o.addProperty("nome", d.getName());
            final JsonArray nomi = new JsonArray();
            PaperCard primo = null;
            if (d.has(DeckSection.Commander)) {
                for (final Map.Entry<PaperCard, Integer> e : d.get(DeckSection.Commander)) {
                    nomi.add(e.getKey().getName());
                    if (primo == null) {
                        primo = e.getKey();
                    }
                }
            }
            o.add("comandanti", nomi);
            o.addProperty("colori", identita(d).toString());
            o.addProperty("carte", conta(d));
            final String problema = problema(d);
            if (problema != null) {
                o.addProperty("problema", problema);
            }
            if (primo != null) {
                o.add("comandante", MazziPrecostruiti.carta(primo));
            }
            a.add(o);
        }
        final JsonObject r = new JsonObject();
        r.add("mazzi", a);
        return r;
    }

    // ---------------------------------------------------------------- apri

    Risposta apri(final String nome, final boolean precostruito) {
        final Deck d;
        if (precostruito) {
            final File f = new File(forgeDir, MazziPrecostruiti.CARTELLA + File.separator + nome + DeckStorage.FILE_EXTENSION);
            d = nomeValido(nome) == null && f.isFile() ? forge.deck.io.DeckSerializer.fromFile(f) : null;
        } else {
            d = archivio.get(nome);
        }
        if (d == null) {
            return errore("Mazzo non trovato: «" + nome + "»");
        }
        final JsonObject r = descrivi(d);
        r.addProperty("nome", precostruito ? titoloPrecostruito(nome) : d.getName());
        r.addProperty("origine", precostruito ? "precostruito" : "utente");
        return new Risposta("mazzo", r);
    }

    /** «Arm for Battle [CMR] [2020]» → «Arm for Battle»: il nome proposto per la copia da modificare. */
    private static String titoloPrecostruito(final String nome) {
        final Matcher m = Pattern.compile("^(.*?)\\s*\\[.*$").matcher(nome);
        return m.matches() ? m.group(1) : nome;
    }

    /** Il mazzo come lo vede Forge: comandanti, carte con quantità, legalità e statistiche. */
    JsonObject descrivi(final Deck d) {
        final JsonObject r = new JsonObject();
        final JsonArray comandanti = new JsonArray();
        if (d.has(DeckSection.Commander)) {
            for (final Map.Entry<PaperCard, Integer> e : d.get(DeckSection.Commander)) {
                final JsonObject c = MazziPrecostruiti.carta(e.getKey());
                // Set e numero servono al client per salvare di nuovo la stessa stampa
                stampa(c, e.getKey());
                comandanti.add(c);
            }
        }
        r.add("comandanti", comandanti);
        final JsonArray carte = new JsonArray();
        final List<Map.Entry<PaperCard, Integer>> voci = new ArrayList<>();
        for (final Map.Entry<PaperCard, Integer> e : d.getMain()) {
            voci.add(e);
        }
        voci.sort(Comparator.comparing(e -> e.getKey().getName()));
        for (final Map.Entry<PaperCard, Integer> e : voci) {
            final JsonObject o = new JsonObject();
            o.add("carta", MazziPrecostruiti.carta(e.getKey()));
            stampa(o, e.getKey());
            o.addProperty("quantita", e.getValue());
            carte.add(o);
        }
        r.add("carte", carte);
        r.addProperty("totale", conta(d));
        r.addProperty("colori", identita(d).toString());
        final String problema = problema(d);
        if (problema != null) {
            r.addProperty("problema", problema);
        }
        r.add("statistiche", statistiche(d));
        return r;
    }

    // ---------------------------------------------------------------- ricerca

    /**
     * Dati di «carte». Richiesta: {@code testo} (la sintassi della ricerca di Forge, su nome, tipo e testo),
     * {@code tipo} (una parola del tipo, per esempio «Creature»), {@code costo} (valore di mana; 7 = 7 o più),
     * {@code comandanti} (nomi: solo le carte ammesse con loro, come l'editor Commander di Forge),
     * {@code soloComandanti} (solo chi può essere comandante), {@code pagina} da 0.
     */
    JsonObject cerca(final JsonObject d) {
        Predicate<PaperCard> filtro = SFilterUtil.buildTextFilter(testo(d, "testo"), false, true, true, true, false);
        final String tipo = testo(d, "tipo");
        if (!tipo.isEmpty()) {
            filtro = filtro.and(c -> c.getRules().getType().hasStringType(tipo)
                    || c.getRules().getType().toString().toLowerCase().contains(tipo.toLowerCase()));
        }
        if (d.has("costo") && d.get("costo").isJsonPrimitive()) {
            final int costo = d.get("costo").getAsInt();
            filtro = filtro.and(c -> {
                final CardRules r = c.getRules();
                if (r.getType().isLand()) {
                    return false;
                }
                final int v = r.getManaCost().getCMC();
                return costo >= 7 ? v >= 7 : v == costo;
            });
        }
        if (d.has("soloComandanti") && d.get("soloComandanti").getAsBoolean()) {
            filtro = filtro.and(FORMATO.isLegalCommanderPredicate());
        } else {
            final List<PaperCard> comandanti = carte(d.has("comandanti") ? d.get("comandanti") : null);
            filtro = filtro.and(comandanti.isEmpty() ? FORMATO.isLegalCardPredicate()
                    : FORMATO.isLegalCardForCommanderPredicate(comandanti));
        }
        final int pagina = Math.max(0, d.has("pagina") && d.get("pagina").isJsonPrimitive() ? d.get("pagina").getAsInt() : 0);
        final List<PaperCard> trovate = new ArrayList<>();
        for (final PaperCard c : uniche()) {
            if (filtro.test(c)) {
                trovate.add(c);
            }
        }
        // Il filtro di Forge cerca ogni parola da sola («Sol Ring» trova anche «Sizzling Soloist»): chi ha il testo
        // intero nel nome viene prima, il nome identico per primo; il resto in ordine alfabetico
        final String intero = testo(d, "testo").trim().toLowerCase();
        if (!intero.isEmpty()) {
            trovate.sort(Comparator.comparingInt(c -> vicinanza(c.getName().toLowerCase(), intero)));
        }
        final JsonArray a = new JsonArray();
        for (int i = pagina * PER_PAGINA; i < Math.min(trovate.size(), (pagina + 1) * PER_PAGINA); i++) {
            final JsonObject o = MazziPrecostruiti.carta(trovate.get(i));
            o.addProperty("set", trovate.get(i).getEdition());
            o.addProperty("numero", trovate.get(i).getCollectorNumber());
            a.add(o);
        }
        final JsonObject r = new JsonObject();
        r.addProperty("totale", trovate.size());
        r.addProperty("pagina", pagina);
        r.addProperty("perPagina", PER_PAGINA);
        r.add("carte", a);
        return r;
    }

    /** 0 nome identico, 1 nome che comincia col testo, 2 nome che lo contiene, 3 il resto. */
    private static int vicinanza(final String nome, final String testo) {
        return nome.equals(testo) ? 0 : nome.startsWith(testo) ? 1 : nome.contains(testo) ? 2 : 3;
    }

    /**
     * Una stampa per nome, in ordine alfabetico, senza gettoni né carte speciali: il catalogo dell'editor di Forge,
     * ma solo con le carte stampate su carta (prova del 16/12/2026: il catalogo mostrava per prime le carte Alchemy
     * «A-», che esistono solo su Arena, e le carte «Un-» da ridere, che in Commander non si giocano). Lo decidono le
     * etichette di Forge sulle stampe (res/blockdata/printtags.txt, sezioni «Digital» e «Funny»): resta una carta che
     * ha almeno una stampa senza nessuna delle due, e per l'illustrazione si usa una di quelle stampe.
     */
    private synchronized List<PaperCard> uniche() {
        if (uniche == null) {
            final CardDb db = StaticData.instance().getCommonCards();
            final List<PaperCard> l = new ArrayList<>();
            for (final PaperCard c : db.getUniqueCards()) {
                final PaperCard suCarta = daTavolo(c) ? c : primaDaTavolo(db.getAllCards(c.getName()));
                if (suCarta != null) {
                    l.add(suCarta);
                }
            }
            l.sort(Comparator.comparing(PaperCard::getName));
            uniche = l;
        }
        return uniche;
    }

    private static PaperCard primaDaTavolo(final List<PaperCard> stampe) {
        for (final PaperCard p : stampe) {
            if (daTavolo(p)) {
                return p;
            }
        }
        return null;
    }

    /** Una stampa su carta vera: edizione nota, non solo digitale (Alchemy, MTGO, Arena) e non «da ridere» (Un-set). */
    static boolean daTavolo(final PaperCard p) {
        final CardEdition e = StaticData.instance().getEditions().get(p.getEdition());
        if (e == null || e == CardEdition.UNKNOWN || p.getName().startsWith("A-")) {
            return false;
        }
        return !e.hasTag(DIGITALE, p.getCollectorNumber()) && !e.hasTag(CardEdition.FUNNY_TAG, p.getCollectorNumber());
    }

    /** L'etichetta di Forge per le stampe solo digitali (res/blockdata/printtags.txt). */
    private static final String DIGITALE = "Digital";

    // ---------------------------------------------------------------- versioni grafiche (16/12/2026)

    /** Set, numero e quante versioni ha la carta: il client li rimanda indietro per salvare la stessa stampa. */
    private void stampa(final JsonObject o, final PaperCard p) {
        o.addProperty("set", p.getEdition());
        o.addProperty("numero", p.getCollectorNumber());
        o.addProperty("versioni", stampe(p.getName()).size());
    }

    /**
     * Le stampe su carta di una carta che Forge conosce (le sue edizioni, res/editions), dalla più recente: le versioni
     * grafiche fra cui il giocatore sceglie. Solo stampe con un numero da collezione (senza non c'è l'immagine su
     * Scryfall), senza quelle solo digitali né le «Un-»; una sola per set e numero.
     */
    List<PaperCard> stampe(final String nome) {
        return versioniPerNome.computeIfAbsent(nome, n -> {
            final List<PaperCard> l = new ArrayList<>();
            final java.util.Set<String> viste = new java.util.HashSet<>();
            for (final PaperCard p : StaticData.instance().getCommonCards().getAllCards(n)) {
                final String numero = p.getCollectorNumber();
                if (daTavolo(p) && numero != null && !numero.isEmpty() && !IPaperCard.NO_COLLECTOR_NUMBER.equals(numero)
                        && viste.add(p.getEdition() + "|" + numero)) {
                    l.add(p);
                }
            }
            final CardEdition.Collection edizioni = StaticData.instance().getEditions();
            l.sort(Comparator.comparing((PaperCard p) -> edizioni.get(p.getEdition()).getDate(), Comparator.reverseOrder())
                    .thenComparing(PaperCard::getEdition)
                    .thenComparingInt(p -> numeroBase(p.getCollectorNumber()))
                    .thenComparing(PaperCard::getCollectorNumber));
            return List.copyOf(l);
        });
    }

    private final Map<String, List<PaperCard>> versioniPerNome = new java.util.concurrent.ConcurrentHashMap<>();

    /** «263» → 263, «12a» → 12, «★5» → MAX: per mettere in ordine i numeri come si leggono. */
    private static int numeroBase(final String numero) {
        final Matcher m = Pattern.compile("^(\\d{1,9})").matcher(numero);
        return m.find() ? Integer.parseInt(m.group(1)) : Integer.MAX_VALUE;
    }

    /**
     * Dati di «versioni»: le versioni grafiche di una carta ({@link #stampe}), ognuna come una carta del catalogo
     * (con l'immagine di Scryfall di quella stampa) più {@code set}, {@code numero}, {@code nomeSet} e {@code anno}.
     */
    Risposta versioni(final String nome) {
        final PaperCard qualunque = StaticData.instance().getCommonCards().getCard(nome);
        if (qualunque == null) {
            return errore("Carta sconosciuta: «" + nome + "»");
        }
        final CardEdition.Collection edizioni = StaticData.instance().getEditions();
        final JsonArray a = new JsonArray();
        for (final PaperCard p : stampe(qualunque.getName())) {
            final JsonObject o = MazziPrecostruiti.carta(p);
            o.addProperty("set", p.getEdition());
            o.addProperty("numero", p.getCollectorNumber());
            final CardEdition e = edizioni.get(p.getEdition());
            o.addProperty("nomeSet", e.getName());
            if (e.getDate() != null) {
                o.addProperty("anno", new java.text.SimpleDateFormat("yyyy").format(e.getDate()));
            }
            a.add(o);
        }
        final JsonObject r = new JsonObject();
        r.addProperty("nome", qualunque.getName());
        r.add("stampe", a);
        return new Risposta("versioni", r);
    }

    // ---------------------------------------------------------------- verifica e salvataggio

    /** Il mazzo che il client propone: {@code comandanti} (nomi) e {@code carte} ({@code nome}, {@code set}, {@code quantita}). */
    Deck componi(final String nome, final JsonObject d) {
        final Deck m = new Deck(nome);
        final CardPool comandanti = m.getOrCreate(DeckSection.Commander);
        for (final PaperCard c : carte(d.get("comandanti"))) {
            comandanti.add(c, 1);
        }
        if (d.has("carte") && d.get("carte").isJsonArray()) {
            for (final JsonElement e : d.getAsJsonArray("carte")) {
                if (!e.isJsonObject()) {
                    throw new IllegalArgumentException("carta illeggibile");
                }
                final JsonObject o = e.getAsJsonObject();
                final int quante = o.has("quantita") ? o.get("quantita").getAsInt() : 1;
                if (quante < 1 || quante > 250) {
                    throw new IllegalArgumentException("quantità non valida per «" + testo(o, "nome") + "»");
                }
                m.getMain().add(carta(testo(o, "nome"), testo(o, "set"), testo(o, "numero")), quante);
            }
        }
        return m;
    }

    Risposta verifica(final JsonObject d) {
        try {
            final Deck m = componi(testo(d, "nome"), d);
            final JsonObject r = descrivi(m);
            r.addProperty("nome", testo(d, "nome"));
            return new Risposta("verifica", r);
        } catch (final IllegalArgumentException e) {
            return errore(e.getMessage());
        }
    }

    /**
     * Salva un mazzo del giocatore. Un nome già usato si sovrascrive solo con {@code sovrascrivi}, così il client non
     * cancella per sbaglio un mazzo fatto in Forge. Con {@code vecchioNome} diverso il mazzo si rinomina.
     * Un mazzo non legale si salva lo stesso (come in Forge): il problema torna nella risposta.
     */
    Risposta salva(final JsonObject d) {
        final String nome = testo(d, "nome").trim();
        final String errNome = nomeValido(nome);
        if (errNome != null) {
            return errore(errNome);
        }
        final String vecchio = testo(d, "vecchioNome").trim();
        final boolean sovrascrivi = d.has("sovrascrivi") && d.get("sovrascrivi").getAsBoolean();
        if (archivio.contains(nome) && !sovrascrivi && !nome.equals(vecchio)) {
            final Risposta r = errore("Esiste già un mazzo «" + nome + "»");
            r.dati().addProperty("esiste", true);
            return r;
        }
        final Deck m;
        try {
            m = componi(nome, d);
        } catch (final IllegalArgumentException e) {
            return errore(e.getMessage());
        }
        archivio.add(m);
        if (!vecchio.isEmpty() && !vecchio.equals(nome) && archivio.contains(vecchio)) {
            archivio.delete(vecchio);
        }
        System.out.println("[ponte] Mazzo salvato: " + nome + " (" + conta(m) + " carte)");
        final JsonObject r = descrivi(m);
        r.addProperty("nome", nome);
        r.addProperty("origine", "utente");
        return new Risposta("mazzoSalvato", r);
    }

    Risposta elimina(final String nome) {
        if (!archivio.contains(nome)) {
            return errore("Mazzo non trovato: «" + nome + "»");
        }
        archivio.delete(nome);
        System.out.println("[ponte] Mazzo eliminato: " + nome);
        final JsonObject r = new JsonObject();
        r.addProperty("nome", nome);
        return new Risposta("mazzoEliminato", r);
    }

    // ---------------------------------------------------------------- lista incollata (Issue #97)

    /** Dove vanno le carte che seguono un'intestazione della lista. */
    enum Parte { COMANDANTE, MAZZO, FUORI }

    /** Una carta della lista, nell'ordine in cui compare. */
    private record Voce(PaperCard carta, int quantita, boolean comandante) { }

    /**
     * L'intestazione di una sezione («Commander», «## Commander (1)», «Deck», «Sideboard:»…); null se la riga non lo è.
     * Le sezioni «Sideboard», «Maybeboard» e simili restano fuori dal mazzo: in Commander non si giocano.
     */
    static Parte intestazione(final String riga) {
        String s = riga.trim().replaceAll("^[#/*\\s]+", "");
        s = s.replaceAll("\\s*\\(\\d+\\)\\s*$", "").replaceAll("[:\\s]+$", "").toLowerCase(Locale.ROOT);
        return switch (s) {
            case "commander", "commanders", "comandante", "comandanti" -> Parte.COMANDANTE;
            case "deck", "main", "mainboard", "main deck", "maindeck", "mazzo", "library" -> Parte.MAZZO;
            case "sideboard", "side", "sb", "maybeboard", "maybe", "considering", "companion", "tokens" -> Parte.FUORI;
            default -> null;
        };
    }

    /**
     * Dati di «mazzoImportato»: il mazzo letto da una lista di testo (una carta per riga, «1 Sol Ring», anche con set e
     * numero come la esportano i siti), nella forma di {@link #descrivi}, più {@code nonRiconosciute} (le righe che
     * Forge non riconosce come carte, mai scartate in silenzio), {@code fuori} (le carte di «Sideboard» e simili) e
     * {@code comandanteDa} («intestazione», «prima» o «ultima»: da dove viene il comandante).
     *
     * <p>Regola del responsabile (16/12/2026): <b>la prima carta della lista è il comandante</b>. Se la lista ha una
     * sezione «Commander» (Moxfield e Archidekt spesso la mettono, a volte in fondo) vale quella. Se la prima carta non
     * può essere un comandante e l'ultima sì, si prende l'ultima: è il caso delle liste che mettono il comandante in fondo
     * senza intestazione. Il mazzo non si salva: lo salva il giocatore dall'editor.
     */
    Risposta importa(final String testo) {
        final DeckRecognizer lettore = new DeckRecognizer();
        final List<Voce> voci = new ArrayList<>();
        final List<String> nonRiconosciute = new ArrayList<>();
        final List<String> fuori = new ArrayList<>();
        String nome = "";
        Parte parte = Parte.MAZZO;
        for (final String riga : testo.split("\\R")) {
            if (riga.isBlank()) {
                continue;
            }
            final Parte nuova = intestazione(riga);
            if (nuova != null) {
                parte = nuova;
                continue;
            }
            final DeckRecognizer.Token t = lettore.recognizeLine(riga, DeckSection.Main);
            if (t == null) {
                continue;
            }
            switch (t.getType()) {
                case LEGAL_CARD, LIMITED_CARD, CARD_FROM_NOT_ALLOWED_SET, CARD_FROM_INVALID_SET, CARD_NOT_IN_INVENTORY,
                        FREE_CARD_NOT_IN_INVENTORY -> {
                    if (parte == Parte.FUORI) {
                        fuori.add(t.getCard().getName());
                    } else {
                        voci.add(new Voce(t.getCard(), Math.max(1, t.getQuantity()),
                                parte == Parte.COMANDANTE || t.getTokenSection() == DeckSection.Commander));
                    }
                }
                case DECK_NAME -> nome = nome.isEmpty() ? t.getText().trim() : nome;
                case DECK_SECTION_NAME -> parte = "Commander".equals(t.getText()) ? Parte.COMANDANTE
                        : "Main".equals(t.getText()) ? Parte.MAZZO : Parte.FUORI;
                case UNSUPPORTED_DECK_SECTION -> parte = Parte.FUORI;
                case UNKNOWN_CARD, UNSUPPORTED_CARD, UNKNOWN_TEXT -> nonRiconosciute.add(riga.trim().replaceFirst("^\\d+x?\\s+", ""));
                default -> { } // commenti e intestazioni dei siti («Creatures (30)», «Rare»…): non sono carte
            }
        }
        if (voci.isEmpty()) {
            return errore(nonRiconosciute.isEmpty()
                    ? "Negli appunti non c'è una lista di carte. Copia la lista del mazzo (una carta per riga, per esempio «1 Sol Ring») e riprova."
                    : "Forge non riconosce nessuna carta della lista. Righe non riconosciute: " + String.join(", ", nonRiconosciute.subList(0, Math.min(5, nonRiconosciute.size()))));
        }
        // Chi è il comandante
        final List<Voce> comandanti = new ArrayList<>();
        String da = "intestazione";
        for (final Voce v : voci) {
            if (v.comandante() && comandanti.size() < 2) {
                comandanti.add(v);
            }
        }
        if (comandanti.isEmpty()) {
            final Voce prima = voci.get(0);
            final Voce ultima = voci.get(voci.size() - 1);
            if (!FORMATO.isLegalCommander(prima.carta().getRules()) && voci.size() > 1
                    && FORMATO.isLegalCommander(ultima.carta().getRules())) {
                comandanti.add(ultima);
                da = "ultima";
            } else {
                comandanti.add(prima);
                da = "prima";
            }
        }
        final Deck m = new Deck(nome.isEmpty() ? "Mazzo incollato" : nome);
        final CardPool sezione = m.getOrCreate(DeckSection.Commander);
        for (final Voce v : comandanti) {
            sezione.add(v.carta(), 1);
        }
        // Le altre carte, sommate per nome (la stessa carta su due righe, o con due stampe, è una riga sola)
        final Map<String, PaperCard> stampa = new LinkedHashMap<>();
        final Map<String, Integer> quante = new LinkedHashMap<>();
        for (final Voce v : voci) {
            final int n = comandanti.contains(v) ? v.quantita() - 1 : v.quantita();
            if (n > 0) {
                stampa.putIfAbsent(v.carta().getName(), v.carta());
                quante.merge(v.carta().getName(), n, Integer::sum);
            }
        }
        for (final Map.Entry<String, Integer> e : quante.entrySet()) {
            m.getMain().add(stampa.get(e.getKey()), e.getValue());
        }
        final JsonObject r = descrivi(m);
        if (!nome.isEmpty()) {
            r.addProperty("nome", nome.length() > NOME_MAX ? nome.substring(0, NOME_MAX).trim() : nome);
        }
        r.addProperty("comandanteDa", da);
        final JsonArray nr = new JsonArray();
        nonRiconosciute.forEach(nr::add);
        r.add("nonRiconosciute", nr);
        final JsonArray fu = new JsonArray();
        fuori.forEach(fu::add);
        r.add("fuori", fu);
        System.out.println("[ponte] Lista incollata: " + conta(m) + " carte, comandante da: " + da + ", "
                + nonRiconosciute.size() + " righe non riconosciute, " + fuori.size() + " carte fuori dal mazzo");
        return new Risposta("mazzoImportato", r);
    }

    /** Null se il nome va bene come nome di mazzo e di file. */
    static String nomeValido(final String nome) {
        if (nome == null || nome.isBlank()) {
            return "Il mazzo non ha un nome";
        }
        if (nome.length() > NOME_MAX) {
            return "Nome troppo lungo (al massimo " + NOME_MAX + " caratteri)";
        }
        if (NOME_VIETATO.matcher(nome).find() || nome.startsWith(".")) {
            return "Il nome non può contenere \\ / : * ? \" < > | né iniziare con un punto";
        }
        return null;
    }

    // ---------------------------------------------------------------- aiuti

    private List<PaperCard> carte(final JsonElement nomi) {
        final List<PaperCard> l = new ArrayList<>();
        if (nomi != null && nomi.isJsonArray()) {
            for (final JsonElement e : nomi.getAsJsonArray()) {
                if (e.isJsonPrimitive()) {
                    l.add(carta(e.getAsString(), "", ""));
                } else if (e.isJsonObject()) {
                    final JsonObject o = e.getAsJsonObject();
                    l.add(carta(testo(o, "nome"), testo(o, "set"), testo(o, "numero")));
                }
            }
        }
        if (l.size() > 2) {
            throw new IllegalArgumentException("Al massimo due comandanti");
        }
        return l;
    }

    /** La stampa scelta: nome, set e numero da collezione; senza numero una del set, senza set quella di Forge. */
    private static PaperCard carta(final String nome, final String set, final String numero) {
        final CardDb db = StaticData.instance().getCommonCards();
        PaperCard c = set.isEmpty() || numero.isEmpty() ? null : db.getCard(nome, set, numero);
        if (c == null && !set.isEmpty()) {
            c = db.getCard(nome, set);
        }
        if (c == null) {
            c = db.getCard(nome);
        }
        if (c == null) {
            throw new IllegalArgumentException("Carta sconosciuta: «" + nome + "»");
        }
        return c;
    }

    private static int conta(final Deck d) {
        int n = d.getMain().countAll();
        if (d.has(DeckSection.Commander)) {
            n += d.get(DeckSection.Commander).countAll();
        }
        return n;
    }

    private static ColorSet identita(final Deck d) {
        byte colori = 0;
        if (d.has(DeckSection.Commander)) {
            for (final Map.Entry<PaperCard, Integer> e : d.get(DeckSection.Commander)) {
                colori |= e.getKey().getRules().getColorIdentity().getColor();
            }
        }
        return ColorSet.fromMask(colori);
    }

    /** Quello che di un mazzo si vede al tavolo prima di giocare (Fase 9): il comandante e i colori, non le carte. */
    static JsonObject vetrina(final Deck d) {
        final JsonObject r = new JsonObject();
        final JsonArray nomi = new JsonArray();
        for (final Map.Entry<PaperCard, Integer> e : d.get(DeckSection.Commander)) {
            nomi.add(e.getKey().getName());
            if (!r.has("comandante")) {
                r.add("comandante", MazziPrecostruiti.carta(e.getKey()));
            }
        }
        r.add("comandanti", nomi);
        r.addProperty("colori", identita(d).toString());
        return r;
    }

    /** Il problema di legalità Commander secondo Forge, in italiano; null se il mazzo è legale. */
    static String problema(final Deck d) {
        final String p = FORMATO.getDeckConformanceProblem(d);
        return p == null ? null : ProblemiMazzo.traduci(p);
    }

    /** Curva di mana (senza terre, 0-7+), quante carte per tipo e quanti simboli per colore. */
    static JsonObject statistiche(final Deck d) {
        final int[] curva = new int[8];
        final String[] tipi = {"Creature", "Instant", "Sorcery", "Artifact", "Enchantment", "Planeswalker", "Battle", "Land"};
        final int[] perTipo = new int[tipi.length];
        final int[] simboli = new int[5];
        final String wubrg = "WUBRG";
        for (final Map.Entry<PaperCard, Integer> e : d.getMain()) {
            final CardRules r = e.getKey().getRules();
            final int n = e.getValue();
            final CardType t = r.getType();
            if (!t.isLand()) {
                curva[Math.min(7, r.getManaCost().getCMC())] += n;
            }
            for (int i = 0; i < tipi.length; i++) {
                if (t.hasStringType(tipi[i])) {
                    perTipo[i] += n;
                    break; // una carta conta una volta, nel primo tipo dell'elenco (le creature artefatto sono creature)
                }
            }
            final ManaCostShard[] colori = {ManaCostShard.WHITE, ManaCostShard.BLUE, ManaCostShard.BLACK,
                    ManaCostShard.RED, ManaCostShard.GREEN};
            for (int i = 0; i < 5; i++) {
                simboli[i] += n * r.getManaCost().getShardCount(colori[i]);
            }
        }
        final JsonObject s = new JsonObject();
        final JsonArray c = new JsonArray();
        for (final int v : curva) {
            c.add(v);
        }
        s.add("curva", c);
        final JsonObject t = new JsonObject();
        for (int i = 0; i < tipi.length; i++) {
            t.addProperty(tipi[i], perTipo[i]);
        }
        s.add("tipi", t);
        final JsonObject col = new JsonObject();
        for (int i = 0; i < 5; i++) {
            col.addProperty(String.valueOf(wubrg.charAt(i)), simboli[i]);
        }
        s.add("simboli", col);
        return s;
    }

    private static Risposta errore(final String testo) {
        final JsonObject r = new JsonObject();
        r.addProperty("testo", testo);
        r.addProperty("titolo", "Mazzi");
        r.addProperty("errore", true);
        return new Risposta("messaggio", r);
    }

    private static String testo(final JsonObject d, final String chiave) {
        return d != null && d.has(chiave) && d.get(chiave).isJsonPrimitive() ? d.get(chiave).getAsString() : "";
    }
}
