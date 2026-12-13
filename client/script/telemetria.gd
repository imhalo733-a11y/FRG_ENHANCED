extends RefCounted
class_name Telemetria
## Registro della partita (13/12/2026): il client manda al ponte quello che il tavolo mostra, così il ponte lo
## confronta con Forge, e gli errori dei suoi script. Il ponte scrive tutto nel file della partita
## (cartella «registri» del progetto). Vedi protocol/README.md, «Registro della partita».

## Errori raccolti dal registratore di Godot, in attesa di partire. Il registratore può essere chiamato da
## qualunque thread: si raccoglie qui sotto chiave e si manda dal thread principale.
static var _in_coda: Array = []
static var _chiave := Mutex.new()
static var _installato := false
static var _mandati := 0
const MAX_ERRORI := 200  # per sessione: un errore che si ripete a ogni fotogramma non intasa il ponte


## Ascolta gli errori di Godot (script e motore), una volta sola per sessione.
static func installa() -> void:
	if _installato:
		return
	_installato = true
	OS.add_logger(_Ascolto.new())


## Gli errori arrivati dall'ultima volta, già pronti per il messaggio «erroreClient».
static func errori_nuovi() -> Array:
	_chiave.lock()
	var r := _in_coda.duplicate()
	_in_coda.clear()
	_chiave.unlock()
	return r


class _Ascolto extends Logger:
	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		# Gli avvisi (push_warning, per esempio «ponte non collegato») non sono errori: restano solo in console
		if error_type == ERROR_TYPE_WARNING:
			return
		var testo := rationale if rationale != "" else code
		var dove := "%s:%d" % [file, line]
		# Per un errore di script il punto utile è la riga dello script, non quella del motore
		for bt in script_backtraces:
			if bt != null and bt.get_frame_count() > 0:
				dove = "%s:%d (%s)" % [bt.get_frame_file(0), bt.get_frame_line(0), bt.get_frame_function(0)]
				break
		if function != "" and dove.begins_with(file):
			dove += " " + function
		Telemetria._chiave.lock()
		if Telemetria._mandati < Telemetria.MAX_ERRORI:
			Telemetria._mandati += 1
			Telemetria._in_coda.append({"testo": testo, "dove": dove})
		Telemetria._chiave.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass


## Quello che il tavolo mostra adesso, per il messaggio «controllo».
## zone: id carta → [zona, giocatore] come all'ultimo ridisegno (le carte in lancio hanno zona «Pila»);
## pila: id della carta di ogni riga della pila, dall'alto (null se in quel momento la pila non è disegnata,
## per esempio mentre blocchi o nella mano iniziale); campo: [id, forza, costituzione, danno] delle carte
## scoperte in campo che mostrano forza e costituzione.
static func istantanea(stato: StatoPartita, zone_mostrate: Dictionary, pila_mostrata: Variant) -> Dictionary:
	var zone := {}
	var campo: Array = []
	for c in zone_mostrate:
		var z: Dictionary = zone_mostrate[c]
		var zona := String(z.get("zona", ""))
		if zona == "Library":
			continue
		zone[str(c)] = [zona, int(z.get("chi", -1))]
		if zona != "Battlefield":
			continue
		var s := stato.stato_carta(int(c))
		if s.is_empty() or s.get("Power") == null or s.get("Toughness") == null:
			continue
		var danno: Variant = stato.carta(int(c)).get("Damage")
		campo.append([int(c), int(s.get("Power")), int(s.get("Toughness")), 0 if danno == null else int(danno)])
	return {"n": stato.ultimo_numero(), "zone": zone, "pila": pila_mostrata, "campo": campo,
		"buchi": stato.buchi_nella_numerazione, "fughe": stato.fughe}
