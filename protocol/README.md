# Protocollo ponte ↔ client — v1

> Stato: **v1, implementata da ponte e client** (Fase 4, Issue #11, versione 0.3.0-alpha.1). La v0 (Fase 2) copriva lo stato della partita in sola lettura; la v1 aggiunge le richieste al giocatore e i suoi comandi. Le richieste della Fase 5 (ordinamenti, divisioni generiche, testo libero) non sono ancora definite: il ponte le segnala con `richiestaNonGestita`.
> Questo file è l'unico posto in cui si decide il formato: ponte e client si adeguano nello stesso commit.

## Trasporto

- WebSocket su `localhost`. Il ponte è il server, il client Godot si collega.
- Un messaggio JSON per frame, codifica UTF-8.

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
| `fine` | `finishGame`, o chiusura del ponte | `finita` (sì/no), `turno`, `squadraVincitrice`, `vincitore` (nome); arriva una volta sola |
| `richiestaNonGestita` | richiesta bloccante di una fase successiva | `metodo`; il ponte ha già dato a Forge la scelta predefinita |

Gli altri messaggi di Forge senza una forma propria (per esempio `showManaPool`, `showCombat`) vengono inoltrati così come sono, con `tipo` uguale al nome del metodo di Forge e `dati.argomenti` come elenco.

## Messaggi della Fase 4: il motore chiede (ponte → client)

Quando il motore aspetta un'azione libera (passare la priorità, dichiarare gli attaccanti, pagare il mana), manda tre messaggi. **Il client non risponde a questi messaggi**: il giocatore agisce sul tavolo e il client manda un `comando`.

| `tipo` | Corrisponde a (Forge) | `dati` |
| --- | --- | --- |
| `prompt` | `showPromptMessage` | `giocatore` (id), `testo` (già in italiano), `carta` (id o null) |
| `pulsanti` | `updateButtons` | `giocatore`, `ok` e `annulla`: `{testo, attivo}`; `evidenziato`: `"ok"` o `"annulla"` |
| `selezione` | `setSelection` | `carte` (id selezionabili), `min`, `max`, `bersagli` (riferimenti `{rif, id}`), `scelte` (riferimenti già scelti), `agibili` (id delle carte su cui conviene agire: giocabili, attaccanti o bloccanti possibili) |
| `attesa` | `awaitNextInput` | vuoti: il motore aspetta l'avversario |
| `tocca` | `alertUser` | vuoti: tocca al giocatore |
| `azioneNonValida` | `flashIncorrectAction`, o risposta non valida | vuoti |
| `messaggio` | `message`, `showErrorDialog` | `testo`, `titolo`, `errore` (sì/no); informativo, non blocca |

Le etichette dei pulsanti sono quelle di Forge e cambiano con la situazione: «OK / Concludi il turno» con la priorità, «OK / Alpha Strike» nella dichiarazione degli attaccanti, «Auto / Annulla» nel pagamento del mana, «Tieni / Mulligan» all'inizio.

## Richieste bloccanti (ponte → client, con risposta)

Per le scelte puntuali il motore **resta fermo** finché il client risponde. Il ponte trasforma le richieste di Forge in due forme sole; il client non riceve mai oggetti Java (rischio R3 di `docs/IGUIGAME.md`).

**`richiesta`**: scegliere da un elenco. Copre `getAbilityToPlay` (con più abilità), `confirm`, `confirmWithCards`, `showConfirmDialog`, `showOptionDialog`, `showInputDialog` con opzioni, `getChoices`, `chooseSingleEntityForEffect`, `chooseEntitiesForEffect` e, dalla Fase 5, `order` quando si ordinano tutti gli oggetti (abilità innescate insieme, carte da rimettere nel grimorio).

```json
{ "richiesta": 3, "metodo": "showConfirmDialog", "testo": "…", "titolo": "…", "carta": null,
  "opzioni": [ {"testo": "Sì"}, {"testo": "No"} ], "min": 1, "max": 1, "predefinite": [0], "coinvolte": [] }
```

Un'opzione che è una carta o un giocatore ha anche `rif` (`{"rif": "carta", "id": 33}`). Un'opzione che è un'abilità ha `carta`, l'id della carta da cui viene, se è visibile. Il nome di una carta che il giocatore non può vedere non viene scritto («Carta coperta»).

Con `metodo` `order` si ordinano **tutti** gli oggetti: `min` e `max` sono il loro numero, `predefinite` l'ordine proposto da Forge e la risposta `scelte` è l'elenco degli indici nel nuovo ordine (il primo è quello che Forge mette «in cima»: per le abilità, quella che si risolve per prima). Un elenco incompleto o con ripetizioni fa ripartire la richiesta. Le scelte di un sottoinsieme ordinato (sfiancare, arruolare) restano alla scelta predefinita di Forge.

**`assegnaDanno`**: dividere il danno di un attaccante bloccato da più creature (rischio R2). Se il primo bloccante assorbe tutto il danno, il ponte risponde da sé come l'interfaccia desktop di Forge e il client non riceve nulla.

```json
{ "richiesta": 4, "attaccante": 33, "bloccanti": [ {"carta": 51, "letale": 2}, {"carta": 52, "letale": 1} ],
  "difensore": null, "danno": 4, "ordineLibero": false, "proposta": [2, 2] }
```

`proposta` ha un numero per bloccante, più uno finale per il difensore quando `difensore` non è null (travolgere): danno letale in ordine, il resto al difensore o all'ultimo bloccante.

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
| `nuovaPartita` | `{"formato": "commander", "tu": "<nome>", "ia": "<nome>"}`: `ia` vuoto = un altro mazzo a caso, diverso dal tuo. Con `"formato": "semplici"` i nomi non contano |

Dopo la scelta, prima della partita, il ponte manda **`precarica`** con `illustrazioni`: i percorsi Scryfall (stessa forma della proprietà `Scryfall`) delle carte del tuo mazzo, senza doppioni e senza id di carte. Il client li scarica in anticipo; non dice niente del mazzo dell'avversario.

Un nome che non è nell'elenco, o un formato sconosciuto, non apre niente: il ponte manda `messaggio` con `errore: true` e aspetta un'altra scelta. Se il client si scollega prima di scegliere, il ponte si chiude senza partita.

## Messaggi dal client al ponte (Fase 4)

Stessa busta, senza `n`: `{ "v": 1, "tipo": …, "dati": { … } }`.

| `tipo` | `dati` | Corrisponde a (`IGameController`) |
| --- | --- | --- |
| `comando` | `{"azione": "carta", "id": 33}` | `selectCard`: clic su una carta (giocarla, attaccare, bloccare, pagare con una terra) |
| `comando` | `{"azione": "giocatore", "id": 1}` | `selectPlayer`: clic su un ritratto |
| `comando` | `{"azione": "ok"}` / `{"azione": "annulla"}` | `selectButtonOk` / `selectButtonCancel` |
| `comando` | `{"azione": "attaccaConTutti"}` | `alphaStrike` |
| `comando` | `{"azione": "mana", "colore": "R"}` | `useMana`: mana dalla riserva (W, U, B, R, G, C) |
| `comando` | `{"azione": "abbandona"}` | `concede` |
| `comando` | `{"azione": "passaggioAutomatico", "attivo": true}` | `applyYieldUpdate(SetYieldPref(YIELD_AUTO_PASS_NO_ACTIONS))` (dalla 0.3.0-alpha.7): con `true` Forge passa da solo la priorità quando il giocatore non ha niente da giocare; vale solo per questo giocatore e per questa partita. Il client lo manda appena la partita c'è e a ogni cambio dell'interruttore |
| `risposta` | `{"richiesta": 3, "scelte": [0]}` | risposta a una `richiesta`: indici delle opzioni |
| `risposta` | `{"richiesta": 4, "danni": [2, 2]}` | risposta ad `assegnaDanno`, nell'ordine di `proposta` |

Il ponte esegue i comandi sul thread dell'interfaccia di Forge (rischio R6). Un comando non valido non fa danni: Forge lo ignora o manda `azioneNonValida`. Una risposta non valida (indici fuori elenco, troppe o troppo poche scelte, danno che non somma o che salta il letale) produce `azioneNonValida` e **la stessa richiesta di nuovo**, con un nuovo numero.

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

Con un giocatore umano (Fase 4) vale il suo punto di vista: la sua mano arriva scoperta, la mano dell'avversario e tutti i grimori coperti. Da spettatore tutte le mani sono coperte.

Proprietà aggiunte dal ponte allo stato di una carta (non esistono in Forge):

- `Scryfall` (dalla 0.3.0-alpha.4): percorso dell'illustrazione, da unire a `https://api.scryfall.com/cards/`, per esempio `m10/31/en?format=image&version=art_crop`. Lo calcola Forge (`ImageUtil.getScryfallDownloadUrl`) dall'`ImageKey`; c'è solo per le carte vere, non per pedine e facce speciali. Parte con lo stato, quindi mai per una carta coperta.
- `Artista` (dalla 0.3.0-alpha.5): nome dell'illustratore, insieme a `Scryfall`. Scryfall chiede di mostrarlo accanto al ritaglio dell'illustrazione.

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
