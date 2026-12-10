## Schermata «I miei mazzi» (Fase 7, Issue #22), come il mockup approvato il 09/12/2026 (canvas, tavola «I miei mazzi»).
## I mazzi sono quelli dell'editor Commander di Forge: il ponte li elenca, apre, salva ed elimina.
## Questa schermata manda solo richieste e disegna le risposte; non decide nulla sulle regole.
class_name MazziUtente
extends Control

## Una richiesta per il ponte (mazziUtente, apriMazzo, salvaMazzo, eliminaMazzo): la manda il tavolo.
signal richiesta(tipo: String, dati: Dictionary)
signal indietro
## «Gioca con questo mazzo»: apre «Nuova partita» con il mazzo già scelto.
signal gioca(nome: String)
## Apre l'editor: «origine» è "utente", "precostruito" o "" per un mazzo nuovo.
signal modifica(nome: String, origine: String)

const GRIGLIA := Rect2(56, 150, 916, 702)
const DESTRA := Rect2(1004, 150, 380, 702)
const COLONNE := 4
const TESSERA := Vector2(217, 200)

var illustrazioni: Illustrazioni
## Elenco «commander» del messaggio «mazzi»: i precostruiti da copiare.
var precostruiti: Array = []
## Il mazzo da mostrare appena arriva l'elenco (per esempio quello appena salvato nell'editor).
var preferito := ""

var _mazzi: Array = []
var _caricati := false
var _scelto := ""
var _dettaglio := {}
var _filtro := ""
var _avviso := ""
var _duplica := false
var _copia_aperta := false
var _filtro_copia := ""

var _cerca: LineEdit
var _corpo: Control
var _destra: Control
var _copia: Control


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(1440, 900)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if illustrazioni != null:
		illustrazioni.pronta.connect(_illustrazione_pronta)
	_costruisci()
	aggiorna()


func _illustrazione_pronta(_percorso: String) -> void:
	_costruisci_griglia()
	_costruisci_destra()


## Chiede di nuovo l'elenco al ponte.
func aggiorna() -> void:
	richiesta.emit("mazziUtente", {})


func avvisa(testo: String) -> void:
	_avviso = testo
	_duplica = false
	_costruisci_destra()


func nomi() -> Array:
	var r: Array = []
	for m in _mazzi:
		r.append(String(m.get("nome", "")))
	return r


func caricati() -> bool:
	return _caricati


func scelto() -> String:
	return _scelto


func dettaglio() -> Dictionary:
	return _dettaglio


## Le risposte del ponte che riguardano questa schermata.
func ricevi(m: Dictionary) -> void:
	var d: Dictionary = m.get("dati", {})
	match String(m.get("tipo", "")):
		"mazziUtente":
			_mazzi = d.get("mazzi", [])
			_caricati = true
			if _indice(_scelto) < 0 and _indice(preferito) >= 0:
				_scelto = preferito
				_dettaglio = {}
			if _indice(_scelto) < 0:
				_scelto = String(_mazzi[0].get("nome", "")) if not _mazzi.is_empty() else ""
				_dettaglio = {}
			_costruisci_griglia()
			_chiedi_dettaglio()
		"mazzo":
			if String(d.get("origine", "")) == "utente" and String(d.get("nome", "")) == _scelto:
				_dettaglio = d
				if _duplica:
					_duplica = false
					_salva_copia()
				_costruisci_destra()
		"mazzoSalvato":
			_scelto = String(d.get("nome", ""))
			_dettaglio = d
			_avviso = "Salvato «%s»." % _scelto
			aggiorna()
		"mazzoEliminato":
			_avviso = "Eliminato «%s»." % String(d.get("nome", ""))
			_scelto = ""
			_dettaglio = {}
			aggiorna()
		"messaggio":
			avvisa(String(d.get("testo", "")))


func scegli(nome: String) -> void:
	if _indice(nome) < 0:
		return
	_scelto = nome
	_dettaglio = {}
	_avviso = ""
	_costruisci_griglia()
	_chiedi_dettaglio()


func duplica() -> void:
	if _scelto == "":
		return
	if _dettaglio.is_empty():
		_duplica = true
		_chiedi_dettaglio()
	else:
		_salva_copia()


func elimina(senza_chiedere := false) -> void:
	if _scelto == "":
		return
	var nome := _scelto
	if senza_chiedere:
		richiesta.emit("eliminaMazzo", {"nome": nome})
		return
	var c := ConfirmationDialog.new()
	c.title = "Elimina"
	c.dialog_text = "Elimini «%s»? Sparisce anche dall'editor di Forge." % nome
	c.ok_button_text = "Elimina"
	c.cancel_button_text = "Tienilo"
	c.confirmed.connect(func() -> void: richiesta.emit("eliminaMazzo", {"nome": nome}))
	add_child(c)
	c.popup_centered()


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		if _copia_aperta:
			_copia_aperta = false
			_costruisci_copia()
		else:
			indietro.emit()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- disegno

func _costruisci() -> void:
	for f in get_children():
		f.queue_free()
	var sfondo := ColorRect.new()
	sfondo.color = Ui.SFONDO
	sfondo.size = size
	add_child(sfondo)
	# Fase 8: il legno del tavolo di casa, come sotto la partita
	var legno := Casa.legno()
	legno.size = size
	add_child(legno)

	var menu := Ui.pillola("‹ Menu", "", 13, 36)
	menu.name = "torna_al_menu"
	menu.position = Vector2(56, 52)
	menu.pressed.connect(func() -> void: indietro.emit())
	add_child(menu)
	var titolo := Ui.testo("I miei mazzi", 40, Ui.TESTO, true)
	titolo.position = Vector2(56 + menu.size.x + 16, 36)
	add_child(titolo)
	var sotto := Ui.testo("Gli stessi mazzi Commander dell'editor di Forge: quello che salvi qui lo vede anche Forge.", 14, Ui.TESTO_CHIARO)
	sotto.position = Vector2(titolo.position.x, 92)
	add_child(sotto)

	var nuovo := Ui.pillola("+  Nuovo mazzo", "oro")
	nuovo.name = "nuovo_mazzo"
	nuovo.position = Vector2(1384 - nuovo.size.x, 56)
	nuovo.pressed.connect(func() -> void: modifica.emit("", ""))
	add_child(nuovo)
	var copia := Ui.pillola("Copia un precostruito")
	copia.name = "copia_precostruito"
	copia.position = Vector2(nuovo.position.x - 10 - copia.size.x, 56)
	copia.disabled = precostruiti.is_empty()
	copia.pressed.connect(func() -> void:
		_copia_aperta = true
		_costruisci_copia())
	add_child(copia)
	_cerca = Ui.campo("Cerca un mazzo…", Rect2(copia.position.x - 10 - 260, 56, 260, 44), 14)
	_cerca.text = _filtro
	_cerca.text_changed.connect(func(t: String) -> void:
		_filtro = t
		_costruisci_griglia())
	add_child(_cerca)

	_corpo = Control.new()
	_corpo.position = GRIGLIA.position
	_corpo.size = GRIGLIA.size
	add_child(_corpo)
	_destra = Control.new()
	_destra.position = DESTRA.position
	_destra.size = DESTRA.size
	add_child(_destra)
	_copia = Control.new()
	_copia.size = size
	_copia.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_copia)
	_costruisci_griglia()
	_costruisci_destra()
	_costruisci_copia()


func _visibili() -> Array:
	var f := _filtro.strip_edges().to_lower()
	var r: Array = []
	for m in _mazzi:
		var testo := (String(m.get("nome", "")) + " " + " ".join(PackedStringArray(m.get("comandanti", [])))).to_lower()
		if f == "" or testo.contains(f):
			r.append(m)
	return r


func _costruisci_griglia() -> void:
	if _corpo == null:
		return
	var alto := 0
	for f in _corpo.get_children():
		if f is ScrollContainer:
			alto = (f as ScrollContainer).scroll_vertical
		f.queue_free()
	var scorri := ScrollContainer.new()
	scorri.size = GRIGLIA.size
	scorri.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_corpo.add_child(scorri)
	var dentro := Control.new()
	scorri.add_child(dentro)
	var voci := _visibili()
	if not _caricati:
		var l := Ui.testo("Chiedo i mazzi al ponte…", 15, Ui.TESTO_CHIARO)
		dentro.add_child(l)
		dentro.custom_minimum_size = Vector2(GRIGLIA.size.x - 12, 40)
		return
	var k := 0
	for m in voci:
		dentro.add_child(_tessera(m, k))
		k += 1
	# Ultima tessera: «Nuovo mazzo», tratteggiata
	var nuovo := Button.new()
	nuovo.focus_mode = Control.FOCUS_NONE
	nuovo.position = _posizione(k)
	nuovo.size = TESSERA
	var s := Ui.stile(Color.TRANSPARENT, Ui.BORDO_SPENTO, 12)
	var sopra := s.duplicate()
	sopra.bg_color = Stile.RIGA_SOPRA
	nuovo.add_theme_stylebox_override("normal", s)
	nuovo.add_theme_stylebox_override("hover", sopra)
	nuovo.add_theme_stylebox_override("pressed", sopra)
	nuovo.text = "+\nNuovo mazzo"
	nuovo.add_theme_font_size_override("font_size", 15)
	nuovo.add_theme_color_override("font_color", Ui.TESTO_GRIGIO)
	nuovo.pressed.connect(func() -> void: modifica.emit("", ""))
	dentro.add_child(nuovo)
	var righe := int(ceil(float(k + 1) / COLONNE))
	dentro.custom_minimum_size = Vector2(GRIGLIA.size.x - 12, righe * (TESSERA.y + 16))
	scorri.set_deferred("scroll_vertical", alto)
	if voci.is_empty() and _filtro == "":
		var l := Ui.paragrafo("Non hai ancora mazzi tuoi. Creane uno o copia un precostruito: si salvano nella stessa cartella dell'editor di Forge.", 15, Ui.TESTO_CHIARO, Rect2(Vector2(0, TESSERA.y + 24), Vector2(GRIGLIA.size.x - 20, 60)))
		dentro.add_child(l)
		dentro.custom_minimum_size.y += 90


func _posizione(k: int) -> Vector2:
	return Vector2((k % COLONNE) * (TESSERA.x + 16), (k / COLONNE) * (TESSERA.y + 16))


func _tessera(m: Dictionary, k: int) -> Control:
	var nome := String(m.get("nome", ""))
	var acceso := nome == _scelto
	var b := Button.new()
	b.name = "mazzo_%d" % k
	b.focus_mode = Control.FOCUS_NONE
	b.position = _posizione(k)
	b.size = TESSERA
	b.clip_contents = true
	var s := Ui.stile(Ui.PANNELLO, Ui.ORO if acceso else Ui.BORDO, 12, 3 if acceso else 1)
	var sopra := s.duplicate()
	sopra.bg_color = Stile.RIQUADRO_SOPRA
	b.add_theme_stylebox_override("normal", s)
	b.add_theme_stylebox_override("hover", sopra)
	b.add_theme_stylebox_override("pressed", sopra)
	b.pressed.connect(func() -> void: scegli(nome))
	b.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.double_click and e.button_index == MOUSE_BUTTON_LEFT:
			modifica.emit(nome, "utente"))

	var comandante: Dictionary = m.get("comandante", {})
	var arte := Ui.pannello(Rect2(3, 3, TESSERA.x - 6, 101), CartaVista.colore_di(comandante).darkened(0.55), Color.TRANSPARENT, 9)
	arte.clip_contents = true
	b.add_child(arte)
	var t: Texture2D = illustrazioni.trama(String(comandante.get("Scryfall", ""))) if illustrazioni != null else null
	if t != null:
		var r := TextureRect.new()
		r.texture = t
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		r.size = arte.size
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arte.add_child(r)

	var n := Ui.testo(nome, 17, Ui.TESTO, true)
	n.position = Vector2(12, 112)
	n.size = Vector2(TESSERA.x - 24, 24)
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_child(n)
	var c := Ui.testo(", ".join(PackedStringArray(m.get("comandanti", []))), 12, Ui.TESTO_GRIGIO)
	c.position = Vector2(12, 138)
	c.size = Vector2(TESSERA.x - 24, 18)
	c.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_child(c)
	Ui.pallini(b, String(m.get("colori", "")), Vector2(12, 168), 18)
	var carte := int(m.get("carte", 0))
	var problema := String(m.get("problema", ""))
	var stato := Ui.stato_mazzo("%d carte · pronto" % carte if problema == "" else Ui.problema_breve(problema, carte), problema == "")
	stato.position = Vector2(TESSERA.x - 12 - Ui.larghezza(stato.text, 12) - 18, 166)
	b.add_child(stato)
	return b


func _costruisci_destra() -> void:
	if _destra == null:
		return
	for f in _destra.get_children():
		f.queue_free()
	_destra.add_child(Ui.pannello(Rect2(Vector2.ZERO, DESTRA.size)))
	var etichetta := Ui.testo("Mazzo scelto", 13, Ui.TESTO_CHIARO, true)
	etichetta.position = Vector2(18, 16)
	_destra.add_child(etichetta)
	var m := _voce(_scelto)
	if m.is_empty():
		var vuoto := Ui.paragrafo("Scegli un mazzo a sinistra, oppure creane uno nuovo.", 14, Ui.TESTO_GRIGIO, Rect2(Vector2(18, 48), Vector2(DESTRA.size.x - 36, 60)))
		_destra.add_child(vuoto)
		_aggiungi_avviso(120)
		return

	var comandante: Dictionary = m.get("comandante", {})
	var carta := CartaVista.fronte(comandante, false, Vector2(150, 209))
	carta.position = Vector2(18, 44)
	_destra.add_child(carta)
	var nome := Ui.testo(String(m.get("nome", "")), 22, Ui.TESTO, true)
	nome.position = Vector2(182, 44)
	nome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nome.size = Vector2(DESTRA.size.x - 200, 60)
	nome.max_lines_visible = 2
	_destra.add_child(nome)
	nome.size = Vector2(DESTRA.size.x - 200, 60)  # di nuovo: con l'a capo la misura vera si fissa nell'albero
	var carte := int(m.get("carte", 0))
	var info := Ui.testo("%s\n%d carte · %s" % [", ".join(PackedStringArray(m.get("comandanti", []))), carte,
		Ui.nomi_colori(String(m.get("colori", "")))], 13, Ui.TESTO_CHIARO)
	info.position = Vector2(182, 108)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.size = Vector2(DESTRA.size.x - 200, 60)
	_destra.add_child(info)
	info.size = Vector2(DESTRA.size.x - 200, 60)
	var problema := String(m.get("problema", ""))
	var stato := Ui.stato_mazzo("Pronto per giocare" if problema == "" else Ui.problema_breve(problema, carte), problema == "")
	stato.position = Vector2(182, 176)
	_destra.add_child(stato)

	var y := 270.0
	var curva_l := Ui.testo("Curva di mana", 13, Ui.TESTO_CHIARO, true)
	curva_l.position = Vector2(18, y)
	_destra.add_child(curva_l)
	var statistiche: Dictionary = _dettaglio.get("statistiche", {})
	if statistiche.is_empty():
		var attesa := Ui.testo("Leggo il mazzo…", 13, Ui.TESTO_SPENTO)
		attesa.position = Vector2(18, y + 30)
		_destra.add_child(attesa)
	else:
		var curva := Ui.Curva.new()
		curva.valori = statistiche.get("curva", [])
		curva.position = Vector2(15, y + 26)
		curva.size = Vector2(DESTRA.size.x - 30, 84)
		curva.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_destra.add_child(curva)
		var passo := (DESTRA.size.x - 30) / 8.0
		for k in 8:
			var n := Ui.testo("7+" if k == 7 else str(k), 12, Ui.TESTO_SPENTO)
			n.position = Vector2(15 + k * passo, y + 114)
			n.size = Vector2(passo, 16)
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_destra.add_child(n)
		var tipi := Ui.paragrafo(EditorMazzo.riassunto_tipi(statistiche.get("tipi", {})), 13, Ui.TESTO_CHIARO, Rect2(Vector2(18, y + 140), Vector2(DESTRA.size.x - 36, 60)))
		_destra.add_child(tipi)
	if problema != "":
		var p := Ui.paragrafo(problema, 12, Ui.AMBRA_TESTO, Rect2(Vector2(18, y + 200), Vector2(DESTRA.size.x - 36, 120)))
		p.max_lines_visible = 6
		_destra.add_child(p)
	_aggiungi_avviso(DESTRA.size.y - 150)

	var gioca_b := Ui.pillola("Gioca con questo mazzo", "oro", 18, 50)
	gioca_b.name = "gioca_mazzo"
	gioca_b.position = Vector2(18, DESTRA.size.y - 112)
	gioca_b.size.x = DESTRA.size.x - 36
	var scelto := _scelto
	gioca_b.pressed.connect(func() -> void: gioca.emit(scelto))
	_destra.add_child(gioca_b)
	var larga := (DESTRA.size.x - 36 - 16) / 3.0
	var azioni := [
		["Modifica", "modifica", "", func() -> void: modifica.emit(scelto, "utente")],
		["Duplica", "duplica", "", duplica],
		["Elimina", "elimina", "rosso", func() -> void: elimina()],
	]
	for k in azioni.size():
		var b := Ui.pillola(String(azioni[k][0]), String(azioni[k][2]), 13, 36)
		b.name = String(azioni[k][1])
		b.position = Vector2(18 + k * (larga + 8), DESTRA.size.y - 52)
		b.size.x = larga
		b.pressed.connect(azioni[k][3])
		_destra.add_child(b)


func _aggiungi_avviso(y: float) -> void:
	if _avviso == "":
		return
	var a := Ui.paragrafo(_avviso, 13, Ui.AMBRA_TESTO, Rect2(Vector2(18, y), Vector2(DESTRA.size.x - 36, 36)))
	_destra.add_child(a)


## Finestra «Copia un precostruito»: i 184 mazzi di Forge, con ricerca; uno si apre come copia tua nell'editor.
func _costruisci_copia() -> void:
	if _copia == null:
		return
	for f in _copia.get_children():
		f.queue_free()
	_copia.mouse_filter = Control.MOUSE_FILTER_STOP if _copia_aperta else Control.MOUSE_FILTER_IGNORE
	if not _copia_aperta:
		return
	var velo := ColorRect.new()
	velo.color = Color(Stile.NERO, 0.55)
	velo.size = size
	_copia.add_child(velo)
	var r := Rect2(370, 110, 700, 680)
	_copia.add_child(Ui.pannello(r, Ui.PANNELLO, Ui.ORO, 14))
	var t := Ui.testo("Copia un precostruito", 24, Ui.TESTO, true)
	t.position = r.position + Vector2(24, 18)
	_copia.add_child(t)
	var s := Ui.testo("Si apre come mazzo tuo: lo cambi senza toccare l'originale di Forge.", 13, Ui.TESTO_CHIARO)
	s.position = r.position + Vector2(24, 56)
	_copia.add_child(s)
	var chiudi := Ui.pillola("Chiudi", "", 13, 36)
	chiudi.position = r.position + Vector2(r.size.x - 24 - chiudi.size.x, 20)
	chiudi.pressed.connect(func() -> void:
		_copia_aperta = false
		_costruisci_copia())
	_copia.add_child(chiudi)
	var cerca := Ui.campo("Cerca per nome o comandante…", Rect2(r.position + Vector2(24, 88), Vector2(r.size.x - 48, 40)), 14)
	cerca.text = _filtro_copia
	_copia.add_child(cerca)
	var scorri := ScrollContainer.new()
	scorri.position = r.position + Vector2(24, 140)
	scorri.size = Vector2(r.size.x - 48, r.size.y - 160)
	scorri.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_copia.add_child(scorri)
	var elenco := VBoxContainer.new()
	elenco.custom_minimum_size.x = scorri.size.x - 14
	elenco.add_theme_constant_override("separation", 4)
	scorri.add_child(elenco)
	var riempi := func() -> void:
		for f in elenco.get_children():
			f.queue_free()
		var f := _filtro_copia.strip_edges().to_lower()
		for p in precostruiti:
			var testo := "%s  ·  %s" % [String(p.get("titolo", p.get("nome", ""))), ", ".join(PackedStringArray(p.get("comandanti", [])))]
			if f != "" and not (testo + " " + String(p.get("nome", ""))).to_lower().contains(f):
				continue
			var b := Button.new()
			b.text = testo
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.focus_mode = Control.FOCUS_NONE
			b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			b.custom_minimum_size = Vector2(0, 36)
			b.add_theme_font_size_override("font_size", 14)
			b.add_theme_color_override("font_color", Ui.TESTO)
			var st := Ui.stile(Ui.PANNELLO_CHIARO, Color.TRANSPARENT, 8)
			st.content_margin_left = 12
			var so := st.duplicate()
			so.bg_color = Stile.VOCE_SOPRA
			b.add_theme_stylebox_override("normal", st)
			b.add_theme_stylebox_override("hover", so)
			b.add_theme_stylebox_override("pressed", so)
			var nome := String(p.get("nome", ""))
			b.pressed.connect(func() -> void:
				_copia_aperta = false
				modifica.emit(nome, "precostruito"))
			elenco.add_child(b)
	riempi.call()
	cerca.text_changed.connect(func(x: String) -> void:
		_filtro_copia = x
		riempi.call())
	cerca.grab_focus.call_deferred()


# ---------------------------------------------------------------- aiuti

func _chiedi_dettaglio() -> void:
	if _scelto != "":
		richiesta.emit("apriMazzo", {"nome": _scelto, "origine": "utente"})
	_costruisci_destra()


func _salva_copia() -> void:
	var base := "%s (copia)" % _scelto
	var nome := base
	var k := 2
	while _indice(nome) >= 0:
		nome = "%s %d" % [base, k]
		k += 1
	var d := EditorMazzo.da_inviare(_dettaglio, nome)
	richiesta.emit("salvaMazzo", d)


func _indice(nome: String) -> int:
	for k in _mazzi.size():
		if String(_mazzi[k].get("nome", "")) == nome:
			return k
	return -1


func _voce(nome: String) -> Dictionary:
	var k := _indice(nome)
	return _mazzi[k] if k >= 0 else {}
