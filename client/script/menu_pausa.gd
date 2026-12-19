## Menu di pausa della partita, chiesto dal responsabile il 17/12/2026: si apre con Esc durante il gioco.
## Tre voci: «Torna a giocare» (chiude il menu), «Menu principale» (abbandona la partita e torna al menu),
## «Esci dal gioco» (chiude il gioco). Lo apre e lo chiude il tavolo (tavolo.gd), che decide cosa fanno le voci.
## Il gioco non si ferma davvero: Forge e le IA vanno avanti, il menu copre solo il tavolo.
class_name MenuPausa
extends Control

signal torna
signal menu_principale
signal esci

const RIQUADRO := Rect2(500, 230, 440, 420)
## Con le regolazioni (tavolo 3D) il tappetino è più largo e più alto, per la fila dei tre pulsanti piccoli.
const RIQUADRO_REGOLAZIONI := Rect2(460, 210, 520, 460)
const LARGO := 340.0

var _voci: Dictionary = {}
var _nuovo := false


## «in_partita»: la partita è ancora in corso (la voce «Menu principale» dice che si abbandona).
## «con_menu»: c'è un menu principale a cui tornare (non nello spettatore IA contro IA).
## «regolazioni»: le regolazioni della partita in una fila di pulsanti piccoli sotto «Torna a giocare» (dal tavolo 3D,
## Issue #114: Animazioni, Suoni e Priorità non stanno più in alto a sinistra). Ogni voce è [nome, azione]: un clic
## chiama l'azione, che cambia la regolazione e dice la scritta nuova del pulsante.
func costruisci(in_partita: bool, con_menu: bool, regolazioni: Array = []) -> void:
	var riquadro := RIQUADRO if regolazioni.is_empty() else RIQUADRO_REGOLAZIONI
	# Le regolazioni ci sono solo nel tavolo 3D: lì il menu prende lo stile del mockup (pannello scuro, ottone)
	_nuovo = not regolazioni.is_empty()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP  # i clic non arrivano al tavolo sotto
	var velo := ColorRect.new()
	velo.color = Color(Stile.OMBRA, 0.62)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(velo)
	if _nuovo:
		add_child(Piano3D.pannello_scuro(riquadro, Stile.OTTONE_SCURO, 0.94))
		var titolo := Label.new()
		titolo.text = "Pausa"
		titolo.add_theme_font_override("font", Stile.TITOLO)
		titolo.add_theme_font_size_override("font_size", Stile.TESTO_XL)
		titolo.add_theme_color_override("font_color", Stile.OTTONE_CHIARO)
		titolo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		titolo.position = riquadro.position + Vector2(0, 14)
		titolo.size = Vector2(riquadro.size.x, 32)
		add_child(titolo)
	else:
		# Stile «Tavolo di casa»: un tappetino cucito appoggiato sul tavolo, con il titolo su nastro di carta
		add_child(Casa.tappetino(riquadro))
		add_child(Casa.nastro(Rect2(riquadro.position.x + riquadro.size.x / 2.0 - 90.0, riquadro.position.y - 18.0,
				180.0, 44.0), "Pausa", Stile.TESTO_XL))
	var x := riquadro.position.x + (riquadro.size.x - LARGO) / 2.0
	var y := riquadro.position.y + 64.0
	_voce("Torna a giocare", "oro", Vector2(x, y), torna)
	y += 86.0
	if not regolazioni.is_empty():
		var largo := (riquadro.size.x - 48.0 - 8.0 * (regolazioni.size() - 1)) / regolazioni.size()
		var xr := riquadro.position.x + 24.0
		for r in regolazioni:
			var b := Ui.pillola(String(r[0]), "", Stile.TESTO_XS, 32.0)
			_stile_3d(b, "")
			b.name = "regolazione_%d" % regolazioni.find(r)
			b.clip_text = true  # prima della misura: altrimenti il pulsante resta largo quanto la scritta
			b.position = Vector2(xr, y - 14.0)
			b.size = Vector2(largo, 32.0)
			var azione: Callable = r[1]
			b.pressed.connect(func() -> void: b.text = String(azione.call()))
			add_child(b)
			_voci[String(r[0]).get_slice(":", 0)] = b
			xr += largo + 8.0
		y += 40.0
	if con_menu:
		_voce("Menu principale", "", Vector2(x, y), menu_principale)
		var nota := Ui.paragrafo("Abbandoni la partita: conta come sconfitta." if in_partita
				else "La partita è finita.", Stile.TESTO_S, Stile.TAVOLO_TESTO_TENUE if _nuovo else Stile.SPENTO,
				Rect2(x, y + 58.0, LARGO, 20.0))
		nota.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(nota)
		y += 108.0
	_voce("Esci dal gioco", "rosso", Vector2(x, y), esci)
	var piede := Ui.paragrafo("Esc: torna a giocare." + ("\nIl gioco non si ferma: le IA continuano a giocare." if in_partita else ""),
			Stile.TESTO_S, Stile.TAVOLO_TESTO_TENUE if _nuovo else Stile.SPENTO,
			Rect2(riquadro.position.x + 24.0, riquadro.end.y - 62.0, riquadro.size.x - 48.0, 44.0))
	piede.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(piede)


func _voce(testo: String, tipo: String, dove: Vector2, segnale: Signal) -> void:
	var b := Ui.pillola(testo, tipo, Stile.TESTO_L, 52.0)
	if _nuovo:
		_stile_3d(b, tipo)
	b.name = testo
	b.position = dove
	b.size = Vector2(LARGO, 52.0)
	b.pressed.connect(func() -> void: segnale.emit())
	add_child(b)
	_voci[testo] = b


## Per la prova automatica: il pulsante di una voce (null se non c'è).
func voce(testo: String) -> Button:
	return _voci.get(testo) as Button


## Lo stile del mockup del tavolo 3D: «oro» (la voce principale) è il pulsante arancione come «Passa», «rosso»
## (Esci) ha il filo e la scritta rosa chiaro, le altre sono scure con il filo d'ottone.
func _stile_3d(b: Button, tipo: String) -> void:
	var st := StyleBoxFlat.new()
	var testo := Stile.OTTONE_CHIARO
	if tipo == "oro":
		st.bg_color = Stile.PASSA
		st.border_color = Stile.PASSA_BORDO
		st.set_border_width_all(2)
		testo = Stile.PASSA_TESTO
		b.add_theme_font_override("font", Stile.TITOLO)
	else:
		st.bg_color = Color(Stile.TAVOLO_INCHIOSTRO, 0.85)
		st.border_color = Stile.TAVOLO_DANNO if tipo == "rosso" else Stile.OTTONE_SPENTO
		st.set_border_width_all(1)
		if tipo == "rosso":
			testo = Stile.TAVOLO_DANNO
	st.set_corner_radius_all(int(b.size.y / 2.0))
	st.content_margin_left = 10
	st.content_margin_right = 10
	var sopra := st.duplicate() as StyleBoxFlat
	sopra.bg_color = Stile.PASSA_SOPRA if tipo == "oro" else st.bg_color.lightened(0.12)
	for n in ["normal", "focus"]:
		b.add_theme_stylebox_override(n, st)
	b.add_theme_stylebox_override("hover", sopra)
	b.add_theme_stylebox_override("pressed", sopra)
	for n in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(n, testo)
