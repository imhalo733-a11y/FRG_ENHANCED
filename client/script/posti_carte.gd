## Dove stanno le carte in campo e quanto sono grandi: il meno possibile coperte, anche a tavolo pieno (regola scelta
## dal responsabile il 26/12/2026 insieme alla mappa). In ordine, finché le carte non ci stanno:
##   1. più file (ai lati più colonne; una colonna in più verso il centro, la «penisola»);
##   2. carte più piccole, ognuno con la sua misura: chi ha poche carte le tiene grandi;
##   3. terre e artefatti infilati uno sotto l'altro, con il nome fuori. Le creature mai.
## I mucchi di carte uguali li ha già fatti CampoTavolo._raggruppa. Se neanche così ci stanno (circa 17 creature diverse a
## testa), le file si stringono e le carte si coprono in parte, come prima.
##
## La misura non cambia a ogni carta: si rimpicciolisce quando serve, ma torna grande solo quando avanza posto davvero
## (anche con tutte le carte tappate e una in più), se no un tavolo al limite cambierebbe a ogni attacco.
class_name PostiCarte
extends RefCounted

## Dalla più grande alla più piccola, per 2 giocatori e per 3 o 4. Sotto le ultime i nomi non si leggono più.
const CREATURE_2: Array[Vector2] = [Vector2(118, 165), Vector2(107, 149), Vector2(96, 134), Vector2(84, 118), Vector2(72, 101), Vector2(64, 90)]
const TERRE_2: Array[Vector2] = [Vector2(72, 101), Vector2(64, 90), Vector2(60, 84), Vector2(56, 78), Vector2(50, 70), Vector2(44, 62)]
const CREATURE_4: Array[Vector2] = [Vector2(86, 120), Vector2(75, 105), Vector2(64, 90), Vector2(56, 79)]
const TERRE_4: Array[Vector2] = [Vector2(64, 90), Vector2(60, 84), Vector2(56, 78), Vector2(50, 70)]
## Quanto resta fuori di una terra infilata sotto la seguente, e da quali misure in giù si può fare
const INFILATA := 0.42
const INFILA_TERRE := 56.0
const INFILA_CREATURE_2 := 84.0
const INFILA_CREATURE_4 := 64.0
## Quanti pezzi di mucchio al massimo si aspettano mentre dichiari gli attacchi: di più rimpicciolirebbero tutto
const PEZZI_TENUTI := 6
## Fin dove arrivano verso il centro le creature di chi è di fronte: subito sotto ci stanno gli avvisi e la pila
const DI_FRONTE_2 := 344.0
const DI_FRONTE_4 := 338.0
## Fra due file, e fra due carte della stessa colonna
const FRA_FILE := 4.0
const FRA_CARTE := 6.0
## Dal bordo del riquadro alla prima carta
const MARGINE := 6.0
## Ai lati: dove finiscono le colonne in basso e dove sta la penisola (altezze sul piano)
const LATI_FINE := 784.0
const PENISOLA_SU := 372.0
const PENISOLA_GIU := 664.0
## L'avviso al centro: quanto è largo se c'è posto, e l'altezza sul piano da cui può coprire una carta
const AVVISO_LARGO := 520.0
const AVVISO_DA := 350.0

## Una fila o una colonna di carte. «dove» è l'angolo in alto a sinistra e «lungo» quanto può essere lunga;
## «stacco»: dopo quante carte finiscono le terre e cominciano gli artefatti (-1: nessuno stacco).
class Gruppo:
	var carte: Array
	var misura: Vector2
	var dove: Vector2
	var lungo: float
	var stacco := -1
	var creature := false

	func _init(c: Array, m: Vector2, d: Vector2, l: float) -> void:
		carte = c
		misura = m
		dove = d
		lungo = l

var tavolo: Tavolo
var _coppie := {}  # quante misure → le coppie [creature, terre] nell'ordine in cui si provano
var _di_prima := {}  # giocatore → [a quanti si gioca, coppia usata l'ultima volta]
var _scelti := {}  # giocatore → [da che cosa dipende la scelta, gruppi]
var _comodo := false  # mentre si guarda se tornare grandi: carte tutte tappate, e una in più per gruppo
var _cambi := 0  # prova: quante volte una misura è cambiata
## I gruppi dell'ultimo prepara(), per giocatore: [lato, gruppi di carte]
var _gruppi := {}
## Vero se un avversario ai lati arriva con le carte verso il centro: la pila si fa più stretta (pila_tavolo.gd)
var centro_stretto := false
## Quanto è largo, sullo schermo, il posto libero al centro per un avviso (storia_tavolo.gd): con la penisola è meno
var largo_centro := AVVISO_LARGO


func _init(t: Tavolo) -> void:
	tavolo = t


## Sceglie misure e posti di tutti, prima di disegnare. «posti»: giocatore → [riquadro, lato].
func prepara(posti: Dictionary) -> void:
	_gruppi.clear()
	centro_stretto = false
	largo_centro = AVVISO_LARGO
	for id: int in posti:
		var r: Rect2 = posti[id][0]
		var lato: String = posti[id][1]
		var carte := tavolo.campo._gruppi_campo(id)
		if lato == "giu" and tavolo.combattimento._dichiarazione_aperta:
			carte[2] = carte[2] + _posti_tenuti(carte[2], posti.size() - 1)
		var gruppi := _scegli(id, posti.size(), carte, r, lato)
		for g: Gruppo in gruppi:
			g.carte = g.carte.filter(func(c: int) -> bool: return c >= 0)
		_gruppi[id] = [lato, gruppi]
		if lato in ["sx", "dx"]:
			for g: Gruppo in gruppi:
				var bordo := g.dove.x + _larga(g.carte, g.misura) if lato == "sx" else g.dove.x
				largo_centro = minf(largo_centro, largo_fino_a(bordo, g.dove.y, lato))
				centro_stretto = centro_stretto or (g.dove.x + g.misura.y > r.end.x if lato == "sx" else g.dove.x < r.position.x)


## Quanto può essere largo un avviso centrato senza coprire una colonna di un avversario ai lati, anche quando le sue
## creature vanno avanti per attaccare o bloccare. «bordo»: dove finisce la colonna verso il centro, sul piano.
static func largo_fino_a(bordo: float, su: float, lato: String) -> float:
	var avanti := bordo + (CampoTavolo.AVANTI if lato == "sx" else -CampoTavolo.AVANTI)
	# Più in alto le colonne sono più vicine al centro: conta il punto più alto che l'avviso può raggiungere
	var x := Piano3D.sullo_schermo(Vector2(avanti, maxf(su, AVVISO_DA))).x
	return clampf(2.0 * absf(Schermo.lato() + Schermo.BASE.x / 2.0 - x), 0.0, AVVISO_LARGO)


## Mentre dichiari gli attacchi i tuoi mucchi si dividono a ogni clic: chi è libera, chi è scelta, chi attacca chi. Il
## posto per i pezzi che possono ancora nascere si tiene libero da subito (carte finte, con un numero negativo), così la
## fila non si sposta e il clic dopo cade ancora sul mucchio giusto.
func _posti_tenuti(creature: Array, avversari: int) -> Array:
	var pezzi := {}  # mucchio, senza dire che cosa fa in attacco → quanti pezzi ci sono già
	var quante := {}
	for c: int in creature:
		var chiave := tavolo.campo._chiave_mucchio(c).get_slice("§", 0)
		if chiave != "":
			pezzi[chiave] = int(pezzi.get(chiave, 0)) + 1
			quante[chiave] = int(quante.get(chiave, 0)) + int(tavolo._quante.get(c, 1))
	var in_piu := 0
	var nati := 0
	for chiave: String in pezzi:
		in_piu += mini(quante[chiave], avversari + 3) - 1
		nati += int(pezzi[chiave]) - 1
	return range(-1, -1 - maxi(0, mini(in_piu, PEZZI_TENUTI) - nati), -1)


## Aggiunge a «posti» le carte di un giocatore: [carta, punto del piano, misura]. «avanti»: di quanto si sposta verso il
## centro chi attacca o blocca.
func metti(id: int, avanti: float, posti: Array) -> void:
	var lato: String = _gruppi[id][0]
	for g: Gruppo in _gruppi[id][1]:
		if lato in ["sx", "dx"]:
			_colonna(g, avanti if lato == "sx" else -avanti, posti)
		else:
			var verso := 0.0 if not g.creature else avanti if lato == "su" else -avanti
			tavolo.campo._fila(g.carte, g.dove.y, g.dove.x, g.lungo, verso, posti, g.stacco, g.misura, true)


func _colonna(g: Gruppo, avanti: float, posti: Array) -> void:
	var passo := g.misura.y + FRA_CARTE
	if g.carte.size() > 1:
		passo = minf(passo, (g.lungo - g.misura.y) / (g.carte.size() - 1))
	for k in g.carte.size():
		var c: int = g.carte[k]
		# La colonna è larga quanto la carta tappata
		var dove := g.dove + Vector2((g.misura.y - g.misura.x) / 2.0, k * passo)
		if tavolo.stato.carta(c).get("Attacking") == true or tavolo.stato.carta(c).get("Blocking") == true:
			dove.x += avanti
		posti.append([c, dove, g.misura])


# ---------------------------------------------------------------- la misura

## Le coppie di misure da provare: prima le più grandi, e a pari grandezza prima si stringono le terre.
func _misure(quanti: int) -> Array:
	if not _coppie.has(quanti):
		var creature := CREATURE_2 if quanti == 2 else CREATURE_4
		var terre := TERRE_2 if quanti == 2 else TERRE_4
		var r: Array = []
		for k in creature.size():
			for q in k + 1:
				r.append([creature[q], terre[k]])
			for q in range(k - 1, -1, -1):
				r.append([creature[k], terre[q]])
		_coppie[quanti] = r
	return _coppie[quanti]


func _scegli(id: int, quanti: int, carte: Array, r: Rect2, lato: String) -> Array:
	if carte.all(func(g: Array) -> bool: return g.is_empty()):
		_di_prima.erase(id)
		_scelti.erase(id)
		return []
	# Quasi sempre fra un ridisegno e l'altro non è cambiato niente: si riusa la scelta di prima
	var chiave := [quanti, lato, Piano3D.MISURA.x, carte.duplicate(true), carte.map(func(g: Array) -> Array:
		return g.map(func(c: int) -> Array: return [tavolo.campo._tappata(c), tavolo.campo._attaccate.get(c, []).size()]))]
	if _scelti.has(id) and _scelti[id][0] == chiave:
		return _scelti[id][1]
	var misure := _misure(quanti)
	var prima: int = _di_prima[id][1] if _di_prima.has(id) and _di_prima[id][0] == quanti else -1
	var scelta := -1
	var gruppi: Array = []
	for k in misure.size():
		gruppi = _prova(carte, misure[k][0], misure[k][1], quanti, r, lato)
		if gruppi.is_empty():
			continue
		scelta = k
		if k < prima and not _con_comodo(carte, misure[k], quanti, r, lato):
			# Ci starebbe, ma di misura: si resta come prima finché non avanza posto davvero
			var come_prima := _prova(carte, misure[prima][0], misure[prima][1], quanti, r, lato)
			if not come_prima.is_empty():
				scelta = prima
				gruppi = come_prima
		break
	if scelta < 0:
		scelta = misure.size() - (CREATURE_2 if quanti == 2 else CREATURE_4).size()  # tutte e due le più piccole
		gruppi = _stringi(carte, misure[scelta][0], misure[scelta][1], quanti, r, lato)
	if prima >= 0 and prima != scelta:
		_cambi += 1
	_di_prima[id] = [quanti, scelta]
	_scelti[id] = [chiave, gruppi]
	return gruppi


func _con_comodo(carte: Array, coppia: Array, quanti: int, r: Rect2, lato: String) -> bool:
	_comodo = true
	var con_una_in_piu := carte.map(func(g: Array) -> Array: return g if g.is_empty() else g + [g[-1]])
	var ci_sta := not _prova(con_una_in_piu, coppia[0], coppia[1], quanti, r, lato).is_empty()
	_comodo = false
	return ci_sta


# ---------------------------------------------------------------- i posti

## Le aree delle carte di un posto a tavola, nel punto più largo: la prova controlla che stiano sulla terra dipinta.
static func aree(quanti: int, lato: String) -> Array[Rect2]:
	match lato:
		"sx", "dx":
			var r := CampoTavolo._rettangolo_riquadro_3d(lato)
			var su := CampoTavolo.testata_3d(r, lato).end.y + 20.0
			var tutte: Array[Rect2] = [Rect2(r.position.x + 4.0, su, r.size.x - 8.0, LATI_FINE - su)]
			var largo := _largo_lati(quanti)
			if quanti > 3:
				su = PENISOLA_SU
			if lato == "sx":
				tutte.append(Rect2(r.position.x + 4.0, su, largo, PENISOLA_GIU - su))
			else:
				tutte.append(Rect2(r.end.x - 4.0 - largo, su, largo, PENISOLA_GIU - su))
			return tutte
		"su":
			return [_area_creature(quanti, lato, CREATURE_4[0], 1)]
	return [_area_creature(quanti, lato, CREATURE_4[0], 1), Rect2(_da_terre(quanti, 868.0, 98.0), 868, MappaTavolo.x(1200) - _da_terre(quanti, 868.0, 98.0), 98)]


## Quanto è larga la terra dei lati per le carte, penisola compresa.
static func _largo_lati(quanti: int) -> float:
	return MappaTavolo.x(500.0 if quanti == 3 else 508.0) - CampoTavolo.RIQUADRO_3D_SX.position.x - 4.0


## Tutte le carte di un giocatore con queste misure, o un elenco vuoto se non ci stanno.
func _prova(carte: Array, c: Vector2, t: Vector2, quanti: int, r: Rect2, lato: String) -> Array:
	var infila := t.x <= INFILA_TERRE and c.x <= (INFILA_CREATURE_2 if quanti == 2 else INFILA_CREATURE_4)
	for sotto: bool in ([false, true] if infila else [false]):
		var gruppi := _prova_lati(carte, c, t, quanti, r, lato, sotto) if lato in ["sx", "dx"] else _prova_file(carte, c, t, quanti, r, lato, sotto)
		if not gruppi.is_empty():
			return gruppi
	return []


## Ai lati: colonne dal bordo del tavolo verso il centro, terre, artefatti e incantesimi, creature.
func _prova_lati(carte: Array, c: Vector2, t: Vector2, quanti: int, r: Rect2, lato: String, sotto: bool) -> Array:
	var su := CampoTavolo.testata_3d(r, lato).end.y + 20.0
	var alto := LATI_FINE - su
	var largo := _largo_lati(quanti)
	# La penisola: più vicino al centro c'è posto solo per una colonna corta, sopra la tua terra. A 4 comincia più in
	# basso, perché in alto c'è l'avversario di fronte, ed è solo per le creature.
	var su_penisola := su if quanti == 3 else PENISOLA_SU
	var gruppi: Array = []
	var usato := 0.0
	for tipo in 3:
		var m := c if tipo == 2 else t
		var per_colonna := floori((alto + FRA_CARTE) / (m.y + FRA_CARTE))
		if sotto and tipo < 2:
			per_colonna = floori((alto - m.y) / (m.y * INFILATA)) + 1
		var resto: Array = carte[tipo]
		while not resto.is_empty():
			var colonna: Gruppo
			var larga := _larga(resto.slice(0, per_colonna), m)
			if usato + larga <= r.size.x - 8.0:
				colonna = Gruppo.new(resto.slice(0, per_colonna), m, Vector2(usato, su), alto)
			elif (tipo < 2 and quanti > 3) or usato + _larga(resto, m) > largo or resto.size() > floori((PENISOLA_GIU - su_penisola + FRA_CARTE) / (m.y + FRA_CARTE)):
				return []
			else:
				colonna = Gruppo.new(resto, m, Vector2(usato, su_penisola), PENISOLA_GIU - su_penisola)
				larga = _larga(resto, m)
			colonna.creature = tipo == 2
			colonna.dove.x = r.position.x + 4.0 + usato if lato == "sx" else r.end.x - 4.0 - usato - larga
			gruppi.append(colonna)
			resto = resto.slice(colonna.carte.size())
			usato += larga + CampoTavolo.PASSO_COLONNE_3D
	return gruppi


## Quanto è larga una colonna: quanto una carta tappata, o di più se le carte attaccate spuntano più in là.
func _larga(carte: Array, m: Vector2) -> float:
	var larga := m.y
	for c: int in carte:
		var vuoto := 0.0 if _comodo or tavolo.campo._tappata(c) else (m.y - m.x) / 2.0
		larga = maxf(larga, m.y - vuoto + CampoTavolo.PASSO_ATTACCATA * m.x / CartaVista.GRANDE.x * tavolo.campo._attaccate.get(c, []).size())
	return larga


## Di fronte e da te: file di creature verso il centro, terre con artefatti e incantesimi verso il bordo.
func _prova_file(carte: Array, c: Vector2, t: Vector2, quanti: int, r: Rect2, lato: String, sotto: bool) -> Array:
	var di_fronte := lato == "su"
	var testata := CampoTavolo.testata_3d(r, lato)
	var dietro: Array = carte[0] + carte[1]
	var divise: bool = not carte[0].is_empty() and not carte[1].is_empty()
	for file_c: int in ([1] if quanti == 2 else [1, 2]):
		var area := _area_creature(quanti, lato, c, file_c)
		var creature := _file_creature(carte[2], c, area, file_c, testata, lato)
		if creature.is_empty() or (di_fronte and file_c == 2 and area.position.y < testata.end.y + 2.0):
			continue
		if carte[2].is_empty():
			area = Rect2(area.position + Vector2(0, area.size.y if di_fronte else 0.0), Vector2(area.size.x, 0))
		for file_t: int in ([1, 2, 3] if sotto else [1, 2]):
			var passo := t.y * INFILATA if sotto else t.y + FRA_FILE
			var alte := t.y + (file_t - 1) * passo
			if di_fronte and r.position.y + MARGINE + alte > area.position.y or not di_fronte and r.end.y - MARGINE - alte - FRA_FILE < area.end.y:
				continue
			var posti: Array[Vector2] = []  # l'inizio di ogni fila, dalla più vicina al bordo del tavolo
			var larghi: Array[float] = []
			for k in file_t:
				var y := r.position.y + MARGINE + k * passo if di_fronte else r.end.y - MARGINE - t.y - k * passo
				var x := r.position.x + 8.0 if di_fronte else _da_terre(quanti, y, t.y)
				posti.append(Vector2(x, y))
				larghi.append(testata.position.x - 16.0 - x)
			var stacco := CampoTavolo.STACCO_FILA * t.x / CartaVista.GRANDE.x if divise else 0.0
			var file: Array = []
			if file_t == 1:
				if _largo(dietro, t) + stacco <= larghi[0]:
					file = [dietro]
			elif file_t == 2 and divise and _largo(carte[0], t) <= larghi[0] and _largo(carte[1], t) <= larghi[1]:
				file = [carte[0], carte[1]]
			else:
				file = _riempi(dietro, t, larghi)
			if file.is_empty():
				continue
			var terre: Array = []
			for k in file.size():
				terre.append(Gruppo.new(file[k], t, posti[k], larghi[k]))
			if file_t == 1 and divise:
				(terre[0] as Gruppo).stacco = carte[0].size()
			if not di_fronte:
				terre.reverse()  # la fila in basso copre quella sopra, e i nomi restano fuori
			return creature + terre
	return []


## Dove possono stare le creature di chi è di fronte e le tue: più vicino al centro possibile, senza finire sotto la pila.
static func _area_creature(quanti: int, lato: String, c: Vector2, file: int) -> Rect2:
	var alte := file * (c.y + FRA_FILE) - FRA_FILE
	if lato == "su":
		var r := CampoTavolo.RIQUADRO_3D_UNO if quanti == 2 else CampoTavolo.RIQUADRO_3D_SU
		var fine := DI_FRONTE_2 if quanti == 2 else DI_FRONTE_4
		return Rect2(r.position.x + 8.0, fine - alte, r.size.x - 16.0, alte)
	if quanti == 2:
		return Rect2(MappaTavolo.x(155), clampf(836.0 - alte, 660.0, 700.0), MappaTavolo.x(1355) - MappaTavolo.x(155), alte)
	return Rect2(MappaTavolo.x(414), 696, MappaTavolo.x(1096) - MappaTavolo.x(414), alte)


## Dove comincia una fila delle tue terre: a più giocatori quella più in alto si ferma prima della terra di chi è a
## sinistra, e nessuna finisce sotto le ultime azioni, che stanno dritte sopra il tavolo in basso a sinistra.
static func _da_terre(quanti: int, y: float, alta: float) -> float:
	var inizio := MappaTavolo.x(408.0 if quanti > 2 and y < 858.0 else 303.0)
	var fondo := Piano3D.sullo_schermo(Vector2(inizio, y + alta)).y
	return maxf(inizio, Piano3D.sul_piano(Vector2(StoriaTavolo.ULTIME_3D.end.x + 2.0, fondo)).x)


## Le creature in una o due file, centrate. La seconda delle tue si ferma prima del comandante.
func _file_creature(carte: Array, c: Vector2, area: Rect2, file: int, testata: Rect2, lato: String) -> Array:
	if file == 1:
		var lungo := area.size.x
		if lato == "giu":
			lungo = minf(lungo, _fino_alla_richiesta(area.end.y) - area.position.x)
		return [_fila_centrata(carte, c, area.position, area.size.x, lungo)] if _largo(carte, c) <= lungo else []
	var corta := area.size.x
	if lato == "giu" and area.end.y > testata.position.y - 2.0:
		corta = minf(corta, testata.position.x - 10.0 - area.position.x)
	for n in range(ceili(carte.size() / 2.0), carte.size()):
		if _largo(carte.slice(0, n), c) > area.size.x:
			break
		if _largo(carte.slice(n), c) <= corta:
			# La prima fila è quella verso il centro del tavolo
			var vicina := area.end.y - c.y if lato == "su" else area.position.y
			var lontana := area.position.y if lato == "su" else area.end.y - c.y
			return [_fila_centrata(carte.slice(0, n), c, Vector2(area.position.x, vicina), area.size.x),
					_fila_centrata(carte.slice(n), c, Vector2(area.position.x, lontana), corta)]
	return []


## Fin dove arriva a destra una tua fila che finisce a quest'altezza del piano: se scende abbastanza da finire sotto il
## riquadro della richiesta, che sta dritto sopra il tavolo in basso a destra, si ferma prima.
static func _fino_alla_richiesta(giu: float) -> float:
	var richiesta := AzioniTavolo.RICHIESTA_3D
	var fondo := Piano3D.sullo_schermo(Vector2(0, giu)).y
	if fondo <= richiesta.end.y - AzioniTavolo.RICHIESTA_3D_MASSIMA - 2.0:
		return INF
	return Piano3D.sul_piano(Vector2(richiesta.position.x - 4.0, fondo)).x


## Una fila al centro di «largo»; se è più lunga di così a destra scivola a sinistra, per restare entro «lungo».
func _fila_centrata(carte: Array, m: Vector2, dove: Vector2, largo: float, lungo := INF) -> Gruppo:
	lungo = minf(largo, lungo)
	var x := dove.x + maxf(0.0, minf((largo - _largo(carte, m)) / 2.0, lungo - _largo(carte, m)))
	var g := Gruppo.new(carte, m, Vector2(x, dove.y), lungo - (x - dove.x))
	g.creature = true
	return g


## Divide le carte in file che stanno in «larghi»; vuoto se non bastano.
func _riempi(carte: Array, m: Vector2, larghi: Array[float]) -> Array:
	var file: Array = [[]]
	for c in carte:
		if not (file[-1] as Array).is_empty() and _largo(file[-1] + [c], m) > larghi[file.size() - 1]:
			if file.size() == larghi.size():
				return []
			file.append([])
		file[-1].append(c)
	return file


## Quanto è lunga una fila di carte: quelle tappate sono girate, quelle attaccate spuntano a destra.
func _largo(carte: Array, m: Vector2) -> float:
	var tutto := 0.0
	for c: int in carte:
		tutto += CampoTavolo.ingombro(m, _comodo or tavolo.campo._tappata(c), tavolo.campo._attaccate.get(c, []).size())
	return tutto - CampoTavolo.scarto_fila(m) if not carte.is_empty() else 0.0


## Il caso limite, quando non bastano neanche le carte più piccole: una fila o colonna per tipo, stretta quanto serve.
func _stringi(carte: Array, c: Vector2, t: Vector2, quanti: int, r: Rect2, lato: String) -> Array:
	var gruppi: Array = []
	if lato in ["sx", "dx"]:
		var su := CampoTavolo.testata_3d(r, lato).end.y + 20.0
		var usato := 0.0
		var colonne: Array = [carte[0] + carte[1], [], []]
		# Le creature si dividono in due colonne: sono loro a dover restare leggibili
		colonne[1] = carte[2].slice(0, ceili(carte[2].size() / 2.0))
		colonne[2] = carte[2].slice(colonne[1].size())
		for k in 3:
			var m := t if k == 0 else c
			if not colonne[k].is_empty():
				var x := r.position.x + 4.0 + usato if lato == "sx" else r.end.x - 4.0 - usato - m.y
				gruppi.append(Gruppo.new(colonne[k], m, Vector2(x, su), LATI_FINE - su))
			usato += m.y + CampoTavolo.PASSO_COLONNE_3D
		return gruppi
	var testata := CampoTavolo.testata_3d(r, lato)
	var file := 1 if quanti == 2 else 2
	var area := _area_creature(quanti, lato, c, file)
	var corta := testata.position.x - 10.0 - area.position.x if lato == "giu" else area.size.x
	var quante: int = carte[2].size()
	var prime := quante if file == 1 else ceili(quante * area.size.x / (area.size.x + corta))
	for k in file:
		var y := area.end.y - c.y - k * (c.y + FRA_FILE) if lato == "su" else area.position.y + k * (c.y + FRA_FILE)
		var g := Gruppo.new(carte[2].slice(0, prime) if k == 0 else carte[2].slice(prime), c, Vector2(area.position.x, y), area.size.x if k == 0 else corta)
		g.creature = true
		gruppi.append(g)
	var y_terre := r.position.y + MARGINE if lato == "su" else r.end.y - MARGINE - t.y
	var x_terre := r.position.x + 8.0 if lato == "su" else _da_terre(quanti, y_terre, t.y)
	gruppi.append(Gruppo.new(carte[0] + carte[1], t, Vector2(x_terre, y_terre), testata.position.x - 16.0 - x_terre))
	return gruppi
