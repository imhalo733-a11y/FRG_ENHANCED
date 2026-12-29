package frg.bridge;

import forge.game.Game;
import forge.game.card.Card;
import forge.game.trigger.Trigger;
import forge.game.trigger.TriggerType;
import forge.game.zone.ZoneType;

import java.util.HashMap;
import java.util.IdentityHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * Mentre l'IA pensa, le condizioni delle abilità di combattimento si controllano una volta sola.
 *
 * Partita del responsabile del 27/12/2026 (0.7.0-alpha.61, seme 950967171): dal turno 21, appena giocato Nogi, Draco-Zealot
 * («quando attacca, se controlli tre o più Draghi…»), l'IA si fermava 5 secondi quasi a ogni fase. Per prevedere un
 * combattimento, {@code ComputerUtilCombat.combatTriggerWillTrigger} ricontrolla la condizione per ogni coppia attaccante e
 * bloccante, contando ogni volta le carte in campo, prima ancora di guardare se l'abilità riguarda quella creatura.
 * Finito il tempo, l'IA passa senza giocare e senza attaccare.
 *
 * Il campo non cambia mentre l'IA pensa, quindi la risposta è sempre la stessa: qui la si chiede a Forge una volta e, fino a
 * {@link #close()}, al posto della condizione si mette quella risposta. Le scelte dell'IA restano identiche.
 *
 * Da togliere quando il submodule include una versione di Forge che guarda prima se l'abilità riguarda la creatura.
 */
final class CondizioniFerme implements AutoCloseable {
    /** Le sole abilità che Forge guarda per prevedere un combattimento. */
    private static final Set<TriggerType> DI_COMBATTIMENTO = Set.of(TriggerType.Attacks, TriggerType.AttackerUnblocked,
            TriggerType.Blocks, TriggerType.AttackerBlocked, TriggerType.AttackerBlockedByCreature, TriggerType.DamageDone);
    /** Le condizioni che contano carte: le altre (vita, giorno e notte…) costano poco e restano come sono. */
    private static final List<String> CHE_CONTANO = List.of("IsPresent", "IsPresent2", "CheckSVar", "CheckDefinedPlayer");
    /**
     * La risposta già data, scritta come una condizione sulla vita, sempre vera o sempre falsa: Forge la legge prima di
     * quelle che contano e costa quasi niente. Resta una condizione, perché l'IA guarda anche se l'abilità ne ha una.
     */
    private static final Map<String, String> SEMPRE = Map.of("LifeTotal", "You", "LifeAmount", "GE-1000000");
    private static final Map<String, String> MAI = Map.of("LifeTotal", "You", "LifeAmount", "LT-1000000");

    /** Per ogni abilità toccata, i valori di prima (null se non c'erano). */
    private final Map<Trigger, Map<String, String>> daRimettere = new IdentityHashMap<>();

    CondizioniFerme(final Game game) {
        for (final ZoneType zona : List.of(ZoneType.Battlefield, ZoneType.Command)) {
            for (final Card carta : game.getCardsIn(zona)) {
                for (final Trigger t : carta.getTriggers()) {
                    if (DI_COMBATTIMENTO.contains(t.getMode()) && CHE_CONTANO.stream().anyMatch(t::hasParam)
                            && !daRimettere.containsKey(t)) {
                        ferma(t, t.requirementsCheck(game));
                    }
                }
            }
        }
    }

    private void ferma(final Trigger t, final boolean vera) {
        final Map<String, String> prima = new HashMap<>();
        CHE_CONTANO.forEach(nome -> prima.put(nome, t.getParam(nome)));
        SEMPRE.keySet().forEach(nome -> prima.put(nome, t.getParam(nome)));
        daRimettere.put(t, prima);
        CHE_CONTANO.forEach(t::removeParam);
        (vera ? SEMPRE : MAI).forEach(t::putParam);
    }

    /** Rimette le condizioni vere: da qui in poi la partita va avanti e possono cambiare. */
    @Override
    public void close() {
        daRimettere.forEach((t, prima) -> prima.forEach((nome, valore) -> {
            if (valore == null) {
                t.removeParam(nome);
            } else {
                t.putParam(nome, valore);
            }
        }));
        daRimettere.clear();
    }
}
