## Menu di pausa della partita, chiesto dal responsabile il 17/12/2026: si apre con Esc durante il gioco.
## Tre voci: «Torna a giocare» (chiude il menu), «Menu principale» (abbandona la partita e torna al menu),
## «Esci dal gioco» (chiude il gioco). Lo apre e lo chiude il tavolo (tavolo.gd), che decide cosa fanno le voci.
## Il gioco non si ferma davvero: Forge e le IA vanno avanti, il menu copre solo il tavolo.
class_name MenuPausa
extends Control

signal torna
signal menu_principale
signal esci

const RIQUADRO := Rect2(460, 190, 520, 500)
const LARGO := 340.0

var _voci: Dictionary = {}


## «in_partita»: la partita è ancora in corso (la voce «Menu principale» dice che si abbandona).
## «con_menu»: c'è un menu principale a cui tornare (non nello spettatore IA contro IA).
## «regolazioni»: le regolazioni della partita in pulsanti piccoli, due per riga, sotto «Torna a giocare»
## (Animazioni, Suoni, Priorità e Tavolo). Ogni voce è [nome, azione]: un clic chiama l'azione, che cambia la regolazione e
## dice la scritta nuova del pulsante.
## «online»: "" contro le IA, «ospite» se il tavolo è tuo, «amico» se è di un altro.
func costruisci(in_partita: bool, con_menu: bool, regolazioni: Array, online := "") -> void:
	var riquadro := RIQUADRO
	Pezzi.al_centro(self)
	mouse_filter = Control.MOUSE_FILTER_STOP  # i clic non arrivano al tavolo sotto
	add_child(Pezzi.velo(0.62))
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
	var x := riquadro.position.x + (riquadro.size.x - LARGO) / 2.0
	var y := riquadro.position.y + 64.0
	_voce("Torna a giocare", "oro", Vector2(x, y), torna)
	y += 86.0
	var largo := (riquadro.size.x - 48.0 - 8.0) / 2.0
	for k in regolazioni.size():
		var r: Array = regolazioni[k]
		var b := Pezzi.pulsante(String(r[0]), Vector2(riquadro.position.x + 24.0 + (k % 2) * (largo + 8.0), y - 14.0), Vector2(largo, 32.0))
		b.add_theme_font_size_override("font_size", Stile.TESTO_XS)
		b.name = "regolazione_%d" % k
		b.clip_text = true
		var azione: Callable = r[1]
		b.pressed.connect(func() -> void: b.text = String(azione.call()))
		add_child(b)
		_voci[String(r[0]).get_slice(":", 0)] = b
		if k % 2 == 1 or k == regolazioni.size() - 1:
			y += 40.0
	if con_menu:
		_voce("Menu principale", "", Vector2(x, y), menu_principale)
		var nota := Pezzi.paragrafo("La partita è finita." if not in_partita
				else "Il tavolo è tuo: la partita finisce per tutti." if online == "ospite"
				else "Abbandoni la partita: conta come sconfitta.", Stile.TESTO_S, Stile.TAVOLO_TESTO_TENUE,
				Vector2(x, y + 58.0), LARGO)
		nota.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(nota)
		y += 108.0
	_voce("Esci dal gioco", "rosso", Vector2(x, y), esci)
	var piede := Pezzi.paragrafo("Esc: torna a giocare." + ("" if not in_partita else "\nIl gioco non si ferma: le IA continuano a giocare." if online == "" else "\nIl gioco non si ferma."),
			Stile.TESTO_S, Stile.TAVOLO_TESTO_TENUE,
			Vector2(riquadro.position.x + 24.0, riquadro.end.y - 62.0), riquadro.size.x - 48.0)
	piede.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(piede)


func _voce(testo: String, tipo: String, dove: Vector2, segnale: Signal) -> void:
	var misura := Vector2(LARGO, 52.0)
	var b := Pezzi.principale(testo, dove, misura, Stile.TAVOLO_SIGLA) if tipo == "oro" else Pezzi.pulsante(testo, dove, misura, tipo == "rosso")
	b.focus_mode = Control.FOCUS_NONE
	if tipo != "oro":
		b.add_theme_font_size_override("font_size", Stile.TESTO_L)
	b.name = testo
	b.pressed.connect(func() -> void: segnale.emit())
	add_child(b)
	_voci[testo] = b


## Per la prova automatica: il pulsante di una voce (null se non c'è).
func voce(testo: String) -> Button:
	return _voci.get(testo) as Button
