## Tavolo 1 contro 1 in sola lettura (Fase 3), secondo docs/MOCKUP_TAVOLO.md.
##
## Argomenti dopo «--» sulla riga di comando:
##   --indirizzo=ws://127.0.0.1:8765   dove si trova il ponte
##   --prova                           modalità di prova automatica: a fine partita controlla lo stato ed esce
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
	_attesa_ridisegno += delta
	# Al massimo dieci ridisegni al secondo, anche se il ponte manda più messaggi
	if _da_ridisegnare and _attesa_ridisegno >= 0.1:
		_attesa_ridisegno = 0.0
		_da_ridisegnare = false
		_ridisegna()


func _su_messaggio(m: Dictionary) -> void:
	stato.applica(m)
	_da_ridisegnare = true
	if String(m.get("tipo", "")) == "fine":
		_connessione.chiudi()
		_ridisegna()
		if _cartella_foto != "":
			await _scatta("tavolo-fine-partita.png")
		if _prova:
			_concludi_prova()


# ---------------------------------------------------------------- disegno

func _ridisegna() -> void:
	for figlio in _livello.get_children():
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

	if stato.e_finita():
		_annuncia_fine()
	elif _cartella_foto != "" and not _foto_meta_fatta and _numero(stato.partita().get("Turn")) >= 6 \
			and not stato.zona(avversario, "Battlefield").is_empty():
		_foto_meta_fatta = true
		_scatta("tavolo-meta-partita.png")


func _ritratto(id: int, dove: Vector2, sono_io: bool) -> void:
	var g := stato.giocatore(id)
	var nome := _parola(g.get("Name"), "Giocatore %d" % id)
	var tondo := Panel.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#7a3b3b") if sono_io else Color("#3b4a7a")
	s.border_color = ACCENTO if g.get("HasPriority") == true else Color("#c9cfdd")
	s.set_border_width_all(3)
	s.set_corner_radius_all(40)
	tondo.add_theme_stylebox_override("panel", s)
	tondo.size = Vector2(80, 80)
	tondo.position = dove
	tondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
				if zona in ["Hand", "Library"] and (carta.has("Name") or not stato.stato_carta(c).is_empty()):
					errori.append("carta %d nascosta (%s) ma con i dati" % [c, zona])
				if not stato.stato_carta(c).is_empty():
					carte_viste += 1
	if carte_viste == 0:
		errori.append("nessuna carta scoperta: il disegno non avrebbe nulla da mostrare")
	if _livello.get_child_count() == 0:
		errori.append("il tavolo non ha disegnato nulla")
	var riepilogo := "messaggi %d, turno %d, vincitore %s, carte scoperte %d, elementi disegnati %d" % [
		stato.messaggi_ricevuti, _numero(stato.partita().get("Turn")), str(stato.fine.get("vincitore")),
		carte_viste, _livello.get_child_count()]
	if errori.is_empty():
		print("PROVA CLIENT OK: " + riepilogo)
		get_tree().quit(0)
	else:
		print("PROVA CLIENT FALLITA: " + riepilogo)
		for e in errori.slice(0, 20):
			print("  - " + str(e))
		get_tree().quit(1)
