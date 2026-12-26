## Una carta pesante arriva in campo (chiesto dal responsabile il 24/12/2026). Si alza sopra il suo posto, resta sospesa un
## istante e cade: più pesa (peso.gd), più sale, più il tavolo sente il colpo (urti.gd) e più lo schianto è forte e basso.
##
## Il comandante lanciato si riconosce anche quando è piccolo («si deve sentire che il Commander viene giocato»): il tavolo si
## abbassa di luce, entra con ottoni bassi e violoncelli, dai bordi saltano faville del suo colore, il tavolo si crepa d’oro
## tutto intorno per un momento e un contorno d'oro si spegne piano. Se torna in campo in un altro modo (esiliato e rimesso) vale quanto la sua grandezza: a ogni turno stancherebbe.
##
## Tutte le altre carte giocate si sollevano e si posano leggere (25/12/2026, come nei tavoli dipinti cliccabili): niente
## schianto né tremore, solo il suono di sempre quando toccano il tavolo.
##
## Uguale per tutti i giocatori. Non ferma mai il gioco. Il tempo è contato in fotogrammi disegnati, come in colpi.gd.
class_name Entrate
extends Control

## Secondi a velocità normale (Movimenti.durata() li adatta), per il comandante e per il peso massimo
const SALITA := 0.36
const SOSPESA := 0.18  # ferma in alto, il respiro prima del colpo
const CADUTA := 0.13
const LUCE := 1.25  # il contorno d'oro che si spegne
## Una carta appena pesante quasi non si ferma: sale in questa parte del tempo e cade subito
const SALITA_LEGGERA := 0.55
## Una carta leggera: sale sopra il suo posto e si posa piano. Breve: in Commander se ne giocano decine a partita
const SALITA_LEGGERISSIMA := 0.22
const POSA := 0.16
const LEGGERA_GRANDE := 1.5  # in alto, rispetto a quanto è grande posata: sempre meno di una carta da 6
const LEGGERA_ALZATA := 30.0
const LEGGERA_GRADI := -3.0
## La carta sospesa più pesante, e il comandante, hanno la stessa misura per tutti, anche per chi siede lontano
const IN_ALTO := Vector2(215, 300)
const ALZATA := 46.0  # quanto sta sopra il suo posto, in punti dello schermo
const BUIO := 0.42
## Le crepe d'oro: si aprono di colpo, restano un attimo e si richiudono («senza esagerare, giusto che si veda un po'»)
const CREPE := 11
const APERTURA := 0.11
const CREPE_FERME := 0.45
const CREPE_FINE := 1.5
const PASSO_CREPA := 11.0  # lunghezza di un tratto, in punti del piano
const FAVILLE := 30
## Più carte pesanti insieme: volano così le più pesanti, le altre come sempre
const INSIEME := 4

var tavolo: Tavolo
## carta -> {t, colpo (quando tocca il tavolo), peso (0 = leggera), suono (di quella leggera), comandante, carta (la copia che vola),
## base (la misura della copia), da, scala, caduta, forma, giro, colore}
var _entrate: Dictionary = {}
var _appena_partita := false


func _init(t: Tavolo) -> void:
	tavolo = t
	name = "Entrate"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	set_process(false)


## La carta «c» arriva in campo da «zona» perché qualcuno ha lanciato il suo comandante? Coperta no: non si dice chi è.
func e_comandante(c: int, zona: String) -> bool:
	return zona in ["Pila", "Command"] and not tavolo.stato.stato_carta(c).is_empty() \
			and tavolo.stato.giocatori().any(func(g: int) -> bool: return c in tavolo.stato.comandanti(g))


## Parte l'entrata: la carta vera resta invisibile finché la copia non tocca il tavolo, e il suono arriva in quel momento.
## «suono» è quello di una carta leggera; senza, entra solo se è pesante (le pedine leggere compaiono e basta). Se dice no, la
## carta si muove e suona come sempre.
func entra(c: int, da: Vector2, misura: Vector2, comandante: bool, suono := "") -> bool:
	var peso := Peso.di_carta(tavolo.stato.stato_carta(c))
	if comandante:
		peso = maxf(peso, Peso.COMANDANTE)
	if not Movimenti.spente() and (not _in_campo(c) or not _c_e_posto(comandante)):
		peso = 0.0  # si aggiunge a un mucchio, o ce ne sono già troppe in aria: si posa leggera
	if peso <= 0.0 and suono == "":
		return false
	if Movimenti.spente():
		_suona(peso, comandante, suono)
		return true
	if _posata(c) == null:
		return false
	if _entrate.has(c):
		_togli(c)
	var leggera := peso <= 0.0
	var base := ManoTavolo.MANO_3D if leggera else IN_ALTO
	var s := tavolo.stato.stato_carta(c)
	var copia := CartaVista.dorso(base) if s.is_empty() else CartaVista.intera(s, base)
	copia.pivot_offset = base / 2.0
	copia.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copia.visible = false
	add_child(copia)
	var salita := SALITA * (1.0 if comandante else lerpf(SALITA_LEGGERA, 1.0, peso))
	var sospesa := SOSPESA * (1.0 if comandante else peso)
	if leggera:
		salita = SALITA_LEGGERISSIMA
	var colpo := salita + sospesa + (POSA if leggera else CADUTA)
	var voli := tavolo.voli
	voli._in_volo[c] = true
	voli._voli_attivi[c] = int(voli._voli_attivi.get(c, 0)) + 1
	voli._volo_fino[c] = maxi(Time.get_ticks_msec(), int(voli._volo_fino.get(c, 0))) + int(Movimenti.durata(colpo) * 1000)
	if _in_campo(c):
		(tavolo._viste[c] as Control).modulate.a = 0.0
	_entrate[c] = {"t": 0.0, "salita": salita, "sospesa": sospesa, "colpo": colpo, "peso": peso, "suono": suono, "base": base,
			"comandante": comandante, "carta": copia, "da": da + misura / 2.0, "scala": misura.x / base.x, "caduta": false, "aria": comandante or leggera,
			"forma": Rect2(), "giro": 0.0, "colore": _colore(c), "crepe": []}
	# Sopra le carte che stanno volando
	get_parent().move_child(self, -1)
	_appena_partita = true
	set_process(true)
	return true


## Il comandante passa sempre. Le altre pesanti se non ce ne sono già troppe in aria.
func _c_e_posto(comandante: bool) -> bool:
	if comandante:
		return true
	var in_aria := _entrate.values().filter(func(e: Dictionary) -> bool: return not e["caduta"] and not e["comandante"] and e["peso"] > 0.0)
	return in_aria.size() < INSIEME


func svuota() -> void:
	for c in _entrate.keys():
		_togli(c)
	set_process(false)
	queue_redraw()


## Il colore della luce: quello del comandante, o l'ottone della zona di comando se ne ha più di uno o nessuno.
func _colore(c: int) -> Color:
	return Mana.FIAMME.get(TestiTavolo._parola(tavolo.stato.stato_carta(c).get("Colors")), Stile.OTTONE_CHIARO)


func _togli(c: int) -> void:
	var e: Dictionary = _entrate[c]
	_entrate.erase(c)
	if not e["caduta"]:
		_mostra_vera(c)
	(e["carta"] as Control).queue_free()


func _mostra_vera(c: int) -> void:
	var voli := tavolo.voli
	voli._voli_attivi[c] = int(voli._voli_attivi.get(c, 1)) - 1
	if int(voli._voli_attivi[c]) > 0:
		return
	voli._voli_attivi.erase(c)
	voli._in_volo.erase(c)
	if tavolo._viste.has(c) and is_instance_valid(tavolo._viste[c]):
		tavolo._viste[c].modulate.a = 1.0
		tavolo._piano.sveglia(0)


func _process(delta: float) -> void:
	var passo := 0.0 if _appena_partita else minf(delta, Colpi.PASSO_MASSIMO) / maxf(0.01, Movimenti.durata(1.0))
	_appena_partita = false
	var cadute: Array = []
	for c in _entrate.keys():
		var e: Dictionary = _entrate[c]
		if not e["caduta"]:
			if _posata(c) == null:
				_togli(c)  # se n'è andata prima di toccare il tavolo
				continue
			# La carta di un'IA si sta ancora mostrando nella pila: si aspetta che quel volo finisca
			if int(tavolo.voli._voli_attivi.get(c, 1)) > 1:
				continue
		e["t"] += passo
		if not e["caduta"]:
			_vola(c, e)
			if not e["aria"] and e["t"] >= e["colpo"] - Suoni.ANTICIPO / Movimenti.durata(1.0):
				e["aria"] = true
				tavolo._suoni.suona("aria", e["peso"])
			if e["t"] >= e["colpo"]:
				_atterra(c, e)
				cadute.append(e)
		if e["caduta"] and (not e["comandante"] or e["t"] >= e["colpo"] + maxf(LUCE, CREPE_FINE)):
			_togli(c)
	# Cadute insieme, un suono solo: quello della più pesante, e il comandante prima di tutte
	if not cadute.is_empty():
		cadute.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a["comandante"] if a["comandante"] != b["comandante"] else a["peso"] > b["peso"])
		_suona(cadute[0]["peso"], cadute[0]["comandante"], cadute[0]["suono"])
	if _entrate.is_empty():
		set_process(false)
	queue_redraw()


func _suona(peso: float, comandante: bool, suono := "") -> void:
	# Il comandante è musica: sempre alla sua altezza, se no stona
	if comandante:
		tavolo._suoni.suona("comandante")
	elif peso <= 0.0:
		tavolo._suoni.suona(suono)
	else:
		tavolo._suoni.suona("schianto", peso)


func _in_campo(c: int) -> bool:
	return tavolo._viste.has(c) and is_instance_valid(tavolo._viste[c]) and tavolo._piano.contiene(tavolo._viste[c])


## La carta sul tavolo su cui la copia si posa: lei, o quella che si vede del suo mucchio («Mountain ×3»). Null se non c'è.
func _posata(c: int) -> Control:
	if _in_campo(c):
		return tavolo._viste[c]
	for primo in tavolo._membri:
		if c in tavolo._membri[primo] and _in_campo(primo):
			return tavolo._viste[primo]
	return null


## La copia fra la pila, il punto sospeso e il tavolo. Il posto si rilegge ogni volta: la fila può stringersi intanto.
func _vola(c: int, e: Dictionary) -> void:
	var vera := _posata(c)
	var riposo := Colpi._riposo(vera)
	e["forma"] = Rect2(riposo[0], vera.size)
	e["giro"] = float(riposo[1])
	var copia: Control = e["carta"]
	var t: float = e["t"]
	var centro_piano := (e["forma"] as Rect2).get_center()
	var posto := Piano3D.sullo_schermo(centro_piano)
	var base: Vector2 = e["base"]
	var leggera: bool = e["peso"] <= 0.0
	var posata := (e["forma"] as Rect2).size.x * Piano3D.scala_in(centro_piano) / base.x
	# Una carta appena pesante sale poco sopra la sua misura; la più pesante e il comandante arrivano a IN_ALTO
	var grande := 1.0 if e["comandante"] else lerpf(posata * 1.25, 1.0, e["peso"])
	if leggera:
		grande = posata * LEGGERA_GRANDE
	copia.visible = true
	var su := ease(clampf(t / e["salita"], 0.0, 1.0), 0.3)
	var giu := _caduta(e)
	# Sospesa non sta immobile: sale ancora un poco, come il braccio prima di calare la carta
	var respiro := 0.0 if leggera else clampf((t - e["salita"] * 0.6) / (e["sospesa"] + e["salita"] * 0.4), 0.0, 1.0)
	var centro := (e["da"] as Vector2).lerp(sospesa_in(posto, grande, base, LEGGERA_ALZATA if leggera else ALZATA * grande), su) - Vector2(0, 9.0 * respiro * grande)
	copia.position = centro.lerp(posto, giu) - base / 2.0
	copia.scale = Vector2.ONE * lerpf(lerpf(e["scala"], grande * (1.0 + 0.05 * respiro), su), posata, giu)
	# Arrivando si adagia sul piano, che è inclinato
	copia.scale.y *= lerpf(1.0, cos(deg_to_rad(Piano3D.INCLINAZIONE)), giu)
	copia.rotation = e["giro"] * giu + (deg_to_rad(LEGGERA_GRADI) * su * (1.0 - giu) if leggera else 0.0)


## Quanto è caduta, da 0 (sospesa) a 1 (sul tavolo): lenta a partire, poi di colpo. Una leggera rallenta e si posa.
static func _caduta(e: Dictionary) -> float:
	if e["peso"] <= 0.0:
		return smoothstep(e["salita"], e["colpo"], e["t"])
	return pow(clampf((e["t"] - e["salita"] - e["sospesa"]) / CADUTA, 0.0, 1.0), 2.4)


## Il centro della carta sospesa «alzata» punti sopra «posto», «grande» volte «base», sempre tutta dentro lo schermo.
static func sospesa_in(posto: Vector2, grande := 1.0, base := IN_ALTO, alzata := ALZATA) -> Vector2:
	var mezza := (base * 0.53 + Vector2(6, 15)) * grande
	return (posto - Vector2(0, alzata)).clamp(mezza, Vector2(Schermo.largo, Schermo.BASE.y) - mezza)


func _atterra(c: int, e: Dictionary) -> void:
	e["caduta"] = true
	(e["carta"] as Control).visible = false
	_mostra_vera(c)
	if e["comandante"]:
		e["crepe"] = _crepa(c, e["forma"], e["giro"])
	tavolo._urti.colpisci(e["forma"], e["giro"], e["peso"], c)


## Le crepe attorno alla carta «c», come tratti [da, a, quando si apre (0-1), spessore] sullo schermo. Partono dai bordi, vanno a
## zig zag, si assottigliano e qualcuna si divide. Sono nel tavolo: dove c'è una carta o una pila passano sotto e non si vedono.
func _crepa(c: int, forma: Rect2, giro: float) -> Array:
	var sopra: Array[Rect2] = []
	for id in tavolo._viste:
		if id != c and _in_campo(id):
			sopra.append(Colpi._ingombro(tavolo._viste[id]))
	var tratti: Array = []
	for n in CREPE:
		var p := Urti.sul_bordo(forma.size, (n + Urti.caso(n, 11.0) * 0.8) / CREPE)
		var verso := p.angle() + (Urti.caso(n, 12.0) - 0.5) * 0.7
		var lunga := lerpf(38.0, 120.0, pow(Urti.caso(n, 13.0), 1.4))
		_ramo(tratti, sopra, forma.get_center(), giro, p, verso, 0.0, lunga, n)
	return tratti


func _ramo(tratti: Array, sopra: Array[Rect2], centro: Vector2, giro: float, da: Vector2, verso: float, fatta: float, lunga: float, seme: int) -> void:
	var p := da
	var passi := int((lunga - fatta) / PASSO_CREPA)
	var bivio := int(passi * lerpf(0.3, 0.6, Urti.caso(seme, 14.0)))
	for i in passi:
		var piega := (Urti.caso(seme * 31 + i, 15.0) - 0.5) * 1.7
		var q := p + Vector2.from_angle(verso + piega) * PASSO_CREPA
		var a := centro + p.rotated(giro)
		var b := centro + q.rotated(giro)
		var u := (fatta + i * PASSO_CREPA) / lunga
		if Rect2(Vector2.ZERO, Piano3D.MISURA).grow(-MappaTavolo.SPONDA).has_point(b) and not sopra.any(func(r: Rect2) -> bool: return r.has_point(a) or r.has_point(b)):
			tratti.append([Piano3D.sullo_schermo(a), Piano3D.sullo_schermo(b), u, lerpf(2.6, 0.7, u) * Piano3D.scala_in(b)])
		p = q
		if i == bivio and seme < CREPE and Urti.caso(seme, 16.0) > 0.35:
			var lato := 0.75 if Urti.caso(seme, 17.0) > 0.5 else -0.75
			_ramo(tratti, sopra, centro, giro, p, verso + lato, u * lunga, lunga * 0.9, seme + CREPE)


## Un solco scuro con dentro un filo d'oro: il solco le fa sembrare nel tavolo e non disegnate sopra.
func _crepe(e: Dictionary, dopo: float) -> void:
	if dopo >= CREPE_FINE:
		return
	var aperte := clampf(dopo / APERTURA, 0.0, 1.0)
	var resta := 1.0 - smoothstep(CREPE_FERME, CREPE_FINE, dopo)
	var visti: Array = (e["crepe"] as Array).filter(func(t: Array) -> bool: return t[2] <= aperte)
	for t in visti:
		draw_line(t[0], t[1], Color(Stile.NERO, 0.5 * resta), t[3] * 2.2 + 1.0, true)
	for t in visti:
		draw_line(t[0], t[1], Color(Stile.OTTONE, 0.22 * resta), t[3] * 3.4 + 2.0, true)
	var oro := Stile.FLUSSO.lerp(Stile.OTTONE_CHIARO, clampf(dopo / 0.3, 0.0, 1.0))
	for t in visti:
		draw_line(t[0], t[1], Color(oro, resta * lerpf(0.95, 0.6, t[2])), t[3], true)


func _draw() -> void:
	var buio := 0.0
	for e in _entrate.values():
		if e["comandante"]:
			buio = maxf(buio, clampf(e["t"] / e["salita"], 0.0, 1.0) * (1.0 - clampf((e["t"] - e["colpo"]) / 0.22, 0.0, 1.0)))
	if buio > 0.0:
		draw_rect(Rect2(Vector2.ZERO, Vector2(Schermo.largo, Schermo.BASE.y)), Color(Stile.TAVOLO_SFONDO, BUIO * buio))
	for e in _entrate.values():
		if e["t"] <= 0.0:
			continue
		if not e["caduta"]:
			_ombra(e)
		elif e["comandante"]:
			draw_set_transform(tavolo._piano.scossa())
			_crepe(e, e["t"] - e["colpo"])
			_luce(e, e["t"] - e["colpo"])
			_faville(e, e["t"] - e["colpo"])
			draw_set_transform(Vector2.ZERO)


## L'ombra sul panno: larga e leggera con la carta in alto, stretta e scura quando sta per toccare.
func _ombra(e: Dictionary) -> void:
	var su := ease(clampf(e["t"] / e["salita"], 0.0, 1.0), 0.5)
	var giu := _caduta(e)
	var larga := 95.0 if e["comandante"] else lerpf(34.0, 95.0, e["peso"])
	var scura := 1.0
	if e["peso"] <= 0.0:
		larga = 26.0
		scura = 0.6
	var r := Piano3D.rettangolo_sullo_schermo((e["forma"] as Rect2).grow(lerpf(larga, 16.0, giu)), e["giro"])
	draw_texture_rect(Urti.sfumata(), r, false, Color(Stile.NERO, lerpf(0.6, 0.95, giu) * su * scura))


## Faville del colore del comandante: saltano via dai bordi, ognuna con la sua forza, salgono e ricadono spegnendosi.
func _faville(e: Dictionary, dopo: float) -> void:
	for n in FAVILLE:
		var u := dopo / (LUCE * lerpf(0.3, 0.95, Urti.caso(n, 5.0)))
		if u >= 1.0 or u <= 0.0:
			continue
		var testa := _favilla(e, n, u)
		var coda := _favilla(e, n, maxf(0.0, u - 0.05))
		var grossa := lerpf(1.6, 4.6, pow(Urti.caso(n, 9.0), 2.0)) * (1.0 - 0.6 * u)
		var alfa := minf(1.0, u / 0.04) * (1.0 - u * u)
		draw_texture_rect(Urti.sfumata(), Rect2(testa - Vector2.ONE * grossa * 3.0, Vector2.ONE * grossa * 6.0), false, Color(e["colore"], alfa * 0.45))
		# Finché corre lascia una scia corta; quando rallenta resta un punto
		draw_line(coda, testa, Color(Stile.FLUSSO.lerp(e["colore"], minf(1.0, u * 1.6)), alfa), grossa, true)


## Dov'è sullo schermo la favilla «n» al tempo «u», da 0 a 1.
func _favilla(e: Dictionary, n: int, u: float) -> Vector2:
	var forma: Rect2 = e["forma"]
	var p := Urti.sul_bordo(forma.size, Urti.caso(n, 6.0))
	var via := p.normalized().rotated((Urti.caso(n, 3.0) - 0.5) * 1.1)
	var sul_piano := forma.get_center() + (p + via * lerpf(25.0, 170.0, pow(Urti.caso(n, 7.0), 1.6)) * ease(u, 0.35)).rotated(e["giro"])
	return Piano3D.sullo_schermo(sul_piano) - Vector2(0, lerpf(12.0, 95.0, Urti.caso(n, 8.0)) * 4.0 * u * (1.0 - u))


## Il contorno di luce attorno al comandante: acceso nel colpo, poi si spegne piano. L'illustrazione resta scoperta.
func _luce(e: Dictionary, dopo: float) -> void:
	var resta := pow(1.0 - clampf(dopo / LUCE, 0.0, 1.0), 2.0)
	Urti.fascia(self, e["forma"], e["giro"], 0.0, 26.0, Color(e["colore"], resta * 0.75), Color(e["colore"], 0.0))
	draw_polyline(Urti.contorno(e["forma"], e["giro"], 1.5), Color(Stile.FLUSSO.lerp(Stile.OTTONE_CHIARO, clampf(dopo / 0.25, 0.0, 1.0)), minf(1.0, resta * 1.3)), 3.0, true)
