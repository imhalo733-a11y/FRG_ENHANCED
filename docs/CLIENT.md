# Il client Godot — come funziona e come avviarlo

> Fasi 3 e 4 (Issue #4 e #11), versione 0.3.0-alpha.1. Codice in `client/`. Mockup approvato: `docs/MOCKUP_TAVOLO.md`.

## In una frase

Il client si collega al ponte, tiene una copia della partita costruita dai messaggi e disegna il tavolo 1 contro 1. Dalla Fase 4 ci si gioca: mostra cosa chiede il motore e gli manda i tuoi clic. Non conosce le regole: è Forge a decidere se un clic è valido.

## I pezzi

| File | A cosa serve |
| --- | --- |
| `project.godot` | Il progetto: finestra 1440×900 che si adatta allo schermo, renderer «Compatibilità» (va su qualunque scheda video) |
| `scene/tavolo.tscn` | La scena principale: un solo nodo con lo script del tavolo |
| `script/connessione.gd` | Il collegamento WebSocket al ponte. Se il ponte non c'è ancora, riprova ogni secondo |
| `script/stato_partita.gd` | La copia locale della partita: applica stato completo, aggiornamenti ed eventi come dice `protocol/README.md`. Non conosce le regole di Magic |
| `script/carta_vista.gd` | Il disegno di una carta: nome, costo, tipo, forza/costituzione, colore di sfondo secondo il colore della carta; dorso per le carte coperte; ruotata se tappata |
| `script/tavolo.gd` | Il tavolo: avversario in alto, tu in basso, fase in corso al centro, pila a destra, carta ingrandita al passaggio del mouse; dalla Fase 4 i clic, i pulsanti e i riquadri delle richieste |
| `script/pilota_automatico.gd` | Solo per la prova della CI: gioca al posto della persona usando gli stessi comandi dei clic |

## Cosa mostra

- **Avversario, in alto:** mano coperta, ritratto con la vita, grimorio e cimitero a destra, terre e poi creature.
- **Centro:** turno e **solo la fase in corso**, in italiano.
- **Pila:** a destra, con la descrizione di ogni oggetto.
- **Tu, in basso:** creature, terre, mano; grimorio e cimitero a sinistra, ritratto con la vita a destra.
- **Terre uguali** raggruppate in un mucchio con il numero (×5), come nei client digitali: venti Plains in fila non si leggono.
- **Carta sotto il mouse**, ingrandita a sinistra con il suo testo.
- **Fine partita:** riquadro con il vincitore.

Da spettatore entrambe le mani sono coperte: il ponte non manda le carte che nessuno dei giocatori controllati può vedere. Le illustrazioni delle carte non ci sono ancora: le carte sono disegnate con i loro dati.

## Come si gioca (Fase 4)

| Cosa vuoi fare | Come |
| --- | --- |
| Tenere la mano o fare mulligan | Pulsanti **Tieni** / **Mulligan** in basso a destra |
| Giocare una terra o lanciare una creatura | Clic sulla carta in mano. Le carte che puoi giocare adesso hanno il **bordo oro** |
| Pagare il mana | Pulsante **Auto** (paga Forge con le tue terre), oppure clic sulle terre una per una |
| Passare | Pulsante grande **OK**, oppure **barra spaziatrice**. **Concludi il turno** passa fino alla fine del turno |
| Attaccare | Nella dichiarazione degli attaccanti: clic sulle creature (bordo verde = scelta), poi **OK**. **Alpha Strike** attacca con tutte |
| Bloccare | Nel turno dell'avversario: clic sull'attaccante da bloccare (se ce n'è più d'uno), poi sulla tua creatura, poi **OK** |
| Rispondere a una domanda di Forge | Riquadro al centro: clic sull'opzione; se se ne scelgono più d'una, **Conferma** |
| Dividere il danno tra più bloccanti | Riquadro con − e + per ogni creatura; **Conferma** quando «Da assegnare» è 0 |

Segni sul tavolo: **oro** = puoi agire su questa carta; **azzurro** = selezionabile o bersaglio valido; **verde** = già scelta; striscia **ATTACCA** rossa e **BLOCCA** blu sulle creature in combattimento. Se un clic non è valido, il testo della richiesta lampeggia in rosso.

I testi delle richieste e le etichette dei pulsanti sono quelli di Forge, in italiano: alcuni restano in inglese perché la traduzione di Forge non è completa («Alpha Strike»).

## Prova automatica (CI)

La CI scarica Godot 4.7.1 e fa tre cose:

1. controlla che gli script si carichino senza errori;
2. **da spettatore** (Fase 3): il client segue una partita IA contro IA e alla fine controlla che i giocatori siano due, che non manchino messaggi, che le zone delle carte coincidano con gli elenchi dei giocatori, che nessuna carta coperta abbia dati e che il tavolo abbia disegnato qualcosa;
3. **giocando** (Fase 4): il ponte apre una partita Umano contro IA e nel client gioca il **pilota automatico**. Il pilota non tocca il ponte direttamente: sceglie un'azione e il tavolo la esegue con le stesse funzioni dei clic e dei pulsanti. Gioca una terra per turno, lancia le creature che Forge indica come giocabili, paga con **Auto**, attacca con tutto un turno sì e uno no (così nel turno dell'IA ha creature per bloccare), blocca con la prima creatura proposta, risponde alle domande con la scelta predefinita. A fine partita il client controlla, oltre ai punti sopra, che il giocatore abbia giocato una terra, lanciato e pagato una magia e attaccato, che i blocchi tentati risultino in campo, che non sia mai arrivata un'informazione nascosta (controllata **messaggio per messaggio**: grimori e mano dell'avversario) e che la sua mano invece sia scoperta. Infine disegna con dati inventati i riquadri della scelta e della divisione del danno, che con questi mazzi non capitano, e ne prova i comandi.

Poi scatta le foto del tavolo (a metà e a fine partita, più i due riquadri) e le scrive nel registro della CI, per la revisione grafica.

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

Ogni volta che vuoi giocare una partita:

1. In `C:\ForgeSviluppo\FRG_ENHANCED` fai doppio clic su **`AVVIA_PONTE.bat`**. La prima volta compila Forge e ci mette qualche minuto; poi scrive «In ascolto».
2. In Godot premi **F5** (Esegui progetto). Il client si collega e la partita parte: tu in basso con il mazzo rosso, l'IA in alto con il mazzo bianco.
3. A fine partita il ponte si chiude da solo. Per giocarne un'altra, riavvia `AVVIA_PONTE.bat` e premi di nuovo F5.

Per guardare una partita IA contro IA, come nella Fase 3: apri un Prompt dei comandi in quella cartella e avvia `AVVIA_PONTE.bat --spettatore --veloce`.

`AVVIA_PONTE.bat` cerca da solo Java (le JDK scaricate da IntelliJ in `%USERPROFILE%\.jdks`, oppure Temurin, BellSoft, Oracle) e Maven: quello incluso in IntelliJ IDEA, oppure uno installato; se non ne trova, usa il Maven Wrapper del progetto (`mvnw.cmd`), che la prima volta scarica Maven (circa 10 MB). Se non trova Java, lo dice e si ferma.

Per aggiornare il progetto: nella cartella, `git pull` e poi `git submodule update --depth 1`.

## Limiti noti

- Solo 1 contro 1 (Commander a 4 nella Fase 6) e solo i due mazzi semplici.
- Bersagli, scelte modali, ordinamenti: Fase 5. Se Forge chiede un ordinamento, il ponte risponde con la scelta predefinita. Il mulligan (scegliere le carte da mettere in fondo con clic e OK) dovrebbe funzionare con i comandi della Fase 4, ma non è ancora provato.
- Aspetto funzionale: pulsanti, segni e riquadri stanno dove dice il mockup, ma la grafica vera (illustrazioni delle carte, animazioni) è rimandata alla Fase 7 per decisione del responsabile.
- Il testo della richiesta di Forge è lungo (priorità, turno, fase, pila) e ripete cose già sul tavolo.
- Se chiudi il client a metà partita, abbandoni: il ponte si chiude.
- Il giocatore in basso, da spettatore, è il primo della partita.
