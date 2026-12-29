package frg.bridge;

import com.google.gson.JsonArray;
import com.google.gson.JsonObject;
import forge.game.Game;
import forge.game.GameView;
import forge.game.event.GameEvent;
import forge.game.phase.PhaseType;
import forge.gamemodes.match.Selection;
import forge.gamemodes.match.YieldUpdate;
import forge.gamemodes.match.input.Input;
import forge.gamemodes.match.input.InputLondonMulligan;
import forge.gamemodes.match.input.InputPayMana;
import forge.localinstance.properties.ForgePreferences;
import forge.localinstance.properties.ForgePreferences.FPref;
import forge.model.FModel;
import forge.game.card.Card;
import forge.game.card.CardView;
import forge.game.player.Player;
import forge.game.player.PlayerView;
import forge.game.spellability.SpellAbility;
import forge.gamemodes.net.ProtocolGuiGame;
import forge.gui.GuiBase;
import forge.gui.control.GameEventForwarder;
import forge.interfaces.IGameController;
import forge.player.PlayerControllerHuman;
import forge.trackable.TrackableCollection;
import forge.util.Localizer;
import forge.util.ThreadUtil;

import java.util.List;
import java.util.Set;
import java.util.function.Supplier;

/**
 * L'interfaccia di partita che il ponte dà a Forge.
 *
 * È ProtocolGuiGame di Forge così com'è, con quattro aggiunte:
 * - da spettatori: Forge collega l'inoltro degli eventi solo ai giocatori umani, quindi qui lo
 *   colleghiamo noi quando la partita si apre in modalità spettatore;
 * - con un giocatore umano (Fase 4): ricorda chi è «io» e imposta gli stop di fase predefiniti di
 *   Forge. Con ProtocolGuiGame Forge li legge da una copia che di solito riempie il client di rete;
 *   senza, il giocatore dovrebbe premere OK in ogni singola fase;
 * - toglie le conferme che non servono: con «Automatica» le proprie magie si risolvono da sole
 *   ({@link RisoluzioneDaSola}) e il loro mana si paga da solo ({@link PagamentoDaSolo}); «Poni 0 carte in
 *   fondo» non si chiede e nemmeno
 *   un pagamento che di sicuro non puoi fare ({@link PagamentoImpossibile});
 * - un thread per volta legge lo stato della partita ({@link #STATO}).
 */
public final class GuiPonte extends ProtocolGuiGame {

    /**
     * Forge aggiorna il client da un filo solo, ma qui ce ne sono di più: a fine partita quello di gioco, quello
     * dell'interfaccia e il ponte che chiude (Issue #111); e quando un giocatore finisce di pagare una magia, dove una
     * ConcurrentModificationException lasciava la partita ferma per sempre (PartitaFraPersoneTest, 23/12/2026). Un
     * aggiornamento alla volta. Il lucchetto è uno per tutte le persone: gli oggetti di Forge su cui si segna che cosa
     * ognuna ha già ricevuto sono gli stessi. Qui dentro non si aspetta mai una risposta, quindi nessuno resta fermo.
     */
    private static final Object STATO = new Object();

    private final JsonRemote remote;
    private final Supplier<Game> partitaInCorso;
    private volatile IGameController spettatore;
    private volatile PlayerView io;
    private volatile Game ultima;
    private final RisoluzioneDaSola risoluzione = new RisoluzioneDaSola();
    /** «Poni 0 carte in fondo»: la domanda a cui il ponte ha già risposto, di cui non si manda nemmeno il testo. */
    private boolean domandaVuota;
    /** L'ultimo pagamento già guardato: si decide una volta sola, prima che il giocatore cominci a tappare. */
    private Input pagamentoVisto;
    /** Il pagamento che di sicuro non si può fare: i suoi pulsanti non sono partiti, e non partirà nemmeno il testo. */
    private InputPayMana pagamentoImpossibile;
    /** L'ultimo pagamento per cui si è deciso se farlo da soli: una volta sola, poi le terre le sceglie il giocatore. */
    private volatile InputPayMana pagamentoDeciso;
    /** I pulsanti di un pagamento che forse si fa da solo: partono solo se poi resta al giocatore. */
    private volatile Runnable pulsantiInSospeso;
    /** Il pagamento che si sta facendo da solo, da quando si decide a quando è finito, e le fonti da non toccare. */
    private volatile InputPayMana daPagare;
    private volatile Set<Card> daTenere;
    /** Il pagamento da solo già partito: Forge a volte mostra la stessa richiesta due volte, si paga una volta sola. */
    private volatile InputPayMana pagamentoPartito;
    /** L'ultimo elenco mandato delle carte giocabili dall'esilio ({@link DallEsilio}). */
    private JsonArray dallEsilio = new JsonArray();

    public GuiPonte(final JsonRemote remote, final Supplier<Game> partitaInCorso) {
        super(remote);
        this.remote = remote;
        this.partitaInCorso = partitaInCorso;
        remote.collegaPartita(this::getGameView, this::partita);
        remote.getRichieste().collegaFonte(this::fonteInRisoluzione);
        remote.getRichieste().collegaManaPerX(titolo -> ManaPerX.calcola(partitaInCorso.get(), io, titolo));
        remote.collegaPagamento((testo, carta) -> Pagamento.calcola(partitaInCorso.get(), testo, carta));
        remote.collegaAnnullare(carta -> Pagamento.annullare(partitaInCorso.get(), carta));
    }

    /** La partita di questa interfaccia, anche quando HostedMatch l'ha già dimenticata (da spettatore, a fine partita). */
    private Game partita() {
        final Game g = partitaInCorso.get();
        if (g != null) {
            ultima = g;
        }
        return ultima;
    }

    /** La carta della magia o dell'abilità che Forge sta risolvendo adesso (MagicStack.getResolvingAbility). */
    private CardView fonteInRisoluzione() {
        final Game g = partitaInCorso.get();
        if (g == null) {
            return null;
        }
        final SpellAbility sa = g.getStack().getResolvingAbility();
        return sa == null || sa.getHostCard() == null ? null : CardView.get(sa.getHostCard());
    }

    @Override
    public void updateGameView() {
        synchronized (STATO) {
            super.updateGameView();
        }
    }

    @Override
    public void handleGameEvents(final List<GameEvent> eventi) {
        synchronized (STATO) {
            // Prima dell'aggiornamento: il client lo racconta appena vede che l'attacco è passato
            spiegaAttaccoSaltato(eventi);
            mandaDallEsilio();
            super.handleGameEvents(eventi);
        }
    }

    private void spiegaAttaccoSaltato(final List<GameEvent> eventi) {
        try {
            final JsonObject motivo = AttaccoSaltato.negliEventi(eventi, partitaInCorso.get(), io);
            if (motivo != null) {
                remote.invia("attaccoSaltato", motivo);
            }
        } catch (final RuntimeException e) {
            System.err.println("[ponte] motivo dell'attacco saltato non calcolato: " + e);
        }
    }

    /** Le carte che puoi giocare dall'esilio, solo quando l'elenco o una scadenza cambia. */
    private void mandaDallEsilio() {
        try {
            final Game g = partitaInCorso.get();
            final PlayerView mio = io;
            if (g == null || mio == null) {
                return;
            }
            for (final forge.game.player.Player p : g.getPlayers()) {
                if (p.getId() == mio.getId()) {
                    final JsonArray carte = DallEsilio.calcola(p);
                    if (!carte.equals(dallEsilio)) {
                        dallEsilio = carte;
                        final JsonObject dati = new JsonObject();
                        dati.add("giocabili", carte);
                        remote.invia("dallEsilio", dati);
                    }
                    return;
                }
            }
        } catch (final RuntimeException e) {
            System.err.println("[ponte] carte giocabili dall'esilio non calcolate: " + e);
        }
    }

    @Override
    public void setGameView(final GameView stato) {
        synchronized (STATO) {
            dallEsilio = new JsonArray(); // il client riparte da zero con lo stato completo
            super.setGameView(stato);
        }
    }

    @Override
    public void setSpectator(final IGameController spectator) {
        super.setSpectator(spectator);
        this.spettatore = spectator;
    }

    /** Il controllo dello spettatore: OK mette in pausa, Annulla cambia velocità (InputPlaybackControl di Forge). */
    public IGameController getSpettatore() {
        return spettatore;
    }

    /** Forge aspetta il giocatore: se in cima alla pila c'è una cosa sua, con «Automatica» si risolve da sola. */
    @Override
    public void alertUser() {
        super.alertUser();
        risolviDaSola();
    }

    /** Anche quando il giocatore accende «Automatica» con una sua magia già in pila. Sul thread dell'interfaccia. */
    void risolviDaSola() {
        if (controllo() instanceof PlayerControllerHuman c) {
            risoluzione.forse(c);
        }
    }

    /** Un OK di adesso era per una magia che si è appena risolta da sola? */
    boolean appenaRisoltaDaSola() {
        return risoluzione.appenaFatta();
    }

    void altroComando() {
        risoluzione.altroComando();
    }

    /**
     * Dopo il primo mulligan, gratuito a Commander, Forge chiede di mettere in fondo 0 carte (registro del beta tester,
     * 20/12/2026): non c'è niente da scegliere, quindi il ponte risponde e al client non arriva niente. I pulsanti
     * arrivano prima del testo; OK è acceso senza carte scelte solo quando non ne serve nessuna.
     */
    @Override
    public void updateButtons(final PlayerView owner, final String label1, final String label2, final boolean enable1,
                              final boolean enable2, final boolean focus1) {
        if (enable1 && controllo() instanceof PlayerControllerHuman c
                && c.getInputProxy().getInput() instanceof InputLondonMulligan m && m.getSelectedCards().isEmpty()) {
            domandaVuota = true;
            GuiBase.getInterface().invokeInEdtLater(m::selectButtonOK);
            return;
        }
        if (pagamentoImpossibile(enable1, enable2)) {
            return;
        }
        final Runnable pulsanti = () -> super.updateButtons(owner, label1, label2, enable1, enable2, focus1);
        if (siPagaDaSolo(enable1, pulsanti)) {
            return;
        }
        pulsanti.run();
    }

    /**
     * Il mana di ciò che giochi si paga da solo ({@link PagamentoDaSolo}). Forge manda i pulsanti due volte: prima con
     * «Auto» spento, poi acceso se trova come pagare, e infine il testo. I primi restano in sospeso; ai secondi si
     * decide; al testo si paga. Se resta al giocatore, pulsanti e testo partono come sempre.
     */
    private boolean siPagaDaSolo(final boolean ok, final Runnable pulsanti) {
        pulsantiInSospeso = null;
        final InputPayMana gia = daPagare;
        if (gia != null && gia == pagamentoInCorso()) {
            return true; // la stessa richiesta mostrata di nuovo mentre si paga (InputProxy.update due volte di fila)
        }
        daPagare = null;
        if (!(controllo() instanceof PlayerControllerHuman c) || !(c.getInputProxy().getInput() instanceof InputPayMana m)) {
            return false;
        }
        try {
            if (m == pagamentoDeciso) {
                return finito(c); // Forge rimanda i pulsanti prima di chiudere la richiesta
            }
            if (!PagamentoDaSolo.siPuo(c)) {
                pagamentoDeciso = m;
                return false;
            }
            if (!ok) {
                pulsantiInSospeso = pulsanti;
                return true;
            }
            pagamentoDeciso = m;
            daTenere = PagamentoDaSolo.scegli(c.getPlayer());
            if (daTenere != null) {
                daPagare = m;
                return true;
            }
        } catch (final RuntimeException e) {
            pagamentoDeciso = m;
            System.err.println("[ponte] il mana non si paga da solo: " + e);
        }
        return false;
    }

    /** Il costo è pagato e Forge sta per chiudere la richiesta: da mostrare non c'è più niente. */
    private static boolean finito(final PlayerControllerHuman c) {
        final SpellAbility pagata = c.getPlayer().getPaidForSA();
        return pagata == null || pagata.getManaCostBeingPaid() == null || pagata.getManaCostBeingPaid().isPaid();
    }

    /** Il testo di una richiesta di pagamento a cui non manca più niente («Paga il costo in mana: 0»). */
    private static boolean pagamentoFinito(final String testo) {
        return testo != null && testo.endsWith(Localizer.getInstance().getMessage("lblPayManaCost") + " 0");
    }

    /** Le fonti accese per pagare non si mostrano, se il pagamento si sta per fare da solo. */
    @Override
    public void setSelection(final Selection selezione) {
        if (daPagare == null) {
            super.setSelection(selezione);
        }
    }

    /**
     * Un effetto chiede di pagare del mana che di sicuro non hai ({@link PagamentoImpossibile}): i pulsanti non partono
     * e, all'arrivo del testo, il ponte risponde «non pago». Forge accende OK («Auto») in un secondo momento, se il suo
     * pianificatore trova come pagare: se succede il conto era sbagliato, e la domanda arriva come sempre.
     */
    private boolean pagamentoImpossibile(final boolean ok, final boolean annulla) {
        if (!(controllo() instanceof PlayerControllerHuman c) || !(c.getInputProxy().getInput() instanceof InputPayMana m)) {
            pagamentoImpossibile = null;
            return false;
        }
        if (m != pagamentoVisto) {
            pagamentoVisto = m;
            try {
                pagamentoImpossibile = !ok && annulla && PagamentoImpossibile.certo(c.getPlayer()) ? m : null;
            } catch (final RuntimeException e) {
                pagamentoImpossibile = null;
                System.err.println("[ponte] pagamento non controllato: " + e);
            }
        } else if (ok) {
            pagamentoImpossibile = null;
        }
        return pagamentoImpossibile != null;
    }

    @Override
    public void showPromptMessage(final PlayerView playerView, final String message, final CardView card) {
        if (domandaVuota) {
            domandaVuota = false;
            return;
        }
        final InputPayMana impossibile = pagamentoImpossibile;
        pagamentoImpossibile = null;
        if (impossibile != null && controllo() instanceof PlayerControllerHuman c
                && c.getInputProxy().getInput() == impossibile) {
            System.out.println("[ponte] Non puoi pagare, risposto no: " + (card == null ? "" : card.getName()));
            GuiBase.getInterface().invokeInEdtLater(impossibile::selectButtonCancel);
            return;
        }
        final InputPayMana paga = daPagare;
        if (paga != null && paga == pagamentoInCorso()) {
            if (paga == pagamentoPartito) {
                return;
            }
            pagamentoPartito = paga;
            System.out.println("[ponte] Si paga da sola: " + (card == null ? "" : card.getName()));
            // Più tardi: prima Forge finisce di mostrare questa richiesta
            GuiBase.getInterface().invokeInEdtLater(() -> {
                if (paga == pagamentoInCorso()) {
                    PagamentoDaSolo.paga(paga, ((PlayerControllerHuman) controllo()).getPlayer(), daTenere, () -> daPagare = null);
                } else {
                    daPagare = null;
                }
            });
            return;
        }
        final InputPayMana chiude = pagamentoInCorso();
        if (chiude != null && chiude == pagamentoPartito && finito((PlayerControllerHuman) controllo())) {
            return;
        }
        if (chiude == null && pagamentoFinito(message)) {
            return; // Forge è già passato oltre mentre scriveva: la richiesta lampeggerebbe con costo 0
        }
        daPagare = null;
        final Runnable pulsanti = pulsantiInSospeso;
        pulsantiInSospeso = null;
        if (pulsanti != null) {
            pagamentoDeciso = pagamentoInCorso();
            pulsanti.run();
        }
        super.showPromptMessage(playerView, message, card);
    }

    /**
     * Il giocatore ha premuto «Auto»: si paga con le stesse attenzioni di quando si paga da solo. False se deve
     * pensarci Forge come sempre, perché è un altro tipo di pagamento o c'è qualcosa da scegliere.
     */
    boolean pagaConAuto() {
        final InputPayMana m = pagamentoInCorso();
        if (m == null || m.isActivatingManaAbility()) {
            return false;
        }
        final Player chi = ((PlayerControllerHuman) controllo()).getPlayer();
        try {
            final Set<Card> tenere = PagamentoDaSolo.siSaPagare(chi, chi.getPaidForSA()) ? PagamentoDaSolo.scegli(chi) : null;
            if (tenere == null) {
                return false;
            }
            daTenere = tenere;
        } catch (final RuntimeException e) {
            System.err.println("[ponte] «Auto» lasciato a Forge: " + e);
            return false;
        }
        daPagare = m;
        pagamentoPartito = m;
        PagamentoDaSolo.paga(m, chi, daTenere, () -> daPagare = null);
        return true;
    }

    /** Il mana si sta pagando da solo: un comando di adesso userebbe una fonte in più o pagherebbe due volte. */
    boolean staPagando() {
        return daPagare != null;
    }

    private InputPayMana pagamentoInCorso() {
        return controllo() instanceof PlayerControllerHuman c && c.getInputProxy().getInput() instanceof InputPayMana m ? m : null;
    }

    private IGameController controllo() {
        final PlayerView p = io;
        return p == null ? null : getGameController(p);
    }

    // Da spettatore Forge collega anche il suo gestore di eventi locale (FControlGameEventHandler),
    // che chiama questi metodi dal thread dell'interfaccia. ProtocolGuiGame li inoltra dopo aver
    // percorso lo stato, cosa permessa solo dal thread di gioco: fuori da lì si scartano.
    // Le stesse informazioni arrivano comunque al client con gli aggiornamenti e gli eventi.
    @Override
    public void showCombat() {
        if (ThreadUtil.isGameThread()) {
            super.showCombat();
        }
    }

    @Override
    public void setCard(final CardView card) {
        if (ThreadUtil.isGameThread()) {
            super.setCard(card);
        }
    }

    @Override
    public void setPanelSelection(final CardView hostCard) {
        if (ThreadUtil.isGameThread()) {
            super.setPanelSelection(hostCard);
        }
    }

    /** Il giocatore controllato dal client, o null da spettatore. */
    public PlayerView getIo() {
        return io;
    }

    @Override
    public void openView(final TrackableCollection<PlayerView> myPlayers) {
        partita(); // da qui in poi la ricorda
        if (myPlayers != null && !myPlayers.isEmpty()) {
            io = myPlayers.get(0);
            impostaStopDiFase(io);
        }
        if (myPlayers == null && getForwarder() == null) {
            final Game partita = partitaInCorso.get();
            if (partita != null) {
                final GameEventForwarder inoltro = new GameEventForwarder(this);
                setForwarder(inoltro);
                partita.subscribeToEvents(inoltro);
            }
        }
        super.openView(myPlayers);
    }

    /**
     * Stop di fase come le preferenze di Forge (FPref.PHASES_HUMAN per il proprio turno, PHASES_AI per
     * quello dell'avversario): nelle fasi senza stop la priorità passa da sola se non succede nulla.
     */
    private void impostaStopDiFase(final PlayerView umano) {
        final IGameController controllo = getGameController(umano);
        if (controllo == null || getGameView() == null) {
            return;
        }
        final ForgePreferences prefs = FModel.getPreferences();
        final PhaseType[] fasi = PhaseType.values();
        for (final PlayerView diTurno : getGameView().getPlayers()) {
            final FPref[] stop = diTurno.equals(umano) ? FPref.PHASES_HUMAN : FPref.PHASES_AI;
            // FPref.PHASES_* segue l'ordine di PhaseType da UPKEEP a CLEANUP, senza UNTAP
            for (int i = 0; i < stop.length; i++) {
                final PhaseType fase = fasi[PhaseType.UPKEEP.ordinal() + i];
                controllo.sendYieldUpdate(new YieldUpdate.SkipPhase(diTurno, fase, !prefs.getPrefBoolean(stop[i])));
            }
            controllo.sendYieldUpdate(new YieldUpdate.SkipPhase(diTurno, PhaseType.UNTAP, true));
        }
    }
}
