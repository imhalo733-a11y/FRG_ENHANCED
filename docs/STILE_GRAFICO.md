# Stile grafico di FRG_ENHANCED

Regole per disegnare l'interfaccia in modo coerente, dal menu al tavolo. Vale per ogni schermata nuova e per ogni modifica grafica. Issue di riferimento: #54.

> **Stato:** bozza. La direzione di stile (sezione 3) è **da scegliere** dal responsabile sul canvas «FRG_ENHANCED — Tre direzioni di stile». Finché non è scelta, i valori delle sezioni 4-5 sono proposte; la struttura dei token e le regole valgono già.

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

1. **Primitivi** — la tavolozza grezza: `GRAFITE_900`, `AMBRA_400`… Solo `stile.gd` li usa.
2. **Semantici** — il significato: `FONDO_TAVOLO`, `TESTO`, `AZIONE`, `BERSAGLIO`, `PERICOLO`. **Le schermate usano solo questi.** Cambiare direzione di stile = cambiare a quale primitivo punta ciascun semantico, senza toccare le schermate.
3. **Componenti** — i pezzi già pronti: `Stile.pulsante_azione()`, `Stile.pannello()`, `Stile.anello_bersaglio()`. Oggi `Ui` (in `ui.gd`) fa già in parte questo lavoro: diventa la base, non si butta.

È lo stesso metodo dei design system aperti (Material 3, Radix): si prende il **metodo**, non l'aspetto.

### 2.2 Il file `client/script/stile.gd`

Forma prevista dopo la scelta della direzione (valori della direzione B come esempio). Oggi `stile.gd` usa ancora i nomi del passo 1 (`SFONDO_TAVOLO`, `ORO`…): diventeranno questi nomi semantici con il passo 2.

```gdscript
## Unica fonte dello stile grafico (docs/STILE_GRAFICO.md). Le schermate usano solo i nomi semantici.
class_name Stile
extends RefCounted

# --- Colori semantici ---
const FONDO_TAVOLO := Color("#17181b")
const FONDO_PANNELLO := Color("#1f2125")
const FONDO_RIALZATO := Color("#2a2d33")
const BORDO := Color("#3a3e46")
const TESTO := Color("#f1efe9")
const TESTO_SECONDARIO := Color("#b0aea6")
const TESTO_SPENTO := Color("#97958e")
const AZIONE := Color("#f0a92e")      # ciò che puoi fare adesso; turno attivo
const SU_AZIONE := Color("#17181b")   # testo sopra AZIONE
const BERSAGLIO := Color("#5cc8e0")   # bersagli validi, scelta in corso
const PERICOLO := Color("#f2735e")    # attacchi, danni, Abbandona
const SUCCESSO := Color("#7cc48a")    # mazzo pronto, scelta confermata

# --- Caratteri: sei taglie, non di più ---
const TESTO_XS := 11   # didascalie, illustratore
const TESTO_S := 13    # testo normale
const TESTO_M := 15    # pulsanti, testo importante
const TESTO_L := 18    # titoletti dei pannelli
const TESTO_XL := 24   # titoli delle schermate
const NUMERO := 40     # vita e numeri da leggere da lontano

# --- Spazi (multipli di 4), raggi, bordi ---
const SPAZIO := [0, 4, 8, 12, 16, 24, 32, 48]
const RAGGIO_PICCOLO := 4
const RAGGIO := 8
const BORDO_SOTTILE := 1
const BORDO_STATO := 2
const ANELLO := 3

# --- Movimento (secondi) ---
const RAPIDO := 0.12
const NORMALE := 0.22
const LENTO := 0.40


## Tema Godot costruito dai token, applicato una volta alla radice dell'interfaccia.
static func tema() -> Theme:
	var t := Theme.new()
	t.default_font_size = TESTO_S
	t.set_color("font_color", "Label", TESTO)
	t.set_color("font_color", "Button", TESTO)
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

Oggi il client usa il carattere di riserva di Godot, che non ha grassetto. Si includono in `client/caratteri/` due famiglie con licenza **SIL OFL 1.1** (compatibile con la distribuzione insieme a codice GPL; la licenza va copiata accanto ai file, come `client/suoni/FONTI.md` per i suoni):

- una per titoli e numeri, con cifre a larghezza fissa (la vita non deve «ballare» quando cambia);
- una per il testo, molto leggibile a 11-13 px.

Le famiglie esatte dipendono dalla direzione scelta (sezione 3). Si usa `FontVariation` per pesi e varianti, non file duplicati.

## 3. Direzioni di stile (da scegliere)

Tre direzioni originali, mostrate con gli stessi pezzi (giocatore, fase, pulsanti, carta con bersaglio, icone di mana) sul canvas «FRG_ENHANCED — Tre direzioni di stile». Nessuna copia l'aspetto di prodotti Wizards of the Coast o di altri giochi.

| | A · Feltro e ottone | B · Grafite | C · Atlante notturno |
| --- | --- | --- | --- |
| Idea | Evoluzione di oggi: panno verde, ottone, carta crema | Grafite neutra, avorio, un solo colore d'azione (ambra) | Notte indaco, linee sottili oro pallido, ornamenti da carta stellare |
| Caratteri | Alegreya Sans SC / Alegreya Sans | Barlow Semi Condensed / Inter | Marcellus / Source Sans 3 |
| Angoli | morbidi (12) | netti (8) | quasi vivi (4) |
| Costo per arrivarci | basso | medio | alto |
| Punto forte | continuità, aria «da tavolo di casa» | le illustrazioni Scryfall risaltano tutte; massima leggibilità | atmosfera; si lega a sole e luna delle icone di mana |
| Rischio principale | il verde del panno compete con il mana verde e con il verde «pronto» | fredda, «da app», se mancano gli effetti | fondo vicino al mana blu; ornamenti che si moltiplicano; «fantasy generico» |

**Raccomandazione: B · Grafite.** Le ragioni, in ordine di peso:

1. **Le illustrazioni sono di centinaia di artisti diversi** e non si possono ricolorare né scurire (condizioni di Scryfall). Un'interfaccia neutra le ospita tutte; una con un colore forte (verde, indaco) litiga con metà di esse.
2. **I cinque colori del mana devono restare inconfondibili.** Un fondo verde o blu ne «mangia» uno.
3. **Un solo colore d'azione** rende vero il principio del PIANO §7 «il tavolo spiega cosa si può fare»: se è ambra, puoi agire; nient'altro è ambra.
4. L'atmosfera che B non ha di suo arriverà dagli effetti (sezione 8), che lavorano meglio su un fondo neutro.

Cosa perdi scegliendo B: il calore del tavolo da gioco di A e il carattere di C. Se il calore conta più della neutralità, A rivista (verde molto desaturato, quasi grigio) è il compromesso; C la sconsiglio come prima scelta per un progetto personale, perché è quella che chiede più rifinitura per non sembrare dilettantesca.

Dopo la scelta: si cancellano da questa sezione le due direzioni scartate e si riportano in sezione 4 solo i valori di quella scelta.

## 4. Colori

### 4.1 Token semantici

Valori proposti per ogni direzione. Tutti i testi sono verificati per un contrasto di almeno **4,5:1** sul pannello rialzato (il fondo più chiaro dove compaiono), come chiedono le linee WCAG per il testo normale.

| Token | Uso | A | B | C |
| --- | --- | --- | --- | --- |
| `FONDO_TAVOLO` | sfondo del tavolo e delle schermate | `#15231b` | `#17181b` | `#121527` |
| `FONDO_PANNELLO` | riquadri dei giocatori, finestre | `#0f1913` | `#1f2125` | `#191d35` |
| `FONDO_RIALZATO` | elementi sopra un pannello, righe scelte | `#1e3127` | `#2a2d33` | `#232847` |
| `BORDO` | contorni normali | `#2f4539` | `#3a3e46` | `#3a416e` |
| `TESTO` | testo principale | `#eef0f6` | `#f1efe9` | `#ece8dc` |
| `TESTO_SECONDARIO` | dettagli | `#a9b2c6` | `#b0aea6` | `#a3a6c2` |
| `TESTO_SPENTO` | disabilitato, eliminati | `#9199b2` | `#97958e` | `#9094b2` |
| `AZIONE` | puoi agire; turno attivo; pulsante principale | `#e8b04a` | `#f0a92e` | `#e6c66e` |
| `SU_AZIONE` | testo sopra `AZIONE` | `#1b1b1f` | `#17181b` | `#121527` |
| `BERSAGLIO` | bersagli validi, giocatore da attaccare | `#7fd3ff` | `#5cc8e0` | `#8fd6c8` |
| `PERICOLO` | attacco, danno, Abbandona, errore | `#f06c55` | `#f2735e` | `#e3735e` |
| `SUCCESSO` | pronto, confermato | `#7ee08a` | `#7cc48a` | `#9fd49a` |

Regola: **un significato, un colore.** `AZIONE` non si usa per decorare; `PERICOLO` non si usa per «evidenziare». Se serve un significato nuovo, si aggiunge un token con il suo nome, qui e in `stile.gd`, nella stessa PR.

### 4.2 Mana: uguale in tutte le direzioni

Le icone di mana approvate il 09/12/2026 (sole, goccia, luna, fiamma, foglia, rombo) e i loro colori **non cambiano con la direzione**: sono informazione di gioco, non decorazione. Stanno in `mana.gd` (l'altro file ammesso dal controllo CI); `Ui.PALLINI` e `CartaVista.COLORI` li leggono da lì (PR #62).

Le tinte di cornice delle carte (`CartaVista.COLORI`) derivano dagli stessi colori, schiarite.

### 4.3 Daltonismo

Circa un uomo su dodici distingue male rosso e verde. Per questo **nessuno stato si riconosce solo dal colore** (vedi sezione 6): ogni stato ha anche una forma (anello, spessore, icona, rotazione). Le icone di mana hanno una forma diversa per colore proprio per questo motivo.

## 5. Caratteri, spazi, forme

### 5.1 Scala dei caratteri

Sei taglie (sezione 2.2): 11, 13, 15, 18, 24, 40. Il testo dentro le carte segue la carta (si scala con lei) ed è l'unica eccezione. **Minimo 11 px** fuori dalle carte: oggi ci sono scritte a 9, illeggibili su uno schermo grande guardato da lontano.

Pesi: normale per il testo, semigrassetto per pulsanti e nomi, grassetto solo per i numeri grandi.

### 5.2 Spazi

Multipli di 4: 4, 8, 12, 16, 24, 32, 48. Dentro un pannello 16; fra pannelli 24; fra gruppi di una schermata 32-48.

### 5.3 Angoli, bordi, ombre

- Due raggi più la pillola: `RAGGIO_PICCOLO` (chip, carte), `RAGGIO` (pannelli, pulsanti), pillola (fasi, filtri). Valori secondo direzione.
- Bordi: 1 px normale; 2 px per uno stato (giocabile, scelto); anello di 3 px per il bersaglio.
- Ombre: al massimo due livelli (in campo / sollevata). Una carta trascinata o ingrandita è sollevata; nient'altro.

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
| Giocabile adesso | bordo 2 px | `AZIONE` |
| Bersaglio valido | anello 3 px all'esterno | `BERSAGLIO` |
| Scelto (in una scelta multipla) | anello 3 px + segno ✓ | `BERSAGLIO` |
| Attaccante | freccia (già esistente) + spostamento verso il centro | `PERICOLO` |
| Bloccante | freccia verso l'attaccante | `BERSAGLIO` |
| Tappata | rotazione di 90°, **senza scurire l'illustrazione** | — |
| Disabilitato | testo e bordo `TESTO_SPENTO`, nessun fondo | `TESTO_SPENTO` |
| Hai la priorità / turno attivo | anello del ritratto | `AZIONE` |
| Giocatore eliminato | riquadro a opacità 40%, nome barrato | `TESTO_SPENTO` |
| Al passaggio del mouse | fondo `FONDO_RIALZATO`, nessun cambio di misura | — |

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

### Piano di migrazione (dopo l'unione delle PR della Fase 7)

Ordine scelto per non confondere un difetto con un cambio di stile:

1. **Riordino senza cambi visibili.** Fatto per i colori con la PR #62 (`stile.gd`, `mana.gd`, controllo CI). Restano: unificare i quasi-doppioni, `Theme` alla radice, taglie e raggi come token. Le foto della CI devono restare uguali a occhio.
2. **Cambio di direzione.** Si cambiano solo i valori in `stile.gd` e si aggiungono i caratteri. Una PR, una prova del responsabile.
3. **Rifinitura** schermata per schermata, con le regole della sezione 6.

Partire dal punto 2 senza il punto 1 significa ritoccare 74 colori sparsi a mano: è esattamente il modo in cui l'incoerenza è nata.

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
