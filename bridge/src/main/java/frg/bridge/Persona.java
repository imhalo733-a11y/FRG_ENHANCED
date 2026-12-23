package frg.bridge;

import forge.deck.Deck;
import forge.game.Game;
import forge.game.player.Player;
import forge.gamemodes.match.HostedMatch;
import forge.gui.GuiBase;
import forge.player.PlayerControllerHuman;

import java.security.SecureRandom;
import java.util.List;

/**
 * Una persona seduta a una partita fra più persone (Fase 9): il suo posto, la sua copia dell'interfaccia
 * di Forge e il suo filtro delle informazioni nascoste. È la stessa struttura del gioco in rete di Forge, che per
 * ogni giocatore lontano crea un suo RemoteClientGuiGame (estensione di ProtocolGuiGame, come {@link GuiPonte}).
 *
 * Niente è in comune fra due persone tranne la partita: ognuna riceve solo i propri messaggi e i suoi comandi
 * arrivano solo al suo giocatore.
 */
final class Persona {

    private final int posto;
    private final String nome;
    private final Deck mazzo;
    private final Posti posti;
    private final JsonRemote remote;
    private final GuiPonte gui;
    private final HostedMatch match;
    private volatile boolean uscita;

    Persona(final int posto, final String nome, final Deck mazzo, final Posti posti, final HostedMatch match,
            final Telemetria registro) {
        this.posto = posto;
        this.nome = nome;
        this.mazzo = mazzo;
        this.posti = posti;
        this.match = match;
        this.remote = new JsonRemote(testo -> posti.invia(posto, testo), new NumeriCarte(new SecureRandom()));
        this.gui = new GuiPonte(remote, match::getGame);
        final Telemetria.Canale canale = registro.canale(" " + (posto + 1));
        remote.collegaTelemetria(canale);
        final ComandiClient comandi = new ComandiClient(gui, remote.getRichieste(), this::esci);
        posti.suMessaggio(posto, testo -> {
            final String m = remote.inArrivo(testo);
            if (!canale.ricevuto(m) && !uscita) {
                comandi.ricevi(m);
            }
        });
    }

    String nome() {
        return nome;
    }

    Deck mazzo() {
        return mazzo;
    }

    JsonRemote remote() {
        return remote;
    }

    GuiPonte gui() {
        return gui;
    }

    /** Vero se ha abbandonato, o si è scollegata. */
    boolean uscita() {
        return uscita;
    }

    /**
     * Da chiamare a partita aperta: chi si scollega abbandona. Guarda anche se è già successo, perché fra l'ultimo
     * client arrivato e l'apertura della partita passano alcuni secondi.
     */
    void seguiCollegamento() {
        posti.suChiusura(posto, this::scollegata);
        if (!posti.presente(posto)) {
            scollegata();
        }
    }

    private void scollegata() {
        final Game partita = match.getGame();
        if (!uscita && partita != null && !partita.isGameOver()) {
            System.out.println("[ponte] " + nome + " si è scollegato e abbandona la partita");
            esci();
        }
    }

    /**
     * Lascia la partita. Gli altri continuano: Forge toglie il giocatore al primo controllo delle azioni di stato, sul
     * suo thread ({@code GameAction.checkGameOverCondition}). Farlo da qui, come {@code PlayerControllerHuman.concede},
     * cambierebbe il tavolo mentre un'IA sta pensando; si fa solo quando la resa chiude la partita.
     */
    private void esci() {
        uscita = true;
        remote.getRichieste().chiudi();
        liberaMotore();
        // Per chi esce la partita finisce qui: il suo client può tornare al menu senza aspettare gli altri
        remote.inviaFine();
    }

    /** A partita chiusa per tutti: non c'è niente da arrendere, solo domande che nessuno guarda più. */
    void lascia() {
        uscita = true;
        remote.getRichieste().chiudi();
    }

    /**
     * Forge aspetta per sempre la risposta di chi se n'è andato (InputQueue si libera da sola solo a partita finita).
     * Da chiamare ogni tanto finché si gioca: chi è uscito si arrende, se non l'ha ancora fatto, e ogni domanda rivolta
     * a lui cade, così la partita va avanti.
     */
    void liberaMotore() {
        if (uscita) {
            GuiBase.getInterface().invokeInEdtLater(this::ritira);
        }
    }

    private void ritira() {
        final Game partita = match.getGame();
        final Player io = giocatore(partita);
        if (io == null) {
            return;
        }
        if (!partita.isGameOver() && io.getOutcome() == null) {
            if (restanoDopo(partita, io) > 1) {
                io.concede();
            } else {
                controllo(io).concede();
            }
        }
        controllo(io).getInputQueue().onGameOver(true);
    }

    private Player giocatore(final Game partita) {
        if (partita == null || gui.getIo() == null) {
            return null;
        }
        for (final Player p : partita.getRegisteredPlayers()) {
            if (p.getId() == gui.getIo().getId()) {
                return p;
            }
        }
        return null;
    }

    /** Il controllo di questa persona, anche quando in quel momento un altro giocatore controlla il suo turno. */
    private PlayerControllerHuman controllo(final Player io) {
        return (PlayerControllerHuman) gui.getGameController(io.getView());
    }

    /** Quanti altri giocatori sono ancora in partita. */
    static int restanoDopo(final Game partita, final Player chiEsce) {
        int n = 0;
        for (final Player p : partita.getPlayers()) {
            if (p != chiEsce && p.getOutcome() == null) {
                n++;
            }
        }
        return n;
    }

    /** Vero se al tavolo non è rimasta nessuna persona: le IA da sole non hanno nessuno che le guardi. */
    static boolean tutteUscite(final List<Persona> persone) {
        return persone.stream().allMatch(Persona::uscita);
    }
}
