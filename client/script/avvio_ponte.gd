## Pacchetto «clicchi e giochi» per Windows (16/12/2026, docs/PACCHETTO.md).
##
## Nel pacchetto il client esportato si chiama GIOCA.exe e accanto ha la cartella «gioco», con dentro un Java ridotto,
## il ponte e i dati delle carte di Forge. Questo nodo, all'avvio, legge «gioco/ponte.cfg» e avvia da solo il ponte,
## senza finestre nere; mentre il ponte si prepara dice alla schermata d'avvio (schermata_avvio.gd) a che punto è; se
## qualcosa manca o il ponte si chiude un cartello dice che cosa fare; quando il client si chiude, chiude anche il ponte.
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
const REGISTRO_AVVIO := "ponte-avvio.log"  ## la console del ponte (-Dfrg.console in ponte.cfg)
const LEGGI_OGNI_MS := 100
const FILE_IMPOSTAZIONI := "user://impostazioni.cfg"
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
## La rosa che si riempie di luce. Non c'è più quando il menu si è aperto.
var schermata: SchermataAvvio
## Vero quando gli amici sono al tavolo di questo PC (Fase 9): prima di spegnere il ponte gli si dà il tempo di salutarli.
var ci_sono_amici := func() -> bool: return false
var _connessione: Connessione
var _pid := -1
var _avvio_ms := 0
var _avvio_unix := 0.0
var _registro_di_prima := 0  ## quando è stato scritto il registro d'avvio della volta scorsa
var _letto_ms := 0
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
			+ "e apri GIOCA.exe dalla cartella estratta, non da dentro lo zip.")
		return
	var java := _nativo(gioco.path_join(String(cfg.get_value("ponte", "java", ""))))
	if not FileAccess.file_exists(java):
		_mostra("Il pacchetto è incompleto",
			"Manca una parte del gioco. Estrai di nuovo tutto lo zip in una cartella nuova e riprova. "
			+ "Se succede ancora, manda a Dani una foto di questa finestra.")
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
	_registro_di_prima = FileAccess.get_modified_time(_registro_avvio())
	_pid = OS.create_process(java, argomenti)
	print("[pacchetto] ponte avviato (pid %d): %s %s" % [_pid, java, " ".join(argomenti)])
	if _pid < 0:
		_mostra("Il gioco non riesce a partire",
			"Windows non ha avviato una parte del gioco. Forse l'antivirus la blocca: "
			+ "prova a riaprire GIOCA.exe. Se succede ancora, manda a Dani una foto di questa finestra.")
		return
	if _c_e_schermata():
		schermata.avanzamento = Avanzamento.new(_avvio_ms, _durata_di_prima())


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
			if esito == Scadenza.Esito.SCADUTA_SENZA_RETE else ""))
	return false


func _process(_delta: float) -> void:
	if _connessione == null or _uscita:
		return
	if _connessione.collegato():
		if not _collegato_almeno_una_volta:
			_leggi_registro(true)  # le ultime righe: il ponte apre il collegamento appena le ha scritte
		_collegato_almeno_una_volta = true
		_chiuso_ms = -1
		_avvisato = false
		visible = false
		return
	if _pid < 0:
		return
	if OS.is_process_running(_pid):
		_leggi_registro()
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
			+ "la cartella «registri» che trovi accanto a GIOCA.exe: dentro ci sono il registro della partita e ponte-avvio.log.")
	else:
		_mostra("Il gioco non è partito",
			"Chiudi questa finestra e riapri GIOCA.exe. Se succede ancora, manda "
			+ "a Dani il file «ponte-avvio.log» che trovi nella cartella «registri» accanto a GIOCA.exe.")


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


func _registro_avvio() -> String:
	return cartella.path_join(CARTELLA_REGISTRI).path_join(REGISTRO_AVVIO)


func _c_e_schermata() -> bool:
	return is_instance_valid(schermata) and not schermata.is_queued_for_deletion()


## A che punto è il ponte. Il registro della volta scorsa non si apre mai: il ponte, appena parte, gli cambia nome, e
## Windows non lo lascia fare se qualcuno lo sta leggendo.
func _leggi_registro(subito := false) -> void:
	var ora := Time.get_ticks_msec()
	if not _c_e_schermata() or (ora - _letto_ms < LEGGI_OGNI_MS and not subito):
		return
	_letto_ms = ora
	if FileAccess.get_modified_time(_registro_avvio()) > _registro_di_prima:
		schermata.avanzamento.leggi(_registro_avvio(), ora)


## Il menu è pronto: si ricorda quanto c'è voluto, per far andare la luce al passo giusto la prossima volta.
func pronto() -> void:
	if _pid < 0:
		return
	var secondi := (Time.get_ticks_msec() - _avvio_ms) / 1000.0
	print("[pacchetto] avvio: menu dopo %.1f s" % secondi)
	# Se ha risposto un ponte rimasto aperto da prima il tempo non vuol dire niente
	if OS.get_cmdline_user_args().has("--prova") or schermata.avanzamento.tappa != Avanzamento.Tappa.MAZZI:
		return
	var cfg := ConfigFile.new()
	cfg.load(FILE_IMPOSTAZIONI)
	cfg.set_value("avvio", "secondi", secondi)
	cfg.save(FILE_IMPOSTAZIONI)


static func _durata_di_prima() -> float:
	var cfg := ConfigFile.new()
	return float(cfg.get_value("avvio", "secondi", 0.0)) if cfg.load(FILE_IMPOSTAZIONI) == OK else 0.0


## Il cartello che dice che cosa non va e che cosa fare. Dietro la rosa si spegne, se c'è ancora.
func _mostra(titolo: String, testo: String) -> void:
	_titolo.text = titolo
	_titolo.add_theme_color_override("font_color", Stile.MENU_AVVISO)
	_testo.text = testo
	visible = true
	if _c_e_schermata():
		schermata.spegni()
	Schermo.mostra_la_x()  # il cartello dice di chiudere la finestra
	if is_inside_tree():
		move_to_front()
	print("[pacchetto] %s %s" % [titolo, testo])
	# Nelle prove automatiche (--prova) nessuno legge il cartello: si esce con il codice 3
	if is_inside_tree() and OS.get_cmdline_user_args().has("--prova"):
		get_tree().quit.call_deferred(3)


## Su Windows le barre rovesciate, come le vogliono Windows e il classpath di Java.
static func _nativo(percorso: String) -> String:
	return percorso.replace("/", "\\") if OS.get_name() == "Windows" else percorso
