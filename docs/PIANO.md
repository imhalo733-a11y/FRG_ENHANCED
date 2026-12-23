# Piano di progetto — FRG_ENHANCED

> Fonte di verità su obiettivo, ambito, architettura e fasi. Approvato dal responsabile il 29/11/2026.
> Ogni assistente IA lo legge prima di proporre o scrivere codice. Quando una decisione cambia, si aggiorna prima questo documento e poi il codice.

## 1. Visione e obiettivo

Un client desktop nuovo per Forge, fatto in Godot, che renda **immediato** giocare a Magic contro l'IA, a partire dal formato Commander. Il motore di regole resta quello di Forge, intatto.

**Criterio guida per ogni scelta:** un giocatore che conosce le regole base, magari alle prime armi con un mazzo Commander, apre il programma e capisce da solo cosa sta succedendo e cosa può fare. Se una schermata richiede di leggere un manuale o di decifrare sigle, è sbagliata.

**Riferimento di qualità:** la chiarezza e la fluidità dei migliori client di carte digitali (tavolo pulito, carte trascinabili, animazioni brevi e leggibili). È un livello da puntare, non un prodotto da copiare.

**Problemi concreti del client Swing di Forge che il progetto deve risolvere** (osservati il 29/11/2026 su Forge 2.0.16):

- fasi del turno mostrate come sigle incomprensibili (`UP DR M1 BC DA DB FS CD EC M2 ET CL`)
- spazio sprecato: pannelli vuoti, registro enorme con due righe, aree nere sul campo
- pulsanti OK e Fine turno lontani dalla mano e dal campo
- contatori delle zone come icone senza nome
- vita dell'avversario poco visibile, pur essendo l'informazione più importante
- barra di icone senza etichette
- impostazioni in un'unica lista infinita, senza gruppi né ricerca
- musica a volume alto al primo avvio
- installazione macchinosa: Java da installare a parte, nessuna icona creata

## 2. Ambito

Il progetto riguarda solo l'interfaccia. Tutto ciò che è regole di gioco resta a Forge.

| Dentro | Fuori (per ora) | Fuori (sempre) |
| --- | --- | --- |
| Partita contro l'IA, offline | Rientro di chi si scollega da una partita online (Fase 9, da decidere) | Modifiche al motore di regole |
| Layout pensato per 4 giocatori (Commander) | Deck editor con funzioni nuove, diverse da quelle di Forge | Scrittura degli script delle carte |
| Veste grafica nuova dell'editor di mazzi di Forge, con le sue funzioni (Fase 7, Issue #22) | | |
| Menu iniziale e schermata «Nuova partita» (Issue #21) | Musica | |
| Veste grafica unica «Tavolo di casa», pila leggibile, animazioni ed effetti da un elenco chiuso (Fase 8, Issue #54 e #68); cronistoria della partita e riquadro «ti ha preso di mira» (chiesti dal responsabile il 15/12/2026, mockup approvato) | | |
| Primo prototipo 1 contro 1 | Modalità Adventure, Quest, Draft | Vendita, pubblicità, donazioni |
| Pacchetto zip per Windows con Java incluso, senza installazione, con registri e file delle idee (chiesto dal responsabile il 16/12/2026 per un beta tester, `docs/PACCHETTO.md`) | | |
| Più persone nella stessa partita, in locale e senza rete: primo pezzo della Fase 9 (avviato dal responsabile il 23/12/2026, Issue #132) | | |
| Gioco online tra amici: «Ospita», «Entra», invito cifrato, porta del router (Fase 9, mockup approvato dal responsabile il 23/12/2026, Issue #138; fatto ma messo da parte e tolto dal menu lo stesso giorno, `docs/CLIENT.md`) | | |
| Ponte Java tra Forge e il client | Installer vero (icone, menu Start, aggiornamenti automatici) | Grafica, suoni o layout copiati da prodotti commerciali |
| Client Godot per Windows | Altri sistemi operativi | |

Una funzione non elencata nella colonna «Dentro» non si implementa senza aggiornare prima questa tabella.

## 3. Decisioni già prese

Ogni riga è chiusa. Si riapre solo con un motivo nuovo, scritto qui.

| Decisione | Scelta | Motivo | Alternativa scartata |
| --- | --- | --- | --- |
| Motore grafico | Godot 4, linguaggio GDScript | Nato per giochi 2D/3D animati, open source, sintassi vicina a Python, importa modelli da Blender | Python (pygame, Panda3D): troppo debole per la grafica voluta |
| Collegamento al motore | Ponte Java che usa `ProtocolGuiGame` di Forge con un proprio `IRemote` e parla JSON via WebSocket (deciso con la Fase 1, `docs/IGUIGAME.md`) | Forge trasforma già ogni chiamata di `IGuiGame` in messaggi e aggiornamenti incrementali; il ponte deve solo trasportarli | Implementare a mano i 93 metodi di `IGuiGame`; modificare la UI Swing |
| Codice di Forge | Mai modificato; collegato come submodule Git in `forge/` | Gli aggiornamenti (carte, espansioni, regole) entrano senza conflitti | Copia staccata e modificata: resta indietro in pochi mesi |
| Repository | `imhalo733-a11y/FRG_ENHANCED`, nuovo e indipendente; pubblico dal 07/12/2026 (prima privato: i minuti gratuiti di GitHub Actions erano finiti) | Progetto separato; un'eventuale collaborazione con Forge si valuta dopo | Fork del repo Card-Forge |
| Formato di riferimento | Commander a 4 giocatori per il design del layout | È il formato giocato dal responsabile; un layout a 4 si riduce a 2, il contrario si rompe | Partire dal layout 1 contro 1 |
| Primo prototipo | 1 contro 1 contro l'IA | Bug trovati in minuti invece che in ore di partita | Prototipo subito a 4 giocatori |
| Ordine di lavoro | Prima il ponte (parte invisibile), poi il client | Senza ponte il client non gioca; il ponte ha un criterio di riuscita oggettivo | Grafica su dati finti per prima |
| Sviluppo | Codice delegato a Claude con pipeline autonoma (`docs/PIPELINE_SVILUPPO.md`) | Il responsabile dà direzione e verifica i risultati | Sviluppo manuale |
| Online | Ultima fase | Già abbastanza ambizioso così | Online dall'inizio |
| Ordine delle ultime fasi (10/12/2026) | Prima la veste grafica (Fase 8), poi l'online (Fase 9). Il pacchetto installabile va con l'online | Scelta del responsabile: la grafica si vede subito e non tocca il protocollo; il pacchetto serve solo quando arrivano gli amici | Online prima e grafica dopo (consigliato da Claude perché più rischioso); Fase 7 aperta fino allo stile |
| Pacchetto per un beta tester (16/12/2026) | Uno zip per Windows «clicchi e giochi» subito, prima della Fase 9: client esportato che avvia da sé il ponte, Java ridotto incluso, dati di Forge alleggeriti, costruito e provato su Windows dalla CI (`docs/PACCHETTO.md`) | Il responsabile dà il gioco a un amico: il motivo per cui il pacchetto aspettava l'online («serve solo quando arrivano gli amici», 10/12/2026) è arrivato prima | Far installare Java, Godot e git all'amico; un installatore vero (più lavoro, firma digitale, niente in più per una prova) |
| Scadenza degli zip (23/12/2026) | Lo zip funziona per 7 giorni, poi chiede quello nuovo; conta la data di internet, senza rete quella del PC; il blocco è solo nel client (`docs/PACCHETTO.md`) | Il responsabile non vuole troppe versioni in giro. Serve a far aggiornare chi prova in buona fede, non a fermare chi vuole aggirarla: il repository è pubblico | Solo l'orologio del PC (chiude fuori chi l'ha sbagliato); obbligo di internet per giocare; blocco a distanza con un server |
| Grafica (6/12/2026) | Prima le fasi difficili (4, 5, 6), poi illustrazioni e rifinitura (Fase 7) | Se l'interazione non regge, una bella grafica non serve; il rischio tecnico si scopre presto | Illustrazioni delle carte prima della Fase 4 |
| Leggibilità (6/12/2026) | Frecce di combattimento e animazioni di gioco prima della Fase 5, con mockup da approvare | Con pila, trigger e 4 giocatori un tavolo che non mostra chi fa cosa diventa illeggibile | Rimandare tutto alla Fase 7 |
| Piano grafico (7/12/2026) | Prima della Fase 5: leggibilità (Issue #13), poi illustrazioni delle carte da Scryfall e circa 6 suoni liberi dei gesti. Rifinitura, musica ed eventuali artisti alla Fase 7. Criterio: chi gioca ad Arena guarda due minuti di partita e capisce ogni azione senza leggere | Illustrazioni e movimenti servono anche alle Fasi 5 e 6; la rifinitura cambierebbe di nuovo con il tavolo a 4 | Tutta la grafica subito; obiettivo «bello come Arena» |
| Editor di mazzi (8/12/2026) | Solo la veste grafica nuova dell'editor di Forge, in Godot sopra la logica dei mazzi di Forge esposta dal ponte, alla Fase 7 insieme al menu iniziale (Issue #21 e #22) | Le funzioni di Forge bastano; Swing non si ridipinge da Godot, quindi è comunque un'interfaccia da costruire, grande quanto una fase, che non serve per giocare | Editor nuovo con funzioni proprie; farlo subito dopo la Fase 5 |
| Licenza (16/12/2026, cambia la scelta del 6/12) | Client Godot (`client/`) di Daniele Diciolla, tutti i diritti riservati, con il nome dell'autore nel gioco («Riconoscimenti»); ponte, protocollo e resto GPL-3.0 come Forge (`LICENZE.md`) | Il responsabile vuole la paternità del lavoro sul client; il client è un programma separato che parla col ponte solo via WebSocket, quindi non deriva da Forge; il ponte vive dentro Forge e deve restare GPL-3.0 | Tutto GPL-3.0 (scelta del 6/12/2026, valida fino alla 0.7.0-alpha.24); client in un repository privato separato (da decidere) |
| Tavolo in 3D (19/12/2026, cambia la direzione «Tavolo di casa» del 10/12) | Il tavolo della partita diventa una scena 3D di Godot: piano inclinato di 36° ripreso da una telecamera, avversari a croce (sinistra, alto, destra), carte appoggiate sul piano e disegnate come oggi, ingrandite al passaggio o al tocco; ritratti, pila, mano a ventaglio e «Passa» dritti sopra il tavolo. Tono caldo (legno scuro, feltro, ottone), bordo luminoso del colore di chi è di turno, aree dello stesso tipo identiche per tutti, niente marchi. Mockup approvato il 19/12/2026 (`docs/mockup/tavolo-3d.dc.html`, Issue #114). In prova con un interruttore dalla 0.7.0-alpha.33, unico tavolo dalla 0.7.0-alpha.40 | Il responsabile vuole una grafica più bella partendo dal suo concept del 18/12 («voglio qualcosa in prospettiva 3D come il concept»); la 3D del mockup approvata il 19/12 («davvero molto figo»). Le carte disegnate su un piano 3D vero danno lo stesso risultato visto di carte-oggetto e tengono clic, ingrandimento, frecce e pilota della CI già provati | Croce in 2D con carte dritte (avversari ai lati illeggibili, scartata dal responsabile); prospettiva solo sulla cornice; carte come oggetti 3D separati (molto più codice per lo stesso risultato; si aggiungono solo se servono carte che si sollevano o si girano) |

## 4. Architettura

Tre pezzi in due processi: Forge e il ponte girano insieme in Java, il client Godot è un programma a parte che parla solo via WebSocket su localhost.

```
┌──────────── Stesso processo Java ────────────┐                 ┌── Processo separato ──┐
│  Forge (submodule)  ──chiama──▶  Ponte Java  │ ──JSON/WS──▶    │     Client Godot      │
│  regole, carte, IA  ◀─risposte─  IGuiGame    │ ◀──scelte───    │ disegna, raccoglie    │
│  mai modificato                  JSON, WS    │                 │ le scelte             │
└──────────────────────────────────────────────┘                 └───────────────────────┘
```

Flusso di una richiesta (dettagli e prove in `docs/IGUIGAME.md`):

1. Forge gioca la partita e, quando serve l'interfaccia, chiama un metodo di `IGuiGame`.
2. `ProtocolGuiGame` di Forge trasforma la chiamata in un messaggio (stato come oggetti con proprietà, aggiornamenti incrementali, eventi di gioco, prompt, richieste) e lo consegna al nostro `IRemote`.
3. Il ponte filtra le informazioni nascoste, converte in JSON (`protocol/`) e invia al client.
4. Per i prompt il giocatore agisce sul tavolo e il client manda un comando (`IGameController`: `selectCard`, `selectButtonOk`...). Per le richieste bloccanti il motore resta fermo finché il client risponde a quel messaggio.

**Principio chiave:** il client non conosce le regole di Magic. Mostra solo lo stato e le opzioni valide che il motore gli manda, e non decide mai cosa è legale.

Riferimenti nel codice di Forge: `forge-gui/src/main/java/forge/gui/interfaces/IGuiGame.java` (93 metodi, di cui 41 viaggiano come messaggi), `forge-gui/src/main/java/forge/gamemodes/net/ProtocolGuiGame.java`, `IRemote.java`, `ProtocolMethod.java`, le viste in `forge-game` (`GameView`, `PlayerView`, `CardView`, `StackItemView`, `CombatView`). Il ponte dipende dai moduli `forge-core`, `forge-game`, `forge-ai`, `forge-gui`.

## 5. Struttura del repository

```
FRG_ENHANCED/
├── forge/            ← submodule di Card-Forge/forge (SOLA LETTURA)
├── bridge/           ← ponte Java (Maven), dipende dai moduli di forge/   [Fase 2]
├── client/           ← progetto Godot                                     [Fase 3]
├── protocol/         ← descrizione dei messaggi JSON, condivisa           [Fase 1-2]
├── docs/             ← piano, stato, pipeline, decisioni, mockup
├── strumenti/        ← strumenti di sviluppo, fuori dal gioco (prova dal vivo del client)
├── .github/          ← modelli di Issue e PR, workflow CI
├── EMERGENCY.md, AGENTS.md, CLAUDE.md
├── VERSION, CHANGELOG.md
├── LICENSE           ← le licenze in breve (dettagli in LICENZE.md)
├── COPYING           ← testo della GPL-3.0
└── README.md
```

## 6. Fasi di lavoro

Ogni fase ha un criterio di riuscita verificabile. Non si passa alla successiva finché il criterio non è dimostrato con una prova reale.

0. **Ambiente e compilazione.** Forge compilato da sorgente sul PC del responsabile (fatto il 29/11/2026, BUILD SUCCESS) e nell'ambiente cloud; repository impostato con submodule e CI.
1. **Studio del punto di contatto.** Leggere `IGuiGame`, `AbstractGuiGame` e le due implementazioni esistenti (Swing e libGDX). Produrre in `docs/` l'elenco dei metodi, divisi in: aggiornamenti di stato, richieste al giocatore, notifiche; per ciascuno cosa chiede il motore e cosa deve rispondere l'interfaccia. Prima bozza del protocollo in `protocol/`.
   - *Riuscita:* per ogni metodo è documentato il comportamento atteso, con riferimento al codice.
   - *Chiusa il 29/11/2026:* `docs/IGUIGAME.md`, `protocol/README.md`, esempi reali in `protocol/esempi/`.
2. **Ponte in sola lettura.** Il ponte avvia una partita IA contro IA e invia lo stato in JSON su WebSocket. Un client di prova a riga di comando lo stampa. Include fin da subito il filtro delle informazioni nascoste e risolve i rischi R4 e R5 di `docs/IGUIGAME.md`.
   - *Riuscita:* una partita completa scorre dall'inizio al vincitore, senza errori, in automatico nella CI. **Se questa fase fallisce, il progetto si ferma e si ripensa.**
   - *Chiusa il 29/11/2026:* ponte in `bridge/`, spiegato in `docs/PONTE.md`; partita di 68 turni nella CI, nessuna informazione nascosta inviata.
3. **Client Godot spettatore.** Godot si collega al ponte e disegna il tavolo 1 contro 1 della partita IA contro IA: carte in mano, sul campo, vita, fase del turno.
   - *Riuscita:* si segue una partita intera guardando solo il client Godot sul PC del responsabile.
   - *Chiusa il 30/11/2026:* client in `client/` (`docs/CLIENT.md`); partita intera seguita dal responsabile sul suo PC Windows.
4. **Interazioni base.** Umano contro IA, 1 contro 1: giocare una terra, lanciare una magia, pagare il mana, attaccare, bloccare, passare il turno.
   - *Riuscita:* una partita con due mazzi semplici si gioca dall'inizio alla fine solo dal client Godot.
   - *Chiusa il 07/12/2026:* protocollo v1 e partita Umano contro IA dal client; partita intera giocata dal responsabile sul suo PC Windows.
5. **Interazioni complete.** Bersagli, scelte modali, pila, trigger multipli, scelte di carte, mulligan. Schermata minima «Nuova partita» per scegliere il mazzo (Issue #21, parte 1), necessaria al criterio di riuscita.
   - *Riuscita:* un mazzo Commander precostruito si gioca senza mai dover tornare al client Swing.
   - *Chiusa il 08/12/2026:* zona di comando, pila, bersagli, finestre di scelta, ordine dei trigger, mano iniziale e schermata «Nuova partita» (0.4.0-alpha.1…alpha.8); il responsabile ha giocato sul suo PC una partita Commander intera, scelta da «Nuova partita», fino alla fine. Tre richieste rare a cui risponde ancora Forge (dividere una quantità tra bersagli, sottoinsieme ordinato, testo libero) passano alla Fase 6 (Issue #36), per scelta del responsabile.
6. **Commander a 4.** Il layout passa a quattro giocatori, come previsto dal design. Si comincia dalle tre richieste rimaste dalla Fase 5 (Issue #36), con finestre pensate per il tavolo a 4.
   - *Riuscita:* il responsabile gioca sul suo PC una partita Commander a 4 contro tre IA fino alla fine e in ogni momento sa di chi è il turno, la vita e i danni da comandante di ognuno, chi attacca chi e cosa c'è in pila, senza aprire Forge (criterio precisato l'08/12/2026; prima: «leggibile senza aiuti»).
   - *Ordine approvato l'08/12/2026 (Issue #40):* partita a 4 nel ponte e nella CI, invisibile; un solo mockup (tavolo a 4, giocatore da attaccare, divisione dei danni, «Nuova partita» con il numero di avversari); codice a blocchi; prova del responsabile.
   - *Chiusa il 09/12/2026:* tre richieste rimaste dalla Fase 5, tavolo a 4, attacchi e blocchi a più giocatori, «Nuova partita» con 1, 2 o 3 avversari, correzioni dalle due prove (0.5.0-alpha.1…alpha.9); il responsabile ha giocato sul suo PC una partita a 4 fino alla fine. Prossimi passi: pila più leggibile nella Fase 7; cronistoria dei turni o riassunto delle azioni delle IA, funzione futura da progettare con un mockup.
7. **Rifinitura.** Animazioni, effetti, suoni, schermate fuori dalla partita (menu iniziale, Issue #21 parte 2; veste grafica dell'editor di mazzi di Forge, Issue #22), installer.
   - *Riuscita:* il responsabile apre il gioco e, dal menu, crea o modifica un mazzo Commander, lo salva e ci gioca, senza aprire Forge; grimorio e cimitero si vedono come pile e i costi con le icone di mana nostre, leggibili (criterio approvato il 09/12/2026).
   - *Avviata il 09/12/2026, prima della prova della Fase 6, per scelta del responsabile:* ponte dei mazzi, più partite per avvio, menu, «I miei mazzi» ed editor, pile e icone di mana (PR #47-#51), da unire dopo le correzioni della Fase 6.
   - *Rimasti fuori dal criterio:* stile grafico, animazioni ed effetti passano alla Fase 8; l'installer passa alla Fase 9 (deciso il 10/12/2026).
   - *Chiusa il 10/12/2026:* menu, più partite per avvio, «I miei mazzi» ed editor, pile e icone di mana, correzioni dalla prova (0.6.0-alpha.1…alpha.7); il responsabile ha copiato, modificato e salvato un mazzo Commander dal menu e ci ha giocato sul suo PC senza aprire Forge.
8. **Veste grafica.** Tutto il gioco nello stile «Tavolo di casa» scelto il 10/12/2026 (`docs/STILE_GRAFICO.md`, Issue #54), pila leggibile, animazioni ed effetti che spiegano cosa succede (Issue #68). Prima una sola schermata pilota (tavolo 1 contro 1) approvata sulla foto vera, poi le altre a blocchi.
   - *Cambio di direzione del 18-19/12/2026:* il responsabile sceglie una grafica più bella partendo dal suo concept fantasy; «Tavolo di casa» resta valido solo fino a quando ogni schermata non è passata allo stile nuovo. Prima il tavolo della partita, in 3D (Issue #114, sei blocchi, mockup `docs/mockup/tavolo-3d.dc.html`), poi menu e mazzi con un loro mockup.
   - *Riuscita:* il responsabile gioca una partita Commander a 4 fino alla fine passando da menu, «Nuova partita» e «I miei mazzi», e non trova pezzi del vecchio stile; la pila si legge a colpo d'occhio; ogni animazione dice qualcosa. Nella CI nessun colore, carattere o misura fuori da `stile.gd` e una foto di ogni schermata (piano approvato il 10/12/2026).
9. **Online.** Gioco in rete tra amici: il responsabile ospita Forge e il ponte, gli amici usano solo il client Godot in un pacchetto installabile. Proposta da riprendere dopo la Fase 8.
   - *Avviata il 23/12/2026 in parallelo alla Fase 8, per scelta del responsabile, solo per il primo pezzo (Issue #132):* più persone nella stessa partita, tutto in locale. Fatto.
   - *Secondo pezzo, dal 23/12/2026 (Issue #138):* mockup dell'online approvato dal responsabile; schermate «Ospita» ed «Entra», invito, collegamento cifrato fra due PC, porta del router aperta da sola come fa Forge. Funziona con qualunque indirizzo: rete di casa, porta aperta, Tailscale.
   - *Manca:* cosa succede a chi si scollega (decisione aperta) e la prova sulla linea vera del responsabile, dall'8/1/2027.
   - *Riuscita:* il responsabile e un amico, da due case diverse, giocano una partita Commander fino alla fine.

## 7. Principi di design dell'interfaccia

- **Gerarchia:** vita, turno attivo e fase corrente si vedono sempre, grandi. Il resto può essere più piccolo o a richiesta.
- **Parole, non sigle:** le fasi hanno nomi («Combattimento», non «DA»). Le icone hanno sempre un'etichetta o un suggerimento al passaggio del mouse.
- **I comandi stanno dove guarda il giocatore:** il pulsante per passare o confermare vicino alla mano e al campo.
- **Il tavolo spiega cosa si può fare:** carte giocabili evidenziate; bersagli validi illuminati durante la scelta.
- **Il motore chiede, l'interfaccia mostra:** ogni richiesta del motore diventa un'interazione sul tavolo, non una finestra con un elenco, quando possibile.
- **Spazio per 4:** il layout nasce per Commander a quattro; in 1 contro 1 gli spazi si riducono, non si riorganizzano.
- **Animazioni brevi e utili:** servono a far capire cosa è successo, mai solo a decorare. Disattivabili.
- **Audio con giudizio:** volume moderato al primo avvio, regolabile subito.
- **Impostazioni:** poche, divise per gruppi, con ricerca.

Prima di ogni schermata nuova: un mockup in `docs/`, approvato dal responsabile, poi il codice.

## 8. Rischi e vincoli legali

| Rischio | Effetto | Contromisura |
| --- | --- | --- |
| Logica di gioco nascosta nella UI Swing invece che nello strato condiviso | Il ponte non basta | Individuarla nella Fase 1; riscriverla nel ponte, mai modificare Forge |
| `IGuiGame` cambia in un aggiornamento di Forge | Il ponte non compila | Errore esplicito, si adatta il ponte; aggiornare Forge spesso, a piccoli passi |
| Interazioni rare di Magic (pila, modali, trigger) | Client incompleto per mesi | Fasi 4 e 5 separate |
| Ambizione grafica alta per un progetto personale | Abbandono a metà | Criteri di riuscita per fase; rifinitura per ultima |
| Attenzione di Wizards of the Coast | Richiesta di chiusura | Vincoli qui sotto, sempre rispettati |

**Vincoli legali** (quadro generale, non consulenza legale):

- Forge, il ponte e il resto del repository sono GPL-3.0 (il client Godot no, `LICENZE.md`): mantenere licenza e note di copyright, indicare le modifiche, fornire il sorgente a chiunque riceva una versione compilata (anche gli amici del responsabile).
- Magic, nomi, testi e illustrazioni delle carte appartengono a Wizards of the Coast. Il progetto è gratuito e non commerciale: niente vendita, pubblicità o donazioni.
- Niente «Magic», «MTG» o nomi di prodotti Wizards nel nome o nel logo. Nessun asset, suono o layout copiato da prodotti commerciali.
- Dichiararsi progetto non ufficiale, non affiliato né a Wizards of the Coast né al team di Forge.
- Le immagini delle carte si scaricano come fa già Forge; non si includono nel repository.
