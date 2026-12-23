## Pilota a caso (--prova-pilota=caso:SEME, strumenti/caccia-bug.py): gioca come una persona imprevedibile, per far uscire i difetti che il pilota
## prudente non tocca mai. Sceglie fra ciò che Forge dichiara valido: carte e abilità in ogni fase, risposte a caso,
## bersagli diversi, X e divisioni a caso, lanci annullati a metà. Se si incaglia, torna alla scelta prudente.
class_name PilotaACaso
extends PilotaAutomatico

const PAZIENZA := 40  # azioni sulla stessa domanda prima di tornare al pilota prudente
var _dado := RandomNumberGenerator.new()
var _domanda := ""
var _tentativi := 0
var _toccate: Dictionary = {}  # «turno:fase:carta» → volte
var _nel_turno := 0
var _turno_visto := -1
var _da_togliere: Array = []  # clic ancora da fare per togliere i blocchi che Forge rifiuta


func _init(seme := 1) -> void:
	_dado.seed = seme


func decidi(stato: StatoPartita) -> Dictionary:
	if not stato.richiesta.is_empty():
		return _rispondi_a_caso(stato)
	if not stato.tocca_a_me():
		return {}
	var p := stato.partita()
	var turno := int(p.get("Turn", 0)) if p.get("Turn") != null else 0
	var fase := str(p.get("Phase"))
	if turno != _turno_visto:
		_turno_visto = turno
		_nel_turno = 0
		_toccate.clear()
	var domanda := "%d|%s|%s" % [turno, fase, str(stato.prompt.get("testo"))]
	_tentativi = _tentativi + 1 if domanda == _domanda else 0
	_domanda = domanda
	if _tentativi > PAZIENZA:
		return super.decidi(stato)
	var ok := bool(stato.pulsanti.get("ok", {}).get("attivo", false))
	var annulla := bool(stato.pulsanti.get("annulla", {}).get("attivo", false))
	var io := stato.io()
	var agibili: Array = stato.selezione.get("agibili", [])
	if stato.prompt.has("pagamento"):
		return _paga(agibili, ok, annulla)
	if stato.scelta_sul_tavolo():
		return _scegli(stato, ok, annulla)
	var mio := p.get("PlayerTurn") != null and int(p.get("PlayerTurn")) == io
	if mio and fase == "COMBAT_DECLARE_ATTACKERS" and _input_di_attacco(stato):
		if _tentativi > 14 or not ok:
			return super.decidi(stato)
		if stato.giocatori().size() > 2 and _forse(0.2):
			var altro := _altro_difensore(stato)
			if altro >= 0:
				return {"azione": "giocatore", "id": altro}
		if _forse(0.7) and _tentativi < 9:
			return _tocca(_uno(agibili))
		return _premi_ok()
	if not mio and fase == "COMBAT_DECLARE_BLOCKERS":
		# Forge rifiuta il blocco (una creatura sola contro minaccia) e OK non chiude: si tolgono i blocchi e si riprova
		if _da_togliere.is_empty() and _tentativi > (4 if agibili.is_empty() else 14):
			_da_togliere = _clic_per_togliere_i_blocchi(stato)
		if not _da_togliere.is_empty():
			return _tocca(_da_togliere.pop_front())
	else:
		_da_togliere.clear()
	if not mio and fase == "COMBAT_DECLARE_BLOCKERS" and not agibili.is_empty() and _tentativi <= 14:
		if _forse(0.65) and _tentativi < 9:
			# Un attaccante (per scegliere chi bloccare) o una tua creatura
			var attaccanti: Array = []
			for g in (p.get("CombatView") if p.get("CombatView") is Array else []):
				attaccanti.append_array(g.get("attaccanti", []) if g.get("attaccanti") is Array else [])
			if not attaccanti.is_empty() and _forse(0.35):
				return _tocca(int(_uno(attaccanti)))
			_provate_in_blocco.append(int(_uno(agibili)))
			return _tocca(_provate_in_blocco[-1])
		if ok:
			return _premi_ok()
	# Priorità: la terra appena si può, poi una carta o un'abilità a caso
	if mio and fase in ["MAIN1", "MAIN2"] and _terra_nel_turno != turno:
		for c in stato.zona(io, "Hand"):
			if CartaVista.e_terra(stato.stato_carta(c)) and _contiene(agibili, c):
				_terra_nel_turno = turno
				conteggi["terre"] += 1
				return _tocca(c)
	if _nel_turno < 25 and _forse(0.75 if mio else 0.4):
		var libere: Array = []
		for c in agibili:
			if int(_toccate.get("%s:%d" % [fase, int(c)], 0)) < 2:
				libere.append(int(c))
		if not libere.is_empty():
			var c: int = _uno(libere)
			var k := "%s:%d" % [fase, c]
			_toccate[k] = int(_toccate.get(k, 0)) + 1
			_nel_turno += 1
			conteggi["magie"] += 1
			if c in stato.zona(io, "Command"):
				conteggi["comandante"] += 1
			return _tocca(c)
	if ok and not (annulla and _forse(0.03)):
		return _premi_ok()
	conteggi["annulla"] += 1
	return {"azione": "annulla"}


## Per ogni tua creatura che blocca: un clic sull'attaccante e uno su di lei. Forge toglie il blocco solo se
## l'attaccante scelto è quello bloccato (InputBlock.onCardSelected).
func _clic_per_togliere_i_blocchi(stato: StatoPartita) -> Array:
	var clic: Array = []
	var mie: Array = stato.zona(stato.io(), "Battlefield")
	var gruppi: Variant = stato.partita().get("CombatView")
	for g in (gruppi if gruppi is Array else []):
		var attaccanti: Array = g.get("attaccanti") if g.get("attaccanti") is Array else []
		var previsti: Array = g.get("bloccantiPrevisti") if g.get("bloccantiPrevisti") is Array else []
		for b in previsti:
			if not attaccanti.is_empty() and int(b) in mie:
				clic.append_array([int(attaccanti[0]), int(b)])
	return clic


func _paga(agibili: Array, ok: bool, annulla: bool) -> Dictionary:
	if annulla and (_forse(0.04) or _tentativi > 12 or (not ok and agibili.is_empty())):
		conteggi["annulla"] += 1
		return {"azione": "annulla"}
	if not agibili.is_empty() and (not ok or _forse(0.25)):
		return _tocca(_uno(agibili))
	return _premi_ok()


func _scegli(stato: StatoPartita, ok: bool, annulla: bool) -> Dictionary:
	if ok and _forse(0.45):
		return _premi_ok()
	if annulla and _forse(0.06):
		conteggi["annulla"] += 1
		return {"azione": "annulla"}
	var voci: Array = []
	for c in stato.selezione.get("carte", []):
		if not stato.in_selezione("scelte", int(c)) or _forse(0.1):
			voci.append({"azione": "carta", "id": int(c)})
	var scelte: Array = stato.selezione.get("scelte", [])
	for b in stato.selezione.get("bersagli", []):
		if typeof(b) == TYPE_DICTIONARY and not scelte.has(b):
			var rif := String(b.get("rif", ""))
			voci.append({"azione": rif if rif in ["giocatore", "pila"] else "carta", "id": int(b.get("id", -1))})
	if voci.is_empty():
		return super.decidi(stato)
	conteggi["selezioni"] += 1
	return _uno(voci)


func _rispondi_a_caso(stato: StatoPartita) -> Dictionary:
	var r := stato.richiesta
	var domanda := "R|%s|%s|%s" % [str(stato.partita().get("Turn")), str(r.get("metodo")), str(r.get("testo"))]
	_tentativi = _tentativi + 1 if domanda == _domanda else 0
	_domanda = domanda
	if _tentativi > 15:
		return super._rispondi(r)
	match String(r.get("tipo", "")):
		"assegnaDanno":
			return super._rispondi(r)
		"dividi":
			conteggi["divisioni"] += 1
			var q: Array = (r.get("proposta", []) as Array).duplicate()
			var voci: Array = r.get("voci", [])
			var minimo := 1 if bool(r.get("almenoUno", false)) else 0
			for k in 10:  # sposta un punto da una voce a un'altra, entro minimo e massimo
				var da := _dado.randi_range(0, q.size() - 1)
				var a := _dado.randi_range(0, q.size() - 1)
				if da != a and int(q[da]) > minimo and int(q[a]) < int(voci[a].get("massimo", 0)):
					q[da] = int(q[da]) - 1
					q[a] = int(q[a]) + 1
			return {"azione": "dividi", "quantita": q}
	if String(r.get("metodo", "")) == "showInputDialog" and (r.get("opzioni", []) as Array).is_empty():
		return super._rispondi(r)
	conteggi["richieste"] += 1
	var quante := (r.get("opzioni", []) as Array).size()
	var numeri := range(quante - 1 if bool(r.get("altroNumero", false)) else quante)
	for i in range(numeri.size() - 1, 0, -1):  # mescola col proprio dado, così il seme ripete la prova
		var j := _dado.randi_range(0, i)
		var t: int = numeri[i]
		numeri[i] = numeri[j]
		numeri[j] = t
	var quanti := _dado.randi_range(int(r.get("min", 0)), mini(int(r.get("max", 1)), numeri.size()))
	if quanti == 0 and numeri.size() > 0 and int(r.get("max", 1)) > 0 and _forse(0.6):
		quanti = 1
	return {"azione": "risposta", "scelte": numeri.slice(0, quanti)}


func _forse(p: float) -> bool:
	return _dado.randf() < p


func _uno(a: Array) -> Variant:
	return a[_dado.randi_range(0, a.size() - 1)]


func _tocca(id: Variant) -> Dictionary:
	return {"azione": "carta", "id": int(id)}


func _premi_ok() -> Dictionary:
	conteggi["ok"] += 1
	return {"azione": "ok"}
