## Tavolo secondo docs/MOCKUP_TAVOLO.md: guarda (Fase 3) e gioca (Fase 4), 1 contro 1 e, dalla Fase 6,
## Commander fino a 4 giocatori.
##
## Qui stanno l'avvio, i messaggi del ponte, l'ordine del ridisegno, i clic e ciò che serve a più parti. Il resto è nei
## pezzi (finestre_tavolo.gd, campo_tavolo.gd…): l'elenco è in docs/CLIENT.md. Codice nuovo: nel pezzo della sua parte.
##
## Il tavolo non conosce le regole: mostra ciò che il motore chiede (prompt, pulsanti, carte
## giocabili) e gli manda i clic. È il motore a decidere se un clic è valido.
##
## Argomenti dopo «--» sulla riga di comando:
##   --indirizzo=ws://127.0.0.1:8765   dove si trova il ponte
##   --prova                           modalità di prova automatica: a fine partita controlla lo stato ed esce;
##                                     se il client controlla un giocatore, gioca il pilota automatico
##   --animazioni=normali|veloci|spente  velocità delle animazioni per questa partita (non viene salvata)
##   --prova-mazzi=semplici|MAZZO;MAZZO_IA  con --prova: cosa sceglie il pilota nella schermata «Nuova partita»
##   --prova-giocatori=4               con --prova: quanti giocatori deve avere la partita (predefinito 2)
##   --prova-ospita=FILE               con --prova: apre un tavolo online, scrive l'invito in FILE e gioca con chi arriva;
##                                     il mazzo è il primo di --prova-mazzi
##   --prova-entra=FILE                con --prova: entra nel tavolo dell'invito scritto in FILE
##   --prova-editor                    con --prova: prima passa da «Mazzi», copia il primo mazzo di --prova-mazzi,
##                                     lo cambia, lo salva come «Prova FRG» e gioca con quella copia (Fase 7)
##   --pacchetto=CARTELLA              finge il pacchetto per Windows in CARTELLA: avvia da sé il ponte di
##                                     CARTELLA/gioco e lo chiude all'uscita (docs/PACCHETTO.md); nel GIOCA.exe del
##                                     pacchetto succede da solo
##   --ponte-argomenti="--seme 7 …"    nel pacchetto: argomenti in più per il ponte avviato dal client
##   --prova-scadenza=SECONDI          nel pacchetto: lo fa scadere a quest'ora Unix, mai dopo la sua (scadenza.gd)
##   --prova-data=INDIRIZZO            con --pacchetto=: il sito a cui chiedere la data di oggi
class_name Tavolo
extends Control

const TESTO := Stile.TESTO
const TESTO_SPENTO := Stile.TESTO_SPENTO
## Segue la forma della finestra (schermo.gd)
static var LARGHEZZA: float:
	get:
		return Schermo.largo
const ALTEZZA := 900.0
const MINI := Vector2(40, 56)

## I pezzi del tavolo: ognuno disegna o prova una parte e tiene ciò che serve solo a lui (docs/CLIENT.md)
var prova := ProvaTavolo.new(self)
var verifiche := VerificheTavolo.new(self)
var prova_menu := ProvaMenu.new(self)
var finestre := FinestreTavolo.new(self)
var storia := StoriaTavolo.new(self)
var combattimento := CombattimentoTavolo.new(self)
var voli := VoliTavolo.new(self)
var pila := PilaTavolo.new(self)
var ritratti := RitrattiTavolo.new(self)
var mano := ManoTavolo.new(self)
var campo := CampoTavolo.new(self)
var posti_carte := PostiCarte.new(self)
var zoom := ZoomTavolo.new(self)
var zone := ZoneTavolo.new(self)
var azioni := AzioniTavolo.new(self)
var schermate := SchermateTavolo.new(self)
var numeri := NumeriTavolo.new(self)
var verifiche_finestre := VerificheFinestre.new(self)

var stato := StatoPartita.new()
var _connessione: Connessione
var _livello: Control
var _stato_rete: Label
var _da_ridisegnare := true
var _in_sospeso: Array = []  # messaggi del ponte che aspettano: pausa, attaccanti in fila, ritmo degli avversari
var _ritmo := Ritmo.new()
var _attesa_ridisegno := 0.0
var _prova := false
## Con --foto=cartella salva due immagini del tavolo (a metà e a fine partita), per la revisione grafica
var _cartella_foto := ""
var _schermata_avvio: SchermataAvvio  # finché il gioco si prepara
var _avvio: AvvioPonte  # solo nel pacchetto
var _precarica_ricevute := -1
var _precarica_percorsi := {}
## Fase 9: ospitare un tavolo o entrare in quello di un amico
var _regia: RegiaOnline
var _prova_online := ""  # con --prova-ospita o --prova-entra: il file dell'invito
var _prova_da_ospite := false
var _mouse_premuto := false
## Con --prova-editor il pilota passa da «Mazzi»: copia un precostruito, lo cambia, lo salva e ci gioca.
var _prova_editor := false
var _pulsante_menu: Button  # tavolo 3D: apre il menu di pausa con le regolazioni
var _prova_mazzi := ""
## Per ogni carta mostrata come mucchio, quante carte uguali rappresenta
var _quante: Dictionary = {}

# --- Fase 4: interazione
const ROSSO := Stile.ROSSO
## Fino a quando (ms) il testo della richiesta lampeggia in rosso dopo un'azione non valida
var _lampeggio_fino := 0
var _avviso_fino := 0
var _ultimo_avviso := ""
# Pilota automatico (solo con --prova e un giocatore da controllare)
var _pilota := PilotaAutomatico.new()

# --- Leggibilità (Issue #13): frecce di combattimento e movimenti
## Livello degli effetti: carte in volo, carte rivelate, numeri del danno. Non si cancella a ogni ridisegno.
var _effetti: Control
var _colpi: Colpi  # i danni che si vedono (colpi.gd)
var _entrate: Entrate  # le carte pesanti e il comandante che entrano (entrate.gd)
var _urti: Urti  # il tavolo che trema sotto un colpo (urti.gd)
var _mana_usato: ManaUsato  # il mana che va dalle terre alla carta (mana_usato.gd)
## id carta -> vista disegnata nell'ultimo ridisegno
var _viste: Dictionary = {}
## id carta -> {pos, rot, misura}: dove è stata disegnata l'ultima volta (resta anche se sparisce)
var _dove: Dictionary = {}
## id carta -> {pos, rot, scala} della vista appena prima del ridisegno, anche a metà di un movimento
var _attuale: Dictionary = {}
var _in_combattimento: Dictionary = {}  # carte che attaccano o bloccano, anche mentre si dichiara
# Registro della partita (13/12/2026): cosa ha mostrato l'ultimo ridisegno, da confrontare con Forge nel ponte
var _zone_mostrate: Dictionary = {}
var _pila_mostrata: Variant = null  # id delle righe della pila, o null se la pila non è disegnata
var _controllo_dopo := -1  # numero del messaggio «tocca»: al prossimo ridisegno si manda il «controllo»
## id della carta rappresentante di un mucchio di terre -> tutte le carte del mucchio
var _membri: Dictionary = {}
var _scritte: Array = []
var _ridisegna_alle := 0
## Il giocatore disegnato in basso (io, o il primo giocatore da spettatore)
var _basso := -1
## Fase 6: tavolo a più giocatori (mockup «Commander a 4: tavolo e chi attacca chi»)
var _a_piu := false
var _turni_visti: Dictionary = {}  # turno di Forge → giocatore di turno, per contare i giri  # prova: ridisegni con la finestra delle carte da scegliere fuori dal tavolo
var _posti_mucchi: Dictionary = {}  # giocatore → zona → punto, per i movimenti (tavolo a più giocatori)
var _riquadri_3d: Dictionary = {}  # tavolo 3D: giocatore → [riquadro sul piano, lato]
var _dove_prima: Dictionary = {}
var illustrazioni: Illustrazioni
var _suoni: Suoni
## Passaggio automatico della priorità (scelta del responsabile, 08/12/2026): con «Automatica»
## Forge passa da solo quando non hai niente da giocare; con «Completa» ti fermi a ogni priorità.
static var priorita_automatica := true
## Dove sta ogni riga vera della pila (carta -> centro del bordo sinistro), per far partire la freccia
var _righe_pila_dove := {}
## Cronistoria e riquadri «ti ha preso di mira» (prova del 15/12/2026, mockup approvato dal responsabile)
var _cronistoria := Cronistoria.new()
## Livello sopra il tavolo che non si ridisegna: la cronistoria grande (si scorre, non deve ripartire da capo)
var _sopra: Control
## Tavolo 3D (Issue #114): il piano inclinato con riquadri e carte, sotto l'interfaccia.
## «_sul_piano»: in questo momento si disegna sul piano (_livello è la radice del piano).
var _piano: Piano3D
## I pezzi del tavolo che restano da un ridisegno all'altro (riuso.gd)
var _riuso := Riuso.new()
## I tempi veri di questa partita, per il registro (tempi.gd)
var _tempi := Tempi.new()
var _livello_schermo: Control
var _sul_piano := false
var _colori_posti: Dictionary = {}  # tavolo 3D: il colore del posto di ogni giocatore (numero → colore)


func _ready() -> void:
	var indirizzo := "ws://127.0.0.1:8765"
	var indirizzo_scelto := false
	var argomenti_ponte := PackedStringArray()
	Movimenti.carica()
	Suoni.carica()
	Telemetria.installa()
	schermate._carica_priorita()
	for a in OS.get_cmdline_user_args():
		if a == "--prova":
			_prova = true
			# La prova non dipende dalle impostazioni salvate sul PC: automatica, salvo --priorita=completa
			priorita_automatica = true
		elif a.begins_with("--indirizzo="):
			indirizzo = a.trim_prefix("--indirizzo=")
			indirizzo_scelto = true
		elif a.begins_with("--ponte-argomenti="):
			argomenti_ponte = a.trim_prefix("--ponte-argomenti=").split(" ", false)
		elif a.begins_with("--foto="):
			_cartella_foto = a.trim_prefix("--foto=")
		elif a.begins_with("--animazioni=") and a.trim_prefix("--animazioni=") in Movimenti.SCELTE:
			Movimenti.scelta = a.trim_prefix("--animazioni=")
		elif a == "--illustrazioni=spente":
			Illustrazioni.attive = false
		elif a.begins_with("--prova-mazzi="):
			_prova_mazzi = a.trim_prefix("--prova-mazzi=")
		elif a.begins_with("--prova-ospita=") or a.begins_with("--prova-entra="):
			_prova_online = a.get_slice("=", 1)
			_prova_da_ospite = a.begins_with("--prova-ospita=")
		elif a == "--prova-editor":
			_prova_editor = true
		elif a.begins_with("--prova-giocatori="):
			prova._giocatori_attesi = clampi(int(a.trim_prefix("--prova-giocatori=")), 2, 4)
		elif a.begins_with("--prova-finestra="):
			get_window().size = ProvaTavolo.misura_finestra(a)
		elif a.begins_with("--prova-finestra-dopo="):
			prova._finestra_dopo = ProvaTavolo.misura_finestra(a)
		elif a.begins_with("--prova-pilota=caso"):
			_pilota = PilotaACaso.new(int(a.get_slice(":", 1)))
		elif a.begins_with("--priorita="):
			priorita_automatica = a.trim_prefix("--priorita=") != "completa"
	# Nelle prove della CI niente download, salvo per le foto della revisione grafica
	if _prova and _cartella_foto == "":
		Illustrazioni.attive = false
	# Schermo intero, o finestra massimizzata se il giocatore l'ha scelta. Il tavolo si ridimensiona da solo.
	Schermo.comanda_finestra = DisplayServer.get_name() != "headless" and _cartella_foto == ""
	Schermo.carica()
	Schermo.metti()
	# Prima di costruire qualunque schermata: quanto è larga la finestra, in punti
	Schermo.adatta(get_window())
	get_window().size_changed.connect(_adatta_schermo)
	# Caratteri e tema unico dello stile (docs/STILE_GRAFICO.md): valgono per ogni schermata della finestra
	Stile.applica(get_tree().root)
	illustrazioni = Illustrazioni.new()
	illustrazioni.pronta.connect(func(p: String) -> void:
		_da_ridisegnare = true
		# Lo zoom aperto con la cornice passa alla carta intera appena arriva
		if p.contains("version=normal") and zoom._dettaglio_id >= 0 and zoom._dettaglio.get_child_count() > 0 \
				and not zoom._dettaglio.get_child(0).has_meta("intera"):
			zoom._dettaglio_impronta = 0
			zoom._mostra_dettaglio(zoom._dettaglio_id, zoom._dettaglio_da_mouse))
	add_child(illustrazioni)
	CartaVista.illustrazioni = illustrazioni

	# Tavolo 3D (Issue #114): sotto tutta l'interfaccia
	_piano = Piano3D.new()
	add_child(_piano)

	_livello = Control.new()
	_livello.set_anchors_preset(Control.PRESET_FULL_RECT)
	_livello.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_livello)
	_livello_schermo = _livello

	_effetti = Control.new()
	_effetti.set_anchors_preset(Control.PRESET_FULL_RECT)
	_effetti.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_effetti)

	combattimento._mira = Frecce.new()
	_effetti.add_child(combattimento._mira)
	_colpi = Colpi.new(self)
	_urti = Urti.new(self)
	_effetti.add_child(_urti)
	_effetti.add_child(_colpi)
	_mana_usato = ManaUsato.new(self)
	_entrate = Entrate.new(self)
	_effetti.add_child(_entrate)
	_effetti.add_child(_mana_usato)

	_sopra = Control.new()
	_sopra.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sopra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sopra)

	zoom._dettaglio = Control.new()
	zoom._dettaglio.position = ZoomTavolo.POSTO_DETTAGLIO
	add_child(zoom._dettaglio)

	# Volume dei suoni: normali, bassi o spenti, dal menu di pausa
	_suoni = Suoni.new()
	add_child(_suoni)

	# «Menu», in alto a sinistra, apre il menu di pausa con le
	# regolazioni (come Esc); lì c'è anche «Menu principale», che abbandona la partita
	_pulsante_menu = Button.new()
	_pulsante_menu.text = "Menu"
	_pulsante_menu.position = Vector2(22, 2)
	_pulsante_menu.size = Vector2(96, 26)
	_pulsante_menu.focus_mode = Control.FOCUS_NONE
	_pulsante_menu.add_theme_font_size_override("font_size", Stile.TESTO_S)
	_pulsante_menu.tooltip_text = "Animazioni, suoni, priorità e uscita (anche con Esc)"
	_pulsante_menu.visible = false
	azioni._stile_pulsante_3d(_pulsante_menu, false, false)
	_pulsante_menu.pressed.connect(func() -> void:
		if schermate._pausa_possibile():
			schermate._apri_pausa())
	add_child(_pulsante_menu)
	# (di nuovo: prima di entrare nella scena il pulsante si misura con il carattere di base e resta più alto)
	_pulsante_menu.size = Vector2(96, 26)

	_stato_rete = _testo("", 11, TESTO_SPENTO)
	_stato_rete.position = Vector2(16, 876)
	add_child(_stato_rete)

	_connessione = Connessione.new()
	_connessione.indirizzo = indirizzo
	_connessione.messaggio.connect(func(m: Dictionary) -> void:
		if String(m.get("tipo", "")) == "tavolo":
			stato.applica(m)
		if not _regia.dal_ponte_di_casa(m):
			_su_messaggio(m))
	_connessione.stato_cambiato.connect(func(t: String) -> void: _stato_rete.text = t)
	add_child(_connessione)
	_regia = RegiaOnline.new()
	_regia.casa = _connessione
	_regia.illustrazioni = illustrazioni
	_regia.ricorda = not _prova
	_regia.schermo = self
	_regia.al_menu.connect(schermate._apri_menu)
	_regia.comincia.connect(func(c: Connessione) -> void: _connessione = c)
	_regia.messaggio.connect(_su_messaggio)
	_regia.perso.connect(schermate._partita_persa)
	add_child(_regia)

	# Pacchetto per Windows (docs/PACCHETTO.md): GIOCA.exe avvia da sé il ponte e lo chiude all'uscita.
	# Con un indirizzo scelto a mano il ponte è già di qualcun altro: niente avvio.
	# GIOCA.exe è il Godot ufficiale firmato, una versione «di debug»: Godot aggiunge «(DEBUG)» al titolo della
	# finestra quando la aggiorna, quindi si riscrive direttamente nel sistema, dopo che la finestra è pronta.
	if OS.has_feature("pacchetto") and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_title.call_deferred(str(ProjectSettings.get_setting("application/config/name")))
	var pacchetto := AvvioPonte.cartella_pacchetto(OS.get_cmdline_user_args())
	if pacchetto != "" and not indirizzo_scelto:
		_apri_schermata_avvio()
		_avvio = AvvioPonte.new()
		add_child(_avvio)
		_avvio.schermata = _schermata_avvio
		_avvio.ci_sono_amici = func() -> bool: return _regia.ospito()
		_avvio.avvia(pacchetto, _connessione, argomenti_ponte)
	elif not _prova and not indirizzo_scelto:
		# Dal progetto (GIOCA.bat) il ponte parte per conto suo e non si sa a che punto è
		_apri_schermata_avvio()
		_schermata_avvio.avanzamento.solo_tempo = true


func _apri_schermata_avvio() -> void:
	_schermata_avvio = SchermataAvvio.new()
	add_child(_schermata_avvio)
	_piano.visible = false  # coperto: non si disegna, il PC serve al motore


## Il menu, o una partita già cominciata, è pronto sotto la schermata d'avvio.
func _fine_avvio() -> void:
	if _schermata_avvio == null:
		return
	_piano.visible = true
	_schermata_avvio.pronto()
	_schermata_avvio = null
	if _avvio != null:
		_avvio.pronto()


func _process(delta: float) -> void:
	var piano_dipinto := _piano.sveglio()  # nel fotogramma appena disegnato, prima che questo cambi qualcosa
	if not _mouse_premuto and not schermate._mazzi_in_attesa.is_empty():
		var arrivate := schermate._mazzi_in_attesa
		schermate._mazzi_in_attesa = []
		for m in arrivate:
			schermate._ricevi_mazzi(m)
	mano._segui(delta)
	mano._ventaglio_al_mouse()
	zoom._controlla_dettaglio()
	if zoom._dettaglio_fine_ms > 0 and Time.get_ticks_msec() >= zoom._dettaglio_fine_ms:
		if zoom._dettaglio_da_mouse and zoom._carta_sotto_il_mouse(zoom._dettaglio_id):
			zoom._dettaglio_fine_ms = 0
		else:
			zoom._togli_dettaglio()
	if _prova:
		prova._tempo_prova += delta
		if prova._tempo_prova > 900.0:
			# Dove si è fermata: turno, messaggi e azioni del pilota, e cosa chiedeva Forge in quel momento
			var dove := "turno %d, messaggi %d, finita %s" % [TestiTavolo._numero(stato.partita().get("Turn")),
				stato.messaggi_ricevuti, str(stato.e_finita())]
			if stato.io() >= 0:
				dove += ", azioni del pilota %s, azioni non valide %d" % [str(_pilota.conteggi), stato.azioni_non_valide]
			dove += ", prompt %s, pulsanti %s, richiesta %s" % [str(stato.prompt).left(200),
				str(stato.pulsanti).left(200), str(stato.richiesta).left(300)]
			print("PROVA CLIENT FALLITA: la partita non è finita entro 15 minuti (" + dove + ")")
			get_tree().quit(2)
	if _prova and stato.io() >= 0 and not stato.e_finita() and not _colpi.in_fila() and _in_sospeso.is_empty():
		prova._guida_pilota(delta)
	var ora := Time.get_ticks_msec()
	if _ridisegna_alle > 0 and ora >= _ridisegna_alle:
		_ridisegna_alle = 0
		_da_ridisegnare = true
	if (_lampeggio_fino > 0 and ora > _lampeggio_fino) or (_avviso_fino > 0 and ora > _avviso_fino):
		_lampeggio_fino = 0 if ora > _lampeggio_fino else _lampeggio_fino
		_avviso_fino = 0 if ora > _avviso_fino else _avviso_fino
		_da_ridisegnare = true
	_consegna_sospesi()
	combattimento._aggiorna_mira()
	_attesa_ridisegno += delta
	# Al massimo dieci ridisegni al secondo, anche se il ponte manda più messaggi
	if _da_ridisegnare and _attesa_ridisegno >= 0.1:
		_attesa_ridisegno = 0.0
		_da_ridisegnare = false
		var inizio := Time.get_ticks_usec()
		_ridisegna()
		_tempi.ridisegno(inizio)
		if _prova:
			prova._prova_riuso()
		_manda_controllo()
	_manda_errori()
	_tempi.fotogramma(stato.giocatori().size() >= 2 and not stato.e_finita(), piano_dipinto,
			TestiTavolo._numero(stato.partita().get("Turn")), str(stato.partita().get("Phase", "")))
	if _tempi.da_mandare():
		_manda_tempi()


## Registro della partita: dopo il ridisegno che segue un «tocca», quello che il tavolo mostra va al ponte.
## Se nel frattempo è arrivato altro dal ponte, il confronto non varrebbe: si aspetta il prossimo «tocca».
func _manda_controllo() -> void:
	if _controllo_dopo < 0:
		return
	var n := _controllo_dopo
	_controllo_dopo = -1
	if stato.ultimo_numero() != n or stato.e_finita():
		return
	_connessione.invia("controllo", Telemetria.istantanea(stato, _zone_mostrate, _pila_mostrata))


## Registro della partita: quanto è fluido il gioco su questo PC. Lo spettatore non ha un registro da riempire.
func _manda_tempi() -> void:
	if _connessione != null and _connessione.collegato() and not stato.miei.is_empty():
		_connessione.invia("tempi", _tempi.messaggio(get_window().size))


## Registro della partita: gli errori degli script del client finiscono nel file della partita.
func _manda_errori() -> void:
	if _connessione == null or not _connessione.collegato():
		return
	for e in Telemetria.errori_nuovi():
		_connessione.invia("erroreClient", e)


func _su_messaggio(m: Dictionary) -> void:
	_in_sospeso.append(m)
	_consegna_sospesi()


## I messaggi del ponte nell'ordine, fino al primo che deve aspettare.
func _consegna_sospesi() -> void:
	while not _in_sospeso.is_empty():
		var m: Dictionary = _in_sospeso[0]
		var azioni := Ritmo.azioni(m, stato)
		# Con «Menu principale» si va via: la fine della partita non aspetta niente
		if not schermate._torna_al_menu and (_in_pausa() or _colpi.in_fila() or _ritmo.presto(azioni, Time.get_ticks_msec())):
			return
		_ritmo.segna(azioni, Time.get_ticks_msec())
		_in_sospeso.pop_front()
		_applica(m)


## La cronistoria grande e il menu di pausa fermano il gioco (scelta del responsabile, 27/12/2026): quello che Forge
## fa intanto aspetta. Con altre persone al tavolo no, e a partita finita non c'è più niente da fermare.
func _in_pausa() -> bool:
	return _si_puo_fermare() and (storia._cronistoria_grande != null or schermate._pausa != null)


func _si_puo_fermare() -> bool:
	return not _regia.in_partita() and not stato.e_finita()


func _applica(m: Dictionary) -> void:
	stato.applica(m)
	if String(m.get("tipo", "")) == "tavolo":
		return
	_cronistoria.osserva(m, stato, _giro())
	if String(m.get("tipo", "")) == "statoCompleto":
		_tempi = Tempi.new()
		_colpi.svuota()
		_entrate.svuota()
		_urti.svuota()
		_mana_usato.svuota()
		_ritmo.svuota()
		storia._chiudi_cronistoria()
	# Prova del 08/12/2026: l'elenco iniziale delle carte che l'IA gioca male non deve più arrivare
	if _prova and String(m.get("tipo", "")) == "richiesta":
		var d: Dictionary = m.get("dati", {})
		if (TestiTavolo._parola(d.get("testo")) + " " + TestiTavolo._parola(d.get("titolo"))).contains("giocare bene queste carte"):
			prova._errori_menu.append("arrivato l'elenco delle carte che l'IA non sa giocare: «%s»" % TestiTavolo._parola(d.get("titolo")))
	if String(m.get("tipo", "")) == "mazzi":
		# A fine partita il ponte rimanda subito l'elenco: si resta sul tavolo finché non torni al menu
		if stato.e_finita():
			return
		schermate._dati_mazzi = m.get("dati", {})
		schermate._apri_menu()
		_fine_avvio()
		return
	if String(m.get("tipo", "")) in SchermateTavolo.RISPOSTE_MAZZI:
		schermate._ricevi_mazzi(m)
		return
	# Carte da scaricare in sottofondo: i mazzi delle IA della partita, i tuoi mazzi all'avvio, tutte le carte
	if String(m.get("tipo", "")) in ["precaricaAvversari", "precaricaMazzi"]:
		illustrazioni.precarica(m.get("dati", {}).get("illustrazioni", []))
		return
	if String(m.get("tipo", "")) == "tutteLeCarte":
		var tutte: Array = m.get("dati", {}).get("illustrazioni", [])
		if schermate._menu != null:
			schermate._menu.carte_catalogo = tutte.size()
		if schermate._scarica_tutte_attivo():
			illustrazioni.precarica(tutte)
		return
	if String(m.get("tipo", "")) == "precarica":
		_precarica_ricevute = (m.get("dati", {}).get("illustrazioni", []) as Array).size()
		for x in m.get("dati", {}).get("illustrazioni", []):
			_precarica_percorsi[str(x)] = true
		illustrazioni.precarica(m.get("dati", {}).get("illustrazioni", []))
		return
	if stato.giocatori().size() >= 2:
		_fine_avvio()
	if _regia.aperta() and stato.giocatori().size() >= 2:
		_regia.partita_aperta()
	if schermate._nuova_partita != null:
		if stato.giocatori().size() >= 2:
			schermate._nuova_partita.queue_free()
			schermate._nuova_partita = null
		elif String(m.get("tipo", "")) == "messaggio":
			schermate._nuova_partita.avvisa(TestiTavolo._parola(m.get("dati", {}).get("testo")))
	if schermate._menu != null:
		if stato.giocatori().size() >= 2:
			schermate._menu.queue_free()
			schermate._menu = null
		elif String(m.get("tipo", "")) == "messaggio":
			schermate._menu.avvisa(TestiTavolo._parola(m.get("dati", {}).get("testo")))
	if (schermate._mazzi_utente != null or schermate._editor != null) and String(m.get("tipo", "")) == "messaggio" and stato.giocatori().size() < 2:
		schermate._ricevi_mazzi(m)
	# Appena la partita c'è e il client gioca, il ponte riceve la scelta sulla priorità
	if not schermate._priorita_inviata and not stato.miei.is_empty() and stato.giocatori().size() >= 2:
		schermate._invia_priorita()
	_da_ridisegnare = true
	match String(m.get("tipo", "")):
		"azioneNonValida":
			_lampeggio_fino = Time.get_ticks_msec() + 600
			mano._rifiutate()
		"messaggio":
			var d: Dictionary = m.get("dati", {})
			_ultimo_avviso = TestiTavolo._parola(d.get("testo"))
			_avviso_fino = Time.get_ticks_msec() + 5000
		"delta":
			_colpi.ricevi(m.get("dati", {}))
			_mana_usato.ricevi(m.get("dati", {}))
			if _prova:
				prova._osserva()
		"tocca":
			mano._rifiutate()
			# Forge è fermo ad aspettarti: il ponte confronta quello che il tavolo mostra con lo stato di Forge
			if not stato.miei.is_empty():
				_controllo_dopo = stato.ultimo_numero()
			# Forge si ferma ad aspettare il giocatore: con una priorità, conta se aveva qualcosa da giocare.
			# Si guarda il messaggio di Forge, non l'azione del pilota, che può partire da uno stato vecchio.
			if _prova and String(stato.prompt.get("testo", "")).begins_with("Priorità:"):
				prova._fermate["utili" if not stato.selezione.get("agibili", []).is_empty() else "inutili"] += 1
	if String(m.get("tipo", "")) == "fine":
		_regia.partita_finita()
		if _prova:
			_connessione.chiudi()
		else:
			# Fase 7: il ponte resta acceso per un'altra partita
			if schermate._torna_al_menu:
				get_tree().reload_current_scene()
				return
		_ridisegna()
		if _cartella_foto != "":
			await prova._scatta("tavolo-fine-partita.png")
		if _prova:
			await prova._concludi_prova()


## La finestra ha cambiato forma: il tavolo si rifà da capo alla larghezza nuova.
func _adatta_schermo() -> void:
	if not Schermo.adatta(get_window()):
		return
	_piano.cambia_larghezza()
	_riuso.dimentica()
	_da_ridisegnare = true


# ---------------------------------------------------------------- disegno

func _ridisegna() -> void:
	# Dove si trova ogni carta adesso, anche a metà di un movimento: il prossimo movimento parte da lì
	_attuale.clear()
	# Un disegno interrotto a metà sul piano non lascia il tavolo 3D come livello dell'interfaccia
	_livello = _livello_schermo
	_sul_piano = false
	for id in _viste:
		var v: Control = _viste[id]
		if is_instance_valid(v):
			# Tavolo 3D: «pos» è nei punti del piano per le carte del piano; «schermo» è sempre sullo schermo
			var piano := _piano.contiene(v)
			_attuale[id] = {"pos": v.position, "rot": v.rotation, "scala": v.scale, "misura": v.size, "piano": piano,
				"schermo": Piano3D.rettangolo_sullo_schermo(Rect2(v.position, v.size), v.rotation).position if piano else v.position}
			for m in _membri.get(id, []):
				_attuale[m] = _attuale[id]
	_colpi.prepara()
	_ridisegna_livelli()
	_colpi.parti()
	# (l'indice serve a rimettere al suo posto una carta alzata: vale solo a disegno finito)
	for e in mano._mano_3d:
		if is_instance_valid(e["vista"]):
			e["indice"] = (e["vista"] as Control).get_index()
	mano._rimetti()


## Il disegno vero, fra «inizia» e «finisci» del riuso: i pezzi uguali a prima restano, gli altri si rifanno.
func _ridisegna_livelli() -> void:
	_riuso.inizia([_livello, _piano.radice])
	_disegna_livelli()
	_riuso.finisci()
	_piano.sveglia_se_cambiato()


func _disegna_livelli() -> void:
	_viste.clear()
	_membri.clear()
	_righe_pila_dove.clear()
	_pila_mostrata = null
	_dove_prima = _dove.duplicate()
	_quante.clear()
	_scritte.clear()
	var giocatori := stato.giocatori()
	if giocatori.size() < 2:
		_pulsante_menu.visible = false
		_scrivi("In attesa della partita…", Vector2(Schermo.lato() + 560.0, 430), 22, TESTO)
		return
	var io: int = int(stato.miei[0]) if not stato.miei.is_empty() else giocatori[0]
	var avversario: int = giocatori[1] if giocatori[0] == io else giocatori[0]
	_basso = io
	_a_piu = giocatori.size() > 2
	_pulsante_menu.visible = true
	if combattimento._in_dichiarazione_attacchi():
		_cronistoria.attacco_chiesto_al_turno = TestiTavolo._numero(stato.partita().get("Turn"))
	_posti_mucchi.clear()
	var iniziale := _in_mano_iniziale()
	# Le carte in lancio (tolte dalla mano ma non ancora risolte, anche mentre paghi il mana)
	# si vedono nella pila, non spariscono.
	var transito := voli._in_transito(giocatori)
	prova._controlla_pagamento(giocatori, transito)
	_in_combattimento.clear()
	for gruppo in combattimento._combattimento():
		for c in _ids(gruppo.get("attaccanti")) + _ids(gruppo.get("bloccanti")) + _ids(gruppo.get("bloccantiPrevisti")):
			_in_combattimento[c] = true
	combattimento._aggiorna_mucchi()
	_tavolo_3d(giocatori, io, transito, iniziale)

	# Carte da scegliere che non stanno sul tavolo (grimorio, cimitero, esilio): per esempio le quattro
	# carte di Nascondere. Prova del 09/12/2026: senza questa finestra la partita restava ferma.
	finestre._finestra_carte_fuori()
	combattimento._frecce()
	combattimento._linguette()
	voli._movimenti_di_zona(giocatori, transito)

	# Fase 4: cosa chiede il motore, vicino alla mano (mockup: in basso a destra)
	if iniziale:
		finestre._mano_iniziale(io)
	elif not stato.miei.is_empty():
		azioni._pannello_azioni()
		azioni._riserva_mana(io)
	if not iniziale:
		storia._ultime_azioni()
		storia._avviso_combattimento()
	storia._avviso()
	if stato.richiesta.is_empty() and not iniziale:
		zoom._carta_della_scelta_sul_tavolo()
	if not iniziale and not stato.e_finita():
		storia._riquadro_bersaglio()
		storia._avviso_condizione_al_centro()
	if not stato.richiesta.is_empty() and not stato.e_finita():
		finestre._finestra_richiesta()
	storia._aggiorna_cronistoria_grande()
	zone.aggiorna()

	if _prova:
		prova._controlla_scritte()
		prova._controlla_segni_scelta()
		if not prova._zone_provate and not prova._trascina_in_corso and not stato.miei.is_empty() and stato.zona(io, "Graveyard").size() >= 2 and stato.richiesta.is_empty() \
				and stato.tocca_a_me() and not stato.scelta_sul_tavolo():
			prova._zone_provate = true
			prova._prova_zone.call_deferred(io)
	if stato.e_finita():
		azioni._annuncia_fine()
	elif _cartella_foto != "" and not prova._foto_meta_fatta and TestiTavolo._numero(stato.partita().get("Turn")) >= 6 \
			and not stato.zona(avversario, "Battlefield").is_empty() \
			and (stato.miei.is_empty() or (stato.tocca_a_me() and not stato.zona(io, "Battlefield").is_empty())):
		prova._foto_meta_fatta = true
		prova._scatta("tavolo-meta-partita.png")


# ---------------------------------------------------------------- tavolo 3D (Issue #114)

## Il tavolo 3D (blocco 1 della Issue #114): i riquadri e le carte in campo stanno sul piano inclinato; ritratti,
## pila, richiesta, mano e pulsanti restano dritti sopra, sullo schermo.
func _tavolo_3d(giocatori: Array, io: int, transito: Array, iniziale: bool) -> void:
	var altri := _avversari_in_ordine(giocatori, io)
	var lati: Array = ["sx", "su", "dx"] if altri.size() >= 3 else (["sx", "dx"] if altri.size() == 2 else ["su"])
	_colori_posti = {io: Stile.GIOCATORE_TU}
	for k in mini(altri.size(), lati.size()):
		_colori_posti[altri[k]] = CampoTavolo.colore_posto(String(lati[k]))
	if not iniziale:
		azioni._fase_3d(io)
	combattimento._aggiorna_scelte_di_blocco()
	combattimento._tieni_scelte_di_attacco(io)
	var posti: Array = []
	campo._calcola_attaccate(giocatori)
	var quanti := mini(altri.size(), lati.size()) + 1
	var riquadri := {}
	for k in quanti - 1:
		riquadri[altri[k]] = [CampoTavolo.RIQUADRO_3D_UNO if altri.size() == 1 else CampoTavolo._rettangolo_riquadro_3d(String(lati[k])), String(lati[k])]
	riquadri[io] = [CampoTavolo.RIQUADRO_3D_MIO, "giu"]
	# I posti delle carte prima della pila, che si stringe se una carta le arriva vicino
	posti_carte.prepara(riquadri)
	PilaTavolo.stretta = posti_carte.centro_stretto
	if not iniziale and combattimento._mostra_fila_attaccanti():
		combattimento._fila_attaccanti()
	elif not iniziale:
		pila._pila(transito)
	_piano.prepara_posti(quanti)
	_inizia_piano()
	_riquadri_3d.clear()
	for id: int in riquadri:
		campo._riquadro_3d(id, riquadri[id][0], riquadri[id][1], quanti, posti)
	if altri.size() == 1:
		# A due, uno di fronte all'altro: chi blocca va davanti all'attaccante
		combattimento._bloccanti_davanti(posti)
	else:
		combattimento._ordina_combattimento_3d(posti)
	posti = campo._metti_attaccate(posti)
	for p in posti:
		campo._metti_carta(p[0], p[1], p[2])
	combattimento._etichette_combattimento_3d(posti)
	_finisci_piano()
	voli._suoni_tappate(giocatori)
	for k in mini(altri.size(), lati.size()):
		ritratti._avversario_3d(altri[k], String(lati[k]))
	var mio := ritratti._pannello_mio_3d(io)
	mano._mano_3d.clear()
	if not iniziale:
		mano._mano_ventaglio(io, mio.end.x + ManoTavolo.MANO_3D_STACCO)
	if _prova:
		prova._visto_3d = true
		if not prova._prospettiva_provata:
			prova._prospettiva_provata = true
			prova._prova_prospettiva()
			if prova._finestra_dopo != Vector2i.ZERO:
				prova._prova_cambia_finestra.call_deferred()
		if not prova._mouse_3d_riuscito and not prova._mouse_3d_in_corso and not prova._trascina_in_corso and Time.get_ticks_msec() >= prova._mouse_3d_prossimo_ms:
			prova._mouse_3d_in_corso = true
			prova._prova_mouse_3d.call_deferred()


## Un pezzo del tavolo che non è una carta (vedi riuso.gd): «disegna» si chiama solo se «chiave» è diversa dal ridisegno di prima;
## altrimenti restano i nodi che c'erano. «disegna» può soltanto aggiungere nodi a _livello e scritte a _fisso.
func _pezzo(nome: String, chiave: Array, disegna: Callable) -> void:
	var p := _riuso.prendi(nome, chiave, _livello)
	if p.is_empty():
		var da := _livello.get_child_count()
		var scritte := _scritte.size()
		disegna.call()
		_riuso.tieni(nome, chiave, _livello, da)["scritte"] = _scritte.slice(scritte)
	else:
		_scritte.append_array(p["scritte"])


## Da qui fino a _finisci_piano() quello che si disegna va sul piano del tavolo 3D.
func _inizia_piano() -> void:
	_livello = _piano.radice
	_sul_piano = true


func _finisci_piano() -> void:
	_livello = _livello_schermo
	_sul_piano = false


## Gli avversari nell'ordine in cui giocano dopo di te.
func _avversari_in_ordine(giocatori: Array, io: int) -> Array:
	var i := giocatori.find(io)
	var r: Array = []
	for k in range(1, giocatori.size()):
		r.append(giocatori[(maxi(i, 0) + k) % giocatori.size()])
	if i < 0:
		r = giocatori.slice(1)
	return r


func _nome_breve(id: int) -> String:
	if id == stato.io() and not stato.miei.is_empty():
		return "te"
	return TestiTavolo._parola(stato.giocatore(id).get("Name"), "?")


## Il giro della partita (prova del 09/12/2026: «come facciamo già ad essere al turno 11?»). Forge conta un
## turno per ogni giocatore; un giro finisce quando tutti hanno giocato il loro. Il client ricorda di chi era
## ogni turno visto (sullo schermo si legge «Turno», vedi _fase_3d): il giro è quante volte è tornato il turno di chi ha cominciato.
func _giro() -> int:
	var p := stato.partita()
	var turno := TestiTavolo._numero(p.get("Turn"))
	var di_turno := TestiTavolo._numero(p.get("PlayerTurn"), -1)
	if turno > 0 and di_turno >= 0 and not _turni_visti.has(turno):
		_turni_visti[turno] = di_turno
	var vivi := 0
	for g in stato.giocatori():
		if not stato.eliminato(g):
			vivi += 1
	return giro_da(_turni_visti, turno, maxi(vivi, 1))


## Il giro dato il turno di Forge e i turni visti (numero del turno → giocatore). Se il client non ha visto il
## primo turno (collegato a partita iniziata) si divide il turno per i giocatori in vita.
static func giro_da(turni: Dictionary, turno: int, vivi: int) -> int:
	if turno <= 0:
		return 0
	if not turni.has(1):
		return ceili(turno / float(vivi))
	var primo: int = turni[1]
	var giro := 0
	for t in turni:
		if int(t) <= turno and int(turni[t]) == primo:
			giro += 1
	return maxi(giro, 1)


static func _ids(v: Variant) -> Array:
	var r: Array = []
	if v is Array:
		for x in v:
			r.append(int(x))
	return r


## Prima del primo turno (chi inizia, mulligan, carte da mettere in fondo): la mano è grande al centro,
## sopra il tavolo oscurato, con i pulsanti di Forge («Tieni», «Mulligan»...). Mockup «Finestre di scelta», 3.
func _in_mano_iniziale() -> bool:
	return stato.tocca_a_me() and stato.richiesta.is_empty() and TestiTavolo._numero(stato.partita().get("Turn"), 0) == 0


## I giocatori che la richiesta di Forge chiede di toccare (bersagli «giocatore» della selezione).
func _giocatori_da_scegliere() -> Array:
	var r: Array = []
	for b in stato.selezione.get("bersagli", []):
		if typeof(b) == TYPE_DICTIONARY and String(b.get("rif", "")) == "giocatore":
			r.append(int(b.get("id", -1)))
	return r


## Un clic mentre una carta dell'IA è mostrata al centro porta subito il movimento alla fine.
func _input(evento: InputEvent) -> void:
	if evento is InputEventMouse:
		_mouse_premuto = evento.button_mask != 0
		if mano._mouse(evento):
			get_viewport().set_input_as_handled()
			return
	# F11 vale in ogni schermata, anche con il menu di pausa o una finestra aperta
	if evento is InputEventKey and evento.pressed and not evento.echo and evento.keycode == KEY_F11:
		Schermo.scegli(not Schermo.pieno)
		schermate._aggiorna_opzioni()
		get_viewport().set_input_as_handled()
		return
	# Con cimitero ed esilio aperti il clic è della finestra: serviva a saltare un movimento e il pulsante premuto non
	# rispondeva (trovato il 26/12/2026)
	if zone.aperta() and evento is InputEventMouse:
		return
	# Lo stesso per gli attaccanti in fila: un clic, o un tasto che manda avanti, e si passa subito al seguito
	if _colpi.in_fila() and (evento is InputEventMouseButton and evento.pressed and evento.button_index == MOUSE_BUTTON_LEFT \
			or evento is InputEventKey and evento.pressed and not evento.echo and evento.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]):
		_colpi.svuota()
		_da_ridisegnare = true
		get_viewport().set_input_as_handled()
		return
	if voli._rivelazioni.is_empty():
		return
	if evento is InputEventMouseButton and evento.pressed:
		for t in voli._rivelazioni.duplicate():
			if t.is_valid():
				t.custom_step(10.0)
		# Se premi su una carta della mano la vuoi giocare: la carta dell'IA finisce, ma la tua si prende al primo colpo
		if not mano.sotto_il_mouse(evento.position):
			get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- Fase 4: interazione

func _su_clic(evento: InputEvent, azione: Callable) -> void:
	if evento is InputEventMouseButton and evento.pressed and evento.button_index == MOUSE_BUTTON_LEFT:
		azione.call()


func _comando(dati: Dictionary) -> void:
	if String(dati.get("azione", "")) != "passaggioAutomatico":
		storia._chiudi_cronistoria()  # se giochi, la pausa è finita: se no la risposta di Forge resterebbe in attesa
		if not _in_sospeso.is_empty():
			return  # il tavolo è indietro rispetto a Forge: il clic varrebbe per una cosa già passata
	# L'alone dell'ultima mossa dell'IA resta finché non agisci
	for id in voli._alone.keys():
		if int(voli._alone[id]["fino"]) == 0:
			voli._alone.erase(id)
	match String(dati.get("azione", "")):
		"ok":
			combattimento._dichiarazione_aperta = false
		"attaccaConTutti", "annulla":
			combattimento._in_volo.clear()  # vale per tutte le creature: i clic di prima non contano più
	if _connessione.invia("comando", dati) and _prova:
		print("[client] comando ", JSON.stringify(dati))


func _clic_carta(id: int) -> void:
	if not stato.richiesta.is_empty():
		return
	# A più giocatori si attacca come si blocca: prima le creature (anche più d'una), poi l'avversario.
	# Prova del 10/12/2026: un clic su una creatura che attacca la toglie, un altro la rimette contro lo stesso.
	# Su un mucchio il clic ne prende una; il numero sopra il mucchio le prende tutte (_linguette).
	if combattimento._clic_attacco(id):
		return
	if combattimento._attacco_in_due_clic():
		if not combattimento._attaccanti_scelti.is_empty() and combattimento._difensori_possibili().has({"rif": "carta", "id": id}):
			combattimento._attacca(combattimento._attaccanti_scelti.duplicate(), {"rif": "carta", "id": id})
			combattimento._attaccanti_scelti.clear()
			_da_ridisegnare = true
			return
		if combattimento._sposta_ultimi({"rif": "carta", "id": id}):
			return
	# Attacco di un'IA appena dichiarato: la tua creatura si prepara a bloccare (un altro clic la toglie)
	if combattimento._puoi_preparare_blocco(id):
		if id in combattimento._bloccanti_preparati:
			combattimento._bloccanti_preparati.erase(id)
		else:
			combattimento._bloccanti_preparati.append(id)
		_da_ridisegnare = true
		return
	# Blocchi con più attaccanti: clic sulle tue creature, poi sull'attaccante che devono bloccare.
	# Un clic su una tua creatura che blocca già toglie il blocco (prova del 10/12/2026).
	if combattimento._in_dichiarazione_blocchi() and combattimento._attaccanti().size() > 1:
		if id in combattimento._attaccanti() and not combattimento._bloccanti_scelti.is_empty():
			for b in combattimento._bloccanti_scelti:
				for c in CombattimentoTavolo._comandi_blocco(int(b), id, combattimento._combattimento()):
					_comando({"azione": "carta", "id": c})
			combattimento._bloccanti_scelti.clear()
			_da_ridisegnare = true
			return
		if id in stato.zona(stato.io(), "Battlefield") and not CartaVista.e_terra(stato.stato_carta(id)):
			var bloccato := combattimento._attaccante_bloccato_da(id)
			if id in combattimento._bloccanti_scelti:
				combattimento._bloccanti_scelti.erase(id)
			elif bloccato >= 0:
				for c in CombattimentoTavolo._comandi_blocco(id, bloccato, combattimento._combattimento()):
					_comando({"azione": "carta", "id": c})
			else:
				combattimento._bloccanti_scelti.append(id)
			_da_ridisegnare = true
			return
	_comando({"azione": "carta", "id": id})


func _clic_giocatore(id: int) -> void:
	if not stato.richiesta.is_empty():
		return
	# Con creature in attesa: l'avversario appena scelto diventa il difensore, poi le creature attaccano lui
	if not combattimento._attaccanti_scelti.is_empty() and combattimento._attacco_in_due_clic():
		combattimento._attacca(combattimento._attaccanti_scelti.duplicate(), {"rif": "giocatore", "id": id})
		combattimento._attaccanti_scelti.clear()
		_da_ridisegnare = true
		return
	if combattimento._attacco_in_due_clic() and combattimento._sposta_ultimi({"rif": "giocatore", "id": id}):
		return
	if combattimento._attacco_in_due_clic():
		# Senza creature scelte il clic su un avversario non fa niente: niente preselezione del difensore
		_lampeggio_fino = Time.get_ticks_msec() + 900
		_da_ridisegnare = true
		return
	_comando({"azione": "giocatore", "id": id})


## «Drago Tonante, Goblin ×10 e Lathliss» per i testi delle istruzioni.
func _nomi_carte(ids: Array) -> String:
	var quante := {}
	for c in ids:
		var nome := TestiTavolo._parola(stato.stato_carta(int(c)).get("Name"), "la creatura scelta")
		quante[nome] = int(quante.get(nome, 0)) + 1
	var nomi: Array = quante.keys().map(func(n): return n if quante[n] == 1 else "%s ×%d" % [n, quante[n]])
	if nomi.size() <= 1:
		return "" if nomi.is_empty() else String(nomi[0])
	return ", ".join(PackedStringArray(nomi.slice(0, -1))) + " e " + String(nomi[-1])


func _premi(quale: String) -> void:
	if stato.richiesta.is_empty() and stato.tocca_a_me() and bool(stato.pulsanti.get(quale, {}).get("attivo", false)):
		_comando({"azione": quale})


func _unhandled_input(evento: InputEvent) -> void:
	# Con il menu di pausa aperto i tasti non arrivano al tavolo: Esc lo chiude, gli altri non fanno nulla
	if schermate._pausa != null:
		if evento is InputEventKey:
			if evento.pressed and not evento.echo and evento.keycode == KEY_ESCAPE:
				schermate._chiudi_pausa()
			get_viewport().set_input_as_handled()
		return
	# Con una carta in mano al mouse: Esc la rimette a posto, gli altri tasti aspettano (Spazio passerebbe il turno)
	if evento is InputEventKey and mano.trascina():
		if evento.pressed and evento.keycode == KEY_ESCAPE:
			mano._annulla()
		get_viewport().set_input_as_handled()
		return
	if evento is InputEventKey and evento.pressed and not evento.echo and evento.keycode == KEY_ESCAPE:
		# Esc fa una cosa sola, nell'ordine: chiude cimitero ed esilio, la cronistoria grande, poi l'ingrandimento
		# di una carta; solo se non c'è niente da chiudere apre il menu di pausa
		if zone.aperta():
			zone.chiudi()
		elif storia._cronistoria_grande != null:
			storia._chiudi_cronistoria()
		elif zoom._dettaglio_id >= 0:
			zoom._togli_dettaglio()
		elif schermate._pausa_possibile():
			schermate._apri_pausa()
		else:
			return
		get_viewport().set_input_as_handled()
		return
	# Barra spaziatrice o Invio: il pulsante principale, come nei client digitali
	if evento is InputEventKey and evento.pressed and not evento.echo \
			and evento.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		if zone.aperta():  # mentre sfogli non si passa il turno per sbaglio
			get_viewport().set_input_as_handled()
			return
		# Con un'abilità che adesso non farebbe nulla il pulsante principale è «Lascia stare» (prova del 16/12/2026)
		_premi("annulla" if storia._condizione_pagamento() != "" else "ok")
		get_viewport().set_input_as_handled()


## Il colore del posto di un giocatore sul tavolo 3D (tu verde, gli avversari blu, crema, rosso).
func _colore_giocatore(id: int) -> Color:
	return _colori_posti.get(id, Stile.GIOCATORE_TU)


# ---------------------------------------------------------------- aiuti

func _testo(t: String, taglia: int, colore: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", taglia)
	l.add_theme_color_override("font_color", colore)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _scrivi(t: String, dove: Vector2, taglia: int, colore: Color) -> Label:
	var l := _testo(t, taglia, colore)
	l.position = dove
	_livello.add_child(l)
	return l


## Testo che va a capo dentro un riquadro fisso. L'a capo va deciso prima della misura:
## altrimenti l'etichetta si allarga quanto la riga intera e può uscire dallo schermo.
func _riquadro(t: String, dove: Vector2, misura: Vector2, taglia: int, colore: Color) -> Label:
	var l := _testo(t, taglia, colore)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.clip_text = true
	l.position = dove
	l.size = misura
	_livello.add_child(l)
	return _fisso(l)


## Scritte del tavolo che non devono coprire carte né uscire dallo schermo (controllate nella prova).
func _fisso(c: Control) -> Control:
	# Le scritte sul piano del tavolo 3D stanno dentro i riquadri: il controllo delle scritte guarda lo schermo
	if not _sul_piano:
		_scritte.append(c)
	return c


# ---------------------------------------------------------------- chiusura del gioco

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_saluta()
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		mano._annulla()  # Alt+Tab mentre trascini: il pulsante che torna su non arriverebbe più


func _saluta() -> void:
	if _regia == null or not _regia.in_partita() or stato.e_finita() or not _connessione.collegato():
		return
	_connessione.invia("comando", {"azione": "abbandona"})
	for _i in 5:  # il tempo che il messaggio parta
		_connessione.aggiorna()
		OS.delay_msec(20)


## Chi sta agendo adesso (chi ha la priorità, altrimenti di chi è il turno).
func _chi_agisce() -> String:
	for g in stato.giocatori():
		if int(g) != stato.io() and stato.giocatore(int(g)).get("HasPriority") == true:
			return TestiTavolo._parola(stato.giocatore(int(g)).get("Name"), "un avversario")
	var di_turno := TestiTavolo._numero(stato.partita().get("PlayerTurn"), -1)
	if di_turno >= 0 and di_turno != stato.io():
		return TestiTavolo._parola(stato.giocatore(di_turno).get("Name"), "un avversario")
	return "un avversario"
