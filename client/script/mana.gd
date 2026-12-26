## Simboli di mana disegnati da noi (Fase 7, Issue #26), come il mockup «Pile e mana» approvato il 09/12/2026:
## sole (bianco), goccia (blu), luna (nero), fiamma (rosso), foglia (verde), rombo (incolore); i numeri e la X
## in un tondo grigio. Niente simboli delle carte vere (PIANO §8): sono forme semplici disegnate a linee.
## È anche l'unica definizione dei colori legati al mana (Issue #54): simboli e cornici delle
## carte. Gli altri colori dell'interfaccia sono in stile.gd.
class_name Mana
extends RefCounted

const FONDI := {
	"W": Color("#f3efe2"), "U": Color("#7fb0d9"), "B": Color("#8a8290"),
	"R": Color("#e0735d"), "G": Color("#6fae6f"), "C": Color("#cfd4de"),
}
const SEGNI := {
	"W": Color("#7a6a3a"), "U": Color("#1d3a5a"), "B": Color("#2a242e"),
	"R": Color("#5a1d12"), "G": Color("#1d4a22"), "C": Color("#5a6070"),
}
const GENERICO := Color("#c9c3b6")
const INCHIOSTRO := Stile.INCHIOSTRO
## Cornice delle carte, chiara, secondo il colore della carta.
const CORNICI := {
	"W": Color("#f3efe2"),
	"U": Color("#cfe0f3"),
	"B": Color("#cfcac6"),
	"R": Color("#f1d3c6"),
	"G": Color("#d3ead3"),
}
const CORNICE_MULTI := Color("#ead9a6")
const CORNICE_INCOLORE := Color("#d9d5c9")
## Tavolo 3D (mockup del 19/12/2026): il bordo delle carte sul piano, più scuro e pieno. Le terre base hanno il
## colore del loro mana (Foresta verde), le altre terre CORNICE_3D_TERRA.
const CORNICI_3D := {
	"W": Color("#cdbb8c"),
	"U": Color("#3a6ea5"),
	"B": Color("#5b4b66"),
	"R": Color("#b0482c"),
	"G": Color("#4c7a3c"),
}
const CORNICE_3D_MULTI := Color("#b08a3c")
const CORNICE_3D_INCOLORE := Color("#857a68")
const CORNICE_3D_TERRA := Color("#6d6250")
## La fiammata di una magia che fa danno (colpi.gd), per il colore della sua carta
const FIAMME := {"W": Color("#ffe9a8"), "U": Color("#5ab4ff"), "B": Color("#a874d8"), "R": Color("#ff6a2b"), "G": Color("#7fd65a")}
## La materia del mana usato (mana_usato.gd): stelline di luce, gocce, fumo, braci, foglie, schegge
const MATERIA := {"W": Color("#ffe9a8"), "U": Color("#5ab4ff"), "B": Color("#a874d8"), "R": Color("#ff6a2b"), "G": Color("#7fd65a"), "C": Color("#dfe6f2")}
const FUMO := Color("#1c0f2a")
const BRACE_CALDA := Color("#ffd27a")
const BRACE_SPENTA := Color("#ff4a1c")
const FOGLIA_SCURA := Color("#3f8f3a")
## I nomi dei colori negli eventi di Forge (MagicColor.Color)
const DI_FORGE := {"WHITE": "W", "BLUE": "U", "BLACK": "B", "RED": "R", "GREEN": "G", "COLORLESS": "C"}
const NOMI := {"W": "bianco", "U": "blu", "B": "nero", "R": "rosso", "G": "verde", "C": "incolore"}


## «{2}{R}{W/U}» → ["2", "R", "W/U"]. Accetta anche «2 R R» e «2RR» (forme brevi di Forge).
static func simboli(costo: Variant) -> Array:
	var t := "" if costo == null else str(costo).strip_edges()
	if t == "" or t == "no cost":
		return []
	var r: Array = []
	if t.contains("{"):
		var re := RegEx.create_from_string("\\{([^}]+)\\}")
		for m in re.search_all(t):
			r.append(m.get_string(1).to_upper())
		return r
	if t.contains(" "):
		for p in t.split(" ", false):
			r.append(p.to_upper())
		return r
	# Forma compatta: le cifre vicine fanno un numero solo
	var numero := ""
	for ch in t:
		if ch.is_valid_int():
			numero += ch
			continue
		if numero != "":
			r.append(numero)
			numero = ""
		r.append(ch.to_upper())
	if numero != "":
		r.append(numero)
	return r


## Il costo come fila di icone alta «lato». Vuoto (misura zero) se la carta non ha costo.
## «largo_max»: se la fila non ci sta, le icone rimpiccioliscono fino a due terzi.
static func icone(costo: Variant, lato: float, largo_max := 0.0) -> Control:
	var f := Fila.new()
	f.simboli = simboli(costo)
	f.lato = lato
	if largo_max > 0.0 and f.larghezza() > largo_max:
		f.lato = maxf(lato * 2.0 / 3.0, lato * largo_max / f.larghezza())
	f.size = Vector2(f.larghezza(), f.lato)
	f.custom_minimum_size = f.size
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


## Una fila di simboli. Ogni simbolo è un tondo colorato con il suo segno.
class Fila:
	extends Control
	var simboli: Array = []
	var lato := 16.0

	func larghezza() -> float:
		if simboli.is_empty():
			return 0.0
		return simboli.size() * lato + (simboli.size() - 1) * passo_vuoto()

	func passo_vuoto() -> float:
		return maxf(1.0, lato * 0.08)

	func _draw() -> void:
		var x := 0.0
		for s in simboli:
			Mana.disegna(self, String(s), Vector2(x + lato / 2.0, lato / 2.0), lato / 2.0)
			x += lato + passo_vuoto()


## Disegna un simbolo nel tondo di centro «c» e raggio «r» (usata anche da chi disegna a mano).
static func disegna(dove: CanvasItem, s: String, c: Vector2, r: float) -> void:
	var parti := s.split("/")
	if parti.size() == 2 and parti[1] != "P":
		# Ibrido: metà e metà, il primo a sinistra
		var a := parti[0]
		var b := parti[1]
		dove.draw_circle(c, r, _fondo(a))
		var meta := PackedVector2Array()
		for k in 17:
			meta.append(c + Vector2.from_angle(-PI / 2.0 + PI * k / 16.0) * r)
		dove.draw_colored_polygon(meta, _fondo(b))
		dove.draw_line(c + Vector2(0, -r), c + Vector2(0, r), Color(0, 0, 0, 0.25), 1.0)
		_scritta(dove, a if not FONDI.has(a) else "", c + Vector2(-r * 0.45, 0), r * 1.0)
		_bordo(dove, c, r)
		return
	var base := parti[0]
	dove.draw_circle(c, r, _fondo(base))
	_bordo(dove, c, r)
	var k := r / 12.0 * 0.78  # i segni sono pensati in una griglia 24×24
	var o := c - Vector2(12, 12) * k
	var colore: Color = SEGNI.get(base, INCHIOSTRO)
	match base:
		"W":
			dove.draw_circle(c, 4.2 * k, colore)
			for a in 8:
				var v := Vector2.from_angle(a * TAU / 8.0)
				dove.draw_line(c + v * 6.5 * k, c + v * (9.5 if a % 2 == 0 else 8.5) * k, colore, maxf(1.0, 1.8 * k))
		"U":
			var goccia := PackedVector2Array([o + Vector2(12, 3) * k, o + Vector2(15.5, 8.5) * k, o + Vector2(18, 14) * k])
			for a in 13:
				goccia.append(c + (Vector2(0, 3) + Vector2.from_angle(PI * a / 12.0) * 6.0) * k)
			goccia.append(o + Vector2(8.5, 8.5) * k)
			dove.draw_colored_polygon(goccia, colore)
		"B":
			dove.draw_circle(c + Vector2(-0.5, 0.5) * k, 8.0 * k, colore)
			dove.draw_circle(c + Vector2(3.5, -3.0) * k, 6.8 * k, _fondo(base))
		"R":
			var fiamma := PackedVector2Array([o + Vector2(12, 2) * k, o + Vector2(15, 6.5) * k, o + Vector2(18, 11.5) * k,
				o + Vector2(18, 14) * k])
			for a in 13:
				fiamma.append(c + (Vector2(0, 2) + Vector2.from_angle(PI * a / 12.0) * 6.0) * k)
			fiamma.append_array([o + Vector2(6.5, 10) * k, o + Vector2(9, 6.5) * k, o + Vector2(10.5, 9) * k,
				o + Vector2(12, 9.5) * k, o + Vector2(11.5, 5.5) * k])
			dove.draw_colored_polygon(fiamma, colore)
		"G":
			var foglia := PackedVector2Array()
			foglia.append_array(_bezier(o, k, Vector2(5, 19), Vector2(5, 10), Vector2(11, 4), Vector2(20, 4)))
			var ritorno := _bezier(o, k, Vector2(20, 4), Vector2(20, 13), Vector2(14, 19), Vector2(5, 19))
			# senza i due punti già presenti (inizio e fine): un punto doppio rompe il poligono
			foglia.append_array(ritorno.slice(1, ritorno.size() - 1))
			dove.draw_colored_polygon(foglia, colore)
		"C":
			dove.draw_colored_polygon(PackedVector2Array([o + Vector2(12, 3) * k, o + Vector2(19, 12) * k,
				o + Vector2(12, 21) * k, o + Vector2(5, 12) * k]), colore)
		_:
			_scritta(dove, base, c, r * 1.25)
	if parti.size() == 2 and parti[1] == "P":
		# Phyrexiano: un trattino in basso, che dice «anche con 2 vite»
		dove.draw_line(c + Vector2(-r * 0.45, r * 0.72), c + Vector2(r * 0.45, r * 0.72), INCHIOSTRO, maxf(1.0, r * 0.14))


static func _fondo(s: String) -> Color:
	return FONDI.get(s, GENERICO)


static func _bordo(dove: CanvasItem, c: Vector2, r: float) -> void:
	dove.draw_arc(c, r - 0.5, 0, TAU, 24, Color(0, 0, 0, 0.35), 1.0, true)


static func _scritta(dove: CanvasItem, t: String, c: Vector2, taglia: float) -> void:
	if t == "":
		return
	var font := ThemeDB.fallback_font
	var px := maxi(6, int(taglia * (0.78 if t.length() > 1 else 1.0)))
	var misura := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	var base := c + Vector2(-misura.x / 2.0, font.get_ascent(px) - misura.y / 2.0)
	dove.draw_string(font, base, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, INCHIOSTRO)


static func _bezier(o: Vector2, k: float, p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2) -> PackedVector2Array:
	var r := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		var u := 1.0 - t
		var p := p0 * u * u * u + p1 * 3.0 * u * u * t + p2 * 3.0 * u * t * t + p3 * t * t * t
		r.append(o + p * k)
	return r
