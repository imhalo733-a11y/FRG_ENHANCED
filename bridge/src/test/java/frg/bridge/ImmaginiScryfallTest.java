package frg.bridge;

import forge.StaticData;
import forge.card.CardEdition;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** Pedine (prova del 08/12/2026): anche le pedine hanno l'illustrazione di Scryfall. */
class ImmaginiScryfallTest {

    @BeforeAll
    static void prepara() {
        Ponte.preparaForge();
    }

    @Test
    void pedinaConESenzaNumero() {
        final CardEdition cmr = StaticData.instance().getEditions().get("CMR");
        String nome = null;
        String numero = null;
        for (final var e : cmr.getTokens().entries()) {
            if (e.getValue().collectorNumber() != null && !e.getValue().collectorNumber().isEmpty()) {
                nome = e.getKey();
                numero = e.getValue().collectorNumber();
                break;
            }
        }
        assertTrue(nome != null, "il set CMR di Forge ha pedine con numero");
        final String atteso = cmr.getTokensCode() + "/" + numero + "/en?format=image&version=art_crop";
        assertEquals(atteso, ImmaginiScryfall.calcolaPedina("t:" + nome + "|CMR")[0]);
        assertEquals(atteso, ImmaginiScryfall.calcolaPedina("t:" + nome + "|CMR|" + numero)[0]);
        // Stessa forma che il client accetta (Illustrazioni.valido)
        assertTrue(atteso.matches("^[a-z0-9]+/[^/?#\\s]+/en\\?format=image&version=art_crop(&face=(front|back))?$"), atteso);
        // Senza set, o con un set sconosciuto: nessuna immagine, nessun errore
        assertEquals("", ImmaginiScryfall.calcolaPedina("t:" + nome)[0]);
        assertEquals("", ImmaginiScryfall.calcolaPedina("t:" + nome + "|ZZZ9")[0]);
    }

    /** Prova a 4 del 13/12/2026: le copie di Squad hanno la chiave «t:squad_…» e prendono l'illustrazione della carta. */
    @Test
    void copieDiSquadConLIllustrazioneDellaCarta() {
        final com.google.gson.JsonObject stato = new com.google.gson.JsonObject();
        stato.addProperty("Name", "Gary Clone");
        stato.addProperty("SetCode", "PIP");
        stato.addProperty("ImageKey", "t:squad_gary_clone");
        ImmaginiScryfall.aggiungi(stato);
        final String percorso = stato.get(ImmaginiScryfall.PROPRIETA).getAsString();
        assertTrue(percorso.startsWith("pip/"), percorso);
        assertTrue(percorso.matches("^[a-z0-9]+/[^/?#\\s]+/en\\?format=image&version=art_crop(&face=(front|back))?$"), percorso);
        assertTrue(stato.has(ImmaginiScryfall.ARTISTA));
        // Senza set si cerca solo per nome; una pedina vera che Scryfall non ha resta senza immagine
        final com.google.gson.JsonObject senzaSet = new com.google.gson.JsonObject();
        senzaSet.addProperty("Name", "Wasteland Raider");
        senzaSet.addProperty("ImageKey", "t:squad_wasteland_raider");
        ImmaginiScryfall.aggiungi(senzaSet);
        assertTrue(senzaSet.has(ImmaginiScryfall.PROPRIETA));
        final com.google.gson.JsonObject altra = new com.google.gson.JsonObject();
        altra.addProperty("Name", "Gary Clone");
        altra.addProperty("ImageKey", "t:qualcosa_gary_clone");
        ImmaginiScryfall.aggiungi(altra);
        assertTrue(!altra.has(ImmaginiScryfall.PROPRIETA));
    }

    @Test
    void illustrazioniDelMazzoDaPreparare() {
        final com.google.gson.JsonArray elenco = ImmaginiScryfall.delMazzo(Ponte.caricaMazzo("Arm for Battle [CMR] [2020]"))
                .getAsJsonArray("illustrazioni");
        assertTrue(elenco.size() > 50, "percorsi: " + elenco.size());
        for (final var e : elenco) {
            assertTrue(e.getAsString().matches("^[a-z0-9]+/[^/?#\\s]+/en\\?format=image&version=art_crop(&face=(front|back))?$"), e.getAsString());
        }
        // Il comandante c'è, ed è lo stesso percorso che ha la carta in partita
        final String wyleth = MazziPrecostruiti.carta(Ponte.caricaMazzo("Arm for Battle [CMR] [2020]")
                .get(forge.deck.DeckSection.Commander).get(0)).get(ImmaginiScryfall.PROPRIETA).getAsString();
        assertTrue(elenco.toString().contains(wyleth), wyleth);
    }

    private static String stampata(final String nome) {
        final com.google.gson.JsonObject stato = new com.google.gson.JsonObject();
        stato.addProperty("ImageKey", forge.StaticData.instance().getCommonCards().getCard(nome).getImageKey(false));
        ImmaginiScryfall.aggiungi(stato);
        assertTrue(stato.has(ImmaginiScryfall.PROPRIETA), nome);
        return stato.has(ImmaginiScryfall.FORZA_STAMPATA) ? stato.get(ImmaginiScryfall.FORZA_STAMPATA).getAsString() : null;
    }

    /** La carta ingrandita dice la forza di adesso solo se è diversa da quella stampata (25/12/2026). */
    @Test
    void forzaStampata() {
        assertEquals("3/3", stampata("Rapacious Dragon"));
        assertEquals("*/1+*", stampata("Tarmogoyf"));
        assertEquals(null, stampata("Sol Ring"));
    }
}
