## Schermata «Nuova partita» (Fase 5, Issue #21 parte 1; mockup approvato l'08/12/2026, tavola
## «Fase5NuovaPartita»). La apre il tavolo quando il ponte manda l'elenco dei mazzi («mazzi»): si sceglie
## il formato, il proprio mazzo e quello dell'IA (a caso o scelto), poi «Inizia la partita».
##
## La schermata non apre file e non conosce le regole: manda al ponte i nomi dei mazzi, e il ponte
## controlla che siano nell'elenco. Il menu vero arriva in Fase 7.
class_name NuovaPartita
extends Control

## Il giocatore ha premuto «Inizia la partita»: dati del messaggio «nuovaPartita» per il ponte.
signal scelta(dati: Dictionary)

const SFONDO := Color("#16251c")
const PANNELLO := Color("#0f1a14")
const RIGA_SCELTA := Color("#22392c")
const ORO := Color("#f2b84b")
const BORDO_SPENTO := Color("#5f6b8a")
const TESTO := Color("#eef0f6")
const TESTO_CHIARO := Color("#c9cfdd")
const TESTO_SPENTO := Color("#8a93ad")
const AZZURRO := Color("#7fb0d9")
const INCHIOSTRO := Color("#1b1b1f")
## Colori dei pallini, come nel mockup (lettere finché non arrivano le icone di mana, Fase 7)
const PALLINI := {
	"W": Color("#f3efe2"), "U": Color("#7fb0d9"), "B": Color("#8a8290"),
	"R": Color("#e0735d"), "G": Color("#6fae6f"), "C": Color("#b9b4aa"),
}
const NOMI_COLORI := {"W": "Bianco", "U": "Blu", "B": "Nero", "R": "Rosso", "G": "Verde", "C": "Incolore"}
const ALTEZZA_RIGA := 52.0
const ELENCO := Rect2(74, 262, 680, 560)
const FILE_IMPOSTAZIONI := "user://impostazioni.cfg"

var illustrazioni: Illustrazioni
## Nella prova della CI le scelte non si leggono né si salvano sul PC.
var ricorda := true

var _mazzi: Array = []         # voci «commander» del messaggio, dal più recente
var _semplici: Dictionary = {}
var _formato := "commander"
var _tu := ""                  # nome del mazzo scelto (quello del file)
var _ia := ""                  # "" = a caso
var _ia_a_caso := true
var _scelgo_per := "tu"        # «tu» o «ia»: cosa sceglie un clic nell'elenco
var _filtro := ""
var _colori_filtro := {}
var _visibili: Array = []      # indici di _mazzi dopo ricerca e colori
var _avviata := false
var _avviso := ""

var _scorri: ScrollContainer
var _righe: Control
var _cerca: LineEdit
var _corpo: Control
var _destra: Control
var _pallini_filtro := {}
var _tab := {}
var _inizia: Button
var _attese := {}              # percorso illustrazione → righe che la aspettano


func _ready() -> void:
	# Misure fisse come il tavolo (1440×900, la finestra si adatta da sola): copre tutto, pulsanti compresi
	position = Vector2.ZERO
	size = Vector2(1440, 900)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if illustrazioni != null:
		illustrazioni.pronta.connect(_illustrazione_pronta)


## Dati del messaggio «mazzi» del ponte.
func carica(dati: Dictionary) -> void:
	_mazzi = dati.get("commander", [])
	_semplici = dati.get("semplici", {})
	if _mazzi.is_empty():
		_formato = "semplici"
	_leggi_scelte()
	if _tu == "" and not _mazzi.is_empty():
		_tu = String(_mazzi[0].get("nome", ""))
	_costruisci()


func avviata() -> bool:
	return _avviata


## Un avviso del ponte (per esempio una scelta rifiutata): la schermata torna scegliibile.
func avvisa(testo: String) -> void:
	_avviso = testo
	_avviata = false
	_costruisci()


# ---------------------------------------------------------------- comandi (anche per il pilota della prova)

func scegli_formato(f: String) -> void:
	if f == "commander" and _mazzi.is_empty():
		return
	_formato = f
	_costruisci()


func cerca(testo: String) -> void:
	_filtro = testo
	if _cerca != null and _cerca.text != testo:
		_cerca.text = testo
	_aggiorna_elenco()


func scambia_colore(c: String) -> void:
	if _colori_filtro.has(c):
		_colori_filtro.erase(c)
	else:
		_colori_filtro[c] = true
	_aggiorna_pallini_filtro()
	_aggiorna_elenco()


func scegli_mazzo(nome: String) -> void:
	if _indice(nome) < 0:
		return
	if _scelgo_per == "ia":
		_ia = nome
	else:
		_tu = nome
	_aggiorna_elenco()
	_costruisci_destra()


func avversario_a_caso(a_caso: bool) -> void:
	_ia_a_caso = a_caso
	_scelgo_per = "tu" if a_caso else "ia"
	_costruisci()


func scegli_per(chi: String) -> void:
	_scelgo_per = chi
	_costruisci()


func puo_iniziare() -> bool:
	if _avviata:
		return false
	if _formato == "semplici":
		return true
	return _indice(_tu) >= 0 and (_ia_a_caso or _indice(_ia) >= 0)


func inizia() -> void:
	if not puo_iniziare():
		return
	_avviata = true
	_avviso = ""
	var dati := {"formato": _formato, "tu": "", "ia": ""}
	if _formato == "commander":
		dati["tu"] = _tu
		dati["ia"] = "" if _ia_a_caso else _ia
	_salva_scelte()
	_costruisci()
	scelta.emit(dati)


## Nomi dei mazzi nell'elenco dopo ricerca e colori (per le prove).
func nomi_visibili() -> Array:
	var r: Array = []
	for i in _visibili:
		r.append(String(_mazzi[i].get("nome", "")))
	return r


func mazzo_scelto(chi: String) -> String:
	return _tu if chi == "tu" else ("" if _ia_a_caso else _ia)


# ---------------------------------------------------------------- disegno

func _costruisci() -> void:
	for f in get_children():
		remove_child(f)
		f.queue_free()
	_pallini_filtro.clear()
	_tab.clear()
	_attese.clear()
	_cerca = null
	var fondo := ColorRect.new()
	fondo.color = SFONDO
	fondo.size = size
	add_child(fondo)

	var titolo := _testo("Nuova partita", 40, TESTO, true)
	titolo.position = Vector2(56, 30)
	add_child(titolo)
	var sotto := _testo("Scegli il formato e il mazzo, poi si apre il tavolo. Il menu vero arriva in Fase 7.", 14, TESTO_CHIARO)
	sotto.position = Vector2(56, 88)
	add_child(sotto)
	if _avviata:
		var attesa := _testo("Preparo la partita…", 26, TESTO, true)
		attesa.position = Vector2(56, 400)
		attesa.size = Vector2(1328, 40)
		attesa.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(attesa)
		var nota := _testo("Forge mescola i mazzi e pesca la mano iniziale: qualche secondo.", 14, TESTO_SPENTO)
		nota.position = Vector2(56, 450)
		nota.size = Vector2(1328, 24)
		nota.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(nota)
		return

	var x := 1384.0
	for voce in [["semplici", "Mazzi semplici (prova)"], ["commander", "Commander · 1 contro 1"]]:
		var b := _pillola(String(voce[1]), _formato == voce[0], 14)
		x -= b.size.x
		b.position = Vector2(x, 62)
		x -= 8.0
		var f: String = voce[0]
		b.disabled = f == "commander" and _mazzi.is_empty()
		b.pressed.connect(func() -> void: scegli_formato(f))
		_tab[f] = b
		add_child(b)

	var pannello := Panel.new()
	pannello.add_theme_stylebox_override("panel", _stile(PANNELLO, Color.TRANSPARENT, 14))
	pannello.position = Vector2(56, 140)
	pannello.size = Vector2(716, 720)
	add_child(pannello)
	_corpo = Control.new()
	add_child(_corpo)
	_destra = Control.new()
	add_child(_destra)
	if _formato == "commander":
		_costruisci_elenco()
	else:
		_costruisci_semplici()
	_costruisci_destra()


func _costruisci_elenco() -> void:
	_cerca = LineEdit.new()
	_cerca.placeholder_text = "Cerca per nome, comandante o set…"
	_cerca.position = Vector2(74, 158)
	_cerca.size = Vector2(520, 40)
	_cerca.add_theme_font_size_override("font_size", 14)
	_cerca.text = _filtro
	_cerca.clear_button_enabled = true
	_cerca.text_changed.connect(func(t: String) -> void:
		_filtro = t
		_aggiorna_elenco())
	_corpo.add_child(_cerca)
	var x := 608.0
	for c in ["W", "U", "B", "R", "G"]:
		var b := Button.new()
		b.text = c
		b.position = Vector2(x, 166)
		b.size = Vector2(24, 24)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = "Solo i mazzi con il " + String(NOMI_COLORI[c]).to_lower()
		b.add_theme_font_size_override("font_size", 11)
		var colore: String = c
		b.pressed.connect(func() -> void: scambia_colore(colore))
		_pallini_filtro[c] = b
		_corpo.add_child(b)
		x += 29.0
	_aggiorna_pallini_filtro()
	var guida := "I mazzi Commander precostruiti inclusi in Forge, dal più recente. I colori sono lettere finché non arrivano le icone di mana (Fase 7)."
	if _scelgo_per == "ia":
		guida = "Stai scegliendo il mazzo dell'avversario: tocca un mazzo nell'elenco."
	var g := _testo(guida, 12, AZZURRO if _scelgo_per == "ia" else TESTO_SPENTO)
	g.position = Vector2(74, 208)
	g.size = Vector2(680, 40)
	g.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_corpo.add_child(g)

	_scorri = ScrollContainer.new()
	_scorri.position = ELENCO.position
	_scorri.size = ELENCO.size
	_scorri.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scorri.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _chiedi_illustrazioni())
	_corpo.add_child(_scorri)
	_righe = Control.new()
	_scorri.add_child(_righe)
	_aggiorna_elenco()
	# La voce scelta si vede anche se è in fondo all'elenco
	var i := _visibili.find(_indice(_tu))
	if i >= 0:
		_scorri.set_deferred("scroll_vertical", int(max(0.0, i * ALTEZZA_RIGA - ELENCO.size.y / 2.0)))


func _costruisci_semplici() -> void:
	var t := _testo("Mazzi semplici", 24, TESTO, true)
	t.position = Vector2(80, 170)
	_corpo.add_child(t)
	var d := _testo("Partita di prova della Fase 4: %s contro %s. Solo terre e creature senza abilità, 20 punti vita. Serve a provare il tavolo in pochi minuti." % [
			_semplici.get("tu", "Rosso semplice"), _semplici.get("ia", "Bianco semplice")], 15, TESTO_CHIARO)
	d.position = Vector2(80, 214)
	d.size = Vector2(640, 90)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_corpo.add_child(d)


func _aggiorna_elenco() -> void:
	if _righe == null or not is_instance_valid(_righe):
		return
	_visibili.clear()
	var cerca := _filtro.strip_edges().to_lower()
	for i in _mazzi.size():
		var m: Dictionary = _mazzi[i]
		var ok := true
		for c in _colori_filtro:
			ok = ok and String(m.get("colori", "")).contains(c)
		if ok and cerca != "":
			var dove := "%s %s %s %s" % [m.get("titolo", ""), m.get("set", ""), m.get("nomeSet", ""), " ".join(PackedStringArray(m.get("comandanti", [])))]
			ok = dove.to_lower().contains(cerca)
		if ok:
			_visibili.append(i)
	for f in _righe.get_children():
		_righe.remove_child(f)
		f.queue_free()
	_attese.clear()
	var y := 0.0
	for i in _visibili:
		var r := _riga(i)
		r.position = Vector2(0, y)
		_righe.add_child(r)
		y += ALTEZZA_RIGA
	if _visibili.is_empty():
		var vuoto := _testo("Nessun mazzo con questi filtri.", 14, TESTO_SPENTO)
		vuoto.position = Vector2(12, 12)
		_righe.add_child(vuoto)
		y = 48.0
	_righe.custom_minimum_size = Vector2(ELENCO.size.x - 14, y)
	_chiedi_illustrazioni.call_deferred()


func _riga(i: int) -> Control:
	var m: Dictionary = _mazzi[i]
	var nome := String(m.get("nome", ""))
	var mia := nome == _tu
	var sua := not _ia_a_caso and nome == _ia
	var r := Button.new()
	r.focus_mode = Control.FOCUS_NONE
	r.size = Vector2(ELENCO.size.x - 14, ALTEZZA_RIGA - 4)
	r.custom_minimum_size = r.size
	var stile := _stile(RIGA_SCELTA if (mia or sua) else Color.TRANSPARENT, ORO if mia else (AZZURRO if sua else Color.TRANSPARENT), 8)
	stile.set_border_width_all(2 if (mia or sua) else 0)
	r.add_theme_stylebox_override("normal", stile)
	var sopra := _stile(Color("#1c2f24"), stile.border_color, 8)
	sopra.set_border_width_all(stile.border_width_left)
	r.add_theme_stylebox_override("hover", sopra)
	r.add_theme_stylebox_override("pressed", sopra)
	r.tooltip_text = "Comandante: " + ", ".join(PackedStringArray(m.get("comandanti", [])))
	r.pressed.connect(func() -> void: scegli_mazzo(nome))
	# Miniatura: l'illustrazione del comandante, quando la riga si vede
	var mini := Panel.new()
	mini.add_theme_stylebox_override("panel", _stile(_colore_mazzo(m).darkened(0.35), Color.TRANSPARENT, 4))
	mini.position = Vector2(12, 8)
	mini.size = Vector2(44, 32)
	mini.clip_contents = true
	mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini.set_meta("percorso", String(m.get("comandante", {}).get("Scryfall", "")))
	r.add_child(mini)
	var t := _testo(String(m.get("titolo", nome)), 14, TESTO, true)
	t.position = Vector2(68, 5)
	t.size = Vector2(440, 20)
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	r.add_child(t)
	var dettagli := "%s · %d" % [m.get("set", ""), int(m.get("anno", 0))]
	if mia or sua:
		dettagli += " · comandante " + ", ".join(PackedStringArray(m.get("comandanti", [])))
	var s := _testo(dettagli, 12, TESTO_SPENTO)
	s.position = Vector2(68, 25)
	s.size = Vector2(450, 18)
	s.clip_text = true
	s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	r.add_child(s)
	if sua:
		var ia := _pillola("IA", true, 10)
		ia.add_theme_stylebox_override("normal", _stile(AZZURRO, AZZURRO, 9))
		ia.size = Vector2(30, 18)
		ia.position = Vector2(r.size.x - 30 - 22.0 * String(m.get("colori", "")).length() - 14, 15)
		ia.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(ia)
	_pallini(r, String(m.get("colori", "")), Vector2(r.size.x - 12, 16), 16)
	return r


## Chiede a Scryfall (una alla volta, con la cache sul PC) solo le illustrazioni delle righe visibili.
func _chiedi_illustrazioni() -> void:
	if _righe == null or not is_instance_valid(_righe) or illustrazioni == null:
		return
	var alto := _scorri.scroll_vertical
	for r in _righe.get_children():
		if not r is Button or r.position.y + ALTEZZA_RIGA < alto or r.position.y > alto + ELENCO.size.y:
			continue
		var mini: Panel = r.get_child(0)
		if mini.get_child_count() > 0:
			continue
		var percorso := String(mini.get_meta("percorso", ""))
		var t := illustrazioni.trama(percorso)
		if t != null:
			_metti_arte(mini, t)
		elif percorso != "":
			if not _attese.has(percorso):
				_attese[percorso] = []
			_attese[percorso].append(mini)


func _illustrazione_pronta(percorso: String) -> void:
	for mini in _attese.get(percorso, []):
		if is_instance_valid(mini) and mini.get_child_count() == 0:
			_metti_arte(mini, illustrazioni.trama(percorso))
	_attese.erase(percorso)
	var m := _voce(_tu)
	if not m.is_empty() and String(m.get("comandante", {}).get("Scryfall", "")) == percorso:
		_costruisci_destra()


func _metti_arte(mini: Control, t: Texture2D) -> void:
	if t == null:
		return
	var arte := TextureRect.new()
	arte.texture = t
	arte.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arte.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	arte.size = mini.size
	arte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini.add_child(arte)


func _costruisci_destra() -> void:
	if _destra == null or not is_instance_valid(_destra):
		return
	for f in _destra.get_children():
		_destra.remove_child(f)
		f.queue_free()
	var x := 812.0
	var lab := _testo("Il tuo mazzo", 13, TESTO_CHIARO, true)
	lab.position = Vector2(x, 140)
	_destra.add_child(lab)
	var y_avversario := 560.0
	if _formato == "semplici":
		var t := _testo(String(_semplici.get("tu", "Rosso semplice")), 24, TESTO, true)
		t.position = Vector2(x, 166)
		_destra.add_child(t)
		var d := _testo("40 carte · Rosso\nMountain, Raging Goblin, Gray Ogre", 14, TESTO_CHIARO)
		d.position = Vector2(x, 202)
		_destra.add_child(d)
		y_avversario = 290.0
		var la := _testo("L'avversario (IA)", 13, TESTO_CHIARO, true)
		la.position = Vector2(x, y_avversario)
		_destra.add_child(la)
		var ta := _testo(String(_semplici.get("ia", "Bianco semplice")) + "\n40 carte · Bianco", 14, TESTO_CHIARO)
		ta.position = Vector2(x, y_avversario + 26)
		_destra.add_child(ta)
	else:
		var m := _voce(_tu)
		if m.is_empty():
			var vuoto := _testo("Tocca un mazzo nell'elenco a sinistra.", 15, TESTO_SPENTO)
			vuoto.position = Vector2(x, 170)
			_destra.add_child(vuoto)
		else:
			var carta := CartaVista.dettaglio(m.get("comandante", {}))
			carta.position = Vector2(x, 170)
			_destra.add_child(carta)
			var tx := x + CartaVista.DETTAGLIO.x + 18.0
			var t := _testo(String(m.get("titolo", "")), 24, TESTO, true)
			t.position = Vector2(tx, 166)
			t.size = Vector2(1384 - tx, 64)
			t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_destra.add_child(t)
			var righe: Array = []
			var nome_set := String(m.get("nomeSet", ""))
			righe.append("%s, %d" % [nome_set if nome_set != "" else String(m.get("set", "")), int(m.get("anno", 0))])
			righe.append("%d carte · %s" % [int(m.get("carte", 0)), _nomi_colori(String(m.get("colori", "")))])
			var comandanti: Array = m.get("comandanti", [])
			righe.append(("Comandanti: " if comandanti.size() > 1 else "Comandante: ") + ", ".join(PackedStringArray(comandanti)))
			var d := _testo("\n".join(PackedStringArray(righe)), 14, TESTO_CHIARO)
			d.position = Vector2(tx, 236)
			d.size = Vector2(1384 - tx, 120)
			d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_destra.add_child(d)
			_pallini(_destra, String(m.get("colori", "")), Vector2(tx + 22.0 * String(m.get("colori", "")).length(), 372), 20)
			if _scelgo_per == "ia":
				var cambia := _pillola("Cambia il tuo mazzo", false, 13)
				cambia.position = Vector2(tx, 410)
				cambia.pressed.connect(func() -> void: scegli_per("tu"))
				_destra.add_child(cambia)
		var la := _testo("L'avversario (IA)", 13, TESTO_CHIARO, true)
		la.position = Vector2(x, y_avversario)
		_destra.add_child(la)
		var bx := x
		for voce in [[true, "Mazzo a caso"], [false, "Scegli il mazzo"]]:
			var b := _pillola(String(voce[1]), _ia_a_caso == voce[0], 14)
			b.position = Vector2(bx, y_avversario + 26)
			var a_caso: bool = voce[0]
			b.pressed.connect(func() -> void: avversario_a_caso(a_caso))
			_tab["ia_a_caso" if a_caso else "ia_scelto"] = b
			_destra.add_child(b)
			bx += b.size.x + 8.0
		var spiega := "A caso: un altro mazzo precostruito, rivelato a inizio partita."
		if not _ia_a_caso:
			var mi := _voce(_ia)
			spiega = "Tocca il mazzo dell'avversario nell'elenco a sinistra." if mi.is_empty() else \
					"Avversario: %s (%s) · comandante %s" % [mi.get("titolo", ""), mi.get("set", ""), ", ".join(PackedStringArray(mi.get("comandanti", [])))]
		var sp := _testo(spiega, 12, TESTO_SPENTO if _ia_a_caso else AZZURRO)
		sp.position = Vector2(x, y_avversario + 76)
		sp.size = Vector2(572, 40)
		sp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_destra.add_child(sp)
		if not _ia_a_caso and _scelgo_per == "tu":
			var scegli := _pillola("Scegli nell'elenco", false, 13)
			scegli.position = Vector2(x, y_avversario + 118)
			scegli.pressed.connect(func() -> void: scegli_per("ia"))
			_destra.add_child(scegli)

	if _avviso != "":
		var av := _testo(_avviso, 13, Color("#ff9d8a"))
		av.position = Vector2(812, 760)
		av.size = Vector2(572, 20)
		av.clip_text = true
		_destra.add_child(av)
	var regole := "Vita iniziale 40 · regole Commander di Forge" if _formato == "commander" else "Vita iniziale 20 · regole normali"
	var nota := _testo(regole, 12, TESTO_SPENTO)
	nota.position = Vector2(812, 822)
	nota.size = Vector2(1384 - 250 - 16 - 812, 20)
	_destra.add_child(nota)
	_inizia = Button.new()
	_inizia.text = "Inizia la partita"
	_inizia.focus_mode = Control.FOCUS_NONE
	_inizia.add_theme_font_size_override("font_size", 21)
	_inizia.add_theme_color_override("font_color", INCHIOSTRO)
	_inizia.add_theme_color_override("font_hover_color", INCHIOSTRO)
	_inizia.add_theme_color_override("font_disabled_color", Color("#5b5b63"))
	_inizia.add_theme_stylebox_override("normal", _stile(ORO, ORO, 28))
	_inizia.add_theme_stylebox_override("hover", _stile(ORO.lightened(0.12), ORO, 28))
	_inizia.add_theme_stylebox_override("pressed", _stile(ORO.darkened(0.1), ORO, 28))
	_inizia.add_theme_stylebox_override("disabled", _stile(Color("#3a3f4c"), Color("#3a3f4c"), 28))
	_inizia.size = Vector2(250, 56)
	_inizia.position = Vector2(1384 - 250, 804)
	_inizia.disabled = not puo_iniziare()
	_inizia.pressed.connect(inizia)
	_destra.add_child(_inizia)


func _aggiorna_pallini_filtro() -> void:
	for c in _pallini_filtro:
		var b: Button = _pallini_filtro[c]
		var acceso := _colori_filtro.has(c)
		var colore: Color = PALLINI[c]
		var stile := _stile(colore if acceso or _colori_filtro.is_empty() else colore.darkened(0.6), ORO if acceso else Color.TRANSPARENT, 12)
		stile.set_border_width_all(2 if acceso else 0)
		for nome in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(nome, stile)
		b.add_theme_color_override("font_color", INCHIOSTRO)
		b.add_theme_color_override("font_hover_color", INCHIOSTRO)
		b.add_theme_color_override("font_pressed_color", INCHIOSTRO)


# ---------------------------------------------------------------- aiuti

func _indice(nome: String) -> int:
	for i in _mazzi.size():
		if String(_mazzi[i].get("nome", "")) == nome:
			return i
	return -1


func _voce(nome: String) -> Dictionary:
	var i := _indice(nome)
	return _mazzi[i] if i >= 0 else {}


func _colore_mazzo(m: Dictionary) -> Color:
	var c := String(m.get("colori", ""))
	if c.length() == 1 and PALLINI.has(c):
		return PALLINI[c]
	return Color("#b59a5a") if c.length() > 1 else PALLINI["C"]


func _nomi_colori(colori: String) -> String:
	var nomi: Array = []
	for c in colori:
		nomi.append(NOMI_COLORI.get(c, c))
	if nomi.size() <= 1:
		return "" if nomi.is_empty() else String(nomi[0])
	return ", ".join(PackedStringArray(nomi.slice(0, nomi.size() - 1))) + " e " + String(nomi[-1])


## Pallini dei colori allineati a destra che finiscono in «fine».
func _pallini(dove: Control, colori: String, fine: Vector2, lato: float) -> void:
	var x := fine.x
	for k in range(colori.length() - 1, -1, -1):
		var c := colori[k]
		x -= lato
		var p := Panel.new()
		p.add_theme_stylebox_override("panel", _stile(PALLINI.get(c, PALLINI["C"]), Color.TRANSPARENT, int(lato / 2.0)))
		p.position = Vector2(x, fine.y)
		p.size = Vector2(lato, lato)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := _testo(c, int(lato * 0.56), INCHIOSTRO, true)
		l.size = p.size
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		p.add_child(l)
		dove.add_child(p)
		x -= 4.0


func _pillola(t: String, acceso: bool, taglia: int) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", taglia)
	var colore_testo := INCHIOSTRO if acceso else TESTO_CHIARO
	for nome in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(nome, colore_testo)
	var stile := _stile(ORO if acceso else Color.TRANSPARENT, ORO if acceso else BORDO_SPENTO, 20)
	stile.set_border_width_all(1)
	stile.content_margin_left = 20
	stile.content_margin_right = 20
	var sopra := stile.duplicate()
	sopra.bg_color = ORO.lightened(0.1) if acceso else Color("#23332a")
	b.add_theme_stylebox_override("normal", stile)
	b.add_theme_stylebox_override("hover", sopra)
	b.add_theme_stylebox_override("pressed", sopra)
	var font := b.get_theme_font("font")
	var larghezza := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, taglia).x if font != null else t.length() * taglia * 0.6
	b.size = Vector2(larghezza + 42.0, 40)
	return b


func _testo(t: String, taglia: int, colore: Color, grassetto: bool = false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", taglia)
	l.add_theme_color_override("font_color", colore)
	if grassetto:
		# Contorno sottile dello stesso colore: il carattere predefinito non ha il grassetto
		l.add_theme_constant_override("outline_size", 1)
		l.add_theme_color_override("font_outline_color", colore)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _stile(sfondo: Color, bordo: Color, raggio: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = sfondo
	s.border_color = bordo
	s.set_corner_radius_all(raggio)
	return s


# ---------------------------------------------------------------- scelte ricordate sul PC

func _leggi_scelte() -> void:
	if not ricorda:
		return
	var cfg := ConfigFile.new()
	if cfg.load(FILE_IMPOSTAZIONI) != OK:
		return
	var f := String(cfg.get_value("nuova_partita", "formato", _formato))
	if f in ["commander", "semplici"] and not (f == "commander" and _mazzi.is_empty()):
		_formato = f
	var tu := String(cfg.get_value("nuova_partita", "tu", ""))
	if _indice(tu) >= 0:
		_tu = tu
	var ia := String(cfg.get_value("nuova_partita", "ia", ""))
	_ia_a_caso = _indice(ia) < 0
	_ia = ia if not _ia_a_caso else ""


func _salva_scelte() -> void:
	if not ricorda:
		return
	var cfg := ConfigFile.new()
	cfg.load(FILE_IMPOSTAZIONI)
	cfg.set_value("nuova_partita", "formato", _formato)
	cfg.set_value("nuova_partita", "tu", _tu)
	cfg.set_value("nuova_partita", "ia", "" if _ia_a_caso else _ia)
	cfg.save(FILE_IMPOSTAZIONI)
