# Protocollo ponte ↔ client — bozza v0

> Stato: **v0, implementata dal ponte** (Fase 2, Issue #3, versione 0.1.0-alpha.1). Copre lo stato della partita in sola lettura. Le richieste e i comandi sono elencati in `docs/IGUIGAME.md` e verranno definiti nelle fasi 4 e 5.
> Questo file è l'unico posto in cui si decide il formato: ponte e client si adeguano nello stesso commit.

## Trasporto

- WebSocket su `localhost`. Il ponte è il server, il client Godot si collega.
- Un messaggio JSON per frame, codifica UTF-8.

## Busta

Ogni messaggio ha la stessa busta:

```json
{ "v": 0, "n": 17, "tipo": "delta", "dati": { } }
```

| Campo | Significato |
| --- | --- |
| `v` | versione del protocollo; il client rifiuta versioni che non conosce |
| `n` | numero progressivo del messaggio, dal ponte; serve a notare buchi e a rispondere alle richieste |
| `tipo` | tipo del messaggio (sotto) |
| `dati` | contenuto, diverso per tipo |

## Messaggi della Fase 2 (ponte → client)

| `tipo` | Corrisponde a (Forge) | `dati` |
| --- | --- | --- |
| `statoCompleto` | `setGameView` | `oggetti`: elenco di tutti gli oggetti visibili |
| `vista` | `openView` | `giocatori`: id dei giocatori controllati da questo client (vuoto se spettatore) |
| `delta` | `applyDelta` | `nuovi`, `modificati`, `eventi` |
| `fine` | `finishGame`, o chiusura del ponte | `finita` (sì/no), `turno`, `squadraVincitrice`, `vincitore` (nome); arriva una volta sola |
| `richiestaNonGestita` | richiesta bloccante senza un client capace di rispondere | `metodo`; in Fase 2 non deve mai comparire |

I messaggi di prompt (`showPromptMessage`, `updateButtons`, `setSelection`...) nella Fase 2 vengono inoltrati così come sono, con `tipo` uguale al nome del metodo di Forge e `dati.argomenti` come elenco: servono solo a far vedere che la partita avanza.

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

- Misurare un tavolo Commander a 4 giocatori (4 mazzi da 100 carte) quando ci arriveremo (Fase 6).
