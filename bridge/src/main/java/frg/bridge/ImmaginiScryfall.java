package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import forge.ImageKeys;
import forge.StaticData;
import forge.card.CardEdition;
import forge.card.CardSplitType;
import forge.card.ICardFace;
import forge.deck.Deck;
import forge.deck.DeckSection;
import forge.item.PaperCard;
import forge.util.ImageUtil;

import java.util.ArrayList;
import java.util.Collection;
import java.util.Comparator;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Indirizzo dell'illustrazione di una carta su Scryfall (Issue #13, piano grafico).
 *
 * Il ponte non scarica nulla: aggiunge allo stato di una carta visibile la proprietà
 * {@code Scryfall}, il percorso con cui il client riconosce il ritaglio dell'illustrazione e
 * chiede a Scryfall l'indirizzo dell'immagine (set e numero della carta), e {@code Artista}, il nome dell'illustratore,
 * che Scryfall chiede di mostrare accanto al ritaglio. Il percorso lo calcola Forge stesso
 * ({@link ImageUtil#getScryfallDownloadUrl}), con tutti i suoi casi particolari.
 *
 * Lo stato di una carta coperta non parte mai (filtro delle informazioni nascoste),
 * quindi nemmeno il suo indirizzo. Per ora solo carte vere: pedine e facce speciali restano
 * senza illustrazione.
 */
final class ImmaginiScryfall {

    static final String PROPRIETA = "Scryfall";
    /** Nome dell'illustratore: Scryfall chiede di mostrarlo accanto al ritaglio dell'illustrazione. */
    static final String ARTISTA = "Artista";
    /** Forza e costituzione stampate, per esempio «3/3» o «2/2»: il client dice quelle di adesso solo se sono diverse. */
    static final String FORZA_STAMPATA = "ForzaStampata";
    private static final String[] NESSUNA = {"", "", ""};
    /** Chiave → {percorso, illustratore, forza stampata} ("" = nessuno). Le carte di una partita sono poche. */
    private static final Map<String, String[]> MEMORIA = new ConcurrentHashMap<>();

    private ImmaginiScryfall() { }

    /** Se le proprietà contengono l'ImageKey di una carta, aggiunge il percorso Scryfall. */
    static void aggiungi(final JsonObject proprieta) {
        final JsonElement chiave = proprieta.get("ImageKey");
        if (chiave == null || !chiave.isJsonPrimitive()) {
            return;
        }
        String[] dati = dati(chiave.getAsString());
        if (dati[0].isEmpty()) {
            dati = copiaDiCarta(chiave.getAsString(), proprieta);
        }
        if (!dati[0].isEmpty()) {
            proprieta.addProperty(PROPRIETA, dati[0]);
            if (!dati[1].isEmpty()) {
                proprieta.addProperty(ARTISTA, dati[1]);
            }
            if (!dati[2].isEmpty()) {
                proprieta.addProperty(FORZA_STAMPATA, dati[2]);
            }
        }
    }

    /** «forza/costituzione» come sono scritte sulla faccia di una carta; "" se non le ha. */
    private static String stampata(final ICardFace faccia) {
        if (faccia == null || faccia.getPower() == null || faccia.getToughness() == null) {
            return "";
        }
        return faccia.getPower() + "/" + faccia.getToughness();
    }

    /**
     * Messaggio «precarica»: i percorsi delle illustrazioni del mazzo del giocatore (comandante e
     * mazzo principale), senza doppioni e senza id di carte. Il client le scarica prima che servano.
     */
    static JsonObject delMazzo(final Deck mazzo) {
        return deiMazzi(List.of(mazzo));
    }

    /**
     * I percorsi delle carte di più mazzi (comandante e mazzo principale), senza doppioni e senza id di carte,
     * in ordine di nome della carta: dall'elenco non si capisce di quale mazzo è una carta né in che ordine
     * sta nel grimorio.
     */
    static JsonObject deiMazzi(final Collection<Deck> mazzi) {
        final List<PaperCard> carte = new ArrayList<>();
        for (final Deck mazzo : mazzi) {
            for (final DeckSection sezione : new DeckSection[]{DeckSection.Commander, DeckSection.Main}) {
                if (!mazzo.has(sezione)) {
                    continue;
                }
                for (final Map.Entry<PaperCard, Integer> e : mazzo.get(sezione)) {
                    carte.add(e.getKey());
                }
            }
        }
        carte.sort(Comparator.comparing(PaperCard::getName));
        return delleCarte(carte);
    }

    /** I percorsi di un elenco di carte, nell'ordine dato e senza doppioni; le carte senza numero si saltano. */
    static JsonObject delleCarte(final Collection<PaperCard> carte) {
        final Set<String> percorsi = new LinkedHashSet<>();
        for (final PaperCard c : carte) {
            try {
                if (c.getCollectorNumber() != null && !c.getCollectorNumber().isEmpty()) {
                    percorsi.add(ImageUtil.getScryfallDownloadUrl(c, "", null, "en", true));
                    // Carte a due facce che si girano: anche il retro, che si vede quando la carta si trasforma
                    final CardSplitType tipo = c.getRules().getSplitType();
                    if (tipo == CardSplitType.Transform || tipo == CardSplitType.Modal) {
                        percorsi.add(ImageUtil.getScryfallDownloadUrl(c, "back", null, "en", true));
                    }
                }
            } catch (final RuntimeException ignorata) {
                // senza percorso la carta si scarica quando compare, come prima
            }
        }
        final JsonArray elenco = new JsonArray();
        percorsi.forEach(elenco::add);
        final JsonObject d = new JsonObject();
        d.add("illustrazioni", elenco);
        return d;
    }

    /** Prefissi delle pedine che Forge crea come copia di una carta (CardFactory.getCloneStates). */
    private static final String[] COPIE = {"squad_", "offspring_"};

    /**
     * Prova a 4 del 13/12/2026: le copie create da Squad (Gary Clone, Wasteland Raider) avevano
     * l'illustrazione grigia. Forge dà loro la chiave «t:squad_gary_clone», che non ha una pedina su
     * Scryfall né nell'elenco del set: sono copie esatte della carta, quindi si usa l'illustrazione della
     * carta stessa, cercata per nome (e set, se c'è) fra le carte di Forge.
     */
    static String[] copiaDiCarta(final String chiaveImmagine, final JsonObject proprieta) {
        if (chiaveImmagine == null || !chiaveImmagine.startsWith(ImageKeys.TOKEN_PREFIX)) {
            return NESSUNA;
        }
        final String pedina = chiaveImmagine.substring(ImageKeys.TOKEN_PREFIX.length()).split("\\|")[0];
        boolean copia = false;
        for (final String prefisso : COPIE) {
            copia |= pedina.startsWith(prefisso);
        }
        final JsonElement nome = proprieta.get("Name");
        if (!copia || nome == null || !nome.isJsonPrimitive() || nome.getAsString().isBlank()) {
            return NESSUNA;
        }
        final JsonElement set = proprieta.get("SetCode");
        final String chiaveCopia = nome.getAsString() + "|" + (set != null && set.isJsonPrimitive() ? set.getAsString() : "");
        return MEMORIA.computeIfAbsent("copia:" + chiaveCopia, k -> calcolaCopia(chiaveCopia));
    }

    private static String[] calcolaCopia(final String nomeESet) {
        final String[] parti = nomeESet.split("\\|", -1);
        try {
            PaperCard carta = parti[1].isEmpty() ? null : StaticData.instance().getCommonCards().getCard(parti[0], parti[1]);
            if (carta == null) {
                carta = StaticData.instance().getCommonCards().getCard(parti[0]);
            }
            if (carta == null || carta.getCollectorNumber() == null || carta.getCollectorNumber().isEmpty()) {
                return NESSUNA;
            }
            final String artista = carta.getArtist() == null ? "" : carta.getArtist().trim();
            return new String[]{ImageUtil.getScryfallDownloadUrl(carta, "", null, "en", true), artista,
                    stampata(carta.getRules().getMainPart())};
        } catch (final RuntimeException e) {
            return NESSUNA;
        }
    }

    /** Percorso relativo, per esempio {@code m10/31/en?format=image&version=art_crop}; "" se non c'è. */
    static String percorso(final String chiaveImmagine) {
        return dati(chiaveImmagine)[0];
    }

    private static String[] dati(final String chiaveImmagine) {
        if (chiaveImmagine == null) {
            return NESSUNA;
        }
        if (chiaveImmagine.startsWith(ImageKeys.TOKEN_PREFIX)) {
            return MEMORIA.computeIfAbsent(chiaveImmagine, ImmaginiScryfall::calcolaPedina);
        }
        if (!chiaveImmagine.startsWith(ImageKeys.CARD_PREFIX)) {
            return NESSUNA;
        }
        return MEMORIA.computeIfAbsent(chiaveImmagine, ImmaginiScryfall::calcola);
    }

    /**
     * Pedine (prova del responsabile del 08/12/2026): la chiave di Forge è «t:nome|SET» o «t:nome|SET|numero».
     * Come fa Forge (ImageFetcher), si cerca la pedina fra quelle del set e si usa il set delle pedine di
     * Scryfall (per esempio «tcmr»). Senza numero si prende la prima stampa che ne ha uno.
     */
    static String[] calcolaPedina(final String chiaveImmagine) {
        String chiave = chiaveImmagine.substring(ImageKeys.TOKEN_PREFIX.length());
        String faccia = "";
        if (chiave.endsWith(ImageKeys.BACKFACE_POSTFIX)) {
            chiave = chiave.substring(0, chiave.length() - ImageKeys.BACKFACE_POSTFIX.length());
            faccia = "back";
        }
        final String[] parti = chiave.split("\\|");
        if (parti.length < 2) {
            return NESSUNA;
        }
        try {
            final CardEdition edizione = StaticData.instance().getEditions().get(parti[1]);
            if (edizione == null || edizione.getType() == CardEdition.Type.CUSTOM_SET
                    || edizione.getTokensCode() == null || edizione.getTokensCode().isEmpty()) {
                return NESSUNA;
            }
            String numero = parti.length > 2 ? parti[2] : "";
            String artista = "";
            for (final CardEdition.EditionEntry e : edizione.getTokens().get(parti[0])) {
                if (e.collectorNumber() == null || e.collectorNumber().isEmpty()) {
                    continue;
                }
                if (numero.isEmpty() || numero.equals(e.collectorNumber())) {
                    numero = e.collectorNumber();
                    artista = e.artistName() == null ? "" : e.artistName().trim();
                    break;
                }
            }
            if (numero.isEmpty()) {
                return NESSUNA;
            }
            final String percorso = ImageUtil.getScryfallTokenDownloadUrl(numero, edizione.getTokensCode(), "en", faccia)
                    .replace("version=normal", "version=art_crop");
            return new String[]{percorso, artista, faccia.isEmpty() ? stampataPedina(parti[0], parti[1]) : ""};
        } catch (final RuntimeException e) {
            return NESSUNA;
        }
    }

    /** La forza stampata di una pedina; "" se Forge non la conosce: l'immagine resta comunque. */
    private static String stampataPedina(final String nome, final String set) {
        try {
            return stampata(StaticData.instance().getAllTokens().getToken(nome, set).getRules().getMainPart());
        } catch (final RuntimeException e) {
            return "";
        }
    }

    private static String[] calcola(final String chiaveImmagine) {
        String chiave = chiaveImmagine;
        String faccia = "";
        if (chiave.endsWith(ImageKeys.BACKFACE_POSTFIX)) {
            chiave = chiave.substring(0, chiave.length() - ImageKeys.BACKFACE_POSTFIX.length());
            faccia = "back";
        }
        if (chiave.contains("$")) {
            return NESSUNA;
        }
        try {
            final PaperCard carta = ImageUtil.getPaperCardFromImageKey(chiave);
            if (carta == null || carta.getCollectorNumber() == null || carta.getCollectorNumber().isEmpty()) {
                return NESSUNA;
            }
            final String artista = carta.getArtist() == null ? "" : carta.getArtist().trim();
            return new String[]{ImageUtil.getScryfallDownloadUrl(carta, faccia, null, "en", true), artista,
                    stampata(faccia.isEmpty() ? carta.getRules().getMainPart() : carta.getRules().getOtherPart())};
        } catch (final RuntimeException e) {
            return NESSUNA;
        }
    }
}
