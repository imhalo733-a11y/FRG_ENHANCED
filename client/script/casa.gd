## Pezzi disegnati dello stile «Tavolo di casa» (docs/STILE_GRAFICO.md, sezione 3): il legno del tavolo,
## i tappetini cuciti, il foglio del segnapunti, l'evidenziatore, il cerchio a pennarello, il nastro di
## carta e la sottolineatura a penna. Solo disegno, niente logica di gioco; colori e misure da stile.gd.
##
## Legno, tappetini e fogli prendono la grana da tre foto (client/trame/, licenza CC0, fonti in FONTI.md),
## già tinte con i colori di stile.gd: la foto dà solo la grana, il colore resta quello dello stile. Se una
## trama manca, quel pezzo si disegna come prima, a tinta piatta. Il resto è disegnato dal codice.
class_name Casa
extends RefCounted

## Le trame si caricano una volta, prima di qualsiasi disegno: una trama caricata dentro _draw() la prima volta
## esce bianca e il pezzo non si ridisegna più.
static var TRAMA_LEGNO: Texture2D = _trama("res://trame/legno.jpg")
static var TRAMA_TAPPETINO: Texture2D = _trama("res://trame/tappetino.jpg")
static var TRAMA_CARTA: Texture2D = _trama("res://trame/carta.jpg")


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


## Un foglio del blocchetto a righe (segnapunti, cartoncino della richiesta).
static func foglio(r: Rect2, spirale: bool = false, interlinea: float = 16.0) -> Control:
	var c := Foglio.new()
	c.position = r.position
	c.size = r.size
	c.spirale = spirale
	c.interlinea = interlinea
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Bordo giallo dritto da mettere DIETRO una carta di misura «misura» (puoi agire su di lei).
static func evidenziatore(misura: Vector2) -> Control:
	var c := Evidenziatore.new()
	c.size = misura
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Contorno rosa dritto attorno a un rettangolo di misura «misura» (bersaglio, scelta in corso).
static func cerchio(misura: Vector2, colore: Color = Stile.ROSA, spunta: bool = false) -> Control:
	var c := Cerchio.new()
	c.size = misura
	c.colore = colore
	c.spunta = spunta
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Sagoma di una persona (testa e spalle): il ritratto di chi non ha un comandante da mostrare.
static func sagoma(misura: Vector2, colore: Color = Stile.CUCITURA) -> Control:
	var c := Sagoma.new()
	c.size = misura
	c.colore = colore
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Barra rossa dritta sotto un rettangolo di misura «misura» (creatura che attacca).
static func sottolineatura(misura: Vector2) -> Control:
	var c := Sottolineatura.new()
	c.size = misura
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Striscia di nastro di carta con una scritta a mano (ordine dei turni, fase).
static func nastro(r: Rect2, testo: String, taglia: int = Stile.TESTO_L) -> Control:
	var c := Nastro.new()
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = testo
	l.add_theme_font_override("font", Stile.CARATTERE_PENNA_LEGGERO)
	l.add_theme_font_size_override("font_size", taglia)
	l.add_theme_color_override("font_color", Stile.MATITA)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = r.size
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(l)
	return c


## Contorno di un rettangolo con gli angoli arrotondati, come elenco di punti chiuso.
static func contorno(r: Rect2, raggio: float, passi: int = 8) -> PackedVector2Array:
	var punti := PackedVector2Array()
	var raggio_vero := minf(raggio, minf(r.size.x, r.size.y) / 2.0)
	var centri := [
		[Vector2(r.position.x + raggio_vero, r.position.y + raggio_vero), PI],
		[Vector2(r.end.x - raggio_vero, r.position.y + raggio_vero), PI * 1.5],
		[Vector2(r.end.x - raggio_vero, r.end.y - raggio_vero), 0.0],
		[Vector2(r.position.x + raggio_vero, r.end.y - raggio_vero), PI * 0.5],
	]
	for c in centri:
		for k in passi + 1:
			var a: float = c[1] + PI * 0.5 * k / passi
			punti.append(c[0] + Vector2(cos(a), sin(a)) * raggio_vero)
	punti.append(punti[0])
	return punti


## Linea tratteggiata lungo una serie di punti (la cucitura dei tappetini).
static func tratteggio(dove: CanvasItem, punti: PackedVector2Array, colore: Color, spessore: float,
		tratto: float = 7.0, vuoto: float = 5.0) -> void:
	var acceso := true
	var resta := tratto
	for i in punti.size() - 1:
		var a := punti[i]
		var b := punti[i + 1]
		var lungo := a.distance_to(b)
		var fatto := 0.0
		while fatto < lungo - 0.001:
			var passo := minf(resta, lungo - fatto)
			if acceso:
				dove.draw_line(a.lerp(b, fatto / lungo), a.lerp(b, (fatto + passo) / lungo), colore, spessore, true)
			fatto += passo
			resta -= passo
			if resta <= 0.001:
				acceso = not acceso
				resta = tratto if acceso else vuoto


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
			Casa.copri(self, Casa.contorno(r, raggio).slice(0, -1), Casa.TRAMA_TAPPETINO, Vector2.ZERO, size)
		var rientro := 7.0 if raggio >= Stile.RAGGIO_TAPPETINO else 5.0
		Casa.tratteggio(self, Casa.contorno(r.grow(-rientro), raggio - rientro), cucitura, 2.0)


class Foglio:
	extends Control
	var spirale := false
	var interlinea := 16.0

	func _draw() -> void:
		draw_rect(Rect2(Vector2(2, 3), size), Color(Stile.OMBRA, 0.55))
		draw_rect(Rect2(Vector2.ZERO, size), Stile.FOGLIO)
		if Casa.TRAMA_CARTA != null:
			var vista := Rect2(Vector2.ZERO, size.min(Vector2(Casa.TRAMA_CARTA.get_size())))
			draw_texture_rect_region(Casa.TRAMA_CARTA, Rect2(Vector2.ZERO, size), vista)
		var y := (14.0 if spirale else 6.0) + interlinea
		while y < size.y - 4.0:
			draw_line(Vector2(0, y), Vector2(size.x, y), Stile.FOGLIO_RIGA, 1.0)
			y += interlinea
		draw_line(Vector2(16, 0), Vector2(16, size.y), Stile.FOGLIO_MARGINE, 1.0)
		if spirale:
			var x := 9.0
			while x < size.x - 4.0:
				draw_circle(Vector2(x, 6), 2.5, Stile.FOGLIO_BUCO)
				x += 12.0


class Sagoma:
	extends Control
	var colore := Stile.CUCITURA

	func _draw() -> void:
		draw_circle(Vector2(size.x / 2.0, size.y * 0.38), size.x * 0.18, colore)
		var spalle := PackedVector2Array()
		for i in 13:
			var a := PI + PI * i / 12.0
			spalle.append(Vector2(size.x / 2.0 + cos(a) * size.x * 0.34, size.y + sin(a) * size.y * 0.38))
		draw_colored_polygon(spalle, colore)


class Evidenziatore:
	extends Control

	func _draw() -> void:
		# Prova sulla 0.7.0-alpha.11 («deve dare sensazione di solidità»): un bordo giallo dritto e pieno attorno
		# alla carta, con gli angoli arrotondati come le carte; niente più tratto storto e sfrangiato
		var fuori := Rect2(Vector2(-5, -5), size + Vector2(10, 10))
		var st := StyleBoxFlat.new()
		st.bg_color = Color(Stile.EVIDENZIATORE, 0.95)
		st.set_corner_radius_all(Stile.RAGGIO)
		draw_style_box(st, fuori)


class Cerchio:
	extends Control
	var colore := Stile.ROSA
	var spunta := false

	func _draw() -> void:
		# Prova sulla 0.7.0-alpha.11: contorno dritto attorno alla carta o al ritratto (bersaglio, scelta in
		# corso), come l'evidenziatore ma solo il bordo; la spunta resta il segno di «scelto»
		var st := StyleBoxFlat.new()
		st.bg_color = Color.TRANSPARENT
		st.border_color = colore
		st.set_border_width_all(3)
		st.set_corner_radius_all(Stile.RAGGIO)
		draw_style_box(st, Rect2(Vector2(-5, -5), size + Vector2(10, 10)))
		if spunta:
			var p := Vector2(size.x - 4.0, -6.0)
			draw_polyline(PackedVector2Array([p, p + Vector2(7, 8), p + Vector2(22, -12)]), colore, 4.0, true)


class Sottolineatura:
	extends Control

	func _draw() -> void:
		# Una barra rossa dritta sotto la creatura che attacca (prova sulla 0.7.0-alpha.11)
		draw_line(Vector2(-4, size.y + 8.0), Vector2(size.x + 4.0, size.y + 8.0), Stile.PENNA_ROSSA, 3.0, true)


class Nastro:
	extends Control

	func _draw() -> void:
		# Nastro di carta: bordi lunghi dritti, estremità strappate a zig-zag
		var punti := PackedVector2Array()
		var denti := 5
		for k in denti + 1:
			punti.append(Vector2(-3.0 if k % 2 == 0 else 3.0, size.y * k / denti))
		for k in denti + 1:
			punti.append(Vector2(size.x + (3.0 if k % 2 == 0 else -3.0), size.y * (denti - k) / denti))
		var ombra := PackedVector2Array()
		for p in punti:
			ombra.append(p + Vector2(1, 2))
		draw_colored_polygon(ombra, Color(Stile.OMBRA, 0.35))
		if Casa.TRAMA_CARTA != null:
			Casa.copri(self, punti, Casa.TRAMA_CARTA, Vector2(-3, 0), size + Vector2(6, 0), Color(Color.WHITE, 0.94))
		else:
			draw_colored_polygon(punti, Color(Stile.FOGLIO, 0.94))
