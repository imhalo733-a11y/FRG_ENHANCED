package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import org.java_websocket.client.WebSocketClient;
import org.java_websocket.handshake.ServerHandshake;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

import java.net.ServerSocket;
import java.net.URI;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.TimeUnit;
import java.util.function.BooleanSupplier;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Il tavolo di chi ospita (Fase 9, Issue #138), con collegamenti veri: chi entra con l'invito, chi resta fuori, chi è
 * pronto, e una partita dall'invito alla fine.
 */
@Timeout(value = 5, unit = TimeUnit.MINUTES)
class TavoloOnlineTest {

    private static final String ARM = "Arm for Battle [CMR] [2020]";
    private static final String DRACONIC = "Draconic Domination [C17] [2017]";

    /** Il client di chi ospita, su questo PC. */
    private static final class Ospite extends WebSocketClient {
        private final PilotaProva pilota = new PilotaProva(this::mandaTesto);
        private volatile JsonObject tavolo;
        private volatile boolean mazzi;

        Ospite(final int porta) {
            super(URI.create("ws://127.0.0.1:" + porta));
        }

        private void mandaTesto(final String m) {
            if (isOpen()) {
                send(m);
            }
        }

        void manda(final String tipo, final String dati) {
            mandaTesto(TavoloOnline.busta(tipo, JsonParser.parseString(dati).getAsJsonObject()));
        }

        Invito invito() {
            return Invito.leggi(tavolo.get("invito").getAsString());
        }

        String posti() {
            return AmicoProva.posti(tavolo);
        }

        @Override
        public void onMessage(final String m) {
            final JsonObject o = JsonParser.parseString(m).getAsJsonObject();
            if (o.get("tipo").getAsString().equals("tavolo")) {
                tavolo = o.getAsJsonObject("dati");
            } else if (o.get("tipo").getAsString().equals("mazzi")) {
                mazzi = true;
            }
            pilota.ricevi(m);
        }

        @Override public void onOpen(final ServerHandshake h) { }
        @Override public void onClose(final int code, final String motivo, final boolean remoto) { }
        @Override public void onError(final Exception e) { }
    }

    private final List<AmicoProva> amici = new ArrayList<>();
    private final List<PilotaProva> piloti = new ArrayList<>();
    private Ospite ospite;

    @BeforeAll
    static void prepara() {
        Ponte.preparaForge();
    }

    @BeforeEach
    void apriIlTavolo() throws Exception {
        System.setProperty("frg.online.porta", "0");
        System.setProperty("frg.online.indirizzi", "127.0.0.1");
        final int porta;
        try (ServerSocket s = new ServerSocket(0)) {
            porta = s.getLocalPort();
        }
        CompletableFuture.supplyAsync(() -> {
            try {
                return Ponte.giocaConScelta(porta, 7, 60, 200);
            } catch (final Exception e) {
                throw new IllegalStateException(e);
            }
        });
        attendi("il ponte", 60, () -> {
            ospite = new Ospite(porta);
            try {
                return ospite.connectBlocking(5, TimeUnit.SECONDS);
            } catch (final InterruptedException e) {
                throw new IllegalStateException(e);
            }
        });
        attendi("l'elenco dei mazzi", 60, () -> ospite.mazzi);
    }

    @AfterEach
    void chiudi() throws InterruptedException {
        piloti.forEach(PilotaProva::chiudi);
        ospite.pilota.chiudi();
        amici.forEach(WebSocketClient::close);
        ospite.closeBlocking(); // senza client il ponte si chiude da solo dopo 20 secondi: non c'è niente da aspettare
        System.clearProperty("frg.online.porta");
        System.clearProperty("frg.online.indirizzi");
    }

    private void ospita(final int avversari) throws InterruptedException {
        ospite.manda("ospita", "{\"nome\":\"Dani\",\"avversari\":" + avversari + "}");
        attendi("l'invito", 20, () -> ospite.tavolo != null && !ospite.tavolo.get("invito").isJsonNull());
    }

    private AmicoProva entra(final Invito invito, final String nome, final String versione) throws InterruptedException {
        final PilotaProva p = new PilotaProva(t -> { });
        piloti.add(p);
        final AmicoProva a = new AmicoProva(invito, nome, versione, p::ricevi);
        amici.add(a);
        // Chi è respinto può essere già fuori prima che connectBlocking guardi se il collegamento è aperto (CI del 23/12/2026)
        if (!a.connectBlocking(10, TimeUnit.SECONDS)) {
            assertTrue(a.chiuso.await(10, TimeUnit.SECONDS), "né collegato né respinto");
            assertTrue(a.codice >= 4000, "chiuso senza un rifiuto del tavolo: " + a.codice);
        }
        return a;
    }

    private AmicoProva siede(final String nome) throws InterruptedException {
        final AmicoProva a = entra(ospite.invito(), nome, Ponte.versione());
        attendi(nome + " seduto", 20, () -> a.tavolo != null);
        return a;
    }

    private static void respinto(final int codice, final AmicoProva a) throws InterruptedException {
        assertTrue(a.chiuso.await(20, TimeUnit.SECONDS), "resta fuori");
        assertEquals(codice, a.codice);
        assertNull(a.tavolo, "e non ha visto niente");
    }

    private static JsonObject mazzo(final String nome) {
        final JsonObject m = new EditorMazzi(EditorMazzi.archivio(), Ponte.forgeDir()).apri(nome, true).dati();
        final JsonObject r = new JsonObject();
        final JsonArray comandanti = new JsonArray();
        m.getAsJsonArray("comandanti").forEach(e -> comandanti.add(e.getAsJsonObject().get("Name").getAsString()));
        final JsonArray carte = new JsonArray();
        m.getAsJsonArray("carte").forEach(e -> {
            final JsonObject c = new JsonObject();
            c.add("nome", e.getAsJsonObject().getAsJsonObject("carta").get("Name"));
            c.add("quantita", e.getAsJsonObject().get("quantita"));
            carte.add(c);
        });
        r.add("comandanti", comandanti);
        r.add("carte", carte);
        final JsonObject d = new JsonObject();
        d.add("mazzo", r);
        return d;
    }

    @Test
    void entraSoloChiHaLInvitoGiustoELaStessaVersione() throws Exception {
        ospita(1);
        final Invito invito = ospite.invito();
        respinto(ServerAmici.CHIAVE_SBAGLIATA,
                entra(new Invito(invito.indirizzi(), invito.porta(), Invito.nuovaChiave()), "Ladro", Ponte.versione()));
        respinto(ServerAmici.VERSIONE_DIVERSA, entra(invito, "Vecchio", "0.0.1"));
        assertEquals("Dani, -", ospite.posti(), "chi resta fuori non occupa posti");

        final AmicoProva marco = siede("Marco");
        attendi("Marco al tavolo", 10, () -> ospite.posti().equals("Dani, Marco"));
        respinto(ServerAmici.PIENO, entra(invito, "Tardi", Ponte.versione()));
        assertEquals(1, marco.tavolo.get("io").getAsInt());
        assertFalse(marco.tavolo.has("invito"), "l'invito lo vede solo chi ospita");
        assertFalse(ospite.tavolo.get("completo").getAsBoolean());

        // Chi ospita chiude: l'invito vecchio non apre più niente
        ospite.manda("tavoloChiudi", "{}");
        assertTrue(marco.chiuso.await(20, TimeUnit.SECONDS));
        assertEquals(ServerAmici.TAVOLO_CHIUSO, marco.codice);
        ospite.tavolo = null;
        ospita(1);
        assertFalse(Arrays.equals(invito.chiave(), ospite.invito().chiave()), "ogni tavolo ha la sua chiave");
    }

    @Test
    void chiOspitaDecideIPostiEGliAmiciIlLoroMazzo() throws Exception {
        ospita(3);
        final AmicoProva uno = siede("Marco");
        final AmicoProva due = siede("  marco\n<b>");
        attendi("nomi diversi", 10, () -> ospite.posti().equals("Dani, Marco, marcob, -"));
        ospite.manda("tavoloPosto", "{\"posto\":3,\"chi\":\"ia\",\"mazzo\":\"" + ARM + "\"}");
        attendi("l'IA", 10, () -> ospite.posti().equals("Dani, Marco, marcob, IA+"));
        ospite.manda("tavoloAvversari", "{\"n\":1}");
        attendi("via l'IA, non gli amici", 10, () -> ospite.posti().equals("Dani, Marco, marcob"));

        uno.manda("pronto", mazzo(DRACONIC));
        attendi("Marco pronto", 10, () -> ospite.posti().equals("Dani, Marco+, marcob"));
        final JsonObject visto = due.tavolo.getAsJsonArray("posti").get(1).getAsJsonObject().getAsJsonObject("mazzo");
        assertEquals("The Ur-Dragon", visto.getAsJsonArray("comandanti").get(0).getAsString());
        assertFalse(visto.has("carte"), "gli altri vedono il comandante, non le carte");
        uno.manda("nonPronto", new JsonObject());
        attendi("Marco cambia", 10, () -> ospite.posti().equals("Dani, Marco, marcob"));
        due.manda("pronto", JsonParser.parseString("{\"mazzo\":{\"carte\":[{\"nome\":\"Island\",\"quantita\":99}]}}").getAsJsonObject());
        attendi("l'avviso del mazzo senza comandante", 10, () -> due.avviso != null);
        assertNull(uno.avviso);

        ospite.manda("tavoloTogli", "{\"posto\":1}");
        assertTrue(uno.chiuso.await(20, TimeUnit.SECONDS));
        assertEquals(ServerAmici.TOLTO, uno.codice);
        attendi("il posto di Marco", 10, () -> ospite.posti().equals("Dani, -, marcob"));
        due.close();
        attendi("se ne va da solo", 10, () -> ospite.posti().equals("Dani, -, -"));
        ospite.manda("tavoloInizia", "{}");
        ospite.manda("tavoloMazzo", "{\"nome\":\"" + ARM + "\",\"origine\":\"precostruito\"}");
        attendi("il mazzo di chi ospita", 10, () -> ospite.posti().equals("Dani+, -, -"));
        assertFalse(ospite.tavolo.get("iniziata").getAsBoolean(), "con i posti vuoti non si comincia");
    }

    @Test
    void unaPartitaDallInvitoAllaFine() throws Exception {
        ospita(1);
        final PilotaProva[] pilota = new PilotaProva[1];
        final AmicoProva[] io = new AmicoProva[1];
        pilota[0] = new PilotaProva(t -> io[0].mandaTesto(t));
        piloti.add(pilota[0]);
        final AmicoProva amico = new AmicoProva(ospite.invito(), "Marco", Ponte.versione(), pilota[0]::ricevi);
        io[0] = amico;
        amici.add(amico);
        assertTrue(amico.connectBlocking(10, TimeUnit.SECONDS));
        attendi("Marco seduto", 20, () -> amico.tavolo != null);
        final AmicoProva tardi = entra(ospite.invito(), "Tardi", Ponte.versione());
        respinto(ServerAmici.PIENO, tardi);
        amico.manda("pronto", mazzo(DRACONIC));
        ospite.manda("tavoloMazzo", "{\"nome\":\"" + ARM + "\",\"origine\":\"precostruito\"}");
        attendi("tutti pronti", 20, () -> ospite.tavolo.get("completo").getAsBoolean());
        ospite.mazzi = false;
        ospite.manda("tavoloInizia", "{}");
        // I mazzi si mescolano a caso: con una mano senza terre in cinque turni qualcuno può non aver giocato ancora niente
        attendi("cinque turni e una carta a testa", 150, () -> turno(pilota[0]) >= 5
                && pilota[0].carteGiocate > 0 && ospite.pilota.carteGiocate > 0);
        assertTrue(amico.tavolo.get("iniziata").getAsBoolean());

        // L'amico se ne va: vince chi ospita, e il suo client torna alla scelta dei mazzi per un'altra partita
        amico.close();
        attendi("la fine", 30, () -> ospite.pilota.fine);
        assertEquals("Dani", ospite.pilota.datiFine.get("vincitore").getAsString());
        attendi("di nuovo l'elenco dei mazzi", 30, () -> ospite.mazzi);
        assertNotNull(ospite.tavolo);
    }

    @Test
    void seChiOspitaVaViaLaPartitaFinisceAncheConPiuAmici() throws Exception {
        ospita(3);
        final AmicoProva uno = siede("Marco");
        final AmicoProva due = siede("Sara");
        uno.manda("pronto", mazzo(DRACONIC));
        due.manda("pronto", mazzo(ARM));
        ospite.manda("tavoloPosto", "{\"posto\":3,\"chi\":\"ia\"}");
        ospite.manda("tavoloMazzo", "{\"nome\":\"" + ARM + "\",\"origine\":\"precostruito\"}");
        attendi("tutti pronti", 20, () -> ospite.tavolo.get("completo").getAsBoolean());
        ospite.manda("tavoloInizia", "{}");
        attendi("la partita", 120, () -> piloti.stream().allMatch(p -> p.io >= 0));
        ospite.close();
        assertTrue(uno.chiuso.await(20, TimeUnit.SECONDS));
        assertTrue(due.chiuso.await(20, TimeUnit.SECONDS));
        assertEquals(ServerAmici.TAVOLO_CHIUSO, uno.codice);
        assertEquals(ServerAmici.TAVOLO_CHIUSO, due.codice);
    }

    private static int turno(final PilotaProva p) {
        synchronized (p) {
            return p.oggetti.entrySet().stream().filter(e -> e.getKey().startsWith("partita:"))
                    .filter(e -> e.getValue().has("Turn")).mapToInt(e -> e.getValue().get("Turn").getAsInt()).max().orElse(0);
        }
    }

    private static void attendi(final String cosa, final int secondi, final BooleanSupplier vero) throws InterruptedException {
        final long fine = System.currentTimeMillis() + secondi * 1000L;
        while (!vero.getAsBoolean()) {
            assertTrue(System.currentTimeMillis() < fine, "mai arrivato: " + cosa);
            Thread.sleep(50);
        }
    }
}
