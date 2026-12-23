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

var stato := StatoPartita.new()
var _connessione: Connessione
var _livello: Control
var _dettaglio: Control
var _stato_rete: Label
var _da_ridisegnare := true
var _attesa_ridisegno := 0.0
var _prova := false
var _tempo_prova := 0.0
## Ridisegni fra un confronto e l'altro (_prova_riuso): a due spesso, a più giocatori meno, perché lì ridisegni ce ne sono migliaia
const RIUSO_OGNI := 3
const RIUSO_OGNI_A_PIU := 10
var _riuso_attesa := RIUSO_OGNI
var _riuso_provati := 0
var _riuso_errore := ""
## Con --foto=cartella salva due immagini del tavolo (a metà e a fine partita), per la revisione grafica
var _cartella_foto := ""
## Equipaggiamenti e aure: ospite → carte attaccate, e il contrario (ricalcolati a ogni ridisegno)
var _attaccate := {}
var _ospite := {}
var _attaccate_disegnate := 0
var _precarica_ricevute := -1
var _precarica_percorsi := {}
var _mie_con_percorso := {}  # percorso Scryfall di una mia carta vista → era fra quelle preparate
var _pedine_viste := {}  # id pedina → ha l'illustrazione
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
var _mazzo_prova := ""
## Dopo «Abbandona»: a fine partita si torna subito al menu
var _torna_al_menu := false
var _pulsante_menu: Button  # tavolo 3D: apre il menu di pausa con le regolazioni
var _pausa: MenuPausa = null  # menu di pausa aperto con Esc durante la partita (17/12/2026)
var _pause_viste := 0  # prova: menu di pausa aperti
var _prova_mazzi := ""
var _menu_visto := false
var _errori_menu: Array = []
var _foto_meta_fatta := false
## Per ogni carta mostrata come mucchio, quante carte uguali rappresenta
var _quante: Dictionary = {}

# --- Fase 4: interazione
const ROSSO := Stile.ROSSO
## Scelte in corso nel riquadro della richiesta aperta (indici), e danni per la divisione del danno
var _richiesta_corrente := -1
## Finestre di scelta (Fase 5): testo cercato fra le carte, la griglia, se la ricerca ha il cursore,
## e la forma dell'ultima finestra disegnata (per la prova)
var _filtro_richiesta := ""
var _griglia_richiesta: GridContainer
var _cerca_attiva := false
var _forma_vista := ""
## Mano iniziale (Fase 5): carte grandi al centro prima del primo turno; contatori per la prova
const MANO_GRANDE := Vector2(120, 168)
## Finestra di inizio partita (moneta, chi inizia, mano iniziale): larghezza minima e centro verticale.
## Il centro è quello della vecchia finestra fissa 1140×520 in (150, 170).
const FINESTRA_INIZIO_MIN := 560.0
const CENTRO_INIZIO_Y := 430.0
## Dove è stata disegnata l'ultima finestra di inizio partita (per le prove)
var _finestra_inizio := Rect2()
const CARTE_DA_VEDERE_IN_FILA := 6  # carte rivelate: fino a 6 in una fila, nella finestra compatta
var _mano_iniziale_disegnata := 0
var _scelte_richiesta: Array = []
var _danni: Array = []
## Fase 6 (Issue #36): testo o numero scritto, numero oltre l'elenco di Forge («Altro…»)
var _testo_scritto := ""
var _scrivi_attivo := false
var _numero_libero := -1
var _conferma_scritta: Button
var _riga_mana: Label  # la riga «Paghi N mana…» di una scelta di X, aggiornata mentre scrivi il numero
## Fino a quando (ms) il testo della richiesta lampeggia in rosso dopo un'azione non valida
var _lampeggio_fino := 0
var _avviso_fino := 0
var _ultimo_avviso := ""
# Pilota automatico (solo con --prova e un giocatore da controllare)
var _pilota := PilotaAutomatico.new()
var _versione_vista := -1
var _quiete := 0.0
var _versione_agita := -1
# Cosa si è visto durante la partita, per i controlli di fine prova
var _visto := {"terra_mia": false, "creatura_mia": false, "attacco_mio": false, "blocco_mio": false}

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
## Prova: ridisegni durante un pagamento con la carta visibile nella pila (true) o sparita (false)
var _pagamenti := {true: 0, false: 0}
var _pagamento_sparito := ""  ## la prima carta sparita durante un pagamento, per il messaggio della prova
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
## Prova: scritte trovate sopra una carta o fuori dallo schermo (solo la prima di ogni tipo)
var _scritte_sbagliate: Dictionary = {}
var _ultima_freccia_ms := 0
var _rivelazioni: Array = []
var _ridisegna_alle := 0
var _foto_animazioni := {}
var _pila_vista_ms := {}
## Il giocatore disegnato in basso (io, o il primo giocatore da spettatore)
var _basso := -1
## Fase 6: tavolo a più giocatori (mockup «Commander a 4: tavolo e chi attacca chi»)
const MEDIA := Vector2(64, 90)  # carte degli avversari quando sono più di uno
var _a_piu := false
var _giocatori_attesi := 2
var _difensori_miei: Dictionary = {}  # prova a più giocatori: giocatori attaccati dalle tue creature
var _anelli_di_attacco := 0  # prova: quante volte si è disegnato l'anello sugli avversari attaccabili
var _ultimi_attaccanti: Array = []  # le creature dell'ultimo attacco dichiarato: un clic su un altro avversario le sposta
var _finestre_carte_fuori := 0
var _segnalini_disegnati := 0  # prova: pillole dei segnalini disegnate sulle carte
var _pulsanti_giocatori_iniziali: Array = []  # prova: i pulsanti «chi inizia» disegnati nella finestra iniziale
var _in_finestra: Dictionary = {}  # carte disegnate nella finestra delle carte fuori dal tavolo, sopra a tutto
var _turni_visti: Dictionary = {}  # turno di Forge → giocatore di turno, per contare i giri  # prova: ridisegni con la finestra delle carte da scegliere fuori dal tavolo
## Fila aperta con un clic su cimitero o esilio (Fase 7): {"id": giocatore, "zona": "Graveyard"|"Exile"}.
var _fila_aperta := {}
var _fila_provata := false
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
var _due_clic_riusciti: Dictionary = {}  # prova: creature del pilota arrivate in attacco con i due clic
var _spostamenti_riusciti: Dictionary = {}  # prova: creature spostate con un clic su un altro avversario
var illustrazioni: Illustrazioni
var _suoni: Suoni
## Passaggio automatico della priorità (scelta del responsabile, 08/12/2026): con «Automatica»
## Forge passa da solo quando non hai niente da giocare; con «Completa» ti fermi a ogni priorità.
const FILE_IMPOSTAZIONI := "user://impostazioni.cfg"
static var priorita_automatica := true
var _priorita_inviata := false
## Prova: fermate di Forge su una priorità con qualcosa da giocare (utili) e senza (inutili)
var _fermate := {"utili": 0, "inutili": 0}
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
## Prova: ridisegni con una scelta sul tavolo, e carte con il segno sbagliato (contorno o velo)
var _scelte_tavolo_disegnate := 0
var _segni_sbagliati := {}
var _tap_prima := {}
## Cronistoria e riquadri «ti ha preso di mira» (prova del 15/12/2026, mockup approvato dal responsabile)
var _cronistoria := Cronistoria.new()
var _avvisi_condizione_disegnati := 0  # per le prove: quante volte è comparso l'avviso al centro
## Livello sopra il tavolo che non si ridisegna: la cronistoria grande (si scorre, non deve ripartire da capo)
var _sopra: Control
var _cronistoria_grande: Control = null
var _righe_grandi: VBoxContainer
var _scorri_grande: ScrollContainer
var _voci_grandi := 0
var _giro_grande := -1
## Prova: riquadri disegnati, cronistoria grande aperta, avvisi del combattimento saltato disegnati
var _riquadri_disegnati := 0
var _riquadro_area := Rect2()
var _riquadri_chiusi_dal_pilota := 0  # dove è disegnato il riquadro «ti ha preso di mira», vuoto se non c'è
var _cronistoria_aperta_vista := false
var _avvisi_combattimento_disegnati := 0
## Tavolo 3D (Issue #114): il piano inclinato con riquadri e carte, sotto l'interfaccia.
## «_sul_piano»: in questo momento si disegna sul piano (_livello è la radice del piano).
var _piano: Piano3D
## I pezzi del tavolo che restano da un ridisegno all'altro (riuso.gd)
var _riuso := Riuso.new()
## I tempi veri di questa partita, per il registro (tempi.gd)
var _tempi := Tempi.new()
var _livello_schermo: Control
var _sul_piano := false
var _prospettiva_provata := false
var _visto_3d := false  # la prova ha visto il tavolo 3D almeno una volta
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
			_giocatori_attesi = clampi(int(a.trim_prefix("--prova-giocatori=")), 2, 4)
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


## Protezione generale della prova (Issue #66): se il pilota risponde troppe volte di fila alla stessa domanda
## di Forge (stesso turno, stessa fase, stesso testo), è in un ciclo che Forge rifiuta. La prova si ferma
## subito, con la domanda e le ultime azioni, invece di aspettare i 15 minuti senza dire perché.
const PILOTA_MAX_RIPETIZIONI := 250
var _pilota_chiave := ""
var _pilota_ripetizioni := 0
var _pilota_ultime: Array = []


func _pilota_in_ciclo(azione: Dictionary) -> bool:
	if azione.is_empty():
		return false
	var chiave := "%s|%s|%s" % [str(stato.partita().get("Turn")), str(stato.partita().get("Phase")),
		_parola(stato.prompt.get("testo"))]
	if chiave != _pilota_chiave:
		_pilota_chiave = chiave
		_pilota_ripetizioni = 0
		_pilota_ultime.clear()
	_pilota_ripetizioni += 1
	_pilota_ultime.append(String(azione.get("azione", "-")))
	if _pilota_ultime.size() > 12:
		_pilota_ultime.pop_front()
	if _pilota_ripetizioni < PILOTA_MAX_RIPETIZIONI:
		return false
	print("PROVA CLIENT FALLITA: il pilota ha risposto %d volte di fila alla stessa domanda di Forge senza andare avanti (turno, fase, testo: %s; ultime azioni %s; azioni del pilota %s; richiesta %s)" % [
		_pilota_ripetizioni, chiave, str(_pilota_ultime), str(_pilota.conteggi), str(stato.richiesta).left(300)])
	get_tree().quit(2)
	return true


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
		_tempo_prova += delta
		if _tempo_prova > 900.0:
			# Dove si è fermata: turno, messaggi e azioni del pilota, e cosa chiedeva Forge in quel momento
			var dove := "turno %d, messaggi %d, finita %s" % [_numero(stato.partita().get("Turn")),
				stato.messaggi_ricevuti, str(stato.e_finita())]
			if stato.io() >= 0:
				dove += ", azioni del pilota %s, azioni non valide %d" % [str(_pilota.conteggi), stato.azioni_non_valide]
			dove += ", prompt %s, pulsanti %s, richiesta %s" % [str(stato.prompt).left(200),
				str(stato.pulsanti).left(200), str(stato.richiesta).left(300)]
			print("PROVA CLIENT FALLITA: la partita non è finita entro 15 minuti (" + dove + ")")
			get_tree().quit(2)
	if _prova and stato.io() >= 0 and not stato.e_finita():
		_guida_pilota(delta)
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
			_prova_riuso()
		_manda_controllo()
	_manda_errori()
	_tempi.fotogramma(stato.giocatori().size() >= 2 and not stato.e_finita(), _piano.sveglio())
	if _tempi.da_mandare():
		_manda_tempi()


## Prova del client: ogni tanto il tavolo con i pezzi riusati (riuso.gd) si confronta con lo stesso tavolo rifatto da capo.
## Devono essere uguali nodo per nodo: se un pezzo non si è aggiornato, la prova fallisce e dice quale.
func _prova_riuso() -> void:
	_riuso_attesa -= 1
	if _riuso_attesa > 0 or not _in_volo.is_empty() or not get_tree().get_processed_tweens().is_empty():
		return  # a metà di un'animazione le due misure non cadono nello stesso istante
	# Lo stesso per quello che si accende per un attimo: la vita rossa dopo un danno, la richiesta che lampeggia, gli avvisi
	var ora := Time.get_ticks_msec()
	if _lampeggio_fino > 0 or _avviso_fino > 0 or _scossa_fino.values().any(func(fino: int) -> bool: return ora < fino):
		return
	# E per l'avviso del combattimento saltato, se sta per scadere: può sparire fra i due disegni messi a confronto
	# (23/12/2026, una partita su dieci: «riusato con 128 nodi, rifatto con 126»)
	var resta := DURATA_AVVISO_COMBATTIMENTO_MS - _eta_avviso_combattimento()
	if resta >= 0 and resta < 2000:
		return
	_riuso_attesa = RIUSO_OGNI_A_PIU if _a_piu else RIUSO_OGNI
	# Qualcosa si decide a fine ridisegno e si vede dal successivo (l'alone delle carte prese di mira): prima ci si mette alla pari
	_ridisegna()
	var livelli: Array = [_piano.radice, _livello_schermo]
	var riusato := livelli.map(func(l: Node) -> PackedStringArray: return Riuso.impronta(l))
	_riuso.svuota()
	_ridisegna()
	_riuso_provati += 1
	for k in livelli.size():
		var rifatto := Riuso.impronta(livelli[k])
		if _riuso_errore == "" and riusato[k] != rifatto:
			_riuso_errore = Riuso.differenza(riusato[k], rifatto)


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
		_chiudi_cronistoria()
	# Prova del 08/12/2026: l'elenco iniziale delle carte che l'IA gioca male non deve più arrivare
	if _prova and String(m.get("tipo", "")) == "richiesta":
		var d: Dictionary = m.get("dati", {})
		if (_parola(d.get("testo")) + " " + _parola(d.get("titolo"))).contains("giocare bene queste carte"):
			_errori_menu.append("arrivato l'elenco delle carte che l'IA non sa giocare: «%s»" % _parola(d.get("titolo")))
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
			_nuova_partita.avvisa(_parola(m.get("dati", {}).get("testo")))
	if _menu != null:
		if stato.giocatori().size() >= 2:
			_menu.queue_free()
			_menu = null
		elif String(m.get("tipo", "")) == "messaggio":
			_menu.avvisa(_parola(m.get("dati", {}).get("testo")))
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
			_ultimo_avviso = _parola(d.get("testo"))
			_avviso_fino = Time.get_ticks_msec() + 5000
		"delta":
			if _prova:
				_osserva()
		"tocca":
			# Forge è fermo ad aspettarti: il ponte confronta quello che il tavolo mostra con lo stato di Forge
			if not stato.miei.is_empty():
				_controllo_dopo = stato.ultimo_numero()
			# Forge si ferma ad aspettare il giocatore: con una priorità, conta se aveva qualcosa da giocare.
			# Si guarda il messaggio di Forge, non l'azione del pilota, che può partire da uno stato vecchio.
			if _prova and String(stato.prompt.get("testo", "")).begins_with("Priorità:"):
				_fermate["utili" if not stato.selezione.get("agibili", []).is_empty() else "inutili"] += 1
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
			await _scatta("tavolo-fine-partita.png")
		if _prova:
			await _concludi_prova()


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
		_cronistoria.attacco_chiesto_al_turno = _numero(stato.partita().get("Turn"))
	_posti_mucchi.clear()
	var iniziale := _in_mano_iniziale()
	# Le carte in lancio (tolte dalla mano ma non ancora risolte, anche mentre paghi il mana)
	# si vedono nella pila, non spariscono.
	var transito := _in_transito(giocatori)
	_controlla_pagamento(giocatori, transito)
	_in_combattimento.clear()
	for gruppo in _combattimento():
		for c in _ids(gruppo.get("attaccanti")) + _ids(gruppo.get("bloccanti")) + _ids(gruppo.get("bloccantiPrevisti")):
			_in_combattimento[c] = true
	_tavolo_3d(giocatori, io, transito, iniziale)

	# Carte da scegliere che non stanno sul tavolo (grimorio, cimitero, esilio): per esempio le quattro
	# carte di Nascondere. Prova del 09/12/2026: senza questa finestra la partita restava ferma.
	_finestra_carte_fuori()
	_frecce()
	_movimenti_di_zona(giocatori, transito)

	# Fase 4: cosa chiede il motore, vicino alla mano (mockup: in basso a destra)
	if iniziale:
		_mano_iniziale(io)
	elif not stato.miei.is_empty():
		_pannello_azioni()
		_riserva_mana(io)
	if not iniziale:
		_ultime_azioni()
		_avviso_combattimento()
	_avviso()
	_disegna_fila()
	if stato.richiesta.is_empty() and not iniziale:
		_carta_della_scelta_sul_tavolo()
	if not iniziale and not stato.e_finita():
		_riquadro_bersaglio()
		_avviso_condizione_al_centro()
	if not stato.richiesta.is_empty() and not stato.e_finita():
		_finestra_richiesta()
	_aggiorna_cronistoria_grande()

	if _prova:
		_controlla_scritte()
		_controlla_segni_scelta()
		if not _fila_provata and not stato.miei.is_empty() and stato.zona(io, "Graveyard").size() >= 2 and stato.richiesta.is_empty():
			_fila_provata = true
			_prova_fila(io)
	if stato.e_finita():
		_annuncia_fine()
	elif _cartella_foto != "" and not _foto_meta_fatta and _numero(stato.partita().get("Turn")) >= 6 \
			and not stato.zona(avversario, "Battlefield").is_empty() \
			and (stato.miei.is_empty() or (stato.tocca_a_me() and not stato.zona(io, "Battlefield").is_empty())):
		_foto_meta_fatta = true
		_scatta("tavolo-meta-partita.png")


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
const AVVISO_ALTO_MAX := 66.0  ## tre righe
const FILA_ATTACCANTI_3D := Rect2(530, 270, 380, 224)
## (la richiesta di Forge: larga come il riquadro del combattimento del mockup, finisce sopra la fase e cresce in su)
const RICHIESTA_3D := Rect2(1064, 600, 349, 130)
const ULTIME_3D := Rect2(16, 632, 300, 102)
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
		_visto_3d = true
		if not _prospettiva_provata:
			_prospettiva_provata = true
			_prova_prospettiva()
		if not _mouse_3d_riuscito and not _mouse_3d_in_corso and Time.get_ticks_msec() >= _mouse_3d_prossimo_ms:
			_mouse_3d_in_corso = true
			_prova_mouse_3d.call_deferred()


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
		var chi := _parola(stato.stato_carta(int(comandanti[0])).get("Name"), "Comandante").get_slice(",", 0)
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
	var di_turno := _numero(stato.partita().get("PlayerTurn"), -1) == id and not stato.eliminato(id)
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
	var nome_testo := "Tu" if sono_io else _parola(stato.giocatore(id).get("Name"), "Giocatore %d" % id)
	var righe: Array = []
	if fuori:
		righe.append(["Hai perso" if sono_io else "Eliminato", Stile.TAVOLO_TESTO_TENUE])
	else:
		var comandanti := stato.comandanti(id)
		if not comandanti.is_empty():
			var c0 := int(comandanti[0])
			var nome_c := _parola(stato.stato_carta(c0).get("Name"), "Comandante").get_slice(",", 0)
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
	var di_turno := _numero(stato.partita().get("PlayerTurn"), -1) == id and not fuori
	var comandanti_tutti := stato.comandanti(id)
	var arte: Texture2D = null
	if not comandanti_tutti.is_empty() and CartaVista.illustrazioni != null:
		arte = CartaVista.illustrazioni.trama(_parola(stato.stato_carta(int(comandanti_tutti[0])).get("Scryfall")))
	var vita_ora := _numero(stato.giocatore(id).get("Life"))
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
		var sigla := _testo(sigla_giocatore(nome_testo, sono_io),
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
			chi = _parola(stato.stato_carta(int(suoi[0])).get("Name"), chi).get_slice(",", 0)
		parti.append(("%d danni da comandante (%s)" if parti.is_empty() else "%d (%s)") % [int(per[colpevole]), chi])
	return ", ".join(parti)


## Le lettere nell'anello quando l'illustrazione del comandante non c'è: «Tu», un nome corto per intero
## («IA 1»), altrimenti le iniziali delle prime due parole.
static func sigla_giocatore(nome: String, sono_io: bool) -> String:
	if sono_io:
		return "Tu"
	if nome.length() <= 4:
		return nome
	var parole := nome.split(" ", false)
	var sigla := ""
	for p in parole.slice(0, 2):
		sigla += p.substr(0, 1).to_upper()
	return sigla


## Prova (una volta per partita sul tavolo 3D): la telecamera di Godot disegna i punti del piano dove li mette il
## calcolo a mano, e un punto dello schermo torna al punto del piano da cui viene. Se non fosse così, i clic
## finirebbero su carte diverse da quelle che si vedono.
func _prova_prospettiva() -> void:
	for p in [Vector2.ZERO, Piano3D.MISURA, Vector2(Piano3D.MISURA.x, 0), RIQUADRO_3D_SU.get_center(), RIQUADRO_3D_MIO.position]:
		var mano := Piano3D.sullo_schermo(p)
		var godot := _piano.sullo_schermo_secondo_godot(p)
		var ritorno := Piano3D.sul_piano(mano)
		if mano.distance_to(godot) > 0.5 or ritorno.distance_to(p) > 0.5:
			_scritte_sbagliate["prospettiva"] = "tavolo 3D: il punto %s del piano è a %s per il calcolo e a %s per la telecamera (ritorno %s)" % [
					str(p), str(mano), str(godot), str(ritorno)]
			return
	print("[client] tavolo 3D: prospettiva della telecamera uguale al calcolo dei clic")
	var sfocato := _piano.controlla_nitidezza()
	if sfocato != "":
		_scritte_sbagliate["nitidezza"] = "tavolo 3D sfocato: " + sfocato
		return
	print("[client] tavolo 3D: lettere del piano disegnate alla taglia vera, dalla finestra piccola all'8K")


## Prova del mouse vero sul tavolo 3D: un movimento del mouse sullo schermo, dove si vede una carta del piano, deve
## aprire l'ingrandimento proprio di quella carta (il mouse passa davvero dalla prospettiva). Si provano fino a sei
## carte: basta che una riesca, perché le altre possono stare sotto un pannello dritto sopra il tavolo (la pila, un
## ritratto, una finestra di Forge) che giustamente si prende il mouse. Se non riesce si riprova due secondi dopo;
## a fine partita è un errore se non è mai riuscita (_verifica_mouse_3d).
var _mouse_3d_riuscito := false
var _mouse_3d_in_corso := false
var _mouse_3d_prossimo_ms := 0
var _mouse_3d_tentativi := 0
var _mouse_3d_ultimo := ""


func _prova_mouse_3d() -> void:
	var provate: Array = []
	for v in _viste_zoom.duplicate():
		if provate.size() >= 6:
			break
		var c: Variant = v[0]
		if not is_instance_valid(c) or not _piano.contiene(c as Control) or not (c as Control).is_visible_in_tree():
			continue
		var id := int(v[1])
		var punto := _piano.centro_sullo_schermo(c as Control)
		provate.append("%d a %s" % [id, str(punto.round())])
		await _muovi_mouse_vero(punto)
		if _dettaglio_id == id and _carta_sotto_il_mouse(id):
			_mouse_3d_riuscito = true
			print("[client] tavolo 3D: il mouse sopra la carta %d del piano ne apre l'ingrandimento" % id)
			break
	await _muovi_mouse_vero(Vector2(-50, -50))
	if not provate.is_empty():
		_mouse_3d_tentativi += 1
		_mouse_3d_ultimo = ", ".join(provate)
	_mouse_3d_prossimo_ms = Time.get_ticks_msec() + 2000
	_mouse_3d_in_corso = false


func _verifica_mouse_3d() -> Array:
	if not _visto_3d or _mouse_3d_riuscito:
		return []
	return ["tavolo 3D: il mouse sopra le carte del piano non ne apre mai l'ingrandimento (%d tentativi, l'ultimo: %s)" % [
			_mouse_3d_tentativi, _mouse_3d_ultimo]]


func _muovi_mouse_vero(punto: Vector2) -> void:
	var mossa := InputEventMouseMotion.new()
	mossa.position = punto
	mossa.global_position = punto
	get_viewport().push_input(mossa, true)
	await get_tree().process_frame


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
		var vista := CartaVista.dorso(posto.size) if s.is_empty() else _faccia(s, posto.size)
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
	return _parola(stato.giocatore(id).get("Name"), "?")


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
		var segno := descrizione_effetto(stato.stato_carta(int(c)))
		if segno.get("tipo") == "radiazioni":
			var quanti := conta_segnalini(stato.giocatore(id).get("Counters"), "RAD")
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


const REGOLA_RADIAZIONI := "All'inizio della prima fase principale del suo turno, chi ha segnalini radiazione macina tante carte quanti sono i segnalini. Per ogni carta non terra macinata perde 1 punto vita e un segnalino radiazione."
const SPIEGAZIONE_RADIAZIONI := "Radiazioni. " + REGOLA_RADIAZIONI


## Quanti segnalini di un tipo ci sono: Forge li manda come elenco, un elemento per segnalino
## (["RAD", "RAD"]), oppure come dizionario tipo → quanti.
static func conta_segnalini(segnalini: Variant, tipo: String) -> int:
	if segnalini is Dictionary:
		return int((segnalini as Dictionary).get(tipo, 0))
	var n := 0
	if segnalini is Array:
		for x in segnalini:
			if tipo_segnalino(x) == tipo:
				n += 1
	return n


## Nome breve e spiegazione italiana di una carta della zona di comando che non è un comandante.
static func descrizione_effetto(s: Dictionary) -> Dictionary:
	var nome := _parola(s.get("Name"))
	if nome == "":
		return {}
	var testo := CartaVista.testo_regole(s)
	var pulito := RegEx.create_from_string(" \\(\\d+\\)").sub(nome, "", true)
	if nome == "Radiation":
		# Prova a 4 del 13/12/2026: l'effetto delle radiazioni (Fallout) non ha testo stampato
		return {"nome": "Radiazioni", "tipo": "radiazioni", "spiegazione": SPIEGAZIONE_RADIAZIONI}
	if nome == "The Monarch":
		return {"nome": "Monarca", "spiegazione": "Monarca: alla fine del suo turno pesca una carta. Se una creatura gli infligge danno da combattimento, il controllore di quella creatura diventa il Monarca."}
	if nome.contains("Initiative"):
		return {"nome": "Iniziativa", "spiegazione": "Iniziativa: avanza nel Sottosuolo quando la prende e all'inizio del suo mantenimento. Se una creatura gli infligge danno da combattimento, il controllore di quella creatura prende l'iniziativa."}
	if _parola(s.get("Type")).contains("Dungeon"):
		return {"nome": "Dungeon", "spiegazione": pulito + ("\n" + testo if testo != "" else "")}
	if nome.begins_with("Emblem") or _parola(s.get("Type")).contains("Emblem"):
		return {"nome": "Emblema", "spiegazione": pulito.trim_prefix("Emblem - ") + ("\n" + testo if testo != "" else "")}
	if pulito.ends_with("'s Effect"):
		return {"nome": "Effetto", "spiegazione": "Effetto di " + pulito.trim_suffix("'s Effect") + ("\n" + testo if testo != "" else "")}
	return {"nome": pulito, "spiegazione": testo if testo != "" else pulito}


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


## Prova (Fase 7): con almeno due carte nel tuo cimitero la fila si apre, mostra le carte e si richiude.
## Le carte si contano adesso, non all'inizio: nel frattempo il comandante può essere tornato nella zona di comando
## (partite automatiche del 23/12/2026: «1 carte disegnate su 1», e il tavolo aveva ragione).
func _prova_fila(io: int) -> void:
	_apri_fila(io, "Graveyard")
	await get_tree().create_timer(0.25).timeout
	_ridisegna()
	var viste := 0
	for f in _livello.get_children():
		if f is Panel and f.get_child_count() > 1 and f.get_child(0) is Label \
				and String((f.get_child(0) as Label).text).begins_with("Cimitero tuo"):
			viste = f.get_children().filter(func(n: Node) -> bool: return not n is Label).size()
	var attese := mini(stato.zona(io, "Graveyard").size(), MASSIME_IN_FILA)
	if viste != attese:
		_errori_menu.append("fila del cimitero: %d carte disegnate su %d" % [viste, attese])
	if _cartella_foto != "":
		await _scatta("cimitero-fila.png")
	_fila_aperta = {}
	_da_ridisegnare = true
	print("[client] fila del cimitero: %d carte" % viste)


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
	var di := "tuo" if id == _basso and not stato.miei.is_empty() else "di " + _parola(stato.giocatore(id).get("Name"), "?")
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
	return "|".join([_parola(s.get("Name")), str(_tappata(c)), str(s.get("Power")), str(s.get("Toughness")),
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
	var turno := _numero(p.get("Turn"))
	var di_turno := _numero(p.get("PlayerTurn"), -1)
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
	var di_turno := _numero(p.get("PlayerTurn"), -1)
	var r := FASE_3D
	var chi := "tocca a te" if di_turno == io and not stato.miei.is_empty() \
			else "turno di %s" % _parola(stato.giocatore(di_turno).get("Name"), "?")
	var fase := String(p.get("Phase", "")) if p.get("Phase") != null else ""
	var destra := String(FASI_3D.get(fase, FASI.get(fase, fase)))
	var sinistra := "Giro %d · %s" % [_giro(), chi]
	var largo_destra := Stile.CARATTERE.get_string_size(destra, HORIZONTAL_ALIGNMENT_LEFT, -1, Stile.TESTO_S).x
	var spazio := r.size.x - 24.0 - largo_destra - 10.0
	if Stile.TITOLO.get_string_size(sinistra, HORIZONTAL_ALIGNMENT_LEFT, -1, Stile.TESTO_M).x > spazio:
		sinistra = chi.capitalize() if chi == "tocca a te" else "Turno di %s" % _parola(stato.giocatore(di_turno).get("Name"), "?")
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
	_foto_pila(transito)


## I dati delle righe: prima le carte in lancio che Forge non ha ancora messo sulla pila, poi la pila.
func _righe_pila(transito: Array) -> Array:
	var oggetti := stato.pila()
	var magie := {}
	for o in oggetti:
		if o.get("Ability") != true:
			magie[_numero(o.get("SourceCard"), -1)] = true
	var righe: Array = []
	for c in transito:
		if not magie.has(c):
			righe.append({"carta": c, "chi": _numero(stato.carta(c).get("Controller"), -1),
				"testo": CartaVista._tipo_breve(stato.stato_carta(c).get("Type")), "tipo": "lancio", "magia": true})
	for id in _ids(stato.partita().get("Stack")):
		var o := stato.prendi("pila", id)
		var tipo := "magia"
		if o.get("Ability") == true:
			tipo = "innescata" if _numero(o.get("SourceTrigger"), -1) >= 0 else "attivata"
		righe.append({"carta": _numero(o.get("SourceCard"), -1), "chi": _numero(o.get("ActivatingPlayer"), -1),
			"testo": _cosa_fa(o), "tipo": tipo, "magia": tipo == "magia", "oggetto": id})
	return righe


## L'oggetto della pila è uno di quelli che Forge ti fa scegliere (contromagie, copie). Due abilità della stessa carta
## sono oggetti diversi: conta il numero dell'oggetto, non quello della carta.
func _sceglibile_in_pila(riga: Dictionary) -> bool:
	return stato.riferimento_in_selezione("bersagli", "pila", int(riga.get("oggetto", -1)))


## Cosa fa un oggetto della pila, senza le note tecniche di Forge tra parentesi quadre.
## Per una magia Forge ripete solo il nome: si mostra il tipo della carta. Poi i bersagli.
func _cosa_fa(o: Dictionary) -> String:
	var testo := _parola(o.get("Description")).strip_edges()
	var togli := RegEx.create_from_string("\\s*\\[[^\\]]*\\]\\s*$")
	testo = togli.sub(testo, "").strip_edges()
	var chiave := _parola(o.get("Key"))
	var nome_tradotto := chiave.substr(0, chiave.find(" (")) if chiave.find(" (") > 0 else ""
	if o.get("Ability") != true and (testo == "" or testo == nome_tradotto):
		testo = CartaVista._tipo_breve(stato.stato_carta(_numero(o.get("SourceCard"), -1)).get("Type"))
	var bersagli: Array = []
	for c in (o.get("TargetCards") if o.get("TargetCards") is Array else []):
		bersagli.append(_parola(stato.stato_carta(int(c)).get("Name"), "una carta coperta"))
	for g in (o.get("TargetPlayers") if o.get("TargetPlayers") is Array else []):
		bersagli.append("te" if int(g) == stato.io() else _parola(stato.giocatore(int(g)).get("Name"), "un giocatore"))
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
		var nome := _parola(stato.stato_carta(int(righe[0]["carta"])).get("Name"), "una carta")
		destra = ("Rispondi con %s" % nome) if chi == stato.io() and not stato.miei.is_empty() \
				else "%s risponde con %s" % [_parola(stato.giocatore(chi).get("Name"), "?"), nome]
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
	var aspetta := vera and stato.scelta_sul_tavolo() and c == _numero(stato.prompt.get("carta"), -1)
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
	var t_nome := _testo(_parola(stato.stato_carta(c).get("Name"), "Carta coperta") + tipo, Stile.TESTO_M,
			Stile.TAVOLO_TESTO_FORTE)
	t_nome.add_theme_font_override("font", Stile.CARATTERE_FORTE)
	t_nome.clip_text = true
	t_nome.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t_nome.position = Vector2(x, 20)
	t_nome.size = Vector2(w, 20)
	fondo.add_child(t_nome)
	var di_chi := "tua" if chi == stato.io() else "di " + _parola(stato.giocatore(chi).get("Name"), "?")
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
	var fondo_f := _fondo_finestra(Rect2())
	fondo_f.set_anchors_preset(Control.PRESET_FULL_RECT)
	riquadro.add_child(fondo_f)
	riquadro.position = Vector2(420, 380)
	riquadro.size = Vector2(600, 100)
	riquadro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_livello.add_child(riquadro)
	var t := _scrivi(testo, Vector2(0, 400), 48, _c_accento())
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
		_stile_finestra_3d(torna, true)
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


## Per la revisione grafica: una foto della tua carta ferma nella pila mentre paghi.
func _foto_pila(transito: Array) -> void:
	if _cartella_foto == "" or _foto_animazioni.has("pila-pagamento.png"):
		return
	var adesso := Time.get_ticks_msec()
	for c in transito:
		if _numero(stato.carta(c).get("Controller")) != _basso:
			continue
		if not _pila_vista_ms.has(c):
			_pila_vista_ms[c] = adesso
			_ridisegna_tra(550)
		elif adesso > int(_pila_vista_ms[c]) + 500:
			_foto_una("pila-pagamento.png")


func _foto_una(nome: String) -> void:
	if _cartella_foto != "" and not _foto_animazioni.has(nome):
		_foto_animazioni[nome] = true
		_scatta(nome)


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
			if solo_di >= 0 and _numero(stato.carta(bloccanti[k]).get("Controller"), -1) != solo_di:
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
	var fase := _parola(stato.partita().get("Phase"))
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
			totale += max(0, _numero(stato.stato_carta(a).get("Power")))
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
		if _numero(stato.carta(att[0]).get("Controller"), -1) == io:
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
				chi[_parola(stato.giocatore(did).get("Name"), "?") if String(d.get("rif", "")) == "giocatore"
						else _parola(stato.stato_carta(did).get("Name"), "?")] = true
		else:
			chi[_parola(stato.giocatore(_numero(stato.carta(att[0]).get("Controller"), -1)).get("Name"), "?")] = true
		for a in att:
			quante += 1
			if bloccato:
				bloccate += 1
			else:
				danni += maxi(0, _numero(stato.stato_carta(a).get("Power")))
	var creature := func(n: int) -> String: return "%d creatura" % n if n == 1 else "%d creature" % n
	var nomi := ", ".join(chi.keys())
	if not miei.is_empty():
		if bloccate > 0:
			return ["%s blocca %s" % [nomi, creature.call(bloccate)] if chi.size() == 1 else "Bloccate %s" % creature.call(bloccate),
					"%s: %s." % ["Ne passa 1" if quante - bloccate == 1 else "Ne passano %d" % (quante - bloccate), testo_danno(danni)] if quante > bloccate else "Nessuna passa."]
		return ["Attacchi %s con %s" % [nomi, creature.call(quante)] if chi.size() == 1 else "Attacchi con %s" % creature.call(quante),
				"%s se non blocca nessuno." % testo_danno(danni)]
	if bloccate > 0:
		return ["Blocchi %s" % creature.call(bloccate),
				"Ti arriva 1 danno." if danni == 1 else "Ti arrivano %d danni." % danni if quante > bloccate else "Le hai bloccate tutte."]
	return ["%s ti attacca con %s" % [nomi, creature.call(quante)] if chi.size() == 1 else "Ti attaccano %s" % creature.call(quante),
			"%s se non blocchi." % testo_danno(danni)]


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
			var chiave := "%d|%s" % [_numero(stato.carta(c).get("Controller"), -1), str(posti[indice[c]][2])]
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
	return stato.tocca_a_me() and stato.richiesta.is_empty() and _numero(stato.partita().get("Turn"), 0) == 0


func _mano_iniziale(io: int) -> void:
	var velo := ColorRect.new()
	velo.color = Color(Stile.OMBRA, 0.6)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_STOP
	_livello.add_child(velo)
	# Chi inizia la partita (a più di due giocatori, se vinci il lancio della moneta): Forge chiede di toccare
	# un ritratto, ma i ritratti stanno sotto questa finestra. Prova del 09/12/2026: partita bloccata all'avvio.
	# I giocatori diventano pulsanti dentro la finestra.
	var chi_inizia := _giocatori_da_scegliere()
	var parole := testo_inizio(testo_forge(_parola(stato.prompt.get("testo"))),
			_parola(stato.giocatore(io).get("Name")), stato.giocatori().size())
	if not chi_inizia.is_empty():
		parole = parole.replace("(Clicca sul ritratto)", "Scegli qui sotto, poi premi OK.")
	var carte := stato.zona(io, "Hand")
	# La finestra è grande quanto serve (prima sempre 1140×520, anche per la sola domanda della moneta):
	# larga per la mano, stretta per una domanda; alta quanto testo, carte o giocatori e pulsanti.
	var largo := 1140.0 if not carte.is_empty() else maxf(FINESTRA_INIZIO_MIN, chi_inizia.size() * 236.0 + 40.0)
	var testo := _testo(parole, 16, _c_testo())
	testo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var font := testo.get_theme_font("font")
	var alto_testo := clampf(font.get_multiline_string_size(parole, HORIZONTAL_ALIGNMENT_LEFT, largo - 56.0, 16).y, 24.0, 140.0)
	var alto := 20.0 + alto_testo + 24.0
	var y_contenuto := alto
	if not carte.is_empty():
		alto += MANO_GRANDE.y + 28.0 + 24.0  # 28: la carta scelta per il fondo si abbassa
	elif not chi_inizia.is_empty():
		alto += 64.0 + 24.0
	alto += 50.0 + 26.0
	# Il fondo si allarga con il riquadro
	var riquadro := Panel.new()
	riquadro.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var fondo_f := _fondo_finestra(Rect2())
	fondo_f.set_anchors_preset(Control.PRESET_FULL_RECT)
	riquadro.add_child(fondo_f)
	riquadro.size = Vector2(largo, alto)
	riquadro.position = (Vector2(LARGHEZZA / 2.0, CENTRO_INIZIO_Y) - riquadro.size / 2.0).round()
	riquadro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_livello.add_child(riquadro)
	_finestra_inizio = Rect2(riquadro.position, riquadro.size)
	testo.position = riquadro.position + Vector2(28, 20)
	testo.size = Vector2(largo - 56.0, alto_testo)
	testo.clip_text = true
	_livello.add_child(testo)
	y_contenuto += riquadro.position.y
	if not chi_inizia.is_empty():
		_pulsanti_chi_inizia(chi_inizia, io, y_contenuto)
	# La mano: grande; le carte scelte (da mettere in fondo) si abbassano e hanno il contorno verde
	var passo: float = min(MANO_GRANDE.x + 12.0, (riquadro.size.x - 80.0 - MANO_GRANDE.x) / max(1, carte.size() - 1))
	var totale: float = passo * max(0, carte.size() - 1) + MANO_GRANDE.x
	var x: float = (LARGHEZZA - totale) / 2.0
	for c in carte:
		var abbassata := stato.in_selezione("scelte", c)
		_metti_carta(c, Vector2(x, y_contenuto + (28 if abbassata else 0)), MANO_GRANDE, true)
		x += passo
	var ok: Dictionary = stato.pulsanti.get("ok", {})
	var annulla: Dictionary = stato.pulsanti.get("annulla", {})
	var y := riquadro.position.y + riquadro.size.y - 76
	if _parola(annulla.get("testo")) != "":
		_pulsante(_parola(annulla.get("testo")), Vector2(LARGHEZZA / 2 - 250, y), Vector2(230, 50), 17,
				bool(annulla.get("attivo", false)), false, _premi.bind("annulla"))
	if _parola(ok.get("testo")) != "":
		_pulsante(_parola(ok.get("testo")), Vector2(LARGHEZZA / 2 + 20, y), Vector2(230, 50), 17,
				bool(ok.get("attivo", false)), true, _premi.bind("ok"))
	if _prova:
		_mano_iniziale_disegnata += 1


## Nomi italiani dei segnalini più comuni (Forge manda il nome inglese del tipo, per esempio «P1P1», «GOLD»).
const NOMI_SEGNALINI := {"P1P1": "+1/+1", "M1M1": "−1/−1", "LOYALTY": "Fedeltà", "DEFENSE": "Difesa",
	"GOLD": "Oro", "CHARGE": "Carica", "LORE": "Sapere", "TIME": "Tempo", "OIL": "Olio", "SHIELD": "Scudo",
	"STUN": "Stordimento", "FLYING": "Volare", "LEVEL": "Livello", "FADE": "Svanire", "AGE": "Età",
	"STORAGE": "Deposito", "QUEST": "Missione", "DIVINITY": "Divinità", "BLOOD": "Sangue", "INFECTION": "Infezione",
	"VERSE": "Verso", "FLOOD": "Inondazione", "ICE": "Ghiaccio", "FUNGUS": "Fungo", "KI": "Ki", "LUCK": "Fortuna",
	"FINALITY": "Finalità", "BRIBERY": "Corruzione", "COIN": "Moneta", "ENERGY": "Energia", "EXPERIENCE": "Esperienza",
	"POISON": "Veleno", "INCARNATION": "Incarnazione", "VELOCITY": "Velocità", "DOOM": "Fato", "EGG": "Uovo"}


## Il tipo di un segnalino come testo. Quasi sempre è già un testo («P1P1»), ma i segnalini-abilità
## (Rule 122.1b: «Vigilanza», «Volare»…) arrivano come oggetto con la parola chiave dentro: si cerca
## il primo testo utile («original», «name», «keyword»). Un valore senza testo si salta, senza errori.
static func tipo_segnalino(x: Variant) -> String:
	if x is String or x is StringName:
		return str(x)
	if x is Dictionary:
		for chiave in ["original", "name", "keyword", "type"]:
			if (x as Dictionary).has(chiave):
				var t := tipo_segnalino((x as Dictionary)[chiave])
				if t != "":
					return t
		for v in (x as Dictionary).values():
			var t := tipo_segnalino(v)
			if t != "":
				return t
	return ""


## «Oro 2», «+3/+3»: i segnalini su una carta, dal nome del tipo che manda Forge.
## Forge tiene i segnalini in un Multiset: il ponte lo manda come elenco con un elemento per segnalino
## (["P1P1", "P1P1", "GOLD"]); si accetta anche un dizionario tipo → quanti.
static func testi_segnalini(segnalini: Variant) -> Array:
	var r: Array = []
	if segnalini is Array:
		var conti := {}
		for x in segnalini:
			var t := tipo_segnalino(x)
			if t != "":
				conti[t] = int(conti.get(t, 0)) + 1
		segnalini = conti
	if not segnalini is Dictionary:
		return r
	var tipi: Array = (segnalini as Dictionary).keys()
	tipi.sort()
	# Deciso con il responsabile il 13/12/2026: «+1/+1 1» confondeva (il secondo numero era il conteggio).
	# I +1/+1 e i −1/−1 si sommano nella scritta («+2/+2», «−1/−1»), senza conteggio; gli altri nome e numero.
	var forza := int(segnalini.get("P1P1", 0)) - int(segnalini.get("M1M1", 0))
	var forza_scritta := false
	for tipo in tipi:
		if str(tipo) in ["P1P1", "M1M1"]:
			if not forza_scritta and forza != 0:
				r.append(("+%d/+%d" if forza > 0 else "−%d/−%d") % [absi(forza), absi(forza)])
			forza_scritta = true
			continue
		var quanti := int(segnalini[tipo])
		if quanti <= 0:
			continue
		var nome: String = NOMI_SEGNALINI.get(str(tipo), str(tipo).capitalize())
		r.append("%s %d" % [nome, quanti])
	return r


## Prova del 09/12/2026 («i segnalini non vengono visualizzati», Dragon's Hoard): una pillola per tipo di
## segnalino in alto a sinistra sull'illustrazione. È figlia della carta, quindi ruota con lei se è tappata.
func _segnalini(vista: Control, id: int, misura: Vector2) -> void:
	var testi := testi_segnalini(stato.carta(id).get("Counters"))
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


static func testo_danno(danno: int) -> String:
	return "1 danno" if danno == 1 else "%d danni" % danno


## La carta ha la parola chiave di Forge (per esempio «INDESTRUCTIBLE»), anche data da un'altra carta.
## Il ponte manda «Keywords» come elenco di {"keyword", "original", ...}; per sicurezza si accetta anche il testo.
static func ha_parola_chiave(s: Dictionary, chiave: String) -> bool:
	var parole: Variant = s.get("Keywords")
	if parole is Array:
		for k in parole:
			if k is Dictionary and String(k.get("keyword", "")) == chiave:
				return true
			if k is String and k.to_upper().replace(" ", "").begins_with(chiave):
				return true
	return false


func _danno_su_carta(vista: Control, id: int, misura: Vector2) -> void:
	var danno := _numero(stato.carta(id).get("Damage"))
	var prima := int(_danno_visto.get(id, 0))
	_danno_visto[id] = danno
	if danno <= 0 or _parola(stato.carta(id).get("Zone")) != "Battlefield":
		return
	var scala := misura.x / CartaVista.GRANDE.x
	var taglia := maxi(9, int(round(13.0 * scala)))
	# Prova a 4 del 13/12/2026: «−1» si leggeva come un segnalino −1/−1 (Lathliss restava 6/6). È il danno
	# che la creatura ha già preso in questo turno: si scrive in parole.
	var l := _testo(testo_danno(danno), taglia, Color.WHITE)
	l.tooltip_text = "Danno subito in questo turno: %d. Se arriva alla costituzione la creatura muore; Forge lo toglie a fine turno." % danno
	# Prova a 4 del 13/12/2026: Capricious Sliver con 3 danni e costituzione 3 restava in campo. Era giusto
	# (Sliver Hivelord dà indistruttibile a tutti i Sliver), ma il tavolo non lo diceva.
	var s := stato.stato_carta(id)
	if danno >= _numero(s.get("Toughness"), 999) and ha_parola_chiave(s, "INDESTRUCTIBLE"):
		l.text = "%s · indistruttibile" % testo_danno(danno)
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


## Un pulsante per giocatore, in fila al centro della finestra iniziale; quello scelto ha il bordo verde.
func _pulsanti_chi_inizia(giocatori: Array, io: int, y: float) -> void:
	var largo := 220.0
	var totale := giocatori.size() * (largo + 16.0) - 16.0
	var x := (LARGHEZZA - totale) / 2.0
	for g in giocatori:
		var nome := "Tu" if g == io and not stato.miei.is_empty() else _parola(stato.giocatore(g).get("Name"), "?")
		var scelto := stato.giocatore_in_selezione("scelte", g)
		var b := _pulsante(nome, Vector2(x, y), Vector2(largo, 64), 20, true, scelto, _clic_giocatore.bind(g))
		if scelto:
			var st := b.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
			if st != null:
				st.border_color = Stile.ROSA
				st.set_border_width_all(4)
				b.add_theme_stylebox_override("normal", st)
		b.set_meta("giocatore", g)
		_pulsanti_giocatori_iniziali.append(b)
		x += largo + 16.0


## Fase 5, bersagli: durante una scelta sul tavolo le carte in campo che non puoi scegliere
## hanno la cornice velata (le terre no, come nel mockup). Le scelte valide brillano in azzurro.
func _spenta(id: int, s: Dictionary) -> bool:
	# A più giocatori, mentre blocchi: gli attaccanti che vanno verso un altro giocatore non si possono bloccare
	if _a_piu and stato.carta(id).get("Attacking") == true and _in_dichiarazione_blocchi() \
			and _numero(stato.carta(id).get("Controller"), -1) != stato.io() and not (id in _attaccanti()):
		return true
	if not stato.scelta_sul_tavolo() or CartaVista.e_terra(s):
		return false
	if _parola(stato.carta(id).get("Zone")) != "Battlefield":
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
	var sorgente := _numero(stato.prompt.get("carta"), -1)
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


## Le carte sceglibili (o già scelte) che il tavolo non mostra.
func _carte_fuori() -> Array:
	var r: Array = []
	# Con una finestra di richiesta aperta la scelta è lì, non sul tavolo
	if not stato.scelta_sul_tavolo() or not stato.richiesta.is_empty():
		return r
	for chiave in ["carte", "scelte"]:
		for x in stato.selezione.get(chiave, []):
			var id := -1
			if typeof(x) == TYPE_DICTIONARY:
				if String(x.get("rif", "")) == "carta":
					id = int(x.get("id", -1))
			else:
				id = int(x)
			if id >= 0 and not r.has(id) and not _disegnata(id) and id != _numero(stato.prompt.get("carta"), -1):
				r.append(id)
	return r


## Finestra al centro con le carte da scegliere che non sono sul tavolo: un clic le sceglie come
## sul tavolo (contorno verde quando sono scelte), poi OK.
func _finestra_carte_fuori() -> void:
	_in_finestra.clear()
	var carte := _carte_fuori()
	if carte.is_empty():
		return
	# Il tavolo si scurisce sotto la finestra ma resta cliccabile (una scelta può mescolare carte del tavolo
	# e carte fuori); descrizione e pulsanti si disegnano dopo, sopra il velo.
	var velo := ColorRect.new()
	velo.color = Color(Stile.NERO, 0.45)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_livello.add_child(velo)
	# A più giocatori al massimo 5 per fila: la finestra resta fra il tuo lato e la descrizione a destra (x 1040)
	var per_riga := mini(carte.size(), 5)
	var righe := ceili(carte.size() / float(per_riga))
	var misura := CartaVista.GRANDE
	var largo := per_riga * (misura.x + 12.0) - 12.0 + 48.0
	var alto := righe * (misura.y + 12.0) - 12.0 + 72.0
	var centro := Vector2(735, 470)
	var dove := centro - Vector2(largo, alto) / 2.0
	var fondo := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(Stile.TAVOLO_PANNELLO, 0.97)
	st.border_color = Stile.OTTONE_SCURO
	st.set_border_width_all(2)
	st.set_corner_radius_all(14)
	fondo.add_theme_stylebox_override("panel", st)
	fondo.position = dove
	fondo.size = Vector2(largo, alto)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	_livello.add_child(fondo)
	var zone := {}
	for c in carte:
		zone[_nome_zona(_parola(stato.carta(c).get("Zone")))] = true
	var titolo := "Scegli fra queste carte" + (" (%s)" % ", ".join(PackedStringArray(zone.keys())) if not zone.is_empty() else "")
	var t_fuori := _scrivi(titolo, dove + Vector2(24, 16), 15, Stile.OTTONE_CHIARO)
	t_fuori.add_theme_font_override("font", Stile.TITOLO)
	for i in carte.size():
		var riga := i / per_riga
		var col := i % per_riga
		_metti_carta(carte[i], dove + Vector2(24 + col * (misura.x + 12.0), 48 + riga * (misura.y + 12.0)), misura)
		_in_finestra[carte[i]] = true
	if _prova:
		_finestre_carte_fuori += 1


func _nome_zona(zona: String) -> String:
	return {"Library": "dal grimorio", "Graveyard": "dal cimitero", "Exile": "dall'esilio", "Hand": "dalla mano",
		"Command": "dalla zona di comando", "Stack": "dalla pila"}.get(zona, "")


## Il rettangolo occupato da una carta disegnata (una carta tappata è girata attorno al centro).
func _rettangolo(id: int) -> Rect2:
	var d: Dictionary = _dove[id]
	var misura: Vector2 = d["misura"]
	if absf(sin(float(d["rot"]))) > 0.5:
		misura = Vector2(misura.y, misura.x)
	return Rect2(Vector2(d["pos"]) + Vector2(d["misura"]) / 2.0 - misura / 2.0, misura)


## Prova: con una scelta sul tavolo, ogni carta valida brilla e ogni carta in campo non valida
## (salvo le terre) ha il velo; senza scelta nessuna carta ha il velo.
func _controlla_segni_scelta() -> void:
	var scelta := stato.scelta_sul_tavolo()
	if scelta:
		_scelte_tavolo_disegnate += 1
		for x in stato.selezione.get("carte", []):
			var c := int(x.get("id", -1)) if typeof(x) == TYPE_DICTIONARY else int(x)
			if c >= 0 and not _disegnata(c) and c != _numero(stato.prompt.get("carta"), -1) \
					and not _segni_sbagliati.has("invisibile"):
				_segni_sbagliati["invisibile"] = "carta %d sceglibile ma non disegnata (zona %s)" % [c, stato.carta(c).get("Zone")]
	for id in _viste:
		var vista: Control = _viste[id]
		if not is_instance_valid(vista) or stato.stato_carta(id).is_empty():
			continue
		var velata := vista.has_node("Velo")
		var valida := stato.in_selezione("carte", id) or stato.in_selezione("bersagli", id)
		var deve_velo := _spenta(id, stato.stato_carta(id))
		if velata != deve_velo and not _segni_sbagliati.has("velo"):
			_segni_sbagliati["velo"] = "carta %d: velo %s, atteso %s (scelta sul tavolo %s)" % [id, velata, deve_velo, scelta]
		if scelta and valida and not vista.has_node("Valida") and not stato.in_selezione("scelte", id) \
				and not _segni_sbagliati.has("valida"):
			_segni_sbagliati["valida"] = "carta %d sceglibile ma senza il contorno azzurro che brilla" % id


## Prova: la mano iniziale si è vista grande al centro durante la partita (la domanda «Vuoi tenere la mano?»).
## Poi, con una mano finta, la carta scelta per il fondo del grimorio (mulligan) si disegna abbassata.
## Il pilota non fa mulligan: cambierebbe tutta la partita della CI. Il clic sulla carta è quello del tavolo.
func _verifica_mano_iniziale() -> Array:
	var errori: Array = []
	if _mano_iniziale_disegnata == 0:
		errori.append("la mano iniziale non si è mai vista al centro")
	var io := stato.io()
	var finta: Array = []
	# Carte scoperte, dritte e non raggruppate, come in una mano vera
	for g in stato.giocatori():
		for c in stato.zona(g, "Graveyard") + stato.zona(g, "Battlefield"):
			if not stato.stato_carta(c).is_empty() and not _tappata(c) and int(_quante.get(c, 1)) == 1 \
					and not _membri.has(c) and finta.size() < 7:
				finta.append(c)
	if finta.size() < 2:
		return errori + ["carte insufficienti per la prova della mano iniziale"]
	var giocatore := stato.giocatore(io)
	var mano_vera: Variant = giocatore.get("Hand")
	var selezione_vera := stato.selezione
	var prompt_vero := stato.prompt
	var pulsanti_veri := stato.pulsanti
	giocatore["Hand"] = finta
	stato.selezione = {"scelte": [{"rif": "carta", "id": finta[1]}]}
	stato.prompt = {"testo": "Poni 1 carte in fondo al tuo grimorio"}
	stato.pulsanti = {"ok": {"testo": "OK", "attivo": true}, "annulla": {"testo": "Auto", "attivo": false}}
	_ridisegna()
	_quante.clear()
	_mano_iniziale(io)
	_da_ridisegnare = false
	var prima: Dictionary = _dove.get(finta[0], {})
	var scelta: Dictionary = _dove.get(finta[1], {})
	if prima.is_empty() or scelta.is_empty() or prima["misura"] != MANO_GRANDE:
		errori.append("mano iniziale: carte non disegnate grandi")
	elif float(scelta["pos"].y) - float(prima["pos"].y) < 20.0:
		errori.append("mano iniziale: la carta scelta per il fondo non è abbassata (%s contro %s)" % [scelta["pos"], prima["pos"]])
	if _cartella_foto != "":
		await _scatta("mano-iniziale.png")
	# Chi inizia la partita (a più giocatori): i giocatori sono pulsanti cliccabili dentro la finestra
	giocatore["Hand"] = []
	var bersagli: Array = []
	for g in stato.giocatori():
		bersagli.append({"rif": "giocatore", "id": g})
	stato.selezione = {"bersagli": bersagli, "scelte": [bersagli[-1]]}
	stato.prompt = {"testo": "Giocatore, hai vinto il lancio della moneta.\n\nChi vuoi che inizi la partita? (Clicca sul ritratto)"}
	stato.pulsanti = {"ok": {"testo": "OK", "attivo": true}, "annulla": {"testo": "Annulla", "attivo": false}}
	_pulsanti_giocatori_iniziali.clear()
	_ridisegna()
	_mano_iniziale(io)
	_da_ridisegnare = false
	if _pulsanti_giocatori_iniziali.size() != bersagli.size():
		errori.append("chi inizia: %d pulsanti per %d giocatori" % [_pulsanti_giocatori_iniziali.size(), bersagli.size()])
	for b in _pulsanti_giocatori_iniziali:
		var pulsante: Button = b
		if pulsante.disabled or pulsante.text == "" or not pulsante.is_inside_tree():
			errori.append("chi inizia: pulsante «%s» non cliccabile" % pulsante.text)
		if not _finestra_inizio.encloses(Rect2(pulsante.position, pulsante.size)):
			errori.append("chi inizia: pulsante «%s» fuori dalla finestra" % pulsante.text)
	if _cartella_foto != "":
		await _scatta("chi-inizia.png")
	giocatore["Hand"] = mano_vera
	stato.selezione = selezione_vera
	stato.prompt = prompt_vero
	stato.pulsanti = pulsanti_veri
	_ridisegna()
	return errori


## Prova: la freccia del bersaglio con dati fissi, sul tavolo vero di fine partita.
## Il velo non tocca mai l'illustrazione; il tratteggio alterna pieni e vuoti e finisce sulla punta.
func _verifica_mira() -> Array:
	var errori: Array = []
	for terra in [false, true]:
		for r in CartaVista.pezzi_velo(terra):
			if (r as Rect2).intersects(CartaVista.area_arte(terra)):
				errori.append("il velo copre l'illustrazione (terra %s): %s" % [terra, str(r)])
	var linea := Frecce.punti(Vector2(1176, 205), Vector2(700, 360))
	var tratti := Frecce.tratteggio(linea, 14.0, 10.0)
	var lunghezza := 0.0
	for i in range(1, linea.size()):
		lunghezza += linea[i - 1].distance_to(linea[i])
	if tratti.size() < int(lunghezza / 24.0) or (tratti[-1] as PackedVector2Array)[-1] != linea[linea.size() - 1]:
		errori.append("tratteggio della freccia sbagliato: %d tratti su %d punti di linea" % [tratti.size(), int(lunghezza)])
	# Una carta in campo come scelta valida e la pila vuota: la freccia parte dalla prima riga della pila.
	# Solo carte disegnate adesso: _dove ricorda anche posti vecchi (dalla 0.5.0-alpha.7 la freccia li ignora)
	var carta := -1
	for c in _dove:
		if _parola(stato.carta(c).get("Zone")) == "Battlefield" and _disegnata(c):
			carta = c
			break
	if carta < 0:
		return errori + ["nessuna carta in campo per la prova della freccia del bersaglio"]
	var selezione_vera := stato.selezione
	stato.selezione = {"carte": [carta], "bersagli": []}
	var m := _mira_su(_centro_carta(carta))
	if m.is_empty() or m["a"] != _centro_carta(carta):
		errori.append("freccia del bersaglio: la carta %d sotto il mouse non è stata trovata" % carta)
	if not _mira_su(Vector2(5, 895)).is_empty():
		errori.append("freccia del bersaglio su un punto vuoto del tavolo")
	if _cartella_foto != "" and not m.is_empty():
		var dir: Vector2 = (m["a"] - m["da"]).normalized()
		_mira.frecce = [{"da": m["da"], "a": m["a"] - dir * 30.0, "tipo": "bersaglio", "inizio": 0, "durata": 1}]
		_mira.queue_redraw()
		await _scatta("freccia-bersaglio.png")
	_mira.frecce.clear()
	_mira.queue_redraw()
	stato.selezione = selezione_vera
	return errori


## Prova: dichiari un attaccante, lo togli e lo rimetti: il suono dell'attacco parte due volte.
## Le frecce vere del tavolo (la partita può finire durante un combattimento) restano intatte e
## ogni suono si conta subito dopo la sua freccia, così i ridisegni nel frattempo non contano.
func _verifica_attacco_ripetuto() -> Array:
	var f := Frecce.new()
	var volte := 0
	# Se la partita è finita con un attacco, il suo suono è appena partito: si aspetta la pausa
	await get_tree().create_timer(0.3).timeout
	for giro in 2:
		var prima := int(_suoni.conteggio["attacco"])
		_aggiungi_freccia(f, "a-prova", Vector2.ZERO, Vector2(100, 0), "attacco", 0.0)
		volte += int(_suoni.conteggio["attacco"]) - prima
		# L'attaccante viene tolto: la sua freccia non è più disegnata e va dimenticata
		_frecce_disegnate.erase("a-prova")
		_dimentica_frecce_tolte()
		await get_tree().create_timer(0.3).timeout
	f.free()
	return [] if volte == 2 else ["attaccante tolto e rimesso: suono dell'attacco %d volte invece di 2" % volte]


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
		_foto_una("frecce-combattimento.png")
		if tipo in ["blocco", "scontro"]:
			_foto_una("frecce-blocco.png")  # il primo blocco, per vedere lo scontro con lo scudo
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
		adesso[c] = {"zona": "Pila", "chi": _numero(stato.carta(c).get("Controller"), _numero(_zona_prima[c]["chi"]))}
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
	var in_lancio := _numero(stato.prompt.get("carta"), -1)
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
		if _parola(stato.carta(c).get("Zone")) != "Stack" and c != in_lancio:
			continue
		var chi := _numero(stato.carta(c).get("Controller"), _numero(_zona_prima[c]["chi"], -1))
		if stato.eliminato(chi) or stato.eliminato(_numero(stato.carta(c).get("Owner"), chi)):
			continue
		if not _transito_dal.has(c):
			_transito_dal[c] = fase
		elif String(_transito_dal[c]) != fase and c != in_lancio:
			continue
		r.append(c)
	r.sort()
	return r


## Prova: le scritte del tavolo (fase, turno, pila, richiesta, avvisi) restano dentro lo schermo
## e non coprono nessuna carta disegnata. Le carte tappate sono ruotate attorno al centro.
func _controlla_scritte() -> void:
	var schermo := Rect2(0, 0, LARGHEZZA, ALTEZZA)
	var carte: Array = []
	for id in _viste:
		# Le carte della finestra delle carte fuori dal tavolo stanno sopra il tavolo scurito: le scritte sotto
		# la finestra non le coprono
		if not _dove.has(id) or _in_finestra.has(id):
			continue
		var d: Dictionary = _dove[id]
		var misura: Vector2 = d["misura"]
		if absf(sin(float(d["rot"]))) > 0.5:
			misura = Vector2(misura.y, misura.x)
		var centro: Vector2 = d["pos"] + Vector2(d["misura"]) / 2.0
		carte.append([id, Rect2(centro - misura / 2.0, misura)])
	for scritta in _scritte:
		var c: Control = scritta
		var r := Rect2(c.position, c.size)
		var nome: String = (c as Label).text if c is Label else "pillola della fase"
		if not schermo.encloses(r) and not _scritte_sbagliate.has("fuori"):
			_scritte_sbagliate["fuori"] = "«%s» esce dallo schermo: %s" % [nome, str(r)]
		for carta in carte:
			if r.grow(-1).intersects(carta[1]) and not _scritte_sbagliate.has("sopra"):
				_scritte_sbagliate["sopra"] = "«%s» copre la carta %d (zona %s, di %s): %s su %s" % [nome, carta[0],
						str(stato.carta(carta[0]).get("Zone")), str(stato.carta(carta[0]).get("Controller")), str(r), str(carta[1])]


## Prova: durante il pagamento la carta lanciata deve essere nella pila, non sparita.
func _controlla_pagamento(giocatori: Array, transito: Array) -> void:
	var c := _numero(stato.prompt.get("carta"), -1)
	if not _prova or c < 0 or not _zona_prima.has(c) or String(_zona_prima[c]["zona"]) not in ["Hand", "Command"]:
		return
	for g in giocatori:
		for z in ZONE:
			if c in stato.zona(g, z):
				return
	# Issue #99 e #102: chi ha perso non riceve più richieste da Forge, quindi la sua ultima resta quella di prima, anche
	# per tutto il resto della partita. Le sue carte escono dal gioco (regola 800.4a) e il tavolo non le mostra apposta
	# (_in_transito): non c'è nessun pagamento in corso e nessuna carta sparita.
	var carta := stato.carta(c)
	var chi := _numero(carta.get("Controller"), _numero(_zona_prima[c]["chi"], -1))
	if stato.eliminato(chi) or stato.eliminato(_numero(carta.get("Owner"), chi)):
		return
	_pagamenti[c in transito] = int(_pagamenti[c in transito]) + 1
	if not c in transito and _pagamento_sparito.is_empty():
		_pagamento_sparito = "la prima: %s (#%d, era in %s, ora %s) al turno %s, richiesta «%s»" % [
			str(carta.get("Name", "?")), c, String(_zona_prima[c]["zona"]), str(carta.get("Zone")),
			str(stato.partita().get("Turn")), String(stato.prompt.get("testo", "")).left(120)]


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
		t.tween_callback(_foto_una.bind("animazione-carta-ia.png"))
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
			and _parola(stato.partita().get("Phase")) == "COMBAT_DECLARE_ATTACKERS" \
			and _numero(stato.partita().get("PlayerTurn"), -1) != stato.io() \
			and stato.pila().is_empty() and not _attaccanti().is_empty()


## A ogni ridisegno: i bloccanti preparati diventano scelte vere quando Forge apre il passo dei blocchi
## (con un solo attaccante il blocco si dichiara subito; con più attaccanti la creatura aspetta il clic
## sull'attaccante). Fuori dal combattimento di un avversario si dimenticano. Le scelte a metà dei blocchi
## valgono solo mentre Forge aspetta i bloccanti.
func _aggiorna_scelte_di_blocco() -> void:
	var fase := _parola(stato.partita().get("Phase"))
	if fase not in ["COMBAT_DECLARE_ATTACKERS", "COMBAT_DECLARE_BLOCKERS"] \
			or _numero(stato.partita().get("PlayerTurn"), -1) == stato.io():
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
	if _parola(stato.partita().get("Phase")) != "COMBAT_DECLARE_BLOCKERS" or not stato.tocca_a_me():
		return false
	return not _attaccanti().is_empty()


## Stai dichiarando gli attacchi: è il tuo turno, la sottofase giusta, e Forge ti indica creature in campo.
func _in_dichiarazione_attacchi() -> bool:
	if stato.miei.is_empty() or _parola(stato.partita().get("Phase")) != "COMBAT_DECLARE_ATTACKERS" \
			or _numero(stato.partita().get("PlayerTurn"), -1) != stato.io() or not stato.tocca_a_me():
		return false
	# Seconda prova del 10/12/2026: con tutte le creature già all'attacco Forge non ne indica più, ma la
	# dichiarazione è ancora aperta; lo dice il suo testo («Seleziona le creature con cui attaccare...»)
	if _parola(stato.prompt.get("testo")).contains("creature con cui attaccare"):
		return true
	for c in stato.selezione.get("agibili", []):
		var carta := stato.carta(int(c))
		if carta.get("Zone") == "Battlefield" and _numero(carta.get("Controller"), -1) == stato.io():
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
	return _numero(stato.carta(id).get("Controller"), -1) == stato.io()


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


## Controllo fisso della traduzione «creatura → attaccante» nei clic che Forge si aspetta.
func _verifica_comandi_blocco() -> Array:
	var errori: Array = []
	var gruppi := [
		{"attaccanti": [5], "bloccanti": []},
		{"attaccanti": [7], "bloccanti": [9]},
		{"attaccanti": [8], "bloccanti": []},
	]
	var casi := [
		[11, 5, [5, 11]],      # creatura libera: scegli l'attaccante, poi la creatura
		[9, 8, [7, 9, 8, 9]],  # blocca già il 7: prima la si toglie, poi va sull'8
		[9, 7, [7, 9]],        # blocca già il 7 e riclicchi il 7: il blocco si toglie
	]
	for caso in casi:
		var ottenuto := _comandi_blocco(caso[0], caso[1], gruppi)
		if ottenuto != caso[2]:
			errori.append("blocco %d→%d: clic %s, attesi %s" % [caso[0], caso[1], str(ottenuto), str(caso[2])])
	return errori


## Controllo fisso del pilota (Issue #64): Forge accetta un bloccante al clic ma rifiuta il blocco all'OK
## (minaccia). Il pilota deve togliere la creatura dopo due OK, provare la successiva e poi smettere,
## mai premere OK all'infinito; e non deve toccare un blocco accettato.
func _verifica_pilota_blocco_rifiutato() -> Array:
	var s := StatoPartita.new()
	var combattimento := {"attaccanti": [20], "difensore": {"rif": "giocatore", "id": 1}, "bloccanti": null, "bloccantiPrevisti": null}
	s.oggetti = {
		"partita:1": {"Players": [1, 2], "Turn": 5, "Phase": "COMBAT_DECLARE_BLOCKERS", "PlayerTurn": 2,
			"Stack": [], "CombatView": [combattimento]},
		"carta:10": {"Controller": 1, "Zone": "Battlefield"},
		"carta:11": {"Controller": 1, "Zone": "Battlefield"},
		"carta:20": {"Controller": 2, "Zone": "Battlefield", "Attacking": true},
	}
	s.miei = [1]
	s.pulsanti = {"giocatore": 1, "ok": {"testo": "OK", "attivo": true}, "annulla": {"testo": "Annulla", "attivo": false}}
	s.selezione = {"agibili": [10, 11]}
	var p := PilotaAutomatico.new()
	var azioni: Array = []
	for i in 12:
		var a := p.decidi(s)
		azioni.append("%s%s" % [a.get("azione", "-"), (" " + str(a["id"])) if a.has("id") else ""])
		# Forge: un clic sulla creatura la mette fra i previsti, un secondo clic la toglie; l'OK non passa mai
		if a.get("azione") == "carta":
			var id := int(a["id"])
			var previsti: Variant = combattimento["bloccantiPrevisti"]
			combattimento["bloccantiPrevisti"] = null if previsti is Array and previsti == [id] else [id]
	var attese := ["carta 10", "ok", "ok", "carta 10", "carta 11", "ok", "ok", "carta 11", "ok", "ok", "ok", "ok"]
	var errori: Array = []
	if azioni != attese:
		errori.append("pilota con blocco rifiutato all'OK: %s, attese %s" % [str(azioni), str(attese)])
	if int(p.conteggi["blocchi"]) != 0:
		errori.append("pilota con blocco rifiutato all'OK: %d blocchi contati, attesi 0" % int(p.conteggi["blocchi"]))
	# Blocco accettato (bloccanti dichiarati): solo OK, nessun clic che lo tolga
	combattimento["bloccantiPrevisti"] = [10]
	combattimento["bloccanti"] = [10]
	var dopo := PilotaAutomatico.new()
	dopo._provate_in_blocco = [10]
	dopo._blocco_nel_turno = 5
	for i in 4:
		var a := dopo.decidi(s)
		if a.get("azione") != "ok":
			errori.append("pilota con blocco accettato: %s invece di OK" % str(a))
			break
	return errori


## Controllo fisso del pilota (Issue #66): Forge rifiuta ogni attacco (a 4, tutto il giro: OK, ritira, altro
## avversario, attacco totale). Il pilota deve rinunciare e confermare senza attaccanti, non girare all'infinito.
func _verifica_pilota_attacco_rifiutato() -> Array:
	var s := StatoPartita.new()
	var creatura := {"Controller": 1, "Zone": "Battlefield", "Attacking": false}
	s.oggetti = {
		"partita:1": {"Players": [1, 2, 3, 4], "Turn": 9, "Phase": "COMBAT_DECLARE_ATTACKERS", "PlayerTurn": 1, "Stack": []},
		"giocatore:1": {"Battlefield": [10]}, "giocatore:2": {}, "giocatore:3": {}, "giocatore:4": {},
		"carta:10": creatura,
	}
	s.miei = [1]
	s.pulsanti = {"giocatore": 1, "ok": {"testo": "OK", "attivo": true}, "annulla": {"testo": "Ritira", "attivo": true}}
	s.selezione = {"agibili": [10], "scelte": [{"rif": "giocatore", "id": 2}]}
	var p := PilotaAutomatico.new()
	var azioni: Array = []
	for i in 60:
		var a := p.decidi(s)
		var nome := String(a.get("azione", "-"))
		azioni.append(nome)
		if nome in ["attaccaConTutti", "attaccoInDueClic"]:
			creatura["Attacking"] = true
		elif nome == "annulla":
			creatura["Attacking"] = false
		elif nome == "carta":
			creatura["Attacking"] = not bool(creatura["Attacking"])
		elif nome == "ok" and not bool(creatura["Attacking"]):
			return []  # Forge accetta la dichiarazione senza attaccanti: il pilota ne è uscito
	return ["pilota con attacco sempre rifiutato: dopo 60 azioni ancora nella dichiarazione (%s)" % str(azioni.slice(-14))]


## Controlli fissi delle illustrazioni, senza rete: indirizzi accettati, nomi dei file, lettura.
func _verifica_illustrazioni() -> Array:
	var errori: Array = []
	var buoni := ["m10/31/en?format=image&version=art_crop", "khm/123a/en?format=image&version=art_crop&face=back"]
	var cattivi := ["https://altro.sito/x", "m10/31/en?format=image&version=large", "../m10/31/en?format=image&version=art_crop", ""]
	for p in buoni:
		if not Illustrazioni.valido(p):
			errori.append("illustrazione: percorso valido rifiutato: %s" % p)
	for p in cattivi:
		if Illustrazioni.valido(p):
			errori.append("illustrazione: percorso non valido accettato: %s" % p)
	if Illustrazioni.file_di(buoni[0]) != "user://illustrazioni/m10_31_en.jpg":
		errori.append("illustrazione: nome del file in cache %s" % Illustrazioni.file_di(buoni[0]))
	if not Illustrazioni.file_di(buoni[1]).ends_with("_retro.jpg"):
		errori.append("illustrazione: il retro non ha un file suo")
	var prova := Image.create(8, 6, false, Image.FORMAT_RGB8)
	prova.fill(Color.ORANGE)
	if Illustrazioni.immagine_da(prova.save_jpg_to_buffer()) == null:
		errori.append("illustrazione: un JPEG valido non si legge")
	if Illustrazioni.immagine_da(PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8, 9])) != null:
		errori.append("illustrazione: dati non validi letti come immagine")
	# Disegno: con l'immagine in memoria la carta la mostra, tappata o no, mai scurita (regola di Scryfall),
	# e lo zoom mostra illustratore e copyright
	var percorso := "prv/1/en?format=image&version=art_crop"
	var trama := ImageTexture.create_from_image(prova)
	illustrazioni._memoria[percorso] = trama
	var finta := {"Name": "Carta di prova con un nome lungo", "ManaCost": "{2}{R}", "Type": "Creature - Prova",
		"Scryfall": percorso, "Artista": "Nome Artista", "Power": 2, "Toughness": 2}
	for tappata in [false, true]:
		var vista := CartaVista.fronte(finta, tappata)
		var arti := vista.find_children("*", "TextureRect", true, false)
		if arti.size() != 1 or (arti[0] as TextureRect).texture != trama:
			errori.append("illustrazione: la carta (tappata %s) non mostra l'immagine" % tappata)
		else:
			var n: CanvasItem = arti[0]
			while n != null:
				if n.modulate != Color.WHITE or n.self_modulate != Color.WHITE:
					errori.append("illustrazione: immagine scurita o ricolorata (tappata %s)" % tappata)
					break
				n = n.get_parent() as CanvasItem
		vista.free()
	var zoom := CartaVista.dettaglio(finta)
	var scritte := ""
	for l in zoom.find_children("*", "Label", true, false):
		scritte += (l as Label).text + "|"
	if not scritte.contains("Ill. Nome Artista") or not scritte.contains("Wizards of the Coast"):
		errori.append("illustrazione: lo zoom non mostra illustratore e copyright (%s)" % scritte)
	zoom.free()
	# Carta intera (16/12/2026): stesso percorso con «version=normal», file suo, immagine mai scurita; lo zoom
	# intero aggiunge solo forza/costituzione di adesso e le parole chiave date da altre carte
	var tutta := Illustrazioni.intera(percorso)
	if tutta != "prv/1/en?format=image&version=normal" or not Illustrazioni.valido(tutta):
		errori.append("carta intera: percorso %s" % tutta)
	if Illustrazioni.file_di(Illustrazioni.intera(buoni[1])) != "user://illustrazioni/khm_123a_en_retro_intera.jpg":
		errori.append("carta intera: nome del file in cache %s" % Illustrazioni.file_di(Illustrazioni.intera(buoni[1])))
	var senza_intera := CartaVista.intera(finta)
	if senza_intera.has_meta("intera"):
		errori.append("carta intera: disegnata senza l'immagine")
	add_child(senza_intera)
	var trama_tutta := ImageTexture.create_from_image(prova)
	illustrazioni._memoria[tutta] = trama_tutta
	# Quando l'immagine arriva, la cornice in attesa diventa la carta intera da sola
	illustrazioni.pronta.emit(tutta)
	if not senza_intera.has_meta("intera"):
		errori.append("carta intera: la cornice in attesa non diventa carta intera quando l'immagine arriva")
	senza_intera.free()
	var vista_tutta := CartaVista.intera(finta)
	var immagini := vista_tutta.find_children("*", "TextureRect", true, false)
	if not vista_tutta.has_meta("intera") or immagini.size() != 1 or (immagini[0] as TextureRect).texture != trama_tutta:
		errori.append("carta intera: la mano non mostra l'immagine intera")
	else:
		# Prova della CI del 16/12/2026: con il pannello che ritaglia trasparente la carta spariva del tutto
		var ritaglio := (immagini[0] as Control).get_parent() as Panel
		var fondo := ritaglio.get_theme_stylebox("panel") as StyleBoxFlat if ritaglio != null else null
		if ritaglio == null or ritaglio.clip_children != CanvasItem.CLIP_CHILDREN_AND_DRAW or fondo == null or fondo.bg_color.a < 1.0:
			errori.append("carta intera: il ritaglio degli angoli nasconde l'immagine")
		var n2: CanvasItem = immagini[0]
		while n2 != null:
			if n2.modulate != Color.WHITE or n2.self_modulate != Color.WHITE:
				errori.append("carta intera: immagine scurita o ricolorata")
				break
			n2 = n2.get_parent() as CanvasItem
	vista_tutta.free()
	var con_parole := finta.duplicate()
	con_parole["Keywords"] = [{"title": "Indestructible"}]
	var zoom_tutto := CartaVista.dettaglio(con_parole)
	var scritte_tutto := ""
	for l in zoom_tutto.find_children("*", "Label", true, false):
		scritte_tutto += (l as Label).text + "|"
	if not zoom_tutto.has_meta("intera") or not scritte_tutto.contains("2/2") or not scritte_tutto.contains("Da altre carte: Indestructible"):
		errori.append("carta intera: lo zoom non dice forza e parole ricevute (%s)" % scritte_tutto)
	zoom_tutto.free()
	var zoom_editor := CartaVista.dettaglio(con_parole, false)
	if zoom_editor.find_children("*", "Label", true, false).size() != 0:
		errori.append("carta intera: lo zoom dell'editor scrive sopra la carta")
	zoom_editor.free()
	illustrazioni._memoria.erase(tutta)
	# Scaricamento in sottofondo: le carte si chiedono a Scryfall per set e numero, 75 alla volta
	var id := Illustrazioni.identificatore("plst/MH2%2D132/en?format=image&version=art_crop")
	if id != {"set": "plst", "collector_number": "MH2-132"}:
		errori.append("sottofondo: identificatore %s" % str(id))
	var semplice := {"set": "m10", "collector_number": "31", "image_uris": {"art_crop": "https://cards.scryfall.io/art_crop/a.jpg", "normal": "https://cards.scryfall.io/normal/a.jpg"}}
	var due_facce := {"card_faces": [{"image_uris": {"normal": "https://cards.scryfall.io/normal/f.jpg"}},
		{"image_uris": {"normal": "https://cards.scryfall.io/normal/r.jpg"}}]}
	if str(Illustrazioni.indirizzi_di(semplice, false).get("normal")) != "https://cards.scryfall.io/normal/a.jpg" \
			or str(Illustrazioni.indirizzi_di(due_facce, true).get("normal")) != "https://cards.scryfall.io/normal/r.jpg" \
			or not Illustrazioni.indirizzi_di(null, false).is_empty():
		errori.append("sottofondo: indirizzi delle immagini sbagliati")
	if Menu.migliaia(33138) != "33.138" or Menu.migliaia(512) != "512" or Menu.peso(6.25) != "6,2 GB" and Menu.peso(6.25) != "6,3 GB":
		errori.append("impostazioni: numeri scritti male (%s, %s)" % [Menu.migliaia(33138), Menu.peso(6.25)])
	illustrazioni._memoria.erase(percorso)
	# Le carte coperte non hanno mai l'indirizzo: arriva solo nello stato della carta, che per loro non parte
	var con_indirizzo := 0
	for g in stato.giocatori():
		for zona in ["Battlefield", "Graveyard", "Hand"]:
			for c in stato.zona(g, zona):
				if stato.nascosta_per_me(c) and stato.stato_carta(c).has("Scryfall"):
					errori.append("carta %d coperta ma con l'illustrazione" % c)
				elif not stato.nascosta_per_me(c) and stato.stato_carta(c).has("Scryfall"):
					con_indirizzo += 1
	if con_indirizzo == 0:
		errori.append("nessuna carta scoperta con l'indirizzo dell'illustrazione")
	return errori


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
			var tipo := _parola(stato.stato_carta(c).get("Type"))
			if tipo.contains("Planeswalker") or tipo.contains("Battle"):
				r.append({"rif": "carta", "id": int(c)})
	return r


## La sottofase della dichiarazione dei tuoi attacchi, anche nei momenti in cui Forge non aspetta te
## (fra un clic e la sua conferma).
func _fase_dei_miei_attacchi() -> bool:
	return _a_piu and _parola(stato.partita().get("Phase")) == "COMBAT_DECLARE_ATTACKERS" \
			and _numero(stato.partita().get("PlayerTurn"), -1) == stato.io()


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
		nomi.append(_parola(stato.stato_carta(int(c)).get("Name"), "la creatura scelta"))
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
		if _cronistoria_grande != null:
			_chiudi_cronistoria()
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
		_premi("annulla" if _condizione_pagamento() != "" else "ok")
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
				frase_conferma(etichette["ok"])
	elif _in_dichiarazione_blocchi() and _attaccanti().size() > 1 and stato.richiesta.is_empty():
		titolo = "Blocco"
		testo = "Clicca le tue creature, poi l'attaccante da bloccare%s. Un altro clic le toglie. %s" % \
				[anche_sopra, frase_conferma(etichette["ok"])]
	elif _in_dichiarazione_attacchi() and stato.richiesta.is_empty():
		# 1 contro 1 (un solo avversario): mai il testo grezzo di Forge (seconda prova del 10/12/2026)
		titolo = "Attacco"
		testo = "Clicca le creature con cui attaccare. Un altro clic le toglie. %s" % \
				frase_conferma(etichette["ok"])
	elif _in_dichiarazione_blocchi() and stato.richiesta.is_empty() \
			and (_parola(stato.prompt.get("testo")).contains("da bloccare") or _parola(stato.prompt.get("testo")).contains("dichiarare i difensori")):
		titolo = "Blocco"
		testo = "Clicca le tue creature che bloccano. Un altro clic le toglie. %s" % \
				frase_conferma(etichette["ok"])
	elif not stato.richiesta.is_empty():
		titolo = "Tocca a te"
		testo = "Rispondi nella finestra al centro."
	elif stato.tocca_a_me():
		var d := descrizione_forge(_parola(stato.prompt.get("testo")), stato.pila().size(),
				etichette["ok"])
		titolo = d["titolo"]
		testo = d["corpo"]
		if titolo == "":
			var carta := _numero(stato.prompt.get("carta"), -1)
			titolo = _parola(stato.stato_carta(carta).get("Name")) if carta >= 0 else ""
		if titolo == "":
			titolo = "Tocca a te"
		# Prova sulla 0.7.0-alpha.18: con l'attacco di un'IA appena dichiarato, «Tocca a te» generico faceva credere
		# che non si potesse bloccare. In Forge i bloccanti si scelgono nel passo dopo: lo si dice chiaro.
		var attacco := attacco_contro_di_me(_parola(stato.partita().get("Phase")),
				_numero(stato.partita().get("PlayerTurn"), -1) != stato.io(), stato.pila().size(), _attaccanti().size(),
				_chi_agisce(), etichette["ok"])
		if not attacco.is_empty():
			titolo = attacco["titolo"]
			testo = attacco["corpo"]
		if stato.scelta_sul_tavolo():
			testo += "\nLe scelte valide hanno il contorno rosa."
		if senza_pagamento_automatico(stato.pulsanti):
			testo += "\n" + avviso_senza_mana(etichette["ok"], etichette["annulla"])
		var condizione := _condizione_pagamento()
		if condizione != "":
			titolo = "Adesso non farà nulla"
			testo = avviso_condizione(condizione, etichette["annulla"])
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
	if _condizione_pagamento() != "":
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
	_pezzo("pulsanti", [etichette.hash(), ok.hash(), annulla.hash(), evidenziato, _parola(stato.stato_carta(_cima_pila()).get("Name"))],
			_rifai_pulsanti_3d.bind(etichette, ok, annulla, evidenziato))


func _rifai_pulsanti_3d(etichette: Dictionary, ok: Dictionary, annulla: Dictionary, evidenziato: String) -> void:
	# Il posto non cambia mai: il grande in basso a destra è sempre quello che manda
	# avanti (OK di Forge), il piccolo sotto è sempre «Annulla». Arancione è solo il pulsante che Forge evidenzia:
	# quando l'evidenziato è «Annulla» il grande resta scuro e il piccolo prende il bordo arancione.
	for chiave in ["ok", "annulla"]:
		var dati: Dictionary = ok if chiave == "ok" else annulla
		if _parola(dati.get("testo")) == "" or String(etichette[chiave]) == "":
			continue
		var grande: bool = chiave == "ok"
		var testo: String = etichette[chiave]
		var sotto := ""
		if grande and testo == "Risolvi":
			sotto = _parola(stato.stato_carta(_cima_pila()).get("Name"))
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
	return _numero(pila[0].get("SourceCard"), -1) if not pila.is_empty() else -1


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
	_stile_finestra_3d(b, principale)
	b.pressed.connect(azione)
	_livello.add_child(b)
	return b


# ---------------------------------------------------------------- finestre del tavolo 3D (Issue #114, blocco 5a)
# Finestre, riquadri e avvisi sono pannelli scuri con il filo d'ottone, come i pannelli del mockup sopra il tavolo;
# il pulsante da premere è arancione come «Passa».

## Il fondo di una finestra o di un riquadro.
func _fondo_finestra(r: Rect2) -> Control:
	return Piano3D.pannello_scuro(r, Stile.OTTONE_SCURO, 0.97)


## Un riquadro dentro una finestra (il testo di una carta, la cronistoria): più chiaro e con il filo.
func _foglietto(r: Rect2) -> Control:
	var f := Piano3D.pannello_scuro(r, Stile.TAVOLO_FILO, 1.0, Stile.RAGGIO, false)
	(f.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Stile.TAVOLO_FOGLIETTO
	return f


## Colori delle scritte nelle finestre, quelli del mockup (crema, crema tenue, ottone).
func _c_testo() -> Color:
	return Stile.TAVOLO_TESTO


func _c_tenue() -> Color:
	return Stile.TAVOLO_TESTO_TENUE


func _c_accento() -> Color:
	return Stile.OTTONE_CHIARO


func _c_rosso() -> Color:
	return Stile.TAVOLO_DANNO


func _c_scelta() -> Color:
	return Stile.ROSA


## Il colore del posto di un giocatore sul tavolo 3D (tu verde, gli avversari blu, crema, rosso).
func _colore_giocatore(id: int) -> Color:
	return _colori_posti.get(id, Stile.GIOCATORE_TU)


## Una carta piccola fuori dal tavolo (righe delle finestre, riquadri, fila degli attaccanti): come le
## carte del piano (bordo del colore, illustrazione, fascia del nome).
func _faccia(s: Dictionary, misura: Vector2) -> Control:
	return CartaVista.sul_tavolo(s, false, misura)


## Il pulsante di una finestra: il principale arancione come «Passa», gli altri scuri con il filo
## d'ottone spento (come «Concludi il turno»). Spento resta leggibile ma tenue.
func _stile_finestra_3d(b: Button, principale: bool) -> void:
	var st := StyleBoxFlat.new()
	var scritta := Stile.OTTONE_CHIARO
	if principale:
		st.bg_color = Stile.PASSA
		st.border_color = Stile.PASSA_BORDO
		scritta = Stile.PASSA_TESTO
	else:
		st.bg_color = Color(Stile.TAVOLO_INCHIOSTRO, 0.85)
		st.border_color = Stile.OTTONE_SPENTO
	st.set_border_width_all(1)
	st.set_corner_radius_all(Stile.RAGGIO)
	st.content_margin_left = 10
	st.content_margin_right = 10
	var sopra := st.duplicate() as StyleBoxFlat
	sopra.bg_color = Stile.PASSA_SOPRA if principale else st.bg_color.lightened(0.12)
	sopra.border_color = Stile.PASSA_BORDO if principale else Stile.OTTONE
	var spento := st.duplicate() as StyleBoxFlat
	spento.bg_color = Color(st.bg_color.darkened(0.45), 0.7)
	spento.border_color = Stile.OTTONE_SPENTO
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", sopra)
	b.add_theme_stylebox_override("pressed", sopra)
	b.add_theme_stylebox_override("hover_pressed", sopra)
	b.add_theme_stylebox_override("disabled", spento)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for n in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(n, scritta)
	b.add_theme_color_override("font_disabled_color", Color(Stile.TAVOLO_TESTO_TENUE, 0.55))
	# I simboli (− + ▲ ▼) nel carattere dei testi: in Alegreya i triangoli vengono minuscoli
	b.add_theme_font_override("font", Stile.TITOLO if principale and b.text.length() > 1 else Stile.CARATTERE_FORTE)


# ---------------------------------------------------------------- cronistoria e riquadri (15/12/2026)

## Chi ha fatto un'azione, in breve: «Tu» o il nome del giocatore; niente per gli avvisi.
func _chi_breve(chi: int) -> String:
	if chi < 0:
		return ""
	if chi == stato.io() and not stato.miei.is_empty():
		return "Tu"
	return _parola(stato.giocatore(chi).get("Name"), "?")


## Il testo di una voce visto da te: «Tu lancia» diventa «Tu lanci», «te» resta com'è.
static func testo_voce(voce: Dictionary, mio: bool) -> String:
	var t := String(voce.get("testo", ""))
	if not mio:
		return t
	for verbo in [["lancia ", "lanci "], ["attiva ", "attivi "], ["innesca ", "inneschi "], ["gioca ", "giochi "],
			["crea ", "crei "], ["scarta ", "scarti "], ["attacca ", "attacchi "], ["mette ", "metti "]]:
		if t.begins_with(verbo[0]):
			return verbo[1] + t.substr(verbo[0].length())
	return t


## «Ultime azioni» in basso a sinistra: le ultime righe della cronistoria; un clic la apre grande.
func _ultime_azioni() -> void:
	var r: Rect2 = ULTIME_3D
	var quante := int((r.size.y - 22.0) / 20.0)
	var voci: Array = _cronistoria.voci.slice(maxi(0, _cronistoria.voci.size() - quante))
	const X0 := 12.0
	_pezzo("ultime_azioni", [voci.is_empty()], _rifai_ultime_azioni.bind(r, X0, voci.is_empty()))
	# Ogni riga è un pezzo: quando ne arriva una nuova le altre salgono soltanto
	for i in voci.size():
		var voce: Dictionary = voci[i]
		var carta := int(voce.get("carta", -1))
		var chi := _chi_breve(int(voce.get("chi", -1)))
		var nome := "azione_%d" % (_cronistoria.voci.size() - voci.size() + i)
		var chiave: Array = [voce.hash(), chi, _colori_posti.get(int(voce.get("chi", -1))), stato.miei.hash(),
				carta >= 0 and not stato.stato_carta(carta).is_empty()]
		_pezzo(nome, chiave, func() -> void: _livello.add_child(_riga_cronistoria(voce, r.size.x - X0 - 4.0)))
		(_livello.get_child(-1) as Control).position = r.position + Vector2(X0, 22 + i * 20)


func _rifai_ultime_azioni(r: Rect2, x0: float, vuote: bool) -> void:
	# Un pannello scuro come i cartellini dei ritratti (il mockup non ha la cronistoria: stesse
	# forme e stessi colori degli altri pannelli sopra il tavolo)
	var fondo: Control = Piano3D.pannello_scuro(r, Stile.TAVOLO_FILO, 0.78, 6, false)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	fondo.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	fondo.tooltip_text = "Clic: tutta la cronistoria della partita"
	fondo.gui_input.connect(_su_clic.bind(_apri_cronistoria))
	_livello.add_child(fondo)
	_fisso(fondo)
	var titolo := _testo("Ultime azioni", Stile.TESTO_M, Stile.OTTONE_CHIARO)
	titolo.add_theme_font_override("font", Stile.TITOLO)
	titolo.position = r.position + Vector2(x0, 1)
	_livello.add_child(titolo)
	var aiuto := _testo("clic per ingrandire", Stile.TESTO_XS, Stile.TAVOLO_TESTO_TENUE)
	aiuto.position = r.position + Vector2(r.size.x - 10 - aiuto.get_minimum_size().x, 3)
	_livello.add_child(aiuto)
	if vuote:
		var vuoto := _testo("Ancora niente.", Stile.TESTO_S, Stile.TAVOLO_TESTO_TENUE)
		vuoto.position = r.position + Vector2(x0, 22)
		_livello.add_child(vuoto)


## Una riga della cronistoria: chi (in grassetto) e cosa; il mouse sopra apre la carta.
func _riga_cronistoria(voce: Dictionary, largo: float) -> Control:
	var riga := Panel.new()
	riga.size = Vector2(largo, 20)
	riga.custom_minimum_size = riga.size
	var st := StyleBoxFlat.new()
	st.bg_color = Color.TRANSPARENT
	riga.add_theme_stylebox_override("panel", st)
	riga.mouse_filter = Control.MOUSE_FILTER_PASS
	var chi := int(voce.get("chi", -1))
	var avviso: bool = voce.get("avviso", false)
	# Il testo chiaro sul pannello scuro, il nome nel colore del posto di chi agisce
	var colore := Stile.TAVOLO_DANNO if avviso else Stile.TAVOLO_TESTO
	var colore_nome: Color = colore if avviso else _colori_posti.get(chi, Stile.OTTONE_CHIARO)
	var nome := _testo(_chi_breve(chi), Stile.TESTO_S, colore_nome)
	nome.add_theme_font_override("font", Stile.CARATTERE_FORTE)
	# (prima clip_text, poi la misura: un'etichetta non diventa più stretta del suo testo intero, e un avviso lungo
	# usciva dal pannello delle ultime azioni)
	nome.clip_text = true
	nome.position = Vector2(0, 0)
	nome.size = Vector2(40, 20)
	nome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	riga.add_child(nome)
	var cosa := _testo(testo_voce(voce, chi == stato.io() and not stato.miei.is_empty()), Stile.TESTO_S, colore)
	var x := 0.0 if avviso else 44.0
	cosa.clip_text = true
	cosa.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cosa.position = Vector2(x, 0)
	cosa.size = Vector2(largo - x, 20)
	cosa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	riga.add_child(cosa)
	riga.tooltip_text = cosa.text if cosa.text.length() > 40 else ""
	var carta := int(voce.get("carta", -1))
	if carta >= 0 and not stato.stato_carta(carta).is_empty():
		_zoom_su(riga, carta)
		var sopra := Color(Stile.OTTONE, 0.22)
		riga.mouse_entered.connect(func() -> void: st.bg_color = sopra)
		riga.mouse_exited.connect(func() -> void: st.bg_color = Color.TRANSPARENT)
	return riga


## Riga della cronistoria grande: come quella piccola, ma il testo lungo va a capo invece di finire con i puntini.
func _riga_grande(voce: Dictionary, largo: float) -> Control:
	var riga := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color.TRANSPARENT
	st.content_margin_top = 1
	st.content_margin_bottom = 1
	riga.add_theme_stylebox_override("panel", st)
	riga.custom_minimum_size = Vector2(largo, 20)
	riga.mouse_filter = Control.MOUSE_FILTER_PASS
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 4)
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	riga.add_child(fila)
	var chi := int(voce.get("chi", -1))
	var avviso: bool = voce.get("avviso", false)
	var colore := _c_rosso() if avviso else _c_testo()
	if not avviso:
		# Sul tavolo 3D il nome nel colore del posto, come nelle «Ultime azioni»
		var nome := _testo(_chi_breve(chi), Stile.TESTO_S, _colore_giocatore(chi))
		nome.add_theme_font_override("font", Stile.CARATTERE_FORTE)
		nome.custom_minimum_size = Vector2(40, 0)
		fila.add_child(nome)
	var cosa := _testo(testo_voce(voce, chi == stato.io() and not stato.miei.is_empty()), Stile.TESTO_S, colore)
	cosa.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cosa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cosa.custom_minimum_size = Vector2(largo - (0.0 if avviso else 44.0), 0)
	fila.add_child(cosa)
	var carta := int(voce.get("carta", -1))
	if carta >= 0 and not stato.stato_carta(carta).is_empty():
		_zoom_su(riga, carta)
		var sopra := Color(Stile.OTTONE, 0.22)
		riga.mouse_entered.connect(func() -> void: st.bg_color = sopra)
		riga.mouse_exited.connect(func() -> void: st.bg_color = Color.TRANSPARENT)
	return riga


## Cronistoria grande: tutta la partita, divisa per giri, con la barra per scorrere. Resta aperta finché non
## la chiudi; non sta sul livello del tavolo, così non riparte dall'inizio a ogni ridisegno.
func _rettangolo_cronistoria() -> Rect2:
	return Rect2(504, 90, 432, 660)


func _apri_cronistoria() -> void:
	if _cronistoria_grande != null:
		return
	var r := _rettangolo_cronistoria()
	_cronistoria_grande = Control.new()
	_cronistoria_grande.position = r.position
	_cronistoria_grande.size = r.size
	_cronistoria_grande.mouse_filter = Control.MOUSE_FILTER_STOP
	var fondo := Piano3D.pannello_scuro(Rect2(Vector2.ZERO, r.size), Stile.OTTONE_SCURO, 0.97)
	_cronistoria_grande.add_child(fondo)
	var titolo := _testo("Cronistoria della partita", Stile.TESTO_L, Stile.OTTONE_CHIARO)
	titolo.add_theme_font_override("font", Stile.TITOLO)
	titolo.position = Vector2(26, 6)
	_cronistoria_grande.add_child(titolo)
	var chiudi := Button.new()
	chiudi.text = "Chiudi ×"
	chiudi.flat = true
	chiudi.focus_mode = Control.FOCUS_NONE
	chiudi.position = Vector2(r.size.x - 96, 6)
	chiudi.size = Vector2(86, 26)
	chiudi.add_theme_color_override("font_color", Stile.TAVOLO_TESTO_TENUE)
	chiudi.add_theme_color_override("font_hover_color", Stile.OTTONE_CHIARO)
	chiudi.pressed.connect(_chiudi_cronistoria)
	_cronistoria_grande.add_child(chiudi)
	_scorri_grande = ScrollContainer.new()
	_scorri_grande.position = Vector2(22, 40)
	_scorri_grande.size = r.size - Vector2(30, 50)
	_scorri_grande.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scorri_grande.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	_cronistoria_grande.add_child(_scorri_grande)
	_righe_grandi = VBoxContainer.new()
	_righe_grandi.add_theme_constant_override("separation", 2)
	_righe_grandi.custom_minimum_size = Vector2(r.size.x - 64, 0)
	_scorri_grande.add_child(_righe_grandi)
	_voci_grandi = 0
	_giro_grande = -1
	_sopra.add_child(_cronistoria_grande)
	_cronistoria_aperta_vista = true
	_aggiorna_cronistoria_grande()


func _chiudi_cronistoria() -> void:
	if _cronistoria_grande != null:
		_cronistoria_grande.queue_free()
	_cronistoria_grande = null
	_righe_grandi = null
	_scorri_grande = null


## Aggiunge le voci nuove; se eri in fondo all'elenco, resta in fondo.
func _aggiorna_cronistoria_grande() -> void:
	if _cronistoria_grande == null or _righe_grandi == null:
		return
	var voci := _cronistoria.voci
	if _voci_grandi > voci.size():
		for f in _righe_grandi.get_children():
			f.queue_free()
		_voci_grandi = 0
		_giro_grande = -1
	if _voci_grandi == voci.size():
		return
	var barra := _scorri_grande.get_v_scroll_bar()
	var in_fondo := _voci_grandi == 0 or barra.value + barra.page >= barra.max_value - 4.0
	var largo := _righe_grandi.custom_minimum_size.x
	for i in range(_voci_grandi, voci.size()):
		var voce: Dictionary = voci[i]
		if int(voce.get("giro", 0)) != _giro_grande:
			_giro_grande = int(voce.get("giro", 0))
			var giro := _testo("Giro %d" % _giro_grande, Stile.TESTO_L,
					Stile.OTTONE)
			giro.add_theme_font_override("font", Stile.TITOLO)
			giro.custom_minimum_size = Vector2(largo, 26)
			_righe_grandi.add_child(giro)
		_righe_grandi.add_child(_riga_grande(voce, largo))
	_voci_grandi = voci.size()
	if in_fondo:
		_scorri_in_fondo.call_deferred()


func _scorri_in_fondo() -> void:
	await get_tree().process_frame
	if _scorri_grande != null:
		_scorri_grande.scroll_vertical = int(_scorri_grande.get_v_scroll_bar().max_value)


## Il combattimento del tuo turno è saltato perché nessuna creatura poteva attaccare: lo si dice per qualche
## secondo su un pannello al centro del tavolo (resta anche nella cronistoria).
const DURATA_AVVISO_COMBATTIMENTO_MS := 8000


## Da quanti millisecondi c'è l'ultimo avviso; oltre la durata se non ce n'è nessuno.
func _eta_avviso_combattimento() -> int:
	var voce := _cronistoria.ultimo_avviso()
	return DURATA_AVVISO_COMBATTIMENTO_MS + 1 if voce.is_empty() else Time.get_ticks_msec() - int(voce.get("ms", 0))


func _avviso_combattimento() -> void:
	if _eta_avviso_combattimento() > DURATA_AVVISO_COMBATTIMENTO_MS:
		return
	var voce := _cronistoria.ultimo_avviso()
	var r := Rect2(485, 248, 470, 22)
	var scritte_prima := _scritte.size()
	var fondo := Piano3D.pannello_scuro(r, Stile.TAVOLO_FILO, 0.94, Stile.RAGGIO, false)
	_livello.add_child(fondo)
	_fisso(fondo)
	var t := _riquadro(String(voce.get("testo", "")), r.position + Vector2(12, 2), r.size - Vector2(16, 4), Stile.TESTO_S, _c_testo())
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_avvisi_combattimento_disegnati += 1
	_scritte.resize(scritte_prima)
	_ridisegna_tra(DURATA_AVVISO_COMBATTIMENTO_MS + 100)


## Riquadro al centro: una magia o un'abilità di un avversario ha preso di mira te o una tua carta. Non ferma
## il gioco: resta finché premi OK. Se Forge ti chiede di scegliere qualcosa sul tavolo (bersagli, attacchi,
## blocchi) si toglie da solo per non coprire le scelte; se c'è una finestra di scelta aspetta che finisca.
func _rettangolo_riquadro() -> Rect2:
	return Rect2(420, 250, 600, 372)


func _riquadro_bersaglio() -> void:
	_riquadro_area = Rect2()
	if stato.miei.is_empty():
		return
	if stato.scelta_sul_tavolo() or _in_dichiarazione_attacchi() or _in_dichiarazione_blocchi():
		_cronistoria.chiudi_tutti()
		return
	if not stato.richiesta.is_empty():
		return
	var r := _cronistoria.riquadro_attuale()
	if r.is_empty():
		return
	var area := _rettangolo_riquadro()
	# Il riquadro sta sopra le carte di proposito: le sue scritte non vanno nel controllo «scritta sopra una carta»
	var scritte_prima := _scritte.size()
	_riquadro_area = area
	_livello.add_child(_fondo_finestra(area))
	var bordo := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.TRANSPARENT
	sb.border_color = Stile.ROSA
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(Stile.RAGGIO_FINESTRA_3D)
	bordo.add_theme_stylebox_override("panel", sb)
	bordo.position = area.position
	bordo.size = area.size
	bordo.mouse_filter = Control.MOUSE_FILTER_STOP  # i clic sul riquadro non arrivano alle carte sotto
	_livello.add_child(bordo)
	_fisso(bordo)
	var chi := _parola(stato.giocatore(int(r["chi"])).get("Name"), "Un avversario")
	var carte: Array = r.get("carte", [])
	var cosa := "una tua carta" if carte.size() == 1 else "%d tue carte" % carte.size()
	if r.get("te", false):
		cosa = "te" if carte.is_empty() else "te e " + cosa
	var titolo := _testo("%s ha preso di mira %s" % [chi, cosa], Stile.TESTO_L, Stile.TAVOLO_TESTO_FORTE)
	titolo.add_theme_font_override("font", Stile.TITOLO)
	titolo.position = area.position + Vector2(26, 16)
	_livello.add_child(titolo)
	_fisso(titolo)
	if _cronistoria.riquadri.size() > 1:
		var conta := _testo("1 di %d" % _cronistoria.riquadri.size(), Stile.TESTO_S, _c_tenue())
		conta.position = area.position + Vector2(area.size.x - 76, 19)
		_livello.add_child(conta)
	var misura := Vector2(150, 210)
	var y := area.position.y + 54
	var fonte := int(r["fonte"])
	var s := stato.stato_carta(fonte)
	var vista_fonte := CartaVista.dorso(misura) if s.is_empty() else _faccia(s, misura)
	vista_fonte.position = Vector2(area.position.x + 26, y)
	if not s.is_empty():
		_zoom_su(vista_fonte, fonte)
	_livello.add_child(vista_fonte)
	# Freccia rosa dalla carta dell'IA al bersaglio
	var freccia := Polygon2D.new()
	var x0 := area.position.x + 26 + misura.x + 8
	var ym := y + misura.y / 2
	freccia.polygon = PackedVector2Array([Vector2(x0, ym - 3), Vector2(x0 + 18, ym - 3), Vector2(x0 + 18, ym - 10),
			Vector2(x0 + 30, ym), Vector2(x0 + 18, ym + 10), Vector2(x0 + 18, ym + 3), Vector2(x0, ym + 3)])
	freccia.color = Stile.ROSA
	_livello.add_child(freccia)
	var x_bersaglio := x0 + 38
	if not carte.is_empty():
		var b := int(carte[0])
		var sb2 := stato.stato_carta(b)
		var vista_b := CartaVista.dorso(misura) if sb2.is_empty() else _faccia(sb2, misura)
		vista_b.position = Vector2(x_bersaglio, y)
		if not sb2.is_empty():
			_zoom_su(vista_b, b)
		_livello.add_child(vista_b)
		var dove := String(stato.carta(b).get("Zone", ""))
		if dove != String(r["zone"].get(b, "")) and Cronistoria.DOVE.has(dove):
			var striscia := _riquadro("ora " + String(Cronistoria.DOVE[dove]).trim_prefix("finita ").trim_prefix("tornata "),
					Vector2(x_bersaglio + 6, y + misura.y - 34), Vector2(misura.x - 12, 24), Stile.TESTO_S,
					Stile.TAVOLO_TESTO)
			var st_s := StyleBoxFlat.new()
			st_s.bg_color = Color(Stile.TAVOLO_INCHIOSTRO, 0.9)
			st_s.set_corner_radius_all(Stile.RAGGIO_CARTA)
			striscia.add_theme_stylebox_override("normal", st_s)
			striscia.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			striscia.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	else:
		var te := _foglietto(Rect2(Vector2(x_bersaglio, y), misura))
		_livello.add_child(te)
		var scritta := _riquadro("Te\n\nvita %d" % _numero(stato.giocatore(stato.io()).get("Life")),
				Vector2(x_bersaglio + 20, y + 40), misura - Vector2(30, 60), Stile.TESTO_L, _c_testo())
		scritta.add_theme_font_override("font", Stile.TITOLO)
	# Il foglio: cosa fa, a chi, com'è finita
	var foglio_r := Rect2(Vector2(x_bersaglio + misura.x + 16, y), Vector2(area.end.x - (x_bersaglio + misura.x + 16) - 26, misura.y))
	_livello.add_child(_foglietto(foglio_r))
	var nome_fonte := _parola(s.get("Name"), "Una carta coperta")
	var come: String = {"lancia": "lanciata da %s", "attiva": "abilità attivata da %s", "innesca": "abilità innescata di %s"} \
			.get(String(r.get("verbo", "lancia")), "di %s") % chi
	var bersagli: Array = []
	for c in carte:
		bersagli.append(_parola(stato.stato_carta(int(c)).get("Name"), "una tua carta"))
	if r.get("te", false):
		bersagli.append("te")
	var nome_l := _testo(nome_fonte, Stile.TESTO_S, Stile.OTTONE_CHIARO)
	nome_l.add_theme_font_override("font", Stile.CARATTERE_FORTE)
	nome_l.position = foglio_r.position + Vector2(18, 8)
	nome_l.size = Vector2(foglio_r.size.x - 26, 20)
	nome_l.clip_text = true
	nome_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_livello.add_child(nome_l)
	var corpo := _riquadro("%s\n\nBersaglio: %s" % [come, ", ".join(bersagli)], foglio_r.position + Vector2(18, 28),
			Vector2(foglio_r.size.x - 26, 100), Stile.TESTO_S, _c_testo())
	corpo.add_theme_constant_override("line_spacing", int(20.0 - Stile.CARATTERE.get_height(Stile.TESTO_S)))
	var esito := _riquadro(Cronistoria.esito_riquadro(r, stato), foglio_r.position + Vector2(18, 142),
			Vector2(foglio_r.size.x - 26, 66), Stile.TESTO_S, _c_rosso())
	esito.add_theme_constant_override("line_spacing", int(20.0 - Stile.CARATTERE.get_height(Stile.TESTO_S)))
	var nota := _riquadro("Il gioco va avanti mentre leggi.\nSe Forge ti chiede di scegliere sul tavolo, questo riquadro si toglie.",
			Vector2(area.position.x + 26, area.end.y - 66), Vector2(360, 44), Stile.TESTO_S, _c_tenue())
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pulsante("OK", Vector2(area.end.x - 176, area.end.y - 66), Vector2(150, 44), Stile.TESTO_L, true, true, _chiudi_riquadro)
	_scritte.resize(scritte_prima)
	_riquadri_disegnati += 1


## Testo dell'abilità che si sta pagando se la sua condizione adesso non è soddisfatta (il ponte lo manda nel
## prompt come pagamento.condizione), altrimenti "".
func _condizione_pagamento(anche_fuori_turno := false) -> String:
	if not (anche_fuori_turno or stato.tocca_a_me()) or not (stato.prompt.get("pagamento") is Dictionary):
		return ""
	return _parola(stato.prompt.get("pagamento", {}).get("condizione"))


## Prova del 16/12/2026: Spinerock Knoll attivata due volte senza i 7 danni. L'avviso c'era solo nel foglietto a
## destra e non si notava: adesso compare anche al centro, nel riquadro rosa (come «ti ha preso di mira»), con
## «Lascia stare» in giallo. Non blocca: puoi comunque pagare toccando le terre o con «Paga lo stesso».
## Rettangolo più basso del riquadro del bersaglio, nello stesso punto (quello resta sopra il tavolo già oggi).
func _rettangolo_avviso_condizione() -> Rect2:
	var r := _rettangolo_riquadro()
	return Rect2(r.position, Vector2(r.size.x, 236))


## «prova»: disegna anche se non tocca a te (la prova lo chiama a partita finita).
func _avviso_condizione_al_centro(prova := false) -> void:
	var condizione := _condizione_pagamento(prova)
	if condizione == "" or not stato.richiesta.is_empty() or _riquadro_area.has_area():
		return
	var etichette := _etichette()
	var area := _rettangolo_avviso_condizione()
	var scritte_prima := _scritte.size()
	_livello.add_child(_fondo_finestra(area))
	var bordo := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.TRANSPARENT
	sb.border_color = Stile.ROSA
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(Stile.RAGGIO_FINESTRA_3D)
	bordo.add_theme_stylebox_override("panel", sb)
	bordo.position = area.position
	bordo.size = area.size
	bordo.mouse_filter = Control.MOUSE_FILTER_STOP
	_livello.add_child(bordo)
	_fisso(bordo)
	var titolo := _testo("Adesso non farà nulla", Stile.TESTO_L, Stile.TAVOLO_TESTO_FORTE)
	titolo.add_theme_font_override("font", Stile.TITOLO)
	titolo.position = area.position + Vector2(26, 16)
	_livello.add_child(titolo)
	_fisso(titolo)
	var foglio_r := Rect2(area.position + Vector2(26, 54), Vector2(area.size.x - 52, 110))
	_livello.add_child(_foglietto(foglio_r))
	var corpo := _riquadro("La condizione di questa abilità adesso non è soddisfatta: se paghi spendi il mana e non succede niente.\n«%s»" % condizione,
			foglio_r.position + Vector2(18, 4), foglio_r.size - Vector2(24, 8), Stile.TESTO_S, _c_rosso())
	corpo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var annulla: Dictionary = stato.pulsanti.get("annulla", {})
	var ok: Dictionary = stato.pulsanti.get("ok", {})
	var y := area.end.y - 58
	if _parola(annulla.get("testo")) != "":
		_pulsante(etichette["annulla"], Vector2(area.end.x - 196, y), Vector2(170, 44), Stile.TESTO_L,
				bool(annulla.get("attivo", false)), true, _premi.bind("annulla"))
	if _parola(ok.get("testo")) != "":
		_pulsante("Paga lo stesso", Vector2(area.end.x - 376, y + 6), Vector2(164, 34), 13,
				bool(ok.get("attivo", false)), false, _premi.bind("ok"))
	_scritte.resize(scritte_prima)
	_avvisi_condizione_disegnati += 1


func _chiudi_riquadro() -> void:
	_cronistoria.chiudi_riquadro()
	_da_ridisegnare = true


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


## Dove sta l'avviso di Forge: nel centro vuoto del tavolo, al posto della pila oppure subito sopra se la pila c'è.
## Cresce verso l'alto, così non copre mai le creature (prova a 4 del 23/12/2026).
static func rettangolo_avviso(alto: float, con_pila: bool) -> Rect2:
	var fondo := PILA_3D.position.y - 8.0 if con_pila else PILA_3D.end.y
	return Rect2(460, fondo - alto - 16.0, 520, alto + 16.0)


## Messaggio informativo di Forge, al centro per qualche secondo.
func _avviso() -> void:
	if Time.get_ticks_msec() > _avviso_fino or _ultimo_avviso == "":
		return
	# Centrato, su un fondo scuro e alto quanto serve: il 23/12/2026 il responsabile non ha visto perché Forge
	# rifiutava il suo blocco (una riga piccola, tagliata, senza fondo)
	var largo := rettangolo_avviso(0, false).size.x - 32.0
	# 8 in più: la Label aggiunge qualche punto fra le righe, e senza spazio taglia l'ultima
	var alto := minf(Stile.CARATTERE.get_multiline_string_size(_ultimo_avviso, HORIZONTAL_ALIGNMENT_CENTER, largo,
			Stile.TESTO_M).y + 8.0, AVVISO_ALTO_MAX)
	# Mentre si blocca la pila non è disegnata e _pila_mostrata è null (23/12/2026: il rifiuto del blocco non compariva)
	var area := rettangolo_avviso(alto, _pila_mostrata is Array and not _pila_mostrata.is_empty())
	_livello.add_child(Piano3D.pannello_scuro(area, Stile.TAVOLO_DANNO))
	var riga := _riquadro(_ultimo_avviso, area.position + Vector2(16, 8), Vector2(largo, alto), Stile.TESTO_M, Stile.TAVOLO_TESTO_FORTE)
	riga.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	riga.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	riga.tooltip_text = _ultimo_avviso
	if _prova and alto < AVVISO_ALTO_MAX and riga.get_visible_line_count() < riga.get_line_count():
		_scritte_sbagliate["avviso"] = "l'avviso di Forge è tagliato: «%s»" % _ultimo_avviso
	riga.mouse_filter = Control.MOUSE_FILTER_STOP


## Riquadro per le richieste bloccanti: scelte da un elenco, sì/no, divisione del danno.
func _finestra_richiesta() -> void:
	var r := stato.richiesta
	var numero := int(r.get("richiesta", -1))
	if numero != _richiesta_corrente:
		_richiesta_corrente = numero
		_filtro_richiesta = ""
		_cerca_attiva = false
		_scelte_richiesta = []
		for i in r.get("predefinite", []):
			_scelte_richiesta.append(int(i))
		_danni = []
		for x in r.get("proposta", []):
			_danni.append(int(x))
		_testo_scritto = _parola(r.get("iniziale"))
		_scrivi_attivo = true
		_numero_libero = -1

	var velo := ColorRect.new()
	velo.color = Color(Stile.OMBRA, 0.6)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_STOP # il tavolo non si tocca finché non si risponde
	_livello.add_child(velo)
	# Fase 5 (mockup «Finestre di scelta»): finestra grande al centro, salvo la divisione del danno
	var grande := String(r.get("tipo")) != "assegnaDanno"

	# Il fondo si allarga con il riquadro
	var riquadro := Panel.new()
	riquadro.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var fondo_f := _fondo_finestra(Rect2())
	fondo_f.set_anchors_preset(Control.PRESET_FULL_RECT)
	riquadro.add_child(fondo_f)
	# Numeri e domande sì/no occupano meno posto: finestra più bassa, sempre centrata
	var bassa := grande and String(r.get("tipo")) == "richiesta" and _forma_richiesta(r) in ["numero", "domanda", "scrivi"]
	riquadro.position = Vector2(340, 270) if bassa else (Vector2(340, 160) if grande else Vector2(440, 210))
	riquadro.size = Vector2(760, 360) if bassa else (Vector2(760, 580) if grande else Vector2(560, 440))
	# Scelta di X con il mana che puoi pagare (ManaPerX del ponte): due righe e «Il massimo» in più
	if bassa and _forma_richiesta(r) == "numero" and r.get("mana") is Dictionary:
		riquadro.size.y += 70.0
		riquadro.position.y -= 35.0
	# Carte solo da vedere («Ho visto»): finestra grande quanto il contenuto, con le carte più grandi
	# (prova del 09/12/2026: finestra enorme e vuota con le carte piccole in un angolo)
	if grande and String(r.get("tipo")) == "richiesta" and _forma_richiesta(r) == "rivela" \
			and r.get("opzioni", []).size() <= CARTE_DA_VEDERE_IN_FILA:
		riquadro.size = _misura_rivela(r)
		riquadro.position = (Vector2(LARGHEZZA, 900) - riquadro.size) / 2.0
	# Divisioni (mana, danni, segnalini): finestra alta quanto le righe, non 580 quasi vuota (prova del 10/12/2026)
	if String(r.get("tipo")) == "dividi":
		var solo_mana := _divisione_di_mana(r)
		riquadro.size = Vector2(560 if solo_mana else 760, (26 if r.get("carta") != null else 0) + 36 + 34 + _altezza_righe_dividi(r) + 30 + 8 + 52)
		riquadro.position = (Vector2(LARGHEZZA, ALTEZZA) - riquadro.size) / 2.0
	# Divisione del danno fra i bloccanti: alta quanto le righe, non 440 mezza vuota (foto del 22/12/2026)
	if String(r.get("tipo")) == "assegnaDanno":
		riquadro.size.y = _altezza_danno(r)
		riquadro.position.y = (ALTEZZA - riquadro.size.y) / 2.0
	# Scelte a testo (modalità di una carta, opzioni di Forge): alta quanto il contenuto, non 580 quasi vuota
	# (seconda prova del 10/12/2026)
	if grande and String(r.get("tipo")) == "richiesta" and _forma_richiesta(r) == "testi":
		var dentro := riquadro.size.x - 48.0
		var alta := 36.0 + 21.0 + _altezza_testo(testo_forge(_parola(r.get("testo"))), 16, dentro) + 8.0 \
				+ minf(_altezza_elenco_testi(r.get("opzioni", []), dentro), ALTEZZA_ELENCO_TESTI) + 8.0 + 44.0 + 8.0
		riquadro.size.y = clampf(alta, 220.0, 580.0)
		riquadro.position.y = (ALTEZZA - riquadro.size.y) / 2.0
	_carta_che_chiede(r, riquadro)
	_livello.add_child(riquadro)

	var colonna := VBoxContainer.new()
	colonna.position = Vector2(24, 18)
	colonna.size = riquadro.size - Vector2(48, 36)
	colonna.add_theme_constant_override("separation", 8)
	riquadro.add_child(colonna)

	var titolo := testo_forge(_parola(r.get("titolo")))
	if r.get("carta") != null:
		var nome := _parola(stato.stato_carta(int(r.get("carta"))).get("Name"))
		if nome != "":
			titolo = nome if titolo == "" else "%s · %s" % [titolo, nome]
	if titolo != "":
		colonna.add_child(_testo(titolo, 13, Stile.OTTONE))
	match String(r.get("tipo")):
		"assegnaDanno":
			_contenuto_danno(r, colonna)
		"dividi":
			_contenuto_dividi(r, colonna)
		_:
			_contenuto_scelta(r, colonna)


## Prova del 10/12/2026 («come Arena»): la carta che sta causando la scelta, grande (quella dell'ingrandimento)
## a sinistra della finestra, con tutto il testo leggibile. È la carta della richiesta («carta») o, se manca,
## quella che Forge sta risolvendo («fonte», dal ponte). Finestra e carta insieme restano centrate.
const STACCO_CARTA_CHE_CHIEDE := 20.0
var _carta_che_chiede_vista := -1  # prova: l'ultima carta mostrata accanto a una finestra


func _carta_che_chiede(r: Dictionary, riquadro: Control) -> void:
	var id := _numero(r.get("carta"), -1)
	if id < 0 or stato.stato_carta(id).is_empty():
		id = _carta_comune_ordine(r) if String(r.get("tipo")) == "richiesta" else -1
	if id < 0 or stato.stato_carta(id).is_empty():
		id = _numero(r.get("fonte"), -1)
	if id < 0 or stato.stato_carta(id).is_empty():
		id = _carta_in_lancio()  # scelte mentre lanci (modalità, valore di X…): la carta che stai lanciando
	var s := stato.stato_carta(id) if id >= 0 else {}
	if s.is_empty():
		return
	var misura := CartaVista.DETTAGLIO
	var largo := misura.x + STACCO_CARTA_CHE_CHIEDE + riquadro.size.x
	if largo > LARGHEZZA - 16.0:
		return  # non c'è posto (non succede con le finestre di oggi): meglio la finestra intera
	var x := (LARGHEZZA - largo) / 2.0
	riquadro.position.x = x + misura.x + STACCO_CARTA_CHE_CHIEDE
	var y := clampf(riquadro.position.y + (riquadro.size.y - misura.y) / 2.0, 8.0, ALTEZZA - misura.y - 8.0)
	var vista := CartaVista.dettaglio(s)
	vista.position = Vector2(x, y)
	vista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_livello.add_child(vista)
	_carta_che_chiede_vista = id


## La tua carta che sta passando sulla pila: Forge l'ha già tolta dalla mano ma la mette nella pila solo a
## lancio finito (scelte di modalità, X, costi aggiuntivi). -1 se non c'è.
func _carta_in_lancio() -> int:
	var sulla_pila := {}
	for o in stato.pila():
		sulla_pila[_numero(o.get("SourceCard"), -1)] = true
	for c in _in_transito(stato.giocatori()):
		if not sulla_pila.has(c) and _numero(stato.carta(c).get("Controller"), -1) == stato.io() \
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
	if not stato.scelta_sul_tavolo() and _carte_fuori().is_empty():
		return
	var id := _numero(stato.prompt.get("carta"), -1)
	var s := stato.stato_carta(id) if id >= 0 else {}
	if s.is_empty():
		return
	var vista := CartaVista.dettaglio(s)
	vista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vista.scale = Vector2(0.75, 0.75)  # a sinistra, fra il ritratto di chi siede a sinistra e le ultime azioni
	vista.position = Vector2(16, 150)
	_livello.add_child(vista)
	_carte_scelta_mostrate += 1


## La misura della finestra compatta delle carte da vedere: le carte in una fila, il testo sopra, «Ho visto» sotto.
func _misura_rivela(r: Dictionary) -> Vector2:
	var n := maxi(1, r.get("opzioni", []).size())
	var largo := maxf(n * (MANO_GRANDE.x + 20.0) - 10.0, 420.0)
	var testo := testo_forge(_parola(r.get("testo")))
	var alto := 36.0 + 8.0 + (MANO_GRANDE.y + 10.0) + 8.0 + 44.0
	if testo != "":
		alto += ThemeDB.fallback_font.get_multiline_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, largo, 16).y + 14.0
	if _parola(r.get("titolo")) != "" or r.get("carta") != null:
		alto += 26.0
	return Vector2(largo + 48.0, alto)


## Una richiesta di Forge nella finestra al centro (mockup «Finestre di scelta», 08/12/2026).
## Forma decisa dalle opzioni: carte (con l'illustrazione, cercabili se sono tante), numero (− e +),
## testi lunghi (modalità), domande sì/no (si risponde con un clic). Carte solo da vedere: «Ho visto».
func _contenuto_scelta(r: Dictionary, colonna: VBoxContainer) -> void:
	var larghezza := colonna.size.x
	var domanda := _testo(testo_forge(_parola(r.get("testo"))), 16, _c_testo())
	domanda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	domanda.custom_minimum_size = Vector2(larghezza, 0)
	colonna.add_child(domanda)
	var minimo := int(r.get("min", 1))
	var massimo := int(r.get("max", 1))
	var opzioni: Array = r.get("opzioni", [])
	var forma := _forma_richiesta(r)
	_forma_vista = forma
	match forma:
		"domanda":
			_contenuto_domanda(r, colonna)
			return
		"numero":
			_contenuto_numero(r, colonna)
			return
		"ordina":
			_contenuto_ordine(r, colonna)
			return
		"sottoinsieme":
			_contenuto_sottoinsieme(r, colonna)
			return
		"scrivi":
			_contenuto_scrivi(r, colonna)
			return
	if forma in ["carte", "rivela"]:
		_contenuto_carte(r, colonna, forma == "rivela")
	else:
		_contenuto_testi(opzioni, colonna, massimo)
	if forma == "rivela":
		colonna.add_child(_pulsante_finestra("Ho visto", true, func() -> void: _rispondi([])))
		return
	var pronte := _scelte_richiesta.size() >= minimo and _scelte_richiesta.size() <= massimo
	var conta := "%d di %d" % [_scelte_richiesta.size(), massimo] if minimo == massimo \
			else "%d (da %d a %d)" % [_scelte_richiesta.size(), minimo, massimo]
	colonna.add_child(_pulsante_finestra("Conferma · " + conta, pronte, func() -> void: _rispondi(_scelte_richiesta.duplicate())))


## «domanda»: sì/no e scelte di Forge che si chiudono con un clic; «numero»: un valore da un intervallo;
## «rivela»: carte da guardare (niente da scegliere); «carte»: carte o giocatori; «testi»: tutto il resto.
## Fase 6: «sottoinsieme» (alcune voci di un elenco, in ordine), «scrivi» (testo o numero senza elenco).
func _forma_richiesta(r: Dictionary) -> String:
	var opzioni: Array = r.get("opzioni", [])
	if String(r.get("metodo")) == "order":
		var tutte := int(r.get("min", 0)) == opzioni.size() and int(r.get("max", 0)) == opzioni.size()
		return "ordina" if tutte else "sottoinsieme"
	if String(r.get("metodo")) == "showInputDialog" and opzioni.is_empty():
		return "scrivi"
	if String(r.get("metodo")) in ["confirm", "confirmWithCards", "showConfirmDialog", "showOptionDialog", "getAbilityToPlay"]:
		return "domanda"
	if int(r.get("max", 1)) == 0:
		return "rivela"
	if _numeri_opzioni(opzioni).size() >= 2:
		return "numero"
	var con_rif := 0
	for o in opzioni:
		if o.get("rif") is Dictionary:
			con_rif += 1
	return "carte" if con_rif > 0 and con_rif == opzioni.size() else "testi"


## Indici delle opzioni che sono numeri. Forge chiede un numero come elenco di numeri,
## a volte con una voce finale «Altro numero»: quella si ignora (i numeri arrivano già fino a 100).
func _numeri_opzioni(opzioni: Array) -> Array:
	var r: Array = []
	for i in opzioni.size():
		if _parola(opzioni[i].get("testo")).strip_edges().is_valid_int():
			r.append(i)
		elif i != opzioni.size() - 1:
			return []
	return r


func _contenuto_domanda(r: Dictionary, colonna: VBoxContainer) -> void:
	var coinvolte: Array = r.get("coinvolte", [])
	if not coinvolte.is_empty():
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 8)
		for c in coinvolte.slice(0, 7):
			fila.add_child(_cella_carta({"rif": {"rif": "carta", "id": int(c)}}, -1, false, false))
		colonna.add_child(fila)
	var opzioni: Array = r.get("opzioni", [])
	for i in opzioni.size():
		colonna.add_child(_tessera(_parola(opzioni[i].get("testo"), "?"), i in _scelte_richiesta, colonna.size.x,
				_rispondi.bind([i])))
	if int(r.get("min", 1)) == 0:
		# Prova a 4 del 13/12/2026 (War Room): «Che cosa vuoi fare con questa carta?» non si poteva chiudere.
		# Con «una o nessuna» Forge accetta la risposta vuota: l'abilità non si attiva e torni alla priorità.
		var pulsanti := HBoxContainer.new()
		pulsanti.alignment = BoxContainer.ALIGNMENT_END
		pulsanti.custom_minimum_size = Vector2(colonna.size.x, 0)
		pulsanti.add_child(_pulsante_secondario("Annulla", func() -> void: _rispondi([])))
		colonna.add_child(pulsanti)


func _contenuto_numero(r: Dictionary, colonna: VBoxContainer) -> void:
	var opzioni: Array = r.get("opzioni", [])
	var numeri := _numeri_opzioni(opzioni)
	# Fase 6: con «altroNumero» l'ultima voce è «Altro…» di Forge e il numero può superare l'elenco
	var altro := bool(r.get("altroNumero", false))
	if _numero_libero < 0 and (_scelte_richiesta.is_empty() or not int(_scelte_richiesta[0]) in numeri):
		_scelte_richiesta = [numeri[0]]
	var posto := numeri.find(int(_scelte_richiesta[0]))
	var valore := _valore_numero()
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 24)
	fila.custom_minimum_size = Vector2(colonna.size.x, 120)
	var meno := _pulsante_finestra("−", posto > 0 or _numero_libero >= 0, func() -> void: _sposta_numero(-1))
	meno.custom_minimum_size = Vector2(64, 64)
	meno.add_theme_font_size_override("font_size", 30)
	meno.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fila.add_child(meno)
	if altro:
		# Si può anche scrivere il numero con la tastiera
		var campo := _campo_numero(str(valore))
		campo.text_changed.connect(func(t: String) -> void:
			if t.strip_edges().is_valid_int() and not t.strip_edges().begins_with("-") and not t.strip_edges().begins_with("+"):
				_imposta_numero(clampi(int(t.strip_edges()), _valore_opzione(numeri[0]), NUMERO_MASSIMO))
				if is_instance_valid(_conferma_scritta):
					_conferma_scritta.text = "Conferma · %d" % _valore_numero()
					_conferma_scritta.disabled = not numero_pagabile(r.get("mana"), _valore_numero())
				if is_instance_valid(_riga_mana) and r.get("mana") is Dictionary:
					var righe := righe_mana(r.get("mana"), _valore_numero())
					_riga_mana.text = righe["scelta"]
					_riga_mana.add_theme_color_override("font_color", Stile.PENNA_ROSSA_CHIARA if righe["troppo"] else _c_tenue()))
		fila.add_child(campo)
	else:
		var cifra := _testo(str(valore), 56, _c_testo())
		cifra.custom_minimum_size = Vector2(140, 80)
		cifra.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cifra.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fila.add_child(cifra)
	var piu := _pulsante_finestra("+", posto < numeri.size() - 1 or (altro and valore < NUMERO_MASSIMO),
			func() -> void: _sposta_numero(1))
	piu.custom_minimum_size = Vector2(64, 64)
	piu.add_theme_font_size_override("font_size", 30)
	piu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fila.add_child(piu)
	colonna.add_child(fila)
	var limiti := _testo("da %s in su: scrivi il numero o usa − e +" % _parola(opzioni[numeri[0]].get("testo")) if altro \
			else "da %s a %s" % [_parola(opzioni[numeri[0]].get("testo")), _parola(opzioni[numeri[-1]].get("testo"))],
			13, _c_tenue())
	limiti.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	limiti.custom_minimum_size = Vector2(colonna.size.x, 0)
	colonna.add_child(limiti)
	var mana: Dictionary = r.get("mana") if r.get("mana") is Dictionary else {}
	if not mana.is_empty():
		var righe := righe_mana(mana, valore)
		var disponibile := _testo(righe["disponibile"], 15, _c_testo())
		disponibile.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		disponibile.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		disponibile.custom_minimum_size = Vector2(colonna.size.x, 0)
		colonna.add_child(disponibile)
		_riga_mana = _testo(righe["scelta"], 14, Stile.PENNA_ROSSA_CHIARA if righe["troppo"] else _c_tenue())
		_riga_mana.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_riga_mana.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_riga_mana.custom_minimum_size = Vector2(colonna.size.x, 0)
		colonna.add_child(_riga_mana)
	var pulsanti := HBoxContainer.new()
	pulsanti.alignment = BoxContainer.ALIGNMENT_END
	pulsanti.add_theme_constant_override("separation", 12)
	pulsanti.custom_minimum_size = Vector2(colonna.size.x, 0)
	if not mana.is_empty() and _numero(mana.get("puoi")) > 0 and _numero(mana.get("puoi")) != valore:
		var massimo := _numero(mana.get("puoi"))
		pulsanti.add_child(_pulsante_secondario("Il massimo · %d" % massimo, func() -> void:
			_imposta_numero(massimo)
			_da_ridisegnare = true))
	if int(r.get("min", 1)) == 0:
		# «Uno o nessuno» di Forge: senza numero la magia o l'abilità si annulla
		pulsanti.add_child(_pulsante_secondario("Annulla", func() -> void: _rispondi([])))
	# Prova sulla 0.7.0-alpha.18 (Magmaquake): un X che non si può pagare non si conferma
	_conferma_scritta = _pulsante_finestra("Conferma · %d" % valore, numero_pagabile(mana, valore), _conferma_numero)
	pulsanti.add_child(_conferma_scritta)
	colonna.add_child(pulsanti)


const NUMERO_MASSIMO := 999
const NOMI_COLORI := {"W": "bianco", "U": "blu", "B": "nero", "R": "rosso", "G": "verde", "C": "incolore"}
## Prova a 4 del 13/12/2026 (Leyline Tyrant): Forge accende «Auto» solo se il mana che hai basta a pagare il costo.
## Spento voleva dire «non hai abbastanza mana», ma non lo diceva nessuno.
## «Auto» spento (Forge lo accende solo se il mana basta), con le scritte vere dei pulsanti.
static func avviso_senza_mana(ok: String, annulla: String) -> String:
	return "«%s» è spento: con il mana che hai adesso il costo non si può pagare. Se non hai altro modo, premi «%s»." % [ok, annulla]


## Prova sulla 0.7.0-alpha.20: Spinerock Knoll attivata senza i 7 danni. Attivarla è legale (Forge controlla la
## condizione solo quando l'abilità si risolve), ma adesso pagando non succederebbe nulla: lo si dice prima.
static func avviso_condizione(abilita: String, annulla: String) -> String:
	return "Attenzione: la condizione di questa abilità adesso non è soddisfatta, quindi pagando non succederà nulla.\n«%s»\nPer non attivarla premi «%s»." % [abilita, annulla]


## Prova sulla 0.7.0-alpha.20 (15/12/2026): «OK» e «Annulla» di Forge non dicono che cosa fanno («Annulla» per
## non pagare un costo facoltativo, «OK» per non bloccare). Qui si sceglie la scritta che dice l'azione vera;
## il pulsante fa sempre la stessa cosa (al ponte va comunque «ok» o «annulla»).
## «c»: pagamento (dal prompt: tipo, condizione), priorita, pila, attacco_contro, attacco, miei_attaccanti,
## blocchi, miei_bloccanti.
static func etichette_pulsanti(ok: String, annulla: String, c: Dictionary) -> Dictionary:
	var r := {"ok": ok, "annulla": annulla}
	var pagamento: Dictionary = c.get("pagamento", {}) if c.get("pagamento") is Dictionary else {}
	if ok == "Auto":
		r["ok"] = "Paga in automatico"
		if annulla == "Annulla":
			match String(pagamento.get("tipo", "")):
				"effetto":
					r["annulla"] = "Non pagare"
				"magia":
					r["annulla"] = "Annulla il lancio"
				"abilita":
					r["annulla"] = "Lascia stare" if String(pagamento.get("condizione", "")) != "" else "Annulla l'attivazione"
		return r
	if c.get("attacco", false):
		if ok == "OK":
			r["ok"] = "Attacca" if int(c.get("miei_attaccanti", 0)) > 0 else "Non attaccare"
		if annulla == "Alpha Strike":
			r["annulla"] = "Attacca con tutte"
		elif annulla == "Ritira":
			r["annulla"] = "Ritira tutte"
		return r
	if c.get("blocchi", false):
		if ok == "OK":
			r["ok"] = "Blocca" if int(c.get("miei_bloccanti", 0)) > 0 else "Non bloccare"
		return r
	if c.get("priorita", false) and ok == "OK":
		if c.get("attacco_contro", false):
			r["ok"] = "Vai ai blocchi"
		elif int(c.get("pila", 0)) > 0:
			r["ok"] = "Risolvi"
		else:
			r["ok"] = String(c.get("prossimo", "Avanti"))
			# Nell'ultima fase i due pulsanti direbbero la stessa cosa: ne resta uno
			if r["ok"] == FINE_TURNO and annulla == "Concludi il turno":
				r["annulla"] = ""
		return r
	if annulla == "Annulla":
		match String(c.get("annullare", "")):
			"effetto":
				# Un effetto facoltativo che si sta risolvendo (Hazoret's Monument: «puoi scartare una carta»)
				r["annulla"] = "Salta"
				for parola in RINUNCE:
					if String(c.get("testo", "")).contains(parola):
						r["annulla"] = RINUNCE[parola]
			"magia":
				r["annulla"] = "Annulla il lancio"
	return r


const FINE_TURNO := "Fine turno"
## Come si dice no a un effetto facoltativo, secondo che cosa chiede Forge.
const RINUNCE := {"scarta": "Non scartare", "acrifica": "Non sacrificare", "esilia": "Non esiliare"}


## Il nome del passo in cui si va con il pulsante principale, quando la pila è vuota (prova del responsabile del
## 23/12/2026: «Passa, vai avanti» non diceva niente). «attacco_possibile»: hai creature che possono attaccare.
static func prossimo_passo(fase: String, mio_turno: bool, attacco_possibile: bool, attaccanti: bool) -> String:
	if fase == "COMBAT_DECLARE_ATTACKERS" and attaccanti:
		return "Vai ai blocchi"
	if fase == "COMBAT_DECLARE_BLOCKERS" and attaccanti:
		return "Vai ai danni"
	if mio_turno and fase in ["MAIN1", "COMBAT_BEGIN"] and attacco_possibile:
		return "Vai all'attacco"
	if mio_turno and fase == "MAIN2":
		return FINE_TURNO
	return "Avanti"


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


## L'ultima frase delle istruzioni di attacco e blocco, secondo la scritta del pulsante principale.
static func frase_conferma(ok: String) -> String:
	match ok:
		"Non bloccare":
			return "Se non vuoi bloccare premi «Non bloccare»."
		"Non attaccare":
			return "Se non vuoi attaccare premi «Non attaccare»."
	return "Poi premi «%s»." % ok


## Le scritte dei due pulsanti in questo momento (etichette_pulsanti con lo stato della partita).
func _etichette() -> Dictionary:
	var priorita := _parola(stato.prompt.get("testo")).begins_with("Priorità:")
	var fase := _parola(stato.partita().get("Phase"))
	var c := {
		"pagamento": stato.prompt.get("pagamento", {}),
		"annullare": _parola(stato.prompt.get("annullare")),
		"testo": _parola(stato.prompt.get("testo")),
		"priorita": priorita,
		"prossimo": prossimo_passo(fase, _numero(stato.partita().get("PlayerTurn"), -1) == stato.io(),
				_posso_attaccare(), _qualcuno_attacca()),
		"pila": stato.pila().size(),
		"attacco_contro": _attacco_contro_di_me_aperto(),
		"attacco": _in_dichiarazione_attacchi(),
		"miei_attaccanti": _miei_attaccanti().size(),
		"blocchi": _in_dichiarazione_blocchi() and not priorita,
		"miei_bloccanti": _miei_bloccanti().size(),
	}
	return etichette_pulsanti(_parola(stato.pulsanti.get("ok", {}).get("testo")),
			_parola(stato.pulsanti.get("annulla", {}).get("testo")), c)


## Il pagamento è aperto («Auto» fra i pulsanti) ma Forge non trova il mana per pagarlo da solo.
static func senza_pagamento_automatico(pulsanti: Dictionary) -> bool:
	var ok: Dictionary = pulsanti.get("ok", {}) if pulsanti.get("ok") is Dictionary else {}
	return _parola(ok.get("testo")) == "Auto" and ok.get("attivo") != true


## Il numero scelto si può pagare con il mana che hai (sempre vero senza il calcolo del ponte).
static func numero_pagabile(mana: Variant, valore: int) -> bool:
	return not (mana is Dictionary) or (mana as Dictionary).is_empty() or valore <= _numero(mana.get("puoi"))


## Le righe sul mana di una scelta di X (dal ponte, ManaPerX): quanto puoi ancora pagare, quanto paghi e che cosa
## ottieni. Prova a 4 del 13/12/2026: con Leyline Tyrant Forge proponeva numeri che non potevi pagare.
static func righe_mana(mana: Dictionary, valore: int) -> Dictionary:
	var colore := _parola(mana.get("colore"))
	var nome := ("mana " + String(NOMI_COLORI.get(colore, ""))).strip_edges() if colore != "" else "mana"
	var puoi := _numero(mana.get("puoi"))
	var riserva := _numero(mana.get("riserva"))
	var troppo := valore > puoi
	# X di una magia che stai lanciando (prova sulla 0.7.0-alpha.18, Magmaquake {X}{R}{R}): il ponte manda il
	# massimo di X già tolta la parte fissa del costo e il mana che per questa magia non vale
	if mana.has("fisso"):
		var fisso := _parola(mana.get("fisso"))
		var oltre := (" (paghi anche %s)" % fisso) if fisso != "" else ""
		var riga_x := "Con il mana che hai X può valere al massimo %d%s." % [puoi, oltre]
		var scelta_x := ""
		if troppo:
			scelta_x = "Con X = %d non riusciresti a pagare: il massimo è %d." % [valore, puoi]
		else:
			scelta_x = ("Paghi X = %d" % valore) + ((" più %s." % fisso) if fisso != "" else ".")
		return {"disponibile": riga_x, "scelta": scelta_x, "troppo": troppo, "massimo": puoi}
	var disponibile := "Puoi pagare ancora al massimo %d %s" % [puoi, nome]
	if riserva > 0:
		disponibile += " (%d già nella tua riserva)" % riserva
	disponibile += "."
	var scelta := ""
	if troppo:
		scelta = "Con %d non riuscirai a pagare: il massimo è %d." % [valore, puoi]
	elif valore == 0:
		scelta = "Con 0 non paghi niente: X vale 0."
	else:
		scelta = "Paghi %d %s" % [valore, nome]
		var effetto := _parola(mana.get("effetto"))
		scelta += (": X = %d per «%s»" % [valore, effetto]) if effetto != "" else "."
	return {"disponibile": disponibile, "scelta": scelta, "troppo": troppo, "massimo": puoi}


func _valore_opzione(i: int) -> int:
	return int(_parola(stato.richiesta.get("opzioni", [])[i].get("testo")))


## Il numero scelto: quello oltre l'elenco («Altro…») o quello dell'opzione scelta.
func _valore_numero() -> int:
	if _numero_libero >= 0:
		return _numero_libero
	return _valore_opzione(int(_scelte_richiesta[0]))


## Sceglie un valore: un'opzione dell'elenco se c'è, altrimenti «Altro…» con il numero (solo con «altroNumero»).
func _imposta_numero(v: int) -> void:
	var numeri := _numeri_opzioni(stato.richiesta.get("opzioni", []))
	for i in numeri:
		if _valore_opzione(i) == v:
			_scelte_richiesta = [i]
			_numero_libero = -1
			return
	if bool(stato.richiesta.get("altroNumero", false)) and v > _valore_opzione(numeri[-1]):
		_scelte_richiesta = [(stato.richiesta.get("opzioni", []) as Array).size() - 1]
		_numero_libero = v


func _sposta_numero(passo: int) -> void:
	var numeri := _numeri_opzioni(stato.richiesta.get("opzioni", []))
	if bool(stato.richiesta.get("altroNumero", false)):
		_imposta_numero(clampi(_valore_numero() + passo, _valore_opzione(numeri[0]), NUMERO_MASSIMO))
	else:
		var posto := clampi(numeri.find(int(_scelte_richiesta[0])) + passo, 0, numeri.size() - 1)
		_scelte_richiesta = [numeri[posto]]
	_da_ridisegnare = true


func _conferma_numero() -> void:
	if _numero_libero >= 0:
		_rispondi_con({"scelte": [(stato.richiesta.get("opzioni", []) as Array).size() - 1], "numero": _numero_libero})
	else:
		_rispondi(_scelte_richiesta.duplicate())


## Campo per scrivere un numero, grande e centrato; resta attivo anche quando la finestra si ridisegna.
func _campo_numero(testo: String) -> LineEdit:
	var campo := LineEdit.new()
	campo.text = testo
	campo.custom_minimum_size = Vector2(160, 80)
	campo.alignment = HORIZONTAL_ALIGNMENT_CENTER
	campo.add_theme_font_size_override("font_size", 44)
	campo.max_length = 3
	campo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	campo.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_tieni_attivo(campo)
	return campo


## Il campo da scrivere riprende il cursore dopo ogni ridisegno della finestra (se era attivo).
func _tieni_attivo(campo: LineEdit) -> void:
	if _scrivi_attivo:
		var prendi := func() -> void:
			if is_instance_valid(campo) and campo.is_inside_tree():
				campo.grab_focus()
				campo.caret_column = campo.text.length()
		prendi.call_deferred()
	campo.focus_entered.connect(func() -> void: _scrivi_attivo = true)
	campo.focus_exited.connect(func() -> void: _scrivi_attivo = false)


func _pulsante_secondario(testo: String, azione: Callable) -> Button:
	var b := _pulsante_finestra(testo, true, azione)
	_rendi_secondario(b)
	return b


func _rendi_secondario(b: Button) -> void:
	_stile_finestra_3d(b, false)


## Fase 6 (Issue #36): testo o numero da scrivere senza elenco. In partita è il numero che Forge chiede dopo
## «Altro…», quando il ponte non lo conosce già (per esempio perché il primo era troppo grande).
func _contenuto_scrivi(r: Dictionary, colonna: VBoxContainer) -> void:
	var numerico := bool(r.get("numerico", false))
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 24)
	fila.custom_minimum_size = Vector2(colonna.size.x, 110)
	var campo: LineEdit
	if numerico:
		var meno := _pulsante_finestra("−", _scritto_valido() and int(_testo_scritto) > 0, func() -> void: _sposta_scritto(-1))
		meno.custom_minimum_size = Vector2(64, 64)
		meno.add_theme_font_size_override("font_size", 30)
		meno.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(meno)
		campo = _campo_numero(_testo_scritto)
		campo.max_length = 9
		campo.custom_minimum_size = Vector2(220, 80)
	else:
		campo = LineEdit.new()
		campo.text = _testo_scritto
		campo.custom_minimum_size = Vector2(colonna.size.x - 40, 48)
		campo.add_theme_font_size_override("font_size", 18)
		_tieni_attivo(campo)
	campo.text_changed.connect(func(t: String) -> void:
		_testo_scritto = t
		if is_instance_valid(_conferma_scritta):
			_conferma_scritta.disabled = not _scritto_valido())
	campo.text_submitted.connect(func(_t: String) -> void:
		if _scritto_valido():
			_rispondi_testo(_testo_scritto.strip_edges()))
	fila.add_child(campo)
	if numerico:
		var piu := _pulsante_finestra("+", true, func() -> void: _sposta_scritto(1))
		piu.custom_minimum_size = Vector2(64, 64)
		piu.add_theme_font_size_override("font_size", 30)
		piu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(piu)
	colonna.add_child(fila)
	var pulsanti := HBoxContainer.new()
	pulsanti.alignment = BoxContainer.ALIGNMENT_END
	pulsanti.add_theme_constant_override("separation", 12)
	pulsanti.custom_minimum_size = Vector2(colonna.size.x, 0)
	pulsanti.add_child(_pulsante_secondario("Annulla", func() -> void: _rispondi_testo(null)))
	_conferma_scritta = _pulsante_finestra("Conferma", _scritto_valido(), func() -> void:
		_rispondi_testo(_testo_scritto.strip_edges()))
	pulsanti.add_child(_conferma_scritta)
	colonna.add_child(pulsanti)


## Un numero da scrivere vale solo se è fatto di cifre; un testo libero vale sempre.
func _scritto_valido() -> bool:
	if not bool(stato.richiesta.get("numerico", false)):
		return true
	var t := _testo_scritto.strip_edges()
	return t.is_valid_int() and not t.begins_with("-") and not t.begins_with("+")


func _sposta_scritto(passo: int) -> void:
	var v := int(_testo_scritto.strip_edges()) if _scritto_valido() else 0
	_testo_scritto = str(maxi(0, v + passo))
	_da_ridisegnare = true


## Carte (o giocatori) in una griglia che scorre; con più di 12 carte si cercano per nome.
func _contenuto_carte(r: Dictionary, colonna: VBoxContainer, solo_vedere: bool) -> void:
	var opzioni: Array = r.get("opzioni", [])
	var massimo := int(r.get("max", 1))
	if opzioni.size() > 12:
		var cerca := LineEdit.new()
		cerca.placeholder_text = "Cerca per nome…"
		cerca.text = _filtro_richiesta
		cerca.custom_minimum_size = Vector2(320, 34)
		cerca.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		colonna.add_child(cerca)
		cerca.text_changed.connect(func(t: String) -> void:
			_filtro_richiesta = t
			_filtra_carte())
		if _cerca_attiva:
			cerca.grab_focus.call_deferred()
			cerca.caret_column = cerca.text.length()
		cerca.focus_entered.connect(func() -> void: _cerca_attiva = true)
		cerca.focus_exited.connect(func() -> void: _cerca_attiva = false)
	var in_fila := solo_vedere and opzioni.size() <= CARTE_DA_VEDERE_IN_FILA
	var scorri := ScrollContainer.new()
	scorri.custom_minimum_size = Vector2(colonna.size.x, MANO_GRANDE.y + 10.0 if in_fila else 318.0)
	scorri.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	colonna.add_child(scorri)
	_griglia_richiesta = GridContainer.new()
	_griglia_richiesta.columns = maxi(1, opzioni.size()) if in_fila else 6
	_griglia_richiesta.add_theme_constant_override("h_separation", 10)
	_griglia_richiesta.add_theme_constant_override("v_separation", 10)
	scorri.add_child(_griglia_richiesta)
	for i in opzioni.size():
		_griglia_richiesta.add_child(_cella_carta(opzioni[i], i, i in _scelte_richiesta, not solo_vedere, massimo,
				MANO_GRANDE if in_fila else CartaVista.GRANDE))
	_filtra_carte()
	if opzioni.size() > 12:
		colonna.add_child(_testo("%d carte: scorri per vederle tutte." % opzioni.size(), 12, _c_tenue()))


## Una carta della finestra: con l'illustrazione, contorno verde e ✓ se scelta, ingrandita al passaggio del mouse.
func _cella_carta(opzione: Dictionary, i: int, scelta: bool, cliccabile: bool, massimo: int = 1,
		misura := CartaVista.GRANDE) -> Control:
	var cella := Control.new()
	cella.custom_minimum_size = misura + Vector2(10, 10)
	cella.set_meta("indice", i)
	var rif: Dictionary = opzione.get("rif", {})
	var id := int(rif.get("id", -1))
	var vista: Control
	if String(rif.get("rif", "")) == "giocatore":
		vista = _tessera_giocatore(id)
		cella.set_meta("nome", _parola(stato.giocatore(id).get("Name")))
	else:
		var s := stato.stato_carta(id)
		# Nelle finestre di scelta (mano iniziale, carte da guardare o da scegliere) la carta intera, come in mano
		vista = CartaVista.dorso(misura) if s.is_empty() else CartaVista.intera(s, misura)
		cella.set_meta("nome", _parola(s.get("Name"), _parola(opzione.get("testo"))))
		if not s.is_empty():
			_zoom_su(cella, id)
	vista.position = Vector2(5, 5)
	vista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cella.add_child(vista)
	if scelta:
		var bordo := Panel.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color.TRANSPARENT
		st.border_color = _c_scelta()
		st.set_border_width_all(4)
		st.set_corner_radius_all(9)
		bordo.add_theme_stylebox_override("panel", st)
		bordo.position = Vector2(2, 2)
		bordo.size = CartaVista.GRANDE + Vector2(6, 6)
		bordo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cella.add_child(bordo)
		var segno := _testo("✓", 18, Stile.INCHIOSTRO)
		var ss := StyleBoxFlat.new()
		ss.bg_color = _c_scelta()
		ss.set_corner_radius_all(12)
		segno.add_theme_stylebox_override("normal", ss)
		segno.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		segno.position = Vector2(76, 104)
		segno.size = Vector2(24, 24)
		cella.add_child(segno)
	if cliccabile:
		cella.mouse_filter = Control.MOUSE_FILTER_STOP
		cella.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cella.gui_input.connect(_su_clic.bind(_scegli_opzione.bind(i, false, massimo)))
	else:
		cella.mouse_filter = Control.MOUSE_FILTER_PASS
	return cella


func _tessera_giocatore(id: int) -> Control:
	var p := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Stile.RITRATTO_TUO if id == stato.io() else Stile.RITRATTO_AVVERSARIO
	st.border_color = Stile.TESTO_CHIARO
	st.bg_color = _colore_giocatore(id).darkened(0.64)
	st.border_color = Stile.OTTONE
	st.set_border_width_all(3)
	st.set_corner_radius_all(10)
	p.add_theme_stylebox_override("panel", st)
	p.size = CartaVista.GRANDE
	var nome := _testo(_parola(stato.giocatore(id).get("Name"), "Giocatore"), 15, _c_testo())
	nome.add_theme_font_override("font", Stile.TITOLO)
	nome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nome.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nome.size = CartaVista.GRANDE
	p.add_child(nome)
	return p


## Mostra solo le carte il cui nome contiene il testo cercato (senza ridisegnare: la ricerca resta attiva).
func _filtra_carte() -> void:
	if _griglia_richiesta == null or not is_instance_valid(_griglia_richiesta):
		return
	var cerca := _filtro_richiesta.strip_edges().to_lower()
	for cella in _griglia_richiesta.get_children():
		(cella as Control).visible = cerca == "" or String(cella.get_meta("nome", "")).to_lower().contains(cerca)


## Testi lunghi (modalità di una carta, voci di Forge): riquadri grandi con il testo intero.
const ALTEZZA_ELENCO_TESTI := 340.0


## Altezza stimata di un testo che va a capo entro «largo» punti.
static func _altezza_testo(t: String, taglia: int, largo: float) -> float:
	if t.strip_edges() == "":
		return 0.0
	var righe := 0
	for pezzo in t.split("\n"):
		righe += maxi(1, ceili(Pezzi.larghezza(pezzo, taglia) / maxf(largo, 1.0)))
	return righe * taglia * 1.45


## Altezza dell'elenco delle tessere di testo (con lo spazio fra l'una e l'altra).
func _altezza_elenco_testi(opzioni: Array, larghezza: float) -> float:
	var h := 0.0
	for o in opzioni:
		h += maxf(48.0, _altezza_testo(_parola(o.get("testo"), "?"), 15, larghezza - 16.0 - 28.0) + 22.0) + 8.0
	return h


func _contenuto_testi(opzioni: Array, colonna: VBoxContainer, massimo: int) -> void:
	var scorri := ScrollContainer.new()
	scorri.custom_minimum_size = Vector2(colonna.size.x, minf(_altezza_elenco_testi(opzioni, colonna.size.x), ALTEZZA_ELENCO_TESTI))
	scorri.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	colonna.add_child(scorri)
	var elenco := VBoxContainer.new()
	elenco.add_theme_constant_override("separation", 8)
	scorri.add_child(elenco)
	for i in opzioni.size():
		elenco.add_child(_tessera(_parola(opzioni[i].get("testo"), "?"), i in _scelte_richiesta, colonna.size.x - 16,
				_scegli_opzione.bind(i, false, massimo)))


## Riquadro con un testo che va a capo: verde con ✓ se scelto.
func _tessera(testo: String, scelta: bool, larghezza: float, azione: Callable) -> Button:
	var b := Button.new()
	b.text = ("✓  " if scelta else "") + testo
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(larghezza, 48)
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", Stile.TESTO_M)
	var st := StyleBoxFlat.new()
	# Righe scure con il filo; la scelta ha il contorno rosa, come le scelte sul tavolo
	st.bg_color = Stile.TAVOLO_FOGLIETTO
	st.border_color = Stile.ROSA if scelta else Stile.TAVOLO_FILO
	st.set_border_width_all(3 if scelta else 1)
	st.set_corner_radius_all(Stile.RAGGIO)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	b.add_theme_stylebox_override("normal", st)
	var sopra := st.duplicate()
	sopra.bg_color = st.bg_color.lightened(0.08)
	b.add_theme_stylebox_override("hover", sopra)
	b.add_theme_stylebox_override("pressed", sopra)
	var inchiostro := Stile.TAVOLO_TESTO_FORTE if scelta else Stile.TAVOLO_TESTO
	sopra.border_color = Stile.ROSA if scelta else Stile.OTTONE
	for n in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(n, inchiostro)
	b.pressed.connect(azione)
	return b


## Fase 6 (Issue #36): scegliere alcune voci di un elenco, in ordine. Carte da mettere in fondo dopo
## «Profetizza», attaccanti da stremare... Due file: quelle che restano e quelle scelte (con il nome che
## Forge dà al gruppo); un clic sposta la carta, il numero è l'ordine in cui la si è scelta.
func _contenuto_sottoinsieme(r: Dictionary, colonna: VBoxContainer) -> void:
	var opzioni: Array = r.get("opzioni", [])
	var minimo := int(r.get("min", 0))
	var massimo := int(r.get("max", opzioni.size()))
	var carte := true
	for o in opzioni:
		if not (o.get("rif") is Dictionary) and o.get("carta") == null:
			carte = false
	var restano: Array = []
	for i in opzioni.size():
		if not i in _scelte_richiesta:
			restano.append(i)
	var gruppo := testo_forge(_parola(r.get("gruppo")))
	for parte in [["Restano", restano, false], [gruppo if gruppo != "" else "Scelte", _scelte_richiesta, true]]:
		colonna.add_child(_testo(String(parte[0]), 12, _c_accento() if parte[2] else _c_tenue()))
		var scorri := ScrollContainer.new()
		scorri.custom_minimum_size = Vector2(colonna.size.x, 150 if carte else 96)
		scorri.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		colonna.add_child(scorri)
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 8)
		scorri.add_child(fila)
		var posto := 0
		for i in parte[1]:
			posto += 1
			var i_opzione := int(i)
			if carte:
				var o: Dictionary = opzioni[i_opzione]
				if not (o.get("rif") is Dictionary):
					o = {"testo": o.get("testo"), "rif": {"rif": "carta", "id": int(o.get("carta"))}}
				var cella := _cella_carta(o, i_opzione, false, true, massimo)
				if parte[2]:
					cella.add_child(_bollino(str(posto)))
				fila.add_child(cella)
			else:
				var testo := ("%d.  " % posto if parte[2] else "") + _parola(opzioni[i_opzione].get("testo"), "?")
				fila.add_child(_tessera(testo, parte[2], 220, _scegli_opzione.bind(i_opzione, false, massimo)))
		if (parte[1] as Array).is_empty():
			fila.add_child(_testo("nessuna", 12, _c_tenue()))
	colonna.add_child(_testo("Un clic sposta una carta da una fila all'altra; il numero è l'ordine in cui la scegli.", 12,
			_c_tenue()))
	var pronte := _scelte_richiesta.size() >= minimo and _scelte_richiesta.size() <= massimo
	var conta := "%d" % _scelte_richiesta.size() if minimo == 0 and massimo == opzioni.size() \
			else ("%d di %d" % [_scelte_richiesta.size(), massimo] if minimo == massimo \
			else "%d (da %d a %d)" % [_scelte_richiesta.size(), minimo, massimo])
	colonna.add_child(_pulsante_finestra("Conferma · " + conta, pronte, func() -> void: _rispondi(_scelte_richiesta.duplicate())))


## Il numero d'ordine in un cerchio oro, in alto a sinistra di una carta della finestra.
func _bollino(testo: String) -> Label:
	var n := _testo(testo, 13, Stile.INCHIOSTRO)
	var st := StyleBoxFlat.new()
	st.bg_color = _c_accento()
	st.set_corner_radius_all(11)
	n.add_theme_stylebox_override("normal", st)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	n.position = Vector2(78, 108)
	n.size = Vector2(22, 22)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return n


## Ordinare (abilità innescate insieme, carte da rimettere nel grimorio): trascina le carte, oppure
## usa ◀ e ▶. La prima a sinistra è quella che Forge chiama «in cima» (per le abilità: si risolve prima).
func _contenuto_ordine(r: Dictionary, colonna: VBoxContainer) -> void:
	var opzioni: Array = r.get("opzioni", [])
	if _scelte_richiesta.size() != opzioni.size():
		_scelte_richiesta = range(opzioni.size())
	# Prova del 10/12/2026: prima una fila di carte uguali con il testo tagliato («Whenever Flagello del…»).
	# Ora una riga per abilità, dall'alto (si risolve per prima) in giù, con il testo intero; la carta, se è
	# la stessa per tutte, è una volta sola, grande, accanto alla finestra (_carta_che_chiede).
	var comune := _carta_comune_ordine(r)
	# Seconda prova del 10/12/2026: stesso testo ripetuto con numeri interni («(154)»). Il testo comune va
	# sopra una volta sola; ogni riga dice solo cosa cambia (per il Monarca: chi lo diventa, con quale creatura)
	var testi := testi_ordine(opzioni.map(func(o): return _parola(o.get("testo"), "?")), _nome_controllore_di)
	if String(testi["comune"]) != "":
		var sopra := _testo(String(testi["comune"]), 15, _c_testo())
		sopra.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sopra.custom_minimum_size = Vector2(colonna.size.x, 0)
		colonna.add_child(sopra)
	var scorri := ScrollContainer.new()
	scorri.custom_minimum_size = Vector2(colonna.size.x, ALTEZZA_ELENCO_ORDINE)
	scorri.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	colonna.add_child(scorri)
	var elenco := VBoxContainer.new()
	elenco.add_theme_constant_override("separation", 8)
	elenco.custom_minimum_size = Vector2(colonna.size.x - 16, 0)
	scorri.add_child(elenco)
	for posto in _scelte_richiesta.size():
		var quale := int(_scelte_richiesta[posto])
		elenco.add_child(_riga_ordine(opzioni[quale], posto, _scelte_richiesta.size(),
				comune < 0, colonna.size.x - 16, String(testi["righe"][quale])))
	var nota := _testo("La prima in alto si risolve per prima. Trascina una riga su un'altra per scambiarle, oppure usa ▲ e ▼.",
			12, _c_tenue())
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nota.custom_minimum_size = Vector2(colonna.size.x, 0)
	colonna.add_child(nota)
	var pulsanti := HBoxContainer.new()
	pulsanti.alignment = BoxContainer.ALIGNMENT_END
	pulsanti.add_theme_constant_override("separation", 12)
	pulsanti.custom_minimum_size = Vector2(colonna.size.x, 0)
	var predefinito := _pulsante_finestra("Ordine predefinito", true, func() -> void:
		_scelte_richiesta = []
		for i in stato.richiesta.get("predefinite", []):
			_scelte_richiesta.append(int(i))
		_da_ridisegnare = true)
	_rendi_secondario(predefinito)
	pulsanti.add_child(predefinito)
	pulsanti.add_child(_pulsante_finestra("Conferma l'ordine", true, func() -> void: _rispondi(_scelte_richiesta.duplicate())))
	colonna.add_child(pulsanti)


const ALTEZZA_ELENCO_ORDINE := 380.0


## La carta delle voci da ordinare, se è la stessa per tutte (le abilità di un drago che attacca), altrimenti -1.
func _carta_comune_ordine(r: Dictionary) -> int:
	if _forma_richiesta(r) != "ordina":
		return -1
	var comune := -2
	for o in r.get("opzioni", []):
		var c := _carta_di_opzione(o)
		if c < 0 or (comune != -2 and c != comune):
			return -1
		comune = c
	return comune if comune >= 0 and not stato.stato_carta(comune).is_empty() else -1


func _carta_di_opzione(opzione: Dictionary) -> int:
	var rif: Dictionary = opzione.get("rif", {}) if opzione.get("rif") is Dictionary else {}
	if String(rif.get("rif", "")) == "carta":
		return int(rif.get("id", -1))
	if opzione.get("carta") != null:
		return int(opzione.get("carta"))
	return -1


## Una riga da ordinare: numero del posto, la carta piccola (solo se le voci vengono da carte diverse),
## il testo intero, ▲ ▼. Si può trascinare su un'altra riga per scambiarle.
## Testi delle righe dell'ordine: senza i numeri interni delle carte; se tutte le righe hanno lo stesso testo
## con fra parentesi quadre solo i dettagli diversi, il testo va sopra una volta sola («comune») e ogni riga
## mostra i dettagli. Per il Monarca ogni riga dice chi lo diventa. «controllore» dà il nome del controllore
## di una carta dal suo numero.
static func testi_ordine(testi: Array, controllore: Callable) -> Dictionary:
	var numeri := RegEx.create_from_string(" \\((\\d+)\\)")
	var dettagli := RegEx.create_from_string("^(.*?)\\s*\\[(.*)\\]\\s*$")
	var righe: Array = []
	var comune := ""
	var tutte_uguali := testi.size() > 1
	var parti: Array = []
	for t in testi:
		var m := dettagli.search(String(t))
		parti.append(m)
		if m == null or (comune != "" and m.get_string(1) != comune):
			tutte_uguali = false
		elif comune == "":
			comune = m.get_string(1)
	if not tutte_uguali:
		for t in testi:
			righe.append(numeri.sub(String(t), "", true))
		return {"comune": "", "righe": righe}
	var monarca := comune.contains("becomes the monarch")
	for m in parti:
		var d: String = m.get_string(2)
		var fonte := RegEx.create_from_string("Fonte del danno: (.*?) \\((\\d+)\\)").search(d)
		var quanti := RegEx.create_from_string("Quantità: (\\d+)").search(d)
		if monarca and fonte != null:
			var chi := String(controllore.call(int(fonte.get_string(2))))
			righe.append("%s diventa il Monarca: %s ti ha inflitto %s danni" % [chi if chi != "" else "Il suo controllore",
					fonte.get_string(1), quanti.get_string(1) if quanti != null else "?"])
		else:
			righe.append(numeri.sub(d, "", true).replace(", ", " · "))
	if monarca:
		comune = "Quando una creatura ti infligge danno da combattimento, il suo controllore diventa il Monarca."
	return {"comune": numeri.sub(comune, "", true), "righe": righe}


func _nome_controllore_di(carta: int) -> String:
	var g := _numero(stato.carta(carta).get("Controller"), -1)
	if g < 0:
		return ""
	return "Tu" if g == stato.io() else _parola(stato.giocatore(g).get("Name"))


func _riga_ordine(opzione: Dictionary, posto: int, quante: int, con_carta: bool, larghezza: float, testo_riga := "") -> Control:
	var riga := PanelContainer.new()
	var sr := StyleBoxFlat.new()
	sr.bg_color = Stile.TAVOLO_FOGLIETTO
	sr.border_color = _c_accento() if posto == 0 else (Stile.TAVOLO_FILO)
	sr.set_border_width_all(2)
	sr.set_corner_radius_all(10)
	sr.content_margin_left = 10
	sr.content_margin_right = 10
	sr.content_margin_top = 8
	sr.content_margin_bottom = 8
	riga.add_theme_stylebox_override("panel", sr)
	riga.custom_minimum_size = Vector2(larghezza, 0)
	riga.mouse_filter = Control.MOUSE_FILTER_STOP
	riga.mouse_default_cursor_shape = Control.CURSOR_DRAG
	var dentro := HBoxContainer.new()
	dentro.add_theme_constant_override("separation", 12)
	riga.add_child(dentro)
	var numero := _testo(str(posto + 1), 15, Stile.INCHIOSTRO)
	var sn := StyleBoxFlat.new()
	sn.bg_color = _c_accento() if posto == 0 else (Stile.TAVOLO_TESTO_TENUE)
	sn.set_corner_radius_all(14)
	numero.add_theme_stylebox_override("normal", sn)
	numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	numero.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	numero.custom_minimum_size = Vector2(28, 28)
	numero.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dentro.add_child(numero)
	var carta := _carta_di_opzione(opzione)
	var s := stato.stato_carta(carta)
	var larga_carta := 0.0
	if con_carta and carta >= 0:
		var figura := Control.new()
		figura.custom_minimum_size = CartaVista.PICCOLA
		figura.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var vista := CartaVista.dorso(CartaVista.PICCOLA) if s.is_empty() else _faccia(s, CartaVista.PICCOLA)
		vista.mouse_filter = Control.MOUSE_FILTER_IGNORE
		figura.add_child(vista)
		if not s.is_empty():
			figura.mouse_filter = Control.MOUSE_FILTER_PASS
			_zoom_su(figura, carta)
		dentro.add_child(figura)
		larga_carta = CartaVista.PICCOLA.x + 12.0
	var testo := _testo(testo_riga if testo_riga != "" else _parola(opzione.get("testo"), "?"), 15, _c_testo())
	testo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	testo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	testo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	testo.custom_minimum_size = Vector2(larghezza - 20 - 40 - larga_carta - 2 * 50 - 3 * 12, 0)
	dentro.add_child(testo)
	var su := _pulsante_finestra("▲", posto > 0, _sposta_ordine.bind(posto, -1))
	var giu := _pulsante_finestra("▼", posto < quante - 1, _sposta_ordine.bind(posto, 1))
	for b in [su, giu]:
		b.custom_minimum_size = Vector2(44, 36)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size", Stile.TESTO_XL)  # i triangoli di Alegreya sono piccoli
		dentro.add_child(b)
	# Trascinare: si prende una riga e si lascia su un'altra
	riga.set_drag_forwarding(
		func(_punto: Vector2) -> Variant:
			var anteprima := _testo("%d · %s" % [posto + 1, _parola(opzione.get("testo"), "?").left(40)], 13, _c_testo())
			riga.set_drag_preview(anteprima)
			return {"posto_ordine": posto},
		func(_punto: Vector2, dati: Variant) -> bool:
			return dati is Dictionary and dati.has("posto_ordine"),
		func(_punto: Vector2, dati: Variant) -> void:
			_scambia_ordine(int(dati["posto_ordine"]), posto))
	return riga


func _sposta_ordine(posto: int, passo: int) -> void:
	_scambia_ordine(posto, clampi(posto + passo, 0, _scelte_richiesta.size() - 1))


func _scambia_ordine(da: int, a: int) -> void:
	if da == a or da < 0 or a < 0 or da >= _scelte_richiesta.size() or a >= _scelte_richiesta.size():
		return
	var x = _scelte_richiesta[da]
	_scelte_richiesta[da] = _scelte_richiesta[a]
	_scelte_richiesta[a] = x
	_da_ridisegnare = true


func _scegli_opzione(i: int, subito: bool, massimo: int) -> void:
	if subito:
		_rispondi([i])
		return
	if _scelte_richiesta.has(i):
		_scelte_richiesta.erase(i)
	elif massimo == 1:
		_scelte_richiesta = [i]
	elif _scelte_richiesta.size() < massimo:
		_scelte_richiesta.append(i)
	_da_ridisegnare = true


const DOMANDA_DANNO := "%s infligge %d danni. Dividili tra le creature che la bloccano."


## Altezza della finestra della divisione del danno: margini, domanda, regola dell'ordine, una riga per creatura
## (e per il giocatore attaccato), «Da assegnare» e «Conferma».
func _altezza_danno(r: Dictionary) -> float:
	var attaccante := _parola(stato.stato_carta(int(r.get("attaccante", -1))).get("Name"), "La creatura")
	var alta := 36.0 + _altezza_testo(DOMANDA_DANNO % [attaccante, int(r.get("danno", 0))], 15, 512.0) + 8.0
	if testo_forge(_parola(r.get("titolo"))) != "" or r.get("carta") != null:
		alta += 28.0
	if not bool(r.get("ordineLibero", false)):
		alta += 26.0
	return minf(alta + _danni.size() * 38.0 + 28.0 + 48.0, ALTEZZA - 40.0)


func _contenuto_danno(r: Dictionary, colonna: VBoxContainer) -> void:
	var danno := int(r.get("danno", 0))
	var attaccante := _parola(stato.stato_carta(int(r.get("attaccante", -1))).get("Name"), "La creatura")
	var assegnato := 0
	for x in _danni:
		assegnato += int(x)
	var domanda := _testo(DOMANDA_DANNO % [attaccante, danno], 15, _c_testo())
	domanda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	domanda.custom_minimum_size = Vector2(520, 0)
	colonna.add_child(domanda)
	if not bool(r.get("ordineLibero", false)):
		colonna.add_child(_testo("In ordine: una creatura riceve danno solo dopo che quelle prima hanno danno letale.", 12, _c_tenue()))
	var bloccanti: Array = r.get("bloccanti", [])
	for i in bloccanti.size():
		var b: Dictionary = bloccanti[i]
		var nome := _parola(stato.stato_carta(int(b.get("carta", -1))).get("Name"), "Creatura")
		colonna.add_child(_riga_danno("%s (letale %d)" % [nome, int(b.get("letale", 0))], i, danno - assegnato))
	if r.get("difensore") != null and _danni.size() > bloccanti.size():
		var dif: Dictionary = r.get("difensore")
		var nome_dif := _parola(stato.giocatore(int(dif.get("id", -1))).get("Name"), "Difensore")
		colonna.add_child(_riga_danno(nome_dif, bloccanti.size(), danno - assegnato))
	colonna.add_child(_testo("Da assegnare: %d" % (danno - assegnato), 13, _c_accento() if danno != assegnato else _c_tenue()))
	colonna.add_child(_pulsante_finestra("Conferma", assegnato == danno, func() -> void: _rispondi_danno(_danni.duplicate())))


func _riga_danno(nome: String, i: int, resto: int) -> HBoxContainer:
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 10)
	var etichetta := _testo(nome, 14, _c_testo())
	etichetta.custom_minimum_size = Vector2(320, 30)
	etichetta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	riga.add_child(etichetta)
	var meno := Button.new()
	meno.text = "−"
	meno.custom_minimum_size = Vector2(36, 30)
	meno.disabled = int(_danni[i]) <= 0
	meno.pressed.connect(_cambia_danno.bind(i, -1))
	riga.add_child(meno)
	var valore := _testo(str(_danni[i]), 18, _c_testo())
	valore.custom_minimum_size = Vector2(40, 30)
	valore.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	valore.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	riga.add_child(valore)
	var piu := Button.new()
	piu.text = "+"
	piu.custom_minimum_size = Vector2(36, 30)
	piu.disabled = resto <= 0
	piu.pressed.connect(_cambia_danno.bind(i, 1))
	riga.add_child(piu)
	return riga


func _cambia_danno(i: int, quanto: int) -> void:
	_danni[i] = max(0, int(_danni[i]) + quanto)
	_da_ridisegnare = true


## Fase 6 (Issue #36): dividere una quantità tra più voci (danni o segnalini «divisi come preferisci»,
## scudi di prevenzione, mana di più colori). Una riga per voce con − e +; il pulsante si accende quando
## non resta niente da assegnare. Con il danno, «letale» quando una creatura ne riceve abbastanza.
func _contenuto_dividi(r: Dictionary, colonna: VBoxContainer) -> void:
	var quantita := int(r.get("quantita", 0))
	var voci: Array = r.get("voci", [])
	var almeno := bool(r.get("almenoUno", false))
	var assegnato := 0
	for x in _danni:
		assegnato += int(x)
	var cosa := _parola(r.get("etichetta"))
	if bool(r.get("danno", false)):
		cosa = "danni"
	elif cosa.to_lower() == "shield":
		cosa = "danni da prevenire" # etichetta di Forge non tradotta
	var domanda := _testo("Dividi %d %s come preferisci.%s" % [quantita, cosa,
			" Ogni bersaglio ne riceve almeno 1." if almeno else ""], 16, _c_testo())
	domanda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	domanda.custom_minimum_size = Vector2(colonna.size.x, 0)
	colonna.add_child(domanda)
	# Mana di più colori (prova del 10/12/2026): righe basse con l'icona del colore, tutte visibili senza
	# scorrere. Le altre divisioni (carte, giocatori) restano in un elenco che scorre se è lungo.
	var solo_mana := _divisione_di_mana(r)
	var scorri := ScrollContainer.new()
	scorri.custom_minimum_size = Vector2(colonna.size.x, _altezza_righe_dividi(r))
	scorri.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	if solo_mana:
		scorri.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	colonna.add_child(scorri)
	var elenco := VBoxContainer.new()
	elenco.add_theme_constant_override("separation", 8)
	scorri.add_child(elenco)
	for i in mini(voci.size(), _danni.size()):
		elenco.add_child(_riga_dividi(voci[i], i, quantita - assegnato, almeno, bool(r.get("danno", false)), colonna.size.x - 16))
	var resto := _testo("%d da assegnare, su %d" % [quantita - assegnato, quantita], 15,
			Stile.VERDE_TESTO if assegnato == quantita else _c_accento())
	resto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resto.custom_minimum_size = Vector2(colonna.size.x, 0)
	colonna.add_child(resto)
	colonna.add_child(_pulsante_finestra("Conferma", _divisione_pronta(r), func() -> void: _rispondi_con({"quantita": _danni.duplicate()})))


const ALTEZZA_RIGA_MANA := 52
const ALTEZZA_RIGA_DIVIDI := 84


## Tutte le voci sono colori del mana.
func _divisione_di_mana(r: Dictionary) -> bool:
	var voci: Array = r.get("voci", [])
	for v in voci:
		if not (v is Dictionary and v.has("mana")):
			return false
	return not voci.is_empty()


## Quanto è alto l'elenco delle voci: il mana sempre intero, le altre fino a 330 (poi si scorre).
func _altezza_righe_dividi(r: Dictionary) -> int:
	var n: int = r.get("voci", []).size()
	if _divisione_di_mana(r):
		return n * (ALTEZZA_RIGA_MANA + 8)
	return mini(n * (ALTEZZA_RIGA_DIVIDI + 8), 330)


func _divisione_pronta(r: Dictionary) -> bool:
	var voci: Array = r.get("voci", [])
	if _danni.size() != voci.size():
		return false
	var somma := 0
	for i in _danni.size():
		var x := int(_danni[i])
		if x < (1 if bool(r.get("almenoUno", false)) else 0) or x > int(voci[i].get("massimo", r.get("quantita", 0))):
			return false
		somma += x
	return somma == int(r.get("quantita", 0))


## Una voce da dividere: la carta piccola (o il ritratto del giocatore), il nome, chi la controlla, − valore +.
func _riga_dividi(voce: Dictionary, i: int, resto: int, almeno: bool, danno: bool, larghezza: float) -> Control:
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 12)
	riga.custom_minimum_size = Vector2(larghezza, ALTEZZA_RIGA_DIVIDI)
	var rif: Dictionary = voce.get("rif", {}) if voce.get("rif") is Dictionary else {}
	var id := int(rif.get("id", -1))
	var nome := _parola(voce.get("testo"), "?")
	var sotto := ""
	var figura: Control
	if String(rif.get("rif", "")) == "giocatore":
		var g := stato.giocatore(id)
		nome = _parola(g.get("Name"), nome)
		sotto = "giocatore · vita %d" % _numero(g.get("Life"))
		figura = Panel.new()
		var st := StyleBoxFlat.new()
		st.bg_color = _colore_giocatore(id).darkened(0.64)
		st.border_color = Stile.OTTONE
		st.set_border_width_all(3)
		st.set_corner_radius_all(28)
		figura.add_theme_stylebox_override("panel", st)
		figura.custom_minimum_size = Vector2(56, 56)
		figura.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var iniziali := _testo(nome.left(2).to_upper() if not nome.begins_with("IA ") else "I" + nome.substr(3, 1), 16, _c_testo())
		iniziali.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		iniziali.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		iniziali.size = Vector2(56, 56)
		figura.add_child(iniziali)
	elif String(rif.get("rif", "")) == "carta":
		var s := stato.stato_carta(id)
		nome = _parola(s.get("Name"), nome)
		var chi := _parola(stato.giocatore(_numero(stato.carta(id).get("Controller"), -1)).get("Name"))
		sotto = ("di %s" % chi) if chi != "" else ""
		if CartaVista.ha_forza(s):
			sotto += (" · " if sotto != "" else "") + "%d/%d" % [_numero(s.get("Power")), _numero(s.get("Toughness"))]
		figura = Control.new()
		figura.custom_minimum_size = CartaVista.PICCOLA
		var vista := CartaVista.dorso(CartaVista.PICCOLA) if s.is_empty() else _faccia(s, CartaVista.PICCOLA)
		vista.mouse_filter = Control.MOUSE_FILTER_IGNORE
		figura.add_child(vista)
		if not s.is_empty():
			figura.mouse_filter = Control.MOUSE_FILTER_STOP
			_zoom_su(figura, id)
	elif voce.has("mana"):
		# Un colore del mana: la nostra icona, accanto al nome del colore
		riga.custom_minimum_size = Vector2(larghezza, ALTEZZA_RIGA_MANA)
		figura = Mana.icone("{%s}" % _parola(voce.get("mana"), "C"), 40)
		figura.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		figura = Control.new()
		figura.custom_minimum_size = Vector2(56, 56)
	riga.add_child(figura)
	var nomi := VBoxContainer.new()
	nomi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nomi.alignment = BoxContainer.ALIGNMENT_CENTER
	var titolo := HBoxContainer.new()
	titolo.add_theme_constant_override("separation", 8)
	titolo.add_child(_testo(nome, 15, _c_testo()))
	var letale := int(voce.get("letale", 0))
	if danno and letale > 0 and int(_danni[i]) >= letale:
		var tag := _testo("letale", 11, Color.WHITE)
		var st_tag := StyleBoxFlat.new()
		st_tag.bg_color = ROSSO
		st_tag.set_corner_radius_all(8)
		st_tag.content_margin_left = 6
		st_tag.content_margin_right = 6
		tag.add_theme_stylebox_override("normal", st_tag)
		titolo.add_child(tag)
	nomi.add_child(titolo)
	if sotto != "":
		nomi.add_child(_testo(sotto, 12, _c_tenue()))
	riga.add_child(nomi)
	var massimo := int(voce.get("massimo", 999))
	var meno := _pulsante_finestra("−", int(_danni[i]) > (1 if almeno else 0), _cambia_danno.bind(i, -1))
	var piu := _pulsante_finestra("+", resto > 0 and int(_danni[i]) < massimo, _cambia_danno.bind(i, 1))
	for b in [meno, piu]:
		b.custom_minimum_size = Vector2(44, 44)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size", 22)
	riga.add_child(meno)
	var valore := _testo(str(_danni[i]), 28, _c_testo())
	valore.custom_minimum_size = Vector2(48, 0)
	valore.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	valore.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	riga.add_child(valore)
	riga.add_child(piu)
	return riga


func _pulsante_finestra(testo: String, attivo: bool, azione: Callable) -> Button:
	var b := Button.new()
	b.text = testo
	b.disabled = not attivo
	b.custom_minimum_size = Vector2(200, 44)
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", Stile.TESTO_M)
	_stile_finestra_3d(b, true)
	b.pressed.connect(azione)
	return b


func _rispondi(scelte: Array) -> void:
	if _connessione.invia("risposta", {"richiesta": int(stato.richiesta.get("richiesta", -1)), "scelte": scelte}):
		stato.richiesta_risposta()
		_da_ridisegnare = true


## Risposta con dati diversi dagli indici: «numero» con «Altro…», «quantita» per «dividi».
func _rispondi_con(dati: Dictionary) -> void:
	var d := dati.duplicate()
	d["richiesta"] = int(stato.richiesta.get("richiesta", -1))
	if _connessione.invia("risposta", d):
		stato.richiesta_risposta()
		_da_ridisegnare = true


## Risposta a un testo o numero da scrivere; null vuol dire Annulla.
func _rispondi_testo(testo: Variant) -> void:
	_rispondi_con({"testo": testo})


func _rispondi_danno(danni: Array) -> void:
	if _connessione.invia("risposta", {"richiesta": int(stato.richiesta.get("richiesta", -1)), "danni": danni}):
		stato.richiesta_risposta()
		_da_ridisegnare = true


# ---------------------------------------------------------------- pilota automatico (solo --prova)

## Agisce quando le richieste del motore sono ferme da un attimo (prompt, pulsanti e selezione
## arrivano in messaggi separati); se per 2 secondi non cambia nulla, riprova.
func _guida_pilota(delta: float) -> void:
	if stato.versione_richieste != _versione_vista:
		_versione_vista = stato.versione_richieste
		_quiete = 0.0
		return
	_quiete += delta
	if _quiete >= 2.0:
		_versione_agita = -1
		_quiete = 0.0
	# Riquadro «ti ha preso di mira»: il pilota lo legge e preme OK, come farebbe il responsabile (con le foto,
	# prima lo fotografa). Il riquadro non ferma Forge, ma copre il tuo campo.
	if not _cronistoria.riquadri.is_empty() and _riquadro_area.has_area():
		if _cartella_foto != "" and not _foto_animazioni.has("riquadro-vero.png"):
			if _quiete > 0.6:
				_foto_una("riquadro-vero.png")
			return
		if _quiete > (1.5 if _cartella_foto != "" else 0.3):
			_riquadri_chiusi_dal_pilota += 1
			_chiudi_riquadro()
		return
	# Con le foto attive il pilota paga con calma la prima volta, per fotografare la pila
	var attesa := 0.15
	if _cartella_foto != "" and not _foto_animazioni.has("pila-pagamento.png") \
			and not _in_transito(stato.giocatori()).is_empty():
		attesa = 1.2
	# ...e la prima scelta sul tavolo (bersagli, sacrifici), per fotografare contorni e veli
	if _cartella_foto != "" and not _foto_animazioni.has("scelta-sul-tavolo.png") and stato.scelta_sul_tavolo():
		attesa = 1.2
		if _quiete > 0.6:
			_foto_una("scelta-sul-tavolo.png")
	# ...e, a più giocatori, la dichiarazione degli attacchi dopo che il pilota ha scelto chi attaccare
	if _cartella_foto != "" and _a_piu and not _foto_animazioni.has("attacco-scelta-avversario.png") \
			and _in_dichiarazione_attacchi() and _scelto_dal_pilota():
		attesa = 1.2
		if _quiete > 0.6:
			_foto_una("attacco-scelta-avversario.png")
	# ...e la finestra delle carte da scegliere fuori dal tavolo (Nascondere, scava)
	if _cartella_foto != "" and not _foto_animazioni.has("carte-fuori.png") and not _carte_fuori().is_empty():
		attesa = 1.2
		if _quiete > 0.6:
			_foto_una("carte-fuori.png")
	if _quiete < attesa or _versione_agita == stato.versione_richieste:
		return
	_versione_agita = stato.versione_richieste
	var azione := _pilota.decidi(stato)
	if _pilota_in_ciclo(azione):
		return
	match String(azione.get("azione", "")):
		"carta":
			# Il pilota manda il clic nativo di Forge: i blocchi in due clic sono per le persone
			if stato.richiesta.is_empty():
				_comando({"azione": "carta", "id": int(azione["id"])})
		"ok", "annulla":
			_premi(String(azione["azione"]))
		"giocatore", "pila":
			_comando({"azione": String(azione["azione"]), "id": int(azione["id"])})
		"attaccaConTutti":
			_comando({"azione": "attaccaConTutti"})
		"attaccoInDueClic":
			# Gli stessi due clic di una persona: la creatura, poi il ritratto dell'avversario
			_bersaglio_di.erase(int(azione["carta"]))
			_clic_carta(int(azione["carta"]))
			_clic_giocatore(int(azione["giocatore"]))
		"spostaAttacco":
			# Lo stesso clic di una persona sul ritratto di un altro avversario, a creatura già in attacco
			_clic_giocatore(int(azione["giocatore"]))
		"risposta":
			_rispondi(azione["scelte"])
		"danno":
			_rispondi_danno(azione["danni"])
		"dividi":
			_rispondi_con({"quantita": azione["quantita"]})
		"scrivi":
			_rispondi_testo(azione["testo"])


## Registra ciò che succede al giocatore controllato, per i controlli di fine prova.
func _osserva() -> void:
	var io := stato.io()
	if io < 0:
		return
	for zona in ["Hand", "Battlefield"]:
		for c in stato.zona(io, zona):
			var percorso := str(stato.stato_carta(c).get("Scryfall", ""))
			if percorso != "" and stato.carta(c).get("Token") != true:
				_mie_con_percorso[percorso] = _precarica_percorsi.has(percorso)
	# Pedine in campo (di tutti): quante hanno il percorso dell'illustrazione di Scryfall
	for g in stato.giocatori():
		for c in stato.zona(g, "Battlefield"):
			if stato.carta(c).get("Token") == true and not _pedine_viste.has(c):
				_pedine_viste[c] = str(stato.stato_carta(c).get("Scryfall", "")) != ""
	for c in stato.zona(io, "Battlefield"):
		var carta := stato.carta(c)
		if CartaVista.e_terra(stato.stato_carta(c)):
			_visto["terra_mia"] = true
		elif not stato.stato_carta(c).is_empty():
			_visto["creatura_mia"] = true
		if carta.get("Attacking") == true:
			_visto["attacco_mio"] = true
		if carta.get("Blocking") == true:
			_visto["blocco_mio"] = true
	# A più giocatori: chi attaccano le tue creature, secondo il combattimento che arriva dal ponte
	for gruppo in _combattimento():
		var att := _ids(gruppo.get("attaccanti"))
		var d: Variant = gruppo.get("difensore")
		if not att.is_empty() and _numero(stato.carta(att[0]).get("Controller"), -1) == io and d is Dictionary \
				and String(d.get("rif", "")) == "giocatore":
			_difensori_miei[int(d.get("id", -1))] = true
			for a in att:
				if int(_pilota.due_clic.get(a, -2)) == int(d.get("id", -1)):
					_due_clic_riusciti[a] = true
					# Il combattimento mostra la creatura contro il ritratto toccato: Forge ha accettato
					# quell'avversario anche se il pilota non torna più nella dichiarazione (prova locale del
					# 13/12/2026: con una sola creatura, eliminato presto, il controllo falliva a torto)
					_pilota.difensori_attaccati[int(d.get("id", -1))] = true
				if int(_pilota.spostamenti.get(a, -2)) == int(d.get("id", -1)):
					_spostamenti_riusciti[a] = true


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
	if _cronistoria_grande != null:
		ostacoli.append(_rettangolo_cronistoria())
	if _riquadro_area.has_area():
		ostacoli.append(_riquadro_area)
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
	if s.is_empty() or descrizione_effetto(s).get("tipo") != "radiazioni":
		return s
	var d := s.duplicate()
	var chi := _numero(stato.carta(id).get("Owner"), _numero(stato.carta(id).get("Controller"), -1))
	var quanti := conta_segnalini(stato.giocatore(chi).get("Counters"), "RAD")
	d["Type"] = "Effetto"
	var di_chi := "I tuoi segnalini radiazione" if chi == stato.io() and not stato.miei.is_empty() \
			else "Segnalini radiazione di %s" % _nome_breve(chi)
	d["OracleText"] = REGOLA_RADIAZIONI + "\n\n%s: %d" % [di_chi, quanti]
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

## I valori del JSON possono essere null: queste due funzioni danno sempre un numero o un testo.
static func _numero(v: Variant, predefinito: int = 0) -> int:
	return predefinito if v == null else int(v)


static func _parola(v: Variant, predefinita: String = "") -> String:
	return predefinita if v == null else str(v)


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


# ---------------------------------------------------------------- modalità di prova

## Le richieste a scelta e la divisione del danno sono rare con i mazzi semplici: qui si disegnano
## con dati inventati e si usano i loro comandi, perché ogni riga di codice del riquadro giri nella CI.
func _verifica_finestre() -> Array:
	var errori: Array = []
	var io := stato.io()
	var carte: Array = []
	for g in stato.giocatori():
		for c in stato.zona(g, "Battlefield") + stato.zona(g, "Graveyard"):
			if not stato.stato_carta(c).is_empty():
				carte.append(c)
	if carte.size() < 3:
		return ["carte scoperte insufficienti per la verifica dei riquadri"]

	# Foto della carta ingrandita al passaggio del mouse: cornice, testo, illustratore e copyright
	if _cartella_foto != "":
		var scelta: int = carte[0]
		for c in carte:
			if stato.stato_carta(c).get("Power") != null:
				scelta = c
				break
		_ridisegna()
		_mostra_dettaglio(scelta, false)
		_da_ridisegnare = false
		await _scatta("carta-ingrandita.png")
		_togli_dettaglio()
		# Foto della fila «Attaccanti» mentre blocchi (prova a 4 del 13/12/2026), con le carte del tavolo
		if _a_piu:
			_attaccanti_finti = carte.slice(0, mini(carte.size(), 12))
			_ridisegna()
			_da_ridisegnare = false
			await _scatta("fila-attaccanti.png")
			_attaccanti_finti = []

	stato.richiesta = {"tipo": "assegnaDanno", "richiesta": -10, "attaccante": carte[0],
		"bloccanti": [{"carta": carte[1], "letale": 2}, {"carta": carte[2], "letale": 1}],
		"difensore": {"rif": "giocatore", "id": io}, "danno": 4, "ordineLibero": false, "proposta": [2, 1, 1]}
	_ridisegna()
	_finestra_richiesta()
	if _conta_pulsanti("Conferma") != 1 or _conta_pulsanti("+") != 3:
		errori.append("riquadro del danno incompleto")
	if _cartella_foto != "":
		_da_ridisegnare = false
		await _scatta("riquadro-danno.png")
	_cambia_danno(2, -1)
	_cambia_danno(0, 1)
	if _danni != [3, 1, 0]:
		errori.append("divisione del danno non aggiornata: %s" % str(_danni))

	# Testi lunghi (modalità): due da scegliere su tre, poi Conferma
	stato.richiesta = {"tipo": "richiesta", "richiesta": -11, "metodo": "getChoices", "testo": "Scegli due modalità",
		"titolo": "", "carta": carte[0],
		"opzioni": [{"testo": "uno"}, {"testo": "due"}, {"testo": "tre"}], "min": 1, "max": 2, "predefinite": [0]}
	_finestra_prova()
	if _forma_vista != "testi" or _conta_pulsanti("Conferma · 1 (da 1 a 2)") != 1 or _conta_pulsanti("✓  uno") != 1 \
			or _conta_pulsanti("tre") != 1:
		errori.append("riquadro delle modalità incompleto: forma %s, Conferma %d, «✓  uno» %d, «tre» %d" % [_forma_vista,
			_conta_pulsanti("Conferma · 1 (da 1 a 2)"), _conta_pulsanti("✓  uno"), _conta_pulsanti("tre")])
	_scegli_opzione(2, false, 2)
	if _cartella_foto != "":
		_finestra_prova()
		await _scatta("riquadro-scelta.png")
	if _scelte_richiesta != [0, 2]:
		errori.append("scelta multipla non aggiornata: %s" % str(_scelte_richiesta))

	# Carte (cercare nel grimorio): 14 carte vere, la ricerca per nome nasconde le altre senza ridisegnare
	var opzioni: Array = []
	for i in 14:
		opzioni.append({"testo": "carta", "rif": {"rif": "carta", "id": carte[i % carte.size()]}})
	stato.richiesta = {"tipo": "richiesta", "richiesta": -12, "metodo": "getChoices", "testo": "Cerca una carta",
		"titolo": "", "carta": null, "opzioni": opzioni, "min": 1, "max": 1, "predefinite": []}
	_finestra_prova()
	if _forma_vista != "carte" or _griglia_richiesta.get_child_count() != 14 or _conta_pulsanti("Conferma · 0 di 1") != 1:
		errori.append("riquadro delle carte incompleto: forma %s, celle %d" % [_forma_vista, _griglia_richiesta.get_child_count()])
	_scegli_opzione(3, false, 1)
	_finestra_prova()
	if _scelte_richiesta != [3] or _conta_pulsanti("Conferma · 1 di 1") != 1:
		errori.append("scelta della carta non aggiornata: %s" % str(_scelte_richiesta))
	var nome := String(_griglia_richiesta.get_child(0).get_meta("nome"))
	_filtro_richiesta = nome.left(4)
	_filtra_carte()
	var visibili := 0
	for cella in _griglia_richiesta.get_children():
		if (cella as Control).visible:
			visibili += 1
			if not String(cella.get_meta("nome")).to_lower().contains(nome.left(4).to_lower()):
				errori.append("ricerca «%s»: resta visibile «%s»" % [nome.left(4), cella.get_meta("nome")])
	if visibili == 0:
		errori.append("ricerca «%s»: nessuna carta visibile" % nome.left(4))
	_filtro_richiesta = ""
	_filtra_carte()
	if _cartella_foto != "":
		await _scatta("riquadro-carte.png")

	# Numero (quanto vale X): da 0 a 5 più «Altro numero», − e + spostano il valore
	var numeri: Array = []
	for i in 6:
		numeri.append({"testo": str(i)})
	numeri.append({"testo": "Altro numero…"})
	stato.richiesta = {"tipo": "richiesta", "richiesta": -13, "metodo": "getChoices", "testo": "Quanto vale X?",
		"titolo": "", "carta": carte[0], "opzioni": numeri, "min": 0, "max": 1, "predefinite": []}
	_finestra_prova()
	for passo in [1, 1, -1, 1, 1]:
		_sposta_numero(passo)
	_finestra_prova()
	if _forma_vista != "numero" or _scelte_richiesta != [3] or _conta_pulsanti("Conferma · 3") != 1 \
			or _conta_pulsanti("Annulla") != 1:
		errori.append("riquadro del numero sbagliato: forma %s, scelta %s" % [_forma_vista, str(_scelte_richiesta)])
	for k in 10:
		_sposta_numero(1)
	if _scelte_richiesta != [5]:
		errori.append("il numero supera il massimo o tocca «Altro numero»: %s" % str(_scelte_richiesta))
	if _cartella_foto != "":
		_finestra_prova()
		await _scatta("riquadro-numero.png")

	# Carte rivelate: niente da scegliere, solo «Ho visto»
	stato.richiesta = {"tipo": "richiesta", "richiesta": -14, "metodo": "getChoices", "testo": "L'IA rivela",
		"titolo": "", "carta": null, "opzioni": opzioni.slice(0, 3), "min": 0, "max": 0, "predefinite": []}
	_finestra_prova()
	if _forma_vista != "rivela" or _conta_pulsanti("Ho visto") != 1 or _griglia_richiesta.get_child_count() != 3:
		errori.append("riquadro delle carte rivelate incompleto: forma %s" % _forma_vista)
	if _cartella_foto != "":
		await _scatta("riquadro-rivela.png")

	# Domanda sì/no: un clic risponde subito
	stato.richiesta = {"tipo": "richiesta", "richiesta": -15, "metodo": "confirm", "testo": "Vuoi pagare?",
		"titolo": "", "carta": carte[0], "opzioni": [{"testo": "Sì"}, {"testo": "No"}], "min": 1, "max": 1,
		"predefinite": [0], "coinvolte": [carte[1]]}
	_finestra_prova()
	if _forma_vista != "domanda" or _conta_pulsanti("✓  Sì") != 1 or _conta_pulsanti("No") != 1:
		errori.append("riquadro della domanda incompleto: forma %s" % _forma_vista)
	if _conta_pulsanti("Annulla") != 0:
		errori.append("la domanda sì/no ha «Annulla»: Forge vuole una risposta")

	# Prova a 4 del 13/12/2026 (War Room): la scelta dell'abilità si può annullare
	stato.richiesta = {"tipo": "richiesta", "richiesta": -27, "metodo": "getAbilityToPlay",
		"testo": "Che cosa vuoi fare con questa carta?", "titolo": "", "carta": carte[0], "min": 0, "max": 1,
		"predefinite": [0], "opzioni": [{"testo": "{T}: Add {C}."}, {"testo": "{3}, {T}: Draw a card."}]}
	_finestra_prova()
	if _forma_vista != "domanda" or _conta_pulsanti("Annulla") != 1:
		errori.append("la scelta dell'abilità non si può annullare: forma %s" % _forma_vista)

	# Ordinare tre abilità: ◀ ▶ e lo scambio (quello del trascinamento) cambiano l'ordine,
	# «Ordine predefinito» lo rimette come lo propone Forge
	stato.richiesta = {"tipo": "richiesta", "richiesta": -16, "metodo": "order", "titolo": "Ordina le abilità",
		"testo": "Si risolve per prima: il primo in alto", "carta": null, "min": 3, "max": 3, "predefinite": [0, 1, 2],
		"opzioni": [{"testo": "Abilità innescata A", "carta": carte[0]},
			{"testo": "B", "rif": {"rif": "carta", "id": carte[1]}}, {"testo": "C"}]}
	_finestra_prova()
	if _forma_vista != "ordina" or _conta_pulsanti("Conferma l'ordine") != 1 or _conta_pulsanti("▲") != 3:
		errori.append("riquadro dell'ordine incompleto: forma %s" % _forma_vista)
	_sposta_ordine(0, 1)
	_scambia_ordine(2, 0)
	_sposta_ordine(0, -1)
	if _scelte_richiesta != [2, 0, 1]:
		errori.append("ordine non aggiornato: %s invece di [2, 0, 1]" % str(_scelte_richiesta))
	_finestra_prova()
	if _cartella_foto != "":
		await _scatta("riquadro-ordine.png")
	for b in _livello.find_children("*", "Button", true, false):
		if (b as Button).text == "Ordine predefinito":
			(b as Button).pressed.emit()
	if _scelte_richiesta != [0, 1, 2]:
		errori.append("«Ordine predefinito» non rimette l'ordine di Forge: %s" % str(_scelte_richiesta))
	errori.append_array(await _verifica_finestre_fase6(carte))
	stato.richiesta = {}
	_ridisegna()
	return errori


## Le tre finestre della Issue #36 (Fase 6): dividere, scegliere alcune carte in ordine, numero oltre l'elenco
## e numero scritto. Richieste inventate con carte e giocatori veri della partita.
func _verifica_finestre_fase6(carte: Array) -> Array:
	var errori: Array = []
	var altri: Array = []
	for g in stato.giocatori():
		if g != stato.io():
			altri.append(g)
	# Dividere 3 danni tra una creatura e un giocatore, almeno 1 ciascuno (Arc Lightning)
	stato.richiesta = {"tipo": "dividi", "richiesta": -20, "carta": carte[0], "etichetta": "danno", "danno": true,
		"quantita": 3, "almenoUno": true, "proposta": [2, 1],
		"voci": [{"testo": "creatura", "rif": {"rif": "carta", "id": carte[1]}, "massimo": 3, "letale": 2},
			{"testo": "giocatore", "rif": {"rif": "giocatore", "id": altri[0]}, "massimo": 3}]}
	_finestra_prova()
	if _conta_pulsanti("Conferma") != 1 or _conta_pulsanti("+") != 2 or _spento("Conferma"):
		errori.append("finestra «dividi» incompleta o Conferma spenta con la proposta valida")
	if not _contiene_testo(_livello, "letale"):
		errori.append("finestra «dividi»: manca «letale» sulla creatura con 2 danni su 2")
	if _cartella_foto != "":
		await _scatta("riquadro-dividi.png")
	_cambia_danno(1, -1)
	_finestra_prova()
	if _danni != [2, 0] or not _spento("Conferma"):
		errori.append("finestra «dividi»: con un bersaglio a 0 Conferma deve spegnersi (%s)" % str(_danni))
	_cambia_danno(1, 1)
	_cambia_danno(0, -1)
	_cambia_danno(1, 1)
	_finestra_prova()
	if _danni != [1, 2] or _spento("Conferma"):
		errori.append("finestra «dividi»: divisione 1 e 2 non accettata (%s)" % str(_danni))
	# La carta che causa la scelta, grande a sinistra della finestra (prova del 10/12/2026)
	if _carta_che_chiede_vista != carte[0]:
		errori.append("finestra «dividi»: manca la carta grande che causa la scelta (%d)" % _carta_che_chiede_vista)

	# Mana di tre colori (Orb of Dragonkind, prova del 10/12/2026): icone, righe tutte visibili, Conferma leggibile
	stato.richiesta = {"tipo": "dividi", "richiesta": -24, "carta": null, "fonte": carte[1], "etichetta": "mana",
		"danno": false, "quantita": 2, "almenoUno": false, "proposta": [2, 0, 0],
		"voci": [{"testo": "Rosso", "mana": "R", "massimo": 2}, {"testo": "Verde", "mana": "G", "massimo": 2},
			{"testo": "Blu", "mana": "U", "massimo": 2}]}
	_carta_che_chiede_vista = -1
	_finestra_prova()
	var scorrevoli := _livello.find_children("*", "ScrollContainer", true, false).filter(
			func(x): return (x as ScrollContainer).vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED)
	if _conta_pulsanti("+") != 3 or not scorrevoli.is_empty() or _carta_che_chiede_vista != carte[1]:
		errori.append("finestra del mana: + %d, elenchi che scorrono %d, carta %d" % [_conta_pulsanti("+"), scorrevoli.size(), _carta_che_chiede_vista])
	if _cartella_foto != "":
		await _scatta("riquadro-mana.png")

	# Profetizza 2: da nessuna a tutte in fondo; il numero è l'ordine di scelta
	stato.richiesta = {"tipo": "richiesta", "richiesta": -21, "metodo": "order", "testo": "Seleziona le carte da mettere in fondo al tuo grimorio",
		"titolo": "", "carta": null, "gruppo": "Carte da mettere sul fondo", "min": 0, "max": 2, "predefinite": [],
		"opzioni": [{"testo": "a", "rif": {"rif": "carta", "id": carte[0]}}, {"testo": "b", "rif": {"rif": "carta", "id": carte[1]}}]}
	_finestra_prova()
	if _forma_vista != "sottoinsieme" or _conta_pulsanti("Conferma · 0") != 1 or not _contiene_testo(_livello, "Carte da mettere sul fondo"):
		errori.append("finestra del sottoinsieme incompleta: forma %s" % _forma_vista)
	_scegli_opzione(1, false, 2)
	_scegli_opzione(0, false, 2)
	_finestra_prova()
	if _scelte_richiesta != [1, 0] or _conta_pulsanti("Conferma · 2") != 1:
		errori.append("sottoinsieme: scelte %s invece di [1, 0]" % str(_scelte_richiesta))
	_scegli_opzione(1, false, 2)
	_finestra_prova()
	if _scelte_richiesta != [0]:
		errori.append("sottoinsieme: un secondo clic non rimette la carta fra quelle che restano (%s)" % str(_scelte_richiesta))
	if _cartella_foto != "":
		await _scatta("riquadro-sottoinsieme.png")

	# Quanto vale X, oltre 9: «Altro…» con il numero
	var numeri: Array = []
	for i in 10:
		numeri.append({"testo": str(i)})
	numeri.append({"testo": "Altro..."})
	stato.richiesta = {"tipo": "richiesta", "richiesta": -22, "metodo": "getChoices", "testo": "Quanto vale X?",
		"titolo": "", "carta": carte[0], "opzioni": numeri, "min": 0, "max": 1, "predefinite": [], "altroNumero": true}
	_finestra_prova()
	for k in 12:
		_sposta_numero(1)
	_finestra_prova()
	if _forma_vista != "numero" or _numero_libero != 12 or _scelte_richiesta != [10] or _conta_pulsanti("Conferma · 12") != 1:
		errori.append("numero oltre l'elenco: valore %d, scelta %s" % [_numero_libero, str(_scelte_richiesta)])
	if _livello.find_children("*", "LineEdit", true, false).is_empty():
		errori.append("numero oltre l'elenco: manca il campo per scriverlo")
	for k in 4:
		_sposta_numero(-1)
	if _numero_libero != -1 or _scelte_richiesta != [8]:
		errori.append("numero oltre l'elenco: tornando a 8 deve valere l'opzione 8 (%d, %s)" % [_numero_libero, str(_scelte_richiesta)])
	_imposta_numero(25)
	if _cartella_foto != "":
		_finestra_prova()
		await _scatta("riquadro-numero-oltre.png")

	# X da pagare con il mana (Leyline Tyrant, prova a 4 del 13/12/2026): quanto puoi pagare, che cosa ottieni,
	# avviso se scegli troppo e «Il massimo»
	var con_mana := numeri.duplicate(true)
	stato.richiesta = {"tipo": "richiesta", "richiesta": -24, "metodo": "getChoices",
		"testo": "Scegli any amount of red mana to pay per Leyline Tyrant", "titolo": "", "carta": carte[0],
		"opzioni": con_mana, "min": 1, "max": 1, "predefinite": [], "altroNumero": true,
		"mana": {"colore": "R", "puoi": 2, "riserva": 1, "effetto": "When you do, Leyline Tyrant deals that much damage to any target."}}
	_finestra_prova()  # la richiesta nuova azzera il numero scelto: si sceglie dopo averla aperta
	_imposta_numero(3)
	_finestra_prova()
	if not _testo_presente("Puoi pagare ancora al massimo 2 mana rosso (1 già nella tua riserva).") \
			or not _testo_presente("Con 3 non riuscirai a pagare: il massimo è 2.") or _conta_pulsanti("Il massimo · 2") != 1:
		var viste: Array = []
		for l in _livello.find_children("*", "Label", true, false):
			if (l as Label).text.contains("pagare") or (l as Label).text.contains("Paghi"):
				viste.append((l as Label).text)
		errori.append("scelta di X: mancano il mana che puoi pagare, l'avviso o «Il massimo» (forma %s, scritte %s, pulsanti %d)" % [
				_forma_vista, str(viste), _conta_pulsanti("Il massimo · 2")])
	_imposta_numero(2)
	_finestra_prova()
	if not _testo_presente("Paghi 2 mana rosso: X = 2 per «When you do, Leyline Tyrant deals that much damage to any target.»") \
			or _conta_pulsanti("Il massimo · 2") != 0:
		errori.append("scelta di X: con 2 deve dire che cosa ottieni, senza «Il massimo»")
	if _cartella_foto != "":
		await _scatta("riquadro-numero-mana.png")
	if not senza_pagamento_automatico({"ok": {"testo": "Auto", "attivo": false}}) \
			or senza_pagamento_automatico({"ok": {"testo": "Auto", "attivo": true}}) \
			or senza_pagamento_automatico({"ok": {"testo": "OK", "attivo": false}}):
		errori.append("pagamento: l'avviso «Auto spento» non riconosce il pulsante")

	# Numero scritto (dopo «Altro…», quando il ponte non lo conosce già)
	stato.richiesta = {"tipo": "richiesta", "richiesta": -23, "metodo": "showInputDialog",
		"testo": "Inserisci un numero compreso tra 0 e 30:", "titolo": "Quante volte?", "carta": null, "opzioni": [],
		"min": 0, "max": 0, "predefinite": [], "numerico": true, "iniziale": ""}
	_finestra_prova()
	if _forma_vista != "scrivi" or _conta_pulsanti("Annulla") != 1 or not _spento("Conferma"):
		errori.append("finestra del numero scritto: forma %s, Conferma deve essere spenta senza numero" % _forma_vista)
	_sposta_scritto(1)
	_sposta_scritto(1)
	_finestra_prova()
	if _testo_scritto != "2" or _spento("Conferma"):
		errori.append("numero scritto: − e + non funzionano (%s)" % _testo_scritto)
	_testo_scritto = "dodici"
	if _scritto_valido():
		errori.append("numero scritto: «dodici» non deve valere")
	if PilotaAutomatico.numero_suggerito(stato.richiesta) != "0":
		errori.append("pilota: per «tra 0 e 30» deve scrivere 0, non %s" % PilotaAutomatico.numero_suggerito(stato.richiesta))
	_testo_scritto = "14"
	if _cartella_foto != "":
		_finestra_prova()
		await _scatta("riquadro-scrivi.png")
	return errori


## Se il pulsante della finestra con quel testo è spento (o manca, così i controlli falliscono).
func _spento(testo: String) -> bool:
	for b in _livello.find_children("*", "Button", true, false):
		if (b as Button).text == testo:
			return (b as Button).disabled
	return true


## Pila con molti oggetti (rara con i mazzi della CI): si disegna con righe inventate e si controlla
## che si vedano 3 righe più «…e altri N sotto», tutte sopra il testo della richiesta (y 470; a più giocatori y 584).
func _verifica_pila() -> Array:
	var errori: Array = []
	var carte: Array = []
	for g in stato.giocatori():
		for c in stato.zona(g, "Battlefield") + stato.zona(g, "Graveyard"):
			if not stato.stato_carta(c).is_empty():
				carte.append(c)
	if carte.is_empty():
		return ["nessuna carta scoperta per la verifica della pila"]
	var lungo := "Un testo molto lungo che deve andare a capo e poi fermarsi con i puntini, senza uscire dalla riga " \
			+ "né coprire la riga sotto, anche se continua ancora."
	var righe: Array = []
	for i in 6:
		righe.append({"carta": carte[i % carte.size()], "chi": stato.giocatori()[i % 2], "testo": lungo,
			"tipo": ["lancio", "magia", "innescata", "attivata", "magia", "magia"][i], "magia": i in [0, 1, 4, 5]})
	_ridisegna()
	var prima := _righe_pila_disegnate
	var scritte_prima := _scritte.size()
	_livello.add_child(Piano3D.pannello_scuro(_rettangolo_pila(), Stile.OTTONE_SCURO))
	var quante := _disegna_pila(righe, false)
	if quante != RIGHE_PILA or _righe_pila_disegnate - prima != RIGHE_PILA:
		errori.append("pila con 6 oggetti: righe disegnate %d invece di %d" % [quante, RIGHE_PILA])
	var altri := false
	for k in range(scritte_prima, _scritte.size()):
		var c: Control = _scritte[k]
		if c is Label and (c as Label).text == "…e altri %d sotto" % (6 - RIGHE_PILA):
			altri = true
		var fondo_pila: Rect2 = _rettangolo_pila()
		if c.position.y + c.size.y > fondo_pila.end.y or c.position.x + c.size.x > LARGHEZZA:
			errori.append("pila: «%s» esce dal suo spazio: %s" % [(c as Label).text if c is Label else "?", str(Rect2(c.position, c.size))])
			break
	if not altri:
		errori.append("pila con 6 oggetti: manca «…e altri %d sotto»" % (6 - RIGHE_PILA))
	if _cartella_foto != "":
		_da_ridisegnare = false
		await _scatta("pila-piena.png")
	errori.append_array(await _verifica_scelta_in_pila(righe))
	_ridisegna()
	return errori


## Issue #139: gli oggetti della pila che Forge fa scegliere si vedono tutti e si toccano, gli altri no.
func _verifica_scelta_in_pila(righe: Array) -> Array:
	var errori: Array = []
	var selezione_vera := stato.selezione
	for i in righe.size():
		righe[i]["oggetto"] = 990100 + i
	stato.selezione = {"bersagli": [{"rif": "pila", "id": 990101}, {"rif": "pila", "id": 990105}]}
	_ridisegna()
	_livello.add_child(Piano3D.pannello_scuro(_rettangolo_pila(), Stile.OTTONE_SCURO))
	_disegna_pila(righe, false)
	var toccabili := _livello.get_children().filter(func(n: Node) -> bool: return n.has_meta("pila")) \
			.map(func(n: Node) -> int: return n.get_meta("pila"))
	if toccabili != [990101, 990105]:
		errori.append("bersagli nella pila: si toccano gli oggetti %s invece di [990101, 990105]" % str(toccabili))
	if _cartella_foto != "":
		_da_ridisegnare = false
		await _scatta("pila-scelta.png")
	stato.selezione = selezione_vera
	return errori


## Commander: zone di comando disegnate per tutti e due, comandante lanciato dal client, tassa salita.
func _verifica_commander() -> Array:
	if not stato.e_commander():
		return []
	var errori: Array = []
	for g in stato.giocatori():
		if not _comando_visto.has(g):
			errori.append("zona di comando mai disegnata per il giocatore %d" % g)
	if int(_pilota.conteggi["comandante"]) == 0:
		errori.append("il pilota non ha mai lanciato il comandante dalla zona di comando")
	elif _tassa_vista < 2:
		errori.append("comandante lanciato ma la tassa mostrata non è mai salita (massimo %d)" % _tassa_vista)
	return errori


## Prova: il tavolo e sopra la finestra della richiesta inventata (a partita finita non si disegna da sola).
func _finestra_prova() -> void:
	_ridisegna()
	_finestra_richiesta()
	_da_ridisegnare = false


## C'è un'etichetta con proprio questo testo nella finestra o sul tavolo?
func _testo_presente(testo: String) -> bool:
	for l in _livello.find_children("*", "Label", true, false):
		if (l as Label).text == testo:
			return true
	return false


func _conta_pulsanti(testo: String, nodo: Node = null) -> int:
	var n := 0
	for figlio in (_livello if nodo == null else nodo).get_children():
		if figlio is Button and (figlio as Button).text == testo:
			n += 1
		n += _conta_pulsanti(testo, figlio)
	return n


func _scatta(nome: String) -> void:
	# Da fermo il gioco non disegna (project.godot, low_processor_mode): per la foto si torna a disegnare sempre
	OS.low_processor_usage_mode = false
	_piano.sveglia()
	for i in 3:
		await RenderingServer.frame_post_draw
	OS.low_processor_usage_mode = true
	var immagine := get_viewport().get_texture().get_image()
	if immagine == null:
		print("Foto non disponibile (nessun disegno, per esempio con --headless)")
		return
	DirAccess.make_dir_recursive_absolute(_cartella_foto)
	var percorso := _cartella_foto.path_join(nome)
	immagine.save_png(percorso)
	print("Foto salvata: " + percorso)


func _scelto_dal_pilota() -> bool:
	for g in _pilota.difensori_chiesti:
		if stato.giocatore_in_selezione("scelte", int(g)):
			return true
	return false


## Tavolo a più giocatori: il pilota ha scelto chi attaccare toccando un ritratto; Forge deve averlo
## accettato, il combattimento deve mostrare l'attacco verso quel giocatore e gli anelli devono essersi visti.
func _verifica_attacchi_a_piu() -> Array:
	var errori: Array = []
	var chiesti: Dictionary = _pilota.difensori_chiesti
	if _pilota.conteggi["attacchi"] > 0 and _anelli_di_attacco == 0:
		errori.append("dichiarando gli attacchi non si è mai visto l'anello sugli avversari attaccabili")
	if not _pilota.due_clic.is_empty() and _due_clic_riusciti.is_empty():
		errori.append("attacco in due clic (creatura, poi avversario) mai riuscito: provate %s" % str(_pilota.due_clic))
	if not _pilota.spostamenti.is_empty() and _spostamenti_riusciti.is_empty():
		errori.append("il clic su un altro avversario non ha mai spostato l'attacco: provati %s" % str(_pilota.spostamenti))
	if chiesti.is_empty():
		return errori
	var accettati := false
	var visti := false
	for g in chiesti:
		accettati = accettati or _pilota.difensori_attaccati.has(g)
		visti = visti or _difensori_miei.has(g)
	if not accettati:
		errori.append("Forge non ha mai accettato l'avversario scelto toccando il ritratto (chiesti %s)" % str(chiesti.keys()))
	elif not visti:
		errori.append("nessun attacco verso l'avversario scelto nel combattimento (chiesti %s, visti %s)" % [
				str(chiesti.keys()), str(_difensori_miei.keys())])
	return errori


## Controlli di fine partita per la CI: stato coerente, nessuna carta nascosta con il nome, disegno riuscito.
func _concludi_prova() -> void:
	var errori: Array = []
	var giocatori := stato.giocatori()
	if giocatori.size() != _giocatori_attesi:
		errori.append("giocatori attesi %d, trovati %d" % [_giocatori_attesi, giocatori.size()])
	if _giocatori_attesi > 2:
		errori.append_array(_verifica_attacchi_a_piu())
	if not stato.fine.get("finita", false):
		errori.append("il ponte dice che la partita non è finita")
	if stato.buchi_nella_numerazione != 0:
		errori.append("messaggi persi: %d buchi" % stato.buchi_nella_numerazione)
	var carte_viste := 0
	for g in giocatori:
		for zona in ZONE:
			for c in stato.zona(g, zona):
				var carta := stato.carta(c)
				if carta.get("Zone") != null and String(carta.get("Zone")) != zona:
					errori.append("carta %d: zona %s ma elenco %s" % [c, carta.get("Zone"), zona])
				if stato.nascosta_per_me(c) and (carta.has("Name") or not stato.stato_carta(c).is_empty()):
					errori.append("carta %d nascosta (%s) ma con i dati" % [c, zona])
				if not stato.stato_carta(c).is_empty():
					carte_viste += 1
	if carte_viste == 0:
		errori.append("nessuna carta scoperta: il disegno non avrebbe nulla da mostrare")
	if _livello.get_child_count() == 0:
		errori.append("il tavolo non ha disegnato nulla")
	print("Riuso dei pezzi del tavolo: %d riusati, %d rifatti, %d confronti con il tavolo rifatto da capo"
			% [_riuso.riusati, _riuso.rifatti, _riuso_provati])
	if _riuso_errore != "":
		errori.append("un pezzo del tavolo non si è aggiornato (riuso.gd): %s" % _riuso_errore)
	if _riuso_provati == 0:
		errori.append("il riuso dei pezzi del tavolo non è mai stato confrontato con il tavolo rifatto da capo")
	if stato.fughe > 0:
		errori.append("informazioni nascoste ricevute durante la partita: %d (prima: %s)" % [stato.fughe, stato.prima_fuga])
	if not stato.richieste_non_gestite.is_empty():
		errori.append("richieste di fasi successive arrivate: %s" % str(stato.richieste_non_gestite))
	if stato.io() >= 0:
		# Fase 4: il pilota ha giocato davvero, attraverso il client
		var mano_vista := false
		for c in stato.zona(stato.io(), "Hand"):
			mano_vista = mano_vista or not stato.stato_carta(c).is_empty()
		if not mano_vista and not stato.zona(stato.io(), "Hand").is_empty():
			errori.append("la mano del giocatore è coperta: il filtro copre troppo")
		# Nella tua mano la carta intera (o la cornice che la aspetta), anche al tavolo a più giocatori:
		# il 17/12/2026 a 4 giocatori la mano usava ancora la cornice (prova del responsabile)
		for c in stato.zona(stato.io(), "Hand"):
			var v: Variant = _viste.get(c)
			if not stato.stato_carta(c).is_empty() and v is Control and is_instance_valid(v) \
					and not (v is CartaVista.InteraInAttesa or (v as Control).has_meta("intera")):
				errori.append("la mano non usa la carta intera (%d giocatori)" % stato.giocatori().size())
				break
		if not _visto["terra_mia"]:
			errori.append("nessuna terra giocata dal giocatore")
		if not _visto["creatura_mia"]:
			errori.append("nessuna magia lanciata e pagata dal giocatore")
		for e in _scritte_sbagliate.values():
			errori.append(e)
		errori.append_array(_verifica_mouse_3d())
		# Passaggio automatico: Forge non deve fermare il pilota quando non ha niente da giocare
		if priorita_automatica and int(_fermate["inutili"]) > 0:
			errori.append("priorità automatica: fermate senza niente da giocare %d (con qualcosa: %d)" % [
				_fermate["inutili"], _fermate["utili"]])
		if int(_pagamenti[false]) > 0 or int(_pagamenti[true]) == 0:
			errori.append("carta lanciata durante il pagamento: nella pila %d volte, sparita %d volte %s" % [
				_pagamenti[true], _pagamenti[false], _pagamento_sparito])
		if not _visto["attacco_mio"]:
			errori.append("il giocatore non ha mai attaccato")
		if _pilota.conteggi["blocchi"] > 0 and not _visto["blocco_mio"]:
			errori.append("il pilota ha bloccato ma nessuna creatura risulta in blocco")
		if stato.fine.get("vincitore") == null:
			errori.append("nessun vincitore")
		# Issue #13: frecce e movimenti sono partiti davvero durante la partita
		if not Movimenti.spente():
			for tipo in ["gioca", "pesca", "tappa", "rivela", "freccia", "danno", "pila"]:
				if int(_conteggio_animazioni[tipo]) == 0:
					errori.append("animazione mai partita: %s" % tipo)
		errori.append_array(await _verifica_finestre())
		errori.append_array(await _verifica_pila())
		errori.append_array(_verifica_commander())
		errori.append_array(await _verifica_mira())
		errori.append_array(await _verifica_mano_iniziale())
		if _prova_mazzi != "":
			if not _menu_visto:
				errori.append("la schermata «Nuova partita» non è mai comparsa")
			elif stato.e_commander() != (_prova_mazzi != "semplici"):
				errori.append("partita Commander %s, ma nella schermata il pilota ha scelto «%s»" % [stato.e_commander(), _prova_mazzi])
		errori.append_array(_errori_menu)
		errori.append_array(await _verifica_attaccate_e_testo())
		errori.append_array(_verifica_testi_e_forza())
		if _precarica_ricevute < 1:
			errori.append("il ponte non ha mandato le illustrazioni del mazzo da preparare (%d)" % _precarica_ricevute)
		var preparate := _mie_con_percorso.values().count(true)
		if not _mie_con_percorso.is_empty() and preparate < _mie_con_percorso.size() * 0.9:
			errori.append("illustrazioni preparate in anticipo: solo %d delle %d carte mie viste" % [preparate, _mie_con_percorso.size()])
		var pedine_con := _pedine_viste.values().count(true)
		if not _pedine_viste.is_empty() and pedine_con == 0:
			errori.append("nessuna delle %d pedine viste ha l'illustrazione di Scryfall" % _pedine_viste.size())
		for e in _segni_sbagliati.values():
			errori.append(e)
		if int(_pilota.conteggi["selezioni"]) > 0 and _scelte_tavolo_disegnate == 0:
			errori.append("il pilota ha scelto carte sul tavolo ma il tavolo non ha mai mostrato la scelta")
		errori.append_array(await _verifica_attacco_ripetuto())
		errori.append_array(await _verifica_cronistoria())
		errori.append_array(await _verifica_menu_pausa())
		# Suoni base: tutti caricati e ognuno partito almeno una volta (anche a volume spento si contano)
		if _suoni.caricati() != Suoni.ELENCO.size():
			errori.append("suoni caricati %d su %d" % [_suoni.caricati(), Suoni.ELENCO.size()])
		for nome in Suoni.ELENCO:
			if int(_suoni.conteggio[nome]) == 0:
				errori.append("suono mai partito: %s" % nome)
	errori.append_array(_verifica_comandi_blocco())
	errori.append_array(_verifica_pilota_blocco_rifiutato())
	errori.append_array(_verifica_pilota_attacco_rifiutato())
	errori.append_array(_verifica_illustrazioni())
	errori.append_array(_verifica_prova_a_4())
	var riepilogo := "messaggi %d, turno %d, vincitore %s, carte scoperte %d, elementi disegnati %d" % [
		stato.messaggi_ricevuti, _numero(stato.partita().get("Turn")), str(stato.fine.get("vincitore")),
		carte_viste, _livello.get_child_count()]
	if stato.io() >= 0:
		riepilogo += ", azioni del pilota %s, visto %s, azioni non valide %d" % [
			str(_pilota.conteggi), str(_visto), stato.azioni_non_valide]
		riepilogo += ", pagamenti con la carta nella pila %d" % _pagamenti[true]
		riepilogo += ", priorità %s %s" % ["automatica" if priorita_automatica else "completa", str(_fermate)]
		riepilogo += ", pila più lunga vista %d, ridisegni con scelta sul tavolo %d (con la carta grande %d)" % [_pila_piena_vista, _scelte_tavolo_disegnate, _carte_scelta_mostrate]
		riepilogo += ", pillole dei segnalini %d" % _segnalini_disegnati
		riepilogo += ", finestre carte fuori dal tavolo %d, attacchi in due clic %d su %d" % [_finestre_carte_fuori,
				_due_clic_riusciti.size(), _pilota.due_clic.size()]
		riepilogo += ", attacchi spostati con un clic %d su %d" % [_spostamenti_riusciti.size(), _pilota.spostamenti.size()]
		riepilogo += ", carte attaccate disegnate %d, pedine con illustrazione %d su %d, illustrazioni da preparare %d (usate %d su %d)" % [_attaccate_disegnate, _pedine_viste.values().count(true), _pedine_viste.size(), _precarica_ricevute, _mie_con_percorso.values().count(true), _mie_con_percorso.size()]
		riepilogo += ", mano iniziale disegnata %d, fila degli attaccanti mentre blocchi %d" % [_mano_iniziale_disegnata, _fila_attaccanti_disegnate]
		riepilogo += ", cronistoria: voci %d, riquadri veri %d (chiusi dal pilota %d), combattimenti saltati spiegati %d" % [
			_cronistoria.voci.size(), _cronistoria.riquadri_creati, _riquadri_chiusi_dal_pilota, _cronistoria.avvisi_creati]
		if stato.e_commander():
			riepilogo += ", tassa più alta vista %d, danni da comandante ricevuti %d" % [
				_tassa_vista, stato.danni_da_comandante(stato.io())]
	riepilogo += ", animazioni (%s) %s" % [Movimenti.scelta, str(_conteggio_animazioni)]
	riepilogo += ", suoni %s, carte con illustrazione %d" % [str(_suoni.conteggio), CartaVista.disegnate_con_illustrazione]
	if errori.is_empty():
		print("PROVA CLIENT OK: " + riepilogo)
		get_tree().quit(0)
	else:
		print("PROVA CLIENT FALLITA: " + riepilogo)
		for e in errori.slice(0, 20):
			print("  - " + str(e))
		get_tree().quit(1)


## Prova del 17/12/2026: Esc apre e chiude il menu di pausa con tasti e clic veri, e lascia la precedenza
## alla cronistoria grande. «Menu principale» ed «Esci dal gioco» non si premono: chiuderebbero la prova.
func _verifica_menu_pausa() -> Array:
	var errori: Array = []
	_apri_cronistoria()
	await _tasto_vero(KEY_ESCAPE)
	if _cronistoria_grande != null or _pausa != null:
		errori.append("menu di pausa: con la cronistoria grande aperta Esc non la chiude o apre il menu")
	await _tasto_vero(KEY_ESCAPE)
	if _pausa == null:
		return errori + ["menu di pausa: Esc non lo apre"]
	for v in ["Torna a giocare", "Menu principale", "Esci dal gioco"]:
		if _pausa.voce(v) == null:
			errori.append("menu di pausa: manca «%s»" % v)
	if _cartella_foto != "":
		await _scatta("menu-pausa.png")
	await _tasto_vero(KEY_SPACE)
	if _pausa == null:
		errori.append("menu di pausa: la barra spaziatrice lo chiude o arriva al tavolo")
	await _tasto_vero(KEY_ESCAPE)
	if _pausa != null:
		errori.append("menu di pausa: Esc non lo chiude")
	await _tasto_vero(KEY_ESCAPE)
	if _pausa == null:
		return errori + ["menu di pausa: Esc non lo riapre"]
	await _clic_vero(_pausa.voce("Torna a giocare"))
	if _pausa != null:
		errori.append("menu di pausa: «Torna a giocare» non lo chiude")
	errori.append_array(await _verifica_pulsante_menu())
	return errori


## Tavolo 3D (Issue #114): il pulsante «Menu» in alto a sinistra apre lo stesso menu di pausa, con le tre regolazioni
## che prima stavano in alto (Animazioni, Suoni, Priorità). Tre clic su «Suoni» fanno il giro delle tre scelte e
## tornano a quella di partenza, quindi la prova non cambia niente.
func _verifica_pulsante_menu() -> Array:
	if not _pulsante_menu.is_visible_in_tree():
		return ["tavolo 3D: il pulsante «Menu» non si vede"]
	await _clic_vero(_pulsante_menu)
	if _pausa == null:
		return ["tavolo 3D: il pulsante «Menu» non apre il menu di pausa"]
	var errori: Array = []
	for v in ["Animazioni", "Suoni", "Priorità"]:
		if _pausa.voce(v) == null:
			errori.append("tavolo 3D: nel menu di pausa manca la regolazione «%s»" % v)
	var suoni := _pausa.voce("Suoni")
	if suoni != null:
		var prima := suoni.text
		await _clic_vero(suoni)
		if suoni.text == prima or suoni.text != _scritta_suoni():
			errori.append("tavolo 3D: «%s» nel menu di pausa non cambia i suoni" % prima)
		await _clic_vero(suoni)
		await _clic_vero(suoni)
		if suoni.text != prima:
			errori.append("tavolo 3D: tre clic su «Suoni» non tornano a «%s»" % prima)
	if _cartella_foto != "":
		await _scatta("menu-pausa-3d.png")
	await _clic_vero(_pausa.voce("Torna a giocare"))
	if _pausa != null:
		errori.append("tavolo 3D: «Torna a giocare» non chiude il menu aperto da «Menu»")
	return errori


func _tasto_vero(tasto: Key) -> void:
	for giu in [true, false]:
		var e := InputEventKey.new()
		e.keycode = tasto
		e.pressed = giu
		get_viewport().push_input(e)
		await get_tree().process_frame


## Prova del 15/12/2026: la cronistoria si è riempita con la partita vera; riquadro «ti ha preso di mira»,
## avviso del combattimento saltato e cronistoria grande si disegnano e si chiudono (con dati veri della partita,
## perché nelle partite della CI le IA possono non prendere mai di mira il pilota).
func _verifica_cronistoria() -> Array:
	var errori: Array = []
	var io := stato.io()
	var voci := _cronistoria.voci
	if voci.is_empty():
		return ["cronistoria vuota a fine partita"]
	# Seconda partita a 4 sul tavolo 3D (19/12/2026, 72 turni): le righe del pilota, eliminato presto, erano già
	# uscite dalla cronistoria (tiene le ultime 600 voci). Conta ogni riga aggiunta, anche quelle uscite.
	for k in ["gioca", "lancia"]:
		if not _cronistoria.verbi_visti.has("%d %s" % [io, k]):
			errori.append("cronistoria: nessuna riga «%s» del pilota" % k)
	if testo_voce({"testo": "lancia Despark su Lathliss"}, true) != "lanci Despark su Lathliss":
		errori.append("cronistoria: il verbo non passa alla seconda persona")
	# Riquadro con una carta vera di un avversario contro una tua carta vera
	var fonte := -1
	var bersaglio := -1
	for g in stato.giocatori():
		for zona in ZONE:
			for c in stato.zona(g, zona):
				if stato.stato_carta(c).is_empty():
					continue
				if g == io and bersaglio < 0:
					bersaglio = c
				elif g != io and fonte < 0:
					fonte = c
	# Pilota eliminato a più giocatori: Forge toglie le sue carte dalla partita (prima CI della 0.7.0-alpha.21).
	# Per provare il disegno del riquadro basta un'altra carta scoperta come bersaglio.
	if bersaglio < 0 and fonte >= 0:
		for g in stato.giocatori():
			for zona in ZONE:
				for c in stato.zona(g, zona):
					if bersaglio < 0 and c != fonte and not stato.stato_carta(c).is_empty():
						bersaglio = c
	if fonte < 0 or bersaglio < 0:
		return errori + ["cronistoria: niente carte scoperte per provare il riquadro"]
	# Prova del 19/12/2026: a fine partita può esserci ancora un riquadro vero da leggere («1 di 2»): OK chiudeva
	# quello e il riquadro della prova restava. Quelli veri si mettono da parte e tornano dopo la prova.
	var veri: Array = _cronistoria.riquadri.duplicate()
	_cronistoria.riquadri.clear()
	_cronistoria.riquadri.append({"pila": -1, "fonte": fonte, "chi": _numero(stato.carta(fonte).get("Controller"), -1),
		"verbo": "lancia", "carte": [bersaglio], "te": true,
		"zone": {bersaglio: "Battlefield"}, "vita": _numero(stato.giocatore(io).get("Life")) + 3, "descrizione": ""})
	_cronistoria._aggiungi(_giro(), -1, "Combattimento saltato: nessuna creatura può attaccare (prova).", -1, true)
	var prima := _riquadri_disegnati
	var avvisi_prima := _avvisi_combattimento_disegnati
	_ridisegna()
	_riquadro_bersaglio()
	if _riquadri_disegnati == prima:
		errori.append("riquadro «ti ha preso di mira» non disegnato")
	if _avvisi_combattimento_disegnati == avvisi_prima:
		errori.append("avviso del combattimento saltato non disegnato")
	if not _livello.find_children("*", "Label", true, false).any(func(l: Node) -> bool: return (l as Label).text.contains("ha preso di mira")):
		errori.append("riquadro senza il titolo «ha preso di mira»")
	if _conta_pulsanti("OK") < 1:
		errori.append("riquadro senza il pulsante OK")
	if _cartella_foto != "":
		await _scatta("riquadro-bersaglio.png")
	_chiudi_riquadro()
	if not _cronistoria.riquadri.is_empty():
		errori.append("OK non ha chiuso il riquadro")
	_cronistoria.riquadri.append_array(veri)
	# Prova del 16/12/2026 (Spinerock Knoll): un'abilità che adesso non farebbe nulla si dice anche al centro
	var prompt_prima := stato.prompt
	var pulsanti_prima := stato.pulsanti
	stato.prompt = {"testo": "Spinerock Knoll - Paga il costo in mana: {R}", "pagamento": {"tipo": "abilita",
		"condizione": "{R}, {T}: You may play the exiled card without paying its mana cost if an opponent was dealt 7 or more damage this turn"}}
	stato.pulsanti = {"ok": {"testo": "Auto", "attivo": true}, "annulla": {"testo": "Annulla", "attivo": true}, "evidenziato": "ok"}
	_ridisegna()
	var condizioni_prima := _avvisi_condizione_disegnati
	_riquadro_area = Rect2()  # il riquadro del bersaglio è appena stato chiuso
	_avviso_condizione_al_centro(true)
	if _avvisi_condizione_disegnati == condizioni_prima:
		errori.append("avviso «Adesso non farà nulla» al centro non disegnato")
	elif _conta_pulsanti("Lascia stare") < 1 or _conta_pulsanti("Paga lo stesso") < 1:
		errori.append("avviso al centro senza «Lascia stare» o «Paga lo stesso»")
	if _cartella_foto != "":
		await _scatta("avviso-condizione.png")
	stato.prompt = prompt_prima
	stato.pulsanti = pulsanti_prima
	_apri_cronistoria()
	await get_tree().process_frame
	await get_tree().process_frame
	if _righe_grandi == null or _righe_grandi.get_child_count() < voci.size():
		errori.append("cronistoria grande: righe %d per %d voci" % [
			-1 if _righe_grandi == null else _righe_grandi.get_child_count(), voci.size()])
	elif _scorri_grande.get_v_scroll_bar().max_value > _scorri_grande.size.y \
			and _scorri_grande.scroll_vertical < _scorri_grande.get_v_scroll_bar().max_value - _scorri_grande.size.y - 30:
		errori.append("cronistoria grande: non parte dall'ultima azione (scorrimento %d di %d)" % [
			_scorri_grande.scroll_vertical, _scorri_grande.get_v_scroll_bar().max_value])
	if _cartella_foto != "":
		await _scatta("cronistoria-grande.png")
	_chiudi_cronistoria()
	return errori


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
			_errori_menu.append("menu iniziale: manca «Gioca» o c'è un'ultima partita nella prova")
		# Paternità (LICENZE.md): il nome dell'autore nel menu e «Riconoscimenti» con i crediti dovuti
		var autore := _menu.get_node_or_null("autore") as Label
		if autore == null or not autore.text.contains(Menu.AUTORE):
			_errori_menu.append("menu iniziale: manca «di %s»" % Menu.AUTORE)
		for dovuto in [Menu.AUTORE, "Forge", "GPL-3.0", "Scryfall", "Wizards of the Coast", "Kenney"]:
			if not _menu.testo_riconoscimenti().contains(dovuto):
				_errori_menu.append("Riconoscimenti: manca «%s»" % dovuto)
		_menu.apri_riconoscimenti(true)
		if not _menu.has_node("riconoscimenti"):
			_errori_menu.append("Riconoscimenti: la finestra non si apre")
		_menu.apri_riconoscimenti(false)
		await get_tree().create_timer(0.2).timeout
		if _cartella_foto != "" and not _foto_menu_fatte:
			_foto_menu_fatte = true
			await _scatta("menu-iniziale.png")
			_menu.apri_impostazioni(true)
			await _scatta("menu-impostazioni.png")
			_menu.apri_impostazioni(false)
			_menu.apri_riconoscimenti(true)
			await _scatta("menu-riconoscimenti.png")
			_menu.apri_riconoscimenti(false)
		if _prova_editor and not _editor_provato:
			_editor_provato = true
			await _prova_editor_mazzi()
			_apri_menu()
			return
		if _prova_online != "":
			await _clic_vero(_menu.get_node("voce_online"))
			await _aspetta(func() -> bool: return _regia.aperta(), 5)
			_errori_menu.append_array(await _regia.prova(_prova_da_ospite, _prova_online, _prova_mazzi, _clic_vero, _aspetta, _foto_online))
			if not _errori_menu.is_empty():
				_prova_online_fallita()
			return
		await _prova_carta_gioca()


## Il pilota preme la carta «Gioca» con il mouse vero: sotto il puntatore la carta si inclina di 15 gradi e la zona
## che sente il mouse resta ferma; al clic si tappa e si apre «Nuova partita».
func _prova_carta_gioca() -> void:
	var carta := _menu.get_node("voce_gioca") as Menu.Carta
	var zona := carta.get_global_rect()
	await _premi_vero(carta, true)
	await get_tree().create_timer(0.3).timeout
	if absf(carta.gradi() - Menu.Carta.MEZZO_TAP) > 0.5 or carta.get_global_rect() != zona:
		_errori_menu.append("menu iniziale: «Gioca» sotto il mouse sta a %.1f gradi, zona %s invece di %s" % [
			carta.gradi(), carta.get_global_rect(), zona])
	await _premi_vero(carta, false)
	for _i in 20:
		if _nuova_partita != null:
			if _menu != null:
				_errori_menu.append("menu iniziale: resta aperto sotto «Nuova partita»")
			return
		await get_tree().create_timer(0.05).timeout
	_errori_menu.append("menu iniziale: il clic su «Gioca» non apre «Nuova partita»")
	_menu.gioca.emit()


## Nella prova con due giochi, senza tavolo non c'è partita: gli errori si dicono subito, senza aspettare il tempo massimo.
func _prova_online_fallita() -> void:
	print("PROVA CLIENT FALLITA: online")
	for e in _errori_menu:
		print("  - " + str(e))
	get_tree().quit(1)


func _foto_online(nome: String) -> void:
	if _cartella_foto != "":
		await get_tree().create_timer(0.3).timeout
		await _scatta(nome)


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
		_errori_menu.append(testo)
		_prova_online_fallita()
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
		_prova_nuova_partita()


## Aspetta che «condizione» sia vera, al massimo «secondi». Per le prove.
func _aspetta(condizione: Callable, secondi: float) -> bool:
	var fino := Time.get_ticks_msec() + int(secondi * 1000)
	while Time.get_ticks_msec() < fino:
		if condizione.call():
			return true
		await get_tree().create_timer(0.1).timeout
	return bool(condizione.call())


## Prova dell'editor (Fase 7, --prova-editor): «Mazzi» → copia del primo mazzo di --prova-mazzi →
## ricerca, togli e annulla, scelta del comandante → salva con un nome → torna all'elenco. Poi si gioca con quel mazzo.
func _prova_editor_mazzi() -> void:
	var nome := "Prova FRG"
	var precostruito := _prova_mazzi.split(";")[0]
	_apri_mazzi_utente()
	var mu := _mazzi_utente
	if not await _aspetta(func() -> bool: return is_instance_valid(mu) and mu.caricati(), 20):
		_errori_menu.append("Mazzi: l'elenco non è arrivato")
		return
	if nome in mu.nomi():
		# Rimasto da una prova precedente sullo stesso PC: si elimina (e così si prova anche Elimina)
		mu.scegli(nome)
		mu.elimina(true)
		if not await _aspetta(func() -> bool: return not nome in mu.nomi(), 20):
			_errori_menu.append("Mazzi: «%s» non si elimina" % nome)
			return
	# «Copia un precostruito» con il mouse vero: si cerca il mazzo e si preme la sua riga
	await _clic_vero(mu.find_child("copia_precostruito", true, false) as Control)
	var elenco := mu.find_child("elenco", true, false) as ElencoMazzi
	if elenco == null:
		_errori_menu.append("Mazzi: il clic su «Copia un precostruito» non apre l'elenco")
		return
	(mu.get_node("finestra").find_child("cerca", true, false) as LineEdit).text_changed.emit(precostruito)
	await get_tree().process_frame
	await _clic_vero(elenco.riga(0))
	var ed := _editor
	if ed == null or not await _aspetta(func() -> bool: return is_instance_valid(ed) and ed.aperto(), 20):
		_errori_menu.append("editor: «%s» non si apre" % precostruito)
		return
	if ed.totale() != 100 or ed.comandanti().size() != 1 or ed.problema() != "" or not ed.modificato():
		_errori_menu.append("editor: copia di «%s» con %d carte, comandanti %s, problema «%s», modificato %s" % [
			precostruito, ed.totale(), str(ed.comandanti()), ed.problema(), str(ed.modificato())])
	ed.cerca("Sol Ring")
	if not await _aspetta(func() -> bool: return not ed.risultati().is_empty() and ed.risultati()[0] == "Sol Ring", 20):
		_errori_menu.append("editor: la ricerca «Sol Ring» dà %s" % str(ed.risultati().slice(0, 5)))
	var prima := String(ed.nomi_carte()[0]) if not ed.nomi_carte().is_empty() else ""
	ed.togli(prima)
	if ed.totale() != 99 or not await _aspetta(func() -> bool: return ed.verificato() and ed.problema().begins_with("Servono almeno"), 20):
		_errori_menu.append("editor: tolta «%s», %d carte e problema «%s»" % [prima, ed.totale(), ed.problema()])
	ed.annulla_modifiche()
	if ed.totale() != 100 or ed.problema() != "":
		_errori_menu.append("editor: «Annulla modifiche» lascia %d carte e «%s»" % [ed.totale(), ed.problema()])
	ed.cambia_comandante()
	if not await _aspetta(func() -> bool: return ed.sceglie_comandante() and ed.totale_risultati() > 0 and ed.risultati().size() > 0, 20):
		_errori_menu.append("editor: la scelta del comandante non mostra carte")
	ed.cambia_comandante()
	ed.scegli_tipo("Artifact")
	await _aspetta(func() -> bool: return ed.totale_risultati() > 0, 20)
	if _cartella_foto != "":
		await _aspetta(func() -> bool: return not illustrazioni.occupata(), 10)
		await _scatta("editor-mazzo.png")
	ed.rinomina(nome)
	ed.salva()
	if not await _aspetta(func() -> bool: return is_instance_valid(ed) and not ed.modificato(), 20):
		_errori_menu.append("editor: «%s» non si salva" % nome)
		return
	ed.esci()
	mu = _mazzi_utente
	if mu == null or not await _aspetta(func() -> bool: return is_instance_valid(mu) and nome in mu.nomi() \
			and mu.scelto() == nome and not mu.dettaglio().is_empty(), 20):
		_errori_menu.append("Mazzi: dopo il salvataggio manca «%s»" % nome)
		return
	if int(mu.dettaglio().get("totale", 0)) != 100 or mu.dettaglio().has("problema"):
		_errori_menu.append("Mazzi: «%s» salvato con %s carte" % [nome, str(mu.dettaglio().get("totale"))])
	if _cartella_foto != "":
		await _aspetta(func() -> bool: return not illustrazioni.occupata(), 10)
		await _scatta("mazzi-utente.png")
	_mazzo_prova = nome
	print("[client] prova editor: «%s» copiato, cambiato, salvato" % nome)
	await _prova_nuovo_mazzo()


## Prova del 16/12/2026: un mazzo nuovo fatto solo con clic veri del mouse, come una persona. Prima la prova chiamava
## le funzioni dell'editor direttamente e non si accorgeva che i clic sulle carte non arrivavano.
## «Nuovo mazzo» → tieni premuto (ingrandisce, non sceglie) → clic sul comandante → Maiusc+clic sulle terre base →
## clic, tasto destro, «+» e «−» della lista → Salva → l'elenco lo mostra pronto da giocare.
func _prova_nuovo_mazzo() -> void:
	var nome := "Prova nuova FRG"
	var comandante := "Wyleth, Soul of Steel"
	var mu := _mazzi_utente
	if mu == null or not await _aspetta(func() -> bool: return is_instance_valid(mu) and mu.caricati(), 20):
		_errori_menu.append("nuovo mazzo: l'elenco dei mazzi non c'è")
		return
	if nome in mu.nomi():
		mu.scegli(nome)
		mu.elimina(true)
		await _aspetta(func() -> bool: return not nome in mu.nomi(), 20)
	await _clic_vero(mu.find_child("nuovo_mazzo", true, false) as Control)
	var ed := _editor
	if ed == null or not await _aspetta(func() -> bool: return is_instance_valid(ed) and ed.aperto() \
			and ed.sceglie_comandante() and ed.risultati().size() > 0 and ed.cella_catalogo(String(ed.risultati()[0])) != null, 20):
		_errori_menu.append("nuovo mazzo: il clic su «Nuovo mazzo» non apre la scelta del comandante")
		return
	for n in ed.risultati():
		if String(n).begins_with("A-"):
			_errori_menu.append("nuovo mazzo: carta solo digitale fra i comandanti: %s" % n)
			break
	# Tieni premuto: si apre la carta grande e al rilascio non si sceglie niente
	var prima: Control = ed.cella_catalogo(String(ed.risultati()[0]))
	await _premi_vero(prima, true)
	await get_tree().create_timer(EditorMazzo.TIENI_MS / 1000.0 + 0.3).timeout
	var ingrandita := ed.zoom_aperto()
	await _premi_vero(prima, false)
	if not ingrandita or ed.zoom_aperto() or not ed.comandanti().is_empty():
		_errori_menu.append("nuovo mazzo: tieni premuto → ingrandita %s, chiusa dopo %s, comandanti %s" % [
			str(ingrandita), str(not ed.zoom_aperto()), str(ed.comandanti())])
	# Clic sul comandante
	ed.cerca(comandante)
	if not await _aspetta(func() -> bool: return ed.cella_catalogo(comandante) != null, 20):
		_errori_menu.append("nuovo mazzo: «%s» non è fra i comandanti" % comandante)
		return
	await _clic_vero(ed.cella_catalogo(comandante))
	if not await _aspetta(func() -> bool: return ed.comandanti() == [comandante] and not ed.sceglie_comandante(), 10):
		_errori_menu.append("nuovo mazzo: il clic sul comandante non lo sceglie (%s)" % str(ed.comandanti()))
		return
	# 90 Montagne con Maiusc+clic, 10 Pianure con clic, una tolta col tasto destro: 1 + 90 + 9 = 100
	for terra in [["Mountain", 9, true], ["Plains", 10, false]]:
		var t := String(terra[0])
		ed.cerca(t)
		if not await _aspetta(func() -> bool: return ed.cella_catalogo(t) != null, 20):
			_errori_menu.append("nuovo mazzo: «%s» non si trova" % t)
			return
		for i in int(terra[1]):
			await _clic_vero(ed.cella_catalogo(t), bool(terra[2]))
	await _clic_vero(ed.cella_catalogo("Plains"), false, MOUSE_BUTTON_RIGHT)
	if ed.quantita("Mountain") != 90 or ed.quantita("Plains") != 9 or ed.totale() != 100:
		_errori_menu.append("nuovo mazzo: dopo i clic %d Montagne, %d Pianure, %d carte" % [
			ed.quantita("Mountain"), ed.quantita("Plains"), ed.totale()])
	# «+» e «−» della lista: non si sovrappongono e funzionano
	await get_tree().process_frame
	var piu := ed.pulsante_riga("Plains", true)
	var meno := ed.pulsante_riga("Plains", false)
	if piu == null or meno == null:
		_errori_menu.append("nuovo mazzo: mancano «+» e «−» nella riga delle Pianure")
	else:
		var riga := (piu.get_parent() as Control).get_global_rect()
		if piu.get_global_rect().intersects(meno.get_global_rect()) or piu.size.y > riga.size.y or meno.size.y > riga.size.y:
			_errori_menu.append("nuovo mazzo: «+» %s e «−» %s si sovrappongono o escono dalla riga %s" % [
				str(piu.get_global_rect()), str(meno.get_global_rect()), str(riga)])
		await _clic_vero(piu)
		var dopo_piu := ed.quantita("Plains")
		await get_tree().process_frame
		await _clic_vero(ed.pulsante_riga("Plains", false))
		if dopo_piu != 10 or ed.quantita("Plains") != 9:
			_errori_menu.append("nuovo mazzo: «+» porta le Pianure a %d, «−» a %d" % [dopo_piu, ed.quantita("Plains")])
	if not await _aspetta(func() -> bool: return ed.verificato() and ed.problema() == "" and ed.totale() == 100, 20):
		_errori_menu.append("nuovo mazzo: Forge non lo accetta: «%s»" % ed.problema())
	if _cartella_foto != "":
		ed.cerca("")
		await _aspetta(func() -> bool: return ed.risultati().size() > 0, 20)
		await _aspetta(func() -> bool: return not illustrazioni.occupata(), 10)
		await _scatta("editor-nuovo-mazzo.png")
	ed.rinomina(nome)
	await _clic_vero(ed.find_child("salva", true, false) as Control)
	if not await _aspetta(func() -> bool: return is_instance_valid(ed) and not ed.modificato(), 20):
		_errori_menu.append("nuovo mazzo: il clic su Salva non salva")
		return
	await _prova_copia_incolla(ed, comandante)
	await _prova_versioni(ed, comandante)
	ed.esci()
	mu = _mazzi_utente
	if mu == null or not await _aspetta(func() -> bool: return is_instance_valid(mu) and nome in mu.nomi() \
			and mu.scelto() == nome and not mu.dettaglio().is_empty(), 20):
		_errori_menu.append("nuovo mazzo: dopo il salvataggio manca «%s» nell'elenco" % nome)
		return
	if int(mu.dettaglio().get("totale", 0)) != 100 or mu.dettaglio().has("problema"):
		_errori_menu.append("nuovo mazzo: «%s» salvato con %s carte, problema %s" % [nome,
			str(mu.dettaglio().get("totale")), str(mu.dettaglio().get("problema", ""))])
	print("[client] prova editor: «%s» fatto con i clic, 100 carte, salvato" % nome)


## Issue #97: «Copia lista» e «Incolla lista» con clic veri. Senza finestra (CI) Godot non ha appunti veri: l'editor
## usa appunti finti nello stesso punto, i pulsanti e il ponte sono quelli veri.
## 1) Copia: il comandante è la prima riga. 2) Una lista come quelle di Moxfield, con il comandante nella sezione
## «Commander» in fondo, una riserva e una carta inventata: comandante giusto, riserva fuori, carta inventata elencata.
## 3) Il giro completo: la lista copiata torna lo stesso mazzo. Poi «Annulla modifiche» torna al mazzo salvato.
func _prova_copia_incolla(ed: EditorMazzo, comandante: String) -> void:
	await _clic_vero(ed.find_child("copia_lista", true, false) as Control)
	var copiata := EditorMazzo.leggi_appunti()
	var righe := copiata.split("\n", false)
	var montagne := Array(righe).filter(func(r: String) -> bool: return r.begins_with("90 Mountain ("))
	var pianure := Array(righe).filter(func(r: String) -> bool: return r.begins_with("9 Plains ("))
	if righe.is_empty() or not righe[0].begins_with("1 " + comandante + " (") or montagne.size() != 1 or pianure.size() != 1:
		_errori_menu.append("copia lista: appunti %s" % str(righe))
		return
	EditorMazzo.scrivi_appunti("Deck\n90 Mountain\n9 Plains\n1 Carta Inventata FRG\n\nSideboard\n1 Lightning Bolt\n\nCommander\n1 %s\n" % comandante)
	await _clic_vero(ed.find_child("incolla_lista", true, false) as Control)
	if not await _aspetta(func() -> bool: return not ed.ultimo_incolla().is_empty() and ed.finestra_aperta() != null, 20):
		_errori_menu.append("incolla lista: il ponte non risponde o la finestra con le carte non riconosciute non si apre")
		return
	var esito := ed.ultimo_incolla()
	if ed.comandanti() != [comandante] or ed.totale() != 100 or String(esito.get("comandanteDa", "")) != "intestazione" \
			or esito.get("nonRiconosciute", []) != ["Carta Inventata FRG"] or esito.get("fuori", []) != ["Lightning Bolt"] \
			or not ed.testo_finestra().contains("Carta Inventata FRG") or not ed.testo_finestra().contains("Lightning Bolt"):
		_errori_menu.append("incolla lista (sezione Commander): comandanti %s, %d carte, da %s, non riconosciute %s, fuori %s" % [
			str(ed.comandanti()), ed.totale(), str(esito.get("comandanteDa")), str(esito.get("nonRiconosciute")), str(esito.get("fuori"))])
	if _cartella_foto != "":
		await _aspetta(func() -> bool: return not illustrazioni.occupata(), 10)
		await _scatta("editor-incolla.png")
	await _clic_vero(ed.finestra_aperta().find_child("chiudi", true, false) as Control)
	if ed.finestra_aperta() != null:
		_errori_menu.append("incolla lista: «Chiudi» non chiude la finestra")
	# Il giro completo: la lista copiata da qui, senza intestazioni, ha il comandante in prima riga
	EditorMazzo.scrivi_appunti(copiata)
	await _clic_vero(ed.find_child("incolla_lista", true, false) as Control)
	if not await _aspetta(func() -> bool: return String(ed.ultimo_incolla().get("comandanteDa", "")) == "prima", 20):
		_errori_menu.append("incolla lista (giro completo): %s" % str(ed.ultimo_incolla().get("comandanteDa")))
		return
	if ed.comandanti() != [comandante] or ed.totale() != 100 or ed.quantita("Mountain") != 90 or not ed.modificato() \
			or not ed.ultimo_incolla().get("nonRiconosciute", [1]).is_empty():
		_errori_menu.append("incolla lista (giro completo): comandanti %s, %d carte, %d Montagne" % [
			str(ed.comandanti()), ed.totale(), ed.quantita("Mountain")])
	ed.annulla_modifiche()
	if ed.modificato():
		_errori_menu.append("incolla lista: «Annulla modifiche» non torna al mazzo salvato")
	print("[client] prova editor: copia e incolla della lista, comandante per primo")


## Scelta della versione grafica (16/12/2026), con clic veri: la sigla del set nella riga delle Pianure apre la
## finestra con la versione in uso già scelta e le immagini chieste solo per le carte che si vedono; un clic su
## un'altra stampa e «Usa» la mettono nel mazzo; Esc chiude la finestra del comandante senza uscire
## dall'editor; «Copia lista» scrive la versione nuova e il salvataggio la tiene.
func _prova_versioni(ed: EditorMazzo, comandante: String) -> void:
	await get_tree().process_frame
	var prima := ed.versione("Plains")
	await _clic_vero(ed.pulsante_versione("Plains"))
	var fv := ed.versioni_aperte()
	if fv == null or not await _aspetta(func() -> bool: return is_instance_valid(fv) and fv.caricate(), 20):
		_errori_menu.append("versioni: il clic sulla sigla delle Pianure non apre la finestra o il ponte non risponde")
		return
	var stampe := fv.stampe()
	var in_uso := fv.indice_scelto()
	if stampe.size() < 10 or in_uso < 0 or String(stampe[in_uso].get("set")) != String(prima.get("set")) \
			or String(stampe[in_uso].get("numero")) != String(prima.get("numero")):
		_errori_menu.append("versioni: %d stampe delle Pianure, in uso %d (%s), nel mazzo %s" % [stampe.size(), in_uso,
			str(stampe[in_uso] if in_uso >= 0 else {}), str(prima)])
		return
	await get_tree().process_frame
	await get_tree().process_frame
	var chieste := fv.immagini_chieste()
	if chieste < 8 or chieste >= stampe.size():
		_errori_menu.append("versioni: chieste %d immagini su %d stampe (solo quelle che si vedono)" % [chieste, stampe.size()])
	if _cartella_foto != "":
		await _aspetta(func() -> bool: return not illustrazioni.occupata(), 15)
		await _scatta("editor-versioni.png")
	var altra := 1 if in_uso == 0 else 0
	await _clic_vero(fv.cella(altra))
	if fv.indice_scelto() != altra:
		_errori_menu.append("versioni: il clic sulla stampa %d non la sceglie (%d)" % [altra, fv.indice_scelto()])
	await _clic_vero(fv.find_child("usa", true, false) as Control)
	var nuova := {"set": String(stampe[altra].get("set")), "numero": String(stampe[altra].get("numero"))}
	if ed.versioni_aperte() != null or ed.versione("Plains") != nuova or not ed.modificato():
		_errori_menu.append("versioni: dopo «Usa» finestra %s, Pianure %s invece di %s" % [
			str(ed.versioni_aperte() != null), str(ed.versione("Plains")), str(nuova)])
		return
	# Il comandante: la finestra si apre anche dal suo riquadro; il filtro dei set; Esc chiude solo la finestra
	await get_tree().process_frame
	await _clic_vero(ed.pulsante_versione(comandante))
	fv = ed.versioni_aperte()
	if fv == null or not await _aspetta(func() -> bool: return is_instance_valid(fv) and fv.caricate(), 20):
		_errori_menu.append("versioni: la sigla del comandante non apre la finestra")
		return
	fv.filtra("zzzz")
	if fv.cella(0) != null:
		_errori_menu.append("versioni: il filtro «zzzz» lascia delle stampe")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	get_viewport().push_input(esc)
	await get_tree().process_frame
	if ed.versioni_aperte() != null or _editor != ed or not ed.aperto():
		_errori_menu.append("versioni: Esc non chiude la finestra o chiude l'editor")
		return
	await _clic_vero(ed.find_child("copia_lista", true, false) as Control)
	var riga := "9 Plains (%s) %s" % [nuova["set"], nuova["numero"]]
	if not riga in EditorMazzo.leggi_appunti().split("\n", false):
		_errori_menu.append("versioni: la lista copiata non ha «%s»" % riga)
	await _clic_vero(ed.find_child("salva", true, false) as Control)
	if not await _aspetta(func() -> bool: return is_instance_valid(ed) and not ed.modificato(), 20):
		_errori_menu.append("versioni: il mazzo con la versione nuova non si salva")
		return
	ed.annulla_modifiche()  # torna al mazzo come l'ha salvato il ponte
	if ed.versione("Plains") != nuova:
		_errori_menu.append("versioni: salvate le Pianure %s invece di %s" % [str(ed.versione("Plains")), str(nuova)])
	print("[client] prova editor: versione delle Pianure cambiata in %s #%s e salvata" % [nuova["set"], nuova["numero"]])


## Un clic vero del mouse al centro di un controllo: passa da Godot come quello di una persona, quindi si accorge
## se qualcosa copre il controllo o si prende il clic.
func _clic_vero(c: Control, maiusc := false, tasto := MOUSE_BUTTON_LEFT) -> void:
	if c == null:
		_errori_menu.append("clic vero: controllo mancante")
		return
	await _premi_vero(c, true, maiusc, tasto)
	await _premi_vero(c, false, maiusc, tasto)


func _premi_vero(c: Control, giu: bool, maiusc := false, tasto := MOUSE_BUTTON_LEFT) -> void:
	var punto := c.get_global_rect().get_center()
	if giu:
		var mossa := InputEventMouseMotion.new()
		mossa.position = punto
		mossa.global_position = punto
		get_viewport().push_input(mossa, true)
	var e := InputEventMouseButton.new()
	e.button_index = tasto
	e.pressed = giu
	e.position = punto
	e.global_position = punto
	e.shift_pressed = maiusc
	e.button_mask = (MOUSE_BUTTON_MASK_LEFT if tasto == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT) if giu else 0
	get_viewport().push_input(e, true)
	await get_tree().process_frame


## Pilota della prova nella schermata: ricerca, filtro dei colori, poi la scelta di --prova-mazzi.
func _prova_nuova_partita() -> void:
	var np := _nuova_partita
	await get_tree().create_timer(0.3).timeout
	var arm := "Arm for Battle [CMR] [2020]"
	var tutti := np.nomi_visibili().size()
	if tutti < 100:
		_errori_menu.append("schermata «Nuova partita»: solo %d mazzi nell'elenco" % tutti)
	np.cerca("arm for")
	if not arm in np.nomi_visibili():
		_errori_menu.append("ricerca «arm for»: manca %s (%s)" % [arm, str(np.nomi_visibili())])
	np.cerca("wyleth")
	# I mazzi dell'utente (per esempio «Prova FRG» salvato da una prova precedente sullo stesso PC) non contano:
	# fra i precostruiti con Wyleth c'è solo Arm for Battle
	var precostruiti_wyleth := np.nomi_visibili().filter(func(n: String) -> bool: return not n.begins_with(NuovaPartita.UTENTE))
	if precostruiti_wyleth != [arm] or (_mazzo_prova != "" and not NuovaPartita.UTENTE + _mazzo_prova in np.nomi_visibili()):
		_errori_menu.append("ricerca per comandante «wyleth»: %s" % str(np.nomi_visibili()))
	np.cerca("")
	np.scambia_colore("R")
	np.scambia_colore("W")
	var rw := np.nomi_visibili().size()
	if rw == 0 or rw >= tutti or not arm in np.nomi_visibili():
		_errori_menu.append("filtro dei colori R+W: %d mazzi su %d" % [rw, tutti])
	np.scambia_colore("R")
	np.scambia_colore("W")
	if np.nomi_visibili().size() != tutti:
		_errori_menu.append("filtro dei colori tolto: %d mazzi su %d" % [np.nomi_visibili().size(), tutti])
	if _prova_mazzi == "" or _prova_mazzi == "semplici":
		np.scegli_formato("semplici")
	else:
		# «tu;IA 1;IA 2;IA 3»: un nome vuoto lascia quel posto a caso. Gli avversari sono --prova-giocatori meno uno.
		var nomi := _prova_mazzi.split(";")
		if _mazzo_prova != "":
			# Con --prova-editor giochi con il mazzo appena salvato (la copia del primo precostruito)
			nomi[0] = NuovaPartita.UTENTE + _mazzo_prova
		if _giocatori_attesi > 2:
			np.scegli_avversari(_giocatori_attesi - 1)
			if np.avversari() != _giocatori_attesi - 1:
				_errori_menu.append("avversari: %d invece di %d" % [np.avversari(), _giocatori_attesi - 1])
		np.scegli_mazzo(nomi[0])
		for k in range(1, mini(nomi.size(), np.avversari() + 1)):
			if nomi[k] != "":
				np.avversario_a_caso(false, k - 1)
				np.scegli_mazzo(nomi[k])
		if np.mazzo_scelto("tu") != nomi[0]:
			_errori_menu.append("scelta dei mazzi: tu «%s»" % np.mazzo_scelto("tu"))
		for k in range(1, mini(nomi.size(), np.avversari() + 1)):
			if np.mazzo_scelto("ia", k - 1) != nomi[k]:
				_errori_menu.append("scelta dei mazzi: IA %d «%s» invece di «%s»" % [k, np.mazzo_scelto("ia", k - 1), nomi[k]])
		_errori_menu.append_array(await _prova_clic_nuova_partita(np))
	if not np.puo_iniziare():
		_errori_menu.append("«Inizia la partita» spento dopo la scelta")
	if _cartella_foto != "":
		# Le illustrazioni dei comandanti visibili arrivano da Scryfall una alla volta
		var attesa := 0.0
		while attesa < 8.0 and illustrazioni.occupata():
			await get_tree().create_timer(0.25).timeout
			attesa += 0.25
		np._costruisci()
		await _scatta("nuova-partita.png")
	np.inizia()


## In «Nuova partita» con il mouse vero: «Scegli» di IA 1 accende la sua riga e toglie i tuoi mazzi dall'elenco, il
## clic su una riga dell'elenco le dà quel mazzo. Alla fine tutto torna com'era.
func _prova_clic_nuova_partita(np: NuovaPartita) -> Array:
	var errori: Array = []
	var prima := np.mazzo_scelto("ia", 0)
	await _clic_vero(np.pulsante("posto_1/scelte/scelta_scegli"))
	var elenco := np.nomi_visibili()
	if np.scelgo_per() != "IA 1" or elenco.any(func(n: String) -> bool: return n.begins_with(NuovaPartita.UTENTE)):
		errori.append("«Nuova partita»: dopo «Scegli» di IA 1 si sceglie per «%s»" % np.scelgo_per())
	np.cerca("arm for")
	await get_tree().process_frame
	await _clic_vero(np.riga(0))
	if np.mazzo_scelto("ia", 0) != String(np.nomi_visibili()[0]):
		errori.append("«Nuova partita»: il clic su una riga dà a IA 1 «%s»" % np.mazzo_scelto("ia", 0))
	np.cerca("")
	if prima != "":
		np.scegli_mazzo(prima)
		np.scegli_per("tu")
	else:
		np.avversario_a_caso(true, 0)
	if np.mazzo_scelto("ia", 0) != prima:
		errori.append("«Nuova partita»: IA 1 non torna a «%s»" % prima)
	return errori


## Prova del 08/12/2026: testo intero nella carta ingrandita e carte attaccate dietro il loro ospite.
func _verifica_attaccate_e_testo() -> Array:
	var errori: Array = []
	var t := CartaVista.testo_regole({"OracleText": "Choose one —\r\n\r\n• Abrade deals 3 damage to target creature.\r\n\r\n• Destroy target artifact."})
	if t != "Choose one —\n• Abrade deals 3 damage to target creature.\n• Destroy target artifact.":
		errori.append("testo della carta ingrandita: %s" % t.c_escape())
	# Testo lungo: deve stare tutto dentro la carta (si accorcia l'illustrazione, poi il carattere)
	for lungo in ["Trample\nWhenever Wyleth, Soul of Steel attacks, draw a card for each Aura and Equipment attached to it.",
			"Flying, vigilance, trample. " + "Whenever this creature attacks, draw a card for each Aura and Equipment you control. ".repeat(6)]:
		errori.append_array(await _verifica_testo_ingrandito(lungo))
	# Carte attaccate: dietro l'ospite (prima nell'elenco) e spostate a destra
	var vecchie := _attaccate.duplicate(true)
	_attaccate = {900001: [900002, 900003]}
	var posti := _metti_attaccate([[900001, Vector2(500, 474), CartaVista.GRANDE]])
	_attaccate = vecchie
	if posti.size() != 3 or int(posti[2][0]) != 900001:
		errori.append("carte attaccate: ordine di disegno sbagliato %s" % str(posti))
	elif not (posti[0][1].x > posti[1][1].x and posti[1][1].x > 500.0):
		errori.append("carte attaccate: non spuntano a destra dell'ospite %s" % str(posti))
	if not _in_seconda_fila({"Type": "Legendary Artifact"}) or _in_seconda_fila({"Type": "Artifact Creature - Golem"}) \
			or not _in_seconda_fila({"Type": "Enchantment - Aura"}) or _in_seconda_fila({"Type": "Legendary Planeswalker - Chandra"}):
		errori.append("fila dietro: tipi di carta divisi male")
	return errori


func _verifica_testo_ingrandito(lungo: String) -> Array:
	var errori: Array = []
	var d := CartaVista.dettaglio({"Name": "Prova", "Type": "Legendary Creature", "OracleText": lungo, "Power": 2, "Toughness": 2})
	add_child(d)
	await get_tree().process_frame
	var trovato := false
	for figlio in d.get_children():
		if figlio is Label and String(figlio.text) == CartaVista.testo_regole({"OracleText": lungo}):
			trovato = true
			if figlio.get_line_count() > figlio.get_visible_line_count() or figlio.position.y + figlio.size.y > CartaVista.DETTAGLIO.y:
				errori.append("testo fuori dalla carta ingrandita: %d righe, ne stanno %d («%s…»)" % [figlio.get_line_count(), figlio.get_visible_line_count(), lungo.left(30)])
	if not trovato:
		errori.append("testo della carta ingrandita non trovato")
	d.queue_free()
	return errori


## Chi sta agendo adesso (chi ha la priorità, altrimenti di chi è il turno).
func _chi_agisce() -> String:
	for g in stato.giocatori():
		if int(g) != stato.io() and stato.giocatore(int(g)).get("HasPriority") == true:
			return _parola(stato.giocatore(int(g)).get("Name"), "un avversario")
	var di_turno := _numero(stato.partita().get("PlayerTurn"), -1)
	if di_turno >= 0 and di_turno != stato.io():
		return _parola(stato.giocatore(di_turno).get("Name"), "un avversario")
	return "un avversario"


## Il riquadro della descrizione quando un avversario ti ha appena attaccato e Forge ti dà la priorità nella sua
## dichiarazione degli attaccanti (pila vuota): i bloccanti si scelgono dopo «OK». Vuoto negli altri casi.
static func attacco_contro_di_me(fase: String, turno_altrui: bool, in_pila: int, attaccanti: int, chi: String,
		pulsante_ok: String) -> Dictionary:
	if fase != "COMBAT_DECLARE_ATTACKERS" or not turno_altrui or in_pila > 0 or attaccanti <= 0:
		return {}
	var quante := "una creatura" if attaccanti == 1 else "%d creature" % attaccanti
	return {"titolo": "%s ti attacca" % chi,
		"corpo": "%s ti attacca con %s. Clicca le tue creature che bloccheranno, poi premi «%s». Prima puoi giocare un istantaneo o un'abilità." % [chi, quante, pulsante_ok]}


## Il testo di una richiesta di Forge diviso in titolo e corpo, per il riquadro della descrizione.
## Toglie i numeri interni delle carte («Poggio Spina Rocciosa (85)») e le righe con il solo trattino;
## il riepilogo tecnico della priorità («Priorità: … Turno: … Fase: … Pila: …») diventa una frase.
static func descrizione_forge(t: String, in_pila: int, pulsante_ok: String) -> Dictionary:
	if t.begins_with("Priorità:"):
		if in_pila > 0:
			return {"titolo": "Puoi rispondere",
				"corpo": "Gioca un istantaneo o un'abilità, oppure premi «%s»." % pulsante_ok}
		return {"titolo": "Tocca a te", "corpo": "Gioca una carta o un'abilità, oppure premi «%s»." % pulsante_ok}
	var senza_numeri := RegEx.create_from_string(" \\(\\d+\\)")
	# Domanda del Commander che Forge scrive solo in inglese (seconda prova di Dani della Fase 7)
	var zona_comando := t.find(": If a commander is in a graveyard or in exile")
	if zona_comando > 0:
		return {"titolo": senza_numeri.sub(t.substr(0, zona_comando), "", true),
			"corpo": "Il tuo comandante è finito nel cimitero o in esilio. Vuoi rimetterlo nella zona di comando? Da lì potrai lanciarlo di nuovo, pagando 2 in più per ogni volta che l'hai già lanciato."}
	var righe: PackedStringArray = []
	for riga in senza_numeri.sub(testo_forge(t), "", true).split("\n"):
		var r := riga.strip_edges()
		if r.begins_with("- "):
			r = r.substr(2).strip_edges()
		if r != "" and r != "-":
			righe.append(r)
	var titolo := ""
	# «Nome della carta» da solo sulla prima riga, o «Nome - richiesta»: il nome diventa il titolo
	if righe.size() > 1 and not righe[0].ends_with(".") and not righe[0].ends_with(":") and righe[0].length() <= 40:
		titolo = righe[0]
		righe.remove_at(0)
	elif righe.size() >= 1 and righe[0].contains(" - "):
		var pezzi := righe[0].split(" - ", true, 1)
		if pezzi[0].length() <= 40:
			titolo = pezzi[0]
			righe[0] = pezzi[1]
	return {"titolo": titolo, "corpo": "\n".join(righe)}


## Piccole correzioni ai testi italiani di Forge, che non accorda il numero: «Poni 1 carte» → «Poni 1 carta»
## (prova del 08/12/2026).
static func testo_forge(t: String) -> String:
	var r := RegEx.create_from_string("(?<![0-9])1 carte\\b")
	return r.sub(t, "1 carta", true)


## La domanda della mano iniziale con solo l'essenziale: niente il tuo nome davanti, e a due giocatori niente
## «giochi per 2º», che ripete «IA comincia».
static func testo_inizio(t: String, mio_nome: String, quanti: int) -> String:
	var righe: PackedStringArray = []
	for riga in t.split("\n"):
		if mio_nome != "" and riga.begins_with(mio_nome + ", "):
			riga = riga.substr(mio_nome.length() + 2)
			if riga.begins_with("giochi per") and quanti <= 2:
				continue
			riga = riga.left(1).to_upper() + riga.substr(1)
		righe.append(riga)
	return "\n".join(righe)


## Prova del 08/12/2026: «Poni 1 carta» al singolare e forza 0 visibile (Forge non manda i valori a 0).
func _verifica_testi_e_forza() -> Array:
	var errori: Array = []
	var prove := {"Poni 1 carte in fondo al tuo grimorio": "Poni 1 carta in fondo al tuo grimorio",
			"Poni 11 carte in fondo": "Poni 11 carte in fondo", "Scarta 2 carte": "Scarta 2 carte",
			"Scegli 1 carte. Pesca 1 carte": "Scegli 1 carta. Pesca 1 carta"}
	for prima in prove:
		if testo_forge(prima) != prove[prima]:
			errori.append("testo di Forge corretto male: «%s» diventa «%s»" % [prima, testo_forge(prima)])
	var descrizioni := {
		"Poggio Spina Rocciosa (85)\n - \nScegli la carta o le carte da mettere in esilio": ["Poggio Spina Rocciosa", "Scegli la carta o le carte da mettere in esilio"],
		"Lightning Bolt (12) - Seleziona i bersagli": ["Lightning Bolt", "Seleziona i bersagli"],
		"Scegli 1 carte da scartare.": ["", "Scegli 1 carta da scartare."],
		"Lathliss, Dragon Queen: If a commander is in a graveyard or in exile and that card was put into that zone since the last time state-based actions were checked, its owner may put it into the command zone.":
			["Lathliss, Dragon Queen", "Il tuo comandante è finito nel cimitero o in esilio. Vuoi rimetterlo nella zona di comando? Da lì potrai lanciarlo di nuovo, pagando 2 in più per ogni volta che l'hai già lanciato."]}
	for prima in descrizioni:
		var d := descrizione_forge(prima, 0, "OK")
		if [d["titolo"], d["corpo"]] != descrizioni[prima]:
			errori.append("descrizione di Forge divisa male: «%s» diventa %s" % [prima.c_escape(), d])
	# Ordine del Monarca: testo comune sopra una volta, righe senza numeri interni
	var monarca := "Whenever a creature deals combat damage to you, its controller becomes the monarch."
	var ordine := testi_ordine([monarca + " [Fonte del danno: Mostruosità Ammuffita (154), Danneggiato: Giocatore, Quantità: 5]",
			monarca + " [Fonte del danno: Titania, Potenza della Natura (189), Danneggiato: Giocatore, Quantità: 6]"],
			func(c: int) -> String: return "IA 1" if c == 154 else "IA 3")
	if ordine["righe"] != ["IA 1 diventa il Monarca: Mostruosità Ammuffita ti ha inflitto 5 danni",
			"IA 3 diventa il Monarca: Titania, Potenza della Natura ti ha inflitto 6 danni"] \
			or not String(ordine["comune"]).contains("diventa il Monarca"):
		errori.append("ordine del Monarca scritto male: %s" % ordine)
	if testi_ordine(["Pesca una carta (12).", "Guadagni 2 punti vita."], func(_c: int) -> String: return "")["righe"] \
			!= ["Pesca una carta.", "Guadagni 2 punti vita."]:
		errori.append("ordine con testi diversi scritto male")
	# Zona di comando: monarca ed effetti diventano segnalini con nomi italiani, senza numeri né «'s Effect»
	var effetti := {"The Monarch": "Monarca", "Dragonhawk, Fate's Tempest (21)'s Effect": "Effetto"}
	for nome in effetti:
		var e := descrizione_effetto({"Name": nome, "OracleText": "Testo"})
		if e.get("nome") != effetti[nome] or String(e.get("spiegazione")).contains("(21)") or String(e.get("spiegazione")).contains("'s Effect"):
			errori.append("segnalino della zona di comando sbagliato per «%s»: %s" % [nome, e])
	# Giri: a 4 con un eliminato (il 3 salta); collegati a partita iniziata, turno diviso i giocatori in vita
	var visti := {1: 10, 2: 11, 3: 12, 4: 13, 5: 10, 6: 11, 7: 13, 8: 10, 9: 11}
	for coppia in [[1, 1], [4, 1], [5, 2], [7, 2], [8, 3], [9, 3]]:
		if giro_da(visti, coppia[0], 3) != coppia[1]:
			errori.append("giro sbagliato al turno %d: %d invece di %d" % [coppia[0], giro_da(visti, coppia[0], 3), coppia[1]])
	if giro_da({}, 11, 4) != 3 or giro_da({}, 0, 4) != 0:
		errori.append("giro sbagliato senza il primo turno")
	var segni := testi_segnalini({"P1P1": 3, "GOLD": 2, "MANABOOST": 1, "TIME": 0})
	var dal_ponte := testi_segnalini(["P1P1", "GOLD", "P1P1", "GOLD", "MANABOOST", "P1P1"])
	if segni != ["Oro 2", "Manaboost 1", "+3/+3"] or dal_ponte != segni:
		errori.append("segnalini scritti male: %s, %s" % [str(segni), str(dal_ponte)])
	# +1/+1 e −1/−1 si sommano; se si annullano non resta niente
	for prova in [[["M1M1"], ["−1/−1"]], [["P1P1", "P1P1", "M1M1"], ["+1/+1"]], [["P1P1", "M1M1", "CHARGE", "CHARGE"], ["Carica 2"]]]:
		if testi_segnalini(prova[0]) != prova[1]:
			errori.append("segnalini +1/+1 e −1/−1 sommati male: %s diventa %s" % [str(prova[0]), str(testi_segnalini(prova[0]))])
	# Valori che non sono testo (segnalini-abilità come oggetto, null, numeri) non devono fermare il disegno
	var misti := testi_segnalini(["P1P1", null, 3, {"keyword": {"original": "Vigilance"}}, &"GOLD", []])
	if misti != ["Oro 1", "+1/+1", "Vigilance 1"]:
		errori.append("segnalini con valori non di testo letti male: %s" % str(misti))
	# X di Magmaquake (prova sulla 0.7.0-alpha.18): massimo di X già senza {R}{R}, e oltre non si conferma
	var magma := {"colore": "", "puoi": 9, "riserva": 0, "effetto": "", "fisso": "{R}{R}"}
	var righe_magma := righe_mana(magma, 11)
	if not String(righe_magma["disponibile"]).contains("X può valere al massimo 9 (paghi anche {R}{R})") \
			or not righe_magma["troppo"] or numero_pagabile(magma, 11) or not numero_pagabile(magma, 9) \
			or not numero_pagabile({}, 50) or String(righe_mana(magma, 4)["scelta"]) != "Paghi X = 4 più {R}{R}.":
		errori.append("scelta di X di una magia spiegata male: %s" % str(righe_magma))
	# Attacco di un'IA (prova sulla 0.7.0-alpha.18): il riquadro dice che i bloccanti si scelgono dopo «OK»
	var attacco := attacco_contro_di_me("COMBAT_DECLARE_ATTACKERS", true, 0, 2, "IA 2", "OK")
	if not String(attacco.get("corpo", "")).contains("creature che bloccheranno") or attacco.get("titolo") != "IA 2 ti attacca" \
			or not attacco_contro_di_me("COMBAT_DECLARE_ATTACKERS", false, 0, 2, "IA 2", "OK").is_empty() \
			or not attacco_contro_di_me("COMBAT_DECLARE_ATTACKERS", true, 1, 2, "IA 2", "OK").is_empty() \
			or not attacco_contro_di_me("COMBAT_DECLARE_ATTACKERS", true, 0, 0, "IA 2", "OK").is_empty() \
			or not attacco_contro_di_me("MAIN1", true, 0, 2, "IA 2", "OK").is_empty():
		errori.append("attacco di un'IA spiegato male: %s" % str(attacco))
	# Pulsanti che dicono che cosa fanno (prova sulla 0.7.0-alpha.20): Hellkite Charger, Spinerock Knoll, blocchi, attacchi
	var casi_pulsanti := [
		["Auto", "Annulla", {"pagamento": {"tipo": "effetto"}}, "Paga in automatico", "Non pagare"],
		["Auto", "Annulla", {"pagamento": {"tipo": "magia"}}, "Paga in automatico", "Annulla il lancio"],
		["Auto", "Annulla", {"pagamento": {"tipo": "abilita"}}, "Paga in automatico", "Annulla l'attivazione"],
		["Auto", "Annulla", {"pagamento": {"tipo": "abilita", "condizione": "{R}, {T}: You may play"}}, "Paga in automatico", "Lascia stare"],
		["Auto", "Annulla", {}, "Paga in automatico", "Annulla"],
		["OK", "Annulla", {"blocchi": true}, "Non bloccare", "Annulla"],
		["OK", "Annulla", {"blocchi": true, "miei_bloccanti": 1}, "Blocca", "Annulla"],
		["OK", "Alpha Strike", {"attacco": true}, "Non attaccare", "Attacca con tutte"],
		["OK", "Ritira", {"attacco": true, "miei_attaccanti": 2}, "Attacca", "Ritira tutte"],
		["OK", "Concludi il turno", {"priorita": true, "attacco_contro": true}, "Vai ai blocchi", "Concludi il turno"],
		["OK", "Concludi il turno", {"priorita": true, "pila": 2}, "Risolvi", "Concludi il turno"],
		["OK", "Concludi il turno", {"priorita": true, "prossimo": "Fine turno"}, "Fine turno", ""],
		["OK", "Concludi il turno", {"priorita": true, "prossimo": "Vai all'attacco"}, "Vai all'attacco", "Concludi il turno"],
		["OK", "Annulla", {"annullare": "effetto", "testo": "Scegli 1 carta da scartare."}, "OK", "Non scartare"],
		["OK", "Annulla", {"annullare": "effetto", "testo": "Scegli una carta"}, "OK", "Salta"],
		["OK", "Annulla", {"annullare": "magia", "testo": "Scegli 1 carta da scartare."}, "OK", "Annulla il lancio"],
		["OK", "Concludi il turno", {"priorita": true}, "Avanti", "Concludi il turno"],
		["Tieni", "Mulligan", {}, "Tieni", "Mulligan"],
		["OK", "Annulla", {}, "OK", "Annulla"],
	]
	for caso in casi_pulsanti:
		var e := etichette_pulsanti(caso[0], caso[1], caso[2])
		if e["ok"] != caso[3] or e["annulla"] != caso[4]:
			errori.append("pulsanti «%s»/«%s» con %s: «%s»/«%s», attesi «%s»/«%s»" % [caso[0], caso[1], str(caso[2]),
					e["ok"], e["annulla"], caso[3], caso[4]])
	var casi_passi := [["MAIN1", true, true, false, "Vai all'attacco"], ["MAIN1", true, false, false, "Avanti"],
		["MAIN1", false, true, false, "Avanti"], ["COMBAT_DECLARE_ATTACKERS", true, true, true, "Vai ai blocchi"],
		["COMBAT_DECLARE_BLOCKERS", false, false, true, "Vai ai danni"], ["MAIN2", true, true, false, "Fine turno"],
		["MAIN2", false, false, false, "Avanti"], ["UPKEEP", true, true, false, "Avanti"]]
	for caso in casi_passi:
		if prossimo_passo(caso[0], caso[1], caso[2], caso[3]) != caso[4]:
			errori.append("prossimo passo sbagliato: %s" % str(caso))
	var inizio := "IA comincia.\nGiocatore, giochi per 2º.\n\nVuoi tenere la mano?"
	if testo_inizio(inizio, "Giocatore", 2) != "IA comincia.\n\nVuoi tenere la mano?" \
			or testo_inizio(inizio, "Giocatore", 4) != "IA comincia.\nGiochi per 2º.\n\nVuoi tenere la mano?":
		errori.append("domanda della mano iniziale scritta male")
	if frase_conferma("Non bloccare") != "Se non vuoi bloccare premi «Non bloccare»." \
			or not avviso_senza_mana("Paga in automatico", "Non pagare").contains("premi «Non pagare»") \
			or not avviso_condizione("{R}, {T}: x", "Lascia stare").contains("non succederà nulla"):
		errori.append("frasi dei pulsanti scritte male")
	var priorita := descrizione_forge("Priorità: Giocatore\nTurno: 11 (IA 2)\nFase: Mantenimento\nPila: Vuoto", 0, "OK")
	if String(priorita["corpo"]).contains("Turno") or String(priorita["corpo"]).contains("Pila:"):
		errori.append("il riepilogo tecnico della priorità resta nella descrizione")
	var polygoyf := {"Name": "Polygoyf", "Type": "Creature - Lhurgoyf", "Toughness": 1}
	if not CartaVista.ha_forza(polygoyf) or CartaVista.ha_forza({"Name": "Sol Ring", "Type": "Artifact"}):
		errori.append("forza e costituzione: creature e non creature divise male")
	for vista in [CartaVista.fronte(polygoyf, false), CartaVista.dettaglio(polygoyf)]:
		if not _contiene_testo(vista, "0/1"):
			errori.append("Polygoyf senza «0/1» (forza 0 non mostrata)")
		vista.free()
	return errori


## Difetti della prova a 4 del 13/12/2026, con dati inventati: zoom sulle carte tappate, carta «in pagamento»
## rimasta nella pila, fila degli attaccanti, danno scritto in parole, testo delle radiazioni.
func _verifica_prova_a_4() -> Array:
	var errori: Array = []
	# Zoom: una carta tappata (girata di 90 gradi attorno al centro) è sotto il mouse anche dove sporge
	var c := Control.new()
	c.size = MEDIA
	c.position = Vector2(300, 300)
	c.pivot_offset = MEDIA / 2.0
	c.rotation_degrees = 90
	add_child(c)
	var sporge := Vector2(300, 300) + MEDIA / 2.0 + Vector2(-MEDIA.y / 2.0 + 4.0, 0)
	if not contiene_punto(c, sporge) or contiene_punto(c, Vector2(300 + 2, 300 + 2)):
		errori.append("zoom: la carta tappata non è riconosciuta dove sporge (o lo è dove non c'è)")
	c.free()
	# Zoom durante una scelta (Gadrak, 13/12/2026 sera): mai sopra un bersaglio valido, se c'è un posto libero
	var dz := CartaVista.DETTAGLIO
	var posti_zoom: Array = [POSTO_DETTAGLIO, Vector2(40, ALTEZZA - dz.y - 8), Vector2(LARGHEZZA - dz.x - 14, 110)]
	var bersaglio := Rect2(Vector2(200, 130), MEDIA)
	var scelto := posto_libero(posti_zoom, [bersaglio], dz)
	if Rect2(scelto, dz).intersects(bersaglio) or scelto == POSTO_DETTAGLIO:
		errori.append("zoom: copre il bersaglio valido in alto a sinistra (posto %s)" % str(scelto))
	if posto_libero(posti_zoom, [], dz) != POSTO_DETTAGLIO:
		errori.append("zoom: senza scelte non resta al suo posto in alto a sinistra")
	# Tutti i posti coperti: quello che copre meno
	var piccolo := Rect2(posti_zoom[1] + Vector2(10, 10), Vector2(20, 20))
	var ovunque: Array = [Rect2(posti_zoom[0], dz), piccolo, Rect2(posti_zoom[2], dz)]
	if posto_libero(posti_zoom, ovunque, dz) != posti_zoom[1]:
		errori.append("zoom: con tutti i posti coperti non sceglie quello che copre meno")
	# Zoom fuori dalle scelte (prova sulla 0.7.0-alpha.18): mai sopra le carte di IA 1 in alto a sinistra, se c'è posto
	var carte_ia1: Array = [Rect2(Vector2(150, 120), MEDIA), Rect2(Vector2(220, 120), MEDIA), Rect2(Vector2(150, 220), MEDIA)]
	var pesi_ia1: Array = [1.0, 1.0, 1.0]
	var guardata := Vector2(200, 160)
	var posto_zoom := posto_migliore([POSTO_DETTAGLIO] + griglia_posti(dz), carte_ia1, pesi_ia1, dz, guardata)
	for r in carte_ia1:
		if Rect2(posto_zoom, dz).intersects(r):
			errori.append("zoom: copre le carte di IA 1 anche se c'è un posto libero (posto %s)" % str(posto_zoom))
			break
	if Rect2(posto_zoom, dz).end.x > LARGHEZZA or Rect2(posto_zoom, dz).end.y > ALTEZZA:
		errori.append("zoom: esce dal tavolo (posto %s)" % str(posto_zoom))
	# Carta in lancio: si vede nella fase in cui è partita, poi non più; mai se il suo giocatore è fuori
	var finta := 990001
	var fuori := 990009
	var p := stato.partita()
	var fase_vera: Variant = p.get("Phase")
	var giocatori := stato.giocatori()
	# A partita finita quasi tutti hanno perso: un giocatore finto ancora in gioco e uno eliminato
	var chi := 990008
	stato.oggetti["carta:%d" % finta] = {"Zone": "Stack", "Controller": chi, "Owner": chi}
	stato.oggetti["giocatore:%d" % chi] = {"HasLost": false}
	stato.oggetti["giocatore:%d" % fuori] = {"HasLost": true}
	_zona_prima[finta] = {"zona": "Command", "chi": chi}
	var vista_prima := finta in _in_transito(giocatori)
	p["Phase"] = "PROVA_FASE_DOPO"
	var vista_dopo := finta in _in_transito(giocatori)
	p["Phase"] = fase_vera
	_transito_dal.erase(finta)
	stato.oggetti["carta:%d" % finta] = {"Zone": "Stack", "Controller": fuori, "Owner": fuori}
	var vista_fuori := finta in _in_transito(giocatori)
	# Issue #99 e #102: la richiesta resta quella di prima anche quando il suo giocatore ha perso (Forge non ne manda
	# altre a chi è fuori). La carta di cui parlava è uscita dal gioco con lui (regola 800.4a) e il tavolo, giustamente,
	# non la mostra: per la prova del pagamento non è una carta «sparita». Con il giocatore in gioco invece sì che conta.
	var pagamenti_veri := _pagamenti.duplicate()
	var prompt_vero := stato.prompt
	var prova_vera := _prova
	_prova = true
	_pagamenti = {true: 0, false: 0}
	stato.prompt = {"carta": finta}
	_zona_prima[finta] = {"zona": "Hand", "chi": fuori}
	_controlla_pagamento(giocatori, _in_transito(giocatori))
	var contati_fuori := _pagamenti.duplicate()
	_pagamenti = {true: 0, false: 0}
	stato.oggetti["carta:%d" % finta] = {"Zone": "Stack", "Controller": chi, "Owner": chi}
	_zona_prima[finta] = {"zona": "Hand", "chi": chi}
	_controlla_pagamento(giocatori, _in_transito(giocatori))
	var contati_in_gioco := _pagamenti.duplicate()
	_pagamenti = pagamenti_veri
	stato.prompt = prompt_vero
	_prova = prova_vera
	if int(contati_fuori[false]) + int(contati_fuori[true]) != 0 or int(contati_in_gioco[true]) != 1:
		errori.append("pagamento: con il giocatore eliminato contati %s (attesi nessuno), in gioco %s (atteso 1 nella pila)" % [
			str(contati_fuori), str(contati_in_gioco)])
	stato.oggetti.erase("carta:%d" % finta)
	stato.oggetti.erase("giocatore:%d" % fuori)
	stato.oggetti.erase("giocatore:%d" % chi)
	_zona_prima.erase(finta)
	_transito_dal.erase(finta)
	if not vista_prima or vista_dopo or vista_fuori:
		errori.append("carta in lancio: nella pila %s, dopo un cambio di fase %s, con il giocatore eliminato %s" % [vista_prima, vista_dopo, vista_fuori])
	# Fila degli attaccanti: tutti dentro il pannello; fino a 24 senza sovrapporsi, oltre ne resta una parte larga
	var area := FILA_ATTACCANTI_3D.grow_individual(-12, -16, -12, -10)
	if Rect2(posti_fila_attaccanti(12, area)[0]).size != CartaVista.PICCOLA:
		errori.append("fila degli attaccanti: con 12 attaccanti le carte non sono di misura piccola")
	for quanti in [2, 6, 10, 12, 21, 24, 30]:
		var posti := posti_fila_attaccanti(quanti, area)
		if posti.size() != quanti:
			errori.append("fila degli attaccanti: %d posti per %d attaccanti" % [posti.size(), quanti])
			continue
		for i in quanti:
			var r: Rect2 = posti[i]
			if not area.grow(0.5).encloses(r):
				errori.append("fila degli attaccanti: con %d attaccanti il %d° esce dal pannello %s" % [quanti, i + 1, str(r)])
				break
			if i > 0:
				var prima: Rect2 = posti[i - 1]
				var visibile := r.position.x - prima.position.x if is_equal_approx(r.position.y, prima.position.y) else prima.size.x
				if (quanti <= 24 and r.intersects(prima)) or visibile < 12.0:
					errori.append("fila degli attaccanti: con %d attaccanti il %d° copre il precedente" % [quanti, i + 1])
					break
	# Danno in parole e testo delle radiazioni
	if testo_danno(1) != "1 danno" or testo_danno(3) != "3 danni":
		errori.append("danno scritto male: %s, %s" % [testo_danno(1), testo_danno(3)])
	# L'avviso di Forge, anche il più lungo, non copre la pila né le creature, tue o dell'avversario di fronte
	for con_pila in [false, true]:
		var avviso := rettangolo_avviso(AVVISO_ALTO_MAX, con_pila)
		if (con_pila and avviso.intersects(PILA_3D)) or avviso.end.y > PILA_3D.end.y or avviso.position.y < 278.0:
			errori.append("avviso di Forge fuori posto: %s (pila: %s)" % [str(avviso), con_pila])
	# Indistruttibile (anche data da un'altra carta): la creatura con danni pari alla costituzione resta in campo
	var sliver := {"Toughness": 3, "Keywords": [{"tipo": "DefaultKeywordView", "original": "Indestructible",
			"keyword": "INDESTRUCTIBLE", "title": "Indestructible", "reminderText": ""}]}
	if not ha_parola_chiave(sliver, "INDESTRUCTIBLE") or not ha_parola_chiave({"Keywords": ["Indestructible"]}, "INDESTRUCTIBLE") \
			or ha_parola_chiave({"Keywords": [{"keyword": "FLYING"}]}, "INDESTRUCTIBLE") or ha_parola_chiave({}, "INDESTRUCTIBLE"):
		errori.append("parola chiave «indistruttibile» letta male")
	sliver["OracleText"] = "Sliver creatures you control have \"Whenever this creature deals combat damage to a player, exile the top card of your library.\""
	var hivelord := {"OracleText": "Sliver creatures you control have indestructible.", "Keywords": sliver["Keywords"]}
	if CartaVista.parole_ricevute(sliver) != PackedStringArray(["Indestructible"]) or not CartaVista.parole_ricevute(hivelord).is_empty() \
			or not CartaVista.parole_ricevute({"OracleText": "Flying"}).is_empty():
		errori.append("parole chiave da altre carte sbagliate: %s, %s" % [CartaVista.parole_ricevute(sliver), CartaVista.parole_ricevute(hivelord)])
	# Ingenious Prodigy (prova sulla 0.7.0-alpha.18): la voce interna «etbCounter:P1P1:X» non va nello zoom
	var prodigio := {"OracleText": "Skulk", "Keywords": [{"original": "etbCounter:P1P1:X", "title": "etbCounter:P1P1:X"}]}
	if not CartaVista.parole_ricevute(prodigio).is_empty() or CartaVista.voce_interna("Protection: red") \
			or CartaVista.voce_interna("Ward 2") or not CartaVista.voce_interna("etbCounter:P1P1:X"):
		errori.append("voci interne di Forge nello zoom: %s" % str(CartaVista.parole_ricevute(prodigio)))
	var radiazioni := descrizione_effetto({"Name": "Radiation"})
	if radiazioni.get("tipo") != "radiazioni" or not String(radiazioni.get("spiegazione")).contains("macina"):
		errori.append("radiazioni senza spiegazione: %s" % str(radiazioni))
	if CartaVista.testo_regole({"OracleText": "", "AbilityText": "At the beginning of your precombat main phase, mill."}) == "":
		errori.append("carta senza testo stampato: lo zoom non usa il testo delle abilità")
	if conta_segnalini(["RAD", "RAD", "POISON"], "RAD") != 2 or conta_segnalini({"RAD": 4}, "RAD") != 4:
		errori.append("segnalini radiazione contati male")
	return errori


func _contiene_testo(nodo: Node, cercato: String) -> bool:
	if nodo is Label and String(nodo.text) == cercato:
		return true
	for figlio in nodo.get_children():
		if _contiene_testo(figlio, cercato):
			return true
	return false
