# Studio di IGuiGame — cosa il motore chiede all'interfaccia

> Risultato della Fase 1 (Issue #2), 29/11/2026, su Forge `34fa21c` (2.0.17-SNAPSHOT).
> Ogni affermazione cita il file di Forge da cui viene. I percorsi sono relativi a `forge/`.

## In breve

**Non dobbiamo implementare i 93 metodi di `IGuiGame`.** Forge contiene già `ProtocolGuiGame`, una classe che trasforma ogni chiamata di `IGuiGame` in un messaggio e tiene aggiornata una copia dello stato di gioco con aggiornamenti incrementali. Non sa come viaggiano i messaggi: li consegna a un oggetto che implementa l'interfaccia `IRemote`, che ha **tre metodi**. Il loro stesso commento lo dice: *«un host che lo incorpora può consumarli nello stesso processo»*. Esiste anche un test di Forge che gioca una partita vera in questo modo, senza rete.

Quindi il ponte sarà, nella sostanza:

1. un `IRemote` che converte i messaggi in JSON e li manda al client via WebSocket;
2. un ricevitore che converte i comandi JSON del client in chiamate a `IGameController` (giocare una carta, premere OK...);
3. un filtro per le informazioni nascoste (vedi rischi, R1).

Il perimetro reale è: **41 messaggi** dal motore al client (14 dei quali aspettano una risposta) e **19 comandi** dal client al motore. L'abbiamo verificato con una partita reale registrata (sezione «Prova eseguita»).

## 1. I numeri

| Cosa | Quanti | Fonte |
| --- | --- | --- |
| Metodi di `IGuiGame` (nomi distinti / firme) | 93 / 107 | `forge-gui/src/main/java/forge/gui/interfaces/IGuiGame.java` |
| Messaggi motore → client che viaggiano davvero | 41 | `forge-gui/.../gamemodes/net/ProtocolMethod.java`, modalità `SERVER` |
| … di cui richieste che bloccano il motore finché arriva la risposta | 14 | `ProtocolGuiGame.java`, metodi `sendAndWait` / `syncAndSendAndWait` |
| Comandi client → motore (`IGameController`) | 16 + 3 macro | `ProtocolMethod.java`, modalità `CLIENT` e `MACRO` |
| Proprietà che descrivono lo stato (carte, giocatori, pila, partita) | 212 | `forge-game/.../trackable/TrackableProperty.java` |

Il piano iniziale parlava di «circa 76 metodi»: era una stima sbagliata, corretta in `docs/PIANO.md`.

## 2. Come funziona una partita, dal punto di vista dell'interfaccia

Ci sono **due canali**:

- **Motore → interfaccia** (`IGuiGame`): lo stato della partita e le richieste.
- **Interfaccia → motore** (`IGameController`, `forge-gui/.../interfaces/IGameController.java`): le azioni del giocatore.

Lo stato non arriva con chiamate tipo «aggiorna le vite»: arriva come **oggetti con proprietà**. Ci sono cinque tipi di oggetto: partita (`GameView`), giocatore (`PlayerView`), carta (`CardView`), stato della carta (`CardStateView`: nome, testo, forza, costo...) e oggetto in pila (`StackItemView`). All'inizio arriva lo stato completo (`setGameView`), poi solo le proprietà cambiate (`applyDelta`), insieme agli **eventi di gioco** che spiegano cosa è successo («carta tappata», «magia lanciata», «danno al giocatore»).

Le richieste al giocatore sono di **due tipi**, ed è la cosa più importante da capire per il client:

1. **Prompt (non bloccanti).** Quando il motore aspetta un'azione libera (passare la priorità, dichiarare attaccanti, pagare il mana), manda tre messaggi: il testo (`showPromptMessage`), i due pulsanti con le loro etichette (`updateButtons`) e cosa si può selezionare sul tavolo (`setSelection`). Il client **non risponde a questi messaggi**: il giocatore agisce sul tavolo e il client manda un comando (`selectCard`, `selectButtonOk`, `alphaStrike`...). Il motore intanto è fermo su un `CountDownLatch` in `InputSyncronizedBase` (`forge-gui/.../gamemodes/match/input/InputSyncronizedBase.java`, `awaitInput`).
2. **Richieste bloccanti.** Per le scelte puntuali (quale abilità usare, come dividere il danno, scegliere un bersaglio da un elenco) il motore manda un messaggio e **resta fermo finché arriva la risposta a quel messaggio**. In `ProtocolGuiGame` sono quelle che usano `sendAndWait`; la risposta torna attraverso `ReplyPool` (`forge-gui/.../gamemodes/net/ReplyPool.java`), un elenco di risposte in attesa, una per messaggio.

`Selection` (`forge-gui/.../gamemodes/match/Selection.java`) è preziosa per il nostro obiettivo: dice quali carte sono selezionabili (con minimo e massimo), quali bersagli sono validi, cosa è già scelto e su quali carte **conviene agire** (`actionable`). È esattamente il dato che serve per «il tavolo spiega cosa si può fare».

## 3. Messaggi motore → client (41)

Colonna «Invio»: `send` = solo il messaggio; `sync` = prima allinea lo stato, perché il messaggio cita carte o giocatori; `attende` = il motore aspetta la risposta.

### 3.1 Stato (3)

| Messaggio | Argomenti | Invio | Cosa fa il client |
| --- | --- | --- | --- |
| `setGameView` | stato completo, numero di sequenza | send | Ricostruisce tutto da zero (inizio partita, riconnessione) |
| `applyDelta` | oggetti nuovi, proprietà cambiate, eventi | send | Applica prima le proprietà, poi gli eventi |
| `openView` | giocatori controllati da questo client | send | Sa chi è «io» e costruisce il tavolo |

### 3.2 Prompt — la risposta arriva come comando (6)

| Messaggio | Argomenti | Invio | Cosa fa il client |
| --- | --- | --- | --- |
| `showPromptMessage` | giocatore, testo, carta interessata (o nulla) | send / sync | Mostra la richiesta corrente |
| `updateButtons` | giocatore, etichetta 1, etichetta 2, abilitato 1, abilitato 2, focus su 1 | send | Aggiorna i due pulsanti («OK/Fine turno», «Auto/Annulla», «OK/Alpha Strike»...) |
| `setSelection` | carte selezionabili, min, max, bersagli, già scelti, carte su cui agire | sync | Evidenzia sul tavolo cosa si può toccare |
| `awaitNextInput` | — | send | «In attesa dell'avversario» |
| `alertUser` | — | send | Richiama l'attenzione: tocca a te |
| `flashIncorrectAction` | — | send | Segnala un'azione non valida |

### 3.3 Richieste bloccanti — il client deve rispondere (14)

| Messaggio | Argomenti principali | Risposta attesa |
| --- | --- | --- |
| `getAbilityToPlay` | carta, abilità disponibili | l'abilità scelta |
| `assignCombatDamage` | attaccante, bloccanti, danno, difensore, ordine libero, può saltare | danno per ogni bloccante (vedi R2) |
| `assignGenericAmount` | sorgente, bersagli, quantità, almeno uno a testa, etichetta | quantità per bersaglio |
| `showConfirmDialog` | testo, titolo, sì, no, predefinito | sì / no |
| `showOptionDialog` | testo, titolo, icona, opzioni, predefinita | indice scelto |
| `showInputDialog` | testo, titolo, icona, valore iniziale, opzioni, solo numeri | testo inserito |
| `confirm` | carta, domanda, predefinito, opzioni | sì / no |
| `confirmWithCards` | carta, carte coinvolte, domanda, predefinito, opzioni | sì / no |
| `getChoices` | testo, min, max, scelte, già selezionate, funzione per il testo delle voci | le voci scelte (vedi R3) |
| `order` | titolo, sottotitolo, min, max, sorgente, destinazione, carta, sideboard, «ricorda» | l'elenco ordinato |
| `sideboard` | sideboard, mazzo, testo | nuovo mazzo (fuori ambito: serve tra le partite di un match) |
| `chooseSingleEntityForEffect` | titolo, opzioni, rivelazione ritardata, facoltativa | un'entità (carta o giocatore) |
| `chooseEntitiesForEffect` | titolo, opzioni, min, max, rivelazione ritardata | più entità |
| `manipulateCardList` | titolo, carte, carte spostabili, zona della seconda pila | le carte nel nuovo ordine (es. scry) |

### 3.4 Notifiche e visualizzazione (18)

| Messaggio | Cosa fa il client |
| --- | --- |
| `showCombat` | Mette in evidenza il combattimento |
| `setPanelSelection`, `setCard` | Mostra una carta in dettaglio |
| `showRevealedCards`, `hideRevealedCards` | Mostra / chiude carte rivelate |
| `showAffectedCards`, `hideAffectedCards` | Mostra / chiude le carte coinvolte da una conferma |
| `showManaPool`, `hideManaPool` | Mostra / nasconde la riserva di mana di un giocatore |
| `enableOverlay`, `disableOverlay` | Attiva / disattiva un velo sull'interfaccia |
| `message`, `showErrorDialog` | Messaggio o errore informativo (non bloccante) |
| `updateDrawOffer` | Stato di un'offerta di patta (partite tra persone) |
| `afterGameEnd`, `finishGame` | Fine partita: schermata finale |
| `applyYieldUpdate`, `applyMacroState` | Preferenze di passaggio automatico e macro del giocatore |

## 4. Comandi client → motore (19)

Da `IGameController`. Sono tutti «spara e dimentica», tranne `getActivateDescription`: il motore risponde attraverso i messaggi successivi.

| Comando | Argomenti | Quando lo usa il client |
| --- | --- | --- |
| `selectCard` | carta, altre carte, evento del mouse | Clic su una carta (giocarla, sceglierla, attaccare con lei) |
| `selectPlayer` | giocatore, evento del mouse | Clic su un giocatore (bersaglio, chi attaccare) |
| `selectStackItem` | oggetto in pila | Bersaglio in pila |
| `selectAbility` | abilità | Attivare un'abilità precisa |
| `selectButtonOk`, `selectButtonCancel` | — | I due pulsanti del prompt |
| `useMana` | colore | Usare mana dalla riserva |
| `alphaStrike` | — | Attaccare con tutto |
| `undoLastAction` | — | Annulla |
| `reorderHand` | carta, posizione | Riordinare la mano |
| `concede` | — | Abbandonare |
| `nextGameDecision` | decisione | Dopo la partita: rivincita, prossima, esci |
| `drawOfferAction` | azione | Offerta di patta |
| `getActivateDescription` | carta | Testo dell'azione che un clic farebbe (unico con risposta) |
| `requestResync` | — | Chiedere di nuovo lo stato completo |
| `sendYieldUpdate` | preferenza | Passaggio automatico di priorità |
| `setRememberedActions`, `nextRememberedAction`, `repeatRememberedActions` | — | Macro (fuori ambito iniziale) |

## 5. I metodi di IGuiGame che non viaggiano

Le altre firme di `IGuiGame` non diventano messaggi. Sono di quattro tipi:

1. **Derivati da altri**, risolti da Forge prima dell'invio (`forge-gui/.../gamemodes/match/AbstractGuiGame.java`): `one`, `oneOrNone`, `many`, `reveal`, `getInteger` (due varianti) e `insertInList` diventano `getChoices` oppure `order`; le varianti corte di `confirm`, `showConfirmDialog`, `message`, `showErrorDialog`, `updateButtons`, `order`, `getChoices` e `showPromptMessage` chiamano la variante completa.
2. **Gestione locale nel motore**: `setGameController`, `setOriginalGameController`, `setSpectator`, `getGameView`, `setCurrentPlayer`, `isSelecting`, `isGamePaused`, `setGamePause`, `getGameSpeed`, `setGameSpeed`, `getDayTime`, `updateDayTime`, `cancelAwaitNextInput`, `updateAutoPassPrompt` (diventa `awaitNextInput`), `isUiSetToSkipPhase` (gli stop di fase li legge il motore dalla sua copia), `isNetGame`, `setNetGame`, `isLibgdxPort`, `canPickStackTargets` (risponde sì), `awaitInput`, `handleGameEvent(s)` (diventano `applyDelta`) e `setPlayerAvatar` (non implementato neanche in Forge).
3. **Aggiornamenti che il client deve ricavare da stato ed eventi**: `updateZones`, `updateCard(s)`, `updateCardsNetSafe`, `refreshCardDetails`, `refreshField`, `updateManaPool`, `updateLives`, `updateShards`, `updateDependencies`, `updatePhase`, `updateTurn`, `updatePlayerControl`, `updateStack`, `notifyStackAddition`, `notifyStackRemoval`, `handleLandPlayed`, `onSnapshotRestored`, `openZones`, `refreshYieldUi`. Lato motore non fanno nulla. Nelle interfacce di Forge li chiama `FControlGameEventHandler` (`forge-gui/.../gui/control/FControlGameEventHandler.java`) quando riceve gli eventi: **è la tabella di traduzione evento → aggiornamento che il client Godot dovrà imitare**.
4. **Animazioni non inoltrate**: `showCoinFlip`, `showFlipOntoBattlefield`, `endFlipOntoBattlefield`. Il client può ricavarle dagli eventi (per esempio `GameEventFlipCoin`).

`applyDelta` compare in `IGuiGame` anche come metodo del lato ricevente: è quello che il client di rete di Forge usa per applicare gli aggiornamenti (`NetworkGuiGame.java`).

## 6. Rischi trovati

| # | Rischio | Prova nel codice | Proposta per la Fase 2 |
| --- | --- | --- | --- |
| R1 | **Informazioni nascoste non filtrate.** Lo stream di `ProtocolGuiGame` contiene la mano dell'avversario e i nomi delle carte nel grimorio: è l'interfaccia a decidere cosa mostrare, con `mayView` | `AbstractGuiGame.mayView`, `CardView.canBeShownTo`; esempi `02` e `03` in `protocol/esempi/` | Il ponte toglie i dati delle carte che il giocatore non può vedere **prima** di inviarli. Il client non riceve mai ciò che non deve mostrare |
| R2 | **Regole del danno da combattimento nell'interfaccia.** Le interfacce controllano il danno letale, il tocco letale, l'ordine dei bloccanti, e saltano la finestra se il primo bloccante assorbe tutto | `forge-gui-desktop/.../screens/match/CMatchUI.java` righe 1201-1220, `VAssignCombatDamage.java` | Replicare questi controlli nel ponte (validazione della risposta) e nel client (aiuto alla scelta) |
| R3 | **Funzioni nei messaggi.** `getChoices` può portare una funzione Java che calcola il testo di ogni voce: in JSON non si può inviare | `IGuiGame.getChoices`, parametro `display` | Il ponte calcola i testi e manda stringhe |
| R4 | **Serve un `IGuiBase` senza finestre.** Forge si avvia con `FModel.initialize` e un'interfaccia di base; quella senza finestre (`HeadlessGuiDesktop`) sta nei test di `forge-gui-desktop` | `forge-gui-desktop/src/test/java/forge/net/HeadlessGuiDesktop.java`, `TestUtils.java` | Il ponte ha il suo `IGuiBase` minimo, oppure dipende da `forge-gui-desktop` e riusa `GuiDesktop` |
| R5 | **Le librerie di Forge installate non si usano fuori dal loro progetto Maven.** Usando i moduli installati da un altro progetto, Maven non risolve il genitore `forge:forge:${revision}` (errore riprodotto) | prova del 29/11/2026 | Un `pom.xml` aggregatore nella radice del nostro repository che include i moduli di `forge/` e `bridge/` nello stesso reactor, senza modificare Forge |
| R6 | **Thread.** I messaggi partono dal thread di gioco; i comandi vanno eseguiti sul thread dell'interfaccia di Forge (il test usa `FThreads.invokeInEdtLater`) | `ProtocolGuiGameInProcessTest.java` | Il ponte instrada i comandi sul thread corretto |
| R7 | **Testi in inglese.** Prompt ed etichette arrivano già scritti, nella lingua di Forge (`FPref.UI_LANGUAGE`). Esiste l'italiano (`forge-gui/res/languages/it-IT.properties`, circa 4.200 righe contro le 4.480 dell'inglese) | prova del 29/11/2026 | Avviare Forge in `it-IT`; per fasi e zone il client usa i valori codificati (`Phase: "MAIN1"`) e li traduce lui |
| R8 | **Identificativi.** Gli id delle carte ripartono da 1 a ogni partita; lo stato di una carta ha id `idCarta × 16 + stato` | `DeltaPacket.makeDeltaKey` | Il client azzera tutto a ogni `setGameView` |

**Stato dopo la Fase 2** (`docs/PONTE.md`): R1 risolto per la modalità spettatore (filtro nel ponte, verificato dal test); R4 risolto (`HeadlessGuiBase`); R5 risolto installando Forge con `flatten:flatten`, senza bisogno di un pom aggregatore; R6 gestito (thread dell'interfaccia del ponte); R8 rispettato dal client di prova. R2, R3 e R7 restano per le fasi 4 e 5.

Nessuna logica di gioco essenziale è nascosta nelle interfacce oltre a R1 e R2: attacco, blocco, pagamento del mana e bersagli sono gestiti dagli `Input` comuni in `forge-gui/.../gamemodes/match/input/`.

## 7. Prova eseguita

Per non fermarci alla lettura, il 29/11/2026 abbiamo registrato una partita vera, fuori dal repository, su una copia di Forge:

- una «sonda» basata sul test di Forge `ProtocolGuiGameInProcessTest` registra in JSON ogni messaggio di `ProtocolGuiGame` (il sorgente è in `docs/studio/SondaJsonTest.java.txt`);
- partita Umano (Mountain e Raging Goblin) contro IA (Plains e Savannah Lions), seme fisso. L'umano è guidato dalla sonda: gioca una terra per turno, lancia goblin, attacca con tutto, passa;
- risultato: **576 messaggi in 9 turni**, nessun errore, 15,8 secondi. Distribuzione: `applyDelta` 173, `updateButtons` 99, `showPromptMessage` 97, `alertUser` 87, `awaitNextInput` 82, `setSelection` 22, `getAbilityToPlay` 8, `showCombat` 6, `setGameView` 1, `openView` 1;
- 23 tipi di evento diversi; i più frequenti: `GameEventZone` (313), `GameEventPlayerPriority` (176), `GameEventTurnPhase` (106), `GameEventCardChangeZone` (43), `GameEventCardTapped` (31).

Gli esempi in `protocol/esempi/` sono estratti da questa registrazione. È anche la prova pratica che l'architettura della Fase 2 regge: manca «solo» il trasporto WebSocket e il JSON fatto bene.

## 8. Conseguenze sul piano

- Il ponte non implementa `IGuiGame` metodo per metodo: implementa `IRemote` e riceve i comandi per `IGameController`, usando `ProtocolGuiGame` di Forge così com'è.
- Il formato JSON della bozza (`protocol/README.md`) segue la struttura di Forge: oggetti con proprietà più eventi. Così le carte e le meccaniche nuove arrivano senza cambiare il ponte.
- La Fase 2 deve includere fin da subito R1 (filtro delle informazioni nascoste), R4 e R5.
