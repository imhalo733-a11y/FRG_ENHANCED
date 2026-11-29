# Il client Godot — come funziona e come avviarlo

> Fase 3 (Issue #4), versione 0.2.0-alpha.2. Codice in `client/`. Mockup approvato: `docs/MOCKUP_TAVOLO.md`.

## In una frase

Il client si collega al ponte, tiene una copia della partita costruita dai messaggi e disegna il tavolo 1 contro 1. Per ora guarda e basta: le scelte del giocatore arrivano con la Fase 4.

## I pezzi

| File | A cosa serve |
| --- | --- |
| `project.godot` | Il progetto: finestra 1440×900 che si adatta allo schermo, renderer «Compatibilità» (va su qualunque scheda video) |
| `scene/tavolo.tscn` | La scena principale: un solo nodo con lo script del tavolo |
| `script/connessione.gd` | Il collegamento WebSocket al ponte. Se il ponte non c'è ancora, riprova ogni secondo |
| `script/stato_partita.gd` | La copia locale della partita: applica stato completo, aggiornamenti ed eventi come dice `protocol/README.md`. Non conosce le regole di Magic |
| `script/carta_vista.gd` | Il disegno di una carta: nome, costo, tipo, forza/costituzione, colore di sfondo secondo il colore della carta; dorso per le carte coperte; ruotata se tappata |
| `script/tavolo.gd` | Il tavolo: avversario in alto, tu in basso, fase in corso al centro, pila a destra, carta ingrandita al passaggio del mouse |

## Cosa mostra

- **Avversario, in alto:** mano coperta, ritratto con la vita, grimorio e cimitero a destra, terre e poi creature.
- **Centro:** turno e **solo la fase in corso**, in italiano.
- **Pila:** a destra, con la descrizione di ogni oggetto.
- **Tu, in basso:** creature, terre, mano; grimorio e cimitero a sinistra, ritratto con la vita a destra.
- **Terre uguali** raggruppate in un mucchio con il numero (×5), come nei client digitali: venti Plains in fila non si leggono.
- **Carta sotto il mouse**, ingrandita a sinistra con il suo testo.
- **Fine partita:** riquadro con il vincitore.

Da spettatore entrambe le mani sono coperte: il ponte non manda le carte che nessuno dei giocatori controllati può vedere. Le illustrazioni delle carte non ci sono ancora: le carte sono disegnate con i loro dati.

## Prova automatica (CI)

La CI scarica Godot 4.7.1 e fa due cose:

1. controlla che gli script si carichino senza errori;
2. avvia il ponte e il client in modalità prova (`-- --prova`): il client segue una partita intera e alla fine controlla che i giocatori siano due, che non manchino messaggi, che le zone delle carte coincidano con gli elenchi dei giocatori, che nessuna carta coperta abbia dati e che il tavolo abbia disegnato qualcosa.

Poi scatta due foto del tavolo (a metà e a fine partita) e le scrive nel registro della CI, per la revisione grafica.

## Come avviarlo sul tuo PC (Windows), passo per passo

Serve una volta sola:

1. **Godot 4** installato (versione standard, non .NET).
2. **Il repository sul PC.** Apri il Prompt dei comandi e scrivi:
   ```
   cd /d C:\ForgeSviluppo
   git clone --recurse-submodules --shallow-submodules https://github.com/imhalo733-a11y/FRG_ENHANCED.git
   ```
   Il repository è privato: la prima volta Git apre il browser per farti accedere a GitHub.
3. **Il progetto in Godot.** Apri Godot → **Importa** → scegli `C:\ForgeSviluppo\FRG_ENHANCED\client\project.godot` → **Importa e modifica**.

Ogni volta che vuoi guardare una partita:

1. In `C:\ForgeSviluppo\FRG_ENHANCED` fai doppio clic su **`AVVIA_PONTE.bat`**. La prima volta compila Forge e ci mette qualche minuto; poi scrive «In ascolto».
2. In Godot premi **F5** (Esegui progetto). Il client si collega e la partita parte.
3. Per una partita più veloce: chiudi il ponte e avvia `AVVIA_PONTE.bat --veloce` da un Prompt dei comandi aperto in quella cartella.

`AVVIA_PONTE.bat` cerca da solo Java (le JDK scaricate da IntelliJ in `%USERPROFILE%\.jdks`, oppure Temurin, BellSoft, Oracle) e Maven: quello incluso in IntelliJ IDEA, oppure uno installato; se non ne trova, usa il Maven Wrapper del progetto (`mvnw.cmd`), che la prima volta scarica Maven (circa 10 MB). Se non trova Java, lo dice e si ferma.

Per aggiornare il progetto: nella cartella, `git pull` e poi `git submodule update --depth 1`.

## Limiti noti

- Solo 1 contro 1 e solo da spettatore (Fasi 4 e 6).
- Niente illustrazioni delle carte: arriveranno dalla cache delle immagini di Forge.
- Il giocatore in basso, da spettatore, è il primo della partita.
