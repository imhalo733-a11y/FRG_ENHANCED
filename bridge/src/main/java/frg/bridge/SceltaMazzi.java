package frg.bridge;

import com.google.gson.JsonObject;
import com.google.gson.JsonParser;

import com.google.gson.JsonArray;
import com.google.gson.JsonElement;

import java.io.File;
import java.util.ArrayList;
import java.util.List;
import java.util.Random;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.atomic.AtomicReference;

/**
 * Schermata «Nuova partita» (Fase 5, Issue #21 parte 1), lato ponte: manda al client l'elenco dei mazzi
 * e aspetta la sua scelta. Il ponte controlla la scelta: un nome che non è nell'elenco non apre niente.
 */
final class SceltaMazzi {

    /**
     * I mazzi della partita: il tuo e uno per avversario (da 1 a 3, Fase 6), nell'ordine dei posti.
     * Null e nessun avversario = i mazzi semplici della Fase 4.
     * Con {@code tavolo} (Fase 9) si gioca con gli amici seduti a quel tavolo, e i mazzi li ha lui.
     */
    record Scelta(String tu, List<String> avversari, TavoloOnline tavolo) {
        Scelta(final String tu, final List<String> avversari) {
            this(tu, avversari, null);
        }
    }

    static final int AVVERSARI_MAX = 3;

    /** Quanto il ponte aspetta che un client scollegato torni, prima della scelta dei mazzi (Fase 7). */
    static final int RICOLLEGAMENTO_SECONDI = 20;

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
        // Editor dei mazzi (Fase 7, Issue #22): prima della partita il client può anche aprire e salvare mazzi
        final EditorMazzi editor = new EditorMazzi(EditorMazzi.archivio(), forgeDir);
        final AtomicReference<TavoloOnline> tavolo = new AtomicReference<>();
        server.suMessaggio(testo -> {
            if (online(testo, server, voci, editor, tavolo, scelta)) {
                return;
            }
            final EditorMazzi.Risposta r = editor(editor, testo);
            if (r != null) {
                remote.invia(r.tipo(), r.dati());
                return;
            }
            final String errore = leggi(testo, voci, caso, scelta, editor);
            if (errore != null) {
                System.err.println("[ponte] Scelta dei mazzi non valida: " + errore);
                final JsonObject m = new JsonObject();
                m.addProperty("testo", "Scelta non valida: " + errore);
                m.addProperty("titolo", "Nuova partita");
                m.addProperty("errore", true);
                remote.invia("messaggio", m);
            }
        });
        // Fase 9: senza chi ospita il tavolo non ha senso, gli amici lo sanno subito
        server.suChiusura(() -> chiudi(tavolo.getAndSet(null)));
        // Fase 7: il client può chiudersi e riaprirsi (per esempio tornando al menu a fine partita). Il ponte
        // aspetta un po' che torni e gli rimanda l'elenco; se non torna, si chiude.
        int collegamenti = -1;
        long sparitoDa = -1;
        final long limite = System.currentTimeMillis() + attesaMax * 1000;
        try {
            while (System.currentTimeMillis() < limite) {
                if (scelta.isDone()) {
                    final Scelta s = scelta.getNow(null);
                    tavolo.compareAndSet(s.tavolo(), null); // si gioca lì: lo chiude chi gioca la partita
                    return s;
                }
                if (server.haClient()) {
                    sparitoDa = -1;
                    if (server.collegamenti() != collegamenti) {
                        collegamenti = server.collegamenti();
                        final JsonObject elenco = MazziPrecostruiti.messaggio(voci, SEMPLICE_TU, SEMPLICE_IA);
                        elenco.add("utente", editor.elenco().get("mazzi")); // Fase 7: anche i mazzi del giocatore
                        elenco.addProperty("versione", Ponte.versione()); // Fase 9: chi entra deve avere la stessa
                        remote.invia("mazzi", elenco);
                    }
                } else if (sparitoDa < 0) {
                    sparitoDa = System.currentTimeMillis();
                } else if (System.currentTimeMillis() - sparitoDa > RICOLLEGAMENTO_SECONDI * 1000L) {
                    System.err.println("[ponte] Il client si è scollegato prima di scegliere i mazzi");
                    return null;
                }
                Thread.sleep(100);
            }
            System.err.println("[ponte] Nessuna scelta dei mazzi entro " + attesaMax + " secondi");
            return null;
        } finally {
            chiudi(tavolo.getAndSet(null));
            server.suMessaggio(m -> System.out.println("[ponte] Messaggio dal client ignorato: " + m));
        }
    }

    /**
     * I messaggi della schermata «Ospita» (Fase 9): «ospita» apre il tavolo, «tavoloChiudi» lo chiude, «tavoloInizia»
     * comincia la partita, gli altri li conosce il tavolo. Falso se il messaggio non è di questi.
     */
    private static boolean online(final String testo, final ServerProtocollo server, final List<MazziPrecostruiti.Voce> voci,
                                  final EditorMazzi editor, final AtomicReference<TavoloOnline> tavolo,
                                  final CompletableFuture<Scelta> scelta) {
        final JsonObject m;
        try {
            m = JsonParser.parseString(testo).getAsJsonObject();
        } catch (final RuntimeException e) {
            return false;
        }
        final String tipo = testo(m, "tipo");
        if (!tipo.equals("ospita") && !tipo.startsWith("tavolo")) {
            return false;
        }
        final JsonObject d = m.has("dati") && m.get("dati").isJsonObject() ? m.getAsJsonObject("dati") : new JsonObject();
        final TavoloOnline aperto = tavolo.get();
        if (tipo.equals("ospita")) {
            chiudi(aperto);
            final TavoloOnline nuovo = new TavoloOnline(server, voci, editor, Ponte.versione(), testo(d, "nome"),
                    d.has("avversari") ? intero(d.get("avversari")) : AVVERSARI_MAX);
            tavolo.set(nuovo);
            try {
                nuovo.apri();
            } catch (final InterruptedException e) {
                Thread.currentThread().interrupt();
            }
        } else if (aperto == null) {
            return true; // un clic arrivato dopo la chiusura
        } else if (tipo.equals("tavoloChiudi")) {
            tavolo.set(null);
            chiudi(aperto);
        } else if (tipo.equals("tavoloInizia")) {
            if (aperto.inizia()) {
                scelta.complete(new Scelta(null, List.of(), aperto));
            }
        } else {
            final String errore = aperto.diCasa(tipo, d);
            if (errore != null) {
                System.err.println("[ponte] Richiesta al tavolo non valida: " + errore);
            }
        }
        return true;
    }

    private static void chiudi(final TavoloOnline tavolo) {
        if (tavolo != null) {
            tavolo.close();
        }
    }

    /** La risposta dell'editor dei mazzi, o null se il messaggio non è dell'editor (o è illeggibile: ci pensa leggi). */
    static EditorMazzi.Risposta editor(final EditorMazzi editor, final String testo) {
        final JsonObject m;
        try {
            m = JsonParser.parseString(testo).getAsJsonObject();
        } catch (final RuntimeException e) {
            return null;
        }
        if (!m.has("tipo") || !m.has("v") || m.get("v").getAsInt() != JsonRemote.VERSIONE_PROTOCOLLO) {
            return null;
        }
        final JsonObject d = m.has("dati") && m.get("dati").isJsonObject() ? m.getAsJsonObject("dati") : new JsonObject();
        try {
            return editor.rispondi(m.get("tipo").getAsString(), d);
        } catch (final RuntimeException e) {
            // Un messaggio malformato dell'editor non deve fermare il ponte: lo si dice al client e basta
            System.err.println("[ponte] Richiesta dell'editor non valida: " + e);
            final JsonObject r = new JsonObject();
            r.addProperty("testo", "Richiesta non valida: " + e.getMessage());
            r.addProperty("titolo", "Mazzi");
            r.addProperty("errore", true);
            return new EditorMazzi.Risposta("messaggio", r);
        }
    }

    /** Prefisso interno del nome di un mazzo del giocatore, per distinguerlo da un precostruito con lo stesso nome. */
    static final String UTENTE = "utente:";

    static String leggi(final String testo, final List<MazziPrecostruiti.Voce> voci, final Random caso,
                        final CompletableFuture<Scelta> scelta) {
        return leggi(testo, voci, caso, scelta, null);
    }

    /** Legge un messaggio del client; restituisce l'errore, oppure null se la scelta è valida (o il messaggio è un altro). */
    static String leggi(final String testo, final List<MazziPrecostruiti.Voce> voci, final Random caso,
                        final CompletableFuture<Scelta> scelta, final EditorMazzi editor) {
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
            scelta.complete(new Scelta(null, List.of()));
            return null;
        }
        if (!"commander".equals(formato)) {
            return "formato sconosciuto «" + formato + "»";
        }
        final String nomeTu = testo(d, "tu");
        // Fase 7: il tuo mazzo può essere uno dei tuoi («origineTu»: «utente»), fatto con l'editor o con Forge
        final boolean tuoMazzo = "utente".equals(testo(d, "origineTu"));
        if (tuoMazzo) {
            if (editor == null || !editor.contiene(nomeTu)) {
                return "mazzo sconosciuto «" + nomeTu + "»";
            }
        } else if (!presente(voci, nomeTu)) {
            return "mazzo sconosciuto «" + nomeTu + "»";
        }
        final String tu = tuoMazzo ? UTENTE + nomeTu : nomeTu;
        // Fase 6: «avversari» (1-3) e «ie», un nome per posto ("" = a caso). Senza, un avversario con «ia».
        final int quanti = d.has("avversari") && d.get("avversari").isJsonPrimitive() ? intero(d.get("avversari")) : 1;
        if (quanti < 1 || quanti > AVVERSARI_MAX) {
            return "avversari da 1 a " + AVVERSARI_MAX + ", non " + quanti;
        }
        final List<String> richiesti = new ArrayList<>();
        if (d.has("ie") && d.get("ie").isJsonArray()) {
            final JsonArray ie = d.getAsJsonArray("ie");
            if (ie.size() > quanti) {
                return "più mazzi che avversari";
            }
            for (final JsonElement e : ie) {
                richiesti.add(e.isJsonPrimitive() ? e.getAsString() : "");
            }
        } else {
            richiesti.add(testo(d, "ia"));
        }
        while (richiesti.size() < quanti) {
            richiesti.add("");
        }
        final List<String> esclusi = new ArrayList<>(List.of(tu));
        for (final String nome : richiesti) {
            if (!nome.isEmpty()) {
                if (!presente(voci, nome)) {
                    return "mazzo sconosciuto «" + nome + "»";
                }
                esclusi.add(nome);
            }
        }
        // I posti «a caso»: precostruiti diversi dal tuo, da quelli scelti e fra loro
        final List<String> aCaso = new ArrayList<>();
        final List<String> avversari = new ArrayList<>();
        final List<String> postiACaso = new ArrayList<>();
        for (int i = 0; i < richiesti.size(); i++) {
            if (richiesti.get(i).isEmpty()) {
                postiACaso.add(quanti == 1 ? "IA" : "IA " + (i + 1));
            }
        }
        if (!postiACaso.isEmpty()) {
            try {
                aCaso.addAll(MazziPrecostruiti.aCasoDiversi(voci, esclusi, postiACaso.size(), caso));
            } catch (final IllegalStateException e) {
                return "non ci sono abbastanza altri mazzi per gli avversari";
            }
        }
        int k = 0;
        for (final String nome : richiesti) {
            avversari.add(nome.isEmpty() ? aCaso.get(k++) : nome);
        }
        System.out.println("[ponte] Nuova partita: " + tu + " contro " + String.join(", ", avversari)
                + (postiACaso.isEmpty() ? "" : quanti == 1 ? " (a caso)" : " (a caso: " + String.join(", ", postiACaso) + ")"));
        scelta.complete(new Scelta(tu, avversari));
        return null;
    }

    private static int intero(final JsonElement e) {
        try {
            return e.getAsInt();
        } catch (final RuntimeException x) {
            return -1;
        }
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
