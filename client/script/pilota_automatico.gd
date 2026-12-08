## Pilota automatico per la prova della CI (Fase 4): gioca al posto della persona,
## usando soltanto ciò che il client vede (stato, prompt, pulsanti, selezione) e
## restituendo un'azione che il tavolo esegue con gli stessi comandi dei clic.
##
## Non conosce le regole di Magic: segue le indicazioni del motore (carte «agibili»,
## carte selezionabili, pulsanti attivi). Strategia volutamente semplice:
## - nella fase principale gioca una terra, poi le carte che Forge indica come giocabili,
##   anche il comandante dalla zona di comando (Commander);
## - paga il mana con il pulsante principale (pagamento automatico di Forge);
## - attacca con tutto un turno sì e uno no, così nel turno dell'IA ha creature per bloccare;
## - nel turno dell'IA blocca con la prima creatura che Forge propone;
## - alle richieste risponde con la scelta predefinita.
class_name PilotaAutomatico
extends RefCounted

var _terra_nel_turno := -1
var _attacco_nel_turno := -1
var _blocco_nel_turno := -1
var _turni_di_attacco := 0
var _provate: Dictionary = {}

## Quante volte ha fatto ciascuna cosa, per i controlli di fine partita.
var conteggi := {"terre": 0, "magie": 0, "attacchi": 0, "blocchi": 0, "richieste": 0, "danni": 0, "divisioni": 0, "scritte": 0, "selezioni": 0, "ok": 0, "annulla": 0, "comandante": 0}


## Restituisce l'azione da fare ora, oppure {} se non c'è nulla da fare.
## Forme: {"azione": "carta", "id"}, {"azione": "ok"}, {"azione": "annulla"}, {"azione": "attaccaConTutti"},
##        {"azione": "risposta", "scelte": [...]}, {"azione": "danno", "danni": [...]},
##        {"azione": "dividi", "quantita": [...]}, {"azione": "scrivi", "testo": "..."}
func decidi(stato: StatoPartita) -> Dictionary:
	if not stato.richiesta.is_empty():
		return _rispondi(stato.richiesta)
	if not stato.tocca_a_me():
		return {}
	var io := stato.io()
	var p := stato.partita()
	var turno := int(p.get("Turn", 0)) if p.get("Turn") != null else 0
	var fase := String(p.get("Phase", "")) if p.get("Phase") != null else ""
	var mio_turno := p.get("PlayerTurn") != null and int(p.get("PlayerTurn")) == io
	var pila_vuota: bool = (p.get("Stack", []) if p.get("Stack") != null else []).is_empty()
	var agibili: Array = stato.selezione.get("agibili", [])

	if mio_turno and fase in ["MAIN1", "MAIN2"] and pila_vuota:
		for c in stato.zona(io, "Hand"):
			if _terra_nel_turno != turno and CartaVista.e_terra(stato.stato_carta(c)) and _contiene(agibili, c):
				_terra_nel_turno = turno
				conteggi["terre"] += 1
				return {"azione": "carta", "id": c}
		# Prima il comandante: con i mazzi Commander è la carta che la prova deve vedere lanciata
		for c in stato.zona(io, "Command") + stato.zona(io, "Hand"):
			var chiave := "%d:%d" % [turno, c]
			if not CartaVista.e_terra(stato.stato_carta(c)) and _contiene(agibili, c) and not _provate.has(chiave):
				_provate[chiave] = true
				conteggi["magie"] += 1
				if c in stato.zona(io, "Command"):
					conteggi["comandante"] += 1
				return {"azione": "carta", "id": c}

	# Dichiarazione degli attaccanti: una volta per turno, attacca con tutto un turno sì e uno no
	if mio_turno and fase == "COMBAT_DECLARE_ATTACKERS" and _attacco_nel_turno != turno and _input_di_attacco(stato):
		_attacco_nel_turno = turno
		_turni_di_attacco += 1
		if _turni_di_attacco % 2 == 0:
			conteggi["attacchi"] += 1
			return {"azione": "attaccaConTutti"}

	if not mio_turno and fase == "COMBAT_DECLARE_BLOCKERS" and _blocco_nel_turno != turno:
		for c in agibili:
			if int(stato.carta(int(c)).get("Controller", -1)) == io:
				_blocco_nel_turno = turno
				conteggi["blocchi"] += 1
				return {"azione": "carta", "id": int(c)}

	# Scelte sul tavolo che OK non chiude (bersagli, carte da sacrificare...): il primo elemento
	# selezionabile non ancora scelto, carta o giocatore. Forge accetta solo quelli validi.
	var ok_attivo := bool(stato.pulsanti.get("ok", {}).get("attivo", false))
	if not ok_attivo:
		var scelte: Array = stato.selezione.get("scelte", [])
		for c in stato.selezione.get("carte", []):
			if not stato.in_selezione("scelte", int(c)):
				conteggi["selezioni"] += 1
				return {"azione": "carta", "id": int(c)}
		for b in stato.selezione.get("bersagli", []):
			if typeof(b) == TYPE_DICTIONARY and not scelte.has(b):
				conteggi["selezioni"] += 1
				var rif := String(b.get("rif", ""))
				return {"azione": "giocatore" if rif == "giocatore" else "carta", "id": int(b.get("id", -1))}

	if ok_attivo:
		conteggi["ok"] += 1
		return {"azione": "ok"}
	conteggi["annulla"] += 1
	return {"azione": "annulla"}


## Il prompt di dichiarazione degli attaccanti: Forge indica come «agibili» le creature in campo
## che possono attaccare. Con la sola priorità, in questa sottofase, nessuna carta in campo è agibile.
func _input_di_attacco(stato: StatoPartita) -> bool:
	for c in stato.selezione.get("agibili", []):
		var carta := stato.carta(int(c))
		if carta.get("Zone") == "Battlefield" and int(carta.get("Controller", -1)) == stato.io():
			return true
	return false


func _rispondi(r: Dictionary) -> Dictionary:
	if String(r.get("tipo", "")) == "assegnaDanno":
		conteggi["danni"] += 1
		return {"azione": "danno", "danni": r.get("proposta", [])}
	if String(r.get("tipo", "")) == "dividi":
		conteggi["divisioni"] += 1
		return {"azione": "dividi", "quantita": r.get("proposta", [])}
	if String(r.get("metodo", "")) == "showInputDialog" and (r.get("opzioni", []) as Array).is_empty():
		conteggi["scritte"] += 1
		return {"azione": "scrivi", "testo": numero_suggerito(r)}
	conteggi["richieste"] += 1
	var predefinite: Array = r.get("predefinite", [])
	var minimo := int(r.get("min", 0))
	var massimo := int(r.get("max", 1))
	var scelte: Array = []
	if predefinite.size() >= minimo and predefinite.size() <= massimo:
		for i in predefinite:
			scelte.append(int(i))
	else:
		for i in minimo:
			scelte.append(i)
	return {"azione": "risposta", "scelte": scelte}


## Per un numero da scrivere: quello proposto da Forge se è un numero, altrimenti il primo numero del testo
## («Inserisci un numero compreso tra 3 e 10» → 3), altrimenti 0. Un testo libero resta quello proposto.
static func numero_suggerito(r: Dictionary) -> String:
	var iniziale := str(r.get("iniziale", "")).strip_edges()
	if not bool(r.get("numerico", false)) or iniziale.is_valid_int():
		return iniziale
	var cifre := RegEx.create_from_string("[0-9]+").search(str(r.get("testo", "")))
	return cifre.get_string() if cifre != null else "0"


static func _contiene(elenco: Array, id: int) -> bool:
	for x in elenco:
		if int(x) == id:
			return true
	return false
