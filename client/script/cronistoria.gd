## Cronistoria della partita e carte delle IA che ti prendono di mira (prova del 15/12/2026, mockup approvato
## dal responsabile: «non si capisce mai perché una carta è stata esiliata»).
##
## Legge i messaggi che il client riceve già (pila, zone delle carte, vita, combattimento), quindi vede solo ciò che il
## filtro delle informazioni nascoste lascia passare. Solo per il perché di un attacco saltato c'è un messaggio
## apposta del ponte, «attaccoSaltato». Il tavolo la disegna:
## qui ci sono soltanto i dati.
##
## - `voci`: una riga per azione, dalla più vecchia. Ogni voce: {giro, chi, testo, carta, avviso}. Un avviso ha anche
##   `al_centro` (la frase corta sul tavolo) e `cenno` (motivo ovvio: resta pochissimo).
## - `riquadri`: magie e abilità di un avversario che hanno come bersaglio te o una tua carta, finché non premi OK.
class_name Cronistoria
extends RefCounted

## Righe tenute in memoria: una partita lunga a 4 ne fa qualche centinaio
const MASSIMO_VOCI := 600
## Creature appena entrate o tappate: il motivo si sa già, sul tavolo basta questo (partita del responsabile del
## 25/12/2026: «troppo invasivo e dura troppo»). Quale creatura e perché resta scritto nella cronistoria.
const CENNO_ATTACCO := "Nessuna creatura può attaccare"

var voci: Array = []
## «chi verbo» di ogni voce aggiunta, anche di quelle già uscite oltre MASSIMO_VOCI (per la prova di fine partita:
## in una partita lunga le prime righe del giocatore escono dalla cronistoria).
var verbi_visti: Dictionary = {}
var riquadri: Array = []
## Il tavolo dice quando ti ha chiesto di dichiarare gli attacchi in questo turno (turno di Forge)
var attacco_chiesto_al_turno := -1
## Per il riepilogo della prova: riquadri veri nati in partita e combattimenti saltati spiegati
var riquadri_creati := 0
var avvisi_creati := 0

var _zone: Dictionary = {}  # carta → ultima zona vista
var _vite: Dictionary = {}  # giocatore → ultima vita vista
var _pila_viste: Dictionary = {}  # oggetto della pila → già raccontato
var _turno_avvisato := -1  # turno in cui si è già spiegato il combattimento saltato
var _turno_attaccato := -1  # turno in cui hai dichiarato almeno un attaccante
var _motivo_attacco: Dictionary = {}  # perché l'attacco salta, detto dal ponte (messaggio «attaccoSaltato»)
var _avviso_recente: Dictionary = {}
var _turno_in_combattimento := -1  # turno in cui la sottofase degli attaccanti c'è stata


## Da chiamare dopo che lo stato ha applicato il messaggio. `giro` è quello mostrato sul tavolo.
func osserva(m: Dictionary, stato: StatoPartita, giro: int) -> void:
	match String(m.get("tipo", "")):
		"statoCompleto":
			# Partita nuova (o ricollegata): si riparte da zero, senza raccontare lo stato iniziale
			voci.clear()
			_avviso_recente = {}
			_motivo_attacco = {}
			riquadri.clear()
			_zone.clear()
			_vite.clear()
			_pila_viste.clear()
			_ricorda_tutto(stato)
		"attaccoSaltato":
			_motivo_attacco = m.get("dati", {})
		"delta":
			_racconta_delta(m.get("dati", {}), stato, giro)


## Il riquadro da mostrare adesso (il più vecchio non chiuso), o {} se non ce n'è.
func riquadro_attuale() -> Dictionary:
	return {} if riquadri.is_empty() else riquadri[0]


## OK sul riquadro: passa al successivo.
func chiudi_riquadro() -> void:
	if not riquadri.is_empty():
		riquadri.pop_front()


## Forge ti chiede una scelta sul tavolo: i riquadri si tolgono per non coprirla (restano nella cronistoria).
func chiudi_tutti() -> void:
	riquadri.clear()


func _ricorda_tutto(stato: StatoPartita) -> void:
	for k in stato.oggetti:
		var chiave := String(k)
		if chiave.begins_with("carta:"):
			_zone[int(chiave.substr(6))] = String(stato.oggetti[k].get("Zone", ""))
		elif chiave.begins_with("giocatore:"):
			_vite[int(chiave.substr(10))] = stato.oggetti[k].get("Life")
	for o in stato.partita().get("Stack", []) if stato.partita().get("Stack") is Array else []:
		_pila_viste[int(o)] = true


func _racconta_delta(d: Dictionary, stato: StatoPartita, giro: int) -> void:
	var p := stato.partita()
	var turno := int(p.get("Turn", 0)) if p.get("Turn") != null else 0
	var io := stato.io()
	# 1. Magie e abilità nuove sulla pila (lanciate, attivate, innescate)
	var pila: Variant = p.get("Stack", [])
	for id in (pila if pila is Array else []):
		var n := int(id)
		if _pila_viste.has(n):
			continue
		_pila_viste[n] = true
		_racconta_pila(stato.prendi("pila", n), n, stato, giro)
	# 2. Carte che cambiano zona; pedine nuove in campo
	var nuove_carte: Dictionary = {}
	for o in d.get("nuovi", []):
		if String(o.get("tipo", "")) == "carta":
			nuove_carte[int(o.get("id", -1))] = true
	for elenco in [d.get("nuovi", []), d.get("modificati", [])]:
		for o in elenco:
			if String(o.get("tipo", "")) != "carta":
				continue
			var c := int(o.get("id", -1))
			var props: Dictionary = o.get("proprieta", {})
			if not props.has("Zone"):
				continue
			var adesso := String(props.get("Zone", ""))
			if _zone.has(c):
				var prima := String(_zone[c])
				if prima != adesso:
					_racconta_zona(c, prima, adesso, stato, giro)
			elif nuove_carte.has(c) and adesso == "Battlefield" and stato.carta(c).get("Token") == true:
				var chi := _numero(stato.carta(c).get("Controller"), -1)
				_aggiungi(giro, chi, "crea una pedina %s" % _nome(c, stato), c)
			_zone[c] = adesso
	# 3. Attacchi dichiarati (anche i combattimenti in più)
	for e in d.get("eventi", []):
		if String(e.get("tipo", "")).ends_with("AttackersDeclared"):
			_racconta_attacchi(stato, giro, turno)
	# 4. Punti vita
	for o in d.get("modificati", []) + d.get("nuovi", []):
		if String(o.get("tipo", "")) != "giocatore" or not (o.get("proprieta", {}) as Dictionary).has("Life"):
			continue
		var g := int(o.get("id", -1))
		var vita: Variant = o.get("proprieta", {}).get("Life")
		if _vite.has(g) and _vite[g] != null and vita != null and int(_vite[g]) != int(vita):
			_aggiungi(giro, g, "vita %d → %d" % [int(_vite[g]), int(vita)], -1)
		_vite[g] = vita
	# 5. Il tuo combattimento saltato: nessuna creatura poteva attaccare (prova del 15/12/2026)
	var fase := String(p.get("Phase", "")) if p.get("Phase") != null else ""
	if io >= 0 and _numero(p.get("PlayerTurn"), -1) == io:
		if fase == "UPKEEP":
			_motivo_attacco = {}
		if fase == "COMBAT_DECLARE_ATTACKERS":
			_turno_in_combattimento = turno
		if fase in ["COMBAT_END", "MAIN2", "END_OF_TURN", "CLEANUP"] and _turno_in_combattimento == turno \
				and _turno_avvisato != turno and _turno_attaccato != turno and attacco_chiesto_al_turno != turno:
			_turno_avvisato = turno
			# Senza creature in campo non c'è niente da spiegare
			var ovvio := _motivo_attacco.is_empty()
			var perche := perche_niente_attacco(stato, io, _motivo_attacco)
			_motivo_attacco = {}
			if perche != "":
				avvisi_creati += 1
				_avvisa_attacco(giro, perche, ovvio)


## Perché nessuna tua creatura poteva attaccare, in parole semplici. «motivo»: quello che dice il ponte
## (messaggio «attaccoSaltato») quando a fermare una creatura è una carta; vuoto se non l'ha mandato.
## Se almeno una poteva attaccare non dice niente: l'attacco l'hai saltato tu con «Concludi il turno» (partita del
## responsabile del 23/12/2026: con Hellkite Charger pronto diceva «nessuna tua creatura può attaccare adesso»).
static func perche_niente_attacco(stato: StatoPartita, io: int, motivo := {}) -> String:
	if not motivo.is_empty():
		return _perche_dal_ponte(stato, motivo)
	var creature: Array = []
	for c in stato.zona(io, "Battlefield"):
		# Un muro (Defender) non attacca mai: non c'è niente da spiegare
		if String(stato.stato_carta(c).get("Type", "")).contains("Creature") \
				and not TestiTavolo.ha_parola_chiave(stato.stato_carta(c), "DEFENDER"):
			creature.append(c)
	if creature.is_empty():
		return ""
	var appena: Array = []
	var tappate := 0
	for c in creature:
		var carta := stato.carta(c)
		if carta.get("Tapped") == true:
			tappate += 1
		elif carta.get("Sickness") == true and not ha_rapidita(stato.stato_carta(c)):
			appena.append(c)
	if appena.size() + tappate == creature.size() and not appena.is_empty():
		if appena.size() == 1 and tappate == 0:
			return "nessuna creatura può attaccare, %s è appena entrata in campo." % _nome(appena[0], stato)
		return "nessuna creatura può attaccare: sono appena entrate in campo o tappate."
	if tappate == creature.size():
		return "le tue creature sono tutte tappate."
	return ""


## «Blor the Impervious non può attaccare IA 3 (Promise of Loyalty).»
static func _perche_dal_ponte(stato: StatoPartita, motivo: Dictionary) -> String:
	var nome := _nome(_numero(motivo.get("carta"), -1), stato)
	var altre := _numero(motivo.get("altre"), 0)
	var chi := nome
	if altre == 1:
		chi += " e un'altra creatura"
	elif altre > 1:
		chi += " e altre %d creature" % altre
	var testo := chi + (" non può attaccare" if altre == 0 else " non possono attaccare")
	var avversario := _numero(motivo.get("avversario"), -1)
	if avversario >= 0:
		testo += " " + _nome_giocatore(avversario, stato)
	# Una creatura che si ferma da sé (Bloodcrazed Goblin): il suo nome c'è già
	var cause: Array = motivo.get("cause", []).filter(func(c: Variant) -> bool: return str(c) != nome)
	return testo + (" (%s)." % ", ".join(cause) if not cause.is_empty() else ".")


static func ha_rapidita(s: Dictionary) -> bool:
	return TestiTavolo.ha_parola_chiave(s, "HASTE")


func _racconta_pila(o: Dictionary, id_pila: int, stato: StatoPartita, giro: int) -> void:
	if o.is_empty():
		return
	var chi := _numero(o.get("ActivatingPlayer"), -1)
	var fonte := _numero(o.get("SourceCard"), -1)
	var nome := _nome(fonte, stato)
	var verbo := "lancia"
	if o.get("Ability") == true:
		verbo = "innesca" if _numero(o.get("SourceTrigger"), -1) >= 0 else "attiva"
	var carte_bersaglio: Array = []
	for c in (o.get("TargetCards") if o.get("TargetCards") is Array else []):
		carte_bersaglio.append(int(c))
	var giocatori_bersaglio: Array = []
	for g in (o.get("TargetPlayers") if o.get("TargetPlayers") is Array else []):
		giocatori_bersaglio.append(int(g))
	var su: Array = []
	for c in carte_bersaglio:
		su.append(_nome(c, stato) + (" (tua)" if _numero(stato.carta(c).get("Controller"), -1) == stato.io() and chi != stato.io() else ""))
	for g in giocatori_bersaglio:
		su.append("te" if g == stato.io() else _nome_giocatore(g, stato))
	var testo := "%s %s" % [verbo, nome]
	if not su.is_empty():
		testo += " su " + ", ".join(su)
	_aggiungi(giro, chi, testo, fonte)
	# Un avversario prende di mira te o una tua carta: riquadro al centro finché non premi OK
	var io := stato.io()
	if io < 0 or chi == io:
		return
	var mie: Array = carte_bersaglio.filter(func(c: int) -> bool: return _numero(stato.carta(c).get("Controller"), -1) == io)
	if mie.is_empty() and not io in giocatori_bersaglio:
		return
	var zone := {}
	var tappate := {}
	for c in mie:
		zone[c] = String(stato.carta(c).get("Zone", ""))
		tappate[c] = stato.carta(c).get("Tapped") == true
	riquadri_creati += 1
	riquadri.append({"pila": id_pila, "fonte": fonte, "chi": chi, "verbo": verbo, "carte": mie,
		"te": io in giocatori_bersaglio, "zone": zone, "tappate": tappate, "vita": stato.giocatore(io).get("Life"),
		"descrizione": String(o.get("Description", "")) if o.get("Description") != null else ""})


## Cosa è successo al bersaglio di un riquadro, rispetto a quando la magia è arrivata.
static func esito_riquadro(r: Dictionary, stato: StatoPartita) -> String:
	var parti: Array = []
	for c in r.get("carte", []):
		var prima := String(r["zone"].get(c, ""))
		var adesso := String(stato.carta(int(c)).get("Zone", ""))
		var nome := _nome(int(c), stato)
		if adesso == prima or adesso == "":
			var tappata: bool = stato.carta(int(c)).get("Tapped") == true
			if adesso == "Battlefield" and r.get("tappate", {}).has(c) and tappata != bool(r["tappate"][c]):
				parti.append("%s: %s" % [nome, "tappata" if tappata else "stappata"])
			else:
				parti.append("%s: ancora in campo" % nome if adesso == "Battlefield" else "%s: in attesa" % nome)
		else:
			parti.append("%s: %s" % [nome, DOVE.get(adesso, adesso)])
	if r.get("te", false):
		var io := stato.io()
		var vita: Variant = stato.giocatore(io).get("Life")
		if r.get("vita") != null and vita != null and int(vita) != int(r["vita"]):
			var diff := int(vita) - int(r["vita"])
			parti.append(("hai perso %d punti vita" % -diff) if diff < 0 else ("hai guadagnato %d punti vita" % diff))
	var in_pila := false
	for o in stato.partita().get("Stack", []) if stato.partita().get("Stack") is Array else []:
		if int(o) == int(r.get("pila", -1)):
			in_pila = true
	if parti.is_empty() or (in_pila and parti.all(func(t: String) -> bool: return t.ends_with("ancora in campo"))):
		return "In attesa sulla pila: puoi ancora rispondere." if in_pila else "Risolta."
	return "\n".join(parti)


const DOVE := {
	"Graveyard": "finita nel cimitero",
	"Exile": "finita in esilio",
	"Hand": "tornata in mano",
	"Library": "tornata nel grimorio",
	"Command": "tornata nella zona di comando",
	"Battlefield": "in campo",
	"Stack": "sulla pila",
}


func _racconta_zona(c: int, da: String, a: String, stato: StatoPartita, giro: int) -> void:
	var carta := stato.carta(c)
	var chi := _numero(carta.get("Controller"), _numero(carta.get("Owner"), -1))
	var nome := _nome(c, stato)
	var testo := ""
	match [da, a]:
		["Battlefield", "Graveyard"]:
			testo = "%s va al cimitero" % nome
		["Battlefield", "Exile"], ["Hand", "Exile"], ["Stack", "Exile"]:
			testo = "%s va in esilio" % nome
		["Battlefield", "Hand"], ["Graveyard", "Hand"], ["Exile", "Hand"]:
			testo = "%s torna in mano" % nome
		["Battlefield", "Library"]:
			testo = "%s torna nel grimorio" % nome
		["Battlefield", "Command"], ["Graveyard", "Command"], ["Exile", "Command"]:
			testo = "%s torna nella zona di comando" % nome
		["Hand", "Graveyard"]:
			testo = "scarta %s" % nome
		["Graveyard", "Battlefield"], ["Exile", "Battlefield"], ["Library", "Battlefield"], ["Command", "Battlefield"]:
			testo = "%s entra in campo" % nome
		["Hand", "Battlefield"]:
			testo = ("gioca %s" if String(stato.stato_carta(c).get("Type", "")).contains("Land") else "mette in campo %s") % nome
	if testo != "":
		_aggiungi(giro, chi, testo, c)


func _racconta_attacchi(stato: StatoPartita, giro: int, turno: int) -> void:
	var gruppi: Variant = stato.partita().get("CombatView", [])
	if not gruppi is Array:
		return
	# Forge fa un gruppo per ogni attaccante: qui si mettono insieme per chi attacca e chi è attaccato
	var ordine: Array = []
	var per_chiave := {}
	for gruppo in gruppi:
		var attaccanti: Array = []
		for a in (gruppo.get("attaccanti") if gruppo.get("attaccanti") is Array else []):
			attaccanti.append(int(a))
		if attaccanti.is_empty():
			continue
		var chi := _numero(stato.carta(attaccanti[0]).get("Controller"), -1)
		if chi == stato.io():
			_turno_attaccato = turno
		var difensore := "?"
		var d: Variant = gruppo.get("difensore")
		if d is Dictionary:
			var id := int(d.get("id", -1))
			if String(d.get("rif", "")) == "giocatore":
				difensore = "te" if id == stato.io() else _nome_giocatore(id, stato)
			else:
				difensore = _nome(id, stato)
		var chiave := "%d|%s" % [chi, difensore]
		if not per_chiave.has(chiave):
			per_chiave[chiave] = {"chi": chi, "difensore": difensore, "attaccanti": []}
			ordine.append(chiave)
		per_chiave[chiave]["attaccanti"].append_array(attaccanti)
	for chiave in ordine:
		var g: Dictionary = per_chiave[chiave]
		var att: Array = g["attaccanti"]
		var con := ""
		if att.size() <= 2:
			con = " e ".join(att.map(func(c: int) -> String: return _nome(c, stato)))
		else:
			con = "%d creature" % att.size()
		_aggiungi(giro, int(g["chi"]), "attacca %s con %s" % [g["difensore"], con], att[0] if att.size() == 1 else -1)


func _aggiungi(giro: int, chi: int, testo: String, carta: int, avviso := false) -> void:
	voci.append({"giro": giro, "chi": chi, "testo": testo, "carta": carta, "avviso": avviso, "ms": Time.get_ticks_msec()})
	if avviso:
		_avviso_recente = voci[-1]
	verbi_visti["%d %s" % [chi, testo.get_slice(" ", 0)]] = true
	if voci.size() > MASSIMO_VOCI:
		voci = voci.slice(voci.size() - MASSIMO_VOCI)


## L'attacco saltato: la frase intera nella cronistoria; al centro il cenno se il motivo è ovvio, se no il perché.
func _avvisa_attacco(giro: int, perche: String, ovvio: bool) -> void:
	_aggiungi(giro, -1, "Attacco saltato: " + perche, -1, true)
	_avviso_recente["cenno"] = ovvio
	_avviso_recente["al_centro"] = CENNO_ATTACCO if ovvio else perche


## L'ultima voce di avviso, o {} (per il foglietto al centro). Si tiene da parte: cercandola fra le ultime voci
## spariva dopo un attimo, perché il turno dell'IA dopo ne aggiunge tante in fretta.
func ultimo_avviso() -> Dictionary:
	return _avviso_recente


static func _nome(c: int, stato: StatoPartita) -> String:
	if c < 0:
		return "una carta"
	var n: Variant = stato.stato_carta(c).get("Name")
	return "una carta coperta" if n == null or String(n) == "" else String(n)


static func _nome_giocatore(g: int, stato: StatoPartita) -> String:
	var n: Variant = stato.giocatore(g).get("Name")
	return "?" if n == null else String(n)


static func _numero(v: Variant, altrimenti := 0) -> int:
	if v == null:
		return altrimenti
	if v is Dictionary:
		return int(v.get("id", altrimenti))
	return int(v)
