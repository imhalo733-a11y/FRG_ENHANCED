## Illustrazioni delle carte da Scryfall (Issue #13, piano grafico approvato il 07/12/2026).
##
## Il ponte manda, solo per le carte che puoi vedere, la proprietà «Scryfall» dello stato carta:
## un percorso come «m10/31/en?format=image&version=art_crop». Qui lo si unisce all'indirizzo
## dell'API, si scarica l'immagine una volta sola e la si tiene in user://illustrazioni/ sul PC.
##
## Regole di Scryfall: al massimo 10 richieste al secondo all'API (qui una ogni 120 ms, una alla
## volta), cache su disco, immagini mai scurite, ricolorate o tagliate sul nome dell'illustratore.
## Senza rete o se Scryfall non risponde, la carta resta disegnata come oggi: nessun errore.
class_name Illustrazioni
extends Node

signal pronta(percorso: String)

const API := "https://api.scryfall.com/cards/"
const CARTELLA := "user://illustrazioni"
const PAUSA_MS := 120
const ATTESA_MAX_S := 15.0
const BYTE_MAX := 4 * 1024 * 1024

## Spente: nessun download (la CI le spegne, salvo le foto).
static var attive := true

var _memoria := {}      # percorso → Texture2D
var _fallite := {}      # percorso → true: non si riprova in questa partita
var _coda: Array = []
var _in_corso := ""
var _ultima_ms := -100000
var _http: HTTPRequest
var scaricate := 0
var dal_disco := 0


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = ATTESA_MAX_S
	_http.body_size_limit = BYTE_MAX
	_http.max_redirects = 4
	_http.request_completed.connect(_finita)
	add_child(_http)


## L'illustrazione se è già pronta, altrimenti null; intanto la mette in coda.
## Quando arriva, parte il segnale «pronta».
func trama(percorso: String) -> Texture2D:
	if not valido(percorso):
		return null
	if _memoria.has(percorso):
		return _memoria[percorso]
	if _fallite.has(percorso):
		return null
	var da_disco := _carica(file_di(percorso))
	if da_disco != null:
		_memoria[percorso] = da_disco
		dal_disco += 1
		return da_disco
	if not attive:
		_fallite[percorso] = true  # niente download: non si riguarda il disco a ogni disegno
	elif percorso != _in_corso and percorso not in _coda:
		_coda.append(percorso)
	return null


func _process(_delta: float) -> void:
	if _in_corso != "" or _coda.is_empty() or Time.get_ticks_msec() - _ultima_ms < PAUSA_MS:
		return
	_in_corso = _coda.pop_front()
	_ultima_ms = Time.get_ticks_msec()
	var intestazioni := PackedStringArray([
		"User-Agent: FRG_ENHANCED (client Godot per Forge, uso personale)",
		"Accept: image/*;q=0.9,*/*;q=0.8",
	])
	if _http.request(API + _in_corso, intestazioni) != OK:
		_fallite[_in_corso] = true
		_in_corso = ""


func _finita(esito: int, codice: int, _intestazioni: PackedStringArray, corpo: PackedByteArray) -> void:
	var percorso := _in_corso
	_in_corso = ""
	var immagine: Image = null
	if esito == HTTPRequest.RESULT_SUCCESS and codice == 200:
		immagine = immagine_da(corpo)
	if immagine == null:
		_fallite[percorso] = true
		return
	DirAccess.make_dir_recursive_absolute(CARTELLA)
	var f := FileAccess.open(file_di(percorso), FileAccess.WRITE)
	if f != null:
		f.store_buffer(corpo)
		f.close()
	_memoria[percorso] = ImageTexture.create_from_image(immagine)
	scaricate += 1
	pronta.emit(percorso)


## Solo percorsi della forma che manda il ponte: niente indirizzi arbitrari.
static func valido(percorso: String) -> bool:
	var r := RegEx.create_from_string("^[a-z0-9]+/[^/?#\\s]+/en\\?format=image&version=art_crop(&face=(front|back))?$")
	return r.search(percorso) != null


## Nome del file in cache: leggibile e senza caratteri vietati da Windows.
static func file_di(percorso: String) -> String:
	var nome := percorso.get_slice("?", 0).replace("/", "_")
	var faccia := "_retro" if percorso.ends_with("face=back") else ""
	var pulito := ""
	for ch in nome:
		pulito += ch if (ch.is_valid_identifier() or ch.is_valid_int() or ch in ["-", "_"]) else "~"
	return CARTELLA.path_join(pulito + faccia + ".jpg")


static func immagine_da(corpo: PackedByteArray) -> Image:
	# Si guarda la firma del file prima di leggerlo: dati sbagliati non arrivano al lettore di Godot
	if corpo.size() < 8:
		return null
	var immagine := Image.new()
	var ok := FAILED
	if corpo[0] == 0xFF and corpo[1] == 0xD8 and corpo[2] == 0xFF:
		ok = immagine.load_jpg_from_buffer(corpo)
	elif corpo[0] == 0x89 and corpo[1] == 0x50 and corpo[2] == 0x4E and corpo[3] == 0x47:
		ok = immagine.load_png_from_buffer(corpo)
	return immagine if ok == OK and not immagine.is_empty() else null


static func _carica(file: String) -> Texture2D:
	if not FileAccess.file_exists(file):
		return null
	var immagine := immagine_da(FileAccess.get_file_as_bytes(file))
	return ImageTexture.create_from_image(immagine) if immagine != null else null

