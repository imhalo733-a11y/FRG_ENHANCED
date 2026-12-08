package frg.bridge;

import com.google.gson.JsonObject;
import com.google.gson.JsonParser;

import java.io.File;
import java.util.List;
import java.util.Random;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;

/**
 * Schermata «Nuova partita» (Fase 5, Issue #21 parte 1), lato ponte: manda al client l'elenco dei mazzi
 * e aspetta la sua scelta. Il ponte controlla la scelta: un nome che non è nell'elenco non apre niente.
 */
final class SceltaMazzi {

    /** I due mazzi della partita; null e null = i mazzi semplici della Fase 4. */
    record Scelta(String tu, String ia) { }

    static final String SEMPLICE_TU = "Rosso semplice";
    static final String SEMPLICE_IA = "Bianco semplice";

    private SceltaMazzi() { }

    /** Manda «mazzi» e aspetta «nuovaPartita». Null se il client si scollega o non sceglie in tempo. */
    static Scelta chiedi(final ServerProtocollo server, final JsonRemote remote, final File forgeDir,
                         final long attesaMax) throws InterruptedException {
        final long inizio = System.currentTimeMillis();
        final List<MazziPrecostruiti.Voce> voci = MazziPrecostruiti.elenco(forgeDir);
        System.out.println("[ponte] " + voci.size() + " mazzi Commander precostruiti letti in "
                + (System.currentTimeMillis() - inizio) + " ms; aspetto la scelta del client");
        final CompletableFuture<Scelta> scelta = new CompletableFuture<>();
        final Random caso = new Random(); // il mazzo «a caso» cambia a ogni partita, il resto della partita no
        server.suMessaggio(testo -> {
            final String errore = leggi(testo, voci, caso, scelta);
            if (errore != null) {
                System.err.println("[ponte] Scelta dei mazzi non valida: " + errore);
                final JsonObject m = new JsonObject();
                m.addProperty("testo", "Scelta non valida: " + errore);
                m.addProperty("titolo", "Nuova partita");
                m.addProperty("errore", true);
                remote.invia("messaggio", m);
            }
        });
        server.suChiusura(() -> scelta.complete(null));
        remote.invia("mazzi", MazziPrecostruiti.messaggio(voci, SEMPLICE_TU, SEMPLICE_IA));
        try {
            final Scelta s = scelta.get(attesaMax, TimeUnit.SECONDS);
            if (s == null) {
                System.err.println("[ponte] Il client si è scollegato prima di scegliere i mazzi");
            }
            return s;
        } catch (final TimeoutException e) {
            System.err.println("[ponte] Nessuna scelta dei mazzi entro " + attesaMax + " secondi");
            return null;
        } catch (final java.util.concurrent.ExecutionException e) {
            return null;
        } finally {
            server.suChiusura(() -> { });
        }
    }

    /** Legge un messaggio del client; restituisce l'errore, oppure null se la scelta è valida (o il messaggio è un altro). */
    static String leggi(final String testo, final List<MazziPrecostruiti.Voce> voci, final Random caso,
                        final CompletableFuture<Scelta> scelta) {
        final JsonObject m;
        try {
            m = JsonParser.parseString(testo).getAsJsonObject();
        } catch (final RuntimeException e) {
            return "messaggio illeggibile";
        }
        if (!m.has("v") || m.get("v").getAsInt() != JsonRemote.VERSIONE_PROTOCOLLO) {
            return "versione del protocollo " + m.get("v");
        }
        if (!"nuovaPartita".equals(m.has("tipo") ? m.get("tipo").getAsString() : "")) {
            return null; // per esempio la preferenza sulla priorità, che il client manda a partita aperta
        }
        final JsonObject d = m.has("dati") && m.get("dati").isJsonObject() ? m.getAsJsonObject("dati") : new JsonObject();
        final String formato = testo(d, "formato");
        if ("semplici".equals(formato)) {
            System.out.println("[ponte] Nuova partita: mazzi semplici");
            scelta.complete(new Scelta(null, null));
            return null;
        }
        if (!"commander".equals(formato)) {
            return "formato sconosciuto «" + formato + "»";
        }
        final String tu = testo(d, "tu");
        if (!presente(voci, tu)) {
            return "mazzo sconosciuto «" + tu + "»";
        }
        String ia = testo(d, "ia");
        if (ia.isEmpty()) {
            ia = MazziPrecostruiti.aCaso(voci, tu, caso);
            if (ia == null) {
                return "non c'è un altro mazzo per l'avversario";
            }
        } else if (!presente(voci, ia)) {
            return "mazzo sconosciuto «" + ia + "»";
        }
        System.out.println("[ponte] Nuova partita: " + tu + " contro " + ia + (testo(d, "ia").isEmpty() ? " (a caso)" : ""));
        scelta.complete(new Scelta(tu, ia));
        return null;
    }

    private static String testo(final JsonObject d, final String chiave) {
        return d.has(chiave) && d.get(chiave).isJsonPrimitive() ? d.get(chiave).getAsString() : "";
    }

    private static boolean presente(final List<MazziPrecostruiti.Voce> voci, final String nome) {
        for (final MazziPrecostruiti.Voce v : voci) {
            if (v.nome().equals(nome)) {
                return true;
            }
        }
        return false;
    }
}
