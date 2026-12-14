package frg.bridge;

import com.google.gson.JsonObject;
import forge.ai.ComputerUtilMana;
import forge.card.MagicColor;
import forge.game.Game;
import forge.game.card.Card;
import forge.game.player.Player;
import forge.game.player.PlayerView;
import forge.game.spellability.SpellAbility;
import forge.game.trigger.WrappedAbility;
import forge.game.zone.ZoneType;
import forge.util.Localizer;

import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Quanto mana puoi ancora pagare quando Forge ti chiede di scegliere X (prova a 4 del 13/12/2026, Leyline Tyrant:
 * «paga quanto {R} vuoi»). Forge propone sempre i numeri da 0 in su, anche quelli che non puoi pagare: scegliendone
 * uno troppo grande la finestra di pagamento resta aperta con «Auto» spento e l'unica via è «Annulla», che fa
 * perdere l'effetto. Qui il ponte calcola il massimo con lo stesso pianificatore di pagamento che Forge usa per
 * accendere «Auto» (ComputerUtilMana.determineLeftoverMana, che conta anche il mana già in riserva).
 *
 * Il calcolo si fa solo se il titolo è quello dell'annuncio di Forge (PlayerControllerHuman.announceRequirements,
 * «lblChooseAnnounceForCard»): per un numero qualunque («scegli un numero») il mana non c'entra.
 */
final class ManaPerX {

    private static final String SEGNO1 = "\u0001UNO\u0001";
    private static final String SEGNO2 = "\u0001DUE\u0001";

    private ManaPerX() {
    }

    /** Il testo di Forge «Scegli {0} per {1}» come espressione regolare, nella lingua in uso. */
    static Pattern titoloAnnuncio() {
        final String modello = Localizer.getInstance().getMessage("lblChooseAnnounceForCard", SEGNO1, SEGNO2);
        final int a = modello.indexOf(SEGNO1);
        final int b = modello.indexOf(SEGNO2);
        if (a < 0 || b < a) {
            return null;
        }
        return Pattern.compile("^" + Pattern.quote(modello.substring(0, a)) + "(.+?)"
                + Pattern.quote(modello.substring(a + SEGNO1.length(), b)) + "(.+)"
                + Pattern.quote(modello.substring(b + SEGNO2.length())) + "$", Pattern.DOTALL);
    }

    /** Che cosa si annuncia («X», «any amount of red mana to pay»...), o null se il titolo non è un annuncio. */
    static String annuncio(final String titolo) {
        final Matcher m = annuncioCompleto(titolo);
        return m == null ? null : m.group(1);
    }

    /** Il nome della carta dell'annuncio («Magmaquake» in «Scegli X per Magmaquake»), o null. */
    static String cartaDellAnnuncio(final String titolo) {
        final Matcher m = annuncioCompleto(titolo);
        return m == null ? null : m.group(2).strip();
    }

    private static Matcher annuncioCompleto(final String titolo) {
        final Pattern p = titoloAnnuncio();
        if (p == null || titolo == null) {
            return null;
        }
        final Matcher m = p.matcher(titolo.strip());
        return m.matches() ? m : null;
    }

    /** La lettera del colore di XColor («R», «Red»...), o "" se manca o se i colori sono più d'uno. */
    static String colore(final String xColor) {
        if (xColor == null || xColor.isBlank()) {
            return "";
        }
        final String nome = xColor.strip();
        if (nome.equalsIgnoreCase("C") || nome.equalsIgnoreCase("colorless")) {
            return "C";
        }
        final byte b = MagicColor.fromName(nome);
        return Integer.bitCount(b & 0xFF) == 1 ? MagicColor.toShortString(b) : "";
    }

    /**
     * Le informazioni per il client: «colore» (lettera o ""), «puoi» (quanto ancora puoi pagare, riserva compresa),
     * «riserva» (quanto ne hai già in riserva) ed «effetto» (che cosa fa X, se Forge lo dice). Null se non c'entra.
     */
    static JsonObject calcola(final Game partita, final PlayerView io, final String titolo) {
        final String annuncio = annuncio(titolo);
        if (partita == null || io == null || annuncio == null) {
            return null;
        }
        final Player chi = partita.getPlayer(io);
        if (chi == null) {
            return null;
        }
        final SpellAbility daAbilita = abilitaConX(partita.getStack().getResolvingAbility(), annuncio);
        if (daAbilita == null && "X".equals(annuncio)) {
            final SpellAbility magia = magiaInLancio(chi, cartaDellAnnuncio(titolo));
            if (magia != null) {
                return calcolaMagia(chi, magia);
            }
        }
        return calcola(chi, daAbilita, annuncio);
    }

    /**
     * La magia con X che stai lanciando (prova a 4 del 13/12/2026, Magmaquake {X}{R}{R}: «al massimo 11», ma il
     * pagamento non riusciva). Quando Forge chiede X per una magia (PlaySpellAbility.announceValuesLikeX) la carta
     * è già nella zona Pila (moveToStack viene prima) ma non è ancora un oggetto della pila: si cerca lì, per nome.
     */
    static SpellAbility magiaInLancio(final Player chi, final String nomeCarta) {
        if (nomeCarta == null) {
            return null;
        }
        for (final Card c : chi.getGame().getStackZone().getCards()) {
            if (chi.getGame().getStack().getSpellMatchingHost(c) != null
                    || !(nomeCarta.equals(c.getTranslatedName()) || nomeCarta.equals(c.getName()))) {
                continue;
            }
            for (final SpellAbility sa : c.getSpells()) {
                if (sa.getPayCosts() != null && sa.getPayCosts().hasXInAnyCostPart()) {
                    return sa;
                }
            }
        }
        return null;
    }

    /**
     * Il massimo X di una magia che stai lanciando: lo stesso pianificatore di «Auto» (determineLeftoverMana), ma con
     * il costo vero della magia. Così conta la parte fissa ({R}{R} di Magmaquake), toglie il mana vincolato che per
     * questa magia non vale (Haven of the Spirit Dragon: solo per i draghi) e tiene conto delle X doppie ({X}{X}).
     * «puoi» qui è il massimo di X, non il mana; «fisso» è la parte del costo senza X, da pagare comunque.
     */
    static JsonObject calcolaMagia(final Player chi, final SpellAbility magia) {
        // Su una copia con te come chi lancia: il calcolo di prova cambia X e nella copia non tocca la magia vera
        final SpellAbility prova = magia.copy(chi);
        prova.setXManaCostPaid(null);
        final int massimo = ComputerUtilMana.determineLeftoverMana(prova, chi, false);
        final JsonObject dati = new JsonObject();
        dati.addProperty("colore", "");
        dati.addProperty("puoi", massimo);
        dati.addProperty("riserva", chi.getManaPool().totalMana());
        dati.addProperty("effetto", "");
        dati.addProperty("fisso", parteFissa(magia));
        return dati;
    }

    /** Il costo in mana senza le X («{R}{R}» per {X}{R}{R}), o "" se non c'è altro. */
    static String parteFissa(final SpellAbility magia) {
        final forge.game.cost.CostPartMana parte = magia.getPayCosts().getCostMana();
        if (parte == null) {
            return "";
        }
        final String fisso = parte.getMana().toString().replace("{X}", "").strip();
        return fisso.equals("{0}") || fisso.equals("no cost") ? "" : fisso;
    }

    /** Come sopra, con il giocatore e l'abilità che annuncia X (null se Forge non la dice: X di una magia). */
    static JsonObject calcola(final Player chi, final SpellAbility sa, final String annuncio) {
        if (sa == null && !"X".equals(annuncio)) {
            return null;
        }
        final String colore = sa == null ? "" : colore(sa.getParam("XColor"));
        Card fonte = sa == null ? null : sa.getHostCard();
        if (fonte == null) {
            // Una carta qualunque fuori dal campo: una fonte di mana in campo non pagherebbe «per sé stessa»
            // e il conto verrebbe uno in meno
            for (final ZoneType zona : List.of(ZoneType.Command, ZoneType.Hand, ZoneType.Library, ZoneType.Graveyard)) {
                if (fonte == null && !chi.getCardsIn(zona).isEmpty()) {
                    fonte = chi.getCardsIn(zona).getFirst();
                }
            }
            if (fonte == null) {
                return null;
            }
        }
        final SpellAbility vuota = new SpellAbility.EmptySa(fonte, chi);
        final int puoi = colore.isEmpty() ? ComputerUtilMana.determineLeftoverMana(vuota, chi, true)
                : ComputerUtilMana.determineLeftoverMana(vuota, chi, colore, true);
        final int riserva = colore.isEmpty() ? chi.getManaPool().totalMana()
                : chi.getManaPool().getAmountOfColor(MagicColor.fromName(colore));
        final JsonObject dati = new JsonObject();
        dati.addProperty("colore", colore);
        dati.addProperty("puoi", puoi);
        dati.addProperty("riserva", riserva);
        final String effetto = sa == null ? "" : effetto(sa);
        dati.addProperty("effetto", effetto);
        return dati;
    }

    /** Fra l'abilità che si sta risolvendo (aperta se è un'innescata) e le sue sotto-abilità, quella che annuncia X. */
    static SpellAbility abilitaConX(final SpellAbility inRisoluzione, final String annuncio) {
        SpellAbility sa = inRisoluzione instanceof WrappedAbility w ? w.getWrappedAbility() : inRisoluzione;
        while (sa != null) {
            if (sa.hasParam("XColor") || sa.hasParam("XAnnounceTitle")) {
                if (annuncio.equals(sa.getParamOrDefault("XAnnounceTitle", "X"))) {
                    return sa;
                }
            }
            sa = sa.getSubAbility();
        }
        return null;
    }

    /** Che cosa ottieni con X: il testo dell'innescata «quando lo fai» o la descrizione dell'abilità. */
    private static String effetto(final SpellAbility sa) {
        String testo = sa.getParamOrDefault("TriggerDescription", "");
        if (testo.isBlank()) {
            testo = sa.getDescription() == null ? "" : sa.getDescription();
        }
        final Card c = sa.getHostCard();
        return c == null ? testo.strip() : testo.replace("CARDNAME", c.getName()).strip();
    }
}
