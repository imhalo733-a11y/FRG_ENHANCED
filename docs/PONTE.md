# Il ponte — come funziona

> Fase 2 (Issue #3), versione 0.2.0-alpha.1. Codice in `bridge/`. Spiegazione per chi non scrive Java.

## In una frase

Il ponte avvia Forge senza finestre, gli fa giocare una partita, e manda tutto quello che succede al client grafico come messaggi JSON su una connessione WebSocket locale. Toglie solo i dati che il giocatore non deve vedere.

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
| `ClientProva.java` | Client a riga di comando: stampa la partita in modo leggibile e controlla che non arrivino carte nascoste | Il tester collegato al posto del cruscotto vero |
| `PonteTest.java` | La prova automatica della Fase 2, eseguita dalla CI a ogni PR | Il collaudo di fine linea |

## Il percorso di un messaggio

1. Forge gioca e chiama `GuiPonte` (per esempio: «una carta è stata tappata»).
2. `ProtocolGuiGame` di Forge raccoglie le proprietà cambiate e gli eventi in un pacchetto.
3. `JsonRemote` lo passa a `FiltroVisibilita`, che controlla ogni carta:
   - se il client può vederla e prima non poteva, la manda **completa** (nome, testo, forza...);
   - se non può vederla, manda solo proprietario, controllore, zona e poche proprietà pubbliche, con `"Nascosta": true`;
   - lo stato di una carta coperta (nome, costo, testo) non esce mai.
4. Il messaggio JSON parte sul WebSocket con la sua busta `{v, n, tipo, dati}`.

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

## Come provarlo a mano

Serve un terminale con Java 17 e Maven (sul PC di Dani: il terminale di IntelliJ, oppure Maven installato a parte). Dalla radice del repository:

```bash
git submodule update --init --depth 1
cd forge && mvn -B -pl forge-gui -am flatten:flatten install -DskipTests && cd ..
cd bridge
mvn -B exec:java                                   # finestra 1: il ponte, velocità normale
mvn -B exec:java -Dexec.mainClass=frg.bridge.ClientProva   # finestra 2: il client di prova
```

Opzioni del ponte, con `-Dexec.args="..."`: `--porta 8765`, `--seme 7`, `--veloce`, `--attesa-client 600` (secondi di attesa del client), `--durata-max 3600`.
Con `-Dfrg.registro=partita.jsonl` sul client di prova, ogni messaggio ricevuto finisce in un file, una riga per messaggio.

## Limiti noti (da affrontare nelle fasi successive)

- **Solo spettatore.** Le richieste bloccanti (`getAbilityToPlay`, `assignCombatDamage`...) non sono gestite: in Fase 2 non arrivano, e se arrivassero il ponte lo segnala (`richiestaNonGestita`) e lascia la scelta predefinita di Forge. Arrivano con la Fase 4.
- **Visibilità con giocatori veri.** Da spettatore la regola è semplice (zone pubbliche, carte scoperte). Con un giocatore umano si usa la regola di Forge (`canBeShownToAny`); andrà verificata in Fase 4 su mano, rivelazioni e carte guardate.
- **Carte a faccia in giù in campo** (morph, manifestazione): coperte per intero; i dati pubblici di queste carte (forza 2/2) andranno aggiunti.
- **Id e ordine dei mazzi.** Gli id delle carte seguono l'ordine con cui Forge crea i mazzi: in teoria un client potrebbe dedurre qualcosa dall'id di una carta coperta. È lo stesso limite del gioco in rete di Forge; da valutare se rimescolare gli id nel ponte.
- **Preferenze di Forge condivise.** Il ponte usa la stessa cartella utente di un Forge installato sullo stesso PC (cache delle immagini comprese). Crea le cartelle se mancano ma non salva preferenze; va comunque tenuto presente.
