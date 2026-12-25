## Le strade delle frecce d'attacco sul tavolo 3D (richiesta del responsabile, 25/12/2026: più frecce insieme sembravano
## staccate). Chi attacca lo stesso bersaglio forma un ventaglio: ogni freccia parte dal bordo davanti della sua carta,
## tutte piegano nello stesso modo e le punte arrivano una accanto all'altra. Solo conti: disegna `frecce.gd`.
##
## Qui i punti sono quelli del piano, quindi le curve seguono la prospettiva del tavolo.
class_name StradeFrecce
extends RefCounted

## Dove guarda chi siede da quel lato: verso il centro del tavolo
const AVANTI := {"giu": Vector2.UP, "su": Vector2.DOWN, "sx": Vector2.RIGHT, "dx": Vector2.LEFT}
## Distanza fra due punte vicine: si toccano quasi, non si coprono
const PASSO := 22.0
## Lo stesso sui lati del tavolo, dove la prospettiva accorcia le distanze
const PASSO_LATI := 32.0
## Quanto una freccia si può spostare di lato fra due giocatori uno di fronte all'altro. Con molti attaccanti il
## ventaglio resta più largo, se no le frecce più esterne correrebbero quasi orizzontali
const SPOSTAMENTO := 200.0
## Il bordo di un riquadro ha gli angoli tondi: le punte ne stanno lontane
const MARGINE := 40.0
const PUNTI := 24
## Per quanta parte della strada la freccia tiene la direzione dei capi: poco di fronte, se no fa le onde; di fianco
## quanto basta per un quarto di giro
const DRITTA := 0.3
const CURVA := 0.55


## Dove arrivano gli attaccanti che stanno in «lungo» (posizioni lungo il bordo, in ordine), uno di fronte al bersaglio:
## vicini fra loro, attorno alla metà del loro gruppo, fra «minimo» e «massimo».
static func arrivi_di_fronte(lungo: Array, minimo: float, massimo: float) -> Array:
	if lungo.is_empty():
		return []
	var primo := float(lungo[0])
	var ultimo := float(lungo[lungo.size() - 1])
	var passo := 0.0
	if lungo.size() > 1:
		passo = maxf(PASSO, (ultimo - primo - 2.0 * SPOSTAMENTO) / (lungo.size() - 1))
	return in_fila((primo + ultimo) / 2.0, lungo.size(), passo, minimo, massimo)


## «quanti» posti distanti «passo» attorno a «centro», fra «minimo» e «massimo» (più stretti se non ci stanno).
static func in_fila(centro: float, quanti: int, passo: float, minimo: float, massimo: float) -> Array:
	var mezzo := minf(passo * (quanti - 1), maxf(0.0, massimo - minimo)) / 2.0
	var c := clampf(centro, minimo + mezzo, maxf(minimo + mezzo, massimo - mezzo))
	var r: Array = []
	for i in quanti:
		r.append(c if quanti == 1 else lerpf(c - mezzo, c + mezzo, float(i) / (quanti - 1)))
	return r


## Divide gli attaccanti in gruppi di vicini: «tutti» in ordine lungo il bordo, «miei» quelli che vanno a questo
## bersaglio. Chi va altrove (bloccato, o contro un altro) interrompe il gruppo, così il ventaglio non gli passa sopra.
static func vicini(tutti: Array, miei: Array) -> Array:
	var gruppi: Array = []
	var aperto := false
	for c in tutti:
		if c in miei:
			if not aperto:
				gruppi.append([])
			gruppi[gruppi.size() - 1].append(c)
		aperto = c in miei
	return gruppi


## La strada da «da» (parte dritta in avanti) ad «a» (arriva dritta dentro il bersaglio): una curva sola se il
## bersaglio è di fianco, una S leggera se è di fronte.
static func strada(da: Vector2, avanti: Vector2, a: Vector2, dentro: Vector2) -> PackedVector2Array:
	var tratto := a - da
	var quanto := DRITTA if avanti == dentro else CURVA
	var c1 := da + avanti * maxf(20.0, tratto.dot(avanti) * quanto)
	var c2 := a - dentro * maxf(20.0, tratto.dot(dentro) * quanto)
	var r := PackedVector2Array()
	for i in PUNTI + 1:
		r.append(da.bezier_interpolate(c1, c2, a, float(i) / PUNTI))
	return r
