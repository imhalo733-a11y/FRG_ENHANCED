package frg.bridge;

import com.sun.management.OperatingSystemMXBean;

import java.lang.management.GarbageCollectorMXBean;
import java.lang.management.ManagementFactory;
import java.util.ArrayList;
import java.util.List;
import java.util.function.Consumer;

/**
 * Quanto è carico il PC durante la partita, per il registro (25/12/2026). Nella prima partita a 4 sul portatile del
 * responsabile disegno e IA si sono quasi fermati insieme per tre minuti, e il registro non diceva perché: qui si misurano
 * la memoria libera e il processore di tutto il PC, e la parte di Java. Con poca memoria libera Windows usa il disco al suo
 * posto; con il processore pieno ma Java fermo lavora qualcun altro (il gioco stesso o un altro programma).
 *
 * Solo numeri: non guarda quali programmi sono aperti. Una misura ogni 5 secondi, su un filo a parte che per il resto dorme.
 */
final class CaricoPc {

    static final long OGNI_MS = 5000;
    /** Ogni quante misure una riga nella cronaca: una al minuto. */
    private static final int MISURE_PER_RIGA = 12;

    /**
     * Una misura: vale per il tempo fra «da» e «a» (ms dall'inizio della partita).
     * @param libera memoria libera del PC in MB
     * @param pc     processore di tutto il PC, da 0 a 100; -1 se il sistema non lo dice
     * @param java   la parte di Java (regole e IA) sullo stesso totale; -1 se il sistema non la dice
     * @param pulizia ms passati da Java a liberare la sua memoria
     */
    record Misura(long da, long a, long libera, int pc, int java, long pulizia) {
        /** Per esempio «memoria libera 310 MB, processore 97% di cui Java 48%». */
        String testo() {
            return "memoria libera " + libera + " MB" + (pc < 0 ? "" : ", processore " + pc + "%"
                    + (java < 0 ? "" : " di cui Java " + java + "%"))
                    + (pulizia * 10 < a - da ? "" : ", Java libera la sua memoria per " + pulizia + " ms su " + (a - da));
        }
    }

    private final long inizio;
    private final Consumer<String> cronaca;
    private final List<Misura> misure = new ArrayList<>();
    private Thread filo;

    /**
     * @param inizio  quando è cominciata la partita (System.currentTimeMillis)
     * @param cronaca riceve una riga al minuto
     */
    CaricoPc(final long inizio, final Consumer<String> cronaca) {
        this.inizio = inizio;
        this.cronaca = cronaca;
    }

    synchronized void avvia() {
        filo = new Thread(this::misura, "Carico del PC");
        filo.setDaemon(true);
        filo.start();
    }

    synchronized void ferma() {
        if (filo != null) {
            filo.interrupt();
        }
    }

    private void misura() {
        try {
            if (!(ManagementFactory.getOperatingSystemMXBean() instanceof OperatingSystemMXBean pc)) {
                return;
            }
            pc.getCpuLoad(); // la prima risposta non vale: il sistema conta da una domanda all'altra
            final int core = Runtime.getRuntime().availableProcessors();
            long prima = System.currentTimeMillis();
            long javaPrima = pc.getProcessCpuTime();
            long puliziaPrima = pulizia();
            for (int n = 1; ; n++) {
                Thread.sleep(OGNI_MS);
                final long ora = System.currentTimeMillis();
                final long java = pc.getProcessCpuTime();
                final long pulizia = pulizia();
                final double tutto = pc.getCpuLoad();
                final int parteJava = java < 0 || ora <= prima ? -1 : percento((java - javaPrima) / 1e6 / (ora - prima) / core);
                final Misura m = new Misura(prima - inizio, ora - inizio, pc.getFreeMemorySize() >> 20,
                        tutto < 0 || Double.isNaN(tutto) ? -1 : percento(tutto), parteJava, pulizia - puliziaPrima);
                aggiungi(m);
                if (n % MISURE_PER_RIGA == 0) {
                    cronaca.accept(m.testo());
                }
                prima = ora;
                javaPrima = java;
                puliziaPrima = pulizia;
            }
        } catch (final InterruptedException e) {
            // Partita finita
        } catch (final RuntimeException | LinkageError e) {
            // Un sistema che non risponde: il registro resta senza queste misure, la partita va avanti
        }
    }

    private static int percento(final double parte) {
        return (int) Math.round(100 * Math.max(0, Math.min(1, parte)));
    }

    private static long pulizia() {
        long ms = 0;
        for (final GarbageCollectorMXBean g : ManagementFactory.getGarbageCollectorMXBeans()) {
            ms += Math.max(0, g.getCollectionTime());
        }
        return ms;
    }

    synchronized void aggiungi(final Misura m) {
        misure.add(m);
    }

    /** Com'era il PC in quel momento (ms dall'inizio della partita), o "" se non c'è una misura che lo comprende. */
    synchronized String quando(final long ms) {
        for (final Misura m : misure) {
            if (ms >= m.da() && ms <= m.a()) {
                return m.testo();
            }
        }
        return "";
    }

    /** La riga in cima al registro, o "" se la partita è durata meno di una misura. */
    synchronized String riepilogo() {
        if (misure.isEmpty()) {
            return "";
        }
        long somma = 0;
        long pulizia = 0;
        Misura minima = misure.get(0);
        for (final Misura m : misure) {
            somma += m.libera();
            pulizia += m.pulizia();
            if (m.libera() < minima.libera()) {
                minima = m;
            }
        }
        final long s = minima.a() / 1000;
        final var conProcessore = misure.stream().filter(m -> m.pc() >= 0).mapToInt(Misura::pc).summaryStatistics();
        return "Carico del PC: memoria libera " + somma / misure.size() + " MB in media, minima " + minima.libera() + " alle "
                + String.format("%02d:%02d", s / 60, s % 60)
                + (conProcessore.getCount() == 0 ? "" : " · processore " + Math.round(conProcessore.getAverage())
                        + "% in media, massimo " + conProcessore.getMax() + "%")
                + " · Java ha passato " + pulizia + " ms a liberare la sua memoria (" + misure.size() + " misure)\n";
    }
}
