## Illustrazioni delle carte da Scryfall (Issue #13, piano grafico approvato il 07/12/2026).
##
## Il ponte manda, solo per le carte che puoi vedere, la proprietà «Scryfall» dello stato carta:
## un percorso come «m10/31/en?format=image&version=art_crop». Qui lo si unisce all'indirizzo
## dell'API, si scarica l'immagine una volta sola e la si tiene in user://illustrazioni/ sul PC.
##
## Regole di Scryfall: al massimo 10 richieste al secondo all'API (qui una partenza ogni 150 ms, con margine),
## dopo un «429» (troppe richieste) si aspetta 30 secondi prima di riprovare; cache su disco, immagini mai scurite, ricolorate o tagliate sul nome dell'illustratore.
## Senza rete o se Scryfall non risponde, la carta resta disegnata come oggi: nessun errore.
class_name Illustrazioni
extends Node

signal pronta(percorso: String)

const API := "https://api.scryfall.com/cards/"
const CARTELLA := "user://illustrazioni"
## Scryfall chiede al massimo 10 richieste al secondo all'API. Prima si partiva ogni 100 ms, esattamente al limite:
## con 60 carte del catalogo da scaricare bastava poco per sforare, Scryfall rispondeva «429» per 30 secondi e
## quelle carte restavano grigie per sempre (prova del responsabile del 16/12/2026, editor dei mazzi). Ora 150 ms.
## Le immagini però arrivano dal loro server di immagini, senza limiti: se ne scaricano fino a
## PARALLELE insieme (prima una alla volta, ed era lento: prova del responsabile del 08/12/2026).
const PAUSA_MS := 150
const PARALLELE := 4
## Dopo un «429» Scryfall blocca per 30 secondi: si ferma tutta la coda un po' di più.
const FERMO_429_MS := 31000
## Errori passeggeri (rete, server occupato): si riprova qualche volta, poi la carta resta senza illustrazione.
const TENTATIVI := 3
const ATTESA_MAX_S := 15.0
const BYTE_MAX := 4 * 1024 * 1024

## Spente: nessun download (la CI le spegne, salvo le foto).
static var attive := true

var _memoria := {}      # percorso → Texture2D
var _fallite := {}      # percorso → true: non si riprova in questa partita
var _coda: Array = []           # carte da disegnare adesso
var _coda_bassa: Array = []     # carte del proprio mazzo, preparate in anticipo
var _liberi: Array = []         # HTTPRequest pronti
var _in_corso := {}             # HTTPRequest → percorso
var _ultima_ms := -100000
var _fermo_fino_ms := 0         # dopo un «429»: nessuna partenza prima di questo momento
var _tentativi := {}            # percorso → tentativi falliti per errori passeggeri
var errori := {}                # codice HTTP (0 = rete) → quante volte, per il registro
var scaricate := 0
var dal_disco := 0


func _ready() -> void:
	for i in PARALLELE:
		var http := HTTPRequest.new()
		http.timeout = ATTESA_MAX_S
		http.body_size_limit = BYTE_MAX
		http.max_redirects = 4
		http.request_completed.connect(_finita.bind(http))
		add_child(http)
		_liberi.append(http)


## L'illustrazione se è già pronta, altrimenti null; intanto la mette in coda (davanti a quelle preparate
## in anticipo). Quando arriva, parte il segnale «pronta».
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
	elif percorso not in _in_corso.values() and percorso not in _coda:
		_coda_bassa.erase(percorso)
		_coda.append(percorso)
	return null


## Prepara in anticipo le illustrazioni del proprio mazzo: solo quelle che non sono già sul PC,
## dopo le carte che servono subito.
func precarica(percorsi: Array) -> void:
	if not attive:
		return
	for v in percorsi:
		var percorso := str(v)
		if not valido(percorso) or _memoria.has(percorso) or _fallite.has(percorso) \
				or percorso in _coda or percorso in _coda_bassa or percorso in _in_corso.values() \
				or FileAccess.file_exists(file_di(percorso)):
			continue
		_coda_bassa.append(percorso)


## Dimentica le carte in attesa (non quelle già partite): l'editor dei mazzi lo chiede quando cambia pagina,
## così le carte della pagina nuova non aspettano dietro quelle che non si vedono più.
func svuota_coda() -> void:
	_coda.clear()


## Ci sono download in corso o in coda.
func occupata() -> bool:
	return not _in_corso.is_empty() or not _coda.is_empty() or not _coda_bassa.is_empty()


func _process(_delta: float) -> void:
	if _liberi.is_empty() or (_coda.is_empty() and _coda_bassa.is_empty()) \
			or Time.get_ticks_msec() - _ultima_ms < PAUSA_MS or Time.get_ticks_msec() < _fermo_fino_ms:
		return
	var percorso: String = _coda.pop_front() if not _coda.is_empty() else _coda_bassa.pop_front()
	var http: HTTPRequest = _liberi.pop_back()
	_ultima_ms = Time.get_ticks_msec()
	var intestazioni := PackedStringArray([
		"User-Agent: FRG_ENHANCED (client Godot per Forge, uso personale)",
		"Accept: image/*;q=0.9,*/*;q=0.8",
	])
	if http.request(API + percorso, intestazioni) != OK:
		_fallite[percorso] = true
		_liberi.append(http)
		return
	_in_corso[http] = percorso


func _finita(esito: int, codice: int, _intestazioni: PackedStringArray, corpo: PackedByteArray, http: HTTPRequest) -> void:
	var percorso: String = _in_corso.get(http, "")
	_in_corso.erase(http)
	_liberi.append(http)
	var immagine: Image = null
	if esito == HTTPRequest.RESULT_SUCCESS and codice == 200:
		immagine = immagine_da(corpo)
	if immagine == null:
		var chiave := codice if esito == HTTPRequest.RESULT_SUCCESS else 0
		errori[chiave] = int(errori.get(chiave, 0)) + 1
		if chiave == 429:
			# Troppe richieste: si ferma tutto e la carta torna in testa alla coda, senza contare il tentativo
			_fermo_fino_ms = Time.get_ticks_msec() + FERMO_429_MS
			print("[illustrazioni] Scryfall chiede di rallentare (429): pausa di %d s" % (FERMO_429_MS / 1000))
			_coda.push_front(percorso)
			return
		if chiave == 0 or chiave == 408 or chiave >= 500:
			_tentativi[percorso] = int(_tentativi.get(percorso, 0)) + 1
			if int(_tentativi[percorso]) < TENTATIVI:
				_coda.append(percorso)
				return
		print("[illustrazioni] niente illustrazione per %s (esito %d, codice %d)" % [percorso, esito, codice])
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

