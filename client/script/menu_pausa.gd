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
const LARGO := 340.0

var _voci: Dictionary = {}


## «in_partita»: la partita è ancora in corso (la voce «Menu principale» dice che si abbandona).
## «con_menu»: c'è un menu principale a cui tornare (non nello spettatore IA contro IA).
func costruisci(in_partita: bool, con_menu: bool) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP  # i clic non arrivano al tavolo sotto
	var velo := ColorRect.new()
	velo.color = Color(Stile.OMBRA, 0.62)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(velo)
	# Stile «Tavolo di casa»: un tappetino cucito appoggiato sul tavolo, con il titolo su nastro di carta
	add_child(Casa.tappetino(RIQUADRO))
	add_child(Casa.nastro(Rect2(RIQUADRO.position.x + RIQUADRO.size.x / 2.0 - 90.0, RIQUADRO.position.y - 18.0,
			180.0, 44.0), "Pausa", Stile.TESTO_XL))
	var x := RIQUADRO.position.x + (RIQUADRO.size.x - LARGO) / 2.0
	var y := RIQUADRO.position.y + 64.0
	_voce("Torna a giocare", "oro", Vector2(x, y), torna)
	y += 86.0
	if con_menu:
		_voce("Menu principale", "", Vector2(x, y), menu_principale)
		var nota := Ui.paragrafo("Abbandoni la partita: conta come sconfitta." if in_partita
				else "La partita è finita.", Stile.TESTO_S, Stile.SPENTO, Rect2(x, y + 58.0, LARGO, 20.0))
		nota.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(nota)
		y += 108.0
	_voce("Esci dal gioco", "rosso", Vector2(x, y), esci)
	var piede := Ui.paragrafo("Esc: torna a giocare." + ("\nIl gioco non si ferma: le IA continuano a giocare." if in_partita else ""),
			Stile.TESTO_S, Stile.SPENTO, Rect2(RIQUADRO.position.x + 24.0, RIQUADRO.end.y - 62.0, RIQUADRO.size.x - 48.0, 44.0))
	piede.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(piede)


func _voce(testo: String, tipo: String, dove: Vector2, segnale: Signal) -> void:
	var b := Ui.pillola(testo, tipo, Stile.TESTO_L, 52.0)
	b.name = testo
	b.position = dove
	b.size = Vector2(LARGO, 52.0)
	b.pressed.connect(func() -> void: segnale.emit())
	add_child(b)
	_voci[testo] = b


## Per la prova automatica: il pulsante di una voce (null se non c'è).
func voce(testo: String) -> Button:
	return _voci.get(testo) as Button
