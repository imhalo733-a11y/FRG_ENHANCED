## Editor di un mazzo Commander nello stile del tavolo 3D (Issue #124, mockup docs/mockup/menu.dc.html): a sinistra il
## catalogo, a destra il mazzo. È solo la veste grafica: la ricerca è quella dell'editor di Forge, la legalità la
## decide Forge (messaggio «verificaMazzo»), il salvataggio scrive nella cartella dei mazzi Commander di Forge.
## Qui si tengono solo nomi di carte e quantità.
class_name EditorMazzo
extends Control

signal richiesta(tipo: String, dati: Dictionary)
## Torna a «Mazzi»; «salvato» è il nome con cui il mazzo è stato salvato ("" se mai salvato).
signal indietro(salvato: String)

const CATALOGO := Rect2(28, 200, 960, 560)
const PIEDE := Rect2(32, 772, 944, 100)
const DESTRA := Rect2(1000, 96, 412, 638)
const COLONNE := 7
const CELLA := Vector2(124, 174)
const SPAZIO := Vector2(12, 12)
const PER_PAGINA := 60
const TIPI := [["", "Tutte"], ["Creature", "Creature"], ["Instant", "Istantanei"], ["Sorcery", "Stregonerie"],
	["Artifact", "Artefatti"], ["Enchantment", "Incantesimi"], ["Planeswalker", "Planeswalker"], ["Land", "Terre"]]
## Gruppi della lista del mazzo, una carta va nel primo gruppo che le corrisponde.
const GRUPPI := [["Creature", "Creature"], ["Planeswalker", "Planeswalker"], ["Istantanei", "Instant"],
	["Stregonerie", "Sorcery"], ["Artefatti", "Artifact"], ["Incantesimi", "Enchantment"], ["Battaglie", "Battle"],
	["Terre", "Land"]]
const BASE := ["Plains", "Island", "Swamp", "Mountain", "Forest", "Wastes",
	"Snow-Covered Plains", "Snow-Covered Island", "Snow-Covered Swamp", "Snow-Covered Mountain", "Snow-Covered Forest"]
const TIENI_MS := 450
## La regola della lista incollata (decisa dal responsabile il 16/12/2026), scritta dove serve: su «Incolla lista».
const AIUTO_INCOLLA := "Prima copia la lista del mazzo: una carta per riga, il comandante per primo."
## Comandi del mouse, nella finestra che si apre da «?».
const COMANDI := [["Clic", "Aggiungi"], ["Tasto destro", "Togli"], ["Tieni premuto", "Ingrandisci"], ["Maiusc e clic", "10 terre base"]]

## Gli appunti quando il gioco gira senza finestra (prove della CI): lì Godot non ha appunti veri.
static var _appunti_finti := ""

var illustrazioni: Illustrazioni

var _nome := ""
var _vecchio := ""              # nome sul disco ("" = mai salvato)
var _origine := ""
var _comandanti: Array = []     # [{carta, set, numero}]
var _carte := {}                # nome → {carta, set, numero, quantita}: set e numero sono la versione grafica
var _iniziale := {}             # il mazzo come è arrivato dal ponte, per «Annulla modifiche»
var _modificato := false        # c'è qualcosa da salvare
var _da_annullare := false      # c'è qualcosa di cambiato da quando il mazzo è stato aperto o salvato
var _verifica := {}             # ultima risposta «verifica»
var _da_verificare := false
var _destra_da_rifare := false
var _attesa_verifica := 0.0
var _scegli_comandante := false
var _testo := ""
var _tipo := ""
var _costo := -1
var _pagina := 0
var _risultati: Array = []
var _totale_risultati := -1
var _attesa_ricerca := -1.0
var _avviso := ""
var _salvataggio_in_corso := false
var _aperto := false            # arrivato il mazzo (o è nuovo)
var _incolla_in_corso := false
var _ultimo_incolla := {}       # ultima risposta «mazzoImportato» (per la prova)

var _campo_cerca: LineEdit
var _campo_nome: LineEdit
var _scritta_avviso: Label
var _copia: Button
var _copiata := false
var _tipi: Control
var _griglia: Control
var _scorri_griglia: ScrollContainer
var _barre: Array[Button] = []
var _pagine: Control
var _destra: Control
var _azioni: Control
var _zoom: Control
var _zoom_parole: Control  # le parole chiave della carta ingrandita, se ne ha
var _zoom_carta := {}
var _premuta := {}              # carta premuta: {"nome", "ms", "carta", "maiusc"}
var _scorri_mazzo := 0
var _versioni: VersioniCarta     # finestra delle versioni aperta
var _finestra: Control
var _testo_finestra := ""


func _ready() -> void:
	Pezzi.al_centro(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if illustrazioni != null:
		illustrazioni.pronta.connect(_illustrazione_pronta)
	_costruisci()


## Apre un mazzo: «origine» "utente" (dei tuoi), "precostruito" (copia) o "" (nuovo, vuoto).
func apri(nome: String, origine: String) -> void:
	_origine = origine
	if origine == "":
		_nome = "Nuovo mazzo"
		_vecchio = ""
		_comandanti = []
		_carte = {}
		_iniziale = {}
		_aperto = true
		_scegli_comandante = true
		_aggiorna()
		_cerca_subito()
	else:
		_nome = nome
		_aperto = false
		_aggiorna()
		richiesta.emit("apriMazzo", {"nome": nome, "origine": origine})


func ricevi(m: Dictionary) -> void:
	var d: Dictionary = m.get("dati", {})
	match String(m.get("tipo", "")):
		"mazzo":
			if _aperto:
				return
			_carica(d)
			_iniziale = d
			_vecchio = String(d.get("nome", "")) if String(d.get("origine", "")) == "utente" else ""
			_aperto = true
			_modificato = _vecchio == ""   # una copia di un precostruito non è ancora salvata
			_verifica = d
			_scegli_comandante = _comandanti.is_empty()
			_aggiorna()
			_cerca_subito()
		"verifica":
			_verifica = d
			_aggiorna_destra()
			_aggiorna_azioni()
		"carte":
			_risultati = d.get("carte", [])
			_totale_risultati = int(d.get("totale", 0))
			_pagina = int(d.get("pagina", 0))
			_aggiorna_catalogo()
		"mazzoSalvato":
			_salvataggio_in_corso = false
			_vecchio = String(d.get("nome", ""))
			_nome = _vecchio
			_origine = "utente"
			_iniziale = d
			_verifica = d
			_modificato = false
			_da_annullare = false
			_avviso = ""
			_aggiorna()
		"versioni":
			if _versioni != null and is_instance_valid(_versioni) and String(d.get("nome", "")) == _versioni.nome:
				_versioni.mostra(d.get("stampe", []))
		"mazzoImportato":
			_incolla_in_corso = false
			_ultimo_incolla = d
			if not d.has("nome"):
				d["nome"] = "Mazzo incollato" if _vecchio == "" and _nome == "Nuovo mazzo" else _nome
			# Il mazzo resta quello aperto (con «Salva» si sostituisce la sua lista), «Annulla modifiche» torna indietro
			_carica(d)
			_verifica = d
			_modificato = true
			_da_annullare = true
			_copiata = false
			_scegli_comandante = _comandanti.is_empty()
			_avviso = ""
			_aggiorna()
			_cerca_subito()
			_mostra_esito_incolla(d)
		"messaggio":
			_salvataggio_in_corso = false
			if _incolla_in_corso:
				_incolla_in_corso = false
				_avvisa_in_finestra("Incolla lista", String(d.get("testo", "")))
				return
			if bool(d.get("esiste", false)):
				_chiedi_sovrascrivi()
			else:
				_avviso = String(d.get("testo", ""))
				_aggiorna_testata()
				_aggiorna_azioni()


# ---------------------------------------------------------------- comandi (anche per il pilota della prova)

func cerca(testo: String) -> void:
	_testo = testo
	if _campo_cerca != null and _campo_cerca.text != testo:
		_campo_cerca.text = testo
	_cerca_subito()


func scegli_tipo(tipo: String) -> void:
	_tipo = tipo
	_cerca_subito()


func scegli_costo(costo: int) -> void:
	_costo = -1 if costo == _costo else costo
	_cerca_subito()


func pagina(p: int) -> void:
	if p < 0 or p * PER_PAGINA >= maxi(_totale_risultati, 1):
		return
	_pagina = p
	_ricerca(p)


## Un clic su una carta del catalogo: aggiunge una copia, o la sceglie come comandante.
func aggiungi(carta: Dictionary, quante := 1) -> void:
	var nome := String(carta.get("Name", ""))
	if nome == "":
		return
	if _scegli_comandante:
		var nuovo := {"carta": carta, "set": String(carta.get("set", "")), "numero": String(carta.get("numero", ""))}
		if _comandanti.size() <= 1:
			_comandanti = [nuovo]
		else:
			_comandanti[0] = nuovo
		_scegli_comandante = false
		_senza_filtri()
		_cambiato()
		_cerca_subito()
		return
	_metti(carta, quante)


func _metti(carta: Dictionary, quante: int) -> void:
	var nome := String(carta.get("Name", ""))
	if _carte.has(nome):
		_carte[nome]["quantita"] = int(_carte[nome]["quantita"]) + quante
	else:
		_carte[nome] = {"carta": carta, "set": String(carta.get("set", "")), "numero": String(carta.get("numero", "")), "quantita": quante}
	_cambiato()


func togli(nome: String, quante := 1) -> void:
	if not _carte.has(nome):
		return
	var q := int(_carte[nome]["quantita"]) - quante
	if q <= 0:
		_carte.erase(nome)
	else:
		_carte[nome]["quantita"] = q
	_cambiato()


func cambia_comandante() -> void:
	_scegli_comandante = not _scegli_comandante or _comandanti.is_empty()
	_senza_filtri()
	_cerca_subito()
	_aggiorna_destra()


## Quando si passa dalle carte ai comandanti (e viceversa) i filtri di prima nasconderebbero quasi tutto.
func _senza_filtri() -> void:
	_testo = ""
	_tipo = ""
	_costo = -1
	_campo_cerca.text = ""


## Apre la finestra delle versioni grafiche di una carta del mazzo (anche di un comandante) e le chiede al ponte.
func versioni(nome: String) -> void:
	var voce := _voce(nome)
	if voce.is_empty() or not _aperto:
		return
	_togli_zoom()
	if _versioni != null and is_instance_valid(_versioni):
		_versioni.queue_free()
	_versioni = VersioniCarta.new()
	_versioni.name = "versioni"
	_versioni.nome = nome
	_versioni.in_uso = {"set": String(voce.get("set", "")), "numero": String(voce.get("numero", ""))}
	_versioni.scelta.connect(func(stampa: Dictionary) -> void: usa_versione(nome, stampa))
	add_child(_versioni)
	richiesta.emit("versioniCarta", {"nome": nome})


## La versione scelta vale per tutte le copie della carta nel mazzo (o per quel comandante).
func usa_versione(nome: String, stampa: Dictionary) -> void:
	var voce := _voce(nome)
	if voce.is_empty():
		return
	voce["carta"] = stampa
	voce["set"] = String(stampa.get("set", ""))
	voce["numero"] = String(stampa.get("numero", ""))
	_cambiato()


## Set e numero della versione in uso di una carta del mazzo, {} se non c'è.
func versione(nome: String) -> Dictionary:
	var voce := _voce(nome)
	return {} if voce.is_empty() else {"set": String(voce.get("set", "")), "numero": String(voce.get("numero", ""))}


func versioni_aperte() -> VersioniCarta:
	return _versioni if _versioni != null and is_instance_valid(_versioni) and not _versioni.is_queued_for_deletion() else null


## Il pulsante con la sigla del set nella riga di questa carta, o nel riquadro del comandante.
func pulsante_versione(nome: String) -> Button:
	for c in _comandanti.size():
		if String(_comandanti[c]["carta"].get("Name", "")) == nome:
			return _destra.get_node_or_null("versione_comandante_%d" % c) as Button
	var r := _riga_di(nome)
	return r.get_node_or_null("versione") as Button if r != null else null


## La riga di questa carta nella lista del mazzo, o null.
func _riga_di(nome: String) -> Control:
	var lista := _destra.get_node_or_null("lista") if _destra != null else null
	if lista == null or lista.get_child_count() == 0:
		return null
	for r in lista.get_child(0).get_children():
		if String(r.get_meta("nome", "")) == nome:
			return r
	return null


func _voce(nome: String) -> Dictionary:
	for c in _comandanti:
		if String(c["carta"].get("Name", "")) == nome:
			return c
	return _carte.get(nome, {})


func rinomina(nome: String) -> void:
	if nome == _nome:
		return
	_nome = nome
	if _campo_nome != null and _campo_nome.text != nome:
		_campo_nome.text = nome
	_modificato = true
	_da_annullare = true
	_avviso = ""
	_aggiorna_testata()
	_aggiorna_azioni()


func salva(sovrascrivi := false) -> void:
	if _salvataggio_in_corso or not _aperto:
		return
	_salvataggio_in_corso = true
	var d := _da_inviare()
	if _vecchio != "":
		d["vecchioNome"] = _vecchio
	if sovrascrivi:
		d["sovrascrivi"] = true
	_avviso = ""
	_aggiorna_testata()
	_aggiorna_azioni()
	richiesta.emit("salvaMazzo", d)


## «Copia lista»: il mazzo negli appunti come testo, il comandante per primo, poi una carta per riga con la sua versione
## («1 Sol Ring (C21) 263»). Così si incolla in Moxfield, Archidekt, Forge o di nuovo qui con le stesse versioni.
func copia_lista() -> void:
	if _comandanti.is_empty() and _carte.is_empty():
		return
	scrivi_appunti(testo_lista())
	_copiata = true
	_aggiorna_testata()


## «Incolla lista»: legge gli appunti (o «testo», per le prove) e chiede al ponte di riconoscere le carte.
func incolla_lista(testo := "") -> void:
	if not _aperto or _incolla_in_corso:
		return
	if testo == "":
		testo = leggi_appunti()
	if testo.strip_edges() == "":
		_avvisa_in_finestra("Incolla lista", AIUTO_INCOLLA)
		return
	_incolla_in_corso = true
	richiesta.emit("importaLista", {"testo": testo})


## La lista del mazzo come testo: prima i comandanti, poi le altre carte in ordine di nome, ognuna con sigla del set
## (di Forge) e numero da collezione, se li ha.
func testo_lista() -> String:
	var righe: Array = []
	for c in _comandanti:
		righe.append("1 " + riga_lista(String(c.get("carta", {}).get("Name", "")), c))
	for nome in nomi_carte():
		righe.append("%d %s" % [int(_carte[nome]["quantita"]), riga_lista(nome, _carte[nome])])
	return "\n".join(PackedStringArray(righe)) + "\n"


## «Sol Ring (C21) 263», o solo il nome se la versione non si sa.
static func riga_lista(nome: String, voce: Dictionary) -> String:
	var s := String(voce.get("set", ""))
	var n := String(voce.get("numero", ""))
	return nome + (" (%s) %s" % [s, n] if s != "" and n != "" else "")


static func scrivi_appunti(t: String) -> void:
	if DisplayServer.get_name() == "headless":
		_appunti_finti = t
	else:
		DisplayServer.clipboard_set(t)


static func leggi_appunti() -> String:
	return _appunti_finti if DisplayServer.get_name() == "headless" else DisplayServer.clipboard_get()


func annulla_modifiche() -> void:
	if _iniziale.is_empty():
		_comandanti = []
		_carte = {}
		_scegli_comandante = true
		_nome = "Nuovo mazzo"
	else:
		_carica(_iniziale)
		_scegli_comandante = _comandanti.is_empty()
	_modificato = _vecchio == "" and not _iniziale.is_empty()
	_da_annullare = false
	_da_verificare = false
	_verifica = _iniziale
	_avviso = ""
	_copiata = false
	_aggiorna()
	_cerca_subito()


func esci() -> void:
	if not _modificato:
		indietro.emit(_vecchio)
		return
	_apri_finestra(Pezzi.domanda("Esci senza salvare?", "", "Resta", "Esci", true, chiudi_finestra,
			func() -> void: indietro.emit(_vecchio)))


# ---------------------------------------------------------------- domande dei test e del tavolo

func aperto() -> bool:
	return _aperto


func modificato() -> bool:
	return _modificato


func nome_mazzo() -> String:
	return _nome


func comandanti() -> Array:
	var r: Array = []
	for c in _comandanti:
		r.append(String(c.get("carta", {}).get("Name", "")))
	return r


func quantita(nome: String) -> int:
	return int(_carte.get(nome, {}).get("quantita", 0))


func nomi_carte() -> Array:
	var r: Array = _carte.keys()
	r.sort()
	return r


func totale() -> int:
	var n := _comandanti.size()
	for v in _carte.values():
		n += int(v.get("quantita", 0))
	return n


func risultati() -> Array:
	var r: Array = []
	for c in _risultati:
		r.append(String(c.get("Name", "")))
	return r


func totale_risultati() -> int:
	return _totale_risultati


func problema() -> String:
	return String(_verifica.get("problema", ""))


func verificato() -> bool:
	return not _verifica.is_empty() and not _da_verificare


func sceglie_comandante() -> bool:
	return _scegli_comandante


## La carta grande del «tieni premuto» è aperta.
func zoom_aperto() -> bool:
	return _zoom != null


## Per la prova: quante parole chiave spiega il riquadro accanto alla carta ingrandita (0 se non si vede).
func parole_spiegate() -> int:
	return _zoom_parole.get_child_count() / 2 if _zoom_parole != null and _zoom_parole.get_parent() == self else 0


## L'ultima lista incollata come l'ha letta il ponte: «comandanteDa», «nonRiconosciute», «fuori».
func ultimo_incolla() -> Dictionary:
	return _ultimo_incolla


## La finestra aperta sopra l'editor (domanda, comandi o esito dell'incolla), o null.
func finestra_aperta() -> Control:
	return _finestra


## Che cosa dice la finestra aperta.
func testo_finestra() -> String:
	return _testo_finestra


## La cella del catalogo con questa carta, se è nella pagina (per i clic veri della prova).
func cella_catalogo(nome: String) -> Control:
	if _griglia != null:
		for cella in _griglia.get_children():
			if String(cella.get_meta("nome", "")) == nome:
				return cella
	return null


## Il pulsante «+» o «−» della riga di questa carta nella lista del mazzo (per i clic veri della prova).
func pulsante_riga(nome: String, piu: bool) -> Button:
	var r := _riga_di(nome)
	return r.get_node_or_null("piu" if piu else "meno") as Button if r != null else null


# ---------------------------------------------------------------- dati

## Il mazzo nella forma che il ponte accetta per «verificaMazzo» e «salvaMazzo».
static func da_inviare(mazzo: Dictionary, nome: String) -> Dictionary:
	var comandanti: Array = []
	for c in mazzo.get("comandanti", []):
		var carta: Dictionary = c.get("carta", c)
		comandanti.append({"nome": String(carta.get("Name", "")), "set": String(c.get("set", carta.get("set", ""))),
			"numero": String(c.get("numero", carta.get("numero", "")))})
	var carte: Array = []
	for v in mazzo.get("carte", []):
		carte.append({"nome": String(v.get("carta", {}).get("Name", "")), "set": String(v.get("set", "")),
			"numero": String(v.get("numero", "")), "quantita": int(v.get("quantita", 1))})
	return {"nome": nome, "comandanti": comandanti, "carte": carte}


func _da_inviare() -> Dictionary:
	var carte: Array = []
	for v in _carte.values():
		carte.append(v)
	return da_inviare({"comandanti": _comandanti, "carte": carte}, _nome)


func _carica(d: Dictionary) -> void:
	_nome = String(d.get("nome", _nome))
	_comandanti = []
	for c in d.get("comandanti", []):
		_comandanti.append({"carta": c, "set": String(c.get("set", "")), "numero": String(c.get("numero", ""))})
	_carte = {}
	for v in d.get("carte", []):
		var carta: Dictionary = v.get("carta", {})
		_carte[String(carta.get("Name", ""))] = {"carta": carta, "set": String(v.get("set", "")),
			"numero": String(v.get("numero", "")), "quantita": int(v.get("quantita", 1))}


func _cambiato() -> void:
	_modificato = true
	_da_annullare = true
	_da_verificare = true
	_attesa_verifica = 0.35
	_avviso = ""
	_copiata = false
	_aggiorna_testata()
	_aggiorna_destra()
	_aggiorna_azioni()
	_aggiorna_quantita_catalogo()


func _process(delta: float) -> void:
	# Mai a metà di un clic: «+» e «−» sparirebbero da sotto il mouse
	if _destra_da_rifare and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_destra_da_rifare = false
		_aggiorna_destra()
	if _da_verificare:
		_attesa_verifica -= delta
		if _attesa_verifica <= 0.0:
			_da_verificare = false
			richiesta.emit("verificaMazzo", _da_inviare())
	if _attesa_ricerca >= 0.0:
		_attesa_ricerca -= delta
		if _attesa_ricerca < 0.0:
			_ricerca(0)
	if not _premuta.is_empty() and _zoom == null and Time.get_ticks_msec() - int(_premuta["ms"]) >= TIENI_MS:
		_mostra_zoom(_premuta["carta"])


func _cerca_subito() -> void:
	_attesa_ricerca = -1.0
	_ricerca(0)


func _ricerca(p: int) -> void:
	var d := {"testo": _testo, "pagina": p}
	if _tipo != "":
		d["tipo"] = _tipo
	if _costo >= 0:
		d["costo"] = _costo
	if _scegli_comandante:
		d["soloComandanti"] = true
	else:
		var nomi: Array = []
		for c in _comandanti:
			nomi.append({"nome": String(c["carta"].get("Name", "")), "set": String(c.get("set", ""))})
		d["comandanti"] = nomi
	richiesta.emit("cercaCarte", d)


# ---------------------------------------------------------------- disegno

## Le parti che non cambiano mai; quelle che cambiano le rifà _aggiorna() (o le sue parti).
func _costruisci() -> void:
	add_child(Pezzi.sfondo())
	var torna := Pezzi.pulsante("‹ Mazzi", Vector2(32, 28), Vector2(82, 44))
	torna.name = "torna_ai_mazzi"
	torna.pressed.connect(esci)
	add_child(torna)
	_campo_nome = Pezzi.campo("Nome del mazzo", Rect2(130, 28, 380, 44))
	_campo_nome.name = "nome_mazzo"
	_campo_nome.clear_button_enabled = false
	_campo_nome.add_theme_font_override("font", Stile.TITOLO)
	_campo_nome.add_theme_font_size_override("font_size", Stile.TESTO_XL)
	_campo_nome.max_length = 60
	_campo_nome.text_changed.connect(rinomina)
	add_child(_campo_nome)
	_scritta_avviso = Pezzi.paragrafo("", Stile.MENU_TESTO, Stile.MENU_AVVISO, Vector2(530, 28), 560.0)
	_scritta_avviso.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_scritta_avviso.max_lines_visible = 2
	add_child(_scritta_avviso)
	_copia = Pezzi.pulsante("Copia lista", Vector2(1118, 28), Vector2(120, 44))
	_copia.name = "copia_lista"
	_copia.pressed.connect(copia_lista)
	add_child(_copia)
	var incolla := Pezzi.pulsante("Incolla lista", Vector2(1248, 28), Vector2(110, 44))
	incolla.name = "incolla_lista"
	incolla.tooltip_text = AIUTO_INCOLLA
	incolla.pressed.connect(func() -> void: incolla_lista())
	add_child(incolla)
	var aiuto := Pezzi.pulsante("?", Vector2(1368, 28), Vector2(44, 44))
	aiuto.name = "comandi"
	aiuto.tooltip_text = "Comandi"
	aiuto.pressed.connect(apri_comandi)
	add_child(aiuto)

	_campo_cerca = Pezzi.campo("Cerca", Rect2(32, 96, 944, 44))
	_campo_cerca.name = "cerca_carte"
	_campo_cerca.text_changed.connect(func(t: String) -> void:
		_testo = t
		_attesa_ricerca = 0.35)
	_campo_cerca.text_submitted.connect(func(_t: String) -> void: _cerca_subito())
	add_child(_campo_cerca)
	_scorri_griglia = ScrollContainer.new()
	Pezzi.fai_scorrevole(_scorri_griglia, CATALOGO)
	add_child(_scorri_griglia)
	_griglia = Control.new()
	_scorri_griglia.add_child(_griglia)

	add_child(Pezzi.riquadro(PIEDE, Stile.TAVOLO_FILO))
	var curva := Pezzi.testo("Curva di mana", Stile.MENU_TESTO, Stile.OTTONE_CHIARO)
	curva.position = Vector2(48, 811)
	add_child(curva)
	for k in 8:
		var b := _barra(k)
		b.position = Vector2(167 + k * 42, 781)
		add_child(b)
		_barre.append(b)
	_pagine = Control.new()
	add_child(_pagine)

	add_child(Pezzi.riquadro(DESTRA, Stile.TAVOLO_FILO))
	_destra = Control.new()
	_destra.position = DESTRA.position
	_destra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_destra)
	_azioni = Control.new()
	_azioni.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_azioni)
	_aggiorna()


func _aggiorna() -> void:
	if _destra == null:
		return
	_aggiorna_testata()
	_aggiorna_catalogo()
	_aggiorna_destra()
	_aggiorna_azioni()


func _aggiorna_testata() -> void:
	if _campo_nome.text != _nome:
		_campo_nome.text = _nome
	_campo_nome.editable = _aperto
	_scritta_avviso.text = _avviso
	_scritta_avviso.size = Vector2(560, 44)
	_copia.text = "Lista copiata" if _copiata else "Copia lista"
	_copia.disabled = _comandanti.is_empty() and _carte.is_empty()


## Una barra della curva di mana: quante carte del mazzo hanno quel costo. Un clic mostra nel catalogo solo quel costo.
func _barra(costo: int) -> Button:
	const MISURA := Vector2(38, 82)
	var b := Button.new()
	b.name = "costo_%d" % costo
	b.size = MISURA
	b.focus_mode = Control.FOCUS_NONE
	for n in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(n, StyleBoxEmpty.new())
	b.pressed.connect(func() -> void: scegli_costo(costo))
	b.draw.connect(func() -> void:
		var acceso := _costo == costo
		var fondo := Pezzi.stile(Stile.OTTONE_CHIARO if acceso else (Stile.PULSANTE_LUCE if b.is_hovered() else Color(Stile.NERO, 0.35)),
				Color.TRANSPARENT, Stile.RAGGIO_PILA_3D, 0)
		b.draw_style_box(fondo, Rect2(Vector2.ZERO, MISURA))
		var valori: Array = _verifica.get("statistiche", {}).get("curva", [])
		if costo < valori.size():
			var massimo := 1.0
			for v in valori:
				massimo = maxf(massimo, float(v))
			var alta := maxf(2.0, roundf(54.0 * float(valori[costo]) / massimo))
			b.draw_rect(Rect2(5, MISURA.y - 21.0 - alta, MISURA.x - 10.0, alta), Stile.PASSA if acceso else Stile.OTTONE)
		var t := "7+" if costo == 7 else str(costo)
		b.draw_string(Stile.CARATTERE_FORTE, Vector2(0, MISURA.y - 5.0), t, HORIZONTAL_ALIGNMENT_CENTER, MISURA.x,
				Stile.MENU_TESTO, Stile.TAVOLO_INCHIOSTRO if acceso else Stile.TAVOLO_TESTO))
	return b


func _aggiorna_curva() -> void:
	var valori: Array = _verifica.get("statistiche", {}).get("curva", [])
	for k in _barre.size():
		var quante := int(valori[k]) if k < valori.size() else 0
		_barre[k].tooltip_text = "1 carta" if quante == 1 else "%d carte" % quante
		_barre[k].queue_redraw()


## Dopo l'incolla: le righe che Forge non riconosce e le carte lasciate fuori, per nome (mai scartate in silenzio).
func _mostra_esito_incolla(d: Dictionary) -> void:
	var nr: Array = d.get("nonRiconosciute", [])
	var fuori: Array = d.get("fuori", [])
	var parti: Array = []
	if String(d.get("comandanteDa", "prima")) == "ultima":
		parti.append("Comandante: «%s», l'ultima carta della lista." % ", ".join(PackedStringArray(comandanti())))
	if not nr.is_empty():
		parti.append(("1 carta non riconosciuta: " if nr.size() == 1 else "%d carte non riconosciute: " % nr.size()) + _elenco(nr))
	if not fuori.is_empty():
		parti.append("Riserva lasciata fuori: " + _elenco(fuori))
	if not parti.is_empty():
		_avvisa_in_finestra("Lista incollata", "\n\n".join(PackedStringArray(parti)))


static func _elenco(nomi: Array) -> String:
	return ", ".join(PackedStringArray(nomi.slice(0, 15))) + (" e altre %d" % (nomi.size() - 15) if nomi.size() > 15 else "")


# ---------------------------------------------------------------- finestre

func _apri_finestra(f: Control, testo := "") -> void:
	chiudi_finestra()
	_premuta = {}
	_togli_zoom()
	_finestra = f
	_testo_finestra = testo
	f.name = "finestra"
	add_child(f)


func chiudi_finestra() -> void:
	Pezzi.togli(_finestra)
	_finestra = null
	_testo_finestra = ""


func _avvisa_in_finestra(titolo: String, testo: String) -> void:
	var t := Pezzi.paragrafo(testo, Stile.TESTO_L, Stile.TAVOLO_TESTO, Vector2(32, Pezzi.CONTENUTO), 576.0)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var f := Pezzi.finestra(titolo, Vector2(640, Pezzi.CONTENUTO + t.get_minimum_size().y + 104.0), chiudi_finestra)
	Pezzi.pannello(f).add_child(t)
	_apri_finestra(f, testo)


func apri_comandi() -> void:
	var f := Pezzi.finestra("Comandi", Vector2(520, Pezzi.CONTENUTO + COMANDI.size() * 36.0 + 96.0), chiudi_finestra)
	var p := Pezzi.pannello(f)
	for k in COMANDI.size():
		for c in 2:
			var t := Pezzi.testo(String(COMANDI[k][c]), Stile.TESTO_L, Stile.TAVOLO_TESTO, Stile.CARATTERE_FORTE if c == 0 else null)
			t.position = Vector2(110 + c * 170, Pezzi.CONTENUTO + k * 36.0)
			p.add_child(t)
	_apri_finestra(f)


func _chiedi_sovrascrivi() -> void:
	_aggiorna_azioni()
	_apri_finestra(Pezzi.domanda("Nome già usato", "Sostituisci il mazzo «%s»?" % _nome, "Cambia nome", "Sostituisci", true,
			func() -> void:
				chiudi_finestra()
				_campo_nome.grab_focus()
				_campo_nome.select_all(),
			func() -> void:
				chiudi_finestra()
				salva(true)))


# ---------------------------------------------------------------- catalogo

func _aggiorna_catalogo() -> void:
	if _griglia == null:
		return
	Pezzi.togli(_tipi)
	_tipi = Pezzi.scelte(TIPI, _tipo, Vector2.ZERO, scegli_tipo)
	_tipi.position = Vector2(32, 150)
	add_child(_tipi)
	# Sotto le finestre e la carta ingrandita, che si aggiungono dopo
	move_child(_tipi, _campo_cerca.get_index())
	_campo_cerca.placeholder_text = "Cerca un comandante" if _scegli_comandante else "Cerca"
	_aggiorna_curva()

	if illustrazioni != null:
		illustrazioni.svuota_coda()
	for f in _griglia.get_children():
		_griglia.remove_child(f)
		f.queue_free()
	for k in _risultati.size():
		var cella := _cella(_risultati[k])
		cella.position = Vector2(4, 4) + Vector2(k % COLONNE, k / COLONNE) * (CELLA + SPAZIO)
		_griglia.add_child(cella)
	var righe := int(ceil(float(_risultati.size()) / COLONNE))
	_griglia.custom_minimum_size = Vector2(CATALOGO.size.x - 12.0, righe * (CELLA.y + SPAZIO.y))
	_scorri_griglia.scroll_vertical = 0
	if _risultati.is_empty() and _totale_risultati == 0:
		var l := Pezzi.testo("Nessuna carta trovata.", Stile.MENU_RIGA, Stile.TAVOLO_TESTO)
		l.position = Vector2(6, 8)
		_griglia.add_child(l)

	for f in _pagine.get_children():
		_pagine.remove_child(f)
		f.queue_free()
	var pagine := maxi(1, int(ceil(float(maxi(_totale_risultati, 0)) / PER_PAGINA)))
	if pagine == 1:
		return
	var dove := Pezzi.testo("%d di %d" % [_pagina + 1, pagine], Stile.MENU_TESTO, Stile.TAVOLO_TESTO)
	dove.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dove.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dove.position = Vector2(823, 804)
	dove.size = Vector2(100, 36)
	_pagine.add_child(dove)
	for v in [["‹", "pagina_prima", 787.0, -1], ["›", "pagina_dopo", 923.0, 1]]:
		var b := Pezzi.pulsante(String(v[0]), Vector2(float(v[2]), 804), Vector2(36, 36))
		var verso := int(v[3])
		b.name = String(v[1])
		b.disabled = _pagina + verso < 0 or _pagina + verso >= pagine
		b.pressed.connect(func() -> void: pagina(_pagina + verso))
		_pagine.add_child(b)


func _cella(c: Dictionary) -> Control:
	var nome := String(c.get("Name", ""))
	var b := Control.new()
	b.size = CELLA
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.set_meta("nome", nome)
	b.add_child(_vista(c))
	# Sotto il mouse il contorno d'ottone, come una carta che si può giocare
	var contorno := Panel.new()
	var st := Pezzi.stile(Color.TRANSPARENT, Stile.OTTONE_CHIARO, Stile.RAGGIO, 3)
	st.draw_center = false
	st.set_expand_margin_all(3)
	contorno.add_theme_stylebox_override("panel", st)
	contorno.size = CELLA
	contorno.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contorno.visible = false
	b.add_child(contorno)
	b.mouse_entered.connect(func() -> void: contorno.visible = true)
	b.tooltip_text = nome
	_metti_quantita(b)
	b.gui_input.connect(func(e: InputEvent) -> void:
		if not e is InputEventMouseButton:
			return
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_premuta = {"nome": nome, "ms": Time.get_ticks_msec(), "carta": c, "maiusc": mb.shift_pressed}
			elif not _premuta.is_empty():
				var era_zoom := _zoom != null
				var maiusc := bool(_premuta.get("maiusc", false))
				_premuta = {}
				_togli_zoom()
				if not era_zoom:
					aggiungi(c, 10 if maiusc and nome in BASE else 1)
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			togli(nome))
	b.mouse_exited.connect(func() -> void:
		contorno.visible = false
		if not _premuta.is_empty() and String(_premuta["nome"]) == nome:
			_premuta = {}
			_togli_zoom())
	return b


## La carta disegnata dentro la cella. Deve lasciar passare il mouse alla cella: la radice di CartaVista.fronte
## lo ferma, e così clic e «tieni premuto» non arrivavano mai (prova del responsabile del 16/12/2026).
## Dal 16/12/2026 la carta intera di Scryfall, come nei giochi digitali (richiesta del responsabile).
func _vista(c: Dictionary) -> Control:
	var v := CartaVista.intera(c, CELLA)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


## Il disco con il numero: quante copie di questa carta ci sono già nel mazzo.
func _metti_quantita(cella: Control) -> void:
	var vecchio := cella.get_node_or_null("quantita")
	if vecchio != null:
		vecchio.free()
	var nome := String(cella.get_meta("nome", ""))
	var q := quantita(nome)
	for c in _comandanti:
		if String(c["carta"].get("Name", "")) == nome:
			q = maxi(q, 1)
	if q <= 0:
		return
	const LATO := 34.0
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", Pezzi.stile(Stile.TAVOLO_INCHIOSTRO, Stile.OTTONE_CHIARO, int(LATO / 2.0), 2))
	p.position = CELLA - Vector2.ONE * (LATO - 5.0)
	p.size = Vector2.ONE * LATO
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.name = "quantita"
	var l := Pezzi.testo(str(q), Stile.TAVOLO_NOME, Stile.TAVOLO_TESTO_FORTE, Stile.TITOLO)
	l.size = p.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	cella.add_child(p)


func _aggiorna_quantita_catalogo() -> void:
	if _griglia == null:
		return
	for cella in _griglia.get_children():
		if cella.has_meta("nome"):
			_metti_quantita(cella)


func _illustrazione_pronta(arrivata: String) -> void:
	if _griglia == null:
		return
	# Le carte del catalogo cambiano da sole la cornice con l'immagine (CartaVista.intera); qui il resto
	var percorso := arrivata.replace("version=normal", "version=art_crop")
	if _zoom != null and is_instance_valid(_zoom) and not _zoom.has_meta("intera") \
			and String(_zoom_carta.get("Scryfall", "")) == percorso:
		_mostra_zoom(_zoom_carta)
	for c in _comandanti:
		if String(c["carta"].get("Scryfall", "")) == percorso:
			_destra_da_rifare = true


func _mostra_zoom(c: Dictionary) -> void:
	_togli_zoom()
	_zoom_carta = c
	_zoom = CartaVista.dettaglio(c, false)
	_zoom.position = Vector2(DESTRA.get_center().x - CartaVista.DETTAGLIO.x / 2.0, 150)
	_zoom.z_index = 10
	add_child(_zoom)
	# Le parole chiave a sinistra della carta: a destra finisce lo schermo
	# (accanto e non dentro la carta: la nostra cornice taglia ciò che esce dai suoi bordi)
	_zoom_parole = ParoleChiave.riquadro(c, Tavolo.ALTEZZA - 16.0)
	if _zoom_parole != null:
		_zoom_parole.position = Vector2(_zoom.position.x - _zoom_parole.size.x - ParoleChiave.STACCO,
				minf(_zoom.position.y, Tavolo.ALTEZZA - 8.0 - _zoom_parole.size.y))
		_zoom_parole.z_index = 10
		add_child(_zoom_parole)


func _togli_zoom() -> void:
	if _zoom != null:
		_zoom.queue_free()
		_zoom = null
	if _zoom_parole != null:
		_zoom_parole.queue_free()
		_zoom_parole = null


# ---------------------------------------------------------------- il mazzo

func _aggiorna_destra() -> void:
	if _destra == null:
		return
	var vecchio := _destra.get_node_or_null("lista")
	if vecchio != null:
		_scorri_mazzo = (vecchio as ScrollContainer).scroll_vertical
	# Si staccano subito: con il solo queue_free la lista vecchia restava fino alla fine del fotogramma, la nuova
	# non poteva chiamarsi «lista» e al «+» successivo la posizione dello scorrimento si perdeva
	for f in _destra.get_children():
		_destra.remove_child(f)
		f.queue_free()
	if not _aperto:
		return
	_aggiorna_curva()
	var y := 13.0
	for k in maxi(1, _comandanti.size()):
		_riquadro_comandante(k, y)
		y += 94.0

	var scorri := ScrollContainer.new()
	scorri.name = "lista"
	Pezzi.fai_scorrevole(scorri, Rect2(13, y, DESTRA.size.x - 19.0, DESTRA.size.y - y - 10.0 - _alto_avviso()))
	_destra.add_child(scorri)
	var lista := VBoxContainer.new()
	lista.custom_minimum_size.x = scorri.size.x - 14.0
	lista.add_theme_constant_override("separation", 0)
	scorri.add_child(lista)
	var fuori := _colpevoli()
	for g in _gruppi():
		var quante := 0
		for v in g[1]:
			quante += int(v["quantita"])
		var titolo := Pezzi.testo("%s (%d)" % [g[0], quante], Stile.MENU_TESTO, Stile.OTTONE_CHIARO, Stile.CARATTERE_FORTE)
		titolo.custom_minimum_size = Vector2(0, 32)
		titolo.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		lista.add_child(titolo)
		for v in g[1]:
			lista.add_child(_riga(v, fuori.has(String(v["carta"].get("Name", "")))))
	scorri.set_deferred("scroll_vertical", _scorri_mazzo)


## Il comandante nella cornice d'oro, come sul tavolo. Finché manca la cornice è tratteggiata; mentre si sceglie,
## il catalogo mostra solo chi può essere comandante e la cornice si illumina.
func _riquadro_comandante(k: int, y: float) -> void:
	var c: Dictionary = _comandanti[k].get("carta", {}) if k < _comandanti.size() else {}
	var manca := c.is_empty()
	var r := Panel.new()
	var st := Pezzi.stile(Stile.TAVOLO_PANNELLO.lerp(Stile.OTTONE_CHIARO, 0.09), Color.TRANSPARENT if manca else Stile.OTTONE_CHIARO, Stile.RAGGIO_ZONA, 3)
	if _scegli_comandante and k == 0:
		st.shadow_color = Color(Stile.OTTONE_CHIARO, 0.35)
		st.shadow_size = 12
	r.add_theme_stylebox_override("panel", st)
	r.position = Vector2(13, y)
	r.size = Vector2(386, 86)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_destra.add_child(r)
	if manca:
		r.draw.connect(func() -> void: Pezzi.tratteggio(r, Rect2(Vector2.ZERO, r.size).grow(-1.5), Stile.RAGGIO_ZONA, Stile.OTTONE_CHIARO, 3.0))
		r.add_child(Pezzi.riga("Comandante", Stile.TESTO_M, Stile.OTTONE_CHIARO, Rect2(22, 16, 200, 20)))
		r.add_child(Pezzi.riga("Scegli una carta", Stile.MENU_VOCE, Stile.TAVOLO_TESTO_FORTE, Rect2(22, 38, 300, 28), Stile.TITOLO))
		return
	var trama: Texture2D = illustrazioni.trama(String(c.get("Scryfall", ""))) if illustrazioni != null else null
	if trama != null:
		r.add_child(Pezzi.arte(trama, Rect2(11, 11, 86, 64), Color.TRANSPARENT, 0))
	r.add_child(Pezzi.riga("Comandante", Stile.TESTO_M, Stile.OTTONE_CHIARO, Rect2(109, 9, 180, 20)))
	r.add_child(Pezzi.riga(String(c.get("Name", "")), Stile.MENU_VOCE, Stile.TAVOLO_TESTO_FORTE, Rect2(109, 29, 186, 26), Stile.TITOLO))
	var costo := Mana.icone(c.get("ManaCost"), 17.0, 180.0)
	costo.position = Vector2(109, 57)
	r.add_child(costo)
	var versione_b := _sigla(_comandanti[k], Vector2(1314 - DESTRA.position.x, y + 46.0), Vector2(74, 30))
	versione_b.name = "versione_comandante_%d" % k
	_destra.add_child(versione_b)
	if k == 0:
		var cambia := Pezzi.pulsante("Annulla" if _scegli_comandante else "Cambia", Vector2(1314 - DESTRA.position.x, y + 11.0), Vector2(74, 30))
		cambia.name = "cambia_comandante"
		cambia.pressed.connect(cambia_comandante)
		_destra.add_child(cambia)


## Una carta del mazzo. La sigla del set compare solo con il mouse sulla riga, il numero solo se le copie sono più d'una.
func _riga(v: Dictionary, fuori: bool) -> Control:
	const ALTA := 30.0
	var carta: Dictionary = v["carta"]
	var nome := String(carta.get("Name", ""))
	var r := Panel.new()
	r.custom_minimum_size = Vector2(0, ALTA)
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	r.tooltip_text = nome
	r.set_meta("nome", nome)
	var vuoto := StyleBoxEmpty.new()
	var luce := Pezzi.stile(Color(Stile.PULSANTE_LUCE, 0.6), Color.TRANSPARENT, Stile.RAGGIO_CARTA, 0)
	r.add_theme_stylebox_override("panel", vuoto)
	if int(v["quantita"]) > 1:
		var q := Pezzi.testo(str(v["quantita"]), Stile.MENU_TESTO, Stile.OTTONE_CHIARO, Stile.CARATTERE_FORTE)
		q.position = Vector2(0, 0)
		q.size = Vector2(20, ALTA)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		r.add_child(q)
	var costo := Mana.icone(carta.get("ManaCost"), 16.0, 100.0)
	costo.position = Vector2(250.0 - costo.size.x, (ALTA - costo.size.y) / 2.0)
	r.add_child(costo)
	r.add_child(Pezzi.riga(nome, Stile.MENU_TESTO, Stile.TAVOLO_DANNO if fuori else Stile.TAVOLO_TESTO,
			Rect2(26, 0, costo.position.x - 32.0, ALTA)))
	var versione_b := _sigla(v, Vector2(256, 3), Vector2(52, 24))
	versione_b.name = "versione"
	versione_b.modulate.a = 0.0
	r.add_child(versione_b)
	r.mouse_entered.connect(func() -> void:
		versione_b.modulate.a = 1.0
		r.add_theme_stylebox_override("panel", luce))
	r.mouse_exited.connect(func() -> void:
		versione_b.modulate.a = 0.0
		r.add_theme_stylebox_override("panel", vuoto))
	var meno := Pezzi.tondo(false, Vector2(314, 2))
	meno.name = "meno"
	meno.pressed.connect(func() -> void: togli(nome))
	r.add_child(meno)
	var piu := Pezzi.tondo(true, Vector2(346, 2))
	piu.name = "piu"
	piu.pressed.connect(func() -> void: _metti(carta, 1))
	r.add_child(piu)
	return r


## Pulsantino con la sigla del set («C21»): apre la finestra delle versioni di quella carta.
func _sigla(voce: Dictionary, dove: Vector2, misura: Vector2) -> Button:
	var nome := String(voce.get("carta", {}).get("Name", ""))
	var sigla := String(voce.get("set", ""))
	var b := Pezzi.pulsante(sigla if sigla != "" else "Set", dove, misura)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", Stile.TESTO_M if misura.y > 26.0 else Stile.TESTO_S)
	b.tooltip_text = "Cambia la versione"
	b.pressed.connect(func() -> void: versioni(nome))
	return b


# ---------------------------------------------------------------- numero di carte e «Salva»

## Il problema che Forge vede e che nella schermata non si vede già (quante carte sono, se manca il comandante).
func _avviso_legalita() -> String:
	if not _aperto or _comandanti.is_empty() or totale() != 100 or problema() == "":
		return ""
	var righe := Array(problema().split("\n", false))
	var nomi := righe.slice(1).map(func(x: String) -> String: return x.trim_prefix("– ").strip_edges())
	return String(righe[0]) + (" " + ", ".join(PackedStringArray(nomi.slice(0, 3))) if not nomi.is_empty() else "") \
			+ (" e altre %d" % (nomi.size() - 3) if nomi.size() > 3 else "")


func _alto_avviso() -> float:
	return 74.0 if _avviso_legalita() != "" else 0.0


func _aggiorna_azioni() -> void:
	if _azioni == null:
		return
	for f in _azioni.get_children():
		_azioni.remove_child(f)
		f.queue_free()
	var avviso := _avviso_legalita()
	if avviso != "":
		var a := Pezzi.riquadro(Rect2(DESTRA.position.x + 13.0, DESTRA.end.y - 76.0, DESTRA.size.x - 26.0, 64), Stile.COMBATTIMENTO)
		a.name = "legalita"
		var t := Pezzi.paragrafo("", Stile.TESTO_M, Stile.MENU_AVVISO, Vector2(12, 0), a.size.x - 24.0)
		t.max_lines_visible = 3
		t.add_theme_constant_override("line_spacing", -2)
		t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t.text = avviso
		a.add_child(t)
		t.size = Vector2(a.size.x - 24.0, a.size.y)
		_azioni.add_child(a)
	if _aperto:
		_azioni.add_child(_disco())
	var salva_b := Pezzi.principale("Salva", Vector2(1112, 750), Vector2(300, 66), Stile.TAVOLO_PASSA,
			not _aperto or _salvataggio_in_corso or totale() == 0 or (not _modificato and _vecchio != ""))
	salva_b.name = "salva"
	salva_b.pressed.connect(func() -> void: salva())
	_azioni.add_child(salva_b)
	if _da_annullare:
		var annulla := Pezzi.pulsante("Annulla modifiche", Vector2(1112, 826), Vector2(300, 44))
		annulla.name = "annulla_modifiche"
		annulla.pressed.connect(annulla_modifiche)
		_azioni.add_child(annulla)


## Quante carte ha il mazzo: verde quando è pronto per giocare, arancio finché manca qualcosa.
func _disco() -> Panel:
	const LATO := 84.0
	var n := totale()
	var pronto := n == 100 and problema() == "" and not _comandanti.is_empty()
	var d := Panel.new()
	d.name = "conto"
	d.add_theme_stylebox_override("panel", Pezzi.stile(Stile.TAVOLO_INCHIOSTRO, Stile.GIOCATORE_TU if pronto else Stile.COMBATTIMENTO, int(LATO / 2.0), 4))
	d.position = Vector2(1000, 744)
	d.size = Vector2.ONE * LATO
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for r in [[str(n), Stile.MENU_CARTA, Stile.TITOLO_NERO, 10.0, 44.0], ["di 100", Stile.TESTO_M, null, 47.0, 22.0]]:
		var t := Pezzi.testo(String(r[0]), int(r[1]), Stile.TAVOLO_TESTO_FORTE, r[2])
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		t.position = Vector2(0, float(r[3]))
		t.size = Vector2(LATO, float(r[4]))
		d.add_child(t)
	return d


# ---------------------------------------------------------------- aiuti

## Le carte nominate nel problema di Forge (righe «– Nome»): si colorano nella lista.
func _colpevoli() -> Dictionary:
	var r := {}
	for riga in problema().split("\n"):
		if riga.begins_with("– "):
			r[riga.trim_prefix("– ").strip_edges()] = true
	return r


func _gruppi() -> Array:
	var per_gruppo := {}
	for v in _carte.values():
		var tipo := String(v["carta"].get("Type", ""))
		var g := "Altre"
		for gg in GRUPPI:
			if tipo.contains(String(gg[1])):
				g = String(gg[0])
				break
		if not per_gruppo.has(g):
			per_gruppo[g] = []
		per_gruppo[g].append(v)
	var r: Array = []
	for gg in GRUPPI + [["Altre", ""]]:
		var g := String(gg[0])
		if per_gruppo.has(g):
			var voci: Array = per_gruppo[g]
			voci.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return String(a["carta"].get("Name", "")) < String(b["carta"].get("Name", "")))
			r.append([g, voci])
	return r


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE:
			if _finestra != null:
				chiudi_finestra()
			else:
				esci()
			get_viewport().set_input_as_handled()
		elif e.keycode == KEY_S and e.ctrl_pressed:
			if _finestra == null and (_modificato or _vecchio == "") and totale() > 0:
				salva()
			get_viewport().set_input_as_handled()
