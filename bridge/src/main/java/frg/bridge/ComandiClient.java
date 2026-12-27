package frg.bridge;

import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import forge.card.MagicColor;
import forge.game.GameView;
import forge.game.card.CardView;
import forge.game.player.PlayerView;
import forge.game.spellability.StackItemView;
import forge.gamemodes.match.YieldUpdate;
import forge.gui.GuiBase;
import forge.interfaces.IGameController;
import forge.localinstance.properties.ForgePreferences.FPref;
import forge.trackable.TrackableTypes;

import java.util.function.Consumer;

/**
 * Messaggi dal client al ponte (Fase 4): comandi del giocatore e risposte alle richieste.
 *
 * Un comando diventa una chiamata a IGameController di Forge (selectCard, selectButtonOk...),
 * eseguita sul thread dell'interfaccia del ponte come fa l'interfaccia desktop di Forge (rischio R6).
 * Il client non decide nulla: se il clic non è valido, Forge lo ignora o lo segnala.
 */
final class ComandiClient {

    private final GuiPonte gui;
    private final RichiesteBloccanti richieste;
    private final Consumer<Runnable> threadInterfaccia;
    private final Runnable allAbbandono;

    ComandiClient(final GuiPonte gui, final RichiesteBloccanti richieste) {
        this(gui, richieste, r -> GuiBase.getInterface().invokeInEdtLater(r), null);
    }

    /** @param allAbbandono cosa fare quando il giocatore abbandona ({@link Uscita}, oppure {@link Persona} fra più persone) */
    ComandiClient(final GuiPonte gui, final RichiesteBloccanti richieste, final Runnable allAbbandono) {
        this(gui, richieste, r -> GuiBase.getInterface().invokeInEdtLater(r), allAbbandono);
    }

    private ComandiClient(final GuiPonte gui, final RichiesteBloccanti richieste, final Consumer<Runnable> threadInterfaccia,
                          final Runnable allAbbandono) {
        this.gui = gui;
        this.richieste = richieste;
        this.threadInterfaccia = threadInterfaccia;
        this.allAbbandono = allAbbandono;
    }

    /** Un messaggio JSON arrivato dal client (thread del WebSocket). */
    void ricevi(final String testo) {
        final JsonObject m = JsonParser.parseString(testo).getAsJsonObject();
        if (m.get("v").getAsInt() != JsonRemote.VERSIONE_PROTOCOLLO) {
            throw new IllegalArgumentException("versione del protocollo " + m.get("v"));
        }
        final JsonObject dati = m.has("dati") && m.get("dati").isJsonObject() ? m.getAsJsonObject("dati") : new JsonObject();
        switch (m.get("tipo").getAsString()) {
            case "comando" -> esegui(dati);
            case "risposta" -> richieste.risposta(dati);
            default -> throw new IllegalArgumentException("tipo sconosciuto " + m.get("tipo"));
        }
    }

    private void esegui(final JsonObject d) {
        final PlayerView io = gui.getIo();
        if (io == null) {
            throw new IllegalStateException("nessun giocatore controllato dal client (partita da spettatore)");
        }
        final IGameController c = gui.getGameController(io);
        final String azione = d.get("azione").getAsString();
        if (!azione.equals("ok")) {
            threadInterfaccia.accept(gui::altroComando);
        }
        switch (azione) {
            case "carta" -> {
                final CardView carta = carta(d.get("id").getAsInt());
                gioca(() -> c.selectCard(carta, null, null));
            }
            case "giocatore" -> {
                final PlayerView g = giocatore(d.get("id").getAsInt());
                gioca(() -> c.selectPlayer(g, null));
            }
            case "pila" -> {
                final StackItemView oggetto = oggettoInPila(d.get("id").getAsInt());
                gioca(() -> c.selectStackItem(oggetto));
            }
            case "ok" -> gioca(() -> {
                if (gui.appenaRisoltaDaSola()) {
                    gui.flashIncorrectAction();
                } else if (!gui.pagaConAuto()) {
                    c.selectButtonOk();
                }
            });
            case "annulla" -> gioca(c::selectButtonCancel);
            case "attaccaConTutti" -> gioca(c::alphaStrike);
            case "mana" -> {
                final byte colore = colore(d.get("colore").getAsString());
                gioca(() -> c.useMana(colore));
            }
            case "abbandona" -> {
                if (allAbbandono != null) {
                    allAbbandono.run();
                    return;
                }
                // Come quando il client si scollega: prima si sbloccano le richieste in attesa (per esempio la mano
                // iniziale), altrimenti il motore resterebbe fermo ad aspettare e la resa non arriverebbe mai
                richieste.chiudi();
                threadInterfaccia.accept(c::concede);
            }
            case "passaggioAutomatico" -> {
                // Preferenza di Forge «passa se non hai azioni» (YIELD_AUTO_PASS_NO_ACTIONS), solo per
                // questo giocatore. Forge decide da solo se hai qualcosa da giocare; accesa a priorità
                // già in corso, passa subito se non hai niente.
                final String attivo = String.valueOf(d.get("attivo").getAsBoolean());
                // La stessa scelta fa risolvere da sole le proprie magie e abilità (RisoluzioneDaSola).
                threadInterfaccia.accept(() -> {
                    c.applyYieldUpdate(new YieldUpdate.SetYieldPref(FPref.YIELD_AUTO_PASS_NO_ACTIONS, attivo));
                    gui.risolviDaSola();
                });
            }
            default -> throw new IllegalArgumentException("azione sconosciuta " + azione);
        }
    }

    /** Un comando di gioco. Mentre il mana si paga da solo non vale: era per la richiesta di prima. */
    private void gioca(final Runnable azione) {
        threadInterfaccia.accept(() -> {
            if (gui.staPagando()) {
                gui.flashIncorrectAction();
            } else {
                azione.run();
            }
        });
    }

    private CardView carta(final int id) {
        final GameView gv = gui.getGameView();
        final CardView c = gv == null ? null : gv.getTracker().getObj(TrackableTypes.CardViewType, id);
        if (c == null) {
            throw new IllegalArgumentException("carta sconosciuta " + id);
        }
        return c;
    }

    /** Un oggetto della pila (magia o abilità) da scegliere come bersaglio: conta l'oggetto, non la sua carta. */
    private StackItemView oggettoInPila(final int id) {
        final GameView gv = gui.getGameView();
        if (gv != null && gv.getStack() != null) {
            for (final StackItemView o : gv.getStack()) {
                if (o.getId() == id) {
                    return o;
                }
            }
        }
        throw new IllegalArgumentException("oggetto della pila sconosciuto " + id);
    }

    private PlayerView giocatore(final int id) {
        final GameView gv = gui.getGameView();
        if (gv != null) {
            for (final PlayerView p : gv.getPlayers()) {
                if (p.getId() == id) {
                    return p;
                }
            }
        }
        throw new IllegalArgumentException("giocatore sconosciuto " + id);
    }

    /** Colore del mana dalla riserva: W, U, B, R, G oppure C (incolore). */
    static byte colore(final String lettera) {
        return switch (lettera) {
            case "W" -> MagicColor.WHITE;
            case "U" -> MagicColor.BLUE;
            case "B" -> MagicColor.BLACK;
            case "R" -> MagicColor.RED;
            case "G" -> MagicColor.GREEN;
            case "C" -> MagicColor.COLORLESS;
            default -> throw new IllegalArgumentException("colore sconosciuto " + lettera);
        };
    }
}
