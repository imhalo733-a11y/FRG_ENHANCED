## Suoni base del tavolo (mockup «Suoni base», approvato il 07/12/2026, Issue #13).
##
## Otto gesti, un suono breve ciascuno (fonti e licenze CC0 in client/suoni/FONTI.md).
## Volume: normali, bassi (metà) o spenti, salvato come le animazioni in user://impostazioni.cfg.
## Due suoni uguali ravvicinati ne fanno uno solo: tre terre tappate insieme fanno un tocco.
class_name Suoni
extends Node

const SCELTE := ["normali", "bassi", "spenti"]
const NOMI := {"normali": "Normali", "bassi": "Bassi", "spenti": "Spenti"}
const FILE := "user://impostazioni.cfg"
const ELENCO := ["pesca", "gioca", "gioca_ia", "tappa", "attacco", "danno", "muore", "comandante", "aria", "schianto"]
## Intervallo minimo fra due suoni uguali (ms). L'attacco suona a ogni nuova freccia (anche se
## riselezioni lo stesso attaccante); le frecce che compaiono insieme fanno un colpo solo.
const PAUSA_MS := {"attacco": 250}
const PAUSA_PREDEFINITA_MS := 120
## Di quanti secondi «aria», l'aria spostata da una carta pesante che arriva, precede il suo «schianto»: è lunga così
const ANTICIPO := 0.2

static var scelta := "normali"

var conteggio := {}
var _flussi := {}
var _ultimo := {}
var _lettori: Array[AudioStreamPlayer] = []


static func carica() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) == OK:
		var s := String(cfg.get_value("tavolo", "suoni", "normali"))
		if s in SCELTE:
			scelta = s


static func salva() -> void:
	var cfg := ConfigFile.new()
	cfg.load(FILE)
	cfg.set_value("tavolo", "suoni", scelta)
	cfg.save(FILE)


## Mette la scelta data (dalle Opzioni del menu) e la salva; una che non esiste non cambia niente.
static func scegli(quale: String) -> void:
	if quale in SCELTE:
		scelta = quale
		salva()


static func prossima() -> void:
	scelta = SCELTE[(SCELTE.find(scelta) + 1) % SCELTE.size()]
	salva()


func _ready() -> void:
	for nome in ELENCO:
		conteggio[nome] = 0
		var flusso := _flusso("res://suoni/%s.ogg" % nome)
		if flusso != null:
			_flussi[nome] = flusso
	# Pochi lettori a turno: suoni diversi si possono sovrapporre
	for i in 4:
		var l := AudioStreamPlayer.new()
		add_child(l)
		_lettori.append(l)


## Il suono importato da Godot quando c'è (il gioco esportato, GIOCA.exe del pacchetto,
## contiene solo quello: il file .ogg originale non c'è più); altrimenti si legge il file
## direttamente, che funziona anche prima che Godot importi i suoni.
static func _flusso(percorso: String) -> AudioStream:
	if ResourceLoader.exists(percorso):
		return load(percorso) as AudioStream
	return AudioStreamOggVorbis.load_from_file(percorso)


func caricati() -> int:
	return _flussi.size()


## Fa partire un suono, se il volume non è spento e non è appena suonato. «peso» da 0 a 1 (peso.gd): più pesa, più è forte e
## basso; senza, il suono è quello di sempre.
func suona(nome: String, peso := -1.0) -> void:
	if not _flussi.has(nome):
		return
	var ora := Time.get_ticks_msec()
	var pausa: int = PAUSA_MS.get(nome, PAUSA_PREDEFINITA_MS)
	if ora - int(_ultimo.get(nome, -100000)) < pausa:
		return
	_ultimo[nome] = ora
	conteggio[nome] = int(conteggio[nome]) + 1
	if scelta == "spenti":
		return
	var lettore := _lettori[0]
	for l in _lettori:
		if not l.playing:
			lettore = l
			break
	lettore.stream = _flussi[nome]
	lettore.volume_db = -6.0 if scelta == "normali" else -12.0
	lettore.pitch_scale = 1.0
	if peso >= 0.0:
		lettore.pitch_scale = lerpf(1.15, 0.92, peso)
		lettore.volume_db += lerpf(-6.0, 3.0, peso)
	lettore.play()
