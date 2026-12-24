## Quello che il tavolo fa quando una cosa pesante lo colpisce (peso.gd): trema, le carte vicine sobbalzano, un'onda corre sul
## panno e dai bordi si alza la polvere. Lo usano la carta che entra (entrate.gd) e la creatura che colpisce (colpi.gd).
##
## Più urti insieme fanno un tremore solo, quello del più forte. Si disegna sopra il tavolo: il piano 3D si ridipinge solo mentre
## le carte vicine sobbalzano, e il tremore sposta l'immagine già dipinta. Il tempo è contato in fotogrammi disegnati, come in
## colpi.gd.
class_name Urti
extends Control

## Secondi a velocità normale (Movimenti.durata() li adatta)
const ONDA := 0.5
const POLVERE := 0.95
const TREMORE := 0.34
const SOBBALZO := 0.05  # le carte vicine si spostano
const RIENTRO := 0.3  # e tornano a posto
const FORZA_TREMORE := 12.0  # punti dello schermo, con il peso massimo
## Fino a dove si sente il colpo, in punti del piano, e quanto si sposta la carta più vicina, con il peso massimo
const RAGGIO_COLPO := 480.0
const SPINTA := 20.0
const SBUFFI := 50

var tavolo: Tavolo
var _urti: Array = []  # {forma, giro, forza, t}: «forma» è in punti del piano
static var _macchia: GradientTexture2D


func _init(t: Tavolo) -> void:
	tavolo = t
	name = "Urti"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	set_process(false)


## Un colpo sul tavolo: «forma» è ciò che lo tocca, in punti del piano, girato di «giro»; «forza» è il suo peso, da 0 a 1.
func colpisci(forma: Rect2, giro: float, forza: float, tranne := -1) -> void:
	if forza <= 0.0 or Movimenti.spente():
		return
	_urti.append({"forma": forma, "giro": giro, "forza": forza, "t": 0.0})
	_sobbalza(forma.get_center(), forza, tranne)
	set_process(true)
	queue_redraw()


func svuota() -> void:
	_urti.clear()
	tavolo._piano.scuoti(Vector2.ZERO)
	set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	var passo := minf(delta, Colpi.PASSO_MASSIMO) / maxf(0.01, Movimenti.durata(1.0))
	var tremore := Vector2.ZERO
	for u: Dictionary in _urti:
		var ora: float = u["t"] + passo
		u["t"] = ora
		var resta := 1.0 - minf(1.0, ora / TREMORE)
		var di := Vector2(sin(ora * 71.0) * 0.45, cos(ora * 58.0)) * FORZA_TREMORE * float(u["forza"]) * resta * resta
		if di.length() > tremore.length():
			tremore = di
	_urti = _urti.filter(func(u: Dictionary) -> bool: return u["t"] < POLVERE)
	if _urti.is_empty():
		svuota()
		return
	tavolo._piano.scuoti(tremore)
	queue_redraw()


## Le carte vicine si scostano dal colpo e tornano al loro posto; più sono lontane, meno lo sentono.
func _sobbalza(colpo: Vector2, peso: float, tranne: int) -> void:
	for id in tavolo._viste:
		var carta: Variant = tavolo._viste[id]
		if id == tranne or not is_instance_valid(carta) or not tavolo._piano.contiene(carta as Control):
			continue
		var v := carta as Control
		if v.has_meta("slancio") or v.has_meta("moto") and (v.get_meta("moto") as Tween).is_valid():
			continue  # si sta già spostando
		var via := v.position + v.size / 2.0 - colpo
		var forza := (1.0 - via.length() / RAGGIO_COLPO) * peso
		if forza <= 0.03 or via.length() < 1.0:
			continue
		var riposo := [v.position, v.rotation]
		var t := v.create_tween()
		var giro := deg_to_rad(3.4) * forza * (1.0 if via.x > 0.0 else -1.0)
		t.tween_property(v, "position", v.position + via.normalized() * SPINTA * forza, Movimenti.durata(SOBBALZO)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(v, "rotation", v.rotation + giro, Movimenti.durata(SOBBALZO))
		t.tween_property(v, "position", riposo[0], Movimenti.durata(RIENTRO)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(v, "rotation", riposo[1], Movimenti.durata(RIENTRO)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		v.set_meta("moto", t)
		v.set_meta("arrivo", riposo)
		tavolo._piano.segui(t, v)


func _draw() -> void:
	draw_set_transform(tavolo._piano.scossa())
	for u in _urti:
		_onda(u)
		_polvere(u)


## Il contorno di «forma» sul panno, allargato di «fuori» punti e visto in prospettiva.
static func contorno(forma: Rect2, giro: float, fuori: float) -> PackedVector2Array:
	var punti := PackedVector2Array()
	for p in Piano3D.contorno(Rect2(-forma.size / 2.0, forma.size).grow(fuori), Stile.RAGGIO_CARTA + fuori * 0.85, 6):
		punti.append(Piano3D.sullo_schermo(forma.get_center() + p.rotated(giro)))
	return punti


## Una fascia attorno a «forma», fra due distanze dal bordo, che sfuma da un colore all'altro senza righe.
static func fascia(dove: CanvasItem, forma: Rect2, giro: float, da: float, a: float, colore_da: Color, colore_a: Color) -> void:
	var dentro := contorno(forma, giro, da)
	var punti := dentro + contorno(forma, giro, a)
	var colori := PackedColorArray()
	colori.resize(punti.size())
	var n := dentro.size()
	var triangoli := PackedInt32Array()
	for i in n:
		colori[i] = colore_da
		colori[n + i] = colore_a
		if i < n - 1:
			triangoli.append_array([i, i + 1, n + i, i + 1, n + i + 1, n + i])
	RenderingServer.canvas_item_add_triangle_array(dove.get_canvas_item(), triangoli, punti, colori)


## L'urto che corre sul panno, con la forma della carta: una banda morbida, non una riga.
func _onda(u: Dictionary) -> void:
	if u["t"] >= ONDA:
		return
	var q: float = u["t"] / ONDA
	var forza: float = u["forza"]
	var fuori := 10.0 + lerpf(35.0, 105.0, forza) * ease(q, 0.4)
	var colore := Color(Stile.POLVERE, lerpf(0.16, 0.42, forza) * pow(1.0 - q, 1.5))
	var spenta := Color(Stile.POLVERE, 0.0)
	fascia(self, u["forma"], u["giro"], maxf(0.0, fuori - 34.0), fuori, spenta, colore)
	fascia(self, u["forma"], u["giro"], fuori, fuori + 9.0, colore, spenta)


## Sbuffi di polvere dai bordi della carta: partono veloci, rallentano, si allargano e si alzano un poco.
func _polvere(u: Dictionary) -> void:
	var forma: Rect2 = u["forma"]
	var forza: float = u["forza"]
	var quanti := int(lerpf(14.0, SBUFFI, forza))
	for n in quanti:
		var altro := caso(n, 2.0)
		var q: float = u["t"] / (POLVERE * lerpf(0.45, 1.0, altro) * lerpf(0.6, 1.0, forza))
		if q >= 1.0:
			continue
		var p := sul_bordo(forma.size, caso(n, 1.0))
		var via := p.normalized().rotated((caso(n, 3.0) - 0.5) * 0.6)
		var strada := lerpf(18.0, lerpf(45.0, 110.0, forza), caso(n, 4.0)) * ease(q, 0.28)
		var sul_piano := forma.get_center() + (p + via * strada).rotated(u["giro"])
		var dove := Piano3D.sullo_schermo(sul_piano) - Vector2(0, lerpf(4.0, 26.0, altro) * q * forza)
		var raggio := lerpf(9.0, lerpf(24.0, 44.0, altro) * lerpf(0.6, 1.0, forza), ease(q, 0.5)) * Piano3D.scala_in(sul_piano)
		var alfa := lerpf(0.16, 0.36, forza) * (1.0 - q) * (1.0 - q) * minf(1.0, q / 0.1)
		draw_texture_rect(sfumata(), Rect2(dove - Vector2(raggio, raggio * 0.8), Vector2(raggio * 2.0, raggio * 1.6)), false, Color(Stile.POLVERE, alfa))


## Un numero fra 0 e 1 che sembra a caso ma è sempre quello: l'effetto non cambia da un fotogramma all'altro.
static func caso(n: int, quale: float) -> float:
	return fposmod(sin(n * 12.9898 + quale * 78.233) * 43758.5453, 1.0)


## Un punto sul bordo della carta, dal suo centro: «giro» da 0 a 1 fa tutto il contorno a passo uguale.
static func sul_bordo(misura: Vector2, giro: float) -> Vector2:
	var strada := fposmod(giro, 1.0) * 2.0 * (misura.x + misura.y)
	if strada < misura.x:
		return Vector2(strada, 0) - misura / 2.0
	strada -= misura.x
	if strada < misura.y:
		return Vector2(misura.x, strada) - misura / 2.0
	strada -= misura.y
	if strada < misura.x:
		return Vector2(misura.x - strada, misura.y) - misura / 2.0
	return Vector2(0, misura.y - (strada - misura.x)) - misura / 2.0


## Una macchia che sfuma verso il bordo, per ombra, polvere e faville.
static func sfumata() -> GradientTexture2D:
	if _macchia == null:
		var g := Gradient.new()
		g.set_color(0, Stile.BIANCO)
		g.set_color(1, Color(Stile.BIANCO, 0.0))
		g.add_point(0.5, Color(Stile.BIANCO, 0.55))
		_macchia = GradientTexture2D.new()
		_macchia.fill = GradientTexture2D.FILL_RADIAL
		_macchia.fill_from = Vector2(0.5, 0.5)
		_macchia.fill_to = Vector2(1.0, 0.5)
		_macchia.gradient = g
	return _macchia
