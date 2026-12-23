## Immagini delle carte da Scryfall (Issue #13, piano grafico approvato il 07/12/2026).
##
## Il ponte manda, solo per le carte che puoi vedere, la proprietà «Scryfall» dello stato carta:
## un percorso come «m10/31/en?format=image&version=art_crop». È il nome che Forge dà al ritaglio di quella carta:
## qui serve a riconoscere l'immagine (memoria, file sul PC), non è l'indirizzo da cui si scarica.
## Lo stesso percorso con «version=normal» è la carta intera (intera()): mano, zoom ed editor.
##
## Come si scarica: si chiedono a Scryfall gli indirizzi delle immagini di 75 carte alla volta (/cards/collection),
## poi le immagini si prendono dal loro server di immagini, che non ha limiti. Prima le carte che servono adesso
## (trama()), poi quelle preparate in sottofondo (precarica()): i mazzi del giocatore all'avvio, quelli della
## partita, o tutte le carte se il giocatore lo chiede nelle Impostazioni.
##
## Formati: dal 1° gennaio 2027 Scryfall toglie il ritaglio JPEG «art_crop» e chiama «jpeg» la carta intera JPEG che
## era «normal»; al loro posto ci sono i WebP «art» e «grid». Qui si prende il primo nome che c'è (RITAGLIO e
## INTERA), così il gioco va bene prima e dopo quella data. Non si usano i rimandi «format=image&version=…»:
## un nome che Scryfall non conosce può dare un'altra immagine invece di un errore.
##
## Regole di Scryfall (scryfall.com/docs/api/rate-limits): al massimo 10 richieste al secondo all'API, 2 al
## secondo per /cards/collection; dopo un «429» (troppe richieste) 30 secondi di pausa; i file su *.scryfall.io
## non hanno limiti. Cache su disco, immagini mai scurite, ricolorate o tagliate sul nome dell'illustratore.
## Senza rete o se Scryfall non risponde, la carta resta disegnata come oggi: nessun errore.
class_name Illustrazioni
extends Node

signal pronta(percorso: String)

const COLLEZIONE := "https://api.scryfall.com/cards/collection"
## Solo immagini dai server di Scryfall: gli indirizzi che arrivano da /cards/collection devono avere questa forma.
const IMMAGINI := "^https://[a-z0-9-]+\\.scryfall\\.io/"
## Nomi delle immagini in «image_uris», dal preferito: il WebP nuovo, poi i JPEG.
const RITAGLIO := ["art", "art_crop"]
const INTERA := ["grid", "jpeg", "normal"]
const CARTELLA := "user://illustrazioni"
## Le immagini arrivano dal server di immagini di Scryfall, senza limiti: se ne scaricano fino a PARALLELE insieme
## (prima una alla volta, ed era lento: prova del responsabile del 08/12/2026).
const PARALLELE := 4
## /cards/collection: al massimo 75 carte per richiesta e 2 richieste al secondo; qui una ogni 600 ms.
const PER_COLLEZIONE := 75
const PAUSA_COLLEZIONE_MS := 600
## Dopo un «429» Scryfall blocca per 30 secondi: si ferma tutta la coda un po' di più.
const FERMO_429_MS := 31000
## Errori passeggeri (rete, server occupato): si riprova qualche volta, poi la carta resta senza illustrazione.
const TENTATIVI := 3
## Se non risponde /cards/collection si aspetta un po' prima di riprovare: 2 secondi, poi 4.
const ATTESA_COLLEZIONE_MS := 2000
## Risposte che dipendono da che cosa si è chiesto: riprovare uguale non serve.
const RIFIUTI := [400, 404, 422]
const ATTESA_MAX_S := 15.0
const BYTE_MAX := 4 * 1024 * 1024
## Percorsi guardati sul disco a ogni fotogramma: con tutte le carte sono decine di migliaia, non si blocca il gioco.
const ESAMINATI_PER_FOTOGRAMMA := 400
## Peso medio di un'immagine prima di averne scaricata qualcuna (ritaglio o carta intera, misurato su Scryfall).
const PESO_MEDIO_STIMATO := 90 * 1024

## Spente: nessun download (la CI le spegne, salvo le foto).
static var attive := true

var _memoria := {}      # percorso → Texture2D
var _fallite := {}      # percorso → true: non si riprova in questa partita
var _coda: Array = []           # immagini da disegnare adesso
var _coda_bassa: Array = []     # immagini preparate in sottofondo
var _in_coda := {}              # percorso → true per tutto ciò che è in una coda o in corso
var _senza_indirizzo := {}      # percorso → true: serve adesso, ma manca ancora l'indirizzo dell'immagine
var _da_chiedere: Array = []    # percorsi di ritaglio da chiedere a /cards/collection per _senza_indirizzo
var _risolvendo := {}           # percorso di ritaglio → true finché aspetta /cards/collection in sottofondo
var _bassa := {}                # percorso → true se è in _coda_bassa e non è passato davanti
var _da_esaminare: Array = []   # percorsi di ritaglio arrivati con precarica(), da guardare sul disco
var _esaminati := 0             # quanti di _da_esaminare sono già stati guardati
var _da_risolvere: Array = []   # percorsi di ritaglio da chiedere a /cards/collection in sottofondo
var _diretti := {}              # percorso → indirizzo dell'immagine sul server di Scryfall
var _liberi: Array = []         # HTTPRequest pronti
var _in_corso := {}             # HTTPRequest → percorso
var _subito_in_corso := 0       # di quelle in corso, quante servono adesso
var _ultima_collezione_ms := -100000
var _fermo_fino_ms := 0         # dopo un «429»: nessuna partenza prima di questo momento
var _tentativi := {}            # percorso → tentativi falliti per errori passeggeri
var _tentativi_collezione := 0  # richieste /cards/collection fallite di seguito
var _per_collezione := PER_COLLEZIONE  # carte per richiesta: si dimezza se Scryfall ne rifiuta una, poi risale
var _collezione: HTTPRequest
var _collezione_in_corso: Array = []  # percorsi di ritaglio chiesti con la richiesta /cards/collection in corso
var errori := {}                # codice HTTP (0 = rete) → quante volte, per il registro
var scaricate := 0
var dal_disco := 0
## Scaricamento in sottofondo, per le Impostazioni: immagini mancanti all'inizio e scaricate da allora.
var sfondo_totale := 0
var sfondo_fatte := 0
var byte_scaricati := 0


func _ready() -> void:
	for i in PARALLELE:
		var http := HTTPRequest.new()
		http.timeout = ATTESA_MAX_S
		http.body_size_limit = BYTE_MAX
		http.max_redirects = 4
		http.request_completed.connect(_finita.bind(http))
		add_child(http)
		_liberi.append(http)
	_collezione = HTTPRequest.new()
	_collezione.timeout = ATTESA_MAX_S * 2
	_collezione.body_size_limit = BYTE_MAX
	_collezione.request_completed.connect(_collezione_finita)
	add_child(_collezione)


## Il percorso della carta intera (488×680) dal percorso del ritaglio.
static func intera(percorso: String) -> String:
	return percorso.replace("version=art_crop", "version=normal")


## Il percorso del ritaglio da quello della carta intera.
static func ritaglio(percorso: String) -> String:
	return percorso.replace("version=normal", "version=art_crop")


## L'immagine se è già pronta, altrimenti null; intanto la mette in coda (davanti a quelle preparate
## in sottofondo). Quando arriva, parte il segnale «pronta».
func trama(percorso: String) -> Texture2D:
	# (prima la memoria: ci entrano solo percorsi già controllati, e il controllo costa più di tutto il resto)
	if _memoria.has(percorso):
		return _memoria[percorso]
	if not valido(percorso):
		return null
	if _fallite.has(percorso):
		return null
	var da_disco := _carica(file_di(percorso))
	if da_disco != null:
		_memoria[percorso] = da_disco
		dal_disco += 1
		return da_disco
	if not attive:
		_fallite[percorso] = true  # niente download: non si riguarda il disco a ogni disegno
	elif _bassa.has(percorso):
		# Era in sottofondo: passa davanti (nella coda bassa resta un segnaposto, che si salta)
		_bassa.erase(percorso)
		_coda.append(percorso)
	elif not _in_coda.has(percorso):
		_in_coda[percorso] = true
		if _diretti.has(percorso):
			_coda.append(percorso)
		else:
			_senza_indirizzo[percorso] = true
			_da_chiedere.append(ritaglio(percorso))
	return null


## L'immagine se è già in memoria o sul PC, senza mai scaricarla.
func sul_pc(percorso: String) -> Texture2D:
	# (prima la memoria: ci entrano solo percorsi già controllati, e il controllo costa più di tutto il resto)
	if _memoria.has(percorso):
		return _memoria[percorso]
	if not valido(percorso):
		return null
	var da_disco := _carica(file_di(percorso))
	if da_disco != null:
		_memoria[percorso] = da_disco
		dal_disco += 1
	return da_disco


## Prepara in sottofondo le immagini di queste carte (percorsi del ritaglio): ritaglio per il tavolo e carta
## intera per mano, zoom ed editor. Solo quelle che non sono già sul PC, dopo le carte che servono subito.
func precarica(percorsi: Array) -> void:
	if not attive:
		return
	for v in percorsi:
		_da_esaminare.append(str(v))


## Ferma lo scaricamento in sottofondo (Impostazioni): restano solo le carte che servono adesso.
func ferma_sfondo() -> void:
	_da_esaminare.clear()
	_esaminati = 0
	_risolvendo.clear()
	_da_risolvere.clear()
	for p in _coda_bassa:
		if _bassa.has(p):
			_in_coda.erase(p)
	_coda_bassa.clear()
	_bassa.clear()
	sfondo_totale = 0
	sfondo_fatte = 0


## Quante immagini mancano ancora allo scaricamento in sottofondo (stima: i percorsi non ancora guardati
## sul disco contano due immagini ciascuno).
func sfondo_mancanti() -> int:
	return _bassa.size() + 2 * (_risolvendo.size() + _da_esaminare.size() - _esaminati)


## Peso medio di un'immagine scaricata finora (byte), per stimare quanto pesa quello che manca.
func peso_medio() -> int:
	return byte_scaricati / scaricate if scaricate >= 20 else PESO_MEDIO_STIMATO


## Dimentica le carte in attesa (non quelle già partite): l'editor dei mazzi lo chiede quando cambia pagina,
## così le carte della pagina nuova non aspettano dietro quelle che non si vedono più.
func svuota_coda() -> void:
	for p in _coda:
		_in_coda.erase(p)
	_coda.clear()
	for p in _senza_indirizzo:
		_in_coda.erase(p)
	_senza_indirizzo.clear()
	_da_chiedere.clear()


## Ci sono download in corso o in coda delle carte che servono adesso (lo sottofondo non conta: può durare ore).
func occupata() -> bool:
	return _subito_in_corso > 0 or not _coda.is_empty() or not _senza_indirizzo.is_empty()


func _process(_delta: float) -> void:
	_esamina()
	_chiedi_collezione()
	if _liberi.is_empty() or (_coda.is_empty() and _coda_bassa.is_empty()) or Time.get_ticks_msec() < _fermo_fino_ms:
		return
	var subito := not _coda.is_empty()
	var percorso: String = _coda.front() if subito else _coda_bassa.front()
	if not subito and not _bassa.has(percorso):
		_coda_bassa.pop_front()  # è passata davanti: già scaricata o in corso
		return
	if subito:
		_coda.pop_front()
	else:
		_coda_bassa.pop_front()
		_bassa.erase(percorso)
	var http: HTTPRequest = _liberi.pop_back()
	if http.request(_diretti[percorso], _intestazioni("image/*;q=0.9,*/*;q=0.8")) != OK:
		_fallite[percorso] = true
		_in_coda.erase(percorso)
		_liberi.append(http)
		return
	_in_corso[http] = percorso
	http.set_meta("subito", subito)
	if subito:
		_subito_in_corso += 1


static func _intestazioni(accetta: String) -> PackedStringArray:
	return PackedStringArray([
		"User-Agent: FRG_ENHANCED (client Godot per Forge, uso personale)",
		"Accept: " + accetta,
	])


## Guarda sul disco un po' di percorsi arrivati con precarica(): quelli che mancano vanno chiesti a Scryfall.
func _esamina() -> void:
	var n := 0
	if _esaminati >= _da_esaminare.size():
		if not _da_esaminare.is_empty():
			_da_esaminare.clear()
			_esaminati = 0
		return
	while n < ESAMINATI_PER_FOTOGRAMMA and _esaminati < _da_esaminare.size():
		n += 1
		var percorso: String = _da_esaminare[_esaminati]
		_esaminati += 1
		if not valido(percorso) or not percorso.contains("version=art_crop") or _risolvendo.has(percorso):
			continue
		var manca_ritaglio := not _memoria.has(percorso) and not _fallite.has(percorso) and not _in_coda.has(percorso) \
				and not FileAccess.file_exists(file_di(percorso))
		var tutta := intera(percorso)
		var manca_intera := not _memoria.has(tutta) and not _fallite.has(tutta) and not _in_coda.has(tutta) \
				and not FileAccess.file_exists(file_di(tutta))
		if not manca_ritaglio and not manca_intera:
			continue
		_risolvendo[percorso] = true
		_da_risolvere.append(percorso)
		sfondo_totale += int(manca_ritaglio) + int(manca_intera)


## Una richiesta a /cards/collection con le prossime carte, se è il momento: prima quelle che servono adesso.
func _chiedi_collezione() -> void:
	if (_da_chiedere.is_empty() and _da_risolvere.is_empty()) or not _collezione_in_corso.is_empty() \
			or Time.get_ticks_msec() - _ultima_collezione_ms < PAUSA_COLLEZIONE_MS or Time.get_ticks_msec() < _fermo_fino_ms:
		return
	_collezione_in_corso = _prossime()
	if _collezione_in_corso.is_empty():
		return
	var corpo := JSON.stringify({"identifiers": _collezione_in_corso.map(identificatore)})
	var intestazioni := _intestazioni("application/json")
	intestazioni.append("Content-Type: application/json")
	_ultima_collezione_ms = Time.get_ticks_msec()
	if _collezione.request(COLLEZIONE, intestazioni, HTTPClient.METHOD_POST, corpo) != OK:
		var chiesti := _collezione_in_corso
		_collezione_in_corso = []
		_riprova_collezione(chiesti)


## Le prossime carte da chiedere (percorsi del ritaglio), senza doppioni e senza quelle che non servono più.
func _prossime() -> Array:
	var prese := {}
	while not _da_chiedere.is_empty() and prese.size() < _per_collezione:
		var percorso: String = _da_chiedere.pop_front()
		if _senza_indirizzo.has(percorso) or _senza_indirizzo.has(intera(percorso)):
			prese[percorso] = true
	while not _da_risolvere.is_empty() and prese.size() < _per_collezione:
		var percorso: String = _da_risolvere.pop_front()
		if _risolvendo.has(percorso):
			prese[percorso] = true
	return prese.keys()


## «m10/31/en?format=image&version=art_crop» → {"set": "m10", "collector_number": "31"}.
static func identificatore(percorso: String) -> Dictionary:
	var parti := percorso.get_slice("?", 0).split("/")
	return {"set": parti[0], "collector_number": parti[1].uri_decode()}


func _collezione_finita(esito: int, codice: int, _intestazioni_r: PackedStringArray, corpo: PackedByteArray) -> void:
	var chiesti := _collezione_in_corso
	_collezione_in_corso = []
	var chiave := codice if esito == HTTPRequest.RESULT_SUCCESS else 0
	var risposta: Variant = JSON.parse_string(corpo.get_string_from_utf8()) if chiave == 200 else null
	if not risposta is Dictionary or not risposta.get("data") is Array:
		errori[chiave] = int(errori.get(chiave, 0)) + 1
		if chiave == 429:
			_fermo_fino_ms = Time.get_ticks_msec() + FERMO_429_MS
			print("[illustrazioni] Scryfall chiede di rallentare (429): pausa di %d s" % (FERMO_429_MS / 1000))
			_richiedi(chiesti)
		elif chiave in RIFIUTI and chiesti.size() > 1:
			# Una carta che Scryfall rifiuta non deve lasciare senza immagine le altre 74: si chiedono meno per volta
			_per_collezione = maxi(1, chiesti.size() / 2)
			_richiedi(chiesti)
		elif chiave in RIFIUTI:
			_rinuncia(chiesti)
		else:
			_riprova_collezione(chiesti)
		return
	_tentativi_collezione = 0
	_per_collezione = mini(PER_COLLEZIONE, _per_collezione * 2)
	var carte := {}  # «set/numero» → carta di Scryfall
	for c in risposta["data"]:
		if c is Dictionary:
			carte["%s/%s" % [str(c.get("set", "")).to_lower(), str(c.get("collector_number", "")).to_lower()]] = c
	for percorso in chiesti:
		var id := identificatore(percorso)
		var carta: Variant = carte.get("%s/%s" % [id["set"].to_lower(), id["collector_number"].to_lower()])
		var indirizzi := indirizzi_di(carta, percorso.ends_with("face=back"))
		var in_sottofondo := _risolvendo.erase(percorso)
		_indirizzo_arrivato(percorso, indirizzo_fra(indirizzi, RITAGLIO), in_sottofondo)
		_indirizzo_arrivato(intera(percorso), indirizzo_fra(indirizzi, INTERA), in_sottofondo)


## Un'immagine ha il suo indirizzo («» se Scryfall non ce l'ha): va in coda se serve adesso o in sottofondo.
func _indirizzo_arrivato(percorso: String, indirizzo: String, in_sottofondo: bool) -> void:
	var subito := _senza_indirizzo.erase(percorso)
	if indirizzo != "":
		_diretti[percorso] = indirizzo
	if subito:
		if indirizzo != "":
			_coda.append(percorso)
		else:
			_in_coda.erase(percorso)
			_senza_immagine(percorso, "Scryfall non ha l'indirizzo")
	elif in_sottofondo and not _in_coda.has(percorso) and not _memoria.has(percorso) and not _fallite.has(percorso) \
			and not FileAccess.file_exists(file_di(percorso)):
		if indirizzo != "":
			_in_coda[percorso] = true
			_bassa[percorso] = true
			_coda_bassa.append(percorso)
		else:
			sfondo_fatte += 1
			_senza_immagine(percorso, "Scryfall non ha l'indirizzo")


func _senza_immagine(percorso: String, perche: String) -> void:
	print("[illustrazioni] niente immagine per %s (%s)" % [percorso, perche])
	_fallite[percorso] = true


## Le carte di una richiesta andata male tornano in testa alla coda da cui venivano.
func _richiedi(chiesti: Array) -> void:
	var subito := chiesti.filter(func(p: String) -> bool: return _senza_indirizzo.has(p) or _senza_indirizzo.has(intera(p)))
	_da_chiedere = subito + _da_chiedere
	_da_risolvere = chiesti.filter(func(p: String) -> bool: return not subito.has(p)) + _da_risolvere


## Errore di /cards/collection: si riprova più tardi, e dopo TENTATIVI quelle carte restano senza illustrazione.
func _riprova_collezione(chiesti: Array) -> void:
	_tentativi_collezione += 1
	if _tentativi_collezione < TENTATIVI:
		_ultima_collezione_ms = Time.get_ticks_msec() + ATTESA_COLLEZIONE_MS * _tentativi_collezione
		_richiedi(chiesti)
		return
	_tentativi_collezione = 0
	_rinuncia(chiesti)


## Queste carte restano senza illustrazione fino al prossimo avvio.
func _rinuncia(chiesti: Array) -> void:
	for percorso in chiesti:
		var in_sottofondo := _risolvendo.erase(percorso)
		_indirizzo_arrivato(percorso, "", in_sottofondo)
		_indirizzo_arrivato(intera(percorso), "", in_sottofondo)


## Gli indirizzi delle immagini di una carta di Scryfall: quelli della carta o, per le carte a due facce,
## quelli della faccia chiesta. {} se non ci sono.
static func indirizzi_di(carta: Variant, retro: bool) -> Dictionary:
	if not carta is Dictionary:
		return {}
	var facce: Variant = carta.get("card_faces")
	if facce is Array and facce.size() >= 2 and facce[0] is Dictionary and facce[0].get("image_uris") is Dictionary:
		var faccia: Dictionary = facce[1 if retro else 0]
		return faccia.get("image_uris", {}) if faccia.get("image_uris") is Dictionary else {}
	return carta.get("image_uris", {}) if carta.get("image_uris") is Dictionary else {}


static var _da_scryfall: RegEx


## Il primo indirizzo fra questi nomi che porta a un server di immagini di Scryfall, "" se non c'è.
static func indirizzo_fra(indirizzi: Dictionary, nomi: Array) -> String:
	if _da_scryfall == null:
		_da_scryfall = RegEx.create_from_string(IMMAGINI)
	for nome in nomi:
		var indirizzo := str(indirizzi.get(nome, ""))
		if _da_scryfall.search(indirizzo) != null:
			return indirizzo
	return ""


func _finita(esito: int, codice: int, _intestazioni_r: PackedStringArray, corpo: PackedByteArray, http: HTTPRequest) -> void:
	var percorso: String = _in_corso.get(http, "")
	_in_corso.erase(http)
	_liberi.append(http)
	var subito: bool = http.get_meta("subito", false)
	if subito:
		_subito_in_corso -= 1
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
			_rimetti(percorso, subito, true)
			return
		if chiave == 0 or chiave == 408 or chiave >= 500:
			_tentativi[percorso] = int(_tentativi.get(percorso, 0)) + 1
			if int(_tentativi[percorso]) < TENTATIVI:
				_rimetti(percorso, subito, false)
				return
		_senza_immagine(percorso, "esito %d, codice %d" % [esito, codice])
		_in_coda.erase(percorso)
		if not subito:
			sfondo_fatte += 1
		return
	_in_coda.erase(percorso)
	DirAccess.make_dir_recursive_absolute(CARTELLA)
	var f := FileAccess.open(file_di(percorso), FileAccess.WRITE)
	if f != null:
		f.store_buffer(corpo)
		f.close()
	scaricate += 1
	byte_scaricati += corpo.size()
	if not subito:
		sfondo_fatte += 1
		# In sottofondo l'immagine va solo sul disco: tenerle tutte in memoria riempirebbe la RAM
		if not _memoria.has(percorso):
			return
	_memoria[percorso] = trama_da(immagine)
	pronta.emit(percorso)


## Una carta da riprovare torna nella sua coda, in testa dopo un «429».
func _rimetti(percorso: String, subito: bool, in_testa: bool) -> void:
	var coda := _coda if subito else _coda_bassa
	if in_testa:
		coda.push_front(percorso)
	else:
		coda.append(percorso)
	if not subito:
		_bassa[percorso] = true


static var _forma: RegEx


## Solo percorsi della forma che manda il ponte (ritaglio o carta intera): niente indirizzi arbitrari.
static func valido(percorso: String) -> bool:
	if _forma == null:
		_forma = RegEx.create_from_string("^[a-z0-9]+/[^/?#\\s]+/en\\?format=image&version=(art_crop|normal)(&face=(front|back))?$")
	return _forma.search(percorso) != null


## Nome del file in cache: leggibile e senza caratteri vietati da Windows. La carta intera ha «_intera» in fondo.
## Finisce sempre in «.jpg», anche quando dentro c'è un WebP: così le immagini già scaricate restano valide. Il formato
## lo dice il contenuto (immagine_da), non il nome.
static func file_di(percorso: String) -> String:
	var nome := percorso.get_slice("?", 0).replace("/", "_")
	var faccia := "_retro" if percorso.ends_with("face=back") else ""
	var tipo := "_intera" if percorso.contains("version=normal") else ""
	var pulito := ""
	for ch in nome:
		pulito += ch if (ch.is_valid_identifier() or ch.is_valid_int() or ch in ["-", "_"]) else "~"
	return CARTELLA.path_join(pulito + faccia + tipo + ".jpg")


static func immagine_da(corpo: PackedByteArray) -> Image:
	# Si guarda la firma del file prima di leggerlo: dati sbagliati non arrivano al lettore di Godot
	if corpo.size() < 8:
		return null
	var inizio := Time.get_ticks_usec()
	var immagine := Image.new()
	var ok := FAILED
	if corpo[0] == 0xFF and corpo[1] == 0xD8 and corpo[2] == 0xFF:
		ok = immagine.load_jpg_from_buffer(corpo)
	elif corpo[0] == 0x89 and corpo[1] == 0x50 and corpo[2] == 0x4E and corpo[3] == 0x47:
		ok = immagine.load_png_from_buffer(corpo)
	elif corpo.size() >= 12 and corpo.slice(0, 4).get_string_from_ascii() == "RIFF" and corpo.slice(8, 12).get_string_from_ascii() == "WEBP":
		ok = immagine.load_webp_from_buffer(corpo)
	Tempi.costa("immagini", inizio)
	return immagine if ok == OK and not immagine.is_empty() else null


## La trama con le copie rimpicciolite (mipmap): senza, una carta di 488 pixel disegnata larga 100 perde righe a caso
## e il suo testo esce sgranato (prova del responsabile del 23/12/2026).
static func trama_da(immagine: Image) -> ImageTexture:
	immagine.generate_mipmaps()
	return ImageTexture.create_from_image(immagine)


## Fra due copie rimpicciolite sceglie un po' prima quella più grande (-0,5): da sole le mipmap sono morbide, così
## il testo resta nitido. Misurato il 23/12/2026 a 1366×768 e in QHD contro la riduzione ideale.
const NITIDEZZA := "shader_type canvas_item;\nvoid fragment() {\n\tCOLOR = texture(TEXTURE, UV, -0.5);\n}\n"
static var _materiale: ShaderMaterial


## Mette l'immagine di una carta in un riquadro, nitida anche se molto rimpicciolita. Usarla sempre al posto di
## «texture = …» per le immagini di trama().
static func metti(riquadro: TextureRect, t: Texture2D) -> void:
	if _materiale == null:
		_materiale = ShaderMaterial.new()
		_materiale.shader = Shader.new()
		_materiale.shader.code = NITIDEZZA
	riquadro.texture = t
	riquadro.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	riquadro.material = _materiale


static func _carica(file: String) -> Texture2D:
	if not FileAccess.file_exists(file):
		return null
	var immagine := immagine_da(FileAccess.get_file_as_bytes(file))
	return trama_da(immagine) if immagine != null else null
