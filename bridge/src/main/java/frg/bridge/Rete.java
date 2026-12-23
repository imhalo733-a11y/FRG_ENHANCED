package frg.bridge;

import java.io.IOException;
import java.net.HttpURLConnection;
import java.net.Inet4Address;
import java.net.InetAddress;
import java.net.NetworkInterface;
import java.net.SocketException;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Locale;

/**
 * Gli indirizzi del PC che ospita (Fase 9): quelli delle sue reti e quello con cui la sua casa si vede da Internet.
 * {@code FServerManager} di Forge fa lo stesso lavoro, ma per la sua lobby, e su Windows tiene una sola scheda di rete per
 * nome: qui si guardano tutte.
 */
final class Rete {

    /** Le schede finte di macchine virtuali e contenitori: nessun amico può arrivare da lì. */
    private static final List<String> FINTE = List.of("virtualbox", "vmware", "hyper-v", "vethernet", "wsl", "docker",
            "veth", "br-", "virbr");

    private Rete() { }

    /** Gli indirizzi IPv4 di questo PC, dal più utile; Tailscale compreso, che è una rete come le altre. */
    static List<String> diQuestoPc() {
        final List<String> l = new ArrayList<>();
        try {
            for (final NetworkInterface i : Collections.list(NetworkInterface.getNetworkInterfaces())) {
                if (!i.isUp() || i.isLoopback() || finta(i)) {
                    continue;
                }
                for (final InetAddress a : Collections.list(i.getInetAddresses())) {
                    if (a instanceof Inet4Address && !a.isLinkLocalAddress() && !a.isLoopbackAddress()) {
                        l.add(a.getHostAddress());
                    }
                }
            }
        } catch (final SocketException e) {
            System.err.println("[ponte] Schede di rete illeggibili: " + e.getMessage());
        }
        return l;
    }

    private static boolean finta(final NetworkInterface i) {
        final String nome = (i.getName() + " " + i.getDisplayName()).toLowerCase(Locale.ROOT);
        return FINTE.stream().anyMatch(nome::contains);
    }

    /** Un indirizzo della rete di Tailscale (100.64.0.0/10), con cui un amico entra senza aprire porte. */
    static boolean diTailscale(final String indirizzo) {
        final String[] p = indirizzo.split("\\.");
        return p.length == 4 && p[0].equals("100") && (Integer.parseInt(p[1]) & 0xc0) == 64;
    }

    /**
     * L'indirizzo con cui questa casa si vede da Internet, chiesto allo stesso servizio che usa Forge
     * ({@code FServerManager.getExternalAddress}); null se non risponde.
     */
    static String pubblico() {
        try {
            final HttpURLConnection c = (HttpURLConnection) URI.create("https://checkip.amazonaws.com").toURL().openConnection();
            c.setConnectTimeout(3000);
            c.setReadTimeout(3000);
            try {
                final String s = new String(c.getInputStream().readNBytes(64), StandardCharsets.US_ASCII).trim();
                return valido(s) ? s : null;
            } finally {
                c.disconnect();
            }
        } catch (final IOException e) {
            System.out.println("[ponte] Indirizzo pubblico sconosciuto (" + e.getClass().getSimpleName() + ")");
            return null;
        }
    }

    static boolean valido(final String s) {
        if (!s.matches("\\d{1,3}(\\.\\d{1,3}){3}")) {
            return false;
        }
        for (final String p : s.split("\\.")) {
            if (Integer.parseInt(p) > 255) {
                return false;
            }
        }
        return true;
    }
}
