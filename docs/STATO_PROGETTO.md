# Stato del progetto FRG_ENHANCED

Fotografia aggiornata al 29/11/2026. Descrive lo stato corrente; le attività future sono nelle GitHub Issues.

## Riferimenti correnti

- Versione: **0.2.0-alpha.2** (ponte in sola lettura e client Godot spettatore).
- **Fase corrente: 3 — Client Godot spettatore** (vedi `docs/PIANO.md`, sezione 6; Issue #4). Mockup del tavolo approvato il 29/11/2026: `docs/MOCKUP_TAVOLO.md`. Client pronto e provato nella CI (`docs/CLIENT.md`); la fase si chiude quando il responsabile segue una partita intera sul suo PC.
- Forge: submodule `forge/` fissato su `Card-Forge/forge@34fa21c` (30/11/2026, versione 2.0.17-SNAPSHOT).
- Fonte di verità: repository GitHub, branch `main`. Backlog: GitHub Issues.
- Responsabile e titolare: Daniele Diciolla. Licenza GPL-3.0.

## Fatto

- 29/11/2026 — Fase 3, client pronto (Issue #4, ancora aperta), versione 0.2.0-alpha.1:
  - client Godot 4.7 in `client/` (`docs/CLIENT.md`) con il layout del mockup approvato;
  - CI: il client segue senza finestre una partita di 68 turni fino al vincitore, senza errori di script, con zone coerenti e nessuna carta coperta con dati; due foto del tavolo scritte nel registro;
  - `AVVIA_PONTE.bat` per Windows, non ancora provato su un PC Windows.

- 29/11/2026 — Fase 2 chiusa (Issue #3), versione 0.1.0-alpha.1:
  - ponte in `bridge/` (`docs/PONTE.md`): Forge senza finestre, `ProtocolGuiGame` con un `IRemote` JSON, WebSocket su localhost, filtro delle informazioni nascoste;
  - client di prova a riga di comando e test automatico nella CI: partita IA contro IA di 68 turni fino al vincitore, 850 messaggi, nessuna fuga di informazioni, zone coerenti;
  - rischi R1, R4, R5, R6 di `docs/IGUIGAME.md` risolti.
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
