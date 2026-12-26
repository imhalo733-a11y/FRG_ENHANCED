## La finestra che sfoglia cimitero ed esilio di ogni giocatore (richiesta del responsabile del 23/12/2026: «come in
## Arena»). Si apre con un clic sul mucchio del cimitero o dell'esilio; in alto si sceglie di chi e quale zona.
## Mostra solo ciò che il ponte manda: di una carta esiliata coperta che non puoi guardare c'è solo il dorso.
class_name ZoneTavolo
extends RefCounted

var tavolo: Tavolo

const NOMI := {"Graveyard": "Cimitero", "Exile": "Esilio"}
## A sinistra resta il posto per l'ingrandimento (300 punti), sotto si vedono la mano e i pulsanti
static var AREA: Rect2:
	get:
		return Rect2(330, 36, 1080.0 + Schermo.extra(), 606)
const CARTA := Vector2(160, 224)
const STACCO := 12.0
const RIGA_SOTTO := 19.0  # nell'esilio, sotto ogni carta: chi l'ha esiliata e che cosa ci puoi fare
const MARGINE := 20.0
## Quante carte per riga: sei a 16:10, di più su uno schermo più largo
static var PER_RIGA: int:
	get:
		return int((AREA.size.x - MARGINE * 2.0) / (CARTA.x + STACCO))

var _finestra: Control = null
var _chi := -1
var _zona := ""
var _griglia: Control = null
var _scorri: ScrollContainer = null
## Tutto quello da cui dipende la finestra: se non cambia non si rifà, e lo scorrimento resta dov'è
var _impronta := 0
## Se Forge ti chiedeva già una scelta sul tavolo quando l'hai aperta: una scelta nuova invece la chiude
var _scelta_prima := false


func _init(t: Tavolo) -> void:
	tavolo = t


func aperta() -> bool:
	return _finestra != null


func apri(id: int, zona: String) -> void:
	_chi = id
	_zona = zona
	_scelta_prima = tavolo.stato.scelta_sul_tavolo()
	tavolo.zoom._togli_dettaglio()
	_rifai(false)


func chiudi() -> void:
	if _finestra == null:
		return
	Pezzi.togli(_finestra)
	_finestra = null
	_griglia = null
	_scorri = null
	tavolo.zoom._togli_dettaglio()


## A ogni ridisegno del tavolo: la finestra segue la partita e lascia il posto alle domande di Forge.
func aggiorna() -> void:
	if _finestra == null:
		return
	var scelta := tavolo.stato.scelta_sul_tavolo()
	if not tavolo.stato.richiesta.is_empty() or tavolo.stato.e_finita() or (scelta and not _scelta_prima) \
			or not tavolo.stato.giocatori().has(_chi):
		chiudi()
		return
	_scelta_prima = scelta
	if _calcola_impronta() != _impronta:
		_rifai(true)


## Le carte di quella zona che Forge ti lascia giocare adesso (per esempio con «flashback»).
func giocabili(id: int, zona: String) -> Array:
	return tavolo.stato.zona(id, zona).filter(func(c: int) -> bool: return tavolo.stato.in_selezione("agibili", c))


## Tu, poi gli avversari nell'ordine dei turni: lo stesso ordine dei posti al tavolo.
func _giocatori() -> Array:
	return [tavolo._basso] + tavolo._avversari_in_ordine(tavolo.stato.giocatori(), tavolo._basso)


func _nome(id: int) -> String:
	if id == tavolo._basso and not tavolo.stato.miei.is_empty():
		return "Tu"
	return TestiTavolo._parola(tavolo.stato.giocatore(id).get("Name"), "Giocatore %d" % id)


func _calcola_impronta() -> int:
	var parti: Array = [_chi, _zona, Schermo.largo]
	for g in _giocatori():
		parti.append([g, _nome(g), tavolo.stato.zona(g, "Graveyard").size(), tavolo.stato.zona(g, "Exile").size()])
	for c in tavolo.stato.zona(_chi, _zona):
		parti.append([c, tavolo.stato.stato_carta(c).hash(), tavolo.stato.in_selezione("agibili", c), _righe_sotto(c)])
	return parti.hash()


func _rifai(tieni_scorrimento: bool) -> void:
	var punto := _scorri.scroll_vertical if tieni_scorrimento and _scorri != null else 0
	Pezzi.togli(_finestra)
	_impronta = _calcola_impronta()
	_finestra = Control.new()
	_finestra.name = "zone"
	_finestra.size = Vector2(Tavolo.LARGHEZZA, Tavolo.ALTEZZA)
	_finestra.mouse_filter = Control.MOUSE_FILTER_STOP
	_finestra.gui_input.connect(tavolo._su_clic.bind(chiudi))
	tavolo._sopra.add_child(_finestra)
	var fondo := Piano3D.pannello_scuro(AREA, Stile.OTTONE_SCURO, 0.97)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	_finestra.add_child(fondo)

	var di_chi: Array = []
	for g in _giocatori():
		di_chi.append([str(g), _nome(g)])
	var persone := Pezzi.scelte(di_chi, str(_chi), Vector2.ZERO, func(k: String) -> void: _cambia(int(k), _zona))
	persone.name = "persone"
	persone.position = Vector2(MARGINE, 16)
	fondo.add_child(persone)
	var quali: Array = []
	for z in NOMI:
		quali.append([z, "%s %d" % [NOMI[z], tavolo.stato.zona(_chi, z).size()]])
	var zone := Pezzi.scelte(quali, _zona, Vector2(AREA.size.x - MARGINE - 108.0, 16), func(k: String) -> void: _cambia(_chi, k))
	zone.name = "quali"
	fondo.add_child(zone)
	var via := Pezzi.pulsante("Chiudi", Vector2(AREA.size.x - MARGINE - 92.0, 16), Vector2(92, 38))
	via.name = "chiudi"
	via.pressed.connect(chiudi)
	fondo.add_child(via)
	# Scattano quando premi, non quando lasci: se una carta cambia zona nel mezzo la finestra si rifà e il clic si perdeva
	for b in persone.get_children() + zone.get_children() + [via]:
		(b as BaseButton).action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS

	_scorri = ScrollContainer.new()
	Pezzi.fai_scorrevole(_scorri, Rect2(MARGINE - 6.0, 66, AREA.size.x - MARGINE * 2.0 + 18.0, AREA.size.y - 78.0))
	fondo.add_child(_scorri)
	_griglia = Control.new()
	_scorri.add_child(_griglia)
	var carte := tavolo.stato.zona(_chi, _zona)
	carte.reverse()  # la più recente per prima
	var passo := CARTA + Vector2(STACCO, STACCO + (RIGA_SOTTO * 2.0 + 6.0 if _zona == "Exile" else 0.0))
	_griglia.custom_minimum_size = Vector2(PER_RIGA * passo.x, 12.0 + ceili(carte.size() / float(PER_RIGA)) * passo.y)
	_griglia.mouse_filter = Control.MOUSE_FILTER_PASS
	var per_riga := PER_RIGA
	for i in carte.size():
		var v := _carta(int(carte[i]))
		v.position = Vector2(6.0 + (i % per_riga) * passo.x, 6.0 + (i / per_riga) * passo.y)
		_griglia.add_child(v)
	if carte.is_empty():
		var vuoto := Pezzi.testo("Nessuna carta", Stile.TESTO_L, Stile.TAVOLO_TESTO_TENUE)
		vuoto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vuoto.position = Vector2(0, AREA.size.y / 2.0 - 12.0)
		vuoto.size = Vector2(AREA.size.x, 26)
		fondo.add_child(vuoto)
	if punto > 0:
		_rimetti_scorrimento.call_deferred(punto)


## Lo scorrimento si può rimettere solo quando la zona che scorre ha misurato il suo contenuto.
func _rimetti_scorrimento(punto: int) -> void:
	await tavolo.get_tree().process_frame
	if is_instance_valid(_scorri):
		_scorri.scroll_vertical = punto


func _cambia(id: int, zona: String) -> void:
	_chi = id
	_zona = zona
	tavolo.zoom._togli_dettaglio()
	_rifai(false)


func _righe_sotto(id: int) -> Array:
	if _zona != "Exile" or tavolo.stato.stato_carta(id).is_empty():
		return []
	return TestiTavolo.righe_esilio(tavolo.stato.esiliata_da(id), tavolo.stato.coperta_in_esilio(id), tavolo.stato.dall_esilio.get(id))


func _carta(id: int) -> Control:
	var s := tavolo.stato.stato_carta(id)
	var v: Control = CartaVista.dorso(CARTA) if s.is_empty() else CartaVista.intera(s, CARTA)
	v.set_meta("carta", id)
	v.mouse_filter = Control.MOUSE_FILTER_PASS  # la rotella del mouse arriva alla zona che scorre
	if not s.is_empty():
		tavolo.zoom._zoom_su(v, id)
	if tavolo.stato.in_selezione("agibili", id):
		tavolo.campo._segno_3d(v, "giocabile", CARTA)
		v.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		v.gui_input.connect(tavolo._su_clic.bind(func() -> void:
			chiudi()
			tavolo._clic_carta(id)))
	var y := CARTA.y + 5.0
	for riga: String in _righe_sotto(id):
		if riga == "":
			continue
		var prima := y == CARTA.y + 5.0 and riga.begins_with("Da ")
		var l := Pezzi.testo("", Stile.TESTO_S, Stile.OTTONE_CHIARO if prima else Stile.TAVOLO_TESTO)
		CartaVista._adatta(l, riga, CARTA.x, Stile.TESTO_S, Stile.TESTO_XS)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position = Vector2(0, y)
		l.size = Vector2(CARTA.x, RIGA_SOTTO)
		v.add_child(l)
		y += RIGA_SOTTO
	return v
