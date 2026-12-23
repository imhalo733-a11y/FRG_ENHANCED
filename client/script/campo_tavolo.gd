## I riquadri dei giocatori sul piano e tutto ciò che ci sta dentro: carte in campo, mucchi di carte uguali, carte
## attaccate, zona di comando, grimorio, cimitero ed esilio, segnalini e danno sulle carte.
class_name CampoTavolo
extends RefCounted

var tavolo: Tavolo

## La carta del comandante nella cornice dorata del tavolo 3D (mockup: la carta «xs»)
const COMANDO_3D := Vector2(44, 62)
## Equipaggiamenti e aure: ospite → carte attaccate, e il contrario (ricalcolati a ogni ridisegno)
var _attaccate := {}
var _ospite := {}
var _attaccate_disegnate := 0
const PASSO_ATTACCATA := 22.0
const STACCO_FILA := 24.0
const MEDIA := Vector2(64, 90)  # carte degli avversari quando sono più di uno
var _segnalini_disegnati := 0  # prova: pillole dei segnalini disegnate sulle carte
## Fila aperta con un clic su cimitero o esilio (Fase 7): {"id": giocatore, "zona": "Graveyard"|"Exile"}.
var _fila_aperta := {}
## Prova Fase 5: zone di comando disegnate, tassa più alta vista sul tuo comandante, pila più lunga vista
var _comando_visto := {}
var _tassa_vista := 0
## Riquadri dei giocatori sul piano del tavolo 3D (punti del piano, Piano3D.MISURA: 1350×1000, più larghi se lo schermo è più largo), come nel mockup
## approvato il 19/12/2026: avversari a sinistra, in alto e a destra nell'ordine dei turni dopo di te, tu in basso.
# Su uno schermo più largo i punti in più vanno metà al centro e un quarto a ogni lato: i due lati restano uguali
static var RIQUADRO_3D_SX: Rect2:
	get:
		return Rect2(36, 40, 306.0 + _quarto(), 750)
static var RIQUADRO_3D_SU: Rect2:
	get:
		return Rect2(369.0 + _quarto(), 40, 612.0 + Schermo.extra() - 2.0 * _quarto(), 270)
static var RIQUADRO_3D_DX: Rect2:
	get:
		return Rect2(1008.0 + Schermo.extra() - _quarto(), 40, 306.0 + _quarto(), 750)
static var RIQUADRO_3D_MIO: Rect2:
	get:
		return Rect2(360.0 + _quarto(), 690, 630.0 + Schermo.extra() - 2.0 * _quarto(), 280)
## A due giocatori l'avversario ha un riquadro largo di fronte a te, che finisce dove comincia la pila al centro.
static var RIQUADRO_3D_UNO: Rect2:
	get:
		return Rect2(150, 40, 1050.0 + Schermo.extra(), 330)
## Comando, grimorio, cimitero ed esilio in fila, uguali in ogni riquadro (regola del responsabile: aree dello
## stesso tipo identiche per tutti): la cornice dorata del comandante e la casella tratteggiata delle tre pile.
const TESTATA_3D := Vector2(Piano3D.CORNICE_COMANDO.x + Piano3D.STACCO_TESTATA + Piano3D.CASELLA_PILE.x,
		Piano3D.CORNICE_COMANDO.y)
const PASSO_COLONNE_3D := 8.0
const MISURA_MUCCHIO := Vector2(56, 78)
const NOMI_MUCCHI := {"Library": "Grimorio", "Graveyard": "Cimitero", "Exile": "Esilio"}
const MASSIME_IN_FILA := 16
## Prova del 10/12/2026 («come Arena»): il danno che una creatura ha già preso in questo turno, in tempo reale,
## anche nei combattimenti fra le IA. Pillola rossa «N danni» in basso a sinistra, sopra l'illustrazione; quando il
## danno sale la pillola pulsa una volta. Forge toglie il danno a fine turno, e la pillola sparisce con lui.
var _danno_visto: Dictionary = {}  # id carta → danno all'ultimo disegno
var _danni_disegnati := 0  # prova: pillole del danno disegnate


func _init(t: Tavolo) -> void:
	tavolo = t


static func _quarto() -> float:
	return floorf(Schermo.extra() / 4.0)


static func _rettangolo_riquadro_3d(lato: String) -> Rect2:
	match lato:
		"sx":
			return RIQUADRO_3D_SX
		"su":
			return RIQUADRO_3D_SU
		"dx":
			return RIQUADRO_3D_DX
	return RIQUADRO_3D_MIO


## Dove sta la fila comando-grimorio-cimitero nel riquadro: sul lato alto per gli avversari ai lati (come
## nel mockup), in alto a destra per quello di fronte, in basso a destra per te. Sempre la stessa misura.
static func testata_3d(r: Rect2, lato: String) -> Rect2:
	match lato:
		"sx", "dx":
			return Rect2(r.position + Vector2((r.size.x - TESTATA_3D.x) / 2.0, 10), TESTATA_3D)
		"su":
			return Rect2(Vector2(r.end.x - TESTATA_3D.x - 10, r.position.y + 10), TESTATA_3D)
	return Rect2(r.end - TESTATA_3D - Vector2(10, 10), TESTATA_3D)


## Il colore di un posto al tavolo 3D: il bordo del riquadro e la luce quando è il turno di chi ci siede.
static func colore_posto(lato: String) -> Color:
	match lato:
		"sx":
			return Stile.GIOCATORE_SINISTRA
		"su":
			return Stile.GIOCATORE_ALTO
		"dx":
			return Stile.GIOCATORE_DESTRA
	return Stile.GIOCATORE_TU


## La zona di comando nel riquadro 3D, come nel mockup: nella cornice dorata, sempre della stessa misura, «COMANDANTE»
## in alto, la carta piccola del comandante (o «Nome / in campo») e la tassa sotto. Con due comandanti (compagni)
## le carte stanno affiancate e la tassa dice le due.
func _zona_comando_3d(id: int, r: Rect2) -> void:
	var comandanti := tavolo.stato.comandanti(id)
	if comandanti.is_empty():
		return
	var carte: Array = tavolo.stato.zona(id, "Command").filter(func(c): return int(c) in comandanti)
	var alto_eti := Stile.CARATTERE_FORTE.get_height(Stile.TESTO_S)
	var alto_tassa := Stile.CARATTERE_FORTE.get_height(Stile.TESTO_M)
	var testo_campo := ""
	var alto_mezzo := COMANDO_3D.y
	if carte.is_empty():
		var in_campo := comandanti.filter(func(c): return int(c) in tavolo.stato.zona(id, "Battlefield"))
		var chi := TestiTavolo._parola(tavolo.stato.stato_carta(int(comandanti[0])).get("Name"), "Comandante").get_slice(",", 0)
		testo_campo = "%s\nin campo" % chi if not in_campo.is_empty() else "Vuota"
		alto_mezzo = Stile.CARATTERE.get_height(Stile.TESTO_M) * (2.0 if not in_campo.is_empty() else 1.0)
	var y := r.position.y + (r.size.y - (alto_eti + 3.0 + alto_mezzo + 3.0 + alto_tassa)) / 2.0
	tavolo._pezzo("comando_%d" % id, [r, y, testo_campo, alto_mezzo], func() -> void:
		tavolo._livello.add_child(Piano3D.cornice_comando(r))
		var eti := _testo_piano("COMANDANTE", Stile.TESTO_S, Stile.OTTONE_CHIARO, true)
		eti.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		eti.position = Vector2(r.position.x, y)
		eti.size = Vector2(r.size.x, alto_eti)
		tavolo._livello.add_child(eti)
		if testo_campo != "":
			var t := _testo_piano(testo_campo, Stile.TESTO_M, Stile.TAVOLO_TESTO)
			t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			t.clip_text = true
			t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			t.position = Vector2(r.position.x + 4.0, y + alto_eti + 3.0)
			t.size = Vector2(r.size.x - 8.0, alto_mezzo)
			tavolo._livello.add_child(t))
	y += alto_eti + 3.0
	if not carte.is_empty():
		var x := r.position.x + (r.size.x - (carte.size() * COMANDO_3D.x + (carte.size() - 1) * 6.0)) / 2.0
		for c in carte:
			_metti_carta(c, Vector2(x, y), COMANDO_3D)
			x += COMANDO_3D.x + 6.0
	y += alto_mezzo + 3.0
	var tasse: Array = []
	for c in comandanti:
		var tassa := tavolo.stato.tassa_comandante(id, int(c))
		tasse.append(str(tassa))
		if tavolo._prova and id == tavolo._basso:
			_tassa_vista = maxi(_tassa_vista, tassa)
	var testo_tassa := "Tassa " + " · ".join(tasse)
	tavolo._pezzo("tassa_%d" % id, [r, y, testo_tassa], func() -> void:
		var t2 := _testo_piano(testo_tassa, Stile.TESTO_M, Stile.TAVOLO_TESTO_FORTE, true)
		t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t2.position = Vector2(r.position.x, y)
		t2.size = Vector2(r.size.x, alto_tassa)
		tavolo._livello.add_child(t2))
	if tavolo._prova:
		_comando_visto[id] = true


## Una scritta sul piano del tavolo 3D. Il piano è disegnato in un'altra finestra (SubViewport), che non eredita il
## tema: il carattere si mette qui.
func _testo_piano(t: String, taglia: int, colore: Color, forte := false) -> Label:
	var l := tavolo._testo(t, taglia, colore)
	l.add_theme_font_override("font", Stile.CARATTERE_FORTE if forte else Stile.CARATTERE)
	return l


## Il grimorio o il cimitero sul tavolo 3D, come nel mockup: una pila di carte marroni con il bordo d'ottone, il
## numero grande e il nome sotto. Il cimitero si guarda come prima: passando sopra si vede in grande l'ultima carta
## arrivata, con un clic si apre la fila di tutte.
func _mucchio_3d(id: int, zona: String, r: Rect2) -> void:
	var carte := tavolo.stato.zona(id, zona)
	tavolo._pezzo("mucchio_%s_%d" % [zona, id], [r, carte.size(), carte[-1] if zona != "Library" and not carte.is_empty() else -1],
			_rifai_mucchio_3d.bind(id, zona, r, carte))


func _rifai_mucchio_3d(id: int, zona: String, r: Rect2, carte: Array) -> void:
	var n := carte.size()
	for k in [2, 1]:
		var sotto := ColorRect.new()
		sotto.color = Stile.TAVOLO_SFONDO if k == 2 else Stile.MUCCHIO_OMBRA
		sotto.position = r.position + Vector2(2.0 * k, 3.0 * k)
		sotto.size = r.size
		sotto.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tavolo._livello.add_child(sotto)
	var p := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Stile.GRIMORIO_3D if zona == "Library" else Stile.CIMITERO_3D
	st.border_color = Stile.OTTONE_SCURO
	st.set_border_width_all(3)
	st.set_corner_radius_all(Stile.RAGGIO_CARTA + 2)
	st.anti_aliasing_size = 1.0
	p.add_theme_stylebox_override("panel", st)
	p.position = r.position
	p.size = r.size
	p.name = "mucchio_%s_%d" % [zona, id]
	tavolo._livello.add_child(p)
	var alto_n := Stile.TITOLO_NERO.get_height(Stile.TAVOLO_MUCCHIO)
	var alto_nome := Stile.CARATTERE.get_height(Stile.TESTO_S)
	var y := (r.size.y - alto_n - 2.0 - alto_nome) / 2.0
	var numero := tavolo._testo(str(n), Stile.TAVOLO_MUCCHIO, Stile.TAVOLO_TESTO_FORTE)
	numero.add_theme_font_override("font", Stile.TITOLO_NERO)
	numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	numero.position = Vector2(0, y)
	numero.size = Vector2(r.size.x, alto_n)
	p.add_child(numero)
	var nome := _testo_piano(NOMI_MUCCHI[zona], Stile.TESTO_S, Stile.TAVOLO_TESTO_RIGA)
	nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nome.position = Vector2(0, y + alto_n + 2.0)
	nome.size = Vector2(r.size.x, alto_nome)
	p.add_child(nome)
	if zona == "Library" or n == 0:
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.tooltip_text = "%s: %d" % [NOMI_MUCCHI[zona], n]
		return
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	p.tooltip_text = "%s: %d. Clic per vederle tutte" % [NOMI_MUCCHI[zona], n]
	tavolo.zoom._zoom_su(p, int(carte[n - 1]))
	p.gui_input.connect(tavolo._su_clic.bind(_apri_fila.bind(id, zona)))


## Il riquadro di un giocatore sul piano: il fondo, la fila comando-pile e le carte in campo. Le creature
## stanno verso il centro del tavolo, terre, artefatti e incantesimi verso il bordo (richiesta del 13/12/2026).
func _riquadro_3d(id: int, r: Rect2, lato: String, posti: Array) -> void:
	tavolo._riquadri_3d[id] = [r, lato]
	var di_turno := TestiTavolo._numero(tavolo.stato.partita().get("PlayerTurn"), -1) == id and not tavolo.stato.eliminato(id)
	var fuori := tavolo.stato.eliminato(id)
	var attaccato := tavolo.combattimento._attaccato(id)
	tavolo._pezzo("riquadro_%d" % id, [r, lato, di_turno, fuori, attaccato], func() -> void:
		var fondo := Piano3D.riquadro(r, colore_posto(lato), di_turno)
		if fuori:
			fondo.modulate = Color(Stile.BIANCO, 0.45)
		tavolo._livello.add_child(fondo)
		# Sotto attacco, come nel mockup: bordo tratteggiato arancio con la luce
		if attaccato:
			tavolo._livello.add_child(Piano3D.sotto_attacco(r)))
	var t := testata_3d(r, lato)
	# La cornice del comandante verso il centro del tavolo, la casella delle pile verso il bordo
	var comando := Rect2(t.position, Piano3D.CORNICE_COMANDO)
	var pile := Rect2(t.position + Vector2(Piano3D.CORNICE_COMANDO.x + Piano3D.STACCO_TESTATA, 0), Piano3D.CASELLA_PILE)
	if lato == "sx":
		pile.position.x = t.position.x
		comando.position.x = pile.end.x + Piano3D.STACCO_TESTATA
	_zona_comando_3d(id, comando)
	tavolo._pezzo("casella_%d" % id, [pile], func() -> void: tavolo._livello.add_child(Piano3D.casella(pile)))
	var mucchi := {"Command": Piano3D.sullo_schermo(comando.position + Vector2(32, 26))}
	# Come nel mockup nella casella solo grimorio e cimitero; l'esilio sta nel cartellino del giocatore
	var spazio := (Piano3D.CASELLA_PILE.x - 2.0 * Piano3D.MUCCHIO.x) / 3.0
	var x := pile.position.x + spazio
	for zona in ["Library", "Graveyard"]:
		var p := Vector2(x, pile.position.y + (Piano3D.CASELLA_PILE.y - Piano3D.MUCCHIO.y) / 2.0)
		_mucchio_3d(id, zona, Rect2(p, Piano3D.MUCCHIO))
		mucchi[zona] = Piano3D.sullo_schermo(p)
		x += Piano3D.MUCCHIO.x + spazio
	# (la mano degli avversari è il loro ritratto: _avversario_3d mette il centro vero dell'anello)
	var anello_su := Vector2(RitrattiTavolo.ANELLO_3D, RitrattiTavolo.ANELLO_3D) * RitrattiTavolo.SCALA_SU_3D / 2.0
	mucchi["Hand"] = {"giu": Vector2(Schermo.lato() + 600.0, 760), "sx": RitrattiTavolo.RITRATTO_SX_3D + Vector2(RitrattiTavolo.ANELLO_3D, RitrattiTavolo.ANELLO_3D) / 2.0,
			"su": RitrattiTavolo.RITRATTO_SU_3D + anello_su, "dx": Vector2(RitrattiTavolo.RITRATTO_DX_INIZIO_MIN_3D + 36.0, RitrattiTavolo.RITRATTO_SX_3D.y + 36.0)}[lato]
	tavolo._posti_mucchi[id] = mucchi
	var gruppi := _gruppi_campo(id)
	var terre: Array = gruppi[0]
	var dietro: Array = gruppi[1]
	var altro: Array = gruppi[2]
	var avanti := 16.0
	# A due giocatori c'è spazio: creature grandi
	var creature := CartaVista.GRANDE if not tavolo._a_piu else MEDIA
	match lato:
		"sx", "dx":
			var area := Rect2(r.position.x + 8, t.end.y + 22, r.size.x - 16, r.end.y - t.end.y - 30)
			var ordine := [[terre, CartaVista.PICCOLA], [dietro, CartaVista.PICCOLA], [altro, MEDIA]]
			_colonne_3d(ordine, area, lato == "sx", avanti if lato == "sx" else -avanti, posti)
		"su":
			var stacco := terre.size() if not dietro.is_empty() and not terre.is_empty() else -1
			_fila(terre + dietro, r.position.y + 14, r.position.x + 8, t.position.x - 18 - r.position.x, 0.0, posti,
					stacco, CartaVista.PICCOLA, true)
			_fila(altro, r.end.y - 8 - creature.y, r.position.x + 8, r.size.x - 16, avanti, posti, -1, creature, true)
		_:
			_fila(altro, r.position.y + 12, r.position.x + 8, r.size.x - 16, -avanti, posti, -1, creature, true)
			var stacco := terre.size() if not dietro.is_empty() and not terre.is_empty() else -1
			_fila(terre + dietro, r.end.y - 8 - CartaVista.PICCOLA.y, r.position.x + 8, t.position.x - 18 - r.position.x,
					0.0, posti, stacco, CartaVista.PICCOLA, true)


## Le carte in campo di un giocatore divise come in Arena (prova del responsabile dell'08/12/2026): terre, artefatti e
## incantesimi che non sono creature, il resto. Chi è attaccato a una carta sta dietro di lei.
## Mucchi di carte uguali già fatti (_raggruppa).
func _gruppi_campo(id: int) -> Array:
	var terre: Array = []
	var dietro: Array = []
	var altro: Array = []
	for c in tavolo.stato.zona(id, "Battlefield"):
		if _ospite.has(c):
			continue
		var s := tavolo.stato.stato_carta(c)
		if CartaVista.e_terra(s):
			terre.append(c)
		elif _in_seconda_fila(s):
			dietro.append(c)
		else:
			altro.append(c)
	return [_raggruppa(terre), _raggruppa(dietro), _raggruppa(altro)]


## Carte in colonne dentro «area» (riquadri ai lati del tavolo 3D). «gruppi»: [carte, misura] dal bordo del tavolo
## verso il centro: da sinistra nel riquadro di sinistra, da destra in quello di destra («da_sinistra» falso), così
## le terre stanno sempre sul bordo anche quando sono le sole carte. Ogni gruppo con carte ha almeno una colonna
## larga quanto la carta tappata; le colonne che avanzano vanno ai gruppi che non ci stanno. Se le carte di una
## colonna non ci stanno in altezza, si sovrappongono e resta visibile la striscia del nome. «avanti»: lo
## spostamento verso il centro di chi attacca o blocca.
func _colonne_3d(gruppi: Array, area: Rect2, da_sinistra: bool, avanti: float, posti: Array) -> void:
	var colonne: Array = []
	var pieni: Array = []
	var larghezza := -PASSO_COLONNE_3D
	for g in gruppi:
		var quante: int = (g[0] as Array).size()
		colonne.append(1 if quante > 0 else 0)
		if quante > 0:
			pieni.append(g)
			larghezza += (g[1] as Vector2).y + PASSO_COLONNE_3D
	if pieni.is_empty():
		return
	# Colonne in più finché ce n'è posto, al gruppo che ne ha più bisogno
	while true:
		var peggiore := -1
		var bisogno_max := 1.0
		for i in gruppi.size():
			if colonne[i] == 0:
				continue
			var m: Vector2 = gruppi[i][1]
			var per_colonna := maxi(1, int(floor((area.size.y + 6.0) / (m.y + 6.0))))
			var bisogno: float = float((gruppi[i][0] as Array).size()) / float(per_colonna * int(colonne[i]))
			if bisogno > bisogno_max and larghezza + m.y + PASSO_COLONNE_3D <= area.size.x:
				bisogno_max = bisogno
				peggiore = i
		if peggiore < 0:
			break
		colonne[peggiore] += 1
		larghezza += (gruppi[peggiore][1] as Vector2).y + PASSO_COLONNE_3D
	var scala := minf(1.0, area.size.x / maxf(1.0, larghezza))
	# «x»: il bordo della colonna verso il bordo del tavolo (sinistro a sinistra, destro a destra)
	var x := area.position.x if da_sinistra else area.end.x
	var verso := 1.0 if da_sinistra else -1.0
	for i in gruppi.size():
		if colonne[i] == 0:
			continue
		var carte: Array = gruppi[i][0]
		var m: Vector2 = gruppi[i][1]
		var per_colonna := int(ceil(float(carte.size()) / colonne[i]))
		var passo := m.y + 6.0
		if per_colonna > 1 and per_colonna * passo - 6.0 > area.size.y:
			passo = maxf(14.0, (area.size.y - m.y) / (per_colonna - 1))
		for k in carte.size():
			var c: int = carte[k]
			var col := floori(float(k) / per_colonna)
			var riga := k % per_colonna
			var bordo := x + verso * col * (m.y + PASSO_COLONNE_3D) * scala
			var sinistra := bordo if da_sinistra else bordo - m.y
			var dove := Vector2(sinistra + (m.y - m.x) / 2.0, area.position.y + riga * passo)
			if tavolo.stato.carta(c).get("Attacking") == true or tavolo.stato.carta(c).get("Blocking") == true:
				dove.x += avanti
			posti.append([c, dove, m])
		x += verso * colonne[i] * (m.y + PASSO_COLONNE_3D) * scala


func _vista_mucchio(c: int, misura: Vector2) -> Control:
	var s := tavolo.stato.stato_carta(c)
	var v: Control = CartaVista.dorso(misura) if s.is_empty() \
			else (CartaVista.sul_tavolo(s, false, misura))
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


func _apri_fila(id: int, zona: String) -> void:
	if _fila_aperta.get("id", -1) == id and String(_fila_aperta.get("zona", "")) == zona:
		_fila_aperta = {}
	else:
		_fila_aperta = {"id": id, "zona": zona}
	tavolo._da_ridisegnare = true


## La fila aperta: le carte dalla più recente, in un riquadro vicino alla pila. Clic fuori (o Esc) la chiude.
func _disegna_fila() -> void:
	if _fila_aperta.is_empty():
		return
	var id := int(_fila_aperta["id"])
	var zona := String(_fila_aperta["zona"])
	var carte := tavolo.stato.zona(id, zona)
	if carte.is_empty() or not tavolo.stato.giocatori().has(id):
		_fila_aperta = {}
		return
	carte.reverse()
	var misura := CartaVista.PICCOLA
	var quante := mini(carte.size(), MASSIME_IN_FILA)
	var di := "tuo" if id == tavolo._basso and not tavolo.stato.miei.is_empty() else "di " + TestiTavolo._parola(tavolo.stato.giocatore(id).get("Name"), "?")
	var intestazione := "%s %s · %d carte, dalla più recente" % [NOMI_MUCCHI[zona], di, carte.size()]
	var larga := maxf(24.0 + quante * (misura.x + 6.0) + (90.0 if carte.size() > MASSIME_IN_FILA else 0.0),
		Pezzi.larghezza(intestazione, 12) + 28.0)
	var alta := misura.y + 48.0
	var pila := tavolo.voli._posto_mucchio(id, zona)
	var x := clampf(pila.x - 12.0, 8.0, Tavolo.LARGHEZZA - larga - 8.0)
	var y := pila.y - alta - 12.0 if pila.y > 450.0 else pila.y + MISURA_MUCCHIO.y + 22.0
	var chiudi := Control.new()
	chiudi.size = Vector2(Tavolo.LARGHEZZA, 900)
	chiudi.mouse_filter = Control.MOUSE_FILTER_STOP
	chiudi.gui_input.connect(tavolo._su_clic.bind(func() -> void:
		_fila_aperta = {}
		tavolo._da_ridisegnare = true))
	tavolo._livello.add_child(chiudi)
	var fondo: Panel
	# Tavolo 3D: lo stesso pannello scuro della pila
	fondo = Piano3D.pannello_scuro(Rect2(x, y, larga, alta), Stile.OTTONE_SCURO, 0.94)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	tavolo._livello.add_child(fondo)
	var titolo := tavolo._testo(intestazione, 12, Stile.OTTONE_CHIARO)
	titolo.position = Vector2(12, 8)
	fondo.add_child(titolo)
	for k in quante:
		var c: int = carte[k]
		var v := _vista_mucchio(c, misura)
		v.position = Vector2(12 + k * (misura.x + 6.0), 34)
		v.mouse_filter = Control.MOUSE_FILTER_STOP
		tavolo.zoom._zoom_su(v, c)
		fondo.add_child(v)
	if carte.size() > MASSIME_IN_FILA:
		var altre := tavolo._testo("… altre %d" % (carte.size() - MASSIME_IN_FILA), 12, Stile.TAVOLO_TESTO_TENUE)
		altre.position = Vector2(20 + quante * (misura.x + 6.0), 34 + misura.y / 2.0 - 8)
		fondo.add_child(altre)


## Artefatti e incantesimi che non sono creature vanno nella fila delle terre.
static func _in_seconda_fila(s: Dictionary) -> bool:
	var tipo := str(s.get("Type", ""))
	return not tipo.contains("Creature") and (tipo.contains("Artifact") or tipo.contains("Enchantment"))


## Chi è attaccato a chi, fra le carte in campo: ospite → carte attaccate (equipaggiamenti, aure).
func _calcola_attaccate(giocatori: Array) -> void:
	_attaccate.clear()
	_ospite.clear()
	var in_campo := {}
	for g in giocatori:
		for c in tavolo.stato.zona(g, "Battlefield"):
			in_campo[int(c)] = true
	for g in giocatori:
		for c in tavolo.stato.zona(g, "Battlefield"):
			var a: Variant = tavolo.stato.carta(c).get("EntityAttachedTo")
			if typeof(a) != TYPE_DICTIONARY or String(a.get("rif", "")) != "carta":
				continue
			var ospite := int(a.get("id", -1))
			if ospite == int(c) or not in_campo.has(ospite):
				continue
			if not _attaccate.has(ospite):
				_attaccate[ospite] = []
			_attaccate[ospite].append(int(c))
			_ospite[int(c)] = ospite
	# Un'aura su un equipaggiamento attaccato: resta con il suo ospite diretto, che però non ha un posto suo
	for c in _ospite.keys():
		if _ospite.has(_ospite[c]):
			_attaccate[_ospite[c]].erase(c)
			if _attaccate[_ospite[c]].is_empty():
				_attaccate.erase(_ospite[c])
			_ospite.erase(c)


## Le carte attaccate spuntano a destra del loro ospite, dietro di lui, una ogni PASSO_ATTACCATA punti.
func _metti_attaccate(posti: Array) -> Array:
	var r: Array = []
	for p in posti:
		var ospite: int = p[0]
		for k in range(_attaccate.get(ospite, []).size() - 1, -1, -1):
			var c: int = _attaccate[ospite][k]
			var tappato := _tappata(ospite)
			var m: Vector2 = p[2]
			var passo := PASSO_ATTACCATA * m.x / CartaVista.GRANDE.x
			var x_posto: float = p[1].x - ((m.y - m.x) / 2.0 if tappato else 0.0)
			var largo: float = m.y if tappato else m.x
			var dove := Vector2(x_posto + largo + passo * (k + 1) - m.x, p[1].y)
			r.append([c, dove, m])
			_attaccate_disegnate += 1
		r.append(p)
	return r


## Carte uguali in un solo mucchio con il numero: le terre dalla Fase 4, e dalla prova del 09/12/2026 anche
## pedine e permanenti uguali (Cibo, Indizio, Tesoro, creature pedina), che a 4 riempivano i riquadri.
## Uguali vuol dire stesso nome, tappate o no, stessa forza e costituzione, segnalini, danno, debolezza da
## evocazione, scelte o no in una richiesta in corso; chi attacca, blocca o ha carte attaccate resta da solo.
## Restituisce gli id delle carte da mostrare; il numero per ciascuna è in _quante.
func _raggruppa(carte: Array) -> Array:
	var gruppi: Dictionary = {}
	var ordine: Array = []
	for c in carte:
		var chiave := _chiave_mucchio(c)
		if chiave == "":
			chiave = "sola|%d" % c
		if not gruppi.has(chiave):
			gruppi[chiave] = []
			ordine.append(chiave)
		gruppi[chiave].append(c)
	var r: Array = []
	for chiave in ordine:
		var primo: int = gruppi[chiave][0]
		if gruppi[chiave].size() > 1:
			tavolo._quante[primo] = gruppi[chiave].size()
			tavolo._membri[primo] = gruppi[chiave]
		r.append(primo)
	return r


## La chiave di un mucchio; vuota per una carta che deve restare da sola.
func _chiave_mucchio(c: int) -> String:
	var k := tavolo.stato.carta(c)
	var s := tavolo.stato.stato_carta(c)
	if k.get("Attacking") == true or k.get("Blocking") == true or _attaccate.has(c) or s.is_empty():
		return ""
	# Prova a 4 del 13/12/2026: nel mucchio «Dragon Token ×2» si poteva scegliere un solo bloccante, perché il
	# clic sul mucchio sceglie sempre la stessa carta (quella in cima). Una pedina che hai appena scelto, o che
	# blocca o attacca già mentre dichiari, esce dal mucchio: il clic seguente sul mucchio prende un'altra pedina.
	if c in tavolo.combattimento._bloccanti_scelti or c in tavolo.combattimento._bloccanti_preparati or c in tavolo.combattimento._attaccanti_scelti or tavolo._in_combattimento.has(c):
		return ""
	return "|".join([TestiTavolo._parola(s.get("Name")), str(_tappata(c)), str(s.get("Power")), str(s.get("Toughness")),
		str(k.get("Counters")), str(k.get("Damage")), str(k.get("Sickness")), str(k.get("Token")),
		str(tavolo.stato.in_selezione("scelte", c))])


## Una fila di carte centrata. Una carta tappata è girata e occupa la sua altezza in larghezza.
## Se le carte non ci stanno, la fila si comprime in proporzione e le carte si sovrappongono.
## «misura» e «a_sinistra» per il tavolo a più giocatori: carte più piccole, file allineate a sinistra nel riquadro.
func _fila(carte: Array, y: float, x_min: float, larghezza_max: float, avanti: float, posti: Array, stacco: int = -1,
		misura := CartaVista.GRANDE, a_sinistra := false) -> void:
	if carte.is_empty():
		return
	var spazi: Array = []
	var totale := 0.0
	var scarto := 10.0 if misura.x >= CartaVista.GRANDE.x else 6.0
	for i in carte.size():
		var c: int = carte[i]
		var w := misura.y if _tappata(c) else misura.x
		# Spazio in più per le carte attaccate che spuntano a destra, e lo stacco fra terre e artefatti
		w += PASSO_ATTACCATA * misura.x / CartaVista.GRANDE.x * _attaccate.get(c, []).size()
		if i == stacco - 1:
			w += STACCO_FILA * misura.x / CartaVista.GRANDE.x
		spazi.append(w + scarto)
		totale += w + scarto
	totale -= scarto
	# Compressa, la fila accorcia i passi fra le carte ma l'ultima resta intera: è lei che deve
	# finire dentro larghezza_max (prima la fila sforava sulla pila e sul testo della richiesta)
	var ultima: float = spazi[-1] - scarto
	var scala: float = 1.0 if totale <= larghezza_max else maxf(0.05, (larghezza_max - ultima) / maxf(1.0, totale - ultima))
	var occupata: float = totale if scala >= 1.0 else larghezza_max
	var x: float = x_min if a_sinistra else max(x_min, (Tavolo.LARGHEZZA - occupata) / 2.0)
	for i in carte.size():
		var c: int = carte[i]
		var dove := Vector2(x, y)
		if _tappata(c):
			# La rotazione avviene attorno al centro: si sposta per farla stare nel suo spazio
			dove += Vector2((misura.y - misura.x) / 2.0, 0)
		if tavolo.stato.carta(c).get("Attacking") == true or tavolo.stato.carta(c).get("Blocking") == true:
			# Una carta dritta è più alta di una tappata: avanza meno, per non coprire la fase in corso
			dove.y += avanti if _tappata(c) else avanti / 4.0
		posti.append([c, dove, misura])
		x += spazi[i] * scala


func _tappata(id: int) -> bool:
	return tavolo.stato.carta(id).get("Tapped") == true


## «gradi» e «perno»: una carta girata attorno a un punto (la mano a ventaglio del tavolo 3D), già prima del
## movimento, così il movimento va verso la posizione girata.
func _metti_carta(id: int, dove: Vector2, misura: Vector2, intera := false, gradi := 0.0,
		perno := Vector2(-1, -1)) -> void:
	var s := tavolo.stato.stato_carta(id)
	var segno := "" if s.is_empty() else _che_segno(id)
	var nome_pezzo := "carta_%s_%d" % ["piano" if tavolo._sul_piano else "schermo", id]
	var chiave := _chiave_carta(id, s, misura, intera, segno)
	var pezzo := {}
	if chiave.is_empty():
		tavolo._riuso.lascia(nome_pezzo)
	else:
		pezzo = tavolo._riuso.prendi(nome_pezzo, chiave, tavolo._livello)
	var vista: Control
	if not pezzo.is_empty():
		# La carta è identica a prima: resta lei, si ferma il suo movimento e si rimette dritta come appena fatta
		vista = pezzo["nodi"][0]
		_ferma_moto(vista)
		vista.rotation = pezzo["giro"]
		vista.scale = Vector2.ONE
		vista.modulate = Color.WHITE
	elif s.is_empty():
		vista = CartaVista.dorso(misura)
	else:
		if intera:
			vista = CartaVista.intera(s, misura)
		elif tavolo._sul_piano:
			# Tavolo 3D: la carta del mockup, con «×N» dentro per un mucchio di carte uguali
			vista = CartaVista.sul_tavolo(s, _tappata(id), misura, tavolo._quante.get(id, 1))
		else:
			vista = CartaVista.fronte(s, _tappata(id), misura)
		vista.mouse_filter = Control.MOUSE_FILTER_STOP
		tavolo.zoom._zoom_su(vista, id)
		if not tavolo.stato.miei.is_empty():
			vista.gui_input.connect(tavolo._su_clic.bind(tavolo._clic_carta.bind(id)))
			vista.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_segno_3d(vista, segno, misura)
		_segnalini(vista, id, misura)
		_danno_su_carta(vista, id, misura)
		# La carta intera non si vela: Scryfall non permette di scurire l'immagine
		if _spenta(id, s) and not vista.has_meta("intera"):
			vista.add_child(CartaVista.velo_3d(misura, float(vista.get_meta("fascia"))) if vista.has_meta("fascia")
					else CartaVista.velo(misura, CartaVista.e_terra(s)))
	var giro := vista.rotation
	vista.position = dove
	vista.pivot_offset = misura / 2 if perno.x < 0.0 else perno
	if gradi != 0.0:
		vista.rotation_degrees = gradi
	tavolo._viste[id] = vista
	if tavolo._sul_piano:
		# Tavolo 3D: per zoom, frecce, movimenti e prove conta dove la carta si vede sullo schermo
		var r := Piano3D.rettangolo_sullo_schermo(Rect2(dove, misura), vista.rotation)
		tavolo._dove[id] = {"pos": r.position, "rot": 0.0, "misura": r.size, "piano": true}
	else:
		tavolo._dove[id] = {"pos": dove, "rot": vista.rotation, "misura": misura}
	for m in tavolo._membri.get(id, []):
		tavolo._dove[m] = tavolo._dove[id]
	if not pezzo.is_empty():
		tavolo.voli._muovi(vista, id)
		return
	tavolo.voli._metti_alone(vista, id, misura)
	var quante: int = tavolo._quante.get(id, 1)
	if quante > 1 and not vista.has_meta("fascia"):
		# Due dorsi sfalsati dietro la carta danno l'idea del mucchio
		for k in [2, 1]:
			var dietro := CartaVista.fronte(s, _tappata(id), misura)
			dietro.position = dove + Vector2(4 * k, -4 * k)
			dietro.modulate = Stile.CARTA_DIETRO
			tavolo._livello.add_child(dietro)
		var etichetta := tavolo._testo("×%d" % quante, 14, Color.WHITE)
		var fondo := Panel.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Stile.INCHIOSTRO
		st.set_corner_radius_all(10)
		fondo.add_theme_stylebox_override("panel", st)
		fondo.size = Vector2(40, 22)
		fondo.position = Vector2(misura.x / 2 - 20, misura.y / 2 - 11)
		fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		etichetta.position = Vector2(6, 1)
		fondo.add_child(etichetta)
		tavolo._livello.add_child(vista)
		# Il numero sta sopra la carta e resta dritto anche se la carta è tappata
		fondo.position += dove
		tavolo._livello.add_child(fondo)
		tavolo.voli._muovi(vista, id)
		return
	var da := tavolo._livello.get_child_count()
	tavolo._livello.add_child(vista)
	if not chiave.is_empty():
		var nuovo := tavolo._riuso.tieni(nome_pezzo, chiave, tavolo._livello, da)
		nuovo["giro"] = giro
	tavolo.voli._muovi(vista, id)


## Tutto quello da cui dipende l'aspetto di una carta (vedi riuso.gd). Vuota: questa volta la carta si rifà comunque.
func _chiave_carta(id: int, s: Dictionary, misura: Vector2, intera: bool, segno: String) -> Array:
	var quante: int = tavolo._quante.get(id, 1)
	var alone: Variant = null
	if tavolo.voli._alone.has(id):
		if int(tavolo.voli._alone[id]["fino"]) != 0:
			return []  # l'alone dorato sfuma da solo: ogni volta riparte dal punto giusto
		alone = tavolo.voli._alone[id]["colore"]
	# La carta della mano sotto il mouse è alzata (_ventaglio_al_mouse); un mucchio fuori dal piano ha pezzi in più
	if (intera and id == tavolo.mano._mano_alzata) or (quante > 1 and not tavolo._sul_piano) \
			or tavolo._riuso.usato("carta_%s_%d" % ["piano" if tavolo._sul_piano else "schermo", id]):
		return []
	return [misura, intera, s.hash(), tavolo.stato.carta(id).hash(), quante, segno, segno == "sceglibile" and tavolo.stato.scelta_sul_tavolo(),
			alone, not s.is_empty() and _spenta(id, s), tavolo.stato.miei.is_empty(), CartaVista.immagini_di(s, intera)]


## Ferma l'animazione di una carta che resta sul tavolo: il ridisegno ne fa partire un'altra da dove si trova.
static func _ferma_moto(vista: Control) -> void:
	if vista.has_meta("moto"):
		var t: Variant = vista.get_meta("moto")
		if t is Tween and (t as Tween).is_valid():
			(t as Tween).kill()
		vista.remove_meta("moto")


## Prova del 09/12/2026 («i segnalini non vengono visualizzati», Dragon's Hoard): una pillola per tipo di
## segnalino in alto a sinistra sull'illustrazione. È figlia della carta, quindi ruota con lei se è tappata.
func _segnalini(vista: Control, id: int, misura: Vector2) -> void:
	var testi := TestiTavolo.testi_segnalini(tavolo.stato.carta(id).get("Counters"))
	if testi.is_empty():
		return
	var scala := misura.x / CartaVista.GRANDE.x
	var taglia := maxi(8, int(round(11.0 * scala)))
	# Sotto la fascia del nome
	var y := float(vista.get_meta("fascia")) + 3.0 if vista.has_meta("fascia") else misura.y * 0.16
	for t in testi.slice(0, 4):
		var l := tavolo._testo(t, taglia, Stile.INCHIOSTRO)
		var st := StyleBoxFlat.new()
		st.bg_color = Stile.ORO_SCURO
		st.border_color = Stile.INCHIOSTRO
		st.set_border_width_all(1)
		st.set_corner_radius_all(int(8 * scala) + 2)
		st.content_margin_left = 4.0 * scala + 1.0
		st.content_margin_right = 4.0 * scala + 1.0
		l.add_theme_stylebox_override("normal", st)
		l.position = Vector2(3.0 * scala, y)
		vista.add_child(l)
		y += taglia + 6.0 * scala
		_segnalini_disegnati += 1


func _danno_su_carta(vista: Control, id: int, misura: Vector2) -> void:
	var danno := TestiTavolo._numero(tavolo.stato.carta(id).get("Damage"))
	var prima := int(_danno_visto.get(id, 0))
	_danno_visto[id] = danno
	if danno <= 0 or TestiTavolo._parola(tavolo.stato.carta(id).get("Zone")) != "Battlefield":
		return
	var scala := misura.x / CartaVista.GRANDE.x
	var taglia := maxi(9, int(round(13.0 * scala)))
	# Prova a 4 del 13/12/2026: «−1» si leggeva come un segnalino −1/−1 (Lathliss restava 6/6). È il danno
	# che la creatura ha già preso in questo turno: si scrive in parole.
	var l := tavolo._testo(TestiTavolo.testo_danno(danno), taglia, Color.WHITE)
	l.tooltip_text = "Danno subito in questo turno: %d. Se arriva alla costituzione la creatura muore; Forge lo toglie a fine turno." % danno
	# Prova a 4 del 13/12/2026: Capricious Sliver con 3 danni e costituzione 3 restava in campo. Era giusto
	# (Sliver Hivelord dà indistruttibile a tutti i Sliver), ma il tavolo non lo diceva.
	var s := tavolo.stato.stato_carta(id)
	if danno >= TestiTavolo._numero(s.get("Toughness"), 999) and TestiTavolo.ha_parola_chiave(s, "INDESTRUCTIBLE"):
		l.text = "%s · indistruttibile" % TestiTavolo.testo_danno(danno)
		l.tooltip_text = "Danno subito in questo turno: %d, quanto la costituzione, ma la creatura è indistruttibile (anche se glielo dà un'altra carta): non muore per i danni." % danno
	var st := StyleBoxFlat.new()
	st.bg_color = Tavolo.ROSSO
	st.border_color = Color.WHITE
	st.set_border_width_all(1)
	st.set_corner_radius_all(int(9 * scala) + 2)
	st.content_margin_left = 5.0 * scala + 1.0
	st.content_margin_right = 5.0 * scala + 1.0
	l.add_theme_stylebox_override("normal", st)
	l.position = Vector2(3.0 * scala, misura.y * 0.58)
	vista.add_child(l)
	_danni_disegnati += 1
	if danno > prima and not Movimenti.spente():
		l.pivot_offset = Vector2(12, 10) * scala
		var t := l.create_tween()
		t.tween_property(l, "scale", Vector2(1.5, 1.5), 0.12)
		t.tween_property(l, "scale", Vector2.ONE, 0.18)
		tavolo._piano.segui(t, l)


## Fase 5, bersagli: durante una scelta sul tavolo le carte in campo che non puoi scegliere
## hanno la cornice velata (le terre no, come nel mockup). Le scelte valide brillano in azzurro.
func _spenta(id: int, s: Dictionary) -> bool:
	# A più giocatori, mentre blocchi: gli attaccanti che vanno verso un altro giocatore non si possono bloccare
	if tavolo._a_piu and tavolo.stato.carta(id).get("Attacking") == true and tavolo.combattimento._in_dichiarazione_blocchi() \
			and TestiTavolo._numero(tavolo.stato.carta(id).get("Controller"), -1) != tavolo.stato.io() and not (id in tavolo.combattimento._attaccanti()):
		return true
	if not tavolo.stato.scelta_sul_tavolo() or CartaVista.e_terra(s):
		return false
	if TestiTavolo._parola(tavolo.stato.carta(id).get("Zone")) != "Battlefield":
		return false
	return not (tavolo.stato.in_selezione("carte", id) or tavolo.stato.in_selezione("bersagli", id) or tavolo.stato.in_selezione("scelte", id))


## Che segno ha una carta: giocabile, da scegliere, scelta, in attacco o in uno scontro. Il segno (_segno_3d) è figlio
## della carta, quindi ruota con lei se è tappata.
func _che_segno(id: int) -> String:
	var c := tavolo.stato.carta(id)
	var segno := ""
	if id in tavolo.combattimento._bloccanti_scelti or id in tavolo.combattimento._bloccanti_preparati or id in tavolo.combattimento._attaccanti_scelti or tavolo.stato.in_selezione("scelte", id):
		segno = "scelta"
	elif tavolo.stato.in_selezione("carte", id) or tavolo.stato.in_selezione("bersagli", id):
		segno = "sceglibile"
	elif tavolo.stato.in_selezione("agibili", id):
		segno = "giocabile"
	elif c.get("Attacking") == true:
		segno = "attacca"
	# Come nel mockup: chi blocca e chi è bloccato hanno il contorno rosso dello scontro
	if segno in ["", "attacca"] and (c.get("Blocking") == true or (c.get("Attacking") == true and tavolo.combattimento._bloccata(id))):
		segno = "scontro"
	return segno


## Come nel mockup: un contorno pulito con un poco di luce attorno alla carta.
## Giallo acceso per una carta che puoi giocare, staccato dalla carta con un filo scuro: d'ottone e sottile si perdeva
## sulle carte rosse e dorate (prova del responsabile del 23/12/2026). Rosa per una scelta valida
## (più spesso e più acceso quando è già scelta), arancio per una creatura che attacca.
func _segno_3d(vista: Control, segno: String, misura: Vector2) -> void:
	var colore: Color
	match segno:
		"giocabile":
			colore = Stile.GIOCABILE
		"sceglibile", "scelta":
			colore = Stile.ROSA
		"attacca":
			colore = Stile.COMBATTIMENTO
		"scontro":
			colore = Stile.BLOCCO
		_:
			return
	var scelta := segno == "scelta"
	var giocabile := segno == "giocabile"
	var luce := Piano3D.luce_attorno(Rect2(Vector2.ZERO, misura), Color(colore, 0.95 if scelta or giocabile else 0.75),
			24.0 if scelta or giocabile else 18.0)
	luce.name = "Luce"
	vista.add_child(luce)
	vista.move_child(luce, 0)
	var anello := Panel.new()
	var st := StyleBoxFlat.new()
	st.draw_center = false
	st.border_color = colore
	st.set_border_width_all(4 if giocabile else (3 if scelta else 2))
	st.set_corner_radius_all(Stile.RAGGIO_CARTA + 2)
	st.set_expand_margin_all(4.0 if giocabile else 2.0)
	st.anti_aliasing_size = 1.0
	if giocabile:
		var filo := Panel.new()
		var st_filo := StyleBoxFlat.new()
		st_filo.draw_center = false
		st_filo.border_color = Stile.TAVOLO_INCHIOSTRO
		st_filo.set_border_width_all(2)
		st_filo.set_corner_radius_all(Stile.RAGGIO_CARTA)
		filo.add_theme_stylebox_override("panel", st_filo)
		filo.size = misura
		filo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vista.add_child(filo)
	anello.add_theme_stylebox_override("panel", st)
	anello.size = misura
	anello.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if segno == "sceglibile" and tavolo.stato.scelta_sul_tavolo():
		# Scelta valida sul tavolo: la prova la cerca per nome
		anello.name = "Valida"
	vista.add_child(anello)
