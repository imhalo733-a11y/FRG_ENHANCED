package frg.bridge;

import org.jupnp.DefaultUpnpServiceConfiguration;
import org.jupnp.UpnpService;
import org.jupnp.UpnpServiceImpl;
import org.jupnp.model.action.ActionInvocation;
import org.jupnp.model.message.UpnpResponse;
import org.jupnp.model.meta.Device;
import org.jupnp.model.meta.Service;
import org.jupnp.registry.Registry;
import org.jupnp.support.igd.PortMappingListener;
import org.jupnp.support.igd.callback.GetExternalIP;
import org.jupnp.support.model.PortMapping;
import org.jupnp.util.SpecificationViolationReporter;

import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;

/**
 * Chiede al router di casa di far passare gli amici (UPnP), come fa Forge quando ospita
 * ({@code FServerManager.mapNatPort}, stessa libreria jupnp). Quel metodo è privato e legato alla lobby di Forge: qui ce
 * n'è una copia ridotta. Alla chiusura del tavolo la porta si richiude.
 */
final class PortaRouter implements AutoCloseable {

    private static final int ATTESA_SECONDI = 6;

    private final UpnpService servizio;
    private final Ascolto ascolto;

    private PortaRouter(final UpnpService servizio, final Ascolto ascolto) {
        this.servizio = servizio;
        this.ascolto = ascolto;
    }

    /**
     * Prova ad aprire la porta verso {@code indirizzo}, uno di questo PC. Restituisce sempre qualcosa da chiudere, o null
     * se UPnP non parte: ospitare funziona lo stesso in casa, con Tailscale o con la porta aperta a mano.
     */
    static PortaRouter apri(final int porta, final String indirizzo) {
        try {
            SpecificationViolationReporter.disableReporting(); // i router infrangono spesso le regole, senza danni
            final UpnpServiceImpl s = new UpnpServiceImpl(new DefaultUpnpServiceConfiguration());
            s.startup();
            final Ascolto a = new Ascolto(new PortMapping(porta, indirizzo, PortMapping.Protocol.TCP, "FRG_ENHANCED"));
            s.getRegistry().addListener(a);
            s.getControlPoint().search();
            return new PortaRouter(s, a);
        } catch (final LinkageError | RuntimeException e) {
            System.err.println("[ponte] Apertura della porta sul router non disponibile: " + e);
            return null;
        }
    }

    /**
     * L'indirizzo esterno del router, se ha aperto la porta; null se nessun router ha detto di sì. Se non è l'indirizzo
     * con cui la casa si vede da Internet, davanti c'è un altro router (il CGNAT di certi operatori) e la porta aperta
     * non basta.
     */
    String indirizzoRouter() throws InterruptedException {
        try {
            return ascolto.esterno.get(ATTESA_SECONDI, TimeUnit.SECONDS);
        } catch (final TimeoutException | ExecutionException e) {
            return null;
        }
    }

    @Override
    public void close() {
        servizio.shutdown(); // toglie anche la porta aperta (PortMappingListener.beforeShutdown)
    }

    /** Come {@code FServerManager.ForgePortMappingListener}: a porta aperta chiede al router il suo indirizzo. */
    @SuppressWarnings({"rawtypes", "unchecked"})
    private static final class Ascolto extends PortMappingListener {
        private final CompletableFuture<String> esterno = new CompletableFuture<>();

        Ascolto(final PortMapping porta) {
            super(porta);
        }

        @Override
        public synchronized void deviceAdded(final Registry registry, final Device device) {
            super.deviceAdded(registry, device);
            if (esterno.isDone() || activePortMappings.isEmpty()) {
                return;
            }
            final Service s = activePortMappings.keySet().iterator().next();
            new GetExternalIP(s) {
                @Override
                protected void success(final String indirizzo) {
                    esterno.complete(indirizzo);
                }

                @Override
                public void failure(final ActionInvocation i, final UpnpResponse r, final String motivo) {
                    esterno.complete(null);
                }
            }.setControlPoint(registry.getUpnpService().getControlPoint()).run();
        }

        @Override
        protected void handleFailureMessage(final String motivo) {
            System.out.println("[ponte] Il router non ha aperto la porta");
        }
    }
}
