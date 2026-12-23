package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonObject;
import forge.StaticData;
import forge.card.CardEdition;
import forge.card.CardRules;
import forge.card.ColorSet;
import forge.deck.Deck;
import forge.deck.DeckSection;
import forge.deck.io.DeckSerializer;
import forge.game.keyword.Keyword;
import forge.game.keyword.KeywordInterface;
import forge.item.PaperCard;
import forge.util.ImageUtil;

import java.io.File;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.Random;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Fase 5, schermata «Nuova partita» (Issue #21, parte 1): l'elenco dei mazzi Commander precostruiti
 * inclusi in Forge, con quello che serve al client per mostrarli (set, anno, colori, comandante).
 *
 * Il nome di un mazzo è il nome del suo file senza «.dck», lo stesso che accetta --mazzo-umano.
 */
final class MazziPrecostruiti {

    static final String CARTELLA = "forge-gui/res/quest/commanderprecons";
    /** «Arm for Battle [CMR] [2020]»: titolo, codice del set, anno. */
    private static final Pattern NOME = Pattern.compile("^(.*?)\\s*\\[([A-Za-z0-9]+)\\]\\s*\\[(\\d{4})\\]\\s*$");

    /** Un mazzo dell'elenco. */
    record Voce(String nome, String titolo, String set, String nomeSet, int anno, String colori,
                List<String> comandanti, int carte, JsonObject comandante) { }

    private MazziPrecostruiti() { }

    /** Tutti i mazzi leggibili, dal più recente; quelli senza comandante non ci sono. */
    static List<Voce> elenco(final File forgeDir) {
        final File[] file = new File(forgeDir, CARTELLA).listFiles((d, n) -> n.endsWith(".dck"));
        final List<Voce> voci = new ArrayList<>();
        if (file == null) {
            return voci;
        }
        for (final File f : file) {
            final Voce v = voce(f);
            if (v != null) {
                voci.add(v);
            }
        }
        voci.sort(Comparator.comparingInt(Voce::anno).reversed().thenComparing(Voce::titolo, String.CASE_INSENSITIVE_ORDER));
        return voci;
    }

    static Voce voce(final File f) {
        final String nome = f.getName().substring(0, f.getName().length() - ".dck".length());
        final Deck d;
        try {
            d = DeckSerializer.fromFile(f);
        } catch (final RuntimeException e) {
            return null;
        }
        if (d == null || !d.has(DeckSection.Commander) || d.get(DeckSection.Commander).isEmpty()) {
            return null;
        }
        String titolo = nome.trim();
        String set = "";
        int anno = 0;
        final Matcher m = NOME.matcher(nome);
        if (m.matches()) {
            titolo = m.group(1);
            set = m.group(2).toUpperCase();
            anno = Integer.parseInt(m.group(3));
        }
        final List<String> comandanti = new ArrayList<>();
        byte colori = 0;
        PaperCard primo = null;
        for (final Map.Entry<PaperCard, Integer> e : d.get(DeckSection.Commander)) {
            comandanti.add(e.getKey().getName());
            colori |= e.getKey().getRules().getColorIdentity().getColor();
            if (primo == null) {
                primo = e.getKey();
            }
        }
        int carte = 0;
        for (final DeckSection s : new DeckSection[]{DeckSection.Commander, DeckSection.Main}) {
            if (d.has(s)) {
                carte += d.get(s).countAll();
            }
        }
        return new Voce(nome, titolo, set, nomeSet(set), anno, ColorSet.fromMask(colori).toString(),
                comandanti, carte, carta(primo));
    }

    /** Il nome del set in chiaro («Commander Legends»), se Forge lo conosce. */
    private static String nomeSet(final String codice) {
        if (codice.isEmpty()) {
            return "";
        }
        final CardEdition e = StaticData.instance().getEditions().get(codice);
        return e == null ? "" : e.getName();
    }

    /** Il comandante con le stesse chiavi dello stato carta, così il client lo disegna come le altre carte. */
    static JsonObject carta(final PaperCard c) {
        final JsonObject o = new JsonObject();
        final CardRules r = c.getRules();
        o.addProperty("Name", c.getName());
        o.addProperty("ManaCost", r.getManaCost().toString());
        o.addProperty("Type", r.getType().toString());
        o.addProperty("Colors", r.getColor().toString());
        // Nei file di Forge gli a capo del testo sono scritti «\n»
        o.addProperty("OracleText", r.getOracleText().replace("\\n", "\n"));
        if (r.getType().isCreature()) {
            o.addProperty("Power", r.getPower());
            o.addProperty("Toughness", r.getToughness());
        }
        final JsonArray parole = paroleChiave(r);
        if (!parole.isEmpty()) {
            o.add("Keywords", parole);
        }
        try {
            if (c.getCollectorNumber() != null && !c.getCollectorNumber().isEmpty()) {
                o.addProperty(ImmaginiScryfall.PROPRIETA, ImageUtil.getScryfallDownloadUrl(c, "", null, "en", true));
                if (c.getArtist() != null && !c.getArtist().isBlank()) {
                    o.addProperty(ImmaginiScryfall.ARTISTA, c.getArtist().trim());
                }
            }
        } catch (final RuntimeException e) {
            // senza illustrazione il client disegna la cornice da sola
        }
        return o;
    }

    /**
     * Le parole chiave stampate sulla faccia principale con la spiegazione di Forge, con le stesse chiavi dello stato
     * carta in partita ({@code title}, {@code reminderText}). Quelle che Forge non spiega restano fuori.
     */
    static JsonArray paroleChiave(final CardRules r) {
        final JsonArray a = new JsonArray();
        if (r.getMainPart().getKeywords() == null) {
            return a;
        }
        for (final String k : r.getMainPart().getKeywords()) {
            try {
                final KeywordInterface parola = Keyword.getInstance(k);
                final String spiegazione = parola.getKeyword() == Keyword.UNDEFINED ? "" : parola.getReminderText();
                if (!spiegazione.isBlank()) {
                    final JsonObject o = new JsonObject();
                    o.addProperty("title", parola.getTitle());
                    o.addProperty("reminderText", spiegazione);
                    a.add(o);
                }
            } catch (final RuntimeException e) {
                // una parola che Forge sa leggere solo in partita: la carta si vede lo stesso, senza quella spiegazione
            }
        }
        return a;
    }

    /** Dati del messaggio «mazzi»: i precostruiti e la coppia di mazzi semplici della Fase 4. */
    static JsonObject messaggio(final List<Voce> voci, final String semplicePerTe, final String sempliceIa) {
        final JsonArray commander = new JsonArray();
        for (final Voce v : voci) {
            final JsonObject o = new JsonObject();
            o.addProperty("nome", v.nome());
            o.addProperty("titolo", v.titolo());
            o.addProperty("set", v.set());
            o.addProperty("nomeSet", v.nomeSet());
            o.addProperty("anno", v.anno());
            o.addProperty("colori", v.colori());
            final JsonArray c = new JsonArray();
            v.comandanti().forEach(c::add);
            o.add("comandanti", c);
            o.addProperty("carte", v.carte());
            o.add("comandante", v.comandante());
            commander.add(o);
        }
        final JsonObject semplici = new JsonObject();
        semplici.addProperty("tu", semplicePerTe);
        semplici.addProperty("ia", sempliceIa);
        final JsonObject d = new JsonObject();
        d.add("commander", commander);
        d.add("semplici", semplici);
        return d;
    }

    /** Un mazzo a caso diverso da quello scelto (null se non ce ne sono altri). */
    /** {@code quanti} mazzi diversi fra loro e da quelli {@code esclusi}, a caso (Fase 6: avversari di una partita a 4). */
    static List<String> aCasoDiversi(final List<Voce> voci, final java.util.Collection<String> esclusi, final int quanti,
                                     final Random caso) {
        final List<String> altri = new ArrayList<>();
        for (final Voce v : voci) {
            if (!esclusi.contains(v.nome())) {
                altri.add(v.nome());
            }
        }
        if (altri.size() < quanti) {
            throw new IllegalStateException("Mazzi precostruiti insufficienti: " + altri.size() + " per " + quanti);
        }
        final List<String> scelti = new ArrayList<>();
        for (int i = 0; i < quanti; i++) {
            scelti.add(altri.remove(caso.nextInt(altri.size())));
        }
        return scelti;
    }

    static String aCaso(final List<Voce> voci, final String escluso, final Random caso) {
        final List<String> altri = new ArrayList<>();
        for (final Voce v : voci) {
            if (!v.nome().equals(escluso)) {
                altri.add(v.nome());
            }
        }
        return altri.isEmpty() ? null : altri.get(caso.nextInt(altri.size()));
    }
}
