# Stile grafico di FRG_ENHANCED

Regole per disegnare l'interfaccia in modo coerente, dal menu al tavolo. Vale per ogni schermata nuova e per ogni modifica grafica. Issue di riferimento: #54.

> **Stato:** direzione scelta dal responsabile il 10/12/2026: **«Tavolo di casa»** (sezione 3), con i caratteri «Penna a feltro» (Kalam + Source Sans 3). Si applica nella Fase 8 (Issue #68). Le tavole approvate sono sul canvas «FRG_ENHANCED — Stile: tre mondi», tavole CasaTavolo, CasaPezzi e CasaCaratteri.
>
> **Cambio di direzione (18-19/12/2026):** il responsabile vuole una grafica più bella partendo dal suo concept fantasy; «Tavolo di casa» non è più un vincolo. Il tavolo della partita passa per primo, in 3D (sezione 3bis, Issue #114); menu e mazzi dopo, con un loro mockup (Issue #124, dal 23/12/2026). Le regole delle sezioni 1, 2, 6 e 9 (token in `stile.gd`, controllo in CI, stati con una forma oltre al colore) valgono anche per lo stile nuovo.
>
> **Decisione del 19/12/2026 (responsabile):** la grafica nuova è **identica al mockup** `docs/mockup/tavolo-3d.dc.html` («più moderna, più pulita, dà meno fastidio e fa risaltare la parte 3D»). Lo stile «Tavolo di casa» (carta a righe, tappetini di jeans, nastro di carta, evidenziatore giallo, segnapunti a quaderno, caratteri Kalam e Source Sans 3) **si abbandona**: dalla 0.7.0-alpha.40 il tavolo classico non esiste più; dalla 0.7.0-alpha.47 (Issue #124) sono nello stile nuovo anche menu, «Nuova partita», mazzi ed editor, e legno e tappetini non ci sono più. Quello che il mockup non mostra (finestre, cronistoria, menu) si disegna con le stesse forme: pannelli scuri, filo d'ottone, titoli in Alegreya.

## 1. La regola d'oro

**Ogni colore, carattere, misura e durata dell'interfaccia esiste in un posto solo: `client/script/stile.gd`.** Le schermate lo usano per nome (`Stile.AZIONE`, `Stile.TESTO_M`), non scrivono mai un valore a mano. Uno stile coerente non si ottiene con la buona volontà: si ottiene rendendo impossibile l'incoerenza, con un controllo in CI.

### Perché serve adesso

Fotografia del client al 09/12/2026, **prima del passo 1** (branch della Fase 7, `funzione/26-pile-mana`):

| Cosa | Quanti valori diversi | Esempio di incoerenza |
| --- | --- | --- |
| Colori scritti a mano | **74**, in 9 file | sfondo `#16261d` in `tavolo.gd` e `#16251c` in `nuova_partita.gd`; oro `#f2b84b` e `#d6b25e`; azzurro `#7fd3ff` e `#7fb0d9` |
| Taglie di carattere | **circa 16** (da 9 a 56) | 12 e 13 usate quasi indifferentemente |
| Raggi degli angoli | **13** | 8, 9, 10, 11, 12, 14 per pannelli simili |
| Caratteri | 1, quello di riserva di Godot | il grassetto è simulato con un contorno (`Ui.testo`) |
| Colori del mana | definiti 3 volte (`Mana.FONDI`, `Ui.PALLINI`, `CartaVista.COLORI`) | rischio di divergere alla prima modifica |

Il passo 1 (PR #62, 10/12/2026) ha già portato tutti i colori in `stile.gd` e `mana.gd`, con i valori di prima. Restano da fare caratteri, taglie, raggi e il cambio di direzione.

Nessuno di questi è un errore grave da solo. Insieme spiegano perché ogni schermata «sembra un po' diversa»: ogni nuova schermata ha copiato i colori della precedente e li ha ritoccati.

## 2. Come si applica nel codice

Il client costruisce tutta l'interfaccia da codice GDScript (nessuna scena disegnata nell'editor), con renderer Compatibility e finestra base 1440×900. Lo stile segue la stessa strada: niente editor di temi, tutto da codice e verificabile in CI.

### 2.1 Tre livelli di token

1. **Primitivi** — la tavolozza grezza: `NOCE`, `NEOPRENE`, `EVIDENZIATORE`… Solo `stile.gd` li usa.
2. **Semantici** — il significato: `FONDO_TAVOLO`, `TESTO`, `AZIONE`, `BERSAGLIO`, `PERICOLO`. **Le schermate usano solo questi.** Cambiare direzione di stile = cambiare a quale primitivo punta ciascun semantico, senza toccare le schermate.
3. **Componenti** — i pezzi già pronti: `Pezzi.pulsante()`, `Pezzi.principale()`, `Pezzi.finestra()`… in `client/script/pezzi.gd` (dalla 0.7.0-alpha.47 al posto di `ui.gd` e `casa.gd`).

È lo stesso metodo dei design system aperti (Material 3, Radix): si prende il **metodo**, non l'aspetto.

### 2.2 Il file `client/script/stile.gd`

Forma prevista alla fine della Fase 8, con i valori di «Tavolo di casa». Oggi `stile.gd` usa ancora i nomi del passo 1 (`SFONDO_TAVOLO`, `ORO`…): cambiano nome e valore schermata per schermata, con una PR per blocco.

```gdscript
## Unica fonte dello stile grafico (docs/STILE_GRAFICO.md). Le schermate usano solo i nomi semantici.
class_name Stile
extends RefCounted

# --- Materiali del tavolo ---
const LEGNO := Color("#4a3424")       # il tavolo di noce sotto tutto
const TAPPETINO := Color("#2b333a")   # neoprene di ogni giocatore, finestre, pannelli
const CUCITURA := Color("#b9a57c")    # bordo cucito dei tappetini
const FOGLIO := Color("#f1ead8")      # segnapunti, cartoncini delle richieste
const MATITA := Color("#2f2e2c")      # scritte sul foglio

# --- Significati ---
const TESTO := Color("#efe8d8")
const TESTO_SPENTO := Color("#bdb5a3")
const AZIONE := Color("#ffe14d")      # evidenziatore: ciò che puoi fare adesso
const BERSAGLIO := Color("#ff5fa2")   # cerchio rosa: bersagli validi, scelta in corso
const PERICOLO := Color("#c62f2a")    # penna rossa sul foglio: danni, attacchi
const PERICOLO_CHIARO := Color("#ff8f80")  # lo stesso sul tappetino scuro
const SUCCESSO := Color("#9ccf8f")    # mazzo pronto, scelta confermata

# --- Caratteri ---
const CARATTERE := preload("res://caratteri/SourceSans3-Regular.ttf")
const CARATTERE_FORTE := preload("res://caratteri/SourceSans3-Semibold.ttf")
const CARATTERE_PENNA := preload("res://caratteri/Kalam-Bold.ttf")  # solo segnapunti e nastro dei turni
const TESTO_XS := 11
const TESTO_S := 13
const TESTO_M := 15
const TESTO_L := 18
const TESTO_XL := 24
const NUMERO := 40

# --- Forme ---
const RAGGIO_TAPPETINO := 22
const RAGGIO_CARTA := 5
const RAGGIO := 8

# --- Movimento (secondi) ---
const RAPIDO := 0.12
const NORMALE := 0.22
const LENTO := 0.40


## Tema Godot costruito dai token, applicato una volta alla radice dell'interfaccia.
static func tema() -> Theme:
	var t := Theme.new()
	t.default_font = CARATTERE
	t.default_font_size = TESTO_S
	t.set_color("font_color", "Label", TESTO)
	# ... stilebox di Button, Panel, LineEdit; varianti «PulsanteAzione», «PulsantePericolo»
	return t
```

Due strumenti, ciascuno per il suo lavoro:

- **`Theme` di Godot** per i controlli standard (`Button`, `Label`, `LineEdit`, `Panel`), con le *variazioni di tipo* per le varianti (`PulsanteAzione`, `PulsantePericolo`). Si applica una volta alla radice: ogni controllo nuovo nasce già nello stile giusto, senza `add_theme_*_override` sparsi.
- **Costanti `Stile.*`** per ciò che si disegna a mano (`_draw`, frecce, carte, icone di mana).

### 2.3 Il controllo in CI (cosa rende la regola vera)

Fatto con la PR #62: `strumenti/controlla-colori.sh`, nella CI `Verifica`, fallisce se uno script del client scrive un colore a mano (`Color("#…")`, `Color(0.1, …)`, `Color8`, `Color.html`…) fuori da `stile.gd` e `mana.gd`. **Nessuna eccezione**: i colori fuori posto sono zero e devono restare zero.

Stesso trattamento, più avanti, per le taglie di carattere scritte come numero (`"font_size", 13`).

### 2.4 Caratteri inclusi nel client

Due famiglie con licenza **SIL OFL 1.1** in `client/caratteri/`, con la licenza e la fonte accanto ai file (come `client/suoni/FONTI.md`). Dalla 0.7.0-alpha.40 sono **Alegreya** e **Alegreya Sans** (sezione 3bis). Quelle che seguono, scelte dal responsabile il 10/12/2026 («Penna a feltro»), sono state tolte con il tavolo classico:

- **Source Sans 3** (Adobe) per tutta l'interfaccia: nomi, pulsanti, finestre, testo delle carte. Ha un vero semigrassetto e un vero grassetto, quindi sparisce il grassetto simulato con il contorno di `Ui.testo`.
- **Kalam** (Indian Type Foundry) **solo** dove nella realtà si scriverebbe a mano: i numeri del segnapunti (vita, danni da comandante) e il nastro dei turni. Mai nei pulsanti, mai nei testi lunghi: è la cosa che dà il carattere, e funziona solo se resta rara.

Scartati: Shantell Sans e Atkinson Hyperlegible Next («un po' bambinesco», 10/12/2026).

### 2.5 Trame

Solo il tavolo dipinto (sezione 3bis), fatto da noi. Fino alla 0.7.0-alpha.45 legno e tappetini prendevano la grana da due foto CC0; con lo stile del tavolo 3D sono state tolte.

## 3. Direzione: «Tavolo di casa»

> **Superata** il 19/12/2026 (sezione 3bis) e tolta dalla partita con la 0.7.0-alpha.40. Resta qui per sapere da dove si viene; i colori della sezione 4 valgono solo per le schermate dei menu.

**L'idea.** Una partita Commander vera si gioca su un tavolo di casa: ognuno ha il suo tappetino di neoprene con il bordo cucito, la vita si segna a penna su un blocchetto, chi deve agire lo si capisce perché tutti guardano lui. L'interfaccia è quel tavolo visto dall'alto: non un'app con un tema «fantasy», ma oggetti che chiunque abbia giocato al tavolo riconosce.

Scelta dal responsabile il 10/12/2026 fra tre mondi (I Tavolo di casa, II Astrolabio, III Cartone fustellato): «mi piacciono i tappetini, come se giocassimo davvero». Le direzioni A/B/C del 09/12 sono state scartate perché erano tre tavolozze sullo stesso schema, senza un mondo.

**I materiali** (e niente altro):

| Materiale | Dove | Token |
| --- | --- | --- |
| Legno di noce, venatura leggera | sotto tutto: tavolo, sfondo di menu e schermate | `LEGNO` |
| Neoprene scuro con cucitura tratteggiata | lo spazio di ogni giocatore; finestre e pannelli | `TAPPETINO`, `CUCITURA` |
| Foglio a righe del blocchetto | segnapunti, cartoncino della richiesta in corso | `FOGLIO`, `MATITA` |
| Evidenziatore giallo | ciò che puoi fare adesso (carte giocabili, pulsante OK) | `AZIONE` |
| Pennarello rosa | bersagli: un contorno rosa dritto attorno alla carta o al giocatore | `BERSAGLIO` |
| Penna rossa | danni e attacchi: numeri cancellati e riscritti, sottolineatura | `PERICOLO` |
| Nastro di carta | ordine dei turni, attaccato sul bordo del tavolo | `FOGLIO`, `CARATTERE_PENNA` |

**L'elemento che si ricorda: il segnapunti.** Ogni giocatore ha un foglietto a righe con il margine rosso: la vita attuale grande, scritta in Kalam; quelle vecchie barrate sopra; sotto, i danni da comandante come stanghette («danni da IA 2: ||||»). Quando la vita cambia, il numero vecchio si barra e il nuovo si scrive (0,4 s). È l'unico punto «audace» dello stile: tutto il resto è quieto.

**Solidità prima del gesto** (prova del responsabile sulla 0.7.0-alpha.11, 10/12/2026: «va bene la grafica carina ma deve dare sensazione di solidità»): pulsanti, contorni delle carte e riquadri sono **dritti**, con gli angoli uguali. Il tocco a mano resta solo nelle decorazioni: il segnapunti e il nastro della fase.

**Cosa non cambia:** layout del tavolo, misure delle carte, cornice delle carte (approvata il 07/12), icone e colori del mana.

**Cosa si evita** (i segni tipici della grafica generata, vedi la skill in sezione 11): texture fotografiche, ombre morbide grigie uguali dappertutto, etichette in MAIUSCOLO, carte-pannello tutte uguali, un solo colore acido su fondo nero.


## 3bis. Direzione dal 19/12/2026: il tavolo 3D caldo

**L'idea.** Il concept del responsabile: un tavolo di legno scuro con il feltro, visto da chi siede al suo posto. Gli avversari siedono intorno (a sinistra, di fronte, a destra) e le loro carte sono appoggiate sul tavolo, in prospettiva; tutto quello che si legge e si tocca spesso (ritratti con la vita, pila, mano, «Passa») sta dritto sopra il tavolo. Mockup approvato: `docs/mockup/tavolo-3d.dc.html`.

**Come è fatto in Godot.** Il piano del tavolo è una scena 3D vera: una telecamera inclinata di 36° inquadra un piano su cui sono disegnati feltro, riquadri, carte e frecce, come nel mockup. Le carte restano quelle di `carta_vista.gd`, disegnate sul piano; il clic sul piano si traduce nel punto della carta. Ciò che sta sopra il tavolo è interfaccia 2D normale.

**Materiali e colori** (valori del mockup; diventano token di `stile.gd` con il blocco che li usa):

| Cosa | Colore | Note |
| --- | --- | --- |
| Sfondo intorno al tavolo | da `#3a2818` a `#120d09`, sfumato | sobrio, nessun disegno |
| Tavolo | una mappa dipinta a pennellate (`client/tavoli/`) | dal 26/12/2026 (sotto, «La mappa») |
| Ottone (cornici, titoli) | `#c9a35a`, chiaro `#e2c27e` | anche il riquadro della zona di comando |
| Testo chiaro | `#f1e6cf`, secondario `#cdbd9c` | |
| Colori dei giocatori | Tu `#6fc24f`, primo avversario `#5b9be0`, secondo `#f0dfa8`, terzo `#e8603a` | bordo luminoso e ritratto di chi è di turno |
| Attacco | arancio `#f2994a` | frecce e costa del difensore tratteggiata |
| Blocco | rosso `#ff5a4e` | freccia del bloccante e contorno |
| Pulsante principale | `#c4621f`, bordo `#f4c98a` | |

**La schermata di caricamento (25/12/2026).** Il responsabile ha bocciato il tavolo vuoto con il riquadro nero e non vuole una barra: la rosa dei venti del tavolo si riempie di luce gialla, una punta alla volta in senso orario, sullo sfondo del menu. Qui la luce c'è perché dice a che punto è il caricamento; sul tavolo la rosa resta spenta. Una riga sola, «Preparo il gioco…», e dopo dieci secondi «La prima volta può volerci un minuto.».

**La mappa (26/12/2026).** Il responsabile ha voluto togliere del tutto i tappetini e delimitare le aree «in maniera più fantasiosa», per leggere meglio il tavolo. Fra tre mockup ha scelto la mappa: una terra a testa, il mare in mezzo, la rosa dei venti come su una carta nautica. Prende il posto dei due tavoli di pietra e di legno del 24/12/2026, e con loro della scelta nelle Opzioni. Regole, in parte le stesse di allora: pennellate visibili, niente di realistico; terre scure e calme, dello stesso valore per tutti, appena tinte; niente colori saturi; la rosa, una punta per ogni posto a tavola, è intarsiata a filo e non si accende quando si cala una carta. La costa si accende nel colore di chi è di turno e si tratteggia d'arancio per chi è attaccato. Scartati: gli spicchi della rosa, il confine nei colori del comandante, il campo di chi gioca che si ingrandisce («preferirei di no»).

**Le carte si rimpiccioliscono quando sono tante** (26/12/2026), ognuno con la sua misura: è l'unica eccezione voluta all'uniformità qui sotto. Una creatura non ne copre mai un'altra; delle terre infilate si vede sempre il nome.

**Caratteri:** Alegreya (titoli, nomi, numeri della vita, «Passa») e Alegreya Sans (testi), licenza OFL, nel client dalla 0.7.0-alpha.35 (`client/caratteri`, `Stile.TITOLO`, `Stile.TITOLO_NERO`; Alegreya Sans è il carattere di tutta la finestra).

**Sopra il tavolo** (misure del mockup, larghezze a 9/10 perché lo schermo del gioco è 1440 punti e il mockup 1600): ritratti con anello (72, il tuo 104), disco della vita (44, il tuo 56) e cartellino scuro (nome in Alegreya, comandante e tassa, mano, danni da comandante in `#f0a58a`); quello di fronte in scala 0,82. Pila in orizzontale al centro: «Pila» a sinistra, chi risponde a destra, gli oggetti affiancati, quello in cima a sinistra con il bordo d'ottone. In basso a destra, in colonna: la richiesta (riquadro scuro, titolo centrato; arancione con la luce nel combattimento), il giro con la fase, «Passa» e il pulsante secondario. Sotto il ritratto a destra: «Tocca o passa sopra una carta del tavolo per vederla in grande».

**Sul piano** (dalla 0.7.0-alpha.36): carte con il bordo del colore della carta (bianco `#cdbb8c`, blu `#3a6ea5`, nero `#5b4b66`, rosso `#b0482c`, verde `#4c7a3c`, più colori `#b08a3c`, incolore `#857a68`, terre non base `#6d6250`; le terre base nel colore del loro mana), illustrazione piena, nome su una fascia scura in alto (taglia `TAVOLO_CARTA` per le carte medie, in proporzione per le altre), forza/costituzione su un'etichetta chiara e «×N» su un'etichetta d'ottone (`TAVOLO_FORZA`, raggio `RAGGIO_CARTELLINO`). Segni: contorno con la luce, giallo acceso `#ffe14d` (4 punti, staccato dalla carta con un filo scuro) per «puoi giocarla», rosa per «puoi sceglierla», arancio per «attacca». Grimorio `#3b2a1a` e cimitero `#2a2119` con bordo d'ottone e numero grande (`TAVOLO_MUCCHIO`); l'esilio nel cartellino del giocatore. Mano a ventaglio di carte intere 124×172; le giocabili con lo stesso contorno giallo. Dorso delle carte coperte `#6e3f1f`, dentro `#8a5329`, bordo d'ottone.

**Combattimento** (dalla 0.7.0-alpha.37): frecce come fasci di luce, attacco arancio `#f2994a` che si accende verso `#ffe2b8`, blocco rosso `#ff5a4e` verso `#ffd0c8`, con il bordo scuro e le scie `#fff6e6` che corrono verso il bersaglio. La freccia di attacco è sottile, una per mucchio di creature uguali (23/12/2026); lo scontro resta spesso. Lo scontro di un blocco è uno scudo d'ottone (`#e2c27e`, dentro `#b0482c`) con un'esplosione a stella (`#ff7a3c`, `#ffb36b`). Il riquadro attaccato è tratteggiato arancio con la luce; le etichette sotto le carte sono arancio con la scritta scura («attacca», «passa», e nella fase principale «può attaccare» sotto una creatura arrivata in questo turno che può già farlo) o rosso scuro `#a3241c` con la scritta chiara («bloccata»). Le frecce verso lo stesso bersaglio si stringono a ventaglio (25/12/2026): piegano tutte nello stesso modo e le punte arrivano una accanto all'altra sul bordo, senza tagliarsi.

**Finestre** (dalla 0.7.0-alpha.38): pannello scuro `#120c08` con il filo d'ottone `#b8904f` e raggio `RAGGIO_FINESTRA_3D`; i riquadri dentro (testo di una carta, «Te», righe da scegliere) `#241a12` con il filo `#6e5532`. Titoli d'ottone, testo crema `#f1e6cf`, secondario `#cdbd9c`. Il pulsante da premere arancione come «Passa» (`#c4621f`, bordo `#f4c98a`), gli altri scuri con il filo d'ottone spento `#8a6c3c`. Una scelta è sempre rosa, sul tavolo come nelle finestre. Il riquadro delle parole chiave accanto alla carta ingrandita è lo stesso pannello, largo 300, senza titolo: parola in Alegreya `#e2c27e` (`PAROLA_TITOLO`), spiegazione crema (`PAROLA_TESTO`, che si legge anche a 1366×768).

**Regole del responsabile (19/12/2026):**
- **Uniformità e coerenza:** le aree dello stesso tipo (zona di comando, casella di grimorio e cimitero, ritratto) hanno la stessa misura e lo stesso posto nella terra di ogni giocatore. Le terre cambiano forma solo dove lo impone la disposizione a croce (ai lati alti e stretti, in alto largo e basso).
- **Di chi è il turno:** la costa della sua terra si accende del suo colore con un alone leggero; si accende anche il ritratto.
- **Grimorio, cimitero ed esilio** nella terra del giocatore, in fila accanto al comandante; non coprono mai carte. Il nome sta sempre sotto la pila. Cimitero ed esilio mostrano l'ultima carta con il numero in basso; gialli quando puoi giocarne una carta. **Zona di comando** in un riquadro dorato a parte.
- **Frecce:** fasci di luce con alone e scie che corrono verso il bersaglio (ferme con «Animazioni spente»), contorno scuro per leggerle su ogni fondo. Il blocco è una freccia arancione e una rossa che si scontrano, con uno scudo e un'esplosione al centro. Le frecce non si incrociano mai: attaccanti libere a sinistra, bloccate a destra nello stesso ordine, dall'alto in basso, delle creature che le bloccano.
- **Niente marchi Magic**: dorsi di grimorio e cimitero neutri, nessun simbolo di Wizards.
- **I pulsanti dicono l'azione** (23/12/2026, al posto di «Passa»): «Attacca», «Risolvi», «Vai ai danni», «Non scartare»… Mai «OK»/«Annulla» quando si sa che cosa fanno.
- **Less is more** (22/12/2026): sullo schermo solo l'essenziale, niente termini tecnici.

**Fuori dalla partita** (menu, «Nuova partita», mazzi, editor; dalla 0.7.0-alpha.42, Issue #124, mockup `docs/mockup/menu.dc.html`). I pezzi sono in `client/script/pezzi.gd`:
- **Si scrivono solo le cose essenziali** («LESS IS MORE», responsabile, 22/12/2026), senza parole tecniche che un utente medio non capisce. Vale per ogni schermata nuova.
- **Nessun tavolo nello sfondo**: solo la luce calda, da `#3a2818` a `#1d140d` a `#120d09`.
- **Un solo pulsante arancione per schermata**, quello per andare avanti, in basso a destra come «Passa»; gli altri sono scuri, tondi ai lati, con il filo d'ottone. Una scelta fra poche voci è un gruppo di pulsanti attaccati, quella accesa è d'ottone pieno.
- **Una sola forma di finestra**: pannello scuro al centro, titolo d'ottone, pulsante arancione per chiudere.
- **Carte del menu**: pergamena `#f1e7cf` con il nome in Alegreya, bordo `#6e5532`; sotto il mouse 15 gradi e bordo `#e2c27e`, al clic 90 gradi, 0,18 secondi.
- **Forma e significato**: tondo = una persona o un numero; cornice d'oro = il comandante o la cosa scelta; tratteggio = un posto vuoto; arancio = qualcosa che manca.
- **Taglie** `Stile.MENU_*`: più grandi di quelle del tavolo, perché qui lo spazio c'è.

**Limite noto:** le carte in fondo al tavolo sono piccole; il nome e il testo si leggono con l'ingrandimento, che compare dal lato opposto alla carta toccata.

## 4. Colori

### 4.1 Token semantici

Contrasto verificato (WCAG, testo normale almeno **4,5:1**) sul fondo dove il colore compare davvero.

| Token | Valore | Uso | Contrasto |
| --- | --- | --- | --- |
| `LEGNO` | `#4a3424` | sfondo del tavolo e delle schermate | — |
| `TAPPETINO` | `#2b333a` | spazio di ogni giocatore, finestre, pannelli | — |
| `CUCITURA` | `#b9a57c` | bordo tratteggiato dei tappetini, contorni secondari | 5,3 su tappetino |
| `FOGLIO` | `#f1ead8` | segnapunti, cartoncino della richiesta, nastro | — |
| `MATITA` | `#2f2e2c` | scritte sul foglio e sopra l'evidenziatore | 11,3 su foglio; 10,4 su giallo |
| `TESTO` | `#efe8d8` | testo principale sul tappetino e sul legno | 10,5 su tappetino; 9,5 su legno |
| `TESTO_SPENTO` | `#bdb5a3` | dettagli, disabilitato, eliminati | 6,3 su tappetino; 5,7 su legno |
| `AZIONE` | `#ffe14d` | evidenziatore: puoi agire, pulsante principale, turno attivo | 9,9 su tappetino |
| `BERSAGLIO` | `#ff5fa2` | cerchio rosa: bersagli validi, scelta in corso | 4,5 su tappetino (solo segni, non testo sul legno) |
| `PERICOLO` | `#c62f2a` | penna rossa sul foglio: danni, attacchi | 4,6 su foglio |
| `PERICOLO_CHIARO` | `#ff8f80` | lo stesso sul tappetino: Abbandona, errori | 5,8 su tappetino |
| `SUCCESSO` | `#9ccf8f` | pronto, confermato | 7,2 su tappetino |

Regola: **un significato, un colore.** Il giallo dell'evidenziatore vuol dire solo «puoi agire»: non si usa per decorare. Se serve un significato nuovo, si aggiunge un token con il suo nome, qui e in `stile.gd`, nella stessa PR.

Schermate online (Issue #138): `MENU_ONLINE` `#16302f` è il fondo dei disegni di «Online» e di «Entra», `CERALACCA_BORDO` `#7d3222` il bordo del sigillo sulla busta. I quattro posti usano i colori dei giocatori del tavolo 3D.

### 4.2 Mana: non cambia

Le icone di mana approvate il 09/12/2026 (sole, goccia, luna, fiamma, foglia, rombo) e i loro colori **non cambiano con lo stile**: sono informazione di gioco, non decorazione. Stanno in `mana.gd` (l'altro file ammesso dal controllo CI).

### 4.3 Daltonismo

Circa un uomo su dodici distingue male rosso e verde. Per questo **nessuno stato si riconosce solo dal colore** (vedi sezione 6): ogni stato ha anche una forma (anello, spessore, icona, rotazione). Le icone di mana hanno una forma diversa per colore proprio per questo motivo.

## 5. Caratteri, spazi, forme

### 5.1 Scala dei caratteri

Sei taglie (sezione 2.2): 11, 13, 15, 18, 24, 40. Il testo dentro le carte segue la carta (si scala con lei) ed è l'unica eccezione. **Minimo 11 px** fuori dalle carte: oggi ci sono scritte a 9, illeggibili su uno schermo grande guardato da lontano.

Pesi: normale per il testo, semigrassetto per pulsanti e nomi, grassetto solo per i numeri grandi.

### 5.2 Spazi

Multipli di 4: 4, 8, 12, 16, 24, 32, 48. Dentro un pannello 16; fra pannelli 24; fra gruppi di una schermata 32-48.

### 5.3 Angoli, bordi, ombre

- Raggi: `RAGGIO_TAPPETINO` 22 (tappetini e finestre: il neoprene ha angoli molto arrotondati), `RAGGIO` 8 (pulsanti, campi), `RAGGIO_CARTA` 5. Il pulsante «evidenziato» ha angoli leggermente diversi fra loro (3, 8, 4, 9) e una rotazione di −1°: è un tratto di evidenziatore, non un rettangolo perfetto.
- Bordi: cucitura tratteggiata da 2 px, rientrata di 7 px dal bordo del tappetino; 2 px pieni per le carte.
- Ombre: **dure**, senza sfocatura, spostate in basso (oggetti appoggiati su un tavolo illuminato dall'alto): tappetino `0, 4` px, carta `2, 3` px. Mai l'ombra grigia sfumata uguale dappertutto.

### 5.4 Carte

Le misure approvate diventano token:

| Token | Misura | Dove |
| --- | --- | --- |
| `CARTA_CAMPO` | 96×134 | campo e mano |
| `CARTA_PICCOLA` | 56×78 | avversari, pile |
| `CARTA_PILA_4` | 50×70 | pile del tuo lato a 4 |
| `CARTA_DETTAGLIO` | 250×350 | carta ingrandita |

Ogni misura nuova mantiene la proporzione **5:7 (0,716)**, quella delle carte vere. La cornice è nostra (approvata il 07/12/2026); l'illustrazione Scryfall non si scurisce, non si ricolora, non si copre con effetti.

## 6. Stati: un segno per ogni cosa che può succedere

| Stato | Segno visivo | Colore |
| --- | --- | --- |
| Giocabile adesso | bordo giallo dritto dietro la carta | `AZIONE` |
| Bersaglio valido | contorno rosa dritto attorno alla carta o al ritratto | `BERSAGLIO` |
| Scelto (in una scelta multipla) | ellisse + segno di spunta; nella mano la carta esce dal ventaglio, con contorno e spunta | `BERSAGLIO` |
| Attaccante | sottolineatura a penna + spostamento di 12 px verso il centro + freccia | `PERICOLO` |
| Bloccante | freccia verso l'attaccante | `BERSAGLIO` |
| Tappata | rotazione di 90°, **senza scurire l'illustrazione** | — |
| Disabilitato | testo `TESTO_SPENTO`, nessun fondo | `TESTO_SPENTO` |
| Turno attivo / hai la priorità | il tuo nome sul nastro dei turni è sottolineato; tappetino con cucitura gialla | `AZIONE` |
| Vita cambiata | numero vecchio barrato, nuovo scritto sotto (0,4 s) | `PERICOLO` se scende |
| Giocatore eliminato | segnapunti barrato in diagonale, tappetino spento | `TESTO_SPENTO` |
| Al passaggio del mouse | carta sollevata di 4 px con ombra più lunga, nessun cambio di misura | — |

Un elemento può avere due stati insieme (giocabile e bersaglio): vince quello della richiesta in corso, cioè il bersaglio.

## 7. Icone

- **Mana:** le nostre sei, disegnate a linee in `mana.gd`. Mai i simboli delle carte vere né font che li rifanno (PIANO §8).
- **Interfaccia** (impostazioni, ricerca, filtri, suoni): **una sola** raccolta, disegnata a linee come le icone di mana. Proposta: [Lucide](https://lucide.dev) (licenza ISC) o [Tabler Icons](https://tabler.io/icons) (MIT), su griglia 24, linea 1,8-2, estremi arrotondati. Mai mischiare due raccolte.
- Ogni icona ha un'etichetta o un suggerimento al passaggio del mouse (PIANO §7).
- Niente emoji nell'interfaccia.

## 8. Movimento ed effetti (fase successiva, regole da subito)

Gli effetti vengono dopo l'interfaccia. Le regole però valgono già, perché le animazioni esistenti (`movimenti.gd`, `frecce.gd`) le devono rispettare:

1. **Ogni effetto dice cosa è successo.** Danno, morte, magia risolta, turno nuovo. Mai solo per decorare (PIANO §7).
2. **Tre durate**: `RAPIDO` 0,12 s (risposta al clic), `NORMALE` 0,22 s (spostamenti), `LENTO` 0,40 s (eventi importanti). Nessun effetto blocca il gioco per più di 0,6 s.
3. **L'impostazione Animazioni** (normali / veloci / spente) vale anche per gli effetti: «spente» significa nessuna particella.
4. Gli effetti **non coprono** testo, numeri e illustrazioni mentre il giocatore deve decidere.
5. Colori degli effetti presi dai token (`PERICOLO` per il danno, colore del mana per le magie).

Strumenti già in Godot, senza librerie: `Tween` per i movimenti, `CPUParticles2D` per le particelle (funzionano con il renderer Compatibility su qualsiasi scheda video; le `GPUParticles2D` solo dopo una prova sul PC del responsabile), shader `canvas_item` per bagliori e dissolvenze.

## 9. Come si lavora (processo)

1. Schermata nuova: mockup sul canvas **usando i token di questo documento**, approvazione del responsabile, poi codice (AGENTS.md).
2. Colore o misura che non esiste: si aggiunge il token in `stile.gd` e qui, nella stessa PR, con il suo significato.
3. Ogni PR che tocca la grafica allega una foto dalla CI (come oggi) e risponde a questa lista:
   - nessun valore scritto a mano fuori da `stile.gd` (lo controlla la CI);
   - solo token semantici nelle schermate;
   - ogni stato ha una forma oltre al colore;
   - testo almeno 11 px e contrasto almeno 4,5:1;
   - nessuna illustrazione scurita, ricolorata o coperta.

### Piano di migrazione (Fase 8, Issue #68)

Ordine scelto per non confondere un difetto con un cambio di stile:

1. **Riordino senza cambi visibili.** Fatto per i colori con la PR #62 (`stile.gd`, `mana.gd`, controllo CI).
2. **Fondamenta:** caratteri OFL in `client/caratteri/`, `Theme` alla radice, taglie e raggi in `stile.gd`, controllo CI anche per le taglie.
3. **Schermata pilota:** tavolo 1 contro 1 in «Tavolo di casa», foto vera.
4. **Le altre schermate a blocchi** (tavolo a 4, finestre di scelta, menu e mazzi), una PR per blocco con foto prima e dopo, così si può tornare indietro schermata per schermata.
5. Pila leggibile; poi animazioni ed effetti da un elenco chiuso (sezione 8).

Partire dal punto 3 senza il punto 2 significa ritoccare numeri sparsi a mano: è esattamente il modo in cui l'incoerenza è nata.

## 10. Giochi da guardare come riferimento

Si guardano per capire **comportamenti, tempi e gerarchia**, mai per copiarne la grafica (PIANO §8).

| Gioco | Cosa guardare | Cosa NON prendere |
| --- | --- | --- |
| **Eternal Card Game** | Il più vicino a noi: pila, priorità e risposte in un gioco con regole simili. Come mostra «l'avversario può rispondere», come passa la priorità senza finestre | la cornice delle carte |
| **Legends of Runeterra** | Leggibilità del tavolo, magie in attesa di risoluzione, pulsante principale sempre nello stesso posto, coerenza fra menu e partita | lo stile illustrativo dipinto |
| **Hearthstone** | Effetti che spiegano: peso dei colpi, carte che «atterrano», durata degli effetti; quanto un'animazione può durare prima di stancare | il tavolo-giocattolo, l'interfaccia decorata |
| **Slay the Spire** | Intenzioni dei nemici mostrate con icone + numero: leggibilità prima della bellezza. Un'interfaccia semplice ma coerente | la grafica disegnata a mano |
| **Balatro** | Come uno stile unico e deciso si regge su tutto, dal menu agli effetti; «succo» (scuotimenti, numeri che saltano) dosato | l'effetto televisore anni '80 |
| **Inscryption** | Coerenza totale fra stile e interfaccia: ogni pannello appartiene allo stesso mondo | l'atmosfera horror |
| **Marvel Snap** | Risposta immediata a ogni gesto (meno di 0,2 s), effetti che crescono con l'importanza dell'evento | le partite brevi come modello di ritmo |
| **Gwent** | Tavolo sobrio e materiali credibili (legno, metallo) senza rumore visivo | — |
| **Monster Train** | Molte informazioni in poco spazio senza confusione: gerarchia dei numeri | — |
| **Forge (desktop) e XMage** | Cosa evitare: finestre con elenchi, sigle, dieci colori per dieci cose | tutto, per contrasto |

## 11. Librerie e risorse compatibili

Stack: Godot 4.7, GDScript, renderer Compatibility, Windows. Licenza del progetto GPL-3.0: si usano solo risorse con licenza compatibile e si annota la fonte, come per i suoni.

| Risorsa | Licenza | Per cosa | Giudizio |
| --- | --- | --- | --- |
| `Theme`, `StyleBoxFlat`, `FontVariation`, `Tween` (Godot) | MIT | token, componenti, movimento | **Si usa**: niente dipendenze esterne per il nucleo dello stile |
| `CPUParticles2D` / `GPUParticles2D` (Godot) | MIT | particelle della fase effetti | **Si usa** nella fase effetti; GPU solo dopo prova sul PC |
| [Godot Shaders](https://godotshaders.com) | varia per shader (molti CC0 o MIT) | dissolvenze, bagliori, lucentezza delle carte | **Da studiare** nella fase effetti; licenza controllata shader per shader |
| [Kenney](https://kenney.nl) (Particle Pack, UI Pack) | CC0 | texture per particelle (scintille, fumo, stelle) | **Si usa** per le particelle; non per i pulsanti (sono già fatti da codice) |
| [Google Fonts](https://fonts.google.com), famiglie OFL | SIL OFL 1.1 | i due caratteri del client | **Si usa**, file `.ttf` in `client/caratteri/` con la licenza |
| [Lucide](https://lucide.dev) / [Tabler Icons](https://tabler.io/icons) | ISC / MIT | icone di interfaccia | **Si usa una delle due**, ridisegnata nel codice o come SVG importati |
| [game-icons.net](https://game-icons.net) | CC BY 3.0 | icone di gioco (spade, scudi, teschi) | **Con cautela**: richiede attribuzione e ha uno stile pieno, diverso dalle nostre icone a linee |
| [ThemeGen](https://github.com/Inspiaaa/ThemeGen) | vedi repository | tema Godot scritto da codice | **Non serve**: fa ciò che `Stile.tema()` fa in poche righe, aggiungendo una dipendenza |
| [Card Framework](https://github.com/chun92/card-framework) (Godot 4) | MIT | mani, pile, trascinamento di carte | **Solo da leggere** per idee: adottarlo vorrebbe dire riscrivere il client |
| Duelyst (codice e grafica rilasciati liberamente nel 2023) | dichiarati liberi, da verificare nel repository | studio di tempi e sequenze degli effetti | **Solo da studiare**: la sua pixel art sarebbe la prima incoerenza dello stile |
| Formato token W3C ([Design Tokens 2025.10](https://www.designtokens.org/tr/2025.10/)) | W3C CG | token in JSON condivisi fra canvas e codice | **Non ora**: utile solo se un giorno i mockup leggono i token in automatico |
| Skill [frontend-design](https://github.com/anthropics/skills/tree/main/skills/frontend-design) (Anthropic) | Apache 2.0 | elenca i segni tipici della grafica generata da IA e obbliga a partire dal mondo del soggetto | **Si usa quando riprende lo stile**: valgono i principi, non il CSS, perché è scritta per il web |
| Mana font (simboli di mana) | OFL, ma ridisegna simboli Wizards | — | **Escluso** (PIANO §8; scelta del 09/12/2026) |

## 12. Rischi

| Rischio | Effetto | Contromisura |
| --- | --- | --- |
| Migrazione dello stile mentre si aggiungono funzioni | Correzioni e cambi di stile mescolati; difetti difficili da trovare | Migrazione solo dopo l'unione della Fase 7; prima il riordino invisibile, poi il cambio di valori |
| «Un'eccezione sola» al controllo CI | In sei mesi si torna a 74 colori | Il controllo non ha eccezioni e non ne deve avere |
| Scegliere lo stile guardando solo un pannello | Sorprese sul tavolo a 4 pieno | Prima del cambio definitivo: una foto CI del tavolo a 4 nella direzione scelta |
| Effetti che diventano la priorità | Interfaccia bella ma incompleta | Effetti in una fase propria, dopo la prova del nuovo stile |
| Caratteri o icone senza licenza chiara | Problemi di distribuzione | Solo OFL, MIT, ISC, CC0; fonte annotata accanto ai file |
| «Tavolo di casa» che scivola nel kitsch (legno fotografico, cuciture ovunque, scritte a mano dappertutto) | Effetto finto, peggio di oggi | Trame tinte nei colori dello stile e venature calme (sezione 2.5), scelte guardando il tavolo a 4 vero; Kalam solo sul segnapunti e sul nastro; un solo elemento audace |
| Il legno caldo che litiga con le illustrazioni | Carte meno leggibili | Le carte stanno sempre sul tappetino scuro, mai direttamente sul legno |
