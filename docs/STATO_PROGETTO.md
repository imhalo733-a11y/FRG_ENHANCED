# Stato del progetto FRG_ENHANCED

Fotografia aggiornata al 29/11/2026. Descrive lo stato corrente; le attività future sono nelle GitHub Issues.

## Riferimenti correnti

- Versione: **0.0.0** (nessun eseguibile ancora).
- **Fase corrente: 2 — Ponte in sola lettura** (vedi `docs/PIANO.md`, sezione 6; Issue #3).
- Forge: submodule `forge/` fissato su `Card-Forge/forge@34fa21c` (30/11/2026, versione 2.0.17-SNAPSHOT).
- Fonte di verità: repository GitHub, branch `main`. Backlog: GitHub Issues.
- Responsabile e titolare: Daniele Diciolla. Licenza GPL-3.0.

## Fatto

- 29/11/2026 — Fase 1 chiusa (Issue #2):
  - `docs/IGUIGAME.md`: tutti i metodi di `IGuiGame` classificati con riferimento al codice; scoperta di `ProtocolGuiGame`/`IRemote`, che riduce il ponte a un trasporto; 8 rischi (R1-R8), tra cui le informazioni nascoste non filtrate.
  - `protocol/README.md`: bozza v0 del protocollo di stato; `protocol/esempi/`: messaggi reali da una partita di 9 turni registrata con una sonda (576 messaggi, nessun errore).
- 29/11/2026 — Fase 0 chiusa:
  - Forge compilato da sorgente sul PC Windows del responsabile (IntelliJ IDEA, JDK 17 Liberica, Maven incluso): BUILD SUCCESS.
  - Moduli `forge-core`, `forge-game`, `forge-ai`, `forge-gui` compilati nell'ambiente cloud con `mvn -pl forge-gui -am install -DskipTests` (circa 2 minuti).
  - Repository impostato: submodule di Forge, documentazione, modelli di Issue e PR, CI `Verifica`.

## Decisioni operative

- Le decisioni di progetto sono in `docs/PIANO.md`, sezione 3.
- Pipeline e regola di merge: `docs/PIPELINE_SVILUPPO.md`.

## Ambiente del responsabile

- PC Windows con IntelliJ IDEA (versione unificata 2026.3, funzioni gratuite; prova di Ultimate attiva, tornerà alla versione gratuita da sola).
- Copia di prova di Forge in `C:\ForgeSviluppo\forge-prova`, usata solo per la verifica della Fase 0: non è una copia di lavoro del progetto.
