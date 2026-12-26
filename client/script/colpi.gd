## I colpi: che cosa si vede quando qualcuno prende danno o perde vita (chiesto dal responsabile il 23/12/2026: «una
## cosa grave, non c'è una animazione quando si perdono punti vita»). In combattimento la creatura si scaglia verso chi
## colpisce e lascia un fendente; una magia o un'abilità lancia una fiammata del colore della sua carta. (Il primo giro
## aveva raggi di luce: «sembrano dei raggi laser, poco adatti al tema magic».) Il bersaglio si accende di rosso e il
## numero scoppia lì sopra e resta fermo il tempo di leggerlo.
##
## In combattimento le creature colpiscono una alla volta, da sinistra a destra, come in Arena (chiesto dal responsabile il
## 25/12/2026): ogni attaccante ha il suo turno, chi lo blocca si scontra con lui, e la vita scende a ogni colpo. Forge i danni
## li ha già fatti tutti: qui si mettono in fila, e quello che succede dopo si vede quando è arrivato l'ultimo (tavolo.gd,
## _in_sospeso); un clic salta la fila. Un mucchio «×N» colpisce come una carta sola, e
## più turni ci sono più sono fitti (FILA). Le magie che fanno danno a più bersagli partono invece tutte insieme.
## Si disegna tutto qui, sopra il tavolo e in punti dello schermo: il piano 3D, la parte pesante, si ridipinge solo
## mentre le creature si scagliano.
## Il tempo è contato in fotogrammi disegnati e non sull'orologio (PASSO_MASSIMO): se il PC si blocca mezzo secondo,
## il colpo si vede dopo, intero, invece di finire mentre lo schermo era fermo.
class_name Colpi
extends Control

## Secondi a velocità normale (Movimenti.durata() li adatta). Durate scelte dal responsabile sul video, il 23/12/2026:
## le prime più lunghe del 20%
const SCATTO := 0.24  # la creatura arriva addosso al bersaglio
const IMPATTO := 0.085  # resta un attimo a contatto
const RITORNO := 0.265  # e torna al suo posto
const FIAMMA := 0.385  # la fiammata da chi colpisce a chi è colpito
const FENDENTE := 0.41
## Una creatura pesante (peso.gd) ci mette fino a tanto in più, per prendere la rincorsa, e arretra di tanti punti
const RINCORSA := 0.14
const INDIETRO := 34.0
const LINGUE := 18  # le macchie di fuoco di una fiammata
const SCOPPIO := 0.145  # il numero arriva grande e si ferma alla sua misura
const LAMPO := 0.48  # il rosso sulla carta o attorno al ritratto
const FERMO := 0.96  # fino a qui il numero si legge pieno
const FINE := 1.32  # poi sfuma
## Quanto resta al suo posto una creatura che muore, prima di andare al cimitero; in combattimento, dal colpo in poi
const ADDIO := 0.66
const ADDIO_DOPO := 0.42
## Fra un attaccante e il successivo: il primo è già sulla via del ritorno
const STACCO := 0.1
## Dal primo attaccante che parte all'ultimo passa al massimo questo: con tanti attaccanti il ritmo accelera
const FILA := 2.4
## Un fotogramma non fa mai avanzare un colpo più di così
const PASSO_MASSIMO := 0.066
## Oltre questo numero le fiammate si confondono: i numeri si vedono tutti, le fiammate in più no
const FIAMME_MASSIME := 16
## Di quanto si sovrappongono due carte che si scontrano, in punti del piano: si devono toccare (chiesto dal
## responsabile il 23/12/2026)
const CONTATTO := 22.0
## Due colpi pesanti più vicini di così, in punti del piano, sono un urto solo
const VICINI := 220.0

var tavolo: Tavolo
## Eventi di Forge arrivati dopo l'ultimo disegno: {da, a, giocatore, quanto, scontro, di}. «di» è l'attaccante del cui turno fa
## parte il danno: chi colpisce, o chi è colpito dal suo bloccante
var _danni: Array = []
var _attaccanti: Array = []  # chi attaccava nel messaggio di prima: chi muore nello scontro sparisce dal combattimento
## Gli attaccanti in fila, finché il loro colpo non arriva: {via, scatto, stacco, danni, vite, partito, nuovo, n}. «via» è quando
## parte, sull'orologio dei colpi; «vite» è la vita che quel colpo fa cambiare
var _turni: Array = []
var _orologio := 0.0
var _numero_turno := 0
var _trattenuti: Dictionary = {}  # creatura che lascia il campo prima del suo colpo -> i movimenti che aspettano il colpo
var _vite: Dictionary = {}  # giocatore -> quanto è cambiata la sua vita dall'ultimo disegno
var _fiamme: Array = []  # {da, a, colore, t}
## creatura che si scaglia -> {t, durata, peso, strada, posto, giro}: «posto» e «giro» sono dove sta da ferma. Si contano qui e
## non in un Tween della carta: un ridisegno del tavolo a metà (il turno che va avanti) lo fermava e l'attacco non si vedeva
## (trovato il 24/12/2026)
var _slanci: Dictionary = {}
var _cadute: Dictionary = {}  # creatura appena morta -> la sua carta ferma sul piano (voli_tavolo.gd, _muore)
static var _bagliore: GradientTexture2D  # una macchia di luce che sfuma verso il bordo
## chiave -> {id, giocatore, quanto, t, centro, forma, fendenti}: «t» è il tempo dal colpo, negativo finché deve arrivare
var _colpi: Dictionary = {}
var _appena_partiti := false


func _init(t: Tavolo) -> void:
	tavolo = t
	name = "Colpi"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	set_process(false)


## I danni di un messaggio del ponte: chi, a chi, quanto.
func ricevi(dati: Dictionary) -> void:
	var fase_danni := TestiTavolo._parola(tavolo.stato.partita().get("Phase")).contains("DAMAGE")
	var attaccanti := _attaccanti
	_attaccanti = []
	for gruppo in tavolo.combattimento._combattimento():
		_attaccanti.append_array(Tavolo._ids(gruppo.get("attaccanti")))
	attaccanti = attaccanti + _attaccanti
	for e in dati.get("eventi", []):
		var tipo := String(e.get("tipo", ""))
		if tipo not in ["GameEventCardDamaged", "GameEventPlayerDamaged"]:
			continue
		var giocatore := tipo == "GameEventPlayerDamaged"
		var a: Variant = e.get("target" if giocatore else "card")
		var da: Variant = e.get("source")
		if a is Dictionary and TestiTavolo._numero(e.get("amount")) > 0:
			var chi := int(da.get("id", -1)) if da is Dictionary else -1
			var bersaglio := int(a.get("id", -1))
			_danni.append({"da": chi, "a": bersaglio, "giocatore": giocatore, "quanto": TestiTavolo._numero(e.get("amount")),
					"scontro": bool(e.get("combat", fase_danni)),
					"di": bersaglio if not giocatore and bersaglio in attaccanti and not chi in attaccanti else chi})


## La vita di un giocatore è cambiata, per un danno o per altro (pagarla, guadagnarla). Quella tolta dagli attaccanti in fila
## scende un colpo alla volta, il resto subito.
func vita(id: int, differenza: int) -> void:
	for turno: Dictionary in _turni:
		if not turno["nuovo"] or differenza >= 0:
			continue
		var danno := 0
		for d in turno["danni"]:
			if d["giocatore"] and d["a"] == id:
				danno += int(d["quanto"])
		danno = mini(danno, -differenza)
		if danno > 0:
			turno["vite"][id] = -danno
			differenza += danno
	if differenza != 0:
		_vite[id] = int(_vite.get(id, 0)) + differenza


## La vita da scrivere accanto al ritratto: quella vera, senza i colpi in fila che non sono ancora arrivati.
func vita_da_vedere(id: int, vera: int) -> int:
	for turno in _turni:
		vera -= int(turno["vite"].get(id, 0))
	return vera


## Il giocatore deve ancora essere colpito da un attaccante in fila?
func aspetta_giocatore(id: int) -> bool:
	return _turni.any(func(t: Dictionary) -> bool: return t["danni"].any(func(d: Dictionary) -> bool: return d["giocatore"] and d["a"] == id))


## La creatura deve ancora colpire o essere colpita in un turno della fila?
func aspetta(id: int) -> bool:
	return _turni.any(func(t: Dictionary) -> bool:
		return t["danni"].any(func(d: Dictionary) -> bool: return d["da"] == id or not d["giocatore"] and d["a"] == id))


## Gli attaccanti stanno colpendo uno alla volta, o cominciano al prossimo disegno.
func in_fila() -> bool:
	return not _turni.is_empty() or not Movimenti.spente() and _danni.any(func(d: Dictionary) -> bool: return d["scontro"])


## Un movimento della creatura «id», che ha già lasciato il campo ma non ha ancora avuto il suo colpo: parte quando arriva.
func trattieni(id: int, movimento: Tween) -> void:
	movimento.pause()
	if not _trattenuti.has(id):
		_trattenuti[id] = []
	_trattenuti[id].append(movimento)


func _lascia_andare(id: int) -> void:
	for movimento: Tween in _trattenuti.get(id, []):
		if movimento.is_valid():
			movimento.play()
	_trattenuti.erase(id)


## Prima del disegno: il danno da combattimento appena arrivato diventa una fila di turni, uno per attaccante. Si guarda il
## tavolo com'era fino a ora, quello che vede chi gioca: i mucchi e l'ordine da sinistra a destra sono quelli.
func prepara() -> void:
	if Movimenti.spente():
		return
	var gruppi := {}  # attaccante, o carta in cima al suo mucchio -> i suoi danni
	for d in _danni:
		if d["scontro"]:
			var chi := _in_cima(int(d["di"]))
			if not gruppi.has(chi):
				gruppi[chi] = []
			gruppi[chi].append(d)
	if gruppi.is_empty():
		return
	_danni = _danni.filter(func(d: Dictionary) -> bool: return not d["scontro"])
	var nuovi: Array = []
	var strada := 0.0
	for chi in gruppi:
		var danni: Array = gruppi[chi]
		# Chi si scontra arriva addosso nello stesso istante: il tempo è quello del più pesante, che prima prende la rincorsa
		var scatto: float = SCATTO + RINCORSA * float(_pesi(danni).values().max())
		_numero_turno += 1
		nuovi.append({"via": 0.0, "scatto": scatto, "stacco": scatto + IMPATTO + STACCO, "danni": danni, "vite": {}, "partito": false,
				"nuovo": true, "n": _numero_turno, "x": _centro(chi, false).x})
		strada += scatto + IMPATTO + STACCO
	nuovi.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["x"] < b["x"] or a["x"] == b["x"] and a["n"] < b["n"])
	strada -= float(nuovi[-1]["stacco"])  # dopo l'ultimo non si aspetta nessuno
	var ritmo := minf(1.0, FILA / maxf(0.01, strada))
	var via := _orologio
	if not _turni.is_empty():
		via = float(_turni[-1]["via"]) + float(_turni[-1]["stacco"])  # prima finiscono quelli con attacco improvviso
	for turno in nuovi:
		turno["via"] = via
		turno["stacco"] *= ritmo
		via += float(turno["stacco"])
	_turni.append_array(nuovi)


func svuota() -> void:
	if not _turni.is_empty():
		tavolo._da_ridisegnare = true  # la vita scritta era quella di prima dei colpi
	for id in _slanci.keys():
		_fine_slancio(id)
	for id in _trattenuti.keys():
		_lascia_andare(id)
	_turni.clear()
	_attaccanti.clear()
	_danni.clear()
	_vite.clear()
	_fiamme.clear()
	_cadute.clear()
	_colpi.clear()
	set_process(false)
	queue_redraw()


## A disegno del tavolo finito: partono tutti insieme i colpi arrivati dall'ultima volta, e il primo attaccante della fila.
func parti() -> void:
	for turno in _turni:
		turno["nuovo"] = false
	if _danni.is_empty() and _vite.is_empty() and _turni.is_empty():
		return
	if Movimenti.spente():
		if _vite.values().any(func(v: int) -> bool: return v < 0):
			tavolo._suoni.suona("danno")
		svuota()
		return
	if not is_processing():
		_appena_partiti = true
	_avvia_turni()
	_colpisci(_danni, _vite, 0.0, "")
	_danni.clear()
	_vite.clear()
	for id in _cadute.keys():
		if not aspetta(id):
			_cadute.erase(id)
	# Sopra le carte che stanno volando
	get_parent().move_child(self, -1)
	set_process(true)
	queue_redraw()


## Partono gli attaccanti arrivati al loro turno.
func _avvia_turni() -> void:
	for turno in _turni:
		if not turno["partito"] and turno["via"] <= _orologio + 0.001:
			turno["partito"] = true
			_colpisci(turno["danni"], turno["vite"], turno["scatto"], "/%d" % turno["n"])


## I turni il cui colpo è arrivato: scende la vita, il numero di prima lascia il posto al nuovo e chi è morto se ne va.
func _arrivano_turni() -> void:
	for turno: Dictionary in _turni.filter(func(t: Dictionary) -> bool: return t["partito"] and _orologio >= t["via"] + t["scatto"]):
		_turni.erase(turno)
		if _turni.is_empty():
			tavolo._da_ridisegnare = true  # adesso si scrive il danno rimasto sulle carte (campo_tavolo.gd)
		var coda := "/%d" % turno["n"]
		for k: String in _colpi.keys():
			var c: Dictionary = _colpi[k]
			if not k.ends_with(coda) and c["t"] >= 0.0 and _colpi.has("%s%d%s" % ["g" if c["giocatore"] else "c", c["id"], coda]):
				_colpi.erase(k)
		for id in turno["vite"]:
			tavolo.voli._vita_colpita(id, tavolo.ritratti._vita(id))
			tavolo._suoni.suona("danno")
		for d in turno["danni"]:
			for id in [d["da"], d["a"]] if not d["giocatore"] else [d["da"]]:
				if not aspetta(id):
					if _trattenuti.has(id):
						tavolo._suoni.suona("muore")
						_lascia_andare(id)
					_cadute.erase(id)


## I colpi di «danni» partono adesso, insieme al cambio di vita «vite». Le creature in combattimento arrivano addosso dopo «scatto»
## secondi. «coda» distingue i numeri di un turno da quelli del turno prima, che si leggono finché il colpo non arriva.
func _colpisci(danni: Array, vite: Dictionary, scatto: float, coda: String) -> void:
	var pesi := _pesi(danni)
	var urti := {}  # chiave del bersaglio -> il peso della creatura più pesante che lo colpisce
	var attese := {}  # chiave del bersaglio -> quanto ci mette il colpo ad arrivare
	var fendenti := {}  # chiave del bersaglio -> da che parte arrivano le creature che lo colpiscono
	var viste := {}
	var per_carta := {}
	for d in danni:
		var a := int(d["a"])
		var da := int(d["da"])
		var giocatore: bool = d["giocatore"]
		if not giocatore:
			per_carta[a] = int(per_carta.get(a, 0)) + int(d["quanto"])
		var chiave := "%s%d" % ["g" if giocatore else "c", a]
		if d["scontro"]:
			attese[chiave] = scatto
			urti[chiave] = maxf(float(urti.get(chiave, 0.0)), float(pesi.get(da, 0.0)))
		var arrivo := _centro(a, giocatore)
		var partenza := _centro(da, false)
		if arrivo == Vector2.INF or partenza == Vector2.INF or partenza.distance_to(arrivo) < 40.0:
			continue
		# Le creature di un mucchio stanno nello stesso posto: una fiammata o un fendente basta
		var quale := "%s>%s" % [partenza.round(), arrivo.round()]
		var nuova := not viste.has(quale)
		viste[quale] = true
		if d["scontro"]:
			if not fendenti.has(chiave):
				fendenti[chiave] = []
			if nuova and (fendenti[chiave] as Array).size() < 3:
				fendenti[chiave].append((arrivo - partenza).angle())
			_scaglia(da, a, giocatore, arrivo, scatto, float(pesi.get(da, 0.0)), danni)
		else:
			attese[chiave] = FIAMMA
			if nuova and _fiamme.size() < FIAMME_MASSIME:
				_fiamme.append({"da": partenza, "a": arrivo, "t": 0.0, "colore": _colore_fiamma(da)})
	var per_posto := {}
	for id in per_carta:
		var centro := _centro(id, false)
		if centro == Vector2.INF:
			continue
		var posto := str(centro.round())
		if not per_posto.has(posto) or int(per_carta[id]) > int(per_carta[per_posto[posto]]):
			per_posto[posto] = id
	for posto in per_posto:
		var id: int = per_posto[posto]
		var chiave := "c%d" % id
		_aggiungi(chiave + coda, id, false, -int(per_carta[id]), attese.get(chiave, 0.0), fendenti.get(chiave, []), urti.get(chiave, 0.0))
		tavolo.voli._conta("colpo")
	for id in vite:
		if int(vite[id]) != 0:
			var chiave := "g%d" % id
			_aggiungi(chiave + coda, id, true, int(vite[id]), attese.get(chiave, 0.0), fendenti.get(chiave, []), urti.get(chiave, 0.0))
			# In combattimento suona quando il colpo arriva (_arrivano_turni), il resto subito
			if int(vite[id]) < 0 and coda == "":
				tavolo._suoni.suona("danno")


## Quanto pesa il colpo di ogni creatura in combattimento: conta tutto il danno che fa, anche diviso fra più bersagli.
static func _pesi(danni: Array) -> Dictionary:
	var somme := {}
	for d in danni:
		if d["scontro"]:
			somme[d["da"]] = int(somme.get(d["da"], 0)) + int(d["quanto"])
	var pesi := {}
	for da in somme:
		pesi[da] = Peso.da_numero(somme[da])
	return pesi


## I colpi pesanti appena arrivati battono sul tavolo: dove si toccano le carte, o sul bordo davanti al ritratto. Più colpi
## vicini ne fanno uno, e tutti insieme un suono solo, quello del più pesante.
func _batti() -> void:
	for c in _colpi.values():
		if not c["aria"] and c["t"] >= -Suoni.ANTICIPO / Movimenti.durata(1.0):
			c["aria"] = true
			tavolo._suoni.suona("aria", c["peso"])
	var arrivati := _colpi.values().filter(func(c: Dictionary) -> bool: return not c["battuto"] and c["t"] >= 0.0)
	if arrivati.is_empty():
		return
	arrivati.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["peso"] > b["peso"])
	var fatti: Array = []
	for c in arrivati:
		c["battuto"] = true
		var misura := CampoTavolo.COMANDO_3D
		var dove := Piano3D.sul_piano(c["centro"]).clamp(misura / 2.0, Piano3D.MISURA - misura / 2.0)
		if fatti.any(func(p: Vector2) -> bool: return p.distance_to(dove) < VICINI):
			continue
		fatti.append(dove)
		tavolo._urti.colpisci(Rect2(dove - misura / 2.0, misura), 0.0, c["peso"], -1 if c["giocatore"] else _in_cima(c["id"]))
	tavolo._suoni.suona("danno")
	tavolo._suoni.suona("schianto", arrivati[0]["peso"])


## Un colpo sullo stesso bersaglio mentre il numero di prima si legge ancora si somma a quello.
func _aggiungi(chiave: String, id: int, giocatore: bool, quanto: int, attesa: float, fendenti: Array, peso := 0.0) -> void:
	var centro := _centro(id, giocatore)
	if centro == Vector2.INF:
		return
	var t := -attesa
	if _colpi.has(chiave) and signi(int(_colpi[chiave]["quanto"])) == signi(quanto):
		quanto += int(_colpi[chiave]["quanto"])
		t = 0.0
		if peso > 0.0:
			t = -attesa  # il numero vecchio aspetta il colpo pesante, che si deve vedere arrivare
	_colpi[chiave] = {"peso": peso, "battuto": peso <= 0.0, "aria": peso <= 0.0, "id": id, "giocatore": giocatore, "quanto": quanto, "t": t, "centro": centro,
			"fendenti": fendenti, "caduta": _cadute.get(id), "adesso": PackedVector2Array(),
			"forma": PackedVector2Array() if giocatore else _forma_alla_partenza(id)}


## La creatura si scaglia addosso al bersaglio e torna dov'era. Se anche il bersaglio la colpisce si vengono incontro e si
## toccano a metà strada. Si muove la carta vera sul piano, anche se il tavolo si ridisegna intanto (continua). «danni» sono i
## colpi che partono insieme a questo.
func _scaglia(id: int, bersaglio: int, giocatore: bool, verso: Vector2, durata: float, peso: float, danni: Array) -> void:
	if not _cadute.has(id):
		id = _in_cima(id)
	var carta := _carta_vera(id)
	if carta == null or _slanci.has(id):
		return
	var mia := _ingombro(carta)
	var altra := null if giocatore else _carta_vera(bersaglio)
	var strada := Vector2.ZERO
	if altra != null:
		strada = _fino_al_contatto(mia, _ingombro(altra))
		if danni.any(func(d: Dictionary) -> bool: return d["scontro"] and not d["giocatore"] and d["da"] == bersaglio and d["a"] == id):
			strada /= 2.0
	else:
		# Un ritratto sta fuori dal piano: la carta arriva al bordo del tavolo più vicino a lui, senza uscirne
		var fine := Piano3D.sul_piano(verso).clamp(mia.size / 2.0, Piano3D.MISURA - mia.size / 2.0)
		strada = fine - mia.get_center()
	var riposo := _riposo(carta)
	CampoTavolo._ferma_moto(carta)
	# (se si stava già spostando, perché la fila si stringe quando una creatura muore, parte da dov'è)
	_slanci[id] = {"t": 0.0, "durata": durata, "peso": peso, "strada": strada, "posto": carta.position, "giro": carta.rotation, "caduta": _cadute.get(id)}
	carta.set_meta("slancio", riposo)
	carta.scale = Vector2.ONE


## Il tavolo si è ridisegnato mentre la creatura «id» si scaglia: il suo posto da ferma può essere cambiato, lo slancio continua.
## Dice se la creatura si sta scagliando.
func continua(id: int, vista: Control) -> bool:
	if not _slanci.has(id) or not tavolo._piano.contiene(vista):
		return false
	vista.set_meta("slancio", [vista.position, vista.rotation])
	_metti_slancio(vista, _slanci[id])
	return true


## La carta dov'è in questo momento dello slancio. Una creatura pesante prima arretra, poi parte di colpo; le altre vanno dritte.
func _metti_slancio(carta: Control, s: Dictionary) -> void:
	var t: float = s["t"]
	var strada: Vector2 = s["strada"]
	var durata: float = s["durata"]
	var rincorsa := durata * 0.45 if s["peso"] > 0.0 else 0.0
	var indietro: Vector2 = -strada.normalized() * INDIETRO * float(s["peso"])
	var fuori := Vector2.ZERO
	if t < rincorsa:
		fuori = indietro * (1.0 - pow(1.0 - t / rincorsa, 2.0))
	elif t < durata:
		fuori = indietro.lerp(strada, pow((t - rincorsa) / (durata - rincorsa), 3.0 if rincorsa > 0.0 else 2.0))
	elif t < durata + IMPATTO:
		fuori = strada
	else:
		fuori = strada * pow(1.0 - minf(1.0, (t - durata - IMPATTO) / RITORNO), 3.0)
	carta.position = s["posto"] + fuori
	carta.rotation = s["giro"]


func _avanza_slanci(passo: float) -> void:
	for id in _slanci.keys():
		var s: Dictionary = _slanci[id]
		var carta := _carta_che_scaglia(id, s)
		s["t"] += passo
		if carta == null or not carta.has_meta("slancio") or s["t"] >= s["durata"] + IMPATTO + RITORNO:
			_fine_slancio(id)
			continue
		# Il posto da fermo può cambiare a metà (la fila si stringe, la carta si stappa): ci si arriva scivolando
		var riposo: Array = carta.get_meta("slancio")
		var parte := minf(1.0, passo * 14.0)
		s["posto"] = (s["posto"] as Vector2).lerp(riposo[0], parte)
		s["giro"] = lerpf(s["giro"], riposo[1], parte)
		_metti_slancio(carta, s)
	if not _slanci.is_empty():
		tavolo._piano.sveglia(0)


## Quella in campo, o la copia ferma se la creatura è morta nello scontro. null se non c'è più.
func _carta_che_scaglia(id: int, s: Dictionary) -> Control:
	if s["caduta"] == null:
		return _carta_vera(id)
	return s["caduta"] as Control if is_instance_valid(s["caduta"]) else null


func _fine_slancio(id: int) -> void:
	var carta := _carta_che_scaglia(id, _slanci[id])
	_slanci.erase(id)
	if carta != null and carta.has_meta("slancio"):
		var riposo: Array = carta.get_meta("slancio")
		carta.position = riposo[0]
		carta.rotation = riposo[1]
		carta.remove_meta("slancio")
		tavolo._piano.sveglia(0)


## La carta di «id» sul piano: quella in campo, o quella appena morta che non è ancora volata via. null se non c'è.
func _carta_vera(id: int) -> Control:
	var v: Variant = _cadute.get(id)
	if v == null:
		v = tavolo._viste.get(_in_cima(id))
	if not is_instance_valid(v) or not tavolo._piano.sul_disegno(v as Control):
		return null
	return v as Control


## Dove sta una carta a movimento finito: [posizione, giro].
static func _riposo(carta: Control) -> Array:
	if carta.has_meta("slancio"):
		return carta.get_meta("slancio")
	if carta.has_meta("moto") and (carta.get_meta("moto") as Tween).is_valid() and carta.has_meta("arrivo"):
		return carta.get_meta("arrivo")
	return [carta.position, carta.rotation]


## Il posto che occupa sul piano una carta a riposo (tappata è larga quanto è alta da dritta).
static func _ingombro(carta: Control) -> Rect2:
	var r := _riposo(carta)
	var misura := Vector2(carta.size.y, carta.size.x) if absf(sin(float(r[1]))) > 0.5 else carta.size
	return Rect2(Vector2(r[0]) + carta.size / 2.0 - misura / 2.0, misura)


## Quanta strada fa «a» verso «b», in linea retta fra i centri, perché i bordi si sovrappongano di CONTATTO.
static func _fino_al_contatto(a: Rect2, b: Rect2) -> Vector2:
	var fra := b.get_center() - a.get_center()
	var somma := (a.size + b.size) / 2.0 - Vector2.ONE * CONTATTO
	var parte := 0.0
	for asse in 2:
		if absf(fra[asse]) > 0.01:
			parte = maxf(parte, (absf(fra[asse]) - somma[asse]) / absf(fra[asse]))
	return fra * clampf(parte, 0.0, 1.0)


## La carta che si vede per «id»: lei, o quella in cima al suo mucchio.
func _in_cima(id: int) -> int:
	for primo in tavolo._membri:
		if id in tavolo._membri[primo]:
			return primo
	return id


## Il colore della fiammata: quello della carta da cui viene, acceso; brace per le carte senza un colore solo.
func _colore_fiamma(id: int) -> Color:
	var colori := TestiTavolo._parola(tavolo.stato.stato_carta(id).get("Colors"))
	return Mana.FIAMME.get(colori, Stile.COMBATTIMENTO)


## Dove si vede adesso, sullo schermo, una carta o il ritratto di un giocatore; se la carta non c'è più, dov'era.
func _centro(id: int, giocatore: bool) -> Vector2:
	if giocatore:
		return tavolo.ritratti._centri_giocatore.get(id, Vector2.INF)
	if tavolo.voli._disegnata(id):
		return tavolo.voli._centro_carta(id)
	if tavolo._dove_prima.has(id):
		return Vector2(tavolo._dove_prima[id]["pos"]) + Vector2(tavolo._dove_prima[id]["misura"]) / 2.0
	return Vector2.INF


static func _mezzo(forma: PackedVector2Array) -> Vector2:
	var r := Rect2(forma[0], Vector2.ZERO)
	for p in forma:
		r = r.expand(p)
	return r.get_center()


## Il contorno sullo schermo di una carta del piano, con la prospettiva.
static func _forma(pos: Vector2, misura: Vector2, giro: float) -> PackedVector2Array:
	var centro := pos + misura / 2.0
	var r := PackedVector2Array()
	for p in Piano3D.contorno(Rect2(-misura / 2.0, misura), Stile.RAGGIO_CARTA, 3):
		r.append(Piano3D.sullo_schermo(centro + p.rotated(giro)))
	return r


## La carta da ferma quando il colpo parte: nella fila il tavolo può essersi già ridisegnato senza di lei.
func _forma_alla_partenza(id: int) -> PackedVector2Array:
	var a: Dictionary = tavolo._attuale.get(id, {})
	var ferma: Variant = _cadute.get(id)
	if is_instance_valid(ferma):
		return _forma((ferma as Control).position, (ferma as Control).size, (ferma as Control).rotation)
	return _forma(a["pos"], a["misura"], a["rot"]) if a.get("piano", false) else PackedVector2Array()


## La carta com'è adesso, anche mentre si sposta o dentro un mucchio; se è morta, dov'era.
func _forma_adesso(colpo: Dictionary) -> PackedVector2Array:
	var id := _in_cima(int(colpo["id"]))
	var v: Variant = tavolo._viste.get(id)
	if is_instance_valid(v) and tavolo._piano.contiene(v as Control):
		return _forma((v as Control).position, (v as Control).size, (v as Control).rotation)
	v = colpo["caduta"]
	if is_instance_valid(v):
		return _forma((v as Control).position, (v as Control).size, (v as Control).rotation)
	return colpo["forma"]


func _process(delta: float) -> void:
	# Il primo fotogramma porta ancora il tempo speso prima di partire
	var passo := 0.0 if _appena_partiti else minf(delta, PASSO_MASSIMO) / maxf(0.01, Movimenti.durata(1.0))
	_appena_partiti = false
	_orologio += passo
	_avanza_slanci(passo)
	for f in _fiamme:
		f["t"] += passo
	_fiamme = _fiamme.filter(func(f: Dictionary) -> bool: return f["t"] < FIAMMA)
	for k in _colpi.keys():
		var c: Dictionary = _colpi[k]
		c["t"] += passo
		if not c["giocatore"]:
			# Il numero e il fendente restano sulla carta mentre si scaglia e torna
			var forma := _forma_adesso(c)
			c["adesso"] = forma
			if not forma.is_empty():
				c["centro"] = _mezzo(forma)
		if c["t"] >= FINE:
			_colpi.erase(k)
	_batti()
	_arrivano_turni()
	_avvia_turni()
	if _fiamme.is_empty() and _colpi.is_empty() and _slanci.is_empty() and _turni.is_empty():
		set_process(false)
	queue_redraw()


func _draw() -> void:
	for k in _colpi:
		var c: Dictionary = _colpi[k]
		if c["t"] >= 0.0 and c["t"] < LAMPO and int(c["quanto"]) < 0:
			_lampo(c, 1.0 - c["t"] / LAMPO)
	for k in _colpi:
		var c: Dictionary = _colpi[k]
		if c["t"] >= 0.0 and c["t"] < FENDENTE:
			_fendenti(c)
	for f in _fiamme:
		_fiamma(f)
	# Due creature uguali tornate nello stesso mucchio: un numero sopra l'altro non si leggerebbe
	var scritti: Array = []
	for k in _colpi:
		var centro: Vector2 = _colpi[k]["centro"]
		if _colpi[k]["t"] >= 0.0 and not scritti.any(func(p: Vector2) -> bool: return p.distance_to(centro) < 24.0):
			scritti.append(centro)
			_numero(_colpi[k])


## Una macchia di luce morbida.
func _macchia(dove: Vector2, raggio: float, colore: Color) -> void:
	if _bagliore == null:
		var g := Gradient.new()
		g.set_color(0, Stile.BIANCO)
		g.set_color(1, Color(Stile.BIANCO, 0.0))
		g.add_point(0.45, Color(Stile.BIANCO, 0.75))
		_bagliore = GradientTexture2D.new()
		_bagliore.fill = GradientTexture2D.FILL_RADIAL
		_bagliore.fill_from = Vector2(0.5, 0.5)
		_bagliore.fill_to = Vector2(1.0, 0.5)
		_bagliore.gradient = g
	draw_texture_rect(_bagliore, Rect2(dove - Vector2.ONE * raggio, Vector2.ONE * raggio * 2.0), false, colore)


## Una fiammata: la testa accesa e dietro lingue di fuoco che si sfilacciano, si stringono e salgono un poco.
func _fiamma(f: Dictionary) -> void:
	var strada := Frecce.punti(f["da"], f["a"], 40)
	var testa: float = ease(f["t"] / FIAMMA, 1.6) * (strada.size() - 1)
	var colore: Color = f["colore"]
	# Le lingue stanno alla stessa distanza su una strada corta e su una lunga: più rade si vedrebbero come palline
	var passo := 8.0 * strada.size() / maxf(80.0, (f["da"] as Vector2).distance_to(f["a"]))
	for k in range(LINGUE, -1, -1):
		var dove := testa - k * passo
		if dove < 0.0:
			continue
		var p := strada[int(dove)].lerp(strada[mini(int(dove) + 1, strada.size() - 1)], fmod(dove, 1.0))
		var coda := float(k) / LINGUE
		p += Vector2(sin(k * 2.4 + f["t"] * 45.0) * 9.0 * coda, -14.0 * coda * coda)
		_macchia(p, lerpf(30.0, 7.0, coda), Color(colore, lerpf(0.85, 0.15, coda)))
		if k < 6:
			_macchia(p, lerpf(15.0, 5.0, k / 6.0), Color(Stile.FLUSSO, 0.9 - k * 0.13))


## I segni delle creature che hanno colpito: tagli ad arco, larghi in mezzo e a punta ai lati, che si aprono in un lampo
## e sfumano, con qualche scintilla. Più creature lasciano fino a tre tagli incrociati.
func _fendenti(c: Dictionary) -> void:
	var t: float = c["t"]
	var lungo := 74.0 if c["giocatore"] else 62.0
	var forma: PackedVector2Array = c["forma"]
	if not forma.is_empty():
		lungo = clampf(absf(forma[0].x - forma[forma.size() / 2].x) * 0.85, 34.0, 74.0)
	var grosso := 1.0 + 0.7 * float(c["peso"])
	lungo *= grosso
	var aperto := clampf(t / 0.08, 0.0, 1.0)
	var alfa := 1.0 - clampf((t - 0.1) / (FENDENTE - 0.1), 0.0, 1.0)
	var k := 0
	for giro: float in c["fendenti"]:
		# Di traverso rispetto alla direzione da cui arriva il colpo
		var asse := Vector2.from_angle(giro + PI * 0.32 + k * 0.75)
		_taglio(c["centro"], asse, lungo, 13.0 * grosso, aperto, Color(Stile.BLOCCO_ETICHETTA, alfa))
		_taglio(c["centro"], asse, lungo * 0.94, 8.0 * grosso, aperto, Color(Stile.COMBATTIMENTO, alfa))
		_taglio(c["centro"], asse, lungo * 0.86, 4.0 * grosso, aperto, Color(Stile.FLUSSO, alfa))
		for n in 6:
			var via := Vector2.from_angle(giro + (n - 2.5) * 0.36)
			var lontano := lungo * (0.35 + 0.2 * ((n * 7) % 5)) * sqrt(t / FENDENTE)
			var p: Vector2 = c["centro"] + via * lontano + Vector2(0, 60.0 * t * t / FENDENTE)
			_macchia(p, 5.0 * alfa + 1.0, Color(Stile.COMBATTIMENTO_CHIARO, alfa))
		k += 1


func _taglio(centro: Vector2, asse: Vector2, lungo: float, largo: float, aperto: float, colore: Color) -> void:
	var forma := forma_taglio(centro, asse, lungo, largo, aperto)
	if not forma.is_empty():
		draw_colored_polygon(forma, colore)


## Il contorno di un taglio, o niente se è appena cominciato: chiuso è una riga sola, e Godot non sa riempirla.
static func forma_taglio(centro: Vector2, asse: Vector2, lungo: float, largo: float, aperto: float) -> PackedVector2Array:
	if aperto < 0.01:
		return PackedVector2Array()
	var lato := asse.orthogonal()
	var sopra := PackedVector2Array()
	var sotto := PackedVector2Array()
	var passi := 12
	for i in passi + 1:
		var u := float(i) / passi * aperto
		var mezzo := centro + asse * lungo * (u * 2.0 - 1.0) + lato * lungo * 0.22 * (1.0 - pow(u * 2.0 - 1.0, 2.0))
		# (mai larghezza zero: Godot non sa riempire un poligono che si tocca)
		var spesso := maxf(0.2, largo * sin(PI * float(i) / passi) * (0.5 + 0.5 * aperto))
		sopra.append(mezzo + lato * spesso)
		sotto.append(mezzo - lato * spesso * 0.35)
	sotto.reverse()
	sopra.append_array(sotto)
	return sopra


## «forza»: da 1 (appena colpito) a 0.
func _lampo(c: Dictionary, forza: float) -> void:
	if c["giocatore"]:
		# Un anello rosso che si allarga dal ritratto
		var raggio: float = tavolo.ritratti._diametri.get(c["id"], RitrattiTavolo.ANELLO_3D) / 2.0
		draw_circle(c["centro"], raggio, Color(Stile.ROSSO, 0.55 * forza))
		draw_arc(c["centro"], raggio + (34.0 + 40.0 * float(c["peso"])) * (1.0 - forza), 0.0, TAU, 40, Color(Stile.BLOCCO, forza), 3.0 + 7.0 * forza, true)
		return
	var forma: PackedVector2Array = c["adesso"]
	if forma.size() < 4:
		return
	draw_colored_polygon(forma.slice(0, forma.size() - 1), Color(Stile.ROSSO, 0.55 * forza))
	draw_polyline(forma, Color(Stile.ROSSO, forza), 2.0 + 4.0 * forza, true)


func _numero(c: Dictionary) -> void:
	var t: float = c["t"]
	var perde := int(c["quanto"]) < 0
	var alfa := 1.0 - clampf((t - FERMO) / (FINE - FERMO), 0.0, 1.0)
	var scala := lerpf(1.7 + 1.1 * float(c["peso"]), 1.0, ease(clampf(t / SCOPPIO, 0.0, 1.0), 0.5))
	var r := riquadro_numero(c)
	var testo := _testo(int(c["quanto"]))
	var taglia := _taglia(c)
	draw_set_transform(r.get_center(), 0.0, Vector2.ONE * scala)
	var base := Vector2(-r.size.x / 2.0, -r.size.y / 2.0 + Stile.TITOLO_NERO.get_ascent(taglia))
	draw_string_outline(Stile.TITOLO_NERO, base, testo, HORIZONTAL_ALIGNMENT_LEFT, -1, taglia, 18, Color(Stile.TAVOLO_INCHIOSTRO, alfa))
	if perde:
		draw_string_outline(Stile.TITOLO_NERO, base, testo, HORIZONTAL_ALIGNMENT_LEFT, -1, taglia, 9, Color(Stile.ROSSO, alfa))
	draw_string(Stile.TITOLO_NERO, base, testo, HORIZONTAL_ALIGNMENT_LEFT, -1, taglia, Color(Stile.BIANCO if perde else Stile.VERDE_TESTO, alfa))
	draw_set_transform(Vector2.ZERO)


static func _testo(quanto: int) -> String:
	return ("%+d" % quanto).replace("-", "−")


## Il numero di una creatura sta dentro la larghezza della sua carta: a quattro giocatori quelle lontane sono piccole e i
## numeri di due vicine si coprivano.
static func _taglia(c: Dictionary) -> int:
	if c["giocatore"]:
		return Stile.COLPO_GIOCATORE
	var forma: PackedVector2Array = c["forma"]
	if forma.is_empty():
		return Stile.COLPO_CARTA
	var largo := absf(forma[0].x - forma[forma.size() / 2].x)
	var intero := Stile.TITOLO_NERO.get_string_size(_testo(int(c["quanto"])), HORIZONTAL_ALIGNMENT_LEFT, -1, Stile.COLPO_CARTA).x
	return clampi(int(Stile.COLPO_CARTA * largo * 0.85 / intero), Stile.TESTO_L, Stile.COLPO_CARTA)


## Dove si legge il numero: al centro della carta o del ritratto, sempre tutto dentro lo schermo. (Prima volava sopra il
## ritratto: quello dell'avversario di fronte sta sul bordo alto e il numero usciva subito dallo schermo.)
func riquadro_numero(c: Dictionary) -> Rect2:
	var taglia := _taglia(c)
	var misura := Vector2(Stile.TITOLO_NERO.get_string_size(_testo(int(c["quanto"])), HORIZONTAL_ALIGNMENT_LEFT, -1, taglia).x,
			Stile.TITOLO_NERO.get_height(taglia))
	var angolo: Vector2 = c["centro"] - misura / 2.0
	# (le lettere non riempiono l'altezza della riga: in alto può sporgere il suo spazio vuoto)
	return Rect2(angolo.clamp(Vector2(10, -misura.y * 0.12), Vector2(Schermo.largo, Schermo.BASE.y) - misura - Vector2(10, 4)), misura)
