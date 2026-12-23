## Tavolo secondo docs/MOCKUP_TAVOLO.md: guarda (Fase 3) e gioca (Fase 4), 1 contro 1 e, dalla Fase 6,
## Commander fino a 4 giocatori.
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
const LARGHEZZA := 1440.0
const ALTEZZA := 900.0
const MINI := Vector2(40, 56)
## La carta del comandante nella cornice dorata del tavolo 3D (mockup: la carta «xs»)
const COMANDO_3D := Vector2(44, 62)

## I pezzi del tavolo: ognuno disegna o prova una parte e tiene ciò che serve solo a lui (docs/CLIENT.md)
var prova := ProvaTavolo.new(self)
var verifiche := VerificheTavolo.new(self)
var prova_menu := ProvaMenu.new(self)
var finestre := FinestreTavolo.new(self)
var storia := StoriaTavolo.new(self)
var combattimento := CombattimentoTavolo.new(self)
var voli := VoliTavolo.new(self)
var pila := PilaTavolo.new(self)
var azioni := AzioniTavolo.new(self)
var numeri := NumeriTavolo.new(self)
var verifiche_finestre := VerificheFinestre.new(self)

var stato := StatoPartita.new()
var _connessione: Connessione
var _livello: Control
var _dettaglio: Control
var _stato_rete: Label
var _da_ridisegnare := true
var _attesa_ridisegno := 0.0
var _prova := false
## Con --foto=cartella salva due immagini del tavolo (a metà e a fine partita), per la revisione grafica
var _cartella_foto := ""
## Equipaggiamenti e aure: ospite → carte attaccate, e il contrario (ricalcolati a ogni ridisegno)
var _attaccate := {}
var _ospite := {}
var _attaccate_disegnate := 0
var _precarica_ricevute := -1
var _precarica_percorsi := {}
const PASSO_ATTACCATA := 22.0
const STACCO_FILA := 24.0
## Schermata «Nuova partita» (Fase 5, Issue #21 parte 1): c'è finché la partita non parte
var _nuova_partita: NuovaPartita = null
## Fase 7, menu iniziale (Issue #21 parte 2): c'è prima di «Nuova partita»; _dati_mazzi è l'ultimo elenco del ponte
var _menu: Menu = null
## Fase 7: «Mazzi» e l'editor; una sola delle due alla volta.
var _mazzi_utente: MazziUtente = null
var _editor: EditorMazzo = null
## Fase 9: ospitare un tavolo o entrare in quello di un amico
var _regia: RegiaOnline
var _prova_online := ""  # con --prova-ospita o --prova-entra: il file dell'invito
var _prova_da_ospite := false
var _mazzi_in_attesa: Array = []  # risposte arrivate a mouse premuto, vedi _ricevi_mazzi
var _mouse_premuto := false
var _dati_mazzi := {}
var _menu_provato := false
## Con --prova-editor il pilota passa da «Mazzi»: copia un precostruito, lo cambia, lo salva e ci gioca.
var _prova_editor := false
var _editor_provato := false
var _foto_menu_fatte := false
## Dopo «Abbandona»: a fine partita si torna subito al menu
var _torna_al_menu := false
var _pulsante_menu: Button  # tavolo 3D: apre il menu di pausa con le regolazioni
var _pausa: MenuPausa = null  # menu di pausa aperto con Esc durante la partita (17/12/2026)
var _pause_viste := 0  # prova: menu di pausa aperti
var _prova_mazzi := ""
var _menu_visto := false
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
var _centri_giocatore: Dictionary = {}
var _scritte: Array = []
var _ridisegna_alle := 0
## Il giocatore disegnato in basso (io, o il primo giocatore da spettatore)
var _basso := -1
## Fase 6: tavolo a più giocatori (mockup «Commander a 4: tavolo e chi attacca chi»)
const MEDIA := Vector2(64, 90)  # carte degli avversari quando sono più di uno
var _a_piu := false
var _anelli_di_attacco := 0  # prova: quante volte si è disegnato l'anello sugli avversari attaccabili
var _segnalini_disegnati := 0  # prova: pillole dei segnalini disegnate sulle carte
var _turni_visti: Dictionary = {}  # turno di Forge → giocatore di turno, per contare i giri  # prova: ridisegni con la finestra delle carte da scegliere fuori dal tavolo
## Fila aperta con un clic su cimitero o esilio (Fase 7): {"id": giocatore, "zona": "Graveyard"|"Exile"}.
var _fila_aperta := {}
var _posti_mucchi: Dictionary = {}  # giocatore → zona → punto, per i movimenti (tavolo a più giocatori)
var _riquadri_3d: Dictionary = {}  # tavolo 3D: giocatore → [riquadro sul piano, lato]
var _dove_prima: Dictionary = {}
var illustrazioni: Illustrazioni
var _suoni: Suoni
## Passaggio automatico della priorità (scelta del responsabile, 08/12/2026): con «Automatica»
## Forge passa da solo quando non hai niente da giocare; con «Completa» ti fermi a ogni priorità.
const FILE_IMPOSTAZIONI := "user://impostazioni.cfg"
static var priorita_automatica := true
var _priorita_inviata := false
## Prova Fase 5: zone di comando disegnate, tassa più alta vista sul tuo comandante, pila più lunga vista
var _comando_visto := {}
var _segni_effetti_visti := 0  # prova: segnalini di monarca, effetti ed emblemi disegnati
var _tassa_vista := 0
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
	_carica_priorita()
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
		elif a.begins_with("--prova-pilota=caso"):
			_pilota = PilotaACaso.new(int(a.get_slice(":", 1)))
		elif a.begins_with("--priorita="):
			priorita_automatica = a.trim_prefix("--priorita=") != "completa"
	# Nelle prove della CI niente download, salvo per le foto della revisione grafica
	if _prova and _cartella_foto == "":
		Illustrazioni.attive = false
	# La finestra parte massimizzata: su schermi più bassi di 900 punti (o con la barra delle
	# applicazioni) la mano non finisce più sotto il bordo. Il tavolo si ridimensiona da solo.
	if DisplayServer.get_name() != "headless" and _cartella_foto == "":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
	# Caratteri e tema unico dello stile (docs/STILE_GRAFICO.md): valgono per ogni schermata della finestra
	Stile.applica(get_tree().root)
	illustrazioni = Illustrazioni.new()
	illustrazioni.pronta.connect(func(p: String) -> void:
		_da_ridisegnare = true
		# Lo zoom aperto con la cornice passa alla carta intera appena arriva
		if p.contains("version=normal") and _dettaglio_id >= 0 and _dettaglio.get_child_count() > 0 \
				and not _dettaglio.get_child(0).has_meta("intera"):
			_dettaglio_impronta = 0
			_mostra_dettaglio(_dettaglio_id, _dettaglio_da_mouse))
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

	_sopra = Control.new()
	_sopra.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sopra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sopra)

	_dettaglio = Control.new()
	_dettaglio.position = POSTO_DETTAGLIO
	add_child(_dettaglio)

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
		if _pausa_possibile():
			_apri_pausa())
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
	_regia.al_menu.connect(_apri_menu)
	_regia.comincia.connect(func(c: Connessione) -> void: _connessione = c)
	_regia.messaggio.connect(_su_messaggio)
	_regia.perso.connect(_partita_persa)
	add_child(_regia)

	# Pacchetto per Windows (docs/PACCHETTO.md): GIOCA.exe avvia da sé il ponte e lo chiude all'uscita.
	# Con un indirizzo scelto a mano il ponte è già di qualcun altro: niente avvio.
	# GIOCA.exe è il Godot ufficiale firmato, una versione «di debug»: Godot aggiunge «(DEBUG)» al titolo della
	# finestra quando la aggiorna, quindi si riscrive direttamente nel sistema, dopo che la finestra è pronta.
	if OS.has_feature("pacchetto") and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_title.call_deferred(str(ProjectSettings.get_setting("application/config/name")))
	var pacchetto := AvvioPonte.cartella_pacchetto(OS.get_cmdline_user_args())
	if pacchetto != "" and not indirizzo_scelto:
		var avvio := AvvioPonte.new()
		add_child(avvio)
		avvio.ci_sono_amici = func() -> bool: return _regia.ospito()
		avvio.avvia(pacchetto, _connessione, argomenti_ponte)


func _process(delta: float) -> void:
	if not _mouse_premuto and not _mazzi_in_attesa.is_empty():
		var arrivate := _mazzi_in_attesa
		_mazzi_in_attesa = []
		for m in arrivate:
			_ricevi_mazzi(m)
	_ventaglio_al_mouse()
	_controlla_dettaglio()
	if _dettaglio_fine_ms > 0 and Time.get_ticks_msec() >= _dettaglio_fine_ms:
		if _dettaglio_da_mouse and _carta_sotto_il_mouse(_dettaglio_id):
			_dettaglio_fine_ms = 0
		else:
			_togli_dettaglio()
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
	if _prova and stato.io() >= 0 and not stato.e_finita():
		prova._guida_pilota(delta)
	var ora := Time.get_ticks_msec()
	if _ridisegna_alle > 0 and ora >= _ridisegna_alle:
		_ridisegna_alle = 0
		_da_ridisegnare = true
	if (_lampeggio_fino > 0 and ora > _lampeggio_fino) or (_avviso_fino > 0 and ora > _avviso_fino):
		_lampeggio_fino = 0 if ora > _lampeggio_fino else _lampeggio_fino
		_avviso_fino = 0 if ora > _avviso_fino else _avviso_fino
		_da_ridisegnare = true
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
	_tempi.fotogramma(stato.giocatori().size() >= 2 and not stato.e_finita(), _piano.sveglio())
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
	stato.applica(m)
	if String(m.get("tipo", "")) == "tavolo":
		return
	_cronistoria.osserva(m, stato, _giro())
	if String(m.get("tipo", "")) == "statoCompleto":
		_tempi = Tempi.new()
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
		_dati_mazzi = m.get("dati", {})
		_apri_menu()
		return
	if String(m.get("tipo", "")) in RISPOSTE_MAZZI:
		_ricevi_mazzi(m)
		return
	# Carte da scaricare in sottofondo: i mazzi delle IA della partita, i tuoi mazzi all'avvio, tutte le carte
	if String(m.get("tipo", "")) in ["precaricaAvversari", "precaricaMazzi"]:
		illustrazioni.precarica(m.get("dati", {}).get("illustrazioni", []))
		return
	if String(m.get("tipo", "")) == "tutteLeCarte":
		var tutte: Array = m.get("dati", {}).get("illustrazioni", [])
		if _menu != null:
			_menu.carte_catalogo = tutte.size()
		if _scarica_tutte_attivo():
			illustrazioni.precarica(tutte)
		return
	if String(m.get("tipo", "")) == "precarica":
		_precarica_ricevute = (m.get("dati", {}).get("illustrazioni", []) as Array).size()
		for x in m.get("dati", {}).get("illustrazioni", []):
			_precarica_percorsi[str(x)] = true
		illustrazioni.precarica(m.get("dati", {}).get("illustrazioni", []))
		return
	if _regia.aperta() and stato.giocatori().size() >= 2:
		_regia.partita_aperta()
	if _nuova_partita != null:
		if stato.giocatori().size() >= 2:
			_nuova_partita.queue_free()
			_nuova_partita = null
		elif String(m.get("tipo", "")) == "messaggio":
			_nuova_partita.avvisa(TestiTavolo._parola(m.get("dati", {}).get("testo")))
	if _menu != null:
		if stato.giocatori().size() >= 2:
			_menu.queue_free()
			_menu = null
		elif String(m.get("tipo", "")) == "messaggio":
			_menu.avvisa(TestiTavolo._parola(m.get("dati", {}).get("testo")))
	if (_mazzi_utente != null or _editor != null) and String(m.get("tipo", "")) == "messaggio" and stato.giocatori().size() < 2:
		_ricevi_mazzi(m)
	# Appena la partita c'è e il client gioca, il ponte riceve la scelta sulla priorità
	if not _priorita_inviata and not stato.miei.is_empty() and stato.giocatori().size() >= 2:
		_invia_priorita()
	_da_ridisegnare = true
	match String(m.get("tipo", "")):
		"azioneNonValida":
			_lampeggio_fino = Time.get_ticks_msec() + 600
		"messaggio":
			var d: Dictionary = m.get("dati", {})
			_ultimo_avviso = TestiTavolo._parola(d.get("testo"))
			_avviso_fino = Time.get_ticks_msec() + 5000
		"delta":
			if _prova:
				prova._osserva()
		"tocca":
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
			if _torna_al_menu:
				get_tree().reload_current_scene()
				return
		_ridisegna()
		if _cartella_foto != "":
			await prova._scatta("tavolo-fine-partita.png")
		if _prova:
			await prova._concludi_prova()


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
			_attuale[id] = {"pos": v.position, "rot": v.rotation, "scala": v.scale, "piano": piano,
				"schermo": Piano3D.rettangolo_sullo_schermo(Rect2(v.position, v.size), v.rotation).position if piano else v.position}
			for m in _membri.get(id, []):
				_attuale[m] = _attuale[id]
	_ridisegna_livelli()
	# (l'indice serve a rimettere al suo posto una carta alzata: vale solo a disegno finito)
	for e in _mano_3d:
		if is_instance_valid(e["vista"]):
			e["indice"] = (e["vista"] as Control).get_index()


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
		_scrivi("In attesa della partita…", Vector2(560, 430), 22, TESTO)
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
	_tavolo_3d(giocatori, io, transito, iniziale)

	# Carte da scegliere che non stanno sul tavolo (grimorio, cimitero, esilio): per esempio le quattro
	# carte di Nascondere. Prova del 09/12/2026: senza questa finestra la partita restava ferma.
	finestre._finestra_carte_fuori()
	combattimento._frecce()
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
	_disegna_fila()
	if stato.richiesta.is_empty() and not iniziale:
		_carta_della_scelta_sul_tavolo()
	if not iniziale and not stato.e_finita():
		storia._riquadro_bersaglio()
		storia._avviso_condizione_al_centro()
	if not stato.richiesta.is_empty() and not stato.e_finita():
		finestre._finestra_richiesta()
	storia._aggiorna_cronistoria_grande()

	if _prova:
		prova._controlla_scritte()
		prova._controlla_segni_scelta()
		if not prova._fila_provata and not stato.miei.is_empty() and stato.zona(io, "Graveyard").size() >= 2 and stato.richiesta.is_empty():
			prova._fila_provata = true
			prova._prova_fila(io)
	if stato.e_finita():
		azioni._annuncia_fine()
	elif _cartella_foto != "" and not prova._foto_meta_fatta and TestiTavolo._numero(stato.partita().get("Turn")) >= 6 \
			and not stato.zona(avversario, "Battlefield").is_empty() \
			and (stato.miei.is_empty() or (stato.tocca_a_me() and not stato.zona(io, "Battlefield").is_empty())):
		prova._foto_meta_fatta = true
		prova._scatta("tavolo-meta-partita.png")


# ---------------------------------------------------------------- tavolo 3D (Issue #114)

## Riquadri dei giocatori sul piano del tavolo 3D (punti del piano, Piano3D.MISURA 1350×1000), come nel mockup
## approvato il 19/12/2026: avversari a sinistra, in alto e a destra nell'ordine dei turni dopo di te, tu in basso.
const RIQUADRO_3D_SX := Rect2(36, 40, 306, 750)
const RIQUADRO_3D_SU := Rect2(369, 40, 612, 270)
const RIQUADRO_3D_DX := Rect2(1008, 40, 306, 750)
const RIQUADRO_3D_MIO := Rect2(360, 690, 630, 280)
## A due giocatori l'avversario ha un riquadro largo di fronte a te, che finisce dove comincia la pila al centro.
const RIQUADRO_3D_UNO := Rect2(150, 40, 1050, 330)
## Comando, grimorio, cimitero ed esilio in fila, uguali in ogni riquadro (regola del responsabile: aree dello
## stesso tipo identiche per tutti): la cornice dorata del comandante e la casella tratteggiata delle tre pile.
const TESTATA_3D := Vector2(Piano3D.CORNICE_COMANDO.x + Piano3D.STACCO_TESTATA + Piano3D.CASELLA_PILE.x,
		Piano3D.CORNICE_COMANDO.y)
const PASSO_COLONNE_3D := 8.0
## Ritratti del tavolo 3D, con le misure del mockup: anello 72 e disco della vita 44 per gli avversari, 104 e 56 per
## te; quello di fronte in scala 0,82, sul bordo alto sopra il suo riquadro. L'avversario a destra è allineato al
## bordo destro: dove comincia dipende da quanto è largo il suo cartellino.
const RITRATTO_SX_3D := Vector2(22, 30)
const RITRATTO_SU_3D := Vector2(558, 4)
const RITRATTO_DX_FINE_3D := 1418.0
## L'anello dell'avversario a destra non comincia prima di qui: più a sinistra c'è la casella delle sue pile (il
## nostro tavolo è più stretto di quello del mockup); un cartellino più largo si accorcia con i puntini.
const RITRATTO_DX_INIZIO_MIN_3D := 1192.0
const SCALA_SU_3D := 0.82
const ANELLO_3D := 72.0
const VITA_3D := 44.0
const MIO_RITRATTO_3D := Vector2(25, 742)
const MIO_ANELLO_3D := 104.0
const MIO_VITA_3D := 56.0
const SUGGERIMENTO_3D_LARGO := 222.0


## Il tavolo 3D (blocco 1 della Issue #114): i riquadri e le carte in campo stanno sul piano inclinato; ritratti,
## pila, richiesta, mano e pulsanti restano dritti sopra, sullo schermo.
func _tavolo_3d(giocatori: Array, io: int, transito: Array, iniziale: bool) -> void:
	var altri := _avversari_in_ordine(giocatori, io)
	var lati: Array = ["sx", "su", "dx"] if altri.size() >= 3 else (["sx", "dx"] if altri.size() == 2 else ["su"])
	_colori_posti = {io: Stile.GIOCATORE_TU}
	for k in mini(altri.size(), lati.size()):
		_colori_posti[altri[k]] = colore_posto(String(lati[k]))
	if not iniziale:
		azioni._fase_3d(io)
	if not iniziale and combattimento._mostra_fila_attaccanti():
		combattimento._fila_attaccanti()
	elif not iniziale:
		pila._pila(transito)
	combattimento._aggiorna_scelte_di_blocco()
	combattimento._tieni_scelte_di_attacco(io)
	var posti: Array = []
	_calcola_attaccate(giocatori)
	_inizia_piano()
	_riquadri_3d.clear()
	for k in mini(altri.size(), lati.size()):
		var r := RIQUADRO_3D_UNO if altri.size() == 1 else _rettangolo_riquadro_3d(String(lati[k]))
		_riquadro_3d(altri[k], r, String(lati[k]), posti)
	_riquadro_3d(io, RIQUADRO_3D_MIO, "giu", posti)
	if altri.size() == 1:
		# A due, uno di fronte all'altro: chi blocca va davanti all'attaccante
		combattimento._bloccanti_davanti(posti)
	else:
		combattimento._ordina_combattimento_3d(posti)
	posti = _metti_attaccate(posti)
	for p in posti:
		_metti_carta(p[0], p[1], p[2])
	combattimento._etichette_combattimento_3d(posti)
	_finisci_piano()
	voli._suoni_tappate(giocatori)
	for k in mini(altri.size(), lati.size()):
		_avversario_3d(altri[k], String(lati[k]))
	var mio := _pannello_mio_3d(io)
	_mano_3d.clear()
	if not iniziale:
		_mano_ventaglio(io, mio.end.x + MANO_3D_STACCO)
	if _prova:
		prova._visto_3d = true
		if not prova._prospettiva_provata:
			prova._prospettiva_provata = true
			prova._prova_prospettiva()
		if not prova._mouse_3d_riuscito and not prova._mouse_3d_in_corso and Time.get_ticks_msec() >= prova._mouse_3d_prossimo_ms:
			prova._mouse_3d_in_corso = true
			prova._prova_mouse_3d.call_deferred()


static func _rettangolo_riquadro_3d(lato: String) -> Rect2:
	match lato:
		"sx":
			return RIQUADRO_3D_SX
		"su":
			return RIQUADRO_3D_SU
		"dx":
			return RIQUADRO_3D_DX
	return RIQUADRO_3D_MIO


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


## Dove sta la fila comando-grimorio-cimitero nel riquadro: sul lato alto per gli avversari ai lati (come
## nel mockup), in alto a destra per quello di fronte, in basso a destra per te. Sempre la stessa misura.
static func testata_3d(r: Rect2, lato: String) -> Rect2:
	match lato:
		"sx", "dx":
			return Rect2(r.position + Vector2((r.size.x - TESTATA_3D.x) / 2.0, 10), TESTATA_3D)
		"su":
			return Rect2(Vector2(r.end.x - TESTATA_3D.x - 10, r.position.y + 10), TESTATA_3D)
	return Rect2(r.end - TESTATA_3D - Vector2(10, 10), TESTATA_3D)


## Il colore di un posto al tavolo 3D: il bordo del riquadro e la luce quando è il turno di chi ci siede.
static func colore_posto(lato: String) -> Color:
	match lato:
		"sx":
			return Stile.GIOCATORE_SINISTRA
		"su":
			return Stile.GIOCATORE_ALTO
		"dx":
			return Stile.GIOCATORE_DESTRA
	return Stile.GIOCATORE_TU


## La zona di comando nel riquadro 3D, come nel mockup: nella cornice dorata, sempre della stessa misura, «COMANDANTE»
## in alto, la carta piccola del comandante (o «Nome / in campo») e la tassa sotto. Con due comandanti (compagni)
## le carte stanno affiancate e la tassa dice le due.
func _zona_comando_3d(id: int, r: Rect2) -> void:
	var comandanti := stato.comandanti(id)
	if comandanti.is_empty():
		return
	var carte: Array = stato.zona(id, "Command").filter(func(c): return int(c) in comandanti)
	var alto_eti := Stile.CARATTERE_FORTE.get_height(Stile.TESTO_XS)
	var alto_tassa := Stile.CARATTERE.get_height(Stile.TESTO_XS)
	var testo_campo := ""
	var alto_mezzo := COMANDO_3D.y
	if carte.is_empty():
		var in_campo := comandanti.filter(func(c): return int(c) in stato.zona(id, "Battlefield"))
		var chi := TestiTavolo._parola(stato.stato_carta(int(comandanti[0])).get("Name"), "Comandante").get_slice(",", 0)
		testo_campo = "%s\nin campo" % chi if not in_campo.is_empty() else "Vuota"
		alto_mezzo = Stile.CARATTERE.get_height(Stile.TESTO_S) * (2.0 if not in_campo.is_empty() else 1.0)
	var y := r.position.y + (r.size.y - (alto_eti + 3.0 + alto_mezzo + 3.0 + alto_tassa)) / 2.0
	_pezzo("comando_%d" % id, [r, y, testo_campo, alto_mezzo], func() -> void:
		_livello.add_child(Piano3D.cornice_comando(r))
		var eti := _testo_piano("COMANDANTE", Stile.TESTO_XS, Stile.OTTONE_CHIARO, true)
		eti.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		eti.position = Vector2(r.position.x, y)
		eti.size = Vector2(r.size.x, alto_eti)
		_livello.add_child(eti)
		if testo_campo != "":
			var t := _testo_piano(testo_campo, Stile.TESTO_S, Stile.TAVOLO_TESTO)
			t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			t.clip_text = true
			t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			t.position = Vector2(r.position.x + 4.0, y + alto_eti + 3.0)
			t.size = Vector2(r.size.x - 8.0, alto_mezzo)
			_livello.add_child(t))
	y += alto_eti + 3.0
	if not carte.is_empty():
		var x := r.position.x + (r.size.x - (carte.size() * COMANDO_3D.x + (carte.size() - 1) * 6.0)) / 2.0
		for c in carte:
			_metti_carta(c, Vector2(x, y), COMANDO_3D)
			x += COMANDO_3D.x + 6.0
	y += alto_mezzo + 3.0
	var tasse: Array = []
	for c in comandanti:
		var tassa := stato.tassa_comandante(id, int(c))
		tasse.append(str(tassa))
		if _prova and id == _basso:
			_tassa_vista = maxi(_tassa_vista, tassa)
	var testo_tassa := "Tassa " + " · ".join(tasse)
	_pezzo("tassa_%d" % id, [r, y, testo_tassa], func() -> void:
		var t2 := _testo_piano(testo_tassa, Stile.TESTO_XS, Stile.TAVOLO_TESTO_TENUE)
		t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t2.position = Vector2(r.position.x, y)
		t2.size = Vector2(r.size.x, alto_tassa)
		_livello.add_child(t2))
	if _prova:
		_comando_visto[id] = true


## Una scritta sul piano del tavolo 3D. Il piano è disegnato in un'altra finestra (SubViewport), che non eredita il
## tema: il carattere si mette qui.
func _testo_piano(t: String, taglia: int, colore: Color, forte := false) -> Label:
	var l := _testo(t, taglia, colore)
	l.add_theme_font_override("font", Stile.CARATTERE_FORTE if forte else Stile.CARATTERE)
	return l


## Il grimorio o il cimitero sul tavolo 3D, come nel mockup: una pila di carte marroni con il bordo d'ottone, il
## numero grande e il nome sotto. Il cimitero si guarda come prima: passando sopra si vede in grande l'ultima carta
## arrivata, con un clic si apre la fila di tutte.
func _mucchio_3d(id: int, zona: String, r: Rect2) -> void:
	var carte := stato.zona(id, zona)
	_pezzo("mucchio_%s_%d" % [zona, id], [r, carte.size(), carte[-1] if zona != "Library" and not carte.is_empty() else -1],
			_rifai_mucchio_3d.bind(id, zona, r, carte))


func _rifai_mucchio_3d(id: int, zona: String, r: Rect2, carte: Array) -> void:
	var n := carte.size()
	for k in [2, 1]:
		var sotto := ColorRect.new()
		sotto.color = Stile.TAVOLO_SFONDO if k == 2 else Stile.MUCCHIO_OMBRA
		sotto.position = r.position + Vector2(2.0 * k, 3.0 * k)
		sotto.size = r.size
		sotto.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_livello.add_child(sotto)
	var p := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Stile.GRIMORIO_3D if zona == "Library" else Stile.CIMITERO_3D
	st.border_color = Stile.OTTONE_SCURO
	st.set_border_width_all(3)
	st.set_corner_radius_all(Stile.RAGGIO_CARTA + 2)
	st.anti_aliasing_size = 1.0
	p.add_theme_stylebox_override("panel", st)
	p.position = r.position
	p.size = r.size
	p.name = "mucchio_%s_%d" % [zona, id]
	_livello.add_child(p)
	var alto_n := Stile.TITOLO_NERO.get_height(Stile.TAVOLO_MUCCHIO)
	var alto_nome := Stile.CARATTERE.get_height(Stile.TESTO_S)
	var y := (r.size.y - alto_n - 2.0 - alto_nome) / 2.0
	var numero := _testo(str(n), Stile.TAVOLO_MUCCHIO, Stile.TAVOLO_TESTO_FORTE)
	numero.add_theme_font_override("font", Stile.TITOLO_NERO)
	numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	numero.position = Vector2(0, y)
	numero.size = Vector2(r.size.x, alto_n)
	p.add_child(numero)
	var nome := _testo_piano(NOMI_MUCCHI[zona], Stile.TESTO_S, Stile.TAVOLO_TESTO_RIGA)
	nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nome.position = Vector2(0, y + alto_n + 2.0)
	nome.size = Vector2(r.size.x, alto_nome)
	p.add_child(nome)
	if zona == "Library" or n == 0:
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.tooltip_text = "%s: %d" % [NOMI_MUCCHI[zona], n]
		return
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	p.tooltip_text = "%s: %d. Clic per vederle tutte" % [NOMI_MUCCHI[zona], n]
	_zoom_su(p, int(carte[n - 1]))
	p.gui_input.connect(_su_clic.bind(_apri_fila.bind(id, zona)))


## Il riquadro di un giocatore sul piano: il fondo, la fila comando-pile e le carte in campo. Le creature
## stanno verso il centro del tavolo, terre, artefatti e incantesimi verso il bordo (richiesta del 13/12/2026).
func _riquadro_3d(id: int, r: Rect2, lato: String, posti: Array) -> void:
	_riquadri_3d[id] = [r, lato]
	var di_turno := TestiTavolo._numero(stato.partita().get("PlayerTurn"), -1) == id and not stato.eliminato(id)
	var fuori := stato.eliminato(id)
	var attaccato := combattimento._attaccato(id)
	_pezzo("riquadro_%d" % id, [r, lato, di_turno, fuori, attaccato], func() -> void:
		var fondo := Piano3D.riquadro(r, colore_posto(lato), di_turno)
		if fuori:
			fondo.modulate = Color(Stile.BIANCO, 0.45)
		_livello.add_child(fondo)
		# Sotto attacco, come nel mockup: bordo tratteggiato arancio con la luce
		if attaccato:
			_livello.add_child(Piano3D.sotto_attacco(r)))
	var t := testata_3d(r, lato)
	# La cornice del comandante verso il centro del tavolo, la casella delle pile verso il bordo
	var comando := Rect2(t.position, Piano3D.CORNICE_COMANDO)
	var pile := Rect2(t.position + Vector2(Piano3D.CORNICE_COMANDO.x + Piano3D.STACCO_TESTATA, 0), Piano3D.CASELLA_PILE)
	if lato == "sx":
		pile.position.x = t.position.x
		comando.position.x = pile.end.x + Piano3D.STACCO_TESTATA
	_zona_comando_3d(id, comando)
	_pezzo("casella_%d" % id, [pile], func() -> void: _livello.add_child(Piano3D.casella(pile)))
	var mucchi := {"Command": Piano3D.sullo_schermo(comando.position + Vector2(32, 26))}
	# Come nel mockup nella casella solo grimorio e cimitero; l'esilio sta nel cartellino del giocatore
	var spazio := (Piano3D.CASELLA_PILE.x - 2.0 * Piano3D.MUCCHIO.x) / 3.0
	var x := pile.position.x + spazio
	for zona in ["Library", "Graveyard"]:
		var p := Vector2(x, pile.position.y + (Piano3D.CASELLA_PILE.y - Piano3D.MUCCHIO.y) / 2.0)
		_mucchio_3d(id, zona, Rect2(p, Piano3D.MUCCHIO))
		mucchi[zona] = Piano3D.sullo_schermo(p)
		x += Piano3D.MUCCHIO.x + spazio
	# (la mano degli avversari è il loro ritratto: _avversario_3d mette il centro vero dell'anello)
	var anello_su := Vector2(ANELLO_3D, ANELLO_3D) * SCALA_SU_3D / 2.0
	mucchi["Hand"] = {"giu": Vector2(600, 760), "sx": RITRATTO_SX_3D + Vector2(ANELLO_3D, ANELLO_3D) / 2.0,
			"su": RITRATTO_SU_3D + anello_su, "dx": Vector2(RITRATTO_DX_INIZIO_MIN_3D + 36.0, RITRATTO_SX_3D.y + 36.0)}[lato]
	_posti_mucchi[id] = mucchi
	var gruppi := _gruppi_campo(id)
	var terre: Array = gruppi[0]
	var dietro: Array = gruppi[1]
	var altro: Array = gruppi[2]
	var avanti := 16.0
	# A due giocatori c'è spazio: creature grandi
	var creature := CartaVista.GRANDE if not _a_piu else MEDIA
	match lato:
		"sx", "dx":
			var area := Rect2(r.position.x + 8, t.end.y + 22, r.size.x - 16, r.end.y - t.end.y - 30)
			var ordine := [[terre, CartaVista.PICCOLA], [dietro, CartaVista.PICCOLA], [altro, MEDIA]]
			_colonne_3d(ordine, area, lato == "sx", avanti if lato == "sx" else -avanti, posti)
		"su":
			var stacco := terre.size() if not dietro.is_empty() and not terre.is_empty() else -1
			_fila(terre + dietro, r.position.y + 14, r.position.x + 8, t.position.x - 18 - r.position.x, 0.0, posti,
					stacco, CartaVista.PICCOLA, true)
			_fila(altro, r.end.y - 8 - creature.y, r.position.x + 8, r.size.x - 16, avanti, posti, -1, creature, true)
		_:
			_fila(altro, r.position.y + 12, r.position.x + 8, r.size.x - 16, -avanti, posti, -1, creature, true)
			var stacco := terre.size() if not dietro.is_empty() and not terre.is_empty() else -1
			_fila(terre + dietro, r.end.y - 8 - CartaVista.PICCOLA.y, r.position.x + 8, t.position.x - 18 - r.position.x,
					0.0, posti, stacco, CartaVista.PICCOLA, true)


## Le carte in campo di un giocatore divise come in Arena (prova del responsabile dell'08/12/2026): terre, artefatti e
## incantesimi che non sono creature, il resto. Chi è attaccato a una carta sta dietro di lei.
## Mucchi di carte uguali già fatti (_raggruppa).
func _gruppi_campo(id: int) -> Array:
	var terre: Array = []
	var dietro: Array = []
	var altro: Array = []
	for c in stato.zona(id, "Battlefield"):
		if _ospite.has(c):
			continue
		var s := stato.stato_carta(c)
		if CartaVista.e_terra(s):
			terre.append(c)
		elif _in_seconda_fila(s):
			dietro.append(c)
		else:
			altro.append(c)
	return [_raggruppa(terre), _raggruppa(dietro), _raggruppa(altro)]


## Carte in colonne dentro «area» (riquadri ai lati del tavolo 3D). «gruppi»: [carte, misura] dal bordo del tavolo
## verso il centro: da sinistra nel riquadro di sinistra, da destra in quello di destra («da_sinistra» falso), così
## le terre stanno sempre sul bordo anche quando sono le sole carte. Ogni gruppo con carte ha almeno una colonna
## larga quanto la carta tappata; le colonne che avanzano vanno ai gruppi che non ci stanno. Se le carte di una
## colonna non ci stanno in altezza, si sovrappongono e resta visibile la striscia del nome. «avanti»: lo
## spostamento verso il centro di chi attacca o blocca.
func _colonne_3d(gruppi: Array, area: Rect2, da_sinistra: bool, avanti: float, posti: Array) -> void:
	var colonne: Array = []
	var pieni: Array = []
	var larghezza := -PASSO_COLONNE_3D
	for g in gruppi:
		var quante: int = (g[0] as Array).size()
		colonne.append(1 if quante > 0 else 0)
		if quante > 0:
			pieni.append(g)
			larghezza += (g[1] as Vector2).y + PASSO_COLONNE_3D
	if pieni.is_empty():
		return
	# Colonne in più finché ce n'è posto, al gruppo che ne ha più bisogno
	while true:
		var peggiore := -1
		var bisogno_max := 1.0
		for i in gruppi.size():
			if colonne[i] == 0:
				continue
			var m: Vector2 = gruppi[i][1]
			var per_colonna := maxi(1, int(floor((area.size.y + 6.0) / (m.y + 6.0))))
			var bisogno: float = float((gruppi[i][0] as Array).size()) / float(per_colonna * int(colonne[i]))
			if bisogno > bisogno_max and larghezza + m.y + PASSO_COLONNE_3D <= area.size.x:
				bisogno_max = bisogno
				peggiore = i
		if peggiore < 0:
			break
		colonne[peggiore] += 1
		larghezza += (gruppi[peggiore][1] as Vector2).y + PASSO_COLONNE_3D
	var scala := minf(1.0, area.size.x / maxf(1.0, larghezza))
	# «x»: il bordo della colonna verso il bordo del tavolo (sinistro a sinistra, destro a destra)
	var x := area.position.x if da_sinistra else area.end.x
	var verso := 1.0 if da_sinistra else -1.0
	for i in gruppi.size():
		if colonne[i] == 0:
			continue
		var carte: Array = gruppi[i][0]
		var m: Vector2 = gruppi[i][1]
		var per_colonna := int(ceil(float(carte.size()) / colonne[i]))
		var passo := m.y + 6.0
		if per_colonna > 1 and per_colonna * passo - 6.0 > area.size.y:
			passo = maxf(14.0, (area.size.y - m.y) / (per_colonna - 1))
		for k in carte.size():
			var c: int = carte[k]
			var col := floori(float(k) / per_colonna)
			var riga := k % per_colonna
			var bordo := x + verso * col * (m.y + PASSO_COLONNE_3D) * scala
			var sinistra := bordo if da_sinistra else bordo - m.y
			var dove := Vector2(sinistra + (m.y - m.x) / 2.0, area.position.y + riga * passo)
			if stato.carta(c).get("Attacking") == true or stato.carta(c).get("Blocking") == true:
				dove.x += avanti
			posti.append([c, dove, m])
		x += verso * colonne[i] * (m.y + PASSO_COLONNE_3D) * scala


## Ritratto, nome, vita e segnalini di un avversario, dritti sopra il tavolo accanto al suo riquadro.
func _avversario_3d(id: int, lato: String) -> void:
	var su := lato == "su"
	var dove: Vector2 = RITRATTO_SU_3D if su else RITRATTO_SX_3D
	# Ai lati il cartellino non entra nel riquadro sul piano, che scende allargandosi (prova a 4 del 19/12/2026:
	# una scritta copriva una carta): si ferma prima del suo bordo
	var limite := INF
	if lato == "sx":
		limite = _bordo_riquadro_3d("sx", dove.y + ANELLO_3D + 8.0) - 8.0
	var r := _ritratto_3d(id, dove, false, colore_posto(lato), SCALA_SU_3D if su else 1.0,
			RITRATTO_DX_FINE_3D if lato == "dx" else -1.0, limite, RITRATTO_DX_INIZIO_MIN_3D)
	# Gli effetti nella zona di comando (Radiazioni, Monarca…): di fronte a destra del ritratto, ai lati sotto
	var info := Vector2(r.end.x + 10.0, dove.y + 6.0) if su else Vector2(r.position.x, r.end.y + 8.0)
	var coperte := _mano_coperta_3d(id, info, RITRATTO_DX_FINE_3D if lato == "dx" else -1.0)
	if coperte.x > 0.0:
		if su:
			info.x += coperte.x + 10.0
		else:
			info.y += coperte.y + 8.0
	var largo := 1150.0 - info.x if su else r.size.x
	if lato == "sx":
		largo = minf(largo, _bordo_riquadro_3d("sx", info.y + 50.0) - 8.0 - info.x)
	elif lato == "dx":
		var bordo := _bordo_riquadro_3d("dx", info.y + 50.0) + 8.0
		if bordo > info.x:
			largo -= bordo - info.x
			info.x = bordo
	var alto := _segni_effetti_in_fila(id, info, largo)
	if lato == "dx":
		_suggerimento_3d(info.y + alto)


## La mano di un avversario: le sue carte coperte, sovrapposte, accanto al ritratto (prova del responsabile del
## 23/12/2026: c'era solo il numero). Il numero esatto resta nel cartellino. Dice quanto spazio occupa.
const COPERTA_3D := Vector2(30, 42)
const MANO_COPERTA_LARGA := 150.0


func _mano_coperta_3d(id: int, dove: Vector2, fine_destra := -1.0) -> Vector2:
	var n := stato.zona(id, "Hand").size()
	_posti_mucchi[id]["Hand"] = _centri_giocatore[id]
	if n == 0 or stato.eliminato(id):
		return Vector2.ZERO
	var passo := minf(16.0, (MANO_COPERTA_LARGA - COPERTA_3D.x) / maxi(1, n - 1))
	var misura := Vector2(COPERTA_3D.x + passo * (n - 1), COPERTA_3D.y)
	# A destra finisce dove finisce il cartellino: dal lato del tavolo toccherebbe il cimitero
	if fine_destra > 0.0:
		dove.x = fine_destra - misura.x
	_pezzo("mano_coperta_%d" % id, [n, dove], func() -> void:
		var mano := Control.new()
		mano.name = "mano_coperta_%d" % id
		mano.size = misura
		mano.position = dove
		mano.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for i in n:
			var c := CartaVista.dorso(COPERTA_3D)
			c.position = Vector2(passo * i, 0)
			mano.add_child(c)
		_livello.add_child(mano)
		_fisso(mano))
	_posti_mucchi[id]["Hand"] = dove + misura / 2.0
	return misura


## Sotto il ritratto a destra, come nel mockup: come si vede una carta in grande. Non entra mai nel riquadro
## dell'avversario a destra (il suo bordo scende allargandosi verso il centro dello schermo): se non c'è posto
## (molti effetti sotto il ritratto) non si mostra.
func _suggerimento_3d(y: float) -> void:
	var testo := "Tocca o passa sopra una carta del tavolo per vederla in grande"
	var x := maxf(RITRATTO_DX_FINE_3D - SUGGERIMENTO_3D_LARGO, _bordo_riquadro_3d("dx", y + 60.0) + 8.0)
	var largo := RITRATTO_DX_FINE_3D - x
	if largo < 150.0:
		return
	_pezzo("suggerimento", [x, y], _rifai_suggerimento_3d.bind(testo, x, y, largo))


func _rifai_suggerimento_3d(testo: String, x: float, y: float, largo: float) -> void:
	var t := _testo(testo, Stile.TESTO_S, Stile.TAVOLO_TESTO_TENUE)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var alto := Stile.CARATTERE.get_multiline_string_size(testo, HORIZONTAL_ALIGNMENT_CENTER, largo - 24.0,
			Stile.TESTO_S).y + 8.0
	var fondo := Piano3D.pannello_scuro(Rect2(x, y, largo, alto), Color.TRANSPARENT, 0.7, 12, false)
	fondo.name = "suggerimento_3d"
	_livello.add_child(fondo)
	t.position = Vector2(12, 4)
	t.size = Vector2(largo - 24.0, alto - 8.0)
	fondo.add_child(t)
	_fisso(fondo)


## Dove sta sullo schermo, all'altezza «y», il bordo esterno del riquadro di un avversario ai lati (il bordo verso
## il legno del tavolo): sul piano è una retta, e la prospettiva la lascia retta.
static func _bordo_riquadro_3d(lato: String, y: float) -> float:
	var r: Rect2 = RIQUADRO_3D_SX if lato == "sx" else RIQUADRO_3D_DX
	var x_piano := r.position.x if lato == "sx" else r.end.x
	var a := Piano3D.sullo_schermo(Vector2(x_piano, r.position.y))
	var b := Piano3D.sullo_schermo(Vector2(x_piano, r.end.y))
	return lerpf(a.x, b.x, clampf((y - a.y) / (b.y - a.y), 0.0, 1.0))


## Il tuo lato sopra il tavolo 3D, in basso a sinistra: il tuo ritratto grande con la vita e il cartellino con
## comandante, tassa e danni da comandante. Zona di comando e pile stanno nel tuo riquadro sul piano.
func _pannello_mio_3d(io: int) -> Rect2:
	var r := _ritratto_3d(io, MIO_RITRATTO_3D, true, Stile.GIOCATORE_TU)
	_segni_effetti_in_fila(io, Vector2(r.position.x, r.end.y + 6.0), r.size.x)
	return r


## Ritratto del tavolo 3D, con le misure del mockup: un anello con l'illustrazione del comandante (o le iniziali
## su un fondo del colore del posto), il disco della vita sull'angolo e accanto un cartellino scuro largo quanto le
## sue righe: nome, comandante e tassa, mano ed esilio (per te: comandante e tassa, l'esilio se c'è), i danni da
## comandante se ci sono. L'anello è d'ottone; di turno prende il colore del posto, con la luce. Rosa se lo puoi scegliere o
## attaccare. Un clic su anello o cartellino sceglie il giocatore.
## «scala»: il ritratto di fronte è più piccolo (0,82 nel mockup). «fine_destra»: dove finisce il cartellino
## (l'avversario a destra sta allineato al bordo destro). «limite»: il cartellino non va oltre questa x.
## Dice il rettangolo occupato da anello, disco e cartellino.
func _ritratto_3d(id: int, dove: Vector2, grande: bool, colore: Color, scala := 1.0, fine_destra := -1.0,
		limite := INF, inizio_min := -INF) -> Rect2:
	var sono_io := id == _basso and not stato.miei.is_empty()
	var fuori := stato.eliminato(id)
	var d := (MIO_ANELLO_3D if grande else ANELLO_3D) * scala
	var dv := (MIO_VITA_3D if grande else VITA_3D) * scala
	var piccolo := scala < 1.0
	# Le righe del cartellino
	var taglia_nome := Stile.TAVOLO_NOME_MIO if grande else (Stile.TESTO_M if piccolo else Stile.TAVOLO_NOME)
	var taglia_riga := Stile.TESTO_XS if piccolo else Stile.TESTO_S
	var nome_testo := "Tu" if sono_io else TestiTavolo._parola(stato.giocatore(id).get("Name"), "Giocatore %d" % id)
	var righe: Array = []
	if fuori:
		righe.append(["Hai perso" if sono_io else "Eliminato", Stile.TAVOLO_TESTO_TENUE])
	else:
		var comandanti := stato.comandanti(id)
		if not comandanti.is_empty():
			var c0 := int(comandanti[0])
			var nome_c := TestiTavolo._parola(stato.stato_carta(c0).get("Name"), "Comandante").get_slice(",", 0)
			righe.append(["%s · Tassa %d" % [nome_c, stato.tassa_comandante(id, c0)], Stile.TAVOLO_TESTO_TENUE])
		# L'esilio sta qui e non nella casella delle pile (mockup): se c'è qualcosa la scritta è d'ottone e con un
		# clic si apre la fila delle carte esiliate. Per te solo quando c'è qualcosa: la tua mano la vedi già.
		var esilio := stato.zona(id, "Exile").size()
		var testo_esilio := "Esilio %d" % esilio
		if not grande:
			righe.append(["Mano %d · " % stato.zona(id, "Hand").size(), Stile.TAVOLO_TESTO_TENUE, testo_esilio,
					Stile.OTTONE_CHIARO if esilio > 0 else Stile.TAVOLO_TESTO_TENUE])
		elif esilio > 0:
			righe.append(["", Stile.TAVOLO_TESTO_TENUE, testo_esilio, Stile.OTTONE_CHIARO])
		var danni := _danni_ricevuti_3d(id)
		if danni != "":
			righe.append([danni, Stile.TAVOLO_DANNO])
	var pad_sx := (12.0 if grande else 28.0) * scala
	var pad := 12.0 * scala
	var largo_testo := Stile.TITOLO.get_string_size(nome_testo, HORIZONTAL_ALIGNMENT_LEFT, -1, taglia_nome).x
	for riga in righe:
		largo_testo = maxf(largo_testo, Stile.CARATTERE.get_string_size(String(riga[0]) + String(riga[2] if riga.size() > 2 else ""),
				HORIZONTAL_ALIGNMENT_LEFT, -1, taglia_riga).x)
	var alto_nome := Stile.TITOLO.get_height(taglia_nome)
	var alto_riga := Stile.CARATTERE.get_height(taglia_riga)
	var stacco := 3.0 if grande else 2.0
	var cart_misura := Vector2(pad_sx + ceilf(largo_testo) + pad,
			6.0 * scala * 2.0 + alto_nome + righe.size() * (alto_riga + stacco))
	var x_cart_dopo_anello := d + (22.0 * scala if grande else 0.0)
	if fine_destra > 0.0:
		cart_misura.x = minf(cart_misura.x, fine_destra - x_cart_dopo_anello - inizio_min)
		dove.x = fine_destra - cart_misura.x - x_cart_dopo_anello
	# Il cartellino è centrato sull'anello: se è più alto (il ritratto di fronte, sul bordo alto) tutto scende
	# quanto basta a non uscire dallo schermo
	dove.y += maxf(0.0, 2.0 - (dove.y + d / 2.0 - cart_misura.y / 2.0))
	var centro := dove + Vector2(d, d) / 2.0
	_centri_giocatore[id] = centro
	var r_cart := Rect2(Vector2(dove.x + x_cart_dopo_anello, centro.y - cart_misura.y / 2.0), cart_misura)
	if r_cart.end.x > limite:
		r_cart.size.x = maxf(limite - r_cart.position.x, pad_sx + 40.0)
	var segno := _segno_giocatore(id, grande)
	var di_turno := TestiTavolo._numero(stato.partita().get("PlayerTurn"), -1) == id and not fuori
	var comandanti_tutti := stato.comandanti(id)
	var arte: Texture2D = null
	if not comandanti_tutti.is_empty() and CartaVista.illustrazioni != null:
		arte = CartaVista.illustrazioni.trama(TestiTavolo._parola(stato.stato_carta(int(comandanti_tutti[0])).get("Scryfall")))
	var vita_ora := TestiTavolo._numero(stato.giocatore(id).get("Life"))
	var danni_ricevuti := "" if fuori else _danni_ricevuti_3d(id)
	# Tutto quello da cui dipende il ritratto (vedi riuso.gd). Mentre la vita trema (_cambio_vita) si rifà ogni volta.
	var chiave: Array = [dove, grande, colore, scala, r_cart, nome_testo, righe.hash(), segno.get("brilla", false), segno["cerchio"],
			segno["spunta"], di_turno, fuori, vita_ora, danni_ricevuti, combattimento._danno_in_arrivo(id), stato.zona(id, "Exile").size(),
			stato.miei.is_empty(), arte.get_instance_id() if arte != null else 0, _posti_mucchi.has(id)]
	var nome_pezzo := "ritratto_%d" % id
	if Time.get_ticks_msec() < int(voli._scossa_fino.get(id, 0)) or (voli._vita_prima.has(id) and int(voli._vita_prima[id]) != vita_ora):
		_riuso.lascia(nome_pezzo)
	else:
		var pezzo := _riuso.prendi(nome_pezzo, chiave, _livello)
		if not pezzo.is_empty():
			_scritte.append(pezzo["area"])
			if _posti_mucchi.has(id):
				_posti_mucchi[id]["Exile"] = pezzo["esilio"]
			return pezzo["tutto"]
	var da := _livello.get_child_count()
	if di_turno:
		_livello.add_child(Piano3D.luce_tonda(centro, d, Color(colore, 0.8), 24.0 * scala if not grande else 26.0))
	if segno.get("brilla", false):
		_livello.add_child(Piano3D.luce_tonda(centro, d, Color(Stile.ROSA, 0.7), 12.0))
	var cart := Piano3D.pannello_scuro(r_cart, Stile.TAVOLO_FILO, 0.78, 6, false)
	_livello.add_child(cart)
	var nome := _testo(nome_testo, taglia_nome, Stile.TAVOLO_TESTO_FORTE)
	nome.add_theme_font_override("font", Stile.TITOLO)
	nome.clip_text = true
	nome.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nome.position = Vector2(pad_sx, 6.0 * scala)
	nome.size = Vector2(r_cart.size.x - pad_sx - pad, alto_nome)
	cart.add_child(nome)
	var y := 6.0 * scala + alto_nome + stacco
	var esilio_dove := Rect2()  # la scritta «Esilio N» nel cartellino, se c'è
	for riga in righe:
		var t := _testo(String(riga[0]), taglia_riga, riga[1])
		t.clip_text = true
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t.position = Vector2(pad_sx, y)
		t.size = Vector2(r_cart.size.x - pad_sx - pad, alto_riga)
		cart.add_child(t)
		if riga.size() > 2:
			var prima := Stile.CARATTERE.get_string_size(String(riga[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, taglia_riga).x
			var t2 := _testo(String(riga[2]), taglia_riga, riga[3])
			t2.clip_text = true
			t2.position = Vector2(pad_sx + prima, y)
			t2.size = Vector2(maxf(0.0, r_cart.size.x - pad_sx - pad - prima), alto_riga)
			cart.add_child(t2)
			esilio_dove = Rect2(r_cart.position + t2.position, t2.size)
		y += alto_riga + stacco
	if danni_ricevuti != "":
		cart.tooltip_text = danni_ricevuti + "\nUn giocatore perde se riceve 21 danni dallo stesso comandante."
	# L'anello: l'illustrazione del comandante ritagliata nel cerchio, sopra il bordo
	var bordo := colore if di_turno else Stile.OTTONE
	var spessore := 4 if grande else 3
	var dentro := Piano3D.tondo(centro, d - spessore * 2.0, colore.darkened(0.64), colore.darkened(0.64), 0)
	dentro.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_livello.add_child(dentro)
	if arte != null:
		var immagine := TextureRect.new()
		Illustrazioni.metti(immagine, arte)
		immagine.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		immagine.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		immagine.size = dentro.size
		immagine.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dentro.add_child(immagine)
	else:
		# Come nel mockup le iniziali stanno un po' in alto a sinistra, lontane dal disco della vita
		var sigla := _testo(TestiTavolo.sigla_giocatore(nome_testo, sono_io),
				Stile.TAVOLO_SIGLA_MIA if grande else (Stile.TESTO_L if piccolo else Stile.TAVOLO_SIGLA),
				Stile.TAVOLO_TESTO_FORTE)
		sigla.add_theme_font_override("font", Stile.TITOLO_NERO)
		sigla.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sigla.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sigla.position = Vector2(-1.0, -1.0) * (0.0 if grande else 5.0 * scala)
		sigla.size = dentro.size
		dentro.add_child(sigla)
	if fuori:
		dentro.modulate = Color(Stile.BIANCO, 0.45)
	var anello := Piano3D.tondo(centro, d, Color.TRANSPARENT, bordo, spessore)
	(anello.get_theme_stylebox("panel") as StyleBoxFlat).draw_center = false
	_livello.add_child(anello)
	if segno["cerchio"]:
		var rosa := Piano3D.tondo(centro, d + 10.0, Color.TRANSPARENT, Stile.ROSA, 5 if segno["spunta"] else 3)
		(rosa.get_theme_stylebox("panel") as StyleBoxFlat).draw_center = false
		(rosa.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = 0
		_livello.add_child(rosa)
	# Il disco della vita, sporgente sull'angolo in basso a destra dell'anello (mockup: 22 e 10 punti fuori)
	var fuori_x := (20.0 if grande else 22.0) * scala
	var fuori_y := (6.0 if grande else 10.0) * scala
	var r_vita := Rect2(dove + Vector2(d + fuori_x - dv, d + fuori_y - dv), Vector2(dv, dv))
	var disco := Piano3D.tondo(r_vita.get_center(), dv, Stile.TAVOLO_INCHIOSTRO, Stile.OTTONE, 3 if grande else 2)
	_livello.add_child(disco)
	var scossa := voli._cambio_vita(id, vita_ora, disco, disco.get_theme_stylebox("panel") as StyleBoxFlat)
	var numero := _testo("—" if fuori else str(vita_ora),
			Stile.TAVOLO_VITA_MIA if grande else (Stile.TESTO_L if piccolo else Stile.TAVOLO_SIGLA),
			Stile.TAVOLO_DANNO if scossa else Stile.TAVOLO_TESTO_FORTE)
	numero.add_theme_font_override("font", Stile.TITOLO_NERO)
	numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	numero.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	numero.size = disco.size
	disco.add_child(numero)
	# Tutto il ritratto si clicca: bersaglio o difensore da attaccare
	var tutto := Rect2(dove, Vector2(d, d)).merge(r_cart).merge(r_vita)
	var area := Control.new()
	area.position = tutto.position
	area.size = tutto.size
	if not stato.miei.is_empty():
		area.mouse_filter = Control.MOUSE_FILTER_STOP
		area.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		area.gui_input.connect(_su_clic.bind(_clic_giocatore.bind(id)))
		area.tooltip_text = cart.tooltip_text
	else:
		area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_livello.add_child(area)
	_fisso(area)
	# L'esilio: le carte volano qui, e con un clic sulla scritta (sopra l'area del giocatore) si apre la sua fila.
	# Non quando il giocatore è una scelta valida: allora il clic sul cartellino sceglie lui.
	if _posti_mucchi.has(id):
		_posti_mucchi[id]["Exile"] = esilio_dove.position if esilio_dove.has_area() else centro
	if esilio_dove.has_area() and not stato.zona(id, "Exile").is_empty() and not segno["cerchio"]:
		var apri := Control.new()
		apri.name = "esilio_%d" % id
		apri.position = esilio_dove.position
		apri.size = esilio_dove.size
		apri.mouse_filter = Control.MOUSE_FILTER_STOP
		apri.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		apri.tooltip_text = "Esilio: %d. Clic per vederle tutte" % stato.zona(id, "Exile").size()
		apri.gui_input.connect(_su_clic.bind(_apri_fila.bind(id, "Exile")))
		_livello.add_child(apri)
	# In basso a sinistra sull'anello, accanto al disco della vita («40» e «→ −2» si leggono insieme): sopra
	# l'anello copriva il nome del ritratto di fronte (sul bordo alto) e il pulsante «Menu».
	combattimento._segno_danno_in_arrivo(id, dove + Vector2(-8.0, d - 22.0))
	# Non si riguarda l'orologio: se la scossa finisse proprio mentre si disegna, il ritratto rosso resterebbe da parte
	# e la vita rimarrebbe rossa fino al prossimo cambiamento (Issue #143)
	if not scossa:
		var nuovo := _riuso.tieni(nome_pezzo, chiave, _livello, da)
		nuovo["area"] = area
		nuovo["tutto"] = tutto
		nuovo["esilio"] = esilio_dove.position if esilio_dove.has_area() else centro
	return tutto


## I danni da comandante ricevuti, come nel mockup: «12 danni da comandante (Lathliss)»; da più comandanti
## «12 danni da comandante (Lathliss), 4 (Yuriko)». Vuoto se nessuno.
func _danni_ricevuti_3d(id: int) -> String:
	if not stato.e_commander():
		return ""
	var parti: Array = []
	var per := stato.danni_da_comandante_per(id)
	for colpevole in per:
		if int(per[colpevole]) <= 0:
			continue
		var suoi := stato.comandanti(int(colpevole))
		var chi := _nome_breve(int(colpevole))
		if not suoi.is_empty():
			chi = TestiTavolo._parola(stato.stato_carta(int(suoi[0])).get("Name"), chi).get_slice(",", 0)
		parti.append(("%d danni da comandante (%s)" if parti.is_empty() else "%d (%s)") % [int(per[colpevole]), chi])
	return ", ".join(parti)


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


## Gli stessi segnalini in fila da sinistra a destra, dentro una colonna larga «largo» (quella del cartellino): va a capo se non ci stanno. Dice quanto spazio in altezza hanno preso.
func _segni_effetti_in_fila(id: int, dove: Vector2, largo: float) -> float:
	var x := 0.0
	var y := 0.0
	var presi := false
	for segno in _effetti_di(id):
		var pillola := _pillola_effetto(segno)
		var larga := Pezzi.larghezza(pillola.text, Stile.TESTO_XS) + 12.0
		if x > 0.0 and x + larga > largo:
			x = 0.0
			y += 22.0
		pillola.position = dove + Vector2(x, y)
		x += larga + 4.0
		presi = true
	return y + 24.0 if presi else 0.0


## Le carte della zona di comando che non sono comandanti, con nome breve e spiegazione.
func _effetti_di(id: int) -> Array:
	var comandanti := stato.comandanti(id)
	var r: Array = []
	for c in stato.zona(id, "Command"):
		if int(c) in comandanti:
			continue
		var segno := TestiTavolo.descrizione_effetto(stato.stato_carta(int(c)))
		if segno.get("tipo") == "radiazioni":
			var quanti := TestiTavolo.conta_segnalini(stato.giocatore(id).get("Counters"), "RAD")
			segno["nome"] = "Radiazioni %d" % quanti
			segno["spiegazione"] += "\nOra: %d segnalini radiazione." % quanti
		if not segno.is_empty():
			r.append(segno)
	return r


func _pillola_effetto(segno: Dictionary) -> Label:
	var pillola := Label.new()
	pillola.text = segno["nome"]
	pillola.add_theme_font_size_override("font_size", Stile.TESTO_XS)
	pillola.add_theme_color_override("font_color", Stile.OTTONE_CHIARO)
	# Scura con il filo d'ottone, come i cartellini dei ritratti
	var st := StyleBoxFlat.new()
	st.bg_color = Stile.TAVOLO_PANNELLO
	st.border_color = Stile.OTTONE_SPENTO
	st.set_border_width_all(1)
	st.set_corner_radius_all(Stile.RAGGIO_CARTA)
	st.shadow_color = Color(Stile.OMBRA, 0.55)
	st.shadow_offset = Vector2(1, 2)
	st.shadow_size = 1
	st.content_margin_left = 6
	st.content_margin_right = 6
	pillola.add_theme_stylebox_override("normal", st)
	pillola.tooltip_text = segno["spiegazione"]
	pillola.mouse_filter = Control.MOUSE_FILTER_STOP
	_livello.add_child(pillola)
	_segni_effetti_visti += 1
	return pillola


## Tavolo 3D: la tua mano a ventaglio come nel mockup, carte intere di 124×172 che escono dal bordo basso dello
## schermo, sovrapposte di 22 punti e girate attorno a un punto sotto la mano (da -11 a +11 gradi con sei carte).
## Centrata sullo schermo come nel mockup, ma fra il tuo ritratto e la colonna di «Passa»: se il cartellino è largo
## (danni da più comandanti) la mano si sposta a destra, e con tante carte si stringe. Il ventaglio non va mai oltre
## ±11 gradi (come nel mockup). Passando sopra una carta, si alza e si ingrandisce (_ventaglio_al_mouse).
const MANO_3D := Vector2(124, 172)
const MANO_3D_CENTRO_X := 720.0
const MANO_3D_Y := 760.0
## Dal tuo cartellino e dalla colonna di «Passa»: le carte ai lati, girate, sporgono in alto di quasi 40 punti
const MANO_3D_STACCO := 56.0
const MANO_3D_LARGA := 720.0  # oltre, le carte si sovrappongono di più (il mockup ne ha sei in 640 punti)
const MANO_3D_PASSO := 102.0  # mockup: carte di 124 sovrapposte di 22
const MANO_3D_ANGOLO := 4.4  # gradi fra una carta e la seguente
const MANO_3D_ANGOLO_MAX := 11.0
const MANO_3D_ALZATA := Vector2(0, -70)  # mockup: translateY(-70px) scale(1.3)
const MANO_3D_SCALA := 1.3
var _mano_3d: Array = []  # le carte della mano disegnate: {"vista", "id", "pos", "rot", "indice"}
var _mano_alzata := -1  # la carta della mano sotto il mouse, alzata
var _mano_alzata_vista := 0  # instance id della carta alzata: dopo un ridisegno la carta nuova si alza subito


func _mano_ventaglio(io: int, sinistra: float) -> void:
	var carte := stato.zona(io, "Hand")
	var n := carte.size()
	if n == 0:
		return
	var destra := AzioniTavolo.PASSA_3D.position.x - MANO_3D_STACCO
	var largo := minf(destra - sinistra, MANO_3D_LARGA)
	var passo := MANO_3D_PASSO if n < 2 else minf(MANO_3D_PASSO, (largo - MANO_3D.x) / (n - 1))
	var angolo := MANO_3D_ANGOLO if n < 2 else minf(MANO_3D_ANGOLO, 2.0 * MANO_3D_ANGOLO_MAX / (n - 1))
	var totale := passo * (n - 1) + MANO_3D.x
	var x0 := clampf(MANO_3D_CENTRO_X, sinistra + totale / 2.0, maxf(sinistra + totale / 2.0, destra - totale / 2.0)) \
			- totale / 2.0
	for i in n:
		var c: int = carte[i]
		var k := i - (n - 1) / 2.0
		# Le carte ai lati scendono un poco, di più quanto più sono girate (mockup: 3, 11 e 26 punti a 2, 6,5 e 11 gradi)
		var dove := Vector2(x0 + i * passo, MANO_3D_Y + 2.0 + 0.2 * k * angolo * k * angolo)
		if c == _mano_alzata:
			# La carta alzata resta alzata (_ventaglio_al_mouse la rimette su subito): nessun movimento dal posto di prima
			_attuale.erase(c)
		_metti_carta(c, dove, MANO_3D, true, k * angolo, Vector2(MANO_3D.x / 2.0, MANO_3D.y * 1.2))
		var vista: Control = _viste.get(c)
		if vista == null:
			continue
		_mano_3d.append({"vista": vista, "id": c, "pos": dove, "rot": vista.rotation, "indice": vista.get_index()})


## Ogni fotogramma, col tavolo 3D: la carta della mano sotto il mouse si alza, si raddrizza e si ingrandisce (come
## nel mockup) e il suo ingrandimento grande compare; le altre tornano al loro posto. La carta alzata resta su
## finché il mouse sta su di lei o sul suo posto in basso: senza, sotto la carta alzata si scoprirebbe la vicina e
## le due si alzerebbero a turno. Sta sopra le altre anche per i clic.
func _ventaglio_al_mouse() -> void:
	if _mano_3d.is_empty():
		_mano_alzata = -1
		return
	var mouse := get_viewport().get_mouse_position()
	var sopra := -1
	for e in _mano_3d:
		if int(e["id"]) == _mano_alzata and is_instance_valid(e["vista"]) \
				and (contiene_punto(e["vista"], mouse) or Rect2(e["pos"], MANO_3D).has_point(mouse)):
			sopra = _mano_alzata
	if sopra < 0:
		for i in range(_mano_3d.size() - 1, -1, -1):
			var e: Dictionary = _mano_3d[i]
			if is_instance_valid(e["vista"]) and contiene_punto(e["vista"], mouse):
				sopra = int(e["id"])
				break
	if sopra != _mano_alzata:
		for e in _mano_3d:
			if int(e["id"]) == _mano_alzata:
				_abbassa_carta(e)
		_mano_alzata = sopra
		_mano_alzata_vista = 0
	if sopra < 0:
		return
	for e in _mano_3d:
		var v: Variant = e["vista"]
		if int(e["id"]) == sopra and is_instance_valid(v) and (v as Control).get_instance_id() != _mano_alzata_vista:
			# Appena passato sopra: si alza piano. Dopo un ridisegno la carta nuova è già alzata.
			_alza_carta(e, _mano_alzata_vista == 0)
			_mano_alzata_vista = (v as Control).get_instance_id()
	if _dettaglio_id != sopra:
		_mostra_dettaglio(sopra)


func _alza_carta(e: Dictionary, piano: bool) -> void:
	var vista: Control = e["vista"]
	vista.get_parent().move_child(vista, -1)
	var arrivo := {"position": Vector2(e["pos"]) + MANO_3D_ALZATA, "rotation": 0.0,
			"scale": Vector2.ONE * MANO_3D_SCALA}
	if not piano or Movimenti.spente():
		for k in arrivo:
			vista.set(k, arrivo[k])
		return
	_ferma_moto(vista)
	var t := vista.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	vista.set_meta("moto", t)
	for k in arrivo:
		t.tween_property(vista, k, arrivo[k], Movimenti.durata(Stile.RAPIDO))


func _abbassa_carta(e: Dictionary) -> void:
	var vista: Variant = e["vista"]
	if not is_instance_valid(vista):
		return
	var v := vista as Control
	v.get_parent().move_child(v, int(e["indice"]))
	var arrivo := {"position": Vector2(e["pos"]), "rotation": float(e["rot"]), "scale": Vector2.ONE}
	if Movimenti.spente():
		for k in arrivo:
			v.set(k, arrivo[k])
		return
	_ferma_moto(v)
	var t := v.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	v.set_meta("moto", t)
	for k in arrivo:
		t.tween_property(v, k, arrivo[k], Movimenti.durata(Stile.RAPIDO))


## Che segno ha il ritratto: acceso con la priorità, cerchiato se lo puoi scegliere, con la spunta
## se è scelto; a più giocatori, mentre dichiari gli attacchi, cerchiati tutti quelli che puoi attaccare.
func _segno_giocatore(id: int, sono_io: bool) -> Dictionary:
	# Prova a 4 del 13/12/2026: mentre dichiari gli attacchi IA 3 era gialla. Forge aggiorna «HasPriority» solo
	# quando passa la priorità, e durante le dichiarazioni nessuno ce l'ha: restava a chi l'aveva passata per
	# ultimo. Se il motore aspetta te, nessun avversario sta agendo.
	var priorita: bool = stato.giocatore(id).get("HasPriority") == true and (sono_io or not stato.tocca_a_me())
	var segno := {"priorita": priorita, "cerchio": false, "spunta": false}
	if stato.giocatore_in_selezione("bersagli", id):
		segno["cerchio"] = true
	elif _a_piu and combattimento._in_dichiarazione_attacchi() and not sono_io and not stato.eliminato(id):
		# Nessuna preselezione del difensore (seconda prova del 10/12/2026): cerchiati tutti quelli attaccabili
		segno["cerchio"] = true
		segno["brilla"] = not combattimento._attaccanti_scelti.is_empty()
		_anelli_di_attacco += 1
	elif stato.giocatore_in_selezione("scelte", id):
		segno["cerchio"] = true
		segno["spunta"] = true
	return segno


# ---------------------------------------------------------------- pile di grimorio, cimitero ed esilio (Fase 7, Issue #26)

const MISURA_MUCCHIO := Vector2(56, 78)
const NOMI_MUCCHI := {"Library": "Grimorio", "Graveyard": "Cimitero", "Exile": "Esilio"}
const MASSIME_IN_FILA := 16


func _vista_mucchio(c: int, misura: Vector2) -> Control:
	var s := stato.stato_carta(c)
	var v: Control = CartaVista.dorso(misura) if s.is_empty() \
			else (CartaVista.sul_tavolo(s, false, misura))
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


func _apri_fila(id: int, zona: String) -> void:
	if _fila_aperta.get("id", -1) == id and String(_fila_aperta.get("zona", "")) == zona:
		_fila_aperta = {}
	else:
		_fila_aperta = {"id": id, "zona": zona}
	_da_ridisegnare = true


## La fila aperta: le carte dalla più recente, in un riquadro vicino alla pila. Clic fuori (o Esc) la chiude.
func _disegna_fila() -> void:
	if _fila_aperta.is_empty():
		return
	var id := int(_fila_aperta["id"])
	var zona := String(_fila_aperta["zona"])
	var carte := stato.zona(id, zona)
	if carte.is_empty() or not stato.giocatori().has(id):
		_fila_aperta = {}
		return
	carte.reverse()
	var misura := CartaVista.PICCOLA
	var quante := mini(carte.size(), MASSIME_IN_FILA)
	var di := "tuo" if id == _basso and not stato.miei.is_empty() else "di " + TestiTavolo._parola(stato.giocatore(id).get("Name"), "?")
	var intestazione := "%s %s · %d carte, dalla più recente" % [NOMI_MUCCHI[zona], di, carte.size()]
	var larga := maxf(24.0 + quante * (misura.x + 6.0) + (90.0 if carte.size() > MASSIME_IN_FILA else 0.0),
		Pezzi.larghezza(intestazione, 12) + 28.0)
	var alta := misura.y + 48.0
	var pila := voli._posto_mucchio(id, zona)
	var x := clampf(pila.x - 12.0, 8.0, LARGHEZZA - larga - 8.0)
	var y := pila.y - alta - 12.0 if pila.y > 450.0 else pila.y + MISURA_MUCCHIO.y + 22.0
	var chiudi := Control.new()
	chiudi.size = Vector2(LARGHEZZA, 900)
	chiudi.mouse_filter = Control.MOUSE_FILTER_STOP
	chiudi.gui_input.connect(_su_clic.bind(func() -> void:
		_fila_aperta = {}
		_da_ridisegnare = true))
	_livello.add_child(chiudi)
	var fondo: Panel
	# Tavolo 3D: lo stesso pannello scuro della pila
	fondo = Piano3D.pannello_scuro(Rect2(x, y, larga, alta), Stile.OTTONE_SCURO, 0.94)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	_livello.add_child(fondo)
	var titolo := _testo(intestazione, 12, Stile.OTTONE_CHIARO)
	titolo.position = Vector2(12, 8)
	fondo.add_child(titolo)
	for k in quante:
		var c: int = carte[k]
		var v := _vista_mucchio(c, misura)
		v.position = Vector2(12 + k * (misura.x + 6.0), 34)
		v.mouse_filter = Control.MOUSE_FILTER_STOP
		_zoom_su(v, c)
		fondo.add_child(v)
	if carte.size() > MASSIME_IN_FILA:
		var altre := _testo("… altre %d" % (carte.size() - MASSIME_IN_FILA), 12, Stile.TAVOLO_TESTO_TENUE)
		altre.position = Vector2(20 + quante * (misura.x + 6.0), 34 + misura.y / 2.0 - 8)
		fondo.add_child(altre)


## Artefatti e incantesimi che non sono creature vanno nella fila delle terre.
static func _in_seconda_fila(s: Dictionary) -> bool:
	var tipo := str(s.get("Type", ""))
	return not tipo.contains("Creature") and (tipo.contains("Artifact") or tipo.contains("Enchantment"))


## Chi è attaccato a chi, fra le carte in campo: ospite → carte attaccate (equipaggiamenti, aure).
func _calcola_attaccate(giocatori: Array) -> void:
	_attaccate.clear()
	_ospite.clear()
	var in_campo := {}
	for g in giocatori:
		for c in stato.zona(g, "Battlefield"):
			in_campo[int(c)] = true
	for g in giocatori:
		for c in stato.zona(g, "Battlefield"):
			var a: Variant = stato.carta(c).get("EntityAttachedTo")
			if typeof(a) != TYPE_DICTIONARY or String(a.get("rif", "")) != "carta":
				continue
			var ospite := int(a.get("id", -1))
			if ospite == int(c) or not in_campo.has(ospite):
				continue
			if not _attaccate.has(ospite):
				_attaccate[ospite] = []
			_attaccate[ospite].append(int(c))
			_ospite[int(c)] = ospite
	# Un'aura su un equipaggiamento attaccato: resta con il suo ospite diretto, che però non ha un posto suo
	for c in _ospite.keys():
		if _ospite.has(_ospite[c]):
			_attaccate[_ospite[c]].erase(c)
			if _attaccate[_ospite[c]].is_empty():
				_attaccate.erase(_ospite[c])
			_ospite.erase(c)


## Le carte attaccate spuntano a destra del loro ospite, dietro di lui, una ogni PASSO_ATTACCATA punti.
func _metti_attaccate(posti: Array) -> Array:
	var r: Array = []
	for p in posti:
		var ospite: int = p[0]
		for k in range(_attaccate.get(ospite, []).size() - 1, -1, -1):
			var c: int = _attaccate[ospite][k]
			var tappato := _tappata(ospite)
			var m: Vector2 = p[2]
			var passo := PASSO_ATTACCATA * m.x / CartaVista.GRANDE.x
			var x_posto: float = p[1].x - ((m.y - m.x) / 2.0 if tappato else 0.0)
			var largo: float = m.y if tappato else m.x
			var dove := Vector2(x_posto + largo + passo * (k + 1) - m.x, p[1].y)
			r.append([c, dove, m])
			_attaccate_disegnate += 1
		r.append(p)
	return r


## Carte uguali in un solo mucchio con il numero: le terre dalla Fase 4, e dalla prova del 09/12/2026 anche
## pedine e permanenti uguali (Cibo, Indizio, Tesoro, creature pedina), che a 4 riempivano i riquadri.
## Uguali vuol dire stesso nome, tappate o no, stessa forza e costituzione, segnalini, danno, debolezza da
## evocazione, scelte o no in una richiesta in corso; chi attacca, blocca o ha carte attaccate resta da solo.
## Restituisce gli id delle carte da mostrare; il numero per ciascuna è in _quante.
func _raggruppa(carte: Array) -> Array:
	var gruppi: Dictionary = {}
	var ordine: Array = []
	for c in carte:
		var chiave := _chiave_mucchio(c)
		if chiave == "":
			chiave = "sola|%d" % c
		if not gruppi.has(chiave):
			gruppi[chiave] = []
			ordine.append(chiave)
		gruppi[chiave].append(c)
	var r: Array = []
	for chiave in ordine:
		var primo: int = gruppi[chiave][0]
		if gruppi[chiave].size() > 1:
			_quante[primo] = gruppi[chiave].size()
			_membri[primo] = gruppi[chiave]
		r.append(primo)
	return r


## La chiave di un mucchio; vuota per una carta che deve restare da sola.
func _chiave_mucchio(c: int) -> String:
	var k := stato.carta(c)
	var s := stato.stato_carta(c)
	if k.get("Attacking") == true or k.get("Blocking") == true or _attaccate.has(c) or s.is_empty():
		return ""
	# Prova a 4 del 13/12/2026: nel mucchio «Dragon Token ×2» si poteva scegliere un solo bloccante, perché il
	# clic sul mucchio sceglie sempre la stessa carta (quella in cima). Una pedina che hai appena scelto, o che
	# blocca o attacca già mentre dichiari, esce dal mucchio: il clic seguente sul mucchio prende un'altra pedina.
	if c in combattimento._bloccanti_scelti or c in combattimento._bloccanti_preparati or c in combattimento._attaccanti_scelti or _in_combattimento.has(c):
		return ""
	return "|".join([TestiTavolo._parola(s.get("Name")), str(_tappata(c)), str(s.get("Power")), str(s.get("Toughness")),
		str(k.get("Counters")), str(k.get("Damage")), str(k.get("Sickness")), str(k.get("Token")),
		str(stato.in_selezione("scelte", c))])


## Una fila di carte centrata. Una carta tappata è girata e occupa la sua altezza in larghezza.
## Se le carte non ci stanno, la fila si comprime in proporzione e le carte si sovrappongono.
## «misura» e «a_sinistra» per il tavolo a più giocatori: carte più piccole, file allineate a sinistra nel riquadro.
func _fila(carte: Array, y: float, x_min: float, larghezza_max: float, avanti: float, posti: Array, stacco: int = -1,
		misura := CartaVista.GRANDE, a_sinistra := false) -> void:
	if carte.is_empty():
		return
	var spazi: Array = []
	var totale := 0.0
	var scarto := 10.0 if misura.x >= CartaVista.GRANDE.x else 6.0
	for i in carte.size():
		var c: int = carte[i]
		var w := misura.y if _tappata(c) else misura.x
		# Spazio in più per le carte attaccate che spuntano a destra, e lo stacco fra terre e artefatti
		w += PASSO_ATTACCATA * misura.x / CartaVista.GRANDE.x * _attaccate.get(c, []).size()
		if i == stacco - 1:
			w += STACCO_FILA * misura.x / CartaVista.GRANDE.x
		spazi.append(w + scarto)
		totale += w + scarto
	totale -= scarto
	# Compressa, la fila accorcia i passi fra le carte ma l'ultima resta intera: è lei che deve
	# finire dentro larghezza_max (prima la fila sforava sulla pila e sul testo della richiesta)
	var ultima: float = spazi[-1] - scarto
	var scala: float = 1.0 if totale <= larghezza_max else maxf(0.05, (larghezza_max - ultima) / maxf(1.0, totale - ultima))
	var occupata: float = totale if scala >= 1.0 else larghezza_max
	var x: float = x_min if a_sinistra else max(x_min, (LARGHEZZA - occupata) / 2.0)
	for i in carte.size():
		var c: int = carte[i]
		var dove := Vector2(x, y)
		if _tappata(c):
			# La rotazione avviene attorno al centro: si sposta per farla stare nel suo spazio
			dove += Vector2((misura.y - misura.x) / 2.0, 0)
		if stato.carta(c).get("Attacking") == true or stato.carta(c).get("Blocking") == true:
			# Una carta dritta è più alta di una tappata: avanza meno, per non coprire la fase in corso
			dove.y += avanti if _tappata(c) else avanti / 4.0
		posti.append([c, dove, misura])
		x += spazi[i] * scala


func _tappata(id: int) -> bool:
	return stato.carta(id).get("Tapped") == true


## «gradi» e «perno»: una carta girata attorno a un punto (la mano a ventaglio del tavolo 3D), già prima del
## movimento, così il movimento va verso la posizione girata.
func _metti_carta(id: int, dove: Vector2, misura: Vector2, intera := false, gradi := 0.0,
		perno := Vector2(-1, -1)) -> void:
	var s := stato.stato_carta(id)
	var segno := "" if s.is_empty() else _che_segno(id)
	var nome_pezzo := "carta_%s_%d" % ["piano" if _sul_piano else "schermo", id]
	var chiave := _chiave_carta(id, s, misura, intera, segno)
	var pezzo := {}
	if chiave.is_empty():
		_riuso.lascia(nome_pezzo)
	else:
		pezzo = _riuso.prendi(nome_pezzo, chiave, _livello)
	var vista: Control
	if not pezzo.is_empty():
		# La carta è identica a prima: resta lei, si ferma il suo movimento e si rimette dritta come appena fatta
		vista = pezzo["nodi"][0]
		_ferma_moto(vista)
		vista.rotation = pezzo["giro"]
		vista.scale = Vector2.ONE
		vista.modulate = Color.WHITE
	elif s.is_empty():
		vista = CartaVista.dorso(misura)
	else:
		if intera:
			vista = CartaVista.intera(s, misura)
		elif _sul_piano:
			# Tavolo 3D: la carta del mockup, con «×N» dentro per un mucchio di carte uguali
			vista = CartaVista.sul_tavolo(s, _tappata(id), misura, _quante.get(id, 1))
		else:
			vista = CartaVista.fronte(s, _tappata(id), misura)
		vista.mouse_filter = Control.MOUSE_FILTER_STOP
		_zoom_su(vista, id)
		if not stato.miei.is_empty():
			vista.gui_input.connect(_su_clic.bind(_clic_carta.bind(id)))
			vista.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_segno_3d(vista, segno, misura)
		_segnalini(vista, id, misura)
		_danno_su_carta(vista, id, misura)
		# La carta intera non si vela: Scryfall non permette di scurire l'immagine
		if _spenta(id, s) and not vista.has_meta("intera"):
			vista.add_child(CartaVista.velo_3d(misura, float(vista.get_meta("fascia"))) if vista.has_meta("fascia")
					else CartaVista.velo(misura, CartaVista.e_terra(s)))
	var giro := vista.rotation
	vista.position = dove
	vista.pivot_offset = misura / 2 if perno.x < 0.0 else perno
	if gradi != 0.0:
		vista.rotation_degrees = gradi
	_viste[id] = vista
	if _sul_piano:
		# Tavolo 3D: per zoom, frecce, movimenti e prove conta dove la carta si vede sullo schermo
		var r := Piano3D.rettangolo_sullo_schermo(Rect2(dove, misura), vista.rotation)
		_dove[id] = {"pos": r.position, "rot": 0.0, "misura": r.size, "piano": true}
	else:
		_dove[id] = {"pos": dove, "rot": vista.rotation, "misura": misura}
	for m in _membri.get(id, []):
		_dove[m] = _dove[id]
	if not pezzo.is_empty():
		voli._muovi(vista, id)
		return
	voli._metti_alone(vista, id, misura)
	var quante: int = _quante.get(id, 1)
	if quante > 1 and not vista.has_meta("fascia"):
		# Due dorsi sfalsati dietro la carta danno l'idea del mucchio
		for k in [2, 1]:
			var dietro := CartaVista.fronte(s, _tappata(id), misura)
			dietro.position = dove + Vector2(4 * k, -4 * k)
			dietro.modulate = Stile.CARTA_DIETRO
			_livello.add_child(dietro)
		var etichetta := _testo("×%d" % quante, 14, Color.WHITE)
		var fondo := Panel.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Stile.INCHIOSTRO
		st.set_corner_radius_all(10)
		fondo.add_theme_stylebox_override("panel", st)
		fondo.size = Vector2(40, 22)
		fondo.position = Vector2(misura.x / 2 - 20, misura.y / 2 - 11)
		fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		etichetta.position = Vector2(6, 1)
		fondo.add_child(etichetta)
		_livello.add_child(vista)
		# Il numero sta sopra la carta e resta dritto anche se la carta è tappata
		fondo.position += dove
		_livello.add_child(fondo)
		voli._muovi(vista, id)
		return
	var da := _livello.get_child_count()
	_livello.add_child(vista)
	if not chiave.is_empty():
		var nuovo := _riuso.tieni(nome_pezzo, chiave, _livello, da)
		nuovo["giro"] = giro
	voli._muovi(vista, id)


## Tutto quello da cui dipende l'aspetto di una carta (vedi riuso.gd). Vuota: questa volta la carta si rifà comunque.
func _chiave_carta(id: int, s: Dictionary, misura: Vector2, intera: bool, segno: String) -> Array:
	var quante: int = _quante.get(id, 1)
	var alone: Variant = null
	if voli._alone.has(id):
		if int(voli._alone[id]["fino"]) != 0:
			return []  # l'alone dorato sfuma da solo: ogni volta riparte dal punto giusto
		alone = voli._alone[id]["colore"]
	# La carta della mano sotto il mouse è alzata (_ventaglio_al_mouse); un mucchio fuori dal piano ha pezzi in più
	if (intera and id == _mano_alzata) or (quante > 1 and not _sul_piano) \
			or _riuso.usato("carta_%s_%d" % ["piano" if _sul_piano else "schermo", id]):
		return []
	return [misura, intera, s.hash(), stato.carta(id).hash(), quante, segno, segno == "sceglibile" and stato.scelta_sul_tavolo(),
			alone, not s.is_empty() and _spenta(id, s), stato.miei.is_empty(), CartaVista.immagini_di(s, intera)]


## Ferma l'animazione di una carta che resta sul tavolo: il ridisegno ne fa partire un'altra da dove si trova.
static func _ferma_moto(vista: Control) -> void:
	if vista.has_meta("moto"):
		var t: Variant = vista.get_meta("moto")
		if t is Tween and (t as Tween).is_valid():
			(t as Tween).kill()
		vista.remove_meta("moto")


## Il giro della partita (prova del 09/12/2026: «come facciamo già ad essere al turno 11?»). Forge conta un
## turno per ogni giocatore; un giro finisce quando tutti hanno giocato il loro. Il client ricorda di chi era
## ogni turno visto: il giro è quante volte è tornato il turno di chi ha cominciato.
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


# ---------------------------------------------------------------- leggibilità: frecce e movimenti (Issue #13)

# Regole del mockup approvato: ogni movimento racconta qualcosa che il motore ha già deciso,
# dura meno di mezzo secondo (la carta dell'IA si ferma 0,6 s, saltabile con un clic) e non blocca i comandi.

func _invia_priorita() -> void:
	if stato.miei.is_empty() or stato.e_finita():
		return
	_priorita_inviata = true
	_comando({"azione": "passaggioAutomatico", "attivo": priorita_automatica})


func _carica_priorita() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FILE_IMPOSTAZIONI) == OK:
		priorita_automatica = String(cfg.get_value("tavolo", "priorita", "automatica")) != "completa"


func _salva_priorita() -> void:
	var cfg := ConfigFile.new()
	cfg.load(FILE_IMPOSTAZIONI)
	cfg.set_value("tavolo", "priorita", "automatica" if priorita_automatica else "completa")
	cfg.save(FILE_IMPOSTAZIONI)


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


## Prova del 09/12/2026 («i segnalini non vengono visualizzati», Dragon's Hoard): una pillola per tipo di
## segnalino in alto a sinistra sull'illustrazione. È figlia della carta, quindi ruota con lei se è tappata.
func _segnalini(vista: Control, id: int, misura: Vector2) -> void:
	var testi := TestiTavolo.testi_segnalini(stato.carta(id).get("Counters"))
	if testi.is_empty():
		return
	var scala := misura.x / CartaVista.GRANDE.x
	var taglia := maxi(8, int(round(11.0 * scala)))
	# Sotto la fascia del nome
	var y := float(vista.get_meta("fascia")) + 3.0 if vista.has_meta("fascia") else misura.y * 0.16
	for t in testi.slice(0, 4):
		var l := _testo(t, taglia, Stile.INCHIOSTRO)
		var st := StyleBoxFlat.new()
		st.bg_color = Stile.ORO_SCURO
		st.border_color = Stile.INCHIOSTRO
		st.set_border_width_all(1)
		st.set_corner_radius_all(int(8 * scala) + 2)
		st.content_margin_left = 4.0 * scala + 1.0
		st.content_margin_right = 4.0 * scala + 1.0
		l.add_theme_stylebox_override("normal", st)
		l.position = Vector2(3.0 * scala, y)
		vista.add_child(l)
		y += taglia + 6.0 * scala
		_segnalini_disegnati += 1


## Prova del 10/12/2026 («come Arena»): il danno che una creatura ha già preso in questo turno, in tempo reale,
## anche nei combattimenti fra le IA. Pillola rossa «N danni» in basso a sinistra, sopra l'illustrazione; quando il
## danno sale la pillola pulsa una volta. Forge toglie il danno a fine turno, e la pillola sparisce con lui.
var _danno_visto: Dictionary = {}  # id carta → danno all'ultimo disegno
var _danni_disegnati := 0  # prova: pillole del danno disegnate


func _danno_su_carta(vista: Control, id: int, misura: Vector2) -> void:
	var danno := TestiTavolo._numero(stato.carta(id).get("Damage"))
	var prima := int(_danno_visto.get(id, 0))
	_danno_visto[id] = danno
	if danno <= 0 or TestiTavolo._parola(stato.carta(id).get("Zone")) != "Battlefield":
		return
	var scala := misura.x / CartaVista.GRANDE.x
	var taglia := maxi(9, int(round(13.0 * scala)))
	# Prova a 4 del 13/12/2026: «−1» si leggeva come un segnalino −1/−1 (Lathliss restava 6/6). È il danno
	# che la creatura ha già preso in questo turno: si scrive in parole.
	var l := _testo(TestiTavolo.testo_danno(danno), taglia, Color.WHITE)
	l.tooltip_text = "Danno subito in questo turno: %d. Se arriva alla costituzione la creatura muore; Forge lo toglie a fine turno." % danno
	# Prova a 4 del 13/12/2026: Capricious Sliver con 3 danni e costituzione 3 restava in campo. Era giusto
	# (Sliver Hivelord dà indistruttibile a tutti i Sliver), ma il tavolo non lo diceva.
	var s := stato.stato_carta(id)
	if danno >= TestiTavolo._numero(s.get("Toughness"), 999) and TestiTavolo.ha_parola_chiave(s, "INDESTRUCTIBLE"):
		l.text = "%s · indistruttibile" % TestiTavolo.testo_danno(danno)
		l.tooltip_text = "Danno subito in questo turno: %d, quanto la costituzione, ma la creatura è indistruttibile (anche se glielo dà un'altra carta): non muore per i danni." % danno
	var st := StyleBoxFlat.new()
	st.bg_color = ROSSO
	st.border_color = Color.WHITE
	st.set_border_width_all(1)
	st.set_corner_radius_all(int(9 * scala) + 2)
	st.content_margin_left = 5.0 * scala + 1.0
	st.content_margin_right = 5.0 * scala + 1.0
	l.add_theme_stylebox_override("normal", st)
	l.position = Vector2(3.0 * scala, misura.y * 0.58)
	vista.add_child(l)
	_danni_disegnati += 1
	if danno > prima and not Movimenti.spente():
		l.pivot_offset = Vector2(12, 10) * scala
		var t := l.create_tween()
		t.tween_property(l, "scale", Vector2(1.5, 1.5), 0.12)
		t.tween_property(l, "scale", Vector2.ONE, 0.18)
		_piano.segui(t, l)


## I giocatori che la richiesta di Forge chiede di toccare (bersagli «giocatore» della selezione).
func _giocatori_da_scegliere() -> Array:
	var r: Array = []
	for b in stato.selezione.get("bersagli", []):
		if typeof(b) == TYPE_DICTIONARY and String(b.get("rif", "")) == "giocatore":
			r.append(int(b.get("id", -1)))
	return r


## Fase 5, bersagli: durante una scelta sul tavolo le carte in campo che non puoi scegliere
## hanno la cornice velata (le terre no, come nel mockup). Le scelte valide brillano in azzurro.
func _spenta(id: int, s: Dictionary) -> bool:
	# A più giocatori, mentre blocchi: gli attaccanti che vanno verso un altro giocatore non si possono bloccare
	if _a_piu and stato.carta(id).get("Attacking") == true and combattimento._in_dichiarazione_blocchi() \
			and TestiTavolo._numero(stato.carta(id).get("Controller"), -1) != stato.io() and not (id in combattimento._attaccanti()):
		return true
	if not stato.scelta_sul_tavolo() or CartaVista.e_terra(s):
		return false
	if TestiTavolo._parola(stato.carta(id).get("Zone")) != "Battlefield":
		return false
	return not (stato.in_selezione("carte", id) or stato.in_selezione("bersagli", id) or stato.in_selezione("scelte", id))


## Un clic mentre una carta dell'IA è mostrata al centro porta subito il movimento alla fine.
func _input(evento: InputEvent) -> void:
	if evento is InputEventMouse:
		_mouse_premuto = evento.button_mask != 0
	if voli._rivelazioni.is_empty():
		return
	if evento is InputEventMouseButton and evento.pressed:
		for t in voli._rivelazioni.duplicate():
			if t.is_valid():
				t.custom_step(10.0)
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- Fase 4: interazione

## Che segno ha una carta: giocabile, da scegliere, scelta, in attacco o in uno scontro. Il segno (_segno_3d) è figlio
## della carta, quindi ruota con lei se è tappata.
func _che_segno(id: int) -> String:
	var c := stato.carta(id)
	var segno := ""
	if id in combattimento._bloccanti_scelti or id in combattimento._bloccanti_preparati or id in combattimento._attaccanti_scelti or stato.in_selezione("scelte", id):
		segno = "scelta"
	elif stato.in_selezione("carte", id) or stato.in_selezione("bersagli", id):
		segno = "sceglibile"
	elif stato.in_selezione("agibili", id):
		segno = "giocabile"
	elif c.get("Attacking") == true:
		segno = "attacca"
	# Come nel mockup: chi blocca e chi è bloccato hanno il contorno rosso dello scontro
	if segno in ["", "attacca"] and (c.get("Blocking") == true or (c.get("Attacking") == true and combattimento._bloccata(id))):
		segno = "scontro"
	return segno


## Come nel mockup: un contorno pulito con un poco di luce attorno alla carta.
## Giallo acceso per una carta che puoi giocare, staccato dalla carta con un filo scuro: d'ottone e sottile si perdeva
## sulle carte rosse e dorate (prova del responsabile del 23/12/2026). Rosa per una scelta valida
## (più spesso e più acceso quando è già scelta), arancio per una creatura che attacca.
func _segno_3d(vista: Control, segno: String, misura: Vector2) -> void:
	var colore: Color
	match segno:
		"giocabile":
			colore = Stile.GIOCABILE
		"sceglibile", "scelta":
			colore = Stile.ROSA
		"attacca":
			colore = Stile.COMBATTIMENTO
		"scontro":
			colore = Stile.BLOCCO
		_:
			return
	var scelta := segno == "scelta"
	var giocabile := segno == "giocabile"
	var luce := Piano3D.luce_attorno(Rect2(Vector2.ZERO, misura), Color(colore, 0.95 if scelta or giocabile else 0.75),
			24.0 if scelta or giocabile else 18.0)
	luce.name = "Luce"
	vista.add_child(luce)
	vista.move_child(luce, 0)
	var anello := Panel.new()
	var st := StyleBoxFlat.new()
	st.draw_center = false
	st.border_color = colore
	st.set_border_width_all(4 if giocabile else (3 if scelta else 2))
	st.set_corner_radius_all(Stile.RAGGIO_CARTA + 2)
	st.set_expand_margin_all(4.0 if giocabile else 2.0)
	st.anti_aliasing_size = 1.0
	if giocabile:
		var filo := Panel.new()
		var st_filo := StyleBoxFlat.new()
		st_filo.draw_center = false
		st_filo.border_color = Stile.TAVOLO_INCHIOSTRO
		st_filo.set_border_width_all(2)
		st_filo.set_corner_radius_all(Stile.RAGGIO_CARTA)
		filo.add_theme_stylebox_override("panel", st_filo)
		filo.size = misura
		filo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vista.add_child(filo)
	anello.add_theme_stylebox_override("panel", st)
	anello.size = misura
	anello.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if segno == "sceglibile" and stato.scelta_sul_tavolo():
		# Scelta valida sul tavolo: la prova la cerca per nome
		anello.name = "Valida"
	vista.add_child(anello)


func _su_clic(evento: InputEvent, azione: Callable) -> void:
	if evento is InputEventMouseButton and evento.pressed and evento.button_index == MOUSE_BUTTON_LEFT:
		azione.call()


func _comando(dati: Dictionary) -> void:
	# L'alone dell'ultima mossa dell'IA resta finché non agisci
	for id in voli._alone.keys():
		if int(voli._alone[id]["fino"]) == 0:
			voli._alone.erase(id)
	if _connessione.invia("comando", dati) and _prova:
		print("[client] comando ", JSON.stringify(dati))


func _clic_carta(id: int) -> void:
	if not stato.richiesta.is_empty():
		return
	# A più giocatori si attacca come si blocca: prima le creature (anche più d'una), poi l'avversario.
	# Prova del 10/12/2026: un clic su una creatura che attacca la toglie, un altro la rimette contro lo stesso.
	if combattimento._attacco_in_due_clic():
		var mia := id in stato.zona(stato.io(), "Battlefield") and not CartaVista.e_terra(stato.stato_carta(id))
		if mia and stato.carta(id).get("Attacking") == true:
			var d := combattimento._difensore_di(id)
			if not d.is_empty():
				combattimento._bersaglio_di[id] = d
			for comando in combattimento._comandi_ritiro(id):
				_comando(comando)
			combattimento._attaccanti_scelti.erase(id)
			combattimento._ultimi_attaccanti.erase(id)
			_da_ridisegnare = true
			return
		if mia and stato.in_selezione("agibili", id):
			combattimento._ultimi_attaccanti.clear()
			if id in combattimento._attaccanti_scelti:
				combattimento._attaccanti_scelti.erase(id)
			elif combattimento._bersaglio_di.has(id) and combattimento._difensori_possibili().has(combattimento._bersaglio_di[id]):
				combattimento._attacca([id], combattimento._bersaglio_di[id])
			else:
				combattimento._attaccanti_scelti.append(id)
			_da_ridisegnare = true
			return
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


## «Drago Tonante e Lathliss» per i testi delle istruzioni.
func _nomi_carte(ids: Array) -> String:
	var nomi: Array = []
	for c in ids:
		nomi.append(TestiTavolo._parola(stato.stato_carta(int(c)).get("Name"), "la creatura scelta"))
	if nomi.size() <= 1:
		return "" if nomi.is_empty() else String(nomi[0])
	return ", ".join(PackedStringArray(nomi.slice(0, -1))) + " e " + String(nomi[-1])


func _premi(quale: String) -> void:
	if stato.richiesta.is_empty() and stato.tocca_a_me() and bool(stato.pulsanti.get(quale, {}).get("attivo", false)):
		_comando({"azione": quale})


func _unhandled_input(evento: InputEvent) -> void:
	# Con il menu di pausa aperto i tasti non arrivano al tavolo: Esc lo chiude, gli altri non fanno nulla
	if _pausa != null:
		if evento is InputEventKey:
			if evento.pressed and not evento.echo and evento.keycode == KEY_ESCAPE:
				_chiudi_pausa()
			get_viewport().set_input_as_handled()
		return
	if evento is InputEventKey and evento.pressed and not evento.echo and evento.keycode == KEY_ESCAPE:
		# Esc fa una cosa sola, nell'ordine: chiude la cronistoria grande, poi l'ingrandimento di una carta;
		# solo se non c'è niente da chiudere apre il menu di pausa
		if storia._cronistoria_grande != null:
			storia._chiudi_cronistoria()
		elif _dettaglio_id >= 0:
			_togli_dettaglio()
		elif _pausa_possibile():
			_apri_pausa()
		else:
			return
		get_viewport().set_input_as_handled()
		return
	# Barra spaziatrice o Invio: il pulsante principale, come nei client digitali
	if evento is InputEventKey and evento.pressed and not evento.echo \
			and evento.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		# Con un'abilità che adesso non farebbe nulla il pulsante principale è «Lascia stare» (prova del 16/12/2026)
		_premi("annulla" if storia._condizione_pagamento() != "" else "ok")
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- finestre del tavolo 3D (Issue #114, blocco 5a)

## Il colore del posto di un giocatore sul tavolo 3D (tu verde, gli avversari blu, crema, rosso).
func _colore_giocatore(id: int) -> Color:
	return _colori_posti.get(id, Stile.GIOCATORE_TU)


# ---------------------------------------------------------------- cronistoria e riquadri (15/12/2026)

## La tua carta che sta passando sulla pila: Forge l'ha già tolta dalla mano ma la mette nella pila solo a
## lancio finito (scelte di modalità, X, costi aggiuntivi). -1 se non c'è.
func _carta_in_lancio() -> int:
	var sulla_pila := {}
	for o in stato.pila():
		sulla_pila[TestiTavolo._numero(o.get("SourceCard"), -1)] = true
	for c in voli._in_transito(stato.giocatori()):
		if not sulla_pila.has(c) and TestiTavolo._numero(stato.carta(c).get("Controller"), -1) == stato.io() \
				and not stato.stato_carta(c).is_empty():
			return int(c)
	return -1


## Prova del 10/12/2026 (vale per ogni carta, non solo Cultivate): quando scegli sul tavolo i bersagli o le
## carte di una magia o di un'abilità, la sua carta resta grande e leggibile a sinistra, come accanto alle
## finestre. Nel tavolo 1 contro 1 al posto dell'ingrandimento; a 4 sotto il tuo pannello, un po' più piccola,
## per non coprire il campo di IA 1. Il mouse su un'altra carta la ingrandisce sopra, come sempre.
var _carte_scelta_mostrate := 0  # prova: ridisegni con la carta grande durante una scelta sul tavolo


func _carta_della_scelta_sul_tavolo() -> void:
	if stato.miei.is_empty() or not stato.tocca_a_me():
		return
	if not stato.scelta_sul_tavolo() and finestre._carte_fuori().is_empty():
		return
	var id := TestiTavolo._numero(stato.prompt.get("carta"), -1)
	var s := stato.stato_carta(id) if id >= 0 else {}
	if s.is_empty():
		return
	var vista := CartaVista.dettaglio(s)
	vista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vista.scale = Vector2(0.75, 0.75)  # a sinistra, fra il ritratto di chi siede a sinistra e le ultime azioni
	vista.position = Vector2(16, 150)
	_livello.add_child(vista)
	_carte_scelta_mostrate += 1


# ---------------------------------------------------------------- dettaglio al passaggio del mouse

## Seconda prova del 10/12/2026: a ogni mossa dell'IA il tavolo si ridisegna, la carta sotto il mouse sparisce
## e ricompare, e l'ingrandimento si spegneva e riaccendeva. Ora resta acceso se il mouse torna subito sulla
## stessa carta (è la stessa carta ridisegnata) e si rifà solo se la carta è cambiata.
## Prova sulla 0.7.0-alpha.11: dopo un ridisegno la carta nuova sotto il mouse fermo non riceve
## «mouse_entered» finché il mouse non si muove, e l'ingrandimento spariva. Ora si guarda la posizione del
## mouse: resta aperto finché il mouse sta su una carta con lo stesso numero (anche ridisegnata), e si chiude
## quando il mouse va altrove o la carta non c'è più.
var _dettaglio_id := -1
var _dettaglio_impronta := 0
var _dettaglio_fine_ms := 0
var _dettaglio_da_mouse := false
var _dettaglio_controllo_ms := 0
var _viste_zoom: Array = []  # [controllo, numero della carta]: dove il mouse fa comparire l'ingrandimento
const ATTESA_FINE_DETTAGLIO_MS := 150


## Il controllo «c» mostra la carta «id» ingrandita quando il mouse ci passa sopra.
func _zoom_su(c: Control, id: int) -> void:
	c.mouse_entered.connect(_mostra_dettaglio.bind(id))
	c.mouse_exited.connect(_nascondi_dettaglio)
	_viste_zoom.append([c, id])


## Il mouse sta sopra una carta disegnata con questo numero?
func _carta_sotto_il_mouse(id: int) -> bool:
	if id >= 0 and id == _mano_alzata:
		return true
	var mouse := get_viewport().get_mouse_position()
	var vive: Array = []
	var trovata := false
	for v in _viste_zoom:
		var c: Variant = v[0]
		if not is_instance_valid(c) or (c as Control).is_queued_for_deletion():
			continue
		vive.append(v)
		var controllo := c as Control
		if int(v[1]) == id and controllo.is_inside_tree() and controllo.is_visible_in_tree() \
				and contiene_punto(controllo, _piano.mouse_in_pixel() if _piano.contiene(controllo) else mouse):
			trovata = true
	_viste_zoom = vive
	return trovata


## Il punto (in coordinate dello schermo) cade dentro il controllo così come è disegnato, anche ruotato.
## Prova a 4 del 13/12/2026: «get_global_rect» ignora la rotazione. Una carta tappata è girata di 90 gradi,
## e nelle file ammassate se ne vede solo la parte che sporge a sinistra, fuori dal rettangolo dritto:
## il mouse fermo lì sembrava «altrove» e l'ingrandimento si chiudeva dopo un quarto di secondo.
static func contiene_punto(c: Control, punto: Vector2) -> bool:
	var locale: Vector2 = c.get_global_transform().affine_inverse() * punto
	return Rect2(Vector2.ZERO, c.size).has_point(locale)


func _mostra_dettaglio(id: int, da_mouse := true) -> void:
	_dettaglio_fine_ms = 0
	_dettaglio_da_mouse = da_mouse
	var s := _per_dettaglio(id)
	if s.is_empty():
		_togli_dettaglio()
		return
	if id == _dettaglio_id and s.hash() == _dettaglio_impronta and _dettaglio.get_child_count() > 0:
		return
	for f in _dettaglio.get_children():
		f.queue_free()
	_dettaglio.position = _posto_dettaglio(id)
	_dettaglio.add_child(CartaVista.dettaglio(s))
	_dettaglio_id = id
	_dettaglio_impronta = s.hash()


const POSTO_DETTAGLIO := Vector2(40, 110)


## Dove si apre l'ingrandimento. Prova a 4 del 13/12/2026 (Gadrak, IA 1): mentre sceglievi un bersaglio lo
## zoom, sempre in alto a sinistra, copriva proprio le carte valide del settore di IA 1. Prova sulla
## 0.7.0-alpha.18: anche fuori dalle scelte lo zoom copriva le carte di IA 1. Ora, sempre: si cercano i posti del
## tavolo (gli angoli, accanto alla carta guardata e una griglia su tutto il tavolo) e si prende quello che copre
## meno carte; le scelte valide e la carta guardata pesano molto di più. Fra i posti liberi, il più vicino
## alla carta guardata, così lo zoom compare accanto a lei.
func _posto_dettaglio(id: int) -> Vector2:
	var ostacoli: Array = []
	var pesi: Array = []
	for r in _ostacoli_dettaglio(id):
		ostacoli.append(r)
		pesi.append(PESO_SCELTA)
	for k in _dove:
		if k != id and voli._disegnata(int(k)):
			ostacoli.append(voli._rettangolo(int(k)))
			pesi.append(1.0)
	for k in _righe_pila_dove:
		ostacoli.append(_righe_pila_dove[k])
		pesi.append(1.0)
	var vicino := voli._centro_carta(id) if _dove.has(id) else POSTO_DETTAGLIO
	return posto_migliore(_posti_dettaglio(id) + griglia_posti(CartaVista.DETTAGLIO), ostacoli, pesi,
			CartaVista.DETTAGLIO, vicino)


## Quanto pesa coprire una scelta valida o la carta guardata rispetto a una carta qualunque.
const PESO_SCELTA := 50.0
const PASSO_GRIGLIA_ZOOM := 24.0


## Tutti i posti del tavolo per un riquadro di questa misura, ogni PASSO_GRIGLIA_ZOOM punti, dentro i bordi.
static func griglia_posti(misura: Vector2) -> Array:
	var posti: Array = []
	var y := 8.0
	while y <= ALTEZZA - misura.y - 8.0:
		var x := 8.0
		while x <= LARGHEZZA - misura.x - 8.0:
			posti.append(Vector2(x, y))
			x += PASSO_GRIGLIA_ZOOM
		y += PASSO_GRIGLIA_ZOOM
	return posti


## Il posto che copre meno (area coperta × peso dell'ostacolo); a parità, il più vicino a «vicino» (il centro
## dello zoom il più possibile vicino a lui).
static func posto_migliore(posti: Array, ostacoli: Array, pesi: Array, misura: Vector2, vicino: Vector2) -> Vector2:
	var migliore: Vector2 = posti[0]
	var costo_min := INF
	var distanza_min := INF
	for p in posti:
		var area := Rect2(p, misura)
		var costo := 0.0
		for i in ostacoli.size():
			var o: Rect2 = ostacoli[i]
			if area.intersects(o):
				costo += area.intersection(o).get_area() * float(pesi[i])
				if costo > costo_min:
					break
		var distanza := (area.get_center()).distance_squared_to(vicino)
		if costo < costo_min - 0.5 or (absf(costo - costo_min) <= 0.5 and distanza < distanza_min):
			costo_min = costo
			distanza_min = distanza
			migliore = p
	return migliore


func _posti_dettaglio(id: int) -> Array:
	var d := CartaVista.DETTAGLIO
	var posti: Array = [POSTO_DETTAGLIO, Vector2(40, ALTEZZA - d.y - 8), Vector2(LARGHEZZA - d.x - 14, 110),
			Vector2(LARGHEZZA - d.x - 14, ALTEZZA - d.y - 8)]
	if _dove.has(id):
		# Accanto alla carta guardata, a destra o a sinistra, alla sua altezza
		var r := voli._rettangolo(id)
		var y := clampf(r.position.y + r.size.y / 2.0 - d.y / 2.0, 8.0, ALTEZZA - d.y - 8.0)
		posti.append(Vector2(minf(r.end.x + 12.0, LARGHEZZA - d.x - 8.0), y))
		posti.append(Vector2(maxf(r.position.x - d.x - 12.0, 8.0), y))
	return posti


## I rettangoli che lo zoom non deve coprire: le scelte valide disegnate, i giocatori da scegliere e la carta
## sotto il mouse (coperta, il mouse finirebbe sullo zoom).
func _ostacoli_dettaglio(id: int) -> Array:
	var ostacoli: Array = []
	for chiave in ["carte", "bersagli", "scelte"]:
		for x in stato.selezione.get(chiave, []):
			if x is Dictionary:
				if String(x.get("rif", "")) == "giocatore" and _centri_giocatore.has(int(x.get("id", -1))):
					var centro: Vector2 = _centri_giocatore[int(x.get("id", -1))]
					ostacoli.append(Rect2(centro - Vector2(40, 63), Vector2(80, 104)))
					continue
				x = int(x.get("id", -1))
			var c := int(x)
			if voli._disegnata(c):
				ostacoli.append(voli._rettangolo(c))
			elif _righe_pila_dove.has(c):
				ostacoli.append(_righe_pila_dove[c])
	if _dove.has(id):
		ostacoli.append(voli._rettangolo(id))
	# Lo zoom aperto dalla cronistoria grande o dal riquadro «ti ha preso di mira» va accanto, non sopra
	if storia._cronistoria_grande != null:
		ostacoli.append(storia._rettangolo_cronistoria())
	if storia._riquadro_area.has_area():
		ostacoli.append(storia._riquadro_area)
	return ostacoli


## Il primo posto che non copre nessun ostacolo; se non c'è, quello che ne copre meno (a parità, il primo).
static func posto_libero(posti: Array, ostacoli: Array, misura: Vector2) -> Vector2:
	var migliore: Vector2 = posti[0]
	var coperto_min := INF
	for p in posti:
		var area := Rect2(p, misura)
		var coperto := 0.0
		for o in ostacoli:
			coperto += area.intersection(o as Rect2).get_area()
		if coperto <= 0.0:
			return p
		if coperto < coperto_min:
			coperto_min = coperto
			migliore = p
	return migliore


## Lo stato della carta come lo mostra l'ingrandimento. Prova a 4 del 13/12/2026: l'effetto «Radiation» (Fallout)
## non ha testo stampato e lo zoom mostrava il riquadro vuoto: qui prende la regola in italiano e quanti
## segnalini radiazione ha il suo giocatore.
func _per_dettaglio(id: int) -> Dictionary:
	var s := stato.stato_carta(id)
	if s.is_empty() or TestiTavolo.descrizione_effetto(s).get("tipo") != "radiazioni":
		return s
	var d := s.duplicate()
	var chi := TestiTavolo._numero(stato.carta(id).get("Owner"), TestiTavolo._numero(stato.carta(id).get("Controller"), -1))
	var quanti := TestiTavolo.conta_segnalini(stato.giocatore(chi).get("Counters"), "RAD")
	d["Type"] = "Effetto"
	var di_chi := "I tuoi segnalini radiazione" if chi == stato.io() and not stato.miei.is_empty() \
			else "Segnalini radiazione di %s" % _nome_breve(chi)
	d["OracleText"] = TestiTavolo.REGOLA_RADIAZIONI + "\n\n%s: %d" % [di_chi, quanti]
	return d


## Ogni 100 ms: l'ingrandimento aperto dal mouse resta se il mouse è ancora sulla carta (ridisegnata o no),
## si aggiorna se la carta è cambiata (tappata, danno), si chiude se la carta non c'è più o il mouse è altrove.
func _controlla_dettaglio() -> void:
	if _dettaglio_id < 0 or not _dettaglio_da_mouse or Time.get_ticks_msec() < _dettaglio_controllo_ms:
		return
	_dettaglio_controllo_ms = Time.get_ticks_msec() + 100
	var s := _per_dettaglio(_dettaglio_id)
	if s.is_empty():
		_togli_dettaglio()
	elif _carta_sotto_il_mouse(_dettaglio_id):
		_dettaglio_fine_ms = 0
		if s.hash() != _dettaglio_impronta:
			_mostra_dettaglio(_dettaglio_id)
	elif _dettaglio_fine_ms == 0:
		_dettaglio_fine_ms = Time.get_ticks_msec() + ATTESA_FINE_DETTAGLIO_MS


## Il mouse ha lasciato la carta: l'ingrandimento si toglie poco dopo, se il mouse non è tornato su di lei.
func _nascondi_dettaglio() -> void:
	_dettaglio_fine_ms = Time.get_ticks_msec() + ATTESA_FINE_DETTAGLIO_MS


func _togli_dettaglio() -> void:
	for f in _dettaglio.get_children():
		f.queue_free()
	_dettaglio_id = -1
	_dettaglio_fine_ms = 0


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


# ---------------------------------------------------------------- menu iniziale (Fase 7)

func _apri_menu() -> void:
	_chiudi_schermate_mazzi()
	_regia.chiudi()
	if _nuova_partita != null:
		_nuova_partita.queue_free()
		_nuova_partita = null
	if _menu != null:
		_menu.queue_free()
	_menu = Menu.new()
	_menu.illustrazioni = illustrazioni
	_menu.ricorda = not _prova
	_menu.valori_impostazioni = _valori_impostazioni()
	_menu.gioca.connect(func() -> void: _apri_nuova_partita(_dati_mazzi))
	_menu.gioca_di_nuovo.connect(func(d: Dictionary) -> void:
		if not _connessione.invia("nuovaPartita", d):
			_menu.avvisa("Il gioco non risponde: chiudilo e riaprilo.")
		else:
			_menu.attendi("Preparo la partita…"))
	_menu.online.connect(_apri_online)
	_menu.mazzi.connect(_apri_mazzi_utente)
	_menu.scarica_tutte_attivo = _scarica_tutte_attivo()
	_menu.scarica_tutte.connect(func(attiva: bool) -> void:
		_salva_scarica_tutte(attiva)
		if attiva:
			_invia_mazzi("tutteLeCarte", {})
		else:
			illustrazioni.ferma_sfondo())
	# All'avvio del gioco (e a ogni ritorno al menu) si preparano in sottofondo le carte dei tuoi mazzi; quelle già
	# sul PC si saltano. Con «Scarica tutte» acceso, poi tutte le altre, finché non sono tutte sul PC.
	if Illustrazioni.attive and not _prova:
		_connessione.invia("precaricaMazzi", {})
		if _scarica_tutte_attivo():
			_connessione.invia("tutteLeCarte", {})
	_menu.impostazione.connect(func(quale: String, valore: String) -> void:
		match quale:
			"animazioni":
				Movimenti.scegli(valore)
			"suoni":
				Suoni.scegli(valore)
			"priorita":
				priorita_automatica = valore == "si"
				_salva_priorita()
		_menu.valori_impostazioni = _valori_impostazioni())
	add_child(_menu)
	if _prova:
		# Il pilota passa dal menu come una persona: «Gioca» apre «Nuova partita»
		_menu_provato = _menu.has_node("voce_gioca") and not _menu.ha_ultima()
		if not _menu_provato:
			prova._errori_menu.append("menu iniziale: manca «Gioca» o c'è un'ultima partita nella prova")
		# Paternità (LICENZE.md): il nome dell'autore nel menu e «Riconoscimenti» con i crediti dovuti
		var autore := _menu.get_node_or_null("autore") as Label
		if autore == null or not autore.text.contains(Menu.AUTORE):
			prova._errori_menu.append("menu iniziale: manca «di %s»" % Menu.AUTORE)
		for dovuto in [Menu.AUTORE, "Forge", "GPL-3.0", "Scryfall", "Wizards of the Coast", "Kenney"]:
			if not _menu.testo_riconoscimenti().contains(dovuto):
				prova._errori_menu.append("Riconoscimenti: manca «%s»" % dovuto)
		_menu.apri_riconoscimenti(true)
		if not _menu.has_node("riconoscimenti"):
			prova._errori_menu.append("Riconoscimenti: la finestra non si apre")
		_menu.apri_riconoscimenti(false)
		await get_tree().create_timer(0.2).timeout
		if _cartella_foto != "" and not _foto_menu_fatte:
			_foto_menu_fatte = true
			await prova._scatta("menu-iniziale.png")
			_menu.apri_impostazioni(true)
			await prova._scatta("menu-impostazioni.png")
			_menu.apri_impostazioni(false)
			_menu.apri_riconoscimenti(true)
			await prova._scatta("menu-riconoscimenti.png")
			_menu.apri_riconoscimenti(false)
		if _prova_editor and not _editor_provato:
			_editor_provato = true
			await prova_menu._prova_editor_mazzi()
			_apri_menu()
			return
		if _prova_online != "":
			await prova._clic_vero(_menu.get_node("voce_online"))
			await prova._aspetta(func() -> bool: return _regia.aperta(), 5)
			prova._errori_menu.append_array(await _regia.prova(_prova_da_ospite, _prova_online, _prova_mazzi, prova._clic_vero, prova._aspetta, prova_menu._foto_online))
			if not prova._errori_menu.is_empty():
				prova_menu._prova_online_fallita()
			return
		await prova_menu._prova_carta_gioca()


## «Scarica tutte le carte», salvato in impostazioni.cfg: resta acceso finché il giocatore non lo spegne.
func _scarica_tutte_attivo() -> bool:
	var cfg := ConfigFile.new()
	return cfg.load(Menu.FILE_IMPOSTAZIONI) == OK and bool(cfg.get_value("carte", "scarica_tutte", false))


func _salva_scarica_tutte(attiva: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load(Menu.FILE_IMPOSTAZIONI)
	cfg.set_value("carte", "scarica_tutte", attiva)
	cfg.save(Menu.FILE_IMPOSTAZIONI)


func _valori_impostazioni() -> Dictionary:
	return {
		"animazioni": Movimenti.scelta,
		"suoni": Suoni.scelta,
		"priorita": "si" if priorita_automatica else "no",
	}


## Il menu di pausa si apre solo con la partita sul tavolo: non nel menu, in «Nuova partita», nei mazzi o nell'editor
## (lì Esc ha già i suoi compiti) e non mentre si aspetta il ponte.
func _pausa_possibile() -> bool:
	return stato.giocatori().size() >= 2 and _menu == null and _nuova_partita == null \
			and _mazzi_utente == null and _editor == null and not _regia.aperta()


func _apri_pausa() -> void:
	if _pausa != null:
		return
	_togli_dettaglio()
	_pausa = MenuPausa.new()
	# «Menu principale» c'è quando giochi tu; nello spettatore IA contro IA solo a partita finita
	_pausa.costruisci(not stato.e_finita(), not stato.miei.is_empty() or stato.e_finita(), _regolazioni(),
			"" if not _regia.in_partita() else "ospite" if _regia.ospito() else "amico")
	_pausa.torna.connect(_chiudi_pausa)
	_pausa.menu_principale.connect(_pausa_menu_principale)
	_pausa.esci.connect(_pausa_esci)
	add_child(_pausa)
	_pause_viste += 1


## Le regolazioni della partita nel menu di pausa: la scritta di ogni pulsante e l'azione, che passa alla scelta
## successiva e dice la scritta nuova.
func _regolazioni() -> Array:
	return [
		[_scritta_animazioni(), func() -> String:
			Movimenti.prossima()
			return _scritta_animazioni()],
		[_scritta_suoni(), func() -> String:
			Suoni.prossima()
			return _scritta_suoni()],
		[_scritta_priorita(), func() -> String:
			priorita_automatica = not priorita_automatica
			_salva_priorita()
			_invia_priorita()
			return _scritta_priorita()],
	]


static func _scritta_animazioni() -> String:
	return "Animazioni: " + String(Movimenti.NOMI[Movimenti.scelta])


static func _scritta_suoni() -> String:
	return "Suoni: " + String(Suoni.NOMI[Suoni.scelta])


static func _scritta_priorita() -> String:
	return "Priorità: " + ("Automatica" if priorita_automatica else "Completa")


func _chiudi_pausa() -> void:
	if _pausa != null:
		_pausa.queue_free()
	_pausa = null


## «Menu principale»: a partita in corso è una resa. Il ponte fa arrendere il
## giocatore, Forge chiude la partita e il registro, e all'arrivo della «fine» il client ricarica la scena (menu).
## Se la fine non arriva (ponte scollegato, oppure sei già fuori in una partita a 4 e le IA giocano ancora),
## dopo 5 secondi si torna al menu lo stesso: la connessione si chiude e il ponte fa arrendere il giocatore.
func _pausa_menu_principale() -> void:
	_chiudi_pausa()
	if stato.e_finita() or stato.miei.is_empty():
		get_tree().reload_current_scene()
		return
	_torna_al_menu = true
	if not _connessione.invia("comando", {"azione": "abbandona"}):
		get_tree().reload_current_scene()
		return
	# Un Timer figlio del tavolo: se la fine arriva prima, sparisce con la scena e non scatta più
	var riserva := Timer.new()
	riserva.one_shot = true
	riserva.wait_time = 5.0
	riserva.timeout.connect(func() -> void: get_tree().reload_current_scene())
	add_child(riserva)
	riserva.start()


## «Esci dal gioco»: chiude il gioco. Il ponte vede il client scollegarsi e fa arrendere il giocatore, chiudendo
## partita e registro; nel pacchetto (GIOCA.exe) AvvioPonte aspetta il registro e poi ferma il ponte.
## In una partita con gli amici lo si dice prima di andare: agli altri risulta che hai abbandonato, non che sei caduto.
func _pausa_esci() -> void:
	_chiudi_pausa()
	_saluta()
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_saluta()


func _saluta() -> void:
	if _regia == null or not _regia.in_partita() or stato.e_finita() or not _connessione.collegato():
		return
	_connessione.invia("comando", {"azione": "abbandona"})
	for _i in 5:  # il tempo che il messaggio parta
		_connessione.aggiorna()
		OS.delay_msec(20)


## Il tavolo dell'amico non c'è più: la partita non può continuare.
func _partita_persa(testo: String) -> void:
	if stato.e_finita():
		return
	_chiudi_pausa()
	if _torna_al_menu:
		get_tree().reload_current_scene()
		return
	if _prova:
		prova._errori_menu.append(testo)
		prova_menu._prova_online_fallita()
		return
	var f := Pezzi.finestra("Partita interrotta", Vector2(560, 214))
	var p := Pezzi.pannello(f)
	var t := Pezzi.paragrafo(testo, Stile.TESTO_L, Stile.TAVOLO_TESTO, Vector2(32, Pezzi.CONTENUTO - 6.0), 496.0)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(t)
	var b := Pezzi.principale("Torna al menu", Vector2(180, 136), Vector2(200, 50), Stile.TAVOLO_SIGLA)
	b.pressed.connect(func() -> void: get_tree().reload_current_scene())
	p.add_child(b)
	add_child(f)


## Dopo «Inizia la partita»: la scelta, con titolo e illustrazione per il menu.
func _ricorda_scelta(d: Dictionary) -> void:
	if _prova:
		return
	var nome := String(d.get("tu", ""))
	var voce := {}
	var elenco: Array = _dati_mazzi.get("utente", []) if String(d.get("origineTu", "")) == "utente" else _dati_mazzi.get("commander", [])
	for v in elenco:
		if String(v.get("nome", "")) == nome:
			voce = v
	if String(d.get("formato", "")) == "semplici":
		Menu.salva_scelta(d, String(_dati_mazzi.get("semplici", {}).get("tu", "Mazzi semplici")), "")
	else:
		var titolo := String(voce.get("titolo", nome))
		Menu.salva_scelta(d, titolo, String(voce.get("comandante", {}).get("Scryfall", "")))


# ---------------------------------------------------------------- «Mazzi» ed editor (Fase 7, Issue #22)

const RISPOSTE_MAZZI := ["mazziUtente", "mazzo", "carte", "verifica", "mazzoSalvato", "mazzoEliminato", "mazzoImportato",
	"versioni"]


func _chiudi_schermate_mazzi() -> void:
	if _mazzi_utente != null:
		_mazzi_utente.queue_free()
		_mazzi_utente = null
	if _editor != null:
		_editor.queue_free()
		_editor = null


## Le risposte del ponte all'editor vanno alla schermata aperta; l'elenco aggiorna anche «Nuova partita».
## Con il mouse premuto aspettano il rilascio: ridisegnare la schermata a metà clic toglie il pulsante da sotto il
## mouse e il clic va perso (succedeva con «+» e «−» dell'editor, soprattutto sui PC lenti).
func _ricevi_mazzi(m: Dictionary) -> void:
	if _mouse_premuto:
		_mazzi_in_attesa.append(m)
		return
	if String(m.get("tipo", "")) == "mazziUtente":
		_dati_mazzi["utente"] = m.get("dati", {}).get("mazzi", [])
	if _editor != null:
		_editor.ricevi(m)
	elif _mazzi_utente != null:
		_mazzi_utente.ricevi(m)


func _invia_mazzi(tipo: String, dati: Dictionary) -> void:
	if not _connessione.invia(tipo, dati):
		var avviso := {"tipo": "messaggio", "dati": {"testo": "Ponte non collegato: riavvia con GIOCA.bat", "errore": true}}
		_ricevi_mazzi(avviso)


func _apri_online() -> void:
	if _menu != null:
		_menu.queue_free()
		_menu = null
	_menu_visto = true
	_regia.apri(_dati_mazzi)


func _apri_mazzi_utente(scelto := "") -> void:
	_chiudi_schermate_mazzi()
	if _menu != null:
		_menu.queue_free()
		_menu = null
	_mazzi_utente = MazziUtente.new()
	_mazzi_utente.illustrazioni = illustrazioni
	_mazzi_utente.precostruiti = _dati_mazzi.get("commander", [])
	_mazzi_utente.richiesta.connect(_invia_mazzi)
	_mazzi_utente.indietro.connect(_apri_menu)
	_mazzi_utente.modifica.connect(_apri_editor)
	_mazzi_utente.gioca.connect(func(nome: String) -> void:
		_apri_nuova_partita(_dati_mazzi)
		_nuova_partita.scegli_formato("commander")
		_nuova_partita.scegli_per("tu")
		_nuova_partita.scegli_mazzo(NuovaPartita.UTENTE + nome))
	_mazzi_utente.preferito = scelto
	add_child(_mazzi_utente)


func _apri_editor(nome: String, origine: String) -> void:
	_chiudi_schermate_mazzi()
	_editor = EditorMazzo.new()
	_editor.illustrazioni = illustrazioni
	_editor.richiesta.connect(_invia_mazzi)
	_editor.indietro.connect(func(salvato: String) -> void: _apri_mazzi_utente(salvato))
	add_child(_editor)
	_editor.apri(nome, origine)


# ---------------------------------------------------------------- schermata «Nuova partita»

func _apri_nuova_partita(dati: Dictionary) -> void:
	_chiudi_schermate_mazzi()
	if _nuova_partita != null:
		_nuova_partita.queue_free()
	_menu_visto = true
	# Il menu se ne va: la carta «Gioca» appena tappata sta sopra a tutto e resterebbe disegnata su questa schermata
	if _menu != null:
		_menu.queue_free()
		_menu = null
	_nuova_partita = NuovaPartita.new()
	_nuova_partita.illustrazioni = illustrazioni
	_nuova_partita.ricorda = not _prova
	_nuova_partita.scelta.connect(func(d: Dictionary) -> void:
		if not _connessione.invia("nuovaPartita", d):
			_nuova_partita.avvisa("Il gioco non risponde: chiudilo e riaprilo.")
		else:
			_ricorda_scelta(d))
	_nuova_partita.indietro.connect(_apri_menu)
	add_child(_nuova_partita)
	_nuova_partita.carica(dati)
	if _prova:
		prova_menu._prova_nuova_partita()


## Chi sta agendo adesso (chi ha la priorità, altrimenti di chi è il turno).
func _chi_agisce() -> String:
	for g in stato.giocatori():
		if int(g) != stato.io() and stato.giocatore(int(g)).get("HasPriority") == true:
			return TestiTavolo._parola(stato.giocatore(int(g)).get("Name"), "un avversario")
	var di_turno := TestiTavolo._numero(stato.partita().get("PlayerTurn"), -1)
	if di_turno >= 0 and di_turno != stato.io():
		return TestiTavolo._parola(stato.giocatore(di_turno).get("Name"), "un avversario")
	return "un avversario"
