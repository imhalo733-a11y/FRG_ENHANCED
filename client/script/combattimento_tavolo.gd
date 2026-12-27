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
## Mucchi come in Arena (scelta del responsabile, 23/12/2026): sul numero il clic prende tutto il mucchio, sulla carta
## una creatura. I clic possono essere più veloci delle risposte di Forge: qui sta quello che è già stato chiesto.
var _richiamate: Array = []  # tolte dall'attacco con gli ultimi clic: il clic su un avversario le manda lì
var _in_volo: Dictionary = {}  # creatura → {"verso": chi attaccherà (vuoto se richiamata), "fino": ms}
const IN_VOLO_MS := 2000  # dopo, se il combattimento non lo conferma, vale quello che dice Forge
var _dichiarazione_aperta := false  # la tua dichiarazione è in corso, anche mentre Forge elabora un clic
var _pronte: Dictionary = {}  # le creature che Forge indicava l'ultima volta che aspettava te
var _tipo_mucchio: Dictionary = {}  # carta in cima a un mucchio → che cos'è il mucchio (_tipo_in_attacco)
var _verso: Dictionary = {}  # attaccante → chi attacca, ricalcolato a ogni ridisegno
var _bloccate: Dictionary = {}  # attaccanti con un bloccante, ricalcolati a ogni ridisegno
var _linguette_disegnate: Dictionary = {}  # carta in cima a un mucchio → il numero da cliccare
const LINGUETTA := Vector2(52, 28)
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
		_richiamate.clear()
	else:
		var in_campo := tavolo.stato.zona(io, "Battlefield")
		_ultimi_attaccanti = _ultimi_attaccanti.filter(func(c): return c in in_campo)
		_attaccanti_scelti = _attaccanti_scelti.filter(func(c): return c in in_campo \
				and tavolo.stato.carta(c).get("Attacking") != true)
		_richiamate = _richiamate.filter(func(c): return c in in_campo and _tipo_in_attacco(int(c)).begins_with("richiamata"))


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


## «−N in arrivo» sotto il ritratto: il danno da combattimento in arrivo a quel giocatore (scritta scelta dal
## responsabile il 26/12/2026 al posto di «→ −N»). È nei colori del combattimento: fondo scuro, bordo e scritta arancio
## come le frecce. «dove»: il punto in alto a metà.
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
		var scritta := "−%d in arrivo" % in_arrivo
		segno.size = Vector2(ceilf(Stile.CARATTERE_FORTE.get_string_size(scritta, HORIZONTAL_ALIGNMENT_LEFT, -1, Stile.TESTO_S).x) + 16.0, 22)
		segno.position = Vector2(maxf(4.0, dove.x - segno.size.x / 2.0), dove.y)
		segno.mouse_filter = Control.MOUSE_FILTER_IGNORE
		segno.tooltip_text = "Danno in arrivo se nessuno blocca"
		var t := tavolo._testo(scritta, Stile.TESTO_S, Stile.COMBATTIMENTO_CHIARO)
		t.add_theme_font_override("font", Stile.CARATTERE_FORTE)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		# Prima nel tavolo e poi la misura, se no l'etichetta conta le lettere di un altro carattere e resta storta
		tavolo._livello.add_child(segno)
		segno.add_child(t)
		t.size = segno.size


func _combattimento() -> Array:
	var c: Variant = tavolo.stato.partita().get("CombatView")
	return c if c is Array else []


func _bloccanti_di(gruppo: Dictionary) -> Array:
	var b := Tavolo._ids(gruppo.get("bloccanti"))
	return b if not b.is_empty() else Tavolo._ids(gruppo.get("bloccantiPrevisti"))


## Ogni bloccante si mette davanti all'attaccante che blocca; più bloccanti si aprono a ventaglio.
## La rotazione avviene attorno al centro, quindi due carte con lo stesso «dove» hanno lo stesso centro.
## Solo a due giocatori: a più giocatori ognuno resta sulla sua terra e la freccia dice chi blocca chi.
func _bloccanti_davanti(posti: Array) -> void:
	var indice := {}
	for i in posti.size():
		indice[int(posti[i][0])] = i
	var spostati := {}
	for gruppo in _combattimento():
		var attaccanti := Tavolo._ids(gruppo.get("attaccanti"))
		if attaccanti.is_empty() or not indice.has(attaccanti[0]):
			continue
		var a: Array = posti[indice[attaccanti[0]]]
		var bloccanti := _bloccanti_di(gruppo)
		for k in bloccanti.size():
			if indice.has(bloccanti[k]):
				var p: Array = posti[indice[bloccanti[k]]]
				# Uno di fronte all'altro, anche se le carte dei due giocatori non sono grandi uguali
				var in_mezzo: float = a[1].x + (a[2].x - p[2].x) / 2.0
				p[1] = Vector2(in_mezzo + (k - (bloccanti.size() - 1) / 2.0) * 44.0, p[1].y)
				spostati[int(bloccanti[k])] = p
	if not spostati.is_empty():
		_fai_posto(posti, spostati)


## Le creature che erano dove adesso c'è un bloccante si spostano nel posto libero più vicino della loro fila: un
## bloccante non ne copre mai un'altra. Se la fila è troppo piena restano dov'erano.
func _fai_posto(posti: Array, spostati: Dictionary) -> void:
	var primo: Array = spostati.values()[0]
	var chi := TestiTavolo._numero(tavolo.stato.carta(int(primo[0])).get("Controller"), -1)
	var bordi := MappaTavolo.riva(tavolo._riquadri_3d.size(), String(tavolo._riquadri_3d[chi][1]))
	var presi: Array[Vector2] = []  # da dove a dove, lungo la fila
	for p in spostati.values():
		presi.append(_lungo_la_fila(p))
	for p: Array in posti:
		if spostati.has(int(p[0])) or p[2] != primo[2] or TestiTavolo._numero(tavolo.stato.carta(int(p[0])).get("Controller"), -1) != chi \
				or not CartaVista.ha_forza(tavolo.stato.stato_carta(int(p[0]))):
			continue
		var qui := _lungo_la_fila(p)
		var fine: float = bordi[1].x + 40.0
		if chi == tavolo.stato.io():
			fine = minf(fine, PostiCarte._fino_alla_richiesta(p[1].y + p[2].y))
		var meglio := INF
		var provati: Array[float] = [0.0]
		for q in presi:
			provati.append(q.x - PostiCarte.FRA_CARTE - qui.y)
			provati.append(q.y + PostiCarte.FRA_CARTE - qui.x)
		for sposta in provati:
			var la := qui + Vector2(sposta, sposta)
			if absf(sposta) < absf(meglio) and la.x >= bordi[0].x - 40.0 and la.y <= fine \
					and not presi.any(func(q: Vector2) -> bool: return la.x < q.y and la.y > q.x):
				meglio = sposta
		if meglio != INF:
			p[1].x += meglio
			qui += Vector2(meglio, meglio)
		presi.append(qui)


## Da dove a dove arriva una carta nella sua fila, con le carte attaccate.
func _lungo_la_fila(p: Array) -> Vector2:
	var tappata: bool = tavolo.campo._tappata(int(p[0]))
	var da: float = p[1].x - ((p[2].y - p[2].x) / 2.0 if tappata else 0.0)
	var attaccate: int = tavolo.campo._attaccate.get(int(p[0]), []).size()
	return Vector2(da, da + CampoTavolo.ingombro(p[2], tappata, attaccate) - CampoTavolo.scarto_fila(p[2]))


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
## Un mucchio di attaccanti uguali contro lo stesso avversario ha una freccia sola (scelta del responsabile, 23/12/2026).
func _frecce() -> void:
	var gruppi := _combattimento()
	var sotto := tavolo.campo._sotto_ai_mucchi()
	if gruppi.is_empty():
		_frecce_inizio.clear()
		return
	var f := Frecce.new()
	_frecce_disegnate.clear()
	var strade := _arrivi_attacco_3d(gruppi, sotto)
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
			if not tavolo._dove.has(a) or sotto.has(a):
				continue
			var ca := tavolo.voli._centro_carta(a)
			# Attacco bloccato: resta solo la freccia azzurra del blocco, il danno non arriva al giocatore.
			# Niente scritte sulle frecce: colore e direzione bastano, il danno in arrivo è sulla vita.
			if bersaglio != Vector2.INF and bloccanti.is_empty():
				if strade.has(a):
					_aggiungi_freccia(f, "a%d" % a, ca, bersaglio, "attacco", 0.0, strade[a])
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


## Tavolo 3D: la strada della freccia di ogni attaccante non bloccato (punti dello schermo). Chi attacca lo stesso
## giocatore o planeswalker forma un ventaglio che si stringe sul bordo del bersaglio (`strade_frecce.gd`).
## «sotto»: le creature coperte da quella in cima al loro mucchio, che non hanno una freccia.
func _arrivi_attacco_3d(gruppi: Array, sotto := {}) -> Dictionary:
	var per_bersaglio := {}  # "giocatore:id" o "carta:id" → attaccanti liberi
	var tutti := {}  # chi attacca, anche bloccato → da dove parte (piano)
	for gruppo in gruppi:
		var d: Variant = gruppo.get("difensore")
		var libero := d is Dictionary and _bloccanti_di(gruppo).is_empty()
		for a in Tavolo._ids(gruppo.get("attaccanti")):
			if not tavolo._dove.has(a) or sotto.has(a) or _lato_di(a) == "":
				continue
			tutti[a] = _davanti_alla_carta(a, StradeFrecce.AVANTI[_lato_di(a)])
			if libero:
				var chiave := "%s:%d" % [String(d.get("rif", "")), int(d.get("id", -1))]
				if not per_bersaglio.has(chiave):
					per_bersaglio[chiave] = []
				per_bersaglio[chiave].append(a)
	var strade := {}
	for chiave in per_bersaglio:
		var attaccanti: Array = per_bersaglio[chiave]
		var id := int(chiave.get_slice(":", 1))
		var bordo: Array  # [un capo, l'altro capo] del lato del bersaglio che guarda il centro del tavolo
		var lato: String
		if chiave.begins_with("giocatore:") and tavolo._riquadri_3d.has(id):
			lato = String(tavolo._riquadri_3d[id][1])
			bordo = MappaTavolo.riva(tavolo._riquadri_3d.size(), lato)
		elif chiave.begins_with("carta:") and tavolo._dove.has(id) and _lato_di(id) != "":
			lato = _lato_di(id)
			var c := _davanti_alla_carta(id, StradeFrecce.AVANTI[lato])
			var mezzo: Vector2 = (StradeFrecce.AVANTI[lato] as Vector2).orthogonal().abs() * CartaVista.PICCOLA.x / 2.0
			bordo = [c - mezzo, c + mezzo]
		else:
			continue
		var dentro: Vector2 = -StradeFrecce.AVANTI[lato]
		var avanti: Vector2 = StradeFrecce.AVANTI[_lato_di(attaccanti[0])]
		var arrivi := {}
		if avanti == dentro and lato in ["giu", "su"]:
			# Uno di fronte all'altro: ogni gruppo di vicini si stringe davanti a sé e non attraversa lo scudo di
			# uno scontro, che sta davanti all'attaccante bloccato
			var in_ordine: Array = tutti.keys()
			in_ordine.sort_custom(func(x: int, y: int) -> bool: return tutti[x].x < tutti[y].x)
			for vicini in StradeFrecce.vicini(in_ordine, attaccanti):
				var x := StradeFrecce.arrivi_di_fronte(vicini.map(func(c): return tutti[c].x), bordo[0].x, bordo[1].x)
				for i in vicini.size():
					arrivi[vicini[i]] = Vector2(x[i], bordo[0].y)
		else:
			var lungo: float = (bordo[0] as Vector2).distance_to(bordo[1])
			var passo := StradeFrecce.PASSO_LATI if lato in ["sx", "dx"] else StradeFrecce.PASSO
			var punti := StradeFrecce.in_fila(lungo / 2.0, attaccanti.size(), passo, 0.0, lungo).map(
					func(q: float) -> Vector2: return (bordo[0] as Vector2).move_toward(bordo[1], q))
			var scelta := senza_incroci(attaccanti.map(func(c): return tutti[c]), punti)
			for i in attaccanti.size():
				arrivi[attaccanti[i]] = punti[scelta[i]]
		for a in arrivi:
			var linea := StradeFrecce.strada(tutti[a], avanti, arrivi[a], dentro)
			for i in linea.size():
				linea[i] = Piano3D.sullo_schermo(linea[i])
			strade[a] = linea
	return strade


## Il lato del tavolo dove siede chi controlla la carta; vuoto se non ha un riquadro.
func _lato_di(id: int) -> String:
	var chi := TestiTavolo._numero(tavolo.stato.carta(id).get("Controller"), -1)
	return String(tavolo._riquadri_3d[chi][1]) if tavolo._riquadri_3d.has(chi) else ""


## Il punto del piano a metà del bordo della carta che guarda «avanti»: la freccia non copre il nome.
func _davanti_alla_carta(id: int, avanti: Vector2) -> Vector2:
	var misura: Vector2 = tavolo._dove[id]["misura"]
	return Piano3D.sul_piano(tavolo.voli._centro_carta(id) + avanti * misura / 2.0)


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
		var subito: bool = tavolo.stato.carta(c).get("Attacking") != true
		if subito and not tavolo.azioni._puo_attaccare_subito(c):
			continue
		var testo := "può attaccare" if subito else ("bloccata" if bloccate.has(c) else ("passa" if dopo_i_blocchi else "attacca"))
		var l := CartaVista.cartellino(testo, Stile.TESTO_S if subito else Stile.TESTO_XS, Stile.BLOCCO_ETICHETTA if bloccate.has(c) else Stile.COMBATTIMENTO,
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
		if copre and subito:
			# Qui la scritta serve sempre: sta in mezzo alla carta, lontana dal nome e dalla forza
			qui.position = carta.get_center() - l.size / 2.0
		elif copre:
			l.free()
			continue
		l.position = qui.position
		l.name = "etichetta_puo_attaccare" if subito else "etichetta_combattimento"
		tavolo._livello.add_child(l)


## Freccia tratteggiata dalla magia che chiede la scelta alla scelta valida sotto il mouse.
## Non ridisegna il tavolo: la freccia sta sul livello degli effetti e cambia solo se cambia il bersaglio.
func _aggiorna_mira() -> void:
	var m := {}
	# Verso una carta della tua mano la freccia non dice niente: scegliendo che cosa scartare partiva dal centro vuoto del tavolo
	if tavolo.stato.scelta_sul_tavolo() and not tavolo.mano.solo_dalla_mano():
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


func _aggiungi_freccia(f: Frecce, chiave: String, da: Vector2, a: Vector2, tipo: String, margine: float,
		linea := PackedVector2Array()) -> void:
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
		"inizio": inizio, "durata": durata, "linea": linea})


## Le creature «quali» attaccano «d» (un giocatore o un planeswalker): Forge vuole prima il difensore come
## bersaglio corrente, poi il clic su ogni creatura.
func _attacca(quali: Array, d: Dictionary) -> void:
	if quali.is_empty():
		return
	tavolo._comando({"azione": "giocatore" if String(d.get("rif", "")) == "giocatore" else "carta", "id": int(d.get("id", -1))})
	for c in quali:
		tavolo._comando({"azione": "carta", "id": int(c)})
		_bersaglio_di.erase(c)
		_segna_in_volo(int(c), d)
	_ultimi_attaccanti = quali.duplicate()
	_richiamate.clear()


## Le creature «quali» smettono di attaccare: Forge vuole prima il difensore che stanno attaccando, poi ogni creatura.
func _richiama(quali: Array) -> void:
	var corrente := {}
	for c in quali:
		var d := _verso_chi(int(c))
		if d.is_empty():
			continue
		if d != corrente:
			tavolo._comando({"azione": d["rif"], "id": d["id"]})
			corrente = d
		tavolo._comando({"azione": "carta", "id": int(c)})
		_segna_in_volo(int(c), {})


func _segna_in_volo(creatura: int, verso: Dictionary) -> void:
	_in_volo[creatura] = {"verso": verso, "fino": Time.get_ticks_msec() + IN_VOLO_MS}
	tavolo.voli._ridisegna_tra(IN_VOLO_MS + 50)


## Chi attacca la creatura contando anche i clic appena fatti, che Forge non ha ancora confermato.
func _verso_chi(creatura: int) -> Dictionary:
	if _in_volo.has(creatura) and Time.get_ticks_msec() < int(_in_volo[creatura]["fino"]):
		return _in_volo[creatura]["verso"]
	return _difensore_di(creatura)


## A ogni ridisegno, prima di fare i mucchi: chi attacca chi, chi è bloccata, e quali clic Forge ha già confermato.
func _aggiorna_mucchi() -> void:
	_verso.clear()
	_bloccate.clear()
	_tipo_mucchio.clear()
	_linguette_disegnate.clear()
	for gruppo in _combattimento():
		var d: Variant = gruppo.get("difensore")
		var bloccato := not _bloccanti_di(gruppo).is_empty()
		for a in Tavolo._ids(gruppo.get("attaccanti")):
			if d is Dictionary:
				_verso[a] = {"rif": "giocatore" if String(d.get("rif", "")) == "giocatore" else "carta", "id": int(d.get("id", -1))}
			if bloccato:
				_bloccate[a] = true
	var mia_fase := TestiTavolo._parola(tavolo.stato.partita().get("Phase")) == "COMBAT_DECLARE_ATTACKERS" \
			and TestiTavolo._numero(tavolo.stato.partita().get("PlayerTurn"), -1) == tavolo.stato.io()
	if _in_dichiarazione_attacchi():
		_dichiarazione_aperta = true
		_pronte.clear()
		for c in tavolo.stato.selezione.get("agibili", []):
			_pronte[int(c)] = true
	elif not mia_fase or tavolo.stato.tocca_a_me() or not tavolo.stato.richiesta.is_empty():
		_dichiarazione_aperta = false
	if not _dichiarazione_aperta:
		_in_volo.clear()
	for c in _in_volo.keys():
		var atteso: Dictionary = _in_volo[c]["verso"]
		var vero: Dictionary = _verso.get(c, {})
		# Uno contro uno il difensore lo sceglie Forge: conta solo se la creatura attacca o no
		if atteso == vero or (not tavolo._a_piu and atteso.is_empty() == vero.is_empty()) or Time.get_ticks_msec() >= int(_in_volo[c]["fino"]):
			_in_volo.erase(c)


## Che cos'è una tua creatura mentre dichiari gli attacchi: «libera», «scelta» (aspetta l'avversario), «attacca|chi» o
## «richiamata|chi» (un altro clic la rimanda lì). I mucchi tengono insieme solo creature dello stesso tipo.
func _tipo_in_attacco(c: int) -> String:
	if c in _attaccanti_scelti:
		return "scelta"
	var d := _verso_chi(c)
	if not d.is_empty():
		return "attacca|%s|%d" % [d["rif"], d["id"]]
	if _bersaglio_di.has(c):
		return "richiamata|%s|%d" % [_bersaglio_di[c]["rif"], _bersaglio_di[c]["id"]]
	return "libera"


## Clic su una tua creatura (o, con «tutto», sul numero del suo mucchio) mentre dichiari gli attacchi: libera = scelta,
## scelta = lasciata, in attacco = richiamata, richiamata = di nuovo contro lo stesso (prova del 10/12/2026).
## Falso se il clic non riguarda gli attacchi. Uno contro uno non si sceglie l'avversario: libera = in attacco.
func _clic_attacco(id: int, tutto := false) -> bool:
	var due_clic := _attacco_in_due_clic()
	if not tutto and _dichiaro_attacchi():
		id = _ferma_sotto_il_mouse(id)
	var mucchio: Array = tavolo._membri.get(id, [id])
	if not due_clic and (mucchio.size() < 2 or not _dichiaro_attacchi()):
		return false
	if not id in tavolo.stato.zona(tavolo.stato.io(), "Battlefield") or CartaVista.e_terra(tavolo.stato.stato_carta(id)):
		return false
	# Il tipo che si vedeva: più clic in fretta sulla stessa carta prendono ognuno una creatura diversa
	var tipo: String = _tipo_mucchio.get(id, _tipo_in_attacco(id))
	var quali: Array = mucchio.filter(func(c): return _tipo_in_attacco(int(c)) == tipo \
			and (tipo != "libera" or tavolo.stato.in_selezione("agibili", int(c)) or (not tavolo.stato.tocca_a_me() and _pronte.has(int(c)))))
	if quali.is_empty():
		return mucchio.size() > 1 and _tipo_mucchio.has(id) and _linguette_disegnate.has(id)
	if not tutto:
		# L'ultima, non quella in cima: così il mucchio resta fermo sotto il mouse e il clic dopo ne prende un'altra
		quali = [quali[-1]]
	if tipo.begins_with("attacca"):
		var chi := {}
		for c in quali:
			chi[c] = _verso_chi(int(c))
		_richiama(quali)
		for c in quali:
			if due_clic:
				_bersaglio_di[c] = chi[c]
				_richiamate.append(c)
			_ultimi_attaccanti.erase(c)
	elif tipo == "scelta":
		for c in quali:
			_attaccanti_scelti.erase(c)
	elif tipo.begins_with("richiamata") and _difensori_possibili().has(_bersaglio_di[quali[0]]):
		var resto: Array = _richiamate.filter(func(c): return not c in quali)
		_attacca(quali, _bersaglio_di[quali[0]])
		_richiamate = resto
	elif due_clic:
		_ultimi_attaccanti.clear()
		_richiamate.clear()
		_attaccanti_scelti.append_array(quali)
	else:
		var avversari := _difensori_possibili()
		for c in quali:
			tavolo._comando({"azione": "carta", "id": int(c)})
			_segna_in_volo(int(c), avversari[0] if not avversari.is_empty() else {})
	tavolo._da_ridisegnare = true
	return true


## Con i clic veloci la creatura appena presa sta ancora scivolando via dal suo mucchio e gli passa davanti: il clic
## vale per la carta che in quel punto ci resta.
func _ferma_sotto_il_mouse(id: int) -> int:
	var vista: Control = tavolo._viste.get(id)
	if vista == null or not vista.has_meta("moto") or not (vista.get_meta("moto") as Tween).is_valid():
		return id
	var punto := Piano3D.sullo_schermo((vista.get_parent() as CanvasItem).get_local_mouse_position())
	if tavolo.voli._rettangolo(id).has_point(punto):
		return id
	for c in tavolo.stato.zona(tavolo.stato.io(), "Battlefield"):
		if tavolo._viste.has(c) and tavolo.voli._rettangolo(c).has_point(punto):
			return c
	return id


## Il mucchio ha il numero da cliccare: è tuo, stai dichiarando gli attacchi e le sue creature possono attaccare.
func _ha_linguetta(id: int) -> bool:
	if not _dichiarazione_aperta or not _tipo_mucchio.has(id) or CartaVista.e_terra(tavolo.stato.stato_carta(id)):
		return false
	return _tipo_mucchio[id] != "libera" or tavolo.stato.in_selezione("agibili", id) or _pronte.has(id)


## Il numero sopra ogni tuo mucchio mentre dichiari gli attacchi (mockup approvato il 23/12/2026): dritto sullo schermo,
## con il bordo del colore della carta (gialla se può attaccare, rosa se scelta, arancio se attacca).
func _linguette() -> void:
	for id in _tipo_mucchio:
		if not _ha_linguetta(id) or not tavolo._viste.has(id):
			continue
		var carta := tavolo.voli._rettangolo(id)
		var r := Rect2(Vector2(carta.get_center().x - LINGUETTA.x / 2.0, carta.position.y - LINGUETTA.y), LINGUETTA)
		var tipo: String = _tipo_mucchio[id]
		var bordo := Stile.ROSA if tipo == "scelta" else (Stile.COMBATTIMENTO if tipo.begins_with("attacca") else Stile.GIOCABILE)
		var p := Piano3D.pannello_scuro(r, bordo, 1.0, 15, false)  # senza ombra: coprirebbe il nome
		var l := Pezzi.riga("×%d" % tavolo._quante[id], Stile.TAVOLO_NOME_MIO, Stile.TAVOLO_TESTO_FORTE, Rect2(Vector2.ZERO, r.size), Stile.TITOLO_NERO)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(l)
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		p.gui_input.connect(tavolo._su_clic.bind(func() -> void:
			if tavolo.stato.richiesta.is_empty():
				_clic_attacco(id, true)))
		tavolo._livello.add_child(p)
		_linguette_disegnate[id] = p


## Seconda prova del 10/12/2026: dopo aver scelto un avversario, un clic su un altro avversario (o su un suo
## planeswalker) sposta lì le creature appena mandate all'attacco, senza ricliccarle. Vero se le ha spostate.
## Prova a 4 del 13/12/2026: senza un ultimo gruppo (dopo «Alpha Strike») si spostano tutte le tue creature che
## attaccano, se attaccano tutte lo stesso avversario; se sono divise fra più avversari il clic non sposta niente.
func _sposta_ultimi(d: Dictionary) -> bool:
	if not _attaccanti_scelti.is_empty() or not _difensori_possibili().has(d):
		return false
	# Prima di tutto quelle appena richiamate: togliere tre pedine da un avversario e cliccarne un altro le manda lì
	var richiamate: Array = _richiamate.filter(func(c): return _tipo_in_attacco(int(c)).begins_with("richiamata"))
	if not richiamate.is_empty():
		_attacca(richiamate, d)
		tavolo._da_ridisegnare = true
		return true
	var da_spostare: Array = _ultimi_attaccanti.filter(func(c): return not _verso_chi(int(c)).is_empty() and _verso_chi(int(c)) != d)
	if da_spostare.is_empty():
		da_spostare = _attacco_unico_da_spostare(d)
	if da_spostare.is_empty():
		return false
	_richiama(da_spostare)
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
	return TestiTavolo._parola(tavolo.stato.partita().get("Phase")) == "COMBAT_DECLARE_ATTACKERS" \
			and TestiTavolo._numero(tavolo.stato.partita().get("PlayerTurn"), -1) == tavolo.stato.io()


## A più giocatori, con più di un possibile difensore, l'attacco si dichiara in due clic.
func _attacco_in_due_clic() -> bool:
	return tavolo._a_piu and _dichiaro_attacchi() and _difensori_possibili().size() > 1


## Stai dichiarando gli attacchi, anche nell'attimo in cui Forge elabora il clic di prima: con un mucchio i clic sono
## tanti e veloci, e uno arrivato in quell'attimo non deve andare perso né valere come un clic qualsiasi.
func _dichiaro_attacchi() -> bool:
	return _in_dichiarazione_attacchi() or (_dichiarazione_aperta and _fase_dei_miei_attacchi() and not tavolo.stato.tocca_a_me())
