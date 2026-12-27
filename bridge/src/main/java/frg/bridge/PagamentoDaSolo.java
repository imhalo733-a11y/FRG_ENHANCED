package frg.bridge;

import forge.ai.AiCardMemory;
import forge.ai.AiController;
import forge.ai.ComputerUtilMana;
import forge.ai.PlayerControllerAi;
import forge.game.Game;
import forge.game.ability.ApiType;
import forge.game.card.Card;
import forge.game.cost.CostPart;
import forge.game.cost.CostPartMana;
import forge.game.cost.CostPayEnergy;
import forge.game.cost.CostPayLife;
import forge.game.cost.CostRemoveCounter;
import forge.game.cost.CostSacrifice;
import forge.game.cost.CostTap;
import forge.game.mana.ManaCostBeingPaid;
import forge.game.player.Player;
import forge.game.spellability.SpellAbility;
import forge.game.zone.ZoneType;
import forge.gamemodes.match.input.InputPayMana;
import forge.localinstance.properties.ForgePreferences.FPref;
import forge.player.PlayerControllerHuman;

import java.util.ArrayList;
import java.util.Collection;
import java.util.EnumSet;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

/**
 * Con «Automatica» il mana di una magia o di un'abilità si paga da solo, come in Arena (richiesta del responsabile del
 * 26/12/2026: «senza dover premere paga in automatico»).
 *
 * Paga Forge, con lo stesso pianificatore del pulsante «Auto» (ComputerUtilMana). Il ponte gli dice soltanto quali
 * fonti non toccare, se si può pagare anche senza:
 * - quelle che si consumano (un Tesoro) o che costano altro (sacrificare una creatura);
 * - quelle che servono per lanciare dopo un'altra carta che hai in mano, in esilio o il comandante. Forge da solo guarda
 *   i colori della mano ma non il comandante, e non controlla che la seconda carta resti davvero pagabile;
 * - la terra o la creatura che la magia sta per migliorare ({@link #bersagliDaTenere}).
 *
 * Resta la richiesta di sempre quando c'è qualcosa da decidere: vedi {@link #siPuo} e {@link #scegli}.
 */
final class PagamentoDaSolo {

    /** Effetti che lasciano in campo il bersaglio e lo rendono più utile da stappato: aure, equipaggiamenti, bonus. */
    private static final Set<ApiType> MIGLIORANO = EnumSet.of(ApiType.Attach, ApiType.Animate, ApiType.Pump,
            ApiType.PutCounter, ApiType.Protection);

    private PagamentoDaSolo() {
    }

    /**
     * Il pagamento in corso è di quelli che si fanno da soli? No se:
     * - «Automatica» è spenta: con «Completa» le terre si scelgono a mano;
     * - non è il costo di una magia o di un'abilità che stai giocando, ma una domanda («puoi pagare», «a meno che
     *   paghi», la tassa per attaccare): pagare è la risposta;
     * - l'abilità adesso non farebbe nulla (Spinerock Knoll): l'avviso è in quella richiesta;
     * - si può pagare con i punti vita, o la carta guarda con quale mana la paghi.
     */
    static boolean siPuo(final PlayerControllerHuman controllo) {
        final Player io = controllo.getPlayer();
        final SpellAbility pagata = io.getPaidForSA();
        return controllo.getYieldController().getBoolPref(FPref.YIELD_AUTO_PASS_NO_ACTIONS) && siSaPagare(io, pagata);
    }

    /** Come {@link #siPuo}, senza guardare «Automatica»: vale anche quando è il giocatore a premere «Auto». */
    static boolean siSaPagare(final Player io, final SpellAbility pagata) {
        if (pagata == null || pagata.getManaCostBeingPaid() == null || io.getGame().getStack().isResolving()) {
            return false;
        }
        if (!pagata.isSpell() && (!pagata.isActivatedAbility() || pagata.isManaAbility()
                || pagata.getConditions() != null && !pagata.metConditions())) {
            return false;
        }
        return !pagata.getManaCostBeingPaid().containsPhyrexianMana() && !io.hasKeyword("PayLifeInsteadOf:B")
                && !pagata.tracksManaSpent();
    }

    /**
     * Le fonti da non toccare per pagare ciò che si sta pagando, o null se deve scegliere il giocatore: si paga solo
     * perdendo qualcos'altro (una creatura, una terra, una carta della mano). Solo lettura.
     */
    static Set<Card> scegli(final Player io) {
        final SpellAbility pagata = io.getPaidForSA();
        return scegli(io, pagata, pagata.getManaCostBeingPaid());
    }

    static Set<Card> scegli(final Player io, final SpellAbility pagata, final ManaCostBeingPaid costo) {
        final Set<Card> care = new HashSet<>();
        final Set<Card> siConsumano = new HashSet<>();
        for (final ZoneType zona : List.of(ZoneType.Battlefield, ZoneType.Hand, ZoneType.Command)) {
            for (final Card c : io.getCardsIn(zona).threadSafeIterable()) {
                for (final SpellAbility sa : InputPayMana.getAllManaAbilities(c, io)) {
                    if (costaAltro(sa)) {
                        care.add(c);
                    } else if (sa.getPayCosts().hasSpecificCostType(CostSacrifice.class)) {
                        siConsumano.add(c);
                    }
                }
            }
        }
        siConsumano.addAll(care);
        final Set<Card> bersagli = bersagliDaTenere(io, pagata);
        // Dal più prudente: prima si rinuncia a tenere il bersaglio, poi i Tesori
        for (final Set<Card> base : List.of(unione(siConsumano, bersagli), siConsumano, unione(care, bersagli), care)) {
            final Collection<Card> usate = piano(io, pagata, costo, base);
            if (usate != null) {
                return usate.stream().anyMatch(care::contains) ? null : tieniPerDopo(io, pagata, costo, base, usate);
            }
        }
        return null;
    }

    private static Set<Card> unione(final Set<Card> a, final Set<Card> b) {
        final Set<Card> r = new HashSet<>(a);
        r.addAll(b);
        return r;
    }

    /**
     * I tuoi permanenti che questa magia o abilità sta per migliorare. Il bersaglio si sceglie prima di pagare: tappare
     * per il mana proprio la terra che si sta incantando vuol dire non poterla usare fino al turno dopo (segnalazione
     * del beta tester, 27/12/2026). Forge ci pensa solo per poche carte e per le IA vere. Se l'effetto stappa il
     * bersaglio non si tiene niente: usarlo prima non costa nulla.
     */
    static Set<Card> bersagliDaTenere(final Player io, final SpellAbility pagata) {
        final Set<Card> r = new HashSet<>();
        for (SpellAbility sa = pagata; sa != null; sa = sa.getSubAbility()) {
            if (sa.getApi() == ApiType.Untap) {
                return Set.of();
            }
            if (sa.usesTargeting() && MIGLIORANO.contains(sa.getApi())) {
                for (final Card c : sa.getTargets().getTargetCards()) {
                    if (c.getController() == io && c.isInPlay()) {
                        r.add(c);
                    }
                }
            }
        }
        return r;
    }

    /** Fra il piano di Forge e quelli che risparmiano le fonti di una carta che si perderebbe, il migliore. */
    private static Set<Card> tieniPerDopo(final Player io, final SpellAbility pagata, final ManaCostBeingPaid costo,
                                          final Set<Card> base, final Collection<Card> usate) {
        final List<SpellAbility> dopo = new ArrayList<>();
        final List<Collection<Card>> fonti = new ArrayList<>();
        for (final SpellAbility sa : altreCarte(io, pagata)) {
            final Collection<Card> servono = piano(io, sa, costo(io, sa), Set.of());
            if (servono != null) {
                dopo.add(sa);
                fonti.add(servono);
            }
        }
        Set<Card> migliore = base;
        int restano = quanteRestano(io, dopo, usate);
        for (int i = 0; i < dopo.size() && restano < dopo.size(); i++) {
            final Set<Card> tenute = new HashSet<>(base);
            tenute.addAll(fonti.get(i));
            final Collection<Card> altroPiano = piano(io, pagata, costo, tenute);
            if (altroPiano == null) {
                continue;
            }
            final int n = quanteRestano(io, dopo, altroPiano);
            if (n > restano) {
                restano = n;
                migliore = tenute;
            }
        }
        return migliore;
    }

    /** Quante di queste carte si potrebbero ancora lanciare (una alla volta) senza le fonti usate. */
    private static int quanteRestano(final Player io, final List<SpellAbility> carte, final Collection<Card> usate) {
        final Set<Card> senza = new HashSet<>(usate);
        return (int) carte.stream().filter(sa -> piano(io, sa, costo(io, sa), senza) != null).count();
    }

    /** Le altre magie che potresti lanciare: dalla mano, dall'esilio se te lo permette un effetto, e il comandante. */
    private static List<SpellAbility> altreCarte(final Player io, final SpellAbility pagata) {
        final List<SpellAbility> r = new ArrayList<>();
        for (final ZoneType zona : List.of(ZoneType.Command, ZoneType.Hand, ZoneType.Exile)) {
            for (final Card c : io.getCardsIn(zona).threadSafeIterable()) {
                if (c == pagata.getHostCard() || zona == ZoneType.Command && !c.isCommander()
                        || zona == ZoneType.Exile && c.mayPlay(io).isEmpty()) {
                    continue;
                }
                final SpellAbility magia = c.getFirstSpellAbility();
                if (magia != null && magia.isSpell() && magia.getPayCosts() != null && magia.getPayCosts().hasManaCost()) {
                    r.add(magia.copy(io)); // il calcolo non tocca la magia vera
                }
            }
        }
        return r;
    }

    /** Il costo di adesso, con la tassa del comandante e gli sconti. */
    private static ManaCostBeingPaid costo(final Player io, final SpellAbility sa) {
        return ComputerUtilMana.calculateManaCost(sa.getPayCosts(), sa, io, true, 0, false);
    }

    /** Le carte che Forge userebbe per pagare senza toccare «tenute», o null se così non si paga. */
    static Collection<Card> piano(final Player io, final SpellAbility sa, final ManaCostBeingPaid costo, final Set<Card> tenute) {
        final List<Collection<Card>> r = new ArrayList<>(1);
        io.runWithController(() -> r.add(ComputerUtilMana.getManaSourcesToPayCost(new ManaCostBeingPaid(costo), sa, io, false)),
                new Cassiere(io, tenute));
        return r.get(0);
    }

    /** Paga davvero, come «Auto» (InputPayMana.onOk), poi avvisa e dice alla richiesta di guardare se è pagata. */
    static void paga(final InputPayMana richiesta, final Player io, final Set<Card> tenute, final Runnable fatto) {
        final SpellAbility pagata = io.getPaidForSA();
        io.getGame().getAction().invoke(() -> {
            try {
                io.runWithController(() -> ComputerUtilMana.payManaCost(pagata.getManaCostBeingPaid(), pagata, io, false),
                        new Cassiere(io, tenute));
            } finally {
                fatto.run();
                richiesta.showMessage();
            }
        });
    }

    /**
     * Usare questa fonte costa qualcosa che il giocatore vuole scegliere da sé? No se si tappa, se costa altro mana
     * (Signet), un punto vita, energia o un suo segnalino, o se è un artefatto fatto per essere consumato (Tesoro).
     */
    private static boolean costaAltro(final SpellAbility sa) {
        final Card c = sa.getHostCard();
        for (final CostPart p : sa.getPayCosts().getCostParts()) {
            final boolean normale = p instanceof CostTap || p instanceof CostPartMana || p instanceof CostPayEnergy
                    || p instanceof CostPayLife && "1".equals(p.getAmount())
                    || p instanceof CostRemoveCounter && p.payCostFromSource()
                    || p instanceof CostSacrifice && p.payCostFromSource() && c.isArtifact() && !c.isCreature() && !c.isLand();
            if (!normale) {
                return true;
            }
        }
        return false;
    }

    /**
     * Chi paga al posto del giocatore. È quello di Forge (InputPayMana.runAsAi), ma per lui le fonti «tenute» sono già
     * impegnate in un altro costo: ComputerUtilMana salta quelle ricordate in PAYS_TAP_COST. L'insieme vero si svuota a
     * ogni pagamento, per questo si risponde da qui.
     */
    private static final class Cassiere extends PlayerControllerAi {
        private final AiController ragioniere;

        Cassiere(final Player io, final Set<Card> tenute) {
            super(io.getGame(), io, io.getOriginalLobbyPlayer());
            ragioniere = new Ragioniere(io, io.getGame(), tenute);
        }

        @Override
        public AiController getAi() {
            return ragioniere == null ? super.getAi() : ragioniere;
        }
    }

    private static final class Ragioniere extends AiController {
        private final AiCardMemory memoria;

        Ragioniere(final Player io, final Game partita, final Set<Card> tenute) {
            super(io, partita);
            memoria = new AiCardMemory() {
                @Override
                public boolean isRememberedCard(final Card c, final MemorySet insieme) {
                    return insieme == MemorySet.PAYS_TAP_COST && tenute.contains(c) || super.isRememberedCard(c, insieme);
                }
            };
        }

        @Override
        public AiCardMemory getCardMemory() {
            return memoria == null ? super.getCardMemory() : memoria;
        }
    }
}
