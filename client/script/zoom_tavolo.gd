## L'ingrandimento di una carta al passaggio del mouse: quando si apre e si chiude, e dove si mette per non coprire
## quello che ti serve.
class_name ZoomTavolo
extends RefCounted

var tavolo: Tavolo

var _dettaglio: Control
## Prova del 10/12/2026 (vale per ogni carta, non solo Cultivate): quando scegli sul tavolo i bersagli o le
## carte di una magia o di un'abilità, la sua carta resta grande e leggibile a sinistra, come accanto alle
## finestre. Nel tavolo 1 contro 1 al posto dell'ingrandimento; a 4 sotto il tuo pannello, un po' più piccola,
## per non coprire il campo di IA 1. Il mouse su un'altra carta la ingrandisce sopra, come sempre.
var _carte_scelta_mostrate := 0  # prova: ridisegni con la carta grande durante una scelta sul tavolo
## Seconda prova del 10/12/2026: a ogni mossa dell'IA il tavolo si ridisegna, la carta sotto il mouse sparisce
## e ricompare, e l'ingrandimento si spegneva e riaccendeva. Ora resta acceso se il mouse torna subito sulla
## stessa carta (è la stessa carta ridisegnata) e si rifà solo se la carta è cambiata.
## Prova sulla 0.7.0-alpha.11: dopo un ridisegno la carta nuova sotto il mouse fermo non riceve
## «mouse_entered» finché il mouse non si muove, e l'ingrandimento spariva. Ora si guarda la posizione del
## mouse: resta aperto finché il mouse sta su una carta con lo stesso numero (anche ridisegnata), e si chiude
## quando il mouse va altrove o la carta non c'è più.
var _dettaglio_id := -1
var _dettaglio_impronta := 0
var _dettaglio_fine_ms := 0
var _dettaglio_da_mouse := false
var _dettaglio_controllo_ms := 0
var _viste_zoom: Array = []  # [controllo, numero della carta]: dove il mouse fa comparire l'ingrandimento
const ATTESA_FINE_DETTAGLIO_MS := 150
const POSTO_DETTAGLIO := Vector2(40, 110)
## Quanto pesa coprire una scelta valida o la carta guardata rispetto a una carta qualunque.
const PESO_SCELTA := 50.0
## Quanto pesa coprire pulsanti, mano e pila con il riquadro delle parole chiave.
const PESO_COMANDI := 8.0
const PASSO_GRIGLIA_ZOOM := 24.0


func _init(t: Tavolo) -> void:
	tavolo = t


## La tua carta che sta passando sulla pila: Forge l'ha già tolta dalla mano ma la mette nella pila solo a
## lancio finito (scelte di modalità, X, costi aggiuntivi). -1 se non c'è.
func _carta_in_lancio() -> int:
	var sulla_pila := {}
	for o in tavolo.stato.pila():
		sulla_pila[TestiTavolo._numero(o.get("SourceCard"), -1)] = true
	for c in tavolo.voli._in_transito(tavolo.stato.giocatori()):
		if not sulla_pila.has(c) and TestiTavolo._numero(tavolo.stato.carta(c).get("Controller"), -1) == tavolo.stato.io() \
				and not tavolo.stato.stato_carta(c).is_empty():
			return int(c)
	return -1


func _carta_della_scelta_sul_tavolo() -> void:
	if tavolo.stato.miei.is_empty() or not tavolo.stato.tocca_a_me():
		return
	if not tavolo.stato.scelta_sul_tavolo() and tavolo.finestre._carte_fuori().is_empty():
		return
	var id := TestiTavolo._numero(tavolo.stato.prompt.get("carta"), -1)
	var s := tavolo.stato.stato_carta(id) if id >= 0 else {}
	if s.is_empty():
		return
	var vista := CartaVista.dettaglio(s)
	vista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vista.scale = Vector2(0.75, 0.75)  # a sinistra, fra il ritratto di chi siede a sinistra e le ultime azioni
	vista.position = Vector2(16, 150)
	tavolo._livello.add_child(vista)
	_carte_scelta_mostrate += 1


## Il controllo «c» mostra la carta «id» ingrandita quando il mouse ci passa sopra.
func _zoom_su(c: Control, id: int) -> void:
	c.mouse_entered.connect(_mostra_dettaglio.bind(id))
	c.mouse_exited.connect(_nascondi_dettaglio)
	_viste_zoom.append([c, id])


## Il mouse sta sopra una carta disegnata con questo numero?
func _carta_sotto_il_mouse(id: int) -> bool:
	if id >= 0 and id == tavolo.mano._mano_alzata:
		return true
	var mouse := tavolo.get_viewport().get_mouse_position()
	var vive: Array = []
	var trovata := false
	for v in _viste_zoom:
		var c: Variant = v[0]
		if not is_instance_valid(c) or (c as Control).is_queued_for_deletion():
			continue
		vive.append(v)
		var controllo := c as Control
		if int(v[1]) == id and controllo.is_inside_tree() and controllo.is_visible_in_tree() \
				and contiene_punto(controllo, tavolo._piano.mouse_in_pixel() if tavolo._piano.contiene(controllo) else mouse):
			trovata = true
	_viste_zoom = vive
	return trovata


## Il punto (in coordinate dello schermo) cade dentro il controllo così come è disegnato, anche ruotato.
## Prova a 4 del 13/12/2026: «get_global_rect» ignora la rotazione. Una carta tappata è girata di 90 gradi,
## e nelle file ammassate se ne vede solo la parte che sporge a sinistra, fuori dal rettangolo dritto:
## il mouse fermo lì sembrava «altrove» e l'ingrandimento si chiudeva dopo un quarto di secondo.
static func contiene_punto(c: Control, punto: Vector2) -> bool:
	var locale: Vector2 = c.get_global_transform().affine_inverse() * punto
	return Rect2(Vector2.ZERO, c.size).has_point(locale)


func _mostra_dettaglio(id: int, da_mouse := true) -> void:
	if da_mouse and tavolo.mano.trascina():
		return  # coprirebbe il posto dove stai portando la carta
	_dettaglio_fine_ms = 0
	_dettaglio_da_mouse = da_mouse
	var s := _per_dettaglio(id)
	if s.is_empty():
		_togli_dettaglio()
		return
	if id == _dettaglio_id and s.hash() == _dettaglio_impronta and _dettaglio.get_child_count() > 0:
		return
	for f in _dettaglio.get_children():
		f.queue_free()
	# La carta è sempre il primo figlio: tavolo.gd guarda lì se è già la carta intera
	_dettaglio.add_child(CartaVista.dettaglio(s))
	var parole := ParoleChiave.riquadro(s, Tavolo.ALTEZZA - 16.0)
	if parole == null or not _con_le_parole(id, parole):
		_dettaglio.position = _posto_dettaglio(id)
	_dettaglio_id = id
	_dettaglio_impronta = s.hash()


## Dove si apre l'ingrandimento. Prova a 4 del 13/12/2026 (Gadrak, IA 1): mentre sceglievi un bersaglio lo
## zoom, sempre in alto a sinistra, copriva proprio le carte valide del settore di IA 1. Prova sulla
## 0.7.0-alpha.18: anche fuori dalle scelte lo zoom copriva le carte di IA 1. Ora, sempre: si cercano i posti del
## tavolo (gli angoli, accanto alla carta guardata e una griglia su tutto il tavolo) e si prende quello che copre
## meno carte; le scelte valide e la carta guardata pesano molto di più. Fra i posti liberi, il più vicino
## alla carta guardata, così lo zoom compare accanto a lei.
func _posto_dettaglio(id: int) -> Vector2:
	var ostacoli: Array = []
	var pesi: Array = []
	for r in _ostacoli_dettaglio(id):
		ostacoli.append(r)
		pesi.append(PESO_SCELTA)
	for k in tavolo._dove:
		if k != id and tavolo.voli._disegnata(int(k)):
			ostacoli.append(tavolo.voli._rettangolo(int(k)))
			pesi.append(1.0)
	for k in tavolo._righe_pila_dove:
		ostacoli.append(tavolo._righe_pila_dove[k])
		pesi.append(1.0)
	var vicino := tavolo.voli._centro_carta(id) if tavolo._dove.has(id) else POSTO_DETTAGLIO
	return posto_migliore(_posti_dettaglio(id) + griglia_posti(CartaVista.DETTAGLIO), ostacoli, pesi,
			CartaVista.DETTAGLIO, vicino)


## Mette carta e riquadro delle parole chiave dove coprono meno, affiancati (la carta dal lato di quella guardata) o,
## se così toccherebbero una scelta valida o la carta guardata, uno sotto l'altro. Se non c'è posto nemmeno così il
## riquadro si butta e la carta resta da sola (false).
func _con_le_parole(id: int, parole: Panel) -> bool:
	var d := CartaVista.DETTAGLIO
	var vietati := _ostacoli_dettaglio(id)
	var ostacoli := vietati.duplicate()
	var pesi: Array = []
	pesi.resize(vietati.size())
	pesi.fill(PESO_SCELTA)
	for r in _comandi() + tavolo._righe_pila_dove.values():
		ostacoli.append(r)
		pesi.append(PESO_COMANDI)
	for k in tavolo._dove:
		if k != id and tavolo.voli._disegnata(int(k)):
			ostacoli.append(tavolo.voli._rettangolo(int(k)))
			pesi.append(1.0)
	var vicino := tavolo.voli._centro_carta(id) if tavolo._dove.has(id) else POSTO_DETTAGLIO
	var stacco := ParoleChiave.STACCO
	# Sotto la carta intera può esserci già la striscia «Da altre carte»: il riquadro va sotto anche a quella
	var striscia := _dettaglio.get_child(-1).get_node_or_null("ricevute") as Control if _dettaglio.get_child_count() > 0 else null
	var sotto := d.y + stacco + (striscia.size.y if striscia != null else 0.0)
	for misura: Vector2 in [Vector2(d.x + stacco + parole.size.x, maxf(d.y, parole.size.y)), Vector2(d.x, sotto + parole.size.y)]:
		var posti := griglia_posti(misura)
		if posti.is_empty():
			continue
		var posto := posto_migliore(posti, ostacoli, pesi, misura, vicino)
		if not libero(Rect2(posto, misura), vietati):
			continue
		_dettaglio.position = posto
		if misura.x <= d.x:
			parole.position = Vector2(0, sotto)
		elif vicino.x > posto.x + misura.x / 2.0:
			_dettaglio.position.x += parole.size.x + stacco
			parole.position = Vector2(-parole.size.x - stacco, 0)
		else:
			parole.position = Vector2(d.x + stacco, 0)
		_dettaglio.add_child(parole)
		return true
	parole.free()
	return false


## Ciò che serve per giocare e che il riquadro delle parole chiave copre solo se non c'è altro posto: i pulsanti in basso
## a destra, la tua mano, il tuo ritratto con le ultime azioni.
static func _comandi() -> Array:
	return [Rect2(Tavolo.LARGHEZZA - 370, 660, 370, 240), Rect2(420 + Schermo.lato(), 762, 620, 138), Rect2(0, 620, 370, 280)]


static func libero(area: Rect2, ostacoli: Array) -> bool:
	for o in ostacoli:
		if area.intersects(o as Rect2):
			return false
	return true


## Tutti i posti del tavolo per un riquadro di questa misura, ogni PASSO_GRIGLIA_ZOOM punti, dentro i bordi.
static func griglia_posti(misura: Vector2) -> Array:
	var posti: Array = []
	var y := 8.0
	while y <= Tavolo.ALTEZZA - misura.y - 8.0:
		var x := 8.0
		while x <= Tavolo.LARGHEZZA - misura.x - 8.0:
			posti.append(Vector2(x, y))
			x += PASSO_GRIGLIA_ZOOM
		y += PASSO_GRIGLIA_ZOOM
	return posti


## Il posto che copre meno (area coperta × peso dell'ostacolo); a parità, il più vicino a «vicino» (il centro
## dello zoom il più possibile vicino a lui).
static func posto_migliore(posti: Array, ostacoli: Array, pesi: Array, misura: Vector2, vicino: Vector2) -> Vector2:
	var migliore: Vector2 = posti[0]
	var costo_min := INF
	var distanza_min := INF
	for p in posti:
		var area := Rect2(p, misura)
		var costo := 0.0
		for i in ostacoli.size():
			var o: Rect2 = ostacoli[i]
			if area.intersects(o):
				costo += area.intersection(o).get_area() * float(pesi[i])
				if costo > costo_min:
					break
		var distanza := (area.get_center()).distance_squared_to(vicino)
		if costo < costo_min - 0.5 or (absf(costo - costo_min) <= 0.5 and distanza < distanza_min):
			costo_min = costo
			distanza_min = distanza
			migliore = p
	return migliore


func _posti_dettaglio(id: int) -> Array:
	var d := CartaVista.DETTAGLIO
	var posti: Array = [POSTO_DETTAGLIO, Vector2(40, Tavolo.ALTEZZA - d.y - 8), Vector2(Tavolo.LARGHEZZA - d.x - 14, 110),
			Vector2(Tavolo.LARGHEZZA - d.x - 14, Tavolo.ALTEZZA - d.y - 8)]
	if tavolo._dove.has(id):
		# Accanto alla carta guardata, a destra o a sinistra, alla sua altezza
		var r := tavolo.voli._rettangolo(id)
		var y := clampf(r.position.y + r.size.y / 2.0 - d.y / 2.0, 8.0, Tavolo.ALTEZZA - d.y - 8.0)
		posti.append(Vector2(minf(r.end.x + 12.0, Tavolo.LARGHEZZA - d.x - 8.0), y))
		posti.append(Vector2(maxf(r.position.x - d.x - 12.0, 8.0), y))
	return posti


## I rettangoli che lo zoom non deve coprire: le scelte valide disegnate, i giocatori da scegliere e la carta
## sotto il mouse (coperta, il mouse finirebbe sullo zoom).
func _ostacoli_dettaglio(id: int) -> Array:
	var ostacoli: Array = []
	for chiave in ["carte", "bersagli", "scelte"]:
		for x in tavolo.stato.selezione.get(chiave, []):
			if x is Dictionary:
				if String(x.get("rif", "")) == "giocatore" and tavolo.ritratti._centri_giocatore.has(int(x.get("id", -1))):
					var centro: Vector2 = tavolo.ritratti._centri_giocatore[int(x.get("id", -1))]
					ostacoli.append(Rect2(centro - Vector2(40, 63), Vector2(80, 104)))
					continue
				x = int(x.get("id", -1))
			var c := int(x)
			if tavolo.voli._disegnata(c):
				ostacoli.append(tavolo.voli._rettangolo(c))
			elif tavolo._righe_pila_dove.has(c):
				ostacoli.append(tavolo._righe_pila_dove[c])
	if tavolo._dove.has(id):
		ostacoli.append(tavolo.voli._rettangolo(id))
	# Lo zoom aperto dalla cronistoria grande o dal riquadro «ti ha preso di mira» va accanto, non sopra
	if tavolo.storia._cronistoria_grande != null:
		ostacoli.append(tavolo.storia._rettangolo_cronistoria())
	if tavolo.zone.aperta():
		ostacoli.append(ZoneTavolo.AREA)
	if tavolo.storia._riquadro_area.has_area():
		ostacoli.append(tavolo.storia._riquadro_area)
	return ostacoli


## Il primo posto che non copre nessun ostacolo; se non c'è, quello che ne copre meno (a parità, il primo).
static func posto_libero(posti: Array, ostacoli: Array, misura: Vector2) -> Vector2:
	var migliore: Vector2 = posti[0]
	var coperto_min := INF
	for p in posti:
		var area := Rect2(p, misura)
		var coperto := 0.0
		for o in ostacoli:
			coperto += area.intersection(o as Rect2).get_area()
		if coperto <= 0.0:
			return p
		if coperto < coperto_min:
			coperto_min = coperto
			migliore = p
	return migliore


## Lo stato della carta come lo mostra l'ingrandimento. Prova a 4 del 13/12/2026: l'effetto «Radiation» (Fallout)
## non ha testo stampato e lo zoom mostrava il riquadro vuoto: qui prende la regola in italiano e quanti
## segnalini radiazione ha il suo giocatore.
func _per_dettaglio(id: int) -> Dictionary:
	var s := tavolo.stato.stato_carta(id)
	if s.is_empty() or TestiTavolo.descrizione_effetto(s).get("tipo") != "radiazioni":
		return s
	var d := s.duplicate()
	var chi := TestiTavolo._numero(tavolo.stato.carta(id).get("Owner"), TestiTavolo._numero(tavolo.stato.carta(id).get("Controller"), -1))
	var quanti := TestiTavolo.conta_segnalini(tavolo.stato.giocatore(chi).get("Counters"), "RAD")
	d["Type"] = "Effetto"
	var di_chi := "I tuoi segnalini radiazione" if chi == tavolo.stato.io() and not tavolo.stato.miei.is_empty() \
			else "Segnalini radiazione di %s" % tavolo._nome_breve(chi)
	d["OracleText"] = TestiTavolo.REGOLA_RADIAZIONI + "\n\n%s: %d" % [di_chi, quanti]
	return d


## Ogni 100 ms: l'ingrandimento aperto dal mouse resta se il mouse è ancora sulla carta (ridisegnata o no),
## si aggiorna se la carta è cambiata (tappata, danno), si chiude se la carta non c'è più o il mouse è altrove.
func _controlla_dettaglio() -> void:
	if _dettaglio_id < 0 or not _dettaglio_da_mouse or Time.get_ticks_msec() < _dettaglio_controllo_ms:
		return
	_dettaglio_controllo_ms = Time.get_ticks_msec() + 100
	var s := _per_dettaglio(_dettaglio_id)
	if s.is_empty():
		_togli_dettaglio()
	elif _carta_sotto_il_mouse(_dettaglio_id):
		_dettaglio_fine_ms = 0
		if s.hash() != _dettaglio_impronta:
			_mostra_dettaglio(_dettaglio_id)
	elif _dettaglio_fine_ms == 0:
		_dettaglio_fine_ms = Time.get_ticks_msec() + ATTESA_FINE_DETTAGLIO_MS


## Il mouse ha lasciato la carta: l'ingrandimento si toglie poco dopo, se il mouse non è tornato su di lei.
func _nascondi_dettaglio() -> void:
	_dettaglio_fine_ms = Time.get_ticks_msec() + ATTESA_FINE_DETTAGLIO_MS


func _togli_dettaglio() -> void:
	for f in _dettaglio.get_children():
		f.queue_free()
	_dettaglio_id = -1
	_dettaglio_fine_ms = 0
