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
 * per scaricare il ritaglio dell'illustrazione. Il percorso lo calcola Forge stesso
 * ({@link ImageUtil#getScryfallDownloadUrl}), con tutti i suoi casi particolari.
 *
 * Lo stato di una carta coperta non parte mai (filtro delle informazioni nascoste),
 * quindi nemmeno il suo indirizzo. Per ora solo carte vere: pedine e facce speciali restano
 * senza illustrazione.
 */
final class ImmaginiScryfall {

    static final String PROPRIETA = "Scryfall";
    /** Chiave → percorso ("" = nessuna illustrazione). Le carte di una partita sono poche. */
    private static final Map<String, String> MEMORIA = new ConcurrentHashMap<>();

    private ImmaginiScryfall() { }

    /** Se le proprietà contengono l'ImageKey di una carta, aggiunge il percorso Scryfall. */
    static void aggiungi(final JsonObject proprieta) {
        final JsonElement chiave = proprieta.get("ImageKey");
        if (chiave == null || !chiave.isJsonPrimitive()) {
            return;
        }
        final String percorso = percorso(chiave.getAsString());
        if (!percorso.isEmpty()) {
            proprieta.addProperty(PROPRIETA, percorso);
        }
    }

    /** Percorso relativo, per esempio {@code m10/31/en?format=image&version=art_crop}; "" se non c'è. */
    static String percorso(final String chiaveImmagine) {
        if (chiaveImmagine == null || !chiaveImmagine.startsWith(ImageKeys.CARD_PREFIX)) {
            return "";
        }
        return MEMORIA.computeIfAbsent(chiaveImmagine, ImmaginiScryfall::calcola);
    }

    private static String calcola(final String chiaveImmagine) {
        String chiave = chiaveImmagine;
        String faccia = "";
        if (chiave.endsWith(ImageKeys.BACKFACE_POSTFIX)) {
            chiave = chiave.substring(0, chiave.length() - ImageKeys.BACKFACE_POSTFIX.length());
            faccia = "back";
        }
        if (chiave.contains("$")) {
            return "";
        }
        try {
            final PaperCard carta = ImageUtil.getPaperCardFromImageKey(chiave);
            if (carta == null || carta.getCollectorNumber() == null || carta.getCollectorNumber().isEmpty()) {
                return "";
            }
            return ImageUtil.getScryfallDownloadUrl(carta, faccia, null, "en", true);
        } catch (final RuntimeException e) {
            return "";
        }
    }
}
