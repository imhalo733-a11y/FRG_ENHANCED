## Editor di un mazzo Commander (Fase 7, Issue #22), come il mockup approvato il 09/12/2026 (canvas, tavola «Editor»).
## È solo la veste grafica: la ricerca è quella dell'editor di Forge, la legalità la decide Forge (messaggio
## «verificaMazzo»), il salvataggio scrive nella cartella dei mazzi Commander di Forge. Qui si tengono solo
## nomi di carte e quantità.
class_name EditorMazzo
extends Control

signal richiesta(tipo: String, dati: Dictionary)
## Torna a «I miei mazzi»; «salvato» è il nome con cui il mazzo è stato salvato ("" se mai salvato).
signal indietro(salvato: String)

const SINISTRA := Rect2(40, 144, 912, 728)
const DESTRA := Rect2(980, 144, 420, 728)
const COLONNE := 8
const CELLA := Vector2(96, 134)
const SPAZIO := Vector2(14, 14)
const TIPI := [["Tutte", ""], ["Creature", "Creature"], ["Istantanei", "Instant"], ["Stregonerie", "Sorcery"],
	["Artefatti", "Artifact"], ["Incantesimi", "Enchantment"], ["Planeswalker", "Planeswalker"], ["Terre", "Land"]]
## Gruppi della lista del mazzo, nell'ordine del mockup; una carta va nel primo gruppo che le corrisponde.
const GRUPPI := [["Creature", "Creature"], ["Planeswalker", "Planeswalker"], ["Istantanei", "Instant"],
	["Stregonerie", "Sorcery"], ["Artefatti", "Artifact"], ["Incantesimi", "Enchantment"], ["Battaglie", "Battle"],
	["Terre", "Land"]]
const NOMI_TIPI := {"Creature": "creature", "Planeswalker": "planeswalker", "Instant": "istantanei",
	"Sorcery": "stregonerie", "Artifact": "artefatti", "Enchantment": "incantesimi", "Battle": "battaglie", "Land": "terre"}
const BASE := ["Plains", "Island", "Swamp", "Mountain", "Forest", "Wastes",
	"Snow-Covered Plains", "Snow-Covered Island", "Snow-Covered Swamp", "Snow-Covered Mountain", "Snow-Covered Forest"]
const TIENI_MS := 450
## La regola della lista incollata (decisa dal responsabile il 16/12/2026), scritta accanto a «Incolla lista».
const NOTA_INCOLLA := "La prima carta della lista è il comandante."
## Da «Copia lista» in poi la banda della legalità lascia questo spazio a destra per i due pulsanti e la nota.
const SPAZIO_LISTA := 300.0

## Gli appunti quando il gioco gira senza finestra (prove della CI): lì Godot non ha appunti veri.
static var _appunti_finti := ""

var illustrazioni: Illustrazioni

var _nome := ""
var _vecchio := ""              # nome sul disco ("" = mai salvato)
var _origine := ""
var _comandanti: Array = []     # [{carta, set, numero}]
var _carte := {}                # nome → {carta, set, numero, quantita}: set e numero sono la versione grafica
var _iniziale := {}             # il mazzo come è arrivato dal ponte, per «Annulla modifiche»
var _modificato := false
var _verifica := {}             # ultima risposta «verifica»
var _da_verificare := false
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
var _barra: Control
var _banda: Control
var _sinistra: Control
var _griglia: Control
var _scorri_griglia: ScrollContainer
var _destra: Control
var _zoom: Control
var _zoom_carta := {}
var _premuta := {}              # carta premuta: {"nome", "ms", "carta", "set"}
var _scorri_mazzo := 0
var _versioni: VersioniCarta     # finestra «Versione di …» aperta


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(1440, 900)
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
		_costruisci()
		_cerca_subito()
	else:
		_nome = nome
		_aperto = false
		_costruisci()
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
			_costruisci()
			_cerca_subito()
		"verifica":
			_verifica = d
			_aggiorna_destra()
			_aggiorna_banda()
		"carte":
			_risultati = d.get("carte", [])
			_totale_risultati = int(d.get("totale", 0))
			_pagina = int(d.get("pagina", 0))
			_aggiorna_sinistra()
		"mazzoSalvato":
			_salvataggio_in_corso = false
			_vecchio = String(d.get("nome", ""))
			_nome = _vecchio
			_origine = "utente"
			_iniziale = d
			_verifica = d
			_modificato = false
			_avviso = "Salvato nella cartella dei mazzi di Forge."
			_costruisci()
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
			_scegli_comandante = _comandanti.is_empty()
			_avviso = "Lista incollata: %d carte. Controlla e salva." % int(d.get("totale", 0))
			_costruisci()
			_cerca_subito()
			_mostra_esito_incolla(d)
		"messaggio":
			_salvataggio_in_corso = false
			if _incolla_in_corso:
				_incolla_in_corso = false
				_finestra("Incolla lista", String(d.get("testo", "")))
				return
			if bool(d.get("esiste", false)):
				_chiedi_sovrascrivi()
			else:
				_avviso = String(d.get("testo", ""))
				_aggiorna_barra()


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
	if p < 0 or p * 60 >= maxi(_totale_risultati, 1):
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
		_cambiato()
		_cerca_subito()
		return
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
	_cerca_subito()
	_aggiorna_destra()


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
	_avviso = "%s: versione %s #%s." % [nome, voce["set"], voce["numero"]]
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
	var lista := _destra.get_node_or_null("lista") if _destra != null else null
	if lista == null or lista.get_child_count() == 0:
		return null
	for r in lista.get_child(0).get_children():
		if String(r.get_meta("nome", "")) == nome:
			return r.get_node_or_null("versione") as Button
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
	_aggiorna_barra()


func salva(sovrascrivi := false) -> void:
	if _salvataggio_in_corso:
		return
	_salvataggio_in_corso = true
	var d := _da_inviare()
	if _vecchio != "":
		d["vecchioNome"] = _vecchio
	if sovrascrivi:
		d["sovrascrivi"] = true
	_avviso = "Salvo…"
	_aggiorna_barra()
	richiesta.emit("salvaMazzo", d)


## «Copia lista»: il mazzo negli appunti come testo, il comandante per primo, poi una carta per riga con la sua versione
## («1 Sol Ring (C21) 263»). Così si incolla in Moxfield, Archidekt, Forge o di nuovo qui con le stesse versioni.
func copia_lista() -> void:
	if _comandanti.is_empty() and _carte.is_empty():
		return
	scrivi_appunti(testo_lista())
	_avviso = "Lista copiata negli appunti (%d carte, comandante per primo)." % totale()
	_aggiorna_barra()


## «Incolla lista»: legge gli appunti (o «testo», per le prove) e chiede al ponte di riconoscere le carte.
func incolla_lista(testo := "") -> void:
	if not _aperto or _incolla_in_corso:
		return
	if testo == "":
		testo = leggi_appunti()
	if testo.strip_edges() == "":
		_finestra("Incolla lista", "Gli appunti sono vuoti. Copia la lista del mazzo (una carta per riga, per esempio «1 Sol Ring»), poi premi di nuovo «Incolla lista».\n\n" + NOTA_INCOLLA)
		return
	_incolla_in_corso = true
	_avviso = "Leggo la lista…"
	_aggiorna_barra()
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
	_verifica = _iniziale
	_avviso = ""
	_costruisci()
	_cerca_subito()


func esci() -> void:
	if not _modificato:
		indietro.emit(_vecchio)
		return
	var c := ConfirmationDialog.new()
	c.title = "Modifiche non salvate"
	c.dialog_text = "Esci senza salvare? Le modifiche a «%s» si perdono." % _nome
	c.ok_button_text = "Esci senza salvare"
	c.cancel_button_text = "Resta"
	c.confirmed.connect(func() -> void: indietro.emit(_vecchio))
	add_child(c)
	c.popup_centered()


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


## L'ultima lista incollata come l'ha letta il ponte: «comandanteDa», «nonRiconosciute», «fuori».
func ultimo_incolla() -> Dictionary:
	return _ultimo_incolla


## La finestra con l'esito dell'incolla (o un avviso) è aperta.
func finestra_aperta() -> AcceptDialog:
	return get_node_or_null("finestra_lista") as AcceptDialog


## La cella del catalogo con questa carta, se è nella pagina (per i clic veri della prova).
func cella_catalogo(nome: String) -> Control:
	if _griglia != null:
		for cella in _griglia.get_children():
			if String(cella.get_meta("nome", "")) == nome:
				return cella
	return null


## Il pulsante «+» o «−» della riga di questa carta nella lista del mazzo (per i clic veri della prova).
func pulsante_riga(nome: String, piu: bool) -> Button:
	var lista := _destra.get_node_or_null("lista") if _destra != null else null
	if lista == null or lista.get_child_count() == 0:
		return null
	for r in lista.get_child(0).get_children():
		if String(r.get_meta("nome", "")) == nome:
			return r.get_node_or_null("piu" if piu else "meno")
	return null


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


## «36 terre · 28 creature · …», dai numeri delle statistiche del ponte.
static func riassunto_tipi(tipi: Dictionary) -> String:
	var parti: Array = []
	var ordine := ["Land", "Creature", "Artifact", "Instant", "Sorcery", "Enchantment", "Planeswalker", "Battle"]
	for t in ordine:
		var n := int(tipi.get(t, 0))
		if n > 0:
			parti.append("%d %s" % [n, NOMI_TIPI[t]])
	return " · ".join(PackedStringArray(parti))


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
	_da_verificare = true
	_attesa_verifica = 0.35
	_aggiorna_destra()
	_aggiorna_barra()
	_aggiorna_quantita_catalogo()


func _process(delta: float) -> void:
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

func _costruisci() -> void:
	for f in get_children():
		f.queue_free()
	_zoom = null
	_versioni = null
	var sfondo := ColorRect.new()
	sfondo.color = Ui.SFONDO
	sfondo.size = size
	add_child(sfondo)
	# Fase 8: il legno del tavolo di casa, come sotto la partita
	var legno := Casa.legno()
	legno.size = size
	add_child(legno)
	_barra = Control.new()
	add_child(_barra)
	_banda = Control.new()
	add_child(_banda)
	_sinistra = Control.new()
	_sinistra.position = SINISTRA.position
	_sinistra.size = SINISTRA.size
	add_child(_sinistra)
	_destra = Control.new()
	_destra.position = DESTRA.position
	_destra.size = DESTRA.size
	add_child(_destra)
	_aggiorna_barra()
	_aggiorna_banda()
	_costruisci_sinistra()
	_aggiorna_destra()


func _aggiorna_barra() -> void:
	if _barra == null:
		return
	for f in _barra.get_children():
		f.queue_free()
	var torna := Ui.pillola("‹ I miei mazzi")
	torna.name = "torna_ai_mazzi"
	torna.position = Vector2(40, 28)
	torna.pressed.connect(esci)
	_barra.add_child(torna)
	var etichetta := Ui.testo("Nome", 13, Ui.TESTO_SPENTO)
	etichetta.position = Vector2(torna.position.x + torna.size.x + 16, 40)
	_barra.add_child(etichetta)
	_campo_nome = Ui.campo("Nome del mazzo", Rect2(etichetta.position.x + 46, 30, 320, 40), 20)
	_campo_nome.name = "nome_mazzo"
	_campo_nome.max_length = 60
	_campo_nome.text = _nome
	_campo_nome.editable = _aperto
	_campo_nome.text_changed.connect(rinomina)
	_barra.add_child(_campo_nome)

	var salva_b := Ui.pillola("Salva", "oro")
	salva_b.name = "salva"
	salva_b.position = Vector2(1400 - salva_b.size.x, 28)
	salva_b.disabled = not _aperto or _salvataggio_in_corso or (not _modificato and _vecchio != "")
	salva_b.pressed.connect(func() -> void: salva())
	_barra.add_child(salva_b)
	var annulla := Ui.pillola("Annulla modifiche")
	annulla.name = "annulla_modifiche"
	annulla.position = Vector2(salva_b.position.x - 10 - annulla.size.x, 28)
	annulla.disabled = not _modificato or not _aperto
	annulla.pressed.connect(annulla_modifiche)
	_barra.add_child(annulla)
	var stato := "Modifiche non salvate" if _modificato else ("Salvato" if _vecchio != "" else "")
	if _avviso != "" and not (_modificato and _avviso.begins_with("Salvato")):
		stato = _avviso
	var s := Ui.testo(stato, 13, Ui.AMBRA_TESTO if _avviso != "" and not _avviso.begins_with("Salv") else Ui.TESTO_CHIARO)
	var spazio := annulla.position.x - 16 - (_campo_nome.position.x + _campo_nome.size.x + 16)
	s.position = Vector2(_campo_nome.position.x + _campo_nome.size.x + 16, 30)
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s.size = Vector2(spazio, 40)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	s.max_lines_visible = 2
	_barra.add_child(s)
	s.size = Vector2(spazio, 40)


func _aggiorna_banda() -> void:
	if _banda == null:
		return
	for f in _banda.get_children():
		f.queue_free()
	if not _aperto:
		var l := Ui.testo("Apro «%s»…" % _nome, 15, Ui.TESTO_CHIARO)
		l.position = Vector2(40, 92)
		_banda.add_child(l)
		return
	_metti_pulsanti_lista()
	if _verifica.is_empty() and _comandanti.is_empty() and _carte.is_empty():
		var vuoto := Ui.pannello(Rect2(40, 84, 1360 - SPAZIO_LISTA, 44), Ui.PANNELLO_CHIARO, Ui.BORDO, 10)
		_banda.add_child(vuoto)
		var l := Ui.testo("Mazzo nuovo: scegli il comandante dal catalogo e aggiungi le altre 99 carte, oppure incolla una lista.", 14, Ui.TESTO_CHIARO)
		l.position = Vector2(56, 96)
		_banda.add_child(l)
		return
	var problema := problema()
	var ok := problema == "" and not _verifica.is_empty()
	var p := Ui.pannello(Rect2(40, 84, 1360 - SPAZIO_LISTA, 44), Ui.VERDE_FONDO if ok else Ui.AMBRA_FONDO,
		Stile.VERDE_BORDO if ok else Ui.AMBRA_BORDO, 10)
	p.name = "legalita"
	_banda.add_child(p)
	var testo := "Pronto per giocare: Forge accetta il mazzo in Commander."
	if not ok:
		var righe := problema.split("\n")
		testo = righe[0]
		if righe.size() > 1:
			testo += " " + ", ".join(PackedStringArray(Array(righe.slice(1, 4)).map(func(r: String) -> String: return r.trim_prefix("– "))))
			if righe.size() > 4:
				testo += " e altre %d" % (righe.size() - 4)
		testo += "  Si salva lo stesso, come in Forge."
	var l := Ui.testo(testo, 14, Ui.VERDE_TESTO if ok else Stile.AMBRA_TESTO_CHIARO, true)
	l.position = Vector2(56, 84)
	l.size = Vector2(1330 - SPAZIO_LISTA, 44)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_banda.add_child(l)


## «Copia lista» e «Incolla lista» a destra della banda, con la regola del comandante scritta sotto (Issue #97).
func _metti_pulsanti_lista() -> void:
	var incolla := Ui.pillola("Incolla lista", "", 13, 30)
	incolla.name = "incolla_lista"
	incolla.position = Vector2(1400 - incolla.size.x, 84)
	incolla.disabled = not _aperto or _incolla_in_corso
	incolla.tooltip_text = "Crea il mazzo da una lista copiata (Moxfield, Archidekt, Forge…). " + NOTA_INCOLLA
	incolla.pressed.connect(func() -> void: incolla_lista())
	_banda.add_child(incolla)
	var copia := Ui.pillola("Copia lista", "", 13, 30)
	copia.name = "copia_lista"
	copia.position = Vector2(incolla.position.x - 8 - copia.size.x, 84)
	copia.disabled = not _aperto or (_comandanti.is_empty() and _carte.is_empty())
	copia.tooltip_text = "Copia il mazzo negli appunti, una carta per riga, comandante per primo."
	copia.pressed.connect(copia_lista)
	_banda.add_child(copia)
	var nota := Ui.testo(NOTA_INCOLLA, 12, Ui.TESTO_CHIARO)
	nota.name = "nota_incolla"
	# Allineata a destra a mano: la misura di una Label fuori dall'albero resta quella del testo
	nota.position = Vector2(1400 - Ui.larghezza(NOTA_INCOLLA, 12), 116)
	_banda.add_child(nota)


## Dopo l'incolla: le righe che Forge non riconosce e le carte lasciate fuori, per nome (mai scartate in silenzio).
func _mostra_esito_incolla(d: Dictionary) -> void:
	var nr: Array = d.get("nonRiconosciute", [])
	var fuori: Array = d.get("fuori", [])
	var da := String(d.get("comandanteDa", "prima"))
	if nr.is_empty() and fuori.is_empty() and da != "ultima":
		return
	var parti: Array = []
	if da == "ultima":
		parti.append("La prima carta della lista non può essere un comandante: ho preso l'ultima, «%s». Se non è lui, premi «Cambia»." % ", ".join(PackedStringArray(comandanti())))
	if not nr.is_empty():
		parti.append("Forge non riconosce %s, quindi non %s nel mazzo:\n%s" % [
			"questa riga" if nr.size() == 1 else "queste %d righe" % nr.size(), "è" if nr.size() == 1 else "sono", _elenco(nr)])
	if not fuori.is_empty():
		parti.append("Queste carte erano nella riserva (Sideboard o simili), che in Commander non si usa, e restano fuori dal mazzo:\n" + _elenco(fuori))
	_finestra("Lista incollata", "\n\n".join(PackedStringArray(parti)))


static func _elenco(nomi: Array) -> String:
	var righe: Array = []
	for n in nomi.slice(0, 15):
		righe.append("– " + String(n))
	if nomi.size() > 15:
		righe.append("…e altre %d" % (nomi.size() - 15))
	return "\n".join(PackedStringArray(righe))


func _finestra(titolo: String, testo: String) -> void:
	var vecchia := get_node_or_null("finestra_lista")
	if vecchia != null:
		remove_child(vecchia)
		vecchia.queue_free()
	var f := AcceptDialog.new()
	f.name = "finestra_lista"
	f.title = titolo
	f.dialog_text = testo
	f.ok_button_text = "Ho capito"
	f.dialog_autowrap = true
	f.min_size = Vector2i(560, 0)
	add_child(f)
	f.popup_centered()


func _costruisci_sinistra() -> void:
	for f in _sinistra.get_children():
		f.queue_free()
	_campo_cerca = Ui.campo("Cerca nel nome, nel tipo o nel testo (come in Forge: and, or, not)", Rect2(0, 0, 470, 40), 14)
	_campo_cerca.name = "cerca_carte"
	_campo_cerca.text = _testo
	_campo_cerca.text_changed.connect(func(t: String) -> void:
		_testo = t
		_attesa_ricerca = 0.35)
	_campo_cerca.text_submitted.connect(func(_t: String) -> void: _cerca_subito())
	_sinistra.add_child(_campo_cerca)
	var conta := Ui.testo("", 13, Ui.TESTO_SPENTO)
	conta.name = "conta"
	conta.position = Vector2(0, SINISTRA.size.y - 56)
	conta.size = Vector2(SINISTRA.size.x - 220, 18)
	conta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_sinistra.add_child(conta)
	var filtri := Control.new()
	filtri.name = "filtri"
	filtri.position = Vector2(0, 50)
	_sinistra.add_child(filtri)
	_scorri_griglia = ScrollContainer.new()
	_scorri_griglia.position = Vector2(0, 100)
	_scorri_griglia.size = Vector2(SINISTRA.size.x, SINISTRA.size.y - 162)
	_scorri_griglia.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sinistra.add_child(_scorri_griglia)
	_griglia = Control.new()
	_scorri_griglia.add_child(_griglia)
	var piede := Control.new()
	piede.name = "piede"
	piede.position = Vector2(0, SINISTRA.size.y - 32)
	_sinistra.add_child(piede)
	_aggiorna_sinistra()


func _aggiorna_sinistra() -> void:
	if _sinistra == null or _griglia == null:
		return
	var conta: Label = _sinistra.get_node("conta")
	var filtri: Control = _sinistra.get_node("filtri")
	var piede: Control = _sinistra.get_node("piede")
	for f in filtri.get_children() + piede.get_children() + _griglia.get_children():
		f.queue_free()
	var dove := ""
	if _scegli_comandante:
		dove = "solo chi può essere comandante"
	elif not _comandanti.is_empty():
		dove = "solo i colori di " + String(_comandanti[0]["carta"].get("Name", "")).split(",")[0]
	conta.text = ("%d carte" % _totale_risultati if _totale_risultati >= 0 else "Cerco…") + (" · " + dove if dove != "" else "")

	var costi := Control.new()
	costi.position = Vector2(486, -50)
	filtri.add_child(costi)
	var x := 0.0
	for t in TIPI:
		var b := Ui.pillola(String(t[0]), "acceso" if _tipo == String(t[1]) else "", 13, 32)
		b.position = Vector2(x, 0)
		var tipo := String(t[1])
		b.pressed.connect(func() -> void: scegli_tipo(tipo))
		filtri.add_child(b)
		x += b.size.x + 6
	var cl := Ui.testo("Costo", 13, Ui.TESTO_SPENTO)
	cl.position = Vector2(0, 11)
	costi.add_child(cl)
	x = 46.0
	for k in 8:
		var b := Ui.tondo("7+" if k == 7 else str(k), 40)
		if _costo == k:
			var acceso := Ui.pillola("", "acceso", 14, 40)
			for n in ["normal", "hover", "pressed"]:
				var st := (acceso.get_theme_stylebox(n) as StyleBoxFlat).duplicate()
				st.content_margin_left = 0
				st.content_margin_right = 0
				b.add_theme_stylebox_override(n, st)
			for n in ["font_color", "font_hover_color", "font_pressed_color"]:
				b.add_theme_color_override(n, Ui.INCHIOSTRO)
			acceso.free()
		b.position = Vector2(x, 0)
		var costo := k
		b.pressed.connect(func() -> void: scegli_costo(costo))
		costi.add_child(b)
		x += 44

	if illustrazioni != null:
		illustrazioni.svuota_coda()
	var k := 0
	for c in _risultati:
		var cella := _cella(c)
		cella.position = Vector2((k % COLONNE) * (CELLA.x + SPAZIO.x), (k / COLONNE) * (CELLA.y + SPAZIO.y) + 6)
		_griglia.add_child(cella)
		k += 1
	var righe := int(ceil(float(k) / COLONNE))
	_griglia.custom_minimum_size = Vector2(SINISTRA.size.x - 14, righe * (CELLA.y + SPAZIO.y) + 6)
	_scorri_griglia.scroll_vertical = 0
	if _risultati.is_empty() and _totale_risultati == 0:
		var l := Ui.testo("Nessuna carta: prova con meno parole o togli un filtro.", 14, Ui.TESTO_CHIARO)
		l.position = Vector2(0, 10)
		_griglia.add_child(l)

	var aiuto := "Clic: scegli il comandante" if _scegli_comandante else "Clic: aggiungi · Maiusc+clic: 10 terre base · tasto destro: togli"
	var a := Ui.testo(aiuto + " · tieni premuto: ingrandisci", 12, Ui.TESTO_SPENTO)
	a.position = Vector2(0, 8)
	piede.add_child(a)
	var pagine := maxi(1, int(ceil(float(maxi(_totale_risultati, 0)) / 60.0)))
	var prima := Ui.pillola("‹", "", 13, 28)
	prima.position = Vector2(SINISTRA.size.x - 200, 2)
	prima.disabled = _pagina <= 0
	prima.pressed.connect(func() -> void: pagina(_pagina - 1))
	piede.add_child(prima)
	var pl := Ui.testo("pagina %d di %d" % [_pagina + 1, pagine], 12, Ui.TESTO_SPENTO)
	pl.position = Vector2(SINISTRA.size.x - 160, 2)
	pl.size = Vector2(120, 28)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	piede.add_child(pl)
	var dopo := Ui.pillola("›", "", 13, 28)
	dopo.name = "pagina_dopo"
	dopo.position = Vector2(SINISTRA.size.x - 36, 2)
	dopo.disabled = _pagina + 1 >= pagine
	dopo.pressed.connect(func() -> void: pagina(_pagina + 1))
	piede.add_child(dopo)


func _cella(c: Dictionary) -> Control:
	var nome := String(c.get("Name", ""))
	var b := Control.new()
	b.size = CELLA
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.set_meta("nome", nome)
	b.set_meta("percorso", String(c.get("Scryfall", "")))
	b.add_child(_vista(c))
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


## Il numero dorato: quante copie di questa carta ci sono già nel mazzo.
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
	var p := Ui.pannello(Rect2(CELLA.x - 32, 62, 26, 24), Ui.ORO, Ui.INCHIOSTRO, 12)
	p.name = "quantita"
	var l := Ui.testo(str(q), 13, Ui.INCHIOSTRO, true)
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
	# Ritaglio o carta intera: le celle ricordano il percorso del ritaglio
	var percorso := arrivata.replace("version=normal", "version=art_crop")
	if _zoom != null and is_instance_valid(_zoom) and not _zoom.has_meta("intera") \
			and String(_zoom_carta.get("Scryfall", "")) == percorso:
		_mostra_zoom(_zoom_carta)
	for cella in _griglia.get_children():
		if cella.has_meta("percorso") and String(cella.get_meta("percorso")) == percorso:
			for figlio in cella.get_children():
				if figlio.name != "quantita":
					figlio.queue_free()
			var carta := {}
			for c in _risultati:
				if String(c.get("Scryfall", "")) == percorso:
					carta = c
			var vista := _vista(carta)
			cella.add_child(vista)
			cella.move_child(vista, 0)
	for c in _comandanti:
		if String(c["carta"].get("Scryfall", "")) == percorso:
			_aggiorna_destra()


func _mostra_zoom(c: Dictionary) -> void:
	_togli_zoom()
	_zoom_carta = c
	_zoom = CartaVista.dettaglio(c, false)
	_zoom.position = Vector2(SINISTRA.position.x + SINISTRA.size.x / 2.0 - CartaVista.DETTAGLIO.x / 2.0, 250)
	_zoom.z_index = 10
	add_child(_zoom)


func _togli_zoom() -> void:
	if _zoom != null:
		_zoom.queue_free()
		_zoom = null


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
	_destra.add_child(Ui.pannello(Rect2(Vector2.ZERO, DESTRA.size)))
	var l := Ui.testo("Il mazzo", 13, Ui.TESTO_CHIARO, true)
	l.position = Vector2(16, 14)
	_destra.add_child(l)
	var n := totale()
	var conto := Ui.testo("%d / 100" % n, 20, Ui.VERDE_TESTO if n == 100 and problema() == "" else Ui.AMBRA_TESTO, true)
	conto.name = "conto"
	conto.position = Vector2(DESTRA.size.x - 16 - 120, 8)
	conto.size = Vector2(120, 28)
	conto.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_destra.add_child(conto)

	# Comandante, in evidenza come nel mockup
	var y := 44.0
	var riquadri: Array = _comandanti if not _comandanti.is_empty() else [{}]
	for k in riquadri.size():
		var c: Dictionary = riquadri[k].get("carta", {})
		var r := Ui.pannello(Rect2(16, y, DESTRA.size.x - 32, 64), Ui.PANNELLO_CHIARO, Ui.ORO if _scegli_comandante else Ui.ORO_SCURO, 10)
		r.add_theme_stylebox_override("panel", Ui.stile(Ui.PANNELLO_CHIARO, Ui.ORO if _scegli_comandante else Ui.ORO_SCURO, 10, 2))
		_destra.add_child(r)
		var arte := Ui.pannello(Rect2(26, y + 8, 64, 48), CartaVista.colore_di(c).darkened(0.5), Color.TRANSPARENT, 5)
		arte.clip_contents = true
		_destra.add_child(arte)
		var t: Texture2D = illustrazioni.trama(String(c.get("Scryfall", ""))) if illustrazioni != null and not c.is_empty() else null
		if t != null:
			var tr := TextureRect.new()
			tr.texture = t
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr.size = arte.size
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			arte.add_child(tr)
		var et := Ui.testo("Comandante" if riquadri.size() == 1 else "Comandante %d" % (k + 1), 11, Ui.ORO, true)
		et.position = Vector2(102, y + 8)
		_destra.add_child(et)
		var nome := Ui.testo(String(c.get("Name", "Scegli dal catalogo a sinistra")), 14, Ui.TESTO if not c.is_empty() else Ui.TESTO_GRIGIO, true)
		nome.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nome.position = Vector2(102, y + 24)
		nome.size = Vector2(DESTRA.size.x - 210, 20)
		_destra.add_child(nome)
		if not c.is_empty():
			var colori := String(_verifica.get("colori", "")) if not _verifica.is_empty() else ""
			var icone := Mana.icone(c.get("ManaCost"), 13.0)
			icone.position = Vector2(102, y + 44)
			_destra.add_child(icone)
			var sotto := Ui.testo("identità " + Ui.nomi_colori(colori), 12, Ui.TESTO_SPENTO)
			sotto.position = Vector2(102 + icone.size.x + (6 if icone.size.x > 0 else 0), y + 42)
			_destra.add_child(sotto)
		if not c.is_empty():
			var tag := _sigla(riquadri[k])
			tag.name = "versione_comandante_%d" % k
			tag.position = Vector2(DESTRA.size.x - 26 - tag.size.x, y + 40)
			_destra.add_child(tag)
		if k == 0:
			var cambia := Ui.pillola("Annulla" if _scegli_comandante and not _comandanti.is_empty() else "Cambia", "", 12, 30)
			cambia.name = "cambia_comandante"
			cambia.position = Vector2(DESTRA.size.x - 26 - cambia.size.x, y + 6)
			cambia.disabled = _comandanti.is_empty()
			cambia.pressed.connect(cambia_comandante)
			_destra.add_child(cambia)
		y += 72

	var scorri := ScrollContainer.new()
	scorri.name = "lista"
	scorri.position = Vector2(8, y + 4)
	scorri.size = Vector2(DESTRA.size.x - 16, DESTRA.size.y - y - 4 - 96)
	scorri.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_destra.add_child(scorri)
	var lista := VBoxContainer.new()
	lista.custom_minimum_size.x = scorri.size.x - 12
	lista.add_theme_constant_override("separation", 0)
	scorri.add_child(lista)
	var fuori := _colpevoli()
	var gruppi := _gruppi()
	for g in gruppi:
		var voci: Array = g[1]
		var quante := 0
		for v in voci:
			quante += int(v["quantita"])
		var titolo := Ui.testo("%s (%d)" % [g[0], quante], 12, Ui.TESTO_SPENTO, true)
		titolo.custom_minimum_size = Vector2(0, 26)
		titolo.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		lista.add_child(titolo)
		for v in voci:
			lista.add_child(_riga(v, fuori.has(String(v["carta"].get("Name", "")))))
	if gruppi.is_empty():
		var vuoto := Ui.testo("Ancora nessuna carta oltre al comandante.", 13, Ui.TESTO_GRIGIO)
		vuoto.custom_minimum_size = Vector2(0, 30)
		lista.add_child(vuoto)
	scorri.set_deferred("scroll_vertical", _scorri_mazzo)

	var stat: Dictionary = _verifica.get("statistiche", {})
	var linea := ColorRect.new()
	linea.color = Ui.BORDO
	linea.position = Vector2(16, DESTRA.size.y - 90)
	linea.size = Vector2(DESTRA.size.x - 32, 1)
	_destra.add_child(linea)
	var curva := Ui.Curva.new()
	curva.colore = Ui.PALLINI.get(String(_verifica.get("colori", "")), Ui.ORO) if String(_verifica.get("colori", "")).length() == 1 else Ui.ORO
	curva.valori = stat.get("curva", [])
	curva.position = Vector2(13, DESTRA.size.y - 80)
	curva.size = Vector2(DESTRA.size.x - 26, 52)
	curva.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_destra.add_child(curva)
	var cl := Ui.testo("Curva di mana 0 → 7+", 12, Ui.TESTO_SPENTO)
	cl.position = Vector2(16, DESTRA.size.y - 24)
	_destra.add_child(cl)
	var medio := _costo_medio(stat.get("curva", []))
	if medio != "":
		var ml := Ui.testo("costo medio " + medio, 12, Ui.TESTO_SPENTO)
		ml.position = Vector2(DESTRA.size.x - 16 - 140, DESTRA.size.y - 24)
		ml.size = Vector2(140, 18)
		ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_destra.add_child(ml)


func _riga(v: Dictionary, fuori: bool) -> Control:
	var carta: Dictionary = v["carta"]
	var nome := String(carta.get("Name", ""))
	var r := Control.new()
	r.custom_minimum_size = Vector2(0, 26)
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	r.tooltip_text = nome
	r.set_meta("nome", nome)
	var colore := Ui.ROSSO_TESTO if fuori else Ui.TESTO
	var q := Ui.testo(str(v["quantita"]), 13, Ui.ORO if not fuori else Ui.ROSSO_TESTO, true)
	q.position = Vector2(6, 3)
	q.size = Vector2(26, 20)
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.add_child(q)
	var n := Ui.testo(nome + ("  · fuori dai colori" if fuori else ""), 13, colore)
	# Prima il taglio, poi la misura: al contrario la misura resta quella del nome intero e i nomi lunghi finivano
	# sotto la sigla del set
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.position = Vector2(40, 3)
	n.size = Vector2(170, 20)
	r.add_child(n)
	# La sigla del set della versione in uso: un clic apre la scelta della versione grafica
	var tag := _sigla(v)
	tag.name = "versione"
	tag.position = Vector2(214, 3)
	r.add_child(tag)
	var costo := Mana.icone(carta.get("ManaCost"), 14.0, 52.0)
	costo.position = Vector2(322 - costo.size.x, 6 + (14.0 - costo.size.y) / 2.0)
	r.add_child(costo)
	var meno := Ui.tondo("−", 22)
	meno.name = "meno"
	meno.position = Vector2(330, 2)
	meno.tooltip_text = "Togli"
	meno.pressed.connect(func() -> void: togli(nome))
	r.add_child(meno)
	var piu := Ui.tondo("+", 22)
	piu.name = "piu"
	piu.position = Vector2(358, 2)
	piu.tooltip_text = "Aggiungi"
	piu.pressed.connect(func() -> void: aggiungi(carta))
	r.add_child(piu)
	return r


## Pulsantino con la sigla del set («C21 ▾»): apre la finestra delle versioni di quella carta.
## La scritta è un'etichetta dentro il pulsante: scritta nel pulsante, con i caratteri del progetto, lo faceva alto
## più di 30 pixel e usciva dalle righe del mazzo, alte 26 (come i «−» e «+», vedi Ui.tondo).
func _sigla(voce: Dictionary) -> Button:
	var nome := String(voce.get("carta", {}).get("Name", ""))
	var s := String(voce.get("set", ""))
	var t := (s if s != "" else "Versione") + " ▾"
	var b := Ui.pillola("", "", 11, 20)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var x := (b.get_theme_stylebox(st) as StyleBoxFlat).duplicate()
		x.content_margin_left = 0
		x.content_margin_right = 0
		x.content_margin_top = 0
		x.content_margin_bottom = 0
		b.add_theme_stylebox_override(st, x)
	var lato := Vector2(minf(Ui.larghezza(t, 11) + 14.0, 58.0), 20)
	var l := Ui.testo(t, 11, Ui.TESTO, true)
	l.name = "sigla"
	l.size = lato
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	b.add_child(l)
	b.size = lato
	b.ready.connect(func() -> void: b.size = lato, CONNECT_ONE_SHOT)
	b.tooltip_text = "Cambia la versione di " + nome
	b.pressed.connect(func() -> void: versioni(nome))
	return b


## Le carte nominate nel problema di Forge (righe «– Nome»): si colorano di rosso nella lista.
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


func _costo_medio(curva: Array) -> String:
	var n := 0
	var somma := 0
	for k in curva.size():
		n += int(curva[k])
		somma += int(curva[k]) * k
	if n == 0:
		return ""
	return ("%.1f" % (float(somma) / n)).replace(".", ",")


func _chiedi_sovrascrivi() -> void:
	var c := ConfirmationDialog.new()
	c.title = "Nome già usato"
	c.dialog_text = "Hai già un mazzo «%s». Lo sostituisci con questo?" % _nome
	c.ok_button_text = "Sostituisci"
	c.cancel_button_text = "Cambio nome"
	c.confirmed.connect(func() -> void: salva(true))
	c.canceled.connect(func() -> void:
		_avviso = "Scegli un altro nome e salva di nuovo."
		_aggiorna_barra())
	add_child(c)
	c.popup_centered()


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE:
			esci()
			get_viewport().set_input_as_handled()
		elif e.keycode == KEY_S and e.ctrl_pressed:
			salva()
			get_viewport().set_input_as_handled()
