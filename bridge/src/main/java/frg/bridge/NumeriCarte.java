package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import com.google.gson.JsonPrimitive;
import forge.trackable.TrackableProperty;
import forge.trackable.TrackableTypes;
import forge.trackable.TrackableTypes.TrackableType;

import java.util.ArrayList;
import java.util.Collection;
import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Random;
import java.util.Set;
import java.util.TreeSet;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * I numeri con cui un client conosce le carte, in una partita fra più persone (Fase 9, Issue #132).
 *
 * Forge numera le carte nell'ordine della lista del mazzo, e il grimorio parte come elenco di quei numeri nell'ordine
 * vero. Con un mazzo conosciuto (i precostruiti) un client modificato leggerebbe la prossima carta di tutti, e
 * seguirebbe una carta coperta da una zona all'altra. Qui ogni client riceve numeri suoi:
 *
 * - le carte che non può vedere nel grimorio e nella mano di un giocatore formano un <b>mucchio</b>: i loro numeri
 *   dicono solo quante sono, e nell'elenco stanno sempre in ordine crescente, qualunque sia l'ordine vero;
 * - quando una carta lascia il mucchio prende a caso uno dei numeri del mucchio, scambiandolo con la carta che lo
 *   aveva. Il client vede «la 41 è passata dalla mano alla pila» e può animarla, ma prima non poteva sapere quale fosse;
 * - fuori dai mucchi una carta tiene il suo numero, anche cambiando zona: lì la si segue anche al tavolo vero.
 *
 * Il comandante fa eccezione: tiene sempre il suo numero, perché tutti sanno chi è e i danni si contano su di lui.
 *
 * Lavora sul messaggio già pronto, subito prima di spedirlo, e all'inverso su quello che arriva: tutto il resto del
 * ponte, registro compreso, usa i numeri di Forge.
 */
final class NumeriCarte {

    /** Dove il client crede che sia una carta. {@code mucchio} null = la si può seguire. */
    record Posto(int id, int proprietario, String mucchio, boolean vista, boolean comandante) { }

    /** «Nome (123)»: così Forge scrive una carta nei testi. */
    private static final Pattern NUMERO_NEL_TESTO = Pattern.compile("(?<=\\S \\()(\\d{1,9})(?=\\))");
    private static final Set<String> UNA_CARTA = Set.of("carta", "fonte", "attaccante");
    private static final Set<String> PIU_CARTE = Set.of("carte", "agibili", "coinvolte");

    private final Random caso;
    /** Numero di Forge → numero per il client, e ritorno. */
    private final Map<Integer, Integer> perClient = new HashMap<>();
    private final Map<Integer, Integer> perForge = new HashMap<>();
    private final Map<Integer, String> mucchi = new HashMap<>();
    private final Set<Integer> comandanti = new java.util.HashSet<>();

    /** @param caso fra persone vere un {@link java.security.SecureRandom}: chi indovina il caso rifà i numeri */
    NumeriCarte(final Random caso) {
        this.caso = caso;
    }

    /** Il client sta per ricevere lo stato completo e dimentica tutto. */
    synchronized void ricomincia() {
        perClient.clear();
        perForge.clear();
        mucchi.clear();
        comandanti.clear();
    }

    /** Prima di mandare delle carte: dove stanno adesso per questo client. */
    synchronized void aggiorna(final Collection<Posto> posti) {
        final Map<Integer, List<Integer>> nuoveCoperte = new HashMap<>();
        for (final Posto p : posti) {
            if (p.comandante()) {
                comandanti.add(p.id());
            }
            if (!perClient.containsKey(p.id())) {
                assegna(p.id(), p.id());
                if (!p.vista() && !comandanti.contains(p.id())) {
                    nuoveCoperte.computeIfAbsent(p.proprietario(), k -> new ArrayList<>()).add(p.id());
                }
                if (p.mucchio() != null) {
                    mucchi.put(p.id(), p.mucchio());
                }
            }
        }
        // Le carte coperte appena nate si mescolano fra loro: il numero di Forge direbbe subito quali sono in mano
        for (final List<Integer> coperte : nuoveCoperte.values()) {
            final List<Integer> numeri = new ArrayList<>(coperte);
            Collections.shuffle(numeri, caso);
            for (int i = 0; i < coperte.size(); i++) {
                assegna(coperte.get(i), numeri.get(i));
            }
        }
        for (final Posto p : posti) {
            final String prima = mucchi.get(p.id());
            if (prima != null && !prima.equals(p.mucchio())) {
                scambiaConUnaACaso(p.id(), prima);
            }
            if (p.mucchio() == null) {
                mucchi.remove(p.id());
            } else {
                mucchi.put(p.id(), p.mucchio());
            }
        }
    }

    private void scambiaConUnaACaso(final int id, final String mucchio) {
        if (comandanti.contains(id)) {
            return;
        }
        final List<Integer> compagne = new ArrayList<>();
        for (final Map.Entry<Integer, String> e : mucchi.entrySet()) {
            if (e.getValue().equals(mucchio) && !comandanti.contains(e.getKey())) {
                compagne.add(e.getKey());
            }
        }
        final int altra = compagne.get(caso.nextInt(compagne.size())); // c'è almeno la carta stessa
        final int mio = perClient.get(id);
        assegna(id, perClient.get(altra));
        assegna(altra, mio);
    }

    private void assegna(final int forge, final int client) {
        perClient.put(forge, client);
        perForge.put(client, forge);
    }

    synchronized int perClient(final int forge) {
        return perClient.getOrDefault(forge, forge);
    }

    synchronized int perForge(final int client) {
        return perForge.getOrDefault(client, client);
    }

    // ------------------------------------------------------------------------------------ messaggi in uscita

    /** Una copia dei dati di un messaggio con i numeri di questo client. */
    synchronized JsonElement inUscita(final JsonElement dati) {
        return traduci(dati);
    }

    private JsonElement traduci(final JsonElement e) {
        if (e == null || e.isJsonNull()) {
            return e;
        }
        if (e.isJsonArray()) {
            final JsonArray r = new JsonArray();
            e.getAsJsonArray().forEach(x -> r.add(traduci(x)));
            return r;
        }
        if (e.isJsonPrimitive()) {
            return e.getAsJsonPrimitive().isString() ? new JsonPrimitive(testo(e.getAsString())) : e;
        }
        final JsonObject o = e.getAsJsonObject();
        if (o.has("proprieta") && o.has("tipo") && o.has("id")) {
            return oggetto(o);
        }
        final boolean riferimento = o.has("rif") && o.get("rif").isJsonPrimitive() && o.has("id");
        final JsonObject r = new JsonObject();
        for (final Map.Entry<String, JsonElement> x : o.entrySet()) {
            final String k = x.getKey();
            final JsonElement v = x.getValue();
            if (riferimento && k.equals("id")) {
                r.add(k, numero(o.get("rif").getAsString(), v));
            } else if (UNA_CARTA.contains(k) && eNumero(v)) {
                r.add(k, numero("carta", v));
            } else if (PIU_CARTE.contains(k) && v.isJsonArray()) {
                r.add(k, elenco(v.getAsJsonArray()));
            } else if (k.startsWith("carta:")) {
                r.add("carta:" + perClient(Integer.parseInt(k.substring(6))), traduci(v));
            } else {
                r.add(k, traduci(v));
            }
        }
        return r;
    }

    private JsonObject oggetto(final JsonObject o) {
        final String tipo = o.get("tipo").getAsString();
        final JsonObject r = new JsonObject();
        r.addProperty("tipo", tipo);
        r.add("id", numero(tipo, o.get("id")));
        final JsonObject p = new JsonObject();
        for (final Map.Entry<String, JsonElement> x : o.getAsJsonObject("proprieta").entrySet()) {
            p.add(x.getKey(), proprieta(x.getKey(), x.getValue()));
        }
        r.add("proprieta", p);
        return r;
    }

    private static final Map<String, TrackableType<?>> TIPI = new HashMap<>();
    static {
        for (final TrackableProperty t : TrackableProperty.values()) {
            TIPI.put(t.name(), t.getType());
        }
    }

    private JsonElement proprieta(final String nome, final JsonElement v) {
        final TrackableType<?> tipo = TIPI.get(nome); // null per quelle aggiunte dal ponte («Nascosta», «Scryfall»)
        if (tipo == TrackableTypes.CardViewType) {
            return eNumero(v) ? numero("carta", v) : v;
        }
        if (tipo == TrackableTypes.CardViewCollectionType) {
            return v.isJsonArray() ? elenco(v.getAsJsonArray()) : v;
        }
        if (tipo == TrackableTypes.CombatViewType) {
            return combattimento(v);
        }
        if (nome.equals("CommanderCast") || nome.equals("CommanderDamage")) {
            if (!v.isJsonObject()) {
                return v;
            }
            final JsonObject r = new JsonObject();
            v.getAsJsonObject().entrySet().forEach(x -> r.add(String.valueOf(perClient(Integer.parseInt(x.getKey()))), x.getValue()));
            return r;
        }
        return traduci(v);
    }

    private JsonElement combattimento(final JsonElement v) {
        if (!v.isJsonArray()) {
            return v;
        }
        final JsonArray r = new JsonArray();
        for (final JsonElement b : v.getAsJsonArray()) {
            final JsonObject n = new JsonObject();
            for (final Map.Entry<String, JsonElement> x : b.getAsJsonObject().entrySet()) {
                n.add(x.getKey(), x.getValue().isJsonArray() ? elenco(x.getValue().getAsJsonArray()) : traduci(x.getValue()));
            }
            r.add(n);
        }
        return r;
    }

    /** Un elenco di carte: ognuna al suo posto, tranne quelle nei mucchi, sempre in ordine crescente. */
    private JsonArray elenco(final JsonArray carte) {
        final TreeSet<Integer> coperte = new TreeSet<>();
        for (final JsonElement c : carte) {
            if (eNumero(c) && mucchi.containsKey(c.getAsInt())) {
                coperte.add(perClient(c.getAsInt()));
            }
        }
        final JsonArray r = new JsonArray();
        for (final JsonElement c : carte) {
            if (eNumero(c) && mucchi.containsKey(c.getAsInt()) && !coperte.isEmpty()) {
                r.add(coperte.pollFirst());
            } else {
                r.add(eNumero(c) ? numero("carta", c) : traduci(c));
            }
        }
        return r;
    }

    private JsonElement numero(final String tipo, final JsonElement id) {
        return switch (tipo) {
            case "carta" -> new JsonPrimitive(perClient(id.getAsInt()));
            case "statoCarta" -> new JsonPrimitive(perClient(Math.floorDiv(id.getAsInt(), 16)) * 16 + Math.floorMod(id.getAsInt(), 16));
            default -> id;
        };
    }

    private String testo(final String s) {
        if (s.indexOf('(') < 0) {
            return s;
        }
        final Matcher m = NUMERO_NEL_TESTO.matcher(s);
        return m.replaceAll(x -> String.valueOf(perClient(Integer.parseInt(x.group(1)))));
    }

    private static boolean eNumero(final JsonElement e) {
        return e != null && e.isJsonPrimitive() && e.getAsJsonPrimitive().isNumber();
    }

    // ------------------------------------------------------------------------------------ messaggi in arrivo

    /** Un messaggio del client con i numeri di Forge: clic su una carta e «controllo» del registro. */
    synchronized String inArrivo(final String messaggio) {
        final JsonObject m = JsonParser.parseString(messaggio).getAsJsonObject();
        if (!m.has("dati") || !m.get("dati").isJsonObject()) {
            return messaggio;
        }
        final JsonObject d = m.getAsJsonObject("dati");
        final String tipo = m.has("tipo") ? m.get("tipo").getAsString() : "";
        if (tipo.equals("comando") && d.has("azione") && d.get("azione").getAsString().equals("carta") && eNumero(d.get("id"))) {
            d.addProperty("id", perForge(d.get("id").getAsInt()));
        } else if (tipo.equals("controllo")) {
            if (d.has("zone") && d.get("zone").isJsonObject()) {
                final JsonObject zone = new JsonObject();
                d.getAsJsonObject("zone").entrySet()
                        .forEach(z -> zone.add(String.valueOf(perForge(Integer.parseInt(z.getKey()))), z.getValue()));
                d.add("zone", zone);
            }
            if (d.has("pila") && d.get("pila").isJsonArray()) {
                final JsonArray pila = new JsonArray();
                d.getAsJsonArray("pila").forEach(c -> pila.add(eNumero(c) ? new JsonPrimitive(perForge(c.getAsInt())) : c));
                d.add("pila", pila);
            }
            if (d.has("campo") && d.get("campo").isJsonArray()) {
                for (final JsonElement riga : d.getAsJsonArray("campo")) {
                    final JsonArray r = riga.getAsJsonArray();
                    r.set(0, new JsonPrimitive(perForge(r.get(0).getAsInt())));
                }
            }
        } else {
            return messaggio;
        }
        return m.toString();
    }
}
