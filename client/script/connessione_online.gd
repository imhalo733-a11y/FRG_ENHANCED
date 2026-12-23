## Il collegamento con il tavolo di un amico (Fase 9, Issue #138). Per il resto del gioco è una Connessione come quella
## con il ponte di casa: stessi messaggi, stessi segnali. Cambia come ci si arriva: si provano insieme tutti gli
## indirizzi dell'invito (la stessa casa, Internet, Tailscale) e si entra dal primo che risponde; ogni messaggio è
## cifrato con la chiave dell'invito. Caduto il collegamento non si riprova: il posto a metà partita è perso.
class_name ConnessioneOnline
extends Connessione

## Il collegamento è finito, o non è mai cominciato. «codice»: uno di quelli qui sotto, 0 se il tavolo non risponde.
signal chiusa(codice: int)

## Gli stessi codici di ServerAmici.java
const PIENO := 4001
const VERSIONE_DIVERSA := 4002
const CHIAVE_SBAGLIATA := 4003
const TOLTO := 4004
const TAVOLO_CHIUSO := 4005

const ATTESA_SECONDI := 10.0
## Ogni quanto chiedere al tavolo se c'è ancora: Godot chiude se prima della domanda dopo non arriva risposta.
const BATTITO_SECONDI := 12.0

var invito: Invito
## «entra»: il nome e la versione del gioco.
var ingresso := {}

## Un tentativo per ogni indirizzo: {"ws", "sale", "cifra"}
var _strade: Array = []
var _viva := {}  # quella da cui si sta entrando, o si è entrati
var _entrato := false
var _passati := 0.0


func _ready() -> void:
	for i in invito.indirizzi:
		var ws := WebSocketPeer.new()
		ws.inbound_buffer_size = 8 * 1024 * 1024
		ws.max_queued_packets = 4096
		ws.heartbeat_interval = BATTITO_SECONDI
		if ws.connect_to_url("ws://%s:%d" % [i, invito.porta]) == OK:
			_strade.append({"ws": ws, "sale": PackedByteArray(), "cifra": null})


func chiudi() -> void:
	_finito = true
	for s in _strade:
		(s["ws"] as WebSocketPeer).close()


func aggiorna() -> void:
	for s in _strade:
		(s["ws"] as WebSocketPeer).poll()


func collegato() -> bool:
	return _entrato and (_viva["ws"] as WebSocketPeer).get_ready_state() == WebSocketPeer.STATE_OPEN


func invia(tipo: String, dati: Dictionary) -> bool:
	if not collegato():
		push_warning("Messaggio non inviato, tavolo non collegato: " + tipo)
		return false
	_manda(tipo, dati)
	return true


func _manda(tipo: String, dati: Dictionary) -> void:
	var testo := JSON.stringify({"v": VERSIONE_PROTOCOLLO, "tipo": tipo, "dati": dati})
	(_viva["ws"] as WebSocketPeer).send((_viva["cifra"] as CifraOnline).chiudi(testo))


func _process(delta: float) -> void:
	aggiorna()
	if _finito:
		return
	if not _entrato:
		_passati += delta
		if _passati > ATTESA_SECONDI:
			_termina(0)
			return
	for s in _strade.duplicate():
		_segui(s)
		if _finito:
			return
	if _strade.is_empty():
		_termina(0)


func _segui(s: Dictionary) -> void:
	var ws: WebSocketPeer = s["ws"]
	if ws.get_ready_state() == WebSocketPeer.STATE_OPEN and (s["sale"] as PackedByteArray).is_empty():
		s["sale"] = Crypto.new().generate_random_bytes(CifraOnline.SALE)
		ws.send(s["sale"])
	# I messaggi arrivati prima della chiusura valgono ancora: il «fine» di una partita, per esempio
	while ws.get_available_packet_count() > 0 and not _finito:
		var b := ws.get_packet()
		if s["cifra"] == null:
			if b.size() != CifraOnline.SALE:
				_togli(s)
				return
			s["cifra"] = CifraOnline.new(invito.chiave, s["sale"], b)
		elif s == _viva:
			var testo := (s["cifra"] as CifraOnline).apri(b)
			if testo == "":
				_togli(s)
				return
			if not _entrato:
				_entrato = true
				for altra in _strade.duplicate():
					if altra != s:
						_togli(altra)
			_leggi(testo)
	if _viva.is_empty() and s["cifra"] != null:
		_viva = s
		_manda("entra", ingresso)
	if ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		var codice := ws.get_close_code()
		if s == _viva and (_entrato or codice in [PIENO, VERSIONE_DIVERSA]):
			_termina(codice if codice >= 4000 else 0)
		else:
			_togli(s)  # un altro PC con la stessa porta, o nessuno: restano gli altri indirizzi


func _togli(s: Dictionary) -> void:
	(s["ws"] as WebSocketPeer).close()
	_strade.erase(s)
	if s == _viva:
		_viva = {}
		if _entrato:
			_termina(0)


func _termina(codice: int) -> void:
	chiudi()
	chiusa.emit(codice)
