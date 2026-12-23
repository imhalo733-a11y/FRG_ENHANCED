## Collegamento WebSocket al ponte (protocol/README.md).
## Riprova da solo finché il ponte non risponde; consegna ogni messaggio già letto dal JSON
## e, dalla Fase 4, manda al ponte i comandi e le risposte del giocatore.
class_name Connessione
extends Node

signal messaggio(m: Dictionary)
signal stato_cambiato(testo: String)

const VERSIONE_PROTOCOLLO := 1

var indirizzo := "ws://127.0.0.1:8765"
var _ws := WebSocketPeer.new()
var _collegato := false
var _attesa := 0.0
var _finito := false


func _ready() -> void:
	_prova_a_collegarti()


## Dopo il messaggio «fine» il client non cerca più di ricollegarsi.
func chiudi() -> void:
	_finito = true
	_ws.close()


## Fa avanzare il collegamento fuori da _process: all'uscita, per mandare la chiusura al ponte del pacchetto.
func aggiorna() -> void:
	_ws.poll()


## Manda un messaggio al ponte con la busta del protocollo. Restituisce false se il ponte non c'è.
func collegato() -> bool:
	return _ws.get_ready_state() == WebSocketPeer.STATE_OPEN


func invia(tipo: String, dati: Dictionary) -> bool:
	if _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		push_warning("Messaggio non inviato, ponte non collegato: " + tipo)
		return false
	_ws.send_text(JSON.stringify({"v": VERSIONE_PROTOCOLLO, "tipo": tipo, "dati": dati}))
	return true


func _prova_a_collegarti() -> void:
	_ws = WebSocketPeer.new()
	# Lo stato completo di una partita può superare i 64 KB predefiniti
	_ws.inbound_buffer_size = 8 * 1024 * 1024
	_ws.max_queued_packets = 4096
	var errore := _ws.connect_to_url(indirizzo)
	if errore != OK:
		stato_cambiato.emit("Il gioco non parte (errore %d)" % errore)
	else:
		stato_cambiato.emit("Avvio del gioco…")


func _process(delta: float) -> void:
	_ws.poll()
	var stato := _ws.get_ready_state()
	if stato == WebSocketPeer.STATE_OPEN:
		if not _collegato:
			_collegato = true
			stato_cambiato.emit("")
		if _ws.get_available_packet_count() > 0:
			var inizio := Time.get_ticks_usec()
			while _ws.get_available_packet_count() > 0:
				_leggi(_ws.get_packet().get_string_from_utf8())
			Tempi.costa("messaggi", inizio)
	elif stato == WebSocketPeer.STATE_CLOSED:
		if _collegato:
			_collegato = false
			stato_cambiato.emit("Collegamento perso")
		if not _finito:
			_attesa += delta
			if _attesa >= 1.0:
				_attesa = 0.0
				_prova_a_collegarti()


func _leggi(testo: String) -> void:
	var dati: Variant = JSON.parse_string(testo)
	if typeof(dati) != TYPE_DICTIONARY:
		push_error("Messaggio non valido dal ponte: " + testo.left(200))
		return
	if int(dati.get("v", -1)) != VERSIONE_PROTOCOLLO:
		push_error("Versione del protocollo sconosciuta: %s" % str(dati.get("v")))
		return
	messaggio.emit(dati)
