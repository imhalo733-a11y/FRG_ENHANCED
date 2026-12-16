## Finestra «Versione di …» dell'editor dei mazzi (richiesta del responsabile del 16/12/2026, mockup approvato):
## le versioni grafiche di una carta, cioè le sue stampe che Forge conosce, dalla più recente. Un clic sceglie,
## «Usa questa versione» (o il doppio clic) la mette nel mazzo per tutte le copie di quella carta.
## Le immagini si chiedono solo per le carte che si vedono: Forge conosce centinaia di stampe delle terre base.
class_name VersioniCarta
extends Control

## La stampa scelta: la carta come arriva dal ponte (con «set», «numero», «nomeSet», «anno»).
signal scelta(stampa: Dictionary)
signal chiusa

const FINESTRA := Rect2(120, 60, 1200, 780)
const MARGINE := 32.0
const COLONNE := 8
const SPAZIO := Vector2(14, 18)
## Otto carte per riga nella larghezza della finestra, nelle proporzioni di una carta vera (63 × 88 mm)
const CARTA := Vector2(128, 179)
const SOTTO := 40.0

var nome := ""
var in_uso := {}                # {"set", "numero"}: la versione che ha ora il mazzo
var _stampe: Array = []
var _scelta := -1               # indice in _stampe
var _filtro := ""
var _caricate := false
var _griglia: GridContainer
var _scorri: ScrollContainer
var _sotto: Label
var _usa: Button
var _attesa: Label
var _campo: LineEdit
var _conto: Label


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(1440, 900)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 20
	var velo := ColorRect.new()
	velo.color = Color(Stile.NERO, 0.55)
	velo.size = size
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(velo)
	var f := Ui.pannello(FINESTRA, Ui.PANNELLO, Ui.ORO, 22)
	f.add_theme_stylebox_override("panel", Ui.stile(Ui.PANNELLO, Ui.ORO, 22, 2))
	add_child(f)
	var titolo := Ui.testo("Versione di " + nome, 26, Ui.TESTO, true)
	titolo.position = FINESTRA.position + Vector2(MARGINE, 22)
	add_child(titolo)
	_conto = Ui.testo("", 14, Ui.TESTO_SPENTO)
	_conto.position = titolo.position + Vector2(titolo.get_minimum_size().x + 16, 12)
	add_child(_conto)
	var l := Ui.testo("Cerca un set", 14, Ui.TESTO_SPENTO)
	l.position = FINESTRA.position + Vector2(MARGINE, 80)
	add_child(l)
	_campo = Ui.campo("per esempio Commander 2021 o C21", Rect2(FINESTRA.position + Vector2(MARGINE + 100, 72), Vector2(340, 38)), 15)
	_campo.name = "cerca_set"
	_campo.text_changed.connect(filtra)
	add_child(_campo)

	_scorri = ScrollContainer.new()
	_scorri.name = "stampe"
	_scorri.position = FINESTRA.position + Vector2(MARGINE - 6, 124)
	_scorri.size = Vector2(FINESTRA.size.x - 2 * MARGINE + 12, FINESTRA.size.y - 124 - 84)
	_scorri.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scorri.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _carica_visibili())
	add_child(_scorri)
	_griglia = GridContainer.new()
	_griglia.columns = COLONNE
	_griglia.add_theme_constant_override("h_separation", int(SPAZIO.x))
	_griglia.add_theme_constant_override("v_separation", int(SPAZIO.y))
	var bordo := MarginContainer.new()
	for lato in ["left", "top", "right", "bottom"]:
		bordo.add_theme_constant_override("margin_" + lato, 6)
	bordo.add_child(_griglia)
	_scorri.add_child(bordo)
	_attesa = Ui.testo("Carico le versioni che Forge conosce…", 16, Ui.TESTO_SPENTO)
	_attesa.position = _scorri.position + Vector2(6, 10)
	add_child(_attesa)

	var y := FINESTRA.end.y - 66
	_sotto = Ui.testo("", 16, Ui.ORO, true)
	_sotto.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_sotto.position = Vector2(FINESTRA.position.x + MARGINE, y + 14)
	_sotto.size = Vector2(760, 22)
	add_child(_sotto)
	_usa = Ui.pillola("Usa questa versione", "oro", 16, 46)
	_usa.name = "usa"
	_usa.position = Vector2(FINESTRA.end.x - MARGINE - _usa.size.x, y)
	_usa.disabled = true
	_usa.pressed.connect(usa)
	add_child(_usa)
	var annulla := Ui.pillola("Annulla", "", 16, 46)
	annulla.name = "annulla"
	annulla.position = Vector2(_usa.position.x - 12 - annulla.size.x, y)
	annulla.pressed.connect(chiudi)
	add_child(annulla)


## Le stampe arrivate dal ponte (messaggio «versioni»).
func mostra(stampe: Array) -> void:
	_stampe = stampe
	_caricate = true
	_scelta = -1
	for i in _stampe.size():
		if _e_in_uso(_stampe[i]):
			_scelta = i
	_conto.text = "%d %s che Forge conosce · dalla più recente" % [_stampe.size(), "stampa" if _stampe.size() == 1 else "stampe"]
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
	_attesa.visible = mostrate == 0
	_attesa.text = "Carico le versioni che Forge conosce…" if not _caricate else \
		("Nessun set con «%s»." % _filtro if _filtro != "" else "Forge non conosce altre versioni di questa carta.")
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
	contorno.add_theme_stylebox_override("panel", Ui.stile(Color.TRANSPARENT, Ui.ORO, 10, 3))
	contorno.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contorno.visible = false
	c.add_child(contorno)
	# Finché non si vede, un segnaposto: l'immagine si chiede solo quando la cella entra nella finestra
	var posto := Ui.pannello(Rect2(Vector2.ZERO, CARTA), Ui.PANNELLO_CHIARO, Ui.BORDO, 7)
	posto.name = "carta"
	var sigla := Ui.testo(String(s.get("set", "")), 14, Ui.TESTO_SPENTO, true)
	sigla.position = Vector2(10, 10)
	posto.add_child(sigla)
	c.add_child(posto)
	var n := Ui.testo(String(s.get("nomeSet", "")), 13, Ui.TESTO, true)
	# Prima il taglio, poi la misura: con la scritta intera la misura minima è più larga e la misura non scende
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.clip_text = true
	n.position = Vector2(0, CARTA.y + 5)
	n.size = Vector2(CARTA.x, 18)
	c.add_child(n)
	var anno := String(s.get("anno", ""))
	var d := Ui.testo("%s #%s%s" % [String(s.get("set", "")), String(s.get("numero", "")), " · " + anno if anno != "" else ""], 12, Ui.TESTO_SPENTO)
	d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	d.clip_text = true
	d.position = Vector2(0, CARTA.y + 22)
	d.size = Vector2(CARTA.x, 16)
	c.add_child(d)
	if _e_in_uso(s):
		var p := Ui.pannello(Rect2(6, 6, 52, 20), Ui.ORO, Color.TRANSPARENT, 10)
		p.name = "in_uso"
		var t := Ui.testo("in uso", 12, Ui.INCHIOSTRO, true)
		t.size = p.size
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		p.add_child(t)
		p.z_index = 1
		c.add_child(p)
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
	_usa.disabled = _scelta < 0
	if _scelta < 0:
		_sotto.text = ""
		return
	var s: Dictionary = _stampe[_scelta]
	_sotto.text = ("In uso: %s (%s #%s)" if _e_in_uso(s) else "Scelta: %s (%s #%s), per tutte le copie nel mazzo") % [
		String(s.get("nomeSet", "")), String(s.get("set", "")), String(s.get("numero", ""))]


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		chiudi()
		get_viewport().set_input_as_handled()
