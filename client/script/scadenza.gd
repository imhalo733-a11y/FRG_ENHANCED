## Scadenza del pacchetto per Windows (23/12/2026, docs/PACCHETTO.md): ogni zip funziona per pochi giorni, poi il gioco
## chiede di farsi dare quello nuovo. Così non restano in giro versioni vecchie.
##
## La data sta in «scadenza.cfg», che strumenti/pacchetto/prepara.sh mette dentro GIOCA.pck. Dal progetto aperto con
## Godot (GIOCA.bat, le prove della CI) quel file non c'è e il gioco non scade mai.
##
## Che giorno è oggi si chiede a internet, non al PC: un orologio sbagliato non deve chiudere fuori chi può giocare.
## Senza internet vale l'orologio del PC. Si controlla solo all'apertura: una partita in corso non si interrompe mai.
class_name Scadenza
extends Node

const FILE := "res://scadenza.cfg"
## Lo stesso sito delle illustrazioni: il gioco non contatta nessuno di nuovo. Della risposta si legge solo l'ora.
## «http» e non «https», apposta: per https Godot confronta il certificato del sito con l'orologio del PC, e con
## l'orologio sbagliato rifiuterebbe la risposta proprio quando serve. Senza quel controllo Godot non dice al sito come
## si chiama, e Scryfall rifiuta il collegamento (visto su Windows nella CI). Non si manda niente di privato.
const INDIRIZZO := "http://api.scryfall.com/"
const ATTESA_S := 4.0
## Una data più vecchia di così rispetto alla scadenza è sbagliata: il pacchetto non esisteva ancora (prepara.sh non
## accetta più di 60 giorni). Succede con i router che rispondono al posto di internet con l'orologio azzerato.
const PRIMA_MAX_S := 90 * 86400
const MESI := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

enum Esito { VALIDA, SCADUTA, SCADUTA_SENZA_RETE }


## Quando scade questa copia, in secondi Unix; 0 = mai.
## Per le prove, --prova-scadenza=SECONDI: può solo anticipare la data del pacchetto, mai allungarla.
static func quando(argomenti: PackedStringArray) -> int:
	var fine := 0
	var cfg := ConfigFile.new()
	if cfg.load(FILE) == OK:
		fine = int(cfg.get_value("pacchetto", "scade", 0))
	for a in argomenti:
		if a.begins_with("--prova-scadenza="):
			var prova := int(a.trim_prefix("--prova-scadenza="))
			fine = prova if fine == 0 else mini(fine, prova)
	return fine


## Confronta la scadenza con la data di oggi. Dura al massimo ATTESA_S.
func controlla(fine: int, argomenti: PackedStringArray) -> Esito:
	var indirizzo := INDIRIZZO
	if not OS.has_feature("pacchetto"):  # nel gioco vero l'indirizzo non si cambia
		for a in argomenti:
			if a.begins_with("--prova-data="):
				indirizzo = a.trim_prefix("--prova-data=")
	var oggi := await _data_da_internet(indirizzo)
	var da_internet := oggi >= fine - PRIMA_MAX_S
	if not da_internet:
		oggi = int(Time.get_unix_time_from_system())
	print("[pacchetto] scadenza %s, oggi %s (%s)" % [Time.get_datetime_string_from_unix_time(fine),
		Time.get_datetime_string_from_unix_time(oggi), "da internet" if da_internet else "dal PC"])
	if oggi <= fine:
		return Esito.VALIDA
	return Esito.SCADUTA if da_internet else Esito.SCADUTA_SENZA_RETE


## La data scritta nella risposta del sito, in secondi Unix; 0 se non arriva.
func _data_da_internet(indirizzo: String) -> int:
	var http := HTTPRequest.new()
	http.timeout = ATTESA_S
	http.max_redirects = 0  # basta la prima risposta, anche se manda all'indirizzo https
	add_child(http)
	var data := 0
	if http.request(indirizzo, Illustrazioni._intestazioni("*/*"), HTTPClient.METHOD_HEAD) == OK:
		var risposta: Array = await http.request_completed
		# Anche un rimando (301) o un errore (404, 429, 503) porta la data giusta
		for riga: String in risposta[2]:
			if riga.to_lower().begins_with("date:"):
				data = leggi_data(riga.substr(5))
		if data == 0:
			print("[pacchetto] la data da internet non è arrivata (esito %d, risposta %d)" % [risposta[0], risposta[1]])
	http.queue_free()
	return data


## «Wed, 23 Dec 2026 08:00:33 GMT» in secondi Unix; 0 se è scritta in un altro modo.
static func leggi_data(testo: String) -> int:
	var p := testo.strip_edges().split(" ", false)
	if p.size() != 6 or p[5] != "GMT" or not MESI.has(p[2]):
		return 0
	var ora := p[4].split(":")
	if ora.size() != 3:
		return 0
	for n: String in [p[1], p[3], ora[0], ora[1], ora[2]]:
		if not n.is_valid_int():
			return 0
	return int(Time.get_unix_time_from_datetime_dict({"year": int(p[3]), "month": MESI.find(p[2]) + 1, "day": int(p[1]),
		"hour": int(ora[0]), "minute": int(ora[1]), "second": int(ora[2])}))
