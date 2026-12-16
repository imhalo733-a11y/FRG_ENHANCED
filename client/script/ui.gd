## Pezzi comuni delle schermate della Fase 7 («I miei mazzi» ed editor): colori, testi, pulsanti.
## Fase 8: gli stessi nomi puntano ai materiali di «Tavolo di casa» (legno, tappetino, cucitura, evidenziatore).
class_name Ui
extends RefCounted

const SFONDO := Stile.LEGNO
const PANNELLO := Stile.TAPPETINO
const PANNELLO_CHIARO := Stile.TAPPETINO_SOPRA
const BORDO := Stile.CUCITURA
const BORDO_SPENTO := Stile.CUCITURA
const ORO := Stile.EVIDENZIATORE
const ORO_SCURO := Stile.EVIDENZIATORE
const TESTO := Stile.CHIARO
const TESTO_CHIARO := Stile.CHIARO
const TESTO_GRIGIO := Stile.SPENTO
const TESTO_SPENTO := Stile.SPENTO
const INCHIOSTRO := Stile.MATITA
const VERDE_TESTO := Stile.VERDE_TESTO
const VERDE_FONDO := Stile.VERDE_FONDO
const AMBRA_TESTO := Stile.AMBRA_TESTO
const AMBRA_FONDO := Stile.AMBRA_FONDO
const AMBRA_BORDO := Stile.AMBRA_BORDO
const ROSSO_TESTO := Stile.ROSSO_TESTO
const ROSSO_BORDO := Stile.ROSSO_BORDO
const PALLINI := Mana.PALLINI
const NOMI_COLORI := {"W": "bianco", "U": "blu", "B": "nero", "R": "rosso", "G": "verde"}


static func testo(t: String, taglia: int, colore: Color, grassetto: bool = false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", taglia)
	l.add_theme_color_override("font_color", colore)
	if grassetto:
		l.add_theme_font_override("font", Stile.CARATTERE_FORTE)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Testo che va a capo dentro il rettangolo «r» (l'a capo va attivato prima del testo, se no la misura resta larga).
static func paragrafo(t: String, taglia: int, colore: Color, r: Rect2) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text = t
	l.add_theme_font_size_override("font_size", taglia)
	l.add_theme_color_override("font_color", colore)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = r.position
	l.size = r.size
	return l


static func stile(sfondo: Color, bordo: Color, raggio: int, spessore: int = 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = sfondo
	s.border_color = bordo
	s.set_border_width_all(spessore if bordo.a > 0.0 else 0)
	s.set_corner_radius_all(raggio)
	return s


static func pannello(r: Rect2, sfondo: Color = PANNELLO, bordo: Color = BORDO, raggio: int = 14) -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	p.add_theme_stylebox_override("panel", stile(sfondo, bordo, raggio))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Pulsante a pillola. «tipo»: "oro" (azione principale), "" (contorno), "rosso" (Elimina), "acceso" (filtro scelto).
static func pillola(t: String, tipo: String = "", taglia: int = 15, altezza: float = 44.0) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", taglia)
	var pieno := tipo == "oro" or tipo == "acceso"
	var colore_testo := INCHIOSTRO if pieno else (ROSSO_TESTO if tipo == "rosso" else TESTO)
	for n in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(n, colore_testo)
	b.add_theme_color_override("font_disabled_color", TESTO_SPENTO)
	var bordo := ORO if pieno else (ROSSO_BORDO if tipo == "rosso" else BORDO_SPENTO)
	var s := stile(ORO if pieno else Color.TRANSPARENT, bordo, int(altezza / 2.0))
	s.content_margin_left = 14
	s.content_margin_right = 14
	var sopra := s.duplicate()
	sopra.bg_color = ORO.lightened(0.12) if pieno else Stile.PULSANTE_SOPRA
	var spento := s.duplicate()
	spento.bg_color = Color.TRANSPARENT
	spento.border_color = BORDO
	b.add_theme_stylebox_override("normal", s)
	b.add_theme_stylebox_override("hover", sopra)
	b.add_theme_stylebox_override("pressed", sopra)
	b.add_theme_stylebox_override("disabled", spento)
	b.size = Vector2(larghezza(t, taglia) + 30.0, altezza)
	return b


## Pulsantino tondo (− e +) senza margini interni.
static func tondo(t: String, lato: float = 24.0) -> Button:
	var b := pillola(t, "", 14, lato)
	for n in ["normal", "hover", "pressed", "disabled"]:
		var st := (b.get_theme_stylebox(n) as StyleBoxFlat).duplicate()
		st.content_margin_left = 0
		st.content_margin_right = 0
		st.content_margin_top = 0
		st.content_margin_bottom = 0
		b.add_theme_stylebox_override(n, st)
	# Con i caratteri del progetto il segno «−» o «+» scritto come testo fa il pulsante alto 31 px: nelle righe del
	# mazzo, alte 26, i pulsanti diventavano ovali e si sovrapponevano (prova del 16/12/2026). Se non ci sta, il
	# segno si disegna con due barrette, che non contano nella misura del pulsante.
	if t in ["−", "+"] and b.get_combined_minimum_size().y > lato:
		b.text = ""
		b.add_child(segno(t == "+", lato))
		# La misura minima di un pulsante fuori dall'albero resta quella col testo: si rimette la misura giusta
		# quando entra nella schermata
		b.ready.connect(func() -> void: b.size = Vector2(lato, lato), CONNECT_ONE_SHOT)
	b.size = Vector2(lato, lato)
	return b


## Il segno di un pulsante tondo piccolo: una barretta orizzontale, più una verticale per il «+».
static func segno(piu: bool, lato: float) -> Control:
	var c := Control.new()
	c.name = "segno"
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size = Vector2(lato, lato)
	var lungo := roundf(lato * 0.42)
	var spesso := 2.0
	var barre := [Rect2((lato - lungo) / 2.0, (lato - spesso) / 2.0, lungo, spesso)]
	if piu:
		barre.append(Rect2((lato - spesso) / 2.0, (lato - lungo) / 2.0, spesso, lungo))
	for r in barre:
		var barra := ColorRect.new()
		barra.color = TESTO
		barra.position = r.position
		barra.size = r.size
		barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(barra)
	return c


static func larghezza(t: String, taglia: int) -> float:
	var font := ThemeDB.fallback_font
	return font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, taglia).x if font != null else t.length() * taglia * 0.6


static func campo(segnaposto: String, r: Rect2, taglia: int = 15) -> LineEdit:
	var c := LineEdit.new()
	c.placeholder_text = segnaposto
	c.position = r.position
	c.size = r.size
	c.add_theme_font_size_override("font_size", taglia)
	c.add_theme_color_override("font_color", TESTO)
	c.add_theme_color_override("font_placeholder_color", TESTO_SPENTO)
	var s := stile(PANNELLO, BORDO_SPENTO, 8)
	s.content_margin_left = 12
	s.content_margin_right = 12
	c.add_theme_stylebox_override("normal", s)
	var f := s.duplicate()
	f.border_color = ORO
	c.add_theme_stylebox_override("focus", f)
	return c


## Pallini dei colori, da sinistra verso destra a partire da «dove».
static func pallini(dove: Control, colori: String, inizio: Vector2, lato: float) -> void:
	var x := inizio.x
	for c in colori:
		var p := Panel.new()
		p.add_theme_stylebox_override("panel", stile(PALLINI.get(c, PALLINI["C"]), Color.TRANSPARENT, int(lato / 2.0)))
		p.position = Vector2(x, inizio.y)
		p.size = Vector2(lato, lato)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := testo(c, int(lato * 0.56), INCHIOSTRO, true)
		l.size = p.size
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		p.add_child(l)
		dove.add_child(p)
		x += lato + 3.0


## Etichetta a pastiglia: verde se «ok», ambra altrimenti.
static func stato_mazzo(t: String, ok: bool) -> Label:
	var l := testo(t, 12, VERDE_TESTO if ok else AMBRA_TESTO, true)
	var s := stile(VERDE_FONDO if ok else AMBRA_FONDO, Color.TRANSPARENT, 10)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	l.add_theme_stylebox_override("normal", s)
	return l


## «rosso e bianco», «blu», «incolore».
static func nomi_colori(colori: String) -> String:
	var parole: Array = []
	for c in colori:
		if NOMI_COLORI.has(c):
			parole.append(NOMI_COLORI[c])
	if parole.is_empty():
		return "incolore"
	if parole.size() == 1:
		return parole[0]
	return ", ".join(PackedStringArray(parole.slice(0, parole.size() - 1))) + " e " + String(parole[-1])


## Prima riga del problema di Forge, accorciata per le pastiglie.
static func problema_breve(problema: String, carte: int) -> String:
	var riga := problema.split("\n")[0].strip_edges()
	if riga.begins_with("Servono almeno"):
		return "%d carte · ne mancano %d" % [carte, maxi(0, 100 - carte)]
	if riga.begins_with("Al massimo"):
		return "%d carte · troppe" % carte
	if riga.begins_with("Carte fuori dai colori"):
		return "carte fuori colore"
	if riga.length() > 28:
		return riga.substr(0, 26) + "…"
	return riga


## Curva di mana a barre: 8 valori, costo 0…7+.
class Curva:
	extends Control
	var valori: Array = []
	var colore := Stile.ORO

	func _draw() -> void:
		if valori.is_empty():
			return
		var massimo := 1.0
		for v in valori:
			massimo = maxf(massimo, float(v))
		var passo := size.x / float(valori.size())
		for k in valori.size():
			var h := size.y * float(valori[k]) / massimo
			if float(valori[k]) > 0.0:
				h = maxf(h, 3.0)
			draw_rect(Rect2(k * passo + 3.0, size.y - h, passo - 6.0, h), colore)
