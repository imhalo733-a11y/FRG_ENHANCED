## Il riquadro accanto alla carta ingrandita che spiega le sue parole chiave («Trample», «Equip {1}»…).
## Mockup approvato dal responsabile il 23/12/2026. I testi sono quelli di Forge, in inglese come le carte: arrivano
## dal ponte in «Keywords». Si spiegano solo le parole che la carta ha (sue o ricevute da altre carte), non quelle che
## il suo testo nomina soltanto (gli stivali che danno Haste spiegano Equip): scelta del responsabile.
class_name ParoleChiave
extends RefCounted

const LARGO := 300.0
const STACCO := 10.0  ## fra la carta e il riquadro
const BORDO := Vector2(16, 12)
const FRA_VOCI := 9.0
const PASSO_TITOLO := 23.0
const PASSO_TESTO := 20.0
const SIMBOLO := "\\{[^{}]+\\}|[^{}]+|[{}]"


## Le parole da spiegare, nell'ordine di Forge: [titolo, spiegazione]. Fuori le voci interne di Forge e quelle senza
## spiegazione; una parola ripetuta si spiega una volta.
static func voci(stato: Dictionary) -> Array:
	var r: Array = []
	var parole: Variant = stato.get("Keywords")
	if not parole is Array:
		return r
	for k in parole:
		if not k is Dictionary:
			continue
		var titolo := CartaVista._testo_di(k.get("title")).strip_edges()
		var testo := CartaVista._testo_di(k.get("reminderText")).strip_edges()
		if titolo == "" or testo == "" or titolo.begins_with("MayFlash") or CartaVista.voce_interna(titolo) or rotto(titolo + testo):
			continue
		# Su alcuni equipaggiamenti (Plate Armor) Forge perde una parola: «Attach to target  you control»
		testo = testo.replace("target  you control", "target creature you control")
		var nome := CartaVista._testo_di(stato.get("Name"), "this card")
		var voce := [titolo.replace("CARDNAME", nome), testo.replace("CARDNAME", nome)]
		if voce not in r:
			r.append(voce)
	return r


## Un testo che Forge lascia a metà, con un segno di programmazione dentro (Assist: «pay up to %s of this spell's cost»;
## Gift, Shredder's Armor). Meglio nessuna spiegazione che una sbagliata. Controllato su tutto il catalogo il 23/12/2026.
static func rotto(testo: String) -> bool:
	return testo.contains("%") or testo.contains("$") or testo.contains("|")


## Il riquadro con le spiegazioni, o null se la carta non ne ha. Le voci che non starebbero in «alto_max» restano fuori.
static func riquadro(stato: Dictionary, alto_max: float) -> Panel:
	var p: Panel = null
	var y := BORDO.y
	for v in voci(stato):
		var titolo := Scritta.new(v[0], Stile.TITOLO, Stile.PAROLA_TITOLO, Stile.OTTONE_CHIARO, PASSO_TITOLO)
		var testo := Scritta.new(v[1], Stile.CARATTERE, Stile.PAROLA_TESTO, Stile.TAVOLO_TESTO, PASSO_TESTO)
		var fine := y + titolo.size.y + testo.size.y
		if fine + BORDO.y > alto_max:
			titolo.free()
			testo.free()
			break
		if p == null:
			p = Panel.new()
			p.mouse_filter = Control.MOUSE_FILTER_IGNORE
			p.add_theme_stylebox_override("panel",
					Pezzi.stile(Color(Stile.TAVOLO_PANNELLO, 0.97), Stile.OTTONE_SCURO, Stile.RAGGIO_FINESTRA_3D))
		titolo.position = Vector2(BORDO.x, y)
		testo.position = Vector2(BORDO.x, y + titolo.size.y)
		p.add_child(titolo)
		p.add_child(testo)
		y = fine + FRA_VOCI
	if p != null:
		p.size = Vector2(LARGO, y - FRA_VOCI + BORDO.y)
	return p


## Un testo a capo da solo con i simboli di Forge ({T}, {1}…) disegnati come le nostre icone.
class Scritta:
	extends Control

	var _carattere: Font
	var _taglia: int
	var _colore: Color
	var _passo: float
	var _pezzi: Array = []  # [testo o simbolo, posizione, larghezza]

	func _init(testo: String, carattere: Font, taglia: int, colore: Color, passo: float) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_carattere = carattere
		_taglia = taglia
		_colore = colore
		_passo = passo
		var largo := LARGO - 2.0 * BORDO.x
		var spazio := _largo(" ")
		var re := RegEx.create_from_string(SIMBOLO)
		var x := 0.0
		var y := 0.0
		for parola in testo.replace("\n", " ").split(" ", false):
			var lungo := 0.0
			var gruppo: Array = []
			for m in re.search_all(parola):
				var q := m.get_string()
				gruppo.append([q, lungo])
				lungo += _largo(q)
			if x > 0.0 and x + lungo > largo:
				x = 0.0
				y += passo
			for g in gruppo:
				_pezzi.append([g[0], Vector2(x + g[1], y), _largo(g[0])])
			x += lungo + spazio
		size = Vector2(largo, y + passo)

	func _simbolo(q: String) -> bool:
		return q.length() > 2 and q.begins_with("{")

	func _largo(q: String) -> float:
		if _simbolo(q):
			return _taglia + 1.0
		return _carattere.get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, _taglia).x

	func _draw() -> void:
		for q in _pezzi:
			var dove: Vector2 = q[1]
			if _simbolo(q[0]):
				Mana.disegna(self, String(q[0]).substr(1, String(q[0]).length() - 2),
						dove + Vector2(float(q[2]) / 2.0, _passo / 2.0 + 1.0), _taglia * 0.47)
			else:
				draw_string(_carattere, dove + Vector2(0, _passo * 0.78), q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, _taglia, _colore)
