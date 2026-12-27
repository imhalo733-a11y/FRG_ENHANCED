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
## Le carte che puoi giocare dall'esilio, dal ponte: id → scadenza («questoTurno», «ancheProssimoTurno»,
## «finoAlProssimoTurno» o vuota)
var dall_esilio: Dictionary = {}
## Richiesta bloccante in attesa di risposta: i dati del messaggio più "tipo" («richiesta», «assegnaDanno» o «dividi»)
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
	if not m.has("n"):
		# «tavolo» (Fase 9): non parla della partita, che per ogni persona ricomincia a numerare da 1
		_ultimo_n = 0
		messaggi_ricevuti += 1
		return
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
			dall_esilio = {}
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
		"dallEsilio":
			dall_esilio = {}
			for g in dati.get("giocabili", []):
				dall_esilio[int(g.get("carta", -1))] = String(g.get("scadenza", ""))
		"attesa":
			in_attesa = true
			versione_richieste += 1
		"richiesta", "assegnaDanno", "dividi":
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


var _chiave_partita := ""  # la si cerca una volta sola: partita() si chiama centinaia di volte a ogni ridisegno


func partita() -> Dictionary:
	if oggetti.has(_chiave_partita):
		return oggetti[_chiave_partita]
	for k in oggetti:
		if String(k).begins_with("partita:"):
			_chiave_partita = k
			return oggetti[k]
	return {}


func giocatori() -> Array:
	var r: Array = []
	for id in partita().get("Players", []):
		r.append(int(id))
	return r


func giocatore(id: int) -> Dictionary:
	return prendi("giocatore", id)


## Numero dell'ultimo messaggio ricevuto dal ponte (registro della partita).
func ultimo_numero() -> int:
	return _ultimo_n


func carta(id: int) -> Dictionary:
	return prendi("carta", id)


## Lo stato visibile di una carta: id = idCarta × 16 + CurrentState. Vuoto se la carta è coperta.
## Una carta esiliata a faccia in giù che puoi guardare (nascosta da Spinerock Knoll, predetta) è per Forge una «2/2 senza
## nome» come sul campo, ma in esilio non è una creatura: si mostra la carta vera, che il ponte manda solo a chi può vederla.
func stato_carta(id: int) -> Dictionary:
	var c := carta(id)
	if c.get("Nascosta", false):
		return {}
	var s: Variant = c.get("CurrentState", 0)
	var ordine := 0 if s == null else int(s)
	if coperta_in_esilio(id) and c.get("AlternateState") != null:
		var vera := prendi("statoCarta", id * 16 + int(c["AlternateState"]))
		if not vera.is_empty():
			return vera
	return prendi("statoCarta", id * 16 + ordine)


func coperta_in_esilio(id: int) -> bool:
	var c := carta(id)
	return c.get("Zone") == "Exile" and c.get("Facedown") == true


## Il nome della carta che ha esiliato questa, vuoto se non si sa (o se si è esiliata da sola, come una predetta).
func esiliata_da(id: int) -> String:
	var fonte: Variant = carta(id).get("ExiledWith")
	if fonte == null or int(fonte) == id:
		return ""
	return _parola(stato_carta(int(fonte)).get("Name"))


## Id delle carte di una zona di un giocatore ("Hand", "Library", "Battlefield", "Graveyard", "Exile", "Command").
func zona(id_giocatore: int, nome: String) -> Array:
	var r: Array = []
	var elenco: Variant = giocatore(id_giocatore).get(nome, [])
	if elenco is Array:
		for id in elenco:
			r.append(int(id))
	return r


## La prima carta di un grimorio, se una carta in gioco te la lascia guardare (Bolas's Citadel, Future Sight); -1 se è
## coperta. Mentre cerchi nel grimorio le vedi tutte per un momento: lì la prima non è «scoperta», e il mucchio resta coperto.
func cima_del_grimorio(id_giocatore: int) -> int:
	var carte := zona(id_giocatore, "Library")
	if carte.is_empty() or stato_carta(carte[0]).is_empty() or carte.size() > 1 and not stato_carta(carte[1]).is_empty():
		return -1
	return carte[0]


## Le carte in esilio (tuo o di altri) che hai il permesso di giocare, nell'ordine in cui sono arrivate. L'elenco del
## ponte arriva un attimo prima delle carte: conta solo chi in esilio c'è già.
func giocabili_dall_esilio() -> Array:
	return dall_esilio.keys().filter(func(id: int) -> bool: return carta(id).get("Zone") == "Exile")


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


## Il motore aspetta una scelta da questo client sul tavolo: un pulsante attivo o qualcosa da toccare.
func tocca_a_me() -> bool:
	if io() < 0 or pulsanti.is_empty() or in_attesa or e_finita():
		return false
	if pulsanti.get("giocatore") == null or int(pulsanti.get("giocatore")) != io():
		return false
	if bool(pulsanti.get("ok", {}).get("attivo", false)) or bool(pulsanti.get("annulla", {}).get("attivo", false)):
		return true
	# Scelte obbligatorie sul tavolo («sacrifica un artefatto»): OK e Annulla restano spenti
	# finché non tocchi una carta o un giocatore, ma il motore aspetta te.
	return not selezione.get("carte", []).is_empty() or not selezione.get("bersagli", []).is_empty()


## Il motore aspetta che tocchi carte o giocatori sul tavolo: bersagli, carte da sacrificare...
## (attacchi e blocchi non elencano carte da toccare, solo quelle già scelte).
func scelta_sul_tavolo() -> bool:
	return tocca_a_me() and (not selezione.get("carte", []).is_empty() or not selezione.get("bersagli", []).is_empty())


func in_selezione(chiave: String, id: int) -> bool:
	for x in selezione.get(chiave, []):
		if typeof(x) == TYPE_DICTIONARY:
			if int(x.get("id", -1)) == id and String(x.get("rif", "")) == "carta":
				return true
		elif int(x) == id:
			return true
	return false


func giocatore_in_selezione(chiave: String, id: int) -> bool:
	return riferimento_in_selezione(chiave, "giocatore", id)


## Un riferimento esplicito ({rif, id}) nella selezione: un giocatore o un oggetto della pila.
func riferimento_in_selezione(chiave: String, rif: String, id: int) -> bool:
	for x in selezione.get(chiave, []):
		if typeof(x) == TYPE_DICTIONARY and String(x.get("rif", "")) == rif and int(x.get("id", -1)) == id:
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


# ---------------------------------------------------------------- Commander (Fase 5)

## Partita con le regole Commander: almeno un giocatore ha un comandante.
func e_commander() -> bool:
	for g in giocatori():
		if not comandanti(g).is_empty():
			return true
	return false


## Id dei comandanti di un giocatore (ovunque siano: zona di comando, campo, pila...).
func comandanti(id_giocatore: int) -> Array:
	var r: Array = []
	var elenco: Variant = giocatore(id_giocatore).get("Commander", [])
	if elenco is Array:
		for id in elenco:
			r.append(int(id))
	return r


## Tassa del comandante: 2 mana in più per ogni volta che è già stato lanciato dalla zona di comando.
func tassa_comandante(id_giocatore: int, carta: int) -> int:
	return 2 * _valore_mappa(giocatore(id_giocatore).get("CommanderCast"), carta)


## Danni da comandante ricevuti: il massimo arrivato da un solo comandante (a 21 si perde).
func danni_da_comandante(id_giocatore: int) -> int:
	var m: Variant = giocatore(id_giocatore).get("CommanderDamage")
	var r := 0
	if m is Dictionary:
		for k in m:
			if m[k] != null:
				r = maxi(r, int(m[k]))
	return r


## Danni da comandante subiti da un giocatore, per avversario (chi possiede il comandante): il più alto
## di ciascuno, perché si perde a 21 dallo stesso comandante. Le chiavi di Forge sono gli id dei comandanti.
## Il giocatore ha perso: a più giocatori la partita continua senza di lui.
func eliminato(id_giocatore: int) -> bool:
	return giocatore(id_giocatore).get("HasLost") == true


func danni_da_comandante_per(id_giocatore: int) -> Dictionary:
	var m: Variant = giocatore(id_giocatore).get("CommanderDamage")
	var r := {}
	if m is Dictionary:
		for k in m:
			if m[k] == null:
				continue
			var chi := int(carta(int(k)).get("Owner", -1))
			r[chi] = maxi(int(r.get(chi, 0)), int(m[k]))
	return r


func _valore_mappa(m: Variant, chiave: int) -> int:
	if m is Dictionary and m.get(str(chiave)) != null:
		return int(m[str(chiave)])
	return 0
