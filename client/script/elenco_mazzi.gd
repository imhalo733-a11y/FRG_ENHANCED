## Un elenco di mazzi che scorre (Issue #124): illustrazione del comandante, nome, una riga piccola se serve e i colori.
## Lo usano «Nuova partita» e «Copia un precostruito». Le illustrazioni si chiedono solo per le righe che si vedono.
class_name ElencoMazzi
extends ScrollContainer

## Il nome interno del mazzo premuto.
signal scelto(nome: String)

const ALTEZZA := 60.0

var illustrazioni: Illustrazioni
## Per ogni mazzo: la riga piccola [scritta, colore] (vuota = nessuna) e il colore di chi l'ha scelto (trasparente = nessuno).
var riga_piccola := func(_m: Dictionary) -> Array: return []
var colore_di := func(_m: Dictionary) -> Color: return Color.TRANSPARENT

var _righe: Control
var _attese := {}  # percorso illustrazione → miniature che la aspettano


func costruisci(r: Rect2) -> void:
	Pezzi.fai_scorrevole(self, r)
	_righe = Control.new()
	add_child(_righe)
	get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _chiedi_illustrazioni())
	if illustrazioni != null:
		illustrazioni.pronta.connect(_illustrazione_pronta)


## Mostra questi mazzi al posto di quelli di prima; lo scorrimento resta dov'è.
func mostra(mazzi: Array) -> void:
	for f in _righe.get_children():
		_righe.remove_child(f)
		f.queue_free()
	_attese.clear()
	var y := 0.0
	for m in mazzi:
		var r := _riga(m)
		r.position = Vector2(0, y)
		_righe.add_child(r)
		y += ALTEZZA
	if mazzi.is_empty():
		var vuoto := Pezzi.testo("Nessun mazzo trovato.", Stile.MENU_TESTO, Stile.TAVOLO_TESTO_TENUE)
		vuoto.position = Vector2(10, 12)
		_righe.add_child(vuoto)
		y = 48.0
	_righe.custom_minimum_size = Vector2(_largo(), y)
	_chiedi_illustrazioni.call_deferred()


## Porta al centro la riga «quale», se non si vedrebbe.
func porta_a(quale: int) -> void:
	if quale >= 0:
		set_deferred("scroll_vertical", int(maxf(0.0, (quale + 0.5) * ALTEZZA - size.y / 2.0)))


func riga(quale: int) -> Button:
	return _righe.get_child(quale) as Button


func _largo() -> float:
	return size.x - 16.0


func _riga(m: Dictionary) -> Button:
	var nome := String(m.get("nome", ""))
	var largo := _largo()
	var r := Button.new()
	r.size = Vector2(largo, ALTEZZA - 2.0)
	r.custom_minimum_size = r.size
	var colore: Color = colore_di.call(m)
	var normale := Pezzi.stile(Color(colore, 0.12 * colore.a), colore, Stile.RAGGIO, 2 if colore.a > 0.0 else 0)
	var sopra := normale.duplicate() as StyleBoxFlat
	sopra.bg_color = Stile.PULSANTE_LUCE
	for n in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		r.add_theme_stylebox_override(n, normale if n == "normal" else sopra)
	r.pressed.connect(func() -> void: scelto.emit(nome))
	# L'illustrazione arriva quando la riga si vede
	var mini := Panel.new()
	mini.add_theme_stylebox_override("panel", Pezzi.stile(Stile.GRIMORIO_3D, Color.TRANSPARENT, Stile.RAGGIO_CARTA, 0))
	mini.position = Vector2(10, 8)
	mini.size = Vector2(58, 42)
	mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini.set_meta("percorso", arte_di(m))
	r.add_child(mini)
	var colori := Mana.icone(simboli(m), 19.0)
	colori.position = Vector2(largo - 12.0 - colori.size.x, 19.5)
	r.add_child(colori)
	var piccola: Array = riga_piccola.call(m)
	var spazio := colori.position.x - 90.0
	r.add_child(Pezzi.riga(String(m.get("titolo", nome)), Stile.MENU_RIGA, Stile.TAVOLO_TESTO,
			Rect2(80, 17 if piccola.is_empty() else 7, spazio, 24), Stile.CARATTERE_FORTE))
	if not piccola.is_empty():
		r.add_child(Pezzi.riga(String(piccola[0]), Stile.TESTO_M, piccola[1], Rect2(80, 30, spazio, 20)))
	return r


## Chiede a Scryfall (una alla volta, con la cache sul PC) solo le illustrazioni delle righe visibili.
func _chiedi_illustrazioni() -> void:
	if illustrazioni == null:
		return
	for r in _righe.get_children():
		if not r is Button or r.position.y + ALTEZZA < scroll_vertical or r.position.y > scroll_vertical + size.y:
			continue
		var mini: Panel = r.get_child(0)
		if mini.get_child_count() > 0:
			continue
		var percorso := String(mini.get_meta("percorso", ""))
		var t := illustrazioni.trama(percorso)
		if t != null:
			mini.add_child(Pezzi.ritaglio(t, mini.size, 0, Stile.RAGGIO_CARTA))
		elif percorso != "":
			if not _attese.has(percorso):
				_attese[percorso] = []
			_attese[percorso].append(mini)


func _illustrazione_pronta(percorso: String) -> void:
	for mini in _attese.get(percorso, []):
		if is_instance_valid(mini) and mini.get_child_count() == 0 and illustrazioni.trama(percorso) != null:
			mini.add_child(Pezzi.ritaglio(illustrazioni.trama(percorso), mini.size, 0, Stile.RAGGIO_CARTA))
	_attese.erase(percorso)


static func arte_di(m: Dictionary) -> String:
	return String(m.get("comandante", {}).get("Scryfall", ""))


## I colori di un mazzo come costo di mana, per disegnarne i simboli; senza colori il rombo.
static func simboli(m: Dictionary) -> String:
	var colori := String(m.get("colori", ""))
	return " ".join(colori.split("")) if colori != "" else "C"


## Che cosa manca a un mazzo tuo per giocarci, in poche parole; vuoto se è pronto.
static func manca(m: Dictionary) -> String:
	var carte := int(m.get("carte", 100))
	if carte < 100:
		return "Manca 1 carta" if carte == 99 else "Mancano %d carte" % (100 - carte)
	if carte > 100:
		return "1 carta di troppo" if carte == 101 else "%d carte di troppo" % (carte - 100)
	return "Da sistemare" if String(m.get("problema", "")) != "" else ""
