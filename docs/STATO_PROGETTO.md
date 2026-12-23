# Stato del progetto FRG_ENHANCED

Aggiornato il 23/12/2026. Una pagina: che cosa è in corso **adesso**. Che cosa è già uscito sta in `CHANGELOG.md`, che cosa uscirà con il prossimo zip in `novita/`, le decisioni di progetto in `docs/PIANO.md`, le cose da fare nelle GitHub Issues.

## Oggi

- **Si gioca:** Umano contro IA, Commander da 1 a 3 avversari, con i mazzi precostruiti di Forge o i propri. La versione è in `VERSION`.
- **Fase 8, veste grafica:** codice completo. Tavolo 3D (Issue #114) e schermate fuori dalla partita (Issue #124) sono nello stile dei mockup in `docs/mockup/`. Per chiuderla manca una partita a 4 completa del responsabile.
- **Fase 9, online:** avviata dal responsabile il 23/12/2026 in parallelo alla Fase 8, solo per il primo pezzo, fatto nella 0.7.0-alpha.51: più persone nella stessa partita, in locale (Issue #132). Rete vera, schermate per ospitare ed entrare e riconnessione vanno approvate dal responsabile.
- **Fluidità sui PC deboli:** tavolo più leggero e Java in secondo piano (0.7.0-alpha.52 e alpha.53). Misurato solo nel cloud: il registro della prossima partita sul portatile del responsabile dirà quanto è fluido davvero.
- **Difetto aperto:** errore raro a fine partita fra sole IA, che può far fallire la `Verifica` a caso (Issue #111).

## Da sapere

- Forge: submodule `forge/` fissato su `Card-Forge/forge@34fa21c` (30/11/2026, versione 2.0.17-SNAPSHOT).
- Responsabile e titolare: Daniele Diciolla. Licenze in `LICENZE.md`: client tutti i diritti riservati, ponte e resto GPL-3.0.
- Il responsabile prova su Windows con `GIOCA.bat`, che scarica `main`. Fino all'8 gennaio 2027 usa un portatile poco potente e prova con lo zip.
- Dopo ogni sua partita si legge il registro in `registri/` (`docs/PONTE.md`).

## Quando si aggiorna

Quando un lavoro comincia, finisce o cambia direzione. Non a ogni PR.
