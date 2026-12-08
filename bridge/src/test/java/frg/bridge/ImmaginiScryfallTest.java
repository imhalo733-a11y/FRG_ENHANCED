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
}
