package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import org.java_websocket.client.WebSocketClient;
import org.java_websocket.handshake.ServerHandshake;

import java.net.URI;
import java.util.HashMap;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;

/**
 * Client di prova a riga di comando (Fase 2): si collega al ponte, stampa una riga leggibile
 * per ogni cambiamento importante e controlla che il ponte non mandi informazioni nascoste.
 *
 * Uso: ClientProva [ws://127.0.0.1:8765]
 */
public final class ClientProva extends WebSocketClient {

    /** Riepilogo della partita ricevuta, per i test. */
    public static final class Riepilogo {
        public int messaggi;
        /** Byte ricevuti in tutto e il messaggio più grande (Fase 6: peso della partita a 4). */
        public long byteTotali;
        public int byteMassimo;
        /** Giocatori della partita (Fase 6). */
        public int giocatori;
        public int buchiNellaNumerazione;
        public final Map<String, Integer> perTipo = new TreeMap<>();
        public boolean statoCompletoRicevuto;
        public boolean fineRicevuta;
        public boolean finita;
        public String vincitore;
        public int ultimoTurno;
        public final Map<Integer, Integer> vite = new HashMap<>();
        public int fughe;
        public int carteNascosteRicevute;
        public int carteInCampoConNome;
        /** Stati di carta con l'indirizzo dell'illustrazione su Scryfall, e quelli con un indirizzo malformato. */
        public int illustrazioni;
        public int illustrazioniNonValide;
        public int illustratori;
        public String primaIllustrazioneNonValida;
        public String primaFuga;
        public String erroreFormato;
        /** Carte la cui zona non coincide con gli elenchi del loro giocatore, a fine partita. */
        public int discordanzeZone = -1;
    }

    private static final Set<String> ZONE_NASCOSTE = Set.of("Hand", "Library");

    private final Riepilogo r = new Riepilogo();
    private final boolean stampa;
    private final CountDownLatch finito = new CountDownLatch(1);
    private final Map<Integer, String> zonaCarta = new HashMap<>();
    private final Map<Integer, String> nomeGiocatore = new HashMap<>();
    /** Zona di ogni carta secondo gli elenchi dei giocatori (Hand, Library, Battlefield...). */
    private final Map<Integer, String> zonaDaGiocatore = new HashMap<>();
    private static final Set<String> ELENCHI_ZONA = Set.of("Hand", "Library", "Battlefield", "Graveyard", "Exile", "Command");
    private int ultimoNumero;

    public ClientProva(final URI uri, final boolean stampa) {
        super(uri);
        this.stampa = stampa;
    }

    public static void main(final String[] args) throws Exception {
        final URI uri = URI.create(args.length > 0 ? args[0] : "ws://127.0.0.1:8765");
        final ClientProva c = new ClientProva(uri, true);
        c.connectBlocking(30, TimeUnit.SECONDS);
        c.attendiFine(3600);
        System.out.println();
        System.out.print(c.resoconto());
        final Riepilogo r = c.getRiepilogo();
        c.close();
        System.exit(r.finita && r.fughe == 0 && r.erroreFormato == null ? 0 : 1);
    }

    /**
     * Le righe finali della prova. Con lo stesso lucchetto di {@link #gestisci}: dopo «fine» il ponte manda ancora
     * messaggi e un tipo mai visto, aggiunto mentre si stampa {@code perTipo}, dava una ConcurrentModificationException.
     */
    synchronized String resoconto() {
        final StringBuilder s = new StringBuilder();
        s.append("Messaggi ricevuti: " + r.messaggi + " " + r.perTipo + ", " + r.byteTotali / 1024 + " KB in tutto, il più grande "
                + r.byteMassimo / 1024 + " KB, giocatori " + r.giocatori + "\n");
        s.append("Partita finita: " + r.finita + ", vincitore: " + r.vincitore + ", turno " + r.ultimoTurno + "\n");
        s.append("Carte coperte ricevute senza dati: " + r.carteNascosteRicevute + ", carte scoperte ricevute con il nome: " + r.carteInCampoConNome + "\n");
        s.append("Illustrazioni: " + r.illustrazioni + " indirizzi, " + r.illustrazioniNonValide + " malformati"
                + (r.primaIllustrazioneNonValida == null ? "" : " (primo: " + r.primaIllustrazioneNonValida + ")") + "\n");
        s.append("Informazioni nascoste ricevute: " + r.fughe + (r.primaFuga == null ? "" : " (prima: " + r.primaFuga + ")") + "\n");
        if (r.erroreFormato != null) {
            s.append("Errore nei messaggi: " + r.erroreFormato + "\n");
        }
        return s.toString();
    }

    public boolean attendiFine(final long secondi) throws InterruptedException {
        return finito.await(secondi, TimeUnit.SECONDS);
    }

    public Riepilogo getRiepilogo() {
        return r;
    }

    @Override
    public void onOpen(final ServerHandshake handshake) {
        scrivi("Collegato al ponte " + getURI());
    }

    @Override
    public void onMessage(final String testo) {
        registra(testo);
        final int peso = testo.getBytes(java.nio.charset.StandardCharsets.UTF_8).length;
        synchronized (this) {
            r.byteTotali += peso;
            r.byteMassimo = Math.max(r.byteMassimo, peso);
        }
        try {
            gestisci(JsonParser.parseString(testo).getAsJsonObject());
        } catch (final RuntimeException e) {
            if (r.erroreFormato == null) {
                // Dove si è fermato (prima riga del ponte nello stack), perché il messaggio da solo non lo dice
                final String dove = java.util.Arrays.stream(e.getStackTrace())
                        .filter(f -> f.getClassName().startsWith("frg.")).findFirst()
                        .map(f -> f.getMethodName() + ":" + f.getLineNumber()).orElse("?");
                r.erroreFormato = e + " (" + dove + ") in: " + testo.substring(0, Math.min(300, testo.length()));
            }
        }
    }

    private synchronized void gestisci(final JsonObject m) {
        if (m.get("v").getAsInt() != JsonRemote.VERSIONE_PROTOCOLLO) {
            throw new IllegalStateException("Versione del protocollo sconosciuta: " + m.get("v"));
        }
        final int n = m.get("n").getAsInt();
        if (ultimoNumero != 0 && n != ultimoNumero + 1) {
            r.buchiNellaNumerazione++;
        }
        ultimoNumero = n;
        r.messaggi++;
        final String tipo = m.get("tipo").getAsString();
        r.perTipo.merge(tipo, 1, Integer::sum);
        final JsonObject dati = m.getAsJsonObject("dati");
        switch (tipo) {
            case "statoCompleto" -> {
                r.statoCompletoRicevuto = true;
                zonaCarta.clear();
                oggetti(dati.getAsJsonArray("oggetti"));
                scrivi("Stato completo: " + dati.getAsJsonArray("oggetti").size() + " oggetti");
            }
            case "vista" -> scrivi("Giocatori controllati da questo client: " + dati.get("giocatori") + " (vuoto = spettatore)");
            case "delta" -> {
                oggetti(dati.getAsJsonArray("nuovi"));
                oggetti(dati.getAsJsonArray("modificati"));
            }
            case "fine" -> {
                int discordanze = 0;
                for (final Map.Entry<Integer, String> z : zonaCarta.entrySet()) {
                    final String daGiocatore = zonaDaGiocatore.get(z.getKey());
                    if (daGiocatore != null && !daGiocatore.equals(z.getValue())) {
                        discordanze++;
                    }
                }
                r.discordanzeZone = discordanze;
                r.fineRicevuta = true;
                r.finita = dati.has("finita") && dati.get("finita").getAsBoolean();
                r.vincitore = dati.has("vincitore") && !dati.get("vincitore").isJsonNull() ? dati.get("vincitore").getAsString() : null;
                scrivi("FINE: vince " + r.vincitore + " al turno " + r.ultimoTurno);
                finito.countDown();
            }
            default -> { }
        }
    }

    private void oggetti(final JsonArray oggetti) {
        for (final JsonElement e : oggetti) {
            final JsonObject o = e.getAsJsonObject();
            final String tipo = o.get("tipo").getAsString();
            final int id = o.get("id").getAsInt();
            final JsonObject p = o.getAsJsonObject("proprieta");
            switch (tipo) {
                case "partita" -> {
                    if (intero(p, "Turn") != null) {
                        r.ultimoTurno = intero(p, "Turn");
                        scrivi("--- Turno " + r.ultimoTurno + " ---");
                    }
                    if (p.has("Phase") && !p.get("Phase").isJsonNull()) {
                        scrivi("Fase: " + p.get("Phase").getAsString());
                    }
                }
                case "giocatore" -> {
                    if (testo(p, "Name") != null) {
                        nomeGiocatore.put(id, testo(p, "Name"));
                        r.giocatori = nomeGiocatore.size();
                    }
                    for (final String elenco : ELENCHI_ZONA) {
                        if (p.has(elenco) && p.get(elenco).isJsonArray()) {
                            for (final JsonElement c : p.getAsJsonArray(elenco)) {
                                if (!c.isJsonNull()) {
                                    zonaDaGiocatore.put(c.getAsInt(), elenco);
                                }
                            }
                        }
                    }
                    if (intero(p, "Life") != null) {
                        r.vite.put(id, intero(p, "Life"));
                        scrivi("Vita di " + nomeGiocatore.getOrDefault(id, "giocatore " + id) + ": " + intero(p, "Life"));
                    }
                }
                case "carta" -> {
                    if (p.has("Zone") && !p.get("Zone").isJsonNull()) {
                        zonaCarta.put(id, p.get("Zone").getAsString());
                    }
                    final boolean nascosta = ZONE_NASCOSTE.contains(zonaCarta.get(id));
                    if (p.has("Nascosta")) {
                        r.carteNascosteRicevute++;
                    }
                    if (nascosta && (testo(p, "Name") != null || testo(p, "OracleName") != null)) {
                        fuga("carta " + id + " in " + zonaCarta.get(id) + " con il nome");
                    } else if (testo(p, "Name") != null && zonaCarta.get(id) != null) {
                        r.carteInCampoConNome++;
                        scrivi(zonaCarta.get(id) + ": " + testo(p, "Name") + " (" + id + ")");
                    }
                }
                case "statoCarta" -> {
                    final int idCarta = Math.floorDiv(id, 16);
                    if (ZONE_NASCOSTE.contains(zonaCarta.get(idCarta))) {
                        fuga("stato della carta " + idCarta + " in " + zonaCarta.get(idCarta));
                    }
                    if (testo(p, "Scryfall") != null) {
                        final String percorso = testo(p, "Scryfall");
                        if (PERCORSO_SCRYFALL.matcher(percorso).matches()) {
                            r.illustrazioni++;
                            if (testo(p, "Artista") != null && !testo(p, "Artista").isBlank()) {
                                r.illustratori++;
                            }
                        } else {
                            r.illustrazioniNonValide++;
                            if (r.primaIllustrazioneNonValida == null) {
                                r.primaIllustrazioneNonValida = percorso;
                            }
                        }
                    }
                }
                default -> { }
            }
        }
    }

    /** Forma del percorso Scryfall che il client unisce a https://api.scryfall.com/cards/. */
    private static final java.util.regex.Pattern PERCORSO_SCRYFALL = java.util.regex.Pattern.compile(
            "[a-z0-9]+/[^/?#\\s]+/en\\?format=image&version=art_crop(&face=(front|back))?");

    /** Con -Dfrg.registro=percorso salva ogni messaggio ricevuto, uno per riga (utile per studiare il protocollo). */
    private static final String REGISTRO = System.getProperty("frg.registro");

    private static synchronized void registra(final String testo) {
        if (REGISTRO == null || REGISTRO.isBlank()) {
            return; // la CI passa la proprietà vuota: nessun registro
        }
        try {
            java.nio.file.Files.writeString(java.nio.file.Path.of(REGISTRO), testo + System.lineSeparator(),
                    java.nio.charset.StandardCharsets.UTF_8, java.nio.file.StandardOpenOption.CREATE, java.nio.file.StandardOpenOption.APPEND);
        } catch (final java.io.IOException e) {
            System.err.println("Registro non scrivibile: " + e);
        }
    }

    private void fuga(final String descrizione) {
        r.fughe++;
        if (r.primaFuga == null) {
            r.primaFuga = descrizione;
        }
    }

    private void scrivi(final String riga) {
        if (stampa) {
            System.out.println(riga);
        }
    }

    @Override
    public void onClose(final int code, final String reason, final boolean remote) {
        finito.countDown();
    }

    @Override
    public void onError(final Exception ex) {
        if (r.erroreFormato == null) {
            r.erroreFormato = "Errore di connessione: " + ex;
        }
    }

    /** Il testo di una proprietà, o null se manca o è nulla: il ponte manda anche i valori nulli di Forge
     *  (per esempio il nome di una carta girata a faccia in giù) e getAsString() su un nullo lancia un'eccezione. */
    private static Integer intero(final JsonObject p, final String chiave) {
        final JsonElement v = p.get(chiave);
        return v == null || v.isJsonNull() ? null : v.getAsInt();
    }

    private static String testo(final JsonObject p, final String chiave) {
        final JsonElement v = p.get(chiave);
        return v == null || v.isJsonNull() ? null : v.getAsString();
    }
}
