## I ritratti dei giocatori: anello, vita, cartellino con comandante e danni, segnalini ed effetti, carte coperte
## in mano agli avversari.
class_name RitrattiTavolo
extends RefCounted

var tavolo: Tavolo

var _centri_giocatore: Dictionary = {}
var _diametri: Dictionary = {}  # giocatore -> quanto è largo il suo anello
var _numeri_vita: Dictionary = {}  # giocatore -> la scritta nel suo disco della vita
var _anelli_di_attacco := 0  # prova: quante volte si è disegnato l'anello sugli avversari attaccabili
var _segni_effetti_visti := 0  # prova: segnalini di monarca, effetti ed emblemi disegnati
## Ritratti del tavolo 3D, con le misure del mockup: anello 72 e disco della vita 44 per gli avversari, 104 e 56 per
## te; quello di fronte in scala 0,82, sul bordo alto sopra il suo riquadro. L'avversario a destra è allineato al
## bordo destro: dove comincia dipende da quanto è largo il suo cartellino.
const RITRATTO_SX_3D := Vector2(22, 30)
static var RITRATTO_SU_3D: Vector2:
	get:
		return Vector2(Schermo.lato() + 558.0, 4)
static var RITRATTO_DX_FINE_3D: float:
	get:
		return 1418.0 + Schermo.extra()
## L'anello dell'avversario a destra non comincia prima di qui: più a sinistra c'è la casella delle sue pile (il
## nostro tavolo è più stretto di quello del mockup); un cartellino più largo si accorcia con i puntini.
static var RITRATTO_DX_INIZIO_MIN_3D: float:
	get:
		# (il riquadro è lontano, quindi si sposta meno del bordo dello schermo: 0,87 di quanto si allarga)
		return 1192.0 + floorf(Schermo.extra() * 0.87)
const SCALA_SU_3D := 0.82
const ANELLO_3D := 72.0
const VITA_3D := 44.0
## Sotto un ritratto ai lati, prima della mano coperta: ci sta il danno in arrivo
const SOTTO_RITRATTO_3D := 17.0
const MIO_RITRATTO_3D := Vector2(25, 742)
const MIO_ANELLO_3D := 104.0
const MIO_VITA_3D := 56.0
const SUGGERIMENTO_3D_LARGO := 222.0
## La mano di un avversario: le sue carte coperte, sovrapposte, accanto al ritratto (prova del responsabile del
## 23/12/2026: c'era solo il numero). Il numero esatto resta nel cartellino. Dice quanto spazio occupa.
const COPERTA_3D := Vector2(30, 42)
const MANO_COPERTA_LARGA := 150.0


func _init(t: Tavolo) -> void:
	tavolo = t


## La vita da scrivere nel disco: mentre gli attaccanti colpiscono uno alla volta scende a ogni colpo (colpi.gd).
func _vita(id: int) -> int:
	return tavolo._colpi.vita_da_vedere(id, TestiTavolo._numero(tavolo.stato.giocatore(id).get("Life")))


## Ritratto, nome, vita e segnalini di un avversario, dritti sopra il tavolo accanto al suo riquadro.
func _avversario_3d(id: int, lato: String) -> void:
	var su := lato == "su"
	var dove: Vector2 = RITRATTO_SU_3D if su else RITRATTO_SX_3D
	# Ai lati il cartellino non entra nel riquadro sul piano, che scende allargandosi (prova a 4 del 19/12/2026:
	# una scritta copriva una carta): si ferma prima del suo bordo
	var limite := INF
	if lato == "sx":
		limite = _bordo_riquadro_3d("sx", dove.y + ANELLO_3D + 8.0) - 8.0
	var r := _ritratto_3d(id, dove, false, CampoTavolo.colore_posto(lato), SCALA_SU_3D if su else 1.0,
			RITRATTO_DX_FINE_3D if lato == "dx" else -1.0, limite, RITRATTO_DX_INIZIO_MIN_3D)
	# Gli effetti nella zona di comando (Radiazioni, Monarca…): di fronte a destra del ritratto, ai lati sotto
	var info := Vector2(r.end.x + 10.0, dove.y + 6.0) if su else Vector2(r.position.x, r.end.y + SOTTO_RITRATTO_3D)
	var coperte := _mano_coperta_3d(id, info, RITRATTO_DX_FINE_3D if lato == "dx" else -1.0)
	if coperte.x > 0.0:
		if su:
			info.x += coperte.x + 10.0
		else:
			info.y += coperte.y + 8.0
	var largo := Schermo.lato() + 1150.0 - info.x if su else r.size.x
	if lato == "sx":
		largo = minf(largo, _bordo_riquadro_3d("sx", info.y + 50.0) - 8.0 - info.x)
	elif lato == "dx":
		var bordo := _bordo_riquadro_3d("dx", info.y + 50.0) + 8.0
		if bordo > info.x:
			largo -= bordo - info.x
			info.x = bordo
	var alto := _segni_effetti_in_fila(id, info, largo)
	if lato == "dx":
		_suggerimento_3d(info.y + alto)


func _mano_coperta_3d(id: int, dove: Vector2, fine_destra := -1.0) -> Vector2:
	var n := tavolo.stato.zona(id, "Hand").size()
	tavolo._posti_mucchi[id]["Hand"] = _centri_giocatore[id]
	if n == 0 or tavolo.stato.eliminato(id):
		return Vector2.ZERO
	var passo := minf(16.0, (MANO_COPERTA_LARGA - COPERTA_3D.x) / maxi(1, n - 1))
	var misura := Vector2(COPERTA_3D.x + passo * (n - 1), COPERTA_3D.y)
	# A destra finisce dove finisce il cartellino: dal lato del tavolo toccherebbe il cimitero
	if fine_destra > 0.0:
		dove.x = fine_destra - misura.x
	tavolo._pezzo("mano_coperta_%d" % id, [n, dove], func() -> void:
		var mano := Control.new()
		mano.name = "mano_coperta_%d" % id
		mano.size = misura
		mano.position = dove
		mano.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for i in n:
			var c := CartaVista.dorso(COPERTA_3D)
			c.position = Vector2(passo * i, 0)
			mano.add_child(c)
		tavolo._livello.add_child(mano)
		tavolo._fisso(mano))
	tavolo._posti_mucchi[id]["Hand"] = dove + misura / 2.0
	return misura


## Sotto il ritratto a destra, come nel mockup: come si vede una carta in grande. Non entra mai nel riquadro
## dell'avversario a destra (il suo bordo scende allargandosi verso il centro dello schermo): se non c'è posto
## (molti effetti sotto il ritratto) non si mostra.
func _suggerimento_3d(y: float) -> void:
	var testo := "Tocca o passa sopra una carta del tavolo per vederla in grande"
	var x := maxf(RITRATTO_DX_FINE_3D - SUGGERIMENTO_3D_LARGO, _bordo_riquadro_3d("dx", y + 60.0) + 8.0)
	var largo := RITRATTO_DX_FINE_3D - x
	if largo < 150.0:
		return
	tavolo._pezzo("suggerimento", [x, y], _rifai_suggerimento_3d.bind(testo, x, y, largo))


func _rifai_suggerimento_3d(testo: String, x: float, y: float, largo: float) -> void:
	var t := tavolo._testo(testo, Stile.TESTO_S, Stile.TAVOLO_TESTO_TENUE)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var alto := Stile.CARATTERE.get_multiline_string_size(testo, HORIZONTAL_ALIGNMENT_CENTER, largo - 24.0,
			Stile.TESTO_S).y + 8.0
	var fondo := Piano3D.pannello_scuro(Rect2(x, y, largo, alto), Color.TRANSPARENT, 0.7, 12, false)
	fondo.name = "suggerimento_3d"
	tavolo._livello.add_child(fondo)
	t.position = Vector2(12, 4)
	t.size = Vector2(largo - 24.0, alto - 8.0)
	fondo.add_child(t)
	tavolo._fisso(fondo)


## Dove sta sullo schermo, all'altezza «y», il bordo esterno del riquadro di un avversario ai lati (il bordo verso
## il legno del tavolo): sul piano è una retta, e la prospettiva la lascia retta.
static func _bordo_riquadro_3d(lato: String, y: float) -> float:
	var r: Rect2 = CampoTavolo.RIQUADRO_3D_SX if lato == "sx" else CampoTavolo.RIQUADRO_3D_DX
	var x_piano := r.position.x if lato == "sx" else r.end.x
	var a := Piano3D.sullo_schermo(Vector2(x_piano, r.position.y))
	var b := Piano3D.sullo_schermo(Vector2(x_piano, r.end.y))
	return lerpf(a.x, b.x, clampf((y - a.y) / (b.y - a.y), 0.0, 1.0))


## Il tuo lato sopra il tavolo 3D, in basso a sinistra: il tuo ritratto grande con la vita e il cartellino con
## comandante, tassa e danni da comandante. Zona di comando e pile stanno nel tuo riquadro sul piano.
func _pannello_mio_3d(io: int) -> Rect2:
	var r := _ritratto_3d(io, MIO_RITRATTO_3D, true, Stile.GIOCATORE_TU)
	_segni_effetti_in_fila(io, Vector2(r.position.x, r.end.y + 6.0), r.size.x)
	return r


## «Nome · Tassa N» in «largo» punti: se non ci sta si accorcia il nome, mai la tassa.
static func _con_tassa(nome: String, tassa: String, largo: float, taglia: int) -> String:
	var corto := nome
	var testo := nome + tassa
	while corto.length() > 3 and Stile.CARATTERE.get_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, -1, taglia).x + 1.0 > largo:
		corto = corto.left(-1).strip_edges()
		testo = corto + "…" + tassa
	return testo


## Ritratto del tavolo 3D, con le misure del mockup: un anello con l'illustrazione del comandante (o le iniziali
## su un fondo del colore del posto), il disco della vita sull'angolo e accanto un cartellino scuro largo quanto le
## sue righe: nome, comandante e tassa, mano ed esilio (per te: comandante e tassa, l'esilio se c'è), i danni da
## comandante se ci sono. L'anello è d'ottone; di turno prende il colore del posto, con la luce. Rosa se lo puoi scegliere o
## attaccare. Un clic su anello o cartellino sceglie il giocatore.
## «scala»: il ritratto di fronte è più piccolo (0,82 nel mockup). «fine_destra»: dove finisce il cartellino
## (l'avversario a destra sta allineato al bordo destro). «limite»: il cartellino non va oltre questa x.
## Dice il rettangolo occupato da anello, disco e cartellino.
func _ritratto_3d(id: int, dove: Vector2, grande: bool, colore: Color, scala := 1.0, fine_destra := -1.0,
		limite := INF, inizio_min := -INF) -> Rect2:
	var sono_io := id == tavolo._basso and not tavolo.stato.miei.is_empty()
	# (chi è appena stato eliminato lo diventa quando il colpo arriva)
	var fuori := tavolo.stato.eliminato(id) and not tavolo._colpi.aspetta_giocatore(id)
	var d := (MIO_ANELLO_3D if grande else ANELLO_3D) * scala
	var dv := (MIO_VITA_3D if grande else VITA_3D) * scala
	var piccolo := scala < 1.0
	# Le righe del cartellino
	var taglia_nome := Stile.TAVOLO_NOME_MIO if grande else (Stile.TESTO_M if piccolo else Stile.TAVOLO_NOME)
	var taglia_riga := Stile.TESTO_S if piccolo else Stile.TESTO_M
	var nome_testo := "Tu" if sono_io else TestiTavolo._parola(tavolo.stato.giocatore(id).get("Name"), "Giocatore %d" % id)
	var righe: Array = []
	var riga_comandante := PackedStringArray()
	if fuori:
		righe.append(["Hai perso" if sono_io else "Eliminato", Stile.TAVOLO_TESTO_TENUE])
	else:
		var comandanti := tavolo.stato.comandanti(id)
		if not comandanti.is_empty():
			var c0 := int(comandanti[0])
			var nome_c := TestiTavolo._parola(tavolo.stato.stato_carta(c0).get("Name"), "Comandante").get_slice(",", 0)
			riga_comandante = [nome_c, " · Tassa %d" % tavolo.stato.tassa_comandante(id, c0)]
			righe.append(["".join(riga_comandante), Stile.TAVOLO_TESTO_TENUE])
		# L'esilio sta qui e non nella casella delle pile (mockup): se c'è qualcosa la scritta è d'ottone e con un
		# clic si sfogliano le carte esiliate, gialla se ne puoi giocare una. Per te solo quando c'è qualcosa: la tua mano la vedi già.
		var esilio := tavolo.stato.zona(id, "Exile").size()
		var testo_esilio := "Esilio %d" % esilio
		var colore_esilio := Stile.TAVOLO_TESTO_TENUE
		if esilio > 0:
			colore_esilio = Stile.OTTONE_CHIARO if tavolo.zone.giocabili(id, "Exile").is_empty() else Stile.GIOCABILE
		if not grande:
			righe.append(["Mano %d · " % tavolo.stato.zona(id, "Hand").size(), Stile.TAVOLO_TESTO_TENUE, testo_esilio,
					colore_esilio])
		elif esilio > 0:
			righe.append(["", Stile.TAVOLO_TESTO_TENUE, testo_esilio, colore_esilio])
		var danni := _danni_ricevuti_3d(id)
		if danni != "":
			righe.append([danni, Stile.TAVOLO_DANNO])
	var pad_sx := (12.0 if grande else 28.0) * scala
	var pad := 12.0 * scala
	var largo_testo := Stile.TITOLO.get_string_size(nome_testo, HORIZONTAL_ALIGNMENT_LEFT, -1, taglia_nome).x
	for riga in righe:
		largo_testo = maxf(largo_testo, Stile.CARATTERE.get_string_size(String(riga[0]) + String(riga[2] if riga.size() > 2 else ""),
				HORIZONTAL_ALIGNMENT_LEFT, -1, taglia_riga).x)
	var alto_nome := Stile.TITOLO.get_height(taglia_nome)
	var alto_riga := Stile.CARATTERE.get_height(taglia_riga)
	var stacco := 3.0 if grande else 2.0
	var cart_misura := Vector2(pad_sx + ceilf(largo_testo) + 2.0 + pad,
			6.0 * scala * 2.0 + alto_nome + righe.size() * (alto_riga + stacco))
	var x_cart_dopo_anello := d + (22.0 * scala if grande else 0.0)
	if fine_destra > 0.0:
		cart_misura.x = minf(cart_misura.x, fine_destra - x_cart_dopo_anello - inizio_min)
		dove.x = fine_destra - cart_misura.x - x_cart_dopo_anello
	# Il cartellino è centrato sull'anello: se è più alto (il ritratto di fronte, sul bordo alto) tutto scende
	# quanto basta a non uscire dallo schermo
	dove.y += maxf(0.0, 2.0 - (dove.y + d / 2.0 - cart_misura.y / 2.0))
	var centro := dove + Vector2(d, d) / 2.0
	_centri_giocatore[id] = centro
	_diametri[id] = d
	var r_cart := Rect2(Vector2(dove.x + x_cart_dopo_anello, centro.y - cart_misura.y / 2.0), cart_misura)
	if r_cart.end.x > limite:
		r_cart.size.x = maxf(limite - r_cart.position.x, pad_sx + 40.0)
	# Se il cartellino è stretto si accorcia il nome del comandante: la tassa si legge sempre
	if not riga_comandante.is_empty():
		righe[0][0] = _con_tassa(riga_comandante[0], riga_comandante[1], r_cart.size.x - pad_sx - pad, taglia_riga)
	var segno := _segno_giocatore(id, grande)
	var di_turno := TestiTavolo._numero(tavolo.stato.partita().get("PlayerTurn"), -1) == id and not fuori
	var comandanti_tutti := tavolo.stato.comandanti(id)
	var arte: Texture2D = null
	if not comandanti_tutti.is_empty() and CartaVista.illustrazioni != null:
		arte = CartaVista.illustrazioni.trama(TestiTavolo._parola(tavolo.stato.stato_carta(int(comandanti_tutti[0])).get("Scryfall")))
	tavolo.voli._cambio_vita(id, TestiTavolo._numero(tavolo.stato.giocatore(id).get("Life")))
	var vita_ora := _vita(id)
	var danni_ricevuti := "" if fuori else _danni_ricevuti_3d(id)
	# Tutto quello da cui dipende il ritratto (vedi riuso.gd). Mentre la vita è rossa (_vita_rossa) si rifà ogni volta.
	var chiave: Array = [dove, grande, colore, scala, r_cart, nome_testo, righe.hash(), segno.get("brilla", false), segno["cerchio"],
			segno["spunta"], di_turno, fuori, vita_ora, danni_ricevuti, tavolo.combattimento._danno_in_arrivo(id), tavolo.stato.zona(id, "Exile").size(),
			tavolo.stato.miei.is_empty(), arte.get_instance_id() if arte != null else 0, tavolo._posti_mucchi.has(id)]
	var nome_pezzo := "ritratto_%d" % id
	if Time.get_ticks_msec() < int(tavolo.voli._scossa_fino.get(id, 0)):
		tavolo._riuso.lascia(nome_pezzo)
	else:
		var pezzo := tavolo._riuso.prendi(nome_pezzo, chiave, tavolo._livello)
		if not pezzo.is_empty():
			tavolo._scritte.append(pezzo["area"])
			if tavolo._posti_mucchi.has(id):
				tavolo._posti_mucchi[id]["Exile"] = pezzo["esilio"]
			return pezzo["tutto"]
	var da := tavolo._livello.get_child_count()
	if di_turno:
		tavolo._livello.add_child(Piano3D.luce_tonda(centro, d, Color(colore, 0.8), 24.0 * scala if not grande else 26.0))
	if segno.get("brilla", false):
		tavolo._livello.add_child(Piano3D.luce_tonda(centro, d, Color(Stile.ROSA, 0.7), 12.0))
	var cart := Piano3D.pannello_scuro(r_cart, Stile.TAVOLO_FILO, 0.78, 6, false)
	tavolo._livello.add_child(cart)
	var nome := tavolo._testo(nome_testo, taglia_nome, Stile.TAVOLO_TESTO_FORTE)
	nome.add_theme_font_override("font", Stile.TITOLO)
	nome.clip_text = true
	nome.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nome.position = Vector2(pad_sx, 6.0 * scala)
	nome.size = Vector2(r_cart.size.x - pad_sx - pad, alto_nome)
	cart.add_child(nome)
	var y := 6.0 * scala + alto_nome + stacco
	var esilio_dove := Rect2()  # la scritta «Esilio N» nel cartellino, se c'è
	for riga in righe:
		var t := tavolo._testo(String(riga[0]), taglia_riga, riga[1])
		t.clip_text = true
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t.position = Vector2(pad_sx, y)
		t.size = Vector2(r_cart.size.x - pad_sx - pad, alto_riga)
		cart.add_child(t)
		if riga.size() > 2:
			var prima := Stile.CARATTERE.get_string_size(String(riga[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, taglia_riga).x
			var t2 := tavolo._testo(String(riga[2]), taglia_riga, riga[3])
			t2.clip_text = true
			t2.position = Vector2(pad_sx + prima, y)
			t2.size = Vector2(maxf(0.0, r_cart.size.x - pad_sx - pad - prima), alto_riga)
			cart.add_child(t2)
			esilio_dove = Rect2(r_cart.position + t2.position, t2.size)
		y += alto_riga + stacco
	if danni_ricevuti != "":
		cart.tooltip_text = danni_ricevuti + "\nUn giocatore perde se riceve 21 danni dallo stesso comandante."
	# L'anello: l'illustrazione del comandante ritagliata nel cerchio, sopra il bordo
	var bordo := colore if di_turno else Stile.OTTONE
	var spessore := 4 if grande else 3
	var dentro := Piano3D.tondo(centro, d - spessore * 2.0, colore.darkened(0.64), colore.darkened(0.64), 0)
	dentro.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	tavolo._livello.add_child(dentro)
	if arte != null:
		var immagine := TextureRect.new()
		Illustrazioni.metti(immagine, arte)
		immagine.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		immagine.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		immagine.size = dentro.size
		immagine.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dentro.add_child(immagine)
	else:
		# Come nel mockup le iniziali stanno un po' in alto a sinistra, lontane dal disco della vita
		var sigla := tavolo._testo(TestiTavolo.sigla_giocatore(nome_testo, sono_io),
				Stile.TAVOLO_SIGLA_MIA if grande else (Stile.TESTO_L if piccolo else Stile.TAVOLO_SIGLA),
				Stile.TAVOLO_TESTO_FORTE)
		sigla.add_theme_font_override("font", Stile.TITOLO_NERO)
		sigla.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sigla.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sigla.position = Vector2(-1.0, -1.0) * (0.0 if grande else 5.0 * scala)
		sigla.size = dentro.size
		dentro.add_child(sigla)
	if fuori:
		dentro.modulate = Color(Stile.BIANCO, 0.45)
	var anello := Piano3D.tondo(centro, d, Color.TRANSPARENT, bordo, spessore)
	(anello.get_theme_stylebox("panel") as StyleBoxFlat).draw_center = false
	tavolo._livello.add_child(anello)
	if segno["cerchio"]:
		var rosa := Piano3D.tondo(centro, d + 10.0, Color.TRANSPARENT, Stile.ROSA, 5 if segno["spunta"] else 3)
		(rosa.get_theme_stylebox("panel") as StyleBoxFlat).draw_center = false
		(rosa.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = 0
		tavolo._livello.add_child(rosa)
	# Il disco della vita, sporgente sull'angolo in basso a destra dell'anello (mockup: 22 e 10 punti fuori)
	var fuori_x := (20.0 if grande else 22.0) * scala
	var fuori_y := (6.0 if grande else 10.0) * scala
	var r_vita := Rect2(dove + Vector2(d + fuori_x - dv, d + fuori_y - dv), Vector2(dv, dv))
	var disco := Piano3D.tondo(r_vita.get_center(), dv, Stile.TAVOLO_INCHIOSTRO, Stile.OTTONE, 3 if grande else 2)
	tavolo._livello.add_child(disco)
	var scossa := tavolo.voli._vita_rossa(id, disco.get_theme_stylebox("panel") as StyleBoxFlat)
	var numero := tavolo._testo("—" if fuori else str(vita_ora),
			Stile.TAVOLO_VITA_MIA if grande else (Stile.TESTO_L if piccolo else Stile.TAVOLO_SIGLA),
			Stile.TAVOLO_DANNO if scossa else Stile.TAVOLO_TESTO_FORTE)
	numero.add_theme_font_override("font", Stile.TITOLO_NERO)
	numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	numero.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	numero.size = disco.size
	disco.add_child(numero)
	_numeri_vita[id] = numero
	# Tutto il ritratto si clicca: bersaglio o difensore da attaccare
	var tutto := Rect2(dove, Vector2(d, d)).merge(r_cart).merge(r_vita)
	var area := Control.new()
	area.position = tutto.position
	area.size = tutto.size
	if not tavolo.stato.miei.is_empty():
		area.mouse_filter = Control.MOUSE_FILTER_STOP
		area.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		area.gui_input.connect(tavolo._su_clic.bind(tavolo._clic_giocatore.bind(id)))
		area.tooltip_text = cart.tooltip_text
	else:
		area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tavolo._livello.add_child(area)
	tavolo._fisso(area)
	# L'esilio: le carte volano qui, e con un clic sulla scritta (sopra l'area del giocatore) si sfoglia.
	# Non quando il giocatore è una scelta valida: allora il clic sul cartellino sceglie lui.
	if tavolo._posti_mucchi.has(id):
		tavolo._posti_mucchi[id]["Exile"] = esilio_dove.position if esilio_dove.has_area() else centro
	if esilio_dove.has_area() and not tavolo.stato.zona(id, "Exile").is_empty() and not segno["cerchio"]:
		var apri := Control.new()
		apri.name = "esilio_%d" % id
		apri.position = esilio_dove.position
		apri.size = esilio_dove.size
		apri.mouse_filter = Control.MOUSE_FILTER_STOP
		apri.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		apri.tooltip_text = "Esilio: %d. Clic per sfogliare" % tavolo.stato.zona(id, "Exile").size()
		apri.gui_input.connect(tavolo._su_clic.bind(tavolo.zone.apri.bind(id, "Exile")))
		if not tavolo.zone.giocabili(id, "Exile").is_empty():
			# Puoi giocare una carta esiliata: lo stesso giallo delle carte in mano, attorno alla scritta
			var scritta := Stile.CARATTERE.get_string_size("Esilio %d" % tavolo.stato.zona(id, "Exile").size(),
					HORIZONTAL_ALIGNMENT_LEFT, -1, taglia_riga)
			var segno_giallo := Rect2(Vector2.ZERO, scritta).grow_individual(5, 1, 5, 1)
			apri.add_child(Piano3D.luce_attorno(segno_giallo, Color(Stile.GIOCABILE, 0.7), 8.0))
			var bordo_giallo := Piano3D.pannello_scuro(segno_giallo, Stile.GIOCABILE, 0.0, Stile.RAGGIO_CARTA, false)
			(bordo_giallo.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(2)
			bordo_giallo.mouse_filter = Control.MOUSE_FILTER_IGNORE
			apri.add_child(bordo_giallo)
		tavolo._livello.add_child(apri)
	# Appena sotto l'anello e il disco della vita («40» e «−2 in arrivo» si leggono insieme): sopra l'anello copriva il
	# nome del ritratto di fronte (sul bordo alto) e il pulsante «Menu», accanto al disco la scritta non ci sta.
	tavolo.combattimento._segno_danno_in_arrivo(id, Vector2((dove.x + r_vita.end.x) / 2.0, r_vita.end.y - 6.0))
	# Non si riguarda l'orologio: se la scossa finisse proprio mentre si disegna, il ritratto rosso resterebbe da parte
	# e la vita rimarrebbe rossa fino al prossimo cambiamento (Issue #143)
	if not scossa:
		var nuovo := tavolo._riuso.tieni(nome_pezzo, chiave, tavolo._livello, da)
		nuovo["area"] = area
		nuovo["tutto"] = tutto
		nuovo["esilio"] = esilio_dove.position if esilio_dove.has_area() else centro
	return tutto


## I danni da comandante ricevuti, come nel mockup: «12 danni da comandante (Lathliss)»; da più comandanti
## «12 danni da comandante (Lathliss), 4 (Yuriko)». Vuoto se nessuno.
func _danni_ricevuti_3d(id: int) -> String:
	if not tavolo.stato.e_commander():
		return ""
	var parti: Array = []
	var per := tavolo.stato.danni_da_comandante_per(id)
	for colpevole in per:
		if int(per[colpevole]) <= 0:
			continue
		var suoi := tavolo.stato.comandanti(int(colpevole))
		var chi := tavolo._nome_breve(int(colpevole))
		if not suoi.is_empty():
			chi = TestiTavolo._parola(tavolo.stato.stato_carta(int(suoi[0])).get("Name"), chi).get_slice(",", 0)
		parti.append(("%d danni da comandante (%s)" if parti.is_empty() else "%d (%s)") % [int(per[colpevole]), chi])
	return ", ".join(parti)


## Gli stessi segnalini in fila da sinistra a destra, dentro una colonna larga «largo» (quella del cartellino): va a capo se non ci stanno. Dice quanto spazio in altezza hanno preso.
func _segni_effetti_in_fila(id: int, dove: Vector2, largo: float) -> float:
	var x := 0.0
	var y := 0.0
	var presi := false
	for segno in _effetti_di(id):
		var pillola := _pillola_effetto(segno)
		var larga := Pezzi.larghezza(pillola.text, Stile.TESTO_XS) + 12.0
		if x > 0.0 and x + larga > largo:
			x = 0.0
			y += 22.0
		pillola.position = dove + Vector2(x, y)
		x += larga + 4.0
		presi = true
	return y + 24.0 if presi else 0.0


## Le carte della zona di comando che non sono comandanti, con nome breve e spiegazione.
func _effetti_di(id: int) -> Array:
	var comandanti := tavolo.stato.comandanti(id)
	var r: Array = []
	for c in tavolo.stato.zona(id, "Command"):
		if int(c) in comandanti:
			continue
		var segno := TestiTavolo.descrizione_effetto(tavolo.stato.stato_carta(int(c)))
		if segno.get("tipo") == "radiazioni":
			var quanti := TestiTavolo.conta_segnalini(tavolo.stato.giocatore(id).get("Counters"), "RAD")
			segno["nome"] = "Radiazioni %d" % quanti
			segno["spiegazione"] += "\nOra: %d segnalini radiazione." % quanti
		if not segno.is_empty():
			r.append(segno)
	return r


func _pillola_effetto(segno: Dictionary) -> Label:
	var pillola := Label.new()
	pillola.text = segno["nome"]
	pillola.add_theme_font_size_override("font_size", Stile.TESTO_XS)
	pillola.add_theme_color_override("font_color", Stile.OTTONE_CHIARO)
	# Scura con il filo d'ottone, come i cartellini dei ritratti
	var st := StyleBoxFlat.new()
	st.bg_color = Stile.TAVOLO_PANNELLO
	st.border_color = Stile.OTTONE_SPENTO
	st.set_border_width_all(1)
	st.set_corner_radius_all(Stile.RAGGIO_CARTA)
	st.shadow_color = Color(Stile.OMBRA, 0.55)
	st.shadow_offset = Vector2(1, 2)
	st.shadow_size = 1
	st.content_margin_left = 6
	st.content_margin_right = 6
	pillola.add_theme_stylebox_override("normal", st)
	pillola.tooltip_text = segno["spiegazione"]
	pillola.mouse_filter = Control.MOUSE_FILTER_STOP
	tavolo._livello.add_child(pillola)
	_segni_effetti_visti += 1
	return pillola


## Che segno ha il ritratto: acceso con la priorità, cerchiato se lo puoi scegliere, con la spunta
## se è scelto; a più giocatori, mentre dichiari gli attacchi, cerchiati tutti quelli che puoi attaccare.
func _segno_giocatore(id: int, sono_io: bool) -> Dictionary:
	# Prova a 4 del 13/12/2026: mentre dichiari gli attacchi IA 3 era gialla. Forge aggiorna «HasPriority» solo
	# quando passa la priorità, e durante le dichiarazioni nessuno ce l'ha: restava a chi l'aveva passata per
	# ultimo. Se il motore aspetta te, nessun avversario sta agendo.
	var priorita: bool = tavolo.stato.giocatore(id).get("HasPriority") == true and (sono_io or not tavolo.stato.tocca_a_me())
	var segno := {"priorita": priorita, "cerchio": false, "spunta": false}
	if tavolo.stato.giocatore_in_selezione("bersagli", id):
		segno["cerchio"] = true
	elif tavolo._a_piu and tavolo.combattimento._in_dichiarazione_attacchi() and not sono_io and not tavolo.stato.eliminato(id):
		# Nessuna preselezione del difensore (seconda prova del 10/12/2026): cerchiati tutti quelli attaccabili
		segno["cerchio"] = true
		segno["brilla"] = not (tavolo.combattimento._attaccanti_scelti.is_empty() and tavolo.combattimento._richiamate.is_empty())
		_anelli_di_attacco += 1
	elif tavolo.stato.giocatore_in_selezione("scelte", id):
		segno["cerchio"] = true
		segno["spunta"] = true
	return segno
