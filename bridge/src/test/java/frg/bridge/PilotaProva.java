package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;

import java.util.HashMap;
import java.util.HashSet;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.ScheduledFuture;
import java.util.concurrent.TimeUnit;
import java.util.function.Consumer;

/**
 * Una persona finta per le prove del ponte: vede solo i messaggi del suo posto e risponde come farebbe un client.
 * Non è forte: gioca le carte che Forge indica come giocabili, attacca con tutto, conferma il resto.
 * È la versione in Java, ridotta, di client/script/pilota_automatico.gd.
 */
final class PilotaProva {

    /** Quanto aspetta dopo l'ultimo messaggio prima di agire: prompt, pulsanti e selezione arrivano uno per volta. */
    private static final long CALMA_MS = 15;
    /** Se un comando non ha cambiato niente (clic che Forge rifiuta) ci riprova con un'altra mossa. */
    private static final long RIPROVA_MS = 400;
    /** Dopo quanti «Auto» sullo stesso pagamento annulla, come il pilota del client. */
    private static final int AUTO_A_VUOTO = 5;

    private final Consumer<String> uscita;
    private final ScheduledExecutorService filo = Executors.newSingleThreadScheduledExecutor(r -> {
        final Thread t = new Thread(r, "pilota-prova");
        t.setDaemon(true);
        return t;
    });
    private ScheduledFuture<?> prossima;

    final Map<String, JsonObject> oggetti = new HashMap<>();
    final Map<String, Integer> perTipo = new HashMap<>();
    int io = -1;
    int carteGiocate;
    int attacchi;
    boolean fine;
    JsonObject datiFine;
    volatile boolean fermo;
    /** Passa la mano e risponde alle domande, ma non gioca carte e non attacca: il tavolo resta com'è. */
    volatile boolean passaSoltanto;

    private JsonObject pulsanti;
    private JsonObject prompt = new JsonObject();
    private JsonObject selezione;
    private JsonObject richiesta;
    private boolean inAttesa = true;
    private final Set<String> provate = new HashSet<>();
    private String pagamento = "";
    private int okInPagamento;

    PilotaProva(final Consumer<String> uscita) {
        this.uscita = uscita;
    }

    /** Un messaggio del ponte per questa persona. */
    synchronized void ricevi(final String testo) {
        final JsonObject m = JsonParser.parseString(testo).getAsJsonObject();
        final String tipo = m.get("tipo").getAsString();
        final JsonObject d = m.get("dati").isJsonObject() ? m.getAsJsonObject("dati") : new JsonObject();
        perTipo.merge(tipo, 1, Integer::sum);
        switch (tipo) {
            case "statoCompleto" -> {
                oggetti.clear();
                sostituisci(d.getAsJsonArray("oggetti"));
            }
            case "vista" -> io = d.getAsJsonArray("giocatori").get(0).getAsInt();
            case "delta" -> {
                sostituisci(d.getAsJsonArray("nuovi"));
                for (final JsonElement e : d.getAsJsonArray("modificati")) {
                    final JsonObject o = e.getAsJsonObject();
                    final JsonObject p = oggetti.computeIfAbsent(chiave(o), k -> new JsonObject());
                    o.getAsJsonObject("proprieta").entrySet().forEach(x -> p.add(x.getKey(), x.getValue()));
                }
            }
            case "pulsanti" -> {
                pulsanti = d;
                inAttesa = false;
            }
            case "prompt" -> {
                prompt = d;
                inAttesa = false;
            }
            case "selezione" -> selezione = d;
            case "attesa" -> inAttesa = true;
            case "richiesta", "assegnaDanno", "dividi" -> {
                richiesta = d.deepCopy();
                richiesta.addProperty("tipo", tipo);
            }
            case "fine" -> {
                fine = true;
                datiFine = d;
            }
            default -> { }
        }
        programma(CALMA_MS);
    }

    private void sostituisci(final JsonArray elenco) {
        for (final JsonElement e : elenco) {
            oggetti.put(chiave(e.getAsJsonObject()), e.getAsJsonObject().getAsJsonObject("proprieta").deepCopy());
        }
    }

    private static String chiave(final JsonObject o) {
        return o.get("tipo").getAsString() + ":" + o.get("id").getAsInt();
    }

    synchronized void riprendi() {
        fermo = false;
        programma(CALMA_MS);
    }

    private void programma(final long fra) {
        if (prossima != null) {
            prossima.cancel(false);
        }
        if (!fine && !filo.isShutdown()) {
            prossima = filo.schedule(this::agisci, fra, TimeUnit.MILLISECONDS);
        }
    }

    private synchronized void agisci() {
        if (fine || fermo || io < 0) {
            return;
        }
        if (richiesta != null) {
            final JsonObject r = richiesta;
            richiesta = null;
            uscita.accept(messaggio("risposta", rispondi(r)));
        } else if (!inAttesa && pulsanti != null && !pulsanti.get("giocatore").isJsonNull()
                && pulsanti.get("giocatore").getAsInt() == io) {
            final JsonObject c = decidi();
            if (c != null) {
                uscita.accept(messaggio("comando", c));
            }
        }
        programma(RIPROVA_MS);
    }

    private JsonObject decidi() {
        final JsonObject partita = partita();
        final int turno = numero(partita, "Turn");
        final String fase = testo(partita, "Phase");
        final boolean mio = numero(partita, "PlayerTurn") == io;
        final boolean pilaVuota = !partita.has("Stack") || !partita.get("Stack").isJsonArray()
                || partita.getAsJsonArray("Stack").isEmpty();
        final boolean ok = pulsanti.getAsJsonObject("ok").get("attivo").getAsBoolean();
        final boolean annulla = pulsanti.getAsJsonObject("annulla").get("attivo").getAsBoolean();
        if (!passaSoltanto && selezione != null && ok && mio && pilaVuota && fase.startsWith("MAIN")) {
            for (final JsonElement e : selezione.getAsJsonArray("agibili")) {
                final int id = e.getAsInt();
                if (provate.add(turno + ":" + id)) {
                    carteGiocate++;
                    return comando("carta", id);
                }
            }
        }
        if (!passaSoltanto && mio && fase.equals("COMBAT_DECLARE_ATTACKERS") && provate.add(turno + ":attacco")) {
            attacchi++;
            return comando("attaccaConTutti", -1);
        }
        if (!ok && selezione != null) {
            for (final JsonElement e : selezione.getAsJsonArray("carte")) {
                if (provate.add(turno + ":" + fase + ":scelta:" + e.getAsInt())) {
                    return comando("carta", e.getAsInt());
                }
            }
            for (final JsonElement e : selezione.getAsJsonArray("bersagli")) {
                final JsonObject b = e.getAsJsonObject();
                if (provate.add(turno + ":" + fase + ":bersaglio:" + b)) {
                    // «giocatore» e «pila» hanno il loro comando, tutto il resto è una carta
                    final String rif = b.get("rif").getAsString();
                    return comando(rif.equals("giocatore") || rif.equals("pila") ? rif : "carta", b.get("id").getAsInt());
                }
            }
        }
        // «Auto» che non riesce a pagare tiene acceso il pulsante: senza un limite il pilota lo preme per sempre
        // (CI del 23/12/2026: 9152 volte su Nature's Lore, la partita ferma al turno 9).
        if (ok && annulla && prompt.has("pagamento")) {
            final String quale = turno + "|" + fase + "|" + testo(prompt, "testo");
            okInPagamento = quale.equals(pagamento) ? okInPagamento + 1 : 1;
            pagamento = quale;
            if (okInPagamento > AUTO_A_VUOTO) {
                okInPagamento = 0;
                return comando("annulla", -1);
            }
        }
        return ok ? comando("ok", -1) : annulla ? comando("annulla", -1) : null;
    }

    private static JsonObject rispondi(final JsonObject r) {
        final JsonObject d = new JsonObject();
        d.add("richiesta", r.get("richiesta"));
        switch (r.get("tipo").getAsString()) {
            case "assegnaDanno" -> d.add("danni", r.get("proposta"));
            case "dividi" -> d.add("quantita", r.get("proposta"));
            default -> {
                final JsonArray opzioni = r.has("opzioni") ? r.getAsJsonArray("opzioni") : new JsonArray();
                if (opzioni.isEmpty() && "showInputDialog".equals(testo(r, "metodo"))) {
                    d.addProperty("testo", "0");
                    return d;
                }
                final int min = numero(r, "min");
                final int max = numero(r, "max");
                final JsonArray scelte = new JsonArray();
                if ("getAbilityToPlay".equals(testo(r, "metodo"))) {
                    // L'ultima voce: per una carta con metamorfosi è lanciarla a faccia in giù
                    scelte.add(opzioni.size() - 1);
                } else if (r.has("predefinite") && r.getAsJsonArray("predefinite").size() >= min
                        && r.getAsJsonArray("predefinite").size() <= max) {
                    scelte.addAll(r.getAsJsonArray("predefinite"));
                } else {
                    for (int i = 0; i < min; i++) {
                        scelte.add(i);
                    }
                }
                d.add("scelte", scelte);
            }
        }
        return d;
    }

    JsonObject partita() {
        return oggetti.entrySet().stream().filter(e -> e.getKey().startsWith("partita:")).map(Map.Entry::getValue)
                .findFirst().orElseGet(JsonObject::new);
    }

    static JsonObject comando(final String azione, final int id) {
        final JsonObject d = new JsonObject();
        d.addProperty("azione", azione);
        if (id >= 0) {
            d.addProperty("id", id);
        }
        return d;
    }

    static String messaggio(final String tipo, final JsonObject dati) {
        final JsonObject m = new JsonObject();
        m.addProperty("v", JsonRemote.VERSIONE_PROTOCOLLO);
        m.addProperty("tipo", tipo);
        m.add("dati", dati);
        return m.toString();
    }

    private static int numero(final JsonObject o, final String k) {
        return o.has(k) && !o.get(k).isJsonNull() ? o.get(k).getAsInt() : -1;
    }

    private static String testo(final JsonObject o, final String k) {
        return o.has(k) && !o.get(k).isJsonNull() ? o.get(k).getAsString() : "";
    }

    synchronized void chiudi() {
        filo.shutdownNow();
    }
}
