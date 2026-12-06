## Tavolo 1 contro 1 secondo docs/MOCKUP_TAVOLO.md: guarda (Fase 3) e gioca (Fase 4).
##
## Il tavolo non conosce le regole: mostra ciò che il motore chiede (prompt, pulsanti, carte
## giocabili) e gli manda i clic. È il motore a decidere se un clic è valido.
##
## Argomenti dopo «--» sulla riga di comando:
##   --indirizzo=ws://127.0.0.1:8765   dove si trova il ponte
##   --prova                           modalità di prova automatica: a fine partita controlla lo stato ed esce;
##                                     se il client controlla un giocatore, gioca il pilota automatico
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

const SFONDO := Color("#16261d")
const SFONDO_CENTRO := Color("#24402f")
const TESTO := Color("#eef0f6")
const TESTO_SPENTO := Color("#8a93ad")
const ACCENTO := Color("#f2b84b")
const LARGHEZZA := 1440.0

var stato := StatoPartita.new()
var _connessione: Connessione
var _livello: Control
var _dettaglio: Control
var _stato_rete: Label
var _da_ridisegnare := true
var _attesa_ridisegno := 0.0
var _prova := false
var _tempo_prova := 0.0
## Con --foto=cartella salva due immagini del tavolo (a metà e a fine partita), per la revisione grafica
var _cartella_foto := ""
var _foto_meta_fatta := false
## Per ogni carta mostrata come mucchio, quante carte uguali rappresenta
var _quante: Dictionary = {}

# --- Fase 4: interazione
const AZZURRO := Color("#7fd3ff")
const ROSSO := Color("#e0533d")
const BLU := Color("#5aa0ff")
const VERDE_SCELTA := Color("#7ee08a")
## Scelte in corso nel riquadro della richiesta aperta (indici), e danni per la divisione del danno
var _richiesta_corrente := -1
var _scelte_richiesta: Array = []
var _danni: Array = []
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


func _ready() -> void:
	var indirizzo := "ws://127.0.0.1:8765"
	for a in OS.get_cmdline_user_args():
		if a == "--prova":
			_prova = true
		elif a.begins_with("--indirizzo="):
			indirizzo = a.trim_prefix("--indirizzo=")
		elif a.begins_with("--foto="):
			_cartella_foto = a.trim_prefix("--foto=")

	var sfondo := ColorRect.new()
	sfondo.color = SFONDO
	sfondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	sfondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sfondo)
	var centro := Panel.new()
	var s := StyleBoxFlat.new()
	s.bg_color = SFONDO_CENTRO
	s.set_corner_radius_all(400)
	centro.add_theme_stylebox_override("panel", s)
	centro.position = Vector2(220, 160)
	centro.size = Vector2(1000, 600)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centro)

	_livello = Control.new()
	_livello.set_anchors_preset(Control.PRESET_FULL_RECT)
	_livello.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_livello)

	_dettaglio = Control.new()
	_dettaglio.position = Vector2(40, 110)
	add_child(_dettaglio)

	_stato_rete = _testo("", 11, TESTO_SPENTO)
	_stato_rete.position = Vector2(16, 876)
	add_child(_stato_rete)

	_connessione = Connessione.new()
	_connessione.indirizzo = indirizzo
	_connessione.messaggio.connect(_su_messaggio)
	_connessione.stato_cambiato.connect(func(t: String) -> void: _stato_rete.text = t)
	add_child(_connessione)


func _process(delta: float) -> void:
	if _prova:
		_tempo_prova += delta
		if _tempo_prova > 900.0:
			print("PROVA CLIENT FALLITA: la partita non è finita entro 15 minuti")
			get_tree().quit(2)
	if _prova and stato.io() >= 0 and not stato.e_finita():
		_guida_pilota(delta)
	var ora := Time.get_ticks_msec()
	if (_lampeggio_fino > 0 and ora > _lampeggio_fino) or (_avviso_fino > 0 and ora > _avviso_fino):
		_lampeggio_fino = 0 if ora > _lampeggio_fino else _lampeggio_fino
		_avviso_fino = 0 if ora > _avviso_fino else _avviso_fino
		_da_ridisegnare = true
	_attesa_ridisegno += delta
	# Al massimo dieci ridisegni al secondo, anche se il ponte manda più messaggi
	if _da_ridisegnare and _attesa_ridisegno >= 0.1:
		_attesa_ridisegno = 0.0
		_da_ridisegnare = false
		_ridisegna()


func _su_messaggio(m: Dictionary) -> void:
	stato.applica(m)
	_da_ridisegnare = true
	match String(m.get("tipo", "")):
		"azioneNonValida":
			_lampeggio_fino = Time.get_ticks_msec() + 600
		"messaggio":
			var d: Dictionary = m.get("dati", {})
			_ultimo_avviso = _parola(d.get("testo"))
			_avviso_fino = Time.get_ticks_msec() + 5000
		"delta":
			_osserva()
	if String(m.get("tipo", "")) == "fine":
		_connessione.chiudi()
		_ridisegna()
		if _cartella_foto != "":
			await _scatta("tavolo-fine-partita.png")
		if _prova:
			await _concludi_prova()


# ---------------------------------------------------------------- disegno

func _ridisegna() -> void:
	for figlio in _livello.get_children():
		_livello.remove_child(figlio)
		figlio.queue_free()
	_quante.clear()
	var giocatori := stato.giocatori()
	if giocatori.size() < 2:
		_scrivi("In attesa della partita…", Vector2(560, 430), 22, TESTO)
		return
	var io: int = int(stato.miei[0]) if not stato.miei.is_empty() else giocatori[0]
	var avversario: int = giocatori[1] if giocatori[0] == io else giocatori[0]

	# Avversario, in alto. Righe dall'alto: mano coperta, ritratto, terre, creature
	_mano(avversario, 0.0, -40.0, false)
	_ritratto(avversario, Vector2(680, 46), false)
	_mucchi(avversario, Vector2(1100, 60))
	_campo(avversario, 176.0, 304.0)

	# Centro: fase in corso e pila
	_fase()
	_pila()

	# Io, in basso. Righe dall'alto: creature, terre, mano
	_campo(io, 612.0, 484.0)
	_mucchi(io, Vector2(60, 630))
	_ritratto(io, Vector2(1180, 640), true)
	_mano(io, 0.0, 762.0, true)

	# Fase 4: cosa chiede il motore, vicino alla mano (mockup: in basso a destra)
	if not stato.miei.is_empty():
		_pannello_azioni()
		_riserva_mana(io)
	_avviso()
	if not stato.richiesta.is_empty() and not stato.e_finita():
		_finestra_richiesta()

	if stato.e_finita():
		_annuncia_fine()
	elif _cartella_foto != "" and not _foto_meta_fatta and _numero(stato.partita().get("Turn")) >= 6 \
			and not stato.zona(avversario, "Battlefield").is_empty() \
			and (stato.miei.is_empty() or (stato.tocca_a_me() and not stato.zona(io, "Battlefield").is_empty())):
		_foto_meta_fatta = true
		_scatta("tavolo-meta-partita.png")


func _ritratto(id: int, dove: Vector2, sono_io: bool) -> void:
	var g := stato.giocatore(id)
	var nome := _parola(g.get("Name"), "Giocatore %d" % id)
	var tondo := Panel.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#7a3b3b") if sono_io else Color("#3b4a7a")
	s.border_color = ACCENTO if g.get("HasPriority") == true else Color("#c9cfdd")
	if stato.giocatore_in_selezione("bersagli", id):
		s.border_color = AZZURRO
	elif stato.giocatore_in_selezione("scelte", id):
		s.border_color = VERDE_SCELTA
	s.set_border_width_all(3)
	s.set_corner_radius_all(40)
	tondo.add_theme_stylebox_override("panel", s)
	tondo.size = Vector2(80, 80)
	tondo.position = dove
	if stato.miei.is_empty():
		tondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		# Clic sul ritratto: il giocatore come bersaglio o come difensore da attaccare
		tondo.mouse_filter = Control.MOUSE_FILTER_STOP
		tondo.gui_input.connect(_su_clic.bind(_clic_giocatore.bind(id)))
	_livello.add_child(tondo)
	var iniziali := _testo(nome.left(2).to_upper(), 26, TESTO)
	iniziali.position = Vector2(20, 18)
	tondo.add_child(iniziali)

	var vita := Panel.new()
	var sv := StyleBoxFlat.new()
	sv.bg_color = Color("#0f1a14")
	sv.border_color = TESTO
	sv.set_border_width_all(3)
	sv.set_corner_radius_all(20)
	vita.add_theme_stylebox_override("panel", sv)
	vita.size = Vector2(76, 42)
	vita.position = dove + Vector2(2, 62)
	vita.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_livello.add_child(vita)
	var numero := _testo(str(_numero(g.get("Life"))), 26, TESTO)
	numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	numero.size = Vector2(76, 42)
	numero.position = Vector2(0, 2)
	vita.add_child(numero)

	_scrivi(nome, dove + Vector2(-10, 108), 13, TESTO)


func _mucchi(id: int, dove: Vector2) -> void:
	_scrivi("Grimorio\n%d" % stato.zona(id, "Library").size(), dove, 12, TESTO)
	_scrivi("Cimitero\n%d" % stato.zona(id, "Graveyard").size(), dove + Vector2(100, 0), 12, TESTO)
	var esilio := stato.zona(id, "Exile").size()
	if esilio > 0:
		_scrivi("Esilio\n%d" % esilio, dove + Vector2(200, 0), 12, TESTO)


## Campo di un giocatore: una fila per le terre e una per il resto (creature, artefatti...).
func _campo(id: int, y_terre: float, y_altro: float) -> void:
	var terre: Array = []
	var altro: Array = []
	for c in stato.zona(id, "Battlefield"):
		if CartaVista.e_terra(stato.stato_carta(c)):
			terre.append(c)
		else:
			altro.append(c)
	_fila(_raggruppa(terre), y_terre, 380.0, 700.0)
	_fila(altro, y_altro, 330.0, 780.0)


## Terre uguali (stesso nome, stessa posizione tappata o no) in un solo mucchio con il numero.
## Restituisce gli id delle carte da mostrare; il numero per ciascuna è in _quante.
func _raggruppa(terre: Array) -> Array:
	var gruppi: Dictionary = {}
	var ordine: Array = []
	for c in terre:
		var chiave := "%s|%s" % [_parola(stato.stato_carta(c).get("Name")), str(_tappata(c))]
		if not gruppi.has(chiave):
			gruppi[chiave] = []
			ordine.append(chiave)
		gruppi[chiave].append(c)
	var r: Array = []
	for chiave in ordine:
		var primo: int = gruppi[chiave][0]
		_quante[primo] = gruppi[chiave].size()
		r.append(primo)
	return r


## Una fila di carte centrata. Una carta tappata è girata e occupa la sua altezza in larghezza.
## Se le carte non ci stanno, la fila si comprime in proporzione e le carte si sovrappongono.
func _fila(carte: Array, y: float, x_min: float, larghezza_max: float) -> void:
	if carte.is_empty():
		return
	var spazi: Array = []
	var totale := 0.0
	for c in carte:
		var w := CartaVista.GRANDE.y if _tappata(c) else CartaVista.GRANDE.x
		spazi.append(w + 10.0)
		totale += w + 10.0
	totale -= 10.0
	var scala: float = min(1.0, larghezza_max / totale)
	var x: float = max(x_min, (LARGHEZZA - totale * scala) / 2.0)
	for i in carte.size():
		var c: int = carte[i]
		var dove := Vector2(x, y)
		if _tappata(c):
			# La rotazione avviene attorno al centro: si sposta per farla stare nel suo spazio
			dove += Vector2((CartaVista.GRANDE.y - CartaVista.GRANDE.x) / 2.0, 0)
		_metti_carta(c, dove, CartaVista.GRANDE)
		x += spazi[i] * scala


func _tappata(id: int) -> bool:
	return stato.carta(id).get("Tapped") == true


func _mano(id: int, _x: float, y: float, sono_io: bool) -> void:
	var carte := stato.zona(id, "Hand")
	var misura := CartaVista.GRANDE if sono_io else CartaVista.PICCOLA
	var passo: float = min(misura.x + 6.0, 560.0 / max(1, carte.size()))
	var totale: float = passo * max(0, carte.size() - 1) + misura.x
	var x: float = (LARGHEZZA - totale) / 2.0
	for c in carte:
		_metti_carta(c, Vector2(x, y), misura)
		x += passo
	if not sono_io:
		var quante := "1 carta" if carte.size() == 1 else "%d carte" % carte.size()
		_scrivi("Mano: " + quante, Vector2(LARGHEZZA / 2 + 300, 12), 12, TESTO_SPENTO)


func _metti_carta(id: int, dove: Vector2, misura: Vector2) -> void:
	var s := stato.stato_carta(id)
	var vista: Control
	if s.is_empty():
		vista = CartaVista.dorso(misura)
	else:
		vista = CartaVista.fronte(s, _tappata(id), misura)
		vista.mouse_filter = Control.MOUSE_FILTER_STOP
		vista.mouse_entered.connect(_mostra_dettaglio.bind(id))
		vista.mouse_exited.connect(_nascondi_dettaglio)
		if not stato.miei.is_empty():
			vista.gui_input.connect(_su_clic.bind(_clic_carta.bind(id)))
			vista.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_segni(vista, id, misura)
	vista.position = dove
	var quante: int = _quante.get(id, 1)
	if quante > 1:
		# Due dorsi sfalsati dietro la carta danno l'idea del mucchio
		for k in [2, 1]:
			var dietro := CartaVista.fronte(s, _tappata(id), misura)
			dietro.position = dove + Vector2(4 * k, -4 * k)
			dietro.modulate = Color(0.8, 0.8, 0.8)
			_livello.add_child(dietro)
		var etichetta := _testo("×%d" % quante, 14, Color.WHITE)
		var fondo := Panel.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color("#1b1b1f")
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
		return
	_livello.add_child(vista)


func _fase() -> void:
	var p := stato.partita()
	var fase := String(p.get("Phase", "")) if p.get("Phase") != null else ""
	var di_turno := stato.giocatore(_numero(p.get("PlayerTurn"), -1))
	var turno := "TURNO %d · %s" % [_numero(p.get("Turn")), _parola(di_turno.get("Name")).to_upper()]
	_scrivi(turno, Vector2(470, 446), 13, TESTO_SPENTO)
	if fase != "":
		var pillola := Panel.new()
		var s := StyleBoxFlat.new()
		s.bg_color = ACCENTO
		s.set_corner_radius_all(14)
		pillola.add_theme_stylebox_override("panel", s)
		pillola.position = Vector2(700, 438)
		pillola.size = Vector2(270, 30)
		pillola.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_livello.add_child(pillola)
		var t := _testo(FASI.get(fase, fase), 14, Color("#1b1b1f"))
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.size = Vector2(270, 30)
		t.position = Vector2(0, 4)
		pillola.add_child(t)


func _pila() -> void:
	var oggetti := stato.pila()
	_scrivi("PILA", Vector2(1180, 400), 12, TESTO_SPENTO)
	if oggetti.is_empty():
		_scrivi("Vuota", Vector2(1180, 420), 12, TESTO_SPENTO)
		return
	var y := 420.0
	for o in oggetti:
		var riga := _scrivi(_parola(o.get("Description"), "?"), Vector2(1180, y), 12, TESTO)
		riga.size = Vector2(230, 40)
		riga.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		y += 44.0


func _annuncia_fine() -> void:
	var velo := ColorRect.new()
	velo.color = Color(0, 0, 0, 0.55)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_livello.add_child(velo)
	var vincitore: Variant = stato.fine.get("vincitore")
	var testo := "Partita finita" if vincitore == null else "Vince %s" % String(vincitore)
	var riquadro := Panel.new()
	var sr := StyleBoxFlat.new()
	sr.bg_color = Color("#0f1a14")
	sr.border_color = ACCENTO
	sr.set_border_width_all(2)
	sr.set_corner_radius_all(16)
	riquadro.add_theme_stylebox_override("panel", sr)
	riquadro.position = Vector2(420, 380)
	riquadro.size = Vector2(600, 100)
	riquadro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_livello.add_child(riquadro)
	var t := _scrivi(testo, Vector2(0, 400), 48, ACCENTO)
	t.size = Vector2(LARGHEZZA, 60)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


# ---------------------------------------------------------------- Fase 4: interazione

## Contorni sulla carta: giocabile (oro), selezionabile o bersaglio (azzurro), già scelta (verde),
## in attacco (rosso) o in blocco (blu). Sono figli della carta, quindi ruotano con lei se è tappata.
func _segni(vista: Control, id: int, misura: Vector2) -> void:
	var c := stato.carta(id)
	var colore := Color.TRANSPARENT
	var scritta := ""
	if stato.in_selezione("scelte", id):
		colore = VERDE_SCELTA
	elif stato.in_selezione("carte", id) or stato.in_selezione("bersagli", id):
		colore = AZZURRO
	elif stato.in_selezione("agibili", id):
		colore = ACCENTO
	if c.get("Attacking") == true:
		scritta = "ATTACCA"
		if colore == Color.TRANSPARENT:
			colore = ROSSO
	elif c.get("Blocking") == true:
		scritta = "BLOCCA"
		if colore == Color.TRANSPARENT:
			colore = BLU
	if colore != Color.TRANSPARENT:
		var bordo := Panel.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color.TRANSPARENT
		st.border_color = colore
		st.set_border_width_all(4)
		st.set_corner_radius_all(9)
		st.expand_margin_left = 3
		st.expand_margin_right = 3
		st.expand_margin_top = 3
		st.expand_margin_bottom = 3
		bordo.add_theme_stylebox_override("panel", st)
		bordo.size = misura
		bordo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vista.add_child(bordo)
	if scritta != "":
		var fondo := Panel.new()
		var sf := StyleBoxFlat.new()
		sf.bg_color = ROSSO if scritta == "ATTACCA" else BLU
		sf.set_corner_radius_all(6)
		fondo.add_theme_stylebox_override("panel", sf)
		fondo.size = Vector2(misura.x - 8, 16)
		fondo.position = Vector2(4, misura.y / 2 - 8)
		fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t := _testo(scritta, 10, Color.WHITE)
		t.size = fondo.size
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fondo.add_child(t)
		vista.add_child(fondo)


func _su_clic(evento: InputEvent, azione: Callable) -> void:
	if evento is InputEventMouseButton and evento.pressed and evento.button_index == MOUSE_BUTTON_LEFT:
		azione.call()


func _comando(dati: Dictionary) -> void:
	if _connessione.invia("comando", dati) and _prova:
		print("[client] comando ", JSON.stringify(dati))


func _clic_carta(id: int) -> void:
	if stato.richiesta.is_empty():
		_comando({"azione": "carta", "id": id})


func _clic_giocatore(id: int) -> void:
	if stato.richiesta.is_empty():
		_comando({"azione": "giocatore", "id": id})


func _premi(quale: String) -> void:
	if stato.richiesta.is_empty() and stato.tocca_a_me() and bool(stato.pulsanti.get(quale, {}).get("attivo", false)):
		_comando({"azione": quale})


func _unhandled_input(evento: InputEvent) -> void:
	# Barra spaziatrice o Invio: il pulsante principale, come nei client digitali
	if evento is InputEventKey and evento.pressed and not evento.echo \
			and evento.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		_premi("ok")
		get_viewport().set_input_as_handled()


## Testo della richiesta e i due pulsanti, in basso a destra vicino alla mano (mockup approvato).
func _pannello_azioni() -> void:
	var lampeggia := Time.get_ticks_msec() < _lampeggio_fino
	var testo := ""
	if stato.tocca_a_me() or not stato.richiesta.is_empty():
		testo = _parola(stato.prompt.get("testo"))
	elif not stato.e_finita():
		testo = "Tocca all'avversario…"
	var t := _scrivi(testo, Vector2(1110, 548), 12, ROSSO if lampeggia else TESTO)
	t.size = Vector2(320, 86)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.clip_text = true
	if not stato.tocca_a_me():
		return
	var ok: Dictionary = stato.pulsanti.get("ok", {})
	var annulla: Dictionary = stato.pulsanti.get("annulla", {})
	var evidenziato := String(stato.pulsanti.get("evidenziato", "ok"))
	if _parola(ok.get("testo")) != "":
		_pulsante(_parola(ok.get("testo")), Vector2(1190, 770), Vector2(220, 54), 20, bool(ok.get("attivo", false)),
				evidenziato == "ok", _premi.bind("ok"))
	if _parola(annulla.get("testo")) != "":
		_pulsante(_parola(annulla.get("testo")), Vector2(1190, 834), Vector2(220, 34), 13, bool(annulla.get("attivo", false)),
				evidenziato == "annulla", _premi.bind("annulla"))


func _pulsante(testo: String, dove: Vector2, misura: Vector2, taglia: int, attivo: bool, principale: bool, azione: Callable) -> Button:
	var b := Button.new()
	b.text = testo
	b.position = dove
	b.size = misura
	b.disabled = not attivo
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", taglia)
	var st := StyleBoxFlat.new()
	st.set_corner_radius_all(int(misura.y / 2))
	if principale:
		st.bg_color = ACCENTO
		b.add_theme_color_override("font_color", Color("#1b1b1f"))
		b.add_theme_color_override("font_hover_color", Color("#1b1b1f"))
		b.add_theme_color_override("font_pressed_color", Color("#1b1b1f"))
	else:
		st.bg_color = Color(0, 0, 0, 0.25)
		st.border_color = TESTO_SPENTO
		st.set_border_width_all(1)
		b.add_theme_color_override("font_color", TESTO)
	var sopra := st.duplicate()
	sopra.bg_color = st.bg_color.lightened(0.15)
	var spento := st.duplicate()
	spento.bg_color = Color(st.bg_color, 0.35)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", sopra)
	b.add_theme_stylebox_override("pressed", sopra)
	b.add_theme_stylebox_override("disabled", spento)
	b.add_theme_color_override("font_disabled_color", TESTO_SPENTO)
	b.pressed.connect(azione)
	_livello.add_child(b)
	return b


## Mana nella riserva, accanto al ritratto: un clic lo usa per pagare.
func _riserva_mana(id: int) -> void:
	var riserva := stato.riserva_mana(id)
	var x := 1270.0
	for colore in riserva:
		var b := _pulsante("%s ×%d" % [colore, riserva[colore]], Vector2(x, 650), Vector2(60, 26), 12,
				stato.tocca_a_me(), false, _comando.bind({"azione": "mana", "colore": colore}))
		b.tooltip_text = "Usa questo mana dalla riserva"
		x += 66.0


## Messaggio informativo di Forge, in alto al centro per qualche secondo.
func _avviso() -> void:
	if Time.get_ticks_msec() > _avviso_fino or _ultimo_avviso == "":
		return
	var t := _scrivi(_ultimo_avviso, Vector2(420, 360), 14, TESTO)
	t.size = Vector2(600, 60)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## Riquadro per le richieste bloccanti: scelte da un elenco, sì/no, divisione del danno.
func _finestra_richiesta() -> void:
	var r := stato.richiesta
	var numero := int(r.get("richiesta", -1))
	if numero != _richiesta_corrente:
		_richiesta_corrente = numero
		_scelte_richiesta = []
		for i in r.get("predefinite", []):
			_scelte_richiesta.append(int(i))
		_danni = []
		for x in r.get("proposta", []):
			_danni.append(int(x))

	var velo := ColorRect.new()
	velo.color = Color(0, 0, 0, 0.45)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_STOP # il tavolo non si tocca finché non si risponde
	_livello.add_child(velo)

	var riquadro := Panel.new()
	var sr := StyleBoxFlat.new()
	sr.bg_color = Color("#0f1a14")
	sr.border_color = ACCENTO
	sr.set_border_width_all(2)
	sr.set_corner_radius_all(14)
	riquadro.add_theme_stylebox_override("panel", sr)
	riquadro.position = Vector2(440, 210)
	riquadro.size = Vector2(560, 440)
	_livello.add_child(riquadro)

	var colonna := VBoxContainer.new()
	colonna.position = Vector2(20, 16)
	colonna.size = Vector2(520, 408)
	colonna.add_theme_constant_override("separation", 8)
	riquadro.add_child(colonna)

	var titolo := _parola(r.get("titolo"))
	if r.get("carta") != null:
		var nome := _parola(stato.stato_carta(int(r.get("carta"))).get("Name"))
		if nome != "":
			titolo = nome if titolo == "" else "%s · %s" % [titolo, nome]
	if titolo != "":
		colonna.add_child(_testo(titolo, 13, TESTO_SPENTO))
	if String(r.get("tipo")) == "assegnaDanno":
		_contenuto_danno(r, colonna)
	else:
		_contenuto_scelta(r, colonna)


func _contenuto_scelta(r: Dictionary, colonna: VBoxContainer) -> void:
	var domanda := _testo(_parola(r.get("testo")), 15, TESTO)
	domanda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	domanda.custom_minimum_size = Vector2(520, 0)
	colonna.add_child(domanda)
	var minimo := int(r.get("min", 1))
	var massimo := int(r.get("max", 1))
	if massimo > 1:
		colonna.add_child(_testo("Scegline da %d a %d" % [minimo, massimo], 12, TESTO_SPENTO))
	var scorri := ScrollContainer.new()
	scorri.custom_minimum_size = Vector2(520, 250)
	scorri.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	colonna.add_child(scorri)
	var elenco := VBoxContainer.new()
	elenco.custom_minimum_size = Vector2(500, 0)
	elenco.add_theme_constant_override("separation", 6)
	scorri.add_child(elenco)
	var opzioni: Array = r.get("opzioni", [])
	var subito := minimo == 1 and massimo == 1 # una sola scelta obbligata: il clic risponde
	for i in opzioni.size():
		var scelta := _scelte_richiesta.has(i)
		var b := Button.new()
		b.text = ("✓ " if scelta and not subito else "") + _parola(opzioni[i].get("testo"), "?")
		b.custom_minimum_size = Vector2(500, 36)
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var st := StyleBoxFlat.new()
		st.bg_color = Color("#2d4a39") if scelta else Color("#1d3127")
		st.border_color = ACCENTO if scelta else Color("#3c5a49")
		st.set_border_width_all(2)
		st.set_corner_radius_all(8)
		st.content_margin_left = 12
		b.add_theme_stylebox_override("normal", st)
		var sopra := st.duplicate()
		sopra.bg_color = st.bg_color.lightened(0.12)
		b.add_theme_stylebox_override("hover", sopra)
		b.add_theme_stylebox_override("pressed", sopra)
		b.add_theme_color_override("font_color", TESTO)
		b.pressed.connect(_scegli_opzione.bind(i, subito, massimo))
		elenco.add_child(b)
	if not subito:
		var conferma := _pulsante_finestra("Conferma", _scelte_richiesta.size() >= minimo and _scelte_richiesta.size() <= massimo,
				func() -> void: _rispondi(_scelte_richiesta.duplicate()))
		colonna.add_child(conferma)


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


func _contenuto_danno(r: Dictionary, colonna: VBoxContainer) -> void:
	var danno := int(r.get("danno", 0))
	var attaccante := _parola(stato.stato_carta(int(r.get("attaccante", -1))).get("Name"), "La creatura")
	var assegnato := 0
	for x in _danni:
		assegnato += int(x)
	var domanda := _testo("%s infligge %d danni. Dividili tra le creature che la bloccano." % [attaccante, danno], 15, TESTO)
	domanda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	domanda.custom_minimum_size = Vector2(520, 0)
	colonna.add_child(domanda)
	if not bool(r.get("ordineLibero", false)):
		colonna.add_child(_testo("In ordine: una creatura riceve danno solo dopo che quelle prima hanno danno letale.", 12, TESTO_SPENTO))
	var bloccanti: Array = r.get("bloccanti", [])
	for i in bloccanti.size():
		var b: Dictionary = bloccanti[i]
		var nome := _parola(stato.stato_carta(int(b.get("carta", -1))).get("Name"), "Creatura")
		colonna.add_child(_riga_danno("%s (letale %d)" % [nome, int(b.get("letale", 0))], i, danno - assegnato))
	if r.get("difensore") != null and _danni.size() > bloccanti.size():
		var dif: Dictionary = r.get("difensore")
		var nome_dif := _parola(stato.giocatore(int(dif.get("id", -1))).get("Name"), "Difensore")
		colonna.add_child(_riga_danno(nome_dif, bloccanti.size(), danno - assegnato))
	colonna.add_child(_testo("Da assegnare: %d" % (danno - assegnato), 13, ACCENTO if danno != assegnato else TESTO_SPENTO))
	colonna.add_child(_pulsante_finestra("Conferma", assegnato == danno, func() -> void: _rispondi_danno(_danni.duplicate())))


func _riga_danno(nome: String, i: int, resto: int) -> HBoxContainer:
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 10)
	var etichetta := _testo(nome, 14, TESTO)
	etichetta.custom_minimum_size = Vector2(320, 30)
	riga.add_child(etichetta)
	var meno := Button.new()
	meno.text = "−"
	meno.custom_minimum_size = Vector2(36, 30)
	meno.disabled = int(_danni[i]) <= 0
	meno.pressed.connect(_cambia_danno.bind(i, -1))
	riga.add_child(meno)
	var valore := _testo(str(_danni[i]), 18, TESTO)
	valore.custom_minimum_size = Vector2(40, 30)
	valore.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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


func _pulsante_finestra(testo: String, attivo: bool, azione: Callable) -> Button:
	var b := Button.new()
	b.text = testo
	b.disabled = not attivo
	b.custom_minimum_size = Vector2(200, 44)
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 16)
	var st := StyleBoxFlat.new()
	st.bg_color = ACCENTO
	st.set_corner_radius_all(22)
	var spento := st.duplicate()
	spento.bg_color = Color(ACCENTO, 0.3)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", st)
	b.add_theme_stylebox_override("disabled", spento)
	b.add_theme_color_override("font_color", Color("#1b1b1f"))
	b.add_theme_color_override("font_disabled_color", Color("#1b1b1f"))
	b.pressed.connect(azione)
	return b


func _rispondi(scelte: Array) -> void:
	if _connessione.invia("risposta", {"richiesta": int(stato.richiesta.get("richiesta", -1)), "scelte": scelte}):
		stato.richiesta_risposta()
		_da_ridisegnare = true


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
	if _quiete < 0.15 or _versione_agita == stato.versione_richieste:
		return
	_versione_agita = stato.versione_richieste
	var azione := _pilota.decidi(stato)
	match String(azione.get("azione", "")):
		"carta":
			_clic_carta(int(azione["id"]))
		"ok", "annulla":
			_premi(String(azione["azione"]))
		"attaccaConTutti":
			_comando({"azione": "attaccaConTutti"})
		"risposta":
			_rispondi(azione["scelte"])
		"danno":
			_rispondi_danno(azione["danni"])


## Registra ciò che succede al giocatore controllato, per i controlli di fine prova.
func _osserva() -> void:
	var io := stato.io()
	if io < 0:
		return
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


# ---------------------------------------------------------------- dettaglio al passaggio del mouse

func _mostra_dettaglio(id: int) -> void:
	_nascondi_dettaglio()
	var s := stato.stato_carta(id)
	if s.is_empty():
		return
	var grande := CartaVista.fronte(s, false, Vector2(230, 322))
	_dettaglio.add_child(grande)
	var testo := _testo(_parola(s.get("OracleText")), 12, Color("#1b1b1f"))
	testo.position = Vector2(10, 150)
	testo.size = Vector2(210, 140)
	testo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	grande.add_child(testo)


func _nascondi_dettaglio() -> void:
	for f in _dettaglio.get_children():
		f.queue_free()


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

	stato.richiesta = {"tipo": "richiesta", "richiesta": -11, "testo": "Prova", "titolo": "", "carta": carte[0],
		"opzioni": [{"testo": "uno"}, {"testo": "due"}, {"testo": "tre"}], "min": 1, "max": 2, "predefinite": [0]}
	_ridisegna()
	_finestra_richiesta()
	if _conta_pulsanti("Conferma") != 1 or _conta_pulsanti("✓ uno") != 1 or _conta_pulsanti("tre") != 1:
		errori.append("riquadro della scelta incompleto: Conferma %d, «✓ uno» %d, «tre» %d" % [
			_conta_pulsanti("Conferma"), _conta_pulsanti("✓ uno"), _conta_pulsanti("tre")])
	_scegli_opzione(2, false, 2)
	if _cartella_foto != "":
		_ridisegna()
		_finestra_richiesta()
		_da_ridisegnare = false
		await _scatta("riquadro-scelta.png")
	if _scelte_richiesta != [0, 2]:
		errori.append("scelta multipla non aggiornata: %s" % str(_scelte_richiesta))
	stato.richiesta = {}
	_ridisegna()
	return errori


func _conta_pulsanti(testo: String, nodo: Node = null) -> int:
	var n := 0
	for figlio in (_livello if nodo == null else nodo).get_children():
		if figlio is Button and (figlio as Button).text == testo:
			n += 1
		n += _conta_pulsanti(testo, figlio)
	return n


func _scatta(nome: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var immagine := get_viewport().get_texture().get_image()
	if immagine == null:
		print("Foto non disponibile (nessun disegno, per esempio con --headless)")
		return
	DirAccess.make_dir_recursive_absolute(_cartella_foto)
	var percorso := _cartella_foto.path_join(nome)
	immagine.save_png(percorso)
	print("Foto salvata: " + percorso)


## Controlli di fine partita per la CI: stato coerente, nessuna carta nascosta con il nome, disegno riuscito.
func _concludi_prova() -> void:
	var errori: Array = []
	var giocatori := stato.giocatori()
	if giocatori.size() != 2:
		errori.append("giocatori attesi 2, trovati %d" % giocatori.size())
	if not stato.fine.get("finita", false):
		errori.append("il ponte dice che la partita non è finita")
	if stato.buchi_nella_numerazione != 0:
		errori.append("messaggi persi: %d buchi" % stato.buchi_nella_numerazione)
	var carte_viste := 0
	for g in giocatori:
		for zona in ["Hand", "Library", "Battlefield", "Graveyard", "Exile"]:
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
		if not _visto["terra_mia"]:
			errori.append("nessuna terra giocata dal giocatore")
		if not _visto["creatura_mia"]:
			errori.append("nessuna magia lanciata e pagata dal giocatore")
		if not _visto["attacco_mio"]:
			errori.append("il giocatore non ha mai attaccato")
		if _pilota.conteggi["blocchi"] > 0 and not _visto["blocco_mio"]:
			errori.append("il pilota ha bloccato ma nessuna creatura risulta in blocco")
		if stato.fine.get("vincitore") == null:
			errori.append("nessun vincitore")
		errori.append_array(await _verifica_finestre())
	var riepilogo := "messaggi %d, turno %d, vincitore %s, carte scoperte %d, elementi disegnati %d" % [
		stato.messaggi_ricevuti, _numero(stato.partita().get("Turn")), str(stato.fine.get("vincitore")),
		carte_viste, _livello.get_child_count()]
	if stato.io() >= 0:
		riepilogo += ", azioni del pilota %s, visto %s, azioni non valide %d" % [
			str(_pilota.conteggi), str(_visto), stato.azioni_non_valide]
	if errori.is_empty():
		print("PROVA CLIENT OK: " + riepilogo)
		get_tree().quit(0)
	else:
		print("PROVA CLIENT FALLITA: " + riepilogo)
		for e in errori.slice(0, 20):
			print("  - " + str(e))
		get_tree().quit(1)
