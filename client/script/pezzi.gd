## Pezzi comuni delle schermate fuori dalla partita nello stile del tavolo 3D (Issue #124, mockup
## docs/mockup/menu.dc.html): sfondo, scritte, pulsanti, gruppi di scelte e finestre. Una forma sola per ogni
## cosa: il pulsante arancione è quello principale, come «Passa»; gli altri sono scuri con il filo d'ottone.
## Prende il posto di Ui e Casa, che restano alle schermate non ancora rifatte.
class_name Pezzi
extends RefCounted

const SCHERMO := Vector2(1440, 900)
## La luce dietro il lato alto dello schermo: centro e raggi del mockup («ellipse at 50% 18%»)
const LUCE_CENTRO := Vector2(720, 162)
const LUCE_RAGGI := Vector2(1018, 1044)


## Lo sfondo dei menu: la stanza del tavolo 3D senza il tavolo (decisione del responsabile del 22/12/2026).
static func sfondo() -> Control:
	var c := Control.new()
	c.size = SCHERMO
	c.clip_contents = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Stile.TAVOLO_SFONDO_CENTRO, Stile.SFONDO_MEZZO, Stile.TAVOLO_SFONDO])
	var luce := GradientTexture2D.new()
	luce.gradient = g
	luce.width = 512
	luce.height = 512
	luce.fill = GradientTexture2D.FILL_RADIAL
	luce.fill_from = Vector2(0.5, 0.5)
	luce.fill_to = Vector2(1.0, 0.5)
	var r := TextureRect.new()
	r.texture = luce
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.position = LUCE_CENTRO - LUCE_RAGGI
	r.size = LUCE_RAGGI * 2.0
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(r)
	return c


## Una riga di testo. «carattere»: Stile.TITOLO per nomi e titoli; se manca, quello di tutto il gioco.
static func testo(t: String, taglia: int, colore: Color, carattere: Font = null) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", taglia)
	l.add_theme_color_override("font_color", colore)
	if carattere != null:
		l.add_theme_font_override("font", carattere)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Una riga che non esce mai da «r»: se è più lunga finisce con i puntini.
static func riga(t: String, taglia: int, colore: Color, r: Rect2, carattere: Font = null) -> Label:
	var l := testo(t, taglia, colore, carattere)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = r.position
	l.size = r.size
	return l


## Testo che va a capo nella larghezza data; l'altezza è quella che serve.
static func paragrafo(t: String, taglia: int, colore: Color, dove: Vector2, largo: float) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", taglia)
	l.add_theme_color_override("font_color", colore)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = dove
	l.custom_minimum_size = Vector2(largo, 0)
	l.size = Vector2(largo, 0)
	l.text = t
	return l


static func stile(fondo: Color, bordo: Color, raggio: int, spessore := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fondo
	s.border_color = bordo
	s.set_border_width_all(spessore)
	s.set_corner_radius_all(raggio)
	s.anti_aliasing_size = 0.7
	return s


## Un'illustrazione che riempie «r», con il bordo del colore dato e gli angoli tondi.
static func arte(trama: Texture2D, r: Rect2, bordo: Color, spessore := 1) -> Control:
	var c := Panel.new()
	c.add_theme_stylebox_override("panel", stile(Stile.TAVOLO_INCHIOSTRO, bordo, Stile.RAGGIO, spessore))
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# La figura si ritaglia sugli angoli tondi del riquadro interno, poi il bordo sta sopra
	var maschera := Panel.new()
	maschera.add_theme_stylebox_override("panel", stile(Stile.TAVOLO_INCHIOSTRO, Color.TRANSPARENT, Stile.RAGGIO - spessore, 0))
	maschera.position = Vector2.ONE * spessore
	maschera.size = r.size - Vector2.ONE * spessore * 2.0
	maschera.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	maschera.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(maschera)
	var figura := TextureRect.new()
	figura.texture = trama
	figura.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	figura.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	figura.size = maschera.size
	figura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	maschera.add_child(figura)
	return c


## Pulsante secondario: scuro, tondo ai lati, con il filo d'ottone. «rosso»: per eliminare o buttare via.
static func pulsante(t: String, dove: Vector2, misura: Vector2, rosso := false) -> Button:
	var colore := Stile.TAVOLO_DANNO if rosso else Stile.OTTONE_CHIARO
	var st := stile(Stile.TAVOLO_INCHIOSTRO, Stile.TAVOLO_DANNO if rosso else Stile.OTTONE_SPENTO, int(misura.y / 2.0))
	return _bottone(t, dove, misura, Stile.MENU_TESTO, Stile.SANS_MEDIO, colore, st, Stile.PULSANTE_LUCE)


## Pulsante principale: arancione come «Passa», con il filo scuro e la luce attorno.
static func principale(t: String, dove: Vector2, misura: Vector2, taglia := Stile.TAVOLO_PASSA) -> Button:
	var st := stile(Stile.PASSA, Stile.PASSA_BORDO, int(misura.y / 2.0), 2)
	var b := _bottone(t, dove, misura, taglia, Stile.TITOLO_NERO, Stile.PASSA_TESTO, st, Stile.PASSA_SOPRA)
	var filo := Panel.new()
	var st_filo := stile(Stile.TAVOLO_INCHIOSTRO, Color.TRANSPARENT, int(misura.y / 2.0) + 3, 0)
	st_filo.shadow_color = Color(Stile.PASSA_LUCE, 0.3)
	st_filo.shadow_size = 18
	filo.add_theme_stylebox_override("panel", st_filo)
	filo.position = Vector2(-3, -3)
	filo.size = misura + Vector2(6, 6)
	filo.show_behind_parent = true
	filo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(filo)
	return b


static func _bottone(t: String, dove: Vector2, misura: Vector2, taglia: int, carattere: Font, colore: Color,
		st: StyleBoxFlat, sotto_il_mouse: Color) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_size_override("font_size", taglia)
	b.add_theme_font_override("font", carattere)
	for n in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(n, colore)
	st.set_content_margin_all(0)
	var sopra := st.duplicate() as StyleBoxFlat
	sopra.bg_color = sotto_il_mouse
	# Il fuoco della tastiera: un contorno chiaro fuori dal pulsante, come nel mockup
	var fuoco := stile(Color.TRANSPARENT, Stile.PASSA_BORDO, st.corner_radius_top_left + 4, 3)
	fuoco.draw_center = false
	fuoco.set_expand_margin_all(5)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", sopra)
	b.add_theme_stylebox_override("pressed", sopra)
	b.add_theme_stylebox_override("hover_pressed", sopra)
	b.add_theme_stylebox_override("focus", fuoco)
	b.position = dove
	b.size = misura
	# Fuori dalla schermata un pulsante si misura con il carattere di ripiego e può restare più largo
	b.ready.connect(func() -> void: b.size = misura, CONNECT_ONE_SHOT)
	return b


## Un gruppo di scelte attaccate, una sola accesa: «voci» è un elenco di [chiave, scritta]. Al clic chiama
## «scelta» con la chiave.
static func scelte(voci: Array, accesa: String, dove_destra: Vector2, scelta: Callable) -> Control:
	const ALTO := 38.0
	var c := Control.new()
	var x := 0.0
	for i in voci.size():
		var chiave := String(voci[i][0])
		var scritta := String(voci[i][1])
		var e_accesa := chiave == accesa
		var largo := roundf(Stile.CARATTERE_FORTE.get_string_size(scritta, HORIZONTAL_ALIGNMENT_LEFT, -1, Stile.MENU_TESTO).x) + 30.0
		var b := pulsante(scritta, Vector2(x, 0), Vector2(largo, ALTO))
		b.name = "scelta_" + chiave
		for n in ["normal", "hover", "pressed", "hover_pressed"]:
			var st := b.get_theme_stylebox(n) as StyleBoxFlat
			# Tondo solo ai due capi del gruppo
			var a_sinistra := int(ALTO / 2.0) if i == 0 else 0
			var a_destra := int(ALTO / 2.0) if i == voci.size() - 1 else 0
			st.corner_radius_top_left = a_sinistra
			st.corner_radius_bottom_left = a_sinistra
			st.corner_radius_top_right = a_destra
			st.corner_radius_bottom_right = a_destra
			if e_accesa:
				st.bg_color = Stile.OTTONE_CHIARO
				st.border_color = Stile.OTTONE_CHIARO
		if e_accesa:
			b.add_theme_font_override("font", Stile.CARATTERE_FORTE)
			for n in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
				b.add_theme_color_override(n, Stile.TAVOLO_INCHIOSTRO)
		b.pressed.connect(func() -> void: scelta.call(chiave))
		c.add_child(b)
		x += largo - 1.0
	c.size = Vector2(x + 1.0, ALTO)
	c.position = dove_destra - Vector2(c.size.x, 0)
	return c


## Una finestra: velo su tutto lo schermo, pannello scuro con il filo d'ottone al centro, titolo al centro e, se
## «chiudi» c'è, il pulsante arancione per chiuderla (anche un clic fuori la chiude). Il contenuto si aggiunge a
## «pannello(finestra)», dalla riga CONTENUTO in giù.
const CONTENUTO := 84.0

static func finestra(titolo: String, misura: Vector2, chiudi := Callable()) -> Control:
	var f := Control.new()
	f.size = SCHERMO
	f.mouse_filter = Control.MOUSE_FILTER_STOP
	f.z_index = 20  # sopra le carte del menu, che girandosi stanno sopra le vicine
	var velo := ColorRect.new()
	velo.color = Color(Stile.OMBRA, 0.72)
	velo.size = SCHERMO
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.add_child(velo)
	var p := Panel.new()
	p.name = "pannello"
	var st := stile(Color(Stile.TAVOLO_PANNELLO, 0.97), Stile.OTTONE_SCURO, Stile.RAGGIO_FINESTRA_3D)
	st.shadow_color = Color(Stile.OMBRA, 0.6)
	st.shadow_size = 14
	st.shadow_offset = Vector2(0, 8)
	p.add_theme_stylebox_override("panel", st)
	p.position = ((SCHERMO - misura) / 2.0).round()
	p.size = misura
	f.add_child(p)
	if titolo != "":
		var t := testo(titolo, Stile.MENU_FINESTRA, Stile.OTTONE_CHIARO, Stile.TITOLO)
		t.name = "titolo"
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.position = Vector2(0, 20)
		t.size = Vector2(misura.x, 44)
		p.add_child(t)
	if chiudi.is_valid():
		var b := principale("Chiudi", Vector2((misura.x - 200.0) / 2.0, misura.y - 74.0), Vector2(200, 50), Stile.TAVOLO_SIGLA)
		b.name = "chiudi"
		b.pressed.connect(chiudi)
		p.add_child(b)
		f.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed:
				chiudi.call())
	return f


static func pannello(f: Control) -> Panel:
	return f.get_node("pannello") as Panel


## Toglie un pezzo della schermata. Il nome si libera subito, così quello nuovo può prenderlo.
static func togli(n: Node) -> void:
	if n == null or not is_instance_valid(n):
		return
	n.name = "tolto"
	if n is CanvasItem:
		(n as CanvasItem).visible = false
	n.queue_free()
