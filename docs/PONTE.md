# Il ponte — come funziona

> Fasi 2 e 4 (Issue #3 e #11), versione 0.3.0-alpha.1. Codice in `bridge/`. Spiegazione per chi non scrive Java.

## In una frase

Il ponte avvia Forge senza finestre, gli fa giocare una partita, e manda tutto quello che succede al client grafico come messaggi JSON su una connessione WebSocket locale. Toglie i dati che il giocatore non deve vedere. Dalla Fase 4 fa anche il viaggio inverso: riceve i clic e le scelte del giocatore e li consegna a Forge.

## Le modalità

| Avvio | Partita | Uso |
| --- | --- | --- |
| `AVVIA_PONTE.bat` (nessuna opzione) | **Tu contro l'IA**: «Rosso semplice» (Mountain, Raging Goblin, Gray Ogre) contro «Bianco semplice» (Plains, Savannah Lions, Pearled Unicorn) | Giocare (Fase 4) |
| `AVVIA_PONTE.bat --spettatore --veloce` | IA contro IA, il client guarda | Prove delle Fasi 2 e 3 |
| `AVVIA_PONTE.bat --umani 2` | Più persone nella stessa partita, ognuna con il suo client, sullo stesso PC (dalla 0.7.0-alpha.51) | Prove della Fase 9 |

## I pezzi

| File | A cosa serve | Paragone |
| --- | --- | --- |
| `HeadlessGuiBase.java` | Fa credere a Forge di avere un'interfaccia grafica: un thread per l'«interfaccia», niente finestre, niente suoni | Il cruscotto finto collegato a un motore al banco prova |
| `GuiPonte.java` | L'interfaccia di partita che diamo a Forge: è `ProtocolGuiGame` di Forge, con due aggiunte per la modalità spettatore | La presa a cui si attacca il cavo |
| `JsonRemote.java` | Riceve ogni messaggio di Forge e lo trasforma nel JSON di `protocol/README.md` | Il traduttore |
| `FiltroVisibilita.java` | Decide quali carte il client può conoscere; delle altre manda solo i dati pubblici | Il croupier che non mostra le carte coperte |
| `NumeriCarte.java` | Fra più persone dà a ogni client numeri suoi per le carte, e li ritraduce quando rispondono (dalla 0.7.0-alpha.51) | Il mazziere che mescola i dorsi |
| `JsonValori.java` | Conversione dei singoli valori di Forge in JSON | Il dizionario del traduttore |
| `ServerProtocollo.java` | Il server WebSocket su `127.0.0.1`: solo questo PC può collegarsi. Fra più persone dà un posto a ogni client | Il cavo |
| `Persona.java` | Una persona seduta a una partita fra più persone: il suo posto, la sua interfaccia di Forge, il suo filtro, i suoi comandi, la sua uscita (dalla 0.7.0-alpha.51) | La sedia al tavolo |
| `TavoloOnline.java` | Il tavolo di chi ospita: chi è seduto, con che mazzo, chi è pronto (Issue #138) | Il padrone di casa che assegna le sedie |
| `Invito.java`, `Cifra.java` | L'invito da mandare agli amici e il canale cifrato che ne nasce | La chiave di casa e la busta chiusa |
| `ServerAmici.java`, `Rete.java`, `PortaRouter.java` | La porta da cui entrano gli amici, gli indirizzi di questo PC, la richiesta al router di aprirla | Il citofono |
| `Ponte.java` | Il programma: prepara Forge, apre il server, aspetta il client, avvia la partita, chiude | L'interruttore generale |
| `RichiesteBloccanti.java` | Le domande di Forge che fermano la partita («quale abilità?», «sì o no?», «come dividi il danno?»): le trasforma in un elenco di opzioni, aspetta la risposta del client, la controlla e la riconsegna a Forge | Il cameriere che porta la domanda al tavolo e torna con l'ordinazione giusta |
| `ComandiClient.java` | I clic del giocatore (carta, ritratto, OK, Annulla, attacca con tutti) diventano i comandi di Forge, eseguiti sul thread giusto | Il volante e i pedali |
| `RisoluzioneDaSola.java` | Con «Automatica» preme «Risolvi» al posto del giocatore quando in cima alla pila c'è una cosa sua. Una volta sola per richiesta: `StackYield` di Forge passerebbe anche davanti alla risposta di un avversario | Il compagno che gira la carta mentre tu guardi |
| `PagamentoDaSolo.java` | Con «Automatica» paga il mana di ciò che il giocatore gioca, con il pianificatore di «Auto» (`ComputerUtilMana`). Prima gli dice quali fonti non toccare: quelle che si consumano, quelle che servono per un'altra carta della mano o per il comandante e la terra o la creatura che la magia sta per migliorare, se si può pagare anche senza. Le stesse attenzioni valgono per il pulsante «Auto». Quando non tocca a lui la richiesta arriva come sempre. Nel registro: «Si paga da sola» | Il cassiere che paga con gli spiccioli giusti e ti lascia la banconota che serve dopo |
| `PagamentoImpossibile.java` | Dice se il mana che un effetto chiede di pagare di sicuro non c'è: conta la riserva più un mana per ogni fonte semplice, e se trova qualcosa che non sa contare (Sol Ring, Mana Flare, costi pagabili con la vita) lascia la domanda. `GuiPonte` allora risponde «non pago» e scrive nel registro «Non puoi pagare, risposto no» | Il compagno che non ti chiede sette monete quando ne hai una |
| `GiocatoreIa.java`, `CondizioniFerme.java`, `RicercaSuMisura.java` | L'IA di Forge con tre aggiunte: non riprova un lancio impossibile; mentre pensa, le condizioni che contano carte («se controlli tre o più Draghi») si controllano una volta sola e non per ogni coppia di creature; se il PC non riesce a finire le mosse che prova in anticipo, ne prova meno. Oltre 3,5 secondi per decisione scrive nel registro «L'IA ha pensato … ms» (29/12/2026) | Il giocatore che si segna i conti invece di rifarli ogni volta |
| `Telemetria.java`, `Riassunto.java`, `CaricoPc.java` | Il registro di ogni partita in `registri/`: cronaca di Forge, messaggi in breve, errori, controlli automatici che scrivono «ATTENZIONE» (dalla 0.7.0-alpha.16) | La scatola nera dell'aereo, con la spia che si accende |
| `Avvio.java` | Dice a che punto è il caricamento di Forge, con le righe `[avvio]` nel registro d'avvio: fa da «barra» a `FModel.initialize` (dal 25/12/2026, `docs/CLIENT.md`) | Il cartello «mancano 3 fermate» |
| `ConsoleSuFile.java` | Con `-Dfrg.console=FILE` la console del ponte va in un file (nel pacchetto per Windows `registri/ponte-avvio.log`, perché il ponte parte senza finestra); l'apertura precedente resta in `…-precedente.log` (dalla 0.7.0-alpha.23, `docs/PACCHETTO.md`) | La scatola nera anche prima del decollo |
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

Di una carta il client può avere tre viste (`FiltroVisibilita.Vista`, dalla 0.7.0-alpha.51):

| Vista | Quando | Cosa arriva |
| --- | --- | --- |
| Intera | La può guardare | Tutto, tranne tre testi interni di Forge che nominano altre carte (`Remembered`, `PaperCardBackup`, `Dependencies`) |
| Dorso | Creatura a faccia in giù di un altro, in campo o in pila | La 2/2 coperta: forza, segnalini, tappata, combattimento. Mai che carta è |
| Nascosta | Mano e grimorio altrui, esilio a faccia in giù | Solo i dati pubblici, con `"Nascosta": true` |

## Più persone nella stessa partita (Fase 9, Issue #132)

Forge sa già giocare con più persone: basta dargli un'interfaccia per ognuna. Il ponte ne crea una per client, con il suo filtro. Niente è in comune tranne la partita.

- **Posti.** Ogni client prende il primo posto libero; quando ci sono tutti si chiudono gli ingressi. Chi arriva dopo viene chiuso fuori con il codice 4001: al posto di un altro ne vedrebbe la mano.
- **Chi se ne va perde.** Forge aspetta per sempre la risposta di chi non c'è più (`InputQueue` si libera solo a partita finita). Il ponte lo fa arrendere e fa cadere ogni domanda rivolta a lui; per lui arriva subito `fine`, gli altri continuano. Se non resta nessuna persona, la partita si chiude.
- **Una domanda alla volta.** Due thread di Forge possono chiedere insieme alla stessa persona (quando uno abbandona, le sue carte a faccia in giù si mostrano due volte). `RichiesteBloccanti` manda la seconda solo dopo la risposta alla prima: il client ne ricorda una sola.
- **Cosa non sa l'altro.** Oltre alle carte: se hai qualcosa da giocare adesso (`HasAvailableActions`), quali carte puoi giocare fuori dalla mano (`Flashback`), l'elenco delle carte del tuo mazzo (`precaricaAvversari`, che contro le IA resta).

**I numeri delle carte.** Forge numera le carte nell'ordine della lista del mazzo e manda il grimorio nell'ordine vero: chi conosce il mazzo leggerebbe tutto. `NumeriCarte` lavora sul messaggio già pronto, subito prima di spedirlo:

- le carte coperte di una mano o di un grimorio formano un mucchio: i loro numeri dicono solo quante sono, sempre in ordine crescente. Mescolare il grimorio non si vede;
- quando una carta lascia il mucchio prende a caso il numero di una delle sue compagne. Il client la anima dalla mano alla pila, ma non sa da quanto tempo era lì;
- sul campo, in pila e nel cimitero una carta tiene il suo numero, come al tavolo vero. Il comandante lo tiene sempre, perché i danni si contano su di lui.

Il registro usa i numeri di Forge, i messaggi di un client i suoi: per la stessa carta sono diversi.

**Le prove.** `NumeriCarteTest` misura quanto indovina un client truccato: non più del caso. `FugheFraPersoneTest` gioca partite fra due persone con mazzi pieni di creature coperte. Una spia confronta ogni messaggio con la partita vera di Forge e fallisce se nomina una carta che l'altro tiene nascosta. Una carta coperta che lascia il campo non è più nascosta: chi la possiede la mostra a tutti (regola 708.9), anche se torna in mano. Controprova del 23/12/2026: togliendo dal filtro, una per volta, le tre protezioni nuove (dorso, testi interni, dati solo miei), la prova fallisce ogni volta. `PartitaFraPersoneTest` usa collegamenti veri: partita intera, terzo client respinto, chi si scollega, chi abbandona con un'IA al tavolo. Nella `Verifica` due client Godot giocano l'uno contro l'altro.

Per provarlo a mano: il ponte con `--umani 2`, poi due client Godot.

## Il tavolo online (Fase 9, Issue #138)

Chi ospita ha Forge, il ponte e la partita sul suo PC. Gli amici aprono lo stesso gioco, incollano l'invito e il loro client parla con il ponte di chi ospita invece che con il proprio (che serve loro solo per i mazzi). Non c'è nessun server nostro.

1. **«Ospita»** (`tavolo: ospita`): `TavoloOnline` apre `ServerAmici` sulla porta 41414, cerca gli indirizzi del PC (`Rete`), chiede al router di aprire la porta (`PortaRouter`, UPnP) e prepara l'invito. L'invito arriva subito con gli indirizzi di casa e si completa in pochi secondi con quello pubblico (`completo`).
2. **L'invito** contiene gli indirizzi (casa, Tailscale se c'è, internet), la porta e una chiave a caso, nuova a ogni tavolo. L'amico li prova tutti insieme e tiene il primo che risponde.
3. **La chiave** apre un canale cifrato (`Cifra`). Chi si collega senza la chiave giusta riceve 16 byte a caso e viene chiuso; non sa nemmeno che c'è un tavolo. L'ordine e l'interezza dei messaggi sono firmati.
4. **`entra`** (nome e versione) dà il posto, mai il solo collegamento. Versione diversa, tavolo pieno, tolto da chi ospita: l'amico legge perché.
5. **Il mazzo** dell'amico arriva come lista di carte con «Ci sono»; il ponte di chi ospita lo ricostruisce con le sue carte. Controlla che ci sia un comandante, non che il mazzo sia legale: fra amici vale la fiducia, e ognuno vede sul proprio PC se il suo mazzo ha problemi.
6. **«Inizia la partita»**: da qui vale tutto ciò che è scritto sopra per le più persone. `Persona` non sa se il suo collegamento è locale o online (`Posti`).

**La strada fino a casa.** Tre casi, lo stesso codice: stessa rete di casa; porta aperta sul router, da sola con UPnP o a mano (41414 TCP); una rete privata come Tailscale. Se il router non apre la porta e non c'è Tailscale, la schermata lo dice («Da fuori casa tua gli amici potrebbero non entrare.»). Se il gestore mette la casa dietro un indirizzo condiviso (CGNAT) la porta aperta non basta: serve Tailscale, come con Forge originale. L'indirizzo pubblico, se il router non lo dice, si chiede a `checkip.amazonaws.com`: parte una richiesta vuota, senza dati del gioco.

**Cosa si riusa di Forge.** L'idea di aprire la porta con UPnP e la sua libreria (jupnp), più tutta la partita. Non la sua rete: collega fra loro programmi Forge con oggetti Java, il nostro client parla JSON.

**Segreti.** L'invito, la chiave e gli indirizzi non vanno mai in un registro o nella console: `ponte-avvio.log` e i registri si mandano in giro. Lo controlla la partita `online` di `strumenti/prova-partite.sh`.

**Quando qualcuno esce.** Un amico che esce, o che cade per più di 20 secondi, perde e gli altri continuano: il rientro non c'è ancora (decisione aperta). Se esce chi ospita la partita finisce per tutti, con un avviso. Alla chiusura del tavolo la porta del router si richiude.

**Le prove.** `InvitoTest` e `CifraTest` (messaggi toccati, ripetuti, spostati, chiave sbagliata), `TavoloOnlineTest` (versione diversa, tavolo pieno, posto tolto, partita intera cifrata, chi ospita se ne va). Nella `Verifica` la partita `online`: due ponti e due client Godot che si trovano con l'invito e giocano fino in fondo. Il router vero e una linea di casa vera non sono ancora provati; la porta è stata aperta e richiusa su un router finto.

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
- **Il mana si paga da solo** (`PagamentoDaSolo`, 26/12/2026). Forge manda i pulsanti di un pagamento due volte («Auto» spento, poi acceso se trova come pagare) e infine il testo: `GuiPonte` tiene i primi in sospeso, decide ai secondi e paga al testo, quindi al client non arriva niente. Si decide una volta per richiesta. Mentre si paga i comandi del client non valgono (`staPagando`): un OK in quel momento pagherebbe due volte. Per far tenere da parte una fonte senza toccare Forge, chi paga è un `PlayerControllerAi` la cui memoria la dà già per impegnata in un altro costo (`PAYS_TAP_COST`); le riserve di Forge (`HELD_MANA_SOURCES_…`) valgono solo per le IA vere. Misura del 26/12/2026 su campi e mani a caso da 100 mazzi Commander precostruiti, 1.188 lanci: Forge da solo rendeva impossibile una seconda carta della mano in 21 casi su 612 e il comandante in 10 su 230; così 2 e 1.
- **Il bersaglio non paga la sua magia** (`PagamentoDaSolo.bersagliDaTenere`, 27/12/2026). Il bersaglio si sceglie prima di pagare, e Forge pagava Fertile Ground tappando proprio la terra scelta (segnalazione del beta tester, riprodotta con quattro Foreste). Si tiene per ultimo un tuo permanente bersaglio di `Attach`, `Animate`, `Pump`, `PutCounter` o `Protection`; non se l'effetto lo stappa. Fra il bersaglio e un Tesoro si tiene il Tesoro. Con «Completa» passa di qui anche «Auto» (`GuiPonte.pagaConAuto`); se c'è qualcosa da scegliere «Auto» resta quello di Forge.
- **La stessa richiesta due volte** (27/12/2026). `InputProxy.update` può mostrare due volte la stessa `Input`: il pagamento da solo lasciava passare la seconda, che lampeggiava sul tavolo e per un istante accettava comandi. Ora ogni pagamento parte una volta sola (`pagamentoPartito`).
- **«Concludi il turno» senza interruzioni** (0.7.0-alpha.29): il pulsante usa il passaggio fino a fine turno di Forge (`autoPassUntilEndOfTurn`). Per difetto Forge lo interrompe quando un avversario lancia una magia o ti attacca (`YIELD_INTERRUPT_ON_OPPONENT_SPELL`, `YIELD_INTERRUPT_ON_ATTACKERS`): a 4 giocatori la partita si fermava di continuo. Il ponte le spegne, su richiesta del responsabile. Bloccanti, bersagli e scelte obbligatorie sono richieste a parte e si fermano lo stesso; le finestre in cui si può solo rispondere vengono saltate. Alla fine del turno Forge spegne il passaggio da solo (`PhaseHandler`), quindi non si trascina nel turno dopo.
- **Niente carte coperte a fine partita** (27/12/2026). Quando un giocatore perde, Forge mostra le carte che aveva a faccia in giù e aspetta un «Ho visto» (`Game.onPlayerLost`). Il ponte risponde da solo (`RichiesteBloccanti.coperteDiFinePartita`), anche quando a perdere è uno solo di tre avversari. Le rivelazioni a partita in corso restano.
- **Uscire chiude sempre la partita** (`Uscita`): arrendersi non basta quando restano due o più IA, perché Forge toglie solo il giocatore e continua. Il ponte chiude la partita con `GameEndReason.AllHumansLost`, come fa Forge nella sua interfaccia, e senza vincitore. Vale per «Menu principale», da eliminato e quando il client si scollega; poi il ponte aspetta un'altra partita (`UscitaDaPartitaTest`). Fra più persone decide `Persona`: gli altri continuano.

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

## Il registro della partita (dalla 0.7.0-alpha.16)

Regola del responsabile (13/12/2026): **a fine di ogni partita di prova si legge il registro**. Il ponte scrive un file per partita in `registri/` dentro la cartella del progetto (sul PC: `C:\ForgeSviluppo\FRG_ENHANCED\registri`). La cartella non va su GitHub (`.gitignore`) e tiene gli ultimi 30 registri.

- **Nome**: `data_ora_semeN` più l'esito: `_ok.txt` senza avvisi, `_3-avvisi.txt` con tre avvisi diversi, `_in-corso.txt` mentre si gioca (se resta così, il ponte si è chiuso a metà).
- **In cima, a partita finita**: versione, seme, mazzi, durata, vincitore, quanti controlli sono stati fatti e l'elenco degli avvisi, ognuno con quante volte si è visto e quando la prima volta. Poi la legenda.
- **Anche in cima, la velocità** (dalla 0.7.0-alpha.53): quanto processore e memoria usa Java (regole e IA), quanto costa aggiornare il tavolo, quanti scatti si vedono e su che PC. Serve a capire se un PC lento lo è per l'IA o per il disegno. Processore vicino alla durata della partita = Java occupa sempre un core. Aggiornamenti brevi ma fotogrammi lunghi = è la scheda video.
- **Il carico del PC** (`CaricoPc.java`, dal 25/12/2026): ogni 5 secondi il ponte misura la memoria libera e il processore di tutto il computer, e quanto ne usa Java. In cima ci sono media ed estremi e, accanto a ognuno dei 12 scatti peggiori, com'era il PC in quel momento; nella cronaca c'è una riga `PC` al minuto. Memoria libera quasi finita = Windows usa il disco al suo posto; processore pieno con Java basso = lavora il gioco o un altro programma. Sono solo numeri: i nomi dei programmi aperti non si leggono e non si scrivono.
- **Sotto, la cronaca**: una riga per fatto, con minuti dall'inizio, turno e fase di Forge. `GIOCO` = il registro di gioco di Forge (GameLog: lanci, danni, morti, cambi di zona); `→CLIENT` = ogni messaggio del ponte, in breve (degli aggiornamenti solo zona, controllore, tappata, danno, segnalini, forza, costituzione, vita, pila, turno e fase); `←CLIENT` = clic e risposte; `PONTE`, `ERRORE`, `NOTA` = righe stampate dal ponte o da Forge (le traduzioni italiane mancanti di Forge e il rumore noto dell'IA di Forge, come «implementation of confirmAction», «AI Attack declaration invalid» o una simulazione dell'IA fallita, sono solo note, contate a parte nel riepilogo; su un PC lento anche l'IA che finisce il tempo per pensare e le carte giocabili non controllate tutte, con una riga «PC lento» in cima).

### I controlli automatici

Pochi e sicuri: un falso allarme insegna a ignorare gli avvisi, quindi ogni controllo guarda la partita solo quando è ferma.

| Avviso | Quando | Cosa vuol dire |
| --- | --- | --- |
| `danno-letale`, `costituzione-zero` | A ogni priorità di qualunque giocatore (evento `GameEventPlayerPriority`, che Forge manda dopo le azioni di stato, regola 117.3) | Una creatura in campo ha danno ≥ costituzione senza indistruttibile, o costituzione 0: le regole dovevano toglierla. Il criterio è quello di `GameAction.checkStateEffects` di Forge. Se un effetto ha sostituito la distruzione lasciando il danno (raro) è un falso allarme, e il registro intorno lo mostra |
| `vista-carta`, `vista-vita` | A ogni priorità | Forza, costituzione, danno o vita che il ponte manda (la «vista» di Forge) diversi dallo stato vero delle carte |
| `zona`, `manca`, `pila`, `pila-fantasma`, `numeri` | Quando Forge aspetta te (messaggio `tocca`) e il client manda il `controllo` | Il tavolo mostra una carta in una zona diversa da Forge, non mostra una carta che Forge ha in una zona visibile, ha righe della pila diverse, mostra in lancio una carta che non è in pila, o mostra forza, costituzione o danno diversi. Il confronto vale solo se nel frattempo non è cambiato niente: altrimenti si salta e si conta («saltati») |
| `ia-a-vuoto` | Quando Forge scrive «AI looped too much with» | L'IA ha riprovato 999 volte la stessa mossa in una fase. Le regole restano giuste, ma il gioco è rimasto fermo per secondi. Il caso noto (Life from the Loam, 27/12/2026) è evitato da `GiocatoreIa.java` |
| `errore-client`, `errore-ponte`, `messaggi-persi`, `informazione-nascosta` | Sempre | Errori degli script del client, eccezioni del ponte o di Forge, messaggi persi, carte coperte arrivate al client |

Un avviso uguale (stesso codice e stessa carta) si scrive una volta e poi si conta. Il registro resta sul PC e contiene la partita e il modello di processore e scheda video, niente dati personali; contiene però anche carte coperte (la cronaca di Forge e i nomi nelle differenze): non va letto durante la partita.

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
Opzioni del ponte, con `-Dexec.args="..."`: `--spettatore`, `--porta 8765`, `--seme N` (predefinito: a caso dalla 0.4.0-alpha.8; prima era sempre 7), `--veloce` (solo spettatore), `--attesa-client 600` (secondi di attesa del client), `--durata-max` (secondi; 3600 da spettatore, 4 ore con l'umano), `--avversari 1-3` (dalla Fase 6: con 2 o 3 si gioca a Commander contro più IA), `--umani 2-4` (dalla Fase 9: quante persone, ognuna con il suo client; `--avversari` allora parte da 0, in tutto al massimo 4 giocatori, e `--mazzo-umano` accetta più nomi separati da `;`), `--mazzo-umano` e `--mazzo-ia` (dalla Fase 5; `--mazzo-ia` accetta più nomi separati da `;`; saltano la schermata «Nuova partita»: un file `.dck` di Forge oppure il nome di un mazzo Commander precostruito di Forge, per esempio `'Arm for Battle [CMR] [2020]'`, cercato in `forge/forge-gui/res/quest/commanderprecons`; se entrambi hanno un comandante si gioca con le regole Commander; senza, i due mazzi semplici della Fase 4).
Con `-Dfrg.registro=partita.jsonl` sul client di prova, ogni messaggio ricevuto finisce in un file, una riga per messaggio.

## Limiti noti (da affrontare nelle fasi successive)

- **Richiesta a cui risponde ancora Forge**: solo `manipulateCardList`, che arriva soltanto con un'impostazione di Forge che il ponte non usa. Il ponte la segnala (`richiestaNonGestita`) e dà a Forge la scelta predefinita; la prova del client fallisce se arriva. Le altre tre della Issue #36 hanno una forma propria dalla 0.5.0-alpha.2 (vedi `protocol/README.md`): `dividi` per `assignGenericAmount`; `order` con un minimo e un massimo per i sottoinsiemi (che non sono rari: «Profetizza 2» passa da lì, come stremare, arruolare e «scegli fino a N carte» da una zona nascosta); il numero oltre 9 di `getInteger` («Altro…» con `numero`) e `showInputDialog` senza voci.
- **Visibilità con giocatori veri.** Con un giocatore umano si usa la regola di Forge (`canBeShownToAny`): verificata in Fase 4 su mano e grimori; rivelazioni e carte guardate restano da verificare in Fase 5.
- **Una partita per avvio, salvo con «Nuova partita».** Da spettatore o con i mazzi da riga di comando, finita la partita il ponte si chiude. Con la schermata «Nuova partita» (`GIOCA.bat`), dalla 0.6.0-alpha.2 il ponte resta acceso: dopo `fine` rimanda `mazzi` e aspetta un'altra scelta, finché il client resta collegato (o si ricollega entro 20 secondi); ogni partita ha un seme nuovo, scritto nel registro. Il client della 0.5 si scollega a fine partita, quindi sul PC non cambia niente finché non arriva il menu.
- **Fra più persone (Fase 9).** Gli effetti che fanno giocare il turno di un altro (Mindslaver) non sono provati fra due persone. Chi ospita ha sul suo PC la partita intera e il registro con le carte coperte: deve essere una persona di cui ci si fida. Chi si scollega non può rientrare. Il collegamento da una casa a un'altra non è ancora provato su una linea vera.
- **Id e ordine dei mazzi.** Gli id delle carte seguono l'ordine con cui Forge crea i mazzi: un client modificato potrebbe dedurne l'ordine del grimorio, suo e altrui. È lo stesso limite del gioco in rete di Forge. Fra persone è chiuso (`NumeriCarte`); contro l'IA resta, perché si imbroglierebbe solo da soli. Fra persone resta un caso raro: carte esiliate a faccia in giù e poi mescolate fra loro si possono ancora seguire.
- **Cartella di Forge condivisa.** Il ponte usa la stessa cartella utente di un Forge installato sullo stesso PC (cache delle immagini comprese). Crea le cartelle se mancano e non salva preferenze; dalla 0.6.0-alpha.1 scrive però i mazzi Commander salvati dall'editor, nella stessa cartella `decks/commander` dell'editor di Forge (voluto: Forge li vede). Non sovrascrive un mazzo senza conferma. Le prove usano una cartella temporanea.
