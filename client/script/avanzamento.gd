## A che punto è l'avvio, da 0 a 1, per la rosa dei venti che si riempie di luce (schermata_avvio.gd).
##
## Il ponte scrive in registri/ponte-avvio.log quando passa da una tappa all'altra (Avvio.java). Mentre Forge legge
## carte e pedine il punto è esatto; nelle altre tappe si sa solo quando finiscono, e in mezzo si va avanti con il
## tempo previsto: se la tappa dura di più si rallenta, senza mai superarla. Così la luce non arriva piena prima del gioco.
class_name Avanzamento
extends RefCounted

enum Tappa { ACCENSIONE, CARTE, ABBINAMENTO, PEDINE, REGOLE, MAZZI }

## Dove finisce ogni tappa, in frazione del tempo totale. Misurato il 25/12/2026 con lo zip vero sulla macchina Windows
## della CI (13,1 secondi, due avvii uguali). Su Linux «regole» pesa la metà: contano i numeri di Windows
const FINE := [0.14, 0.245, 0.39, 0.395, 0.90, 1.0]
const SEGNO := "[avvio] "
## Forge conta fino a 800 per le carte e da lì a 900 per le pedine (FModel.initialize, stageWeights)
const CARTE_LETTE := 800
const PEDINE_LETTE := 900
## Fin qui la luce va con il tempo previsto, poi rallenta (frazione della tappa)
const A_TEMPO := 0.8
## Senza misure: quanto dura l'avvio, in secondi. Poi si usa quello che è durato la volta prima
const DURATA_IGNOTA := 20.0

var tappa := Tappa.ACCENSIONE
## Vero dal progetto (GIOCA.bat): nessun registro da leggere, l'avvio è un'unica tappa a tempo
var solo_tempo := false
var _durata := DURATA_IGNOTA
var _inizio_ms := 0
var _tappa_ms := 0
var _dentro := 0.0  ## nelle tappe di cui si sa il punto: quanta parte è fatta
var _resto := PackedByteArray()  ## una riga del registro arrivata a metà
var _letti := 0


func _init(ora_ms: int, durata_prima := 0.0) -> void:
	_inizio_ms = ora_ms
	_tappa_ms = ora_ms
	if durata_prima > 0.0:
		_durata = clampf(durata_prima, 3.0, 180.0)


## Legge le righe nuove del registro d'avvio.
func leggi(percorso: String, ora_ms: int) -> void:
	var f := FileAccess.open(percorso, FileAccess.READ)
	if f == null or f.get_length() <= _letti:
		return
	f.seek(_letti)
	_resto.append_array(f.get_buffer(f.get_length() - _letti))
	_letti = f.get_position()
	var fine := _resto.rfind(10)
	if fine < 0:
		return
	for riga in _resto.slice(0, fine).get_string_from_utf8().split("\n"):
		segnale(riga, ora_ms)
	_resto = _resto.slice(fine + 1)


## Una riga del registro: «[avvio] carte 640 (3906 ms)» o «[avvio] regole (11328 ms)». Le altre non contano.
func segnale(riga: String, ora_ms: int) -> void:
	if not riga.begins_with(SEGNO):
		return
	var parole := riga.trim_prefix(SEGNO).split(" ")
	if parole[0] == "regole":
		_entra(Tappa.MAZZI, ora_ms)
	elif parole[0] == "carte" and parole.size() > 1:
		var n := int(parole[1])
		if n >= PEDINE_LETTE:
			_entra(Tappa.REGOLE, ora_ms)
		elif n > CARTE_LETTE:
			_entra(Tappa.PEDINE, ora_ms)
			_avanza(Tappa.PEDINE, float(n - CARTE_LETTE) / (PEDINE_LETTE - CARTE_LETTE))
		elif n == CARTE_LETTE:
			_entra(Tappa.ABBINAMENTO, ora_ms)
		else:
			_entra(Tappa.CARTE, ora_ms)
			_avanza(Tappa.CARTE, float(n) / CARTE_LETTE)


## Il punto in cui è l'avvio: sale sempre, e arriva a 1 solo quando lo dice la schermata (il menu è pronto).
func punto(ora_ms: int) -> float:
	var da: float = 0.0 if tappa == 0 else FINE[tappa - 1]
	var lunga: float = (FINE[Tappa.REGOLE] if solo_tempo else FINE[tappa]) - da
	var fatta := _dentro
	if tappa != Tappa.CARTE and tappa != Tappa.PEDINE:
		fatta = (ora_ms - _tappa_ms) / 1000.0 / (lunga * _durata)
		if fatta > A_TEMPO:
			fatta = A_TEMPO + (1.0 - A_TEMPO) * (1.0 - exp((A_TEMPO - fatta) / (1.0 - A_TEMPO)))
	return minf(da + lunga * fatta, 0.99)


func _entra(nuova: int, ora_ms: int) -> void:
	if nuova <= tappa:
		return
	tappa = nuova as Tappa
	_tappa_ms = ora_ms
	_dentro = 0.0
	# Dal tempo già passato si capisce quanto è veloce questo PC oggi
	_durata = maxf(1.0, (ora_ms - _inizio_ms) / 1000.0 / FINE[tappa - 1])
	print("[pacchetto] avvio: %s dopo %.1f s" % [String(Tappa.keys()[tappa]).to_lower(), (ora_ms - _inizio_ms) / 1000.0])


func _avanza(quale: Tappa, quanto: float) -> void:
	if tappa == quale:
		_dentro = maxf(_dentro, quanto)
