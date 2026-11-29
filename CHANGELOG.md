# Registro delle modifiche

Le versioni seguono le regole di `docs/PIPELINE_SVILUPPO.md`, sezione «Versioni».

## 0.1.0-alpha.1 — 29/11/2026

- Primo eseguibile: il ponte. Avvia Forge senza finestre, gli fa giocare una partita IA contro IA e la trasmette in JSON su WebSocket, solo su questo PC.
- Le carte che il giocatore non può vedere (mano, grimorio) arrivano senza nome né testo.
- Client di prova a riga di comando che stampa la partita in modo leggibile.
- La CI gioca una partita completa a ogni modifica e controlla che non escano informazioni nascoste.

## 0.0.0 — 29/11/2026

- Impostazione del progetto: Forge come submodule, documentazione, modelli di Issue e PR, CI `Verifica`. Nessun eseguibile.
