# Registro delle modifiche

Le versioni seguono le regole di `docs/PIPELINE_SVILUPPO.md`, sezione «Versioni».

## 0.2.0-alpha.2 — 29/11/2026

- `AVVIA_PONTE.bat` trova Maven anche quando IntelliJ IDEA è installato in un'altra cartella; se non lo trova affatto, usa il Maven Wrapper del progetto (`mvnw.cmd`), che scarica Maven da solo la prima volta.
- Il progetto Godot dichiara la versione 4.7 invece della 4.4: Godot 4.7 non chiede più di convertirlo all'apertura.

## 0.2.0-alpha.1 — 29/11/2026

- Primo client grafico, in Godot: si collega al ponte e disegna il tavolo 1 contro 1 come nel mockup approvato. Avversario in alto, tu in basso, vita ben visibile, grimorio e cimitero ai lati, solo la fase in corso al centro, pila a destra.
- Terre uguali raggruppate in un mucchio con il numero; carte tappate ruotate con il loro spazio; carta ingrandita al passaggio del mouse; riquadro con il vincitore a fine partita.
- `AVVIA_PONTE.bat`: avvio del ponte su Windows con doppio clic, trova da solo Java e il Maven di IntelliJ.
- Il ponte aspetta il client fino a 10 minuti e la partita può durare fino a un'ora.
- La CI segue una partita intera con il client senza finestre e ne scatta due foto.

## 0.1.0-alpha.1 — 29/11/2026

- Primo eseguibile: il ponte. Avvia Forge senza finestre, gli fa giocare una partita IA contro IA e la trasmette in JSON su WebSocket, solo su questo PC.
- Le carte che il giocatore non può vedere (mano, grimorio) arrivano senza nome né testo.
- Client di prova a riga di comando che stampa la partita in modo leggibile.
- La CI gioca una partita completa a ogni modifica e controlla che non escano informazioni nascoste.

## 0.0.0 — 29/11/2026

- Impostazione del progetto: Forge come submodule, documentazione, modelli di Issue e PR, CI `Verifica`. Nessun eseguibile.
