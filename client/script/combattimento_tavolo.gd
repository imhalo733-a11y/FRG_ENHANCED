## Il combattimento: frecce, fila degli attaccanti, riassunto con i danni in arrivo, e i clic con cui scegli chi attacca
## e chi blocca. Le regole restano a Forge: qui si preparano solo i comandi da mandargli.
class_name CombattimentoTavolo
extends RefCounted

var tavolo: Tavolo

var _attaccanti_finti: Array = []  # solo per la foto della fila degli attaccanti (revisione grafica)
var _fila_attaccanti_disegnate := 0  # prova: quante volte si è vista la fila degli attaccanti mentre blocchi
var _frecce_inizio: Dictionary = {}
var _frecce_disegnate: Dictionary = {}
var _ultima_freccia_ms := 0
var _ultimi_attaccanti: Array = []  # le creature dell'ultimo attacco dichiarato: un clic su un altro avversario le sposta
## Blocco in due clic (tua creatura, poi attaccante): la creatura scelta, -1 se nessuna
# Prova del 10/12/2026 («come Arena»): prima le creature, poi chi attaccare o chi bloccare; un clic su una
# creatura che attacca o blocca la toglie, un altro clic la rimette contro lo stesso bersaglio.
var _bloccanti_scelti: Array = []  # tue creature cliccate che aspettano l'attaccante da bloccare
# Prova sulla 0.7.0-alpha.20: con l'attacco di un'IA appena dichiarato il clic su una tua creatura andava perso
# (i bloccanti si scelgono nel passo dopo). Ora la creatura resta segnata come «pronta a bloccare» e nel passo
# dei blocchi diventa una scelta vera, che si vede e si può ancora togliere prima di confermare.
var _bloccanti_preparati: Array = []
var _attaccanti_scelti: Array = []  # a più giocatori: tue creature cliccate che aspettano chi attaccare
var _bersaglio_di: Dictionary = {}  # creatura tolta dall'attacco → chi attaccava ({"rif", "id"}), in questa dichiarazione
## Fase 5, bersagli: freccia tratteggiata dalla magia alla scelta valida sotto il mouse
var _mira: Frecce
var _mira_chiave := ""
static var FILA_ATTACCANTI_3D: Rect2:
	get:
		return Rect2(Schermo.lato() + 530.0, 270, 380, 224)


func _init(t: Tavolo) -> void:
	tavolo = t


## Le scelte di attacco a più giocatori valgono per tutta la sottofase dei tuoi attacchi (prova a 4 del 13/12/2026).
func _tieni_scelte_di_attacco(io: int) -> void:
	if not _fase_dei_miei_attacchi():
		_attaccanti_scelti.clear()
		_bersaglio_di.clear()
		_ultimi_attaccanti.clear()
	else:
		var in_campo := tavolo.stato.zona(io, "Battlefield")
		_ultimi_attaccanti = _ultimi_attaccanti.filter(func(c): return c in in_campo)
		_attaccanti_scelti = _attaccanti_scelti.filter(func(c): return c in in_campo \
				and tavolo.stato.carta(c).get("Attacking") != true)


## Prova a 4 del 13/12/2026: quando IA 3 attaccava con una dozzina di creature, nel suo riquadro erano così
## ammassate che per bloccarle non si riusciva a cliccarle. Scelto dal responsabile: mentre dichiari i blocchi
## (pila vuota, almeno due attaccanti contro di te) al posto della pila c'è un pannello «Attaccanti»
## con ogni attaccante in piccolo, separato dagli altri: un clic vale come il clic sulla carta del tavolo,
## il mouse sopra apre l'ingrandimento. Chi ha già un bloccante ha il contorno rosso.
func _rettangolo_fila_attaccanti() -> Rect2:
	return FILA_ATTACCANTI_3D


func _mostra_fila_attaccanti() -> bool:
	if not _attaccanti_finti.is_empty():
		return tavolo._a_piu
	return tavolo._a_piu and not tavolo.stato.miei.is_empty() and _in_dichiarazione_blocchi() and _attaccanti().size() > 1 \
			and tavolo.stato.pila().is_empty() and tavolo.stato.richiesta.is_empty()


func _fila_attaccanti() -> void:
	var attaccanti := _attaccanti() if _attaccanti_finti.is_empty() else _attaccanti_finti
	var fila := _rettangolo_fila_attaccanti()
	tavolo._livello.add_child(Piano3D.pannello_scuro(fila, Stile.OTTONE_SCURO, 0.95))
	var titolo := tavolo._scrivi("Attaccanti contro di te: %d" % attaccanti.size(), fila.position + Vector2(10, -10),
			Stile.TESTO_XS, Stile.OTTONE_CHIARO)
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Stile.TAVOLO_PANNELLO
	fondo.content_margin_left = 5
	fondo.content_margin_right = 5
	titolo.add_theme_stylebox_override("normal", fondo)
	tavolo._fisso(titolo)
	var bloccati := {}
	for gruppo in _combattimento():
		if not _bloccanti_di(gruppo).is_empty():
			for a in Tavolo._ids(gruppo.get("attaccanti")):
				bloccati[a] = true
	if not _attaccanti_finti.is_empty():
		bloccati = {_attaccanti_finti[0]: true}
	var posti := posti_fila_attaccanti(attaccanti.size(), fila.grow_individual(-12, -16, -12, -10))
	for i in attaccanti.size():
		var a: int = attaccanti[i]
		var s := tavolo.stato.stato_carta(a)
		var posto: Rect2 = posti[i]
		var vista := CartaVista.dorso(posto.size) if s.is_empty() else tavolo.finestre._faccia(s, posto.size)
		vista.position = posto.position
		if not s.is_empty():
			vista.mouse_filter = Control.MOUSE_FILTER_STOP
			vista.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			vista.gui_input.connect(tavolo._su_clic.bind(tavolo._clic_carta.bind(a)))
			tavolo.zoom._zoom_su(vista, a)
			tavolo.campo._segnalini(vista, a, posto.size)
			tavolo.campo._danno_su_carta(vista, a, posto.size)
		# Come sul tavolo: rosso chi è già bloccata, arancio chi attacca
		tavolo.campo._segno_3d(vista, "scontro" if bloccati.has(a) else "attacca", posto.size)
		tavolo._livello.add_child(vista)
	_fila_attaccanti_disegnate += 1


## Posti delle carte nella fila «Attaccanti», a righe da sinistra: carte piccole (fino a 12), se non stanno
## più piccole (fino a 24), e solo oltre si sovrappongono un poco (ne resta sempre visibile una parte larga).
static func posti_fila_attaccanti(quanti: int, area: Rect2) -> Array:
	var r: Array = []
	if quanti <= 0:
		return r
	var stacco := 4.0  # spazio minimo fra due carte della stessa riga
	var fra_righe := 8.0
	for misura: Vector2 in [CartaVista.PICCOLA, Tavolo.MINI]:
		var colonne := maxi(1, int(floor((area.size.x + stacco) / (misura.x + stacco))))
		var righe_che_stanno := maxi(1, int(floor((area.size.y + fra_righe) / (misura.y + fra_righe))))
		var righe := int(ceil(float(quanti) / colonne))
		if righe > righe_che_stanno and misura != Tavolo.MINI:
			continue
		righe = mini(righe, righe_che_stanno)
		var per_riga := int(ceil(float(quanti) / righe))
		var passo: float = misura.x + 8.0
		if per_riga > 1 and per_riga * passo - 8.0 > area.size.x:
			passo = (area.size.x - misura.x) / (per_riga - 1)
		for i in quanti:
			var riga := floori(float(i) / per_riga)
			var colonna := i % per_riga
			r.append(Rect2(area.position + Vector2(colonna * passo, riga * (misura.y + fra_righe)), misura))
		return r
	return r


## «−N» rosso sopra il ritratto: il danno da combattimento in arrivo a quel giocatore.
## È nei colori del combattimento: fondo scuro, bordo e scritta arancio come le frecce.
func _segno_danno_in_arrivo(id: int, dove: Vector2) -> void:
	var in_arrivo := _danno_in_arrivo(id)
	if in_arrivo > 0:
		# Seconda prova del 10/12/2026: l'anteprima non deve sembrare un danno già subito (pillola rossa piena)
		var segno := Panel.new()
		var ss := StyleBoxFlat.new()
		ss.bg_color = Stile.TAVOLO_PANNELLO
		ss.border_color = Stile.COMBATTIMENTO
		ss.set_border_width_all(2)
		ss.set_corner_radius_all(Stile.RAGGIO)
		ss.shadow_color = Color(Stile.OMBRA, 0.55)
		ss.shadow_offset = Vector2(1, 2)
		ss.shadow_size = 1
		segno.add_theme_stylebox_override("panel", ss)
		segno.size = Vector2(58, 24)
		segno.position = dove
		segno.mouse_filter = Control.MOUSE_FILTER_IGNORE
		segno.tooltip_text = "Danno in arrivo se nessuno blocca"
		var t := tavolo._testo("→ −%d" % in_arrivo, Stile.TESTO_M, Stile.COMBATTIMENTO_CHIARO)
		t.add_theme_font_override("font", Stile.CARATTERE_FORTE)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		segno.add_child(t)
		t.size = segno.size
		tavolo._livello.add_child(segno)


func _combattimento() -> Array:
	var c: Variant = tavolo.stato.partita().get("CombatView")
	return c if c is Array else []


func _bloccanti_di(gruppo: Dictionary) -> Array:
	var b := Tavolo._ids(gruppo.get("bloccanti"))
	return b if not b.is_empty() else Tavolo._ids(gruppo.get("bloccantiPrevisti"))


## Ogni bloccante si mette davanti all'attaccante che blocca; più bloccanti si aprono a ventaglio.
## La rotazione avviene attorno al centro, quindi due carte con lo stesso «dove» hanno lo stesso centro.
## Con «solo_di» (tavolo a più giocatori) si spostano solo i bloccanti di quel giocatore: quelli degli
## avversari restano nel loro riquadro e la freccia del blocco dice chi bloccano.
func _bloccanti_davanti(posti: Array, solo_di := -1) -> void:
	var indice := {}
	for i in posti.size():
		indice[int(posti[i][0])] = i
	for gruppo in _combattimento():
		var attaccanti := Tavolo._ids(gruppo.get("attaccanti"))
		if attaccanti.is_empty() or not indice.has(attaccanti[0]):
			continue
		var a: Array = posti[indice[attaccanti[0]]]
		var bloccanti := _bloccanti_di(gruppo)
		for k in bloccanti.size():
			if solo_di >= 0 and TestiTavolo._numero(tavolo.stato.carta(bloccanti[k]).get("Controller"), -1) != solo_di:
				continue
			if indice.has(bloccanti[k]):
				var p: Array = posti[indice[bloccanti[k]]]
				p[1] = Vector2(a[1].x + (k - (bloccanti.size() - 1) / 2.0) * 44.0, p[1].y)


## Danno che arriverà al giocatore dagli attaccanti non bloccati, mentre si dichiarano attacchi e blocchi.
func _danno_in_arrivo(id: int) -> int:
	var fase := TestiTavolo._parola(tavolo.stato.partita().get("Phase"))
	if fase not in ["COMBAT_DECLARE_ATTACKERS", "COMBAT_DECLARE_BLOCKERS"]:
		return 0
	var totale := 0
	for gruppo in _combattimento():
		var d: Variant = gruppo.get("difensore")
		if not (d is Dictionary) or String(d.get("rif", "")) != "giocatore" or int(d.get("id", -1)) != id:
			continue
		if not _bloccanti_di(gruppo).is_empty():
			continue
		for a in Tavolo._ids(gruppo.get("attaccanti")):
			totale += max(0, TestiTavolo._numero(tavolo.stato.stato_carta(a).get("Power")))
	return totale


## Frecce del combattimento in corso, sopra le carte. Una freccia nuova si disegna in 0,2 s,
## dopo la precedente: nel turno dell'IA compaiono una alla volta.
func _frecce() -> void:
	var gruppi := _combattimento()
	if gruppi.is_empty():
		_frecce_inizio.clear()
		return
	var f := Frecce.new()
	_frecce_disegnate.clear()
	# Tavolo 3D: le frecce d'attacco arrivano sul bordo del riquadro di chi è attaccato, ognuna nel suo punto
	var arrivi := _arrivi_attacco_3d(gruppi)
	for gruppo in gruppi:
		var bloccanti := _bloccanti_di(gruppo)
		var d: Variant = gruppo.get("difensore")
		var bersaglio := Vector2.INF
		if d is Dictionary:
			var did := int(d.get("id", -1))
			if String(d.get("rif", "")) == "giocatore" and tavolo.ritratti._centri_giocatore.has(did):
				bersaglio = tavolo.ritratti._centri_giocatore[did]
			elif String(d.get("rif", "")) == "carta" and tavolo._dove.has(did):
				bersaglio = tavolo.voli._centro_carta(did)
		for a in Tavolo._ids(gruppo.get("attaccanti")):
			if not tavolo._dove.has(a):
				continue
			var ca := tavolo.voli._centro_carta(a)
			# Attacco bloccato: resta solo la freccia azzurra del blocco, il danno non arriva al giocatore.
			# Niente scritte sulle frecce: colore e direzione bastano, il danno in arrivo è sulla vita.
			if bersaglio != Vector2.INF and bloccanti.is_empty():
				if arrivi.has(a):
					_aggiungi_freccia(f, "a%d" % a, ca, arrivi[a], "attacco", 0.0)
				else:
					_aggiungi_freccia(f, "a%d" % a, ca, bersaglio, "attacco", 60.0)
			for b in bloccanti:
				if tavolo._dove.has(b):
					# Lo scontro: la freccia dell'attaccante e quella del bloccante si incontrano sullo scudo
					_aggiungi_freccia(f, "b%d>%d" % [b, a], ca, tavolo.voli._centro_carta(b), "scontro", 40.0)
	_dimentica_frecce_tolte()
	tavolo._livello.add_child(f)
	# Tavolo 3D: le frecce stanno sul tavolo, sotto quello che sta dritto sopra (pila, ritratti, pannelli), che
	# altrimenti tagliavano. Non quando c'è la fila degli attaccanti: le frecce arrivano alle sue carte.
	if not _mostra_fila_attaccanti():
		tavolo._livello.move_child(f, 0)


## Il riassunto del combattimento per il riquadro della richiesta, come nel mockup: [titolo, riga]. «Attacchi IA 2
## con 3 creature» / «5 danni se non blocca nessuno»; dopo i blocchi «IA 2 blocca 1 creatura» / «Ne passano 2: 4
## danni»; quando attaccano te «IA 1 ti attacca con 2 creature» / «6 danni se non blocchi». Vuoto se non c'è.
func _riassunto_combattimento_3d() -> Array:
	var io := tavolo.stato.io()
	var miei: Array = []
	var contro_me: Array = []
	for gruppo in _combattimento():
		var att := Tavolo._ids(gruppo.get("attaccanti"))
		if att.is_empty():
			continue
		var d: Variant = gruppo.get("difensore")
		if TestiTavolo._numero(tavolo.stato.carta(att[0]).get("Controller"), -1) == io:
			miei.append(gruppo)
		elif d is Dictionary and String(d.get("rif", "")) == "giocatore" and int(d.get("id", -1)) == io:
			contro_me.append(gruppo)
	var gruppi := miei if not miei.is_empty() else contro_me
	if gruppi.is_empty():
		return []
	var quante := 0
	var bloccate := 0
	var danni := 0
	var chi := {}  # i difensori (miei attacchi) o gli attaccanti (contro di me), per nome
	for gruppo in gruppi:
		var att := Tavolo._ids(gruppo.get("attaccanti"))
		var bloccato := not _bloccanti_di(gruppo).is_empty()
		var d: Variant = gruppo.get("difensore")
		if not miei.is_empty():
			if d is Dictionary:
				var did := int(d.get("id", -1))
				chi[TestiTavolo._parola(tavolo.stato.giocatore(did).get("Name"), "?") if String(d.get("rif", "")) == "giocatore"
						else TestiTavolo._parola(tavolo.stato.stato_carta(did).get("Name"), "?")] = true
		else:
			chi[TestiTavolo._parola(tavolo.stato.giocatore(TestiTavolo._numero(tavolo.stato.carta(att[0]).get("Controller"), -1)).get("Name"), "?")] = true
		for a in att:
			quante += 1
			if bloccato:
				bloccate += 1
			else:
				danni += maxi(0, TestiTavolo._numero(tavolo.stato.stato_carta(a).get("Power")))
	var creature := func(n: int) -> String: return "%d creatura" % n if n == 1 else "%d creature" % n
	var nomi := ", ".join(chi.keys())
	if not miei.is_empty():
		if bloccate > 0:
			return ["%s blocca %s" % [nomi, creature.call(bloccate)] if chi.size() == 1 else "Bloccate %s" % creature.call(bloccate),
					"%s: %s." % ["Ne passa 1" if quante - bloccate == 1 else "Ne passano %d" % (quante - bloccate), TestiTavolo.testo_danno(danni)] if quante > bloccate else "Nessuna passa."]
		return ["Attacchi %s con %s" % [nomi, creature.call(quante)] if chi.size() == 1 else "Attacchi con %s" % creature.call(quante),
				"%s se non blocca nessuno." % TestiTavolo.testo_danno(danni)]
	if bloccate > 0:
		return ["Blocchi %s" % creature.call(bloccate),
				"Ti arriva 1 danno." if danni == 1 else "Ti arrivano %d danni." % danni if quante > bloccate else "Le hai bloccate tutte."]
	return ["%s ti attacca con %s" % [nomi, creature.call(quante)] if chi.size() == 1 else "Ti attaccano %s" % creature.call(quante),
			"%s se non blocchi." % TestiTavolo.testo_danno(danni)]


## L'attaccante è bloccato da qualcuno?
func _bloccata(id: int) -> bool:
	for gruppo in _combattimento():
		if id in Tavolo._ids(gruppo.get("attaccanti")) and not _bloccanti_di(gruppo).is_empty():
			return true
	return false


## Il giocatore è attaccato da qualcuno nel combattimento di adesso?
func _attaccato(id: int) -> bool:
	for gruppo in _combattimento():
		var d: Variant = gruppo.get("difensore")
		if d is Dictionary and String(d.get("rif", "")) == "giocatore" and int(d.get("id", -1)) == id \
				and not Tavolo._ids(gruppo.get("attaccanti")).is_empty():
			return true
	return false


## Tavolo 3D: dove arriva la freccia di ogni attaccante non bloccato che va contro un giocatore (punti dello
## schermo). Come nel mockup sul bordo del riquadro di chi è attaccato, dal lato verso il centro del tavolo, in punti
## distribuiti lungo il bordo; ogni attaccante prende il punto che non fa incrociare la sua freccia con le altre.
func _arrivi_attacco_3d(gruppi: Array) -> Dictionary:
	var per_difensore := {}  # giocatore → attaccanti
	for gruppo in gruppi:
		var d: Variant = gruppo.get("difensore")
		if not (d is Dictionary and String(d.get("rif", "")) == "giocatore") or not _bloccanti_di(gruppo).is_empty():
			continue
		var did := int(d.get("id", -1))
		if not tavolo._riquadri_3d.has(did):
			continue
		for a in Tavolo._ids(gruppo.get("attaccanti")):
			if tavolo._dove.has(a):
				if not per_difensore.has(did):
					per_difensore[did] = []
				per_difensore[did].append(a)
	var arrivi := {}
	for did in per_difensore:
		var attaccanti: Array = per_difensore[did]
		if tavolo._riquadri_3d.size() == 2:
			# Uno di fronte all'altro: chi blocca sta davanti al suo attaccante, quindi chi passa va dritto davanti a
			# sé e non attraversa lo scudo di uno scontro vicino
			var r: Rect2 = tavolo._riquadri_3d[did][0]
			for a in attaccanti:
				var x := clampf(Piano3D.sul_piano(tavolo.voli._centro_carta(int(a))).x, r.position.x + 40.0, r.end.x - 40.0)
				arrivi[a] = Piano3D.sullo_schermo(Vector2(x, r.position.y if String(tavolo._riquadri_3d[did][1]) == "giu" else r.end.y))
			continue
		var punti := punti_sul_bordo_3d(tavolo._riquadri_3d[did][0], String(tavolo._riquadri_3d[did][1]), attaccanti.size())
		var partenze: Array = attaccanti.map(func(a): return tavolo.voli._centro_carta(int(a)))
		var scelta := senza_incroci(partenze, punti)
		for i in attaccanti.size():
			arrivi[attaccanti[i]] = punti[scelta[i]]
	return arrivi


## «quanti» punti dello schermo lungo il lato del riquadro «r» (punti del piano) che guarda il centro del tavolo.
static func punti_sul_bordo_3d(r: Rect2, lato: String, quanti: int) -> Array:
	var punti: Array = []
	for i in quanti:
		var t := (i + 1.0) / (quanti + 1.0)
		var p: Vector2
		match lato:
			"sx":
				p = Vector2(r.end.x, lerpf(r.position.y + 170.0, r.end.y - 40.0, t))
			"dx":
				p = Vector2(r.position.x, lerpf(r.position.y + 170.0, r.end.y - 40.0, t))
			"giu":
				p = Vector2(lerpf(r.position.x + 60.0, r.end.x - 60.0, t), r.position.y)
			_:
				p = Vector2(lerpf(r.position.x + 60.0, r.end.x - 60.0, t), r.end.y)
		punti.append(Piano3D.sullo_schermo(p))
	return punti


## Chi va dove senza incroci: a ogni partenza un arrivo diverso, scambiando due arrivi finché lo scambio accorcia
## la somma delle distanze. Due segmenti che si incrociano si possono sempre scambiare accorciando la somma: alla
## fine nessuno si incrocia. Dice, per ogni partenza, l'indice del suo arrivo.
static func senza_incroci(partenze: Array, arrivi: Array) -> Array:
	var scelta: Array = range(partenze.size())
	var cambiato := true
	var giri := 0
	while cambiato and giri < 50:
		cambiato = false
		giri += 1
		for i in partenze.size():
			for j in range(i + 1, partenze.size()):
				var ora: float = (partenze[i] as Vector2).distance_to(arrivi[scelta[i]]) \
						+ (partenze[j] as Vector2).distance_to(arrivi[scelta[j]])
				var scambiati: float = (partenze[i] as Vector2).distance_to(arrivi[scelta[j]]) \
						+ (partenze[j] as Vector2).distance_to(arrivi[scelta[i]])
				if scambiati < ora - 0.5:
					var k: int = scelta[i]
					scelta[i] = scelta[j]
					scelta[j] = k
					cambiato = true
	return scelta


## Tavolo 3D a più giocatori: le frecce non si incrociano (regola del responsabile, 19/12/2026). In ogni riquadro le
## creature che combattono si scambiano i posti fra loro (le altre restano ferme) finché nessuno scambio accorcia la
## somma delle distanze dai loro bersagli: chi attacca senza blocco verso il riquadro di chi è attaccato, chi è
## bloccato verso chi lo blocca, chi blocca verso il suo attaccante. «posti»: [carta, punto del piano, misura].
func _ordina_combattimento_3d(posti: Array) -> void:
	var gruppi := _combattimento()
	if gruppi.is_empty():
		return
	var indice := {}
	for i in posti.size():
		indice[int(posti[i][0])] = i
	var centro := func(c: int) -> Vector2:
		return Vector2(posti[indice[c]][1]) + Vector2(posti[indice[c]][2]) / 2.0
	# Due passate: i bersagli di una creatura dipendono dai posti delle altre
	for _passata in 2:
		var bersagli := {}
		for gruppo in gruppi:
			var bloccanti: Array = _bloccanti_di(gruppo).filter(func(b): return indice.has(int(b)))
			var d: Variant = gruppo.get("difensore")
			var verso := Vector2.INF
			if d is Dictionary:
				var did := int(d.get("id", -1))
				if String(d.get("rif", "")) == "giocatore" and tavolo._riquadri_3d.has(did):
					verso = (tavolo._riquadri_3d[did][0] as Rect2).get_center()
				elif String(d.get("rif", "")) == "carta" and indice.has(did):
					verso = centro.call(did)
			for a in Tavolo._ids(gruppo.get("attaccanti")):
				if not indice.has(a):
					continue
				if not bloccanti.is_empty():
					var somma := Vector2.ZERO
					for b in bloccanti:
						somma += centro.call(int(b))
						bersagli[int(b)] = centro.call(a)
					bersagli[a] = somma / bloccanti.size()
				elif verso != Vector2.INF:
					bersagli[a] = verso
		# Si scambiano solo carte dello stesso giocatore e della stessa misura (la stessa fila o colonna)
		var insieme := {}
		for c in bersagli:
			var chiave := "%d|%s" % [TestiTavolo._numero(tavolo.stato.carta(c).get("Controller"), -1), str(posti[indice[c]][2])]
			if not insieme.has(chiave):
				insieme[chiave] = []
			insieme[chiave].append(c)
		for chiave in insieme:
			var carte: Array = insieme[chiave]
			if carte.size() < 2:
				continue
			var posti_liberi: Array = carte.map(func(c): return centro.call(int(c)))
			var scelta := senza_incroci(carte.map(func(c): return bersagli[c]), posti_liberi)
			var vecchi: Array = carte.map(func(c): return Vector2(posti[indice[c]][1]))
			for i in carte.size():
				posti[indice[carte[i]]][1] = vecchi[scelta[i]]


## Tavolo 3D: sotto ogni creatura che attacca un'etichetta come nel mockup: «attacca» mentre si dichiara, poi
## «passa» (arancio) o «bloccata» (rossa). Sta sul bordo basso della carta, anche girata, e non copre altre carte.
func _etichette_combattimento_3d(posti: Array) -> void:
	var fase := String(tavolo.stato.partita().get("Phase", "")) if tavolo.stato.partita().get("Phase") != null else ""
	var dopo_i_blocchi := fase in ["COMBAT_FIRST_STRIKE_DAMAGE", "COMBAT_DAMAGE", "COMBAT_END"]
	var bloccate := {}
	for gruppo in _combattimento():
		if not _bloccanti_di(gruppo).is_empty():
			for a in Tavolo._ids(gruppo.get("attaccanti")):
				bloccate[a] = true
	# Dove sta davvero ogni carta (una tappata è sdraiata dentro il suo posto)
	var viste := {}
	for p in posti:
		var m: Vector2 = p[2]
		var visto := Vector2(m.y, m.x) if tavolo.campo._tappata(int(p[0])) else m
		viste[int(p[0])] = Rect2(Vector2(p[1]) + (m - visto) / 2.0, visto)
	for p in posti:
		var c := int(p[0])
		if tavolo.stato.carta(c).get("Attacking") != true:
			continue
		var testo := "bloccata" if bloccate.has(c) else ("passa" if dopo_i_blocchi else "attacca")
		var l := CartaVista.cartellino(testo, Stile.TESTO_XS, Stile.BLOCCO_ETICHETTA if bloccate.has(c) else Stile.COMBATTIMENTO,
				Stile.TAVOLO_TESTO_FORTE if bloccate.has(c) else Stile.TAVOLO_INCHIOSTRO, Stile.RAGGIO, Vector2(7, 1))
		# Come nel mockup, sotto la carta: mai sopra la sua forza e costituzione o il suo nome. Se lì sotto c'è
		# un'altra carta (creature impilate a colonna) l'etichetta non si mette: la freccia dice già tutto.
		var carta: Rect2 = viste[c]
		var qui := Rect2(Vector2(carta.get_center().x - l.size.x / 2.0, carta.end.y + 3.0), l.size)
		var copre := false
		for altra in viste:
			if altra != c and viste[altra].intersects(qui):
				copre = true
				break
		if copre:
			continue
		l.position = qui.position
		l.name = "etichetta_combattimento"
		tavolo._livello.add_child(l)


## Freccia tratteggiata dalla magia che chiede la scelta alla scelta valida sotto il mouse.
## Non ridisegna il tavolo: la freccia sta sul livello degli effetti e cambia solo se cambia il bersaglio.
func _aggiorna_mira() -> void:
	var m := {}
	if tavolo.stato.scelta_sul_tavolo():
		m = _mira_su(tavolo._livello.get_local_mouse_position())
	var chiave := "" if m.is_empty() else "%s>%s" % [str(m["da"]), str(m["a"])]
	if chiave == _mira_chiave:
		return
	_mira_chiave = chiave
	_mira.frecce.clear()
	if not m.is_empty():
		var dir: Vector2 = (m["a"] - m["da"]).normalized()
		_mira.frecce.append({"da": m["da"], "a": m["a"] - dir * 30.0, "tipo": "bersaglio", "inizio": 0, "durata": 1})
	_mira.queue_redraw()


## La scelta valida sotto il punto, con dove parte e dove arriva la freccia; vuoto se non c'è.
func _mira_su(punto: Vector2) -> Dictionary:
	var sorgente := TestiTavolo._numero(tavolo.stato.prompt.get("carta"), -1)
	var a := Vector2.INF
	for x in tavolo.stato.selezione.get("carte", []):
		var c := int(x)
		if c != sorgente and tavolo.voli._disegnata(c) and tavolo.voli._rettangolo(c).has_point(punto):
			a = tavolo.voli._centro_carta(c)
	for x in tavolo.stato.selezione.get("bersagli", []):
		if x is Dictionary and String(x.get("rif", "")) == "giocatore" and tavolo.ritratti._centri_giocatore.has(int(x.get("id", -1))):
			var centro: Vector2 = tavolo.ritratti._centri_giocatore[int(x.get("id", -1))]
			if Rect2(centro - Vector2(40, 63), Vector2(80, 104)).has_point(punto):
				a = centro
	if a == Vector2.INF:
		return {}
	# Parte dalla riga della pila della magia (bordo sinistro), o dalla carta che ha l'abilità
	var da := tavolo.pila._rettangolo_pila().get_center()
	if tavolo._righe_pila_dove.has(sorgente):
		var oggetto: Rect2 = tavolo._righe_pila_dove[sorgente]
		da = oggetto.position + Vector2(0, oggetto.size.y / 2.0)
	elif tavolo._dove.has(sorgente):
		da = tavolo.voli._centro_carta(sorgente)
	return {"da": da, "a": a}


## Una freccia tolta (attaccante deselezionato) si dimentica: se la rimetti, riparte e risuona.
func _dimentica_frecce_tolte() -> void:
	for chiave in _frecce_inizio.keys():
		if not _frecce_disegnate.has(chiave):
			_frecce_inizio.erase(chiave)


func _aggiungi_freccia(f: Frecce, chiave: String, da: Vector2, a: Vector2, tipo: String, margine: float) -> void:
	var durata := int(Movimenti.durata(0.2) * 1000)
	var inizio: int
	_frecce_disegnate[chiave] = true
	if _frecce_inizio.has(chiave):
		inizio = int(_frecce_inizio[chiave])
	else:
		inizio = max(Time.get_ticks_msec(), _ultima_freccia_ms + durata)
		_ultima_freccia_ms = inizio
		_frecce_inizio[chiave] = inizio
		tavolo.voli._conta("freccia")
		if tipo == "attacco":
			tavolo._suoni.suona("attacco")
		# Un ridisegno a freccia finita, per la foto della revisione grafica
		tavolo.voli._ridisegna_tra(inizio - Time.get_ticks_msec() + durata + 300)
	if Time.get_ticks_msec() > inizio + durata + 200 and tavolo.stato.richiesta.is_empty():  # mai con una finestra davanti
		tavolo.prova._foto_una("frecce-combattimento.png")
		if tipo in ["blocco", "scontro"]:
			tavolo.prova._foto_una("frecce-blocco.png")  # il primo blocco, per vedere lo scontro con lo scudo
	var dir := (a - da).normalized()
	f.frecce.append({"da": da + dir * 40.0, "a": a - dir * margine, "tipo": tipo,
		"inizio": inizio, "durata": durata})


## Le creature «quali» attaccano «d» (un giocatore o un planeswalker): Forge vuole prima il difensore come
## bersaglio corrente, poi il clic su ogni creatura.
func _attacca(quali: Array, d: Dictionary) -> void:
	if quali.is_empty():
		return
	tavolo._comando({"azione": "giocatore" if String(d.get("rif", "")) == "giocatore" else "carta", "id": int(d.get("id", -1))})
	for c in quali:
		tavolo._comando({"azione": "carta", "id": int(c)})
		_bersaglio_di.erase(c)
	_ultimi_attaccanti = quali.duplicate()


## Seconda prova del 10/12/2026: dopo aver scelto un avversario, un clic su un altro avversario (o su un suo
## planeswalker) sposta lì le creature appena mandate all'attacco, senza ricliccarle. Vero se le ha spostate.
## Prova a 4 del 13/12/2026: senza un ultimo gruppo (dopo «Alpha Strike») si spostano tutte le tue creature che
## attaccano, se attaccano tutte lo stesso avversario; se sono divise fra più avversari il clic non sposta niente.
func _sposta_ultimi(d: Dictionary) -> bool:
	if not _attaccanti_scelti.is_empty() or not _difensori_possibili().has(d):
		return false
	var da_spostare: Array = _ultimi_attaccanti.filter(func(c): return tavolo.stato.carta(c).get("Attacking") == true \
			and _difensore_di(int(c)) != d)
	if da_spostare.is_empty():
		da_spostare = _attacco_unico_da_spostare(d)
	if da_spostare.is_empty():
		return false
	for c in da_spostare:
		for comando in _comandi_ritiro(int(c)):
			tavolo._comando(comando)
	_attacca(da_spostare, d)
	tavolo._da_ridisegnare = true
	return true


## Le tue creature che attaccano, se attaccano tutte lo stesso difensore e non «d»; altrimenti nessuna.
func _attacco_unico_da_spostare(d: Dictionary) -> Array:
	var tutte: Array = []
	var di_chi: Dictionary = {}
	for c in tavolo.stato.zona(tavolo.stato.io(), "Battlefield"):
		if tavolo.stato.carta(int(c)).get("Attacking") == true:
			var suo := _difensore_di(int(c))
			if suo.is_empty():
				return []
			tutte.append(int(c))
			di_chi = suo
	if tutte.is_empty() or di_chi == d:
		return []
	for c in tutte:
		if _difensore_di(int(c)) != di_chi:
			return []
	return tutte


## Chi sta attaccando la creatura (vuoto se non attacca).
func _difensore_di(creatura: int) -> Dictionary:
	for gruppo in _combattimento():
		if creatura in Tavolo._ids(gruppo.get("attaccanti")):
			var d: Variant = gruppo.get("difensore")
			if d is Dictionary:
				return {"rif": "giocatore" if String(d.get("rif", "")) == "giocatore" else "carta", "id": int(d.get("id", -1))}
	return {}


## L'attaccante che la tua creatura sta già bloccando, o -1.
func _attaccante_bloccato_da(creatura: int) -> int:
	for gruppo in _combattimento():
		var bloccanti := Tavolo._ids(gruppo.get("bloccanti"))
		if bloccanti.is_empty():
			bloccanti = Tavolo._ids(gruppo.get("bloccantiPrevisti"))
		if creatura in bloccanti:
			var att := Tavolo._ids(gruppo.get("attaccanti"))
			if not att.is_empty():
				return int(att[0])
	return -1


## Un'IA ti ha appena attaccato e Forge ti dà la priorità prima dei blocchi: un clic su una tua creatura
## stappata (che non ha abilità da attivare adesso) la prepara a bloccare.
func _puoi_preparare_blocco(id: int) -> bool:
	if not _attacco_contro_di_me_aperto() or tavolo.stato.in_selezione("agibili", id):
		return false
	if not id in tavolo.stato.zona(tavolo.stato.io(), "Battlefield") or tavolo.campo._tappata(id):
		return false
	return CartaVista.ha_forza(tavolo.stato.stato_carta(id)) and not CartaVista.e_terra(tavolo.stato.stato_carta(id))


## Priorità nella dichiarazione degli attacchi di un avversario, con attaccanti contro di te e la pila vuota.
func _attacco_contro_di_me_aperto() -> bool:
	return tavolo.stato.tocca_a_me() and tavolo.stato.richiesta.is_empty() \
			and TestiTavolo._parola(tavolo.stato.partita().get("Phase")) == "COMBAT_DECLARE_ATTACKERS" \
			and TestiTavolo._numero(tavolo.stato.partita().get("PlayerTurn"), -1) != tavolo.stato.io() \
			and tavolo.stato.pila().is_empty() and not _attaccanti().is_empty()


## A ogni ridisegno: i bloccanti preparati diventano scelte vere quando Forge apre il passo dei blocchi
## (con un solo attaccante il blocco si dichiara subito; con più attaccanti la creatura aspetta il clic
## sull'attaccante). Fuori dal combattimento di un avversario si dimenticano. Le scelte a metà dei blocchi
## valgono solo mentre Forge aspetta i bloccanti.
func _aggiorna_scelte_di_blocco() -> void:
	var fase := TestiTavolo._parola(tavolo.stato.partita().get("Phase"))
	if fase not in ["COMBAT_DECLARE_ATTACKERS", "COMBAT_DECLARE_BLOCKERS"] \
			or TestiTavolo._numero(tavolo.stato.partita().get("PlayerTurn"), -1) == tavolo.stato.io():
		_bloccanti_preparati.clear()
	if not _bloccanti_preparati.is_empty() and _in_dichiarazione_blocchi() and tavolo.stato.richiesta.is_empty():
		var pronti: Array = _bloccanti_preparati.filter(func(c): return c in tavolo.stato.zona(tavolo.stato.io(), "Battlefield") \
				and not tavolo.campo._tappata(int(c)) and _attaccante_bloccato_da(int(c)) < 0)
		_bloccanti_preparati.clear()
		var attaccanti := _attaccanti()
		if attaccanti.size() == 1:
			for b in pronti:
				for c in _comandi_blocco(int(b), int(attaccanti[0]), _combattimento()):
					tavolo._comando({"azione": "carta", "id": c})
		else:
			_bloccanti_scelti = pronti
	if not _in_dichiarazione_blocchi():
		_bloccanti_scelti.clear()


## Le tue creature che bloccano già (dichiarate a Forge in questo passo).
func _miei_bloccanti() -> Array:
	var r: Array = []
	for c in tavolo.stato.zona(tavolo.stato.io(), "Battlefield"):
		if _attaccante_bloccato_da(int(c)) >= 0:
			r.append(int(c))
	return r


## Le tue creature che attaccano già.
func _miei_attaccanti() -> Array:
	return tavolo.stato.zona(tavolo.stato.io(), "Battlefield").filter(func(c): return tavolo.stato.carta(int(c)).get("Attacking") == true)


## Il motore aspetta i tuoi bloccanti.
func _in_dichiarazione_blocchi() -> bool:
	if TestiTavolo._parola(tavolo.stato.partita().get("Phase")) != "COMBAT_DECLARE_BLOCKERS" or not tavolo.stato.tocca_a_me():
		return false
	return not _attaccanti().is_empty()


## Stai dichiarando gli attacchi: è il tuo turno, la sottofase giusta, e Forge ti indica creature in campo.
func _in_dichiarazione_attacchi() -> bool:
	if tavolo.stato.miei.is_empty() or TestiTavolo._parola(tavolo.stato.partita().get("Phase")) != "COMBAT_DECLARE_ATTACKERS" \
			or TestiTavolo._numero(tavolo.stato.partita().get("PlayerTurn"), -1) != tavolo.stato.io() or not tavolo.stato.tocca_a_me():
		return false
	# Seconda prova del 10/12/2026: con tutte le creature già all'attacco Forge non ne indica più, ma la
	# dichiarazione è ancora aperta; lo dice il suo testo («Seleziona le creature con cui attaccare...»)
	if TestiTavolo._parola(tavolo.stato.prompt.get("testo")).contains("creature con cui attaccare"):
		return true
	for c in tavolo.stato.selezione.get("agibili", []):
		var carta := tavolo.stato.carta(int(c))
		if carta.get("Zone") == "Battlefield" and TestiTavolo._numero(carta.get("Controller"), -1) == tavolo.stato.io():
			return true
	return false


## Il gruppo attacca te o un tuo planeswalker (a più giocatori puoi bloccare solo questi).
func _contro_di_me(gruppo: Dictionary) -> bool:
	var d: Variant = gruppo.get("difensore")
	if not d is Dictionary:
		return false
	var id := int(d.get("id", -1))
	if String(d.get("rif", "")) == "giocatore":
		return id == tavolo.stato.io()
	return TestiTavolo._numero(tavolo.stato.carta(id).get("Controller"), -1) == tavolo.stato.io()


## Gli attaccanti che puoi bloccare: quelli che attaccano te o un tuo planeswalker.
func _attaccanti() -> Array:
	var r: Array = []
	for gruppo in _combattimento():
		if _contro_di_me(gruppo):
			r.append_array(Tavolo._ids(gruppo.get("attaccanti")))
	return r


## Clic da mandare a Forge perché «bloccante» blocchi «attaccante». In Forge si sceglie prima
## l'attaccante, poi la creatura; un secondo clic sulla stessa creatura toglie il blocco.
## Se la creatura blocca già un altro attaccante, prima si toglie da lì. Se blocca già questo, si toglie.
static func _comandi_blocco(bloccante: int, attaccante: int, gruppi: Array) -> Array:
	var attuale := -1
	for gruppo in gruppi:
		var bloccanti := Tavolo._ids(gruppo.get("bloccanti"))
		if bloccanti.is_empty():
			bloccanti = Tavolo._ids(gruppo.get("bloccantiPrevisti"))
		if bloccante in bloccanti:
			var att := Tavolo._ids(gruppo.get("attaccanti"))
			if not att.is_empty():
				attuale = att[0]
	if attuale == attaccante:
		return [attaccante, bloccante]
	if attuale >= 0:
		return [attuale, bloccante, attaccante, bloccante]
	return [attaccante, bloccante]


## Chi puoi attaccare: gli avversari ancora in gioco e i loro planeswalker e battaglie.
func _difensori_possibili() -> Array:
	var r: Array = []
	for g in tavolo.stato.giocatori():
		if g == tavolo.stato.io() or tavolo.stato.eliminato(g):
			continue
		r.append({"rif": "giocatore", "id": g})
		for c in tavolo.stato.zona(g, "Battlefield"):
			var tipo := TestiTavolo._parola(tavolo.stato.stato_carta(c).get("Type"))
			if tipo.contains("Planeswalker") or tipo.contains("Battle"):
				r.append({"rif": "carta", "id": int(c)})
	return r


## La sottofase della dichiarazione dei tuoi attacchi, anche nei momenti in cui Forge non aspetta te
## (fra un clic e la sua conferma).
func _fase_dei_miei_attacchi() -> bool:
	return tavolo._a_piu and TestiTavolo._parola(tavolo.stato.partita().get("Phase")) == "COMBAT_DECLARE_ATTACKERS" \
			and TestiTavolo._numero(tavolo.stato.partita().get("PlayerTurn"), -1) == tavolo.stato.io()


## A più giocatori, con più di un possibile difensore, l'attacco si dichiara in due clic.
func _attacco_in_due_clic() -> bool:
	return tavolo._a_piu and _in_dichiarazione_attacchi() and _difensori_possibili().size() > 1


## Per togliere una creatura dall'attacco Forge vuole come difensore corrente quello che sta attaccando,
## poi il clic sulla creatura.
func _comandi_ritiro(creatura: int) -> Array:
	for gruppo in _combattimento():
		if creatura in Tavolo._ids(gruppo.get("attaccanti")):
			var d: Variant = gruppo.get("difensore")
			if d is Dictionary:
				var rif := "giocatore" if String(d.get("rif", "")) == "giocatore" else "carta"
				return [{"azione": rif, "id": int(d.get("id", -1))}, {"azione": "carta", "id": creatura}]
	return [{"azione": "carta", "id": creatura}]
