## Pacchetto «clicchi e giochi» per Windows (16/12/2026, docs/PACCHETTO.md).
##
## Nel pacchetto il client esportato si chiama GIOCA.exe e accanto ha la cartella «gioco», con dentro un Java ridotto,
## il ponte e i dati delle carte di Forge. Questo nodo, all'avvio, legge «gioco/ponte.cfg» e avvia da solo il ponte,
## senza finestre nere; mentre il ponte si prepara mostra un cartello al centro; se qualcosa manca o il ponte si
## chiude dice che cosa fare; quando il client si chiude, chiude anche il ponte.
##
## Si attiva solo nel gioco esportato con il modello «Windows» di strumenti/pacchetto/modello-windows.cfg (funzione «pacchetto»).
## Dal progetto aperto con Godot (GIOCA.bat sul PC di sviluppo, le prove della CI) non fa nulla, salvo con
## l'argomento di prova --pacchetto=CARTELLA, che finge un pacchetto in quella cartella.
##
## Prima di tutto controlla che lo zip non sia scaduto (scadenza.gd): se lo è, lo dice e non avvia niente.
class_name AvvioPonte
extends Control

const CARTELLA_GIOCO := "gioco"
const CONFIGURAZIONE := "ponte.cfg"
const CARTELLA_REGISTRI := "registri"
## All'uscita durante una partita: quanto aspettare che il ponte abbandoni e chiuda il registro prima di fermarlo
const ATTESA_CHIUSURA_MS := 3000
const SALUTI_MS := 1500
## Se il ponte si chiude prima del collegamento si aspetta ancora un attimo prima di dirlo
const TOLLERANZA_MS := 3000
## La memoria che Java può usare, in MB: un quarto di quella del PC, fra questi due estremi (misure in docs/PACCHETTO.md).
## Se Windows non dice quanta ne ha il PC si resta al valore provato su tutti
const MEMORIA_MINIMA := 900
const MEMORIA_MASSIMA := 2048
const MEMORIA_SE_IGNOTA := 1200
const RIQUADRO := Rect2(400, 360, 640, 180)

## La cartella del pacchetto (quella di GIOCA.exe).
var cartella := ""
## Vero quando gli amici sono al tavolo di questo PC (Fase 9): prima di spegnere il ponte gli si dà il tempo di salutarli.
var ci_sono_amici := func() -> bool: return false
var _connessione: Connessione
var _pid := -1
var _avvio_ms := 0
var _avvio_unix := 0.0
var _chiuso_ms := -1
var _avvisato := false
var _collegato_almeno_una_volta := false
var _uscita := false
var _titolo: Label
var _testo: Label


## La cartella del pacchetto, se il client deve avviare il ponte da sé: quella di GIOCA.exe nel gioco esportato come
## pacchetto, o quella di --pacchetto= nelle prove. Vuota altrimenti.
static func cartella_pacchetto(argomenti: PackedStringArray) -> String:
	for a in argomenti:
		if a.begins_with("--pacchetto="):
			return a.trim_prefix("--pacchetto=").simplify_path()
	if OS.has_feature("pacchetto"):
		return OS.get_executable_path().get_base_dir()
	return ""


func _init() -> void:
	Pezzi.al_centro(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fondo := Pezzi.riquadro(RIQUADRO, Stile.OTTONE)
	# Pieno: attraverso si leggeva «In attesa della partita» del tavolo, sotto le parole del cartello
	fondo.add_theme_stylebox_override("panel", Pezzi.stile(Stile.TAVOLO_PANNELLO, Stile.OTTONE, Stile.RAGGIO_FINESTRA_3D))
	add_child(fondo)
	_titolo = Pezzi.testo("", Stile.MENU_NOME, Stile.OTTONE_CHIARO, Stile.TITOLO)
	_titolo.position = RIQUADRO.position + Vector2(36, 28)
	_titolo.size = Vector2(RIQUADRO.size.x - 72, 38)
	add_child(_titolo)
	_testo = Pezzi.paragrafo("", Stile.MENU_RIGA, Stile.TAVOLO_TESTO, RIQUADRO.position + Vector2(36, 76), RIQUADRO.size.x - 72.0)
	add_child(_testo)
	visible = false


## Avvia il ponte del pacchetto. «extra» si aggiunge ai suoi argomenti (prove: --ponte-argomenti=).
func avvia(dove: String, connessione: Connessione, extra: PackedStringArray) -> void:
	cartella = dove
	_connessione = connessione
	if not await _non_scaduta():
		return
	_avvio_ms = Time.get_ticks_msec()
	_avvio_unix = Time.get_unix_time_from_system()
	var gioco := cartella.path_join(CARTELLA_GIOCO)
	var cfg := ConfigFile.new()
	if cfg.load(gioco.path_join(CONFIGURAZIONE)) != OK:
		# Il caso tipico: GIOCA.exe aperto da dentro lo zip, che Windows copia da solo in una cartella temporanea
		_mostra("Manca la cartella «gioco»",
			"GIOCA.exe da solo non basta. Chiudi questa finestra, fai clic destro sullo zip, scegli «Estrai tutto…» "
			+ "e apri GIOCA.exe dalla cartella estratta, non da dentro lo zip.", true)
		return
	var java := _nativo(gioco.path_join(String(cfg.get_value("ponte", "java", ""))))
	if not FileAccess.file_exists(java):
		_mostra("Il pacchetto è incompleto",
			"Manca una parte del gioco. Estrai di nuovo tutto lo zip in una cartella nuova e riprova. "
			+ "Se succede ancora, manda a Dani una foto di questa finestra.", true)
		return
	var argomenti := PackedStringArray()
	var memoria_pc := _memoria_pc(OS.get_cmdline_user_args())
	var memoria := memoria_per_java(memoria_pc)
	print("[pacchetto] memoria del PC %d MB, a Java al massimo %d MB" % [memoria_pc, memoria])
	for a in cfg.get_value("ponte", "argomenti", []):
		var s := String(a).replace("{memoria}", str(memoria))
		if s.contains("{gioco}") or s.contains("{pacchetto}"):
			s = _nativo(s.replace("{gioco}", gioco).replace("{pacchetto}", cartella))
		argomenti.append(s)
	argomenti.append_array(extra)
	DirAccess.make_dir_recursive_absolute(cartella.path_join(CARTELLA_REGISTRI))
	_pid = OS.create_process(java, argomenti)
	print("[pacchetto] ponte avviato (pid %d): %s %s" % [_pid, java, " ".join(argomenti)])
	if _pid < 0:
		_mostra("Il gioco non riesce a partire",
			"Windows non ha avviato una parte del gioco. Forse l'antivirus la blocca: "
			+ "prova a riaprire GIOCA.exe. Se succede ancora, manda a Dani una foto di questa finestra.", true)
		return
	_mostra("Preparo il gioco…",
		"La prima volta può volerci un minuto.", false)


## Quanta memoria dare al massimo a Java su un PC che ne ha «memoria_pc» MB (0 se non si sa).
static func memoria_per_java(memoria_pc: int) -> int:
	if memoria_pc <= 0:
		return MEMORIA_SE_IGNOTA
	return clampi(memoria_pc / 4, MEMORIA_MINIMA, MEMORIA_MASSIMA)


## La memoria del PC in MB, o quella finta di --prova-memoria= nelle prove. 0 se il sistema non la dice.
static func _memoria_pc(argomenti: PackedStringArray) -> int:
	for a in argomenti:
		if a.begins_with("--prova-memoria="):
			return int(a.trim_prefix("--prova-memoria="))
	return maxi(0, int(OS.get_memory_info().get("physical", 0)) / 1048576)


## Vero se questa copia si può ancora usare. Finché non si sa, il client non si collega a nessun ponte (potrebbe essercene
## uno rimasto aperto da un'altra copia); se è scaduta non si collega più.
func _non_scaduta() -> bool:
	var argomenti := OS.get_cmdline_user_args()
	var fine := Scadenza.quando(argomenti)
	if fine == 0:
		return true
	_mostra("Preparo il gioco…", "", false)
	_connessione.set_process(false)
	var scadenza := Scadenza.new()
	add_child(scadenza)
	var esito := await scadenza.controlla(fine, argomenti)
	scadenza.queue_free()
	if _uscita:  # finestra chiusa mentre si aspettava la risposta
		return false
	if esito == Scadenza.Esito.VALIDA:
		_connessione.set_process(true)
		return true
	_connessione.stato_cambiato.emit("")  # via «Avvio del gioco…» in basso
	_mostra("Questa versione è scaduta", "Chiedi a Dani quella nuova. I tuoi mazzi restano."
		+ ("\nSe la data del PC è sbagliata, collegati a internet e riapri il gioco."
			if esito == Scadenza.Esito.SCADUTA_SENZA_RETE else ""), true)
	return false


func _process(_delta: float) -> void:
	if _connessione == null or _uscita:
		return
	if _connessione.collegato():
		_collegato_almeno_una_volta = true
		_chiuso_ms = -1
		_avvisato = false
		visible = false
		return
	if _pid < 0:
		return
	if OS.is_process_running(_pid):
		if visible and not _collegato_almeno_una_volta:
			_aggiorna_attesa()
		return
	# Il ponte non c'è più e il client non è collegato: si aspetta un attimo (magari risponde un ponte rimasto
	# aperto da prima), poi lo si dice una volta sola
	if _chiuso_ms < 0:
		_chiuso_ms = Time.get_ticks_msec()
	if _avvisato or Time.get_ticks_msec() - _chiuso_ms < TOLLERANZA_MS:
		return
	_avvisato = true
	print("[pacchetto] il ponte si è chiuso (pid %d)" % _pid)
	if _collegato_almeno_una_volta:
		_mostra("Il gioco si è fermato",
			"Chiudi questa finestra e riapri GIOCA.exe. Poi manda a Dani "
			+ "la cartella «registri» che trovi accanto a GIOCA.exe: dentro ci sono il registro della partita e ponte-avvio.log.", true)
	else:
		_mostra("Il gioco non è partito",
			"Chiudi questa finestra e riapri GIOCA.exe. Se succede ancora, manda "
			+ "a Dani il file «ponte-avvio.log» che trovi nella cartella «registri» accanto a GIOCA.exe.", true)


## Chiudendo la finestra (la X, «Esci» del menu, la fine di una prova) si chiude anche il ponte.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		chiudi_ponte()


## Stacca il client; durante una partita aspetta che il ponte abbandoni e chiuda il registro; poi ferma il ponte.
func chiudi_ponte() -> void:
	if _uscita:
		return
	_uscita = true
	if _pid < 0 or not OS.is_process_running(_pid):
		return
	if _connessione != null:
		_connessione.chiudi()
	var fine := Time.get_ticks_msec() + ATTESA_CHIUSURA_MS
	var saluti := Time.get_ticks_msec() + (SALUTI_MS if ci_sono_amici.call() else 0)
	while OS.is_process_running(_pid) and Time.get_ticks_msec() < fine and (Time.get_ticks_msec() < saluti or _registro_aperto()):
		if _connessione != null:
			_connessione.aggiorna()
		OS.delay_msec(50)
	if OS.is_process_running(_pid):
		OS.kill(_pid)
	print("[pacchetto] ponte chiuso all'uscita (pid %d)" % _pid)


## Vero se il ponte sta scrivendo il registro di una partita di questa apertura (file «…_in-corso.txt»).
func _registro_aperto() -> bool:
	var dir := cartella.path_join(CARTELLA_REGISTRI)
	for nome in DirAccess.get_files_at(dir):
		if nome.ends_with("_in-corso.txt") and FileAccess.get_modified_time(dir.path_join(nome)) >= int(_avvio_unix) - 1:
			return true
	return false


func _aggiorna_attesa() -> void:
	var secondi := (Time.get_ticks_msec() - _avvio_ms) / 1000
	if secondi >= 5:
		_titolo.text = ("Preparo il gioco… %d s" if secondi < 90 else "Ancora un momento… %d s") % secondi


func _mostra(titolo: String, testo: String, errore: bool) -> void:
	_titolo.text = titolo
	_titolo.add_theme_color_override("font_color", Stile.MENU_AVVISO if errore else Stile.OTTONE_CHIARO)
	_testo.text = testo
	visible = true
	if errore:
		Schermo.mostra_la_x()  # il cartello dice di chiudere la finestra
	if is_inside_tree():
		move_to_front()
	print("[pacchetto] %s %s" % [titolo, testo])
	# Nelle prove automatiche (--prova) nessuno legge il cartello: si esce con il codice 3
	if errore and is_inside_tree() and OS.get_cmdline_user_args().has("--prova"):
		get_tree().quit.call_deferred(3)


## Su Windows le barre rovesciate, come le vogliono Windows e il classpath di Java.
static func _nativo(percorso: String) -> String:
	return percorso.replace("/", "\\") if OS.get_name() == "Windows" else percorso
