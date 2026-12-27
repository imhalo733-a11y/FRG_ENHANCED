## Le frasi e i conti del tavolo che non dipendono da ciò che è disegnato: come si scrivono i pulsanti, i messaggi di
## Forge, i segnalini, il costo in mana. Solo funzioni statiche: stesso ingresso, stessa risposta.
class_name TestiTavolo
extends RefCounted

const REGOLA_RADIAZIONI := "All'inizio della prima fase principale del suo turno, chi ha segnalini radiazione macina tante carte quanti sono i segnalini. Per ogni carta non terra macinata perde 1 punto vita e un segnalino radiazione."
const SPIEGAZIONE_RADIAZIONI := "Radiazioni. " + REGOLA_RADIAZIONI
## Nomi italiani dei segnalini più comuni (Forge manda il nome inglese del tipo, per esempio «P1P1», «GOLD»).
const NOMI_SEGNALINI := {"P1P1": "+1/+1", "M1M1": "−1/−1", "LOYALTY": "Fedeltà", "DEFENSE": "Difesa",
	"GOLD": "Oro", "CHARGE": "Carica", "LORE": "Sapere", "TIME": "Tempo", "OIL": "Olio", "SHIELD": "Scudo",
	"STUN": "Stordimento", "FLYING": "Volare", "LEVEL": "Livello", "FADE": "Svanire", "AGE": "Età",
	"STORAGE": "Deposito", "QUEST": "Missione", "DIVINITY": "Divinità", "BLOOD": "Sangue", "INFECTION": "Infezione",
	"VERSE": "Verso", "FLOOD": "Inondazione", "ICE": "Ghiaccio", "FUNGUS": "Fungo", "KI": "Ki", "LUCK": "Fortuna",
	"FINALITY": "Finalità", "BRIBERY": "Corruzione", "COIN": "Moneta", "ENERGY": "Energia", "EXPERIENCE": "Esperienza",
	"POISON": "Veleno", "INCARNATION": "Incarnazione", "VELOCITY": "Velocità", "DOOM": "Fato", "EGG": "Uovo"}
const NOMI_COLORI := {"W": "bianco", "U": "blu", "B": "nero", "R": "rosso", "G": "verde", "C": "incolore"}
## Lettere per riga di un suggerimento al passaggio del mouse.
const SUGGERIMENTO_LARGO := 60
const FINE_TURNO := "Fine turno"
const ALL_ATTACCO := "Vai all'attacco"
## Come si dice no a un effetto facoltativo, secondo che cosa chiede Forge.
const RINUNCE := {"scarta": "Non scartare", "acrifica": "Non sacrificare", "esilia": "Non esiliare"}


## Le lettere nell'anello quando l'illustrazione del comandante non c'è: «Tu», un nome corto per intero
## («IA 1»), altrimenti le iniziali delle prime due parole.
static func sigla_giocatore(nome: String, sono_io: bool) -> String:
	if sono_io:
		return "Tu"
	if nome.length() <= 4:
		return nome
	var parole := nome.split(" ", false)
	var sigla := ""
	for p in parole.slice(0, 2):
		sigla += p.substr(0, 1).to_upper()
	return sigla


## Quanti segnalini di un tipo ci sono: Forge li manda come elenco, un elemento per segnalino
## (["RAD", "RAD"]), oppure come dizionario tipo → quanti.
static func conta_segnalini(segnalini: Variant, tipo: String) -> int:
	if segnalini is Dictionary:
		return int((segnalini as Dictionary).get(tipo, 0))
	var n := 0
	if segnalini is Array:
		for x in segnalini:
			if tipo_segnalino(x) == tipo:
				n += 1
	return n


## Nome breve e spiegazione italiana di una carta della zona di comando che non è un comandante.
static func descrizione_effetto(s: Dictionary) -> Dictionary:
	var nome := _parola(s.get("Name"))
	if nome == "":
		return {}
	var testo := CartaVista.testo_regole(s)
	var pulito := RegEx.create_from_string(" \\(\\d+\\)").sub(nome, "", true)
	if nome == "Radiation":
		# Prova a 4 del 13/12/2026: l'effetto delle radiazioni (Fallout) non ha testo stampato
		return {"nome": "Radiazioni", "tipo": "radiazioni", "spiegazione": SPIEGAZIONE_RADIAZIONI}
	if nome == "The Monarch":
		return {"nome": "Monarca", "spiegazione": "Monarca: alla fine del suo turno pesca una carta. Se una creatura gli infligge danno da combattimento, il controllore di quella creatura diventa il Monarca."}
	if nome.contains("Initiative"):
		return {"nome": "Iniziativa", "spiegazione": "Iniziativa: avanza nel Sottosuolo quando la prende e all'inizio del suo mantenimento. Se una creatura gli infligge danno da combattimento, il controllore di quella creatura prende l'iniziativa."}
	if _parola(s.get("Type")).contains("Dungeon"):
		return {"nome": "Dungeon", "spiegazione": pulito + ("\n" + testo if testo != "" else "")}
	if nome.begins_with("Emblem") or _parola(s.get("Type")).contains("Emblem"):
		return {"nome": "Emblema", "spiegazione": pulito.trim_prefix("Emblem - ") + ("\n" + testo if testo != "" else "")}
	if pulito.ends_with("'s Effect"):
		return {"nome": "Effetto", "spiegazione": "Effetto di " + pulito.trim_suffix("'s Effect") + ("\n" + testo if testo != "" else "")}
	return {"nome": pulito, "spiegazione": testo if testo != "" else pulito}


## Il tipo di un segnalino come testo. Quasi sempre è già un testo («P1P1»), ma i segnalini-abilità
## (Rule 122.1b: «Vigilanza», «Volare»…) arrivano come oggetto con la parola chiave dentro: si cerca
## il primo testo utile («original», «name», «keyword»). Un valore senza testo si salta, senza errori.
static func tipo_segnalino(x: Variant) -> String:
	if x is String or x is StringName:
		return str(x)
	if x is Dictionary:
		for chiave in ["original", "name", "keyword", "type"]:
			if (x as Dictionary).has(chiave):
				var t := tipo_segnalino((x as Dictionary)[chiave])
				if t != "":
					return t
		for v in (x as Dictionary).values():
			var t := tipo_segnalino(v)
			if t != "":
				return t
	return ""


## «Oro 2», «+3/+3»: i segnalini su una carta, dal nome del tipo che manda Forge.
## Forge tiene i segnalini in un Multiset: il ponte lo manda come elenco con un elemento per segnalino
## (["P1P1", "P1P1", "GOLD"]); si accetta anche un dizionario tipo → quanti.
static func testi_segnalini(segnalini: Variant) -> Array:
	var r: Array = []
	if segnalini is Array:
		var conti := {}
		for x in segnalini:
			var t := tipo_segnalino(x)
			if t != "":
				conti[t] = int(conti.get(t, 0)) + 1
		segnalini = conti
	if not segnalini is Dictionary:
		return r
	var tipi: Array = (segnalini as Dictionary).keys()
	tipi.sort()
	# Deciso con il responsabile il 13/12/2026: «+1/+1 1» confondeva (il secondo numero era il conteggio).
	# I +1/+1 e i −1/−1 si sommano nella scritta («+2/+2», «−1/−1»), senza conteggio; gli altri nome e numero.
	var forza := int(segnalini.get("P1P1", 0)) - int(segnalini.get("M1M1", 0))
	var forza_scritta := false
	for tipo in tipi:
		if str(tipo) in ["P1P1", "M1M1"]:
			if not forza_scritta and forza != 0:
				r.append(("+%d/+%d" if forza > 0 else "−%d/−%d") % [absi(forza), absi(forza)])
			forza_scritta = true
			continue
		var quanti := int(segnalini[tipo])
		if quanti <= 0:
			continue
		var nome: String = NOMI_SEGNALINI.get(str(tipo), str(tipo).capitalize())
		r.append("%s %d" % [nome, quanti])
	return r


static func testo_danno(danno: int) -> String:
	return "1 danno" if danno == 1 else "%d danni" % danno


## La carta ha la parola chiave di Forge (per esempio «INDESTRUCTIBLE»), anche data da un'altra carta.
## Il ponte manda «Keywords» come elenco di {"keyword", "original", ...}; per sicurezza si accetta anche il testo.
static func ha_parola_chiave(s: Dictionary, chiave: String) -> bool:
	var parole: Variant = s.get("Keywords")
	if parole is Array:
		for k in parole:
			if k is Dictionary and String(k.get("keyword", "")) == chiave:
				return true
			if k is String and k.to_upper().replace(" ", "").begins_with(chiave):
				return true
	return false


## Il testo di una voce visto da te: «Tu lancia» diventa «Tu lanci», «te» resta com'è.
static func testo_voce(voce: Dictionary, mio: bool) -> String:
	var t := String(voce.get("testo", ""))
	if not mio:
		return t
	for verbo in [["lancia ", "lanci "], ["attiva ", "attivi "], ["innesca ", "inneschi "], ["gioca ", "giochi "],
			["crea ", "crei "], ["scarta ", "scarti "], ["attacca ", "attacchi "], ["mette ", "metti "]]:
		if t.begins_with(verbo[0]):
			return verbo[1] + t.substr(verbo[0].length())
	return t


## Prova a 4 del 13/12/2026 (Leyline Tyrant): Forge accende «Auto» solo se il mana che hai basta a pagare il costo.
## Spento voleva dire «non hai abbastanza mana», ma non lo diceva nessuno.
## «Auto» spento (Forge lo accende solo se il mana basta), con le scritte vere dei pulsanti.
static func avviso_senza_mana(ok: String, annulla: String) -> String:
	return "«%s» è spento: con il mana che hai adesso il costo non si può pagare. Se non hai altro modo, premi «%s»." % [ok, annulla]


## Prova sulla 0.7.0-alpha.20: Spinerock Knoll attivata senza i 7 danni. Attivarla è legale (Forge controlla la
## condizione solo quando l'abilità si risolve), ma adesso pagando non succederebbe nulla: lo si dice prima.
static func avviso_condizione(abilita: String, annulla: String) -> String:
	return "Attenzione: la condizione di questa abilità adesso non è soddisfatta, quindi pagando non succederà nulla.\n«%s»\nPer non attivarla premi «%s»." % [abilita, annulla]


## Prova sulla 0.7.0-alpha.20 (15/12/2026): «OK» e «Annulla» di Forge non dicono che cosa fanno («Annulla» per
## non pagare un costo facoltativo, «OK» per non bloccare). Qui si sceglie la scritta che dice l'azione vera;
## il pulsante fa sempre la stessa cosa (al ponte va comunque «ok» o «annulla»).
## «c»: pagamento (dal prompt: tipo, condizione), priorita, pila, attacco_contro, attacco, miei_attaccanti,
## blocchi, miei_bloccanti.
static func etichette_pulsanti(ok: String, annulla: String, c: Dictionary) -> Dictionary:
	var r := {"ok": ok, "annulla": annulla}
	var pagamento: Dictionary = c.get("pagamento", {}) if c.get("pagamento") is Dictionary else {}
	if ok == "Auto":
		r["ok"] = "Paga in automatico"
		if annulla == "Annulla":
			match String(pagamento.get("tipo", "")):
				"effetto":
					r["annulla"] = "Non pagare"
				"magia":
					r["annulla"] = "Annulla il lancio"
				"abilita":
					r["annulla"] = "Lascia stare" if String(pagamento.get("condizione", "")) != "" else "Annulla l'attivazione"
		return r
	if c.get("attacco", false):
		if ok == "OK":
			r["ok"] = "Attacca" if int(c.get("miei_attaccanti", 0)) > 0 else "Non attaccare"
		if annulla == "Alpha Strike":
			r["annulla"] = "Attacca con tutte"
		elif annulla == "Ritira":
			r["annulla"] = "Ritira tutte"
		return r
	if c.get("blocchi", false):
		if ok == "OK":
			r["ok"] = "Blocca" if int(c.get("miei_bloccanti", 0)) > 0 else "Non bloccare"
		return r
	if c.get("priorita", false) and ok == "OK":
		if c.get("attacco_contro", false):
			r["ok"] = "Vai ai blocchi"
		elif int(c.get("pila", 0)) > 0:
			r["ok"] = "Risolvi"
		else:
			r["ok"] = String(c.get("prossimo", "Avanti"))
			# Nell'ultima fase i due pulsanti direbbero la stessa cosa: ne resta uno
			if r["ok"] == FINE_TURNO and annulla == "Concludi il turno":
				r["annulla"] = ""
			# Con una creatura pronta il pulsante piccolo dice che cosa perdi (mockup approvato il 23/12/2026)
			elif r["ok"] == ALL_ATTACCO and annulla == "Concludi il turno":
				r["annulla"] = "Concludi senza attaccare"
		return r
	if annulla == "Annulla":
		match String(c.get("annullare", "")):
			"effetto":
				# Un effetto facoltativo che si sta risolvendo (Hazoret's Monument: «puoi scartare una carta»)
				r["annulla"] = "Salta"
				for parola in RINUNCE:
					if String(c.get("testo", "")).contains(parola):
						r["annulla"] = RINUNCE[parola]
			"magia":
				r["annulla"] = "Annulla il lancio"
	return r


## Il nome del passo in cui si va con il pulsante principale, quando la pila è vuota (prova del responsabile del
## 23/12/2026: «Passa, vai avanti» non diceva niente). «attacco_possibile»: hai creature che possono attaccare.
static func prossimo_passo(fase: String, mio_turno: bool, attacco_possibile: bool, attaccanti: bool) -> String:
	if fase == "COMBAT_DECLARE_ATTACKERS" and attaccanti:
		return "Vai ai blocchi"
	if fase == "COMBAT_DECLARE_BLOCKERS" and attaccanti:
		return "Vai ai danni"
	if mio_turno and fase in ["MAIN1", "COMBAT_BEGIN"] and attacco_possibile:
		return ALL_ATTACCO
	if mio_turno and fase == "MAIN2":
		return FINE_TURNO
	return "Avanti"


## Fino a quando si possono giocare le carte dall'esilio (le scadenze di DallEsilio, nel ponte). Vuoto se non c'è un
## turno da dire, o se le carte ne hanno di diverse e nessuna finisce adesso.
static func testo_scadenza(scadenze: Array) -> String:
	if scadenze.is_empty():
		return ""
	var uguali := scadenze.all(func(s: String) -> bool: return s == scadenze[0])
	if not uguali:
		return "alcune solo in questo turno" if "questoTurno" in scadenze else ""
	match String(scadenze[0]):
		"questoTurno":
			return "solo in questo turno"
		"ancheProssimoTurno":
			return "anche nel prossimo turno"
		"finoAlProssimoTurno":
			return "fino al prossimo turno"
	return ""


## Le due righe sotto una carta nella finestra dell'esilio: chi l'ha esiliata, e che cosa ci puoi fare. «scadenza» è null
## se non la puoi giocare. Partita del responsabile del 26/12/2026: «non capisco cosa mi sta facendo arrivare carte dall'esilio».
static func righe_esilio(da: String, coperta: bool, scadenza: Variant) -> Array:
	var sotto := ""
	if scadenza != null:
		sotto = testo_scadenza([scadenza])
		if sotto == "":
			sotto = "puoi giocarla"
	elif coperta:
		sotto = "coperta, la vedi solo tu"
	return ["Da " + da.get_slice(",", 0) if da != "" else "", sotto]


## Accanto alla mano: chi ti fa giocare le carte dall'esilio. Con più fonti il dettaglio è nella finestra dell'esilio.
static func fonti_esilio(da: Array) -> String:
	if da.is_empty() or "" in da:
		return ""
	return "grazie a " + String(da[0]).get_slice(",", 0) if da.all(func(n: String) -> bool: return n == da[0]) else "da carte diverse"


## L'ultima frase delle istruzioni di attacco e blocco, secondo la scritta del pulsante principale.
static func frase_conferma(ok: String) -> String:
	match ok:
		"Non bloccare":
			return "Se non vuoi bloccare premi «Non bloccare»."
		"Non attaccare":
			return "Se non vuoi attaccare premi «Non attaccare»."
	return "Poi premi «%s»." % ok


## Il pagamento è aperto («Auto» fra i pulsanti) ma Forge non trova il mana per pagarlo da solo.
static func senza_pagamento_automatico(pulsanti: Dictionary) -> bool:
	var ok: Dictionary = pulsanti.get("ok", {}) if pulsanti.get("ok") is Dictionary else {}
	return _parola(ok.get("testo")) == "Auto" and ok.get("attivo") != true


## Il numero scelto si può pagare con il mana che hai (sempre vero senza il calcolo del ponte).
static func numero_pagabile(mana: Variant, valore: int) -> bool:
	return not (mana is Dictionary) or (mana as Dictionary).is_empty() or valore <= _numero(mana.get("puoi"))


## Le righe sul mana di una scelta di X (dal ponte, ManaPerX): quanto puoi ancora pagare, quanto paghi e che cosa
## ottieni. Prova a 4 del 13/12/2026: con Leyline Tyrant Forge proponeva numeri che non potevi pagare.
static func righe_mana(mana: Dictionary, valore: int) -> Dictionary:
	var colore := _parola(mana.get("colore"))
	var nome := ("mana " + String(NOMI_COLORI.get(colore, ""))).strip_edges() if colore != "" else "mana"
	var puoi := _numero(mana.get("puoi"))
	var riserva := _numero(mana.get("riserva"))
	var troppo := valore > puoi
	# X di una magia che stai lanciando (prova sulla 0.7.0-alpha.18, Magmaquake {X}{R}{R}): il ponte manda il
	# massimo di X già tolta la parte fissa del costo e il mana che per questa magia non vale
	if mana.has("fisso"):
		var fisso := _parola(mana.get("fisso"))
		var oltre := (" (paghi anche %s)" % fisso) if fisso != "" else ""
		var riga_x := "Con il mana che hai X può valere al massimo %d%s." % [puoi, oltre]
		var scelta_x := ""
		if troppo:
			scelta_x = "Con X = %d non riusciresti a pagare: il massimo è %d." % [valore, puoi]
		else:
			scelta_x = ("Paghi X = %d" % valore) + ((" più %s." % fisso) if fisso != "" else ".")
		return {"disponibile": riga_x, "scelta": scelta_x, "troppo": troppo, "massimo": puoi}
	var disponibile := "Puoi pagare ancora al massimo %d %s" % [puoi, nome]
	if riserva > 0:
		disponibile += " (%d già nella tua riserva)" % riserva
	disponibile += "."
	var scelta := ""
	if troppo:
		scelta = "Con %d non riuscirai a pagare: il massimo è %d." % [valore, puoi]
	elif valore == 0:
		scelta = "Con 0 non paghi niente: X vale 0."
	else:
		scelta = "Paghi %d %s" % [valore, nome]
		var effetto := _parola(mana.get("effetto"))
		scelta += (": X = %d per «%s»" % [valore, effetto]) if effetto != "" else "."
	return {"disponibile": disponibile, "scelta": scelta, "troppo": troppo, "massimo": puoi}


## Una riga da ordinare: numero del posto, la carta piccola (solo se le voci vengono da carte diverse),
## il testo intero, ▲ ▼. Si può trascinare su un'altra riga per scambiarle.
## Testi delle righe dell'ordine: senza i numeri interni delle carte; se tutte le righe hanno lo stesso testo
## con fra parentesi quadre solo i dettagli diversi, il testo va sopra una volta sola («comune») e ogni riga
## mostra i dettagli. Per il Monarca ogni riga dice chi lo diventa. «controllore» dà il nome del controllore
## di una carta dal suo numero.
static func testi_ordine(testi: Array, controllore: Callable) -> Dictionary:
	var numeri := RegEx.create_from_string(" \\((\\d+)\\)")
	var dettagli := RegEx.create_from_string("^(.*?)\\s*\\[(.*)\\]\\s*$")
	var righe: Array = []
	var comune := ""
	var tutte_uguali := testi.size() > 1
	var parti: Array = []
	for t in testi:
		var m := dettagli.search(String(t))
		parti.append(m)
		if m == null or (comune != "" and m.get_string(1) != comune):
			tutte_uguali = false
		elif comune == "":
			comune = m.get_string(1)
	if not tutte_uguali:
		for t in testi:
			righe.append(numeri.sub(String(t), "", true))
		return {"comune": "", "righe": righe}
	var monarca := comune.contains("becomes the monarch")
	for m in parti:
		var d: String = m.get_string(2)
		var fonte := RegEx.create_from_string("Fonte del danno: (.*?) \\((\\d+)\\)").search(d)
		var quanti := RegEx.create_from_string("Quantità: (\\d+)").search(d)
		if monarca and fonte != null:
			var chi := String(controllore.call(int(fonte.get_string(2))))
			righe.append("%s diventa il Monarca: %s ti ha inflitto %s danni" % [chi if chi != "" else "Il suo controllore",
					fonte.get_string(1), quanti.get_string(1) if quanti != null else "?"])
		else:
			righe.append(numeri.sub(d, "", true).replace(", ", " · "))
	if monarca:
		comune = "Quando una creatura ti infligge danno da combattimento, il suo controllore diventa il Monarca."
	return {"comune": numeri.sub(comune, "", true), "righe": righe}


## I valori del JSON possono essere null: queste due funzioni danno sempre un numero o un testo.
static func _numero(v: Variant, predefinito: int = 0) -> int:
	return predefinito if v == null else int(v)


static func _parola(v: Variant, predefinita: String = "") -> String:
	return predefinita if v == null else str(v)


## Il riquadro della descrizione quando un avversario ti ha appena attaccato e Forge ti dà la priorità nella sua
## dichiarazione degli attaccanti (pila vuota): i bloccanti si scelgono dopo «OK». Vuoto negli altri casi.
static func attacco_contro_di_me(fase: String, turno_altrui: bool, in_pila: int, attaccanti: int, chi: String,
		pulsante_ok: String) -> Dictionary:
	if fase != "COMBAT_DECLARE_ATTACKERS" or not turno_altrui or in_pila > 0 or attaccanti <= 0:
		return {}
	var quante := "una creatura" if attaccanti == 1 else "%d creature" % attaccanti
	return {"titolo": "%s ti attacca" % chi,
		"corpo": "%s ti attacca con %s. Clicca le tue creature che bloccheranno, poi premi «%s». Prima puoi giocare un istantaneo o un'abilità." % [chi, quante, pulsante_ok]}


## Il testo di una richiesta di Forge diviso in titolo e corpo, per il riquadro della descrizione.
## Toglie i numeri interni delle carte («Poggio Spina Rocciosa (85)») e le righe con il solo trattino;
## il riepilogo tecnico della priorità («Priorità: … Turno: … Fase: … Pila: …») diventa un titolo.
static func descrizione_forge(t: String, in_pila: int) -> Dictionary:
	if t.begins_with("Priorità:"):
		# Solo il titolo (scelta del responsabile, 27/12/2026): che cosa si può giocare lo dicono le carte accese, che cosa
		# premere il pulsante arancione
		return {"titolo": "Puoi rispondere" if in_pila > 0 else "Tocca a te", "corpo": ""}
	var senza_numeri := RegEx.create_from_string(" \\(\\d+\\)")
	# Domanda del Commander che Forge scrive solo in inglese (seconda prova di Dani della Fase 7)
	var zona_comando := t.find(": If a commander is in a graveyard or in exile")
	if zona_comando > 0:
		return {"titolo": senza_numeri.sub(t.substr(0, zona_comando), "", true),
			"corpo": "Il tuo comandante è finito nel cimitero o in esilio. Vuoi rimetterlo nella zona di comando? Da lì potrai lanciarlo di nuovo, pagando 2 in più per ogni volta che l'hai già lanciato."}
	var note := RegEx.create_from_string("\\s*\\[[^\\]]*\\]\\s*$")
	var righe: PackedStringArray = []
	for riga in senza_numeri.sub(testo_forge(t), "", true).split("\n"):
		var r := riga.strip_edges()
		if r.begins_with("- "):
			r = r.substr(2).strip_edges()
		# Note interne di Forge, non parole per chi gioca: «[Cambio di zona: …]» in fondo, «Parent
		# Targeted:[…]», «Nome -»
		if r.begins_with("Parent Targeted:"):
			continue
		r = note.sub(r, "").trim_suffix(" -").strip_edges()
		if r != "" and r != "-" and not r in righe:
			righe.append(r)
	var titolo := ""
	# «Nome della carta» da solo sulla prima riga, o «Nome - richiesta»: il nome diventa il titolo
	if righe.size() > 1 and not righe[0].ends_with(".") and not righe[0].ends_with(":") and righe[0].length() <= 40:
		titolo = righe[0]
		righe.remove_at(0)
	elif righe.size() >= 1 and righe[0].contains(" - "):
		var pezzi := righe[0].split(" - ", true, 1)
		if pezzi[0].length() <= 40:
			titolo = pezzi[0]
			righe[0] = pezzi[1]
	return {"titolo": titolo, "corpo": "\n".join(righe)}


## Lo scarto di fine turno: quante carte mancano ancora, contate a ogni scelta (Forge ripete sempre il totale). Vuoto se la
## richiesta è un'altra. All'ultima carta Forge scarta da solo, senza «OK».
static func scarto_fine_turno(t: String, scelte: int) -> Dictionary:
	var r := RegEx.create_from_string("Scegli (\\d+) cart[ae] da scartare: a fine turno puoi tenere in mano al massimo (\\d+) cart").search(t)
	if r == null:
		return {}
	var mancano := maxi(int(r.get_string(1)) - scelte, 0)
	return {"titolo": "Scarta %s%d cart%s" % ["ancora " if scelte > 0 else "", mancano, "a" if mancano == 1 else "e"],
			"corpo": "A fine turno puoi tenerne al massimo %s." % r.get_string(2)}


## La richiesta di Forge con, in fondo, dove si clicca. Vocale del beta tester (23/12/2026): con una contromagia si
## leggeva solo «Le scelte valide hanno il contorno rosa» e si cercavano carte accese sul tavolo, mentre la scelta sta
## nella pila. Forge per una contromagia scrive soltanto «Select target card»: quella riga non dice niente e si toglie.
static func con_dove_scegliere(testo: String, nella_pila: bool, altrove: bool) -> String:
	if not nella_pila:
		return (testo + "\nLe scelte valide hanno il contorno rosa.").strip_edges()
	if altrove:
		return (testo + "\nLe scelte valide hanno il contorno rosa, sul tavolo e nella pila.").strip_edges()
	var dove := "Clicca nella pila, al centro del tavolo: ciò che puoi scegliere ha il contorno rosa."
	return dove if testo.strip_edges() == "Select target card" else testo + "\n" + dove


## Un testo lungo spezzato fra le parole ogni SUGGERIMENTO_LARGO lettere: Godot scrive un suggerimento su una riga sola,
## larga anche quanto tutto lo schermo.
static func a_capo(testo: String) -> String:
	var righe: PackedStringArray = []
	for paragrafo in testo.split("\n"):
		var riga := ""
		for parola in paragrafo.split(" "):
			if riga != "" and riga.length() + 1 + parola.length() > SUGGERIMENTO_LARGO:
				righe.append(riga)
				riga = parola
			else:
				riga += (" " if riga != "" else "") + parola
		righe.append(riga)
	return "\n".join(righe)


## Il testo si legge già sulla carta ingrandita: nelle sue regole o nella riga del tipo. Contano solo lettere e cifre,
## perché Forge cambia a capo e punteggiatura.
static func gia_sulla_carta(testo: String, stato: Dictionary) -> bool:
	if stato.is_empty():
		return false
	var solo_lettere := RegEx.create_from_string("[^\\p{L}\\p{N}]+")
	var cercato := solo_lettere.sub(testo.to_lower(), "", true)
	for scritto: String in [CartaVista.testo_regole(stato), CartaVista._tipo_breve(stato.get("Type"))]:
		if solo_lettere.sub(scritto.to_lower(), "", true).contains(cercato):
			return true
	return false


## Quanto è alto un testo nel riquadro della richiesta, largo «largo».
static func alto_richiesta(testo: String, largo: float) -> float:
	return Stile.CARATTERE.get_multiline_string_size(testo, HORIZONTAL_ALIGNMENT_CENTER, largo, Stile.TESTO_S).y


## Il testo della richiesta che ci sta in «alto» punti. Si accorcia con i puntini, parola per parola, la riga
## «effetto» (che cosa fa la carta: si legge intero nell'ingrandimento); se non c'è o non basta, la riga più lunga.
## La domanda di Forge e gli avvisi su che cosa premere restano interi finché possono.
static func accorcia(testo: String, effetto: String, largo: float, alto: float) -> String:
	if alto_richiesta(testo, largo) <= alto:
		return testo
	var righe := testo.split("\n")
	var quale := righe.find(effetto) if effetto != "" else -1
	while true:
		if quale < 0:
			quale = 0
			for i in righe.size():
				if righe[i].length() > righe[quale].length():
					quale = i
		var parole := righe[quale].trim_suffix("…").split(" ")
		while parole.size() > 3:
			parole.remove_at(parole.size() - 1)
			righe[quale] = " ".join(parole).rstrip(" .,;:") + "…"
			if alto_richiesta("\n".join(righe), largo) <= alto:
				return "\n".join(righe)
		if righe.size() == 1:
			return righe[0]
		# Ridotta all'osso e ancora non basta: via la riga, si passa alla più lunga delle altre
		righe.remove_at(quale)
		if alto_richiesta("\n".join(righe), largo) <= alto:
			return "\n".join(righe)
		quale = -1
	return testo


## Piccole correzioni ai testi italiani di Forge, che non accorda il numero: «Poni 1 carte» → «Poni 1 carta»
## (prova del 08/12/2026).
static func testo_forge(t: String) -> String:
	var r := RegEx.create_from_string("(?<![0-9])1 carte\\b")
	return r.sub(t, "1 carta", true)


## La domanda della mano iniziale con solo l'essenziale: niente il tuo nome davanti, e a due giocatori niente
## «giochi per 2º», che ripete «IA comincia».
static func testo_inizio(t: String, mio_nome: String, quanti: int) -> String:
	var righe: PackedStringArray = []
	for riga in t.split("\n"):
		if mio_nome != "" and riga.begins_with(mio_nome + ", "):
			riga = riga.substr(mio_nome.length() + 2)
			if riga.begins_with("giochi per") and quanti <= 2:
				continue
			riga = riga.left(1).to_upper() + riga.substr(1)
		righe.append(riga)
	return "\n".join(righe)
