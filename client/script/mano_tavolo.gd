## La tua mano a ventaglio in basso, e la carta sotto il mouse che si alza.
class_name ManoTavolo
extends RefCounted

var tavolo: Tavolo

## Tavolo 3D: la tua mano a ventaglio come nel mockup, carte intere di 124×172 che escono dal bordo basso dello
## schermo, sovrapposte di 22 punti e girate attorno a un punto sotto la mano (da -11 a +11 gradi con sei carte).
## A sinistra, staccate, le carte che puoi giocare dall'esilio (mockup approvato il 23/12/2026): la scritta «Esilio 2»
## da sola non bastava a farle notare. Accese come le altre quando le puoi giocare adesso.
## Centrata sullo schermo come nel mockup, ma fra il tuo ritratto e la colonna di «Passa»: se il cartellino è largo
## (danni da più comandanti) la mano si sposta a destra, e con tante carte si stringe. Il ventaglio non va mai oltre
## ±11 gradi (come nel mockup). Passando sopra una carta, si alza e si ingrandisce (_ventaglio_al_mouse).
const MANO_3D := Vector2(124, 172)
static var MANO_3D_CENTRO_X: float:
	get:
		return Schermo.lato() + 720.0
const MANO_3D_Y := 760.0
## Dal tuo cartellino e dalla colonna di «Passa»: le carte ai lati, girate, sporgono in alto di quasi 40 punti
const MANO_3D_STACCO := 56.0
const MANO_3D_LARGA := 720.0  # oltre, le carte si sovrappongono di più (il mockup ne ha sei in 640 punti)
const MANO_3D_PASSO := 102.0  # mockup: carte di 124 sovrapposte di 22
const MANO_3D_FRA_GRUPPI := 24.0  # fra le carte dall'esilio e la mano, che non si coprono mai
const MANO_3D_SCRITTA := Vector2(170, 21)  # «Dall'esilio», chi le ha esiliate e la scadenza, a sinistra delle carte
const MANO_3D_SCRITTA_STACCO := 40.0  # le carte girate sporgono verso la scritta
const MANO_3D_PERNO := Vector2(MANO_3D.x / 2.0, MANO_3D.y * 1.2)  # il punto attorno a cui gira il ventaglio
const MANO_3D_ANGOLO := 4.4  # gradi fra una carta e la seguente
const MANO_3D_ANGOLO_MAX := 11.0
const MANO_3D_ALZATA := Vector2(0, -70)  # mockup: translateY(-70px) scale(1.3)
const MANO_3D_SCALA := 1.3
## Una carta scelta (da scartare, da rivelare...) esce dal ventaglio e ha la spunta: il solo bordo acceso, uguale o quasi a
## quello delle carte ancora da scegliere, non si capiva (parere del beta tester, 27/12/2026)
const MANO_3D_SCELTA := Vector2(0, -30)
const MANO_3D_STRISCIA := 36.0  # quanto si vede almeno di ogni carta, finché c'è posto fra il cartellino e «Passa»
const MANO_3D_SOTTO := 60.0  # la presa di una carta alzata arriva fin sotto il bordo dello schermo
var _mano_3d: Array = []  # le carte della mano disegnate: {"vista", "id", "pos", "rot", "indice"}
var _mano_alzata := -1  # la carta della mano sotto il mouse, alzata
var _mano_alzata_vista := 0  # instance id della carta alzata: dopo un ridisegno la carta nuova si alza subito

## Trascinare una carta (chiesto dal responsabile il 25/12/2026), con le misure dei tavoli dipinti cliccabili che ha
## approvato: sotto i 9 punti è un clic; la carta sta centrata sotto il mouse e si inclina verso dove va; lasciata sopra
## la riga si gioca, come un clic; sotto la riga, sulla mano, torna al suo posto e non succede niente.
const TRASCINA_DA := 9.0
const TRASCINA_RIGA_Y := 705.0
const COMANDO_INTORNO := 24.0  # lasciato qui attorno al suo posto, il comandante ci torna
const TRASCINA_SCALA := 1.02
const TRASCINA_GRADI := 9.0
const TRASCINA_GRADI_PER_VELOCITA := 0.01  # gradi per punto al secondo
## Lasciata sul tavolo, la carta aspetta lì che Forge la prenda; se Forge non lo fa entro questo tempo torna in mano
const LASCIATA_MS := 2500
var _premuta := -1  # la carta su cui il pulsante del mouse è giù
var _premuta_dove := Vector2.ZERO
var _trascinata := false  # la carta premuta si sta muovendo con il mouse
var _tira_mouse := Vector2.ZERO  # dov'è il mouse, dall'ultimo evento
var _tira_prima := Vector2.ZERO  # il mouse al fotogramma prima, per l'inclinazione
var _tira_scarto := Vector2.ZERO  # dal mouse al centro della carta: all'inizio è dove l'hai presa, poi va a zero
var _tira_scala := 1.0
var _tira_gradi := 0.0
var _tira_copia: Control  # il comandante sta sul piano inclinato: a seguire il mouse è una copia, sopra il tavolo
## Carta lasciata sul tavolo -> {"centro", "fino", "copia"}: aspetta la risposta di Forge. Si vede la copia, sul livello degli
## effetti, perché fra quando Forge la toglie dalla mano e quando compare nella pila o in campo la carta vera non c'è
var _lasciate: Dictionary = {}


func _init(t: Tavolo) -> void:
	tavolo = t


func _mano_ventaglio(io: int, sinistra: float) -> void:
	var fuori := tavolo.stato.giocabili_dall_esilio()
	var carte := fuori + tavolo.stato.zona(io, "Hand")
	var n := carte.size()
	if n == 0:
		return
	var destra := AzioniTavolo.PASSA_3D.position.x - MANO_3D_STACCO
	var massimo := maxf(MANO_3D_LARGA, MANO_3D.x + MANO_3D_STRISCIA * (n - 1))
	var largo := minf(destra - sinistra, massimo)
	var passo := MANO_3D_PASSO if n < 2 else minf(MANO_3D_PASSO, (largo - MANO_3D.x) / (n - 1))
	var salto := 0.0  # quanto si spostano in più le carte della mano, dopo quelle dall'esilio
	if not fuori.is_empty():
		sinistra += MANO_3D_SCRITTA.x + MANO_3D_SCRITTA_STACCO - MANO_3D_STACCO
		largo = minf(destra - sinistra, massimo)
		passo = MANO_3D_PASSO if n < 2 else minf(MANO_3D_PASSO, (largo - MANO_3D.x) / (n - 1))
		if fuori.size() < n:
			passo = MANO_3D_PASSO if n < 3 else minf(MANO_3D_PASSO, (largo - 2.0 * MANO_3D.x - MANO_3D_FRA_GRUPPI) / (n - 2))
			salto = MANO_3D.x + MANO_3D_FRA_GRUPPI - passo
	var angolo := MANO_3D_ANGOLO if n < 2 else minf(MANO_3D_ANGOLO, 2.0 * MANO_3D_ANGOLO_MAX / (n - 1))
	var totale := passo * (n - 1) + salto + MANO_3D.x
	var x0 := clampf(MANO_3D_CENTRO_X, sinistra + totale / 2.0, maxf(sinistra + totale / 2.0, destra - totale / 2.0)) \
			- totale / 2.0
	for i in n:
		var c: int = carte[i]
		var k := i - (n - 1) / 2.0
		# Le carte ai lati scendono un poco, di più quanto più sono girate (mockup: 3, 11 e 26 punti a 2, 6,5 e 11 gradi)
		var dove := Vector2(x0 + i * passo + (salto if i >= fuori.size() else 0.0), MANO_3D_Y + 2.0 + 0.2 * k * angolo * k * angolo)
		if tavolo.stato.in_selezione("scelte", c):
			dove += MANO_3D_SCELTA
		if fuori_posto(c):
			# La carta alzata resta alzata (_ventaglio_al_mouse la rimette su subito): nessun movimento dal posto di prima.
			# Lo stesso per quella che trascini (_rimetti)
			tavolo._attuale.erase(c)
		tavolo.campo._metti_carta(c, dove, MANO_3D, true, k * angolo, MANO_3D_PERNO)
		var vista: Control = tavolo._viste.get(c)
		if vista == null:
			continue
		_mano_3d.append({"vista": vista, "id": c, "pos": dove, "rot": vista.rotation, "indice": vista.get_index()})
	if not fuori.is_empty():
		var scadenza := TestiTavolo.testo_scadenza(fuori.map(func(c: int) -> String: return tavolo.stato.dall_esilio[c]))
		_scritta_esilio("Dall'esilio", Stile.TESTO_M, Stile.GIOCABILE, Vector2(x0, MANO_3D_Y + 58.0))
		var y := MANO_3D_Y + 58.0
		for riga: String in [TestiTavolo.fonti_esilio(fuori.map(tavolo.stato.esiliata_da)), scadenza]:
			if riga != "":
				y += MANO_3D_SCRITTA.y
				_scritta_esilio(riga, Stile.TESTO_S, Stile.TAVOLO_TESTO, Vector2(x0, y))


## Una riga che finisce poco prima delle carte dall'esilio, girate dal ventaglio.
func _scritta_esilio(testo: String, taglia: int, colore: Color, carte: Vector2) -> void:
	var l := tavolo._testo(testo, taglia, colore)
	l.name = "scritta_esilio"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.position = carte - Vector2(MANO_3D_SCRITTA.x + MANO_3D_SCRITTA_STACCO, 0)
	CartaVista._adatta(l, testo, MANO_3D_SCRITTA.x, taglia, Stile.TESTO_XS)
	l.size = MANO_3D_SCRITTA
	tavolo._livello.add_child(l)


## Ogni fotogramma, col tavolo 3D: la carta della mano sotto il mouse si alza, si raddrizza e si ingrandisce (come
## nel mockup) e il suo ingrandimento grande compare; le altre tornano al loro posto. Quale sia lo dice il ventaglio a
## riposo, non quello che si vede: la carta alzata copre le vicine, e guardando lei scorrendo una mano di 29 carte se ne
## alzavano 6. Più in alto del ventaglio resta su la carta alzata, finché il mouse le sta sopra.
func _ventaglio_al_mouse() -> void:
	if _trascinata:
		return
	if _mano_3d.is_empty():
		_mano_alzata = -1
		return
	var mouse := tavolo.get_viewport().get_mouse_position()
	var sopra := _a_riposo_sotto(mouse)
	if sopra < 0:
		for e in _mano_3d:
			if int(e["id"]) == _mano_alzata and is_instance_valid(e["vista"]) and ZoomTavolo.contiene_punto(e["vista"], mouse):
				sopra = _mano_alzata
	if sopra != _mano_alzata:
		for e in _mano_3d:
			if int(e["id"]) == _mano_alzata:
				_abbassa_carta(e)
		_mano_alzata = sopra
		_mano_alzata_vista = 0
	if sopra < 0:
		return
	for e in _mano_3d:
		var v: Variant = e["vista"]
		if int(e["id"]) == sopra and is_instance_valid(v) and (v as Control).get_instance_id() != _mano_alzata_vista:
			# Appena passato sopra: si alza piano. Dopo un ridisegno la carta nuova è già alzata.
			_alza_carta(e, _mano_alzata_vista == 0)
			_mano_alzata_vista = (v as Control).get_instance_id()
	if tavolo.zoom._dettaglio_id != sopra:
		tavolo.zoom._mostra_dettaglio(sopra)


## La carta che sta in quel punto quando nessuna è alzata, -1 se non c'è. Le ultime coprono le prime.
func _a_riposo_sotto(punto: Vector2) -> int:
	for i in range(_mano_3d.size() - 1, -1, -1):
		var e: Dictionary = _mano_3d[i]
		if _lasciate.has(int(e["id"])) or not is_instance_valid(e["vista"]):
			continue
		var locale := (punto - Vector2(e["pos"]) - MANO_3D_PERNO).rotated(-float(e["rot"])) + MANO_3D_PERNO
		if Rect2(Vector2.ZERO, MANO_3D + Vector2(0, MANO_3D_SOTTO)).has_point(locale):
			return int(e["id"])
	return -1


func _alza_carta(e: Dictionary, piano: bool) -> void:
	var vista: Control = e["vista"]
	vista.get_parent().move_child(vista, -1)
	# Alzandosi lascia scoperto il fondo dello schermo: lì il clic prendeva la carta dietro
	if not vista.has_node("Presa"):
		var presa := Control.new()
		presa.name = "Presa"
		presa.position = Vector2(0, MANO_3D.y)
		presa.size = Vector2(MANO_3D.x, MANO_3D_SOTTO)
		presa.mouse_filter = Control.MOUSE_FILTER_PASS
		presa.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		vista.add_child(presa)
	var arrivo := {"position": Vector2(e["pos"]) + MANO_3D_ALZATA, "rotation": 0.0,
			"scale": Vector2.ONE * MANO_3D_SCALA}
	if not piano or Movimenti.spente():
		for k in arrivo:
			vista.set(k, arrivo[k])
		return
	CampoTavolo._ferma_moto(vista)
	var t := vista.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	vista.set_meta("moto", t)
	for k in arrivo:
		t.tween_property(vista, k, arrivo[k], Movimenti.durata(Stile.RAPIDO))


func _abbassa_carta(e: Dictionary) -> void:
	var vista: Variant = e["vista"]
	if not is_instance_valid(vista):
		return
	var v := vista as Control
	if v.has_node("Presa"):
		var presa := v.get_node("Presa")
		v.remove_child(presa)
		presa.queue_free()
	v.get_parent().move_child(v, int(e["indice"]))
	var arrivo := {"position": Vector2(e["pos"]), "rotation": float(e["rot"]), "scale": Vector2.ONE}
	if Movimenti.spente():
		for k in arrivo:
			v.set(k, arrivo[k])
		return
	CampoTavolo._ferma_moto(v)
	var t := v.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	v.set_meta("moto", t)
	for k in arrivo:
		t.tween_property(v, k, arrivo[k], Movimenti.durata(Stile.RAPIDO))


# ---------------------------------------------------------------- trascinare

## Si sceglie soltanto fra le carte della tua mano, e vanno bene tutte (scartare a fine turno): non c'è niente da
## distinguere, e trenta contorni rosa nascondevano quelle già scelte.
func tutta_da_scegliere() -> bool:
	if not tavolo.stato.scelta_sul_tavolo() or not tavolo.stato.selezione.get("bersagli", []).is_empty():
		return false
	var mano := tavolo.stato.zona(tavolo.stato.io(), "Hand")
	return mano.all(func(c: int) -> bool: return tavolo.stato.in_selezione("carte", c) or tavolo.stato.in_selezione("scelte", c)) \
			and solo_dalla_mano()


## Le carte fra cui scegliere stanno tutte nella tua mano.
func solo_dalla_mano() -> bool:
	var carte: Array = tavolo.stato.selezione.get("carte", [])
	return not carte.is_empty() and tavolo.stato.selezione.get("bersagli", []).is_empty() \
			and carte.all(func(c: Variant) -> bool: return int(c) in tavolo.stato.zona(tavolo.stato.io(), "Hand"))


## La carta non sta al suo posto nel ventaglio: alzata, trascinata o lasciata sul tavolo. Si rifà a ogni ridisegno.
func fuori_posto(id: int) -> bool:
	return id == _mano_alzata or (_trascinata and id == _premuta) or _lasciate.has(id)


func trascina() -> bool:
	return _trascinata


## Il pulsante sinistro scende su una carta della mano: se il mouse si muove si trascina, altrimenti è un clic e vale
## quando il pulsante torna su (_mouse).
func _premi_carta(evento: InputEvent, id: int) -> void:
	if evento is InputEventMouseButton and evento.pressed and evento.button_index == MOUSE_BUTTON_LEFT and not _lasciate.has(id):
		_premuta = id
		_premuta_dove = _tira_mouse


## Tutti i movimenti e i clic del mouse passano prima di qui (Tavolo._input), non dalla carta: un ridisegno a metà la rifà, e
## la carta nuova non saprebbe di essere stata premuta. Dice sì se il movimento è della carta trascinata: al tavolo sotto
## non deve arrivare, se no ogni carta sfiorata ridipinge il piano, il lavoro più pesante sui PC deboli.
func _mouse(evento: InputEventMouse) -> bool:
	_tira_mouse = evento.position
	if _premuta < 0:
		return false
	if evento is InputEventMouseMotion:
		if not evento.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_annulla()  # il pulsante è tornato su fuori dalla finestra
			return false
		if not _trascinata and evento.position.distance_to(_premuta_dove) >= TRASCINA_DA:
			_comincia()
		return _trascinata
	var b := evento as InputEventMouseButton
	if b.button_index == MOUSE_BUTTON_RIGHT and b.pressed and _trascinata:
		_annulla()
		return true
	if b.button_index == MOUSE_BUTTON_LEFT and not b.pressed:
		_lascia()
	# Il pulsante che torna su arriva anche alla carta: Godot deve sapere che non è più premuta
	return false


## Il mouse è su una carta che si può prendere, della mano o il tuo comandante nella sua zona?
func sotto_il_mouse(punto: Vector2) -> bool:
	var sotto := tavolo.get_viewport().gui_get_hovered_control()
	if sotto != null and _mano_3d.any(func(e: Dictionary) -> bool: return is_instance_valid(e["vista"]) and e["vista"] in [sotto, sotto.get_parent()]):
		return true
	return tavolo.stato.io() >= 0 and tavolo.stato.zona(tavolo.stato.io(), "Command").any(func(id: int) -> bool:
		return not _voce(id).is_empty() and _posto_comando(id).has_point(punto))


## La carta che si può prendere con il mouse: una del ventaglio, o il tuo comandante nella sua zona («comando»).
func _voce(id: int) -> Dictionary:
	for e in _mano_3d:
		if int(e["id"]) == id and is_instance_valid(e["vista"]):
			return e
	if al_comando(id) and is_instance_valid(tavolo._viste.get(id)) and tavolo._piano.contiene(tavolo._viste[id]):
		return {"vista": tavolo._viste[id], "id": id, "comando": true}
	return {}


func al_comando(id: int) -> bool:
	return tavolo.stato.io() >= 0 and id in tavolo.stato.zona(tavolo.stato.io(), "Command")


## Una carta intera della misura della mano, sopra il tavolo, con il centro in «centro».
func _fai_copia(id: int, centro: Vector2, scala: float) -> Control:
	var copia := CartaVista.intera(tavolo.stato.stato_carta(id), MANO_3D)
	copia.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copia.pivot_offset = MANO_3D / 2.0
	copia.position = centro - MANO_3D / 2.0
	copia.scale = Vector2.ONE * scala
	tavolo._effetti.add_child(copia)
	return copia


## La carta vera non si vede finché si vede la sua copia. Se sta sul piano, chi chiama lo fa ridipingere.
func _nascondi(e: Dictionary, nascosta: bool) -> void:
	var v: Control = e["vista"]
	v.modulate.a = 0.0 if nascosta else 1.0


## Dove si vede il comandante nella sua zona, sullo schermo.
func _posto_comando(id: int) -> Rect2:
	return Rect2(tavolo._dove[id]["pos"], tavolo._dove[id]["misura"])


func _comincia() -> void:
	var e := _voce(_premuta)
	if e.is_empty():
		_premuta = -1
		return
	var v: Control = e["vista"]
	# Un'altra carta può essersi alzata intanto: torna giù
	if _mano_alzata >= 0 and _mano_alzata != _premuta and not _voce(_mano_alzata).is_empty():
		_abbassa_carta(_voce(_mano_alzata))
	_mano_alzata = -1
	_mano_alzata_vista = 0
	CampoTavolo._ferma_moto(v)
	_trascinata = true
	tavolo.zoom._togli_dettaglio()
	_tira_prima = _premuta_dove
	if e.has("comando"):
		var posto := _posto_comando(_premuta)
		_tira_scarto = posto.get_center() - _premuta_dove
		_tira_scala = posto.size.x / MANO_3D.x
		_tira_gradi = 0.0
		_tira_copia = _fai_copia(_premuta, posto.get_center(), _tira_scala)
		_nascondi(e, true)
		tavolo._piano.riposa()
		return
	_cambia_perno(v, v.size / 2.0)
	_tira_scarto = v.position + v.size / 2.0 - _premuta_dove
	_tira_scala = v.scale.x
	_tira_gradi = v.rotation_degrees


## Ogni fotogramma: la carta sta sotto il mouse, senza ritardo. Solo il punto da cui l'hai presa, la misura e
## l'inclinazione arrivano piano.
func _segui(delta: float) -> void:
	var ora := Time.get_ticks_msec()
	for id in _lasciate.keys():
		if ora >= int(_lasciate[id]["fino"]):
			_torna(id)
	if not _trascinata:
		return
	var resta := 0.0 if Movimenti.spente() else exp(-18.0 * delta)
	_tira_scarto = Vector2.ZERO if _tira_scarto.length() < 0.5 else _tira_scarto * resta
	_tira_scala = lerpf(TRASCINA_SCALA, _tira_scala, resta)
	var velocita := (_tira_mouse.x - _tira_prima.x) / maxf(delta, 0.001)
	_tira_prima = _tira_mouse
	var gradi := 0.0 if Movimenti.spente() else clampf(velocita * TRASCINA_GRADI_PER_VELOCITA, -TRASCINA_GRADI, TRASCINA_GRADI)
	_tira_gradi = lerpf(gradi, _tira_gradi, resta)
	if absf(_tira_gradi) < 0.05:
		_tira_gradi = 0.0
	if absf(_tira_scala - TRASCINA_SCALA) < 0.002:
		_tira_scala = TRASCINA_SCALA
	_metti_sotto_il_mouse()


func _metti_sotto_il_mouse() -> void:
	var v: Control = _tira_copia if _tira_copia != null else _voce(_premuta)["vista"]
	v.pivot_offset = v.size / 2.0
	v.position = _tira_mouse + _tira_scarto - v.size / 2.0
	v.scale = Vector2.ONE * _tira_scala
	v.rotation_degrees = _tira_gradi
	v.z_index = 1  # sopra tutto il tavolo


## Dopo un ridisegno le carte sono nuove o rimesse nel ventaglio: quella che trascini torna sotto il mouse.
## Se la carta non è più in mano (Forge l'ha presa, o l'hai scartata) o si apre una domanda, si smette.
func _rimetti() -> void:
	if _premuta >= 0 and (_voce(_premuta).is_empty() or not tavolo.stato.richiesta.is_empty()):
		_annulla()
	if _trascinata:
		if _tira_copia != null:
			_nascondi(_voce(_premuta), true)
		_metti_sotto_il_mouse()
	for id in _lasciate.keys():
		var e := _voce(id)
		if not tavolo.stato.richiesta.is_empty():
			_torna(id)
		elif not e.is_empty():
			_nascondi(e, true)
		elif tavolo.voli._disegnata(id) or tavolo.voli._nelle_zone.has(id):
			_togli_lasciata(id)  # è arrivata nella pila, in campo o altrove: da qui la muove voli_tavolo.gd


func _togli_lasciata(id: int) -> void:
	if _lasciate.has(id):
		(_lasciate[id]["copia"] as Control).queue_free()
		_lasciate.erase(id)


## Il pulsante torna su: un clic, una carta giocata o una carta rimessa in mano.
func _lascia() -> void:
	var id := _premuta
	if not _trascinata:
		_premuta = -1
		if not _voce(id).is_empty():
			tavolo._clic_carta(id)
		return
	if _tira_mouse.y > TRASCINA_RIGA_Y or (_tira_copia != null and _posto_comando(id).grow(COMANDO_INTORNO).has_point(_tira_mouse)):
		_annulla()
		return
	if not _si_gioca():
		# Forge aspetta altro (una carta da scartare, il mana, un avversario): la richiesta lampeggia, come per un clic sbagliato
		_annulla()
		tavolo._lampeggio_fino = Time.get_ticks_msec() + 600
		tavolo._da_ridisegnare = true
		return
	_premuta = -1
	_trascinata = false
	_togli_tirata()
	var copia := _fai_copia(id, _tira_mouse, TRASCINA_SCALA)
	_lasciate[id] = {"centro": _tira_mouse, "fino": Time.get_ticks_msec() + LASCIATA_MS, "copia": copia}
	_nascondi(_voce(id), true)
	tavolo._clic_carta(id)


## Posare una carta sul tavolo vuol dire giocarla, e se si può lo decide Forge. Non vuol dire scartarla o sceglierla: lì vale il clic.
func _si_gioca() -> bool:
	var s := tavolo.stato
	return s.tocca_a_me() and s.richiesta.is_empty() and not s.scelta_sul_tavolo() and not s.prompt.has("pagamento")


func _togli_tirata() -> void:
	if _tira_copia != null:
		_tira_copia.queue_free()
		_tira_copia = null


## La carta che trascini torna in mano (o il comandante nella sua zona) e a Forge non si dice niente.
func _annulla() -> void:
	var id := _premuta
	var era := _trascinata
	_premuta = -1
	_trascinata = false
	if era:
		_torna(id)


func _torna(id: int) -> void:
	var da: Dictionary = _lasciate.get(id, {})
	_togli_lasciata(id)
	var centro: Variant = da.get("centro")
	if _tira_copia != null:
		centro = _tira_copia.position + MANO_3D / 2.0
	_togli_tirata()
	var e := _voce(id)
	if e.is_empty():
		return
	if e.has("comando"):
		_rientra_al_comando(e, centro)
		return
	var v: Control = e["vista"]
	if not da.is_empty():
		# Riparte da dove si vedeva la copia
		v.pivot_offset = v.size / 2.0
		v.position = Vector2(da["centro"]) - v.size / 2.0
		v.rotation = 0.0
		v.scale = Vector2.ONE * TRASCINA_SCALA
	v.modulate.a = 1.0
	v.z_index = 0
	_cambia_perno(v, MANO_3D_PERNO)
	_abbassa_carta(e)


## Il comandante rientra: la copia si rimpicciolisce fino alla sua cornice, poi ricompare la carta vera.
func _rientra_al_comando(e: Dictionary, centro: Variant) -> void:
	var id := int(e["id"])
	var mostra := func() -> void:
		var v: Dictionary = _voce(id)
		if not v.is_empty() and not fuori_posto(id):
			_nascondi(v, false)
			tavolo._piano.sveglia(0)
	if centro == null or Movimenti.spente():
		mostra.call()
		return
	var posto := _posto_comando(id)
	var copia := _fai_copia(id, centro, TRASCINA_SCALA)
	var t := copia.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(copia, "position", posto.get_center() - MANO_3D / 2.0, Movimenti.durata(Stile.RAPIDO))
	t.tween_property(copia, "scale", Vector2.ONE * (posto.size.x / MANO_3D.x), Movimenti.durata(Stile.RAPIDO))
	t.chain().tween_callback(mostra)
	t.tween_callback(copia.queue_free)


## Forge ha detto no, o ti chiede di nuovo che cosa fare («tocca»): le carte lasciate sul tavolo che sono ancora in mano ci
## tornano subito. Per una carta che non si può giocare Forge non dice niente, la rimette in mano e richiede.
func _rifiutate() -> void:
	for id in _lasciate.keys():
		if id in tavolo.stato.zona(tavolo.stato.io(), "Hand") or al_comando(id) or id in tavolo.stato.giocabili_dall_esilio():
			_torna(id)


## Cambia il punto attorno a cui la carta gira e si ingrandisce, senza che si muova da dove si vede.
static func _cambia_perno(v: Control, perno: Vector2) -> void:
	var scarto := v.pivot_offset - perno
	v.position += scarto - (scarto * v.scale).rotated(v.rotation)
	v.pivot_offset = perno
