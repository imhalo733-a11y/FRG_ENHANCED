## Frecce di combattimento (mockup «Combattimento con le frecce», Issue #13).
##
## Rossa: attacca, dall'attaccante a chi subisce il danno. Azzurra: blocca, dal bloccante
## all'attaccante. Niente scritte né tratteggi (decisione del responsabile, 07/12/2026).
## Fase 5 (mockup approvato l'08/12/2026): la freccia «bersaglio», azzurra e tratteggiata,
## va dalla magia che stai lanciando alla scelta valida sotto il mouse. Non è di combattimento.
## Ogni freccia si disegna dalla sua partenza in 0,2 s, a partire dal suo «inizio».
class_name Frecce
extends Control

const ROSSO := Color("#e0533d")
const AZZURRO := Color("#7fd3ff")

## Elenco di {da, a, tipo ("attacco", "blocco"), inizio (ms), durata (ms)}
var frecce: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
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
