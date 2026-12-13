# Il ponte — come funziona

> Fasi 2 e 4 (Issue #3 e #11), versione 0.3.0-alpha.1. Codice in `bridge/`. Spiegazione per chi non scrive Java.

## In una frase

Il ponte avvia Forge senza finestre, gli fa giocare una partita, e manda tutto quello che succede al client grafico come messaggi JSON su una connessione WebSocket locale. Toglie i dati che il giocatore non deve vedere. Dalla Fase 4 fa anche il viaggio inverso: riceve i clic e le scelte del giocatore e li consegna a Forge.

## Due modalità

| Avvio | Partita | Uso |
| --- | --- | --- |
| `AVVIA_PONTE.bat` (nessuna opzione) | **Tu contro l'IA**: «Rosso semplice» (Mountain, Raging Goblin, Gray Ogre) contro «Bianco semplice» (Plains, Savannah Lions, Pearled Unicorn) | Giocare (Fase 4) |
| `AVVIA_PONTE.bat --spettatore --veloce` | IA contro IA, il client guarda | Prove delle Fasi 2 e 3 |

## I pezzi

| File | A cosa serve | Paragone |
| --- | --- | --- |
| `HeadlessGuiBase.java` | Fa credere a Forge di avere un'interfaccia grafica: un thread per l'«interfaccia», niente finestre, niente suoni | Il cruscotto finto collegato a un motore al banco prova |
| `GuiPonte.java` | L'interfaccia di partita che diamo a Forge: è `ProtocolGuiGame` di Forge, con due aggiunte per la modalità spettatore | La presa a cui si attacca il cavo |
| `JsonRemote.java` | Riceve ogni messaggio di Forge e lo trasforma nel JSON di `protocol/README.md` | Il traduttore |
| `FiltroVisibilita.java` | Decide quali carte il client può conoscere; delle altre manda solo i dati pubblici | Il croupier che non mostra le carte coperte |
| `JsonValori.java` | Conversione dei singoli valori di Forge in JSON | Il dizionario del traduttore |
| `ServerProtocollo.java` | Il server WebSocket su `127.0.0.1`: solo questo PC può collegarsi | Il cavo |
| `Ponte.java` | Il programma: prepara Forge, apre il server, aspetta il client, avvia la partita, chiude | L'interruttore generale |
| `RichiesteBloccanti.java` | Le domande di Forge che fermano la partita («quale abilità?», «sì o no?», «come dividi il danno?»): le trasforma in un elenco di opzioni, aspetta la risposta del client, la controlla e la riconsegna a Forge | Il cameriere che porta la domanda al tavolo e torna con l'ordinazione giusta |
| `ComandiClient.java` | I clic del giocatore (carta, ritratto, OK, Annulla, attacca con tutti) diventano i comandi di Forge, eseguiti sul thread giusto | Il volante e i pedali |
| `ClientProva.java` | Client a riga di comando: stampa la partita in modo leggibile e controlla che non arrivino carte nascoste | Il tester collegato al posto del cruscotto vero |
| `PonteTest.java` | La prova automatica della Fase 2, eseguita dalla CI a ogni PR | Il collaudo di fine linea |
| `RichiesteBloccantiTest.java` | Prove delle richieste senza partita: risposte valide e non valide, client assente, divisione del danno | Il banco prova del cameriere |

## Il percorso di un messaggio

1. Forge gioca e chiama `GuiPonte` (per esempio: «una carta è stata tappata»).
2. `ProtocolGuiGame` di Forge raccoglie le proprietà cambiate e gli eventi in un pacchetto.
3. `JsonRemote` lo passa a `FiltroVisibilita`, che controlla ogni carta:
   - se il client può vederla e prima non poteva, la manda **completa** (nome, testo, forza...);
   - se non può vederla, manda solo proprietario, controllore, zona e poche proprietà pubbliche, con `"Nascosta": true`;
   - lo stato di una carta coperta (nome, costo, testo) non esce mai.
4. Il messaggio JSON parte sul WebSocket con la sua busta `{v, n, tipo, dati}`.

## Il percorso di un clic (Fase 4)

1. Il motore aspetta un'azione: manda il testo della richiesta, i due pulsanti con le etichette e le carte giocabili. Il client li mostra.
2. Il giocatore clicca una carta: il client manda `{"azione": "carta", "id": 28}`.
3. `ComandiClient` trova la carta nello stato di Forge e chiama `selectCard` sul thread dell'interfaccia del ponte, come farebbe l'interfaccia desktop di Forge.
4. Forge decide che cosa significa quel clic (giocare la terra, lanciare la magia, scegliere un attaccante...). Se non è valido, lo segnala e il client fa lampeggiare la richiesta.

Le **richieste bloccanti** sono diverse: Forge si ferma e aspetta una risposta precisa. `RichiesteBloccanti` manda un elenco di opzioni, tiene fermo il thread di gioco finché arriva la risposta, controlla che sia valida (altrimenti richiede), e la ritraduce negli oggetti di Forge. Due regole copiate dall'interfaccia desktop di Forge, perché lì stanno nell'interfaccia e non nel motore:

- una carta con una sola abilità si gioca senza chiedere quale (`CMatchUI.getAbilityToPlay`);
- il danno da combattimento si chiede solo se c'è davvero da scegliere; altrimenti va tutto al primo bloccante. Senza «ordine libero», un bloccante riceve danno solo dopo che quelli prima hanno danno letale (rischio R2).

Altre scelte del ponte con un giocatore umano:

- **Stop di fase come Forge.** Con l'interfaccia di rete, Forge legge gli stop da una copia che di solito riempie il client. Il ponte la riempie con le preferenze predefinite di Forge: ti fermi nelle tue fasi principali, nella dichiarazione dei bloccanti e, nel turno dell'IA, a inizio combattimento, attaccanti e fine turno.
- **Testi in italiano** (rischio R7): Forge parte in `it-IT`. La traduzione di Forge non è completa: alcune voci restano in inglese (per esempio «Alpha Strike») e nel registro compaiono avvisi per chiavi mancanti, innocui. Dalla 0.4.0-alpha.9 il ponte carica una copia dei testi italiani e inglesi con gli apostrofi raddoppiati (`TestiItaliani`, Issue #38): Forge li passa a `MessageFormat`, che altrimenti toglie gli apostrofi («Lintelligenza») e lascia `{0}` al posto dei nomi. Dalla 0.5.0-alpha.8 la stessa copia cambia in `{0}`, `{1}`… i «%s» delle righe italiane il cui inglese usa le graffe (per esempio il lancio della moneta: «%s, hai vinto»), che `MessageFormat` non riempie. Da togliere quando Forge unisce la sua correzione (PR Card-Forge/forge#11913) e aggiorniamo il submodule.
- **Carte giocabili evidenziate**: il ponte accende la preferenza di Forge che indica le carte su cui conviene agire.
- **Niente «Torna indietro»** (0.7.0-alpha.15): con la priorità, il secondo pulsante di Forge era «Annulla» (in italiano Forge chiama così il suo *Undo*), che riavvolge la partita fino all'ultimo segreto rivelato, anche dopo che una magia si è risolta (Dragon's Hoard tornata in mano nella prova del 13/12/2026). Il ponte imposta `UI_UNDO_MODE` su *Off*: il pulsante torna «Concludi il turno». L'«Annulla» del pagamento (`InputPayMana`) è un'altra cosa e resta.
- **Client che si chiude a metà partita**: il giocatore abbandona e il ponte si chiude. Per una nuova partita si riavvia il ponte.

## Tre problemi trovati costruendolo, e come sono risolti

1. **Valori «congelati».** Durante un'azione Forge rimanda la scrittura di alcune proprietà, come la zona: l'oggetto carta può dire ancora «in mano» quando la carta è già in campo. Il ponte legge anche le proprietà in attesa (`JsonValori.effettive`), come fa Forge stesso in rete.
2. **Copie della stessa carta.** Forge può tenere più copie di una carta, per esempio quella ricordata da una rivelazione. La copia vera è quella che sta in una zona di un giocatore o in pila: il ponte la ritrova così (`FiltroVisibilita.indicizza`), con lo stesso criterio di Forge.
3. **Modalità spettatore.** Forge collega l'invio degli eventi solo ai giocatori umani, e in modalità spettatore chiama alcuni metodi dal thread sbagliato. `GuiPonte` collega l'invio da sé e scarta quelle chiamate: le stesse informazioni arrivano comunque con gli aggiornamenti.

I primi due li ha scoperti il test, che controlla che zona delle carte ed elenchi dei giocatori coincidano a fine partita.

## La prova (criterio della Fase 2)

`PonteTest` avvia il ponte, collega il client di prova e fa giocare IA Rossa (Mountain, Raging Goblin) contro IA Bianca (Plains, Savannah Lions), seme 7, a velocità rapida. Controlla che:

- la partita arrivi alla fine con un vincitore, e il client lo sappia;
- tutti i messaggi rispettino il protocollo, senza buchi nella numerazione;
- arrivino lo stato completo, gli aggiornamenti e un solo messaggio di fine;
- **nessuna informazione nascosta** arrivi al client, ma le carte scoperte arrivino con il nome (il filtro non deve coprire troppo);
- zona di ogni carta ed elenchi dei giocatori coincidano;
- nessuna richiesta bloccante resti senza risposta.

Risultato al 29/11/2026: partita di 68 turni, vince IA Bianca (l'avversaria finisce le carte da pescare), 850 messaggi, nessuna fuga, circa 70 secondi.

## La prova della Fase 4

La partita con un umano la prova il client Godot, con un pilota automatico che usa gli stessi comandi dei clic (`docs/CLIENT.md`). Al 6/12/2026: partita di 17 turni in circa 25 secondi; il pilota gioca 6 terre e 9 creature, attacca 4 volte, blocca 5 volte; nessuna informazione nascosta arrivata al client, controllata messaggio per messaggio. `RichiesteBloccantiTest` prova le richieste che con questi mazzi non capitano (scelte da elenco, risposte sbagliate, divisione del danno).

## La prova della Fase 6: partita a 4

Dalla 0.5.0-alpha.1 il ponte gioca anche Commander a 4: con `--avversari 3` tu giochi contro tre IA, da spettatore (`--spettatore --avversari 3`) giocano quattro IA. I mazzi delle IA non indicati con `--mazzo-ia` (anche più nomi separati da `;`) sono precostruiti scelti a caso dal seme, diversi fra loro e dal tuo. La CI fa giocare quattro IA fino alla fine, in sottofondo mentre il client gioca le sue partite, e controlla con il client di prova che nessuna carta nascosta arrivi al client.

Prima misura (08/12/2026, seme 7, velocità rapida): 82 turni (circa 20 giri del tavolo) in 8 minuti; 1.357 messaggi, 4,7 MB in tutto; il più grande 148 KB (la nascita delle carte); nessuna informazione nascosta inviata. Con il pilota al posto tuo contro tre IA: 61 turni in 7 minuti, animazioni comprese; i turni delle IA non fanno aspettare. Il client di oggi però disegna un solo avversario: la stessa prova segnala le zone di comando mancanti degli altri due, una scritta dell'IA che copre una carta e blocchi non riusciti (si può bloccare solo chi attacca te). Forge fa attaccare il primo avversario finché non tocchi un altro giocatore (`InputAttack`): il tavolo a 4 dovrà mostrarlo.

## Come provarlo a mano

Serve un terminale con Java 17 e Maven (sul PC di Dani: il terminale di IntelliJ, oppure Maven installato a parte). Dalla radice del repository:

```bash
git submodule update --init --depth 1
cd forge && mvn -B -pl forge-gui -am flatten:flatten install -DskipTests && cd ..
cd bridge
mvn -B exec:java -Dexec.args="--spettatore"        # finestra 1: il ponte, IA contro IA a velocità normale
mvn -B exec:java -Dexec.mainClass=frg.bridge.ClientProva   # finestra 2: il client di prova (solo spettatore)
```

Senza `--spettatore` il ponte apre una partita Umano contro IA e serve il client Godot. Dalla 0.4.0-alpha.6, senza `--mazzo-umano` né `--mazzo-ia`, il ponte manda al client l'elenco dei mazzi Commander precostruiti (messaggio `mazzi`, letto in meno di un secondo) e aspetta la scelta della schermata «Nuova partita» (`nuovaPartita`): è il modo normale di giocare con `GIOCA.bat`. Il mazzo «a caso» dell'avversario cambia a ogni partita. Dalla 0.5.0-alpha.5 la schermata sceglie anche quanti avversari (da 1 a 3, `avversari` e `ie` in `nuovaPartita`): con più di uno si gioca Commander a più giocatori, come con `--avversari`. Dalla 0.4.0-alpha.8 anche il mescolamento cambia: senza `--seme` il ponte sceglie un seme a caso e lo scrive all'avvio («Seme della partita: …»); con `--seme N` la partita si rigioca uguale (la CI usa `--seme 7`). Vale per l'1 contro 1: con quattro giocatori lo stesso seme non basta (la stessa partita fra quattro IA con seme 7 è finita al turno 82 in locale e al 58 nella CI). Dalla 0.6.0-alpha.1 (Fase 7), mentre aspetta la scelta, il ponte risponde anche all'editor dei mazzi (`EditorMazzi`, messaggi in `protocol/README.md`): elenca, apre, cerca, controlla e salva i mazzi Commander del giocatore nella cartella dell'editor di Forge, e la schermata può scegliere uno di questi come tuo mazzo (`"origineTu": "utente"`). Prima della partita il ponte manda anche `precarica`, i percorsi delle illustrazioni del tuo mazzo. Con l'umano il ponte spegne l'elenco iniziale di Forge delle carte che l'IA gioca male (`setWarnAboutAICards(false)`): mostrava carte del grimorio dell'avversario.
Opzioni del ponte, con `-Dexec.args="..."`: `--spettatore`, `--porta 8765`, `--seme N` (predefinito: a caso dalla 0.4.0-alpha.8; prima era sempre 7), `--veloce` (solo spettatore), `--attesa-client 600` (secondi di attesa del client), `--durata-max` (secondi; 3600 da spettatore, 4 ore con l'umano), `--avversari 1-3` (dalla Fase 6: con 2 o 3 si gioca a Commander contro più IA), `--mazzo-umano` e `--mazzo-ia` (dalla Fase 5; `--mazzo-ia` accetta più nomi separati da `;`; saltano la schermata «Nuova partita»: un file `.dck` di Forge oppure il nome di un mazzo Commander precostruito di Forge, per esempio `'Arm for Battle [CMR] [2020]'`, cercato in `forge/forge-gui/res/quest/commanderprecons`; se entrambi hanno un comandante si gioca con le regole Commander; senza, i due mazzi semplici della Fase 4).
Con `-Dfrg.registro=partita.jsonl` sul client di prova, ogni messaggio ricevuto finisce in un file, una riga per messaggio.

## Limiti noti (da affrontare nelle fasi successive)

- **Richiesta a cui risponde ancora Forge**: solo `manipulateCardList`, che arriva soltanto con un'impostazione di Forge che il ponte non usa. Il ponte la segnala (`richiestaNonGestita`) e dà a Forge la scelta predefinita; la prova del client fallisce se arriva. Le altre tre della Issue #36 hanno una forma propria dalla 0.5.0-alpha.2 (vedi `protocol/README.md`): `dividi` per `assignGenericAmount`; `order` con un minimo e un massimo per i sottoinsiemi (che non sono rari: «Profetizza 2» passa da lì, come stremare, arruolare e «scegli fino a N carte» da una zona nascosta); il numero oltre 9 di `getInteger` («Altro…» con `numero`) e `showInputDialog` senza voci.
- **Visibilità con giocatori veri.** Con un giocatore umano si usa la regola di Forge (`canBeShownToAny`): verificata in Fase 4 su mano e grimori; rivelazioni e carte guardate restano da verificare in Fase 5.
- **Una partita per avvio, salvo con «Nuova partita».** Da spettatore o con i mazzi da riga di comando, finita la partita il ponte si chiude. Con la schermata «Nuova partita» (`GIOCA.bat`), dalla 0.6.0-alpha.2 il ponte resta acceso: dopo `fine` rimanda `mazzi` e aspetta un'altra scelta, finché il client resta collegato (o si ricollega entro 20 secondi); ogni partita ha un seme nuovo, scritto nel registro. Il client della 0.5 si scollega a fine partita, quindi sul PC non cambia niente finché non arriva il menu.
- **Carte a faccia in giù in campo** (morph, manifestazione): coperte per intero; i dati pubblici di queste carte (forza 2/2) andranno aggiunti.
- **Id e ordine dei mazzi.** Gli id delle carte seguono l'ordine con cui Forge crea i mazzi: in teoria un client potrebbe dedurre qualcosa dall'id di una carta coperta. È lo stesso limite del gioco in rete di Forge; da valutare se rimescolare gli id nel ponte.
- **Cartella di Forge condivisa.** Il ponte usa la stessa cartella utente di un Forge installato sullo stesso PC (cache delle immagini comprese). Crea le cartelle se mancano e non salva preferenze; dalla 0.6.0-alpha.1 scrive però i mazzi Commander salvati dall'editor, nella stessa cartella `decks/commander` dell'editor di Forge (voluto: Forge li vede). Non sovrascrive un mazzo senza conferma. Le prove usano una cartella temporanea.
