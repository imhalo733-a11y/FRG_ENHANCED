# Protocollo ponte ↔ client — v1

> Stato: **v1, implementata da ponte e client** (Fase 4, Issue #11, versione 0.3.0-alpha.1). La v0 (Fase 2) copriva lo stato della partita in sola lettura; la v1 aggiunge le richieste al giocatore e i suoi comandi. Dalla Fase 5 ci sono gli ordinamenti; dalla Fase 6 (0.5.0-alpha.2, Issue #36) le divisioni generiche (`dividi`), i sottoinsiemi ordinati, i numeri oltre l'elenco e il testo libero. Resta segnalata con `richiestaNonGestita` solo `manipulateCardList`, che il ponte non riceve con le sue impostazioni.
> Questo file è l'unico posto in cui si decide il formato: ponte e client si adeguano nello stesso commit.

## Trasporto

- WebSocket su `localhost`. Il ponte è il server, il client Godot si collega. Online un amico si collega al ponte di chi ospita su un'altra porta, con gli stessi messaggi cifrati (vedi «Tavolo online»).
- Un messaggio JSON per frame, codifica UTF-8.
- In una partita fra più persone (Fase 9, dalla 0.7.0-alpha.51) ogni collegamento occupa un posto: riceve solo i messaggi del suo giocatore, con la sua numerazione `n`, e comanda solo lui. A posti finiti o a partita cominciata il ponte chiude il collegamento con il codice **4001**. Chi si scollega abbandona.

## Busta

Ogni messaggio ha la stessa busta:

```json
{ "v": 1, "n": 17, "tipo": "delta", "dati": { } }
```

| Campo | Significato |
| --- | --- |
| `v` | versione del protocollo; chi riceve rifiuta versioni che non conosce |
| `n` | numero progressivo del messaggio, dal ponte; serve a notare buchi. I messaggi del client non lo hanno |
| `tipo` | tipo del messaggio (sotto) |
| `dati` | contenuto, diverso per tipo |

## Messaggi della Fase 2 (ponte → client)

| `tipo` | Corrisponde a (Forge) | `dati` |
| --- | --- | --- |
| `statoCompleto` | `setGameView` | `oggetti`: elenco di tutti gli oggetti visibili |
| `vista` | `openView` | `giocatori`: id dei giocatori controllati da questo client (vuoto se spettatore) |
| `delta` | `applyDelta` | `nuovi`, `modificati`, `eventi` |
| `fine` | `finishGame`, o chiusura del ponte | `finita` (sì/no), `turno`, `squadraVincitrice`, `vincitore` (nome, o null se non ha vinto nessuno); arriva una volta sola |
| `richiestaNonGestita` | richiesta bloccante di una fase successiva | `metodo`; il ponte ha già dato a Forge la scelta predefinita |

Gli altri messaggi di Forge senza una forma propria (per esempio `showManaPool`, `showCombat`) vengono inoltrati così come sono, con `tipo` uguale al nome del metodo di Forge e `dati.argomenti` come elenco.

## Messaggi della Fase 4: il motore chiede (ponte → client)

Quando il motore aspetta un'azione libera (passare la priorità, dichiarare gli attaccanti, pagare il mana), manda tre messaggi. **Il client non risponde a questi messaggi**: il giocatore agisce sul tavolo e il client manda un `comando`.

| `tipo` | Corrisponde a (Forge) | `dati` |
| --- | --- | --- |
| `prompt` | `showPromptMessage` | `giocatore` (id), `testo` (già in italiano), `carta` (id o null); `pagamento` solo quando Forge chiede il mana: `tipo` (`magia`, `abilita`, `effetto` = Forge chiede se vuoi pagare mentre risolve) e, per un'abilità le cui condizioni adesso non sono soddisfatte, `condizione` (il testo dell'abilità); `annullare` solo in una scelta di carte: che cosa fa «Annulla» (`effetto` = rinunci a un effetto facoltativo che si sta risolvendo, `magia` = annulli il lancio) |
| `pulsanti` | `updateButtons` | `giocatore`, `ok` e `annulla`: `{testo, attivo}`; `evidenziato`: `"ok"` o `"annulla"` |
| `selezione` | `setSelection` | `carte` (id selezionabili), `min`, `max`, `bersagli` (riferimenti `{rif, id}`), `scelte` (riferimenti già scelti), `agibili` (id delle carte su cui conviene agire: giocabili, attaccanti o bloccanti possibili) |
| `attesa` | `awaitNextInput` | vuoti: il motore aspetta l'avversario |
| `tocca` | `alertUser` | vuoti: tocca al giocatore |
| `azioneNonValida` | `flashIncorrectAction`, o risposta non valida | vuoti |
| `attaccoSaltato` | del ponte: Forge salta la tua dichiarazione degli attacchi e una tua creatura stappata, non appena entrata e senza Defender è ferma per un altro motivo | `carta` (id della più forte), `altre` (quante altre sono ferme allo stesso modo), `avversario` (id se ne resta uno solo, altrimenti null), `cause` (nomi delle carte che la fermano, può essere vuoto). Arriva prima del `delta` di quella fase |
| `dallEsilio` | del ponte: quali carte in esilio puoi giocare tu, anche se adesso non è il momento o manca il mana. Si manda solo quando l'elenco cambia, e sostituisce quello di prima | `giocabili`: elenco di `{carta, scadenza}`; `scadenza` è `questoTurno`, `finoAlProssimoTurno` (scade quando comincia il tuo prossimo turno), `ancheProssimoTurno` (fino alla fine del tuo prossimo turno) o vuota (nessuna scadenza, o dipende da altro) |
| `messaggio` | `message`, `showErrorDialog` | `testo`, `titolo`, `errore` (sì/no); informativo, non blocca |

Le etichette dei pulsanti sono quelle di Forge e cambiano con la situazione: «OK / Concludi il turno» con la priorità, «OK / Alpha Strike» nella dichiarazione degli attaccanti, «Auto / Annulla» nel pagamento del mana, «Tieni / Mulligan» all'inizio.

## Richieste bloccanti (ponte → client, con risposta)

Per le scelte puntuali il motore **resta fermo** finché il client risponde. Il ponte trasforma le richieste di Forge in due forme sole; il client non riceve mai oggetti Java (rischio R3 di `docs/IGUIGAME.md`).

**`richiesta`**: scegliere da un elenco. Copre `getAbilityToPlay` (con più abilità), `confirm`, `confirmWithCards`, `showConfirmDialog`, `showOptionDialog`, `showInputDialog` (dalla Fase 6 anche senza opzioni), `getChoices`, `chooseSingleEntityForEffect`, `chooseEntitiesForEffect` e `order` (dalla Fase 5 l'ordine di tutti gli oggetti, dalla Fase 6 anche un sottoinsieme).

```json
{ "richiesta": 3, "metodo": "showConfirmDialog", "testo": "…", "titolo": "…", "carta": null,
  "opzioni": [ {"testo": "Sì"}, {"testo": "No"} ], "min": 1, "max": 1, "predefinite": [0], "coinvolte": [] }
```

Dalla 0.6.0-alpha.7 ogni richiesta del ponte (anche `dividi` e `assegnaDanno`) ha `fonte`: l'id della carta della magia o dell'abilità che Forge sta risolvendo in quel momento (`MagicStack.getResolvingAbility`), se è visibile, altrimenti `null`. Il client la mostra grande accanto alla finestra, così si capisce quale carta sta chiedendo.

Un'opzione che è una carta o un giocatore ha anche `rif` (`{"rif": "carta", "id": 33}`). Un'opzione che è un'abilità ha `carta`, l'id della carta da cui viene, se è visibile. Il nome di una carta che il giocatore non può vedere non viene scritto («Carta coperta»).

Con `metodo` `order` si ordinano **tutti** gli oggetti: `min` e `max` sono il loro numero, `predefinite` l'ordine proposto da Forge e la risposta `scelte` è l'elenco degli indici nel nuovo ordine (il primo è quello che Forge mette «in cima»: per le abilità, quella che si risolve per prima). Un elenco incompleto o con ripetizioni fa ripartire la richiesta.

Dalla Fase 6, con `metodo` `order` e `min`/`max` diversi dal numero delle opzioni si sceglie **un sottoinsieme, in ordine**: carte da mettere in fondo dopo «Profetizza», attaccanti da stremare o arruolare, «scegli fino a N carte» da una zona nascosta. `gruppo` è il nome che Forge dà alle scelte («Carte da mettere sul fondo», «Stremato»), `predefinite` le voci già scelte da Forge; `scelte` sono gli indici scelti, nell'ordine voluto. Il ponte ricava `min` e `max` dagli oggetti che devono restare (come la finestra a due elenchi di Forge: un massimo negativo vuol dire quanti se ne vuole).

```json
{ "richiesta": 5, "metodo": "order", "testo": "Seleziona le carte da mettere in fondo al tuo grimorio",
  "gruppo": "Carte da mettere sul fondo", "opzioni": [ … due carte … ], "min": 0, "max": 2, "predefinite": [] }
```

**Numeri oltre l'elenco** (Fase 6). Per X e simili Forge manda un elenco di numeri consecutivi più una voce di testo, «Altro...» (`getInteger` oltre la soglia). Il ponte aggiunge `"altroNumero": true`: il client può rispondere con un numero dell'elenco, oppure con l'indice di «Altro...» e `numero`, un intero più grande dell'ultimo dell'elenco. Forge chiede poi il numero scritto (`showInputDialog` numerico): il ponte risponde da solo con `numero`, senza un'altra richiesta al client.

**Quanto mana per X** (0.7.0-alpha.18). Quando la scelta di numeri è l'annuncio di X di Forge («Scegli X per …», o un titolo come «any amount of red mana to pay» con `XColor`), il ponte aggiunge `"mana": {"colore": "R", "puoi": 3, "riserva": 1, "effetto": "When you do, …"}`: il colore da pagare (`""` se è mana qualunque), quanto puoi ancora pagare (con il mana in riserva), quanto ne hai già in riserva e che cosa fa X, se Forge lo dice. Il calcolo è quello che Forge usa per accendere «Auto». Il campo è facoltativo: senza, la scelta funziona come prima. Per X di una magia che stai lanciando (0.7.0-alpha.19) c'è anche `"fisso": "{R}{R}"`, la parte del costo senza X: in quel caso `puoi` è il massimo di X, già tolti la parte fissa e il mana che per quella magia non vale (Haven of the Spirit Dragon dà mana colorato solo per i draghi), e il client non fa confermare un X più alto.

**Testo o numero scritto** (Fase 6): `metodo` `showInputDialog` senza `opzioni`, con `numerico` (sì/no) e `iniziale` (il testo proposto da Forge). Il client risponde con `testo`; `null` vuol dire Annulla. Un numero deve essere fatto di sole cifre, altrimenti la richiesta riparte; i limiti sono scritti nel `testo` di Forge e li controlla Forge, che in caso chiede di nuovo.

**`assegnaDanno`**: dividere il danno di un attaccante bloccato da più creature (rischio R2). Se il primo bloccante assorbe tutto il danno, il ponte risponde da sé come l'interfaccia desktop di Forge e il client non riceve nulla.

```json
{ "richiesta": 4, "attaccante": 33, "bloccanti": [ {"carta": 51, "letale": 2}, {"carta": 52, "letale": 1} ],
  "difensore": null, "danno": 4, "ordineLibero": false, "aScelta": false, "proposta": [2, 2] }
```

`proposta` ha un numero per bloccante, più uno finale per il difensore quando `difensore` non è null: danno letale in ordine, il resto al difensore o all'ultimo bloccante.

`difensore` c'è solo se l'attaccante travolge o divide il danno come preferisce (`aScelta`). Con `ordineLibero` il danno si divide fra i bloccanti senza ordine, ma il difensore ne riceve solo se tutti hanno quello letale; con `aScelta` non ci sono vincoli.

**`dividi`** (Fase 6, Issue #36): dividere una quantità tra più voci (`assignGenericAmount`): danni o segnalini «divisi come preferisci» tra i bersagli, scudi di prevenzione, mana di più colori. Le regole sono quelle della finestra di Forge: la somma è esatta, ogni voce ha un `massimo` e, con `almenoUno`, ogni voce riceve almeno 1. Con una voce sola il ponte risponde da sé.

```json
{ "richiesta": 6, "carta": 33, "etichetta": "danno", "danno": true, "quantita": 3, "almenoUno": true,
  "voci": [ {"testo": "Sarkhan's Whelp", "rif": {"rif": "carta", "id": 51}, "massimo": 3, "letale": 2},
            {"testo": "IA 3", "rif": {"rif": "giocatore", "id": 3}, "massimo": 3} ],
  "proposta": [2, 1] }
```

`carta` è la carta da cui viene l'effetto; `etichetta` è la parola di Forge (danno, segnalini, mana…); `danno` dice se è danno, e allora `letale` è il danno che basta a distruggere quella creatura. Quando si divide il mana fra più colori, ogni voce ha `mana` con la lettera del colore (`W`, `U`, `B`, `R`, `G`), per disegnarne l'icona (dalla 0.6.0-alpha.7). `proposta`: il minimo a ciascuno, il resto in ordine fino al massimo.

## Schermata «Nuova partita» (Fase 5, dalla 0.4.0-alpha.6)

Quando il ponte parte senza mazzi (`GIOCA.bat`), appena il client si collega manda **`mazzi`** e aspetta la scelta prima di aprire la partita.

```json
{ "commander": [ { "nome": "Arm for Battle [CMR] [2020]", "titolo": "Arm for Battle", "set": "CMR",
                   "nomeSet": "Commander Legends", "anno": 2020, "colori": "RW",
                   "comandanti": ["Wyleth, Soul of Steel"], "carte": 100,
                   "comandante": { "Name": "Wyleth, Soul of Steel", "ManaCost": "{1}{R}{W}", "Type": "…",
                                   "Colors": "RW", "OracleText": "…", "Power": "2", "Toughness": "2",
                                   "Scryfall": "cmr/…/en?format=image&version=art_crop", "Artista": "…" } } ],
  "semplici": { "tu": "Rosso semplice", "ia": "Bianco semplice" } }
```

`commander` è in ordine dal più recente; `colori` è l'identità di colore dei comandanti; `comandante` ha le stesse chiavi dello stato carta, così il client lo disegna come le altre carte. Il client risponde con:

| `tipo` | `dati` |
| --- | --- |
| `nuovaPartita` | `{"formato": "commander", "tu": "<nome>", "ia": "<nome>"}`: `ia` vuoto = un altro mazzo a caso, diverso dal tuo. Con `"formato": "semplici"` i nomi non contano. Dalla 0.5.0-alpha.5 (Fase 6) anche `"avversari": 1-3` e `"ie": ["<nome>", "", …]`, un nome per posto delle IA nell'ordine dei turni (vuoto = a caso, diverso dal tuo, dagli scelti e dagli altri a caso); con `ie` il campo `ia` non conta. Più nomi che avversari, o avversari fuori da 1-3: scelta rifiutata |

Dopo la scelta, prima della partita, il ponte manda **`precarica`** con `illustrazioni`: i percorsi Scryfall (stessa forma della proprietà `Scryfall`) delle carte del tuo mazzo, senza doppioni e senza id di carte. Il client li scarica in anticipo; non dice niente del mazzo dell'avversario.

(Non fra più persone: il mazzo degli altri è segreto.) Dalla 0.7.0-alpha.26, in una partita Commander, subito dopo il ponte manda anche **`precaricaAvversari`**, nella stessa forma: le carte dei mazzi delle IA in un elenco unico, in ordine di nome, senza id e senza dire di chi è ogni carta (richiesta del responsabile, 16/12/2026). Non rivela il grimorio né le carte coperte, solo quali carte ci sono nei mazzi precostruiti delle IA, che sono liste pubbliche riconoscibili dal comandante. In una partita fra persone (Fase 9) va tolto.

Sempre dalla 0.7.0-alpha.26, mentre aspetta la scelta, il ponte risponde a due messaggi per scaricare immagini in sottofondo: **`precaricaMazzi`** (`{}`) → `precaricaMazzi` con `illustrazioni`, le carte di tutti i mazzi del giocatore; **`tutteLeCarte`** (`{}`) → `tutteLeCarte` con `illustrazioni`, una stampa su carta per nome di tutto il catalogo (lo stesso dell'editor, circa 33.000 percorsi con i retri delle carte a due facce). Per le carte che si girano (Transform, Modal) c'è anche il percorso del retro.

Dalla 0.6.0-alpha.2 (Fase 7) il ponte non si chiude a fine partita: dopo `fine` manda di nuovo `mazzi` e aspetta un'altra `nuovaPartita`, finché il client resta collegato. Se il client si scollega e si ricollega entro 20 secondi (per esempio ricaricandosi per tornare al menu), il ponte gli rimanda `mazzi`; se non torna, il ponte si chiude. Per uscire il client si scollega; per tornare al menu a metà partita manda il comando `abbandona` (che ora sblocca anche le richieste in attesa, come la mano iniziale) e aspetta `fine`.

Un nome che non è nell'elenco, o un formato sconosciuto, non apre niente: il ponte manda `messaggio` con `errore: true` e aspetta un'altra scelta. Se il client si scollega prima di scegliere, il ponte si chiude senza partita.

## Tavolo online (Fase 9, Issue #138)

`mazzi` porta anche `versione`, la versione del ponte: chi ospita e gli amici devono avere la stessa.

**Dal client di chi ospita al suo ponte**, al posto di `nuovaPartita`:

| `tipo` | `dati` |
| --- | --- |
| `ospita` | `{"nome": "Dani"}`: apre il tavolo |
| `tavoloAvversari` | `{"n": 1-3}`: quanti posti oltre al tuo |
| `tavoloPosto` | `{"posto": 1, "chi": "amico"\|"ia", "mazzo": "<nome>"}`: posto libero per un amico, o IA (`mazzo` vuoto = a caso) |
| `tavoloTogli` | `{"posto": 1}`: manda via l'amico di quel posto |
| `tavoloMazzo` | `{"nome": "<nome>", "origine": ""\|"utente"}`: il mazzo di chi ospita |
| `tavoloInizia` | `{}`: rifiutato finché qualcuno non è pronto |
| `tavoloChiudi` | `{}`: chiude il tavolo; il ponte torna a mandare `mazzi` |

**Dal client di un amico al ponte di chi ospita:** `entra` `{"nome": "Marco", "versione": "…"}` una volta sola, poi `pronto` `{"mazzo": {"comandanti": [voci], "carte": [voci]}}` (le voci come nell'editor) e `nonPronto` `{}`. A partita cominciata, `comando` e `risposta` come sempre.

**Dal ponte a ognuno, a ogni cambiamento:** `tavolo`, **senza `n`** (non fa parte di una partita: il client azzera la numerazione).

```json
{ "io": 0, "iniziata": false,
  "posti": [ { "chi": "ospite", "nome": "Dani", "pronto": true,
               "mazzo": { "comandante": { "Name": "…" }, "comandanti": ["…"], "colori": "RW" } },
             { "chi": "amico", "nome": "Marco", "pronto": false, "mazzo": null },
             { "chi": "libero", "nome": "", "pronto": false, "mazzo": null } ],
  "invito": "CGS6-…", "raggiungibile": true, "completo": true }
```

`chi` è `ospite`, `amico`, `ia` o `libero`. Del mazzo di un altro si sa solo il comandante, e solo quando è pronto. `invito`, `raggiungibile` (il router ha aperto la porta, o c'è Tailscale) e `completo` (l'invito ha già l'indirizzo pubblico) li riceve solo chi ospita.

**Il canale cifrato.** Appena collegati, ognuno manda 16 byte a caso (frame binario, prima l'amico). Dalla chiave dell'invito e dai due sali nascono quattro chiavi (cifra e firma, una coppia per direzione). Ogni messaggio dopo è un frame binario: IV di 16 byte, testo in AES-256-CBC, firma HMAC-SHA256 di contatore, IV e testo cifrato. Dentro, il primo byte dice se il resto è testo (0) o gzip (1, solo da chi ospita). I dettagli esatti sono in `Cifra.java` e `cifra_online.gd`, che la partita `online` prova uno contro l'altro.

**Chiusure:** 4001 tavolo pieno o partita cominciata, 4002 versione diversa, 4003 chiave sbagliata, 4004 tolto da chi ospita, 4005 tavolo chiuso.

## Editor dei mazzi (Fase 7, Issue #22)

Mentre aspetta la scelta della schermata «Nuova partita», il ponte risponde anche ai messaggi dell'editor dei mazzi. La logica è tutta di Forge: i mazzi del giocatore sono quelli dell'editor Commander di Forge (stessa cartella, `decks/commander` nella cartella utente di Forge), la ricerca usa il filtro di testo dell'editor di Forge, la legalità è quella di Forge con le frasi tradotte in italiano. Il client manda nomi di carte e quantità; non decide mai cosa è legale.

Dalla 0.6.0-alpha.1 (Fase 7) anche `mazzi` ha il campo **`utente`**: i mazzi del giocatore, nella stessa forma di `mazziUtente`. Per giocare con uno di questi, `nuovaPartita` porta `"origineTu": "utente"` accanto a `tu`.

| `tipo` dal client | `dati` | Risposta del ponte |
| --- | --- | --- |
| `mazziUtente` | `{}` | `mazziUtente`: `{"mazzi": [{"nome", "comandanti": ["…"], "colori": "RW", "carte": 100, "problema"?, "comandante": {carta}}]}` in ordine di nome |
| `apriMazzo` | `{"nome", "origine": "utente" \| "precostruito"}` | `mazzo` (forma sotto). Un precostruito si apre come copia da modificare: `nome` diventa il titolo senza set e anno |
| `cercaCarte` | `{"testo", "tipo", "costo", "comandanti": ["…"], "soloComandanti", "pagina"}`, tutti facoltativi | `carte`: `{"totale", "pagina", "perPagina": 60, "carte": [{carta, "set", "numero"}]}` |
| `verificaMazzo` | un mazzo (forma sotto) | `verifica`: come `mazzo`, senza salvare |
| `salvaMazzo` | un mazzo, più `"vecchioNome"` (per rinominare) e `"sovrascrivi"` | `mazzoSalvato`: come `mazzo` |
| `eliminaMazzo` | `{"nome"}` | `mazzoEliminato`: `{"nome"}` |
| `versioniCarta` | `{"nome"}` (dalla 0.7.0-alpha.27) | `versioni`: `{"nome", "stampe": [{carta, "set", "numero", "nomeSet", "anno"}]}`: le versioni grafiche che Forge conosce (le sue edizioni), solo stampe su carta con numero da collezione, una per set e numero, dalla più recente. Ogni `carta` ha l'immagine `Scryfall` di quella stampa |
| `importaLista` | `{"testo"}`: una lista di carte incollata dagli appunti (dalla 0.7.0-alpha.24, Issue #97) | `mazzoImportato`: come `mazzo` senza `origine`, `nome` solo se la lista ne ha uno («Name: …»), più `"comandanteDa": "intestazione" \| "prima" \| "ultima"`, `"nonRiconosciute": ["riga", …]`, `"fuori": ["Nome", …]`. Non salva niente |

- **Ricerca.** `testo` segue la sintassi della ricerca dell'editor di Forge (parole su nome, tipo e testo; `and`, `or`, `not`, virgolette). `tipo` è una parola del tipo inglese di Forge (`Creature`, `Land`…). `costo` è il valore di mana, 7 vuol dire 7 o più; le terre non hanno costo. Con `comandanti` restano solo le carte ammesse con quei comandanti (identità di colore e lista delle carte bandite, come l'editor Commander di Forge); con `soloComandanti` solo le carte che possono essere comandante. Una stampa per nome, in ordine alfabetico, 60 per pagina da `pagina` 0.
- **Mazzo inviato dal client:** `{"nome", "comandanti": ["Nome"] o [{"nome", "set", "numero"?}], "carte": [{"nome", "set"?, "numero"?, "quantita"}]}`. `set` e `numero` (numero da collezione) scelgono la stampa, cioè la versione grafica: Forge la salva nel file del mazzo («Sol Ring|C21|[263]») e in partita la carta ha l'immagine di quella stampa. Senza `numero` vale una stampa di quel set, senza `set` quella che sceglie Forge. Al massimo due comandanti; una carta che Forge non conosce, o una quantità fuori da 1-250, è rifiutata.
- **Mazzo inviato dal ponte** (`mazzo`, `verifica`, `mazzoSalvato`): `{"nome", "origine", "comandanti": [{carta, "set", "numero", "versioni"}], "carte": [{"carta": {carta}, "set", "numero", "versioni", "quantita"}], "totale", "colori", "problema"?, "statistiche": {"curva": [8 numeri, costo 0…7+ senza terre], "tipi": {"Creature": n, …, "Land": n}, "simboli": {"W": n, "U": n, "B": n, "R": n, "G": n}}}`. `carta` ha le chiavi dello stato carta (come `comandante` in `mazzi`). `Keywords`, se la carta ne ha, è l'elenco delle parole chiave della faccia principale che Forge spiega: `[{"title", "reminderText"}]`. `versioni` è quante versioni grafiche ha la carta (quante stampe darebbe `versioniCarta`). `problema` manca se il mazzo è legale per Forge; altrimenti è una frase italiana, con le carte colpevoli una per riga.
- **Salvataggio.** Un mazzo non legale si salva comunque, come in Forge. Un nome già usato si sovrascrive solo con `sovrascrivi` (o se è lo stesso di `vecchioNome`): senza, il ponte risponde `messaggio` con `errore` ed `esiste: true`. Il nome diventa il nome del file: da 1 a 60 caratteri, senza `\ / : * ? " < > |` e senza punto iniziale.
- **Lista incollata.** Ogni riga si legge con il lettore di liste dell'importazione di Forge (`DeckRecognizer`): «1 Sol Ring», «1x Sol Ring», «1 Sol Ring (C21) 263» e simili. **La prima carta della lista è il comandante** (regola del responsabile, 16/12/2026). Se la lista ha una sezione «Commander» (anche «## Commander», «Commander (1)», in qualsiasi punto) il comandante (al massimo due) è lì. Se la prima carta non può essere comandante e l'ultima sì, è l'ultima. Le carte di «Sideboard», «Maybeboard» e simili vanno in `fuori`; le righe che Forge non riconosce in `nonRiconosciute` (senza il numero davanti), mai scartate in silenzio. La stessa carta su più righe si somma. Se nessuna riga è una carta il ponte risponde `messaggio` con `errore`. La copia della lista («Copia lista») la fa il client da solo: comandante per primo, poi una carta per riga, «1 Nome (SET) numero» con la sigla del set di Forge (dalla 0.7.0-alpha.27; prima «1 Nome»), così incollandola la versione grafica resta la stessa.
- **Errori.** Ogni richiesta sbagliata riceve `messaggio` con `errore: true` e `titolo: "Mazzi"`; il ponte resta in attesa.

## Messaggi dal client al ponte (Fase 4)

Stessa busta, senza `n`: `{ "v": 1, "tipo": …, "dati": { … } }`.

| `tipo` | `dati` | Corrisponde a (`IGameController`) |
| --- | --- | --- |
| `comando` | `{"azione": "carta", "id": 33}` | `selectCard`: clic su una carta (giocarla, attaccare, bloccare, pagare con una terra) |
| `comando` | `{"azione": "giocatore", "id": 1}` | `selectPlayer`: clic su un ritratto |
| `comando` | `{"azione": "pila", "id": 308}` | `selectStackItem`: clic su una magia o un'abilità della pila da scegliere come bersaglio. `id` è quello dell'oggetto `pila`, lo stesso che arriva in `selezione.bersagli` come `{"rif": "pila", "id": 308}`: due abilità della stessa carta sono oggetti diversi |
| `comando` | `{"azione": "ok"}` / `{"azione": "annulla"}` | `selectButtonOk` / `selectButtonCancel` |
| `comando` | `{"azione": "attaccaConTutti"}` | `alphaStrike` |
| `comando` | `{"azione": "mana", "colore": "R"}` | `useMana`: mana dalla riserva (W, U, B, R, G, C) |
| `comando` | `{"azione": "abbandona"}` | `concede`. Contro sole IA la partita finisce sempre, anche se ne restano più di una o se il giocatore è già eliminato: `fine`, poi `mazzi`. Fra più persone `fine` arriva subito a chi abbandona, gli altri continuano |
| `comando` | `{"azione": "passaggioAutomatico", "attivo": true}` | `applyYieldUpdate(SetYieldPref(YIELD_AUTO_PASS_NO_ACTIONS))` (dalla 0.3.0-alpha.7): con `true` Forge passa da solo la priorità quando il giocatore non ha niente da giocare; vale solo per questo giocatore e per questa partita. Il client lo manda appena la partita c'è e a ogni cambio dell'interruttore. Con `true` il ponte fa anche risolvere da sole le magie e le abilità di questo giocatore (`RisoluzioneDaSola`, `docs/PONTE.md`): il client riceve la richiesta di priorità come sempre e, se non risponde entro un secondo, lo stato dopo la risoluzione; un `ok` arrivato nei 700 ms dopo riceve `azioneNonValida`, perché era per la magia appena risolta |
| `risposta` | `{"richiesta": 3, "scelte": [0]}` | risposta a una `richiesta`: indici delle opzioni |
| `risposta` | `{"richiesta": 4, "danni": [2, 2]}` | risposta ad `assegnaDanno`, nell'ordine di `proposta` |
| `risposta` | `{"richiesta": 6, "quantita": [1, 2]}` | risposta a `dividi`, nell'ordine di `voci` (Fase 6) |
| `risposta` | `{"richiesta": 7, "scelte": [10], "numero": 12}` | «Altro...» con il numero, a una `richiesta` con `altroNumero` (Fase 6) |
| `risposta` | `{"richiesta": 8, "testo": "12"}` | risposta a `showInputDialog` senza opzioni; `"testo": null` = Annulla (Fase 6) |
| `controllo` | `{"n": 523, "zone": {"57": ["Battlefield", 1]}, "pila": [57], "campo": [[57, 2, 2, 1]], "buchi": 0, "fughe": 0}` | nessuno: è per il registro della partita (dalla 0.7.0-alpha.16, vedi sotto) |
| `erroreClient` | `{"testo": "Invalid access…", "dove": "res://script/tavolo.gd:120 (_ridisegna)"}` | nessuno: un errore degli script del client, per il registro della partita |
| `tempi` | `{"ridisegni": {"n": 250, "medio": 12.5, "p95": 31, "max": 80.2}, "movimento": {…}, "scatti": 7, "scattiTavolo": 5, "colpe": {"disegno": 4, "tavolo": 3}, "peggiori": […], "peggiore": 140.0, "finestra": [1366, 768], "processore": "…", "core": 2, "scheda": "…", "memoria": 3500}` | nessuno: quanto è fluido il gioco, per il registro della partita (dalla 0.7.0-alpha.53, vedi sotto) |

Il ponte esegue i comandi sul thread dell'interfaccia di Forge (rischio R6). Un comando non valido non fa danni: Forge lo ignora o manda `azioneNonValida`. Una risposta non valida (indici fuori elenco, troppe o troppo poche scelte, danno che non somma o che salta il letale, divisione che non somma o non rispetta minimo e massimo, «Altro...» senza un numero più grande, lettere al posto di un numero) produce `azioneNonValida` e **la stessa richiesta di nuovo**, con un nuovo numero.

### Registro della partita (dalla 0.7.0-alpha.16)

Il ponte scrive un file per partita nella cartella `registri/` del progetto (vedi `docs/PONTE.md`). Il client lo aiuta con tre messaggi che non cambiano la partita:

- **`controllo`**: dopo ogni `tocca` (Forge è fermo ad aspettare il giocatore), al primo ridisegno il client manda quello che il tavolo mostra: `n` = numero dell'ultimo messaggio applicato; `zone` = per ogni carta disegnata, zona (nomi di Forge, `"Pila"` per una carta in lancio) e giocatore, senza il grimorio; `pila` = id della carta di ogni riga della pila dall'alto, `null` se in quel momento la pila non è disegnata (mano iniziale, fila degli attaccanti); `campo` = `[id, forza, costituzione, danno]` delle carte scoperte in campo che mostrano forza e costituzione; `buchi` e `fughe` = i contatori di `StatoPartita`. Se dopo il `tocca` è arrivato altro dal ponte, il client non lo manda. Il ponte lo confronta con lo stato vero di Forge solo se `n` è l'ultimo messaggio inviato, l'ultimo cambio di stato è precedente al `tocca` e nessun comando è arrivato nel frattempo; altrimenti lo conta come saltato. Le differenze diventano righe «ATTENZIONE» nel registro.
- **`erroreClient`**: un errore di Godot o di uno script del client (gli avvisi no), con il punto dello script. Al massimo 200 per sessione.
- **`tempi`**: ogni 20 secondi di gioco, contando dall'inizio della partita. `ridisegni` = quanto costa aggiornare il tavolo; `movimento` = quanto passa fra un fotogramma e l'altro mentre il piano 3D si ridipinge (la scheda video), contando solo i fotogrammi disegnati davvero; `scatti` = fotogrammi oltre 50 ms, con il `peggiore`; `scattiTavolo` = quanti di questi sono venuti aggiornando il tavolo (manca nelle versioni fino alla 0.7.0-alpha.55); `colpe` = di tutti gli scatti, quale parte è stata la più lunga; `peggiori` = i 12 scatti peggiori, `{"ms", "fa", "turno", "fase", "piano", "immagini", "costi"}`: `fa` = quanti ms prima di questo messaggio (il ponte lo traduce nell'ora della cronaca), `piano` = si stava ridipingendo il piano 3D, `immagini` = quante immagini di carte si sono lette, `costi` = millisecondi per parte (`tavolo` aggiornare il tavolo, `messaggi` leggere quelli di Forge, `immagini`, `disegno` scheda video compresa); quello che avanza è altro: Windows, Java, altri programmi (`colpe` e `peggiori` mancano fino alla 0.7.0-alpha.57). Tempi in millisecondi, `p95` = 95 misure su 100 stanno sotto. Poi finestra, processore, core, scheda video e memoria (MB) del PC. Il ponte tiene l'ultimo e lo scrive in cima al registro, accanto al tempo di processore usato da Java. Lo spettatore non lo manda.

## Oggetti

Ogni oggetto ha tipo, id e proprietà:

```json
{ "tipo": "carta", "id": 33, "proprieta": { "Zone": "Library", "Owner": 0, "CurrentState": 0 } }
```

| `tipo` | Classe di Forge | Esempi di proprietà |
| --- | --- | --- |
| `partita` | `GameView` | `Turn`, `PlayerTurn`, `Phase`, `Stack`, `CombatView`, `WinningTeam` |
| `giocatore` | `PlayerView` | `Name`, `Life`, `Hand`, `Library`, `Battlefield`, `HasPriority`, `Mana` |
| `carta` | `CardView` | `Zone`, `Owner`, `Controller`, `Tapped`, `Sickness`, `Attacking`, `CurrentState` |
| `statoCarta` | `CardStateView` | `Name`, `ManaCost`, `Type`, `OracleText`, `Power`, `Toughness`, `ImageKey`, `Keywords` |
| `pila` | `StackItemView` | `Description`, `SourceCard`, `ActivatingPlayer`, `TargetCards`, `TargetPlayers` |

Regole:

- **I nomi delle proprietà sono quelli di Forge** (`TrackableProperty`, 212 in tutto). Il ponte non li traduce: quando Forge aggiunge una proprietà per una meccanica nuova, arriva da sola. Il client usa solo quelle che gli servono e ignora le altre.
- **I riferimenti ad altri oggetti sono id numerici**: il tipo dipende dalla proprietà (`Hand` contiene id di carte, `PlayerTurn` l'id di un giocatore, `SourceCard` l'id di una carta). Quando una proprietà può puntare sia a una carta sia a un giocatore (per esempio chi viene attaccato), il riferimento ha il tipo esplicito: `{"rif": "giocatore", "id": 1}`.
- **Il combattimento** (`CombatView` della partita) è un elenco di gruppi: `{"attaccanti": [id], "difensore": {"rif", "id"}, "bloccanti": [id] o null, "bloccantiPrevisti": [id] o null}`.
- **Un oggetto in `nuovi` che il client conosce già lo sostituisce per intero**: il ponte lo usa quando una carta diventa visibile o torna coperta.
- **Lo stato visibile di una carta** è l'oggetto `statoCarta` con id `idCarta × 16 + CurrentState` (`CurrentState` 0 = faccia normale). Esempio: carta 33, stato 0 → `statoCarta` 528.
- Valori enumerati come testo (`"Phase": "MAIN1"`, `"Zone": "Battlefield"`), il client li traduce in italiano.
- Gli id ripartono da capo a ogni partita: a ogni `statoCompleto` il client butta tutto.

## Delta

```json
{ "nuovi": [ oggetto, ... ], "modificati": [ oggetto con sole proprietà cambiate, ... ], "eventi": [ evento, ... ] }
```

Il client applica nell'ordine: prima `nuovi`, poi `modificati`, poi gli `eventi`. Gli eventi non cambiano lo stato: dicono **cosa è successo**, per le animazioni e il registro.

Le zone si possono ricostruire in due modi equivalenti: dalla proprietà `Zone` di ogni carta o dagli elenchi del giocatore (`Hand`, `Library`, `Battlefield`, `Graveyard`, `Exile`, `Command`). Il test della Fase 2 verifica che a fine partita coincidano.

## Eventi

```json
{ "tipo": "GameEventCardTapped", "card": { "rif": "carta", "id": 57 }, "tapped": true }
```

`tipo` è il nome della classe di Forge; gli altri campi sono quelli dell'evento. I riferimenti dentro gli eventi portano il tipo esplicito (`rif`). Eventi più frequenti nella prova: `GameEventZone`, `GameEventPlayerPriority`, `GameEventTurnPhase`, `GameEventCardChangeZone`, `GameEventCardTapped`, `GameEventManaPool`, `GameEventCombatChanged`, `GameEventPlayerDamaged`.

## Informazioni nascoste (obbligatorio dalla Fase 2)

Forge invia tutto e lascia all'interfaccia la scelta di cosa mostrare (rischio R1 di `docs/IGUIGAME.md`). Il ponte invece **toglie** i dati delle carte che il giocatore non può vedere. Una carta coperta arriva così:

```json
{ "tipo": "carta", "id": 55, "proprieta": { "Owner": 1, "Controller": 1, "Zone": "Hand", "GamePieceType": "CARD", "FacedownImageKey": "t:hidden", "Sickness": true, "Nascosta": true } }
```

**Creature a faccia in giù** (dalla 0.7.0-alpha.51). Chi può guardarla la riceve intera. Gli altri ricevono la carta senza `Nascosta`, con `Facedown: true` e le proprietà di una creatura in gioco (tappata, danno, segnalini, combattimento), più il solo `statoCarta` a faccia in giù (`CurrentState` 1: la 2/2). `AlternateState` e lo stato 0, che dicono che carta è, non partono. In esilio a faccia in giù una carta altrui è `Nascosta`.

**Numeri delle carte fra più persone** (dalla 0.7.0-alpha.51). Ogni client ha i suoi: la stessa carta ha un `id` diverso per ognuno. Il client li usa e li rimanda come li riceve. Due cose da sapere: una carta coperta che torna visibile può avere un numero che prima era di un'altra (arriva sempre in `nuovi`, che sostituisce tutto), e l'ordine di `Library` e della mano altrui non significa niente. Di una carta coperta in mano o nel grimorio arrivano solo `Owner`, `Controller`, `Zone` e `Nascosta`.

**Proprietà che non partono**: a nessuno `Remembered`, `PaperCardBackup`, `Dependencies` (testi interni di Forge, con nomi di altre carte); solo al giocatore stesso `HasAvailableActions` e `Flashback`.

Con un giocatore umano (Fase 4) vale il suo punto di vista: la sua mano arriva scoperta, la mano dell'avversario e tutti i grimori coperti. Da spettatore tutte le mani sono coperte.

Proprietà aggiunte dal ponte allo stato di una carta (non esistono in Forge):

- `Scryfall` (dalla 0.3.0-alpha.4): percorso dell'illustrazione, per esempio `m10/31/en?format=image&version=art_crop`. Il client ne usa set, numero e faccia per chiedere a Scryfall l'indirizzo dell'immagine: non è un indirizzo da scaricare (dal 1° gennaio 2027 `art_crop` non esiste più, ma il percorso resta uguale). Lo calcola Forge (`ImageUtil.getScryfallDownloadUrl`) dall'`ImageKey`; c'è solo per le carte vere, non per pedine e facce speciali. Parte con lo stato, quindi mai per una carta coperta.
- `Artista` (dalla 0.3.0-alpha.5): nome dell'illustratore, insieme a `Scryfall`. Scryfall chiede di mostrarlo accanto al ritaglio dell'illustrazione.
- `ForzaStampata`: forza e costituzione scritte sulla carta, per esempio `3/3` o `*/1+*`, insieme a `Scryfall`. Il client la confronta con `Power` e `Toughness` e dice quelle di adesso solo se sono diverse. Manca per le carte che non le hanno.

Proprietà pubbliche di una carta coperta: `Owner`, `Controller`, `Zone`, `Tapped`, `Sickness`, `GamePieceType`, `FacedownImageKey`, più `Nascosta: true`. Lo stato (`statoCarta`: nome, costo, testo, forza) di una carta coperta non viene mai inviato. Regola di visibilità e limiti in `docs/PONTE.md`.

Gli esempi qui sotto sono registrati con la sonda della Fase 1, **prima** del filtro, e mostrano proprio il problema che il filtro risolve.

## Esempi reali

Registrati il 29/11/2026 con la sonda descritta in `docs/IGUIGAME.md` (sezione 7), su Forge `34fa21c`. Sono nel formato grezzo della sonda (`metodo`, `argomenti`), che corrisponde ai `dati` qui sopra:

| File | Cosa mostra |
| --- | --- |
| `esempi/01-stato-iniziale.json` | `setGameView` e `openView` |
| `esempi/02-delta-oggetti-nuovi.json` | nascita di partita, giocatori, una carta e il suo stato |
| `esempi/03-delta-cambio-fase.json` | turno, fase, priorità; mani e grimori come elenchi di id |
| `esempi/04-delta-magia-in-pila.json` | magia lanciata dall'IA: pila, terra tappata, mana, eventi |
| `esempi/05-richiesta-priorita.json` | prompt di priorità: testo, pulsanti, carte su cui agire |
| `esempi/06-richiesta-bloccante-e-pagamento.json` | `getAbilityToPlay` con risposta, prompt di pagamento del mana |

## Misure (Fase 2)

Partita IA contro IA di 68 turni con due mazzi da 40 carte: 850 messaggi, circa 0,95 MB in tutto; messaggio mediano circa 760 byte, il più grande circa 23 KB (la nascita di tutte le carte). Lo stato iniziale arriva quasi vuoto: le carte nascono nel primo `delta`.

## Domande aperte

- Tavolo Commander a 4 giocatori, misurato l'08/12/2026 (quattro IA, 82 turni): 1.357 messaggi, 4,7 MB in tutto, il più grande 148 KB. Il protocollo non cambia: `Players` elenca già tutti i giocatori.
- Ancora da fare (Issue #36, Fase 6): ordinamento di un sottoinsieme (`order` con oggetti che possono restare fuori), divisione generica (`assignGenericAmount`), testo libero (`showInputDialog` senza opzioni), `manipulateCardList`. Le carte rivelate dopo una ricerca (`DelayedReveal`) non sono una richiesta dell'interfaccia: Forge le mostra con le richieste già gestite.
- I testi dei prompt e alcuni eventi (per esempio `GameEventBlockersDeclared`) contengono nomi di carte già scritti da Forge; per ora sono solo informazioni pubbliche, ma il filtro non li controlla.
