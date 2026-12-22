## Il legno e i tappetini cuciti delle schermate fuori dalla partita (menu, «Nuova partita», mazzi, avvio del ponte):
## è quello che resta dello stile «Tavolo di casa», finché anche i menu non passano allo stile del tavolo 3D
## (docs/STILE_GRAFICO.md). La partita non lo usa più. Solo disegno; colori e misure da stile.gd.
##
## Legno e tappetini prendono la grana da due foto (client/trame/, licenza CC0, fonti in FONTI.md), già tinte con i
## colori di stile.gd. Se una trama manca, quel pezzo si disegna a tinta piatta.
class_name Casa
extends RefCounted

## Le trame si caricano una volta, prima di qualsiasi disegno: una trama caricata dentro _draw() la prima volta
## esce bianca e il pezzo non si ridisegna più.
static var TRAMA_LEGNO: Texture2D = _trama("res://trame/legno.jpg")
static var TRAMA_TAPPETINO: Texture2D = _trama("res://trame/tappetino.jpg")


static func _trama(percorso: String) -> Texture2D:
	return load(percorso) as Texture2D if ResourceLoader.exists(percorso) else null


## La trama copre il poligono `punti` (in coordinate di `dove`); `origine` è l'angolo da cui parte la trama.
## Senza ripetizione: per pezzi più grandi della trama (1024 px) l'immagine si allarga appena, come un tessuto.
static func copri(dove: CanvasItem, punti: PackedVector2Array, trama: Texture2D, origine: Vector2, misura: Vector2,
		colore: Color = Color.WHITE) -> void:
	var scala := Vector2(maxf(misura.x, trama.get_width()), maxf(misura.y, trama.get_height()))
	var uv := PackedVector2Array()
	for p in punti:
		uv.append((p - origine) / scala)
	dove.draw_colored_polygon(punti, colore, uv, trama)


## Il tavolo di noce, a tutto schermo, sotto ogni cosa.
static func legno() -> Control:
	var c := Legno.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Un tappetino di neoprene: angoli molto arrotondati, ombra dura, cucitura tratteggiata rientrata.
static func tappetino(r: Rect2, cucitura: Color = Stile.CUCITURA, raggio: int = Stile.RAGGIO_TAPPETINO) -> Control:
	var c := Tappetino.new()
	c.position = r.position
	c.size = r.size
	c.cucitura = cucitura
	c.raggio = raggio
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


class Legno:
	extends Control

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Stile.LEGNO)
		if Casa.TRAMA_LEGNO != null:
			_tavole_vere()
			return
		# Sempre lo stesso legno: il seme fisso evita che le venature cambino a ogni avvio
		var rng := RandomNumberGenerator.new()
		rng.seed = 20261210
		var y := 0.0
		while y < size.y:
			var alto := rng.randf_range(96.0, 132.0)
			var tinta := Stile.LEGNO_CHIARO if rng.randf() < 0.5 else Stile.LEGNO_SCURO
			draw_rect(Rect2(0, y, size.x, alto), Color(tinta, rng.randf_range(0.15, 0.4)))
			for k in 7:
				var yy := y + rng.randf_range(8.0, alto - 8.0)
				var ampiezza := rng.randf_range(1.0, 4.0)
				var frequenza := rng.randf_range(0.003, 0.011)
				var fase := rng.randf() * TAU
				var punti := PackedVector2Array()
				var x := -20.0
				while x <= size.x + 20.0:
					punti.append(Vector2(x, yy + sin(x * frequenza + fase) * ampiezza))
					x += 24.0
				draw_polyline(punti, Color(Stile.LEGNO_VENA, rng.randf_range(0.18, 0.38)), 1.0, true)
			# Fessura fra due tavole e una giunta di testa in un punto a caso
			draw_line(Vector2(0, y), Vector2(size.x, y), Stile.LEGNO_FUGA, 2.0)
			var giunta := rng.randf_range(0.15, 0.85) * size.x
			draw_line(Vector2(giunta, y), Vector2(giunta, y + alto), Color(Stile.LEGNO_FUGA, 0.55), 1.5)
			y += alto

	## Il legno della foto, ripetuto a piastrelle, con le fessure fra le tavole sempre negli stessi punti.
	func _tavole_vere() -> void:
		var trama := Casa.TRAMA_LEGNO
		var x := 0.0
		while x < size.x:
			var y := 0.0
			while y < size.y:
				draw_texture(trama, Vector2(x, y))
				y += trama.get_height()
			x += trama.get_width()
		var rng := RandomNumberGenerator.new()
		rng.seed = 20261210
		var fessura := 0.0
		while fessura < size.y:
			draw_line(Vector2(0, fessura), Vector2(size.x, fessura), Color(Stile.LEGNO_FUGA, 0.8), 2.0)
			fessura += rng.randf_range(150.0, 190.0)


class Tappetino:
	extends Control
	var cucitura := Stile.CUCITURA
	var raggio := Stile.RAGGIO_TAPPETINO

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var ombra := StyleBoxFlat.new()
		ombra.bg_color = Color(Stile.OMBRA, 0.6)
		ombra.set_corner_radius_all(raggio)
		draw_style_box(ombra, Rect2(Vector2(0, 4), size))
		var fondo := StyleBoxFlat.new()
		fondo.bg_color = Stile.TAPPETINO
		fondo.set_corner_radius_all(raggio)
		draw_style_box(fondo, r)
		if Casa.TRAMA_TAPPETINO != null:
			Casa.copri(self, Piano3D.contorno(r, raggio).slice(0, -1), Casa.TRAMA_TAPPETINO, Vector2.ZERO, size)
		var rientro := 7.0 if raggio >= Stile.RAGGIO_TAPPETINO else 5.0
		Piano3D.tratteggio(self, Piano3D.contorno(r.grow(-rientro), raggio - rientro), cucitura, 2.0)
