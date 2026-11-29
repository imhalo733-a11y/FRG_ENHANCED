# FRG_ENHANCED — istruzioni per le sessioni Claude

Questo file è il punto d'ingresso: le regole vere sono negli altri documenti del repository, che restano la fonte di verità.

## Prima di qualsiasi lavoro
1. Leggi, in ordine: `EMERGENCY.md`, `AGENTS.md`, `docs/STATO_PROGETTO.md`, `docs/PIANO.md`, `docs/PIPELINE_SVILUPPO.md`.
2. Leggi la GitHub Issue indicata dal responsabile, con i commenti.
3. Se il submodule non è inizializzato: `git submodule update --init --depth 1`.

## Regole che non si negoziano
- **Mai modificare `forge/`.** Si aggiorna solo il commit del submodule, con una PR dedicata.
- Branch `tipo/numero-descrizione` (`funzione/`, `correzione/`, `doc/`, `manutenzione/`); commit e PR `tipo: cosa cambia`, al presente, in italiano.
- Branch dedicato dall'ultimo `main`; mai commit diretti su `main`.
- **Merge solo con CI `Verifica` verde sullo SHA esatto della PR**, alle condizioni di `docs/PIPELINE_SVILUPPO.md`. CI rossa: diagnosi e correzione, mai merge.
- Mai saltare, disattivare o indebolire un test o un controllo della CI per ottenere il verde.
- Rispetta la fase corrente; niente funzioni di fasi successive.
- Spiega in italiano semplice cosa hai fatto e perché: il responsabile non scrive Java né GDScript, ma deve capire ogni pezzo.
- Chiedi prima soltanto: mockup e scelte di design visibili, contatti con il team o la community di Forge, PR verso Forge, cambio di visibilità del repository, distribuzione di build ad altre persone, servizi a pagamento.
- Dopo ogni merge: resoconto sintetico (esito, PR/SHA, cosa è cambiato, cosa verificare).
