# Il client Godot — come funziona e come avviarlo

> Fasi 3 e 4 (Issue #4 e #11) e leggibilità del tavolo (Issue #13), versione 0.3.0-alpha.3. Codice in `client/`. Mockup approvato: `docs/MOCKUP_TAVOLO.md`.

## In una frase

Il client si collega al ponte, tiene una copia della partita costruita dai messaggi e disegna il tavolo 1 contro 1. Dalla Fase 4 ci si gioca: mostra cosa chiede il motore e gli manda i tuoi clic. Non conosce le regole: è Forge a decidere se un clic è valido.

## I pezzi

| File | A cosa serve |
| --- | --- |
| `project.godot` | Il progetto: finestra alta 900 punti e larga da 1440 in su, secondo la forma dello schermo (`schermo.gd`), renderer «Compatibilità» (va su qualunque scheda video) |
| `scene/tavolo.tscn` | La scena principale: un solo nodo con lo script del tavolo |
| `script/connessione.gd` | Il collegamento WebSocket al ponte. Se il ponte non c'è ancora, riprova ogni secondo |
| `script/avvio_ponte.gd` | Solo nel pacchetto per Windows (dalla 0.7.0-alpha.23, `docs/PACCHETTO.md`): `GIOCA.exe` avvia da sé il ponte con il Java del pacchetto, mostra «Preparo il gioco…», dice che cosa fare se manca qualcosa e chiude il ponte all'uscita. Dal progetto aperto con Godot non fa nulla |
| `script/scadenza.gd` | Solo nel pacchetto (dalla 0.7.0-alpha.48): all'apertura confronta la data fino a cui funziona lo zip con quella di internet, o del PC senza rete. `avvio_ponte.gd` avvia il ponte solo se non è scaduto |
| `script/stato_partita.gd` | La copia locale della partita: applica stato completo, aggiornamenti ed eventi come dice `protocol/README.md`. Non conosce le regole di Magic |
| `script/carta_vista.gd` | Il disegno di una carta (cornice approvata il 07/12/2026): nome e costo in alto, illustrazione, tipo, forza/costituzione (per ogni creatura: Forge non manda i valori a 0, che quindi valgono 0), illustratore; cornice del colore della carta; dorso per le carte coperte; ruotata se tappata. Anche la carta in grande al passaggio del mouse |
| `script/stile.gd` | I colori dell'interfaccia, in un solo posto (vedi «Colori») |
| `script/illustrazioni.gd` | Scarica le illustrazioni da Scryfall e le tiene sul PC |
| `script/suoni.gd` e `suoni/` | I sei suoni base e il loro volume; fonti e licenze in `suoni/FONTI.md` |
| `script/tavolo.gd` | Il centro del tavolo: avvio, messaggi del ponte, ordine del ridisegno, clic, e ciò che serve a più parti. Il resto è nei file `…_tavolo.gd` qui sotto (vedi «I pezzi del tavolo») |
| `script/finestre_tavolo.gd`, `script/numeri_tavolo.gd` | Le finestre con cui Forge ti chiede qualcosa: mano iniziale, scelta di carte o testi, ordine; nel secondo file numeri, testi da scrivere, danno e mana da dividere |
| `script/storia_tavolo.gd` | La cronistoria disegnata sul tavolo: ultime azioni, elenco grande, riquadri «ti ha preso di mira», avvisi al centro |
| `script/testi_tavolo.gd` | Le frasi che non dipendono dal disegno: pulsanti, messaggi di Forge, segnalini, costo in mana. Solo funzioni statiche |
| `script/combattimento_tavolo.gd` | Frecce, fila degli attaccanti, riassunto del combattimento, e i clic con cui scegli chi attacca e chi blocca |
| `script/voli_tavolo.gd` | I movimenti: carte che volano, aloni, vita che cambia, suoni delle carte tappate |
| `script/pila_tavolo.gd` | La pila al centro del tavolo |
| `script/azioni_tavolo.gd` | La colonna in basso a destra: fase, richiesta di Forge, pulsanti, mana in riserva; l'annuncio di fine partita |
| `script/campo_tavolo.gd` | I riquadri dei giocatori sul piano: carte in campo, mucchi, carte attaccate, zona di comando, grimorio, cimitero, esilio, segnalini e danno |
| `script/zone_tavolo.gd` | La finestra che sfoglia cimitero ed esilio di tutti i giocatori, e da cui si giocano le carte che si possono giocare da lì |
| `script/ritratti_tavolo.gd` | I ritratti dei giocatori con vita, cartellino, segnalini ed effetti, e la mano coperta degli avversari |
| `script/mano_tavolo.gd` | La tua mano a ventaglio |
| `script/zoom_tavolo.gd` | L'ingrandimento di una carta al passaggio del mouse |
| `script/parole_chiave.gd` | Il riquadro che spiega le parole chiave della carta ingrandita, sul tavolo e nell'editor |
| `script/schermate_tavolo.gd` | Apre e chiude menu, «Nuova partita», «Online», «Mazzi», editor e menu di pausa; salva le impostazioni |
| `script/prova_tavolo.gd`, `script/verifiche_tavolo.gd`, `script/verifiche_finestre.gd`, `script/prova_menu.gd` | La prova automatica (solo con `--prova`), fuori da `tavolo.gd` dal 23/12/2026: guida il pilota e tiene il conto di ciò che si è visto; i controlli di fine partita (`_verifica_…`); quelli sulle finestre delle richieste; i clic veri nel menu e nell'editor |
| `script/piano_3d.gd` | Il piano del tavolo in prospettiva (vedi «Il tavolo 3D»): la scena 3D, il passaggio dei clic dallo schermo al piano, i riquadri dei giocatori |
| `script/online.gd` | Schermata «Online»: il tuo nome, le carte «Ospita» ed «Entra», la finestra in cui si incolla l'invito (Issue #138) |
| `script/sala_online.gd` | «Ospita» e «Tavolo di…»: la stessa schermata di «Nuova partita», con i posti che si riempiono di amici o IA, l'invito da copiare, «Ci sono» e «Inizia la partita» |
| `script/regia_online.gd` | Tiene insieme le schermate online e il collegamento: chi parla con il proprio ponte, chi con quello dell'amico |
| `script/invito.gd`, `script/cifra_online.gd`, `script/connessione_online.gd` | L'altra metà di `Invito.java` e `Cifra.java`: legge l'invito, prova gli indirizzi, cifra e controlla i messaggi. Vanno cambiati insieme a quelli del ponte |
| `script/menu.gd` | Il menu: le quattro carte (cinque con `ONLINE` acceso), l'ultima partita, Opzioni e Riconoscimenti |
| `script/pezzi.gd` | Pezzi comuni delle schermate fuori dalla partita nello stile del tavolo 3D: sfondo, scritte, pulsanti, gruppi di scelte, finestre |
| `script/cronistoria.gd` | Dalla 0.7.0-alpha.20: la cronistoria della partita (magie, abilità e bersagli, terre, pedine, carte che cambiano zona, attacchi, punti vita, attacco saltato e perché: messaggio `attaccoSaltato` del ponte) e i riquadri «IA N ha preso di mira…». Legge solo i messaggi che il client riceve già; il tavolo la disegna nella colonna di destra, grande al clic, e mette il riquadro al centro finché premi OK |
| `script/nuova_partita.gd` | Schermata «Nuova partita»: formato, avversari, una riga per giocatore, elenco dei mazzi con ricerca e colori, «Inizia la partita» |
| `script/mazzi_utente.gd` | Schermata «Mazzi»: i tuoi mazzi come pile di carte, il dettaglio di quello scelto, copia di un precostruito |
| `script/elenco_mazzi.gd` | L'elenco di mazzi che scorre, con miniature e colori, usato da «Nuova partita» e «Copia un precostruito» |
| `script/editor_mazzo.gd` e `script/versioni_carta.gd` | L'editor dei mazzi e la finestra che sceglie la versione grafica di una carta |
| `script/riuso.gd` | Tiene i pezzi del tavolo uguali a prima fra un ridisegno e l'altro (vedi «Si rifà solo ciò che cambia») |
| `script/tempi.gd` | Misura quanto è fluido il gioco su questo PC e lo manda al registro della partita |
| `script/pilota_automatico.gd` | Solo per la prova della CI: gioca al posto della persona usando gli stessi comandi dei clic |
| `script/pilota_a_caso.gd` | Solo per cercare bug (`strumenti/caccia-bug.py`): sceglie a caso fra tutto ciò che Forge dichiara valido |

### I pezzi del tavolo

`tavolo.gd` era arrivato a 9.400 righe. Dal 23/12/2026 è diviso in pezzi, uno per parte del tavolo: ogni pezzo è un file con la sua classe, creato in cima a `tavolo.gd` (`var prova := ProvaTavolo.new(self)`).

- Dal tavolo un pezzo si usa con il suo nome: `prova._scatta(…)`. Da un pezzo il resto si raggiunge con `tavolo`: `tavolo.stato`, `tavolo._ridisegna()`, `tavolo.verifiche._verifica_commander()`.
- Una variabile sta nel pezzo che la usa; resta in `tavolo.gd` solo ciò che serve a più pezzi (lo stato della partita, il livello su cui si disegna, dove sta ogni carta).
- Un pezzo non è un nodo della scena: per aggiungere figli o aspettare un fotogramma passa dal tavolo (`tavolo.add_child`, `tavolo.get_tree()`).
- Codice nuovo: nel pezzo della sua parte del gioco, non in `tavolo.gd`.
- Godot non si accorge da solo di un nome sbagliato dopo il punto (`tavolo._alone` invece di `tavolo.voli._alone`): lo trova `strumenti/controlla-nomi.sh`, anche in CI.

## Cosa mostra

- **Menu iniziale (Fase 7; nello stile del tavolo 3D dalla 0.7.0-alpha.42, Issue #124):** con `GIOCA.bat` si apre prima il menu (`menu.gd`, mockup `docs/mockup/menu.dc.html`): quattro carte, Gioca (Invio), Mazzi (M), Opzioni (I: animazioni, suoni e «Passa da solo», cioè la priorità automatica, le stesse regolazioni del menu di pausa, e lo scaricamento di tutte le carte) ed Esci (Esc); in alto a destra Riconoscimenti (R). Sotto il mouse o con il fuoco della tastiera la carta si inclina di 15 gradi, al clic si gira a 90 e dopo 0,19 secondi si apre la schermata. Il pulsante della carta (`Menu.Carta`) non si muove mai, gira solo il disegno dentro: se girasse anche la zona che sente il mouse, sul bordo la carta tremerebbe. In basso il mazzo dell'ultima partita e **Gioca di nuovo**, che rimanda al ponte la stessa scelta in un clic; la prima volta non ci sono. Per cambiare qualcosa basta Gioca: «Nuova partita» si apre con le ultime scelte. «Nuova partita» ha in alto «‹ Menu» e mostra in cima all'elenco i tuoi mazzi Commander (quelli dell'editor di Forge, «Tuo mazzo»), che puoi giocare tu; le IA giocano i precostruiti. Durante la partita **Menu** (o Esc) e poi «Menu principale»: ti arrendi e torni al menu; a fine partita **Torna al menu** fa lo stesso senza rilanciare `GIOCA.bat`: il client si ricarica e il ponte, rimasto acceso, gli rimanda l'elenco.
- **Mazzi (Fase 7; nello stile del tavolo 3D dalla 0.7.0-alpha.45, Issue #124):** `mazzi_utente.gd` mostra i mazzi Commander del giocatore (quelli dell'editor di Forge) come pile di carte con il comandante sopra. Se le carte non sono 100 un disco arancio dice quante sono; se il problema è un altro c'è «!». A destra il mazzo scelto (curva di mana, tipi, che cosa manca) con Gioca, Modifica (o doppio clic sulla pila), Duplica ed Elimina, che chiede conferma. Il primo posto della griglia è per «Nuovo mazzo» e «Copia un precostruito»; in alto la ricerca.
- **Editor dei mazzi (Fase 7; nello stile del tavolo 3D dalla 0.7.0-alpha.47, Issue #124):** `editor_mazzo.gd`. A sinistra il catalogo con la ricerca di Forge, il filtro per tipo e, sotto, la curva di mana del mazzo: una barra è anche il filtro per quel costo. Pagine da 60 carte: clic aggiunge, Maiusc e clic 10 terre base, tasto destro toglie, tenere premuto ingrandisce (sono scritti dietro «?»). A destra il comandante («Cambia» mostra nel catalogo solo chi può esserlo), le carte per tipo con − e +, la sigla del set con il mouse sulla riga (apre `versioni_carta.gd`), quante carte sono su 100 e «Salva» (Ctrl+S). In alto il nome, «Copia lista» e «Incolla lista». Il client tiene solo nomi e quantità: ogni modifica chiede a Forge la legalità (`verificaMazzo`, dopo un attimo di pausa); le carte nominate nel problema diventano arancio e la risposta si legge solo se il problema non si vede già dal numero di carte. Messaggi in `protocol/README.md`, «Editor dei mazzi».
- **Nuova partita (Fase 5; nello stile del tavolo 3D dalla 0.7.0-alpha.44, Issue #124):** si apre da «Gioca» nel menu, con le ultime scelte già fatte. In alto a destra il formato («Commander» o «Mazzi semplici») e quanti avversari (1, 2 o 3). A destra una riga per giocatore, tutte uguali: tu, poi le IA nell'ordine dei turni, ognuna con «A caso» (un precostruito diverso dagli altri, rivelato a inizio partita) o «Scegli». La riga accesa è quella per cui si sta scegliendo e ha il colore che quel giocatore avrà al tavolo, come il bordo dell'elenco. A sinistra l'elenco dei mazzi: per te prima i tuoi (quelli dell'editor di Forge), poi i precostruiti di Forge dal più recente; per un'IA solo i precostruiti. Ricerca per nome, comandante o set e pallini W U B R G per filtrare i colori; le miniature sono le illustrazioni dei comandanti, scaricate solo per le righe visibili. «Inizia la partita» resta spento finché manca una scelta e apre il tavolo dopo qualche secondo. L'ultima scelta resta salvata sul PC.
- **Il tavolo** è in prospettiva, con un riquadro per giocatore: la disposizione è in «Il tavolo 3D». Creature verso il centro, terre e artefatti verso il bordo; equipaggiamenti e aure stanno dietro la carta a cui sono attaccati e ne spuntano. Una fila troppo lunga si stringe.
- **Pila (Fase 5):** un riquadro per oggetto, affiancati nell'ordine in cui si risolvono; il primo ha il bordo d'ottone. Ogni riquadro ha la carta in piccolo, di chi è («tua» o il nome), cosa fa (senza le note tecniche di Forge tra parentesi quadre) e i bersagli. Per una magia Forge ripete solo il nome: al suo posto si legge il tipo della carta. La carta che stai lanciando sta in cima con «in pagamento» dal lancio alla risoluzione, anche mentre paghi il mana. Al massimo tre oggetti, poi «…e altri N sotto». Il mouse su un oggetto ingrandisce la carta.
- **Finestre di scelta (Fase 5):** le richieste di Forge si aprono al centro, sopra il tavolo oscurato. Carte: griglia con le carte vere che scorre, ricerca per nome oltre le 12 carte, contorno rosa sulla scelta, carta ingrandita al passaggio del mouse. Numero (per esempio X): − e +, valore grande, «Annulla» se Forge permette di non scegliere; la voce «Altro numero» di Forge non si usa, i numeri arrivano già fino a 100. Carte rivelate: solo «Ho visto». Modalità e altri testi: riquadri grandi con il testo intero. Domande sì/no: un clic risponde. Il pulsante arancione dice quante ne hai scelte («Conferma · 1 di 1»). La divisione del danno resta nella sua finestra della Fase 4.
- **Ordine e mano iniziale (Fase 5):** quando Forge chiede in che ordine mettere più abilità innescate (o più carte, per esempio in cima al grimorio), si apre una finestra con le carte in fila: la prima a sinistra si risolve per prima. Si trascina una carta su un'altra per scambiarle, oppure si usano le frecce ◀ ▶ sotto ogni carta; «Ordine predefinito» lascia l'ordine di Forge. All'inizio della partita la mano iniziale si vede grande al centro, con la domanda (tenere o mulligan) e i pulsanti sotto; quando Forge chiede quali carte mettere in fondo al grimorio, le carte scelte si abbassano. La finestra è grande quanto serve (dalla 0.6.0-alpha.6): stretta per la sola domanda del lancio della moneta, larga per la mano, più larga a 4 per i pulsanti dei giocatori.
- **Bersagli e scelte sul tavolo (Fase 5):** quando Forge aspetta che tocchi carte o giocatori (bersagli, carte da sacrificare, scelte senza OK), le scelte valide hanno il contorno rosa. Le altre carte in campo, salvo le terre, hanno la cornice velata: il velo copre nome, tipo e bordo ma mai l'illustrazione (regola di Scryfall). Con il mouse su una scelta valida, una freccia azzurra tratteggiata parte dalla riga della magia nella pila, o dalla carta che ha l'abilità. Quella riga ha l'etichetta «sceglie il bersaglio». Una magia sulla pila che puoi scegliere brilla e si tocca. Le frecce di combattimento restano senza tratteggi (decisione del 07/12/2026); quella del bersaglio è tratteggiata perché così è nel mockup approvato l'08/12/2026.
- **Commander (Fase 5):** zona di comando in una cornice dorata, uguale per tutti e accanto alle pile, con la tassa sotto il comandante: 2 mana in più per ogni volta che l'hai già lanciato dalla zona (proprietà `CommanderCast` di Forge). Clic sul comandante: lo lanci. Se è in campo, la cornice dice «in campo» e la tassa resta. Sotto il nome di ogni giocatore, i danni da comandante ricevuti: il massimo arrivato da un solo comandante (`CommanderDamage`), su 21.
- **Finestra:** si apre massimizzata e il tavolo si ridimensiona da solo, con bande nere ai lati se lo schermo è più largo.
- Nella prova automatica il client controlla a ogni ridisegno che queste scritte non coprano carte e non escano dallo schermo.
- **Mana:** i costi sono icone disegnate da noi (`mana.gd`: sole, goccia, luna, fiamma, foglia, rombo; numeri e X in grigio), sulle carte, nella carta ingrandita, nella riserva e nell'editor. Clic su cimitero o esilio apre la finestra che li sfoglia, di tutti i giocatori (`zone_tavolo.gd`): in alto si sceglie di chi e quale zona, le carte sono intere e dalla più recente, un clic fuori, «Chiudi» o Esc la chiudono; si chiude da sola quando Forge ti chiede una scelta nuova. Le carte che Forge ti lascia giocare da lì (`selezione.agibili`: Flashback, Outpost Siege…) hanno il contorno giallo e si giocano con un clic; a finestra chiusa sono gialli il cimitero o la scritta «Esilio N». Una carta esiliata coperta che non puoi guardare resta un dorso: il ponte non ne manda i dati.
- **Terre uguali** raggruppate in un mucchio con il numero (×5), come nei client digitali: venti Plains in fila non si leggono.
- **Carta sotto il mouse**, ingrandita (300×419) dal lato che copre meno, con illustrazione, testo intero, illustratore e copyright.
- **Parole chiave spiegate** (mockup approvato il 23/12/2026): accanto alla carta ingrandita un riquadro spiega in inglese le parole chiave che la carta ha, sue o ricevute, con i testi di Forge (`Keywords`). Non spiega quelle che il testo nomina soltanto né le azioni come Scry (scelta del responsabile). Carta e riquadro cercano posto insieme, affiancati o uno sotto l'altro; se coprirebbero una scelta valida resta solo la carta.
- **Fine partita:** riquadro con il vincitore.

Da spettatore entrambe le mani sono coperte: il ponte non manda le carte che nessuno dei giocatori controllati può vedere.

### Riaccendere l'online

Il 23/12/2026 il responsabile ha messo da parte l'online: la carta «Online» non è nel menu e il tasto O non fa niente. Schermate, collegamento e ponte restano, e la partita `online` di `strumenti/prova-partite.sh` li prova a ogni PR: solo lì (`--prova` con `--prova-ospita` o `--prova-entra`) la carta compare. Per riaccenderlo:

1. in `client/script/menu.gd`, `const ONLINE := true`: tornano la quinta carta, le misure del mockup `online-menu.dc.html` e il tasto O;
2. in `strumenti/pacchetto/LEGGIMI.txt`, rimettere «GIOCARE CON GLI AMICI» e le frasi su internet e sui nomi nel registro: `git show 722f03f:strumenti/pacchetto/LEGGIMI.txt`.

Prima di darlo a qualcuno manca la prova fra due case.

## Come si gioca (Fase 4)

| Cosa vuoi fare | Come |
| --- | --- |
| Tenere la mano o fare mulligan | Pulsanti **Tieni** / **Mulligan** in basso a destra |
| Giocare una terra o lanciare una creatura | Clic sulla carta in mano. Le carte che puoi giocare adesso hanno il **contorno giallo** |
| Pagare il mana | Pulsante **Auto** (paga Forge con le tue terre), oppure clic sulle terre una per una |
| Menu di pausa | **Esc**: Torna a giocare, Menu principale (ti arrendi), Esci dal gioco. Se è aperta la cronistoria grande o una carta ingrandita, Esc chiude prima quella. Le IA non si fermano |
| Andare avanti | Pulsante grande, oppure **barra spaziatrice**: dice dove si va (**Risolvi**, **Vai all'attacco**, **Vai ai danni**, **Fine turno**, **Avanti**…). **Concludi il turno** passa fino alla fine del turno |
| Rifiutare un effetto facoltativo | Il pulsante piccolo: **Non scartare**, **Non sacrificare**, **Non esiliare**, **Salta** |
| Attaccare | Nella dichiarazione degli attaccanti: clic sulle creature, poi **Attacca**. **Attacca con tutte** attacca con tutte. A più giocatori: clic sulla tua creatura, poi sul ritratto dell'avversario da attaccare; un clic su una creatura che attacca la toglie |
| Scegliere una magia o un'abilità sulla pila (contromagie, copie) | Clic sull'oggetto della pila con il **bordo rosa**. Mentre scegli la pila mostra fino a 10 oggetti invece di 3, più stretti (dalla 0.7.0-alpha.54, Issue #139) |
| Bloccare | Nel turno dell'avversario. Un solo attaccante: clic sulla tua creatura, poi **Blocca**. Più attaccanti: clic sulla tua creatura, poi sull'attaccante che deve bloccare, poi **Blocca**; un secondo clic sulla tua creatura annulla la scelta. Per spostare un blocco rifai i due clic. Un clic su una creatura che blocca già quell'attaccante toglie il blocco |
| Rispondere a una domanda di Forge | Riquadro al centro: clic sull'opzione; se se ne scelgono più d'una, **Conferma** |
| Dividere il danno tra più bloccanti | Riquadro con − e + per ogni creatura; **Conferma** quando «Da assegnare» è 0 |

Segnalini (dalla 0.5.0-alpha.9): una pillola dorata per tipo in alto a sinistra sull'illustrazione («Oro 2», «+1/+1 3», «Fedeltà 4»; `testi_segnalini`, nomi italiani in `NOMI_SEGNALINI`, gli altri col nome inglese di Forge). Arrivano nella proprietà `Counters` della carta.

Segni sul tavolo: **ottone** = puoi giocarla; **rosa** = selezionabile, bersaglio valido o scelta; **arancio** = attacca; **rosso** = bloccata o blocca. Se un clic non è valido, il testo della richiesta lampeggia in rosso.

## Frecce e movimenti (Issue #13)

Mockup approvato: tavole «Combattimento con le frecce» e «Animazioni di gioco» del canvas (`docs/MOCKUP_TAVOLO.md`). Ogni movimento mostra qualcosa che il motore ha **già** deciso e non blocca i comandi.

| Cosa succede | Cosa vedi | Durata |
| --- | --- | --- |
| Combattimento | Freccia di luce **arancio** dall'attaccante al giocatore che attacca; se l'attacco è bloccato, l'arancio e il **rosso** del bloccante si scontrano su uno scudo. Niente scritte sulle frecce (tolte il 07/12/2026 dopo la prima prova: confondevano con i nomi delle carte). Gli attaccanti avanzano verso il centro, i bloccanti si mettono davanti all'attaccante. Sulla vita, il danno in arrivo | 0,2 s per freccia, una dopo l'altra |
| Lanci una magia | Vola dalla mano alla pila e ci resta mentre paghi; se annulli torna in mano | 0,25 s |
| Giochi una carta | Vola dalla mano (o dalla pila) al suo posto, con un alone dorato che sfuma | 0,25 s, alone 1 s |
| L'IA gioca una carta | Esce coperta e va dritta nella pila, dove si gira in grande (se non passa dalla pila si gira al centro del tavolo), poi va al suo posto con un alone rosso che resta finché non agisci. Un clic salta l'attesa | 1 s circa |
| Tappare, stappare | La carta ruota; tappata è un po' più scura | 0,15 s |
| Pescare | La carta vola dal grimorio alla mano | 0,25 s |
| Una creatura muore | Scivola nel cimitero e svanisce | 0,35 s |
| Danno ai giocatori | Il numero vola sopra il ritratto, la vita trema ed è rossa per un attimo | 0,7 s |

**Animazioni**, nel menu di pausa (**Menu** o Esc) e nelle Opzioni del menu, passa tra *Normali*, *Veloci* (metà tempo) e *Spente* (lo stato finale compare subito; frecce e aloni restano). La scelta resta salvata sul PC. Da riga di comando: `--animazioni=normali|veloci|spente`, solo per quella partita.

Come funziona, in breve: a ogni ridisegno il tavolo ricorda dove si trovava ogni carta e in quale zona. Se una carta ha cambiato posto, il disegno nuovo parte dal posto vecchio e scivola a quello nuovo (`voli_tavolo.gd`, `_muovi`). Se ha cambiato zona, una copia vola su un livello a parte mentre la carta vera resta invisibile fino all'arrivo (`_vola`). Le frecce (senza scritte né tratteggi, decisione del 07/12/2026) sono disegnate da `frecce.gd` con i dati del combattimento che manda il ponte; la velocità sta in `movimenti.gd`.

I testi delle richieste e le etichette dei pulsanti sono quelli di Forge, in italiano: alcuni restano in inglese perché la traduzione di Forge non è completa («Alpha Strike»). Dalla 0.4.0-alpha.8 il client accorda al singolare «1 carte» («Poni 1 carta in fondo al tuo grimorio»), che Forge lascia al plurale.

## Illustrazioni (Issue #13)

Il ponte manda l'indirizzo Scryfall dell'illustrazione solo per le carte che puoi vedere (proprietà `Scryfall`, `protocol/README.md`). `script/illustrazioni.gd` la scarica una volta sola: chiede a Scryfall gli indirizzi delle immagini di 75 carte alla volta (`/cards/collection`, una richiesta ogni 600 ms) e poi scarica le immagini fino a 4 insieme, prima le carte da disegnare e poi quelle del tuo mazzo che il ponte manda all'inizio (`precarica`), anche le pedine, e la tiene sul PC in `user://illustrazioni/` (su Windows `%APPDATA%\Godot\app_userdata\FRG_ENHANCED\illustrazioni`). Senza rete, o finché l'immagine non è arrivata, la carta ha la stessa cornice con un riquadro scuro al posto dell'illustrazione; quando arriva, il tavolo si ridisegna. Le immagini non entrano mai nel repository. Dal 1° gennaio 2027 Scryfall sostituisce il ritaglio JPEG `art_crop` con il WebP `art`, e la carta intera `normal` diventa `jpeg` (o il WebP `grid`): il client prende il primo nome che trova, quindi va bene prima e dopo, e le immagini già scaricate restano valide. Da riga di comando `--illustrazioni=spente` non scarica nulla; nelle prove della CI i download sono spenti, salvo per le foto.

Disegno (tavola «Carte illustrate» del canvas, opzione A approvata il 07/12/2026): la nostra cornice con il ritaglio dell'illustrazione, che copre il riquadro senza deformarsi. Regole di Scryfall rispettate: il nome dell'illustratore è sulla carta e, con il copyright, nella carta ingrandita; l'illustrazione non viene mai scurita o ricolorata, nemmeno quando la carta è tappata (si scurisce solo la cornice). Il nome della carta si rimpicciolisce o si accorcia con i puntini per non finire sopra il costo.

## Passaggio automatico della priorità

Scelta del responsabile dell'08/12/2026, dopo la prova della 0.3.0-alpha.5: «chiedere tutte le volte se voglio risolvere un'azione anche se non ho nulla con cui rispondere è noioso».

Il pulsante **Priorità** in alto a sinistra, sotto Animazioni, passa tra *Automatica* (predefinita) e *Completa*; la scelta resta salvata sul PC. Con *Automatica* il client chiede al ponte la preferenza di Forge «passa se non hai azioni»: quando ricevi la priorità e non hai niente da giocare (né terre, né magie, né abilità che puoi pagare; le abilità di mana non contano), Forge passa da solo. Ti fermi quindi solo quando puoi fare qualcosa. Le dichiarazioni di attacco e di blocco e i pagamenti non sono priorità: restano sempre a te. Con *Completa* ti fermi a ogni priorità, come prima.

**Le tue magie e abilità si risolvono da sole** (scelta del responsabile del 23/12/2026, dopo i registri del beta tester: 271 «Risolvi» sulle proprie cose in 16 partite). Con *Automatica*, quando in cima alla pila c'è una cosa tua il ponte passa la priorità dopo un secondo, il tempo di vederla; gli inneschi uguali in fila scorrono più in fretta. Ti fermi lo stesso se in cima c'è una cosa di un avversario, quindi anche quando risponde alla tua magia, e se hai qualcosa che può copiare la tua. Durante quel secondo puoi ancora giocare una carta o premere «Risolvi». Che cosa si perde: rispondere con calma a una tua magia, e la fermata di un tuo innesco in attacco prima dei blocchi. Per averle c'è *Completa*, anche a partita in corso. Come funziona: `docs/PONTE.md`.

Lo decide Forge, non il client, con la sua ricerca delle azioni possibili (la stessa che accende il bordo oro delle carte giocabili). Contro l'IA non c'è il rischio di far capire all'avversario che non hai risposte.

Nella prova automatica il pilota gioca con *Automatica* e il client controlla, a ogni fermata di Forge, che non si fermi mai su una priorità senza niente da giocare (con *Completa* succede decine di volte a partita).

## Suoni base (Issue #13)

Mockup «Suoni base» approvato il 07/12/2026. Sei gesti hanno un suono breve: pescare, giocare una carta (un suono un po' diverso per l'IA), tappare, attaccare (un fendente di lama a ogni attaccante dichiarato, anche se lo togli e lo rimetti; le frecce che compaiono insieme fanno un colpo solo), perdere vita, una creatura che muore. Due suoni uguali ravvicinati ne fanno uno solo, quindi pagare con tre terre fa un solo tocco. I suoni partono anche con le animazioni spente.

**Suoni**, accanto ad Animazioni, passa tra *Normali*, *Bassi* (metà volume) e *Spenti*; la scelta resta salvata sul PC. I file sono in `client/suoni/`, tutti di Kenney con licenza CC0: fonti e impronte in `client/suoni/FONTI.md`.

## Regole del tavolo a più giocatori (Fase 6)

La disposizione è quella di «Il tavolo 3D»; qui le cose che valgono con più di un avversario.

- **Giro e turno**: Forge conta un turno per giocatore; il client conta quante volte torna chi ha cominciato (`giro_da`). Chi ha perso è spento, con «Eliminato».
- **Ogni carta resta nel riquadro del suo padrone**, anche quando attacca: chi attacca chi lo dicono le frecce.
- **Priorità**: il segno di chi agisce non compare sugli avversari quando il motore aspetta te (Forge lascia «HasPriority» a chi l'ha passata per ultimo anche durante le dichiarazioni).
- **Richiesta di Forge** (`descrizione_forge`): via i numeri interni «(85)», le righe con il solo trattino e il riepilogo «Priorità… Turno… Fase… Pila…», che diventa una frase.
- **Carte da scegliere fuori dal tavolo** (0.5.0-alpha.7): se la selezione di Forge contiene carte che il tavolo non disegna (le quattro carte di Nascondere, nel grimorio), `_finestra_carte_fuori` le mostra in una finestra al centro, cliccabili come sul tavolo. La prova segnala ogni carta sceglibile che non è disegnata.
- **Mucchi** (0.5.0-alpha.7): `_raggruppa` mette in un mucchio con «×N» anche pedine e permanenti uguali (`_chiave_mucchio`: nome, tappata, forza e costituzione, segnalini, danno, debolezza da evocazione, scelta in corso); chi attacca, blocca o ha carte attaccate resta da solo, e dalla 0.7.0-alpha.14 anche la pedina che hai appena scelto per attaccare o bloccare o che è già nel combattimento mentre dichiari: così il clic seguente sul mucchio prende un'altra pedina.
- **Attacchi** (0.5.0-alpha.4, in due clic dalla 0.5.0-alpha.7): mentre dichiari gli attaccanti, tutti gli avversari attaccabili hanno il contorno rosa (nessuna preselezione dalla 0.7.0-alpha.7). Con più di un difensore possibile (`_attacco_in_due_clic`) il clic sulla tua creatura la mette in attesa; il clic sul ritratto dell'avversario (o su un planeswalker) manda `giocatore` e poi `carta`: Forge cambia avversario e la creatura lo attacca. Un clic su una creatura che attacca manda il suo difensore e poi la carta, e Forge la toglie (`_comandi_ritiro`). Dopo un attacco, un clic sul ritratto di un altro avversario sposta lì le creature appena mandate all'attacco (`_sposta_ultimi`); senza un ultimo gruppo (dopo «Alpha Strike») sposta tutte le tue creature che attaccano, se attaccano lo stesso avversario. Dalla 0.7.0-alpha.15 queste scelte valgono per tutta la sottofase dei tuoi attacchi (`_fase_dei_miei_attacchi`): prima si perdevano al primo ridisegno, prima della conferma di Forge, e lo spostamento non funzionava mai. Un clic sul ritratto senza creature in attesa né attacchi da spostare fa lampeggiare la richiesta. **Blocchi**: contano solo i gruppi del combattimento il cui `difensore` sei tu o un tuo planeswalker (`_contro_di_me`); gli altri attaccanti hanno il velo. Dalla 0.7.0-alpha.14, mentre blocchi con almeno due attaccanti contro di te, compare la fila «Attaccanti» (`_fila_attaccanti`, `posti_fila_attaccanti`): ogni attaccante in piccolo e separato, clic come sulla carta del tavolo, ingrandimento al passaggio del mouse, cerchio con la spunta su chi ha già un bloccante. Scelto dal responsabile il 13/12/2026: nel riquadro dell'IA una dozzina di attaccanti erano ammassati e non si cliccavano.

La prova `--prova-giocatori=4` controlla che la partita abbia davvero quattro giocatori, oltre ai controlli di sempre.

## Il tavolo 3D (Fase 8, Issue #114)

Il tavolo della partita è in prospettiva, come nel mockup approvato il 19/12/2026 (`docs/mockup/tavolo-3d.dc.html`), a 2, 3 e 4 giocatori e da spettatore. Dalla 0.7.0-alpha.33 alla 39 era in prova, con un interruttore nelle Impostazioni; dalla 0.7.0-alpha.40 è l'unico tavolo.

- **Come è fatto** (`piano_3d.gd`, classe `Piano3D`): il disegno del piano (legno, panno, riquadri dei giocatori e carte in campo) è un normale disegno 2D dentro un `SubViewport` di 1350×1000 punti; la sua immagine è la trama di un rettangolo in una scena 3D vera, inclinato di 36 gradi attorno al bordo vicino e ripreso da una `Camera3D` con la stessa prospettiva del mockup (distanza 1600, punto di fuga 720,360). Le carte restano quelle di `carta_vista.gd`, nitide a ogni risoluzione: la scena 3D ha i pixel veri della finestra, il piano un quarto in più (almeno 2 pixel per punto, `scala_trama`) e le lettere si disegnano alla taglia vera (`oversampling_override`: in un `SubViewport` Godot altrimenti le disegna piccole e le ingrandisce, cioè sfocate; corretto nella 0.7.0-alpha.39). La prova lo controlla da 1440×900 all'8K (`controlla_nitidezza`). Ritratti, pila, richiesta, mano e pulsanti stanno dritti sopra, sullo schermo, come prima.
- **Larghezza dello schermo** (`schermo.gd`, classe `Schermo`): l'altezza è sempre di 900 punti, la larghezza segue la finestra (1600 a 16:9, 1743 a 1366×705), mai sotto 1440. Le posizioni scritte in questa pagina sono quelle a 1440: chi sta a destra aggiunge `Schermo.extra()`, chi sta al centro `Schermo.lato()`; il piano si allarga di `extra()`, metà al riquadro di fronte e al tuo e un quarto a ogni lato. I menu restano larghi 1440 al centro (`Pezzi.al_centro`), solo sfondo e veli escono dai lati. Se la finestra cambia a partita iniziata il tavolo si rifà (`_adatta_schermo`). La prova lo controlla con `--prova-finestra=2560x1440` (dall'inizio, partita a 4) e `--prova-finestra-dopo=1366x705` (a partita iniziata, Commander a 2).
- **Quando si disegna**: il gioco ridisegna solo se qualcosa cambia (`low_processor_mode` in `project.godot`) e il piano, che è la parte pesante, solo quando può essere cambiato lui: dopo un ridisegno che ha cambiato qualcosa sul piano (`Piano3D.sveglia_se_cambiato`), con il mouse che entra in una carta, durante le animazioni che muovono un nodo del piano (`Piano3D.segui`) e comunque una volta al secondo. Chi cambia un nodo del piano fuori da `_ridisegna` chiama `Piano3D.sveglia()`; chi crea un'animazione su un nodo del piano chiama `_piano.segui(animazione, nodo)`, altrimenti si vede a scatti.
- **Si rifà solo ciò che cambia** (dalla 0.7.0-alpha.52, `riuso.gd`): `_ridisegna` ripercorre tutto il tavolo come prima, ma ogni pezzo (una carta, un mucchio, un ritratto, una riga di «Ultime azioni») ha una chiave con tutto quello da cui dipende il suo aspetto. Chiave uguale: il pezzo resta e si sposta soltanto. Chiave diversa: si rifà. **Aggiungendo qualcosa che cambia l'aspetto di un pezzo va aggiunto alla sua chiave** (`_chiave_carta`, o il secondo argomento di `_pezzo`), con `hash()` per dizionari ed elenchi dello stato. Se ci si dimentica, la prova della CI se ne accorge: ogni pochi ridisegni confronta il tavolo riusato con uno rifatto da capo, nodo per nodo (`_prova_riuso`), e la partita di prova fallisce dicendo quale nodo è rimasto indietro. Quello che si disegna fuori da un pezzo si rifà a ogni ridisegno, come prima.
- **Immagini delle carte**: sempre con `Illustrazioni.metti(riquadro, trama)`, che usa le copie rimpicciolite (mipmap) e uno shader che le tiene nitide; con `texture = …` una carta piccola esce sgranata.
- **Mouse e clic**: `Piano3D` riceve gli eventi del mouse sullo schermo, trova il punto del piano sotto il mouse con il calcolo del raggio che va dall'occhio al piano (`sul_piano`, l'inverso di `sullo_schermo`) e passa l'evento al disegno del piano (`push_input`). Così clic, passaggio del mouse e ingrandimento funzionano sulle carte del piano come su quelle dritte, senza codice diverso per ogni carta.
- **Disegno** (`_tavolo_3d` in `tavolo.gd`, `_riquadro_3d` in `campo_tavolo.gd`): fra `_inizia_piano()` e `_finisci_piano()` il livello del disegno è il piano, e le funzioni di disegno (`_metti_carta`, `_mucchio_3d`, `_zona_comando_3d`) disegnano lì. Per ogni carta del piano `_dove` tiene il rettangolo **sullo schermo** dove la carta si vede, così ingrandimento, frecce, movimenti e prove lavorano sempre in punti dello schermo.
- **Riquadri** (punti del piano): avversari a sinistra (`RIQUADRO_3D_SX`), in alto (`RIQUADRO_3D_SU`) e a destra (`RIQUADRO_3D_DX`) nell'ordine dei turni dopo di te, tu in basso (`RIQUADRO_3D_MIO`); a due giocatori l'avversario ha il riquadro largo `RIQUADRO_3D_UNO`, con creature grandi, e chi blocca va davanti all'attaccante (`_bloccanti_davanti`). Creature verso il centro del tavolo, terre e artefatti verso il bordo. Ai lati le carte stanno in colonne (`_colonne_3d`, dal bordo verso il centro) che si sovrappongono lasciando vedere il nome quando non ci stanno.
- **Aspetto dei riquadri** (dalla 0.7.0-alpha.34, `Piano3D.riquadro`): bordo sottile nel colore del posto (`colore_posto`: tu `GIOCATORE_TU` verde, sinistra blu, di fronte crema, destra rosso, in `stile.gd`); di turno il bordo si accende con un filo interno, una luce che entra (bordo largo che sfuma, `border_blend`) e una che esce (`luce_attorno`: una trama fatta una volta e allungata a nove pezzi). La stessa luce attorno al ritratto di chi è di turno.
- **Fila in testa a ogni riquadro** (`testata_3d`, uguale per tutti): la cornice dorata del comandante (`Piano3D.cornice_comando`, `_zona_comando_3d`: dalla 0.7.0-alpha.36 «COMANDANTE», la carta piccola `COMANDO_3D` o «Nome in campo», la tassa) e la casella tratteggiata delle pile (`Piano3D.casella`) con grimorio e cimitero (`_mucchio_3d`, `Piano3D.MUCCHIO`: pile marroni con il numero grande; il cimitero mostra scoperta l'ultima carta, il clic lo sfoglia). L'esilio sta nel cartellino del giocatore: scritta d'ottone cliccabile quando c'è qualcosa (`_ritratto_3d`). Ai lati la casella sta verso il bordo del tavolo e la cornice verso il centro.
- **Carte del piano** (dalla 0.7.0-alpha.36, `CartaVista.sul_tavolo`): bordo del colore della carta (`Mana.CORNICI_3D`, le terre base del loro mana), illustrazione piena, nome su una fascia scura (una o due righe, l'altezza nel meta «fascia»: i segnalini vanno sotto; se non ci sta, `nome_3d` lo rimpicciolisce o, dove c'è una virgola, tiene solo la parte prima), forza/costituzione e «×N» su due etichette in basso. I segni sono contorni puliti con la luce (`_segno_3d`): giallo staccato da un filo scuro giocabile, rosa scelta valida (nodo «Valida» per la prova), arancio attacca. Il velo delle carte che non puoi scegliere copre bordo e fascia, mai l'illustrazione (`CartaVista.velo_3d`).
- **Mano a ventaglio** (dalla 0.7.0-alpha.36, `_mano_ventaglio`): carte intere di 124×172 (`MANO_3D`) sovrapposte e girate attorno a un punto sotto la mano, al massimo ±11 gradi come nel mockup; ogni fotogramma `_ventaglio_al_mouse` alza, raddrizza e ingrandisce (1,3) la carta sotto il mouse, la porta sopra le altre anche per i clic e apre il suo ingrandimento. La carta alzata resta su finché il mouse sta su di lei o sul suo posto in basso.
- **Combattimento** (dalla 0.7.0-alpha.37): le frecce sono fasci di luce (`_fascio`: alone, bordo scuro, colore che si accende verso la punta, scie chiare che corrono ogni fotogramma con le animazioni accese). Un blocco è il tipo «scontro»: arancio dall'attaccante e rosso dal bloccante fino a uno scudo d'ottone a metà strada (`_scudo`). Le attaccanti libere arrivano su punti diversi del bordo del riquadro attaccato (`punti_sul_bordo_3d`), assegnati in modo che le frecce non si taglino (`senza_incroci`, scambi a due finché ce ne sono); a 3-4 giocatori `_ordina_combattimento_3d` rimette in fila creature dello stesso giocatore e della stessa misura nell'ordine dei loro bersagli (prima le libere, poi le bloccate nell'ordine dei bloccanti). Il riquadro attaccato è tratteggiato arancio con la luce (`Piano3D.sotto_attacco`); sotto le carte che attaccano «attacca», poi «passa» o «bloccata» (`_etichette_combattimento_3d`, solo dove l'etichetta non copre un'altra carta); il titolo della richiesta riassume il combattimento (`_riassunto_combattimento_3d`). La freccia del bersaglio resta azzurra e tratteggiata.
- **Sopra il tavolo** (dalla 0.7.0-alpha.35, punti dello schermo, misure del mockup con le larghezze a 9/10): ogni giocatore ha un **ritratto** (`_ritratto_3d`): un anello con l'illustrazione del comandante (o le iniziali, `sigla_giocatore`, su un fondo del colore del posto), il disco della vita sull'angolo e un cartellino scuro largo quanto le sue righe (nome in Alegreya, comandante e tassa, mano ed esilio, danni da comandante `_danni_ricevuti_3d`). L'anello è d'ottone, nel colore del posto con la luce quando è di turno, rosa quando lo puoi scegliere. Avversari in alto a sinistra (`RITRATTO_SX_3D`) e a destra (allineato a `RITRATTO_DX_FINE_3D`), quello di fronte in scala 0,82 (`RITRATTO_SU_3D`), tu in basso a sinistra (`MIO_RITRATTO_3D`). Sotto il ritratto a destra il suggerimento sull'ingrandimento (`_suggerimento_3d`).
- **Mano degli avversari** (`_mano_coperta_3d`): carte coperte sovrapposte (`CartaVista.dorso`), a destra del ritratto di fronte e sotto quelli ai lati; il numero esatto resta nel cartellino. Il dorso è nostro, mai quello di Wizards.
- **Pila** (`_disegna_pila`, `PILA_3D`): pannello scuro al centro, solo quando c'è qualcosa; gli oggetti affiancati (al massimo tre, poi «…e altri N sotto»), il primo in cima con il bordo d'ottone; ogni oggetto ha la carta in piccolo (chi la lancia la vede volare lì), l'ordine, il nome e cosa fa.
- **Colonna in basso a destra**: la richiesta di Forge (`_richiesta_3d`, alta quanto il testo fino a `RICHIESTA_3D_MASSIMA`, poi `TestiTavolo.accorcia` taglia l'effetto della carta per non coprire l'avversario di destra; finisce sopra la fase; arancione nel combattimento), il giro con la fase (`_fase_3d`, nomi corti in `FASI_3D`), poi i pulsanti (`_pulsanti_3d`): il grande (`PASSA_3D`) è sempre quello che manda avanti, il piccolo (`PASSA_3D_SECONDO`) sempre «Annulla»; arancione è quello che Forge evidenzia. Il grande dice sempre l'azione vera (`etichette_pulsanti`, con la pila vuota `prossimo_passo`); con «Risolvi» sotto c'è la carta in cima alla pila.
- **Finestre** (dalla 0.7.0-alpha.38): finestre di scelta, mano iniziale, fine partita, cronistoria grande, riquadro del bersaglio, avviso della condizione, fila degli attaccanti e finestra delle carte fuori dal tavolo sono pannelli scuri con il filo d'ottone (`_fondo_finestra`; dentro `_foglietto`, più chiaro). Le scritte prendono i colori del mockup con `_c_testo`, `_c_tenue`, `_c_accento`, `_c_rosso`, `_c_scelta`. I pulsanti passano da `_stile_finestra_3d`: il principale arancione come «Passa», gli altri scuri (`_pulsante`, `_pulsante_finestra`, `_rendi_secondario`). Le carte piccole fuori dal piano usano `_faccia` (come quelle del piano). Il tema (`Stile.tema`) è scuro anche per pulsanti senza stile proprio, campi da scrivere e suggerimenti.
- **Caratteri**: Alegreya Sans è il carattere della finestra (`Stile.applica`); nomi, titoli e numeri usano `Stile.TITOLO` e `Stile.TITOLO_NERO` (Alegreya variabile a 700 e 800).
- **Menu**: in alto a sinistra c'è solo **Menu**, che apre il menu di pausa (come Esc); lì una fila di pulsanti piccoli cambia Animazioni, Suoni e Priorità (`menu_pausa.gd`, argomento `regolazioni`), e «Menu principale» abbandona la partita. «Ultime azioni» è un pannello scuro con i nomi nel colore del posto.
- **Prova**: una volta per partita la prova controlla che la telecamera di Godot metta i punti del piano dove li mette il calcolo dei clic (`_prova_prospettiva`), poi muove il mouse vero sullo schermo sopra le carte del piano e controlla che si apra l'ingrandimento di quella carta. La prova del menu di pausa lo apre anche con «Menu» e controlla le tre regolazioni (`_verifica_pulsante_menu`). Tutte le partite della CI si giocano così; per le Commander a 2 e a 4 la CI pretende le righe di questi controlli nel registro.

## Colori (Issue #54)

Tutti i colori dell'interfaccia stanno in `client/script/stile.gd`, con un nome che dice a cosa servono (`Stile.TAVOLO_PANNELLO`, `Stile.OTTONE`, `Stile.MENU_AVVISO`…). I colori legati al mana stanno in `client/script/mana.gd`, che è l'unica definizione dei simboli e delle cornici delle carte (`Mana.CORNICI`). Gli altri script li prendono da lì e non scrivono colori a mano: lo controlla la CI con `strumenti/controlla-colori.sh` (nessuna eccezione). Per cambiare lo stile si cambiano i valori in questi due file, non nelle schermate.

## Prova automatica (CI)

La CI scarica Godot 4.7.1 e fa cinque cose:

1. controlla che gli script si carichino senza errori;
2. **da spettatore** (Fase 3): il client segue una partita IA contro IA e alla fine controlla che i giocatori siano due, che non manchino messaggi, che le zone delle carte coincidano con gli elenchi dei giocatori, che nessuna carta coperta abbia dati e che il tavolo abbia disegnato qualcosa;
3. **giocando** (Fase 4): il ponte apre la schermata «Nuova partita»; il **pilota automatico** prova la ricerca e il filtro dei colori, sceglie «Mazzi semplici (prova)» e preme «Inizia la partita», e poi gioca. Il pilota non tocca il ponte direttamente: sceglie un'azione e il tavolo la esegue con le stesse funzioni dei clic e dei pulsanti. Gioca una terra per turno, lancia le creature che Forge indica come giocabili, paga con **Auto**, attacca con tutto un turno sì e uno no (così nel turno dell'IA ha creature per bloccare), blocca con la prima creatura proposta, risponde alle domande con la scelta predefinita. A fine partita il client controlla, oltre ai punti sopra, che il giocatore abbia giocato una terra, lanciato e pagato una magia (con la carta nella pila per tutto il pagamento) e attaccato, che i blocchi tentati risultino in campo, che non sia mai arrivata un'informazione nascosta (controllata **messaggio per messaggio**: grimori e mano dell'avversario) e che la sua mano invece sia scoperta. Infine disegna con dati inventati le finestre di scelta (modalità, carte con la ricerca, numero, carte rivelate, sì/no) e la divisione del danno, che con questi mazzi capitano poco, e ne prova i comandi; prova anche l'ordine (◀ ▶, scambio, «Ordine predefinito») e, con una mano finta, la carta abbassata della mano iniziale. Durante la partita la mano iniziale deve vedersi al centro. Il pilota non fa mulligan: cambierebbe tutta la partita della CI. Se Forge accetta un bloccante ma rifiuta il blocco all'OK (minaccia), il pilota lo toglie dopo due OK e prova la creatura successiva; un controllo con dati fissi lo verifica (Issue #64). Allo stesso modo, se Forge rifiuta l'attacco per due giri interi, in quel turno il pilota non attacca (Issue #66). Protezione generale: se il pilota risponde 250 volte di fila alla stessa domanda di Forge, la prova si ferma subito e scrive la domanda e le ultime azioni, invece di aspettare i 15 minuti.
4. **Commander** (Fase 5): stessa prova del punto 3, ma nella schermata «Nuova partita» il pilota sceglie due mazzi Commander precostruiti di Forge (*Arm for Battle* per sé e, con «Scegli il mazzo», *Arcane Maelstrom* per l'IA); regole Commander, circa 90 secondi. Il pilota sceglie anche bersagli e carte sul tavolo: quando OK non basta, clicca il primo elemento che Forge rende selezionabile. Il controllo delle informazioni nascoste accetta una carta del grimorio o della mano avversaria solo se Forge dice che puoi guardarla (proprietà `PlayerMayLook`, per esempio quando cerchi nel grimorio o quando Forge rivela le carte che l'IA non sa giocare). Il pilota lancia per primo il comandante dalla zona di comando, appena Forge lo indica come giocabile; a fine partita il client controlla che le due zone di comando siano state disegnate, che il comandante sia stato lanciato e che la tassa mostrata sia salita. Con qualunque mazzo disegna anche una pila finta di sei oggetti e controlla che si vedano tre righe più «…e altri 3 sotto», tutte sopra il testo della richiesta. A ogni ridisegno con una scelta sul tavolo controlla che le carte valide brillino e che il velo sia solo sulle carte in campo non valide; a fine partita, con dati fissi, che il velo non tocchi l'illustrazione, che il tratteggio arrivi alla punta e che la freccia trovi la carta sotto il mouse.
5. **Online** (Fase 9, partita `online` di `strumenti/prova-partite.sh`): due ponti e due client. Il primo ospita con clic veri (avversari, IA, «Cambia», «Copia»), il secondo prova un invito a metà, una chiave sbagliata, poi entra, sceglie il mazzo, preme «Ci sono», cambia idea, torna pronto. Giocano la partita intera sul canale cifrato, con gli stessi controlli del punto 4 da tutte e due le parti; alla fine si controlla che l'invito non sia in nessun registro.

La partita da spettatore gira con le animazioni **spente**, quella del pilota con le animazioni **normali**: a fine partita il client controlla che ogni tipo di movimento (giocare, lanciare nella pila, pescare, tappare, carta dell'IA, freccia, danno) sia partito almeno una volta. Il pilota manda a Forge i clic nativi, senza il blocco in due clic, che è controllato a parte con casi fissi.

Controlla anche, senza rete, i percorsi delle illustrazioni accettati e rifiutati, i nomi dei file in cache, la lettura di un'immagine, che una carta (tappata o no) mostri l'immagine senza scurirla, che la carta ingrandita mostri illustratore e copyright, e che nessuna carta coperta abbia l'indirizzo dell'illustrazione. Con il pilota, ognuno dei sette file audio deve essere caricato e partito almeno una volta.

Poi scatta le foto del tavolo, con la partita Commander (la schermata «Nuova partita», a metà e a fine partita, la pila finta piena, la prima scelta sul tavolo, la freccia del bersaglio, le finestre delle carte, del numero, delle carte rivelate e dell'ordine, la mano iniziale, una carta dell'IA al centro, le frecce di combattimento, la tua carta nella pila mentre paghi, una carta ingrandita, più i due riquadri; nella CI le foto scaricano le illustrazioni vere da Scryfall; per questa foto il pilota paga con un secondo di calma) e le scrive nel registro della CI, per la revisione grafica.

### Cercare bug nuovi con molte partite

`strumenti/caccia-bug.py` gioca quante partite vuoi con mazzi Commander sempre diversi e poi riassume i registri: controlli falliti, errori degli script, avvisi, righe di errore di Forge. Con `--caso` gioca `pilota_a_caso.gd`, che lancia magie in ogni fase, risponde nel turno altrui e sceglie bersagli e risposte a caso: è così che il 23/12/2026 è uscito che le contromagie non si potevano usare (Issue #139), dopo settimane di prove verdi con il pilota prudente. Non gira nella CI: una riga «da guardare» va letta, non è per forza un bug.

## Prova dal vivo con Claude (strumento di sviluppo)

La CI prova il client con partite intere, ma le sue foto arrivano dopo 6-15 minuti. Per guardare una schermata mentre la si modifica, nel cloud c'è `strumenti/prova-dal-vivo/`: avvia il client vero su una copia, clicca come un giocatore e fa foto in meno di un secondo. Usa [Godot MCP Runtime](https://github.com/Erodenn/godot-mcp-runtime) (licenza MIT, versione fissata in `package.json` e `package-lock.json`). Non fa parte del gioco, non gira nella CI e non sostituisce la prova del responsabile sul suo PC: serve solo a vedere subito l'effetto di una modifica.

```bash
strumenti/prova-dal-vivo/avvia.sh                       # Godot, dipendenze, copia del client, ponte con --seme 7
xvfb-run -a -s "-screen 0 1920x1080x24" \
  node strumenti/prova-dal-vivo/passi.mjs strumenti/prova-dal-vivo/esempio.json
```

- `avvia.sh` lavora su una copia del client in `/tmp/frg-prova/client` (cartella cambiabile con `FRG_PROVA_DIR`), perché il server MCP aggiunge per un momento un proprio autoload al progetto e scrive file in `.mcp/`: il repository non viene mai toccato. Opzioni del ponte con `PONTE_ARGS`, per esempio `PONTE_ARGS="--seme 7 --avversari 3"`. Rilanciarlo ferma il ponte della prova precedente e ne avvia uno nuovo.
- `passi.mjs` esegue in ordine i passi di un file JSON: `{"clic": "testo"}` (primo pulsante visibile che contiene quel testo), `{"attendi": ms}`, `{"foto": "nome"}` (in `/tmp/frg-prova/foto`, cambiabile con `FRG_FOTO`), `{"pulsanti": true}` (elenca i pulsanti visibili), `{"tasto": "Escape"}`. Finisce con errore se un pulsante non c'è o se il client stampa errori di script.
- I nodi del client sono creati da codice e non hanno nomi, quindi i pulsanti si cercano per testo: se un testo cambia, va cambiato anche il passo.
- Serve Forge già compilato (`docs/PIPELINE_SVILUPPO.md`), Java 17, Node 20 o superiore e `xvfb-run`.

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

Ogni volta che vuoi giocare una partita: in `C:\ForgeSviluppo\FRG_ENHANCED` fai doppio clic su **`GIOCA.bat`**. Fa tutto da solo:

1. aggiorna il progetto da GitHub (`git pull`): non serve più farlo a mano;
2. apre il ponte in una finestra sua (la prima volta, o dopo un aggiornamento di Forge, compila e ci mette qualche minuto);
3. prepara il client e lo apre. Il client scrive «Avvio del gioco…» finché il ponte non è pronto, poi la partita parte: tu in basso con il mazzo rosso, l'IA in alto con il mazzo bianco.

A fine partita la finestra del ponte si chiude da sola; chiudi il client e, per un'altra partita, doppio clic di nuovo su `GIOCA.bat`. Non serve aprire l'editor di Godot: se è aperto, chiudilo prima.

`GIOCA.bat` cerca Godot (`Godot_v4…_win64.exe`) in `C:\ForgeSviluppo`, accanto alla cartella del progetto, poi sul Desktop e in Download. Se lo tieni altrove, imposta la variabile d'ambiente `GODOT` con il percorso completo dell'eseguibile. Se l'aggiornamento non riesce (per esempio senza rete), lo dice e gioca con la versione già presente.

Per guardare una partita IA contro IA, come nella Fase 3: doppio clic su **`GUARDA_IA_CONTRO_IA.bat`**.

Il vecchio modo resta valido: `AVVIA_PONTE.bat` avvia solo il ponte, poi in Godot si preme **F5**.

`AVVIA_PONTE.bat` cerca da solo Java (le JDK scaricate da IntelliJ in `%USERPROFILE%\.jdks`, oppure Temurin, BellSoft, Oracle) e Maven: quello incluso in IntelliJ IDEA, oppure uno installato; se non ne trova, usa il Maven Wrapper del progetto (`mvnw.cmd`), che la prima volta scarica Maven (circa 10 MB). Se non trova Java, lo dice e si ferma.

Per aggiornare il progetto senza giocare: nella cartella, `git pull` e poi `git submodule update --depth 1` (`GIOCA.bat` lo fa da solo).

## Limiti noti

- Commander a 2, 3 o 4 giocatori dalla schermata «Nuova partita» (0.5.0-alpha.5). Nella schermata «Nuova partita» solo i mazzi Commander precostruiti di Forge e i due mazzi semplici: i tuoi mazzi `.dck` si usano dal ponte con `--mazzo-umano`. Dalla 0.6.0-alpha.3 più partite per avvio, dal menu.
- Aspetto funzionale: pulsanti, segni e riquadri stanno dove dice il mockup. Le illustrazioni delle carte e i suoni base arrivano prima della Fase 5 (piano grafico approvato il 07/12/2026); la rifinitura alla Fase 7.
- Dalla 0.5.0-alpha.2 (Issue #36) anche le ultime tre scelte di Forge hanno la loro finestra: dividere una quantità tra più bersagli, scegliere alcune carte di un elenco in ordine («Profetizza 2», stremare gli attaccanti), numeri oltre 9 e numeri da scrivere.
- I movimenti non si vedono nella CI: li controlla il conteggio dei movimenti partiti e le foto.
- Il testo della richiesta di Forge è lungo (priorità, turno, fase, pila) e ripete cose già sul tavolo.
- Se chiudi il client a metà partita, abbandoni: il ponte si chiude. Online il client manda «abbandona» prima di uscire, così gli altri non aspettano; se sei tu a ospitare, la partita finisce per tutti.
- Il giocatore in basso, da spettatore, è il primo della partita.
