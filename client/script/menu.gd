## Menu iniziale nello stile del tavolo 3D (Issue #124; mockup docs/mockup/menu.dc.html approvato dal responsabile
## il 23/12/2026). Lo apre il tavolo quando il ponte manda l'elenco dei mazzi («mazzi»).
## Quattro carte: Gioca, Mazzi, Opzioni, Esci. Con ONLINE acceso sono cinque, più piccole (mockup
## docs/mockup/online-menu.dc.html). Dritte; sotto il mouse «semi-tappano» (15 gradi, bordo d'oro), al
## clic si tappano del tutto e la schermata si apre. In basso a sinistra il mazzo dell'ultima partita, a destra
## «Gioca di nuovo», che riparte con la stessa scelta in un clic.
##
## Regola del responsabile, «LESS IS MORE» (22/12/2026): qui si scrivono solo le cose essenziali, senza parole
## tecniche.
##
## Come le altre schermate non conosce le regole: «Gioca di nuovo» rimanda al ponte la scelta salvata e il
## ponte la controlla (un mazzo che non c'è più torna come avviso).
##
## Paternità (16/12/2026, LICENZE.md): sotto il titolo «di Daniele Diciolla»; in alto a destra «Riconoscimenti»
## (tasto R) apre l'autore del client, le licenze e i crediti dovuti: Forge (GPL-3.0), Scryfall e Wizards of the
## Coast, suoni Kenney, caratteri, Godot.
class_name Menu
extends Control

signal gioca                        ## apre «Nuova partita»
signal gioca_di_nuovo(dati: Dictionary)   ## manda di nuovo l'ultima «nuovaPartita»
signal online                       ## apre «Online»: ospitare un tavolo o entrare in quello di un amico
signal mazzi                        ## apre i mazzi
signal impostazione(quale: String, valore: String)  ## «animazioni», «suoni», «priorita» o «schermo»: il tavolo la salva
signal scarica_tutte(attiva: bool)   ## «Scarica tutte le carte» acceso o spento: il tavolo chiede l'elenco e salva

const FILE_IMPOSTAZIONI := "user://impostazioni.cfg"
const AUTORE := "Daniele Diciolla"
## Righe di «Riconoscimenti»: [titoletto, testo]. Le stesse parti di LICENZE.md e del LICENZE.txt del pacchetto.
const RICONOSCIMENTI := [
	["Gioco", "Ideato e diretto da " + AUTORE + ". © 2026 " + AUTORE + ", tutti i diritti riservati: schermate, tavolo, editor dei mazzi, animazioni e simboli di mana."],
	["Motore delle regole", "Forge, del team di Forge (github.com/Card-Forge/forge), licenza GPL-3.0. Anche la parte che collega Forge al gioco è GPL-3.0: il codice è su github.com/imhalo733-a11y/FRG_ENHANCED."],
	["Illustrazioni", "Scaricate da Scryfall (scryfall.com) mentre giochi. Magic: The Gathering, nomi, testi e illustrazioni delle carte appartengono a Wizards of the Coast."],
	["Suoni", "Kenney Vleugels (kenney.nl), licenza CC0."],
	["Caratteri", "Alegreya e Alegreya Sans (Huerta Tipográfica), SIL Open Font License 1.1."],
	["Motore grafico", "Godot Engine (godotengine.org), licenza MIT."],
]
## L'online è messo da parte dal responsabile (23/12/2026): codice e prove restano, la carta «Online» non si vede.
## Per riaccenderlo basta mettere true (il resto in docs/CLIENT.md, «Riaccendere l'online»).
const ONLINE := false
## Le carte: [chiave, nome, colore del disegno]; «online» solo se con_online()
const VOCI := [
	["gioca", "Gioca", Stile.MENU_GIOCA],
	["online", "Online", Stile.MENU_ONLINE],
	["mazzi", "Mazzi", Stile.MENU_MAZZI],
	["opzioni", "Opzioni", Stile.MENU_OPZIONI],
	["esci", "Esci", Stile.MENU_ESCI],
]

var illustrazioni: Illustrazioni
## Nella prova della CI l'ultima partita non si legge dal PC.
var ricorda := true
## Le scelte di oggi, dal tavolo: {"animazioni": "normali", "suoni": "bassi", "priorita": "si", "schermo": "si"}
var valori_impostazioni := {}

## Scaricamento di tutte le carte (Opzioni): acceso, e quante carte ha il catalogo di Forge.
var scarica_tutte_attivo := false
## Carte del catalogo (percorsi, con i retri delle carte a due facce): misurate sul catalogo di Forge del 16/12/2026,
## poi quelle vere quando arriva l'elenco.
var carte_catalogo := 33138

var _ultima := {}
var _carte := {}  ## chiave → Carta
var _in_corso := false  ## una carta si sta tappando: gli altri clic e tasti aspettano
var _pezzi_ultima: Control
var _avviso: Label
var _finestra: Control
var _quale_finestra := ""  ## «impostazioni», «riconoscimenti», «attesa» o niente
var _riga_carte: Label
var _in_cache := -1
var _prossimo_aggiornamento_ms := 0


func _ready() -> void:
	Pezzi.al_centro(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if illustrazioni != null:
		illustrazioni.pronta.connect(func(p: String) -> void:
			if p == String(_ultima.get("illustrazione", "")):
				_costruisci_ultima())
	_ultima = Menu.leggi_ultima() if ricorda else {}
	_costruisci()


## Qualcosa non è andato (per esempio «Gioca di nuovo» con un mazzo che non c'è più).
func avvisa(testo: String) -> void:
	if _quale_finestra == "attesa":
		_chiudi_finestra()
	_avviso.text = testo


## La partita sta per cominciare: solo un riquadro al centro, niente da premere.
func attendi(testo: String) -> void:
	_avviso.text = ""
	_apri_finestra("attesa", Pezzi.attesa(testo))


func ha_ultima() -> bool:
	return not _ultima.get("dati", {}).is_empty()


## La carta «Online» c'è se ONLINE è acceso, e sempre nella prova automatica che gioca una partita online.
static func con_online() -> bool:
	if ONLINE:
		return true
	var argomenti := OS.get_cmdline_user_args()
	return "--prova" in argomenti and Array(argomenti).any(func(a: String) -> bool:
		return a.begins_with("--prova-ospita=") or a.begins_with("--prova-entra="))


## I tasti (non scritti sulle carte): Invio = Gioca, O = Online (se c'è), M = Mazzi, I = Opzioni, R = Riconoscimenti, Esc = Esci.
## Con una finestra aperta Invio ed Esc la chiudono.
func _unhandled_key_input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	match k.keycode:
		KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE:
			if _quale_finestra == "":
				_tocca("esci" if k.keycode == KEY_ESCAPE else "gioca")
			elif _quale_finestra != "attesa":
				_chiudi_finestra()
		KEY_O:
			if not _carte.has("online"):
				return
			_tocca("online")
		KEY_M:
			_tocca("mazzi")
		KEY_I:
			if _quale_finestra == "impostazioni":
				_chiudi_finestra()
			else:
				_tocca("opzioni")
		KEY_R:
			apri_riconoscimenti(_quale_finestra != "riconoscimenti")
		_:
			return
	get_viewport().set_input_as_handled()


func apri_impostazioni(aperte: bool) -> void:
	if aperte:
		_costruisci_impostazioni()
	elif _quale_finestra == "impostazioni":
		_chiudi_finestra()


## Le scelte sono cambiate fuori da qui (F11 per lo schermo intero).
func aggiorna_impostazioni(valori: Dictionary) -> void:
	valori_impostazioni = valori
	if _quale_finestra == "impostazioni":
		_costruisci_impostazioni()


func apri_riconoscimenti(aperti: bool) -> void:
	if _quale_finestra == "attesa":
		return
	if aperti:
		_costruisci_riconoscimenti()
	elif _quale_finestra == "riconoscimenti":
		_chiudi_finestra()


## Mentre le Opzioni sono aperte, la riga delle carte si aggiorna una volta al secondo.
func _process(_delta: float) -> void:
	if _quale_finestra != "impostazioni" or _riga_carte == null or not is_instance_valid(_riga_carte) \
			or Time.get_ticks_msec() < _prossimo_aggiornamento_ms:
		return
	_prossimo_aggiornamento_ms = Time.get_ticks_msec() + 1000
	_riga_carte.text = testo_carte()


## La riga sotto «Carte»: quanto pesa scaricarle tutte, o quante ne mancano.
func testo_carte() -> String:
	if illustrazioni == null:
		return "Non disponibile"
	if _in_cache < 0:
		_in_cache = DirAccess.get_files_at(Illustrazioni.CARTELLA).size() if DirAccess.dir_exists_absolute(Illustrazioni.CARTELLA) else 0
	if scarica_tutte_attivo:
		var mancano := illustrazioni.sfondo_mancanti()
		if mancano == 0 and illustrazioni.sfondo_totale == 0:
			return "Preparo l'elenco…"
		if mancano == 0:
			return "Tutte sul PC"
		return "Mancano circa " + Menu.peso(float(mancano) * illustrazioni.peso_medio() / 1073741824.0)
	var mancano_stima := maxi(0, carte_catalogo * 2 - _in_cache)
	return "Circa " + Menu.peso(float(mancano_stima) * illustrazioni.peso_medio() / 1073741824.0)


static func peso(gb: float) -> String:
	return ("%.1f GB" % gb).replace(".", ",") if gb >= 1.0 else "%d MB" % int(round(gb * 1024.0))


static func migliaia(n: int) -> String:
	var t := str(n)
	var r := ""
	while t.length() > 3:
		r = "." + t.right(3) + r
		t = t.left(t.length() - 3)
	return t + r


# ---------------------------------------------------------------- l'ultima partita, salvata sul PC

## Dopo «Inizia la partita»: la scelta e quello che serve per mostrarla nel menu.
static func salva_scelta(dati: Dictionary, titolo: String, illustrazione: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(FILE_IMPOSTAZIONI)
	cfg.set_value("ultima", "dati", dati)
	cfg.set_value("ultima", "titolo", titolo)
	cfg.set_value("ultima", "illustrazione", illustrazione)
	cfg.save(FILE_IMPOSTAZIONI)


static func leggi_ultima() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(FILE_IMPOSTAZIONI) != OK or not cfg.has_section("ultima"):
		return {}
	var r := {}
	for k in cfg.get_section_keys("ultima"):
		r[k] = cfg.get_value("ultima", k)
	return r


# ---------------------------------------------------------------- disegno

func _costruisci() -> void:
	add_child(Pezzi.sfondo())
	var titolo := Pezzi.testo("FRG Enhanced", Stile.MENU_TITOLO, Stile.TAVOLO_TESTO_FORTE, Stile.TITOLO_NERO)
	titolo.position = Vector2(41, 14)
	add_child(titolo)
	var autore := Pezzi.testo("di " + AUTORE, Stile.TESTO_L, Stile.OTTONE_CHIARO)
	autore.name = "autore"
	autore.position = Vector2(42, 93)
	add_child(autore)
	var crediti := Pezzi.pulsante("Riconoscimenti", Vector2(1277, 28), Vector2(135, 44))
	crediti.name = "voce_riconoscimenti"
	crediti.pressed.connect(func() -> void: apri_riconoscimenti(true))
	add_child(crediti)
	var cinque := Menu.con_online()
	var x := 48.0 if cinque else 114.0
	for v in VOCI:
		var chiave := String(v[0])
		if chiave == "online" and not cinque:
			continue
		var c := Carta.new()
		c.name = "voce_" + chiave
		if cinque:
			c.costruisci(chiave, String(v[1]), v[2], Carta.MISURA_CINQUE, Carta.SCALA_CINQUE)
		else:
			c.costruisci(chiave, String(v[1]), v[2])
		c.position = Vector2(x, 226 if cinque else 216)
		c.pressed.connect(func() -> void: _tocca(chiave))
		add_child(c)
		_carte[chiave] = c
		x += 276.0 if cinque else 314.0
	_costruisci_ultima()
	_avviso = Pezzi.testo("", Stile.TESTO_L, Stile.MENU_AVVISO)
	_avviso.name = "avviso"
	_avviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_avviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_avviso.position = Vector2(320, 640)
	_avviso.size = Vector2(800, 60)
	add_child(_avviso)
	var piede := Pezzi.testo("Progetto gratuito, non affiliato a Wizards of the Coast.", Stile.MENU_PIEDE, Stile.TAVOLO_TESTO_TENUE)
	piede.position = Vector2(32, 874)
	add_child(piede)


## Il mazzo dell'ultima partita e «Gioca di nuovo»; la prima volta non c'è niente.
func _costruisci_ultima() -> void:
	Pezzi.togli(_pezzi_ultima)
	_pezzi_ultima = null
	if not ha_ultima():
		return
	_pezzi_ultima = Control.new()
	_pezzi_ultima.name = "ultima"
	_pezzi_ultima.size = size
	_pezzi_ultima.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pezzi_ultima)
	var x := 32.0
	var trama: Texture2D = illustrazioni.trama(String(_ultima.get("illustrazione", ""))) if illustrazioni != null else null
	if trama != null:
		_pezzi_ultima.add_child(Pezzi.arte(trama, Rect2(x, 740, 130, 92), Stile.OTTONE_CHIARO, 2))
		x += 150.0
	var scritta := Pezzi.testo("Ultima partita", Stile.MENU_TESTO, Stile.OTTONE_CHIARO)
	scritta.position = Vector2(x, 757)
	_pezzi_ultima.add_child(scritta)
	_pezzi_ultima.add_child(Pezzi.riga(String(_ultima.get("titolo", "")), Stile.MENU_MAZZO, Stile.TAVOLO_TESTO_FORTE,
			Rect2(x, 776, 1070.0 - x, 40), Stile.TITOLO))
	var dati: Dictionary = _ultima.get("dati", {})
	var di_nuovo := Pezzi.principale("Gioca di nuovo", Vector2(1112, 750), Vector2(300, 66))
	di_nuovo.name = "gioca_di_nuovo"
	di_nuovo.pressed.connect(func() -> void:
		if not _in_corso:
			gioca_di_nuovo.emit(dati))
	_pezzi_ultima.add_child(di_nuovo)


## Il clic su una carta: si tappa del tutto, poi si apre la schermata (meno di 0,2 secondi in tutto).
func _tocca(chiave: String) -> void:
	if _in_corso or _quale_finestra != "":
		return
	_in_corso = true
	var c: Carta = _carte[chiave]
	var attesa := c.tappa()
	if attesa > 0.0:
		await get_tree().create_timer(attesa).timeout
	_in_corso = false
	match chiave:
		"gioca":
			gioca.emit()
		"online":
			online.emit()
		"mazzi":
			mazzi.emit()
		"opzioni":
			c.raddrizza()
			apri_impostazioni(true)
		"esci":
			get_tree().quit()


func _apri_finestra(quale: String, f: Control) -> void:
	Pezzi.togli(_finestra)
	_finestra = f
	_quale_finestra = quale
	f.name = quale
	add_child(f)
	_ferma_carte(true)


func _chiudi_finestra() -> void:
	Pezzi.togli(_finestra)
	_finestra = null
	_quale_finestra = ""
	_ferma_carte(false)


## Con una finestra aperta le carte sotto stanno dritte e non si raggiungono neanche con la tastiera.
func _ferma_carte(ferme: bool) -> void:
	for chiave in _carte:
		var c: Carta = _carte[chiave]
		c.ferma(ferme)


func _costruisci_impostazioni() -> void:
	const LARGO := 640.0
	const MARGINE := 32.0
	_apri_finestra("impostazioni", Pezzi.finestra("Opzioni", Vector2(LARGO, 592), _chiudi_finestra))
	var p := Pezzi.pannello(_finestra)
	var righe := [
		["tavolo", "Tavolo", "", TemaTavolo.SCELTE.map(func(t: String) -> Array: return [t, TemaTavolo.NOMI[t]])],
		["schermo", "Schermo intero", "Anche con il tasto F11", [["si", "Sì"], ["no", "No"]]],
		["animazioni", "Animazioni", "", [["normali", "Normali"], ["veloci", "Veloci"], ["spente", "Spente"]]],
		["suoni", "Suoni", "", [["normali", "Normali"], ["bassi", "Bassi"], ["spenti", "Spenti"]]],
		["priorita", "Passa da solo", "Ti fermi solo quando serve", [["si", "Sì"], ["no", "No"]]],
	]
	var y := Pezzi.CONTENUTO + 8.0
	for r in righe:
		var quale := String(r[0])
		_nome_opzione(p, String(r[1]), String(r[2]), Vector2(MARGINE, y))
		var gruppo := Pezzi.scelte(r[3], String(valori_impostazioni.get(quale, "")), Vector2(LARGO - MARGINE, y + 5.0),
				func(valore: String) -> void:
					impostazione.emit(quale, valore)
					_costruisci_impostazioni())
		gruppo.name = "impostazione_" + quale
		p.add_child(gruppo)
		y += 68.0
	# Scaricare tutte le carte (richiesta del responsabile, 16/12/2026): spento finché non lo si accende,
	# perché sono gigabyte. All'avvio si scaricano comunque le carte dei tuoi mazzi.
	_riga_carte = _nome_opzione(p, "Carte", testo_carte(), Vector2(MARGINE, y))
	_riga_carte.name = "riga_carte"
	var scarica := Pezzi.pulsante("Ferma" if scarica_tutte_attivo else "Scarica tutte", Vector2(LARGO - MARGINE - 150.0, y + 2.0), Vector2(150, 44))
	scarica.name = "impostazione_carte"
	scarica.pressed.connect(func() -> void:
		scarica_tutte_attivo = not scarica_tutte_attivo
		scarica_tutte.emit(scarica_tutte_attivo)
		_costruisci_impostazioni())
	p.add_child(scarica)


## Il nome di una riga delle Opzioni, con una riga piccola sotto se serve; torna la riga piccola (o il nome).
func _nome_opzione(p: Panel, nome: String, sotto: String, dove: Vector2) -> Label:
	var n := Pezzi.testo(nome, Stile.MENU_VOCE, Stile.TAVOLO_TESTO, Stile.CARATTERE_FORTE)
	n.position = dove + Vector2(0, 11.0 if sotto == "" else 0.0)
	p.add_child(n)
	if sotto == "":
		return n
	var s := Pezzi.testo(sotto, Stile.MENU_TESTO, Stile.TAVOLO_TESTO_TENUE)
	s.position = dove + Vector2(0, 24)
	p.add_child(s)
	return s


## «Riconoscimenti»: chi ha fatto il gioco e i crediti dovuti (LICENZE.md). Si chiude con Chiudi, Esc, R o un clic fuori.
func _costruisci_riconoscimenti() -> void:
	const MISURA := Vector2(900, 514)
	_apri_finestra("riconoscimenti", Pezzi.finestra("Riconoscimenti", MISURA, _chiudi_finestra))
	var p := Pezzi.pannello(_finestra)
	var y := Pezzi.CONTENUTO
	for r in RICONOSCIMENTI:
		var nome := Pezzi.testo(String(r[0]), Stile.TESTO_L, Stile.TAVOLO_TESTO_FORTE, Stile.TITOLO)
		nome.position = Vector2(32, y - 2.0)
		p.add_child(nome)
		var d := Pezzi.paragrafo(String(r[1]), Stile.MENU_TESTO, Stile.TAVOLO_TESTO, Vector2(240, y), MISURA.x - 272.0)
		p.add_child(d)
		y += maxf(d.get_minimum_size().y, 24.0) + 14.0
	p.add_child(Pezzi.paragrafo("Progetto gratuito e non ufficiale: non è affiliato a Wizards of the Coast, a Scryfall né al team di Forge. Licenze complete nella cartella gioco\\LICENZE.",
			Stile.MENU_TESTO, Stile.TAVOLO_TESTO_TENUE, Vector2(32, y + 4.0), MISURA.x - 64.0))


## Testo di «Riconoscimenti» tutto insieme, per il controllo della CI.
func testo_riconoscimenti() -> String:
	var righe: Array = []
	for r in RICONOSCIMENTI:
		righe.append(String(r[0]) + ": " + String(r[1]))
	return "\n".join(righe)


## Una carta del menu. Il pulsante (la zona che sente il mouse) non si muove mai: gira solo il disegno dentro. Se
## girasse anche la zona, con il mouse sul bordo la carta uscirebbe e rientrerebbe da sotto il puntatore, tremando.
class Carta:
	extends Button

	const MISURA := Vector2(270, 356)
	const SCALA := 5.0 / 3.0  ## dal disegno del mockup (160×120) alla carta
	const MISURA_CINQUE := Vector2(240, 330)  ## con «Online» nel menu
	const SCALA_CINQUE := 1.5
	const FASCIA := 70.0
	const SPESSORE := 3
	const MEZZO_TAP := 15.0
	const TAP := 90.0

	var _disegno: Panel
	var _tappata := false
	var _ferma := false
	var _moto: Tween

	func costruisci(chiave: String, nome: String, fondo: Color, misura := MISURA, scala := SCALA) -> void:
		size = misura
		for n in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			add_theme_stylebox_override(n, StyleBoxEmpty.new())
		tooltip_text = ""
		_disegno = Panel.new()
		_disegno.size = misura
		_disegno.pivot_offset = misura / 2.0
		_disegno.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_disegno)
		_bordo(false)
		var arte := Panel.new()
		var st := StyleBoxFlat.new()
		st.bg_color = fondo
		st.corner_radius_bottom_left = Stile.RAGGIO_ZONA - SPESSORE
		st.corner_radius_bottom_right = Stile.RAGGIO_ZONA - SPESSORE
		arte.add_theme_stylebox_override("panel", st)
		arte.position = Vector2(SPESSORE, FASCIA + SPESSORE)
		arte.size = Vector2(misura.x - SPESSORE * 2.0, misura.y - FASCIA - SPESSORE * 2.0)
		arte.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_disegno.add_child(arte)
		var segno := Segno.new()
		segno.quale = chiave
		segno.scala = scala
		segno.fondo = fondo
		segno.size = arte.size
		segno.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arte.add_child(segno)
		_disegno.add_child(Pezzi.riga(nome, Stile.MENU_CARTA, Stile.TAVOLO_INCHIOSTRO,
				Rect2(21, SPESSORE, misura.x - 42.0, FASCIA), Stile.TITOLO_NERO))
		mouse_entered.connect(_aggiorna)
		mouse_exited.connect(_aggiorna)
		focus_entered.connect(_aggiorna)
		focus_exited.connect(_aggiorna)

	## Tap completo. Torna quanti secondi aspettare prima di aprire la schermata (0 con le animazioni spente).
	func tappa() -> float:
		_tappata = true
		_aggiorna()
		var d := Movimenti.durata(0.18)
		return d + 0.01 if d > 0.0 else 0.0

	func ferma(si: bool) -> void:
		_ferma = si
		focus_mode = Control.FOCUS_NONE if si else Control.FOCUS_ALL
		_aggiorna()

	## Torna com'era, dietro la finestra delle Opzioni. Il clic lascia il fuoco sulla carta: senza toglierlo
	## resterebbe inclinata dopo che il mouse se n'è andato.
	func raddrizza() -> void:
		_tappata = false
		release_focus()
		_aggiorna()

	## Inclinazione di adesso, in gradi: per la prova automatica.
	func gradi() -> float:
		return _disegno.rotation_degrees

	func _aggiorna() -> void:
		var viva := not _ferma and (is_hovered() or has_focus())
		var gradi_nuovi := TAP if _tappata else (MEZZO_TAP if viva else 0.0)
		_bordo(viva or _tappata)
		z_index = 10 if _tappata else (9 if viva else 0)
		if _moto != null:
			_moto.kill()
		var d := Movimenti.durata(0.18)
		if d <= 0.0:
			_disegno.rotation_degrees = gradi_nuovi
			return
		_moto = create_tween()
		_moto.tween_property(_disegno, "rotation_degrees", gradi_nuovi, d).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	func _bordo(acceso: bool) -> void:
		var st := StyleBoxFlat.new()
		st.bg_color = Stile.PERGAMENA
		st.border_color = Stile.OTTONE_CHIARO if acceso else Stile.TAVOLO_FILO
		# Accesa, il filo d'oro si allarga fuori dalla carta: il disegno dentro non si sposta
		st.set_border_width_all(SPESSORE * 2 if acceso else SPESSORE)
		st.set_expand_margin_all(SPESSORE if acceso else 0)
		st.set_corner_radius_all(Stile.RAGGIO_ZONA + (SPESSORE if acceso else 0))
		st.shadow_color = Color(Stile.OMBRA, 0.7 if acceso else 0.6)
		st.shadow_size = 22 if acceso else 12
		st.shadow_offset = Vector2(0, 14 if acceso else 6)
		_disegno.add_theme_stylebox_override("panel", st)


## I disegni delle carte (anche di «Ospita» ed «Entra», in online.gd), a forme piene come nel mockup (niente immagini da fuori).
class Segno:
	extends Control

	var scala := 1.0
	var quale := ""
	var fondo := Color.TRANSPARENT

	func _draw() -> void:
		draw_set_transform(size / 2.0 - Vector2(80, 60) * scala, 0.0, Vector2.ONE * scala)
		match quale:
			"gioca":
				_forma([44, 30, 116, 30, 146, 96, 14, 96], Stile.TAVOLO_LEGNO)
				_forma([49, 37, 111, 37, 134, 89, 26, 89], Stile.FELTRO_LUCE, Stile.OTTONE, 2.0)
				_forma([70, 41, 90, 41, 92, 54, 68, 54], Stile.OTTONE)
				_forma([36, 56, 51, 56, 46, 76, 29, 76], Stile.OTTONE)
				_forma([109, 56, 124, 56, 131, 76, 114, 76], Stile.OTTONE)
				_forma([66, 64, 94, 64, 97, 86, 63, 86], Stile.PASSA, Stile.PASSA_BORDO, 2.0)
			"ospita":
				# Il tavolo di «Gioca» con il tuo posto già occupato e gli altri tre da riempire
				_forma([44, 30, 116, 30, 146, 96, 14, 96], Stile.TAVOLO_LEGNO)
				_forma([49, 37, 111, 37, 134, 89, 26, 89], Stile.FELTRO_LUCE, Stile.OTTONE, 2.0)
				_tratteggiata([70, 42, 90, 42, 92, 54, 68, 54])
				_tratteggiata([45, 57, 57, 57, 53, 75, 39, 75])
				_tratteggiata([103, 57, 115, 57, 121, 75, 107, 75])
				_forma([66, 64, 94, 64, 97, 86, 63, 86], Stile.PASSA, Stile.PASSA_BORDO, 2.0)
			"entra":
				_riquadro(Rect2(34, 30, 92, 62), Stile.PERGAMENA, Stile.TAVOLO_INCHIOSTRO, 2)
				for l in [[35, 90, 72, 58], [125, 90, 88, 58]]:
					draw_line(Vector2(l[0], l[1]), Vector2(l[2], l[3]), Stile.OTTONE_SCURO, 2.0, true)
				var lembo := PackedVector2Array([Vector2(35, 32), Vector2(80, 68), Vector2(125, 32), Vector2(35, 32)])
				draw_colored_polygon(lembo.slice(0, 3), Stile.OTTONE_CHIARO)
				for k in 3:  # tratti separati con la punta tonda: una linea sola esce dalla busta negli angoli stretti
					draw_line(lembo[k], lembo[k + 1], Stile.OTTONE_SPENTO, 2.0, true)
					draw_circle(lembo[k], 1.0, Stile.OTTONE_SPENTO, true, -1.0, true)
				_disco(Vector2(80, 67), 11.0, Stile.PASSA, Stile.CERALACCA_BORDO, 2.0)
			"online":
				# I quattro posti del tavolo con i loro colori, uniti da un filo
				var filo := PackedVector2Array([Vector2(80, 24), Vector2(122, 60), Vector2(80, 96), Vector2(38, 60), Vector2(80, 24)])
				draw_polyline(filo, Stile.OTTONE, 3.5, true)
				_disco(Vector2(80, 24), 14.0, Stile.POSTO_ALTO, Stile.GIOCATORE_ALTO, 4.0)
				_disco(Vector2(38, 60), 14.0, Stile.POSTO_SINISTRA, Stile.GIOCATORE_SINISTRA, 4.0)
				_disco(Vector2(122, 60), 14.0, Stile.POSTO_DESTRA, Stile.GIOCATORE_DESTRA, 4.0)
				_disco(Vector2(80, 96), 16.0, Stile.POSTO_TU, Stile.GIOCATORE_TU, 4.0)
			"mazzi":
				_dorso(Vector2(66, 30), Stile.OTTONE_SPENTO, Stile.TAVOLO_INCHIOSTRO, 2)
				_dorso(Vector2(60, 25), Stile.OTTONE_SCURO, Stile.TAVOLO_INCHIOSTRO, 2)
				_dorso(Vector2(54, 20), Stile.GRIMORIO_3D, Stile.OTTONE_CHIARO, 3)
				draw_arc(Vector2(79, 55), 12.0, 0.0, TAU, 48, Stile.OTTONE_CHIARO, 3.0, true)
			"opzioni":
				for k in 4:
					var raggio := Vector2.from_angle(k * PI / 4.0) * 40.0
					draw_line(Vector2(80, 60) - raggio, Vector2(80, 60) + raggio, Stile.OTTONE_CHIARO, 11.0, true)
				draw_circle(Vector2(80, 60), 27.0, Stile.OTTONE, true, -1.0, true)
				draw_circle(Vector2(80, 60), 12.0, fondo, true, -1.0, true)
			"esci":
				var arco: Array = [52, 104]
				for k in 25:
					var p := Vector2(80, 46) + Vector2.from_angle(PI + PI * k / 24.0) * 28.0
					arco.append_array([p.x, p.y])
				arco.append_array([108, 104])
				_forma(arco, Stile.PASSA_BORDO)
				# Il battente è la parte sinistra dell'arco, fino al taglio della porta socchiusa
				var battente: Array = [52, 104]
				var fine := PI + PI / 2.0 + asin(6.0 / 28.0)
				for k in 17:
					var p := Vector2(80, 46) + Vector2.from_angle(lerpf(PI, fine, k / 16.0)) * 28.0
					battente.append_array([p.x, p.y])
				battente.append_array([86, 104])
				_forma(battente, Stile.MENU_PORTA, Stile.TAVOLO_INCHIOSTRO, 2.0)
				draw_circle(Vector2(77, 64), 3.5, Stile.OTTONE_CHIARO, true, -1.0, true)
				draw_line(Vector2(20, 104), Vector2(140, 104), Stile.OTTONE, 4.0, true)

	## Una forma piena; il contorno dello stesso colore (o del suo) ne ammorbidisce i bordi, anche inclinata.
	func _forma(numeri: Array, colore: Color, bordo := Color.TRANSPARENT, spessore := 0.6) -> void:
		var punti := PackedVector2Array()
		for i in range(0, numeri.size(), 2):
			punti.append(Vector2(numeri[i], numeri[i + 1]))
		draw_colored_polygon(punti, colore)
		punti.append(punti[0])
		punti.append(punti[1])  # così anche il primo angolo è chiuso bene
		draw_polyline(punti, bordo if bordo.a > 0.0 else colore, spessore, true)

	## Il contorno a trattini di un posto vuoto.
	func _tratteggiata(numeri: Array) -> void:
		var n := numeri.size()
		for i in range(0, n, 2):
			draw_dashed_line(Vector2(numeri[i], numeri[i + 1]), Vector2(numeri[(i + 2) % n], numeri[(i + 3) % n]),
					Stile.OTTONE_CHIARO, 1.8, 4.0, true, true)

	func _disco(centro: Vector2, raggio: float, colore: Color, bordo: Color, spessore: float) -> void:
		draw_circle(centro, raggio + spessore / 2.0, bordo, true, -1.0, true)
		draw_circle(centro, raggio - spessore / 2.0, colore, true, -1.0, true)

	func _dorso(dove: Vector2, colore: Color, bordo: Color, spessore: int) -> void:
		_riquadro(Rect2(dove, Vector2(50, 70)), colore, bordo, spessore)

	func _riquadro(r: Rect2, colore: Color, bordo: Color, spessore: int) -> void:
		var st := StyleBoxFlat.new()
		st.bg_color = colore
		st.border_color = bordo
		st.set_border_width_all(spessore)
		st.set_corner_radius_all(Stile.RAGGIO_CARTA)
		st.corner_detail = 8
		st.anti_aliasing_size = 0.6
		draw_style_box(st, r.grow(spessore / 2.0))
