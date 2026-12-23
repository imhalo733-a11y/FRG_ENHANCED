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
##   a più giocatori attacca ogni volta, e prima sceglie un avversario diverso da quello proposto
##   da Forge, a rotazione, toccandone il ritratto;
## - nel turno dell'IA blocca con la prima creatura che Forge propone; se Forge non accetta il blocco
##   (l'attaccante ha volare, minaccia...) prova con le altre, al massimo tre. Se Forge accetta la creatura
##   ma rifiuta il blocco all'OK (minaccia: ne servono due), dopo due OK la toglie e prova la successiva;
##   alla fine non blocca;
## - se Forge rifiuta l'attacco per due giri interi, in quel turno non attacca (un giro sì e uno no);
## - alle richieste risponde con la scelta predefinita.
class_name PilotaAutomatico
extends RefCounted

var _terra_nel_turno := -1
var _attacco_nel_turno := -1
var _blocco_nel_turno := -1
var _provate_in_blocco: Array = []
var _blocco_contato := false
var _turni_di_attacco := 0
var _cambio_nel_turno := -1
## A più giocatori: gli avversari che il pilota ha chiesto di attaccare, e quelli davvero scelti
## in Forge quando ha attaccato (per i controlli di fine partita del tavolo).
var difensori_chiesti: Dictionary = {}
var difensori_attaccati: Dictionary = {}
var due_clic: Dictionary = {}  # creatura → avversario, attacchi dichiarati in due clic (prima la creatura)
## Prova a 4 del 13/12/2026: dopo i due clic, un clic su un altro avversario sposta lì l'attacco.
var spostamenti: Dictionary = {}  # creatura → avversario dove il pilota ha chiesto di spostarla
var _ultima_due_clic := -1
var _due_clic_nel_turno := -1
var _spostamento_nel_turno := -1
var _provate: Dictionary = {}
## OK premuti nella dichiarazione degli attaccanti di questo turno. Se Forge rifiuta l'attacco
## (una creatura «provocata» o che deve attaccare Gideon mandata contro un altro), il prompt resta:
## dopo due rifiuti il pilota ritira tutto e usa «Attacco totale» di Forge, che rispetta gli obblighi.
var _ok_in_attacco := 0
var _ok_in_attacco_turno := -1
var attacchi_rifiutati := 0
## Blocchi accettati al clic ma rifiutati da Forge all'OK (per esempio un solo bloccante contro minaccia)
var _ok_in_blocco := 0
var _ok_in_blocco_turno := -1
var blocchi_rifiutati := 0

## Quante volte ha fatto ciascuna cosa, per i controlli di fine partita.
## Quante volte di fila «Auto» per lo stesso pagamento
var _pagamento := ""
var _ok_in_pagamento := 0
var conteggi := {"terre": 0, "magie": 0, "attacchi": 0, "blocchi": 0, "richieste": 0, "danni": 0, "divisioni": 0, "scritte": 0, "selezioni": 0, "ok": 0, "annulla": 0, "comandante": 0}


## Restituisce l'azione da fare ora, oppure {} se non c'è nulla da fare.
## Forme: {"azione": "carta", "id"}, {"azione": "ok"}, {"azione": "annulla"}, {"azione": "attaccaConTutti"},
## {"azione": "attaccoInDueClic", "carta", "giocatore"}, {"azione": "spostaAttacco", "giocatore"} (a più giocatori),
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

	# Dichiarazione degli attaccanti: una volta per turno, attacca con tutto un turno sì e uno no.
	# A più giocatori attacca ogni volta: i tuoi turni sono un quarto e le creature arrivano tardi,
	# e la prova deve vedere almeno un attacco (il turno senza attacco lo copre già l'1 contro 1).
	if mio_turno and fase == "COMBAT_DECLARE_ATTACKERS" and _attacco_nel_turno != turno and _input_di_attacco(stato):
		var a_piu := stato.giocatori().size() > 2
		if a_piu and _cambio_nel_turno != turno:
			_cambio_nel_turno = turno
			var bersaglio := _altro_difensore(stato)
			if bersaglio >= 0:
				difensori_chiesti[bersaglio] = true
				# Come una persona: una creatura, poi il ritratto; le altre attaccano lo stesso avversario
				var creatura := _creatura_libera(stato)
				if creatura >= 0:
					due_clic[creatura] = bersaglio
					_ultima_due_clic = creatura
					_due_clic_nel_turno = turno
					return {"azione": "attaccoInDueClic", "carta": creatura, "giocatore": bersaglio}
				return {"azione": "giocatore", "id": bersaglio}
		# Come una persona che cambia idea: con la creatura già in attacco, un clic su un altro avversario
		if a_piu and _due_clic_nel_turno == turno and _spostamento_nel_turno != turno \
				and stato.carta(_ultima_due_clic).get("Attacking") == true:
			_spostamento_nel_turno = turno
			var nuovo := _altro_difensore(stato)
			if nuovo >= 0 and nuovo != int(due_clic.get(_ultima_due_clic, -1)):
				spostamenti[_ultima_due_clic] = nuovo
				return {"azione": "spostaAttacco", "giocatore": nuovo}
		if a_piu:
			for g in stato.giocatori():
				if stato.giocatore_in_selezione("scelte", int(g)):
					difensori_attaccati[int(g)] = true
		_attacco_nel_turno = turno
		_turni_di_attacco += 1
		if _turni_di_attacco % 2 == 0 or stato.giocatori().size() > 2:
			conteggi["attacchi"] += 1
			return {"azione": "attaccaConTutti"}

	# Blocco: un clic sulla tua creatura la mette davanti all'attaccante che Forge ha già scelto.
	# Il blocco conta solo quando il motore lo accetta (la creatura compare fra i bloccanti previsti).
	if not mio_turno and fase == "COMBAT_DECLARE_BLOCKERS":
		if _blocco_nel_turno != turno:
			_blocco_nel_turno = turno
			_provate_in_blocco = []
			_blocco_contato = false
		var in_sospeso := _bloccante_in_sospeso(stato)
		if in_sospeso >= 0 and _ok_in_blocco_turno == turno and _ok_in_blocco >= 2:
			# Due OK e il blocco è ancora solo «previsto»: Forge lo rifiuta (CombatUtil.validateBlocks).
			# Un secondo clic sulla stessa creatura la toglie (InputBlock.onCardSelected); poi si prova la prossima.
			# Prova CI del 10/12/2026: con un solo bloccante contro Noxious Gearhulk (minaccia) il pilota
			# premeva OK all'infinito e la partita a 4 non finiva.
			_ok_in_blocco = 0
			blocchi_rifiutati += 1
			if _blocco_contato:
				_blocco_contato = false
				conteggi["blocchi"] -= 1
			return {"azione": "carta", "id": in_sospeso}
		if _blocca_gia(stato):
			if not _blocco_contato:
				_blocco_contato = true
				conteggi["blocchi"] += 1
		elif _provate_in_blocco.size() < 3:
			for c in agibili:
				if int(stato.carta(int(c)).get("Controller", -1)) == io and not _provate_in_blocco.has(int(c)):
					_provate_in_blocco.append(int(c))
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
				return {"azione": rif if rif in ["giocatore", "pila"] else "carta", "id": int(b.get("id", -1))}

	if ok_attivo:
		if mio_turno and fase == "COMBAT_DECLARE_ATTACKERS":
			if _ok_in_attacco_turno != turno:
				_ok_in_attacco_turno = turno
				_ok_in_attacco = 0
			_ok_in_attacco += 1
			# Dopo due giri rifiutati (12 OK nello stesso turno) il pilota rinuncia ad attaccare: ritira gli
			# attaccanti e conferma senza. Prova CI del 10/12/2026: Forge rifiutava ogni attacco (con una
			# richiesta a ogni OK) e il pilota ricominciava il giro all'infinito, 1.800 OK in 15 minuti.
			# Un giro sì e uno no, così un attacco obbligatorio ha ancora la sua strada (giro normale).
			var giro := (_ok_in_attacco - 1) / 6
			if giro >= 2 and giro % 2 == 0:
				var annulla_attivo := bool(stato.pulsanti.get("annulla", {}).get("attivo", false))
				if annulla_attivo and _mio_attaccante(stato):
					attacchi_rifiutati += 1
					conteggi["annulla"] += 1
					return {"azione": "annulla"}
				conteggi["ok"] += 1
				return {"azione": "ok"}
		if mio_turno and fase == "COMBAT_DECLARE_ATTACKERS" and _input_di_attacco(stato):
			# 1-2: OK; 3: ritira gli attaccanti; 4: un altro avversario; 5: attacco totale di Forge
			# (rispetta «provocata» e «deve attaccare»); 6: OK. Se Forge rifiuta ancora, si ricomincia.
			var passo := (_ok_in_attacco - 1) % 6
			if passo == 2:
				attacchi_rifiutati += 1
				conteggi["annulla"] += 1
				return {"azione": "annulla"}
			if passo == 3:
				var altro := _altro_difensore(stato)
				if altro >= 0:
					return {"azione": "giocatore", "id": altro}
			if passo == 4:
				return {"azione": "attaccaConTutti"}
		if not mio_turno and fase == "COMBAT_DECLARE_BLOCKERS" and _bloccante_in_sospeso(stato) >= 0:
			if _ok_in_blocco_turno != turno:
				_ok_in_blocco_turno = turno
				_ok_in_blocco = 0
			_ok_in_blocco += 1
		# «Auto» che non riesce a pagare (mana del colore sbagliato già preso a mano): dopo cinque volte si annulla,
		# come farebbe una persona. Prova a tre del 23/12/2026: Nihil Spellbomb chiede {B} dopo un {W} di Vivid Meadow.
		if stato.prompt.has("pagamento"):
			var quale := "%d|%s|%s" % [turno, fase, str(stato.prompt.get("testo"))]
			_ok_in_pagamento = _ok_in_pagamento + 1 if quale == _pagamento else 1
			_pagamento = quale
			if _ok_in_pagamento > 5 and bool(stato.pulsanti.get("annulla", {}).get("attivo", false)):
				_ok_in_pagamento = 0
				conteggi["annulla"] += 1
				return {"azione": "annulla"}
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


## Una tua creatura in campo sta attaccando.
func _mio_attaccante(stato: StatoPartita) -> bool:
	for c in stato.zona(stato.io(), "Battlefield"):
		if stato.carta(int(c)).get("Attacking") == true:
			return true
	return false


## Una tua creatura che può attaccare e non attacca ancora; -1 se non c'è.
func _creatura_libera(stato: StatoPartita) -> int:
	for c in stato.selezione.get("agibili", []):
		var carta := stato.carta(int(c))
		if carta.get("Zone") == "Battlefield" and int(carta.get("Controller", -1)) == stato.io() \
				and carta.get("Attacking") != true:
			return int(c)
	return -1


## Un avversario ancora in gioco diverso da quello che Forge propone adesso, a rotazione; -1 se non c'è.
func _altro_difensore(stato: StatoPartita) -> int:
	var altri: Array = []
	for g in stato.giocatori():
		if int(g) != stato.io() and not stato.eliminato(int(g)) and not stato.giocatore_in_selezione("scelte", int(g)):
			altri.append(int(g))
	if altri.is_empty():
		return -1
	return altri[_turni_di_attacco % altri.size()]


## Una delle creature provate in blocco è fra i bloccanti (previsti o dichiarati) del combattimento.
func _blocca_gia(stato: StatoPartita) -> bool:
	var combattimento: Variant = stato.partita().get("CombatView")
	if not combattimento is Array:
		return false
	for gruppo in combattimento:
		for chiave in ["bloccanti", "bloccantiPrevisti"]:
			var v: Variant = gruppo.get(chiave)
			if v is Array:
				for x in v:
					if _provate_in_blocco.has(int(x)):
						return true
	return false


## Una creatura provata in blocco che Forge ha messo fra i bloccanti previsti ma non ancora fra quelli
## dichiarati: la dichiarazione dei bloccanti è aperta. Forge (GameView.updateCombat) riempie «bloccanti»
## solo quando il gruppo risulta bloccato, cioè a dichiarazione accettata. -1 se non c'è.
func _bloccante_in_sospeso(stato: StatoPartita) -> int:
	var combattimento: Variant = stato.partita().get("CombatView")
	if not combattimento is Array:
		return -1
	for gruppo in combattimento:
		var previsti: Variant = gruppo.get("bloccantiPrevisti")
		var dichiarati: Variant = gruppo.get("bloccanti")
		if not previsti is Array:
			continue
		for x in previsti:
			var id := int(x)
			if not _provate_in_blocco.has(id):
				continue
			var dichiarato := false
			if dichiarati is Array:
				for y in dichiarati:
					dichiarato = dichiarato or int(y) == id
			if not dichiarato:
				return id
	return -1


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
