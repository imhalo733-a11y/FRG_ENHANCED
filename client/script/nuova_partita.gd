## Schermata «Nuova partita» nello stile del tavolo 3D (Issue #124, mockup docs/mockup/menu.dc.html). La apre il
## tavolo quando il ponte manda l'elenco dei mazzi («mazzi»). A destra una riga uguale per ogni giocatore, nel
## colore del suo posto al tavolo; a sinistra l'elenco dei mazzi per il giocatore acceso. Commander con 1-3
## avversari, ognuno a caso o scelto, oppure i due mazzi semplici.
##
## La schermata non apre file e non conosce le regole: manda al ponte i nomi dei mazzi, e il ponte
## controlla che siano nell'elenco.
class_name NuovaPartita
extends Control

## Il giocatore ha premuto «Inizia la partita»: dati del messaggio «nuovaPartita» per il ponte.
signal scelta(dati: Dictionary)
## «‹ Menu» in alto a sinistra (o Esc) torna al menu iniziale.
signal indietro

const FILE_IMPOSTAZIONI := "user://impostazioni.cfg"
## Fase 7: i mazzi del giocatore stanno in cima all'elenco, con questo prefisso nel nome interno (il ponte
## li riconosce da «origineTu»: «utente», e un precostruito con lo stesso nome non si confonde).
const UTENTE := "utente:"
const PANNELLO := Rect2(32, 96, 440, 772)
const ELENCO := Rect2(50, 266, 412, 584)
const ALTEZZA_RIGA := 60.0
const LARGA_RIGA := 396.0
## Le righe dei giocatori
const POSTI := Rect2(508, 96, 904, 138)
const PASSO_POSTI := 150.0
## Il posto al tavolo di ogni avversario, come nella partita: uno di fronte, due ai lati, tre in giro
const LATI := {1: ["alto"], 2: ["sinistra", "destra"], 3: ["sinistra", "alto", "destra"]}
## Colore del posto e colore dentro l'anello
const COLORI_POSTI := {
	"tu": [Stile.GIOCATORE_TU, Stile.POSTO_TU],
	"sinistra": [Stile.GIOCATORE_SINISTRA, Stile.POSTO_SINISTRA],
	"alto": [Stile.GIOCATORE_ALTO, Stile.POSTO_ALTO],
	"destra": [Stile.GIOCATORE_DESTRA, Stile.POSTO_DESTRA],
}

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
var _posti: Control
var _pulsanti_filtro := {}
var _attese := {}              # percorso illustrazione → miniature dell'elenco che la aspettano
var _attese_posti := {}        # percorso illustrazione → true, se la aspetta la riga di un giocatore


func _ready() -> void:
	# Misure fisse come il tavolo (1440×900, la finestra si adatta da sola): copre tutto, pulsanti compresi
	position = Vector2.ZERO
	size = Pezzi.SCHERMO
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


func _unhandled_key_input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_ESCAPE and not _avviata:
		get_viewport().set_input_as_handled()
		indietro.emit()


# ---------------------------------------------------------------- comandi (anche per il pilota della prova)

func scegli_formato(f: String) -> void:
	if f == "commander" and _mazzi.is_empty():
		return
	_formato = f
	_avviso = ""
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
	# I tuoi mazzi li giochi solo tu: nell'elenco per le IA non ci sono
	if _indice(nome) < 0 or (_scelgo_per == "ia" and nome.begins_with(UTENTE)):
		return
	if _scelgo_per == "ia":
		_ie[_posto] = nome
	else:
		_tu = nome
	_avviso = ""
	_aggiorna_elenco()
	_costruisci_posti()


func avversario_a_caso(a_caso: bool, posto := 0) -> void:
	_ie_a_caso[posto] = a_caso
	_posto = posto
	_scelgo_per = "tu" if a_caso else "ia"
	_avviso = ""
	_costruisci()


func scegli_per(chi: String, posto := 0) -> void:
	_scelgo_per = chi
	_posto = posto
	_avviso = ""
	_costruisci()


## Quanti avversari (Fase 6): da 1 a 3. Si sceglie solo per Commander.
func scegli_avversari(n: int) -> void:
	_avversari = clampi(n, 1, 3)
	_avviso = ""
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


## Per la prova automatica: per chi si sceglie adesso («Tu», «IA 1»…), un pulsante delle righe dei giocatori dal
## suo percorso e una riga dell'elenco.
func scelgo_per() -> String:
	return "Tu" if _scelgo_per == "tu" else "IA %d" % (_posto + 1)


func pulsante(percorso: String) -> Button:
	return _posti.get_node_or_null(percorso) as Button


func riga(quale: int) -> Button:
	return _righe.get_child(quale) as Button


func mazzo_scelto(chi: String, posto := 0) -> String:
	return _tu if chi == "tu" else ("" if _ie_a_caso[posto] else String(_ie[posto]))


# ---------------------------------------------------------------- disegno

func _costruisci() -> void:
	for f in get_children():
		remove_child(f)
		f.queue_free()
	_pulsanti_filtro.clear()
	_attese.clear()
	_cerca = null
	_righe = null
	add_child(Pezzi.sfondo())
	Pezzi.testata(self, "‹ Menu", "Nuova partita", func() -> void: indietro.emit())
	_costruisci_scelte()
	if _formato == "commander":
		_costruisci_elenco()
	else:
		var p := Pezzi.riquadro(Rect2(32, 96, 440, 88), Stile.TAVOLO_FILO)
		add_child(p)
		p.add_child(Pezzi.paragrafo("Una partita veloce con mazzi già pronti, solo terre e creature.", Stile.MENU_VOCE,
				Stile.TAVOLO_TESTO, Vector2(22, 18), 396.0))
	_posti = Control.new()
	_posti.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_posti)
	_costruisci_posti()
	if _avviata:
		add_child(Pezzi.attesa("Preparo la partita…"))


## In alto a destra: il formato e, per Commander, quanti avversari.
func _costruisci_scelte() -> void:
	var x := 1412.0
	if _formato == "commander":
		var quanti := Pezzi.scelte([["1", "1"], ["2", "2"], ["3", "3"]], str(_avversari), Vector2(x, 31),
				func(n: String) -> void: scegli_avversari(int(n)))
		quanti.name = "avversari"
		add_child(quanti)
		x = quanti.position.x - 11.0
		var scritta := Pezzi.testo("Avversari", Stile.MENU_TESTO, Stile.TAVOLO_TESTO)
		add_child(scritta)
		x -= scritta.get_minimum_size().x
		scritta.position = Vector2(x, 40)
		x -= 26.0
	var formati := [["commander", "Commander"], ["semplici", "Mazzi semplici"]] if not _mazzi.is_empty() else [["semplici", "Mazzi semplici"]]
	var gruppo := Pezzi.scelte(formati, _formato, Vector2(x, 31), scegli_formato)
	gruppo.name = "formato"
	add_child(gruppo)


## Il posto acceso (per chi si sceglie il mazzo): «tu», «sinistra», «alto» o «destra».
func _lato_acceso() -> String:
	return "tu" if _scelgo_per == "tu" else String(LATI[_avversari][_posto])


func _costruisci_elenco() -> void:
	var colore: Color = COLORI_POSTI[_lato_acceso()][0]
	add_child(Pezzi.riquadro(PANNELLO, Color(colore, 0.85), 2))
	var x := ELENCO.position.x
	var titolo := "Il tuo mazzo"
	if _scelgo_per == "ia":
		titolo = "Mazzo dell'avversario" if _avversari == 1 else "Mazzo di IA %d" % (_posto + 1)
	add_child(Pezzi.riga(titolo, Stile.MENU_NOME, Stile.TAVOLO_TESTO_FORTE, Rect2(x, 113, 404, 36), Stile.TITOLO))
	_cerca = Pezzi.campo("Cerca", Rect2(x, 160, 404, 44))
	_cerca.text = _filtro
	_cerca.text_changed.connect(func(t: String) -> void:
		_filtro = t
		_aggiorna_elenco())
	add_child(_cerca)
	var fx := x + 20.0
	for c in ["W", "U", "B", "R", "G"]:
		var b := Button.new()
		b.position = Vector2(fx, 216)
		b.size = Vector2(38, 38)
		b.tooltip_text = "Solo i mazzi con il " + String(Mana.NOMI[c])
		var segno := Mana.icone(c, 28.0)
		segno.position = Vector2(5, 5)
		b.add_child(segno)
		var chiave: String = c
		b.pressed.connect(func() -> void: scambia_colore(chiave))
		_pulsanti_filtro[c] = b
		add_child(b)
		fx += 81.5
	_aggiorna_pallini_filtro()
	_scorri = Pezzi.scorrevole(ELENCO)
	_scorri.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _chiedi_illustrazioni())
	add_child(_scorri)
	_righe = Control.new()
	_scorri.add_child(_righe)
	_aggiorna_elenco()
	# La voce scelta si vede anche se è in fondo all'elenco
	var i := _visibili.find(_indice(_tu if _scelgo_per == "tu" else String(_ie[_posto])))
	if i >= 0:
		_scorri.set_deferred("scroll_vertical", int(maxf(0.0, (i + 0.5) * ALTEZZA_RIGA - ELENCO.size.y / 2.0)))


func _aggiorna_elenco() -> void:
	_visibili.clear()
	var cercato := _filtro.strip_edges().to_lower()
	for i in _mazzi.size():
		var m: Dictionary = _mazzi[i]
		var ok: bool = not (_scelgo_per == "ia" and m.get("tuo", false))
		for c in _colori_filtro:
			ok = ok and String(m.get("colori", "")).contains(c)
		if ok and cercato != "":
			var dove := "%s %s %s %s" % [m.get("titolo", ""), m.get("set", ""), m.get("nomeSet", ""), " ".join(PackedStringArray(m.get("comandanti", [])))]
			ok = dove.to_lower().contains(cercato)
		if ok:
			_visibili.append(i)
	if _righe == null or not is_instance_valid(_righe):
		return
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
		var vuoto := Pezzi.testo("Nessun mazzo trovato.", Stile.MENU_TESTO, Stile.TAVOLO_TESTO_TENUE)
		vuoto.position = Vector2(10, 12)
		_righe.add_child(vuoto)
		y = 48.0
	_righe.custom_minimum_size = Vector2(LARGA_RIGA, y)
	_chiedi_illustrazioni.call_deferred()


## Una riga dell'elenco: illustrazione del comandante, nome e colori. Chi l'ha già scelta le dà il colore del posto.
func _riga(i: int) -> Button:
	var m: Dictionary = _mazzi[i]
	var nome := String(m.get("nome", ""))
	var lato := "tu" if nome == _tu else ""
	for k in _avversari:
		if lato == "" and not _ie_a_caso[k] and nome == _ie[k]:
			lato = String(LATI[_avversari][k])
	var r := Button.new()
	r.size = Vector2(LARGA_RIGA, ALTEZZA_RIGA - 2.0)
	r.custom_minimum_size = r.size
	var normale := Pezzi.stile(Color.TRANSPARENT, Color.TRANSPARENT, Stile.RAGGIO, 0)
	if lato != "":
		var colore: Color = COLORI_POSTI[lato][0]
		normale = Pezzi.stile(Color(colore, 0.12), colore, Stile.RAGGIO, 2)
	var sopra := normale.duplicate() as StyleBoxFlat
	sopra.bg_color = Stile.PULSANTE_LUCE
	for n in ["normal", "hover", "pressed", "focus"]:
		r.add_theme_stylebox_override(n, normale if n == "normal" else sopra)
	r.pressed.connect(func() -> void: scegli_mazzo(nome))
	var mini := _miniatura(m, Rect2(10, 8, 58, 42))
	r.add_child(mini)
	var colori := Mana.icone(_simboli(m), 19.0)
	colori.position = Vector2(LARGA_RIGA - 12.0 - colori.size.x, 19.5)
	r.add_child(colori)
	var sotto := _manca(m)
	var largo := colori.position.x - 80.0 - 10.0
	r.add_child(Pezzi.riga(String(m.get("titolo", nome)), Stile.MENU_RIGA, Stile.TAVOLO_TESTO,
			Rect2(80, 7 if sotto != "" else 17, largo, 24), Stile.CARATTERE_FORTE))
	if sotto != "":
		r.add_child(Pezzi.riga(sotto, Stile.TESTO_M, Stile.MENU_AVVISO, Rect2(80, 30, largo, 20)))
	return r


## Il fondo di una miniatura; l'illustrazione arriva quando la riga si vede.
func _miniatura(m: Dictionary, r: Rect2) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", Pezzi.stile(Stile.GRIMORIO_3D, Color.TRANSPARENT, Stile.RAGGIO_CARTA, 0))
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_meta("percorso", _arte_di(m))
	return p


static func _arte_di(m: Dictionary) -> String:
	return String(m.get("comandante", {}).get("Scryfall", ""))


## Solo per i tuoi mazzi non pronti: che cosa manca, in poche parole.
static func _manca(m: Dictionary) -> String:
	if not m.get("tuo", false):
		return ""
	var carte := int(m.get("carte", 100))
	if carte < 100:
		return "manca 1 carta" if carte == 99 else "mancano %d carte" % (100 - carte)
	if carte > 100:
		return "1 carta di troppo" if carte == 101 else "%d carte di troppo" % (carte - 100)
	return "da sistemare" if String(m.get("problema", "")) != "" else ""


## I colori di un mazzo come costo di mana, per disegnarne i simboli; senza colori il rombo.
static func _simboli(m: Dictionary) -> String:
	var colori := String(m.get("colori", ""))
	return " ".join(PackedStringArray(Array(colori.split("")))) if colori != "" else "C"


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
	if _attese_posti.has(percorso):
		_costruisci_posti()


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


## Le righe dei giocatori e, sotto, «Inizia la partita».
func _costruisci_posti() -> void:
	if _posti == null or not is_instance_valid(_posti):
		return
	for f in _posti.get_children():
		_posti.remove_child(f)
		f.queue_free()
	_attese_posti.clear()
	var quanti := _avversari if _formato == "commander" else 1
	for k in quanti + 1:
		_riga_giocatore(k - 1, quanti)
	if _avviso != "":
		var a := Pezzi.paragrafo(_avviso, Stile.TESTO_L, Stile.MENU_AVVISO, Vector2(POSTI.position.x, 758), 570.0)
		a.name = "avviso"
		_posti.add_child(a)
	var inizia_ora := Pezzi.principale("Inizia la partita", Vector2(1112, 750), Vector2(300, 66), Stile.TAVOLO_PASSA, not puo_iniziare())
	inizia_ora.name = "inizia"
	inizia_ora.pressed.connect(inizia)
	_posti.add_child(inizia_ora)


## Una riga, uguale per tutti: anello del posto, illustrazione, mazzo, comandante e colori, pulsanti.
## «posto» è −1 per te, da 0 in poi per le IA.
func _riga_giocatore(posto: int, quanti: int) -> void:
	var io := posto < 0
	var commander := _formato == "commander"
	var lato: String = "tu" if io else String(LATI[quanti][posto])
	var colore: Color = COLORI_POSTI[lato][0]
	var scelgo := commander and (_scelgo_per == "tu" if io else _scelgo_per == "ia" and _posto == posto)
	var r := Rect2(POSTI.position + Vector2(0, (posto + 1) * PASSO_POSTI), POSTI.size)
	var p := Pezzi.riquadro(r, colore if scelgo else Stile.RIGA_BORDO, 2, colore if scelgo else Color.TRANSPARENT)
	p.name = "posto_tu" if io else "posto_%d" % (posto + 1)
	_posti.add_child(p)
	var sigla := "Tu" if io else ("IA" if quanti == 1 else "IA %d" % (posto + 1))
	var anello := Pezzi.anello(sigla, Vector2(63, 69), 78.0, COLORI_POSTI[lato][1], colore, scelgo)
	anello.name = "anello"
	if commander:
		anello.pressed.connect(func() -> void:
			if io:
				scegli_per("tu")
			else:
				avversario_a_caso(false, posto))
	else:
		anello.mouse_filter = Control.MOUSE_FILTER_IGNORE
		anello.focus_mode = Control.FOCUS_NONE
	p.add_child(anello)

	var m := {}
	if commander:
		m = _voce(_tu if io else mazzo_scelto("ia", posto))
	else:
		m = {"titolo": _semplici.get("tu" if io else "ia", "Rosso semplice" if io else "Bianco semplice"), "colori": "R" if io else "W"}
	var da_scegliere: bool = m.is_empty() and (io or not _ie_a_caso[posto])
	_quadro(p, m, da_scegliere)

	var destra := 880.0
	if commander and io and _scelgo_per != "tu":
		var cambia := Pezzi.pulsante("Cambia", Vector2(destra - 90.0, 47), Vector2(90, 44))
		cambia.name = "cambia"
		cambia.pressed.connect(func() -> void: scegli_per("tu"))
		p.add_child(cambia)
		destra -= 110.0
	elif commander and not io:
		var gruppo := Pezzi.scelte([["a_caso", "A caso"], ["scegli", "Scegli"]], "a_caso" if _ie_a_caso[posto] else "scegli",
				Vector2(destra, 50), func(s: String) -> void: avversario_a_caso(s == "a_caso", posto), 105.0)
		gruppo.name = "scelte"
		p.add_child(gruppo)
		destra -= 230.0
	const X := 284.0
	if m.is_empty():
		p.add_child(Pezzi.riga("Scegli un mazzo" if da_scegliere else "Mazzo a caso", Stile.MENU_NOME, Stile.TAVOLO_TESTO_FORTE,
				Rect2(X, 49, destra - X, 40), Stile.TITOLO))
		return
	var comandante := ", ".join(PackedStringArray(m.get("comandanti", [])))
	var y := 24.0 if comandante != "" else 36.0
	p.add_child(Pezzi.riga(String(m.get("titolo", "")), Stile.MENU_NOME, Stile.TAVOLO_TESTO_FORTE, Rect2(X, y, destra - X, 34), Stile.TITOLO))
	y += 34.0
	if comandante != "":
		p.add_child(Pezzi.riga(comandante, Stile.TESTO_L, Stile.TAVOLO_TESTO_TENUE, Rect2(X, y, destra - X, 24)))
		y += 27.0
	var colori := Mana.icone(_simboli(m), 22.0)
	colori.position = Vector2(X, y + 2.0)
	p.add_child(colori)


## Il quadro di una riga: l'illustrazione del comandante (o i colori del mazzo), «?» se il mazzo è a caso,
## tratteggiato se è ancora da scegliere.
func _quadro(p: Panel, m: Dictionary, da_scegliere: bool) -> void:
	var r := Rect2(122, 19, 142, 100)
	if not m.is_empty():
		var percorso := _arte_di(m)
		var t: Texture2D = illustrazioni.trama(percorso) if illustrazioni != null and percorso != "" else null
		if t != null:
			p.add_child(Pezzi.arte(t, r, Stile.OTTONE_CHIARO, 2))
			return
		if percorso != "":
			_attese_posti[percorso] = true
	var q := Panel.new()
	q.position = r.position
	q.size = r.size
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(q)
	if da_scegliere:
		q.add_theme_stylebox_override("panel", Pezzi.stile(Color(Stile.NERO, 0.35), Color.TRANSPARENT, Stile.RAGGIO, 0))
		q.draw.connect(func() -> void: Pezzi.tratteggio(q, Rect2(Vector2.ZERO, r.size).grow(-1.0), Stile.RAGGIO, Stile.OTTONE_SCURO, 2.0))
	else:
		q.add_theme_stylebox_override("panel", Pezzi.stile(Stile.GRIMORIO_3D, Stile.OTTONE_CHIARO if not m.is_empty() else Stile.TAVOLO_FILO, Stile.RAGGIO, 2))
	if not m.is_empty():
		# Finché l'illustrazione non c'è (o per i mazzi semplici) si vedono i colori del mazzo
		var colori := Mana.icone(_simboli(m), 44.0, r.size.x - 24.0)
		colori.position = (r.size - colori.size) / 2.0
		q.add_child(colori)
	else:
		var ignoto := Pezzi.testo("?", Stile.MENU_IGNOTO, Stile.OTTONE_CHIARO, Stile.TITOLO_NERO)
		ignoto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ignoto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ignoto.size = r.size
		q.add_child(ignoto)


func _aggiorna_pallini_filtro() -> void:
	for c in _pulsanti_filtro:
		var b: Button = _pulsanti_filtro[c]
		var acceso := _colori_filtro.has(c)
		var st := Pezzi.stile(Stile.PULSANTE_LUCE if acceso else Color.TRANSPARENT, Stile.OTTONE_CHIARO if acceso else Color.TRANSPARENT, 19, 2)
		var sopra := st.duplicate() as StyleBoxFlat
		sopra.bg_color = Stile.PULSANTE_LUCE
		for n in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(n, st if n == "normal" else sopra)


# ---------------------------------------------------------------- aiuti

func _indice(nome: String) -> int:
	for i in _mazzi.size():
		if String(_mazzi[i].get("nome", "")) == nome:
			return i
	return -1


func _voce(nome: String) -> Dictionary:
	var i := _indice(nome)
	return _mazzi[i] if i >= 0 else {}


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
