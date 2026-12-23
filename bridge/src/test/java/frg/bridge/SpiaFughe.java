package frg.bridge;

import com.google.common.eventbus.Subscribe;
import com.google.gson.Gson;
import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import forge.deck.CardPool;
import forge.deck.Deck;
import forge.deck.DeckSection;
import forge.game.Game;
import forge.game.card.Card;
import forge.game.event.GameEventCardChangeZone;
import forge.game.player.Player;
import forge.game.zone.ZoneType;
import forge.item.PaperCard;
import forge.util.Localizer;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.function.BiConsumer;
import java.util.function.Supplier;

/**
 * Controlla ogni messaggio che esce verso una persona contro la partita vera di Forge, non contro quello che il
 * ponte dichiara: dentro il testo non deve comparire il nome di nessuna carta degli altri che questa persona non
 * abbia già potuto vedere. Guarda il testo intero, quindi vale per lo stato, gli eventi, il registro di Forge, i
 * prompt e le richieste, anche per messaggi che oggi nessuno immagina.
 *
 * I nomi che stanno anche nel mazzo di chi guarda, o nel testo di una sua carta, non dicono niente e non contano.
 */
final class SpiaFughe {

    private static final Gson GSON = new com.google.gson.GsonBuilder().serializeNulls().create();

    private final Supplier<Game> partita;
    /** L'id di chi riceve i messaggi, -1 finché la partita non è aperta. */
    private final Supplier<Integer> io;
    /** Nomi delle carte degli altri, scritti come nel JSON, che questa persona non conosce ancora. */
    private final Map<String, String> segreti = new HashMap<>();
    /** Le carte che all'ultimo sguardo stavano a faccia in giù sul campo o sulla pila, per numero di Forge. */
    private final Set<Integer> coperte = new HashSet<>();
    /** La partita di cui la spia segue i cambi di zona. */
    private Game seguita;
    final List<String> fughe = new ArrayList<>();
    int messaggi;
    int carteViste;

    SpiaFughe(final Supplier<Game> partita, final Supplier<Integer> io, final Deck mio, final List<Deck> altri) {
        this.partita = partita;
        this.io = io;
        final Set<String> miei = new HashSet<>();
        final StringBuilder testi = new StringBuilder();
        for (final PaperCard c : carte(mio)) {
            miei.addAll(nomi(c));
            testi.append(c.getRules().getOracleText()).append('\n');
        }
        for (final Deck d : altri) {
            for (final PaperCard c : carte(d)) {
                for (final String n : nomi(c)) {
                    if (!miei.contains(n) && testi.indexOf(n) < 0 && !c.getRules().getType().isBasicLand()) {
                        final String json = GSON.toJson(n);
                        segreti.put(json.substring(1, json.length() - 1), n);
                    }
                }
            }
        }
    }

    int quantiSegreti() {
        return segreti.size();
    }

    /** Questa persona non deve ancora conoscere questa carta. */
    synchronized boolean segreta(final String nome) {
        return segreti.containsValue(nome);
    }

    private static List<PaperCard> carte(final Deck d) {
        final List<PaperCard> r = new ArrayList<>();
        for (final DeckSection s : List.of(DeckSection.Commander, DeckSection.Main)) {
            final CardPool p = d.get(s);
            if (p != null) {
                r.addAll(p.toFlatList());
            }
        }
        return r;
    }

    private static Set<String> nomi(final PaperCard c) {
        final Set<String> r = new HashSet<>();
        c.getRules().getAllFaces().forEach(f -> r.add(f.getName()));
        return r;
    }

    /** Da chiamare con il testo esatto del messaggio, sul thread che lo manda. */
    synchronized void controlla(final String messaggio) {
        messaggi++;
        aggiornaNoti();
        final JsonObject m = JsonParser.parseString(messaggio).getAsJsonObject();
        controllaProprieta(m);
        guardaMostrate(m);
        for (final Map.Entry<String, String> s : segreti.entrySet()) {
            final int i = nominata(messaggio, s.getKey());
            if (i >= 0 && fughe.size() < 20) {
                fughe.add("«" + s.getValue() + "» in: " + messaggio.substring(0, Math.min(60, messaggio.length())) + " … "
                        + messaggio.substring(Math.max(0, i - 160), Math.min(messaggio.length(), i + 100)));
            }
        }
    }

    /**
     * Un istantaneo o una stregoneria manifestati non si possono girare: chi ci prova li mostra a tutti e restano coperti
     * (regola 701.40g, SetStateEffect di Forge). Vale solo per quella domanda di Forge, e solo per una carta che adesso è
     * davvero così sul campo. Vista il 23/12/2026: Nature's Lore, manifestata.
     */
    private void guardaMostrate(final JsonObject m) {
        if (!m.get("tipo").getAsString().equals("richiesta")) {
            return;
        }
        final JsonObject d = m.getAsJsonObject("dati");
        if (!d.has("testo") || !d.has("opzioni") || d.get("testo").isJsonNull() || !d.get("testo").getAsString()
                .startsWith(Localizer.getInstance().getMessage("lblFaceDownCardCantTurnFaceUp"))) {
            return;
        }
        final Set<String> mostrate = new HashSet<>();
        d.getAsJsonArray("opzioni").forEach(o -> mostrate.add(o.getAsJsonObject().get("testo").getAsString()));
        perOgniCarta(partita.get(), (c, z) -> {
            if (z == ZoneType.Battlefield && c.isFaceDown() && c.getPaperCard() != null
                    && !c.getRules().getType().isPermanent() && mostrate.contains(c.getPaperCard().getName())) {
                impara(c);
            }
        });
    }

    /** Dove il messaggio nomina quella carta, a parola intera: «Hex» non è nominata da «Hexproof». */
    private static int nominata(final String messaggio, final String nome) {
        int i = messaggio.indexOf(nome);
        while (i >= 0) {
            final int dopo = i + nome.length();
            if ((i == 0 || !Character.isLetter(messaggio.charAt(i - 1)))
                    && (dopo == messaggio.length() || !Character.isLetter(messaggio.charAt(dopo)))) {
                return i;
            }
            i = messaggio.indexOf(nome, i + 1);
        }
        return -1;
    }

    /** Le proprietà che un messaggio non deve avere: testi interni di Forge, e quello che riguarda solo gli altri. */
    private void controllaProprieta(final JsonObject m) {
        if (!m.get("dati").isJsonObject()) {
            return;
        }
        final JsonObject d = m.getAsJsonObject("dati");
        for (final String elenco : List.of("oggetti", "nuovi", "modificati")) {
            if (!d.has(elenco)) {
                continue;
            }
            for (final JsonElement e : d.getAsJsonArray(elenco)) {
                final JsonObject o = e.getAsJsonObject();
                final JsonObject p = o.getAsJsonObject("proprieta");
                final Set<String> chiavi = p.keySet();
                if (p.has("Nascosta") && !p.get("Zone").getAsString().equals("Exile") && chiavi.size() > 4) {
                    fughe.add("una carta coperta si distingue dalle altre: " + p);
                }
                if (p.has("Library")) {
                    controllaGrimorio(p.getAsJsonArray("Library"));
                }
                final boolean altro = o.get("tipo").getAsString().equals("giocatore") && o.get("id").getAsInt() != io.get();
                for (final String k : List.of("Remembered", "PaperCardBackup", "Dependencies", "HasAvailableActions", "Flashback")) {
                    if (chiavi.contains(k) && (altro || !k.equals("HasAvailableActions") && !k.equals("Flashback"))) {
                        fughe.add("proprietà " + k + " di " + o.get("tipo").getAsString() + " " + o.get("id"));
                    }
                }
            }
        }
    }

    /** I numeri di un grimorio coperto sono sempre in ordine crescente: l'ordine vero non deve uscire. */
    private void controllaGrimorio(final JsonArray numeri) {
        int fuoriPosto = 0;
        for (int i = 1; i < numeri.size(); i++) {
            fuoriPosto += numeri.get(i).getAsInt() < numeri.get(i - 1).getAsInt() ? 1 : 0;
        }
        if (fuoriPosto > 8) { // le poche carte che si possono guardare stanno al loro posto vero
            fughe.add("il grimorio arriva nel suo ordine: " + numeri);
        }
    }

    /** Le carte che adesso questa persona può guardare, per le regole: scoperte in una zona pubblica, o fatte vedere a lei. */
    private void aggiornaNoti() {
        final Game g = partita.get();
        if (g == null || io.get() < 0) {
            return;
        }
        if (g != seguita) {
            seguita = g;
            g.subscribeToEvents(this);
        }
        perOgniCarta(g, this::guarda);
    }

    private static void perOgniCarta(final Game g, final BiConsumer<Card, ZoneType> cosa) {
        for (final Player p : g.getRegisteredPlayers()) {
            for (final ZoneType z : ZoneType.values()) {
                if (p.getZone(z) != null) {
                    for (final Card c : p.getZone(z).getCards(false)) {
                        cosa.accept(c, z);
                    }
                }
            }
        }
        for (final Card c : g.getStackZone().getCards(false)) {
            cosa.accept(c, ZoneType.Stack);
        }
    }

    /**
     * Una carta coperta può entrare in campo e uscirne prima del messaggio dopo: per questa regola la spia guarda a ogni
     * cambio di zona, che Forge annuncia sul suo thread prima di mostrare la carta. Qui non impara altro: una carta
     * esiliata coperta in questo istante è ancora scoperta, Forge la gira subito dopo, e nessuno l'ha vista.
     */
    @Subscribe
    public synchronized void cambioZona(final GameEventCardChangeZone e) {
        perOgniCarta(seguita, this::seguiCoperta);
    }

    /**
     * Una carta a faccia in giù che lascia il campo, o la pila senza entrare in campo, si rivela a tutti anche se finisce
     * in una zona nascosta (regola 708.9, GameAction.changeZone). Vale solo se la spia l'ha vista coperta lì: una carta
     * coperta in esilio, o mai stata in campo, resta un segreto.
     * Vista il 23/12/2026: Chromeshell Crab, coperta sul campo, tornata in mano.
     */
    private void seguiCoperta(final Card c, final ZoneType z) {
        if (c.isFaceDown() && (z == ZoneType.Battlefield || z == ZoneType.Stack)) {
            coperte.add(c.getId());
        } else if (coperte.remove(c.getId()) && z != ZoneType.Battlefield) {
            impara(c);
        }
    }

    private void guarda(final Card c, final ZoneType z) {
        seguiCoperta(c, z);
        final Game g = partita.get();
        final Player chi = g.getRegisteredPlayers().stream().filter(p -> p.getId() == io.get()).findFirst().orElse(null);
        // Quando qualcuno perde, le carte a faccia in giù sul campo si rivelano a tutti (regola 708.9). Forge rivela anche
        // quelle esiliate a faccia in giù (Game.onPlayerLost): di chi esce, o di tutti se la partita a due è finita.
        // Vista il 23/12/2026: Ransom Note, esiliata coperta, mostrata quando il suo proprietario è arrivato a 0 vite
        final boolean qualcunoHaPerso = g.getRegisteredPlayers().stream().anyMatch(p -> p.getOutcome() != null);
        final boolean rivelata = z == ZoneType.Battlefield && qualcunoHaPerso
                || z == ZoneType.Exile && (g.getRegisteredPlayers().size() == 2 ? qualcunoHaPerso : c.getOwner().getOutcome() != null);
        final boolean scoperta = !z.isHidden() && (!c.isFaceDown() || rivelata);
        // Chi controlla una carta a faccia in giù sul campo o in pila la può guardare, anche se è di un altro (regola 708.5).
        // Vista il 23/12/2026: Beast Whisperer, manifestata dal grimorio altrui con Thieving Amalgam
        final boolean suaCoperta = chi != null && c.isFaceDown() && (z == ZoneType.Battlefield || z == ZoneType.Stack)
                && c.getController() == chi;
        if (scoperta || suaCoperta || chi != null && c.mayPlayerLook(chi)) {
            impara(c);
        }
    }

    /** Da adesso questa persona conosce la carta: nominarla non è più una fuga. */
    private void impara(final Card c) {
        boolean nuova = false;
        for (final PaperCard pc : c.getPaperCard() instanceof PaperCard x ? List.of(x) : List.<PaperCard>of()) {
            for (final String n : nomi(pc)) {
                nuova |= segreti.values().remove(n);
            }
            // Una carta scoperta può nominarne un'altra («Compagno: …»)
            final String testo = pc.getRules().getOracleText();
            segreti.values().removeIf(testo::contains);
        }
        if (nuova) {
            carteViste++;
        }
    }
}
