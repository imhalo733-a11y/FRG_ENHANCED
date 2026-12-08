## Copia locale della partita, costruita dai messaggi del ponte (protocol/README.md).
## Non conosce le regole di Magic: conserva solo ciò che il motore ha mandato.
class_name StatoPartita
extends RefCounted

## "tipo:id" -> proprietà (Dictionary), con i nomi delle proprietà di Forge
var oggetti: Dictionary = {}
## Giocatori controllati da questo client (vuoto = spettatore)
var miei: Array = []
## Ultimi eventi ricevuti, il più recente in fondo
var eventi: Array = []
var fine: Dictionary = {}
var messaggi_ricevuti := 0
var buchi_nella_numerazione := 0
var _ultimo_n := 0

# --- Fase 4: cosa chiede il motore al giocatore (vuoti se non chiede nulla)
## {giocatore, testo, carta}
var prompt: Dictionary = {}
## {giocatore, ok: {testo, attivo}, annulla: {testo, attivo}, evidenziato}
var pulsanti: Dictionary = {}
## {carte, min, max, bersagli, scelte, agibili}
var selezione: Dictionary = {}
## Richiesta bloccante in attesa di risposta: i dati del messaggio più "tipo" («richiesta» o «assegnaDanno»)
var richiesta: Dictionary = {}
## Il motore aspetta l'avversario (awaitNextInput di Forge)
var in_attesa := false
## Cresce a ogni novità su prompt, pulsanti, selezione o richieste: serve al pilota automatico
var versione_richieste := 0
var azioni_non_valide := 0
var ultima_azione_non_valida_ms := 0
## Messaggi informativi di Forge, il più recente in fondo: {testo, titolo, errore}
var avvisi: Array = []
var richieste_non_gestite: Array = []

# --- Controllo delle informazioni nascoste, messaggio per messaggio (requisito, AGENTS.md)
var fughe := 0
var prima_fuga := ""


func applica(m: Dictionary) -> void:
	var n := int(m.get("n", 0))
	if _ultimo_n != 0 and n != _ultimo_n + 1:
		buchi_nella_numerazione += 1
	_ultimo_n = n
	messaggi_ricevuti += 1
	var dati: Dictionary = m.get("dati", {})
	match String(m.get("tipo", "")):
		"statoCompleto":
			oggetti.clear()
			eventi.clear()
			fine = {}
			_azzera_richieste()
			for o in dati.get("oggetti", []):
				_sostituisci(o)
			_controlla_fughe(dati.get("oggetti", []))
		"vista":
			miei = dati.get("giocatori", [])
		"delta":
			for o in dati.get("nuovi", []):
				_sostituisci(o)
			for o in dati.get("modificati", []):
				_aggiorna(o)
			_controlla_fughe(dati.get("nuovi", []))
			_controlla_fughe(dati.get("modificati", []))
			for e in dati.get("eventi", []):
				eventi.append(e)
			if eventi.size() > 40:
				eventi = eventi.slice(eventi.size() - 40)
		"fine":
			fine = dati
			_azzera_richieste()
		"prompt":
			prompt = dati
			in_attesa = false
			versione_richieste += 1
		"pulsanti":
			pulsanti = dati
			in_attesa = false
			versione_richieste += 1
		"selezione":
			selezione = dati
			versione_richieste += 1
		"attesa":
			in_attesa = true
			versione_richieste += 1
		"richiesta", "assegnaDanno":
			richiesta = dati.duplicate()
			richiesta["tipo"] = m.get("tipo")
			versione_richieste += 1
		"azioneNonValida":
			azioni_non_valide += 1
			ultima_azione_non_valida_ms = Time.get_ticks_msec()
			versione_richieste += 1
		"messaggio":
			avvisi.append(dati)
		"richiestaNonGestita":
			richieste_non_gestite.append(String(dati.get("metodo", "?")))


func _azzera_richieste() -> void:
	prompt = {}
	pulsanti = {}
	selezione = {}
	richiesta = {}
	in_attesa = false
	versione_richieste += 1


## Il client ha risposto: la richiesta non è più in attesa.
func richiesta_risposta() -> void:
	richiesta = {}
	versione_richieste += 1


## Le carte che questo client non deve conoscere: tutti i grimori, e le mani dei giocatori che non controlla.
func nascosta_per_me(id_carta: int) -> bool:
	var c := carta(id_carta)
	# Forge può far guardare una carta nascosta (cercare nel grimorio, carte rivelate):
	# lo dice la proprietà PlayerMayLook, con i giocatori che possono guardarla
	var possono: Variant = c.get("PlayerMayLook")
	if possono is Array:
		for g in miei:
			for x in possono:
				if int(x) == int(g):
					return false
	var zona_carta := _parola(c.get("Zone"))
	if zona_carta == "Library":
		return true
	if zona_carta == "Hand":
		var proprietario: Variant = c.get("Owner")
		if proprietario == null:
			return true
		# I numeri del JSON arrivano come decimali: si confrontano come interi
		for g in miei:
			if int(g) == int(proprietario):
				return false
		return true
	return false


func _controlla_fughe(elenco: Array) -> void:
	for o in elenco:
		var tipo := String(o.get("tipo", ""))
		var id := int(o.get("id", 0))
		var p: Dictionary = o.get("proprieta", {})
		if tipo == "carta" and nascosta_per_me(id) and (p.has("Name") or p.has("OracleName")):
			_fuga("carta %d (%s) con il nome" % [id, _parola(carta(id).get("Zone"))])
		elif tipo == "statoCarta" and nascosta_per_me(int(floor(id / 16.0))):
			_fuga("stato della carta %d (%s)" % [int(floor(id / 16.0)), _parola(carta(int(floor(id / 16.0))).get("Zone"))])


func _fuga(descrizione: String) -> void:
	fughe += 1
	if prima_fuga == "":
		prima_fuga = descrizione
		push_error("Informazione nascosta ricevuta: " + descrizione)


static func _parola(v: Variant) -> String:
	return "" if v == null else str(v)


func _chiave(o: Dictionary) -> String:
	return "%s:%d" % [o.get("tipo", "?"), int(o.get("id", 0))]


## Un oggetto «nuovo» sostituisce per intero quello che il client sapeva (protocol/README.md).
func _sostituisci(o: Dictionary) -> void:
	oggetti[_chiave(o)] = (o.get("proprieta", {}) as Dictionary).duplicate()


func _aggiorna(o: Dictionary) -> void:
	var k := _chiave(o)
	if not oggetti.has(k):
		oggetti[k] = {}
	var p: Dictionary = oggetti[k]
	var nuove: Dictionary = o.get("proprieta", {})
	for nome in nuove:
		p[nome] = nuove[nome]


func prendi(tipo: String, id: int) -> Dictionary:
	return oggetti.get("%s:%d" % [tipo, id], {})


func partita() -> Dictionary:
	for k in oggetti:
		if String(k).begins_with("partita:"):
			return oggetti[k]
	return {}


func giocatori() -> Array:
	var r: Array = []
	for id in partita().get("Players", []):
		r.append(int(id))
	return r


func giocatore(id: int) -> Dictionary:
	return prendi("giocatore", id)


func carta(id: int) -> Dictionary:
	return prendi("carta", id)


## Lo stato visibile di una carta: id = idCarta × 16 + CurrentState. Vuoto se la carta è coperta.
func stato_carta(id: int) -> Dictionary:
	var c := carta(id)
	if c.get("Nascosta", false):
		return {}
	var s: Variant = c.get("CurrentState", 0)
	var ordine := 0 if s == null else int(s)
	return prendi("statoCarta", id * 16 + ordine)


## Id delle carte di una zona di un giocatore ("Hand", "Library", "Battlefield", "Graveyard", "Exile", "Command").
func zona(id_giocatore: int, nome: String) -> Array:
	var r: Array = []
	var elenco: Variant = giocatore(id_giocatore).get(nome, [])
	if elenco is Array:
		for id in elenco:
			r.append(int(id))
	return r


func pila() -> Array:
	var r: Array = []
	var elenco: Variant = partita().get("Stack", [])
	if elenco is Array:
		for id in elenco:
			r.append(prendi("pila", int(id)))
	return r


func e_finita() -> bool:
	return not fine.is_empty()


## Il giocatore controllato da questo client, o -1 da spettatore.
func io() -> int:
	return -1 if miei.is_empty() else int(miei[0])


## Il motore aspetta una scelta da questo client sul tavolo (prompt con almeno un pulsante attivo).
func tocca_a_me() -> bool:
	if io() < 0 or pulsanti.is_empty() or in_attesa or e_finita():
		return false
	if pulsanti.get("giocatore") == null or int(pulsanti.get("giocatore")) != io():
		return false
	return bool(pulsanti.get("ok", {}).get("attivo", false)) or bool(pulsanti.get("annulla", {}).get("attivo", false))


func in_selezione(chiave: String, id: int) -> bool:
	for x in selezione.get(chiave, []):
		if typeof(x) == TYPE_DICTIONARY:
			if int(x.get("id", -1)) == id and String(x.get("rif", "")) == "carta":
				return true
		elif int(x) == id:
			return true
	return false


func giocatore_in_selezione(chiave: String, id: int) -> bool:
	for x in selezione.get(chiave, []):
		if typeof(x) == TYPE_DICTIONARY and String(x.get("rif", "")) == "giocatore" and int(x.get("id", -1)) == id:
			return true
	return false


## Riserva di mana di un giocatore: lettera del colore -> quantità (solo quelle maggiori di zero).
func riserva_mana(id_giocatore: int) -> Dictionary:
	const COLORI_MANA := {"1": "W", "2": "U", "4": "B", "8": "R", "16": "G", "32": "C"}
	var r := {}
	var m: Variant = giocatore(id_giocatore).get("Mana")
	if m is Dictionary:
		for k in m:
			if int(m[k]) > 0 and COLORI_MANA.has(String(k)):
				r[COLORI_MANA[String(k)]] = int(m[k])
	return r
