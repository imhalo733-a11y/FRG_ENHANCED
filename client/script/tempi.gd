## I tempi veri del client per il registro della partita (23/12/2026, gioco fluido sui PC deboli): quanto costa aggiornare
## il tavolo e quanto passa fra un fotogramma e l'altro. Nel cloud si misura solo se una versione è più leggera di
## un'altra; se il gioco è fluido sul PC di chi gioca lo dice soltanto il suo registro. Vedi protocol/README.md, «tempi».
class_name Tempi
extends RefCounted

const OGNI_MS := 20000  # fra un messaggio e l'altro al ponte, che scrive l'ultimo in cima al registro
const LENTO_MS := 50.0  # un fotogramma più lungo si vede come uno scatto

var _ridisegni := Misura.new()
var _movimento := Misura.new()  # fotogrammi mentre il piano del tavolo si ridipinge: la parte pesante per la scheda video
var _scatti := 0
var _scatti_tavolo := 0  # quelli venuti aggiornando il tavolo: gli altri hanno un'altra causa (immagini, scheda video, Java)
var _peggiore := 0.0
var _ultimo_us := 0
var _prossimo_ms := 0
var _disegnati := 0  # fotogrammi disegnati all'ultima chiamata
var _dopo_ridisegno := 0  # chiamate che contengono ancora il costo dell'ultimo aggiornamento del tavolo


## Una serie di tempi in millisecondi, contati a gruppi di 1 ms: una partita lunga non riempie la memoria.
class Misura:
	const MASSIMO := 1000
	var quanti := 0
	var somma := 0.0
	var peggiore := 0.0
	var _gruppi := PackedInt32Array()

	func _init() -> void:
		_gruppi.resize(MASSIMO + 1)

	func aggiungi(ms: float) -> void:
		quanti += 1
		somma += ms
		peggiore = maxf(peggiore, ms)
		_gruppi[clampi(int(ms), 0, MASSIMO)] += 1

	## Il tempo sotto cui stanno 95 misure su 100.
	func quasi_tutti() -> int:
		var contati := 0
		for ms in _gruppi.size():
			contati += _gruppi[ms]
			if contati >= quanti * 0.95:
				return ms + 1
		return MASSIMO

	func dati() -> Dictionary:
		return {"n": quanti, "medio": snappedf(somma / maxi(1, quanti), 0.1), "p95": quasi_tutti() if quanti > 0 else 0,
				"max": snappedf(peggiore, 0.1)}


## Una volta per fotogramma. Il primo dopo una pausa (menu, inizio partita) non conta.
func fotogramma(in_partita: bool, piano_sveglio: bool) -> void:
	var ora := Time.get_ticks_usec()
	var ms := (ora - _ultimo_us) / 1000.0
	var valido := _ultimo_us > 0
	# Con low_processor_mode il ciclo gira circa 120 volte al secondo anche quando non c'è niente da disegnare: quei giri a
	# vuoto non sono fotogrammi (registro del 23/12/2026: 121094 «misure» da 8 ms nascondevano la velocità vera)
	var disegnati := Engine.get_frames_drawn()
	var disegnato := disegnati != _disegnati
	_disegnati = disegnati
	var del_tavolo := _dopo_ridisegno > 0
	_dopo_ridisegno = maxi(0, _dopo_ridisegno - 1)
	_ultimo_us = ora if in_partita else 0
	if not in_partita or not valido:
		return
	if piano_sveglio and disegnato:
		_movimento.aggiungi(ms)
	if ms > LENTO_MS:
		_scatti += 1
		_scatti_tavolo += 1 if del_tavolo else 0
		_peggiore = maxf(_peggiore, ms)


func ridisegno(inizio_us: int) -> void:
	_ridisegni.aggiungi((Time.get_ticks_usec() - inizio_us) / 1000.0)
	_dopo_ridisegno = 2  # il fotogramma in corso, e quello dopo che disegna i pezzi nuovi


## È ora di mandare i tempi al ponte?
func da_mandare() -> bool:
	return _ridisegni.quanti > 0 and Time.get_ticks_msec() >= _prossimo_ms


## I dati del messaggio «tempi»: tutto dall'inizio della partita, più il PC e la finestra.
func messaggio(finestra: Vector2i) -> Dictionary:
	_prossimo_ms = Time.get_ticks_msec() + OGNI_MS
	return {"ridisegni": _ridisegni.dati(), "movimento": _movimento.dati(), "scatti": _scatti,
			"scattiTavolo": _scatti_tavolo,
			"peggiore": snappedf(_peggiore, 0.1), "finestra": [finestra.x, finestra.y],
			"processore": OS.get_processor_name().strip_edges(), "core": OS.get_processor_count(),
			"scheda": RenderingServer.get_video_adapter_name(),
			"memoria": int(OS.get_memory_info().get("physical", 0)) / 1048576}
