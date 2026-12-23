## Schermata «Mazzi» nello stile del tavolo 3D (Issue #124, mockup docs/mockup/menu.dc.html): ogni mazzo è una pila
## con il comandante sopra; a destra quello scelto, con la curva di mana e i tipi.
## I mazzi sono quelli dell'editor Commander di Forge: il ponte li elenca, apre, salva ed elimina.
## Questa schermata manda solo richieste e disegna le risposte; non decide nulla sulle regole.
class_name MazziUtente
extends Control

## Una richiesta per il ponte (mazziUtente, apriMazzo, salvaMazzo, eliminaMazzo): la manda il tavolo.
signal richiesta(tipo: String, dati: Dictionary)
signal indietro
## «Gioca»: apre «Nuova partita» con il mazzo già scelto.
signal gioca(nome: String)
## Apre l'editor: «origine» è "utente", "precostruito" o "" per un mazzo nuovo.
signal modifica(nome: String, origine: String)

const GRIGLIA := Rect2(32, 96, 1048, 772)
const DESTRA := Rect2(1112, 96, 300, 634)
const COLONNE := 4
## Una pila: la carta, il nome e i colori sotto. Le misure sono dentro la griglia.
const INIZIO := Vector2(58, 36)
const PASSO := Vector2(248, 352)
const CARTA := Vector2(178, 249)
const NOMI_TIPI := [["Land", "Terre"], ["Creature", "Creature"], ["Artifact", "Artefatti"], ["Instant", "Istantanei"],
	["Sorcery", "Stregonerie"], ["Enchantment", "Incantesimi"], ["Planeswalker", "Planeswalker"], ["Battle", "Battaglie"]]

var illustrazioni: Illustrazioni
## Elenco «commander» del messaggio «mazzi»: i precostruiti da copiare.
var precostruiti: Array = []
## Il mazzo da mostrare appena arriva l'elenco (per esempio quello appena salvato nell'editor).
var preferito := ""

var _mazzi: Array = []
var _caricati := false
var _scelto := ""
var _dettaglio := {}
var _filtro := ""
var _avviso := ""
var _duplica := false

var _scorri: ScrollContainer
var _pile: Control
var _destra: Control
var _finestra: Control


func _ready() -> void:
	position = Vector2.ZERO
	size = Pezzi.SCHERMO
	mouse_filter = Control.MOUSE_FILTER_STOP
	_costruisci()
	aggiorna()


## Chiede di nuovo l'elenco al ponte.
func aggiorna() -> void:
	richiesta.emit("mazziUtente", {})


func avvisa(testo: String) -> void:
	_avviso = testo
	_duplica = false
	_costruisci_destra()


func nomi() -> Array:
	var r: Array = []
	for m in _mazzi:
		r.append(String(m.get("nome", "")))
	return r


func caricati() -> bool:
	return _caricati


func scelto() -> String:
	return _scelto


func dettaglio() -> Dictionary:
	return _dettaglio


## Le risposte del ponte che riguardano questa schermata.
func ricevi(m: Dictionary) -> void:
	var d: Dictionary = m.get("dati", {})
	match String(m.get("tipo", "")):
		"mazziUtente":
			_mazzi = d.get("mazzi", [])
			_caricati = true
			if _indice(_scelto) < 0 and _indice(preferito) >= 0:
				_scelto = preferito
				_dettaglio = {}
			if _indice(_scelto) < 0:
				_scelto = String(_mazzi[0].get("nome", "")) if not _mazzi.is_empty() else ""
				_dettaglio = {}
			_costruisci_griglia()
			_chiedi_dettaglio()
		"mazzo":
			if String(d.get("origine", "")) == "utente" and String(d.get("nome", "")) == _scelto:
				_dettaglio = d
				if _duplica:
					_duplica = false
					_salva_copia()
				_costruisci_destra()
		"mazzoSalvato":
			_scelto = String(d.get("nome", ""))
			_dettaglio = d
			_avviso = ""
			aggiorna()
		"mazzoEliminato":
			_avviso = ""
			_scelto = ""
			_dettaglio = {}
			aggiorna()
		"messaggio":
			avvisa(String(d.get("testo", "")))


func scegli(nome: String) -> void:
	if _indice(nome) < 0:
		return
	_scelto = nome
	_dettaglio = {}
	_avviso = ""
	_costruisci_griglia()
	_chiedi_dettaglio()


func duplica() -> void:
	if _scelto == "":
		return
	if _dettaglio.is_empty():
		_duplica = true
		_chiedi_dettaglio()
	else:
		_salva_copia()


func elimina(senza_chiedere := false) -> void:
	if _scelto == "":
		return
	var nome := _scelto
	if senza_chiedere:
		richiesta.emit("eliminaMazzo", {"nome": nome})
		return
	_apri_finestra(Pezzi.domanda("Elimini «%s»?" % (nome if nome.length() <= 24 else nome.left(23).strip_edges() + "…"), "Non si può annullare.", "Tienilo", "Elimina", true, chiudi_finestra,
			func() -> void:
				chiudi_finestra()
				richiesta.emit("eliminaMazzo", {"nome": nome})))


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		if _finestra != null:
			chiudi_finestra()
		else:
			indietro.emit()
		get_viewport().set_input_as_handled()


func _apri_finestra(f: Control) -> void:
	chiudi_finestra()
	_finestra = f
	f.name = "finestra"
	add_child(f)


func chiudi_finestra() -> void:
	Pezzi.togli(_finestra)
	_finestra = null


# ---------------------------------------------------------------- disegno

func _costruisci() -> void:
	add_child(Pezzi.sfondo())
	Pezzi.testata(self, "‹ Menu", "Mazzi", func() -> void: indietro.emit())
	var cerca := Pezzi.campo("Cerca", Rect2(780, 28, 300, 44))
	cerca.name = "cerca"
	cerca.text_changed.connect(func(t: String) -> void:
		_filtro = t
		_costruisci_griglia())
	add_child(cerca)
	add_child(Pezzi.riquadro(GRIGLIA, Stile.TAVOLO_FILO))
	_scorri = ScrollContainer.new()
	Pezzi.fai_scorrevole(_scorri, GRIGLIA.grow(-6.0))
	add_child(_scorri)
	_pile = Control.new()
	_scorri.add_child(_pile)
	_destra = Control.new()
	_destra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_destra)
	_costruisci_griglia()
	_costruisci_destra()


func _visibili() -> Array:
	var f := _filtro.strip_edges().to_lower()
	return _mazzi.filter(func(m: Dictionary) -> bool:
		return f == "" or (String(m.get("nome", "")) + " " + " ".join(PackedStringArray(m.get("comandanti", [])))).to_lower().contains(f))


func _costruisci_griglia() -> void:
	if _pile == null:
		return
	for f in _pile.get_children():
		_pile.remove_child(f)
		f.queue_free()
	if not _caricati:
		return
	var voci := _visibili()
	# Il primo posto è per i mazzi nuovi: tratteggiato, come ogni posto vuoto
	var nuovo := _posto_vuoto("Nuovo mazzo", Rect2(INIZIO, Vector2(CARTA.x, 151)), true)
	nuovo.name = "nuovo_mazzo"
	nuovo.pressed.connect(func() -> void: modifica.emit("", ""))
	_pile.add_child(nuovo)
	if not precostruiti.is_empty():
		var copia := _posto_vuoto("Copia un precostruito", Rect2(INIZIO + Vector2(0, 165), Vector2(CARTA.x, 75)), false)
		copia.name = "copia_precostruito"
		copia.pressed.connect(apri_copia)
		_pile.add_child(copia)
	for k in voci.size():
		_pile.add_child(_pila(voci[k], k + 1))
	if voci.is_empty():
		var vuoto := Pezzi.testo("Non hai ancora mazzi." if _mazzi.is_empty() else "Nessun mazzo trovato.", Stile.MENU_VOCE, Stile.TAVOLO_TESTO)
		vuoto.position = _dove(1) + Vector2(0, 60)
		_pile.add_child(vuoto)
	var righe := int(ceil(float(voci.size() + 1) / COLONNE))
	_pile.custom_minimum_size = Vector2(GRIGLIA.size.x - 28.0, INIZIO.y + righe * PASSO.y)


func _dove(k: int) -> Vector2:
	return INIZIO + Vector2(k % COLONNE, k / COLONNE) * PASSO


func _posto_vuoto(scritta: String, r: Rect2, piu: bool) -> Button:
	var b := Button.new()
	b.position = r.position
	b.size = r.size
	for n in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(n, Pezzi.stile(Color(Stile.NERO, 0.3) if n == "normal" else Stile.PULSANTE_LUCE, Color.TRANSPARENT, Stile.RAGGIO_ZONA, 0))
	b.draw.connect(func() -> void: Pezzi.tratteggio(b, Rect2(Vector2.ZERO, r.size).grow(-1.0), Stile.RAGGIO_ZONA, Stile.OTTONE_SCURO, 2.0))
	var t := Pezzi.testo(scritta, Stile.TESTO_L, Stile.TAVOLO_TESTO, Stile.SANS_MEDIO)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.position = Vector2(0, 26.0 if piu else 0.0)
	t.size = r.size
	b.add_child(t)
	if piu:
		var segno := Pezzi.testo("+", Stile.MENU_IGNOTO, Stile.OTTONE_CHIARO, Stile.TITOLO)
		segno.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		segno.position = Vector2(0, 28)
		segno.size = Vector2(r.size.x, 50)
		b.add_child(segno)
	return b


## Un mazzo: la carta del comandante sopra altre due che sporgono, il nome e i colori. Un disco dice quante carte ha
## solo quando non sono 100.
func _pila(m: Dictionary, k: int) -> Button:
	var nome := String(m.get("nome", ""))
	var acceso := nome == _scelto
	var b := Button.new()
	b.name = "mazzo_%d" % (k - 1)
	b.position = _dove(k) - Vector2(29, 4)
	b.size = Vector2(236, 330)
	for n in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(n, StyleBoxEmpty.new())
	b.add_theme_stylebox_override("focus", _contorno(Stile.PASSA_BORDO))
	b.pressed.connect(func() -> void: scegli(nome))
	b.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.double_click and e.button_index == MOUSE_BUTTON_LEFT:
			modifica.emit(nome, "utente"))
	var carta := Rect2(Vector2(29, 4), CARTA)
	for passo in [12.0, 6.0]:
		var sotto := Panel.new()
		sotto.add_theme_stylebox_override("panel", Pezzi.stile(Stile.MUCCHIO_OMBRA, Stile.OTTONE_SPENTO, Stile.RAGGIO))
		sotto.position = carta.position + Vector2(passo, passo)
		sotto.size = CARTA
		sotto.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(sotto)
	var bordo := Panel.new()
	var st := Pezzi.stile(Stile.TAVOLO_INCHIOSTRO, Stile.OTTONE_CHIARO if acceso else Color.TRANSPARENT, Stile.RAGGIO + 4, 4)
	if acceso:
		st.shadow_color = Color(Stile.OTTONE_CHIARO, 0.25)
		st.shadow_size = 20
	bordo.add_theme_stylebox_override("panel", st)
	bordo.position = carta.position - Vector2(4, 4)
	bordo.size = CARTA + Vector2(8, 8)
	bordo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bordo.visible = acceso
	b.add_child(bordo)
	var vista := CartaVista.intera(m.get("comandante", {}), CARTA)
	vista.position = carta.position
	vista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(vista)
	# Sotto il mouse il contorno d'ottone, come una carta che si può giocare
	b.mouse_entered.connect(func() -> void:
		if not acceso:
			bordo.add_theme_stylebox_override("panel", Pezzi.stile(Stile.TAVOLO_INCHIOSTRO, Stile.OTTONE_SPENTO, Stile.RAGGIO + 4, 4))
			bordo.visible = true)
	b.mouse_exited.connect(func() -> void: bordo.visible = acceso)
	var carte := int(m.get("carte", 100))
	if carte != 100 or String(m.get("problema", "")) != "":
		b.add_child(_disco(str(carte) if carte != 100 else "!", carta.end - Vector2(4, 12)))
	var titolo := Pezzi.riga(nome, Stile.TAVOLO_SIGLA, Stile.OTTONE_CHIARO if acceso else Stile.TAVOLO_TESTO_FORTE,
			Rect2(0, carta.end.y + 18.0, b.size.x, 30), Stile.TITOLO)
	titolo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_child(titolo)
	var colori := Mana.icone(ElencoMazzi.simboli(m), 19.0)
	colori.position = Vector2((b.size.x - colori.size.x) / 2.0, carta.end.y + 51.0)
	b.add_child(colori)
	return b


func _contorno(colore: Color) -> StyleBoxFlat:
	var st := Pezzi.stile(Color.TRANSPARENT, colore, Stile.RAGGIO, 3)
	st.draw_center = false
	return st


func _disco(scritta: String, centro: Vector2) -> Panel:
	const LATO := 54.0
	var d := Panel.new()
	d.add_theme_stylebox_override("panel", Pezzi.stile(Stile.TAVOLO_INCHIOSTRO, Stile.COMBATTIMENTO, int(LATO / 2.0), 3))
	d.position = centro - Vector2.ONE * LATO / 2.0
	d.size = Vector2.ONE * LATO
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := Pezzi.testo(scritta, Stile.TAVOLO_SIGLA, Stile.MENU_AVVISO, Stile.TITOLO_NERO)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.size = d.size
	d.add_child(t)
	return d


func _costruisci_destra() -> void:
	if _destra == null:
		return
	for f in _destra.get_children():
		_destra.remove_child(f)
		f.queue_free()
	var m := _voce(_scelto)
	if m.is_empty():
		if _avviso != "":
			_destra.add_child(Pezzi.paragrafo(_avviso, Stile.TESTO_L, Stile.MENU_AVVISO, DESTRA.position, DESTRA.size.x))
		return
	var p := Pezzi.riquadro(DESTRA, Stile.TAVOLO_FILO)
	_destra.add_child(p)
	const X := 20.0
	var largo := DESTRA.size.x - X * 2.0
	var nome := Pezzi.paragrafo("", Stile.MENU_MAZZO, Stile.TAVOLO_TESTO_FORTE, Vector2(X, 14), largo)
	nome.add_theme_font_override("font", Stile.TITOLO)
	nome.add_theme_constant_override("line_spacing", -4)
	nome.max_lines_visible = 3
	nome.text = String(m.get("nome", ""))
	p.add_child(nome)
	var y := nome.position.y + nome.get_minimum_size().y + 2.0
	var comandante := Pezzi.paragrafo("\n".join(PackedStringArray(m.get("comandanti", []))), Stile.MENU_RIGA, Stile.TAVOLO_TESTO, Vector2(X, y), largo)
	p.add_child(comandante)
	y += comandante.get_minimum_size().y + 12.0
	var colori := Mana.icone(ElencoMazzi.simboli(m), 23.0)
	colori.position = Vector2(X, y)
	p.add_child(colori)
	y += 37.0
	var manca := ElencoMazzi.manca(m)
	if manca != "":
		# Con 100 carte il problema è un altro: lo dice Forge (per esempio una carta fuori dai colori del comandante)
		var scritta := String(m.get("problema", "")).strip_edges() if int(m.get("carte", 100)) == 100 else manca
		y += _riquadro_avviso(p, scritta, Vector2(X, y), largo) + 14.0
	var statistiche: Dictionary = _dettaglio.get("statistiche", {})
	if not statistiche.is_empty():
		var titolo := Pezzi.testo("Curva di mana", Stile.MENU_TESTO, Stile.OTTONE_CHIARO)
		titolo.position = Vector2(X, y)
		p.add_child(titolo)
		var curva := Pezzi.Curva.new()
		curva.valori = statistiche.get("curva", [])
		curva.position = Vector2(X - 2.0, y + 30.0)
		curva.size = Vector2(largo + 4.0, 134)
		curva.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(curva)
		y += 182.0
		var tipi: Dictionary = statistiche.get("tipi", {})
		var i := 0
		for t in NOMI_TIPI:
			var quante := int(tipi.get(t[0], 0))
			if quante == 0:
				continue
			var dove := Vector2(X + (i % 2) * 138.0, y + (i / 2) * 25.0)
			p.add_child(Pezzi.riga(String(t[1]), Stile.MENU_TESTO, Stile.TAVOLO_TESTO_TENUE, Rect2(dove, Vector2(96, 24))))
			var n := Pezzi.riga(str(quante), Stile.MENU_TESTO, Stile.TAVOLO_TESTO, Rect2(dove + Vector2(92, 0), Vector2(30, 24)), Stile.CARATTERE_FORTE)
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			p.add_child(n)
			i += 1
		y += ceilf(i / 2.0) * 25.0 + 14.0
	if _avviso != "":
		p.add_child(Pezzi.paragrafo(_avviso, Stile.MENU_TESTO, Stile.MENU_AVVISO, Vector2(X, y), largo))

	var scelto := _scelto
	var gioca_b := Pezzi.principale("Gioca", Vector2(1112, 750), Vector2(300, 66))
	gioca_b.name = "gioca_mazzo"
	gioca_b.pressed.connect(func() -> void: gioca.emit(scelto))
	_destra.add_child(gioca_b)
	var azioni := [
		["Modifica", "modifica", func() -> void: modifica.emit(scelto, "utente")],
		["Duplica", "duplica", duplica],
		["Elimina", "elimina", func() -> void: elimina()],
	]
	for k in azioni.size():
		var b := Pezzi.pulsante(String(azioni[k][0]), Vector2(1112 + k * 102.5, 826), Vector2(95, 44), k == 2)
		b.name = String(azioni[k][1])
		b.pressed.connect(azioni[k][2])
		_destra.add_child(b)


## Un avviso sul mazzo nel riquadro arancio; torna quanto è alto.
func _riquadro_avviso(p: Panel, scritta: String, dove: Vector2, largo: float) -> float:
	var t := Pezzi.paragrafo("", Stile.MENU_TESTO, Stile.MENU_AVVISO, Vector2(14, 8), largo - 28.0)
	t.max_lines_visible = 6
	t.text = scritta
	var r := Panel.new()
	r.add_theme_stylebox_override("panel", Pezzi.stile(Color(Stile.COMBATTIMENTO, 0.12), Stile.COMBATTIMENTO, Stile.RAGGIO))
	r.position = dove
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(t)
	p.add_child(r)
	r.size = Vector2(largo, t.get_minimum_size().y + 16.0)
	return r.size.y


## Finestra «Copia un precostruito»: i mazzi di Forge, con ricerca; quello premuto si apre nell'editor come copia tua.
func apri_copia() -> void:
	const MISURA := Vector2(720, 660)
	_apri_finestra(Pezzi.finestra("Copia un precostruito", MISURA, chiudi_finestra))
	var p := Pezzi.pannello(_finestra)
	var cerca := Pezzi.campo("Cerca", Rect2(32, Pezzi.CONTENUTO, MISURA.x - 64.0, 44))
	cerca.name = "cerca"
	p.add_child(cerca)
	var elenco := ElencoMazzi.new()
	elenco.name = "elenco"
	elenco.illustrazioni = illustrazioni
	elenco.riga_piccola = func(m: Dictionary) -> Array:
		return [", ".join(PackedStringArray(m.get("comandanti", []))), Stile.TAVOLO_TESTO_TENUE]
	elenco.costruisci(Rect2(32, 142, MISURA.x - 56.0, 420))
	elenco.scelto.connect(func(nome: String) -> void: modifica.emit(nome, "precostruito"))
	p.add_child(elenco)
	var mostra := func(filtro: String) -> void:
		var f := filtro.strip_edges().to_lower()
		elenco.mostra(precostruiti.filter(func(m: Dictionary) -> bool:
			return f == "" or ("%s %s %s" % [m.get("titolo", ""), m.get("nome", ""), " ".join(PackedStringArray(m.get("comandanti", [])))]).to_lower().contains(f)))
	cerca.text_changed.connect(mostra)
	mostra.call("")
	cerca.grab_focus.call_deferred()


# ---------------------------------------------------------------- aiuti

func _chiedi_dettaglio() -> void:
	if _scelto != "":
		richiesta.emit("apriMazzo", {"nome": _scelto, "origine": "utente"})
	_costruisci_destra()


func _salva_copia() -> void:
	var base := "%s (copia)" % _scelto
	var nome := base
	var k := 2
	while _indice(nome) >= 0:
		nome = "%s %d" % [base, k]
		k += 1
	var d := EditorMazzo.da_inviare(_dettaglio, nome)
	richiesta.emit("salvaMazzo", d)


func _indice(nome: String) -> int:
	for k in _mazzi.size():
		if String(_mazzi[k].get("nome", "")) == nome:
			return k
	return -1


func _voce(nome: String) -> Dictionary:
	var k := _indice(nome)
	return _mazzi[k] if k >= 0 else {}
