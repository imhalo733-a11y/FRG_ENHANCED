## Disegno di una carta in Fase 3: senza illustrazioni, solo i dati che manda il ponte.
## Le immagini delle carte arriveranno più avanti (cache di Forge).
class_name CartaVista
extends RefCounted

const GRANDE := Vector2(84, 118)
const PICCOLA := Vector2(56, 78)

const COLORI := {
	"W": Color("#f3efe2"),
	"U": Color("#cfe0f3"),
	"B": Color("#cfcac6"),
	"R": Color("#f1d3c6"),
	"G": Color("#d3ead3"),
}
const MULTICOLORE := Color("#ead9a6")
const INCOLORE := Color("#d9d5c9")
const BORDO := Color("#2a2a33")
const INCHIOSTRO := Color("#1b1b1f")
const DORSO := Color("#2f3a5c")
const BORDO_DORSO := Color("#9aa6c7")


static func e_terra(stato: Dictionary) -> bool:
	return _testo_di(stato.get("Type")).contains("Land")


static func colore_di(stato: Dictionary) -> Color:
	if e_terra(stato):
		return INCOLORE
	var c := _testo_di(stato.get("Colors"))
	if c.length() == 1 and COLORI.has(c):
		return COLORI[c]
	if c.length() > 1:
		return MULTICOLORE
	return INCOLORE


## Dorso di una carta coperta.
static func dorso(misura: Vector2 = PICCOLA) -> Control:
	var p := Panel.new()
	p.custom_minimum_size = misura
	p.size = misura
	p.add_theme_stylebox_override("panel", _stile(DORSO, BORDO_DORSO, 6))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Fronte di una carta. «tappata» la ruota di 90 gradi.
static func fronte(stato: Dictionary, tappata: bool, misura: Vector2 = GRANDE) -> Control:
	var radice := Control.new()
	radice.custom_minimum_size = misura
	radice.size = misura
	var p := Panel.new()
	p.size = misura
	p.add_theme_stylebox_override("panel", _stile(colore_di(stato), BORDO, 7))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.clip_contents = true
	radice.add_child(p)

	var nome := _etichetta(_testo_di(stato.get("Name"), "?"), 10, true)
	nome.position = Vector2(6, 4)
	nome.custom_minimum_size = Vector2(misura.x - 12, 0)
	nome.size = Vector2(misura.x - 12, 30)
	nome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(nome)

	var costo := _testo_di(stato.get("ManaCost"))
	if costo != "" and costo != "no cost":
		var c := _etichetta(costo, 9, false)
		c.position = Vector2(6, 34)
		p.add_child(c)

	if not e_terra(stato):
		var tipo := _etichetta(_testo_di(stato.get("Type")), 8, false)
		tipo.position = Vector2(6, 50)
		tipo.custom_minimum_size = Vector2(misura.x - 12, 0)
		tipo.size = Vector2(misura.x - 12, 36)
		tipo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		p.add_child(tipo)

	if stato.get("Power") != null and stato.get("Toughness") != null and not e_terra(stato):
		var fc := _etichetta("%d/%d" % [int(stato["Power"]), int(stato["Toughness"])], 11, true)
		fc.add_theme_color_override("font_color", Color.WHITE)
		var sfondo := Panel.new()
		sfondo.add_theme_stylebox_override("panel", _stile(INCHIOSTRO, INCHIOSTRO, 4))
		sfondo.size = Vector2(34, 18)
		sfondo.position = Vector2(misura.x - 40, misura.y - 24)
		sfondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fc.position = Vector2(4, 0)
		sfondo.add_child(fc)
		p.add_child(sfondo)

	if tappata:
		radice.pivot_offset = misura / 2
		radice.rotation_degrees = 90
	return radice


static func _testo_di(v: Variant, predefinito: String = "") -> String:
	return predefinito if v == null else str(v)


static func _etichetta(testo: String, taglia: int, grassetto: bool) -> Label:
	var l := Label.new()
	l.text = testo
	l.add_theme_font_size_override("font_size", taglia)
	l.add_theme_color_override("font_color", INCHIOSTRO)
	if grassetto:
		l.add_theme_constant_override("outline_size", 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func _stile(sfondo: Color, bordo: Color, raggio: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = sfondo
	s.border_color = bordo
	s.set_border_width_all(2)
	s.set_corner_radius_all(raggio)
	return s
