## Frecce di combattimento (mockup «Combattimento con le frecce», Issue #13).
##
## Rossa piena: attacca, dall'attaccante a chi subisce il danno.
## Rossa tratteggiata e spenta: attacco bloccato. Azzurra: blocca, dal bloccante all'attaccante.
## Ogni freccia si disegna dalla sua partenza in 0,2 s, a partire dal suo «inizio».
class_name Frecce
extends Control

const ROSSO := Color("#e0533d")
const AZZURRO := Color("#7fd3ff")
const FONDO_ETICHETTA := Color(0.06, 0.1, 0.08, 0.85)

## Elenco di {da, a, tipo ("attacco", "bloccato", "blocco"), etichetta, inizio (ms), durata (ms)}
var frecce: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	var ora := Time.get_ticks_msec()
	for f in frecce:
		if ora < int(f["inizio"]) + int(f["durata"]) + 50:
			queue_redraw()
			return


static func punti(da: Vector2, a: Vector2, quanti: int = 24) -> PackedVector2Array:
	# Curva leggera verso l'esterno: due frecce verso lo stesso bersaglio si aprono come una V
	# e le loro etichette non si sovrappongono
	var verso := 1.0 if da.x >= a.x else -1.0
	var controllo := (da + a) / 2.0 + Vector2(verso * (a - da).length() * 0.18, 0)
	var r := PackedVector2Array()
	for i in quanti + 1:
		var t := float(i) / quanti
		r.append(da.lerp(controllo, t).lerp(controllo.lerp(a, t), t))
	return r


func _draw() -> void:
	var ora := Time.get_ticks_msec()
	for f in frecce:
		var durata: int = max(1, int(f["durata"]))
		var avanzamento: float = clampf(float(ora - int(f["inizio"])) / durata, 0.0, 1.0)
		if avanzamento <= 0.0:
			continue
		var tipo := String(f["tipo"])
		var colore := AZZURRO if tipo == "blocco" else ROSSO
		var spessore := 7.0
		if tipo == "bloccato":
			colore = Color(ROSSO, 0.45)
			spessore = 4.0
		var tutti := punti(f["da"], f["a"])
		var quanti := int(round((tutti.size() - 1) * avanzamento)) + 1
		var tratto := tutti.slice(0, max(2, quanti))
		if tipo == "bloccato":
			for i in range(0, tratto.size() - 1, 2):
				draw_line(tratto[i], tratto[i + 1], colore, spessore, true)
		else:
			# Alone sotto la linea, poi la linea
			draw_polyline(tratto, Color(colore, 0.25), spessore + 8.0, true)
			draw_polyline(tratto, colore, spessore, true)
		if avanzamento >= 1.0:
			var punta: Vector2 = tutti[tutti.size() - 1]
			var dir: Vector2 = (punta - tutti[tutti.size() - 3]).normalized()
			var lato := dir.orthogonal() * (spessore + 5.0)
			draw_colored_polygon(PackedVector2Array([punta + dir * 6.0, punta - dir * 14.0 + lato, punta - dir * 14.0 - lato]), colore)
			var testo := String(f.get("etichetta", ""))
			if testo != "":
				_etichetta(tutti[tutti.size() / 2], testo, colore)


func _etichetta(dove: Vector2, testo: String, colore: Color) -> void:
	var font := ThemeDB.fallback_font
	var misura := font.get_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	var riquadro := Rect2(dove - Vector2(misura.x / 2 + 9, 11), Vector2(misura.x + 18, 22))
	draw_style_box(_stile(), riquadro)
	draw_string(font, riquadro.position + Vector2(9, 16), testo, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(colore, 1.0))


static func _stile() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = FONDO_ETICHETTA
	s.set_corner_radius_all(10)
	return s
