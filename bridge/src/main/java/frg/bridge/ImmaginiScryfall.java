package frg.bridge;

import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import forge.ImageKeys;
import forge.item.PaperCard;
import forge.util.ImageUtil;

import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Indirizzo dell'illustrazione di una carta su Scryfall (Issue #13, piano grafico).
 *
 * Il ponte non scarica nulla: aggiunge allo stato di una carta visibile la proprietà
 * {@code Scryfall}, il percorso che il client unisce a {@code https://api.scryfall.com/cards/}
 * per scaricare il ritaglio dell'illustrazione, e {@code Artista}, il nome dell'illustratore,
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
    private static final String[] NESSUNA = {"", ""};
    /** Chiave → {percorso, illustratore} ("" = nessuno). Le carte di una partita sono poche. */
    private static final Map<String, String[]> MEMORIA = new ConcurrentHashMap<>();

    private ImmaginiScryfall() { }

    /** Se le proprietà contengono l'ImageKey di una carta, aggiunge il percorso Scryfall. */
    static void aggiungi(final JsonObject proprieta) {
        final JsonElement chiave = proprieta.get("ImageKey");
        if (chiave == null || !chiave.isJsonPrimitive()) {
            return;
        }
        final String[] dati = dati(chiave.getAsString());
        if (!dati[0].isEmpty()) {
            proprieta.addProperty(PROPRIETA, dati[0]);
            if (!dati[1].isEmpty()) {
                proprieta.addProperty(ARTISTA, dati[1]);
            }
        }
    }

    /** Percorso relativo, per esempio {@code m10/31/en?format=image&version=art_crop}; "" se non c'è. */
    static String percorso(final String chiaveImmagine) {
        return dati(chiaveImmagine)[0];
    }

    private static String[] dati(final String chiaveImmagine) {
        if (chiaveImmagine == null || !chiaveImmagine.startsWith(ImageKeys.CARD_PREFIX)) {
            return NESSUNA;
        }
        return MEMORIA.computeIfAbsent(chiaveImmagine, ImmaginiScryfall::calcola);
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
            return new String[]{ImageUtil.getScryfallDownloadUrl(carta, faccia, null, "en", true), artista};
        } catch (final RuntimeException e) {
            return NESSUNA;
        }
    }
}
