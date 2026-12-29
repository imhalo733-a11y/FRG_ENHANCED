# Stato del progetto FRG_ENHANCED

Aggiornato il 29/12/2026. Una pagina: che cosa è in corso **adesso**. Che cosa è già uscito sta in `CHANGELOG.md`, che cosa uscirà con il prossimo zip in `novita/`, le decisioni di progetto in `docs/PIANO.md`, le cose da fare nelle GitHub Issues.

## Oggi

- **Piano fino a gennaio, deciso dal responsabile il 26/12/2026:** l'ultimo zip dell'anno lo prova lui, poi il suo amico. È la 0.7.0-alpha.64, che sostituisce la alpha.63 e corregge due difetti: le carte giocabili dalla cima del mazzo e le pause lunghe dell'IA; si raccolgono i pareri e dall'8-9 gennaio 2027 si riprende con la beta, sul PC di casa. Fino ad allora solo tavolo e difetti delle sue partite; le idee nuove vanno in lista per dopo la beta.
- **Si gioca:** Umano contro IA, Commander da 1 a 3 avversari, con i mazzi precostruiti di Forge o i propri. La versione è in `VERSION`.
- **Fase 8, veste grafica:** codice completo. Tavolo 3D (Issue #114) e schermate fuori dalla partita (Issue #124) sono nello stile dei mockup in `docs/mockup/`. Per chiuderla manca una partita a 4 completa del responsabile.
- **Fase 9, online: accantonata** dal responsabile il 23/12/2026, dopo il secondo pezzo. La carta «Online» non è più nel menu (come riaccenderla: `docs/CLIENT.md`). Resta nel codice ciò che è fatto: più persone nella stessa partita (Issue #132), «Ospita», «Entra» e il collegamento con l'invito (Issue #138), provato fra due giochi sullo stesso computer e mai fra due case. Non si aggiunge altro finché non la riapre lui. Da lì si riparte con la prova fra due case e la scelta su chi si scollega a metà partita; condizione: non deve costare soldi.
- **Fluidità sui PC deboli:** tavolo più leggero, Java in secondo piano e memoria scelta dal gioco secondo il PC (0.7.0-alpha.52, alpha.53 e alpha.55). Misurato solo nel cloud: il registro della prossima partita sul portatile del responsabile dirà quanto è fluido davvero.
- **Difetto aperto:** errore raro a fine partita fra sole IA, che può far fallire la `Verifica` a caso (Issue #111).

## Da sapere

- Forge: submodule `forge/` fissato su `Card-Forge/forge@34fa21c` (30/11/2026, versione 2.0.17-SNAPSHOT).
- Responsabile e titolare: Daniele Diciolla. Licenze in `LICENZE.md`: client tutti i diritti riservati, ponte e resto GPL-3.0.
- Il responsabile prova su Windows con `GIOCA.bat`, che scarica `main`. Fino all'8 gennaio 2027 usa un portatile poco potente e prova con lo zip.
- Dopo ogni sua partita si legge il registro in `registri/` (`docs/PONTE.md`).

## Quando si aggiorna

Quando un lavoro comincia, finisce o cambia direzione. Non a ogni PR.
