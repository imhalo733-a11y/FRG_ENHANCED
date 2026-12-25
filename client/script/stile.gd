## Stile grafico del client: l'unico posto dove si scrivono i colori dell'interfaccia (Issue #54).
## I colori del mana (pallini, simboli, cornici delle carte) stanno invece in mana.gd. La CI
## (strumenti/controlla-colori.sh) rifiuta un colore scritto a mano fuori da questi due file.
##
## I nomi dicono a cosa serve il colore, non che colore è: così il valore può cambiare senza che il nome
## diventi falso. Un colore che nessuna schermata usa più si toglie.
class_name Stile
extends RefCounted

# --- Fondi ---
const PANNELLO := Color("#0f1a14")  ## riquadri e finestre
const RIQUADRO_FONDO := Color(0.06, 0.1, 0.08)  ## con trasparenza: riquadri dei giocatori, velo sulle carte

# --- Oro ---
const ORO_SCURO := Color("#d6b25e")

# --- Testi ---
const TESTO := Color("#eef0f6")
const TESTO_CHIARO := Color("#c9cfdd")
const TESTO_SPENTO := Color("#8a93ad")
const INCHIOSTRO := Color("#1b1b1f")  ## testo scuro su fondi chiari (oro, carte, pillole)
const INCHIOSTRO_TENUE := Color("#3d3d46")  ## nome dell'illustratore sulla carta

# --- Stati: verde (va bene), rosso (errore, attacco), azzurro (selezione) ---
const VERDE_TESTO := Color("#9fe0b0")
const ROSSO := Color("#e0533d")
const AZZURRO := Color("#7fd3ff")  ## frecce, bersagli, anello di chi attacchi

# --- Ritratti dei giocatori ---
const RITRATTO_TUO := Color("#7a3b3b")
const RITRATTO_AVVERSARIO := Color("#3b4a7a")

# --- Carte (le cornici colorate dipendono dal mana: sono in mana.gd) ---
const CARTA_BORDO := Color("#2a2a33")
const CARTA_DIETRO := Color(0.8, 0.8, 0.8)  ## carta sotto un'altra, un po' più scura
const CARTA_IN_VOLO_SPENTA := Color(0.35, 0.35, 0.35, 0.0)  ## fine dell'animazione di una carta che sparisce

# --- Neutri, da usare con una trasparenza: Color(Stile.NERO, 0.55) per i veli ---
const NERO := Color(0, 0, 0)
const BIANCO := Color(1, 1, 1)


# --- Restano dallo stile di prima, usati ancora sul tavolo ---
const CHIARO := Color("#efe8d8")  ## testo chiaro
const ROSA := Color("#ff5fa2")  ## BERSAGLIO: cerchio a pennarello, scelta in corso
const PENNA_ROSSA_CHIARA := Color("#ff8f80")  ## PERICOLO: errori
const OMBRA := Color("#120a05")  ## ombre dure degli oggetti sul tavolo (con trasparenza)

# --- Tavolo 3D (docs/STILE_GRAFICO.md, sezione 3bis; Issue #114): colori del mockup approvato il 19/12/2026 ---
# Il responsabile, 19/12/2026: la grafica nuova del gioco è identica a quel mockup.
const TAVOLO_SFONDO := Color("#120d09")  ## la stanza intorno al tavolo, ai bordi
const TAVOLO_SFONDO_CENTRO := Color("#3a2818")  ## la stanza intorno al tavolo, dietro il lato lontano (luce calda)
const TAVOLO_LEGNO := Color("#4a2f1c")  ## il bordo di legno del tavolo
const FELTRO_LUCE := Color("#3a3428")  ## il panno al centro, dove arriva la luce
const OTTONE := Color("#c9a35a")  ## cornici, titoli e filo del panno
const OTTONE_CHIARO := Color("#e2c27e")  ## ottone in luce: zona di comando, titoli importanti
# Sopra il tavolo 3D: ritratti, pila, richiesta e pulsanti (mockup del 19/12/2026)
const TAVOLO_INCHIOSTRO := Color("#17110c")  ## dischi della vita, contorno dei ritratti
const TAVOLO_PANNELLO := Color("#120c08")  ## fondo dei pannelli sopra il tavolo (con trasparenza)
const TAVOLO_FILO := Color("#6e5532")  ## bordo dei cartellini dei giocatori
const TAVOLO_FOGLIETTO := Color("#241a12")  ## riquadri dentro le finestre del tavolo 3D (testo di una carta, «Te»)
const OTTONE_SCURO := Color("#b8904f")  ## bordo della pila e del filo del panno
const TAVOLO_TESTO := Color("#f1e6cf")  ## testo chiaro sopra il tavolo
const TAVOLO_TESTO_TENUE := Color("#cdbd9c")  ## testo secondario sopra il tavolo
const TAVOLO_DANNO := Color("#f0a58a")  ## danni da comandante nel cartellino
const PASSA := Color("#c4621f")  ## il pulsante principale («Passa», «Attacca»…)
const PASSA_BORDO := Color("#f4c98a")
const GIOCABILE := Color("#ffe14d")  ## contorno e luce delle carte che puoi giocare
const PASSA_TESTO := Color("#fff7ea")
const PASSA_SOTTO := Color("#ffe9cf")  ## il sottotitolo del pulsante principale
const PASSA_LUCE := Color8(232, 140, 60)  ## la luce attorno al pulsante principale (con trasparenza)
const PASSA_SOPRA := Color("#d9782f")  ## il pulsante principale sotto il mouse
const OTTONE_SPENTO := Color("#8a6c3c")  ## bordo dei pulsanti secondari («Concludi il turno», «Menu»)
const TAVOLO_TESTO_FORTE := Color("#f6ecd6")  ## nomi, sigle e numeri sopra il tavolo
const TAVOLO_TESTO_RIGA := Color("#e8dcc0")  ## testo del riquadro di combattimento e delle richieste
const PILA_PRIMA := Color("#3a2a17")  ## l'oggetto in cima alla pila (bordo OTTONE_CHIARO)
const PILA_ALTRA := Color("#231b14")  ## gli altri oggetti della pila
const PILA_BORDO := Color("#4b3d2c")
const PILA_ORDINE := Color("#a8987a")  ## «1 · in cima»
const PILA_DETTAGLIO := Color("#d8cbb0")  ## chi l'ha lanciata e cosa fa
const COMBATTIMENTO := Color("#f2994a")  ## arancio del combattimento: bordo del riquadro, frecce d'attacco
const COMBATTIMENTO_TITOLO := Color("#f6c48f")
const COMBATTIMENTO_CHIARO := Color("#ffe2b8")  ## la punta della freccia d'attacco, dove la luce è più forte
const BLOCCO := Color("#ff5a4e")  ## rosso del blocco: freccia del bloccante e contorno delle creature che si scontrano
const BLOCCO_CHIARO := Color("#ffd0c8")  ## la punta della freccia del blocco
const BLOCCO_ETICHETTA := Color("#a3241c")  ## fondo dell'etichetta «bloccata»
const AVVIO_LUCE := Color("#ffb340")  ## la luce della rosa dei venti sulla pietra, mentre il gioco si prepara
const AVVIO_FRONTE := Color("#fff2bd")  ## il punto in cui la luce sta arrivando, e il lampo finale
const AVVIO_CHIARORE := Color(0.95, 0.62, 0.2, 0.1)  ## il chiarore sullo sfondo, che cresce con la rosa
const POLVERE := Color("#cdb995")  ## la polvere e l'urto sul panno quando entra un comandante
const FLUSSO := Color("#fff6e6")  ## le scie di luce che corrono lungo le frecce
const SCOPPIO := Color("#ff7a3c")  ## l'esplosione dietro lo scudo, fuori
const SCOPPIO_CHIARO := Color("#ffb36b")  ## l'esplosione dietro lo scudo, dentro
const SCUDO_DENTRO := Color("#b0482c")  ## il cuore dello scudo del blocco (il bordo è OTTONE_CHIARO)
const GRIMORIO_3D := Color("#3b2a1a")  ## il grimorio sul tavolo 3D (bordo OTTONE_SCURO)
const DORSO := Color("#6e3f1f")  ## il dorso delle carte coperte (bordo OTTONE_CHIARO)
const DORSO_DENTRO := Color("#8a5329")
const CIMITERO_3D := Color("#2a2119")  ## il cimitero sul tavolo 3D
const MUCCHIO_OMBRA := Color("#1a120c")  ## le carte sotto, che sporgono dal grimorio e dal cimitero
# Il colore di ogni posto al tavolo 3D: il bordo del riquadro e la luce di chi è di turno (mockup del 19/12/2026)
const GIOCATORE_TU := Color8(111, 194, 79)  ## tu, in basso: verde
const GIOCATORE_SINISTRA := Color8(91, 155, 224)  ## l'avversario a sinistra: blu
const GIOCATORE_ALTO := Color8(240, 223, 168)  ## l'avversario di fronte: crema
const GIOCATORE_DESTRA := Color8(232, 96, 58)  ## l'avversario a destra: rosso

# --- Caratteri (client/caratteri, licenza OFL: vedi FONTI.md) ---
# Quelli del mockup del tavolo 3D (Issue #114, decisione del responsabile del 19/12/2026): Alegreya per nomi,
# titoli, numeri e «Passa», Alegreya Sans per tutto il resto. CARATTERE diventa il carattere di tutta la finestra con applica().
# Si caricano all'avvio del gioco e non nelle impostazioni del progetto: alla prima importazione (CI, primo
# avvio di GIOCA.bat) i file non sono ancora importati e Godot darebbe errore.
static var CARATTERE: Font = _carattere("res://caratteri/AlegreyaSans-Regular.ttf")
static var CARATTERE_CARTA: Font = _carattere("res://caratteri/AlegreyaSans-Regular.ttf", 0)  ## nomi sulle carte piccole: senza lo spazio in più, che non ci sta
static var CARATTERE_FORTE: Font = _carattere("res://caratteri/AlegreyaSans-Bold.ttf")  ## pulsanti, nomi, «grassetto»
static var SANS_MEDIO: Font = _carattere("res://caratteri/AlegreyaSans-Medium.ttf")  ## sottotitolo di «Passa»
static var TITOLO: Font = _variabile("res://caratteri/Alegreya-Variabile.ttf", 700)  ## nomi, titoli dei pannelli
static var TITOLO_NERO: Font = _variabile("res://caratteri/Alegreya-Variabile.ttf", 800)  ## vita, numeri, «Passa»


## Un carattere variabile (Alegreya ha un solo file per tutti i pesi) al peso voluto, da 400 a 900.
static func _variabile(percorso: String, peso: int) -> Font:
	var base := load(percorso) as Font
	if base == null:
		return ThemeDB.fallback_font
	return _leggibile(base, {TextServerManager.get_primary_interface().name_to_tag("wght"): peso})


## Carica un carattere. Se l'importazione di Godot non l'ha preparato (si è interrotta a metà, come
## capita ogni tanto alla prima importazione), ripiega sul carattere di base: testo meno bello ma leggibile,
## invece di migliaia di errori e scritte che non si misurano.
static func _carattere(percorso: String, spazio := 1) -> Font:
	var f := load(percorso) as Font
	return _leggibile(f, {}, spazio) if f != null else ThemeDB.fallback_font


## Alegreya ha lo spazio fra le parole strettissimo e le cifre basse come le minuscole (lo zero sembra una «o»): in
## piccolo le parole si attaccavano e «Tassa 0» si leggeva «Tassa o» (prova del responsabile del 23/12/2026, schermo
## 1366×768). Un punto in più per ogni spazio e le cifre alte.
static func _leggibile(base: Font, variante: Dictionary, spazio := 1) -> Font:
	var f := FontVariation.new()
	f.base_font = base
	f.variation_opentype = variante
	f.spacing_space = spazio
	f.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("lnum"): 1}
	return f


# --- Taglie dei caratteri: sei, non di più (docs/STILE_GRAFICO.md, sezione 5.1) ---
const TESTO_XS := 11  ## didascalie, illustratore
const TESTO_S := 13  ## testo normale
const TESTO_M := 15  ## pulsanti, testo importante
const TESTO_L := 18  ## titoletti dei pannelli
const TESTO_XL := 24  ## titoli delle schermate
# Taglie del tavolo 3D, dal mockup (docs/mockup/tavolo-3d.dc.html); il testo comune usa le sei qui sopra
const TAVOLO_NOME := 18  ## nome dell'avversario nel cartellino, titoli dei pannelli
const TAVOLO_NOME_MIO := 20  ## il tuo nome nel cartellino
const TAVOLO_SIGLA := 22  ## iniziali nell'anello dell'avversario, la sua vita
const TAVOLO_VITA_MIA := 27  ## la tua vita
const COLPO_CARTA := 48  ## il numero del danno sopra una creatura colpita
const COLPO_GIOCATORE := 62  ## il numero della vita persa o guadagnata sopra il ritratto
const TAVOLO_SIGLA_MIA := 34  ## «Tu» nell'anello
const TAVOLO_PASSA := 25  ## «Passa»
const TAVOLO_MUCCHIO := 26  ## quante carte nel grimorio e nel cimitero
const TAVOLO_CARTA := 11  ## nome delle carte medie sul piano (64 punti), in proporzione per le altre
const PAROLA_TITOLO := 19  ## parola chiave nel riquadro accanto alla carta ingrandita
const PAROLA_TESTO := 17  ## la sua spiegazione: si deve leggere anche a 1366×768
const TAVOLO_FORZA := 12  ## forza/costituzione e «×N» sulle carte del piano

# --- Raggi degli angoli (sezione 5.3) ---
const RAGGIO_CARTA := 5
const RAGGIO := 8  ## pulsanti, campi, riquadri piccoli
const RAGGIO_ZONA := 12  ## tappetini piccoli (zona di comando)
const RAGGIO_RIQUADRO := 18  ## i riquadri dei giocatori sul tavolo 3D
const RAGGIO_PILA_3D := 6  ## gli oggetti della pila sul tavolo 3D
const RAGGIO_CARTELLINO := 3  ## forza/costituzione e «×N» sulle carte del tavolo 3D
const RAGGIO_FINESTRA_3D := 10  ## finestre, riquadri e pannelli sopra il tavolo 3D


# --- Movimento: tre durate a velocità normale, in secondi (sezione 8); Movimenti.durata() le adatta ---
const RAPIDO := 0.12  ## risposta a un clic


## Da chiamare una volta all'avvio (tavolo.gd, _ready): il tema unico vale per ogni controllo della finestra
## e CARATTERE anche per le scritte disegnate a mano (draw_string) e per le misure dei testi.
static func applica(finestra: Window) -> void:
	ThemeDB.fallback_font = CARATTERE
	finestra.theme = tema()


## Tema unico dell'interfaccia: ogni controllo nuovo nasce con i caratteri giusti senza impostarli a mano.
static func tema() -> Theme:
	var t := Theme.new()
	t.default_font = CARATTERE
	for tipo in ["Button", "OptionButton", "CheckBox", "CheckButton"]:
		t.set_font("font", tipo, CARATTERE_FORTE)
	# Pulsanti senza stile proprio e suggerimenti: scuri con il filo d'ottone, come i pannelli del tavolo
	var normale := StyleBoxFlat.new()
	normale.bg_color = Color(TAVOLO_INCHIOSTRO, 0.85)
	normale.border_color = OTTONE_SPENTO
	normale.set_border_width_all(1)
	normale.set_corner_radius_all(RAGGIO)
	normale.content_margin_left = 10
	normale.content_margin_right = 10
	var sopra := normale.duplicate()
	sopra.bg_color = normale.bg_color.lightened(0.12)
	sopra.border_color = OTTONE
	t.set_stylebox("normal", "Button", normale)
	t.set_stylebox("hover", "Button", sopra)
	t.set_stylebox("pressed", "Button", sopra)
	t.set_stylebox("hover_pressed", "Button", sopra)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for n in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(n, "Button", OTTONE_CHIARO)
	t.set_color("font_disabled_color", "Button", TAVOLO_TESTO_TENUE)
	var suggerimento := StyleBoxFlat.new()
	suggerimento.bg_color = TAVOLO_PANNELLO
	suggerimento.border_color = TAVOLO_FILO
	suggerimento.set_border_width_all(1)
	suggerimento.set_corner_radius_all(RAGGIO)
	suggerimento.set_content_margin_all(8)
	t.set_stylebox("panel", "TooltipPanel", suggerimento)
	t.set_color("font_color", "TooltipLabel", TAVOLO_TESTO)
	var campo := StyleBoxFlat.new()
	campo.bg_color = TAVOLO_FOGLIETTO
	campo.border_color = TAVOLO_FILO
	campo.set_border_width_all(1)
	campo.set_corner_radius_all(RAGGIO)
	campo.set_content_margin_all(8)
	var campo_attivo := campo.duplicate() as StyleBoxFlat
	campo_attivo.border_color = OTTONE
	t.set_stylebox("normal", "LineEdit", campo)
	t.set_stylebox("focus", "LineEdit", campo_attivo)
	t.set_color("font_color", "LineEdit", TAVOLO_TESTO)
	t.set_color("font_placeholder_color", "LineEdit", Color(TAVOLO_TESTO_TENUE, 0.7))
	t.set_color("caret_color", "LineEdit", OTTONE_CHIARO)
	return t


# --- Menu, «Nuova partita» e mazzi nello stile del tavolo 3D (Issue #124, docs/mockup/menu.dc.html) ---
const SFONDO_MEZZO := Color("#1d140d")  ## la stanza a metà fra il centro caldo e i bordi, dietro i menu
const PERGAMENA := Color("#f1e7cf")  ## la fascia col nome delle carte del menu
const PULSANTE_LUCE := Color("#33261a")  ## pulsante scuro o riga di un elenco sotto il mouse
const CAMPO_FONDO := Color("#0e0906")  ## campi da scrivere e gruppi di scelte
const MENU_GIOCA := Color("#2a1c11")  ## fondo del disegno di «Gioca»
const MENU_MAZZI := Color("#24301f")  ## fondo del disegno di «Mazzi»
const MENU_OPZIONI := Color("#1f2a36")  ## fondo del disegno di «Opzioni»
const MENU_ESCI := Color("#2b1613")  ## fondo del disegno di «Esci»
const MENU_ONLINE := Color("#16302f")  ## fondo del disegno di «Online» e di «Entra»
const CERALACCA_BORDO := Color("#7d3222")  ## il bordo del sigillo sulla busta di «Entra»
const MENU_PORTA := Color("#6b3a20")  ## il battente della porta di «Esci»
const POSTO_TU := Color("#2d4a2a")  ## dentro l'anello di ogni posto al tavolo
const POSTO_SINISTRA := Color("#24384f")
const POSTO_ALTO := Color("#4f4630")
const POSTO_DESTRA := Color("#4f2418")
const RIGA_BORDO := Color("#4d3b24")  ## bordo di una riga o di un riquadro non scelto
const MENU_AVVISO := Color("#ffb877")  ## avvisi scritti sullo sfondo dei menu

const MENU_TITOLO := 60  ## il nome del gioco nel menu
const MENU_CARTA := 34  ## il nome sulle carte del menu
const MENU_SCHERMATA := 36  ## titolo di una schermata, in alto a sinistra
const MENU_IGNOTO := 46  ## il «?» al posto di un mazzo ancora da scegliere
const MENU_NOME := 26  ## nome di un mazzo in una riga, titolo di un elenco
const MENU_FINESTRA := 32  ## titolo di una finestra
const MENU_MAZZO := 28  ## il mazzo dell'ultima partita
const MENU_VOCE := 19  ## il nome di una riga dentro una finestra
const MENU_RIGA := 17  ## nome di una riga in un elenco
const MENU_TESTO := 16  ## testo e pulsanti dei menu
const MENU_PIEDE := 14  ## la riga in fondo al menu
