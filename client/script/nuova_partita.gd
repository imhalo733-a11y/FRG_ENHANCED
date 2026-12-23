## Schermata «Nuova partita» (Fase 5, Issue #21 parte 1; mockup approvato l'08/12/2026, tavola
## «Fase5NuovaPartita»). La apre il tavolo quando il ponte manda l'elenco dei mazzi («mazzi»): si sceglie
## il formato, il proprio mazzo e quello dell'IA (a caso o scelto), poi «Inizia la partita».
## Fase 6 (mockup «Nuova partita a più giocatori»): da 1 a 3 avversari, ognuno con «A caso» o «Scegli».
##
## La schermata non apre file e non conosce le regole: manda al ponte i nomi dei mazzi, e il ponte
## controlla che siano nell'elenco. Il menu vero arriva in Fase 7.
class_name NuovaPartita
extends Control

## Il giocatore ha premuto «Inizia la partita»: dati del messaggio «nuovaPartita» per il ponte.
signal scelta(dati: Dictionary)
## Fase 7: «‹ Menu» in alto a sinistra torna al menu iniziale.
signal indietro

const SFONDO := Stile.LEGNO
const PANNELLO := Stile.TAPPETINO
const RIGA_SCELTA := Stile.TAPPETINO_SOPRA
const ORO := Stile.EVIDENZIATORE
const BORDO_SPENTO := Stile.CUCITURA
const TESTO := Stile.CHIARO
const TESTO_CHIARO := Stile.CHIARO
const TESTO_SPENTO := Stile.SPENTO
const AZZURRO := Stile.ROSA
const INCHIOSTRO := Stile.MATITA
## Colori dei pallini, come nel mockup (lettere finché non arrivano le icone di mana, Fase 7)
const PALLINI := Mana.PALLINI
const NOMI_COLORI := {"W": "Bianco", "U": "Blu", "B": "Nero", "R": "Rosso", "G": "Verde", "C": "Incolore"}
const ALTEZZA_RIGA := 52.0
const ELENCO := Rect2(74, 262, 680, 560)
const FILE_IMPOSTAZIONI := "user://impostazioni.cfg"
## Fase 7: i mazzi del giocatore stanno in cima all'elenco, con questo prefisso nel nome interno (il ponte
## li riconosce da «origineTu»: «utente», e un precostruito con lo stesso nome non si confonde).
const UTENTE := "utente:"

var illustrazioni: Illustrazioni
## Nella prova della CI le scelte non si leggono né si salvano sul PC.
var ricorda := true

var _mazzi: Array = []         # voci «commander» del messaggio, dal più recente
var _semplici: Dictionary = {}
var _formato := "commander"
var _tu := ""                  # nome del mazzo scelto (quello del file)
var _avversari := 1
var _ie: Array = ["", "", ""]          # mazzo scelto per ogni posto delle IA ("" = nessuno)
var _ie_a_caso: Array = [true, true, true]
var _scelgo_per := "tu"        # «tu» o «ia»: cosa sceglie un clic nell'elenco
var _posto := 0                # con «ia»: per quale IA (0 = IA 1)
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
	_mazzi = []
	for u in dati.get("utente", []):
		var v: Dictionary = (u as Dictionary).duplicate()
		v["nome"] = UTENTE + String(u.get("nome", ""))
		v["titolo"] = String(u.get("nome", ""))
		v["set"] = "Tuo mazzo"
		v["tuo"] = true
		_mazzi.append(v)
	_mazzi.append_array(dati.get("commander", []))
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
	if _scelgo_per == "ia" and nome.begins_with(UTENTE):
		# Il ponte accetta i tuoi mazzi solo per te: le IA giocano i precostruiti
		_avviso = "I tuoi mazzi li giochi tu: per le IA scegli un precostruito."
		_costruisci()
		return
	if _scelgo_per == "ia":
		_ie[_posto] = nome
	else:
		_tu = nome
	_aggiorna_elenco()
	_costruisci_destra()


func avversario_a_caso(a_caso: bool, posto := 0) -> void:
	_ie_a_caso[posto] = a_caso
	_posto = posto
	_scelgo_per = "tu" if a_caso else "ia"
	_costruisci()


func scegli_per(chi: String, posto := 0) -> void:
	_scelgo_per = chi
	_posto = posto
	_costruisci()


## Quanti avversari (Fase 6): da 1 a 3. Si sceglie solo per Commander.
func scegli_avversari(n: int) -> void:
	_avversari = clampi(n, 1, 3)
	if _scelgo_per == "ia" and _posto >= _avversari:
		_scelgo_per = "tu"
	_costruisci()


func avversari() -> int:
	return _avversari


func puo_iniziare() -> bool:
	if _avviata:
		return false
	if _formato == "semplici":
		return true
	if _indice(_tu) < 0:
		return false
	for k in _avversari:
		if not _ie_a_caso[k] and _indice(_ie[k]) < 0:
			return false
	return true


func inizia() -> void:
	if not puo_iniziare():
		return
	_avviata = true
	_avviso = ""
	var dati := {"formato": _formato, "tu": "", "ia": ""}
	if _formato == "commander":
		dati["tu"] = _tu.trim_prefix(UTENTE)
		if _tu.begins_with(UTENTE):
			dati["origineTu"] = "utente"
		dati["ia"] = mazzo_scelto("ia", 0)
		if _avversari > 1:
			var ie: Array = []
			for k in _avversari:
				ie.append(mazzo_scelto("ia", k))
			dati["avversari"] = _avversari
			dati["ie"] = ie
	_salva_scelte()
	_costruisci()
	scelta.emit(dati)


## Nomi dei mazzi nell'elenco dopo ricerca e colori (per le prove).
func nomi_visibili() -> Array:
	var r: Array = []
	for i in _visibili:
		r.append(String(_mazzi[i].get("nome", "")))
	return r


func mazzo_scelto(chi: String, posto := 0) -> String:
	return _tu if chi == "tu" else ("" if _ie_a_caso[posto] else String(_ie[posto]))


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
	# Fase 8: il legno del tavolo di casa, come sotto la partita
	var legno := Casa.legno()
	legno.size = size
	add_child(legno)

	var titolo := _testo("Nuova partita", 40, TESTO, true)
	titolo.position = Vector2(56, 34)
	add_child(titolo)
	var sotto := _testo("Scegli il formato e il mazzo, poi si apre il tavolo. I tuoi mazzi sono in cima all'elenco.", 14, TESTO_CHIARO)
	sotto.position = Vector2(56, 88)
	add_child(sotto)
	if not _avviata:
		# Fase 7: ritorno al menu iniziale, sopra il titolo
		var torna := _pillola("‹ Menu", false, 12)
		torna.position = Vector2(56, 6)
		torna.name = "torna_al_menu"
		torna.pressed.connect(func() -> void: indietro.emit())
		add_child(torna)
		torna.size = Vector2(80, 26)  # dopo add_child: prima il pulsante si misura con un altro carattere e resta alto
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
	# Fase 6: quanti avversari (solo Commander), a destra dei formati
	if _formato == "commander":
		for n in [3, 2, 1]:
			var b := _pillola(str(n), _avversari == n, 18)
			b.size = Vector2(44, 40)
			var st := b.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
			st.content_margin_left = 0
			st.content_margin_right = 0
			b.add_theme_stylebox_override("normal", st)
			x -= b.size.x
			b.position = Vector2(x, 62)
			x -= 6.0
			var quanti: int = n
			b.pressed.connect(func() -> void: scegli_avversari(quanti))
			_tab["avversari_%d" % n] = b
			add_child(b)
		var la := _testo("Avversari", 13, TESTO_CHIARO, true)
		var largo_la := la.get_minimum_size().x
		x -= largo_la + 4.0
		la.position = Vector2(x, 72)
		add_child(la)
		x -= 18.0
	for voce in [["semplici", "Mazzi semplici (prova)"], ["commander", "Commander"]]:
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
		guida = "Stai scegliendo il mazzo dell'avversario: tocca un mazzo nell'elenco." if _avversari == 1 else \
				"Stai scegliendo il mazzo di IA %d: tocca un mazzo nell'elenco." % (_posto + 1)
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
	# L'a capo va deciso prima della misura, altrimenti la scritta resta lunga una riga e copre la colonna
	# di destra (prova del 09/12/2026)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(640, 0)
	d.position = Vector2(80, 214)
	d.size = Vector2(640, 90)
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
	var sua := false
	var di_chi := ""
	for k in _avversari:
		if not _ie_a_caso[k] and nome == _ie[k]:
			sua = true
			di_chi = "IA" if _avversari == 1 else "IA %d" % (k + 1)
	var r := Button.new()
	r.focus_mode = Control.FOCUS_NONE
	r.size = Vector2(ELENCO.size.x - 14, ALTEZZA_RIGA - 4)
	r.custom_minimum_size = r.size
	var stile := _stile(RIGA_SCELTA if (mia or sua) else Color.TRANSPARENT, ORO if mia else (AZZURRO if sua else Color.TRANSPARENT), 8)
	stile.set_border_width_all(2 if (mia or sua) else 0)
	r.add_theme_stylebox_override("normal", stile)
	var sopra := _stile(Stile.RIGA_SCELTA_SOPRA, stile.border_color, 8)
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
	if m.get("tuo", false):
		dettagli = "Tuo mazzo · %d carte%s" % [int(m.get("carte", 0)), "" if String(m.get("problema", "")) == "" else " · non pronto"]
	if mia or sua:
		dettagli += " · comandante " + ", ".join(PackedStringArray(m.get("comandanti", [])))
	var s := _testo(dettagli, 12, TESTO_SPENTO)
	s.position = Vector2(68, 25)
	s.size = Vector2(450, 18)
	s.clip_text = true
	s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	r.add_child(s)
	if sua:
		var ia := _pillola(di_chi, true, 10)
		ia.add_theme_stylebox_override("normal", _stile(AZZURRO, AZZURRO, 9))
		ia.size = Vector2(30 if _avversari == 1 else 40, 18)
		ia.position = Vector2(r.size.x - ia.size.x - 22.0 * String(m.get("colori", "")).length() - 14, 15)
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
	if not m.is_empty() and String(m.get("comandante", {}).get("Scryfall", "")) == percorso.replace("version=normal", "version=art_crop"):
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
	if _formato != "commander" or _avversari == 1:
		var lab := _testo("Il tuo mazzo", 13, TESTO_CHIARO, true)
		lab.position = Vector2(x, 140)
		_destra.add_child(lab)
	var y_avversario := 170.0 + CartaVista.DETTAGLIO.y + 15.0  # sotto la carta del comandante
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
	elif _avversari > 1:
		_costruisci_posti()
	else:
		var m := _voce(_tu)
		if m.is_empty():
			var vuoto := _testo("Tocca un mazzo nell'elenco a sinistra.", 15, TESTO_SPENTO)
			vuoto.position = Vector2(x, 170)
			_destra.add_child(vuoto)
		else:
			var carta := CartaVista.dettaglio(m.get("comandante", {}), false)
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
			if m.get("tuo", false):
				righe.append("Tuo mazzo" + ("" if String(m.get("problema", "")) == "" else ": " + String(m.get("problema", "")).get_slice("\n", 0)))
			else:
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
			var b := _pillola(String(voce[1]), _ie_a_caso[0] == voce[0], 14)
			b.position = Vector2(bx, y_avversario + 26)
			var a_caso: bool = voce[0]
			b.pressed.connect(func() -> void: avversario_a_caso(a_caso))
			_tab["ia_a_caso" if a_caso else "ia_scelto"] = b
			_destra.add_child(b)
			bx += b.size.x + 8.0
		var spiega := "A caso: un altro mazzo precostruito, rivelato a inizio partita."
		if not _ie_a_caso[0]:
			var mi := _voce(String(_ie[0]))
			spiega = "Tocca il mazzo dell'avversario nell'elenco a sinistra." if mi.is_empty() else \
					"Avversario: %s (%s) · comandante %s" % [mi.get("titolo", ""), mi.get("set", ""), ", ".join(PackedStringArray(mi.get("comandanti", [])))]
		var sp := _testo(spiega, 12, TESTO_SPENTO if _ie_a_caso[0] else TESTO)
		sp.position = Vector2(x, y_avversario + 76)
		sp.size = Vector2(572, 40)
		sp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_destra.add_child(sp)
		if not _ie_a_caso[0] and _scelgo_per == "tu":
			var scegli := _pillola("Scegli nell'elenco", false, 13)
			scegli.position = Vector2(x, y_avversario + 118)
			scegli.pressed.connect(func() -> void: scegli_per("ia"))
			_destra.add_child(scegli)

	if _avviso != "":
		var av := _testo(_avviso, 13, Stile.ROSSO_AVVISO)
		av.position = Vector2(812, 760)
		av.size = Vector2(572, 20)
		av.clip_text = true
		_destra.add_child(av)
	var regole := "Vita iniziale 40 · regole Commander di Forge" if _formato == "commander" else "Vita iniziale 20 · regole normali"
	if _formato == "commander" and _avversari > 1:
		regole = "Vita iniziale 40 · si perde a 21 danni dallo stesso comandante\nChi comincia lo decide Forge. Una partita a %d può durare più di un'ora." % (_avversari + 1)
	var nota := _testo(regole, 12, TESTO_SPENTO)
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # prima della misura, come per le altre scritte
	nota.position = Vector2(812, 822 if _avversari == 1 or _formato != "commander" else 796)
	nota.size = Vector2(1384 - 250 - 16 - 812, 52)
	_destra.add_child(nota)
	_inizia = Button.new()
	_inizia.text = "Inizia la partita"
	_inizia.focus_mode = Control.FOCUS_NONE
	_inizia.add_theme_font_size_override("font_size", 21)
	_inizia.add_theme_color_override("font_color", INCHIOSTRO)
	_inizia.add_theme_color_override("font_hover_color", INCHIOSTRO)
	_inizia.add_theme_color_override("font_disabled_color", Stile.TESTO_DISATTIVO)
	_inizia.add_theme_stylebox_override("normal", _stile(ORO, ORO, 28))
	_inizia.add_theme_stylebox_override("hover", _stile(ORO.lightened(0.12), ORO, 28))
	_inizia.add_theme_stylebox_override("pressed", _stile(ORO.darkened(0.1), ORO, 28))
	_inizia.add_theme_stylebox_override("disabled", _stile(Stile.PULSANTE_DISATTIVO, Stile.PULSANTE_DISATTIVO, 28))
	_inizia.size = Vector2(250, 56)
	_inizia.position = Vector2(1384 - 250, 804)
	_inizia.disabled = not puo_iniziare()
	_inizia.pressed.connect(inizia)
	_destra.add_child(_inizia)


## Fase 6, da 2 avversari in su: i posti al tavolo nell'ordine dei turni, tu e poi le IA,
## ognuna con «A caso» o «Scegli» (l'elenco a sinistra sceglie per il posto in azzurro).
func _costruisci_posti() -> void:
	var x := 812.0
	var lab := _testo("Al tavolo, nell'ordine dei turni", 13, TESTO_CHIARO, true)
	lab.position = Vector2(x, 140)
	_destra.add_child(lab)
	for k in _avversari + 1:
		var io := k == 0
		var posto := k - 1
		var scelgo := (io and _scelgo_per == "tu") or (not io and _scelgo_per == "ia" and _posto == posto)
		var riquadro := Panel.new()
		var bordo := ORO if io else (AZZURRO if scelgo else Stile.BORDO_RIQUADRO)
		var st := _stile(PANNELLO, bordo, 12)
		st.set_border_width_all(2 if (io or scelgo) else 1)
		riquadro.add_theme_stylebox_override("panel", st)
		riquadro.position = Vector2(x, 170 + k * 86)
		riquadro.size = Vector2(572, 74)
		_destra.add_child(riquadro)
		var ritratto := Panel.new()
		var sr := _stile(Stile.RITRATTO_TUO if io else Stile.RITRATTO_AVVERSARIO, ORO if io else TESTO_CHIARO, 24)
		sr.set_border_width_all(3)
		ritratto.add_theme_stylebox_override("panel", sr)
		ritratto.position = Vector2(14, 13)
		ritratto.size = Vector2(48, 48)
		riquadro.add_child(ritratto)
		var sigla := _testo("TU" if io else "I%d" % (posto + 1), 16, TESTO, true)
		sigla.size = ritratto.size
		sigla.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sigla.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ritratto.add_child(sigla)
		var nome := _testo("Tu" if io else "IA %d" % (posto + 1), 15, TESTO, true)
		nome.position = Vector2(76, 12)
		riquadro.add_child(nome)
		var mazzo := _tu if io else mazzo_scelto("ia", posto)
		var m := _voce(mazzo)
		var descrizione := "Mazzo a caso, diverso dagli altri"
		var colore := TESTO_CHIARO
		if not m.is_empty():
			descrizione = "%s · comandante %s" % [m.get("titolo", ""), ", ".join(PackedStringArray(m.get("comandanti", [])))]
		elif io or not _ie_a_caso[posto]:
			descrizione = "Tocca un mazzo nell'elenco a sinistra"
			colore = AZZURRO
		var d := _testo(descrizione, 13, colore)
		# Prima clip_text, poi la misura: altrimenti l'etichetta resta larga quanto il testo
		d.clip_text = true
		d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		d.position = Vector2(76, 38)
		d.size = Vector2(572 - 76 - (110 if io else 190), 20)
		riquadro.add_child(d)
		if io:
			if _scelgo_per == "tu":
				var dove := _testo("dall'elenco a sinistra", 12, TESTO_SPENTO)
				dove.position = Vector2(572 - 14 - dove.get_minimum_size().x, 28)
				riquadro.add_child(dove)
			else:
				var cambia := _pillola("Cambia", false, 13)
				cambia.size.y = 32
				cambia.position = Vector2(572 - 14 - cambia.size.x, 21)
				cambia.pressed.connect(func() -> void: scegli_per("tu"))
				riquadro.add_child(cambia)
			continue
		var bx := 572.0 - 14.0
		for voce in [[false, "Scegli"], [true, "A caso"]]:
			var a_caso: bool = voce[0]
			var b := _pillola(String(voce[1]), _ie_a_caso[posto] == a_caso, 13)
			b.size.y = 32
			bx -= b.size.x
			b.position = Vector2(bx, 21)
			bx -= 8.0
			var quale: int = posto
			b.pressed.connect(func() -> void: avversario_a_caso(a_caso, quale))
			_tab["ia%d_%s" % [posto + 1, "a_caso" if a_caso else "scelto"]] = b
			riquadro.add_child(b)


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
	return Mana.PALLINO_MULTI if c.length() > 1 else PALLINI["C"]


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
	sopra.bg_color = ORO.lightened(0.1) if acceso else Stile.PULSANTE_SOPRA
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
		l.add_theme_font_override("font", Stile.CARATTERE_FORTE)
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
	_avversari = clampi(int(cfg.get_value("nuova_partita", "avversari", 1)), 1, 3)
	for k in 3:
		var ia := String(cfg.get_value("nuova_partita", "ia" if k == 0 else "ia%d" % (k + 1), ""))
		_ie_a_caso[k] = _indice(ia) < 0
		_ie[k] = ia if not _ie_a_caso[k] else ""


func _salva_scelte() -> void:
	if not ricorda:
		return
	var cfg := ConfigFile.new()
	cfg.load(FILE_IMPOSTAZIONI)
	cfg.set_value("nuova_partita", "formato", _formato)
	cfg.set_value("nuova_partita", "tu", _tu)
	cfg.set_value("nuova_partita", "avversari", _avversari)
	for k in 3:
		cfg.set_value("nuova_partita", "ia" if k == 0 else "ia%d" % (k + 1), mazzo_scelto("ia", k))
	cfg.save(FILE_IMPOSTAZIONI)
