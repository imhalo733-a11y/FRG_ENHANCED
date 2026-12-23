## Pezzi comuni delle schermate fuori dalla partita nello stile del tavolo 3D (Issue #124, mockup
## docs/mockup/menu.dc.html): sfondo, scritte, pulsanti, gruppi di scelte e finestre. Una forma sola per ogni
## cosa: il pulsante arancione è quello principale, come «Passa»; gli altri sono scuri con il filo d'ottone.
## Le usano anche il menu di pausa e il cartello che aspetta il ponte.
class_name Pezzi
extends RefCounted

const SCHERMO := Schermo.BASE  ## le schermate dei menu, al centro della finestra (al_centro)
## Quanto escono dai lati sfondo e veli delle schermate al centro: basta anche allo schermo più largo
const FUORI := 2000.0
## La luce dietro il lato alto dello schermo: centro e raggi del mockup («ellipse at 50% 18%»)
const LUCE_CENTRO := Vector2(720, 162)
const LUCE_RAGGI := Vector2(1018, 1044)


## Mette «c», grande 1440×900, al centro della finestra, e ce lo tiene quando la finestra cambia forma.
static func al_centro(c: Control) -> void:
	c.anchor_left = 0.5
	c.anchor_right = 0.5
	c.anchor_top = 0.0
	c.anchor_bottom = 0.0
	c.offset_left = -SCHERMO.x / 2.0
	c.offset_right = SCHERMO.x / 2.0
	c.offset_top = 0.0
	c.offset_bottom = SCHERMO.y


## Il velo scuro dietro una finestra: copre anche i lati fuori dalla schermata al centro. I clic passano al controllo
## che lo contiene, come se fosse largo quanto lo schermo.
static func velo(alfa: float) -> ColorRect:
	var v := ColorRect.new()
	v.color = Color(Stile.OMBRA, alfa)
	v.position = Vector2(-FUORI, 0)
	v.size = SCHERMO + Vector2(FUORI * 2.0, 0)
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	return v


## Lo sfondo dei menu: la stanza del tavolo 3D senza il tavolo (decisione del responsabile del 22/12/2026).
static func sfondo() -> Control:
	var c := Control.new()
	c.position = Vector2(-FUORI, 0)
	c.size = SCHERMO + Vector2(FUORI * 2.0, 0)
	c.clip_contents = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bordi := ColorRect.new()  # oltre la luce, sugli schermi molto larghi
	bordi.color = Stile.TAVOLO_SFONDO
	bordi.size = c.size
	bordi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(bordi)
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
	r.position = LUCE_CENTRO - LUCE_RAGGI - c.position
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


## Quanto è larga una scritta nel carattere del gioco, anche prima che sia sullo schermo.
static func larghezza(t: String, taglia: int) -> float:
	return Stile.CARATTERE.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, taglia).x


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
	c.add_child(ritaglio(trama, r.size, spessore, Stile.RAGGIO))
	return c


## La figura dentro un riquadro, ritagliata sugli angoli tondi del bordo interno.
static func ritaglio(trama: Texture2D, misura: Vector2, spessore: int, raggio: int) -> Panel:
	var maschera := Panel.new()
	maschera.add_theme_stylebox_override("panel", stile(Stile.TAVOLO_INCHIOSTRO, Color.TRANSPARENT, raggio - spessore, 0))
	maschera.position = Vector2.ONE * spessore
	maschera.size = misura - Vector2.ONE * spessore * 2.0
	maschera.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	maschera.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var figura := TextureRect.new()
	if trama is GradientTexture2D:
		figura.texture = trama
	else:
		Illustrazioni.metti(figura, trama)  # nitida anche rimpicciolita
	figura.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	figura.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if not trama is GradientTexture2D else TextureRect.STRETCH_SCALE
	figura.size = maschera.size
	figura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	maschera.add_child(figura)
	return maschera


## La testata di una schermata: il pulsante per tornare indietro e il titolo.
static func testata(dove: Control, indietro: String, titolo: String, torna: Callable) -> void:
	var largo := roundf(Stile.SANS_MEDIO.get_string_size(indietro, HORIZONTAL_ALIGNMENT_LEFT, -1, Stile.MENU_TESTO).x) + 38.0
	var b := pulsante(indietro, Vector2(32, 28), Vector2(largo, 44))
	b.name = "indietro"
	b.pressed.connect(torna)
	dove.add_child(b)
	var t := testo(titolo, Stile.MENU_SCHERMATA, Stile.TAVOLO_TESTO_FORTE, Stile.TITOLO_NERO)
	t.position = Vector2(32.0 + largo + 20.0, 25)
	dove.add_child(t)


## Un riquadro scuro della schermata. Con «luce» è quello scelto adesso: da sinistra
## si accende di quel colore.
static func riquadro(r: Rect2, bordo: Color, spessore := 1, luce := Color.TRANSPARENT) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", stile(Color(Stile.TAVOLO_PANNELLO, 0.88), bordo, Stile.RAGGIO_FINESTRA_3D, spessore))
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if luce.a > 0.0:
		var g := Gradient.new()
		g.colors = PackedColorArray([Stile.TAVOLO_PANNELLO.lerp(luce, 0.2), Stile.TAVOLO_PANNELLO.lerp(luce, 0.05)])
		var sfumata := GradientTexture2D.new()
		sfumata.gradient = g
		sfumata.width = 256
		sfumata.height = 4
		p.add_child(ritaglio(sfumata, r.size, spessore, Stile.RAGGIO_FINESTRA_3D))
	return p


## Un posto al tavolo: l'anello con la sigla («Tu», «IA 1»), che si può premere. Acceso ha il colore del posto.
static func anello(sigla: String, centro: Vector2, diametro: float, fondo: Color, colore: Color, acceso: bool) -> Button:
	var misura := Vector2.ONE * diametro
	var st := stile(fondo, colore if acceso else Stile.OTTONE, int(ceil(diametro / 2.0)), 3)
	var b := _bottone(sigla, centro - misura / 2.0, misura, Stile.TESTO_XL, Stile.TITOLO_NERO, Stile.TAVOLO_TESTO_FORTE, st, fondo.lightened(0.08))
	var filo := Panel.new()
	var st_filo := stile(Stile.TAVOLO_INCHIOSTRO, Color.TRANSPARENT, int(ceil(diametro / 2.0)) + 2, 0)
	if acceso:
		st_filo.shadow_color = Color(colore, 0.4)
		st_filo.shadow_size = 16
	filo.add_theme_stylebox_override("panel", st_filo)
	filo.position = Vector2(-2, -2)
	filo.size = misura + Vector2(4, 4)
	filo.show_behind_parent = true
	filo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(filo)
	return b


## Un campo da scrivere.
static func campo(segnaposto: String, r: Rect2) -> LineEdit:
	var l := LineEdit.new()
	l.placeholder_text = segnaposto
	l.clear_button_enabled = true
	l.add_theme_font_size_override("font_size", Stile.MENU_TESTO)
	for n in ["normal", "focus"]:
		var st := stile(Stile.CAMPO_FONDO, Stile.OTTONE_SPENTO if n == "normal" else Stile.OTTONE_CHIARO, Stile.RAGGIO)
		st.content_margin_left = 16
		st.content_margin_right = 12
		l.add_theme_stylebox_override(n, st)
	l.position = r.position
	l.size = r.size
	return l


## Una zona che scorre in verticale, con la barra sottile d'ottone.
static func fai_scorrevole(s: ScrollContainer, r: Rect2) -> void:
	s.position = r.position
	s.size = r.size
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var barra := s.get_v_scroll_bar()
	var binario := StyleBoxEmpty.new()
	binario.content_margin_left = 3
	binario.content_margin_right = 3
	barra.add_theme_stylebox_override("scroll", binario)
	barra.add_theme_stylebox_override("scroll_focus", binario)
	for voce in [["grabber", Stile.OTTONE_SPENTO], ["grabber_highlight", Stile.OTTONE], ["grabber_pressed", Stile.OTTONE_CHIARO]]:
		barra.add_theme_stylebox_override(voce[0], stile(voce[1], Color.TRANSPARENT, Stile.RAGGIO_CARTELLINO, 0))


## Pulsante secondario: scuro, tondo ai lati, con il filo d'ottone. «rosso»: per eliminare o buttare via.
static func pulsante(t: String, dove: Vector2, misura: Vector2, rosso := false) -> Button:
	var colore := Stile.TAVOLO_DANNO if rosso else Stile.OTTONE_CHIARO
	var st := stile(Stile.TAVOLO_INCHIOSTRO, Stile.TAVOLO_DANNO if rosso else Stile.OTTONE_SPENTO, int(misura.y / 2.0))
	return _bottone(t, dove, misura, Stile.MENU_TESTO, Stile.SANS_MEDIO, colore, st, Stile.PULSANTE_LUCE)


## Pulsante principale: arancione come «Passa», con il filo scuro e la luce attorno.
static func principale(t: String, dove: Vector2, misura: Vector2, taglia := Stile.TAVOLO_PASSA, spento := false) -> Button:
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
	# Spento (manca ancora una scelta): scuro e senza luce
	if spento:
		st_filo.shadow_size = 0
		b.disabled = true
		b.add_theme_stylebox_override("disabled", stile(Stile.PULSANTE_LUCE, Stile.OTTONE_SPENTO, int(misura.y / 2.0), 2))
		b.add_theme_color_override("font_disabled_color", Stile.TAVOLO_TESTO_TENUE)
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
	var spento := st.duplicate() as StyleBoxFlat
	spento.border_color = Color(st.border_color, 0.4)
	b.add_theme_stylebox_override("disabled", spento)
	b.add_theme_color_override("font_disabled_color", Color(colore, 0.4))
	b.position = dove
	b.size = misura
	# Fuori dalla schermata un pulsante si misura con il carattere di ripiego e può restare più largo
	b.ready.connect(func() -> void: b.size = misura, CONNECT_ONE_SHOT)
	return b


## Pulsantino tondo «+» o «−». Il segno è disegnato: scritto, il pulsante diventerebbe più alto della sua riga.
static func tondo(piu: bool, dove: Vector2, lato := 26.0) -> Button:
	var b := pulsante("", dove, Vector2.ONE * lato)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = "Aggiungi" if piu else "Togli"
	b.draw.connect(func() -> void:
		var c := Vector2.ONE * lato / 2.0
		var mezzo := roundf(lato * 0.2)
		b.draw_line(c - Vector2(mezzo, 0), c + Vector2(mezzo, 0), Stile.OTTONE_CHIARO, 2.0)
		if piu:
			b.draw_line(c - Vector2(0, mezzo), c + Vector2(0, mezzo), Stile.OTTONE_CHIARO, 2.0))
	return b


## Un gruppo di scelte attaccate, una sola accesa: «voci» è un elenco di [chiave, scritta]. Al clic chiama
## «scelta» con la chiave. «largo_voce»: larghezza uguale per ogni voce, se serve; altrimenti quella della scritta.
static func scelte(voci: Array, accesa: String, dove_destra: Vector2, scelta: Callable, largo_voce := 0.0) -> Control:
	const ALTO := 38.0
	var c := Control.new()
	var x := 0.0
	for i in voci.size():
		var chiave := String(voci[i][0])
		var scritta := String(voci[i][1])
		var e_accesa := chiave == accesa
		var largo := roundf(Stile.CARATTERE_FORTE.get_string_size(scritta, HORIZONTAL_ALIGNMENT_LEFT, -1, Stile.MENU_TESTO).x) + 30.0
		if largo_voce > 0.0:
			largo = largo_voce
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
	al_centro(f)
	f.mouse_filter = Control.MOUSE_FILTER_STOP
	f.z_index = 20  # sopra le carte del menu, che girandosi stanno sopra le vicine
	f.add_child(velo(0.72))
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


## Una domanda con due risposte: «no» scura a sinistra, «si» a destra (rossa se non si torna indietro).
static func domanda(titolo: String, scritta: String, no: String, si: String, rosso: bool, chiudi: Callable, fai: Callable) -> Control:
	var alto := 176.0
	var t: Label = null
	if scritta != "":
		t = paragrafo(scritta, Stile.TESTO_L, Stile.TAVOLO_TESTO, Vector2(32, CONTENUTO - 6.0), 496.0)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		alto += t.get_minimum_size().y + 14.0
	var f := finestra(titolo, Vector2(560, alto))
	var p := pannello(f)
	if t != null:
		p.add_child(t)
	var y := alto - 78.0
	var annulla := pulsante(no, Vector2(93, y), Vector2(180, 50))
	annulla.name = "no"
	annulla.pressed.connect(chiudi)
	p.add_child(annulla)
	var conferma := pulsante(si, Vector2(287, y), Vector2(180, 50), true) if rosso else principale(si, Vector2(287, y), Vector2(180, 50), Stile.TAVOLO_SIGLA)
	conferma.name = "si"
	conferma.pressed.connect(fai)
	p.add_child(conferma)
	return f


## Il riquadro «Preparo la partita…»: niente da premere, si aspetta.
static func attesa(scritta: String) -> Control:
	var f := finestra("", Vector2(500, 128))
	var p := pannello(f)
	var t := testo(scritta, Stile.MENU_SCHERMATA, Stile.OTTONE_CHIARO, Stile.TITOLO)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.size = p.size
	p.add_child(t)
	return f


static func pannello(f: Control) -> Panel:
	return f.get_node("pannello") as Panel


## Il contorno tratteggiato di un posto vuoto, con gli angoli tondi. Da chiamare mentre «dove» si disegna.
static func tratteggio(dove: CanvasItem, r: Rect2, raggio: float, colore: Color, spessore: float) -> void:
	var punti := PackedVector2Array()
	var angoli := [[Vector2(r.end.x - raggio, r.position.y + raggio), -PI / 2.0], [r.end - Vector2.ONE * raggio, 0.0],
		[Vector2(r.position.x + raggio, r.end.y - raggio), PI / 2.0], [r.position + Vector2.ONE * raggio, PI]]
	for a in angoli:
		for k in 7:
			punti.append(Vector2(a[0]) + Vector2.from_angle(float(a[1]) + PI / 2.0 * k / 6.0) * raggio)
	punti.append(punti[0])
	# Il tratto continua da un segmento all'altro, così gli angoli non hanno buchi diversi dai lati
	const TRATTO := 7.0
	const VUOTO := 5.0
	var fatto := 0.0
	for i in punti.size() - 1:
		var lungo := punti[i].distance_to(punti[i + 1])
		var verso := punti[i].direction_to(punti[i + 1])
		var t := 0.0
		while t < lungo:
			var fase := fmod(fatto + t, TRATTO + VUOTO)
			var passo := minf((TRATTO if fase < TRATTO else TRATTO + VUOTO) - fase, lungo - t)
			if fase < TRATTO:
				dove.draw_line(punti[i] + verso * t, punti[i] + verso * (t + passo), colore, spessore, true)
			t += maxf(passo, 0.05)
		fatto += lungo


## Toglie un pezzo della schermata. Il nome si libera subito, così quello nuovo può prenderlo.
static func togli(n: Node) -> void:
	if n == null or not is_instance_valid(n):
		return
	n.name = "tolto"
	if n is CanvasItem:
		(n as CanvasItem).visible = false
	n.queue_free()


## La curva di mana: otto barre (costo da 0 a 7 o più) con quante carte sopra e il costo sotto.
class Curva:
	extends Control

	var valori: Array = []

	func _draw() -> void:
		if valori.is_empty():
			return
		var massimo := 1.0
		for v in valori:
			massimo = maxf(massimo, float(v))
		var passo := size.x / valori.size()
		var alto := size.y - 42.0
		for k in valori.size():
			var quante := float(valori[k])
			var h := maxf(2.0, roundf(alto * quante / massimo))
			var barra := Rect2(k * passo + 2.5, size.y - 22.0 - h, passo - 5.0, h)
			var st := StyleBoxFlat.new()
			st.bg_color = Stile.OTTONE
			st.corner_radius_top_left = Stile.RAGGIO_CARTELLINO
			st.corner_radius_top_right = Stile.RAGGIO_CARTELLINO
			draw_style_box(st, barra)
			_centrata(str(int(quante)), Vector2(barra.get_center().x, barra.position.y - 5.0), Stile.TAVOLO_TESTO)
			_centrata("7+" if k == 7 else str(k), Vector2(barra.get_center().x, size.y - 5.0), Stile.TAVOLO_TESTO_TENUE)

	func _centrata(t: String, base: Vector2, colore: Color) -> void:
		var largo := Stile.CARATTERE.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, Stile.TESTO_M).x
		draw_string(Stile.CARATTERE, base - Vector2(largo / 2.0, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, Stile.TESTO_M, colore)
