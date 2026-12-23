## Finestra delle versioni grafiche di una carta, aperta dall'editor dei mazzi (Issue #124, mockup docs/mockup/menu.dc.html):
## le stampe che Forge conosce, dalla più recente. Un clic sceglie, «Usa» (o il doppio clic) la mette nel mazzo per
## tutte le copie di quella carta.
## Le immagini si chiedono solo per le carte che si vedono: Forge conosce centinaia di stampe delle terre base.
class_name VersioniCarta
extends Control

## La stampa scelta: la carta come arriva dal ponte (con «set», «numero», «nomeSet», «anno»).
signal scelta(stampa: Dictionary)
signal chiusa

const MISURA := Vector2(1080, 830)
const MARGINE := 32.0
const COLONNE := 6
const SPAZIO := Vector2(16, 16)
## Sei carte per riga nella larghezza della finestra, nelle proporzioni di una carta vera (63 × 88 mm)
const CARTA := Vector2(152, 212)
const SOTTO := 50.0

var nome := ""
var in_uso := {}                # {"set", "numero"}: la versione che ha ora il mazzo
var _stampe: Array = []
var _scelta := -1               # indice in _stampe
var _filtro := ""
var _caricate := false
var _griglia: GridContainer
var _scorri: ScrollContainer
var _usa: Button
var _avviso: Label
var _campo: LineEdit


func _ready() -> void:
	position = Vector2.ZERO
	size = Pezzi.SCHERMO
	mouse_filter = Control.MOUSE_FILTER_STOP
	var f := Pezzi.finestra(nome, MISURA)
	add_child(f)
	var p := Pezzi.pannello(f)
	_campo = Pezzi.campo("Cerca un set", Rect2(MARGINE, Pezzi.CONTENUTO, MISURA.x - 2.0 * MARGINE, 44))
	_campo.name = "cerca_set"
	_campo.text_changed.connect(filtra)
	p.add_child(_campo)

	_scorri = ScrollContainer.new()
	_scorri.name = "stampe"
	Pezzi.fai_scorrevole(_scorri, Rect2(MARGINE - 6, 142, MISURA.x - 2.0 * MARGINE + 22.0, 586))
	_scorri.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _carica_visibili())
	p.add_child(_scorri)
	_griglia = GridContainer.new()
	_griglia.columns = COLONNE
	_griglia.add_theme_constant_override("h_separation", int(SPAZIO.x))
	_griglia.add_theme_constant_override("v_separation", int(SPAZIO.y))
	var bordo := MarginContainer.new()
	for lato in ["left", "top", "right", "bottom"]:
		bordo.add_theme_constant_override("margin_" + lato, 6)
	bordo.add_child(_griglia)
	_scorri.add_child(bordo)
	_avviso = Pezzi.testo("", Stile.MENU_RIGA, Stile.TAVOLO_TESTO)
	_avviso.position = Vector2(MARGINE, 156)
	p.add_child(_avviso)

	var y := MISURA.y - 78.0
	var annulla := Pezzi.pulsante("Annulla", Vector2(MISURA.x / 2.0 - 187.0, y), Vector2(180, 50))
	annulla.name = "annulla"
	annulla.pressed.connect(chiudi)
	p.add_child(annulla)
	_usa = Pezzi.principale("Usa", Vector2(MISURA.x / 2.0 + 7.0, y), Vector2(180, 50), Stile.TAVOLO_SIGLA)
	_usa.name = "usa"
	_usa.pressed.connect(usa)
	p.add_child(_usa)


## Le stampe arrivate dal ponte (messaggio «versioni»).
func mostra(stampe: Array) -> void:
	_stampe = stampe
	_caricate = true
	_scelta = -1
	for i in _stampe.size():
		if _e_in_uso(_stampe[i]):
			_scelta = i
	_costruisci_griglia()


## Solo i set il cui nome o la cui sigla contiene il testo.
func filtra(testo: String) -> void:
	_filtro = testo.strip_edges().to_lower()
	if _campo != null and _campo.text.strip_edges().to_lower() != _filtro:
		_campo.text = testo
	_costruisci_griglia()


func scegli(i: int) -> void:
	if i < 0 or i >= _stampe.size():
		return
	_scelta = i
	_aggiorna_scelta()


func usa() -> void:
	if _scelta < 0 or _scelta >= _stampe.size():
		return
	var s: Dictionary = _stampe[_scelta]
	if not _e_in_uso(s):
		scelta.emit(s)
	chiudi()


func chiudi() -> void:
	chiusa.emit()
	queue_free()


# ---------------------------------------------------------------- per la prova

func caricate() -> bool:
	return _caricate


func stampe() -> Array:
	return _stampe


func indice_scelto() -> int:
	return _scelta


## La cella della stampa numero «i» (fra tutte), se si vede con il filtro attuale.
func cella(i: int) -> Control:
	if _griglia == null:
		return null
	for c in _griglia.get_children():
		if int(c.get_meta("indice", -1)) == i:
			return c
	return null


## Quante celle hanno già chiesto la loro immagine (le altre aspettano di vedersi).
func immagini_chieste() -> int:
	var n := 0
	if _griglia != null:
		for c in _griglia.get_children():
			if bool(c.get_meta("chiesta", false)):
				n += 1
	return n


# ---------------------------------------------------------------- disegno

func _e_in_uso(s: Dictionary) -> bool:
	return String(s.get("set", "")) == String(in_uso.get("set", "")) \
		and String(s.get("numero", "")) == String(in_uso.get("numero", ""))


func _costruisci_griglia() -> void:
	if _griglia == null:
		return
	for c in _griglia.get_children():
		_griglia.remove_child(c)
		c.queue_free()
	var mostrate := 0
	for i in _stampe.size():
		var s: Dictionary = _stampe[i]
		if _filtro != "" and not String(s.get("set", "")).to_lower().contains(_filtro) \
				and not String(s.get("nomeSet", "")).to_lower().contains(_filtro):
			continue
		_griglia.add_child(_cella(i, s))
		mostrate += 1
	_avviso.text = "Nessun set trovato." if mostrate == 0 and _caricate else ""
	_scorri.scroll_vertical = 0
	_aggiorna_scelta()
	_carica_dopo_la_disposizione()


func _cella(i: int, s: Dictionary) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(CARTA.x, CARTA.y + SOTTO)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	c.set_meta("indice", i)
	c.tooltip_text = "%s, %s, numero %s" % [nome, String(s.get("nomeSet", "")), String(s.get("numero", ""))]
	# Il contorno della scelta, dietro la carta
	var contorno := Panel.new()
	contorno.name = "contorno"
	contorno.position = Vector2(-4, -4)
	contorno.size = CARTA + Vector2(8, 8)
	contorno.add_theme_stylebox_override("panel", Pezzi.stile(Color.TRANSPARENT, Stile.OTTONE_CHIARO, Stile.RAGGIO + 4, 4))
	contorno.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contorno.visible = false
	c.add_child(contorno)
	# Finché non si vede, un segnaposto: l'immagine si chiede solo quando la cella entra nella finestra
	var posto := Panel.new()
	posto.add_theme_stylebox_override("panel", Pezzi.stile(Stile.GRIMORIO_3D, Stile.RIGA_BORDO, Stile.RAGGIO))
	posto.size = CARTA
	posto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	posto.name = "carta"
	c.add_child(posto)
	c.add_child(Pezzi.riga(String(s.get("nomeSet", "")), Stile.MENU_TESTO, Stile.TAVOLO_TESTO, Rect2(0, CARTA.y + 8, CARTA.x, 20), Stile.CARATTERE_FORTE))
	c.add_child(Pezzi.riga(String(s.get("anno", "")), Stile.TESTO_M, Stile.TAVOLO_TESTO_TENUE, Rect2(0, CARTA.y + 28, CARTA.x, 20)))
	c.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			scegli(i)
			if e.double_click:
				usa())
	return c


## La griglia mette a posto le celle al fotogramma dopo: prima le loro posizioni non dicono ancora quali si vedono.
func _carica_dopo_la_disposizione() -> void:
	await get_tree().process_frame
	_carica_visibili()


## Le celle che si vedono (più una riga sotto) prendono la carta intera di Scryfall al posto del segnaposto.
func _carica_visibili() -> void:
	if _scorri == null or not is_inside_tree():
		return
	var vista := _scorri.get_global_rect().grow_individual(0, 0, 0, CARTA.y + SOTTO)
	for c in _griglia.get_children():
		if bool(c.get_meta("chiesta", false)) or not (c as Control).get_global_rect().intersects(vista):
			continue
		c.set_meta("chiesta", true)
		var vecchia := c.get_node_or_null("carta")
		if vecchia != null:
			c.remove_child(vecchia)
			vecchia.queue_free()
		var v := CartaVista.intera(_stampe[int(c.get_meta("indice"))], CARTA)
		v.name = "carta"
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(v)
		c.move_child(v, 1)


func _aggiorna_scelta() -> void:
	if _griglia == null:
		return
	for c in _griglia.get_children():
		(c.get_node("contorno") as Control).visible = int(c.get_meta("indice")) == _scelta


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		chiudi()
		get_viewport().set_input_as_handled()
