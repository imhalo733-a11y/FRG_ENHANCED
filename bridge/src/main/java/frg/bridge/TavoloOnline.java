package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonNull;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import forge.deck.Deck;
import forge.deck.DeckSection;

import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Random;
import java.util.Set;
import java.util.function.Consumer;

/**
 * Il tavolo di chi ospita (Fase 9, Issue #138, schermata «Ospita»): chi è seduto, con che mazzo, chi è pronto. Qui sta
 * la verità: i client mandano richieste e ricevono «tavolo», ognuno il suo. A partita cominciata resta la strada dei
 * messaggi ({@link Posti}): il posto 0 è chi ospita, sul server di casa, gli altri passano da {@link ServerAmici}.
 *
 * Un amico occupa un posto solo dopo «entra», con nome e versione del gioco; mai per il solo fatto di collegarsi.
 */
final class TavoloOnline implements Posti, ServerAmici.Ascolto, AutoCloseable {

    /** Porta fissa, così chi la apre a mano sul router lo fa una volta sola. */
    static final int PORTA = 41414;
    static final int NOME_MASSIMO = 16;
    /** Un mazzo Commander ne ha 100: di più non è un errore, ma mille farebbero solo male al PC di chi ospita. */
    private static final int CARTE_MASSIME = 250;

    /**
     * Un mazzo pronto da giocare e quello che gli altri ne vedono al tavolo: il comandante e i colori.
     * {@code precostruito} è il suo nome nell'elenco di Forge, vuoto per un mazzo di una persona.
     */
    private record Mazzo(Deck deck, String precostruito, JsonObject vetrina) { }

    /** Un posto: di chi ospita (il primo), di un amico (anche ancora libero) o di un'IA. */
    private static final class Posto {
        private boolean ia;
        private ServerAmici.Amico amico;
        private String nome = "";
        private Mazzo mazzo; // null: non ancora scelto, o per un'IA «a caso»
        private volatile Consumer<String> ricevitore = m -> { };
        private volatile Runnable allaChiusura = () -> { };

        private boolean libero() {
            return !ia && amico == null;
        }
    }

    /** Chi gioca, a partita cominciata: nome, mazzo, e il posto (-1 per un'IA). */
    record Seduto(String nome, Deck mazzo, int posto) { }

    private final ServerProtocollo casa;
    private final List<MazziPrecostruiti.Voce> voci;
    private final EditorMazzi editor;
    private final String versione;
    private final byte[] chiave = Invito.nuovaChiave();
    private final List<Posto> posti = new ArrayList<>();
    private ServerAmici server;
    private PortaRouter router;
    private String invito;
    /** Falso se da fuori casa gli amici potrebbero non entrare. */
    private boolean raggiungibile = true;
    private boolean iniziata;
    private boolean chiuso;

    TavoloOnline(final ServerProtocollo casa, final List<MazziPrecostruiti.Voce> voci, final EditorMazzi editor,
                 final String versione, final String nome, final int avversari) {
        this.casa = casa;
        this.voci = voci;
        this.editor = editor;
        this.versione = versione;
        final Posto io = new Posto();
        io.nome = pulito(nome);
        posti.add(io);
        impostaAvversari(avversari);
    }

    /** Apre la porta agli amici e prepara l'invito, che arriva con un «tavolo» successivo. */
    void apri() throws InterruptedException {
        ServerAmici s = new ServerAmici(Integer.getInteger("frg.online.porta", PORTA), chiave, this);
        if (!s.avvia()) {
            s.ferma();
            s = new ServerAmici(0, chiave, this); // porta occupata: una qualsiasi, l'invito la contiene
            if (!s.avvia()) {
                s.ferma();
                throw new IllegalStateException("Nessuna porta per gli amici");
            }
        }
        synchronized (this) {
            server = s;
        }
        final Thread t = new Thread(this::cercaIndirizzi, "invito");
        t.setDaemon(true);
        t.start();
        aggiorna();
    }

    /** Sul suo thread: la domanda a Internet e quella al router possono durare secondi. */
    private void cercaIndirizzi() {
        final String fissi = System.getProperty("frg.online.indirizzi"); // le prove: niente Internet e niente router
        final int porta = server.getPort();
        if (fissi != null) {
            inviti(List.of(fissi.split(",")), porta);
            return;
        }
        final List<String> miei = Rete.diQuestoPc();
        final String pubblico = Rete.pubblico();
        final Set<String> tutti = new LinkedHashSet<>();
        if (pubblico != null) {
            tutti.add(pubblico);
        }
        // Tailscale prima delle altre reti: con più di quattro indirizzi non deve restare fuori proprio quello
        miei.stream().filter(Rete::diTailscale).forEach(tutti::add);
        tutti.addAll(miei);
        if (tutti.isEmpty()) {
            tutti.add("127.0.0.1"); // senza rete: resta il tavolo, con le IA
        }
        inviti(new ArrayList<>(tutti).subList(0, Math.min(Invito.INDIRIZZI_MAX, tutti.size())), porta);
        final String locale = miei.stream().filter(i -> !Rete.diTailscale(i)).findFirst().orElse(null);
        boolean aperta = pubblico != null && miei.contains(pubblico);
        if (!aperta && locale != null) {
            aperta = apriRouter(porta, locale, pubblico);
        }
        final boolean tailscale = miei.stream().anyMatch(Rete::diTailscale);
        System.out.println("[ponte] Tavolo aperto agli amici: porta del router " + (aperta ? "aperta" : "non aperta")
                + ", Tailscale " + (tailscale ? "sì" : "no"));
        synchronized (this) {
            raggiungibile = aperta || tailscale;
        }
        aggiorna();
    }

    private boolean apriRouter(final int porta, final String locale, final String pubblico) {
        final PortaRouter r = PortaRouter.apri(porta, locale);
        if (r == null) {
            return false;
        }
        synchronized (this) {
            if (!chiuso) {
                router = r;
            }
        }
        if (router != r) {
            r.close(); // il tavolo si è chiuso nel frattempo
            return false;
        }
        try {
            final String esterno = r.indirizzoRouter();
            return esterno != null && esterno.equals(pubblico);
        } catch (final InterruptedException e) {
            Thread.currentThread().interrupt();
            return false;
        }
    }

    private void inviti(final List<String> indirizzi, final int porta) {
        final String codice = new Invito(indirizzi, porta, chiave).codice();
        synchronized (this) {
            invito = codice;
        }
        aggiorna();
    }

    // ---------------------------------------------------------------- richieste di chi ospita

    /** Una richiesta del client di casa; null se è a posto, se no l'errore. */
    String diCasa(final String tipo, final JsonObject d) {
        final String errore;
        synchronized (this) {
            if (iniziata || chiuso) {
                return null;
            }
            errore = switch (tipo) {
                case "tavoloAvversari" -> impostaAvversari(intero(d, "n"));
                case "tavoloPosto" -> imposta(intero(d, "posto"), "ia".equals(testo(d, "chi")), testo(d, "mazzo"));
                case "tavoloTogli" -> togli(intero(d, "posto"));
                case "tavoloMazzo" -> mazzoDiCasa(testo(d, "nome"), "utente".equals(testo(d, "origine")));
                default -> null;
            };
        }
        if (errore == null) {
            aggiorna();
        }
        return errore;
    }

    /** Meno posti: se ne vanno prima quelli liberi, poi le IA. Un amico seduto non si caccia così. */
    private synchronized String impostaAvversari(final int n) {
        if (n < 1 || n > SceltaMazzi.AVVERSARI_MAX) {
            return "avversari da 1 a " + SceltaMazzi.AVVERSARI_MAX;
        }
        while (posti.size() - 1 < n) {
            posti.add(new Posto());
        }
        while (posti.size() - 1 > n) {
            int via = -1;
            for (int i = 1; i < posti.size(); i++) {
                if (posti.get(i).libero() || posti.get(i).ia && (via < 0 || posti.get(via).ia)) {
                    via = i;
                }
            }
            if (via < 0) {
                break;
            }
            posti.remove(via);
        }
        return null;
    }

    private String imposta(final int posto, final boolean ia, final String nomeMazzo) {
        if (posto < 1 || posto >= posti.size() || posti.get(posto).amico != null) {
            return "posto " + posto;
        }
        final Posto p = posti.get(posto);
        Mazzo mazzo = null;
        if (ia && !nomeMazzo.isEmpty()) {
            if (voci.stream().noneMatch(v -> v.nome().equals(nomeMazzo))) {
                return "mazzo sconosciuto «" + nomeMazzo + "»";
            }
            mazzo = mazzo(Ponte.caricaMazzo(nomeMazzo), nomeMazzo);
        }
        p.ia = ia;
        p.mazzo = mazzo;
        return null;
    }

    private String togli(final int posto) {
        if (posto < 1 || posto >= posti.size() || posti.get(posto).amico == null) {
            return null; // se n'è andato da solo un attimo prima
        }
        posti.get(posto).amico.chiudi(ServerAmici.TOLTO);
        posti.set(posto, new Posto());
        return null;
    }

    private String mazzoDiCasa(final String nome, final boolean mio) {
        if (mio ? !editor.contiene(nome) : voci.stream().noneMatch(v -> v.nome().equals(nome))) {
            return "mazzo sconosciuto «" + nome + "»";
        }
        final Deck d = Ponte.caricaMazzo(mio ? SceltaMazzi.UTENTE + nome : nome);
        if (!d.has(DeckSection.Commander)) {
            return "il mazzo «" + nome + "» non ha un comandante";
        }
        posti.get(0).mazzo = mazzo(d, mio ? "" : nome);
        return null;
    }

    private static Mazzo mazzo(final Deck d, final String precostruito) {
        return new Mazzo(d, precostruito, EditorMazzi.vetrina(d));
    }

    // ---------------------------------------------------------------- amici

    @Override
    public void messaggio(final ServerAmici.Amico a, final String testo) {
        final Posto p;
        final boolean gioco;
        synchronized (this) {
            gioco = iniziata;
            p = posto(a);
        }
        if (gioco && p != null) {
            p.ricevitore.accept(testo);
            return;
        }
        final JsonObject m = JsonParser.parseString(testo).getAsJsonObject();
        final String tipo = testo(m, "tipo");
        final JsonObject d = m.has("dati") && m.get("dati").isJsonObject() ? m.getAsJsonObject("dati") : new JsonObject();
        if (p == null) {
            if (tipo.equals("entra")) {
                entra(a, d);
            }
            return;
        }
        if (tipo.equals("pronto")) {
            pronto(a, d);
        } else if (tipo.equals("nonPronto")) {
            synchronized (this) {
                p.mazzo = null;
            }
            aggiorna();
        }
    }

    private void entra(final ServerAmici.Amico a, final JsonObject d) {
        if (!versione.equals(testo(d, "versione"))) {
            System.out.println("[ponte] Un amico ha un'altra versione del gioco: respinto");
            a.chiudi(ServerAmici.VERSIONE_DIVERSA);
            return;
        }
        synchronized (this) {
            final Posto libero = iniziata || chiuso ? null
                    : posti.stream().skip(1).filter(Posto::libero).findFirst().orElse(null);
            if (libero == null) {
                a.chiudi(ServerAmici.PIENO);
                return;
            }
            libero.nome = unico(pulito(testo(d, "nome")));
            libero.amico = a;
            System.out.println("[ponte] Un amico si è seduto al tavolo");
        }
        aggiorna();
    }

    private void pronto(final ServerAmici.Amico a, final JsonObject d) {
        Mazzo mazzo = null;
        String errore = null;
        try {
            final JsonObject m = d.getAsJsonObject("mazzo");
            final Deck deck = editor.componi("Mazzo di un amico", m);
            final int carte = deck.getMain().countAll();
            if (deck.get(DeckSection.Commander).isEmpty() || carte == 0 || carte > CARTE_MASSIME) {
                errore = "Con questo mazzo non si può giocare.";
            } else {
                mazzo = mazzo(deck, "");
            }
        } catch (final RuntimeException e) {
            errore = "Con questo mazzo non si può giocare.";
        }
        if (errore != null) {
            final JsonObject dati = new JsonObject();
            dati.addProperty("testo", errore);
            dati.addProperty("titolo", "Mazzo");
            dati.addProperty("errore", true);
            a.invia(busta("messaggio", dati));
            return;
        }
        synchronized (this) {
            final Posto p = posto(a);
            if (p == null || iniziata) {
                return;
            }
            p.mazzo = mazzo;
        }
        aggiorna();
    }

    @Override
    public void uscito(final ServerAmici.Amico a) {
        final Runnable allaChiusura;
        synchronized (this) {
            final Posto p = posto(a);
            if (p == null) {
                return;
            }
            if (iniziata) {
                allaChiusura = p.allaChiusura; // il posto resta suo: la partita sa che se n'è andato
            } else {
                posti.set(posti.indexOf(p), new Posto());
                allaChiusura = this::aggiorna;
            }
        }
        allaChiusura.run();
    }

    private Posto posto(final ServerAmici.Amico a) {
        return posti.stream().filter(p -> p.amico == a).findFirst().orElse(null);
    }

    // ---------------------------------------------------------------- nomi

    /** Un nome corto, su una riga, senza segni che cambiano il testo intorno. */
    static String pulito(final String nome) {
        final StringBuilder s = new StringBuilder();
        nome.strip().codePoints().filter(c -> Character.isLetterOrDigit(c) || " '-_.!".indexOf(c) >= 0)
                .limit(NOME_MASSIMO).forEach(s::appendCodePoint);
        final String pulito = s.toString().strip();
        return pulito.isEmpty() ? "Giocatore" : pulito;
    }

    private String unico(final String nome) {
        String n = nome;
        for (int k = 2; usato(n); k++) {
            n = nome + " " + k;
        }
        return n;
    }

    private boolean usato(final String nome) {
        return nome.matches("(?i)IA( \\d)?") || posti.stream().anyMatch(p -> !p.libero() && p.nome.equalsIgnoreCase(nome));
    }

    // ---------------------------------------------------------------- stato

    /** Manda a ognuno il tavolo com'è adesso. */
    private void aggiorna() {
        synchronized (this) {
            if (chiuso) {
                return;
            }
            casa.invia(busta("tavolo", descrivi(0)));
            for (int i = 1; i < posti.size(); i++) {
                if (posti.get(i).amico != null) {
                    posti.get(i).amico.invia(busta("tavolo", descrivi(i)));
                }
            }
        }
    }

    private JsonObject descrivi(final int io) {
        final JsonObject d = new JsonObject();
        d.addProperty("io", io);
        d.addProperty("iniziata", iniziata);
        final JsonArray a = new JsonArray();
        for (int i = 0; i < posti.size(); i++) {
            final Posto p = posti.get(i);
            final JsonObject o = new JsonObject();
            o.addProperty("chi", i == 0 ? "ospite" : p.ia ? "ia" : p.amico == null ? "libero" : "amico");
            o.addProperty("nome", p.ia ? "IA" : p.nome);
            o.addProperty("pronto", p.ia || p.mazzo != null);
            o.add("mazzo", p.mazzo == null ? JsonNull.INSTANCE : p.mazzo.vetrina());
            a.add(o);
        }
        d.add("posti", a);
        if (io == 0) {
            // Solo a chi ospita: è lui che decide a chi mandare l'invito
            d.addProperty("invito", invito);
            d.addProperty("raggiungibile", raggiungibile);
            d.addProperty("completo", completo());
        }
        return d;
    }

    private boolean completo() {
        return posti.stream().allMatch(p -> p.ia || p.mazzo != null);
    }

    /**
     * Una busta senza «n»: i messaggi del tavolo stanno fuori dalla numerazione della partita, che per ogni persona
     * ricomincia da 1 (protocol/README.md).
     */
    static String busta(final String tipo, final JsonObject dati) {
        final JsonObject b = new JsonObject();
        b.addProperty("v", JsonRemote.VERSIONE_PROTOCOLLO);
        b.addProperty("tipo", tipo);
        b.add("dati", dati);
        return b.toString();
    }

    // ---------------------------------------------------------------- partita

    /** Vero se si può cominciare: da qui non entra più nessuno. */
    boolean inizia() {
        synchronized (this) {
            if (iniziata || chiuso || !completo()) {
                return false;
            }
            iniziata = true;
        }
        aggiorna();
        return true;
    }

    /** Chi gioca, nell'ordine dei posti; alle IA senza mazzo ne tocca uno a caso, diverso dagli altri scelti qui. */
    List<Seduto> seduti(final Random caso) {
        final int ie = (int) posti.stream().filter(p -> p.ia).count();
        final List<String> esclusi = posti.stream().filter(p -> p.mazzo != null).map(p -> p.mazzo.precostruito()).toList();
        final List<String> aCaso = MazziPrecostruiti.aCasoDiversi(voci, esclusi,
                (int) posti.stream().filter(p -> p.ia && p.mazzo == null).count(), caso);
        final List<Seduto> l = new ArrayList<>();
        int k = 0;
        int n = 0;
        for (int i = 0; i < posti.size(); i++) {
            final Posto p = posti.get(i);
            if (p.ia) {
                n++;
                l.add(new Seduto(ie == 1 ? "IA" : "IA " + n, p.mazzo != null ? p.mazzo.deck() : Ponte.caricaMazzo(aCaso.get(k++)), -1));
            } else {
                l.add(new Seduto(p.nome, p.mazzo.deck(), i));
            }
        }
        return l;
    }

    @Override
    public void invia(final int posto, final String json) {
        if (posto == 0) {
            casa.invia(json);
        } else {
            posti.get(posto).amico.invia(json);
        }
    }

    @Override
    public void suMessaggio(final int posto, final Consumer<String> r) {
        if (posto == 0) {
            casa.suMessaggio(r);
        } else {
            posti.get(posto).ricevitore = r;
        }
    }

    @Override
    public void suChiusura(final int posto, final Runnable r) {
        if (posto == 0) {
            casa.suChiusura(r);
        } else {
            posti.get(posto).allaChiusura = r;
        }
    }

    @Override
    public boolean presente(final int posto) {
        return posto == 0 ? casa.haClient() : posti.get(posto).amico.aperto();
    }

    /** Chi ospita se n'è andato: gli amici lo sanno subito, e la loro uscita non è una resa. */
    void congeda() {
        for (final Posto p : posti) {
            p.allaChiusura = () -> { };
            if (p.amico != null) {
                p.amico.chiudi(ServerAmici.TAVOLO_CHIUSO);
            }
        }
    }

    /** Manda via tutti, richiude la porta del router e libera quella del PC. Si può chiamare più volte. */
    @Override
    public void close() {
        final ServerAmici s;
        final PortaRouter r;
        synchronized (this) {
            if (chiuso) {
                return;
            }
            chiuso = true;
            s = server;
            r = router;
            posti.stream().filter(p -> p.amico != null).forEach(p -> p.amico.chiudi(ServerAmici.TAVOLO_CHIUSO));
        }
        if (s != null) {
            s.ferma();
        }
        if (r != null) {
            r.close();
        }
        System.out.println("[ponte] Tavolo online chiuso");
    }

    private static int intero(final JsonObject d, final String chiave) {
        final JsonElement e = d.get(chiave);
        return e != null && e.isJsonPrimitive() && e.getAsJsonPrimitive().isNumber() ? e.getAsInt() : -1;
    }

    private static String testo(final JsonObject d, final String chiave) {
        return d.has(chiave) && d.get(chiave).isJsonPrimitive() ? d.get(chiave).getAsString() : "";
    }
}
