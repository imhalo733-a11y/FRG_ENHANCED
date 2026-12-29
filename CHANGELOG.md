# Registro delle modifiche

Le versioni seguono le regole di `docs/PIPELINE_SVILUPPO.md`, sezione «Versioni».

## 0.7.0-alpha.64 — 29/12/2026

**Le carte che puoi giocare dalla cima del mazzo ora si giocano davvero**, segnalato dal beta tester con Bolas's Citadel in campo.

- Con carte come Bolas's Citadel, Future Sight o Experimental Frenzy, la prima carta del mazzo si vede scoperta sul mucchio «Grimorio». Passandoci sopra si ingrandisce; se la puoi giocare adesso è gialla e basta un clic. Prima Forge lo permetteva, ma sul tavolo il mazzo non mostrava la carta e non si poteva cliccare.
- Se la carta che dà il permesso lascia il campo, il mazzo torna coperto.

**La richiesta «Paga il costo in mana: 0» non lampeggia più** quando il mana si paga da solo: capitava circa una volta su cento, a pagamento già fatto.

**Le pause dell'IA a tavolo pieno sono molto più corte**, viste nella partita del responsabile del 27/12/2026, dal turno 21.

- Con Nogi, Draco-Zealot in campo (e con altre 130 carte circa che hanno una condizione sull'attacco, sul blocco o sul danno) l'IA ricontrollava quella condizione migliaia di volte per ogni decisione. Ora la controlla una volta sola: sceglie le stesse mosse in un terzo del tempo.
- Su un PC lento l'IA finiva i suoi 5 secondi a provare mosse in anticipo senza riuscire a confrontarne due, e allo scadere passava: niente magie e niente attacco. Ora, quando non ce la fa, ne prova meno. Su un PC veloce non cambia niente.

## 0.7.0-alpha.63 — 27/12/2026

**Il mana non si paga più con la terra che stai incantando**, segnalato dal beta tester.

- Quando giochi un'aura che fa produrre più mana a una terra (per esempio Fertile Ground), il gioco tappa le altre e lascia libera quella scelta: puoi usarla subito, già potenziata. Prima poteva tappare proprio quella.
- Vale anche per le creature che danno mana, quando le equipaggi, le potenzi o ci metti segnalini. Se senza quella carta il mana non basta, si usa anche lei.
- Il pulsante «Auto» ha le stesse attenzioni, comprese quelle per la carta dopo e per i Tesori.
- Mentre il mana si paga da solo, la richiesta di pagamento non lampeggia più per un istante.

**Scartare con tante carte in mano è chiaro**, dal parere del beta tester del 27/12/2026.

- Le carte scelte escono dalla mano, con il bordo rosa e la spunta. Prima avevano quasi lo stesso bordo di quelle ancora da scegliere.
- A fine turno la richiesta conta le carte che mancano: «Scarta ancora 17 carte».
- Scorrendo la mano con il mouse si alza ogni carta. Prima, con 29 carte, se ne alzavano 6 e le altre venivano saltate.
- Con tante carte la mano si allarga e di ognuna si vede un po' di più.
- Scegliendo una carta della mano non parte più una freccia dal centro del tavolo.

**I turni lunghi degli avversari si seguono meglio**, chiesto dall'amico che prova il gioco e scelto dal responsabile.

- Un clic su «Ultime azioni», o il Menu (Esc), ferma il gioco: rileggi con calma, passi sopra una riga per vedere la carta, e quando chiudi si riparte da dove eri. Se giochi una carta la pausa finisce da sola.
- Fra un'azione e l'altra degli avversari passa almeno un secondo. Le abilità uguali di fila scorrono più in fretta. Con le animazioni «Veloci» l'attesa è la metà, con «Spente» non c'è.

## 0.7.0-alpha.62 — 27/12/2026

**Quando vinci non si apre più la finestra con le carte coperte**, difetto trovato dal responsabile nella partita del 27/12/2026.

- Forge mostra le carte che chi ha perso teneva a faccia in giù in esilio o in campo, e aspettava un «Ho visto». Si vedevano solo dorsi, e a quel punto non servono più: ora la partita finisce subito.
- Vale anche a 3 e 4 giocatori, quando un avversario viene eliminato. Le carte rivelate durante la partita si vedono come prima.

**Il danno di una creatura bloccata non passa più al giocatore se la creatura non travolge**, dalla partita del responsabile del 27/12/2026.

- Quando un tuo attaccante era bloccato da due o più creature, la finestra «dividi il danno» offriva sempre anche il giocatore. Ora lo offre solo a chi travolge.
- Chi travolge deve prima dare il danno letale a tutti i bloccanti: prima si poteva dare tutto al giocatore.

**L'avversario non si blocca più a pensare a una carta che non può giocare**, dalla partita del responsabile del 27/12/2026: il gioco restava fermo circa 30 secondi a fine turno dell'IA.

- Con almeno quattro permanenti che non sono terre, l'IA sceglieva bersagli impossibili per le magie che fanno tornare in mano una sua carta (Life from the Loam, Disentomb e una sessantina di altre), e riprovava 999 volte. Ora sceglie i bersagli giusti e le lancia davvero, oppure passa oltre.
- Se l'IA dovesse girare a vuoto con un'altra carta, il registro della partita lo segnala in cima come avviso.

**Sul tavolo non c'è più la striscia che ripeteva il testo della carta**, segnalata dal responsabile dopo la sua partita.

- Passando il mouse su qualcosa nella pila si apre solo la carta ingrandita. Prima compariva anche lo stesso testo su una riga sola, larga quanto il tavolo, che copriva la carta e la pila.
- Il testo accanto al mouse resta quando dice qualcosa che la carta non ha scritto, per esempio un'abilità ricevuta da un'altra carta, e va a capo invece di attraversare lo schermo. Vale anche per gli altri messaggi lunghi del tavolo.
- Nella pila i bersagli si leggono per primi: prima un testo lungo li tagliava via.
- Sulle «Ultime azioni» non compare più il messaggio «Clic: tutta la cronistoria»: c'era già scritto «clic per ingrandire».
- Il riquadro in basso a destra dice solo «Puoi rispondere» o «Tocca a te», senza la riga «Gioca un istantaneo o un'abilità, oppure premi…»: lo dicono già le carte accese e il pulsante arancione. Attacchi, blocchi e scelte tengono le istruzioni.
- Sopra il pulsante si legge «Turno 6 · Tu» o «Turno 6 · IA» invece di «Giro 6 · turno di IA», e anche la cronistoria dice «Turno». Il numero è lo stesso di prima: sale quando hanno giocato tutti.

## 0.7.0-alpha.61 — 26/12/2026

**Ogni carta giocata si solleva e poi si posa sul tavolo**, chiesto dal responsabile dopo aver provato i tavoli dipinti cliccabili.

- Vale per tutti: terre, magie che restano in campo, creature piccole, anche quelle delle IA. Dura poco più di un terzo di secondo.
- Il suono arriva quando la carta tocca il tavolo, non quando parte.
- Il comandante e le creature da 6 in su cadono come prima: schianto e tremore restano solo per loro.
- Con le animazioni *Veloci* dura la metà, con *Spente* la carta compare subito.

**Il danno in arrivo si legge da solo**, chiesto dal responsabile: sotto il ritratto di chi è attaccato c'è scritto «−4 in arrivo» al posto di «→ −4».

- È il danno che arriverà se nessuno blocca, non un danno già subito.

**L'esilio si capisce**, chiesto dal responsabile durante la partita del 26/12/2026 («non capisco cosa mi sta facendo arrivare carte dall'esilio»).

- L'esilio è un mucchio sul tavolo accanto al cimitero, uguale per tutti i giocatori: un clic lo apre. Prima era una piccola scritta sotto il ritratto.
- Grimorio, cimitero ed esilio hanno sempre il nome sotto, anche quando mostrano una carta.
- Accanto alle carte che puoi giocare dall'esilio c'è scritto grazie a quale carta («grazie a Outpost Siege») e fino a quando.
- Nella finestra dell'esilio, sotto ogni carta c'è chi l'ha esiliata.
- La carta che nascondi con Spinerock Knoll si vede davvero, con «coperta, la vedi solo tu»: prima era una creatura «?» 2/2.
- Con la finestra di cimitero ed esilio aperta, i pulsanti rispondono al primo clic anche mentre gli attaccanti stanno colpendo: prima quel clic andava perso.
- Una carta della mano si prende al primo tentativo anche mentre l'IA ti sta mostrando la sua: prima quel clic serviva solo a farla sparire.

**Il mana si paga da solo quando giochi una carta**, come in Arena, chiesto dal responsabile durante la prova della alpha.60.

- Vale per magie e abilità: niente più «Paga in automatico».
- Il gioco tiene da parte le terre che servono per un'altra carta che hai in mano o per il comandante, e non consuma un Tesoro se bastano le terre.
- Per scegliere tu le terre: cliccale prima di giocare la carta, oppure metti la priorità su «Completa».
- La richiesta di pagamento resta quando c'è qualcosa da decidere: sacrificare una creatura, pagare con i punti vita, un effetto che chiede se vuoi pagare.
- Attenzione ai clic sbagliati: una magia senza bersagli non si può più annullare durante il pagamento.

**Il mana usato si vede**: dalle terre che si tappano vola verso la carta che stai lanciando la materia del loro colore, chiesto dal responsabile.

- Bianco stelline di luce, blu gocce, nero fumo, rosso braci, verde foglie, incolore schegge. Conta il mana prodotto: una terra doppia mostra il colore usato.
- Quando arrivano, il bordo della carta si accende. Dura circa un secondo e non ferma mai il gioco.
- Vale per tutti i giocatori. Con le animazioni *Veloci* dura la metà, con *Spente* non c'è.

**Mazzi e mani iniziali sono sempre mescolati a caso, per tutti**, dopo tre partite di fila con un Sol Ring al primo turno.

- Quei Sol Ring erano una coincidenza: il mescolamento è stato misurato ed è giusto.
- Forge ha due opzioni, spente di fabbrica, che sistemano le terre nel mazzo dell'IA e scelgono la migliore di due mani. Se qualcuno le aveva accese nel suo Forge, valevano anche qui: ora il gioco le tiene spente.
- Outpost Siege e le altre carte senza una domanda loro chiedono «Scegli» invece di «Choose».

**Il tavolo è una mappa e le carte si leggono anche quando sono tante**, chiesto dal responsabile il 26/12/2026 e scelto su mockup.

- Via i tappetini: ogni giocatore ha la sua terra, in mezzo c'è il mare con la rosa dei venti. La costa si accende nel colore di chi è di turno e diventa arancio per chi è attaccato.
- Le carte si adattano: grandi quando sono poche, più piccole quando sono tante, ognuno con la sua misura. A 4 giocatori le creature arrivano a essere un terzo più grandi di prima, a 2 un quarto.
- Una creatura non ne copre più un'altra, fino a circa 16 creature diverse a testa. Quando le terre sono tante si infilano una sotto l'altra e il nome resta fuori.
- A 2 giocatori chi blocca non finisce più sopra le altre creature: gli fanno posto.
- A 3 giocatori le terre ai lati sono più larghe.
- I due tavoli di pietra e di legno, con la scelta nelle Opzioni, non ci sono più: avevano i tappetini.

**Due difetti trovati dalle prove prima dello zip.**

- A 3 e 4 giocatori un avviso al centro del tavolo non copre più le carte degli avversari ai lati, quando ne hanno tante: si fa più stretto.
- Il segno di un colpo non dà più errori di Godot nel suo primo istante. Nel gioco non si vedeva.

## 0.7.0-alpha.60 — 25/12/2026

**Le creature che attaccano colpiscono una alla volta, come in Arena**, chiesto dal responsabile. Prima partivano tutte insieme e non si capiva chi aveva fatto cosa.

- Colpiscono da sinistra a destra, ognuna con il suo numero; chi blocca si scontra quando tocca al suo attaccante.
- La vita scende a ogni colpo, invece di arrivare subito al totale. Chi muore resta in campo fino al suo colpo.
- Un mucchio «×N» colpisce come una carta sola, e con tanti attaccanti il ritmo accelera: dal primo all'ultimo passano al massimo due secondi e mezzo.
- Il turno dopo comincia quando è arrivato l'ultimo colpo. Un clic, o la barra spaziatrice, salta l'attesa.
- Vale per tutti i giocatori. Con le animazioni spente non cambia niente.

**L'avviso di attacco saltato non disturba più**, chiesto dal responsabile dopo una partita: era troppo invasivo e durava troppo.

- Se le tue creature sono appena entrate o tappate, al centro del tavolo non compare niente: il motivo è scritto solo in «Ultime azioni».
- Se a fermarle è una carta, il perché si vede ancora al centro («Blor the Impervious non può attaccare IA 3 (Promise of Loyalty)»), più piccolo e per 5 secondi invece di 8. Non ferma più i clic.

**La schermata di caricamento è la rosa dei venti che si riempie di luce**, chiesta dal responsabile e approvata su video.

- Mentre il gioco si prepara, le punte della rosa si accendono una alla volta in senso orario e l'anello gira insieme. Prima c'era il tavolo vuoto con un riquadro nero.
- La luce segue il caricamento vero: non torna indietro e non è mai piena prima che il gioco sia pronto. Poi un lampo, e compare il menu.
- Appena si apre la finestra si vede già la rosa spenta, al posto del logo di Godot su fondo grigio.
- Se il gioco non parte la rosa si spegne e il cartello dice che cosa fare, come prima.

**Il registro dice quanto era carico il PC quando il gioco scatta**, dopo la partita a 4 del 25/12 che sul portatile si è quasi fermata per tre minuti.

- Accanto agli scatti peggiori ci sono la memoria libera e il lavoro del processore in quel momento; nella cronaca c'è una riga al minuto.
- Sono solo numeri: il registro non guarda e non scrive quali programmi sono aperti.
- Nel gioco non cambia niente.

**La carta ingrandita non ha più il numerino sopra**, chiesto dal responsabile.

- Se forza e costituzione sono quelle stampate, non si ripete niente.
- Se sono cambiate (segnalini, potenziamenti), quelle di adesso si leggono in una striscia sotto la carta: «Adesso 6/6».

**Le frecce d'attacco stanno insieme**, chiesto dal responsabile dopo una partita con la alpha.59.

- Quando più creature attaccano lo stesso avversario le frecce si stringono a ventaglio e arrivano una accanto all'altra. Prima ognuna andava per conto suo, alcune piegate a destra e altre a sinistra.
- La freccia parte dal bordo della carta e non copre più il nome.
- Vale anche quando attaccano te, contro un planeswalker e a 3 o 4 giocatori.

**Le carte si giocano anche trascinandole sul tavolo**, chiesto dal responsabile il 25/12/2026.

- Prendi una carta dalla mano, portala sul tavolo e lasciala: si gioca. Il clic funziona come prima.
- Se cambi idea riportala sulla mano, oppure premi il tasto destro o Esc: torna al suo posto e non succede niente.
- Se in quel momento non la puoi giocare torna in mano da sola.
- Vale anche per le carte che puoi giocare dall'esilio, accanto alla mano, e per il comandante, dalla sua zona: rimesso nella cornice, torna lì.

## 0.7.0-alpha.59 — 24/12/2026

**Le carte grosse pesano, e il comandante si sente entrare**, chiesto dal responsabile il 24/12/2026.

- Quando lanci il comandante, la carta si alza, resta sospesa un attimo e cade: il tavolo trema, si crepa d'oro per un momento, saltano faville del suo colore, e suona un ingresso cupo di ottoni di due secondi. Vale anche per i comandanti degli avversari.
- Le creature da 6 in su cadono sul tavolo con uno schianto, sempre più forte fino a 12. Fino a 5 non cambia niente.
- Chi colpisce per 6 danni o più prende la rincorsa e fa tremare il tavolo.
- Corretto: a volte la creatura che attaccava non si vedeva muovere, perché il turno andava avanti subito.

**Il tavolo è dipinto a pennellate, e ne scegli uno fra due**, chiesto dal responsabile dopo aver provato i mockup.

- **Pietra**: lastroni di pietra con le crepe riparate con l'ottone. **Legno**: assi di legno. Per tutti e due panno scuro sotto le carte e cornici d'ottone.
- Si cambia con «Tavolo» nelle Opzioni, o dal menu di pausa anche a partita iniziata. La scelta resta salvata.
- Al centro c'è una rosa dei venti intarsiata nel tavolo, con una punta lunga per ogni giocatore. Non si illumina mai.
- Icone, bordi delle carte e pulsanti sono quelli di prima.

## 0.7.0-alpha.58 — 24/12/2026

**Il danno si vede**, chiesto dal responsabile dopo la prova della 0.7.0-alpha.57.

- Quando un giocatore perde vita, il numero compare grande sul suo ritratto, con un lampo rosso. Prima quello dell'avversario di fronte usciva subito dal bordo alto dello schermo.
- Anche le creature colpite si accendono di rosso e mostrano quanto danno hanno preso. In combattimento chi colpisce si scaglia sul bersaglio e lascia un fendente; una magia lancia una fiammata del suo colore.
- Una creatura che muore resta un attimo al suo posto prima di andare al cimitero. Adesso vale anche per le pedine, che prima sparivano e basta.
- Sui PC lenti l'effetto si vede sempre intero, e tanti danni insieme durano quanto uno solo.

**Si vede subito chi può attaccare e quali carte puoi giocare dall'esilio**, dalla partita del responsabile del 23/12/2026 (mockup approvati).

- Una creatura arrivata in questo turno che può già attaccare, per esempio con rapidità, ha sotto la scritta «può attaccare».
- Quando il pulsante grande dice «Vai all'attacco», quello piccolo dice «Concludi senza attaccare»: fa la stessa cosa di prima, ma si capisce che salti l'attacco.
- Le carte che puoi giocare dall'esilio (Dragonhawk, Outpost Siege…) stanno accanto alla mano, a sinistra, con la scritta «Dall'esilio» e fino a quando: «solo in questo turno», «anche nel prossimo turno». Si giocano con un clic, come quelle in mano.
- Corretto: una carta lanciata dall'esilio o dal cimitero spariva dallo schermo mentre la pagavi. Ora si vede nella pila.
- Corretto: nella finestra di cimitero ed esilio un clic poteva andare perso, se in quel momento una carta cambiava zona.

**Il gioco non dice più che le tue creature non possono attaccare quando potevano**, dalla partita del responsabile del 23/12/2026.

- Con «Concludi il turno» l'attacco si salta. Se avevi una creatura pronta compariva lo stesso «nessuna tua creatura può attaccare adesso»: era falso. L'avviso ora esce solo quando nessuna poteva davvero attaccare.
- Corretto: una creatura con rapidità scritta dopo un'altra parola («Flying, haste») era trattata come appena entrata, e il pulsante diceva «Avanti» invece di «Vai all'attacco».

**Quando il tuo attacco salta, il gioco dice perché**, dai registri del beta tester.

- L'avviso al centro del tavolo è più grande e nomina la carta che ferma la tua creatura, per esempio «Attacco saltato: Blor the Impervious non può attaccare IA 3 (Promise of Loyalty)».
- Corretto: l'avviso spariva dopo un attimo se il turno dopo cominciava in fretta.

**Due domande inutili in meno**, dal registro della partita del responsabile sulla alpha.57.

- Il gioco non chiede più in che ordine mandare le carte in esilio: in esilio l'ordine non conta. Per cimitero e grimorio la domanda resta.
- Quando un effetto chiede di pagare del mana che di sicuro non hai (Hellkite Charger con {5}{R}{R} e una sola terra), il gioco risponde «non pago» e va avanti. Se hai carte che danno più mana, o se il conto non è certo, la domanda arriva come prima.

**Dividere un'orda fra più avversari, come in Arena**, dai registri del beta tester.

- Le creature uguali restano un mucchio anche quando attaccano. Un clic sul numero prende tutto il mucchio, un clic sulla carta ne prende una; poi clicchi l'avversario. Ventotto pedine divise fra tre avversari: 23 clic invece di 31, 2 se vanno tutte allo stesso.
- Per cambiare idea clicchi le creature che attaccano (una o tutto il mucchio) e poi un altro avversario: ci vanno solo quelle.
- Ogni mucchio ha una sola freccia, sottile.

**Il gioco parte a schermo intero**, chiesto dal responsabile dopo la prova della alpha.54.

- Nelle Opzioni del menu c'è «Schermo intero», Sì o No. Il tasto F11 fa lo stesso in qualunque momento, anche a metà partita.
- La scelta resta salvata per le volte dopo. Con Alt+Tab si passa agli altri programmi come sempre.
- Se il gioco non riesce a partire, il cartello d'errore torna da solo in una finestra con la X per chiuderla.

**Il tavolo pesa meno sulla scheda video, e si vede identico**, dopo la partita del responsabile con la 0.7.0-alpha.57 sul portatile (61 scatti al minuto, 39 con la alpha.54).

- Il legno e il panno non cambiano mai, ma si ridipingevano a ogni movimento e costavano più di tutte le carte. Ora si dipingono una volta sola e si riusano.
- Quando qualcosa cambia sul tavolo, il piano si ridipinge una volta invece di tre.
- Il registro della partita dice a che ora sono stati i 12 scatti peggiori, in che turno e fase, e che cosa ha preso tempo: aggiornare il tavolo, leggere i messaggi, leggere le immagini, disegnare, o altro.

## 0.7.0-alpha.57 — 23/12/2026

**Le tue magie e abilità si risolvono da sole**, senza premere «Risolvi» ogni volta: scelto dal responsabile dopo i registri del beta tester.

- Vale con «Passa da solo» acceso (priorità «Automatica»). Dopo un secondo, il tempo di vederla, la tua magia si risolve; tanti inneschi uguali in fila scorrono più in fretta.
- Ti fermi ancora davanti a ogni magia o abilità degli avversari se hai qualcosa da giocare, anche quando rispondono alla tua, e se puoi copiare la tua magia.
- Per rispondere con calma a una tua magia scegli Menu, «Priorità: Completa», anche a partita in corso.
- Dopo il mulligan gratuito non arriva più «Poni 0 carte in fondo», e le pedine tutte uguali non si mettono più in ordine a mano.

**Le immagini delle carte continuano ad arrivare anche dopo il 1° gennaio 2027**, quando Scryfall cambia nomi e formato delle immagini.

- Il gioco legge il formato nuovo (WebP) e quello vecchio, e sceglie da solo quello che c'è. Senza questa correzione le illustrazioni non ancora scaricate sarebbero rimaste riquadri scuri.
- Le immagini già sul PC restano valide: non si riscarica niente.
- Le carte che compaiono insieme si chiedono a Scryfall con una sola richiesta, invece di una per immagine.

**La carta ingrandita spiega le sue parole chiave**, scelto dal responsabile per imparare a giocare il proprio mazzo.

- Accanto alla carta un riquadro dice che cosa fanno Flying, Trample, Equip e le altre, in inglese come le carte. Vale sul tavolo e nell'editor dei mazzi.
- Il riquadro non copre mai le carte che puoi scegliere: se non c'è posto, si vede solo la carta.
- Corretto: su carte come Akroma, «Protection from red» sembrava data da un'altra carta.

**Con una contromagia si capisce dove cliccare**, dal vocale del beta tester.

- La richiesta dice di cliccare nella pila, al centro del tavolo. Prima parlava solo di «contorno rosa» e si cercavano carte accese sul tavolo.
- Se la pila ha più di dieci oggetti, quelli che puoi scegliere si vedono sempre.

**Da una partita contro 2 o 3 avversari si esce davvero**, difetto trovato nei registri dell'amico che prova il gioco.

- «Menu principale» chiude la partita anche se restano più IA in gioco, e anche se sei già stato eliminato: in un paio di secondi si può cominciarne un'altra. Prima il gioco restava fermo su quella vecchia.
- Il registro della partita si chiude con il suo riepilogo. Se esci quando restano più avversari, non risulta vincitore nessuno.
- Uscire funziona anche se premi proprio nell'istante in cui il gioco sta provando una mossa: capitava di rado, e la partita restava aperta lo stesso.

## 0.7.0-alpha.56 — 23/12/2026

**Cimitero ed esilio di tutti i giocatori si sfogliano in grande**, chiesto dal responsabile dopo la prova della alpha.54.

- Un clic su un cimitero, anche vuoto, apre una finestra con le carte intere. In alto si passa da un giocatore all'altro e dal cimitero all'esilio. Prima si apriva una fila di carte piccole, al massimo 16.
- Sul tavolo il cimitero mostra scoperta l'ultima carta arrivata, con il numero sotto.
- **Le carte che si possono giocare dal cimitero o dall'esilio ora si giocano**: Flashback, Outpost Siege e simili. Prima il gioco non dava modo di cliccarle. Quando ce n'è una, il cimitero o la scritta «Esilio» si accendono di giallo.
- Le carte esiliate coperte che non puoi guardare restano coperte.

**Sui PC lenti si accendono solo le carte che puoi giocare davvero**, dal registro della partita del responsabile con la alpha.54.

- Forge smetteva di cercare dopo mezzo secondo e dava per giocabili le carte non ancora guardate, anche senza il mana per pagarle. Adesso ha fino a 2 secondi; su un PC normale non cambia niente.
- Registro: l'IA che finisce il tempo per pensare non è più un errore, ma una riga «PC lento» in cima. I fotogrammi si contano solo quando il gioco disegna davvero, e si sa quanti scatti vengono dall'aggiornamento del tavolo.

**Il gioco riempie lo schermo e le scritte si leggono meglio**, dalla prova del responsabile sul portatile.

- Via le bande nere ai lati: il tavolo si allarga con la finestra, con più posto per le carte in campo. Nei menu lo sfondo riempie lo schermo e il contenuto resta al centro.
- Le parole non si attaccano più («Tocca a te», non «Toccaa te») e lo zero non sembra più una «o».
- «Ultime azioni» ha scritte molto più grandi e mostra le ultime tre (il clic apre tutta la cronistoria). Più grandi e chiari anche «Comandante», «Tassa» e i cartellini dei giocatori: se il nome del comandante è lungo si accorcia lui, non la tassa.

## 0.7.0-alpha.55 — 23/12/2026

**Online, chi resta non si blocca più quando un amico abbandona** con carte a faccia in giù sul tavolo: gli arrivavano due finestre insieme e ne vedeva una sola. Ora arrivano una dopo l'altra.

**Il gioco decide da solo quanta memoria usare**, chiesto dal responsabile: niente più file da cambiare a mano.

- A ogni avvio guarda quanta memoria ha il PC e ne lascia al motore delle regole al massimo un quarto: 900 MB su un portatile da 4 GB, fino a 2 GB sui PC più grandi. Prima erano 1200 MB per tutti.
- Su un PC con poca memoria ne resta di più per Windows e per il disegno del tavolo.

**I nomi lunghi si leggono anche sulle carte piccole**, e la carta giocata da un avversario va dritta nella pila.

- Prima, in una partita a quattro, un nome su tre finiva con i puntini. Ora il nome si rimpicciolisce un poco; se non basta e ha una virgola resta la parte prima: «Lathril, Blade of the Elves» diventa «Lathril». Il nome intero è sempre nell'ingrandimento.
- La carta che un avversario lancia si gira direttamente al suo posto nella pila. Prima si fermava al centro del tavolo e poi tornava indietro.

**La carta «Online» non è più nel menu**: il responsabile ha messo da parte l'online, mai provato fra due case.

- Il menu torna a quattro carte, Gioca, Mazzi, Opzioni ed Esci, grandi come prima.
- Il lavoro fatto resta nel gioco, spento, e i controlli automatici continuano a provarlo: si riaccende da un solo punto.

**Il riquadro della richiesta non copre più le carte**, in basso a destra, nemmeno con un testo lungo.

- Se il testo non ci sta si accorcia la descrizione della carta, con i puntini. La domanda e gli avvisi su che cosa premere restano interi; il testo completo compare fermandosi con il mouse sul riquadro.
- L'ultima riga dei testi lunghi non esce più dal bordo.
- Via le note tecniche di Forge, come «[Cambio di zona: …]» e «Parent Targeted: […]».

## 0.7.0-alpha.54 — 23/12/2026

**Le contromagie ora si possono usare**, e altri difetti trovati facendo giocare al computer decine di partite con mazzi sempre diversi.

- **Contromagie e copie** (Issue #139): Forge chiedeva di scegliere una magia sulla pila, ma cliccarla non faceva niente. Restava solo «Annulla». Ora gli oggetti che puoi scegliere hanno il bordo rosa e si cliccano; mentre scegli se ne vedono fino a 10.
- **La vita non resta più rossa** dopo un danno (Issue #143, dalla 0.7.0-alpha.52): se il lampo finiva proprio mentre il tavolo si disegnava, il numero restava rosso finché non cambiava altro.
- **Frasi sistemate** (Issue #142): «Seleziona le creature da bloccareSycorax» è «Scegli le creature che bloccano Sycorax»; «Scegl;i una carta da il tuo grimorio» è «Scegli una carta dal tuo grimorio»; alcune domande in inglese ora sono in italiano. Gli avvisi su più righe non perdono più l'ultima, e i voti si leggono: «Planeswalk 2 (Giocatore, IA)». I testi delle carte restano in inglese.
- **Un errore a fine partita** (Issue #111): il ponte e Forge potevano aggiornare il gioco nello stesso istante, da due parti. Mentre si gioca non si vedeva, ma ogni tanto faceva fallire i controlli automatici.
- Per chi sviluppa: `strumenti/caccia-bug.py` fa giocare molte partite, anche con un pilota che sceglie a caso, e riassume cosa guardare.

**Altre frasi di Forge sistemate**, viste in un secondo giro di partite automatiche.

- «Seleziona una carta Zombie da scarificare (1 rimasta/e)» è «Scegli Zombie da sacrificare (da scegliere ancora: 1)»; «Cerchi il tuo grimorio?» è «Vuoi cercare nel tuo grimorio?»; «Scegli quale bloccante attaccare» è «Scegli chi attaccare».
- L'avviso con la pila scelta dall'avversario (Fact or Fiction, Steam Augury) mette le carte in fila e non perde più le ultime.

**Si gioca online con gli amici**: chi ospita manda un invito, gli altri lo incollano ed entrano (Issue #138, mockup approvato dal responsabile).

- Nel menu c'è una quinta carta, «Online», con «Ospita» ed «Entra».
- **Ospita**: scegli il mazzo e quanti avversari, ogni posto è per un amico o per l'IA. «Copia» prende l'invito da mandare; quando tutti sono pronti si preme «Inizia la partita».
- **Entra**: incolli l'invito, scegli uno dei tuoi mazzi e premi «Ci sono».
- Tutti devono avere la stessa versione del gioco. La prima volta che si ospita, Windows chiede se il gioco può usare la rete: bisogna premere «Consenti».
- Il gioco chiede da solo al router di far passare gli amici e richiude quando il tavolo si chiude. Se il router non lo permette, serve un programma come Tailscale: la schermata avvisa.
- Tutto quello che passa fra i due PC è cifrato con una chiave che sta nell'invito, nuova a ogni tavolo. L'invito contiene l'indirizzo internet di chi ospita: va mandato solo a chi si conosce, e non finisce mai nei registri.
- Se chi ospita esce, la partita finisce per tutti. Un amico che si scollega perde e per ora non può rientrare.
- **Corretto un blocco raro**: finendo di pagare una magia la partita poteva fermarsi per sempre, perché due parti del programma aggiornavano il gioco insieme.

## 0.7.0-alpha.53 — 23/12/2026

**Mentre l'IA pensa, il gioco che si disegna passa avanti**, per i PC con pochi core.

- Regole e IA lavorano un gradino sotto il gioco. Su Windows il compilatore interno di Java si prendeva da solo la priorità più alta: ora no.
- Nello zip Java usa al massimo 1,2 GB invece di 3: su un PC da 4 GB lascia posto al gioco e a Windows.
- **Il registro della partita dice quanto è fluido il gioco**: quanto costa aggiornare il tavolo, quanti scatti si vedono, quanto processore usa Java e su che PC. Così si capisce se un PC lento lo è per l'IA o per il disegno. Il `LEGGIMI.txt` lo dice a chi prova il gioco.
- Il registro controlla di nuovo il tavolo: nelle 0.7.0-alpha.51 e alpha.52, giocando da soli, saltava sempre il confronto fra ciò che mostra il tavolo e ciò che sa Forge.

## 0.7.0-alpha.52 — 23/12/2026

**Il tavolo pesa meno sui PC deboli, con la stessa grafica**, dopo la prova del responsabile sul portatile.

- **Si rifà solo ciò che cambia.** Prima a ogni mossa il tavolo si buttava via e si rifaceva tutto, anche se era cambiata una carta sola. Ora le carte, le pile e i ritratti uguali a prima restano dove sono. Aggiornare il tavolo costa dal 35 al 50% di tempo in meno a 2 giocatori e dal 40 al 65% in meno a 4.
- **Il piano in prospettiva, la parte più pesante per la scheda video, si ridipinge circa il 40% di volte in meno**: solo se ci è cambiato qualcosa sopra, non quando cambia la mano o vola una carta.
- **La grafica è identica**: le schermate di due partite vere, a 2 e a 4 giocatori, hanno zero pixel diversi dalla versione di prima. Unica differenza: il cartellino rosso dei danni ora finisce sempre di pulsare, prima poteva fermarsi a metà.
- Le partite di prova confrontano spesso il tavolo con uno rifatto da capo: se un pezzo resta indietro, la prova fallisce.

Numeri misurati nel cloud (4 core, partite registrate con seme 7, vecchia e nuova versione alternate). Sul portatile non è ancora misurato.

## 0.7.0-alpha.51 — 23/12/2026

**Più persone nella stessa partita, in locale**: il primo pezzo dell'online (Fase 9, Issue #132). Chi gioca da `GIOCA.bat` o dallo zip non vede niente di nuovo: per ora è solo la parte invisibile, provata dalla CI.

- Il ponte può aspettare da 2 a 4 persone (`--umani 2`), anche insieme alle IA. Ognuna ha il suo posto: riceve solo i suoi messaggi e comanda solo il suo giocatore. Chi arriva quando i posti sono finiti resta fuori.
- Chi abbandona o si scollega perde subito, e gli altri continuano. Prima Forge avrebbe aspettato per sempre la sua risposta.
- **Chiuse quattro fughe di informazioni.** Il ponte mandava al client, senza mostrarlo, che carta fosse una creatura a faccia in giù dell'avversario; quale carta fosse nascosta sotto certi effetti (per esempio Spinerock Knoll); se l'avversario avesse qualcosa da giocare in quel momento; quali carte potesse giocare fuori dalla mano. Contro l'IA non cambia niente, fra amici sarebbe stato barare.
- Di una creatura a faccia in giù dell'avversario ora arriva solo la 2/2 coperta, con i suoi segnalini.
- **I numeri delle carte sono diversi per ogni persona.** Quelli di Forge seguono la lista del mazzo: con un precostruito, un client truccato avrebbe letto la mano dell'altro e la prossima carta del grimorio.
- Corretto: mentre si bloccava, il messaggio che spiega perché Forge rifiuta un blocco non compariva.
- Prove nuove: una spia legge ogni messaggio mandato a ciascuno e cerca le carte segrete dell'altro; due client veri giocano l'uno contro l'altro nella CI.

## 0.7.0-alpha.50 — 23/12/2026

**Lo zip per Windows si estrae in circa un terzo del tempo.**

- I file nello zip passano da 7.214 a 1.289: Windows perde tempo su ogni file, non sui MB. Misurato su una macchina Windows con 2 core: da 17,5-19,9 secondi a 6,2-8,8.
- Tolti i dati di Forge delle modalità che il gioco non ha (Quest, Rogue, Puzzle, Draft) e i formati fuori uso. I 184 mazzi Commander precostruiti restano tutti.
- Le 864 pedine stanno in un solo file, come già le carte.
- La CI si ferma se i file tornano a crescere.

## 0.7.0-alpha.48 — 23/12/2026

**Gli zip per chi prova il gioco scadono**, chiesto dal responsabile per non lasciare in giro troppe versioni.

- Ogni zip funziona per **7 giorni** da quando è preparato, compreso l'ultimo giorno. Poi all'apertura c'è scritto «Questa versione è scaduta. Chiedi a Dani quella nuova. I tuoi mazzi restano». La data è scritta nel `LEGGIMI.txt`.
- **Un orologio sbagliato non chiude fuori nessuno**: il gioco chiede la data a internet, allo stesso sito delle illustrazioni. Senza internet usa quella del PC, e se risulta scaduto dice come rimediare.
- Si controlla solo all'apertura: una partita in corso non si interrompe mai.
- Lanciando a mano la CI «Pacchetto» si può scegliere un'altra durata, da 1 a 60 giorni.
- Dal progetto (`GIOCA.bat`) non scade niente. Gli zip fino alla 0.7.0-alpha.47 non scadono: chi li ha deve cancellarli.
- Corretto: attraverso il cartello d'avvio si leggeva «In attesa della partita».

## 0.7.0-alpha.47 — 23/12/2026

**Editor dei mazzi nello stile del tavolo 3D e via il legno rimasto**, blocco 4 e ultimo della Issue #124 (mockup approvato dal responsabile, `docs/mockup/menu.dc.html`).

- **Carte più grandi** nel catalogo, sette per riga. Il disco sulla carta dice quante copie ci sono già nel mazzo.
- **La curva di mana è anche il filtro per costo**: si preme una barra e il catalogo mostra solo quel costo.
- A destra il comandante in cornice d'oro e la lista del mazzo. Il numero di copie si vede solo se sono più d'una, la versione della carta solo con il mouse sulla riga.
- **Un disco dice quante carte ci sono su 100**: verde quando il mazzo è pronto, arancio finché manca qualcosa. L'avviso scritto compare solo per i problemi che non si vedono già, per esempio una carta fuori dai colori del comandante.
- «Salva» si accende solo se c'è qualcosa da salvare, «Annulla modifiche» compare solo se c'è qualcosa da annullare.
- I comandi del mouse sono dietro «?». Le finestre (uscire senza salvare, nome già usato, lista incollata, versioni) hanno tutte la stessa forma; Esc chiude la finestra, non l'editor.
- Passando alla scelta del comandante i filtri si azzerano: prima, con «Istantanei» acceso, non si trovava nessuno. «+» su una riga aggiunge sempre una copia, anche mentre si sceglie il comandante.
- **Via il legno**: tolti `ui.gd`, `casa.gd`, le trame, il loro credito e i colori che nessuna schermata usava più. Menu di pausa e cartello d'avvio del pacchetto usano gli stessi pezzi delle altre schermate; il cartello d'avvio non parla più di «motore delle regole».
- Corretto: ogni carta senza costo disegnata con la nostra cornice (le terre) lasciava in memoria un pezzetto mai liberato.

## 0.7.0-alpha.46 — 23/12/2026

**Correzioni dalla prova del responsabile sul portatile** (partita a 2, schermo 1366×768, Issue #114).

- **Le carte non sono più sgranate.** Le immagini erano rimpicciolite senza copie intermedie e perdevano righe a caso: succedeva su ogni schermo, di più su quelli piccoli. Ora sono nitide in mano, nella mano iniziale, sul tavolo, in «Nuova partita» e in «Mazzi». Su uno schermo piccolo anche le scritte in fondo al tavolo sono più pulite.
- **Il gioco non lavora più quando è tutto fermo.** Prima il tavolo si ridisegnava di continuo, adesso solo quando cambia qualcosa. Durante le frecce di combattimento si ridisegnano le frecce, non il tavolo.
- **I pulsanti dicono l'azione**, al posto di «Passa»: «Attacca», «Blocca», «Risolvi» (sotto, la carta in cima alla pila), «Vai all'attacco», «Vai ai blocchi», «Vai ai danni», «Fine turno», «Avanti». Con «Fine turno» sparisce «Concludi il turno», che direbbe la stessa cosa.
- **Dire no a un effetto facoltativo** non è più «Annulla»: «Non scartare», «Non sacrificare», «Non esiliare», negli altri casi «Salta». Se invece la scelta è un costo della magia che stai lanciando, «Annulla il lancio».
- **Le carte che puoi giocare** hanno un contorno giallo acceso, spesso il doppio e staccato dalla carta: d'ottone si perdeva su quelle rosse e dorate.
- **La mano degli avversari** si vede: carte coperte accanto al ritratto. Le carte che pescano e giocano volano da lì.
- **Blocco rifiutato spiegato in italiano**: «Una creatura sola non può bloccare Kozilek…: aggiungine un'altra o togli il blocco», in un riquadro più grande al centro del tavolo che non copre le carte.
- **Testi**: «1 danno» (era «1 danni»), «IA comincia» (era «sta andando per primo»), «Scegli 1 carta da scartare» (era «Seleziona altre1 card»), «Sacrifica 2 permanenti», spiegazioni più corte. Via «Collegato al ponte» e «Giro 0 · turno di ?».
## 0.7.0-alpha.45 — 23/12/2026

**«Mazzi» nello stile del tavolo 3D**, blocco 3 della Issue #124 (mockup approvato dal responsabile, `docs/mockup/menu.dc.html`).

- **Ogni mazzo è una pila di carte** con il comandante intero sopra, il nome e i colori sotto. Quello scelto ha la cornice d'oro.
- **Un disco arancio solo quando qualcosa non va**: il numero di carte se non sono 100, «!» se il problema è un altro. A destra c'è scritto quale.
- A destra il mazzo scelto: comandante, colori, curva di mana con i numeri, quante carte per tipo. «Gioca» è il pulsante arancione, sotto Modifica, Duplica ed Elimina.
- «Nuovo mazzo» e «Copia un precostruito» sono il primo posto della griglia, tratteggiato. L'elenco dei precostruiti è lo stesso di «Nuova partita», con miniature e colori.
- «Elimina» chiede conferma nella finestra del gioco, non più in quella grigia di sistema.
- Via i messaggi «Salvato» ed «Eliminato»: si vede già dall'elenco. Restano solo gli avvisi di qualcosa che non va.
- Corretto (dalla alpha.42): dopo il clic la carta «Gioca» restava disegnata sopra «Nuova partita».
- Corretto: un clic su «+» o «−» poteva andare perso se in quell'istante arrivava il controllo del mazzo e la lista si ridisegnava. Ora la schermata aspetta che il mouse sia rilasciato.
- La CI apre «Copia un precostruito», cerca un mazzo e lo sceglie con il mouse vero.

## 0.7.0-alpha.44 — 23/12/2026

**«Nuova partita» nello stile del tavolo 3D**, blocco 2 della Issue #124 (mockup approvato dal responsabile, `docs/mockup/menu.dc.html`).

- **Una riga uguale per ogni giocatore**, tu e le IA, con l'illustrazione del comandante, il nome del mazzo e i colori. Prima con un avversario la schermata era fatta in un modo e con due o tre in un altro.
- **Il colore dice per chi scegli**: la riga accesa e il bordo dell'elenco hanno il colore che quel giocatore avrà al tavolo (tu verde, poi blu, crema e rosso).
- Per un'IA l'elenco non mostra i tuoi mazzi, che non può giocare. Un tuo mazzo non pronto dice che cosa manca («Mancano 3 carte»).
- «Inizia la partita» resta spento finché manca una scelta. Esc torna al menu.
- Meno scritte: via set, numero di carte, vita iniziale e spiegazioni.
- La CI preme con il mouse vero «Scegli» di IA 1 e una riga dell'elenco, e controlla che il mazzo vada a quel giocatore.

## 0.7.0-alpha.42 — 23/12/2026

**Il menu nello stile del tavolo 3D**, blocco 1 della Issue #124 (mockup approvato dal responsabile, `docs/mockup/menu.dc.html`).

- **Quattro carte**: Gioca, Mazzi, Opzioni, Esci. Sotto il mouse la carta «semi-tappa» (si inclina di 15 gradi e il bordo diventa d'oro), al clic si tappa del tutto e si apre la schermata. Con le animazioni spente si apre subito.
- **Niente tavolo e niente legno** nello sfondo: solo la luce calda della stanza.
- **Meno scritte** (regola del responsabile, «LESS IS MORE»): via le descrizioni e i tasti sulle carte, il risultato dell'ultima partita e «Cambia qualcosa». In basso a sinistra restano il mazzo e «Ultima partita», a destra «Gioca di nuovo». I tasti funzionano ancora: Invio, M, I, R, Esc.
- **Opzioni** (prima «Impostazioni»): le scelte si vedono tutte insieme e si preme quella che si vuole, invece di girarle una alla volta. «Priorità» si chiama «Passa da solo», con «Sì» e «No».
- **Riconoscimenti** in alto a destra, nella stessa finestra delle Opzioni; i crediti dovuti sono gli stessi di prima.
- Avvisi senza parole tecniche: «Il gioco non risponde: chiudilo e riaprilo.» Mentre la partita si prepara c'è solo un riquadro al centro.
- La CI preme «Gioca» con il mouse vero e controlla che la carta si inclini senza spostare la zona che sente il clic.
- «Nuova partita», mazzi ed editor hanno ancora il legno: cambiano nei prossimi blocchi.

## 0.7.0-alpha.40 — 22/12/2026

**Il tavolo 3D è l'unico tavolo**, blocco 5b della Issue #114: il tavolo classico, con legno, jeans, foglietti e nastro, non c'è più.

- Via l'interruttore «Tavolo 3D (in prova)» dalle Impostazioni e l'opzione `--tavolo` da riga di comando: ogni partita, a 2, 3 e 4 giocatori o da spettatore, si gioca sul tavolo 3D.
- **Tolte più di mille righe** di codice del tavolo classico, con i suoi colori, i caratteri Source Sans 3 e Kalam e la trama della carta. I caratteri del gioco sono Alegreya e Alegreya Sans, anche nei menu.
- **Menu, «Nuova partita» e mazzi hanno ancora il legno**: cambiano stile dopo, con un loro mockup.
- Piccole correzioni: scritte centrate nelle etichette delle carte (forza, «×N», «attacca», «bloccata»), a due giocatori le frecce delle creature non bloccate vanno dritte e non tagliano lo scudo, «Menu» non tocca più il ritratto, la finestra per dividere il danno è alta quanto le righe, i tre pulsanti del menu di pausa non si toccano, il nome della carta non esce dal riquadro «ti ha preso di mira», in «Nuova partita» la carta del comandante non copre più «L'avversario (IA)».
- Registro di avvio del ponte (`ponte-avvio.log`): la riga con data e versione è sempre la prima, anche se l'IA scrive nello stesso momento. Una prova automatica ogni tanto falliva per questo.
- La CI gioca tutte le partite sul tavolo 3D: i due passi in più «sul tavolo 3D» si sono uniti a quelli Commander a 2 e a 4, che ora fanno anche i loro controlli (clic, ingrandimento, nitidezza).

## 0.7.0-alpha.39 — 22/12/2026

**Il tavolo 3D non è più sfocato**, a nessuna risoluzione (segnalazione del responsabile, schermo QHD, Issue #114).

- **Causa**: nomi, forza e numeri delle carte in campo erano disegnati piccoli e poi ingranditi. In una finestra QHD l'ingrandimento era quasi del doppio, e più lo schermo era grande più si vedeva. Ora si disegnano alla taglia a cui si vedono.
- Nelle finestre piccole e in Full HD il tavolo è disegnato con più pixel di prima, così restano leggibili anche le carte lontane. Oltre il 4K la nitidezza continua a salire, fino all'8K.
- La prova automatica del tavolo 3D controlla la nitidezza da 1440×900 all'8K: se torna sfocato, la CI diventa rossa.

## 0.7.0-alpha.38 — 19/12/2026

**Tavolo 3D in prova, blocco 5a della Issue #114**: le finestre sopra il tavolo nello stile del mockup. Via jeans, cuciture, foglietti di carta ed evidenziatore giallo anche qui.

- **Finestre di scelta** (modalità, carte da cercare, numero, X da pagare, ordine, carte rivelate, carte da mettere in fondo, divisione del danno o del mana, domande sì/no, chi inizia, mano iniziale): pannello scuro con il filo d'ottone, titolo d'ottone, testi color crema. Il pulsante da premere è **arancione come «Passa»**, gli altri sono scuri con il filo d'ottone. Le voci da scegliere sono righe scure; quella scelta ha il contorno **rosa**, come le scelte sul tavolo (anche le carte scelte nelle finestre). I campi da scrivere sono scuri con il bordo d'ottone.
- **Cronistoria grande**, **riquadro «ti ha preso di mira»**, **avviso «Adesso non farà nulla»**, **fila degli attaccanti** e l'avviso del combattimento saltato: pannelli scuri; dentro, il testo della carta su un riquadro più chiaro. Nella cronistoria i nomi hanno il colore del posto, come nelle «Ultime azioni», e i giri sono in Alegreya d'ottone. Le carte piccole in questi riquadri sono come quelle del tavolo.
- **Fine partita**: «Vince …» in Alegreya d'ottone su un pannello scuro, «Torna al menu» arancione.
- Suggerimenti (il testo che compare tenendo il mouse fermo) scuri, come i pannelli.
- La foto della CI scatta anche il primo blocco («frecce-blocco»), per vedere lo scontro con lo scudo.
- Spento l'interruttore, il gioco resta quello di sempre.

## 0.7.0-alpha.37 — 19/12/2026

**Tavolo 3D in prova, blocco 4 della Issue #114**: il combattimento come nel mockup.

- **Frecce di luce**: un fascio con l'alone, il bordo scuro che lo stacca dal tavolo, il colore che si accende verso la punta affilata e le scie chiare che corrono verso il bersaglio (ferme con le animazioni spente). Arancio per l'attacco.
- **Blocco = scontro**: la freccia arancio dell'attaccante e quella rossa del bloccante si incontrano a metà strada, dove c'è uno **scudo** d'ottone con un'esplosione a stella dietro. La carta bloccata e chi la blocca hanno il contorno rosso.
- **Frecce che non si incrociano**: ogni attaccante libera arriva su un punto diverso del bordo del riquadro attaccato, in un ordine scelto perché le frecce non si taglino; a 3 e 4 giocatori anche le creature si mettono in fila nell'ordine giusto (prima le libere, poi le bloccate nello stesso ordine dei loro bloccanti).
- **Il giocatore attaccato** ha il riquadro tratteggiato arancio, con la luce.
- Le frecce stanno sul tavolo: passano sotto la pila, i ritratti e i pannelli invece di tagliarne le scritte.
- **Etichette** sotto le creature che attaccano, come nel mockup: «attacca», poi «passa» (non bloccata) o «bloccata» in rosso. Se sotto la carta c'è un'altra carta (creature impilate) l'etichetta non c'è: basta la freccia.
- **Riassunto del combattimento** come titolo del riquadro in basso a destra: «Attacchi Drago con 4 creature» e «7 danni se non blocca nessuno», «Ti attacca con 3 creature» e «5 danni se non blocchi», poi dopo i blocchi «Ne passano 2: 4 danni».
- Il segno del danno in arrivo («→ −5») sta sull'anello del ritratto, accanto al disco della vita, scuro con la scritta arancio: sopra l'anello copriva il nome dell'avversario di fronte.
- Spento l'interruttore, il gioco resta quello di sempre.

## 0.7.0-alpha.36 — 19/12/2026

**Tavolo 3D in prova, blocco 3b della Issue #114**: le carte sul tavolo e in mano come nel mockup.

- **Carte sul tavolo**: bordo del colore della carta (le terre base del colore del loro mana), l'illustrazione che le riempie (finché non arriva, il colore pieno), il nome su una fascia scura in alto (una o due righe), forza/costituzione su un'etichetta chiara in basso a destra e, per un mucchio di carte uguali, «×N» su un'etichetta d'ottone in basso a sinistra. Costo, tipo e illustratore non ci sono più: a quella misura non si leggevano, e l'ingrandimento li mostra. Una carta tappata è girata e ha bordo e fascia più scuri; l'illustrazione non si scurisce mai (regola di Scryfall).
- **Segni puliti** al posto di quelli fatti a mano: contorno d'ottone con un poco di luce per una carta che puoi giocare, rosa per una scelta valida (più acceso quando è scelta), arancio per una creatura che attacca.
- **Grimorio e cimitero** come nel mockup: pile marroni con il bordo d'ottone, il numero grande e il nome sotto. Passando sopra il cimitero si vede in grande l'ultima carta, con un clic si apre la fila di tutte (ora in un pannello scuro).
- **Esilio nel cartellino** del giocatore, come nel mockup («Mano 4 · Esilio 2»; per te solo quando c'è qualcosa): se c'è qualcosa la scritta è d'ottone e con un clic si apre la fila delle carte esiliate.
- **Zona di comando**: «COMANDANTE» in alto, la carta piccola del comandante (o «Nome in campo») e la tassa sotto, come nel mockup.
- **Mano a ventaglio**: carte intere di 124×172 un poco girate, che escono dal bordo basso dello schermo; passando sopra una carta si alza, si raddrizza e si ingrandisce, e a lato compare in grande. Le carte che puoi giocare hanno il contorno d'ottone.
- Le carte che volano sul tavolo (la carta giocata da un avversario mostrata al centro, quelle che vanno al cimitero) sono carte intere come in mano; i dorsi sono marroni con il bordo d'ottone, come il grimorio.
- Corretto anche nel tavolo classico: un avviso lungo nelle «Ultime azioni» usciva dal pannello invece di finire con i puntini.
- Spento l'interruttore, il gioco resta quello di sempre.

## 0.7.0-alpha.35 — 19/12/2026

**Tavolo 3D in prova, blocco 3a della Issue #114**: quello che sta sopra il tavolo diventa identico al mockup. Il responsabile ha deciso che la grafica nuova è quella del mockup e che lo stile «Tavolo di casa» si abbandona.

- **Caratteri del mockup**: Alegreya per nomi, titoli, numeri e «Passa», Alegreya Sans per tutti i testi (licenza OFL, in `client/caratteri`). Con il tavolo 3D acceso valgono per tutta la finestra.
- **Ritratti** con le misure del mockup: un anello con l'illustrazione del comandante (o le iniziali su un fondo del colore del posto), il disco della vita sull'angolo e un cartellino scuro con nome, comandante e tassa, carte in mano ed esilio e i danni da comandante ricevuti («12 danni da comandante (Lathliss)»). Di turno l'anello prende il colore del posto, con la luce; rosa quando lo puoi scegliere. Avversari a sinistra e a destra in alto, quello di fronte più piccolo sul bordo alto, tu in basso a sinistra in grande.
- **Pila in orizzontale** al centro del tavolo, solo quando c'è qualcosa: «Pila» a sinistra, chi risponde a chi a destra, gli oggetti affiancati con la carta in piccolo, l'ordine («1 · in cima»), il nome e cosa fa; quello in cima ha il bordo d'ottone.
- **In basso a destra**, in colonna come nel mockup: la richiesta di Forge in un riquadro scuro con il titolo centrato (arancione con la luce durante il combattimento), il giro con la fase («Giro 9 · tocca a te», «Principale 1»), il pulsante arancione **Passa** con sotto cosa succede («lascia risolvere …», «vai ai blocchi», «conferma l'attacco») e il pulsante secondario. Il grande è sempre quello che manda avanti, il piccolo sempre «Annulla»; arancione è quello consigliato.
- Sotto il ritratto a destra: «Tocca o passa sopra una carta del tavolo per vederla in grande».
- Al posto dei quattro pulsanti in alto a sinistra c'è solo **Menu**: apre il menu di pausa (come Esc), che ora ha anche i tre pulsanti di Animazioni, Suoni e Priorità. «Ultime azioni» è un pannello scuro, con i nomi nel colore del posto.
- Spento l'interruttore, il gioco resta quello di sempre (anche il menu di pausa e i caratteri).
- La prova automatica apre il menu di pausa anche con «Menu» e controlla che i tre pulsanti ci siano e funzionino.

## 0.7.0-alpha.34 — 19/12/2026

**Tavolo 3D in prova, blocco 2 della Issue #114**: riquadri, colori e luce del giocatore di turno come nel mockup approvato.

- Ogni posto al tavolo ha il suo colore: tu verde, l'avversario a sinistra blu, quello di fronte crema, quello a destra rosso. Il riquadro ha un bordo sottile di quel colore; quando è il turno di chi ci siede il bordo si accende, con un filo interno e una luce che sfuma verso il centro e appena fuori. La stessa luce compare attorno al suo ritratto.
- In ogni riquadro la stessa fila, delle stesse misure per tutti: la **cornice dorata del comandante** (con il comandante e la tassa; se è in campo resta il suo nome) e la **casella tratteggiata delle pile** con grimorio, cimitero ed esilio, sempre tutte e tre anche quando l'esilio è vuoto. Per gli avversari ai lati la casella sta verso il bordo del tavolo e la cornice verso il centro.
- Il tavolo 3D c'è anche **a due giocatori**: l'avversario di fronte in un riquadro largo, con creature grandi come nel tavolo classico; chi blocca va davanti all'attaccante.
- Spento l'interruttore, il gioco resta quello di sempre.
- La CI gioca anche una partita a 2 sul tavolo 3D. La prova di fine partita sulla cronistoria («nessuna riga del pilota») non sbaglia più nelle partite lunghe, quando le prime righe sono già uscite dalle 600 tenute.

## 0.7.0-alpha.33 — 19/12/2026

**Tavolo 3D in prova (blocco 1 della Issue #114)**, dal mockup approvato dal responsabile il 19/12/2026.

- Nelle Impostazioni c'è un interruttore nuovo, **Tavolo 3D (in prova)**, spento all'inizio. Acceso, il tavolo a 3 e 4 giocatori si vede in prospettiva: un tavolo di legno con il panno scuro e il filo d'ottone, inclinato come nel mockup, con gli avversari a sinistra, in alto e a destra e il tuo riquadro in basso. A 2 giocatori il tavolo resta quello di prima fino al prossimo blocco.
- Sul piano stanno i riquadri dei giocatori e le carte in campo, con le creature verso il centro e terre e artefatti verso il bordo. In ogni riquadro la stessa fila: zona di comando, grimorio, cimitero, esilio. Ritratti degli avversari, pila, richiesta di Forge, mano e pulsanti restano dritti sopra il tavolo.
- Clic, ingrandimento al passaggio del mouse, attacchi, blocchi, frecce e movimenti delle carte funzionano anche sulle carte del piano.
- Questo blocco porta solo il piano e la disposizione. Caselle di grimorio e cimitero uguali per tutti, riquadro dorato del comandante, bordo luminoso del giocatore di turno, ritratti con cornice, mano a ventaglio, «Passa» grande e frecce di luce arrivano nei blocchi seguenti.
- Spento l'interruttore (come lo trova il beta tester), il gioco è identico alla 0.7.0-alpha.32.
- La CI gioca una partita a 4 anche sul tavolo 3D e controlla che la prospettiva della telecamera sia uguale al calcolo dei clic e che il mouse vero sopra una carta del piano ne apra l'ingrandimento.

## 0.7.0-alpha.32 — 17/12/2026

**Menu di pausa con Esc**, chiesto dal responsabile.

- Durante la partita **Esc** apre al centro del tavolo un tappetino «Pausa» con tre voci: **Torna a giocare** (giallo, chiude il menu; anche Esc lo chiude), **Menu principale** e **Esci dal gioco**.
- **Menu principale** a partita in corso è la stessa resa del pulsante «Abbandona» (conta come sconfitta, lo dice sotto la voce): il ponte fa arrendere il giocatore, Forge chiude la partita e il registro, e il client torna al menu. Se la fine non arriva entro 5 secondi (per esempio se sei già fuori in una partita a 4 e le IA giocano ancora) il client torna al menu lo stesso. A partita finita torna al menu e basta.
- **Esci dal gioco** chiude il gioco. Il ponte vede il client scollegarsi, fa arrendere il giocatore e chiude il registro; nel pacchetto `GIOCA.exe` aspetta il registro e poi ferma il ponte, come quando si chiude la finestra.
- Esc fa una cosa sola alla volta: prima chiude la cronistoria grande, poi l'ingrandimento di una carta, e solo se non c'è niente da chiudere apre il menu. Nel menu principale, in «Nuova partita», nei mazzi e nell'editor Esc fa quello che faceva prima. Con il menu aperto barra spaziatrice e Invio non premono i pulsanti del tavolo.
- Il gioco non si ferma davvero: Forge e le IA vanno avanti mentre il menu è aperto (lo dice il menu). Una vera pausa di Forge non c'è.
- La prova della CI apre e chiude il menu con tasti e clic veri e controlla la precedenza della cronistoria.

## 0.7.0-alpha.31 — 17/12/2026

**Carte intere in mano anche al tavolo a 3 e 4 giocatori**, dalla prova del responsabile con lo zip alpha.30.

- Dalla 0.7.0-alpha.26 la tua mano mostra la carta intera di Scryfall, ma solo nella partita a due. Al tavolo a più giocatori la mano si disegna in un altro punto, che era rimasto alla cornice con il ritaglio. Ora usa la carta intera anche lì (o la cornice finché l'immagine non è sul PC, come a due).
- La prova automatica controlla alla fine di ogni partita, a 2 e a 4 giocatori, che le carte della tua mano siano carte intere.

## 0.7.0-alpha.30 — 17/12/2026

**Il pacchetto per Windows parte anche con il «Controllo intelligente delle app» di Windows 11 acceso**, dopo il blocco di `GIOCA.exe` sul PC del responsabile.

- Il «Controllo intelligente delle app» (Smart App Control) lascia partire solo programmi conosciuti da Microsoft o con una firma digitale valida. Nel pacchetto erano senza firma `GIOCA.exe` e i `java.exe`/`javaw.exe` del Java ridotto: anche sbloccando il gioco, Windows avrebbe bloccato subito dopo il motore delle regole. Forge originale passa perché parte da un Java installato e firmato.
- `GIOCA.exe` adesso è il programma ufficiale di Godot, firmato dai suoi autori, e il gioco sta accanto in `GIOCA.pck`, che Godot apre da solo. Il Java del pacchetto resta ridotto, ma con i programmi firmati di Temurin. Nessun programma da installare, nessuna impostazione di Windows da cambiare.
- Cosa cambia per chi gioca: l'icona di `GIOCA.exe` è quella di Godot; `GIOCA.pck` deve restare accanto a `GIOCA.exe`. Il titolo della finestra resta «FRG_ENHANCED».
- La prova su Windows nella CI controlla che ogni `.exe` e `.dll` del pacchetto abbia una firma valida. La macchina della CI non ha il Controllo intelligente acceso: la prova vera è sul PC del responsabile.
- Dettagli e motivi in `docs/PACCHETTO.md`, «Firma digitale».

## 0.7.0-alpha.29 — 16/12/2026

**«Concludi il turno» conclude il turno senza fermarsi di continuo**, chiesto dal responsabile.

- Forge, per sua impostazione predefinita, interrompe il passaggio fino a fine turno ogni volta che un avversario lancia una magia o ti attacca. A 4 giocatori le IA lanciano di continuo, e dopo «Concludi il turno» la partita si fermava di nuovo a ogni magia. Il ponte spegne queste due interruzioni: il passaggio arriva alla fine del turno in cui ti trovi.
- Si ferma ancora per le cose obbligatorie, che sono richieste a parte: i bloccanti quando ti attaccano, i bersagli, le scelte che le regole ti chiedono (scartare, sacrificare…). Le pause in cui potevi solo rispondere con istantanei o abilità vengono saltate: se vuoi rispondere, non premere «Concludi il turno» ma «OK».
- «Lascia risolvere» (OK) non cambia: passa una volta sola.
- Prova con la stessa partita (seme 7, 11 turni): nei turni dell'IA le fermate dopo «Concludi il turno» passano da 2 a 1 (quella in cui lo premi).

## 0.7.0-alpha.28 — 16/12/2026

**Correzioni dalla lettura del registro della partita alpha.27** (Issue #107). Il registro non aveva avvisi né errori.

- **Avviso «Adesso non farà nulla» più visibile.** Spinerock Knoll era stata attivata due volte senza i 7 danni a un avversario: l'avviso c'era solo nel foglietto a destra e non si notava. Adesso, mentre paghi un'abilità la cui condizione non è soddisfatta, compare anche al centro del tavolo il riquadro rosa (lo stesso di «ti ha preso di mira») con il testo dell'abilità, **«Lascia stare»** in giallo e «Paga lo stesso». Non blocca: puoi comunque pagare toccando le terre. Anche in basso a destra il pulsante giallo diventa «Lascia stare», e la barra spaziatrice/Invio premono quello.
- **«Stai guardando le carte nel tuo grimorio»** invece di «in grimorio di tu» (Chaos Warp). Il testo italiano di Forge dice «{zona} di {giocatore}» e quando la zona è tua mette «tu»: il ponte corregge il testo prima di mandarlo al client (`TestiItaliani.diTu`), anche per «Non ci sono carte nella tua mano». Per gli altri giocatori resta «in grimorio di IA 2». La cartella `forge/` non si tocca.
- Chaos Warp sulla propria Anger, rientrata subito: **non è un difetto**. Il registro mostra il mescolamento e poi la carta rivelata; Forge mescola davvero (`Collections.shuffle` con il generatore della partita) e il trucco che sistema il mazzo esiste solo per l'IA. Con circa 87 carte nel grimorio capita circa una volta su 87.

## 0.7.0-alpha.27 — 16/12/2026

**Scegliere la versione grafica delle carte** nell'editor dei mazzi, chiesto dal responsabile (mockup approvato il 16/12).

- Nella lista del mazzo ogni carta ha la **sigla del set** della versione in uso («C21 ▾»), anche i comandanti nel loro riquadro. Un clic apre la finestra **«Versione di …»**: tutte le stampe di quella carta che Forge conosce, dalla più recente, come carte intere di Scryfall, con nome del set, sigla, numero e anno. Si può cercare un set per nome o sigla. Un clic sceglie, «Usa questa versione» (o il doppio clic) la mette nel mazzo **per tutte le copie** di quella carta; Esc o «Annulla» chiudono senza cambiare niente.
- Le immagini si chiedono solo per le carte che si vedono nella finestra: Forge conosce centinaia di versioni delle terre base.
- La versione scelta si salva nel file del mazzo di Forge («Sol Ring|C21|[263]») e **in partita la carta ha quell'immagine**, sul tavolo, in mano e nello zoom.
- **«Copia lista» scrive anche la versione** («1 Sol Ring (C21) 263», con la sigla del set di Forge) e «Incolla lista» la rilegge, così copiando e incollando un mazzo le versioni restano le stesse.
- Si scelgono solo le versioni che Forge conosce (i suoi file delle edizioni), stampate su carta: niente stampe solo digitali né carte «Un-». Confronto con Scryfall fatto in CI il 16/12 su 10 carte (1.483 stampe): Forge ne conosce circa il 95%. Mancano soprattutto le versioni foil con la stella («★», per esempio Warhammer 40,000), le stampe uscite dopo la versione di Forge che usiamo (Secret Lair di dicembre 2026) e alcune vecchie europee (Foreign Black Border, Summer Magic, Salvat).
- Lo zoom dell'editor non ha il pulsante «Cambia versione» del mockup: lo zoom si apre tenendo premuto e si chiude lasciando il tasto, quindi un pulsante lì non si potrebbe premere. La finestra si apre dalla sigla del set.
- **Protocollo**: dal client `versioniCarta` (risposta `versioni`); le carte del mazzo hanno anche `numero` (numero da collezione) e `versioni` (quante ne conosce Forge), e il client manda `numero` con `set` quando salva.

## 0.7.0-alpha.26 — 16/12/2026

**Carte intere e carte scaricate in sottofondo**, chieste dal responsabile («facciamo proprio come Arena»).

- **Carta intera** (l'immagine «normal» di Scryfall, in inglese) nella tua mano, nello zoom e nel catalogo e nello zoom dell'editor dei mazzi. **Sul tavolo resta la nostra cornice con l'illustrazione**: a 96 pixel il testo di una carta intera non si legge. Finché la carta intera non è sul PC, o senza rete, si vede la cornice di prima. Nello zoom di una carta in gioco, sopra la carta stampata, solo quello che la partita ha cambiato: forza e costituzione di adesso in un bollino sull'angolo e, sotto la carta, le parole chiave date da altre carte. L'immagine non si scurisce mai (regola di Scryfall), quindi in mano una carta che ora non puoi scegliere non ha il velo: si riconoscono quelle che puoi scegliere dall'evidenziatore.
- **Zoom più grande**, scelto dal responsabile guardando le foto: 300×419 invece di 250×350 (le proporzioni di una carta vera), così il testo della carta intera si legge bene. Vale anche per lo zoom con la nostra cornice.
- **Scaricamento in sottofondo**: quando si apre il gioco si preparano le carte di tutti i tuoi mazzi, e a inizio partita quelle dei mazzi delle IA (un elenco unico in ordine di nome, senza dire di chi è ogni carta: da rivedere per l'online). Le carte che servono subito passano sempre davanti. Per le carte in sottofondo si chiede a Scryfall l'indirizzo delle immagini di 75 carte alla volta (`/cards/collection`, 2 richieste al secondo) e le immagini si prendono dal loro server di immagini, che non ha limiti: 100 carte costano 2 richieste all'API invece di 200. In sottofondo le immagini vanno solo sul disco, non in memoria.
- **Impostazioni → Carte → «Scarica tutte»**: tutte le circa 33.000 carte del catalogo di Forge (ritaglio e carta intera), con il peso stimato scritto prima (circa 6 GB) e poi quanto ne manca e quanto è stato scaricato. Resta acceso anche dopo aver chiuso il gioco, finché non si preme «Ferma»; le carte già sul PC si saltano.
- **Protocollo**: dal client `precaricaMazzi` e `tutteLeCarte` (risposte con lo stesso nome); dal ponte `precaricaAvversari` a inizio partita Commander.

## 0.7.0-alpha.25 — 16/12/2026

**Paternità del client Godot**, chiesta dal responsabile dopo aver reso pubblico il repository (per i minuti della CI).

- **Due licenze** (`LICENZE.md`): il client Godot (`client/`) è di Daniele Diciolla, **tutti i diritti riservati** (`client/LICENZA.md`): si gioca col pacchetto ricevuto e si legge il codice, ma non si copia, modifica o ridistribuisce senza permesso. Il ponte Java, il protocollo, gli strumenti e i documenti restano **GPL-3.0**, come Forge (il ponte vive dentro Forge). Si può perché il client è un programma separato che parla col ponte solo con messaggi WebSocket. Le versioni fino alla 0.7.0-alpha.24 compresa restano GPL-3.0 per chi le ha.
- Il testo della GPL-3.0 passa da `LICENSE` a `COPYING`; `LICENSE` ora riassume le due licenze.
- **Il nome dell'autore nel gioco**: «Client di Daniele Diciolla» sotto il titolo del menu, la riga in basso con il copyright, e **«Riconoscimenti»** (in basso a destra o tasto R) con l'autore del client e i crediti dovuti: Forge (GPL-3.0, con il link al codice del ponte), Scryfall e Wizards of the Coast, suoni Kenney, trame ambientCG e Poly Haven, caratteri, Godot. La CI controlla che ci siano tutti e ne fa la foto.
- **Pacchetto**: `GIOCA.exe` porta nelle proprietà del file «© 2026 Daniele Diciolla, tutti i diritti riservati»; `LEGGIMI.txt` e `gioco\LICENZE\LICENZE.txt` spiegano quale parte ha quale licenza, con la licenza del client in `GIOCA-LICENZA.md`.
- **Il pck non si cifra**, e `docs/PACCHETTO.md` dice perché: con i modelli ufficiali di Godot non si può, la chiave finirebbe comunque dentro `GIOCA.exe`, e con il repository pubblico il codice del client è già leggibile su GitHub.

## 0.7.0-alpha.24 — 16/12/2026

**Copiare e incollare la lista di un mazzo** (Issue #97), chiesto dal responsabile prima di dare il gioco al beta tester.

- **«Copia lista»** nell'editor mette il mazzo negli appunti di Windows come testo, una carta per riga («1 Sol Ring»), con **il comandante sempre per primo**. Si incolla in Moxfield, Archidekt, Forge o di nuovo nel gioco.
- **«Incolla lista»** legge una lista dagli appunti e la mette nell'editor; poi si controlla e si salva (incollare non salva niente, «Annulla modifiche» torna indietro). Le righe si leggono con il lettore di liste dell'importazione di Forge (`DeckRecognizer`), che capisce anche «1x Sol Ring» e «1 Sol Ring (C21) 263».
- **Regola: la prima carta della lista è il comandante**, scritta accanto ai pulsanti e nel `LEGGIMI.txt` del pacchetto. Se la lista ha una sezione «Commander» (Moxfield e Archidekt spesso la mettono, anche in fondo) vale quella; se la prima carta non può essere un comandante e l'ultima sì, il comandante è l'ultima e una finestra lo dice.
- **Nessuna carta sparisce in silenzio**: le righe che Forge non riconosce e le carte della riserva («Sideboard», «Maybeboard»…) si elencano per nome in una finestra.
- Protocollo: nuovo messaggio `importaLista` → `mazzoImportato` (`protocol/README.md`).
- Il pilota della CI prova tutto con clic veri sui pulsanti: copia (comandante in prima riga), una lista in stile Moxfield con sezione «Commander» in fondo, riserva e carta inventata, e il giro completo copia → incolla.

## 0.7.0-alpha.23 — 16/12/2026

**Pacchetto «clicchi e giochi» per Windows** (Issue #95), chiesto dal responsabile per dare il gioco a un amico beta tester (`docs/PACCHETTO.md`).

- **Uno zip, niente da installare.** Dentro: `GIOCA.exe` (il client esportato per Windows), un Java 17 ridotto (con le librerie di Visual C++ che gli servono), il ponte con Forge e i dati delle carte, `LEGGIMI.txt`, `IDEE.txt` e la cartella `registri`. Circa 125 MB da scaricare, 260 MB estratto, 7.000 file.
- **`GIOCA.exe` avvia da solo il motore delle regole** (il ponte, con `javaw.exe`, senza finestre nere) e lo chiude quando chiudi il gioco; se c'è una partita in corso il ponte prima abbandona e chiude il registro. Mentre Forge carica le carte un cartello al centro dice «Preparo il tavolo…» con i secondi. Se manca qualcosa (per esempio `GIOCA.exe` aperto da dentro lo zip) o il motore si chiude, il cartello dice che cosa fare e quale file mandare. Sul PC di sviluppo, con `GIOCA.bat`, non cambia niente: il client lo fa solo nel gioco esportato come pacchetto.
- **Registri automatici accanto al gioco.** Ogni partita lascia il suo registro in `registri\` come sul PC di sviluppo; la console del ponte, che senza finestra non si vedrebbe, va in `registri\ponte-avvio.log` (nuova opzione del ponte `-Dfrg.console`), con l'apertura precedente in `ponte-avvio-precedente.log`.
- **`IDEE.txt`**, un modulo semplice da compilare con il Blocco note per idee e problemi; **`LEGGIMI.txt`** spiega come si gioca, l'avviso di Windows al primo avvio, che cosa mandare quando qualcosa va storto e dove restano mazzi e impostazioni.
- **Dati di Forge alleggeriti senza indovinare**: due partite di prova seguite file per file mostrano che Forge non apre mai le modalità Avventura e Conquista, i mondi di Quest, la musica, la grafica di Forge e le lingue diverse da italiano e inglese; si tolgono (da 481 a 75 MB). Le 34.000 carte stanno in un solo `cardsfolder.zip`, come nelle versioni ufficiali di Forge, così «Estrai tutto…» di Windows ci mette secondi e non minuti.
- **I suoni si sentono anche nel gioco esportato.** Il client leggeva il file `.ogg` originale, che l'esportazione di Godot non mette in `GIOCA.exe` (ci mette solo la versione importata): sul Windows della CI il gioco partiva muto. Ora usa il suono importato quando c'è e il file originale solo se Godot non l'ha ancora importato. Trovato dalla prova su Windows della CI «Pacchetto», che conta i suoni caricati.
- **Niente domanda del nome alla prima partita.** Su un PC dove Forge non è mai stato aperto, Forge chiedeva il nome del giocatore con una sua finestra che il ponte non mostra: il primo registro dell'amico avrebbe avuto due righe ERRORE e Forge scriveva le sue preferenze in `%APPDATA%\Forge`. Ora il ponte dà il nome «Giocatore» (lo stesso che si vede al tavolo) solo in memoria. Trovato dalla prova su Windows, che parte da un PC pulito.
- **Licenze**: in `gioco\LICENZE` la provenienza e la licenza di ogni parte (FRG_ENHANCED e Forge GPL-3.0 con il link al codice esatto, Godot MIT, Java GPL-2.0 con Classpath Exception, librerie Java, caratteri OFL, suoni e trame CC0, illustrazioni da Scryfall).
- **CI «Pacchetto»** (`.github/workflows/pacchetto.yml`): costruisce lo zip su Linux e lo prova su una macchina Windows vera, come farà l'amico: lo estrae in una cartella con spazio e accento, apre `GIOCA.exe` da solo e con il pilota automatico per due partite (una passando dall'editor dei mazzi), controlla registri, mazzi salvati e che il motore si chiuda. Gira a mano, a ogni aggiornamento di `main` e sulle PR che toccano il pacchetto.
- `docs/PIANO.md`: il pacchetto con Java incluso passa da «Fuori (per ora)» a «Dentro» (decisione del 16/12/2026); l'installatore vero resta fuori.

## 0.7.0-alpha.22 — 16/12/2026

**L'editor dei mazzi funziona con il mouse** (Issue #22), dalla prova del responsabile in «Nuovo mazzo», il giorno prima di dare il gioco a un amico.

- **Il clic su una carta del catalogo sceglie il comandante e aggiunge le carte.** La carta disegnata dentro la cella si prendeva il mouse e la cella non sentiva niente: per questo il clic non faceva nulla e **«tieni premuto per ingrandire»** non si apriva. Ora clic, Maiusc+clic (10 terre base), tasto destro e tieni premuto arrivano.
- **Le illustrazioni si caricano anche nel catalogo.** Scryfall accetta al massimo 10 richieste al secondo e il client partiva ogni 100 ms, esattamente al limite: con 60 carte per pagina bastava poco per sforare, Scryfall rispondeva «429» (troppe richieste) e quelle carte restavano grigie fino alla chiusura del gioco. Ora una richiesta ogni 150 ms; dopo un 429 tutto si ferma 30 secondi e poi riprende; un errore di rete o del server si riprova fino a 3 volte. Cambiando pagina, le carte della pagina vecchia non ancora partite si lasciano perdere.
- **Catalogo solo con carte stampate su carta.** Le prime pagine erano piene di carte Alchemy «A-…» (esistono solo su Arena, senza illustrazione) e di carte Un-set «da ridere» che in Commander non si giocano. Ora restano solo le carte con almeno una stampa vera, secondo le etichette «Digital» e «Funny» di Forge; le carte di Unfinity senza ghianda (per esempio A Good Day to Pie) si giocano davvero e restano.
- **«+» e «−» della lista del mazzo non si sovrappongono più.** Con i caratteri del gioco il segno scritto faceva i pulsanti alti 31 px in righe da 26: ora sono tondi da 22 px con il segno disegnato. Dopo un «+» la lista non torna più in cima.
- **Prova automatica con clic veri.** Il pilota della CI ora crea anche un mazzo nuovo solo con il mouse, come una persona: «Nuovo mazzo», tieni premuto (si ingrandisce e non sceglie), clic sul comandante, 90 Montagne con Maiusc+clic, 10 Pianure, tasto destro, «+» e «−», Salva; il mazzo deve risultare da 100 carte e accettato da Forge.

## 0.7.0-alpha.21 — 16/12/2026

**Correzioni dalla partita a 4 del responsabile sulla 0.7.0-alpha.20 e dal suo registro** (Issue #68).

- **I pulsanti dicono che cosa fanno.** «OK» e «Annulla» di Forge valevano per cose molto diverse. Ora la scritta cambia con il momento (il pulsante fa la stessa cosa di prima):
  - pagamento: «Auto» diventa «Paga in automatico»; «Annulla» diventa «Non pagare» quando Forge chiede se vuoi pagare un costo facoltativo (Hellkite Charger: «you may pay {5}{R}{R}»), «Annulla il lancio» per una magia, «Annulla l'attivazione» per un'abilità;
  - blocchi: «Non bloccare» finché non hai scelto nessuna creatura, poi «Conferma i blocchi»;
  - attacchi: «Non attaccare» / «Conferma l'attacco», «Alpha Strike» diventa «Attacca con tutte», «Ritira» diventa «Ritira tutte»;
  - priorità: «Lascia risolvere» con qualcosa in pila, «Vai ai blocchi» quando un'IA ti ha appena attaccato, «Avanti» negli altri casi.
  Il ponte dice al client che cosa si sta pagando (nuovo campo `pagamento` nel prompt, `protocol/README.md`).
- **Bloccare con il clic «troppo presto».** Al giro 7 IA 2 ha attaccato: il responsabile ha cliccato il suo drago subito, quando Forge non chiedeva ancora i bloccanti, e il clic si è perso; poi «OK» nel passo dei blocchi ha voluto dire «non blocco» (−6 vite; il Vampire Demon Token non era bloccabile per Rogue's Passage, Bloodghast sì). Ora, con l'attacco di un'IA appena dichiarato, il clic su una tua creatura stappata la segna «pronta a bloccare» (si vede la spunta e un altro clic la toglie); nel passo dei blocchi diventa un blocco vero (con un solo attaccante) o aspetta il clic sull'attaccante, e si può ancora togliere prima di confermare.
- **Abilità che adesso non farebbe nulla.** Spinerock Knoll è stata attivata due volte prima del combattimento: la regola è giusta (la condizione «un avversario ha subito 7 o più danni in questo turno» si controlla solo quando l'abilità si risolve, e attivarla è legale), ma si pagava senza ottenere niente. Ora, quando paghi un'abilità le cui condizioni adesso non sono soddisfatte, la nota a destra dice «Adesso non farà nulla» con il testo dell'abilità, e «Annulla» diventa «Lascia stare». Vale per ogni abilità con condizioni di questo tipo.
- **La pila è allineata al tuo tappetino** (a 4 giocatori il bordo alto era più su).

## 0.7.0-alpha.20 — 15/12/2026

**Capire cosa fanno le IA** (Issue #68), dalla partita a 4 del responsabile sulla 0.7.0-alpha.19: «non si capisce mai perché una carta è stata esiliata, la carta che esilia viene mostrata per troppo poco tempo». Mockup approvato dal responsabile lo stesso giorno.

- **Riquadro «ti ha preso di mira».** Quando la magia o l'abilità di un'IA ha come bersaglio te o una tua carta, al centro compare un riquadro con la carta dell'IA, una freccia rosa verso il bersaglio e un foglio che dice chi l'ha giocata, il bersaglio e com'è finita («Lathliss: finita in esilio», «hai perso 3 punti vita»; «in attesa sulla pila» finché puoi ancora rispondere). **Il gioco non si ferma**: il riquadro resta finché premi OK. Se Forge ti chiede di scegliere qualcosa sul tavolo (bersagli, attacchi, blocchi) il riquadro si toglie da solo per non coprire le carte; se più IA ti colpiscono, dice «1 di 2» e passa al successivo.
- **Cronistoria della partita.** Nella colonna di destra, sotto il foglietto della richiesta, il foglio «Ultime azioni» mostra le ultime quattro: magie e abilità (con i bersagli), terre giocate, pedine create, carte che cambiano zona (al cimitero, in esilio, in mano, nella zona di comando), attacchi e punti vita. Un clic apre **tutta la partita**, divisa per giri, con la barra per scorrere; il mouse su una riga mostra la carta. Si chiude con «Chiudi» o con Esc. La cronistoria usa solo quello che il client riceve già: niente di nuovo dal ponte e niente carte coperte.
- **Combattimento saltato, spiegato.** Al giro 5 Lathliss era appena entrata e non poteva attaccare: Forge ha saltato gli attaccanti (giusto) senza dire niente. Ora un foglietto sotto il nastro della fase lo dice per qualche secondo («nessuna creatura può attaccare, Lathliss è appena entrata in campo»), e la riga resta nella cronistoria. Se non hai creature non compare.
- **La pila sta su un tappetino**, come le cose dei giocatori; a 4 giocatori mostra due righe piene e sotto «…e altri N».

## 0.7.0-alpha.19 — 14/12/2026

**Correzioni dalla partita a 4 del responsabile sulla 0.7.0-alpha.18 e dal suo registro** (Issue #68 e #86).

- **X di una magia: il massimo è quello vero.** Con Magmaquake ({X}{R}{R}) la finestra diceva «al massimo 11», ma con 11 il pagamento non riusciva. Il conto prendeva tutto il mana, senza togliere {R}{R} e contando anche il mana che vale solo per i draghi (Haven of the Spirit Dragon). Ora il ponte trova la magia che stai lanciando e calcola il massimo di X con il suo costo vero: «Con il mana che hai X può valere al massimo 9 (paghi anche {R}{R})». Un X più alto non si può confermare.
- **Lo zoom non copre più le carte dei giocatori.** Anche fuori dalle scelte l'ingrandimento si apriva in alto a sinistra, sopra le carte di IA 1. Ora si apre nel punto del tavolo che copre meno carte (di solito nessuna), il più vicino possibile alla carta che guardi; le scelte valide e la carta stessa contano molto di più.
- **Niente codici di Forge nello zoom.** «Da altre carte: etbCounter:P1P1:X» (Ingenious Prodigy) era una voce interna di Forge («entra con X segnalini +1/+1», già scritto sulla carta): queste voci non si mostrano più.
- **Attacco di un'IA spiegato.** Quando un'IA dichiara l'attacco contro di te, la nota a destra dice «IA 2 ti attacca… Premi «OK» per scegliere chi blocca» invece del generico «Tocca a te».
- **Registro: terre oltre il limite.** Un nuovo controllo scrive ATTENZIONE («terre-oltre-limite») se qualcuno gioca più terre di quante le regole e gli effetti in campo permettono; una terra in più consentita (Ghirapur Orrery) diventa una nota con la carta che la permette. Le due terre del giro 14 erano giuste: Ghirapur Orrery di IA 3 dà a tutti una terra in più. Gli avvisi degli script delle carte di Forge («SVar … fallback to Card») sono note, non errori. Il file `VERSION` (la versione scritta nel registro) era rimasto alla 0.7.0-alpha.17: ora è aggiornato.

## 0.7.0-alpha.18 — 13/12/2026

**Correzioni dalla partita a 4 del responsabile sulla 0.7.0-alpha.17 e dal suo registro** (Issue #68 e #86).

- **L'ingrandimento non copre più i bersagli.** Mentre sceglievi un bersaglio, lo zoom di una carta si apriva sempre in alto a sinistra, sopra le carte valide di IA 1 (Gadrak). Durante una scelta sul tavolo ora si apre nel primo posto che non copre scelte valide né la carta che stai guardando: in alto a sinistra se è libero, altrimenti in un altro angolo o accanto alla carta.
- **Quanto mana puoi pagare per X.** Con Leyline Tyrant («paga quanto {R} vuoi») Forge proponeva i numeri da 0 in su senza dire quanto rosso avevi: scelto 1 senza mana rosso, la finestra di pagamento restava aperta e l'unica uscita era «Annulla». Ora la finestra del numero dice quanto puoi ancora pagare di quel colore (con il mana già in riserva), che cosa ottieni con il numero scelto, avvisa se scegli più di quanto puoi pagare e ha il pulsante «Il massimo». Vale per ogni X annunciata (anche una magia con X: lì conta tutto il mana). Il calcolo è quello che Forge usa per accendere «Auto».
- **«Auto» spento adesso si spiega.** Era giusto: Forge lo accende solo se il mana che hai basta a pagare il costo. Ora la nota a destra lo dice e suggerisce «Annulla».
- **Registro più pulito.** Le 68 righe «ERRORE» della partita erano tutte chiacchiere dell'IA di Forge (decisioni predefinite, attacco corretto da Forge, simulazioni dell'IA fallite e sostituite): ora sono note, contate a parte nel riepilogo, e la traccia di una simulazione fallita non riempie più il file. Un errore vero resta errore.

## 0.7.0-alpha.17 — 13/12/2026

**Trame vere per legno, tappetini e carta** (Issue #68), scelte dal responsabile sulle foto di prova dell'11/12/2026.

- **Il tavolo ha la grana di un legno vero**, i **tappetini quella di un tessuto** e **segnapunti, «Tocca a te» e nastro della fase quella della carta**. Prima erano tinte piatte con venature disegnate.
- Dalle foto si prende **solo la grana**: i colori restano quelli dello stile (noce, neoprene ardesia, foglio crema), così cuciture, evidenziatore e segnapunti stanno ancora insieme. La venatura del legno è calma apposta: le scritte appoggiate sul legno («Giro 1», «Cimitero») restano leggibili.
- Tre foto con licenza CC0 in `client/trame/` (circa 520 KB in tutto): legno e carta da ambientCG, tessuto da Poly Haven. Fonti in `client/trame/FONTI.md`; `strumenti/trame/tingi.py` le rifà da zero.
- Se una trama manca, quel pezzo si disegna come prima. I blocchi degli avversari e i cartoncini della pila restano a tinta piatta, per ora.

## 0.7.0-alpha.16 — 13/12/2026

**Registro della partita** (Issue #86; richiesta del responsabile del 13/12/2026: a fine di ogni partita di prova si legge il registro).

- **Un file per partita** in `registri/` dentro la cartella del progetto (sul PC `C:\ForgeSviluppo\FRG_ENHANCED\registri`): la cronaca di Forge (lanci, danni, morti, cambi di zona), i messaggi fra ponte e client in breve, i clic, gli errori del ponte e di Forge e quelli degli script del client. Il nome dice l'esito: `_ok` senza avvisi, `_N-avvisi` con avvisi. Restano gli ultimi 30.
- **Controlli automatici con righe «ATTENZIONE»**: a ogni priorità, una creatura con danno letale o costituzione 0 ancora in campo (stesso criterio di Forge) e i valori che il ponte manda diversi da quelli veri; quando Forge aspetta il giocatore, il tavolo confrontato con Forge (zone, righe della pila, carte «in lancio» che non sono in pila, forza, costituzione e danno). Un controllo si fa solo a partita ferma, altrimenti si salta: niente falsi allarmi da tempi diversi.
- **Riepilogo in cima** a partita finita: esito, quanti controlli, l'elenco degli avvisi con quante volte e quando la prima volta.
- Protocollo: due messaggi nuovi dal client, `controllo` ed `erroreClient` (`protocol/README.md`).

## 0.7.0-alpha.15 — 13/12/2026

**Correzioni dalla seconda prova a 4 del responsabile, sulla 0.7.0-alpha.14** (Issue #68).

- **«Annulla» non riprende più le giocate risolte.** Con la priorità, il pulsante «Annulla» era il «Torna indietro» di Forge (in italiano Forge lo chiama così), che riavvolge la partita fino all'ultimo segreto rivelato: Dragon's Hoard, già sul campo, è tornata in mano. A un tavolo vero non si può, e online sarebbe un imbroglio: il ponte lo spegne. Con la priorità il secondo pulsante torna «Concludi il turno»; annullare un lancio mentre lo paghi resta possibile.
- **Cambiare avversario con un clic**: dopo aver mandato una creatura contro un avversario, un clic su un altro avversario sposta lì l'attacco, senza «Ritira». La scorciatoia c'era dal 10/12 ma non funzionava mai: il tavolo dimenticava le creature appena mandate all'attacco al primo ridisegno, prima che Forge confermasse. Dopo «Alpha Strike», se tutte le creature attaccano lo stesso avversario, il clic su un altro le sposta tutte. Il pilota automatico ora lo prova in ogni partita a 4.
- **Niente più avversario giallo durante le tue dichiarazioni**: IA 3 restava gialla («ha la priorità») mentre dichiaravi gli attacchi. Forge aggiorna quel segno solo quando la priorità passa e lo lasciava a chi l'aveva passata per ultimo; quando il motore aspetta te, nessun avversario è evidenziato.
- **«Annulla» nella scelta dell'abilità** («Che cosa vuoi fare con questa carta?», per esempio War Room): prima non c'era modo di uscirne.
- **Indistruttibile visibile**: le Sliver di IA 2 non morivano né con Lightning Bolt né con Magmaquake, ed era giusto (Sliver Hivelord dà indistruttibile a tutte le Sliver), ma il tavolo non lo diceva. Il pallino del danno diventa «3 danni · indistruttibile» quando il danno arriva alla costituzione, e lo zoom aggiunge «Da altre carte: …» con le parole chiave ricevute da altre carte.

## 0.7.0-alpha.14 — 13/12/2026

**Correzioni dalla prova a 4 del responsabile sulla 0.7.0-alpha.13** (Issue #68): prima i difetti, poi la grafica.

- **L'ingrandimento non si spegne più** sulle creature tappate, per esempio gli attaccanti ammassati di un'IA. Una carta tappata è girata di 90 gradi e nelle file strette se ne vede solo la parte che sporge; il controllo «il mouse è ancora sulla carta?» guardava il rettangolo dritto, quindi lì il mouse risultava «altrove» e lo zoom si chiudeva dopo un quarto di secondo. Ora tiene conto della rotazione.
- **Niente più carte fantasma «in pagamento» nella pila**: «The Wise Mothman, IA 1 — in pagamento» restava per sempre, anche dopo l'eliminazione di IA 1. Una carta in lancio si mostra solo nella fase in cui è partita e solo se il suo giocatore è ancora in partita.
- **Mucchi di pedine uguali**: con «Dragon Token ×2» si poteva scegliere un solo bloccante, perché il clic sul mucchio prendeva sempre la stessa pedina. Ora la pedina scelta (o già in combattimento) esce dal mucchio e il clic seguente prende l'altra; vale anche per l'attacco.
- **Fila «Attaccanti» mentre blocchi** (scelta del responsabile): con almeno due attaccanti contro di te, la colonna della pila, vuota in quel momento, mostra ogni attaccante in piccolo e separato. Si clicca come la carta sul tavolo, il mouse sopra apre l'ingrandimento, chi ha già un bloccante ha il cerchio con la spunta.
- **Radiazioni (Fallout)**: lo zoom mostrava l'illustrazione con il riquadro del testo vuoto. Ora c'è la regola in italiano e quanti segnalini radiazione ha il giocatore; il segnalino sotto il giocatore si chiama «Radiazioni N». Le carte senza testo stampato usano il testo delle abilità di Forge.
- **Danno subito scritto in parole**: il pallino rosso «−1» (su Lathliss, rimasta 6/6) sembrava un segnalino −1/−1; era il danno preso nel turno. Ora dice «1 danno», «3 danni».
- **Segnalini +1/+1 e −1/−1 sommati** (deciso con il responsabile): «+2/+2», «−1/−1», senza il conteggio a parte che confondeva («+1/+1 1»). Gli altri segnalini restano nome e numero («Carica 2»).
- **Danni da comandante degli avversari** in una riga fra le creature e le terre: sotto il blocco finivano sopra «Comando» quando c'era anche un segnalino.
- **Copie create da Squad** (Gary Clone, Wasteland Raider) con l'illustrazione della carta: Forge dà loro una chiave d'immagine senza pedina su Scryfall e restavano grigie.

## 0.7.0-alpha.13 — 10/12/2026

**Tavolo a 4 in ordine** (Issue #68, terza prova sul tavolo, punti 2 e 4).

- **Tappetini uguali per tutti gli avversari**, in fila in alto nell'ordine di gioco: prima due erano larghi e uno quadrato in alto al centro. Dentro ognuno la stessa disposizione: a sinistra blocco, segnalini e zona di comando, a destra creature e, sotto, terre e artefatti.
- **Un solo tappetino per te** al posto di due: segnapunti, comando e pile a sinistra, il campo a destra.
- **Un solo blocco per avversario**: ritratto (l'illustrazione del comandante, o una sagoma se non c'è), nome, carte in mano e vita nello stesso foglietto. Prima la vita stava in una targa col nome e la sigla «I1» era ripetuta in un cerchio accanto. Si clicca tutto il blocco per scegliere o attaccare quel giocatore; il danno in arrivo sta sull'angolo in alto a destra.
- «Giro» e nastro della fase in alto, accanto ai pulsanti; la pila nella colonna di destra, sopra la richiesta di Forge.
- Misure scritte a mano: da 34 a 33 righe.

## 0.7.0-alpha.12 — 10/12/2026

**Correzioni dalla terza prova sul tavolo** (Issue #68): ingrandimento fermo, attaccanti al loro posto, controlli dritti.

- **La carta ingrandita resta aperta** finché il mouse è sopra la carta, anche se il tavolo si ridisegna perché le IA giocano. Si chiude quando il mouse va altrove o quando la carta sparisce dal tavolo. Prima bisognava muovere il mouse di continuo.
- **Le creature che attaccano restano sul tappetino del loro padrone** nella partita a più giocatori: non entrano più nel tuo campo. Chi attacca chi lo dicono le frecce e la sottolineatura rossa. Le tue creature non avanzano più verso il centro.
- **Controlli dritti**: il pulsante principale, i pulsanti delle finestre e il segno del turno non sono più storti; i contorni gialli delle carte giocabili, i cerchi rosa e la sottolineatura rossa sono rettangoli dritti con gli angoli arrotondati. Il tratto a mano resta solo nelle decorazioni (segnapunti, nastro della fase). Regola scritta in `docs/STILE_GRAFICO.md` («Solidità prima del gesto»).

## 0.7.0-alpha.11 — 10/12/2026

**Fase 8: i segni nuovi delle correzioni nello stile «Tavolo di casa»** (Issue #68).

- **Segnalini di Monarca, iniziativa ed effetti** accanto al ritratto: etichette di carta con il testo a matita, come i numeri delle pile. Prima erano pillole color oro: il giallo resta solo per «puoi agire».
- **Avversari da attaccare** quando hai già scelto le creature: cerchio rosa più spesso e foglietto tinto di rosa, senza l'alone sfumato (nello stile le ombre sono nette).
- **Danno in arrivo** sopra il ritratto: etichetta di carta col bordo e il numero a penna rossa («→ −3»), al posto del riquadro scuro; il danno vero resta la pillola rossa piena.
- **Caratteri più robusti**: se la prima importazione di Godot si interrompe a metà (in cloud è successo 2 volte su una decina), il gioco usa il carattere di base invece di riempirsi di errori; `GIOCA.bat` ripete l'importazione una volta se non è riuscita.
- Misure scritte a mano: da 35 a 34 righe.

## 0.7.0-alpha.10 — 10/12/2026

**Fase 8: la vita si scrive sul segnapunti** (Issue #68, passo 6 del piano: prima voce dell'elenco chiuso delle animazioni).

- Quando la vita cambia, la penna **barra il numero vecchio** da sinistra a destra (0,2 s) e poi il **numero nuovo compare come scritto** (0,2 s). Dice che cosa è cambiato e di quanto, senza coprire niente. Con «Animazioni: veloci» dura la metà; con «spente» il segnapunti cambia di colpo.
- `stile.gd`: le tre durate dello stile (`RAPIDO`, `NORMALE`, `LENTO`).

## 0.7.0-alpha.9 — 10/12/2026

**Fase 8: pila leggibile** (Issue #68, passo 5 del piano).

- Ogni oggetto della pila è un **cartoncino chiaro con il testo scuro**: le magie su carta, le abilità su un cartoncino grigio. Prima il testo era grigio chiaro a 10 punti su fondo scuro.
- Taglie più grandi: nome 13 in semigrassetto, testo 11, etichette 11 (prima 12, 10 e 9).
- Numero d'ordine cerchiato a matita, pieno per la prima a risolversi, che ha anche il bordo a matita.
- Etichette: rosa se aspetta una tua scelta, gialla se la stai pagando, altrimenti solo il contorno.
- «Pila: si risolve dall'alto» invece di «PILA · si risolve dall'alto»; «Nome, tua» invece di «Nome · tua».

## 0.7.0-alpha.8 — 10/12/2026

**Fase 8: menu, «Nuova partita», «I miei mazzi» ed editor nello stile «Tavolo di casa»** (Issue #68).

- Sotto ogni schermata c'è il **legno del tavolo**, come sotto la partita.
- Riquadri e pulsanti sono **pezzi di tappetino** con il bordo cucito; l'azione principale («Gioca», «Inizia», «Salva») è **gialla evidenziatore** con la scritta scura; i testi sono color carta.
- Le scelte in «Nuova partita» sono rosa come sul tavolo.

## 0.7.0-alpha.7 — 10/12/2026

**Correzioni dalla seconda prova della Fase 7** (prova del responsabile del 10/12/2026).

- **Attacco a più giocatori senza preselezione**: all'inizio nessun avversario è segnato come «quello che attacchi» (prima brillava il difensore corrente di Forge). Sono cerchiati tutti gli avversari attaccabili, e brillano quando hai scelto delle creature. Dopo aver mandato le creature contro un avversario, un clic su un altro avversario (o su un suo planeswalker) le sposta lì, senza ricliccarle.
- **«Tocca a te» senza il testo grezzo di Forge** durante la dichiarazione degli attacchi, anche quando tutte le creature attaccano già e nel tavolo 1 contro 1; lo stesso per i blocchi con un solo attaccante.
- **Anteprima del danno diversa dal danno subito**: il «−N» sul ritratto prima dell'attacco è una pillola vuota con bordo rosso e freccia («→ −1»); il danno vero resta la pillola rossa piena.
- **Riquadro Comando a misura fissa, solo con il comandante**: Monarca, Iniziativa, emblemi ed effetti (per esempio quello di Dragonhawk, Fate's Tempest, che Forge mette nella zona di comando) diventano segnalini dorati a sinistra del ritratto, con nome italiano e spiegazione al passaggio del mouse, senza numeri interni né «'s Effect».
- **La carta ingrandita resta accesa**: quando l'IA gioca il tavolo si ridisegna, ma l'ingrandimento non si spegne e riaccende più se il mouse è ancora sulla stessa carta.
- **Finestra delle modalità su misura**: alta quanto il contenuto; il titolo dice «Hai attivato X: scegli una modalità». I testi delle modalità restano quelli della carta, in inglese (vedi sotto).
- **Ordine delle abilità del Monarca leggibile**: il testo comune compare una volta sopra; ogni riga dice chi diventa Monarca, con quale creatura e quanti danni; spariti i numeri interni come «(154)».
- **Nomi delle carte coerenti** (scelta confermata dal responsabile): il gioco parla italiano, le carte restano in originale (inglese) dappertutto: tavolo, pila, finestre e messaggi di Forge. Prima i messaggi di Forge usavano i nomi italiani e il tavolo quelli inglesi.

## 0.7.0-alpha.6 — 10/12/2026

**Fase 8: finestre di scelta nello stile «Tavolo di casa»** (Issue #68).

- Ogni finestra (richieste, mano iniziale, fine partita) è un **tappetino cucito** appoggiato sul tavolo, con il tavolo velato dietro.
- **Voci da scegliere**: pezzi di tappetino; la voce scelta diventa un foglietto cerchiato in rosa.
- **Pulsante di conferma** a tratto di evidenziatore, come «OK».
- Sul tavolo il giallo è solo l'evidenziatore e i segni di scelta sono tutti rosa (prima azzurri e verdi); il «+N» della vita che sale resta verde.

## 0.7.0-alpha.5 — 10/12/2026

**Fase 8: il tavolo a 4 nello stile «Tavolo di casa»** (Issue #68).

- Ogni avversario ha il suo **tappetino cucito** (cucitura gialla nel suo turno, spento se è fuori); anche il tuo lato ha due tappetini, uno per vita e pile e uno per il campo.
- **Nome e vita degli avversari su una striscia del segnapunti**, vita a pennarello; il bollino del ritratto è di carta: giallo con la priorità, anello rosa se lo puoi scegliere, rosa spesso se è quello che stai attaccando.
- **Ordine dei turni**: chi ha il turno è evidenziato in giallo, niente più maiuscole; la fase su un nastro di carta.
- L'ultima carta giocata (tua o dell'IA) ha un contorno pieno invece del bagliore al neon.

## 0.7.0-alpha.4 — 10/12/2026

**Correzione bloccante dalla seconda prova della Fase 7: il comandante morto torna nella zona di comando.**

- Il ponte avviava le partite Commander con il tipo di partita giusto ma senza la «variante Commander applicata», che Forge usa per due regole: la domanda «vuoi rimettere il comandante nella zona di comando?» quando finisce nel cimitero o in esilio, e la sconfitta con 21 danni da un comandante. Senza, il comandante morto restava nel cimitero e non si poteva più lanciare. Ora le partite Commander (anche quelle fra IA) usano `Ponte.regoleCommander()`, con la variante applicata come fa la schermata delle varianti di Forge.
- La domanda, che Forge scrive solo in inglese, nel riquadro «Tocca a te» è in italiano: «Il tuo comandante è finito nel cimitero o in esilio. Vuoi rimetterlo nella zona di comando?», con i pulsanti Sì e No.
- Nuova prova `ComandanteZonaComandoTest`: in una partita Commander vera il comandante del giocatore viene distrutto, la domanda arriva al client, il client risponde Sì e il comandante torna nella zona di comando.
## 0.7.0-alpha.3 — 10/12/2026

**Fase 8: il tavolo 1 contro 1 nello stile «Tavolo di casa»** (schermata pilota, Issue #68).

- **Legno sotto tutto** al posto del panno verde e dell'ovale; ogni giocatore ha il suo **tappetino di neoprene con la cucitura**, gialla per chi ha il turno.
- **Segnapunti**: al posto del tondo con le iniziali, un foglietto a righe con la spirale: nome in alto, vita grande scritta a pennarello (Kalam), la vita di prima barrata sopra; rossa per un attimo quando scende. Chi ha la priorità ha un tratto di evidenziatore dietro; chi puoi scegliere è cerchiato in rosa. Chi è eliminato ha il foglietto barrato.
- **Segni sulle carte**: giocabile = tratto di evidenziatore giallo dietro la carta; bersaglio o carta da scegliere = cerchio a pennarello rosa; scelta = cerchio con la spunta; creatura che attacca = sottolineatura a penna rossa. Il giallo vuol dire solo «puoi agire».
- **Fase su un nastro di carta** scritto a mano; sopra, «Giro 4, tocca a Giocatore» (niente più maiuscole).
- **Richiesta su un cartoncino a righe**, con il testo sulle righe; «Le scelte valide sono cerchiate in rosa».
- **Pulsanti**: «OK» è un tratto di evidenziatore un po' storto; gli altri sono pezzi di tappetino con il bordo cucito, anche le impostazioni in alto.
- Zona di comando su un piccolo tappetino; numeri di grimorio e cimitero su etichette di carta.
- Nuovo `client/script/casa.gd`: i pezzi disegnati dello stile (legno, tappetino, foglio, evidenziatore, cerchio, sottolineatura, nastro), tutti dal codice, senza immagini.
- Le stesse parti valgono anche al tavolo a 4 (segnapunti, segni sulle carte, pulsanti); i riquadri degli avversari a 4 passano allo stile nella PR successiva.

## 0.7.0-alpha.2 — 10/12/2026

**Correzione dalla prova della Fase 7: la carta grande per ogni effetto, non solo nelle finestre** (precisazione del responsabile del 10/12/2026: «vale per tutte le carte che fanno qualcosa che serve sapere»).

- Quando scegli **sul tavolo** i bersagli o le carte di una magia o di un'abilità (per esempio il bersaglio di un fulmine, la creatura da distruggere, le carte fuori dal tavolo), la sua carta resta grande e leggibile a sinistra finché la scelta è aperta: nel tavolo 1 contro 1 dove compare l'ingrandimento, a 4 in basso a sinistra, più piccola, per non coprire il campo di IA 1.
- Le finestre di scelta che arrivano **mentre lanci** una carta (modalità, valore di X, costi aggiuntivi) mostrano la carta che stai lanciando, anche se Forge non la sta ancora risolvendo.
- Già dalla 0.6.0-alpha.7: ogni finestra di scelta legata a una carta (trigger, bersagli scelti in finestra, sì/no, carte rivelate, divisioni, ordine delle abilità) mostra la carta della magia o dell'abilità che Forge sta risolvendo.
## 0.7.0-alpha.1 — 10/12/2026

**Fase 8: fondamenta dello stile «Tavolo di casa»** (Issue #68 e #54).

- **Caratteri veri**: tutto il client usa Source Sans 3 (Adobe, licenza OFL), con un vero semigrassetto per pulsanti e nomi al posto del grassetto finto fatto con il contorno. Kalam (OFL) è incluso per il segnapunti e il nastro dei turni, che arrivano con la schermata pilota. File, fonti e impronte in `client/caratteri/FONTI.md`.
- **Tema unico**: `Stile.tema()` si applica una volta alla finestra; ogni controllo nuovo nasce con i caratteri giusti.
- **Taglie e raggi in `stile.gd`**: sei taglie di carattere e tre raggi, come in `docs/STILE_GRAFICO.md`.
- CI: nuovo controllo `strumenti/controlla-misure.sh`: le taglie e i raggi scritti come numero fuori da `stile.gd` (oggi 59 righe) possono solo diminuire; alla fine della Fase 8 devono essere zero.

## 0.6.0-alpha.7 — 10/12/2026

**Fase 7: correzioni dalla prova del responsabile** (Issue #21 e #22; prova del 10/12/2026 con la 0.6.0-alpha.6).

- **La carta che chiede, grande accanto alla finestra** (come Arena): ogni finestra di scelta mostra a sinistra, grande e leggibile, la carta da cui viene la domanda. Il ponte manda con ogni richiesta `fonte`, la carta della magia o dell'abilità che Forge sta risolvendo (`MagicStack.getResolvingAbility`); se la richiesta ha già la sua carta vale quella. Finestra e carta restano centrate insieme.
- **Ordine delle abilità simultanee leggibile**: non più una fila di carte uguali con il testo tagliato, ma una riga per abilità, dall'alto (si risolve per prima) in giù, con il testo intero, ▲ ▼ e il trascinamento. Se tutte vengono dalla stessa carta, la carta c'è una volta sola, grande, accanto alla finestra; se vengono da carte diverse, ogni riga ha la sua carta piccola.
- **Attacco e blocco «prima le creature, poi il bersaglio»** (tavolo a più giocatori, e blocchi con più attaccanti): si cliccano una o più creature (contorno azzurro), poi l'avversario o il planeswalker da attaccare, o l'attaccante da bloccare. Un clic su una creatura che attacca la toglie dall'attacco; un altro clic la rimette contro lo stesso avversario. Un clic su una tua creatura che blocca toglie il blocco. Il riquadro a destra spiega il passo in corso. Nell'1 contro 1 con un solo attaccante resta il clic singolo di Forge.
- **Danno sulle creature in tempo reale**: una pillola rossa «−N» sulla carta dice quanto danno ha già preso nel turno, anche nei combattimenti fra le IA; pulsa quando il danno sale e sparisce a fine turno, quando Forge lo toglie.
- **Dividere il mana fra i colori** (Orb of Dragonkind): righe basse con la nostra icona del colore, tutte visibili senza scorrere; il ponte manda la lettera del colore (`mana`). La scritta dei pulsanti dorati resta scura anche col mouse sopra (prima diventava bianca su oro).
- **Testi inglesi rimasti**: il ponte traduce le spiegazioni di Forge rimaste in inglese durante la partita (perché una creatura non può attaccare, quante dichiararne, e altre; file `bridge/src/main/resources/frg/bridge/testi-it-aggiunti.properties`). «le carte in grimorio di IA 2's» diventa «di IA 2»: il possessivo italiano di Forge aggiungeva «'s» (il ponte usa una lingua sua, senza toccare `forge/`).
- **«Eliminato» invece della vita negativa**: chi è fuori dalla partita non mostra più la vita (spesso sotto zero); resta il nome e sotto «Eliminato».
- CI: nuovi controlli nelle finestre di prova (carta che chiede, mana a icone senza scorrimento, ordine con ▲ ▼) e nei test del ponte (traduzioni e possessivo).

## 0.6.0-alpha.6 — 10/12/2026

**Fase 7: finestra di inizio partita su misura** (Issue #54).

- La finestra del lancio della moneta era grande quanto quella della mano iniziale (1140×520) e restava quasi vuota: ora è grande quanto serve. Per la sola domanda («Preferisci iniziare o pescare?») è larga 560 e alta quanto testo e pulsanti; con la mano iniziale resta larga, con i giocatori da scegliere (a 4) si allarga per i pulsanti. Resta centrata dove era.
- I colori del client stanno tutti in `client/script/stile.gd` e `client/script/mana.gd` (PR #62, senza cambi visibili); la CI rifiuta colori scritti a mano altrove.

## 0.6.0-alpha.5 — 09/12/2026

**Fase 7: pile di carte e simboli di mana a icone** (Issue #26; mockup «Pile e mana» approvato dal responsabile il 09/12/2026, con le icone nostre).

- Grimorio, cimitero ed esilio non sono più due numeri: il grimorio è un mazzetto di dorsi, cimitero ed esilio mostrano in cima l'ultima carta arrivata, scoperta (l'esilio un po' trasparente). Il numero grande sta in alto a destra della pila: dorato, grigio per l'esilio. Nel tavolo 1 contro 1 per tutti e due i giocatori, nel tavolo a 4 per il tuo lato (gli avversari restano con i numeri, il riquadro è piccolo).
- Clic su cimitero o esilio: si apre la fila delle carte, dalla più recente (fino a 16, poi «… altre N»); il mouse su una carta la ingrandisce; un clic fuori la chiude.
- I costi sono icone nostre: sole (bianco), goccia (blu), luna (nero), fiamma (rosso), foglia (verde), rombo (incolore); numeri e X in un tondo grigio; ibridi a metà e metà; phyrexiani con un trattino. Sulle carte, nella carta ingrandita, nella riserva di mana e nell'editor dei mazzi. Nessun simbolo delle carte vere (PIANO §8).
- CI: con due carte nel tuo cimitero il client apre la fila e controlla che le carte ci siano (foto `cimitero-fila.png`).

## 0.6.0-alpha.4 — 09/12/2026

**Fase 7: «I miei mazzi» e l'editor dei mazzi** (Issue #22; mockup «I miei mazzi» ed «Editor» approvati dal responsabile il 09/12/2026).

- Dal menu, **I miei mazzi** (tasto M): i tuoi mazzi Commander a tessere, con comandante, colori e «pronto» o il problema in breve. A destra il mazzo scelto con la curva di mana e i tipi; **Gioca con questo mazzo** apre «Nuova partita» con il mazzo già scelto; poi Modifica (anche doppio clic), Duplica, Elimina (con conferma). In alto la ricerca, **Copia un precostruito** (uno dei 184 di Forge, come copia tua) e **Nuovo mazzo**.
- **Editor**: a sinistra il catalogo con la ricerca di Forge, i filtri per tipo e costo e le pagine da 60; clic aggiunge una copia, Maiusc+clic 10 terre base, tasto destro toglie, tenendo premuto la carta si ingrandisce; il numero dorato dice quante copie hai già. A destra il mazzo diviso per tipo, con − e +, il comandante in evidenza («Cambia»: il catalogo mostra solo chi può essere comandante), il conteggio su 100 e la curva. In alto il nome, «Annulla modifiche» e **Salva** (anche Ctrl+S); la fascia sotto dice se Forge accetta il mazzo, altrimenti il problema in italiano, e le carte fuori dai colori diventano rosse. Un mazzo non pronto si salva lo stesso, come in Forge; uscire con modifiche non salvate chiede conferma.
- Tutto passa dal ponte: ricerca, legalità e salvataggio sono di Forge, i mazzi sono nella stessa cartella dell'editor di Forge.
- Il ponte manda anche il set dei comandanti, così un mazzo salvato di nuovo tiene la stessa stampa.
- CI: nella partita Commander il pilota prima passa da «I miei mazzi»: copia Arm for Battle, prova ricerca, togli e annulla, scelta del comandante, la salva come «Prova FRG» e gioca la partita con quella copia. Due foto nuove: editor e «I miei mazzi».

## 0.6.0-alpha.3 — 09/12/2026

**Fase 7: il menu iniziale** (Issue #21, parte 2; mockup «Menu iniziale» approvato dal responsabile il 09/12/2026).

- `GIOCA.bat` apre il menu: Gioca, I miei mazzi, Impostazioni (animazioni, suoni, priorità), Esci, con i tasti Invio, M, I, Esc.
- A destra l'ultima partita, con l'illustrazione del comandante e il risultato: **Gioca di nuovo** riparte con la stessa scelta in un clic.
- Durante la partita **Abbandona** (con conferma) ti arrende e torna al menu; a fine partita **Torna al menu**. Non serve più richiudere e rilanciare `GIOCA.bat` fra una partita e l'altra.
- «Nuova partita»: «‹ Menu» per tornare indietro e, in cima all'elenco, i tuoi mazzi Commander fatti con l'editor di Forge («Tuo mazzo»). Le IA giocano sempre i precostruiti.
- «I miei mazzi» per ora dice che arriva con il prossimo aggiornamento (arriva con la 0.6.0-alpha.4).
- CI: il pilota passa dal menu prima di «Nuova partita»; due foto nuove, menu e impostazioni.

## 0.6.0-alpha.2 — 09/12/2026

**Fase 7: più partite con un solo avvio** (Issue #21, parte 2; parte invisibile, serve al menu del mockup).

- Con la schermata «Nuova partita» il ponte non si chiude più a fine partita: rimanda l'elenco dei mazzi e aspetta la prossima scelta, con un seme nuovo, finché il client resta collegato. Se il client si chiude e si riapre entro 20 secondi, il ponte gli rimanda l'elenco. Così «Esci» dal tavolo potrà tornare al menu senza rilanciare `GIOCA.bat`.
- Il comando `abbandona` sblocca prima le richieste in attesa (come la scelta della mano iniziale): prima la resa poteva restare ferma dietro una richiesta senza risposta.
- Il client di oggi si scollega a fine partita, quindi sul PC non cambia niente finché non arriva il menu.
- Due prove nuove del ponte: due partite di fila con un solo avvio; un client che si chiude a fine partita e un altro che si collega e gioca la seconda.

## 0.6.0-alpha.1 — 09/12/2026

**Fase 7: il ponte dei mazzi** (Issue #22, primo blocco; parte invisibile, senza schermate nuove). Iniziata prima della prova della Fase 6 per scelta del responsabile, senza toccare il tavolo.

- Il ponte risponde ai messaggi dell'editor dei mazzi prima della partita: elenco dei tuoi mazzi Commander, apertura (anche di un precostruito, come copia da modificare), ricerca delle carte, controllo della legalità, salvataggio, cambio di nome ed eliminazione. Forma dei messaggi in `protocol/README.md`, sezione «Editor dei mazzi».
- Tutta la logica è di Forge: i mazzi stanno nella stessa cartella dell'editor Commander di Forge (un mazzo salvato qui si apre anche in Forge e viceversa); la ricerca usa il filtro dell'editor di Forge e, con i comandanti, solo le carte ammesse con loro; la legalità è quella di Forge, con le frasi tradotte in italiano. Chi ha il testo cercato nel nome viene prima.
- Un nome già usato non si sovrascrive senza conferma; i nomi che diventerebbero altri file sono rifiutati.
- «Nuova partita»: il messaggio `mazzi` porta anche i tuoi mazzi e `nuovaPartita` accetta `"origineTu": "utente"`. Il client li mostrerà con le schermate nuove, dopo il mockup.
- Sette prove nuove del ponte (in una cartella temporanea, mai nei mazzi veri).
- CI: il client di prova del ponte non si ferma più su un valore nullo di Forge (per esempio il nome di una carta a faccia in giù); prima la partita a 4 IA della CI falliva a caso con «JsonNull».

## 0.5.0-alpha.9 — 09/12/2026

**Segnalini sulle carte e chiusura della Fase 6** (Issue #40).

- Il client non disegnava i segnalini: l'oro di Dragon's Hoard, i +1/+1, la fedeltà dei planeswalker non si vedevano. Ora ogni tipo di segnalino è una pillola dorata in alto a sinistra sull'illustrazione («Oro 2», «+1/+1 3», «Fedeltà 4»), con i nomi in italiano per i tipi più comuni; ruota con la carta se è tappata.
- **Fase 6 chiusa**: il responsabile ha giocato una partita Commander a 4 contro tre IA fino alla fine. Prossimi passi annotati: pila più leggibile (Fase 7), cronistoria o riassunto dei turni delle IA (da progettare).

## 0.5.0-alpha.8 — 09/12/2026

**Correzione urgente: la partita a 4 restava bloccata all'avvio** (Issue #40).

- Quando vinci il lancio della moneta in una partita con più di due giocatori, Forge chiede chi deve iniziare «toccando il ritratto». I ritratti però stavano sotto la finestra di inizio partita, che blocca i clic: né i ritratti né OK funzionavano. Ora i giocatori sono pulsanti dentro la finestra («Tu», «IA 1»…): ne scegli uno e premi OK. Nella CI il pilota sceglie senza clic, per questo non si era visto; la prova ora disegna la scelta con dati finti e controlla i pulsanti.
- «1, hai vinto il lancio della moneta» al posto del tuo nome: la traduzione italiana di Forge usa «%s» dove l'inglese usa «{0}», e Forge non lo riempie. Il ponte, che già corregge gli apostrofi dei testi italiani, ora corregge anche questi segnaposti (solo nella sua copia dei testi; `forge/` non si tocca). Nuove prove del ponte.

## 0.5.0-alpha.7 — 09/12/2026

**Correzioni dalla prima partita a 4 del responsabile** (Issue #40).

- **La partita non si ferma più su Nascondere.** Spinerock Knoll (Nascondere 4) chiede di scegliere fra le prime quattro carte del grimorio: il client non disegnava carte che non stanno sul tavolo, quindi non c'era niente da cliccare e OK e Annulla restavano spenti. Ora le carte da scegliere fuori dal tavolo (grimorio, cimitero, esilio) compaiono in una finestra al centro, «Scegli fra queste carte (dal grimorio)»; si cliccano come sul tavolo. La freccia blu del bersaglio non si aggancia più a posti vecchi di carte che non sono disegnate.
- **Descrizione in un riquadro.** Il testo che spiega cosa sta succedendo ha un bordo e un titolo (la carta in gioco, o «Tocca a te»). Spariti i numeri interni delle carte («Poggio Spina Rocciosa (85)»), le righe con il solo trattino e il riepilogo tecnico della priorità («Priorità… Turno… Fase… Pila…»), che diventa una frase: cosa puoi fare e quale pulsante premere.
- **Nome e vita uniti.** Ogni avversario ha una targa con il nome e la vita accanto al ritratto; delle altre scritte resta solo «Mano N». I danni da comandante si vedono solo quando ci sono, in rosso, negli avversari, nel tuo lato e nell'1 contro 1.
- **Giro al posto del turno di Forge.** Forge conta un turno per ogni giocatore (a 4, il turno 11 è il terzo giro): ora si legge «GIRO N», anche nell'1 contro 1.
- **Meno carte sovrapposte.** Pedine e permanenti uguali (Cibo, Indizio, Tesoro, creature pedina con la stessa forza) stanno in un mucchio con «×N», come le terre. Chi attacca, blocca, ha segnalini o carte attaccate resta da solo.
- **A 4 si attacca come si blocca: prima la creatura, poi l'avversario.** Clic sulla tua creatura (contorno azzurro), poi sul ritratto dell'avversario o su un suo planeswalker. Un clic su una creatura che attacca la toglie dall'attacco. Con un solo avversario possibile resta il clic singolo.
- **Finestre «Ho visto» compatte**: grandi quanto le carte, centrate, con le carte più grandi.
- «Mazzi semplici»: la descrizione a sinistra non copre più la colonna di destra.
- CI: il pilota a 4 attacca con i due clic di una persona; la prova controlla che quella creatura attacchi davvero l'avversario scelto. Nuove prove: carte sceglibili sempre disegnate, testi di Forge ripuliti, conto dei giri.

## 0.5.0-alpha.6 — 09/12/2026

**Correzione della Fase 6: Profetizza e Sorveglia di nuovo chiedono a te** (Issue #40).

- Con il grimorio pieno Forge chiedeva Profetizza e Sorveglia con la finestra a trascinamento della sua interfaccia desktop (`manipulateCardList`), che il ponte non gestisce: le carte restavano tutte in cima senza chiederti niente. Il ponte ora spegne quella preferenza di Forge (solo in memoria) e Forge usa le domande che il client sa mostrare: carta per carta, o quali carte mettere in fondo.
- Trovato dalla CI: in una partita a 4 un'IA a caso ha fatto profetizzare il pilota e il client ha segnalato la richiesta non gestita. Nuova prova del ponte che controlla la preferenza.

## 0.5.0-alpha.5 — 09/12/2026

**Fase 6: «Nuova partita» con il numero di avversari** (Issue #40, quinto blocco; mockup «Nuova partita a più giocatori» approvato dal responsabile).

- Accanto a «Commander» (prima «Commander · 1 contro 1») si sceglie **Avversari 1, 2 o 3**. Con 1 la schermata è quella della Fase 5.
- Con 2 o 3 avversari, a destra ci sono i posti al tavolo nell'ordine dei turni: tu, poi IA 1, IA 2, IA 3. Ogni IA ha «A caso» (un precostruito diverso dal tuo e dagli altri) o «Scegli» (l'elenco a sinistra sceglie il suo mazzo; il posto che stai scegliendo è azzurro, e nell'elenco il mazzo ha l'etichetta «IA 2»).
- Il ponte controlla la scelta (da 1 a 3 avversari, mazzi dell'elenco) e apre la partita a più giocatori. L'ultima scelta, numero di avversari compreso, resta salvata sul PC.
- Nel riquadro di fronte, chi ha perso mostra «Eliminato» al posto di mano e grimorio: «(eliminato)» accanto al nome copriva le sue carte.
- CI: la partita a 4 parte dalla schermata «Nuova partita», come sul PC: Elven Empire per te, IA 1 a caso, Draconic Domination e Planeswalker Party scelti. Tre prove nuove del ponte (tre avversari scelti e a caso, sempre diversi; numero non valido).
- Dopo questo blocco la Fase 6 è completa nel codice: manca la tua prova sul PC.

## 0.5.0-alpha.4 — 09/12/2026

**Fase 6: attacchi a più giocatori** (Issue #40, quarto blocco; mockup «Commander a 4: attaccare un giocatore» approvato dal responsabile).

- **Scegli chi attacchi.** Mentre dichiari gli attacchi, l'avversario che stai attaccando adesso ha l'anello azzurro spesso; gli altri, che puoi scegliere, l'anello sottile. Tocchi il ritratto di un altro avversario (o un suo planeswalker) e le creature che tocchi dopo attaccano lui. All'inizio è il primo avversario, come in Forge. Alpha Strike (pulsante di Forge) attacca con tutto l'avversario scelto.
- Ogni attaccante ha la sua freccia verso il giocatore che attacca, anche durante i blocchi.
- **Blocchi.** Puoi bloccare solo chi attacca te o un tuo planeswalker: gli altri attaccanti hanno il velo e il clic «tua creatura → attaccante» vale solo per quelli che puoi bloccare.
- L'1 contro 1 resta com'era.
- Pilota della CI: a più giocatori, prima di attaccare tocca il ritratto di un avversario diverso da quello proposto, a rotazione.
- CI: la partita a 4 controlla che Forge accetti l'avversario scelto, che il combattimento mostri l'attacco verso di lui e che l'anello si veda; nuova foto «attacco-scelta-avversario».

## 0.5.0-alpha.3 — 09/12/2026

**Fase 6: il tavolo a 4** (Issue #40, terzo blocco; mockup «Commander a 4: tavolo e chi attacca chi» approvato dal responsabile).

- Con più di un avversario il client disegna il tavolo del mockup: un riquadro per avversario (a sinistra, di fronte, a destra, nell'ordine in cui giocano dopo di te), con ritratto, vita, nome, carte in mano, grimorio, cimitero, esilio, danni da comandante subiti da ciascuno, zona di comando e le sue carte in campo in piccolo (64×90). Il riquadro di chi è di turno ha il bordo oro.
- Al centro: «TURNO N» con l'ordine dei turni (chi è di turno in oro) e la fase con il nome di chi gioca. La pila sta accanto, al massimo tre righe visibili.
- Le creature avversarie che attaccano avanzano in uno spazio al centro, con la freccia verso chi attaccano.
- Il tuo lato: a sinistra nome, danni da comandante subiti da ogni avversario (si perde a 21 dallo stesso), ritratto con la vita, zona di comando, grimorio e cimitero; le tue creature grandi, terre e artefatti in piccolo, la mano sotto.
- Chi ha perso resta al suo posto, spento, con «(eliminato)»: a più giocatori la partita continua.
- Più carte nella zona di comando di un avversario (emblemi, due comandanti) si sovrappongono dentro il suo riquadro invece di uscirne.
- L'1 contro 1 resta com'era.
- Pilota della CI: a più giocatori attacca ogni volta che può; in blocco, se Forge non accetta la prima creatura (l'attaccante vola, ha minaccia…), prova le altre, e il blocco conta solo se Forge lo accetta.
- CI: una partita Commander a 4 (tu con Elven Empire, giocato dal pilota, contro tre IA) arriva alla fine con tutti i controlli del client (scritte che non coprono carte, attacco, pila, zona di comando…); se il client cambia, anche le foto del tavolo a 4 («a4-…»).
- Non ancora: scegliere quale avversario attaccare e bloccare solo chi attacca te (prossimo blocco); «Nuova partita» con il numero di avversari (blocco dopo). Fino ad allora il tavolo a 4 si vede solo avviando il ponte con `--avversari 3`.

## 0.5.0-alpha.2 — 08/12/2026

**Fase 6: le tre scelte che il ponte faceva al posto tuo** (Issue #36, secondo blocco; mockup «Le tre scelte che oggi fa il ponte» approvato dal responsabile).

- **Dividere danni o segnalini.** «Infligge 3 danni divisi come preferisci», segnalini da distribuire, scudi di prevenzione, mana di più colori: una finestra con una riga per bersaglio (carta piccola o ritratto, chi la controlla, la vita del giocatore), − e +, quanto resta da assegnare, «letale» quando una creatura ne riceve abbastanza. Conferma si accende solo con una divisione valida. Prima il ponte metteva tutto sul primo bersaglio.
- **Scegliere alcune carte di un elenco, in ordine.** «Profetizza 2» (quali carte vanno in fondo), stremare o arruolare gli attaccanti, «scegli fino a N carte» dal grimorio, scartare scegliendo da un elenco: due file, «Restano» e il gruppo con il nome di Forge; un clic sposta la carta e il numero dice l'ordine. Prima il ponte sceglieva tutto: con «Profetizza 2» mandava entrambe le carte in fondo senza chiedere.
- **Numeri oltre 9.** Per X (e per «quante volte») Forge dà un elenco da 0 a 9 più «Altro…»: ora la finestra del numero va oltre 9 con + o scrivendo il numero, e il ponte risponde da solo alla seconda domanda di Forge. Se Forge chiede comunque un numero da scrivere, c'è una finestra con il campo, − e + e Annulla. Prima X si fermava a 9.
- Le finestre dei numeri hanno − e + rotondi, non più allungati.
- CI: 11 prove nuove del ponte (divisioni valide e non valide, sottoinsiemi, «Altro…», numero scritto) e controlli delle tre finestre nel client, con le foto. Il pilota sa rispondere anche a queste richieste.

## 0.5.0-alpha.1 — 08/12/2026

**Fase 6: partita a 4 nel ponte** (Issue #40, primo blocco; ancora invisibile nel client).

- Il ponte gioca Commander a 4: `--avversari 3` mette tre IA contro di te, `--spettatore --avversari 3` fa giocare quattro IA. I mazzi delle IA che non scegli sono precostruiti a caso, diversi fra loro e dal tuo; `--mazzo-ia` accetta più nomi separati da `;`.
- Il client di prova conta byte, messaggio più grande e giocatori.
- CI: una partita Commander fra quattro IA arriva fino alla fine, in sottofondo mentre il client gioca le sue partite, senza informazioni nascoste. Prima misura: 82 turni in 8 minuti, 4,7 MB di messaggi.
- Il client Godot di oggi disegna un solo avversario: il tavolo a 4 arriva dopo il mockup.

## 0.4.0-alpha.9 — 08/12/2026

**Apostrofi nei testi italiani di Forge** (Issue #38, scelta del responsabile).

- Forge perdeva gli apostrofi dei testi italiani («Lintelligenza artificiale») e in circa 30 testi lasciava `{0}` al posto del nome della carta o del giocatore («Lanello tenta {0}»). Il motivo: Forge passa ogni testo a `MessageFormat`, dove un apostrofo da solo apre una parte «tra virgolette», e il file italiano non li raddoppia come quello inglese.
- All'avvio il ponte copia i testi italiani e inglesi di Forge in una cartella temporanea, con gli apostrofi raddoppiati, e li fa usare a Forge. `forge/` non si tocca. Forge ha già la sua correzione (PR Card-Forge/forge#11913, non ancora unita): quando arriva nel submodule, la copia si toglie.
- CI: due prove nuove del ponte («L'intelligenza», «L'anello tenta» con il nome, lettere accentate intatte, inglese uguale).

## 0.4.0-alpha.8 — 08/12/2026

**Correzioni dalla seconda partita Commander del responsabile** (08/12/2026, Issue #27).

- **Una mano diversa a ogni partita.** Il ponte partiva sempre con lo stesso seme (7), quindi il mazzo si mescolava sempre allo stesso modo: stessa mano, anche dopo il mulligan. Ora, senza `--seme`, il ponte sceglie un seme a caso e lo scrive nella sua finestra («Seme della partita: …»): con `--seme` e quel numero si rigioca la stessa partita. La CI passa `--seme 7`, così le sue partite restano uguali a ogni giro.
- **«Poni 1 carta in fondo al tuo grimorio».** La traduzione italiana di Forge non accorda il numero («Poni 1 carte»): il client corregge «1 carte» in «1 carta» nei testi delle richieste e della mano iniziale.
- **Forza 0 visibile.** Forge non manda i valori uguali a 0, quindi una creatura con forza 0 (Polygoyf con i cimiteri vuoti) non mostrava forza e costituzione. Ora ogni creatura le mostra, e un valore che manca vale 0 («0/1»).
- CI: il client controlla la correzione di «1 carte» (anche che «11 carte» resti com'è) e che una creatura senza forza mostri «0/1», piccola e ingrandita.

## 0.4.0-alpha.7 — 08/12/2026

**Correzioni dalla prima partita Commander del responsabile** (08/12/2026, Issue #27).

- **Niente più finestra di carte coperte all'avvio.** Forge mostrava l'elenco delle carte che l'IA «non è in grado di giocare bene», che sono carte del grimorio dell'avversario: nel client si vedevano coperte. Non è una mossa della partita e svela carte dell'avversario, quindi il ponte lo spegne (regola `warnAboutAICards` di Forge).
- **Testo intero nella carta ingrandita.** Forge separa i paragrafi con due a capo, che occupavano lo spazio delle righe dopo («Choose one —» e basta). Ora i paragrafi vanno su righe singole e, se il testo è lungo, l'illustrazione si accorcia (fino a 96 punti) e poi il carattere rimpicciolisce.
- **Righe del campo come in Arena.** Gli artefatti e gli incantesimi che non sono creature vanno nella fila delle terre, dopo uno stacco, non più fra le creature. Equipaggiamenti e aure attaccati a una carta stanno dietro di lei e ne spuntano a destra. Le file compresse non sforano più sulla pila e sul testo della richiesta.
- **Pedine con l'illustrazione.** Il ponte manda il percorso Scryfall anche per le pedine (stesso modo di Forge: set delle pedine, per esempio «tcmr»).
- **Illustrazioni più veloci.** Fino a 4 download insieme (prima uno alla volta), sempre al massimo 10 richieste al secondo a Scryfall. Appena scegli il mazzo, il ponte manda i percorsi delle illustrazioni del tuo mazzo (messaggio `precarica`) e il client le scarica in anticipo, dopo le carte che servono subito. Le immagini restano sul PC: alla seconda partita con lo stesso mazzo non si scarica nulla.
- CI: prove del ponte per le pedine e per l'elenco da preparare. Il client controlla il testo intero nella carta ingrandita, le carte attaccate, i tipi nelle due file, che le file restino nel loro spazio, che le pedine abbiano il percorso dell'illustrazione, che le carte giocate fossero fra quelle preparate e che l'elenco dell'IA non arrivi più.

## 0.4.0-alpha.6 — 08/12/2026

**Fase 5: schermata «Nuova partita»** (Issue #21, parte 1; mockup approvato l'08/12/2026, tavola «Fase5NuovaPartita»).

- Avviando con `GIOCA.bat` non parte più subito la partita con i mazzi semplici: si apre la schermata **«Nuova partita»**. Due formati: **Commander · 1 contro 1** e **Mazzi semplici (prova)**.
- Commander: l'elenco dei **184 mazzi precostruiti** inclusi in Forge, dal più recente, con set, anno, pallini dei colori e la miniatura del comandante, che Scryfall scarica solo per le righe che si vedono. In cima c'è la ricerca per nome, comandante o set e il filtro dei colori W U B R G. A destra il comandante del mazzo scelto, in grande, con nome del set, numero di carte, colori e comandante.
- Avversario: **«Mazzo a caso»** (un altro precostruito, diverso dal tuo, che vedi a inizio partita nella sua zona di comando) oppure **«Scegli il mazzo»**: l'elenco a sinistra passa a scegliere il suo, con il bordo azzurro e l'etichetta «IA».
- «Inizia la partita» manda la scelta al ponte, che controlla che i mazzi siano nell'elenco e apre la partita. Il client si ricorda l'ultima scelta sul PC.
- Ponte: senza `--mazzo-umano` e `--mazzo-ia` manda l'elenco (messaggio `mazzi`) e aspetta la scelta (`nuovaPartita`). Con le opzioni parte subito come prima. Protocollo in `protocol/README.md`.
- Corretto: nella carta ingrandita il testo lungo non andava a capo e usciva dalla carta.
- CI: cinque prove nuove del ponte (elenco, scelta valida, avversario a caso mai uguale al tuo, mazzi semplici, scelte non valide rifiutate). Le partite semplice e Commander del pilota passano dalla schermata: ricerca, colori, scelta, «Inizia la partita». Una foto nuova.

## 0.4.0-alpha.5 — 08/12/2026

**Fase 5: ordine delle abilità e mano iniziale** (mockup approvato l'08/12/2026, tavola «Fase5Finestre», 2 e 3).

- **Ordinare le abilità innescate insieme** (e le carte da rimettere in cima al grimorio): finestra con le carte in fila, il numero del posto sopra ciascuna e il testo dell'abilità sotto. Si trascina una carta su un'altra per scambiarle, oppure si usano ◀ e ▶. La prima a sinistra si risolve per prima. «Ordine predefinito» rimette l'ordine proposto da Forge. Prima il ponte usava sempre l'ordine di Forge senza chiedere.
- **Mano iniziale grande al centro**: prima del primo turno (chi inizia, «Vuoi tenere la mano?», carte da mettere in fondo dopo un mulligan) la mano si vede grande sopra il tavolo oscurato, con i pulsanti di Forge («Tieni», «Mulligan»). La carta scelta per il fondo del grimorio si abbassa e ha il contorno verde.
- Protocollo: la richiesta `order` (vedi `protocol/README.md`).
- CI: quattro prove nuove del ponte sull'ordine (tutto, ordine ricordato, risposta incompleta che fa ripartire la richiesta, sottoinsieme che resta a Forge). Il client controlla che la mano iniziale si veda al centro durante la partita, prova ◀ ▶, lo scambio e «Ordine predefinito», e con una mano finta che la carta scelta si abbassi. Due foto nuove.

## 0.4.0-alpha.4 — 08/12/2026

**Fase 5: finestre di scelta** (mockup approvato l'08/12/2026, tavola «Fase5Finestre», Issue #27).

- Le richieste di Forge si aprono in una **finestra grande al centro**, sopra il tavolo oscurato. La forma dipende da cosa si sceglie:
  - **carte** (cercare nel grimorio, scegliere una creatura...): le carte vere con l'illustrazione, in una griglia che scorre. Con più di 12 carte compare «Cerca per nome…». La carta scelta ha il contorno verde con ✓; il mouse sopra la ingrandisce come sul tavolo.
  - **numero** (quanto vale X): − e + fra il minimo e il massimo che dà Forge, il valore grande al centro, «Annulla» quando si può non scegliere;
  - **carte rivelate**: le carte e un solo pulsante, «Ho visto»;
  - **modalità e altri testi**: riquadri grandi con il testo intero, verdi quando scelti;
  - **domande sì/no**: un clic risponde, con le carte coinvolte sopra.
- Il pulsante oro dice quante ne hai scelte: «Conferma · 1 di 1», «Conferma · 2 (da 1 a 2)».
- CI: il client disegna con dati fissi ogni forma e ne prova i comandi: la scelta, la ricerca che nasconde le carte sbagliate, − e + che non superano i limiti né toccano «Altro numero», «Ho visto», il sì/no. Quattro foto nuove per la revisione.

## 0.4.0-alpha.3 — 08/12/2026

**Fase 5: bersagli e scelte sul tavolo** (mockup approvato l'08/12/2026, Issue #27).

- Quando Forge ti chiede di toccare carte o giocatori (bersagli, carte da sacrificare...), **le scelte valide brillano in azzurro** e le altre carte in campo hanno la **cornice velata**. Le terre non si velano, come nel mockup. Il velo lascia libera l'illustrazione, perché Scryfall non permette di scurirla.
- **Freccia tratteggiata azzurra** dalla magia che stai lanciando alla scelta valida sotto il mouse. Le frecce di combattimento restano senza tratteggi.
- Nella pila, la riga della magia che chiede la scelta ha l'etichetta azzurra «sceglie il bersaglio» (o «aspetta la tua scelta» se è dell'avversario). Una magia sulla pila che puoi scegliere, per esempio da neutralizzare, brilla e si tocca.
- Sotto la richiesta di Forge compare «Le scelte valide sono in azzurro.»
- CI: a ogni ridisegno con una scelta sul tavolo il client controlla che ogni carta valida brilli e che il velo sia solo sulle carte giuste. Controlla anche che il velo non copra mai l'illustrazione, che il tratteggio arrivi alla punta e che la freccia trovi la carta sotto il mouse. Due foto nuove per la revisione: la prima scelta vera e la freccia.

## 0.4.0-alpha.2 — 08/12/2026

**Fase 5, prima parte visibile** (mockup approvato l'08/12/2026, Issue #27).

- **Zona di comando:** riquadro dorato con il tuo comandante accanto al grimorio e quello dell'avversario in alto, con la **tassa** sotto (+2 per ogni volta che l'hai già lanciato). Clic sul comandante: lo lanci, come una carta in mano. Quando è in campo il riquadro dice «Vuota» e la tassa resta visibile. Il comandante che torna nella zona ci vola dentro.
- **Danni da comandante** sotto il nome di ogni giocatore («ricevuti: 9 di 21», in rosso appena sono più di zero).
- **Pila leggibile:** una riga per oggetto, dall'alto (la prima si risolve per prima, bordo dorato), con la carta in piccolo, di chi è, cosa fa e i bersagli. Abilità innescate e attivate in grigio con l'etichetta; la carta che stai pagando va in cima con «in pagamento». Al massimo quattro righe, poi «…e altri N sotto». Il mouse su una riga ingrandisce la carta.
- **Correzione:** quando Forge ti chiede di toccare una carta senza OK (per esempio «sacrifica un artefatto»), il client diceva «Tocca all'avversario…» e la partita restava ferma. Ora mostra la richiesta e aspetta il tuo clic.
- Il tuo esilio è sotto il grimorio, perché accanto c'è la zona di comando.
- CI: nella partita Commander il pilota lancia il comandante dalla zona di comando; il client controlla che le due zone di comando si vedano, che la tassa salga e disegna una pila finta di sei oggetti (tre righe più «…e altri 3 sotto», dentro il suo spazio). Le foto per la revisione si fanno ora con la partita Commander.

## 0.4.0-alpha.1 — 08/12/2026

**Inizio della Fase 5** (Issue #27): prime correzioni trovate facendo giocare al pilota una partita Commander vera.

- **Partita Commander dal ponte:** opzioni `--mazzo-umano` e `--mazzo-ia`, con un file `.dck` o il nome di un mazzo Commander precostruito di Forge. Se entrambi hanno un comandante, si gioca con le regole Commander. Serve alla CI e, più avanti, alla schermata «Nuova partita».
- **La partita Commander non si blocca più all'avvio.** Forge mostra le carte che l'IA non sa giocare con una scelta «solo da vedere», e il ponte la ripeteva all'infinito. Ora si chiude con OK.
- **Controllo delle informazioni nascoste più preciso:** una carta del grimorio o della mano dell'avversario con il nome non è un errore se Forge dice che puoi guardarla (cercare nel grimorio, carte rivelate). Prima segnalava 168 falsi allarmi a partita.
- Il pilota automatico sceglie bersagli e carte sul tavolo, quando OK da solo non basta.
- Il controllo del passaggio automatico guarda le fermate di Forge, non le azioni del pilota, che potevano partire da uno stato vecchio. Il controllo del suono di attacco ripetuto aspetta la pausa del suono se la partita finisce con un attacco.
- CI: quarta partita, Commander, giocata dal pilota con tutti i controlli (circa 90 secondi).

## 0.3.0-alpha.7 — 08/12/2026

**Passaggio automatico della priorità** (scelta del responsabile dell'08/12/2026).

- Nuovo pulsante **Priorità** in alto a sinistra, sotto Animazioni: *Automatica* (predefinita) o *Completa*, salvato sul PC.
- Con *Automatica*, quando non hai niente da giocare Forge passa da solo: niente più OK a ogni magia dell'IA o a ogni fase vuota. Usa la preferenza di Forge «passa se non hai azioni», per il solo giocatore del client.
- Protocollo: nuovo comando `passaggioAutomatico`.
- CI: il pilota gioca con *Automatica* e il client controlla che non venga mai fermato senza niente da giocare.

## 0.3.0-alpha.6 — 08/12/2026

Correzioni dopo la prova del responsabile con carte illustrate e suoni (Issue #13).

- **La carta lanciata si vede davvero mentre paghi.** Pagando a mano (scegliendo la terra), Forge toglie la carta dalla mano ma la segna sulla pila solo a pagamento finito: la carta spariva. Ora il client mette nella pila la carta di cui parla la richiesta di pagamento. La prova automatica paga con Auto e non lo vedeva: adesso controlla a ogni pagamento che la carta sia nella pila.
- **Suono di attacco nuovo:** un fendente di lama (Kenney, RPG Audio, CC0) al posto del ventaglio di carte. Suona per ogni attaccante che dichiari, anche se lo togli e lo rimetti.
- **Niente più scritte sopra le carte.** Turno e fase vanno nella colonna di sinistra, con gli avvisi di Forge; pila e testo della richiesta nella colonna di destra, con il testo che va a capo invece di uscire dallo schermo. La prova automatica controlla a ogni ridisegno che nessuna di queste scritte copra una carta o esca dallo schermo.
- **La finestra si apre massimizzata**, così la mano non finisce sotto il bordo dello schermo.

## 0.3.0-alpha.5 — 07/12/2026

**Carte illustrate e suoni** (Issue #13, mockup approvato il 07/12/2026).

- Le carte hanno la nuova cornice: nome e costo in alto, l'illustrazione di Scryfall, tipo, forza e costituzione, il nome dell'illustratore. Sono un po' più grandi: 96×134 (prima 84×118); le file del tavolo sono state risistemate e il nome dell'avversario sta accanto al suo ritratto.
- La carta ingrandita al passaggio del mouse mostra illustrazione, testo intero, illustratore e copyright.
- Le carte tappate scuriscono solo la cornice: Scryfall vieta di scurire le illustrazioni.
- Sei suoni base di Kenney (CC0): pescare, giocare, tappare, attaccare, perdere vita, creatura che muore. Pulsante **Suoni** accanto ad Animazioni: normali, bassi o spenti.
- Il ponte manda anche il nome dell'illustratore (`Artista`).
- CI: controlli del disegno con l'illustrazione e della carta ingrandita, conteggio dei suoni, foto della carta ingrandita.

## 0.3.0-alpha.4 — 07/12/2026

Prima parte delle illustrazioni (Issue #13, piano grafico approvato il 07/12/2026). Ancora nulla di visibile sul tavolo.

- Il ponte aggiunge allo stato di ogni carta visibile l'indirizzo della sua illustrazione su Scryfall, calcolato da Forge. Le carte coperte non lo ricevono mai.
- Il client sa scaricare le illustrazioni una volta sola e tenerle sul PC, rispettando i limiti di Scryfall; senza rete la carta resta com'è.
- CI: la partita del ponte controlla che gli indirizzi arrivino e siano ben formati; il client controlla percorsi, cache e lettura delle immagini senza usare la rete.

## 0.3.0-alpha.3 — 07/12/2026

Correzioni dopo la prima partita del responsabile con frecce e animazioni (Issue #13).

- **La carta lanciata non sparisce più.** Mentre paghi il mana, la creatura che hai lanciato vola dalla mano alla pila, a destra, e resta lì intera finché non si risolve; se annulli, torna in mano. Anche la carta dell'IA si mostra al centro già quando viene lanciata, poi va nella pila.
- **Scegli tu chi bloccare.** Con più attaccanti, Forge preselezionava il primo e il blocco finiva lì. Ora: clic sulla tua creatura (bordo azzurro), poi sull'attaccante che deve bloccare; un secondo clic sulla tua creatura annulla. Per spostare un blocco basta rifare i due clic.
- **Frecce più pulite.** Niente più scritte sulle frecce né frecce tratteggiate: se un attaccante è bloccato si vede solo la freccia azzurra del bloccante. Il danno in arrivo resta sulla vita.
- CI: controllo fisso dei clic che il blocco in due clic manda a Forge; il movimento verso la pila deve partire almeno una volta; nuova foto della carta nella pila durante il pagamento.

## 0.3.0-alpha.2 — 07/12/2026

- **Il tavolo racconta cosa succede** (Issue #13, mockup approvato il 07/12/2026). Frecce di combattimento: rossa dall'attaccante a chi subisce il danno, tratteggiata se l'attacco è bloccato, azzurra dal bloccante all'attaccante; nel turno dell'IA compaiono una alla volta. Gli attaccanti avanzano verso il centro, i bloccanti si mettono davanti all'attaccante che bloccano, sulla vita compare il danno in arrivo.
- Movimenti brevi: la carta giocata vola dalla mano al suo posto con un alone dorato; quella dell'IA esce coperta, si gira al centro in grande per 0,6 s (un clic salta) e resta con un alone rosso finché non agisci; tappare e stappare ruotano la carta; la carta pescata vola dal grimorio alla mano; la creatura che muore scivola nel cimitero; il danno vola sulla vita, che trema.
- Pulsante **Animazioni** in alto a sinistra: normali, veloci o spente. La scelta resta salvata.
- Le strisce ATTACCA e BLOCCA lasciano il posto alle frecce.
- CI: la partita da spettatore gira con le animazioni spente, quella del pilota con le animazioni normali e controlla che ogni tipo di movimento sia partito; due foto nuove, a metà di una carta dell'IA e con le frecce.

## 0.3.0-alpha.1 — 06/12/2026

- **Si gioca.** Il ponte apre una partita tu contro l'IA (mazzi semplici rosso e bianco) e riceve i tuoi clic: giocare terre, lanciare creature, pagare il mana, attaccare, bloccare, passare. La partita IA contro IA resta disponibile con `--spettatore`.
- Protocollo v1: messaggi per la richiesta in corso, i due pulsanti e le carte giocabili; richieste a scelta e divisione del danno con risposta controllata dal ponte; comandi del client.
- Client: testo della richiesta e pulsanti in basso a destra (barra spaziatrice = pulsante principale), clic su carte e ritratti, bordi per carte giocabili, selezionabili e scelte, strisce ATTACCA e BLOCCA, riquadro per le domande di Forge e per dividere il danno, riserva di mana accanto al ritratto.
- Forge parte in italiano; stop di fase come le impostazioni predefinite di Forge.
- CI: una partita intera giocata dal pilota automatico dentro il client, con il controllo delle informazioni nascoste messaggio per messaggio; prove delle richieste del ponte senza partita.

## 0.2.0-alpha.2 — 29/11/2026

- `AVVIA_PONTE.bat` trova Maven anche quando IntelliJ IDEA è installato in un'altra cartella; se non lo trova affatto, usa il Maven Wrapper del progetto (`mvnw.cmd`), che scarica Maven da solo la prima volta.
- Il progetto Godot dichiara la versione 4.7 invece della 4.4: Godot 4.7 non chiede più di convertirlo all'apertura.

## 0.2.0-alpha.1 — 29/11/2026

- Primo client grafico, in Godot: si collega al ponte e disegna il tavolo 1 contro 1 come nel mockup approvato. Avversario in alto, tu in basso, vita ben visibile, grimorio e cimitero ai lati, solo la fase in corso al centro, pila a destra.
- Terre uguali raggruppate in un mucchio con il numero; carte tappate ruotate con il loro spazio; carta ingrandita al passaggio del mouse; riquadro con il vincitore a fine partita.
- `AVVIA_PONTE.bat`: avvio del ponte su Windows con doppio clic, trova da solo Java e il Maven di IntelliJ.
- Il ponte aspetta il client fino a 10 minuti e la partita può durare fino a un'ora.
- La CI segue una partita intera con il client senza finestre e ne scatta due foto.

## 0.1.0-alpha.1 — 29/11/2026

- Primo eseguibile: il ponte. Avvia Forge senza finestre, gli fa giocare una partita IA contro IA e la trasmette in JSON su WebSocket, solo su questo PC.
- Le carte che il giocatore non può vedere (mano, grimorio) arrivano senza nome né testo.
- Client di prova a riga di comando che stampa la partita in modo leggibile.
- La CI gioca una partita completa a ogni modifica e controlla che non escano informazioni nascoste.

## 0.0.0 — 29/11/2026

- Impostazione del progetto: Forge come submodule, documentazione, modelli di Issue e PR, CI `Verifica`. Nessun eseguibile.
