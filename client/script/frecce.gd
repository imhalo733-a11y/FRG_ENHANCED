## Frecce di combattimento (mockup «Combattimento con le frecce», Issue #13).
##
## Rossa: attacca, dall'attaccante a chi subisce il danno. Azzurra: blocca, dal bloccante
## all'attaccante. Niente scritte né tratteggi (decisione del responsabile, 07/12/2026).
## Fase 5 (mockup approvato l'08/12/2026): la freccia «bersaglio», azzurra e tratteggiata,
## va dalla magia che stai lanciando alla scelta valida sotto il mouse. Non è di combattimento.
## Ogni freccia si disegna dalla sua partenza in 0,2 s, a partire dal suo «inizio».
class_name Frecce
extends Control

const ROSSO := Stile.ROSSO
const AZZURRO := Stile.AZZURRO

## Elenco di {da, a, tipo ("attacco", "blocco", "scontro"), inizio (ms), durata (ms)}
## «scontro» (tavolo 3D): da = l'attaccante, a = chi lo blocca; le due frecce si incontrano con lo scudo.
var frecce: Array = []
## Tavolo 3D (mockup del 19/12/2026, richiesta del responsabile: frecce «meno da sketch»): fasci di luce arancio
## (attacco) e rossi (blocco) con alone, contorno scuro, colore che si accende verso la punta e scie di luce che
## corrono verso il bersaglio (ferme con le animazioni spente). Il blocco è uno scontro: la freccia dell'attaccante
## e quella del bloccante si incontrano su uno scudo con un'esplosione dietro.
var stile_3d := false
const SCIA_PIENO := 18.0
const SCIA_VUOTO := 34.0
const SCIA_PERIODO := 0.7  # secondi per un passo di scia (mockup: 0,7 s)
const PUNTA_LUNGA := 26.0
const PUNTA_LARGA := 13.0
## Dove si scontrano attaccante e bloccante, dall'attaccante (0) al bloccante (1)
const SCONTRO := 0.55


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	if stile_3d and not frecce.is_empty() and not Movimenti.spente():
		queue_redraw()
		return
	var ora := Time.get_ticks_msec()
	for f in frecce:
		if ora < int(f["inizio"]) + int(f["durata"]) + 50:
			queue_redraw()
			return


static func punti(da: Vector2, a: Vector2, quanti: int = 24) -> PackedVector2Array:
	# Curva leggera verso l'esterno: due frecce verso lo stesso bersaglio si aprono come una V
	var verso := 1.0 if da.x >= a.x else -1.0
	var controllo := (da + a) / 2.0 + Vector2(verso * (a - da).length() * 0.18, 0)
	var r := PackedVector2Array()
	for i in quanti + 1:
		var t := float(i) / quanti
		r.append(da.lerp(controllo, t).lerp(controllo.lerp(a, t), t))
	return r


func _draw() -> void:
	var ora := Time.get_ticks_msec()
	for f in frecce:
		var durata: int = max(1, int(f["durata"]))
		var avanzamento: float = clampf(float(ora - int(f["inizio"])) / durata, 0.0, 1.0)
		if avanzamento <= 0.0:
			continue
		var tipo := String(f["tipo"])
		if stile_3d and tipo != "bersaglio":
			_disegna_3d(f, tipo, avanzamento)
			continue
		var colore := AZZURRO if tipo in ["blocco", "bersaglio"] else ROSSO
		var spessore := 7.0
		var tutti := punti(f["da"], f["a"])
		if tipo == "bersaglio":
			spessore = 6.0
			for tratto in tratteggio(tutti, 14.0, 10.0):
				draw_polyline(tratto, colore, spessore, true)
			_punta(tutti, colore, spessore)
			continue
		var quanti := int(round((tutti.size() - 1) * avanzamento)) + 1
		var tratto := tutti.slice(0, max(2, quanti))
		# Alone sotto la linea, poi la linea
		draw_polyline(tratto, Color(colore, 0.25), spessore + 8.0, true)
		draw_polyline(tratto, colore, spessore, true)
		if avanzamento >= 1.0:
			_punta(tutti, colore, spessore)


func _disegna_3d(f: Dictionary, tipo: String, avanzamento: float) -> void:
	var da: Vector2 = f["da"]
	var a: Vector2 = f["a"]
	if tipo == "scontro":
		var punto := da.lerp(a, SCONTRO)
		var dir := (a - da).normalized()
		_fascio(punti(da, punto - dir * 22.0), Stile.COMBATTIMENTO, Stile.COMBATTIMENTO_CHIARO, avanzamento)
		_fascio(punti(a, punto + dir * 22.0), Stile.BLOCCO, Stile.BLOCCO_CHIARO, avanzamento)
		if avanzamento >= 1.0:
			_scudo(punto)
		return
	if tipo == "blocco":
		_fascio(punti(da, a), Stile.BLOCCO, Stile.BLOCCO_CHIARO, avanzamento)
	else:
		_fascio(punti(da, a), Stile.COMBATTIMENTO, Stile.COMBATTIMENTO_CHIARO, avanzamento)


## Un fascio di luce lungo «linea», disegnato fino ad «avanzamento» (da 0 a 1), con la punta quando è finito.
func _fascio(linea: PackedVector2Array, colore: Color, chiaro: Color, avanzamento: float) -> void:
	var quanti := int(round((linea.size() - 1) * avanzamento)) + 1
	var tratto := linea.slice(0, maxi(2, quanti))
	# La linea finisce sotto la punta, che non resta coperta
	var finito := avanzamento >= 1.0
	if finito and tratto.size() >= 3:
		var fine := tratto[tratto.size() - 1]
		var dir := (fine - tratto[tratto.size() - 3]).normalized()
		tratto[tratto.size() - 1] = fine - dir * PUNTA_LUNGA * 0.6
	# Alone (il mockup lo sfoca: qui due passate larghe e trasparenti), contorno scuro, linea che si accende
	draw_polyline(tratto, Color(colore, 0.14), 30.0, true)
	draw_polyline(tratto, Color(colore, 0.24), 20.0, true)
	draw_polyline(tratto, Color(Stile.TAVOLO_INCHIOSTRO, 0.35), 14.0, true)
	var colori := PackedColorArray()
	for i in tratto.size():
		var t := float(i) / maxf(1.0, linea.size() - 1)
		colori.append(Color(colore, 0.35).lerp(colore, t / 0.45) if t < 0.45 else colore.lerp(chiaro, (t - 0.45) / 0.55))
	draw_polyline_colors(tratto, colori, 10.0, true)
	# Le scie: tratti chiari che corrono verso la punta
	var fase := 0.0 if Movimenti.spente() else \
			fmod(Time.get_ticks_msec() / 1000.0 / SCIA_PERIODO, 1.0) * (SCIA_PIENO + SCIA_VUOTO)
	for scia in scie(tratto, SCIA_PIENO, SCIA_VUOTO, fase):
		draw_polyline(scia, Color(Stile.FLUSSO, 0.75), 3.0, true)
	# Il punto da cui parte, acceso
	draw_circle(linea[0], 14.0, Color(colore, 0.25))
	draw_circle(linea[0], 8.0, Color(colore, 0.9))
	if finito:
		var punta := linea[linea.size() - 1]
		var dir := (punta - linea[linea.size() - 3]).normalized()
		var lato := dir.orthogonal()
		var forma := PackedVector2Array([punta, punta - dir * PUNTA_LUNGA + lato * PUNTA_LARGA,
				punta - dir * (PUNTA_LUNGA - 8.0), punta - dir * PUNTA_LUNGA - lato * PUNTA_LARGA])
		draw_colored_polygon(forma, chiaro)
		forma.append(punta)
		draw_polyline(forma, colore, 2.0, true)


## Lo scudo dello scontro, come nel mockup: un'esplosione a stella dietro, lo scudo d'ottone con il contorno scuro e
## il cuore rosso.
func _scudo(c: Vector2) -> void:
	var k := 0.8
	draw_colored_polygon(_stella(c, 62.0 * k, 24.0 * k), Color(Stile.SCOPPIO, 0.45))
	draw_colored_polygon(_stella(c, 50.0 * k, 20.0 * k), Color(Stile.SCOPPIO_CHIARO, 0.8))
	var fuori := _forma_scudo(c, 27.0 * k, 32.0 * k, 36.0 * k)
	draw_colored_polygon(fuori, Stile.OTTONE_CHIARO)
	fuori.append(fuori[0])
	draw_polyline(fuori, Stile.TAVOLO_INCHIOSTRO, 4.0, true)
	draw_colored_polygon(_forma_scudo(c, 16.0 * k, 21.0 * k, 24.0 * k), Stile.SCUDO_DENTRO)


## Una stella a sette punte attorno a «c» (l'esplosione dietro lo scudo).
static func _stella(c: Vector2, fuori: float, dentro: float) -> PackedVector2Array:
	var r := PackedVector2Array()
	for i in 14:
		var ang := -PI / 2.0 + i * PI / 7.0
		r.append(c + Vector2(cos(ang), sin(ang)) * (fuori if i % 2 == 0 else dentro))
	return r


## La forma dello scudo: largo «mezzo» per parte, «su» sopra il centro, la punta «giu» sotto.
static func _forma_scudo(c: Vector2, mezzo: float, su: float, giu: float) -> PackedVector2Array:
	var r := PackedVector2Array([c + Vector2(0, -su), c + Vector2(mezzo, -su * 0.66), c + Vector2(mezzo, su * 0.12)])
	for i in range(1, 8):
		var t := i / 8.0
		# Il fianco curvo fino alla punta in basso
		r.append(c + Vector2(mezzo * (1.0 - t * t), su * 0.12 + (giu - su * 0.12) * sin(t * PI / 2.0)))
	r.append(c + Vector2(0, giu))
	for i in range(7, 0, -1):
		var t := i / 8.0
		r.append(c + Vector2(-mezzo * (1.0 - t * t), su * 0.12 + (giu - su * 0.12) * sin(t * PI / 2.0)))
	r.append_array(PackedVector2Array([c + Vector2(-mezzo, su * 0.12), c + Vector2(-mezzo, -su * 0.66)]))
	return r


## I tratti delle scie lungo «linea»: pieni «pieno», vuoti «vuoto», spostati di «fase» verso la fine.
static func scie(linea: PackedVector2Array, pieno: float, vuoto: float, fase: float) -> Array:
	var tratti: Array = []
	var passo := pieno + vuoto
	var percorso := -fmod(passo - fase, passo)  # dove comincia il primo tratto, anche prima della linea
	var lunghezze := PackedFloat32Array([0.0])
	for i in range(1, linea.size()):
		lunghezze.append(lunghezze[i - 1] + linea[i - 1].distance_to(linea[i]))
	var totale := lunghezze[lunghezze.size() - 1]
	while percorso < totale:
		var inizio := maxf(percorso, 0.0)
		var fine := minf(percorso + pieno, totale)
		if fine > inizio + 1.0:
			tratti.append(_pezzo(linea, lunghezze, inizio, fine))
		percorso += passo
	return tratti


static func _pezzo(linea: PackedVector2Array, lunghezze: PackedFloat32Array, da: float, a: float) -> PackedVector2Array:
	var r := PackedVector2Array([_punto_a(linea, lunghezze, da)])
	for i in linea.size():
		if lunghezze[i] > da and lunghezze[i] < a:
			r.append(linea[i])
	r.append(_punto_a(linea, lunghezze, a))
	return r


static func _punto_a(linea: PackedVector2Array, lunghezze: PackedFloat32Array, d: float) -> Vector2:
	for i in range(1, linea.size()):
		if lunghezze[i] >= d:
			var tratto := lunghezze[i] - lunghezze[i - 1]
			return linea[i - 1].lerp(linea[i], 0.0 if tratto <= 0.0 else (d - lunghezze[i - 1]) / tratto)
	return linea[linea.size() - 1]


func _punta(tutti: PackedVector2Array, colore: Color, spessore: float) -> void:
	var punta: Vector2 = tutti[tutti.size() - 1]
	var dir: Vector2 = (punta - tutti[tutti.size() - 3]).normalized()
	var lato := dir.orthogonal() * (spessore + 5.0)
	draw_colored_polygon(PackedVector2Array([punta + dir * 6.0, punta - dir * 14.0 + lato, punta - dir * 14.0 - lato]), colore)


## Divide una linea in tratti pieni lunghi «pieno», separati da vuoti lunghi «vuoto».
## Il conto della lunghezza continua da un segmento all'altro, così i tratti non si spezzano sulla curva.
## L'ultimo pezzo prima della punta resta pieno.
static func tratteggio(linea: PackedVector2Array, pieno: float, vuoto: float) -> Array:
	var tratti: Array = []
	var corrente := PackedVector2Array([linea[0]])
	var acceso := true
	var resta := pieno
	for i in range(1, linea.size()):
		var da: Vector2 = linea[i - 1]
		var a: Vector2 = linea[i]
		var lungo := da.distance_to(a)
		while lungo > resta:
			var punto := da.lerp(a, resta / lungo)
			if acceso:
				corrente.append(punto)
				tratti.append(corrente)
			else:
				corrente = PackedVector2Array([punto])
			lungo -= resta
			da = punto
			acceso = not acceso
			resta = pieno if acceso else vuoto
		resta -= lungo
		if acceso:
			corrente.append(a)
	if acceso and corrente.size() >= 2:
		tratti.append(corrente)
	elif not acceso:
		# Finisce in un vuoto: l'ultimo segmento si riempie, così la punta non resta staccata
		tratti.append(PackedVector2Array([linea[linea.size() - 2], linea[linea.size() - 1]]))
	return tratti
