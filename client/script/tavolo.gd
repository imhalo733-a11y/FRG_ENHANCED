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

const FASI := {
	"UNTAP": "Stappa",
	"UPKEEP": "Mantenimento",
	"DRAW": "Acquisizione",
	"MAIN1": "Prima fase principale",
	"COMBAT_BEGIN": "Inizio del combattimento",
	"COMBAT_DECLARE_ATTACKERS": "Dichiarazione degli attaccanti",
	"COMBAT_DECLARE_BLOCKERS": "Dichiarazione dei bloccanti",
	"COMBAT_FIRST_STRIKE_DAMAGE": "Danno da attacco improvviso",
	"COMBAT_DAMAGE": "Danno da combattimento",
	"COMBAT_END": "Fine del combattimento",
	"MAIN2": "Seconda fase principale",
	"END_OF_TURN": "Fine del turno",
	"CLEANUP": "Cancellazione",
}
## I nomi corti delle fasi nel pannello sopra «Passa» del tavolo 3D (mockup: «Principale 1», «Bloccanti»).
const FASI_3D := {
	"MAIN1": "Principale 1",
	"COMBAT_BEGIN": "Inizio combattimento",
	"COMBAT_DECLARE_ATTACKERS": "Dichiara attaccanti",
	"COMBAT_DECLARE_BLOCKERS": "Bloccanti",
	"COMBAT_FIRST_STRIKE_DAMAGE": "Attacco improvviso",
	"COMBAT_DAMAGE": "Danni",
	"COMBAT_END": "Fine combattimento",
	"MAIN2": "Principale 2",
	"END_OF_TURN": "Fine del turno",
}

const TESTO := Stile.TESTO
const TESTO_SPENTO := Stile.TESTO_SPENTO
const LARGHEZZA := 1440.0
const ALTEZZA := 900.0
## Fase 5 (mockup approvato l'8/12/2026): oggetti mostrati nella pila
const RIGHE_PILA := 3
const MINI := Vector2(40, 56)
## La carta del comandante nella cornice dorata del tavolo 3D (mockup: la carta «xs»)
const COMANDO_3D := Vector2(44, 62)
const ZONE := ["Hand", "Library", "Battlefield", "Graveyard", "Exile", "Command"]

## I pezzi del tavolo: ognuno disegna o prova una parte e tiene ciò che serve solo a lui (docs/CLIENT.md)
var prova := ProvaTavolo.new(self)
var verifiche := VerificheTavolo.new(self)
var prova_menu := ProvaMenu.new(self)
var finestre := FinestreTavolo.new(self)
var storia := StoriaTavolo.new(self)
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
## id carta -> {zona, chi}: zona all'ultimo ridisegno (resta anche quando la carta è sulla pila)
var _zona_prima: Dictionary = {}
var _attaccanti_finti: Array = []  # solo per la foto della fila degli attaccanti (revisione grafica)
var _fila_attaccanti_disegnate := 0  # prova: quante volte si è vista la fila degli attaccanti mentre blocchi
var _in_combattimento: Dictionary = {}  # carte che attaccano o bloccano, anche mentre si dichiara
var _transito_dal: Dictionary = {}  # carta in lancio → «turno|fase» in cui è stata vista in lancio la prima volta
# Registro della partita (13/12/2026): cosa ha mostrato l'ultimo ridisegno, da confrontare con Forge nel ponte
var _zone_mostrate: Dictionary = {}
var _pila_mostrata: Variant = null  # id delle righe della pila, o null se la pila non è disegnata
var _controllo_dopo := -1  # numero del messaggio «tocca»: al prossimo ridisegno si manda il «controllo»
## id della carta rappresentante di un mucchio di terre -> tutte le carte del mucchio
var _membri: Dictionary = {}
## Carte che stanno volando sul livello degli effetti: la carta vera resta invisibile
var _in_volo: Dictionary = {}
## id carta -> {fino (ms, 0 = finché non agisci), colore}: alone dell'ultima carta giocata
var _alone: Dictionary = {}
var _vita_prima: Dictionary = {}
var _scossa_fino: Dictionary = {}
var _centri_giocatore: Dictionary = {}
var _frecce_inizio: Dictionary = {}
var _frecce_disegnate: Dictionary = {}
var _scritte: Array = []
var _ultima_freccia_ms := 0
var _rivelazioni: Array = []
var _ridisegna_alle := 0
## Il giocatore disegnato in basso (io, o il primo giocatore da spettatore)
var _basso := -1
## Fase 6: tavolo a più giocatori (mockup «Commander a 4: tavolo e chi attacca chi»)
const MEDIA := Vector2(64, 90)  # carte degli avversari quando sono più di uno
var _a_piu := false
var _anelli_di_attacco := 0  # prova: quante volte si è disegnato l'anello sugli avversari attaccabili
var _ultimi_attaccanti: Array = []  # le creature dell'ultimo attacco dichiarato: un clic su un altro avversario le sposta
var _segnalini_disegnati := 0  # prova: pillole dei segnalini disegnate sulle carte
var _turni_visti: Dictionary = {}  # turno di Forge → giocatore di turno, per contare i giri  # prova: ridisegni con la finestra delle carte da scegliere fuori dal tavolo
## Fila aperta con un clic su cimitero o esilio (Fase 7): {"id": giocatore, "zona": "Graveyard"|"Exile"}.
var _fila_aperta := {}
var _posti_mucchi: Dictionary = {}  # giocatore → zona → punto, per i movimenti (tavolo a più giocatori)
var _riquadri_3d: Dictionary = {}  # tavolo 3D: giocatore → [riquadro sul piano, lato]
var _dove_prima: Dictionary = {}
## Per ogni carta che sta volando: quante copie volano ancora e quando finisce l'ultima (ms)
var _voli_attivi: Dictionary = {}
var _volo_fino: Dictionary = {}
## Blocco in due clic (tua creatura, poi attaccante): la creatura scelta, -1 se nessuna
# Prova del 10/12/2026 («come Arena»): prima le creature, poi chi attaccare o chi bloccare; un clic su una
# creatura che attacca o blocca la toglie, un altro clic la rimette contro lo stesso bersaglio.
var _bloccanti_scelti: Array = []  # tue creature cliccate che aspettano l'attaccante da bloccare
# Prova sulla 0.7.0-alpha.20: con l'attacco di un'IA appena dichiarato il clic su una tua creatura andava perso
# (i bloccanti si scelgono nel passo dopo). Ora la creatura resta segnata come «pronta a bloccare» e nel passo
# dei blocchi diventa una scelta vera, che si vede e si può ancora togliere prima di confermare.
var _bloccanti_preparati: Array = []
var _attaccanti_scelti: Array = []  # a più giocatori: tue creature cliccate che aspettano chi attaccare
var _bersaglio_di: Dictionary = {}  # creatura tolta dall'attacco → chi attaccava ({"rif", "id"}), in questa dichiarazione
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
var _pila_piena_vista := 0
var _righe_pila_disegnate := 0
## Fase 5, bersagli: freccia tratteggiata dalla magia alla scelta valida sotto il mouse
var _mira: Frecce
var _mira_chiave := ""
## Dove sta ogni riga vera della pila (carta -> centro del bordo sinistro), per far partire la freccia
var _righe_pila_dove := {}
var _tap_prima := {}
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
var _conteggio_animazioni := {"gioca": 0, "pesca": 0, "tappa": 0, "rivela": 0, "freccia": 0, "danno": 0, "cimitero": 0, "pila": 0}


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

	_mira = Frecce.new()
	_effetti.add_child(_mira)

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
	_stile_pulsante_3d(_pulsante_menu, false, false)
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
	_aggiorna_mira()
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
	if _in_dichiarazione_attacchi():
		_cronistoria.attacco_chiesto_al_turno = TestiTavolo._numero(stato.partita().get("Turn"))
	_posti_mucchi.clear()
	var iniziale := _in_mano_iniziale()
	# Le carte in lancio (tolte dalla mano ma non ancora risolte, anche mentre paghi il mana)
	# si vedono nella pila, non spariscono.
	var transito := _in_transito(giocatori)
	prova._controlla_pagamento(giocatori, transito)
	_in_combattimento.clear()
	for gruppo in _combattimento():
		for c in _ids(gruppo.get("attaccanti")) + _ids(gruppo.get("bloccanti")) + _ids(gruppo.get("bloccantiPrevisti")):
			_in_combattimento[c] = true
	_tavolo_3d(giocatori, io, transito, iniziale)

	# Carte da scegliere che non stanno sul tavolo (grimorio, cimitero, esilio): per esempio le quattro
	# carte di Nascondere. Prova del 09/12/2026: senza questa finestra la partita restava ferma.
	finestre._finestra_carte_fuori()
	_frecce()
	_movimenti_di_zona(giocatori, transito)

	# Fase 4: cosa chiede il motore, vicino alla mano (mockup: in basso a destra)
	if iniziale:
		finestre._mano_iniziale(io)
	elif not stato.miei.is_empty():
		_pannello_azioni()
		_riserva_mana(io)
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
		_annuncia_fine()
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
## Sopra il tavolo (punti dello schermo): pila e fila degli attaccanti al centro, fra i riquadri; richiesta in
## basso a destra sopra i pulsanti; ultime azioni in basso a sinistra; avversari accanto ai loro riquadri.
## (mockup: x 470, larga 660 su 1600 punti; qui 9/10 in larghezza, l'altezza uguale)
const PILA_3D := Rect2(423, 372, 594, 124)
const PILA_OGGETTO_3D := 74.0
## Mentre scegli un bersaglio nella pila si vedono più oggetti, stretti fino alla sola carta: quello che cerchi non deve
## restare fra «gli altri sotto» (Issue #139).
const RIGHE_PILA_SCELTA := 10
const FILA_ATTACCANTI_3D := Rect2(530, 270, 380, 224)
## (la richiesta di Forge: larga come il riquadro del combattimento del mockup, finisce sopra la fase e cresce in su)
const RICHIESTA_3D := Rect2(1064, 600, 349, 130)
## Colonna in basso a destra (mockup: x 1300, larga 270, sul nostro schermo più stretto): fase, «Passa», secondo.
const FASE_3D := Rect2(1166, 742, 254, 30)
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
		_fase_3d(io)
	if not iniziale and _mostra_fila_attaccanti():
		_fila_attaccanti()
	elif not iniziale:
		_pila(transito)
	_aggiorna_scelte_di_blocco()
	_tieni_scelte_di_attacco(io)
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
		_bloccanti_davanti(posti)
	else:
		_ordina_combattimento_3d(posti)
	posti = _metti_attaccate(posti)
	for p in posti:
		_metti_carta(p[0], p[1], p[2])
	_etichette_combattimento_3d(posti)
	_finisci_piano()
	_suoni_tappate(giocatori)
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


## Le scelte di attacco a più giocatori valgono per tutta la sottofase dei tuoi attacchi (prova a 4 del 13/12/2026).
func _tieni_scelte_di_attacco(io: int) -> void:
	if not _fase_dei_miei_attacchi():
		_attaccanti_scelti.clear()
		_bersaglio_di.clear()
		_ultimi_attaccanti.clear()
	else:
		var in_campo := stato.zona(io, "Battlefield")
		_ultimi_attaccanti = _ultimi_attaccanti.filter(func(c): return c in in_campo)
		_attaccanti_scelti = _attaccanti_scelti.filter(func(c): return c in in_campo \
				and stato.carta(c).get("Attacking") != true)


## Il riquadro di un giocatore sul piano: il fondo, la fila comando-pile e le carte in campo. Le creature
## stanno verso il centro del tavolo, terre, artefatti e incantesimi verso il bordo (richiesta del 13/12/2026).
func _riquadro_3d(id: int, r: Rect2, lato: String, posti: Array) -> void:
	_riquadri_3d[id] = [r, lato]
	var di_turno := TestiTavolo._numero(stato.partita().get("PlayerTurn"), -1) == id and not stato.eliminato(id)
	var fuori := stato.eliminato(id)
	var attaccato := _attaccato(id)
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
			segno["spunta"], di_turno, fuori, vita_ora, danni_ricevuti, _danno_in_arrivo(id), stato.zona(id, "Exile").size(),
			stato.miei.is_empty(), arte.get_instance_id() if arte != null else 0, _posti_mucchi.has(id)]
	var nome_pezzo := "ritratto_%d" % id
	if Time.get_ticks_msec() < int(_scossa_fino.get(id, 0)) or (_vita_prima.has(id) and int(_vita_prima[id]) != vita_ora):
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
	var scossa := _cambio_vita(id, vita_ora, disco, disco.get_theme_stylebox("panel") as StyleBoxFlat)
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
	_segno_danno_in_arrivo(id, dove + Vector2(-8.0, d - 22.0))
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


## Prova a 4 del 13/12/2026: quando IA 3 attaccava con una dozzina di creature, nel suo riquadro erano così
## ammassate che per bloccarle non si riusciva a cliccarle. Scelto dal responsabile: mentre dichiari i blocchi
## (pila vuota, almeno due attaccanti contro di te) al posto della pila c'è un pannello «Attaccanti»
## con ogni attaccante in piccolo, separato dagli altri: un clic vale come il clic sulla carta del tavolo,
## il mouse sopra apre l'ingrandimento. Chi ha già un bloccante ha il contorno rosso.
func _rettangolo_fila_attaccanti() -> Rect2:
	return FILA_ATTACCANTI_3D


func _mostra_fila_attaccanti() -> bool:
	if not _attaccanti_finti.is_empty():
		return _a_piu
	return _a_piu and not stato.miei.is_empty() and _in_dichiarazione_blocchi() and _attaccanti().size() > 1 \
			and stato.pila().is_empty() and stato.richiesta.is_empty()


func _fila_attaccanti() -> void:
	var attaccanti := _attaccanti() if _attaccanti_finti.is_empty() else _attaccanti_finti
	var fila := _rettangolo_fila_attaccanti()
	_livello.add_child(Piano3D.pannello_scuro(fila, Stile.OTTONE_SCURO, 0.95))
	var titolo := _scrivi("Attaccanti contro di te: %d" % attaccanti.size(), fila.position + Vector2(10, -10),
			Stile.TESTO_XS, Stile.OTTONE_CHIARO)
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Stile.TAVOLO_PANNELLO
	fondo.content_margin_left = 5
	fondo.content_margin_right = 5
	titolo.add_theme_stylebox_override("normal", fondo)
	_fisso(titolo)
	var bloccati := {}
	for gruppo in _combattimento():
		if not _bloccanti_di(gruppo).is_empty():
			for a in _ids(gruppo.get("attaccanti")):
				bloccati[a] = true
	if not _attaccanti_finti.is_empty():
		bloccati = {_attaccanti_finti[0]: true}
	var posti := posti_fila_attaccanti(attaccanti.size(), fila.grow_individual(-12, -16, -12, -10))
	for i in attaccanti.size():
		var a: int = attaccanti[i]
		var s := stato.stato_carta(a)
		var posto: Rect2 = posti[i]
		var vista := CartaVista.dorso(posto.size) if s.is_empty() else finestre._faccia(s, posto.size)
		vista.position = posto.position
		if not s.is_empty():
			vista.mouse_filter = Control.MOUSE_FILTER_STOP
			vista.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			vista.gui_input.connect(_su_clic.bind(_clic_carta.bind(a)))
			_zoom_su(vista, a)
			_segnalini(vista, a, posto.size)
			_danno_su_carta(vista, a, posto.size)
		# Come sul tavolo: rosso chi è già bloccata, arancio chi attacca
		_segno_3d(vista, "scontro" if bloccati.has(a) else "attacca", posto.size)
		_livello.add_child(vista)
	_fila_attaccanti_disegnate += 1


## Posti delle carte nella fila «Attaccanti», a righe da sinistra: carte piccole (fino a 12), se non stanno
## più piccole (fino a 24), e solo oltre si sovrappongono un poco (ne resta sempre visibile una parte larga).
static func posti_fila_attaccanti(quanti: int, area: Rect2) -> Array:
	var r: Array = []
	if quanti <= 0:
		return r
	var stacco := 4.0  # spazio minimo fra due carte della stessa riga
	var fra_righe := 8.0
	for misura: Vector2 in [CartaVista.PICCOLA, MINI]:
		var colonne := maxi(1, int(floor((area.size.x + stacco) / (misura.x + stacco))))
		var righe_che_stanno := maxi(1, int(floor((area.size.y + fra_righe) / (misura.y + fra_righe))))
		var righe := int(ceil(float(quanti) / colonne))
		if righe > righe_che_stanno and misura != MINI:
			continue
		righe = mini(righe, righe_che_stanno)
		var per_riga := int(ceil(float(quanti) / righe))
		var passo: float = misura.x + 8.0
		if per_riga > 1 and per_riga * passo - 8.0 > area.size.x:
			passo = (area.size.x - misura.x) / (per_riga - 1)
		for i in quanti:
			var riga := floori(float(i) / per_riga)
			var colonna := i % per_riga
			r.append(Rect2(area.position + Vector2(colonna * passo, riga * (misura.y + fra_righe)), misura))
		return r
	return r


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
	var destra := PASSA_3D.position.x - MANO_3D_STACCO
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
	elif _a_piu and _in_dichiarazione_attacchi() and not sono_io and not stato.eliminato(id):
		# Nessuna preselezione del difensore (seconda prova del 10/12/2026): cerchiati tutti quelli attaccabili
		segno["cerchio"] = true
		segno["brilla"] = not _attaccanti_scelti.is_empty()
		_anelli_di_attacco += 1
	elif stato.giocatore_in_selezione("scelte", id):
		segno["cerchio"] = true
		segno["spunta"] = true
	return segno


## «−N» rosso sopra il ritratto: il danno da combattimento in arrivo a quel giocatore.
## È nei colori del combattimento: fondo scuro, bordo e scritta arancio come le frecce.
func _segno_danno_in_arrivo(id: int, dove: Vector2) -> void:
	var in_arrivo := _danno_in_arrivo(id)
	if in_arrivo > 0:
		# Seconda prova del 10/12/2026: l'anteprima non deve sembrare un danno già subito (pillola rossa piena)
		var segno := Panel.new()
		var ss := StyleBoxFlat.new()
		ss.bg_color = Stile.TAVOLO_PANNELLO
		ss.border_color = Stile.COMBATTIMENTO
		ss.set_border_width_all(2)
		ss.set_corner_radius_all(Stile.RAGGIO)
		ss.shadow_color = Color(Stile.OMBRA, 0.55)
		ss.shadow_offset = Vector2(1, 2)
		ss.shadow_size = 1
		segno.add_theme_stylebox_override("panel", ss)
		segno.size = Vector2(58, 24)
		segno.position = dove
		segno.mouse_filter = Control.MOUSE_FILTER_IGNORE
		segno.tooltip_text = "Danno in arrivo se nessuno blocca"
		var t := _testo("→ −%d" % in_arrivo, Stile.TESTO_M, Stile.COMBATTIMENTO_CHIARO)
		t.add_theme_font_override("font", Stile.CARATTERE_FORTE)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		segno.add_child(t)
		t.size = segno.size
		_livello.add_child(segno)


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
	var pila := _posto_mucchio(id, zona)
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
	if c in _bloccanti_scelti or c in _bloccanti_preparati or c in _attaccanti_scelti or _in_combattimento.has(c):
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
		_muovi(vista, id)
		return
	_metti_alone(vista, id, misura)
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
		_muovi(vista, id)
		return
	var da := _livello.get_child_count()
	_livello.add_child(vista)
	if not chiave.is_empty():
		var nuovo := _riuso.tieni(nome_pezzo, chiave, _livello, da)
		nuovo["giro"] = giro
	_muovi(vista, id)


## Tutto quello da cui dipende l'aspetto di una carta (vedi riuso.gd). Vuota: questa volta la carta si rifà comunque.
func _chiave_carta(id: int, s: Dictionary, misura: Vector2, intera: bool, segno: String) -> Array:
	var quante: int = _quante.get(id, 1)
	var alone: Variant = null
	if _alone.has(id):
		if int(_alone[id]["fino"]) != 0:
			return []  # l'alone dorato sfuma da solo: ogni volta riparte dal punto giusto
		alone = _alone[id]["colore"]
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


## Tavolo 3D, come nel mockup: sopra «Passa» un pannello scuro con il giro e di chi è il turno in ottone a sinistra
## («Giro 9 · tocca a te») e la fase a destra, con i nomi corti del mockup. Se non ci stanno, il giro si toglie.
func _fase_3d(io: int) -> void:
	var p := stato.partita()
	var di_turno := TestiTavolo._numero(p.get("PlayerTurn"), -1)
	var r := FASE_3D
	var chi := "tocca a te" if di_turno == io and not stato.miei.is_empty() \
			else "turno di %s" % TestiTavolo._parola(stato.giocatore(di_turno).get("Name"), "?")
	var fase := String(p.get("Phase", "")) if p.get("Phase") != null else ""
	var destra := String(FASI_3D.get(fase, FASI.get(fase, fase)))
	var sinistra := "Giro %d · %s" % [_giro(), chi]
	var largo_destra := Stile.CARATTERE.get_string_size(destra, HORIZONTAL_ALIGNMENT_LEFT, -1, Stile.TESTO_S).x
	var spazio := r.size.x - 24.0 - largo_destra - 10.0
	if Stile.TITOLO.get_string_size(sinistra, HORIZONTAL_ALIGNMENT_LEFT, -1, Stile.TESTO_M).x > spazio:
		sinistra = chi.capitalize() if chi == "tocca a te" else "Turno di %s" % TestiTavolo._parola(stato.giocatore(di_turno).get("Name"), "?")
	_pezzo("fase", [sinistra, destra], _rifai_fase_3d.bind(r, sinistra, destra, spazio))


func _rifai_fase_3d(r: Rect2, sinistra: String, destra: String, spazio: float) -> void:
	var pannello := Piano3D.pannello_scuro(r, Stile.TAVOLO_FILO, 0.85, 6, false)
	pannello.name = "fase_3d"
	_livello.add_child(pannello)
	_fisso(pannello)
	var t := _testo(sinistra, Stile.TESTO_M, Stile.OTTONE_CHIARO)
	t.add_theme_font_override("font", Stile.TITOLO)
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.position = Vector2(12, 0)
	t.size = Vector2(spazio, r.size.y)
	pannello.add_child(t)
	var f := _testo(destra, Stile.TESTO_S, Stile.TAVOLO_TESTO)
	f.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	f.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	f.position = Vector2(12, 0)
	f.size = Vector2(r.size.x - 24.0, r.size.y)
	pannello.add_child(f)


## Pila leggibile (mockup Fase 5): una riga per oggetto, dall'alto, cioè nell'ordine in cui si risolve.
## Ogni riga ha la carta in piccolo, chi l'ha giocata e cosa fa. La carta che stai pagando va in cima.
## Dove sta la pila: al centro del tavolo.
func _rettangolo_pila() -> Rect2:
	return PILA_3D


func _pila(transito: Array) -> void:
	var righe := _righe_pila(transito)
	# Tavolo 3D (mockup): un pannello scuro al centro del tavolo, solo quando c'è qualcosa in pila
	if not righe.is_empty():
		_livello.add_child(Piano3D.pannello_scuro(_rettangolo_pila(), Stile.OTTONE_SCURO))
		_disegna_pila(righe, true)
	_pila_mostrata = righe.map(func(r: Dictionary) -> int: return int(r["carta"]))
	if _prova and righe.size() >= 2:
		_pila_piena_vista = maxi(_pila_piena_vista, righe.size())
	prova._foto_pila(transito)


## I dati delle righe: prima le carte in lancio che Forge non ha ancora messo sulla pila, poi la pila.
func _righe_pila(transito: Array) -> Array:
	var oggetti := stato.pila()
	var magie := {}
	for o in oggetti:
		if o.get("Ability") != true:
			magie[TestiTavolo._numero(o.get("SourceCard"), -1)] = true
	var righe: Array = []
	for c in transito:
		if not magie.has(c):
			righe.append({"carta": c, "chi": TestiTavolo._numero(stato.carta(c).get("Controller"), -1),
				"testo": CartaVista._tipo_breve(stato.stato_carta(c).get("Type")), "tipo": "lancio", "magia": true})
	for id in _ids(stato.partita().get("Stack")):
		var o := stato.prendi("pila", id)
		var tipo := "magia"
		if o.get("Ability") == true:
			tipo = "innescata" if TestiTavolo._numero(o.get("SourceTrigger"), -1) >= 0 else "attivata"
		righe.append({"carta": TestiTavolo._numero(o.get("SourceCard"), -1), "chi": TestiTavolo._numero(o.get("ActivatingPlayer"), -1),
			"testo": _cosa_fa(o), "tipo": tipo, "magia": tipo == "magia", "oggetto": id})
	return righe


## L'oggetto della pila è uno di quelli che Forge ti fa scegliere (contromagie, copie). Due abilità della stessa carta
## sono oggetti diversi: conta il numero dell'oggetto, non quello della carta.
func _sceglibile_in_pila(riga: Dictionary) -> bool:
	return stato.riferimento_in_selezione("bersagli", "pila", int(riga.get("oggetto", -1)))


## Cosa fa un oggetto della pila, senza le note tecniche di Forge tra parentesi quadre.
## Per una magia Forge ripete solo il nome: si mostra il tipo della carta. Poi i bersagli.
func _cosa_fa(o: Dictionary) -> String:
	var testo := TestiTavolo._parola(o.get("Description")).strip_edges()
	var togli := RegEx.create_from_string("\\s*\\[[^\\]]*\\]\\s*$")
	testo = togli.sub(testo, "").strip_edges()
	var chiave := TestiTavolo._parola(o.get("Key"))
	var nome_tradotto := chiave.substr(0, chiave.find(" (")) if chiave.find(" (") > 0 else ""
	if o.get("Ability") != true and (testo == "" or testo == nome_tradotto):
		testo = CartaVista._tipo_breve(stato.stato_carta(TestiTavolo._numero(o.get("SourceCard"), -1)).get("Type"))
	var bersagli: Array = []
	for c in (o.get("TargetCards") if o.get("TargetCards") is Array else []):
		bersagli.append(TestiTavolo._parola(stato.stato_carta(int(c)).get("Name"), "una carta coperta"))
	for g in (o.get("TargetPlayers") if o.get("TargetPlayers") is Array else []):
		bersagli.append("te" if int(g) == stato.io() else TestiTavolo._parola(stato.giocatore(int(g)).get("Name"), "un giocatore"))
	if not bersagli.is_empty():
		testo += ("\n" if testo != "" else "") + "Bersagli: " + ", ".join(bersagli)
	return testo


## La pila del tavolo 3D, come nel mockup: «Pila» in Alegreya a sinistra e a destra chi risponde a chi; sotto gli
## oggetti uno accanto all'altro, il primo a sinistra è quello in cima (si risolve per primo, bordo d'ottone).
## Ogni oggetto: la carta in piccolo (chi la lancia la vede volare qui), l'ordine, il nome e cosa fa.
## Al massimo RIGHE_PILA oggetti; se sono di più, a destra dice quanti restano sotto.
## «vere»: le carte in lancio sono quelle del tavolo (servono ai movimenti); nella prova finta no.
func _disegna_pila(righe: Array, vere: bool) -> int:
	var r := _rettangolo_pila()
	var titolo := _testo("Pila", Stile.TAVOLO_NOME, Stile.OTTONE_CHIARO)
	titolo.add_theme_font_override("font", Stile.TITOLO)
	titolo.position = r.position + Vector2(12, 8)
	_livello.add_child(titolo)
	if righe.is_empty():
		return 0
	var quante: int = mini(righe.size(), RIGHE_PILA_SCELTA if righe.any(_sceglibile_in_pila) else RIGHE_PILA)
	var destra := ""
	if righe.size() > quante:
		destra = "…e altri %d sotto" % (righe.size() - quante)
	elif righe.size() >= 2:
		var chi: int = righe[0]["chi"]
		var nome := TestiTavolo._parola(stato.stato_carta(int(righe[0]["carta"])).get("Name"), "una carta")
		destra = ("Rispondi con %s" % nome) if chi == stato.io() and not stato.miei.is_empty() \
				else "%s risponde con %s" % [TestiTavolo._parola(stato.giocatore(chi).get("Name"), "?"), nome]
	if destra != "":
		var largo_d := Stile.CARATTERE.get_string_size(destra, HORIZONTAL_ALIGNMENT_LEFT, -1, Stile.TESTO_S).x + 4.0
		largo_d = minf(largo_d, r.size.x - 90.0)
		var d := _scrivi(destra, r.position + Vector2(r.size.x - 12.0 - largo_d, 12), Stile.TESTO_S, Stile.TAVOLO_TESTO_TENUE)
		d.size = Vector2(largo_d, 18)
		d.clip_text = true
		d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_fisso(d)
	var largo := (r.size.x - 24.0 - 8.0 * (quante - 1)) / quante
	for i in quante:
		_oggetto_pila_3d(righe[i], i, Rect2(r.position + Vector2(12.0 + i * (largo + 8.0), 40), Vector2(largo, PILA_OGGETTO_3D)), vere)
	return quante


func _oggetto_pila_3d(r: Dictionary, i: int, dove: Rect2, vera: bool) -> void:
	var c: int = r["carta"]
	var fondo := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Stile.PILA_PRIMA if i == 0 else Stile.PILA_ALTRA
	st.border_color = Stile.OTTONE_CHIARO if i == 0 else Stile.PILA_BORDO
	st.set_border_width_all(1)
	st.set_corner_radius_all(Stile.RAGGIO_PILA_3D)
	fondo.add_theme_stylebox_override("panel", st)
	fondo.position = dove.position
	fondo.size = dove.size
	fondo.mouse_filter = Control.MOUSE_FILTER_PASS
	if c >= 0 and not stato.stato_carta(c).is_empty():
		_zoom_su(fondo, c)
	if vera and r["magia"] and stato.scelta_sul_tavolo() and stato.in_selezione("carte", c):
		# Una magia sulla pila che puoi scegliere (per esempio da neutralizzare): l'oggetto brilla e si tocca
		st.border_color = Stile.ROSA
		st.set_border_width_all(3)
		fondo.gui_input.connect(_su_clic.bind(_clic_carta.bind(c)))
		fondo.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_livello.add_child(fondo)
	if vera:
		_righe_pila_dove[c] = dove
	_righe_pila_disegnate += 1
	var posto := dove.position + Vector2(7, (dove.size.y - MINI.y) / 2.0)
	if vera and r["magia"] and c >= 0:
		_metti_carta(c, posto, MINI)
	else:
		var s := stato.stato_carta(c)
		var mini := CartaVista.dorso(MINI) if s.is_empty() else CartaVista.fronte(s, false, MINI)
		mini.position = posto
		mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_livello.add_child(mini)
	var chi: int = r["chi"]
	var etichetta: String = {"lancio": "in pagamento"}.get(String(r["tipo"]), "")
	var aspetta := vera and stato.scelta_sul_tavolo() and c == TestiTavolo._numero(stato.prompt.get("carta"), -1)
	if aspetta:
		etichetta = "tocca a te" if chi == stato.io() else "aspetta la tua scelta"
	var ordine := ("1 · in cima" if i == 0 else str(i + 1)) + ((" · " + etichetta) if etichetta != "" else "")
	var x := MINI.x + 14.0
	var w := dove.size.x - x - 8.0
	fondo.tooltip_text = String(r["testo"])
	if _sceglibile_in_pila(r):
		_tocco_pila(r, dove, st)
	if w < 40.0:
		return  # tanti oggetti da scegliere: resta la carta, il testo è nello zoom e nel suggerimento
	var t_ordine := _testo(ordine.to_upper(), Stile.TESTO_XS,
			Stile.ROSA if aspetta else (Stile.OTTONE_CHIARO if etichetta != "" else Stile.PILA_ORDINE))
	t_ordine.clip_text = true
	t_ordine.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t_ordine.position = Vector2(x, 6)
	t_ordine.size = Vector2(w, 14)
	fondo.add_child(t_ordine)
	var tipo: String = {"innescata": " (innescata)", "attivata": " (attivata)"}.get(String(r["tipo"]), "")
	var t_nome := _testo(TestiTavolo._parola(stato.stato_carta(c).get("Name"), "Carta coperta") + tipo, Stile.TESTO_M,
			Stile.TAVOLO_TESTO_FORTE)
	t_nome.add_theme_font_override("font", Stile.CARATTERE_FORTE)
	t_nome.clip_text = true
	t_nome.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t_nome.position = Vector2(x, 20)
	t_nome.size = Vector2(w, 20)
	fondo.add_child(t_nome)
	var di_chi := "tua" if chi == stato.io() else "di " + TestiTavolo._parola(stato.giocatore(chi).get("Name"), "?")
	var cosa := String(r["testo"]).replace("\n", " · ")
	var t_dett := _testo(di_chi + (" · " + cosa if cosa != "" else ""), Stile.TESTO_XS, Stile.PILA_DETTAGLIO)
	t_dett.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t_dett.clip_text = true
	t_dett.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t_dett.max_lines_visible = 2
	t_dett.position = Vector2(x, 41)
	t_dett.size = Vector2(w, dove.size.y - 45.0)
	fondo.add_child(t_dett)


## Un oggetto della pila da scegliere: bordo rosa come le altre scelte e un clic ovunque, anche sulla carta piccola.
func _tocco_pila(r: Dictionary, dove: Rect2, bordo: StyleBoxFlat) -> void:
	var id := int(r["oggetto"])
	bordo.border_color = Stile.ROSA
	bordo.set_border_width_all(4 if stato.riferimento_in_selezione("scelte", "pila", id) else 3)
	var tocco := Control.new()
	tocco.position = dove.position
	tocco.size = dove.size
	tocco.tooltip_text = String(r["testo"])
	tocco.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tocco.gui_input.connect(_su_clic.bind(_comando.bind({"azione": "pila", "id": id})))
	tocco.set_meta("pila", id)
	if not stato.stato_carta(int(r["carta"])).is_empty():
		_zoom_su(tocco, int(r["carta"]))
	_livello.add_child(tocco)


func _annuncia_fine() -> void:
	var velo := ColorRect.new()
	velo.color = Color(Stile.OMBRA, 0.6)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_livello.add_child(velo)
	var vincitore: Variant = stato.fine.get("vincitore")
	var testo := "Partita finita" if vincitore == null else "Vince %s" % String(vincitore)
	# Il fondo si allarga con il riquadro
	var riquadro := Panel.new()
	riquadro.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var fondo_f := finestre._fondo_finestra(Rect2())
	fondo_f.set_anchors_preset(Control.PRESET_FULL_RECT)
	riquadro.add_child(fondo_f)
	riquadro.position = Vector2(420, 380)
	riquadro.size = Vector2(600, 100)
	riquadro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_livello.add_child(riquadro)
	var t := _scrivi(testo, Vector2(0, 400), 48, finestre._c_accento())
	t.add_theme_font_override("font", Stile.TITOLO_NERO)  # Alegreya, come i nomi e «Passa»
	t.size = Vector2(LARGHEZZA, 60)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not _prova and not stato.miei.is_empty():
		# Fase 7: il ponte aspetta un'altra partita; ricaricando la scena il client torna al menu da capo
		var torna := Button.new()
		torna.text = "Torna al menu"
		torna.focus_mode = Control.FOCUS_NONE
		torna.add_theme_font_size_override("font_size", 18)
		torna.position = Vector2(620, 496)
		torna.size = Vector2(200, 48)
		finestre._stile_finestra_3d(torna, true)
		torna.pressed.connect(func() -> void: get_tree().reload_current_scene())
		_livello.add_child(torna)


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


func _conta(tipo: String) -> void:
	_conteggio_animazioni[tipo] = int(_conteggio_animazioni.get(tipo, 0)) + 1


func _ridisegna_tra(ms: int) -> void:
	var quando: int = Time.get_ticks_msec() + maxi(0, ms)
	if _ridisegna_alle == 0 or quando < _ridisegna_alle:
		_ridisegna_alle = quando


func _combattimento() -> Array:
	var c: Variant = stato.partita().get("CombatView")
	return c if c is Array else []


static func _ids(v: Variant) -> Array:
	var r: Array = []
	if v is Array:
		for x in v:
			r.append(int(x))
	return r


func _bloccanti_di(gruppo: Dictionary) -> Array:
	var b := _ids(gruppo.get("bloccanti"))
	return b if not b.is_empty() else _ids(gruppo.get("bloccantiPrevisti"))


func _centro_carta(id: int) -> Vector2:
	return _dove[id]["pos"] + _dove[id]["misura"] / 2.0


## Ogni bloccante si mette davanti all'attaccante che blocca; più bloccanti si aprono a ventaglio.
## La rotazione avviene attorno al centro, quindi due carte con lo stesso «dove» hanno lo stesso centro.
## Con «solo_di» (tavolo a più giocatori) si spostano solo i bloccanti di quel giocatore: quelli degli
## avversari restano nel loro riquadro e la freccia del blocco dice chi bloccano.
func _bloccanti_davanti(posti: Array, solo_di := -1) -> void:
	var indice := {}
	for i in posti.size():
		indice[int(posti[i][0])] = i
	for gruppo in _combattimento():
		var attaccanti := _ids(gruppo.get("attaccanti"))
		if attaccanti.is_empty() or not indice.has(attaccanti[0]):
			continue
		var a: Array = posti[indice[attaccanti[0]]]
		var bloccanti := _bloccanti_di(gruppo)
		for k in bloccanti.size():
			if solo_di >= 0 and TestiTavolo._numero(stato.carta(bloccanti[k]).get("Controller"), -1) != solo_di:
				continue
			if indice.has(bloccanti[k]):
				var p: Array = posti[indice[bloccanti[k]]]
				p[1] = Vector2(a[1].x + (k - (bloccanti.size() - 1) / 2.0) * 44.0, p[1].y)


## La carta parte da dove si trovava prima del ridisegno e scivola al suo posto nuovo:
## rotazione sola (tappare, stappare) in 0,15 s, spostamento in 0,25 s.
func _muovi(vista: Control, id: int) -> void:
	if _in_volo.has(id):
		vista.modulate.a = 0.0
		return
	if not _attuale.has(id) or Movimenti.spente():
		return
	var a: Dictionary = _attuale[id]
	var sul_piano := _piano.contiene(vista)
	if bool(a.get("piano", false)) != sul_piano:
		# Tavolo 3D: dalla mano (schermo) al campo (piano) o al contrario, la carta parte dal punto dove si vedeva
		var centro: Vector2 = Vector2(a["schermo"]) + vista.size / 2.0
		a = a.duplicate()
		a["pos"] = (Piano3D.sul_piano(centro) if sul_piano else centro) - vista.size / 2.0
	var fine_pos := vista.position
	var fine_rot := vista.rotation
	var sposta: bool = (a["pos"] as Vector2).distance_to(fine_pos) > 1.5
	var gira: bool = absf(float(a["rot"]) - fine_rot) > 0.01
	var scala: bool = a["scala"] != Vector2.ONE
	if not (sposta or gira or scala):
		return
	vista.position = a["pos"]
	vista.rotation = a["rot"]
	vista.scale = a["scala"]
	var durata := Movimenti.durata(0.15 if gira and not sposta else 0.25)
	var t := vista.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(vista, "position", fine_pos, durata)
	t.tween_property(vista, "rotation", fine_rot, durata)
	t.tween_property(vista, "scale", Vector2.ONE, durata)
	vista.set_meta("moto", t)
	_piano.segui(t, vista)
	# (solo una carta che si tappa o si stappa: le carte della mano a ventaglio girano anche quando cambia la mano)
	if gira and (absf(fine_rot) > 1.0 or absf(float(a["rot"])) > 1.0):
		_conta("tappa")


## Un tocco quando una carta in campo si tappa (anche con le animazioni spente).
func _suoni_tappate(giocatori: Array) -> void:
	var adesso := {}
	for g in giocatori:
		for c in stato.zona(g, "Battlefield"):
			adesso[c] = _tappata(c)
			if adesso[c] and _tap_prima.has(c) and not _tap_prima[c]:
				_suoni.suona("tappa")
	_tap_prima = adesso


## Alone sulla carta appena giocata: dorato per le tue (sfuma in 1 s), rosso per l'ultima dell'IA
## (resta finché non agisci).
func _metti_alone(vista: Control, id: int, misura: Vector2) -> void:
	if not _alone.has(id):
		return
	var al: Dictionary = _alone[id]
	var fino := int(al["fino"])
	var ora := Time.get_ticks_msec()
	if fino != 0 and ora >= fino:
		_alone.erase(id)
		return
	var bordo := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color.TRANSPARENT
	st.border_color = al["colore"]
	# Fase 8: un contorno pieno, senza il bagliore al neon che non appartiene al tavolo di casa
	st.set_border_width_all(3)
	st.set_corner_radius_all(Stile.RAGGIO)
	st.expand_margin_left = 4
	st.expand_margin_right = 4
	st.expand_margin_top = 4
	st.expand_margin_bottom = 4
	bordo.add_theme_stylebox_override("panel", st)
	bordo.size = misura
	bordo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vista.add_child(bordo)
	if fino != 0:
		var resta := (fino - ora) / 1000.0
		bordo.modulate.a = clampf(resta, 0.0, 1.0)
		var t := bordo.create_tween()
		t.tween_property(bordo, "modulate:a", 0.0, resta)
		_piano.segui(t, bordo)
		_ridisegna_tra(fino - ora)


## La vita è cambiata: il numero vola sopra il ritratto e, se è un danno, la vita trema ed è rossa per 0,4 s.
## Dice se il disco è stato disegnato rosso.
func _cambio_vita(id: int, vita_ora: int, pannello: Panel, stile: StyleBoxFlat) -> bool:
	var ora := Time.get_ticks_msec()
	if _vita_prima.has(id) and int(_vita_prima[id]) != vita_ora:
		var differenza := vita_ora - int(_vita_prima[id])
		_numero_volante(id, differenza)
		if differenza < 0:
			_scossa_fino[id] = ora + 400
			_conta("danno")
			_suoni.suona("danno")
	_vita_prima[id] = vita_ora
	var fino := int(_scossa_fino.get(id, 0))
	if ora < fino:
		stile.border_color = ROSSO
		if not Movimenti.spente():
			var x := pannello.position.x
			var t := pannello.create_tween()
			for dx in [-3.0, 3.0, -2.0, 0.0]:
				t.tween_property(pannello, "position:x", x + dx, 0.04)
		_ridisegna_tra(fino - ora)
	return ora < fino


func _numero_volante(id: int, differenza: int) -> void:
	if Movimenti.spente() or not _centri_giocatore.has(id):
		return
	var t := _testo(("%+d" % differenza).replace("-", "−"), 30, ROSSO if differenza < 0 else Stile.VERDE_TESTO)
	t.add_theme_constant_override("outline_size", 8)
	t.add_theme_color_override("font_outline_color", Stile.PANNELLO)
	var centro: Vector2 = _centri_giocatore[id]
	t.position = centro + Vector2(46, -40)
	_effetti.add_child(t)
	var tw := t.create_tween()
	tw.tween_property(t, "position", centro + Vector2(46, -78), Movimenti.durata(0.7)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(t, "modulate:a", 0.0, Movimenti.durata(0.35)).set_delay(Movimenti.durata(0.35))
	tw.tween_callback(t.queue_free)


## Danno che arriverà al giocatore dagli attaccanti non bloccati, mentre si dichiarano attacchi e blocchi.
func _danno_in_arrivo(id: int) -> int:
	var fase := TestiTavolo._parola(stato.partita().get("Phase"))
	if fase not in ["COMBAT_DECLARE_ATTACKERS", "COMBAT_DECLARE_BLOCKERS"]:
		return 0
	var totale := 0
	for gruppo in _combattimento():
		var d: Variant = gruppo.get("difensore")
		if not (d is Dictionary) or String(d.get("rif", "")) != "giocatore" or int(d.get("id", -1)) != id:
			continue
		if not _bloccanti_di(gruppo).is_empty():
			continue
		for a in _ids(gruppo.get("attaccanti")):
			totale += max(0, TestiTavolo._numero(stato.stato_carta(a).get("Power")))
	return totale


## Frecce del combattimento in corso, sopra le carte. Una freccia nuova si disegna in 0,2 s,
## dopo la precedente: nel turno dell'IA compaiono una alla volta.
func _frecce() -> void:
	var gruppi := _combattimento()
	if gruppi.is_empty():
		_frecce_inizio.clear()
		return
	var f := Frecce.new()
	_frecce_disegnate.clear()
	# Tavolo 3D: le frecce d'attacco arrivano sul bordo del riquadro di chi è attaccato, ognuna nel suo punto
	var arrivi := _arrivi_attacco_3d(gruppi)
	for gruppo in gruppi:
		var bloccanti := _bloccanti_di(gruppo)
		var d: Variant = gruppo.get("difensore")
		var bersaglio := Vector2.INF
		if d is Dictionary:
			var did := int(d.get("id", -1))
			if String(d.get("rif", "")) == "giocatore" and _centri_giocatore.has(did):
				bersaglio = _centri_giocatore[did]
			elif String(d.get("rif", "")) == "carta" and _dove.has(did):
				bersaglio = _centro_carta(did)
		for a in _ids(gruppo.get("attaccanti")):
			if not _dove.has(a):
				continue
			var ca := _centro_carta(a)
			# Attacco bloccato: resta solo la freccia azzurra del blocco, il danno non arriva al giocatore.
			# Niente scritte sulle frecce: colore e direzione bastano, il danno in arrivo è sulla vita.
			if bersaglio != Vector2.INF and bloccanti.is_empty():
				if arrivi.has(a):
					_aggiungi_freccia(f, "a%d" % a, ca, arrivi[a], "attacco", 0.0)
				else:
					_aggiungi_freccia(f, "a%d" % a, ca, bersaglio, "attacco", 60.0)
			for b in bloccanti:
				if _dove.has(b):
					# Lo scontro: la freccia dell'attaccante e quella del bloccante si incontrano sullo scudo
					_aggiungi_freccia(f, "b%d>%d" % [b, a], ca, _centro_carta(b), "scontro", 40.0)
	_dimentica_frecce_tolte()
	_livello.add_child(f)
	# Tavolo 3D: le frecce stanno sul tavolo, sotto quello che sta dritto sopra (pila, ritratti, pannelli), che
	# altrimenti tagliavano. Non quando c'è la fila degli attaccanti: le frecce arrivano alle sue carte.
	if not _mostra_fila_attaccanti():
		_livello.move_child(f, 0)


## Il riassunto del combattimento per il riquadro della richiesta, come nel mockup: [titolo, riga]. «Attacchi IA 2
## con 3 creature» / «5 danni se non blocca nessuno»; dopo i blocchi «IA 2 blocca 1 creatura» / «Ne passano 2: 4
## danni»; quando attaccano te «IA 1 ti attacca con 2 creature» / «6 danni se non blocchi». Vuoto se non c'è.
func _riassunto_combattimento_3d() -> Array:
	var io := stato.io()
	var miei: Array = []
	var contro_me: Array = []
	for gruppo in _combattimento():
		var att := _ids(gruppo.get("attaccanti"))
		if att.is_empty():
			continue
		var d: Variant = gruppo.get("difensore")
		if TestiTavolo._numero(stato.carta(att[0]).get("Controller"), -1) == io:
			miei.append(gruppo)
		elif d is Dictionary and String(d.get("rif", "")) == "giocatore" and int(d.get("id", -1)) == io:
			contro_me.append(gruppo)
	var gruppi := miei if not miei.is_empty() else contro_me
	if gruppi.is_empty():
		return []
	var quante := 0
	var bloccate := 0
	var danni := 0
	var chi := {}  # i difensori (miei attacchi) o gli attaccanti (contro di me), per nome
	for gruppo in gruppi:
		var att := _ids(gruppo.get("attaccanti"))
		var bloccato := not _bloccanti_di(gruppo).is_empty()
		var d: Variant = gruppo.get("difensore")
		if not miei.is_empty():
			if d is Dictionary:
				var did := int(d.get("id", -1))
				chi[TestiTavolo._parola(stato.giocatore(did).get("Name"), "?") if String(d.get("rif", "")) == "giocatore"
						else TestiTavolo._parola(stato.stato_carta(did).get("Name"), "?")] = true
		else:
			chi[TestiTavolo._parola(stato.giocatore(TestiTavolo._numero(stato.carta(att[0]).get("Controller"), -1)).get("Name"), "?")] = true
		for a in att:
			quante += 1
			if bloccato:
				bloccate += 1
			else:
				danni += maxi(0, TestiTavolo._numero(stato.stato_carta(a).get("Power")))
	var creature := func(n: int) -> String: return "%d creatura" % n if n == 1 else "%d creature" % n
	var nomi := ", ".join(chi.keys())
	if not miei.is_empty():
		if bloccate > 0:
			return ["%s blocca %s" % [nomi, creature.call(bloccate)] if chi.size() == 1 else "Bloccate %s" % creature.call(bloccate),
					"%s: %s." % ["Ne passa 1" if quante - bloccate == 1 else "Ne passano %d" % (quante - bloccate), TestiTavolo.testo_danno(danni)] if quante > bloccate else "Nessuna passa."]
		return ["Attacchi %s con %s" % [nomi, creature.call(quante)] if chi.size() == 1 else "Attacchi con %s" % creature.call(quante),
				"%s se non blocca nessuno." % TestiTavolo.testo_danno(danni)]
	if bloccate > 0:
		return ["Blocchi %s" % creature.call(bloccate),
				"Ti arriva 1 danno." if danni == 1 else "Ti arrivano %d danni." % danni if quante > bloccate else "Le hai bloccate tutte."]
	return ["%s ti attacca con %s" % [nomi, creature.call(quante)] if chi.size() == 1 else "Ti attaccano %s" % creature.call(quante),
			"%s se non blocchi." % TestiTavolo.testo_danno(danni)]


## L'attaccante è bloccato da qualcuno?
func _bloccata(id: int) -> bool:
	for gruppo in _combattimento():
		if id in _ids(gruppo.get("attaccanti")) and not _bloccanti_di(gruppo).is_empty():
			return true
	return false


## Il giocatore è attaccato da qualcuno nel combattimento di adesso?
func _attaccato(id: int) -> bool:
	for gruppo in _combattimento():
		var d: Variant = gruppo.get("difensore")
		if d is Dictionary and String(d.get("rif", "")) == "giocatore" and int(d.get("id", -1)) == id \
				and not _ids(gruppo.get("attaccanti")).is_empty():
			return true
	return false


## Tavolo 3D: dove arriva la freccia di ogni attaccante non bloccato che va contro un giocatore (punti dello
## schermo). Come nel mockup sul bordo del riquadro di chi è attaccato, dal lato verso il centro del tavolo, in punti
## distribuiti lungo il bordo; ogni attaccante prende il punto che non fa incrociare la sua freccia con le altre.
func _arrivi_attacco_3d(gruppi: Array) -> Dictionary:
	var per_difensore := {}  # giocatore → attaccanti
	for gruppo in gruppi:
		var d: Variant = gruppo.get("difensore")
		if not (d is Dictionary and String(d.get("rif", "")) == "giocatore") or not _bloccanti_di(gruppo).is_empty():
			continue
		var did := int(d.get("id", -1))
		if not _riquadri_3d.has(did):
			continue
		for a in _ids(gruppo.get("attaccanti")):
			if _dove.has(a):
				if not per_difensore.has(did):
					per_difensore[did] = []
				per_difensore[did].append(a)
	var arrivi := {}
	for did in per_difensore:
		var attaccanti: Array = per_difensore[did]
		if _riquadri_3d.size() == 2:
			# Uno di fronte all'altro: chi blocca sta davanti al suo attaccante, quindi chi passa va dritto davanti a
			# sé e non attraversa lo scudo di uno scontro vicino
			var r: Rect2 = _riquadri_3d[did][0]
			for a in attaccanti:
				var x := clampf(Piano3D.sul_piano(_centro_carta(int(a))).x, r.position.x + 40.0, r.end.x - 40.0)
				arrivi[a] = Piano3D.sullo_schermo(Vector2(x, r.position.y if String(_riquadri_3d[did][1]) == "giu" else r.end.y))
			continue
		var punti := punti_sul_bordo_3d(_riquadri_3d[did][0], String(_riquadri_3d[did][1]), attaccanti.size())
		var partenze: Array = attaccanti.map(func(a): return _centro_carta(int(a)))
		var scelta := senza_incroci(partenze, punti)
		for i in attaccanti.size():
			arrivi[attaccanti[i]] = punti[scelta[i]]
	return arrivi


## «quanti» punti dello schermo lungo il lato del riquadro «r» (punti del piano) che guarda il centro del tavolo.
static func punti_sul_bordo_3d(r: Rect2, lato: String, quanti: int) -> Array:
	var punti: Array = []
	for i in quanti:
		var t := (i + 1.0) / (quanti + 1.0)
		var p: Vector2
		match lato:
			"sx":
				p = Vector2(r.end.x, lerpf(r.position.y + 170.0, r.end.y - 40.0, t))
			"dx":
				p = Vector2(r.position.x, lerpf(r.position.y + 170.0, r.end.y - 40.0, t))
			"giu":
				p = Vector2(lerpf(r.position.x + 60.0, r.end.x - 60.0, t), r.position.y)
			_:
				p = Vector2(lerpf(r.position.x + 60.0, r.end.x - 60.0, t), r.end.y)
		punti.append(Piano3D.sullo_schermo(p))
	return punti


## Chi va dove senza incroci: a ogni partenza un arrivo diverso, scambiando due arrivi finché lo scambio accorcia
## la somma delle distanze. Due segmenti che si incrociano si possono sempre scambiare accorciando la somma: alla
## fine nessuno si incrocia. Dice, per ogni partenza, l'indice del suo arrivo.
static func senza_incroci(partenze: Array, arrivi: Array) -> Array:
	var scelta: Array = range(partenze.size())
	var cambiato := true
	var giri := 0
	while cambiato and giri < 50:
		cambiato = false
		giri += 1
		for i in partenze.size():
			for j in range(i + 1, partenze.size()):
				var ora: float = (partenze[i] as Vector2).distance_to(arrivi[scelta[i]]) \
						+ (partenze[j] as Vector2).distance_to(arrivi[scelta[j]])
				var scambiati: float = (partenze[i] as Vector2).distance_to(arrivi[scelta[j]]) \
						+ (partenze[j] as Vector2).distance_to(arrivi[scelta[i]])
				if scambiati < ora - 0.5:
					var k: int = scelta[i]
					scelta[i] = scelta[j]
					scelta[j] = k
					cambiato = true
	return scelta


## Tavolo 3D a più giocatori: le frecce non si incrociano (regola del responsabile, 19/12/2026). In ogni riquadro le
## creature che combattono si scambiano i posti fra loro (le altre restano ferme) finché nessuno scambio accorcia la
## somma delle distanze dai loro bersagli: chi attacca senza blocco verso il riquadro di chi è attaccato, chi è
## bloccato verso chi lo blocca, chi blocca verso il suo attaccante. «posti»: [carta, punto del piano, misura].
func _ordina_combattimento_3d(posti: Array) -> void:
	var gruppi := _combattimento()
	if gruppi.is_empty():
		return
	var indice := {}
	for i in posti.size():
		indice[int(posti[i][0])] = i
	var centro := func(c: int) -> Vector2:
		return Vector2(posti[indice[c]][1]) + Vector2(posti[indice[c]][2]) / 2.0
	# Due passate: i bersagli di una creatura dipendono dai posti delle altre
	for _passata in 2:
		var bersagli := {}
		for gruppo in gruppi:
			var bloccanti: Array = _bloccanti_di(gruppo).filter(func(b): return indice.has(int(b)))
			var d: Variant = gruppo.get("difensore")
			var verso := Vector2.INF
			if d is Dictionary:
				var did := int(d.get("id", -1))
				if String(d.get("rif", "")) == "giocatore" and _riquadri_3d.has(did):
					verso = (_riquadri_3d[did][0] as Rect2).get_center()
				elif String(d.get("rif", "")) == "carta" and indice.has(did):
					verso = centro.call(did)
			for a in _ids(gruppo.get("attaccanti")):
				if not indice.has(a):
					continue
				if not bloccanti.is_empty():
					var somma := Vector2.ZERO
					for b in bloccanti:
						somma += centro.call(int(b))
						bersagli[int(b)] = centro.call(a)
					bersagli[a] = somma / bloccanti.size()
				elif verso != Vector2.INF:
					bersagli[a] = verso
		# Si scambiano solo carte dello stesso giocatore e della stessa misura (la stessa fila o colonna)
		var insieme := {}
		for c in bersagli:
			var chiave := "%d|%s" % [TestiTavolo._numero(stato.carta(c).get("Controller"), -1), str(posti[indice[c]][2])]
			if not insieme.has(chiave):
				insieme[chiave] = []
			insieme[chiave].append(c)
		for chiave in insieme:
			var carte: Array = insieme[chiave]
			if carte.size() < 2:
				continue
			var posti_liberi: Array = carte.map(func(c): return centro.call(int(c)))
			var scelta := senza_incroci(carte.map(func(c): return bersagli[c]), posti_liberi)
			var vecchi: Array = carte.map(func(c): return Vector2(posti[indice[c]][1]))
			for i in carte.size():
				posti[indice[carte[i]]][1] = vecchi[scelta[i]]


## Tavolo 3D: sotto ogni creatura che attacca un'etichetta come nel mockup: «attacca» mentre si dichiara, poi
## «passa» (arancio) o «bloccata» (rossa). Sta sul bordo basso della carta, anche girata, e non copre altre carte.
func _etichette_combattimento_3d(posti: Array) -> void:
	var fase := String(stato.partita().get("Phase", "")) if stato.partita().get("Phase") != null else ""
	var dopo_i_blocchi := fase in ["COMBAT_FIRST_STRIKE_DAMAGE", "COMBAT_DAMAGE", "COMBAT_END"]
	var bloccate := {}
	for gruppo in _combattimento():
		if not _bloccanti_di(gruppo).is_empty():
			for a in _ids(gruppo.get("attaccanti")):
				bloccate[a] = true
	# Dove sta davvero ogni carta (una tappata è sdraiata dentro il suo posto)
	var viste := {}
	for p in posti:
		var m: Vector2 = p[2]
		var visto := Vector2(m.y, m.x) if _tappata(int(p[0])) else m
		viste[int(p[0])] = Rect2(Vector2(p[1]) + (m - visto) / 2.0, visto)
	for p in posti:
		var c := int(p[0])
		if stato.carta(c).get("Attacking") != true:
			continue
		var testo := "bloccata" if bloccate.has(c) else ("passa" if dopo_i_blocchi else "attacca")
		var l := CartaVista.cartellino(testo, Stile.TESTO_XS, Stile.BLOCCO_ETICHETTA if bloccate.has(c) else Stile.COMBATTIMENTO,
				Stile.TAVOLO_TESTO_FORTE if bloccate.has(c) else Stile.TAVOLO_INCHIOSTRO, Stile.RAGGIO, Vector2(7, 1))
		# Come nel mockup, sotto la carta: mai sopra la sua forza e costituzione o il suo nome. Se lì sotto c'è
		# un'altra carta (creature impilate a colonna) l'etichetta non si mette: la freccia dice già tutto.
		var carta: Rect2 = viste[c]
		var qui := Rect2(Vector2(carta.get_center().x - l.size.x / 2.0, carta.end.y + 3.0), l.size)
		var copre := false
		for altra in viste:
			if altra != c and viste[altra].intersects(qui):
				copre = true
				break
		if copre:
			continue
		l.position = qui.position
		l.name = "etichetta_combattimento"
		_livello.add_child(l)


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
	if _a_piu and stato.carta(id).get("Attacking") == true and _in_dichiarazione_blocchi() \
			and TestiTavolo._numero(stato.carta(id).get("Controller"), -1) != stato.io() and not (id in _attaccanti()):
		return true
	if not stato.scelta_sul_tavolo() or CartaVista.e_terra(s):
		return false
	if TestiTavolo._parola(stato.carta(id).get("Zone")) != "Battlefield":
		return false
	return not (stato.in_selezione("carte", id) or stato.in_selezione("bersagli", id) or stato.in_selezione("scelte", id))


## Freccia tratteggiata dalla magia che chiede la scelta alla scelta valida sotto il mouse.
## Non ridisegna il tavolo: la freccia sta sul livello degli effetti e cambia solo se cambia il bersaglio.
func _aggiorna_mira() -> void:
	var m := {}
	if stato.scelta_sul_tavolo():
		m = _mira_su(_livello.get_local_mouse_position())
	var chiave := "" if m.is_empty() else "%s>%s" % [str(m["da"]), str(m["a"])]
	if chiave == _mira_chiave:
		return
	_mira_chiave = chiave
	_mira.frecce.clear()
	if not m.is_empty():
		var dir: Vector2 = (m["a"] - m["da"]).normalized()
		_mira.frecce.append({"da": m["da"], "a": m["a"] - dir * 30.0, "tipo": "bersaglio", "inizio": 0, "durata": 1})
	_mira.queue_redraw()


## La scelta valida sotto il punto, con dove parte e dove arriva la freccia; vuoto se non c'è.
func _mira_su(punto: Vector2) -> Dictionary:
	var sorgente := TestiTavolo._numero(stato.prompt.get("carta"), -1)
	var a := Vector2.INF
	for x in stato.selezione.get("carte", []):
		var c := int(x)
		if c != sorgente and _disegnata(c) and _rettangolo(c).has_point(punto):
			a = _centro_carta(c)
	for x in stato.selezione.get("bersagli", []):
		if x is Dictionary and String(x.get("rif", "")) == "giocatore" and _centri_giocatore.has(int(x.get("id", -1))):
			var centro: Vector2 = _centri_giocatore[int(x.get("id", -1))]
			if Rect2(centro - Vector2(40, 63), Vector2(80, 104)).has_point(punto):
				a = centro
	if a == Vector2.INF:
		return {}
	# Parte dalla riga della pila della magia (bordo sinistro), o dalla carta che ha l'abilità
	var da := _rettangolo_pila().get_center()
	if _righe_pila_dove.has(sorgente):
		var oggetto: Rect2 = _righe_pila_dove[sorgente]
		da = oggetto.position + Vector2(0, oggetto.size.y / 2.0)
	elif _dove.has(sorgente):
		da = _centro_carta(sorgente)
	return {"da": da, "a": a}


## La carta è disegnata in questo ridisegno, da sola o dentro un mucchio di terre uguali.
## _dove ricorda anche i posti vecchi: da solo non basta (la freccia blu puntava nel vuoto).
func _disegnata(id: int) -> bool:
	if _viste.has(id):
		return _dove.has(id)
	for primo in _membri:
		if id in _membri[primo]:
			return _dove.has(id)
	return false


## Il rettangolo occupato da una carta disegnata (una carta tappata è girata attorno al centro).
func _rettangolo(id: int) -> Rect2:
	var d: Dictionary = _dove[id]
	var misura: Vector2 = d["misura"]
	if absf(sin(float(d["rot"]))) > 0.5:
		misura = Vector2(misura.y, misura.x)
	return Rect2(Vector2(d["pos"]) + Vector2(d["misura"]) / 2.0 - misura / 2.0, misura)


## Una freccia tolta (attaccante deselezionato) si dimentica: se la rimetti, riparte e risuona.
func _dimentica_frecce_tolte() -> void:
	for chiave in _frecce_inizio.keys():
		if not _frecce_disegnate.has(chiave):
			_frecce_inizio.erase(chiave)


func _aggiungi_freccia(f: Frecce, chiave: String, da: Vector2, a: Vector2, tipo: String, margine: float) -> void:
	var durata := int(Movimenti.durata(0.2) * 1000)
	var inizio: int
	_frecce_disegnate[chiave] = true
	if _frecce_inizio.has(chiave):
		inizio = int(_frecce_inizio[chiave])
	else:
		inizio = max(Time.get_ticks_msec(), _ultima_freccia_ms + durata)
		_ultima_freccia_ms = inizio
		_frecce_inizio[chiave] = inizio
		_conta("freccia")
		if tipo == "attacco":
			_suoni.suona("attacco")
		# Un ridisegno a freccia finita, per la foto della revisione grafica
		_ridisegna_tra(inizio - Time.get_ticks_msec() + durata + 300)
	if Time.get_ticks_msec() > inizio + durata + 200 and stato.richiesta.is_empty():  # mai con una finestra davanti
		prova._foto_una("frecce-combattimento.png")
		if tipo in ["blocco", "scontro"]:
			prova._foto_una("frecce-blocco.png")  # il primo blocco, per vedere lo scontro con lo scudo
	var dir := (a - da).normalized()
	f.frecce.append({"da": da + dir * 40.0, "a": a - dir * margine, "tipo": tipo,
		"inizio": inizio, "durata": durata})


## Carte che hanno cambiato zona dall'ultimo ridisegno: pescare, giocare, morire.
## La zona precedente resta ricordata anche mentre la carta è sulla pila.
func _movimenti_di_zona(giocatori: Array, transito: Array) -> void:
	var adesso := _carte_nelle_zone(giocatori)
	if transito.is_empty() and not _zona_prima.is_empty() and is_same(adesso, _zone_mostrate):
		return  # nessuna carta ha cambiato zona dal ridisegno di prima
	if not transito.is_empty():
		adesso = adesso.duplicate()
	for c in transito:
		adesso[c] = {"zona": "Pila", "chi": TestiTavolo._numero(stato.carta(c).get("Controller"), TestiTavolo._numero(_zona_prima[c]["chi"]))}
	var primo := _zona_prima.is_empty()
	_zone_mostrate = adesso
	for c in adesso:
		var prima: Variant = _zona_prima.get(c)
		_zona_prima[c] = adesso[c]
		if primo or prima == null or String(prima["zona"]) == String(adesso[c]["zona"]):
			continue
		_cambio_zona(c, String(prima["zona"]), String(adesso[c]["zona"]), int(adesso[c]["chi"]))


var _nelle_zone: Dictionary = {}  # carta → {"zona", "chi"}, per _firma_zone
var _firma_zone: Array = []


## In che zona sta ogni carta e di chi è. A quattro sono centinaia di carte: si rifà solo se qualcuna si è mossa.
func _carte_nelle_zone(giocatori: Array) -> Dictionary:
	var firma: Array = []
	for g in giocatori:
		var dati := stato.giocatore(g)
		firma.append(g)
		for z in ZONE:
			firma.append(hash(dati.get(z)))
	if firma != _firma_zone:
		_firma_zone = firma
		_nelle_zone = {}
		for g in giocatori:
			for z in ZONE:
				for c in stato.zona(g, z):
					_nelle_zone[c] = {"zona": z, "chi": g}
	return _nelle_zone


## Carte uscite dalla mano o dalla pila e ora sulla pila di Forge: lanciate, anche durante il pagamento.
func _in_transito(giocatori: Array) -> Array:
	var nelle_zone := _carte_nelle_zone(giocatori)
	# Mentre paghi, Forge ha già tolto la carta dalla mano ma la segna sulla pila solo a
	# pagamento finito: la carta di cui parla la richiesta in corso è già in lancio.
	var in_lancio := TestiTavolo._numero(stato.prompt.get("carta"), -1)
	# Prova a 4 del 13/12/2026: «The Wise Mothman, IA 1 — in pagamento» restava nella pila per sempre, anche
	# dopo l'eliminazione di IA 1. Forge aveva tolto la carta dal gioco senza cambiarne più la zona, che restava
	# «Stack». Un lancio dura al massimo una fase: una carta ferma «in lancio» da una fase precedente, o di un
	# giocatore che non è più in partita, non è un lancio ma un ricordo vecchio e non si mostra.
	var fase := "%s|%s" % [str(stato.partita().get("Turn")), str(stato.partita().get("Phase"))]
	for c in _transito_dal.keys():
		if nelle_zone.has(c):
			_transito_dal.erase(c)
	var r: Array = []
	for c in _zona_prima:
		if nelle_zone.has(c) or String(_zona_prima[c]["zona"]) not in ["Hand", "Pila", "Command"]:
			continue
		if TestiTavolo._parola(stato.carta(c).get("Zone")) != "Stack" and c != in_lancio:
			continue
		var chi := TestiTavolo._numero(stato.carta(c).get("Controller"), TestiTavolo._numero(_zona_prima[c]["chi"], -1))
		if stato.eliminato(chi) or stato.eliminato(TestiTavolo._numero(stato.carta(c).get("Owner"), chi)):
			continue
		if not _transito_dal.has(c):
			_transito_dal[c] = fase
		elif String(_transito_dal[c]) != fase and c != in_lancio:
			continue
		r.append(c)
	r.sort()
	return r


func _cambio_zona(c: int, da: String, a: String, chi: int) -> void:
	var mio := chi == _basso
	var terra := CartaVista.e_terra(stato.stato_carta(c))
	var partenza := _posto_prima(c, da, chi)
	if a == "Pila":
		# Lanciata: vola nella pila. Quella dell'IA prima si mostra al centro.
		_conta("pila")
		if _dove.has(c):
			var arrivo: Dictionary = _dove[c]
			_vola(c, partenza, arrivo["pos"], 0.0, arrivo["misura"], not mio, false)
	elif a == "Command":
		# Il comandante torna nella zona di comando: vola nel riquadro dorato e resta visibile
		if _dove.has(c):
			var arrivo: Dictionary = _dove[c]
			_vola(c, partenza, arrivo["pos"], 0.0, arrivo["misura"], false, false)
	elif a == "Hand" and da == "Pila":
		# Lancio annullato: la carta torna in mano
		if _dove.has(c):
			var arrivo: Dictionary = _dove[c]
			_vola(c, partenza, arrivo["pos"], 0.0, arrivo["misura"], false, false)
	elif a == "Battlefield":
		_conta("gioca")
		_suoni.suona("gioca" if mio else "gioca_ia")
		if mio:
			_alone[c] = {"fino": Time.get_ticks_msec() + 1300, "colore": Stile.CHIARO}
		else:
			# Resta finché non agisci; da spettatore sfuma dopo 4 secondi
			_alone[c] = {"fino": 0 if stato.io() >= 0 else Time.get_ticks_msec() + 4000, "colore": Stile.PENNA_ROSSA_CHIARA}
		_da_ridisegnare = true
		if _dove.has(c):
			var arrivo: Dictionary = _dove[c]
			_vola(c, partenza, arrivo["pos"], arrivo["rot"], arrivo["misura"], da == "Hand" and not mio and not terra, false)
	elif a == "Hand" and da == "Library":
		_conta("pesca")
		_suoni.suona("pesca")
		if _dove.has(c):
			var arrivo: Dictionary = _dove[c]
			_vola(c, partenza, arrivo["pos"], 0.0, arrivo["misura"], false, false)
	else:
		# Verso cimitero, esilio, grimorio o mano: la carta vola al mucchio e sparisce.
		# Una magia dell'IA risolta (dalla mano al cimitero) si mostra prima al centro.
		if a == "Graveyard":
			_conta("cimitero")
			if da == "Battlefield":
				_suoni.suona("muore")
		var misura: Vector2 = _dove_prima[c]["misura"] if _dove_prima.has(c) else CartaVista.GRANDE
		_vola(c, partenza, _posto_mucchio(chi, a), 0.0, misura, da == "Hand" and not mio and not terra, true)


## Dove si trovava la carta prima di cambiare zona: il suo ultimo posto disegnato, o il mucchio.
func _posto_prima(c: int, zona: String, chi: int) -> Vector2:
	if _attuale.has(c):
		return _attuale[c].get("schermo", _attuale[c]["pos"])
	if _dove_prima.has(c):
		return _dove_prima[c]["pos"]
	return _posto_mucchio(chi, zona)


func _posto_mucchio(chi: int, zona: String) -> Vector2:
	if _posti_mucchi.has(chi) and _posti_mucchi[chi].has(zona):
		return _posti_mucchi[chi][zona]
	var basso := chi == _basso
	match zona:
		# Pile di 56×78 (Fase 7): le tue in fila prima della zona di comando, quelle dell'avversario in alto a destra
		"Library":
			return Vector2(48, 630) if basso else Vector2(1100, 50)
		"Graveyard":
			return Vector2(122, 630) if basso else Vector2(1180, 50)
		"Exile":
			return Vector2(196, 630) if basso else Vector2(1260, 50)
		"Command":
			return Vector2(274, 606) if basso else Vector2(944, 30)
		"Hand":
			return Vector2(LARGHEZZA / 2 - 42, 762) if basso else Vector2(LARGHEZZA / 2 - 28, -40)
	return Vector2(LARGHEZZA / 2 - 42, 380)


## Una copia della carta vola sul livello degli effetti; la carta vera resta invisibile finché non atterra.
## «rivela»: la carta esce coperta, si gira al centro in grande e resta 0,6 s (un clic salta).
## «sparisce»: all'arrivo la copia si scurisce e svanisce (cimitero, esilio).
func _vola(c: int, da: Vector2, arrivo: Vector2, rotazione: float, misura: Vector2, rivela: bool, sparisce: bool) -> void:
	if Movimenti.spente():
		return
	var s := stato.stato_carta(c)
	var volo := Control.new()
	volo.size = misura
	volo.pivot_offset = misura / 2
	volo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# (tavolo 3D: la carta intera, come in mano e nell'ingrandimento)
	var faccia := CartaVista.dorso(misura) if s.is_empty() \
			else (CartaVista.intera(s, misura))
	faccia.mouse_filter = Control.MOUSE_FILTER_IGNORE
	volo.add_child(faccia)
	volo.position = da
	_effetti.add_child(volo)
	if not sparisce:
		_in_volo[c] = true
		_voli_attivi[c] = int(_voli_attivi.get(c, 0)) + 1
		if _viste.has(c) and is_instance_valid(_viste[c]):
			_viste[c].modulate.a = 0.0
	var t := volo.create_tween()
	# Se la stessa carta sta ancora volando (per esempio mostrata al centro e poi in pila),
	# questo volo aspetta la fine del precedente
	var ora := Time.get_ticks_msec()
	var attesa := maxi(0, int(_volo_fino.get(c, 0)) - ora) / 1000.0
	var totale := attesa + Movimenti.durata(0.35 if sparisce else 0.25)
	if attesa > 0.0:
		volo.visible = false
		t.tween_interval(attesa)
		t.tween_callback(func() -> void: volo.visible = true)
	if rivela and not s.is_empty():
		totale += Movimenti.durata(0.9)
		_conta("rivela")
		var dorso := CartaVista.dorso(misura)
		volo.add_child(dorso)
		volo.scale = Vector2(0.6, 0.6)
		var centro := Vector2(LARGHEZZA / 2, 430) - misura / 2
		t.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(volo, "position", centro, Movimenti.durata(0.2))
		t.parallel().tween_property(volo, "scale", Vector2(0.04, 1.6), Movimenti.durata(0.2))
		t.tween_callback(dorso.queue_free)
		t.tween_property(volo, "scale", Vector2(1.6, 1.6), Movimenti.durata(0.1))
		t.tween_callback(prova._foto_una.bind("animazione-carta-ia.png"))
		t.tween_interval(Movimenti.durata(0.6))
		_rivelazioni.append(t)
	elif not sparisce:
		volo.scale = Vector2(1.08, 1.08)
	if sparisce:
		t.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		t.tween_property(volo, "position", arrivo, Movimenti.durata(0.35))
		t.parallel().tween_property(volo, "scale", Vector2(0.6, 0.6), Movimenti.durata(0.35))
		t.parallel().tween_property(volo, "modulate", Stile.CARTA_IN_VOLO_SPENTA, Movimenti.durata(0.35))
	else:
		t.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(volo, "position", arrivo, Movimenti.durata(0.25))
		t.parallel().tween_property(volo, "scale", Vector2.ONE, Movimenti.durata(0.25))
		t.parallel().tween_property(volo, "rotation", rotazione, Movimenti.durata(0.25))
	t.tween_callback(_atterra.bind(c, volo, t, sparisce))
	_volo_fino[c] = ora + int(totale * 1000)


func _atterra(c: int, volo: Control, t: Tween, sparisce: bool) -> void:
	volo.queue_free()
	_rivelazioni.erase(t)
	if sparisce:
		return
	_voli_attivi[c] = int(_voli_attivi.get(c, 1)) - 1
	if int(_voli_attivi[c]) > 0:
		return
	_voli_attivi.erase(c)
	_in_volo.erase(c)
	if _viste.has(c) and is_instance_valid(_viste[c]):
		_viste[c].modulate.a = 1.0
		if _piano.contiene(_viste[c]):
			_piano.sveglia(0)


## Un clic mentre una carta dell'IA è mostrata al centro porta subito il movimento alla fine.
func _input(evento: InputEvent) -> void:
	if evento is InputEventMouse:
		_mouse_premuto = evento.button_mask != 0
	if _rivelazioni.is_empty():
		return
	if evento is InputEventMouseButton and evento.pressed:
		for t in _rivelazioni.duplicate():
			if t.is_valid():
				t.custom_step(10.0)
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- Fase 4: interazione

## Che segno ha una carta: giocabile, da scegliere, scelta, in attacco o in uno scontro. Il segno (_segno_3d) è figlio
## della carta, quindi ruota con lei se è tappata.
func _che_segno(id: int) -> String:
	var c := stato.carta(id)
	var segno := ""
	if id in _bloccanti_scelti or id in _bloccanti_preparati or id in _attaccanti_scelti or stato.in_selezione("scelte", id):
		segno = "scelta"
	elif stato.in_selezione("carte", id) or stato.in_selezione("bersagli", id):
		segno = "sceglibile"
	elif stato.in_selezione("agibili", id):
		segno = "giocabile"
	elif c.get("Attacking") == true:
		segno = "attacca"
	# Come nel mockup: chi blocca e chi è bloccato hanno il contorno rosso dello scontro
	if segno in ["", "attacca"] and (c.get("Blocking") == true or (c.get("Attacking") == true and _bloccata(id))):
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
	for id in _alone.keys():
		if int(_alone[id]["fino"]) == 0:
			_alone.erase(id)
	if _connessione.invia("comando", dati) and _prova:
		print("[client] comando ", JSON.stringify(dati))


func _clic_carta(id: int) -> void:
	if not stato.richiesta.is_empty():
		return
	# A più giocatori si attacca come si blocca: prima le creature (anche più d'una), poi l'avversario.
	# Prova del 10/12/2026: un clic su una creatura che attacca la toglie, un altro la rimette contro lo stesso.
	if _attacco_in_due_clic():
		var mia := id in stato.zona(stato.io(), "Battlefield") and not CartaVista.e_terra(stato.stato_carta(id))
		if mia and stato.carta(id).get("Attacking") == true:
			var d := _difensore_di(id)
			if not d.is_empty():
				_bersaglio_di[id] = d
			for comando in _comandi_ritiro(id):
				_comando(comando)
			_attaccanti_scelti.erase(id)
			_ultimi_attaccanti.erase(id)
			_da_ridisegnare = true
			return
		if mia and stato.in_selezione("agibili", id):
			_ultimi_attaccanti.clear()
			if id in _attaccanti_scelti:
				_attaccanti_scelti.erase(id)
			elif _bersaglio_di.has(id) and _difensori_possibili().has(_bersaglio_di[id]):
				_attacca([id], _bersaglio_di[id])
			else:
				_attaccanti_scelti.append(id)
			_da_ridisegnare = true
			return
		if not _attaccanti_scelti.is_empty() and _difensori_possibili().has({"rif": "carta", "id": id}):
			_attacca(_attaccanti_scelti.duplicate(), {"rif": "carta", "id": id})
			_attaccanti_scelti.clear()
			_da_ridisegnare = true
			return
		if _sposta_ultimi({"rif": "carta", "id": id}):
			return
	# Attacco di un'IA appena dichiarato: la tua creatura si prepara a bloccare (un altro clic la toglie)
	if _puoi_preparare_blocco(id):
		if id in _bloccanti_preparati:
			_bloccanti_preparati.erase(id)
		else:
			_bloccanti_preparati.append(id)
		_da_ridisegnare = true
		return
	# Blocchi con più attaccanti: clic sulle tue creature, poi sull'attaccante che devono bloccare.
	# Un clic su una tua creatura che blocca già toglie il blocco (prova del 10/12/2026).
	if _in_dichiarazione_blocchi() and _attaccanti().size() > 1:
		if id in _attaccanti() and not _bloccanti_scelti.is_empty():
			for b in _bloccanti_scelti:
				for c in _comandi_blocco(int(b), id, _combattimento()):
					_comando({"azione": "carta", "id": c})
			_bloccanti_scelti.clear()
			_da_ridisegnare = true
			return
		if id in stato.zona(stato.io(), "Battlefield") and not CartaVista.e_terra(stato.stato_carta(id)):
			var bloccato := _attaccante_bloccato_da(id)
			if id in _bloccanti_scelti:
				_bloccanti_scelti.erase(id)
			elif bloccato >= 0:
				for c in _comandi_blocco(id, bloccato, _combattimento()):
					_comando({"azione": "carta", "id": c})
			else:
				_bloccanti_scelti.append(id)
			_da_ridisegnare = true
			return
	_comando({"azione": "carta", "id": id})


## Le creature «quali» attaccano «d» (un giocatore o un planeswalker): Forge vuole prima il difensore come
## bersaglio corrente, poi il clic su ogni creatura.
func _attacca(quali: Array, d: Dictionary) -> void:
	if quali.is_empty():
		return
	_comando({"azione": "giocatore" if String(d.get("rif", "")) == "giocatore" else "carta", "id": int(d.get("id", -1))})
	for c in quali:
		_comando({"azione": "carta", "id": int(c)})
		_bersaglio_di.erase(c)
	_ultimi_attaccanti = quali.duplicate()


## Seconda prova del 10/12/2026: dopo aver scelto un avversario, un clic su un altro avversario (o su un suo
## planeswalker) sposta lì le creature appena mandate all'attacco, senza ricliccarle. Vero se le ha spostate.
## Prova a 4 del 13/12/2026: senza un ultimo gruppo (dopo «Alpha Strike») si spostano tutte le tue creature che
## attaccano, se attaccano tutte lo stesso avversario; se sono divise fra più avversari il clic non sposta niente.
func _sposta_ultimi(d: Dictionary) -> bool:
	if not _attaccanti_scelti.is_empty() or not _difensori_possibili().has(d):
		return false
	var da_spostare: Array = _ultimi_attaccanti.filter(func(c): return stato.carta(c).get("Attacking") == true \
			and _difensore_di(int(c)) != d)
	if da_spostare.is_empty():
		da_spostare = _attacco_unico_da_spostare(d)
	if da_spostare.is_empty():
		return false
	for c in da_spostare:
		for comando in _comandi_ritiro(int(c)):
			_comando(comando)
	_attacca(da_spostare, d)
	_da_ridisegnare = true
	return true


## Le tue creature che attaccano, se attaccano tutte lo stesso difensore e non «d»; altrimenti nessuna.
func _attacco_unico_da_spostare(d: Dictionary) -> Array:
	var tutte: Array = []
	var di_chi: Dictionary = {}
	for c in stato.zona(stato.io(), "Battlefield"):
		if stato.carta(int(c)).get("Attacking") == true:
			var suo := _difensore_di(int(c))
			if suo.is_empty():
				return []
			tutte.append(int(c))
			di_chi = suo
	if tutte.is_empty() or di_chi == d:
		return []
	for c in tutte:
		if _difensore_di(int(c)) != di_chi:
			return []
	return tutte


## Chi sta attaccando la creatura (vuoto se non attacca).
func _difensore_di(creatura: int) -> Dictionary:
	for gruppo in _combattimento():
		if creatura in _ids(gruppo.get("attaccanti")):
			var d: Variant = gruppo.get("difensore")
			if d is Dictionary:
				return {"rif": "giocatore" if String(d.get("rif", "")) == "giocatore" else "carta", "id": int(d.get("id", -1))}
	return {}


## L'attaccante che la tua creatura sta già bloccando, o -1.
func _attaccante_bloccato_da(creatura: int) -> int:
	for gruppo in _combattimento():
		var bloccanti := _ids(gruppo.get("bloccanti"))
		if bloccanti.is_empty():
			bloccanti = _ids(gruppo.get("bloccantiPrevisti"))
		if creatura in bloccanti:
			var att := _ids(gruppo.get("attaccanti"))
			if not att.is_empty():
				return int(att[0])
	return -1


## Un'IA ti ha appena attaccato e Forge ti dà la priorità prima dei blocchi: un clic su una tua creatura
## stappata (che non ha abilità da attivare adesso) la prepara a bloccare.
func _puoi_preparare_blocco(id: int) -> bool:
	if not _attacco_contro_di_me_aperto() or stato.in_selezione("agibili", id):
		return false
	if not id in stato.zona(stato.io(), "Battlefield") or _tappata(id):
		return false
	return CartaVista.ha_forza(stato.stato_carta(id)) and not CartaVista.e_terra(stato.stato_carta(id))


## Priorità nella dichiarazione degli attacchi di un avversario, con attaccanti contro di te e la pila vuota.
func _attacco_contro_di_me_aperto() -> bool:
	return stato.tocca_a_me() and stato.richiesta.is_empty() \
			and TestiTavolo._parola(stato.partita().get("Phase")) == "COMBAT_DECLARE_ATTACKERS" \
			and TestiTavolo._numero(stato.partita().get("PlayerTurn"), -1) != stato.io() \
			and stato.pila().is_empty() and not _attaccanti().is_empty()


## A ogni ridisegno: i bloccanti preparati diventano scelte vere quando Forge apre il passo dei blocchi
## (con un solo attaccante il blocco si dichiara subito; con più attaccanti la creatura aspetta il clic
## sull'attaccante). Fuori dal combattimento di un avversario si dimenticano. Le scelte a metà dei blocchi
## valgono solo mentre Forge aspetta i bloccanti.
func _aggiorna_scelte_di_blocco() -> void:
	var fase := TestiTavolo._parola(stato.partita().get("Phase"))
	if fase not in ["COMBAT_DECLARE_ATTACKERS", "COMBAT_DECLARE_BLOCKERS"] \
			or TestiTavolo._numero(stato.partita().get("PlayerTurn"), -1) == stato.io():
		_bloccanti_preparati.clear()
	if not _bloccanti_preparati.is_empty() and _in_dichiarazione_blocchi() and stato.richiesta.is_empty():
		var pronti: Array = _bloccanti_preparati.filter(func(c): return c in stato.zona(stato.io(), "Battlefield") \
				and not _tappata(int(c)) and _attaccante_bloccato_da(int(c)) < 0)
		_bloccanti_preparati.clear()
		var attaccanti := _attaccanti()
		if attaccanti.size() == 1:
			for b in pronti:
				for c in _comandi_blocco(int(b), int(attaccanti[0]), _combattimento()):
					_comando({"azione": "carta", "id": c})
		else:
			_bloccanti_scelti = pronti
	if not _in_dichiarazione_blocchi():
		_bloccanti_scelti.clear()


## Le tue creature che bloccano già (dichiarate a Forge in questo passo).
func _miei_bloccanti() -> Array:
	var r: Array = []
	for c in stato.zona(stato.io(), "Battlefield"):
		if _attaccante_bloccato_da(int(c)) >= 0:
			r.append(int(c))
	return r


## Le tue creature che attaccano già.
func _miei_attaccanti() -> Array:
	return stato.zona(stato.io(), "Battlefield").filter(func(c): return stato.carta(int(c)).get("Attacking") == true)


## Il motore aspetta i tuoi bloccanti.
func _in_dichiarazione_blocchi() -> bool:
	if TestiTavolo._parola(stato.partita().get("Phase")) != "COMBAT_DECLARE_BLOCKERS" or not stato.tocca_a_me():
		return false
	return not _attaccanti().is_empty()


## Stai dichiarando gli attacchi: è il tuo turno, la sottofase giusta, e Forge ti indica creature in campo.
func _in_dichiarazione_attacchi() -> bool:
	if stato.miei.is_empty() or TestiTavolo._parola(stato.partita().get("Phase")) != "COMBAT_DECLARE_ATTACKERS" \
			or TestiTavolo._numero(stato.partita().get("PlayerTurn"), -1) != stato.io() or not stato.tocca_a_me():
		return false
	# Seconda prova del 10/12/2026: con tutte le creature già all'attacco Forge non ne indica più, ma la
	# dichiarazione è ancora aperta; lo dice il suo testo («Seleziona le creature con cui attaccare...»)
	if TestiTavolo._parola(stato.prompt.get("testo")).contains("creature con cui attaccare"):
		return true
	for c in stato.selezione.get("agibili", []):
		var carta := stato.carta(int(c))
		if carta.get("Zone") == "Battlefield" and TestiTavolo._numero(carta.get("Controller"), -1) == stato.io():
			return true
	return false


## Il gruppo attacca te o un tuo planeswalker (a più giocatori puoi bloccare solo questi).
func _contro_di_me(gruppo: Dictionary) -> bool:
	var d: Variant = gruppo.get("difensore")
	if not d is Dictionary:
		return false
	var id := int(d.get("id", -1))
	if String(d.get("rif", "")) == "giocatore":
		return id == stato.io()
	return TestiTavolo._numero(stato.carta(id).get("Controller"), -1) == stato.io()


## Gli attaccanti che puoi bloccare: quelli che attaccano te o un tuo planeswalker.
func _attaccanti() -> Array:
	var r: Array = []
	for gruppo in _combattimento():
		if _contro_di_me(gruppo):
			r.append_array(_ids(gruppo.get("attaccanti")))
	return r


## Clic da mandare a Forge perché «bloccante» blocchi «attaccante». In Forge si sceglie prima
## l'attaccante, poi la creatura; un secondo clic sulla stessa creatura toglie il blocco.
## Se la creatura blocca già un altro attaccante, prima si toglie da lì. Se blocca già questo, si toglie.
static func _comandi_blocco(bloccante: int, attaccante: int, gruppi: Array) -> Array:
	var attuale := -1
	for gruppo in gruppi:
		var bloccanti := _ids(gruppo.get("bloccanti"))
		if bloccanti.is_empty():
			bloccanti = _ids(gruppo.get("bloccantiPrevisti"))
		if bloccante in bloccanti:
			var att := _ids(gruppo.get("attaccanti"))
			if not att.is_empty():
				attuale = att[0]
	if attuale == attaccante:
		return [attaccante, bloccante]
	if attuale >= 0:
		return [attuale, bloccante, attaccante, bloccante]
	return [attaccante, bloccante]


func _clic_giocatore(id: int) -> void:
	if not stato.richiesta.is_empty():
		return
	# Con creature in attesa: l'avversario appena scelto diventa il difensore, poi le creature attaccano lui
	if not _attaccanti_scelti.is_empty() and _attacco_in_due_clic():
		_attacca(_attaccanti_scelti.duplicate(), {"rif": "giocatore", "id": id})
		_attaccanti_scelti.clear()
		_da_ridisegnare = true
		return
	if _attacco_in_due_clic() and _sposta_ultimi({"rif": "giocatore", "id": id}):
		return
	if _attacco_in_due_clic():
		# Senza creature scelte il clic su un avversario non fa niente: niente preselezione del difensore
		_lampeggio_fino = Time.get_ticks_msec() + 900
		_da_ridisegnare = true
		return
	_comando({"azione": "giocatore", "id": id})


## Chi puoi attaccare: gli avversari ancora in gioco e i loro planeswalker e battaglie.
func _difensori_possibili() -> Array:
	var r: Array = []
	for g in stato.giocatori():
		if g == stato.io() or stato.eliminato(g):
			continue
		r.append({"rif": "giocatore", "id": g})
		for c in stato.zona(g, "Battlefield"):
			var tipo := TestiTavolo._parola(stato.stato_carta(c).get("Type"))
			if tipo.contains("Planeswalker") or tipo.contains("Battle"):
				r.append({"rif": "carta", "id": int(c)})
	return r


## La sottofase della dichiarazione dei tuoi attacchi, anche nei momenti in cui Forge non aspetta te
## (fra un clic e la sua conferma).
func _fase_dei_miei_attacchi() -> bool:
	return _a_piu and TestiTavolo._parola(stato.partita().get("Phase")) == "COMBAT_DECLARE_ATTACKERS" \
			and TestiTavolo._numero(stato.partita().get("PlayerTurn"), -1) == stato.io()


## A più giocatori, con più di un possibile difensore, l'attacco si dichiara in due clic.
func _attacco_in_due_clic() -> bool:
	return _a_piu and _in_dichiarazione_attacchi() and _difensori_possibili().size() > 1


## Per togliere una creatura dall'attacco Forge vuole come difensore corrente quello che sta attaccando,
## poi il clic sulla creatura.
func _comandi_ritiro(creatura: int) -> Array:
	for gruppo in _combattimento():
		if creatura in _ids(gruppo.get("attaccanti")):
			var d: Variant = gruppo.get("difensore")
			if d is Dictionary:
				var rif := "giocatore" if String(d.get("rif", "")) == "giocatore" else "carta"
				return [{"azione": rif, "id": int(d.get("id", -1))}, {"azione": "carta", "id": creatura}]
	return [{"azione": "carta", "id": creatura}]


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


## Testo della richiesta e i due pulsanti, in basso a destra vicino alla mano (mockup approvato).
## Prova del 09/12/2026: il testo sta in un riquadro con un titolo (la carta o chi deve agire), senza i numeri
## interni delle carte e senza il riepilogo tecnico della priorità.
func _pannello_azioni() -> void:
	var lampeggia := Time.get_ticks_msec() < _lampeggio_fino
	var etichette := _etichette()
	var titolo := ""
	var testo := ""
	# Con la fila «Attaccanti» nella colonna di destra (prova a 4 del 13/12/2026) l'attaccante si clicca anche lì
	var anche_sopra := " (anche qui sopra)" if _mostra_fila_attaccanti() else ""
	if not _bloccanti_preparati.is_empty() and _attacco_contro_di_me_aperto():
		titolo = "Pronte a bloccare"
		testo = "%s %s quando premi «%s». Nel passo dei blocchi potrai ancora cambiare idea; un clic su una creatura segnata la toglie." % \
				[_nomi_carte(_bloccanti_preparati), "bloccherà" if _bloccanti_preparati.size() == 1 else "bloccheranno",
				etichette["ok"]]
	elif not _bloccanti_scelti.is_empty():
		titolo = "Blocco"
		testo = "Ora clicca l'attaccante%s da bloccare con %s. Puoi aggiungere altre tue creature; un clic su una scelta la toglie." % \
				[anche_sopra, _nomi_carte(_bloccanti_scelti)]
	elif not _attaccanti_scelti.is_empty():
		titolo = "Attacco"
		testo = "Ora clicca l'avversario (o il suo planeswalker) da attaccare con %s. Puoi aggiungere altre creature; un clic su una scelta la toglie." % \
				_nomi_carte(_attaccanti_scelti)
	elif _attacco_in_due_clic() and stato.richiesta.is_empty():
		titolo = "Attacco"
		testo = "Clicca le creature con cui attaccare, poi l'avversario. Un altro clic le toglie. %s" % \
				TestiTavolo.frase_conferma(etichette["ok"])
	elif _in_dichiarazione_blocchi() and _attaccanti().size() > 1 and stato.richiesta.is_empty():
		titolo = "Blocco"
		testo = "Clicca le tue creature, poi l'attaccante da bloccare%s. Un altro clic le toglie. %s" % \
				[anche_sopra, TestiTavolo.frase_conferma(etichette["ok"])]
	elif _in_dichiarazione_attacchi() and stato.richiesta.is_empty():
		# 1 contro 1 (un solo avversario): mai il testo grezzo di Forge (seconda prova del 10/12/2026)
		titolo = "Attacco"
		testo = "Clicca le creature con cui attaccare. Un altro clic le toglie. %s" % \
				TestiTavolo.frase_conferma(etichette["ok"])
	elif _in_dichiarazione_blocchi() and stato.richiesta.is_empty() \
			and (TestiTavolo._parola(stato.prompt.get("testo")).contains("da bloccare") or TestiTavolo._parola(stato.prompt.get("testo")).contains("dichiarare i difensori")):
		titolo = "Blocco"
		testo = "Clicca le tue creature che bloccano. Un altro clic le toglie. %s" % \
				TestiTavolo.frase_conferma(etichette["ok"])
	elif not stato.richiesta.is_empty():
		titolo = "Tocca a te"
		testo = "Rispondi nella finestra al centro."
	elif stato.tocca_a_me():
		var d := TestiTavolo.descrizione_forge(TestiTavolo._parola(stato.prompt.get("testo")), stato.pila().size(),
				etichette["ok"])
		titolo = d["titolo"]
		testo = d["corpo"]
		if titolo == "":
			var carta := TestiTavolo._numero(stato.prompt.get("carta"), -1)
			titolo = TestiTavolo._parola(stato.stato_carta(carta).get("Name")) if carta >= 0 else ""
		if titolo == "":
			titolo = "Tocca a te"
		# Prova sulla 0.7.0-alpha.18: con l'attacco di un'IA appena dichiarato, «Tocca a te» generico faceva credere
		# che non si potesse bloccare. In Forge i bloccanti si scelgono nel passo dopo: lo si dice chiaro.
		var attacco := TestiTavolo.attacco_contro_di_me(TestiTavolo._parola(stato.partita().get("Phase")),
				TestiTavolo._numero(stato.partita().get("PlayerTurn"), -1) != stato.io(), stato.pila().size(), _attaccanti().size(),
				_chi_agisce(), etichette["ok"])
		if not attacco.is_empty():
			titolo = attacco["titolo"]
			testo = attacco["corpo"]
		if stato.scelta_sul_tavolo():
			testo += "\nLe scelte valide hanno il contorno rosa."
		if TestiTavolo.senza_pagamento_automatico(stato.pulsanti):
			testo += "\n" + TestiTavolo.avviso_senza_mana(etichette["ok"], etichette["annulla"])
		var condizione := storia._condizione_pagamento()
		if condizione != "":
			titolo = "Adesso non farà nulla"
			testo = TestiTavolo.avviso_condizione(condizione, etichette["annulla"])
			lampeggia = true
	elif not stato.e_finita():
		titolo = "Attendi"
		testo = "Tocca all'avversario…" if not _a_piu else "Sta giocando %s…" % _chi_agisce()
	if titolo == "" and testo == "":
		return
	var combattimento := titolo in ["Attacco", "Blocco", "Pronte a bloccare"] or _attacco_contro_di_me_aperto()
	_richiesta_3d(titolo, testo, lampeggia, combattimento)
	if not stato.tocca_a_me():
		return
	var ok: Dictionary = stato.pulsanti.get("ok", {})
	var annulla: Dictionary = stato.pulsanti.get("annulla", {})
	var evidenziato := String(stato.pulsanti.get("evidenziato", "ok"))
	if storia._condizione_pagamento() != "":
		evidenziato = "annulla"  # giallo su «Lascia stare»: pagando non succederebbe nulla
	_pulsanti_3d(etichette, ok, annulla, evidenziato)


## Tavolo 3D, come il riquadro del combattimento del mockup: un pannello scuro sopra il pannello della fase, alto
## quanto il suo testo, con il titolo in Alegreya e il testo centrati. Bordo d'ottone; arancione con la luce
## durante il combattimento; rosa chiaro quando lampeggia (un avviso).
func _richiesta_3d(titolo: String, testo: String, lampeggia: bool, combattimento: bool) -> void:
	var largo := RICHIESTA_3D.size.x
	# Nel combattimento, come il riquadro del mockup: chi attacca chi, con quante creature, e quanti danni
	if combattimento:
		var riassunto := _riassunto_combattimento_3d()
		if not riassunto.is_empty():
			if Stile.TITOLO.get_string_size(riassunto[0], HORIZONTAL_ALIGNMENT_LEFT, -1, Stile.TAVOLO_NOME).x <= largo - 32.0:
				titolo = riassunto[0]
			testo = riassunto[1] + ("\n" + testo if testo != "" else "")
	_pezzo("richiesta", [titolo, testo, lampeggia, combattimento],
			_rifai_richiesta_3d.bind(titolo, testo, lampeggia, combattimento, largo))


func _rifai_richiesta_3d(titolo: String, testo: String, lampeggia: bool, combattimento: bool, largo: float) -> void:
	var alto_testo := 0.0
	if testo != "":
		alto_testo = Stile.CARATTERE.get_multiline_string_size(testo, HORIZONTAL_ALIGNMENT_CENTER, largo - 32.0,
				Stile.TESTO_S).y
	var alto_titolo := Stile.TITOLO.get_height(Stile.TAVOLO_NOME)
	var alto := 10.0 + alto_titolo + (3.0 + alto_testo if testo != "" else 0.0) + 10.0
	var r := Rect2(RICHIESTA_3D.position.x, RICHIESTA_3D.end.y - alto, largo, alto)
	var bordo := Stile.OTTONE_SCURO
	var colore_titolo := Stile.OTTONE_CHIARO
	if lampeggia:
		bordo = Stile.TAVOLO_DANNO
		colore_titolo = Stile.TAVOLO_DANNO
	elif combattimento:
		bordo = Stile.COMBATTIMENTO
		colore_titolo = Stile.COMBATTIMENTO_TITOLO
	var fondo := Piano3D.pannello_scuro(r, bordo)
	fondo.name = "richiesta_3d"
	if combattimento and not lampeggia:
		var st := fondo.get_theme_stylebox("panel") as StyleBoxFlat
		st.shadow_color = Color(Stile.COMBATTIMENTO, 0.35)
		st.shadow_size = 22
		st.shadow_offset = Vector2.ZERO
	_livello.add_child(fondo)
	_fisso(fondo)
	var t := _testo(titolo, Stile.TAVOLO_NOME, colore_titolo)
	t.add_theme_font_override("font", Stile.TITOLO)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.position = Vector2(16, 10)
	t.size = Vector2(largo - 32.0, alto_titolo)
	fondo.add_child(t)
	if testo != "":
		var righe := _testo(testo, Stile.TESTO_S, Stile.TAVOLO_TESTO_RIGA)
		righe.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		righe.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		righe.position = Vector2(16, 10.0 + alto_titolo + 3.0)
		righe.size = Vector2(largo - 32.0, alto_testo)
		fondo.add_child(righe)


## I due pulsanti del tavolo 3D (mockup): il principale grande, arancione e tondo, dice l'azione vera («Attacca»,
## «Vai ai blocchi», «Fine turno»…); con la pila dice «Risolvi» e sotto, in piccolo, la carta in cima. Il secondo, scuro con la
## scritta d'ottone. Il giallo di Forge («evidenziato») resta: il pulsante evidenziato è quello arancione.
func _pulsanti_3d(etichette: Dictionary, ok: Dictionary, annulla: Dictionary, evidenziato: String) -> void:
	_pezzo("pulsanti", [etichette.hash(), ok.hash(), annulla.hash(), evidenziato, TestiTavolo._parola(stato.stato_carta(_cima_pila()).get("Name"))],
			_rifai_pulsanti_3d.bind(etichette, ok, annulla, evidenziato))


func _rifai_pulsanti_3d(etichette: Dictionary, ok: Dictionary, annulla: Dictionary, evidenziato: String) -> void:
	# Il posto non cambia mai: il grande in basso a destra è sempre quello che manda
	# avanti (OK di Forge), il piccolo sotto è sempre «Annulla». Arancione è solo il pulsante che Forge evidenzia:
	# quando l'evidenziato è «Annulla» il grande resta scuro e il piccolo prende il bordo arancione.
	for chiave in ["ok", "annulla"]:
		var dati: Dictionary = ok if chiave == "ok" else annulla
		if TestiTavolo._parola(dati.get("testo")) == "" or String(etichette[chiave]) == "":
			continue
		var grande: bool = chiave == "ok"
		var testo: String = etichette[chiave]
		var sotto := ""
		if grande and testo == "Risolvi":
			sotto = TestiTavolo._parola(stato.stato_carta(_cima_pila()).get("Name"))
		var r := PASSA_3D if grande else PASSA_3D_SECONDO
		var acceso: bool = chiave == evidenziato
		if grande:
			# Mockup: un filo scuro di 3 punti attorno al pulsante e, quando è quello da premere, la luce arancione
			var alone := Piano3D.pannello_scuro(r.grow(3.0), Color.TRANSPARENT, 1.0, int(r.size.y / 2.0) + 3, false)
			var st_alone := alone.get_theme_stylebox("panel") as StyleBoxFlat
			st_alone.bg_color = Stile.TAVOLO_INCHIOSTRO
			if acceso and bool(dati.get("attivo", false)):
				st_alone.shadow_color = Color(Stile.PASSA_LUCE, 0.55)
				st_alone.shadow_size = 24
			_livello.add_child(alone)
		var b := _pulsante(testo, r.position, r.size, Stile.TAVOLO_PASSA if grande else Stile.TESTO_S,
				bool(dati.get("attivo", false)), false, _premi.bind(chiave))
		_stile_pulsante_3d(b, grande, acceso)
		if grande and sotto != "":
			b.text = ""
			var titolo := _testo(testo, Stile.TAVOLO_PASSA, Stile.PASSA_TESTO if acceso else Stile.TAVOLO_TESTO_FORTE)
			titolo.add_theme_font_override("font", Stile.TITOLO_NERO)
			titolo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			titolo.position = Vector2(0, 3)
			titolo.size = Vector2(r.size.x, 32)
			b.add_child(titolo)
			var riga := _testo(sotto, Stile.TESTO_S, Stile.PASSA_SOTTO if acceso else Stile.TAVOLO_TESTO_TENUE)
			riga.add_theme_font_override("font", Stile.SANS_MEDIO)
			riga.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			riga.clip_text = true
			riga.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			riga.position = Vector2(14, 36)
			riga.size = Vector2(r.size.x - 28, 18)
			b.add_child(riga)


const PASSA_3D := Rect2(1166, 780, 254, 62)
const PASSA_3D_SECONDO := Rect2(1166, 850, 254, 34)


## La carta in cima alla pila (-1 se la pila è vuota).
func _cima_pila() -> int:
	var pila := stato.pila()
	return TestiTavolo._numero(pila[0].get("SourceCard"), -1) if not pila.is_empty() else -1


## «grande»: il pulsante principale in basso a destra; «acceso»: quello che Forge evidenzia (arancione).
func _stile_pulsante_3d(b: Button, grande: bool, acceso := true) -> void:
	# Misure e colori del mockup: il grande arancione tondo con il bordo chiaro, il secondo scuro con il filo
	# d'ottone spento e la scritta d'ottone chiaro
	var st := StyleBoxFlat.new()
	var testo := Stile.OTTONE_CHIARO
	var sopra_colore := Color.TRANSPARENT
	if grande and acceso:
		st.bg_color = Stile.PASSA
		st.border_color = Stile.PASSA_BORDO
		st.set_border_width_all(2)
		testo = Stile.PASSA_TESTO
		sopra_colore = Stile.PASSA_SOPRA
	elif grande:
		st.bg_color = Color(Stile.TAVOLO_INCHIOSTRO, 0.9)
		st.border_color = Stile.OTTONE
		st.set_border_width_all(2)
		testo = Stile.TAVOLO_TESTO_FORTE
	else:
		st.bg_color = Color(Stile.TAVOLO_INCHIOSTRO, 0.85)
		st.border_color = Stile.PASSA_BORDO if acceso else Stile.OTTONE_SPENTO
		st.set_border_width_all(2 if acceso else 1)
		if acceso:
			st.shadow_color = Color(Stile.PASSA_LUCE, 0.45)
			st.shadow_size = 10
			testo = Stile.PASSA_SOTTO
	st.set_corner_radius_all(int(b.size.y / 2.0))
	st.content_margin_left = 10
	st.content_margin_right = 10
	for nome in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(nome, testo)
	b.add_theme_font_override("font", Stile.TITOLO_NERO if grande else Stile.CARATTERE)
	var sopra := st.duplicate() as StyleBoxFlat
	sopra.bg_color = sopra_colore if sopra_colore.a > 0.0 else st.bg_color.lightened(0.12)
	var spento := st.duplicate() as StyleBoxFlat
	spento.bg_color = st.bg_color.darkened(0.35)
	spento.shadow_size = 0
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", sopra)
	b.add_theme_stylebox_override("pressed", sopra)
	b.add_theme_stylebox_override("disabled", spento)
	b.add_theme_color_override("font_disabled_color", Color(Stile.TAVOLO_TESTO_TENUE, 0.6))


func _pulsante(testo: String, dove: Vector2, misura: Vector2, taglia: int, attivo: bool, principale: bool, azione: Callable) -> Button:
	var b := Button.new()
	b.text = testo
	b.position = dove
	b.size = misura
	b.disabled = not attivo
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", taglia)
	finestre._stile_finestra_3d(b, principale)
	b.pressed.connect(azione)
	_livello.add_child(b)
	return b


# ---------------------------------------------------------------- finestre del tavolo 3D (Issue #114, blocco 5a)

## Il colore del posto di un giocatore sul tavolo 3D (tu verde, gli avversari blu, crema, rosso).
func _colore_giocatore(id: int) -> Color:
	return _colori_posti.get(id, Stile.GIOCATORE_TU)


# ---------------------------------------------------------------- cronistoria e riquadri (15/12/2026)

## Mana nella riserva, accanto al ritratto: un clic lo usa per pagare.
func _riserva_mana(id: int) -> void:
	var riserva := stato.riserva_mana(id)
	for colore in riserva:
		var posto := Vector2(24.0 + riserva.keys().find(colore) * 66.0, 740.0)
		var b := _pulsante("     ×%d" % riserva[colore], posto, Vector2(60, 26), 12,
				stato.tocca_a_me(), false, _comando.bind({"azione": "mana", "colore": colore}))
		b.tooltip_text = "Usa questo mana %s dalla riserva" % Mana.NOMI.get(colore, colore)
		# Il simbolo nostro al posto della lettera (Fase 7, Issue #26)
		var icona := Mana.icone("{%s}" % colore, 18.0)
		icona.position = Vector2(8, 4)
		b.add_child(icona)


## La tua carta che sta passando sulla pila: Forge l'ha già tolta dalla mano ma la mette nella pila solo a
## lancio finito (scelte di modalità, X, costi aggiuntivi). -1 se non c'è.
func _carta_in_lancio() -> int:
	var sulla_pila := {}
	for o in stato.pila():
		sulla_pila[TestiTavolo._numero(o.get("SourceCard"), -1)] = true
	for c in _in_transito(stato.giocatori()):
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


## Hai in campo almeno una creatura che può attaccare in questo turno.
func _posso_attaccare() -> bool:
	for id in stato.zona(stato.io(), "Battlefield"):
		var c := stato.carta(int(id))
		if CartaVista.ha_forza(stato.stato_carta(int(id))) and c.get("Tapped") != true \
				and (c.get("Sickness") != true or Cronistoria.ha_rapidita(stato.stato_carta(int(id)))):
			return true
	return false


## In combattimento ci sono attaccanti, tuoi o di un avversario.
func _qualcuno_attacca() -> bool:
	for g in stato.giocatori():
		for id in stato.zona(g, "Battlefield"):
			if stato.carta(int(id)).get("Attacking") == true:
				return true
	return false


## Le scritte dei due pulsanti in questo momento (etichette_pulsanti con lo stato della partita).
func _etichette() -> Dictionary:
	var priorita := TestiTavolo._parola(stato.prompt.get("testo")).begins_with("Priorità:")
	var fase := TestiTavolo._parola(stato.partita().get("Phase"))
	var c := {
		"pagamento": stato.prompt.get("pagamento", {}),
		"annullare": TestiTavolo._parola(stato.prompt.get("annullare")),
		"testo": TestiTavolo._parola(stato.prompt.get("testo")),
		"priorita": priorita,
		"prossimo": TestiTavolo.prossimo_passo(fase, TestiTavolo._numero(stato.partita().get("PlayerTurn"), -1) == stato.io(),
				_posso_attaccare(), _qualcuno_attacca()),
		"pila": stato.pila().size(),
		"attacco_contro": _attacco_contro_di_me_aperto(),
		"attacco": _in_dichiarazione_attacchi(),
		"miei_attaccanti": _miei_attaccanti().size(),
		"blocchi": _in_dichiarazione_blocchi() and not priorita,
		"miei_bloccanti": _miei_bloccanti().size(),
	}
	return TestiTavolo.etichette_pulsanti(TestiTavolo._parola(stato.pulsanti.get("ok", {}).get("testo")),
			TestiTavolo._parola(stato.pulsanti.get("annulla", {}).get("testo")), c)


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
		if k != id and _disegnata(int(k)):
			ostacoli.append(_rettangolo(int(k)))
			pesi.append(1.0)
	for k in _righe_pila_dove:
		ostacoli.append(_righe_pila_dove[k])
		pesi.append(1.0)
	var vicino := _centro_carta(id) if _dove.has(id) else POSTO_DETTAGLIO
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
		var r := _rettangolo(id)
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
			if _disegnata(c):
				ostacoli.append(_rettangolo(c))
			elif _righe_pila_dove.has(c):
				ostacoli.append(_righe_pila_dove[c])
	if _dove.has(id):
		ostacoli.append(_rettangolo(id))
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
