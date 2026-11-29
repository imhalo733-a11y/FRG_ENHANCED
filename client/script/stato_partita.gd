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
			for o in dati.get("oggetti", []):
				_sostituisci(o)
		"vista":
			miei = dati.get("giocatori", [])
		"delta":
			for o in dati.get("nuovi", []):
				_sostituisci(o)
			for o in dati.get("modificati", []):
				_aggiorna(o)
			for e in dati.get("eventi", []):
				eventi.append(e)
			if eventi.size() > 40:
				eventi = eventi.slice(eventi.size() - 40)
		"fine":
			fine = dati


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
