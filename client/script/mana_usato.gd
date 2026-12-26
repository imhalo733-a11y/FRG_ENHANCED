## Il mana usato si vede (chiesto dal responsabile il 26/12/2026): dalla terra che si tappa si alza la materia del suo colore e
## va alla carta che si sta lanciando. Bianco stelline di luce, blu gocce, nero fumo, rosso braci, verde foglie, incolore
## schegge. Il colore è quello del mana prodotto, non della terra: una terra doppia mostra quello usato.
##
## Nasce dagli eventi del ponte: la carta tappata, il mana che dà, la carta che va sulla pila. Non dalla richiesta di
## pagamento, che con la priorità automatica non arriva. Uguale per tutti i giocatori, non ferma mai il gioco.
## Una magia si risolve in un attimo: la materia segue la carta dalla pila al suo posto in campo.
class_name ManaUsato
extends Control

## Secondi a velocità normale (Movimenti.durata() li adatta)
const VIAGGIO := 0.72
const RITARDO := 0.24  # i pezzi di una terra non partono tutti insieme
const FILA := 0.06  # fra una terra e la seguente
const LUCE := 0.35  # il bordo della terra che si accende
const ARRIVO := 0.4  # il bordo della carta raggiunta che si spegne
const DURATA := RITARDO + VIAGGIO * 1.15 + ARRIVO
const PEZZI := {"W": 11, "U": 11, "B": 10, "R": 15, "G": 10, "C": 10}
## Tante terre insieme: ognuna ne manda meno, così in tutto restano circa questi
const PEZZI_IN_TUTTO := 80
const PEZZI_MINIMI := 4
const FASCIA := 14.0  # larghezza della luce attorno alla carta, in punti del piano

var tavolo: Tavolo
var _tappata := -1  # l'ultima carta tappata: il mana che arriva subito dopo è il suo
## {terra, colore, t, forma (il posto della terra, sul piano), giro, magia (la carta lanciata, -1 se non c'è), a (dov'è), pezzi, seme}
var _usati: Array = []
var _luci := {}  # [forma, giro] -> la fascia di luce attorno a quella carta, già calcolata


func _init(t: Tavolo) -> void:
	tavolo = t
	name = "ManaUsato"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	set_process(false)


## Gli eventi di un aggiornamento, prima che il tavolo si ridisegni.
func ricevi(dati: Dictionary) -> void:
	if Movimenti.spente():
		return
	for e in dati.get("eventi", []):
		var carta: Variant = e.get("card")
		var id := int(carta.get("id", -1)) if carta is Dictionary else -1
		match String(e.get("tipo", "")):
			"GameEventCardTapped":
				_tappata = id if e.get("tapped") == true else -1
			"GameEventManaPool":
				if _tappata >= 0 and String(e.get("mode", "")) == "Added":
					_parti(_tappata, e.get("colors"))
				_tappata = -1
			"GameEventZone":
				if id >= 0 and String(e.get("zoneType", "")) == "Stack" and String(e.get("mode", "")) == "Added":
					for u in _usati:
						if u["magia"] < 0:
							u["magia"] = id


func svuota() -> void:
	_luci.clear()
	_usati.clear()
	_tappata = -1
	set_process(false)
	queue_redraw()


func _parti(terra: int, colori: Variant) -> void:
	var nome := str(colori[0]) if colori is Array and not colori.is_empty() else "COLORLESS"
	var colore: String = Mana.DI_FORGE.get(nome, "C")
	var t := 0.0
	for u in _usati:
		t = minf(t, float(u["t"]) - FILA)
	# Pagando a mano la carta è già sul tavolo della pila mentre si toccano le terre
	var magia := TestiTavolo._numero(tavolo.stato.prompt.get("carta"), -1) if tavolo.stato.prompt.has("pagamento") else -1
	_usati.append({"terra": terra, "colore": colore, "t": t, "forma": Rect2(), "giro": 0.0, "magia": magia, "a": Vector2.INF, "pezzi": 0,
			"seme": terra * 37})
	_guarda_terra(_usati[-1])
	for u in _usati:
		if u["t"] <= 0.0:
			u["pezzi"] = clampi(PEZZI_IN_TUTTO / _usati.size(), PEZZI_MINIMI, int(PEZZI[u["colore"]]))
	tavolo.voli._conta("mana")
	set_process(true)


## Dov'è la terra. Se non c'è più (un Tesoro sacrificato) vale l'ultimo posto in cui si è vista.
func _guarda_terra(u: Dictionary) -> void:
	var carta := tavolo._colpi._carta_vera(u["terra"])
	if carta != null:
		var riposo := Colpi._riposo(carta)
		u["forma"] = Rect2(riposo[0], carta.size)
		u["giro"] = float(riposo[1])


func _process(delta: float) -> void:
	var passo := minf(delta, Colpi.PASSO_MASSIMO) / maxf(0.01, Movimenti.durata(1.0))
	for u in _usati:
		u["t"] += passo
		if u["t"] < LUCE:
			_guarda_terra(u)
		if u["magia"] >= 0:
			u["a"] = _dov_e(u["magia"], u["a"])
	_usati = _usati.filter(func(u: Dictionary) -> bool: return u["t"] < DURATA)
	if _usati.is_empty():
		_luci.clear()
		set_process(false)
	queue_redraw()


## Il centro sullo schermo della carta lanciata: in volo verso il campo, nella pila o già al suo posto.
func _dov_e(c: int, prima: Vector2) -> Vector2:
	var e: Variant = tavolo._entrate._entrate.get(c)
	if e != null and not e["caduta"]:
		var copia: Control = e["carta"]
		return copia.position + copia.size / 2.0 if copia.visible else prima
	if tavolo._righe_pila_dove.has(c):
		var riga: Rect2 = tavolo._righe_pila_dove[c]
		return riga.position + Vector2(7.0 + Tavolo.MINI.x / 2.0, riga.size.y / 2.0)
	var carta := tavolo._colpi._carta_vera(c)
	return Piano3D.sullo_schermo(Colpi._ingombro(carta).get_center()) if carta != null else prima


func _draw() -> void:
	draw_set_transform(tavolo._piano.scossa())
	for u in _usati:
		if u["t"] > 0.0 and (u["forma"] as Rect2).size != Vector2.ZERO:
			_luce(u["forma"], u["giro"], Mana.MATERIA[u["colore"]], 0.55 * minf(1.0, u["t"] / 0.06) * pow(1.0 - clampf(u["t"] / LUCE, 0.0, 1.0), 1.5))
	_accendi_arrivate()
	for u in _usati:
		if u["t"] > 0.0 and (u["forma"] as Rect2).size != Vector2.ZERO:
			if u.get("pronti_per") != [u["forma"], u["giro"], u["pezzi"]]:
				_prepara(u)
			for n in (u["pronti"] as Array).size():
				_pezzo(u, n)


## La luce attorno a una carta. La forma si calcola una volta sola e poi si ridipinge del colore che serve.
func _luce(forma: Rect2, giro: float, colore: Color, quanta: float) -> void:
	if quanta <= 0.01:
		return
	var quale := [forma, giro]
	if not _luci.has(quale):
		var dentro := Urti.contorno(forma, giro, 0.0)
		var n := dentro.size()
		var colori := PackedColorArray()
		colori.resize(n * 2)
		var triangoli := PackedInt32Array()
		for i in n:
			colori[i] = Stile.BIANCO
			colori[n + i] = Color(Stile.BIANCO, 0.0)
			if i < n - 1:
				triangoli.append_array([i, i + 1, n + i, i + 1, n + i + 1, n + i])
		var pezzi := []
		pezzi.resize(Mesh.ARRAY_MAX)
		pezzi[Mesh.ARRAY_VERTEX] = dentro + Urti.contorno(forma, giro, FASCIA)
		pezzi[Mesh.ARRAY_COLOR] = colori
		pezzi[Mesh.ARRAY_INDEX] = triangoli
		var fascia := ArrayMesh.new()
		fascia.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pezzi)
		_luci[quale] = fascia
	draw_mesh(_luci[quale], null, Transform2D.IDENTITY, Color(colore, quanta))


## Il bordo della carta raggiunta si accende dei colori che le arrivano, mescolati. Solo attorno: l'illustrazione resta scoperta.
func _accendi_arrivate() -> void:
	var arrivi := {}  # carta -> [somma dei colori, somma delle forze, la forza più grande]
	for u in _usati:
		var da := RITARDO * 0.5 + VIAGGIO * 0.85
		var forza := smoothstep(da, da + 0.15, u["t"]) * (1.0 - smoothstep(DURATA - ARRIVO, DURATA, u["t"]))
		if forza <= 0.0 or u["magia"] < 0 or not tavolo._entrate._in_campo(u["magia"]) or u["magia"] in tavolo.voli._in_volo:
			continue
		var prima: Array = arrivi.get(u["magia"], [Color.TRANSPARENT, 0.0, 0.0])
		arrivi[u["magia"]] = [prima[0] + Mana.MATERIA[u["colore"]] * forza, prima[1] + forza, maxf(prima[2], forza)]
	for c in arrivi:
		var carta: Control = tavolo._viste[c]
		var riposo := Colpi._riposo(carta)
		_luce(Rect2(riposo[0], carta.size), riposo[1], arrivi[c][0] / arrivi[c][1], arrivi[c][2] * 0.55)


## Ciò che di ogni pezzo non cambia mentre vola, calcolato una volta sola: su un PC debole rifarlo a ogni fotogramma pesa.
## [quando parte, quanto dura, da dove, verso dove si alza, quanto curva di lato, quanto è grande, il suo numero a caso]
func _prepara(u: Dictionary) -> void:
	var forma: Rect2 = u["forma"]
	var centro := Piano3D.sullo_schermo(forma.get_center())
	var scala := Piano3D.scala_in(forma.get_center())
	var pronti: Array = []
	for n in int(u["pezzi"]):
		var caso := int(u["seme"]) + n * 3
		var da := Piano3D.sullo_schermo(forma.get_center() + Urti.sul_bordo(forma.size, Urti.caso(caso, 1.0)).rotated(u["giro"]))
		var su := da + (da - centro) * 0.6 - Vector2(0, lerpf(30.0, 75.0, Urti.caso(caso, 5.0)))
		pronti.append([RITARDO * Urti.caso(caso, 2.0), VIAGGIO * lerpf(0.85, 1.15, Urti.caso(caso, 3.0)), da, su,
				lerpf(-55.0, 55.0, Urti.caso(caso, 4.0)), scala * lerpf(0.8, 1.25, Urti.caso(caso, 6.0)), caso])
	u["pronti"] = pronti
	u["pronti_per"] = [forma, u["giro"], u["pezzi"]]


## Dov'è un pezzo al tempo «w», da 0 a 1. Prima si alza piano, che si veda che cos'è, poi corre alla carta.
static func _strada(da: Vector2, su: Vector2, giu: Vector2, a: Vector2, w: float) -> Vector2:
	return da.bezier_interpolate(su, giu, a, lerpf(w, w * w, 0.55))


## Un pezzo di materia: si stacca dal bordo della terra, si alza e va alla carta con una curva sua.
func _pezzo(u: Dictionary, n: int) -> void:
	var p: Array = u["pronti"][n]
	var v: float = (u["t"] - p[0]) / p[1]
	if v <= 0.0 or v >= 1.0:
		return
	var da: Vector2 = p[2]
	var su: Vector2 = p[3]
	var caso: int = p[6]
	# Nessuna carta da raggiungere (mana preso e non ancora speso): sale e svanisce lì sopra
	var a: Vector2 = u["a"] if u["a"] != Vector2.INF else da - Vector2(0, 80)
	var giu := su.lerp(a, 0.5) + (a - da).normalized().orthogonal() * float(p[4])
	var qui := _strada(da, su, giu, a, v)
	var alfa := smoothstep(0.0, 0.1, v) * (1.0 - smoothstep(0.88, 1.0, v))
	# Arrivando si rimpicciolisce: entra nella carta
	var grande: float = p[5] * lerpf(1.0, 0.55, smoothstep(0.65, 1.0, v))
	match String(u["colore"]):
		"W":
			_stellina(qui, grande * (6.5 + 2.5 * sin(v * 18.0 + caso)), alfa)
		"U":
			_goccia(qui, (qui - _strada(da, su, giu, a, maxf(0.0, v - 0.03))).normalized(), grande * 3.4, alfa)
		"B":
			for k in 3:
				_fumo(_strada(da, su, giu, a, maxf(0.0, v - 0.05 * k)), grande * (10.0 + 3.0 * k), alfa * (1.0 - 0.28 * k))
		"R":
			_brace(qui + Vector2(sin(v * 14.0 + caso) * 3.0, 0), _strada(da, su, giu, a, maxf(0.0, v - 0.05)), grande * 2.3, v, alfa)
		"G":
			_foglia(qui, caso + v * (6.0 if n % 2 == 0 else -6.0), cos(v * 10.0 + caso), grande * 8.0, Urti.caso(caso, 8.0), alfa)
		_:
			_scheggia(qui, caso + v * 5.0, grande * 5.5, alfa)


func _macchia(p: Vector2, r: float, colore: Color) -> void:
	draw_texture_rect(Urti.sfumata(), Rect2(p - Vector2.ONE * r, Vector2.ONE * r * 2.0), false, colore)


func _stellina(p: Vector2, r: float, alfa: float) -> void:
	_macchia(p, r * 1.7, Color(Mana.MATERIA["W"], alfa * 0.5))
	var chiara := Color(Mana.MATERIA["W"].lerp(Stile.BIANCO, 0.6), alfa)
	for asse: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
		var largo := asse.orthogonal() * r * 0.17
		draw_primitive([p - asse * r, p + largo, p + asse * r, p - largo], [chiara, chiara, chiara, chiara], [])


func _goccia(p: Vector2, verso: Vector2, r: float, alfa: float) -> void:
	var acqua := Color(Mana.MATERIA["U"], alfa)
	var fianco := verso.orthogonal() * r * 0.92
	draw_primitive([p + fianco, p - verso * r * 3.2, p - fianco], [acqua, acqua, acqua], [])
	draw_circle(p, r, acqua, true, -1.0, true)
	draw_circle(p - Vector2(r, r) * 0.3, r * 0.35, Color(Stile.BIANCO, alfa * 0.9), true, -1.0, true)


func _fumo(p: Vector2, r: float, alfa: float) -> void:
	_macchia(p, r, Color(Mana.FUMO, alfa * 0.75))
	_macchia(p + Vector2(0, r * 0.15), r * 0.72, Color(Mana.MATERIA["B"], alfa * 0.7))


func _brace(p: Vector2, coda: Vector2, r: float, v: float, alfa: float) -> void:
	var calda := Color(Mana.BRACE_CALDA.lerp(Mana.BRACE_SPENTA, v), alfa)
	draw_line(coda, p, Color(calda, alfa * 0.6), r, true)
	_macchia(p, r * 4.0, Color(Mana.MATERIA["R"], alfa * 0.55))
	draw_circle(p, r, calda, true, -1.0, true)


## «piega» da -1 a 1: la foglia che gira su sé stessa si vede di taglio e poi di piatto.
func _foglia(p: Vector2, giro: float, piega: float, lunga: float, scura: float, alfa: float) -> void:
	var asse := Vector2.from_angle(giro) * lunga
	var largo := asse.orthogonal() * 0.44 * (0.35 + 0.65 * absf(piega))
	var verde: Color = Mana.MATERIA["G"].lerp(Mana.FOGLIA_SCURA, scura * 0.8)
	draw_colored_polygon(PackedVector2Array([p - asse, p - asse * 0.3 + largo, p + asse * 0.35 + largo * 0.8, p + asse,
			p + asse * 0.35 - largo * 0.8, p - asse * 0.3 - largo]), Color(verde, alfa))
	draw_line(p - asse * 1.25, p + asse * 0.7, Color(verde.darkened(0.35), alfa), 1.0, true)


func _scheggia(p: Vector2, giro: float, lunga: float, alfa: float) -> void:
	var asse := Vector2.from_angle(giro) * lunga
	var largo := asse.orthogonal() * 0.5
	var chiara := Color(Mana.MATERIA["C"], alfa)
	var ombra := Color(Mana.MATERIA["C"].darkened(0.3), alfa)
	_macchia(p, lunga * 1.8, Color(Mana.MATERIA["C"], alfa * 0.35))
	draw_primitive([p - asse, p + largo, p + asse], [chiara, chiara, chiara], [])
	draw_primitive([p - asse, p + asse, p - largo], [ombra, ombra, ombra], [])
