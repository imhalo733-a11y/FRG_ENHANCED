package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * I messaggi del ponte al client in una riga per il registro della partita ({@link Telemetria}).
 * Di un aggiornamento («delta») tiene solo le proprietà che servono a capire un errore: zona, controllore,
 * tappata, danno, segnalini, forza e costituzione, vita, pila, turno e fase. Il resto si conta.
 */
final class Riassunto {

    private Riassunto() { }

    private static final Map<String, Set<String>> UTILI = Map.of(
            "carta", Set.of("Zone", "Controller", "Tapped", "Damage", "Counters", "Attacking", "Blocking", "Nascosta",
                    "CurrentState", "Token", "PhasedOut"),
            "statoCarta", Set.of("Name", "Power", "Toughness"),
            "giocatore", Set.of("Life", "Counters", "CommanderDamage"),
            "partita", Set.of("Turn", "Phase", "PlayerTurn", "Stack", "GameOver"),
            "pila", Set.of("Description", "SourceCard", "ActivatingPlayer"));

    /** Null se il messaggio non dice niente di utile al registro (per esempio «attesa»). */
    static String uscita(final String tipo, final JsonElement dati, final Map<Integer, String> nomi) {
        if (dati == null || !dati.isJsonObject()) {
            return tipo;
        }
        final JsonObject d = dati.getAsJsonObject();
        return switch (tipo) {
            case "attesa" -> null;
            case "delta" -> {
                final String r = delta(d, nomi);
                yield r.matches("\\d+ altri oggetti") ? null : "delta " + r;
            }
            case "statoCompleto" -> "stato completo, " + dimensione(d.get("oggetti")) + " oggetti";
            case "prompt" -> "prompt «" + taglia(testo(d.get("testo")), 160) + "»" + carta(d.get("carta"), nomi)
                    + (d.has("pagamento") && d.get("pagamento").isJsonObject() ? " pagamento " + d.get("pagamento") : "");
            case "pulsanti" -> "pulsanti OK «" + testo(d.getAsJsonObject("ok").get("testo")) + "» Annulla «"
                    + testo(d.getAsJsonObject("annulla").get("testo")) + "»";
            case "selezione" -> "selezione: " + dimensione(d.get("carte")) + " carte, giocabili " + taglia(String.valueOf(d.get("agibili")), 80);
            case "tocca" -> "tocca: Forge aspetta il giocatore";
            case "richiesta", "assegnaDanno", "dividi" -> tipo + " #" + testo(d.get("richiesta")) + " «"
                    + taglia(testo(d.get("testo")), 160) + "» " + voci(d);
            case "messaggio" -> "messaggio «" + taglia(testo(d.get("testo")), 200) + "»";
            case "precarica", "precaricaAvversari", "precaricaMazzi", "tutteLeCarte" -> tipo + " " + dimensione(d.get("illustrazioni")) + " illustrazioni";
            case "mazzi" -> "elenco dei mazzi";
            case "versioni" -> "versioni di «" + testo(d.get("nome")) + "»: " + dimensione(d.get("stampe")) + " stampe";
            case "fine" -> "fine " + d;
            default -> tipo + " " + taglia(d.toString(), 200);
        };
    }

    private static String delta(final JsonObject d, final Map<Integer, String> nomi) {
        final StringBuilder b = new StringBuilder();
        int altri = 0;
        for (final String gruppo : List.of("nuovi", "modificati")) {
            if (!d.has(gruppo) || !d.get(gruppo).isJsonArray()) {
                continue;
            }
            for (final JsonElement e : d.getAsJsonArray(gruppo)) {
                final JsonObject o = e.getAsJsonObject();
                final String tipo = testo(o.get("tipo"));
                final JsonObject p = o.has("proprieta") && o.get("proprieta").isJsonObject() ? o.getAsJsonObject("proprieta") : new JsonObject();
                final Set<String> utili = UTILI.getOrDefault(tipo, Set.of());
                final StringBuilder q = new StringBuilder();
                for (final Map.Entry<String, JsonElement> x : p.entrySet()) {
                    if (utili.contains(x.getKey())) {
                        q.append(q.length() == 0 ? "" : " ").append(x.getKey()).append('=').append(valore(x.getValue()));
                    }
                }
                if (q.length() == 0) {
                    altri++;
                    continue;
                }
                b.append(b.length() == 0 ? "" : "; ").append(gruppo.equals("nuovi") ? "+" : "").append(chi(tipo, o, nomi))
                        .append(' ').append(q);
            }
        }
        if (altri > 0) {
            b.append(b.length() == 0 ? "" : "; ").append(altri).append(" altri oggetti");
        }
        if (d.has("eventi") && d.get("eventi").isJsonArray() && !d.getAsJsonArray("eventi").isEmpty()) {
            final Map<String, Integer> conta = new LinkedHashMap<>();
            for (final JsonElement e : d.getAsJsonArray("eventi")) {
                conta.merge(testo(e.getAsJsonObject().get("tipo")).replace("GameEvent", ""), 1, Integer::sum);
            }
            b.append(" | eventi ");
            conta.forEach((k, v) -> b.append(k).append(v > 1 ? "×" + v : "").append(' '));
        }
        return taglia(b.toString().strip(), 1500);
    }

    private static String chi(final String tipo, final JsonObject o, final Map<Integer, String> nomi) {
        final int id = o.get("id").getAsInt();
        return switch (tipo) {
            case "carta" -> nomi.getOrDefault(id, "carta") + "#" + id;
            case "statoCarta" -> nomi.getOrDefault(id / 16, "carta") + "#" + id / 16 + "/stato";
            case "giocatore" -> "giocatore#" + id;
            case "pila" -> "pila#" + id;
            default -> tipo;
        };
    }

    private static String carta(final JsonElement id, final Map<Integer, String> nomi) {
        if (id == null || id.isJsonNull()) {
            return "";
        }
        return " carta " + nomi.getOrDefault(id.getAsInt(), "") + "#" + id.getAsInt();
    }

    private static String voci(final JsonObject d) {
        if (!d.has("voci") || !d.get("voci").isJsonArray()) {
            return "";
        }
        final JsonArray v = d.getAsJsonArray("voci");
        final StringBuilder b = new StringBuilder("voci: ");
        for (int i = 0; i < Math.min(6, v.size()); i++) {
            final JsonElement x = v.get(i);
            final String etichetta = x.isJsonObject() && x.getAsJsonObject().has("testo")
                    ? testo(x.getAsJsonObject().get("testo")) : x.toString();
            b.append(i == 0 ? "" : " | ").append(taglia(etichetta, 60));
        }
        if (v.size() > 6) {
            b.append(" … (").append(v.size()).append(')');
        }
        return b.toString();
    }

    private static String valore(final JsonElement v) {
        if (v.isJsonArray() && v.getAsJsonArray().size() > 8) {
            final JsonArray a = v.getAsJsonArray();
            final JsonArray primi = new JsonArray();
            for (int i = 0; i < 8; i++) {
                primi.add(a.get(i));
            }
            return primi.toString().replace("]", ",…(" + a.size() + ")]");
        }
        return taglia(v.isJsonPrimitive() ? v.getAsString() : v.toString(), 80);
    }

    private static int dimensione(final JsonElement e) {
        return e != null && e.isJsonArray() ? e.getAsJsonArray().size() : 0;
    }

    static String testo(final JsonElement e) {
        return e == null || e.isJsonNull() ? "" : e.isJsonPrimitive() ? e.getAsString() : e.toString();
    }

    static String taglia(final String s, final int max) {
        final String t = s.replace('\n', ' ');
        return t.length() <= max ? t : t.substring(0, max) + "…";
    }
}
