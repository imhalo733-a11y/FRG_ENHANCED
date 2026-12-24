## Il piano del tavolo in 3D (Issue #114, mockup approvato docs/mockup/tavolo-3d.dc.html).
##
## Il tavolo è una scena 3D vera: una telecamera inclinata guarda un piano su cui sono disegnati feltro,
## riquadri e carte. Il disegno del piano è interfaccia 2D normale (le carte di carta_vista.gd), fatta in un
## SubViewport che diventa la trama del piano: così clic, ingrandimento e frecce restano quelli di sempre.
##
## Coordinate:
##   - schermo: i punti della finestra del client, alta 900 e larga da 1440 in su (schermo.gd);
##   - piano: i punti del disegno del piano, da (0, 0) in alto a sinistra a MISURA in basso a destra.
## La prospettiva è quella del mockup (CSS «perspective: 1600px», «rotateX(36deg)» attorno al bordo basso del
## piano): sullo_schermo() e sul_piano() la calcolano a mano, e la telecamera di Godot è messa in modo da
## disegnare esattamente la stessa cosa (la prova del client lo controlla). Il clic sullo schermo diventa un
## clic nel punto del piano.
##
## Questo nodo copre lo schermo, sotto l'interfaccia: disegna la stanza, la scena 3D e, quando il mouse non è
## su un pannello dell'interfaccia, passa mouse e clic al disegno del piano.
class_name Piano3D
extends Control

static var SCHERMO: Vector2:
	get:
		return Vector2(Schermo.largo, Schermo.BASE.y)
## Inclinazione del piano, in gradi (mockup: rotateX(36deg)).
const INCLINAZIONE := 36.0
## Distanza dell'occhio dallo schermo, in punti (mockup: perspective 1600px).
const DISTANZA := 1600.0
## Il punto dello schermo verso cui fugge il tavolo (mockup: perspective-origin 50% 40%).
static var FUGA: Vector2:
	get:
		return Vector2(BORDO_VICINO.x + MISURA.x / 2.0, 360)
## Il disegno del piano, in punti del piano (il mockup largo 1500 riportato ai 1440 punti del client).
static var MISURA: Vector2:
	get:
		return Vector2(1350.0 + Schermo.extra(), 1000)
## Il bordo vicino del piano sullo schermo: x del suo angolo sinistro, y (resta fermo quando il piano si inclina).
const BORDO_VICINO := Vector2(45, 770)
## Il legno attorno al panno, in punti del piano.
const LEGNO := 27.0
## Il punto del piano dove finisce il mouse quando esce dal piano (sopra un pannello): lontano da ogni carta.
const FUORI := Vector2(-100000, -100000)
## Pixel dello schermo per punto oltre i quali non si sale (4,8 = uno schermo 8K).
const SCALA_MASSIMA := 4.8
## Su uno schermo più piccolo del disegno (1366×768) la scena 3D ha meno pixel del disegno: è più leggera e arriva
## comunque sullo schermo senza essere rimpicciolita.
const SCALA_MINIMA := 0.5
## Pixel della trama del piano per punto, almeno (è la misura di uno schermo QHD).
const TRAMA_MINIMA := 2.0

## Il disegno del piano che cambia a ogni ridisegno: i controlli figli usano i punti del piano.
var radice: Control
var _caduti: Control  # le creature appena morte, ferme al loro posto finché non volano via (saluta)
var _fondo: Control  # legno e panno
var _vista_fondo: SubViewport  # dove legno e panno si dipingono una volta sola
var _fondo_pronto: TextureRect  # quel dipinto, copiato in fondo al piano
var _vista_piano: SubViewport
var _vista_3d: SubViewport
var _immagine: TextureRect
var _stanza: TextureRect
var _telecamera: Camera3D
var _tavola: MeshInstance3D
var _scala_piano := 1.0  # pixel della trama del piano per punto del piano
var _sveglio_fino_ms := 0  # fino a quando il piano si ridisegna
var _sopra_prima: Array = []  # che cosa c'era sul piano all'ultimo ridisegno (sveglia_se_cambiato)
var _sveglio_alle_ms := 0  # quando è stata l'ultima sveglia
var _sveglio_da_disegno := 0  # quanti fotogrammi erano già disegnati all'ultima sveglia
var _acceso := false  # il prossimo fotogramma ridipinge il piano
var _animazioni: Array = []  # le animazioni in corso sul piano (segui)
var _mouse_piano := FUORI  # ultimo punto del piano passato al disegno


func _init() -> void:
	name = "Piano3D"
	size = SCHERMO
	mouse_filter = Control.MOUSE_FILTER_STOP

	# La stanza: scura ai bordi, una luce calda dietro il lato lontano del tavolo
	var stanza := TextureRect.new()
	_stanza = stanza
	var luce := GradientTexture2D.new()
	luce.fill = GradientTexture2D.FILL_RADIAL
	luce.fill_from = Vector2(0.5, 0.18)
	luce.fill_to = Vector2(1.05, 1.0)
	var g := Gradient.new()
	g.set_color(0, Stile.TAVOLO_SFONDO_CENTRO)
	g.set_color(1, Stile.TAVOLO_SFONDO)
	luce.gradient = g
	stanza.texture = luce
	stanza.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stanza.stretch_mode = TextureRect.STRETCH_SCALE
	stanza.size = SCHERMO
	stanza.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stanza)

	_vista_piano = SubViewport.new()
	_vista_piano.name = "VistaPiano"
	_vista_piano.transparent_bg = true
	_vista_piano.disable_3d = true
	_vista_piano.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_prepara_fondo()
	add_child(_vista_piano)
	radice = Control.new()
	radice.name = "Radice"
	radice.size = MISURA
	radice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vista_piano.add_child(radice)
	_caduti = Control.new()
	_caduti.name = "Caduti"
	_caduti.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vista_piano.add_child(_caduti)

	_vista_3d = SubViewport.new()
	_vista_3d.name = "Vista3D"
	_vista_3d.own_world_3d = true
	_vista_3d.transparent_bg = true
	_vista_3d.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vista_3d.msaa_3d = Viewport.MSAA_4X
	_vista_3d.gui_disable_input = true
	add_child(_vista_3d)

	_telecamera = Camera3D.new()
	_telecamera.projection = Camera3D.PROJECTION_FRUSTUM
	_telecamera.keep_aspect = Camera3D.KEEP_HEIGHT
	_telecamera.near = 10.0
	_telecamera.far = 20000.0
	# Unità della scena = punti dello schermo; asse y verso l'alto (sullo schermo è verso il basso)
	_punta_telecamera()
	_telecamera.current = true
	_vista_3d.add_child(_telecamera)

	_tavola = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = MISURA
	_tavola.mesh = quad
	var materiale := StandardMaterial3D.new()
	# Senza luci: i colori del disegno (e le illustrazioni di Scryfall, che non si scuriscono) restano quelli veri
	materiale.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	materiale.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	materiale.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	materiale.albedo_texture = _vista_piano.get_texture()
	_tavola.material_override = materiale
	_tavola.transform = trasformazione_tavola()
	_vista_3d.add_child(_tavola)

	_immagine = TextureRect.new()
	_immagine.texture = _vista_3d.get_texture()
	_immagine.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_immagine.stretch_mode = TextureRect.STRETCH_SCALE
	_immagine.size = SCHERMO
	_immagine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_immagine)


func _ready() -> void:
	get_viewport().size_changed.connect(_adatta_risoluzione)
	_adatta_risoluzione()
	_disegna_se_visibile()


## Copia i pixel come sono, trasparenza compresa: mescolarli con il vuoto sotto cambierebbe i bordi sfumati del legno.
const COPIA := "shader_type canvas_item;\nrender_mode unshaded, blend_disabled;\nvoid fragment() {\n\tCOLOR = texture(TEXTURE, UV);\n}\n"


## Legno e panno non cambiano mai, ma coprono tutto il piano a strati: ridipinti con le carte costavano più delle carte
## stesse. Si dipingono una volta in una vista loro e il piano ne copia i pixel, identici (23/12/2026).
## La vista sta prima di quella del piano: Godot dipinge le viste sorelle in ordine, nello stesso fotogramma.
func _prepara_fondo() -> void:
	_vista_fondo = SubViewport.new()
	_vista_fondo.name = "VistaFondo"
	_vista_fondo.transparent_bg = true
	_vista_fondo.disable_3d = true
	_vista_fondo.gui_disable_input = true
	_vista_fondo.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_vista_fondo)
	_fondo = _legno_e_panno()
	_vista_fondo.add_child(_fondo)
	_fondo_pronto = TextureRect.new()
	_fondo_pronto.name = "FondoPronto"
	_fondo_pronto.texture = _vista_fondo.get_texture()
	_fondo_pronto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fondo_pronto.stretch_mode = TextureRect.STRETCH_SCALE
	_fondo_pronto.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fondo_pronto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var copia := ShaderMaterial.new()
	copia.shader = Shader.new()
	copia.shader.code = COPIA
	_fondo_pronto.material = copia
	_vista_piano.add_child(_fondo_pronto)


func _punta_telecamera() -> void:
	_telecamera.position = Vector3(FUGA.x, -FUGA.y, DISTANZA)
	_telecamera.size = SCHERMO.y * _telecamera.near / DISTANZA
	_telecamera.frustum_offset = Vector2(SCHERMO.x / 2.0 - FUGA.x, FUGA.y - SCHERMO.y / 2.0) * _telecamera.near / DISTANZA


## La finestra ha cambiato forma (Schermo.largo): stanza, legno, panno, telecamera e trame alla larghezza nuova. Le
## carte e i riquadri li rimette a posto il ridisegno del tavolo.
func cambia_larghezza() -> void:
	size = SCHERMO
	_stanza.size = SCHERMO
	_immagine.size = SCHERMO
	radice.size = MISURA
	_vista_fondo.remove_child(_fondo)
	_fondo.queue_free()
	_fondo = _legno_e_panno()
	_vista_fondo.add_child(_fondo)
	(_tavola.mesh as QuadMesh).size = MISURA
	_tavola.transform = trasformazione_tavola()
	_punta_telecamera()
	_adatta_risoluzione()


## Dove sta il piano nella scena 3D: il centro del disegno, inclinato attorno al bordo vicino.
static func trasformazione_tavola() -> Transform3D:
	var a := deg_to_rad(INCLINAZIONE)
	var meta := MISURA.y / 2.0
	return Transform3D(Basis(Vector3.RIGHT, -a),
			Vector3(BORDO_VICINO.x + MISURA.x / 2.0, -(BORDO_VICINO.y - meta * cos(a)), -meta * sin(a)))


## Il bordo di legno e il panno con il filo d'ottone, come nel mockup.
static func _legno_e_panno() -> Control:
	var c := Control.new()
	c.name = "Fondo"
	c.size = MISURA
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var legno := Panel.new()
	var sl := StyleBoxFlat.new()
	sl.bg_color = Stile.TAVOLO_LEGNO
	sl.border_color = Stile.TAVOLO_LEGNO_FILO
	sl.set_border_width_all(3)
	sl.set_corner_radius_all(Stile.RAGGIO_TAVOLO)
	legno.add_theme_stylebox_override("panel", sl)
	legno.size = MISURA
	legno.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(legno)
	var panno := Panel.new()
	var sp := StyleBoxFlat.new()
	sp.bg_color = Stile.FELTRO
	sp.border_color = Color(Stile.OTTONE, 0.85)
	sp.set_border_width_all(2)
	sp.set_corner_radius_all(Stile.RAGGIO_FELTRO)
	sp.anti_aliasing_size = 1.5
	panno.add_theme_stylebox_override("panel", sp)
	panno.position = Vector2(LEGNO, LEGNO)
	panno.size = MISURA - Vector2(LEGNO, LEGNO) * 2.0
	panno.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panno.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	c.add_child(panno)
	# La luce sul panno: più chiara al centro, sfuma verso i bordi
	var luce := TextureRect.new()
	var t := GradientTexture2D.new()
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.55)
	t.fill_to = Vector2(1.0, 1.05)
	var g := Gradient.new()
	g.set_color(0, Stile.FELTRO_LUCE)
	g.set_color(1, Color(Stile.FELTRO_LUCE, 0.0))
	t.gradient = g
	luce.texture = t
	luce.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	luce.stretch_mode = TextureRect.STRETCH_SCALE
	luce.size = panno.size
	luce.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panno.add_child(luce)
	return c


## La scena 3D si disegna con i pixel veri della finestra, a qualunque risoluzione (così l'immagine arriva sullo
## schermo senza essere ingrandita né rimpicciolita).
func _adatta_risoluzione() -> void:
	if DisplayServer.get_name() == "headless":
		_imposta_scala(1.0, 1.0)
		return
	var visibile := get_viewport().get_visible_rect().size
	var reale := Vector2(get_window().size)
	var scala := clampf(minf(reale.x / visibile.x, reale.y / visibile.y), SCALA_MINIMA, SCALA_MASSIMA)
	_imposta_scala(scala, scala_trama(scala))
	# Esattamente i pixel della finestra: la larghezza in punti è arrotondata (1743 e non 1743,8), e un'immagine più
	# stretta di un solo pixel verrebbe allargata, cioè sfocata
	if scala > SCALA_MINIMA and scala < SCALA_MASSIMA:
		_vista_3d.size = Vector2i((SCHERMO * get_viewport().get_final_transform().get_scale()).round())


## Quanti pixel ha la trama del piano per ogni punto, quando lo schermo ne ha «scala»: un quarto in più, perché
## l'inclinazione la ricampiona, e mai meno di TRAMA_MINIMA, perché in una finestra piccola le lettere delle carte
## sono alte pochi pixel e si impasterebbero. Mai più del doppio dello schermo: rimpicciolita di più la trama perde
## righe a caso e le scritte lontane escono sgranate (1366×768, prova del responsabile del 23/12/2026).
static func scala_trama(scala: float) -> float:
	return maxf(scala * 1.25, minf(TRAMA_MINIMA, scala * 2.0))


## «oversampling_override»: in un SubViewport Godot disegna le lettere alla taglia base e poi le ingrandisce con la
## scala del nodo, quindi sfocate (nella finestra principale ci pensa da solo). Così le disegna alla taglia vera.
func _imposta_scala(scala: float, trama: float) -> void:
	_vista_3d.size = Vector2i((SCHERMO * scala).round())
	_scala_piano = trama
	_vista_piano.size = Vector2i((MISURA * trama).round())
	_vista_piano.oversampling_override = trama
	_vista_fondo.size = _vista_piano.size
	_vista_fondo.oversampling_override = trama
	_fondo.scale = Vector2.ONE * trama
	_fondo_pronto.size = Vector2(_vista_piano.size)
	_vista_fondo.render_target_update_mode = SubViewport.UPDATE_ONCE
	radice.scale = Vector2.ONE * trama
	_caduti.scale = Vector2.ONE * trama
	sveglia()


## Per la prova: a ogni risoluzione le lettere del piano sono disegnate alla taglia a cui si vedono, e la trama non
## ha mai meno pixel dello schermo. Rimette tutto com'era. Torna il primo difetto trovato, o "".
func controlla_nitidezza() -> String:
	var difetto := ""
	for scala: float in [0.75, 1.0, 1.2, 1.6, 2.4, 4.8]:
		var trama := scala_trama(scala)
		_imposta_scala(scala, trama)
		if trama < scala:
			difetto = "a scala %.1f la trama del piano ha meno pixel dello schermo (%.2f)" % [scala, trama]
		elif trama > scala * 2.0:
			difetto = "a scala %.1f la trama del piano è troppo grande per lo schermo (%.2f)" % [scala, trama]
		elif not is_equal_approx(_vista_piano.get_oversampling(), radice.scale.x):
			difetto = "a scala %.1f le lettere del piano sono disegnate a %.2f e ingrandite a %.2f" % [scala,
					_vista_piano.get_oversampling(), radice.scale.x]
		if difetto != "":
			break
	_adatta_risoluzione()
	return difetto


# ---------------------------------------------------------------- pezzi del piano (mockup del 19/12/2026)

## Quanto esce la luce attorno a un riquadro acceso, in punti del piano (mockup: 28px).
const LUCE_FUORI := 28.0
## Quanto entra la luce dentro il riquadro acceso (mockup: 34px).
const LUCE_DENTRO := 34.0
## Fila «comando, grimorio-cimitero» in ogni riquadro: la cornice dorata del comandante e la casella delle
## pile, sempre di queste misure per tutti i giocatori (regola del responsabile: aree dello stesso tipo identiche).
const CORNICE_COMANDO := Vector2(108, 124)
const CASELLA_PILE := Vector2(174, 124)
const STACCO_TESTATA := 8.0
const MUCCHIO := Vector2(74, 104)

static var _trama_luce: ImageTexture


## Il riquadro di un giocatore sul panno: bordo sottile del suo colore. Quando è il suo turno il bordo si accende,
## con un filo interno e una luce che sfuma verso il centro del riquadro e appena fuori (richiesta del 19/12/2026:
## «il bordino interno con un po' di luminescenza»).
static func riquadro(r: Rect2, colore: Color, di_turno: bool) -> Control:
	var c := Control.new()
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if di_turno:
		c.add_child(luce_attorno(Rect2(Vector2.ZERO, r.size), Color(colore, 0.5)))
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color(colore, 0.07) if di_turno else Color(Stile.OMBRA, 0.18)
	fondo.border_color = Color(colore, 1.0 if di_turno else 0.28)
	fondo.set_border_width_all(2)
	fondo.set_corner_radius_all(Stile.RAGGIO_RIQUADRO)
	fondo.anti_aliasing_size = 1.2
	c.add_child(_pannello(Rect2(Vector2.ZERO, r.size), fondo))
	if di_turno:
		var filo := StyleBoxFlat.new()
		filo.draw_center = false
		filo.border_color = Color(colore, 0.9)
		filo.set_border_width_all(2)
		filo.set_corner_radius_all(Stile.RAGGIO_RIQUADRO - 2)
		c.add_child(_pannello(Rect2(Vector2(2, 2), r.size - Vector2(4, 4)), filo))
		# La luce che entra: un bordo largo che sfuma fino a sparire verso il centro
		var dentro := StyleBoxFlat.new()
		dentro.draw_center = false
		dentro.border_color = Color(colore, 0.45)
		dentro.set_border_width_all(int(LUCE_DENTRO))
		dentro.border_blend = true
		dentro.set_corner_radius_all(Stile.RAGGIO_RIQUADRO)
		c.add_child(_pannello(Rect2(Vector2.ZERO, r.size), dentro))
	return c


## La casella delle pile (grimorio e cimitero): fondo scuro e bordo tratteggiato d'ottone, come nel mockup.
static func casella(r: Rect2) -> Control:
	var c := Casella.new()
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Il riquadro di chi è attaccato, come nel mockup: bordo tratteggiato arancio, una luce che entra e una che esce.
## Si mette sopra il riquadro normale.
static func sotto_attacco(r: Rect2) -> Control:
	var c := Control.new()
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(luce_attorno(Rect2(Vector2.ZERO, r.size), Color(Stile.COMBATTIMENTO, 0.45), 26.0))
	var dentro := StyleBoxFlat.new()
	dentro.bg_color = Color(Stile.COMBATTIMENTO, 0.06)
	dentro.border_color = Color(Stile.COMBATTIMENTO, 0.3)
	dentro.set_border_width_all(30)
	dentro.border_blend = true
	dentro.set_corner_radius_all(Stile.RAGGIO_RIQUADRO)
	c.add_child(_pannello(Rect2(Vector2.ZERO, r.size), dentro))
	var tratto := Tratteggio.new()
	tratto.size = r.size
	tratto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(tratto)
	return c


## La cornice dorata della zona di comando, con un poco di luce attorno.
static func cornice_comando(r: Rect2) -> Control:
	var c := Control.new()
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(luce_attorno(Rect2(Vector2.ZERO, r.size), Color(Stile.OTTONE_CHIARO, 0.35), 16.0))
	var st := StyleBoxFlat.new()
	st.bg_color = Color(Stile.OTTONE_CHIARO, 0.09)
	st.border_color = Stile.OTTONE_CHIARO
	st.set_border_width_all(3)
	st.set_corner_radius_all(Stile.RAGGIO_ZONA)
	st.anti_aliasing_size = 1.2
	c.add_child(_pannello(Rect2(Vector2.ZERO, r.size), st))
	return c


## Una luce che sfuma verso l'esterno attorno al rettangolo «r» (come «box-shadow: 0 0 28px» del mockup): una trama
## fatta una volta sola e allungata a nove pezzi, colorata con «colore». Con «largo» più corto la trama si
## rimpicciolisce, e con lei l'arrotondamento degli angoli (per la cornice del comandante va bene così).
static func luce_attorno(r: Rect2, colore: Color, largo := LUCE_FUORI) -> Control:
	var luce := NinePatchRect.new()
	luce.texture = _luce()
	var margine := int(LUCE_FUORI) + Stile.RAGGIO_RIQUADRO
	luce.patch_margin_left = margine
	luce.patch_margin_top = margine
	luce.patch_margin_right = margine
	luce.patch_margin_bottom = margine
	var scala := largo / LUCE_FUORI
	luce.scale = Vector2(scala, scala)
	luce.size = (r.size + Vector2(largo, largo) * 2.0) / scala
	luce.position = r.position - Vector2(largo, largo)
	luce.modulate = colore
	luce.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return luce


static func _luce() -> ImageTexture:
	if _trama_luce != null:
		return _trama_luce
	var margine := int(LUCE_FUORI) + Stile.RAGGIO_RIQUADRO
	var lato := margine * 2 + 1
	var img := Image.create(lato, lato, false, Image.FORMAT_RGBA8)
	var dentro := Rect2(LUCE_FUORI, LUCE_FUORI, lato - LUCE_FUORI * 2.0, lato - LUCE_FUORI * 2.0)
	var raggio := float(Stile.RAGGIO_RIQUADRO)
	for y in lato:
		for x in lato:
			# Distanza dal rettangolo arrotondato: 0 sul bordo e dentro, cresce fuori
			var p := Vector2(x + 0.5, y + 0.5)
			var q := Vector2(clampf(p.x, dentro.position.x + raggio, dentro.end.x - raggio),
					clampf(p.y, dentro.position.y + raggio, dentro.end.y - raggio))
			var d := maxf(0.0, p.distance_to(q) - raggio)
			var dentro_rett := p.distance_to(q) <= raggio
			var forza := 0.0 if dentro_rett else pow(clampf(1.0 - d / LUCE_FUORI, 0.0, 1.0), 2.0)
			img.set_pixel(x, y, Color(Stile.BIANCO, forza))
	_trama_luce = ImageTexture.create_from_image(img)
	return _trama_luce


# ---------------------------------------------------------------- pezzi sopra il tavolo (dritti, sullo schermo)

## Un pannello scuro sopra il tavolo (pila, richiesta, cartellini dei giocatori), come nel mockup.
static func pannello_scuro(r: Rect2, bordo: Color, alfa := 0.9, raggio := 10, ombra := true) -> Panel:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(Stile.TAVOLO_PANNELLO, alfa)
	st.border_color = bordo
	st.set_border_width_all(1)
	st.set_corner_radius_all(raggio)
	if ombra:
		st.shadow_color = Color(Stile.OMBRA, 0.6)
		st.shadow_size = 14
		st.shadow_offset = Vector2(0, 8)
	return _pannello(r, st)


## Un cerchio (anello del ritratto, disco della vita): fondo, bordo e un filo scuro attorno.
static func tondo(centro: Vector2, diametro: float, fondo: Color, bordo: Color, spessore: int) -> Panel:
	var st := StyleBoxFlat.new()
	st.bg_color = fondo
	st.border_color = bordo
	st.set_border_width_all(spessore)
	st.set_corner_radius_all(int(ceil(diametro / 2.0)))
	st.anti_aliasing_size = 1.2
	st.shadow_color = Stile.TAVOLO_INCHIOSTRO
	st.shadow_size = 2
	var p := _pannello(Rect2(centro - Vector2(diametro, diametro) / 2.0, Vector2(diametro, diametro)), st)
	return p


## Una luce tonda attorno a un cerchio di «diametro», larga «largo» (il ritratto di chi è di turno).
static func luce_tonda(centro: Vector2, diametro: float, colore: Color, largo := 18.0) -> Control:
	var lato := diametro + largo * 2.0
	var t := GradientTexture2D.new()
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 128
	var g := Gradient.new()
	var dentro := diametro / lato
	g.set_offset(0, 0.0)
	g.set_color(0, colore)
	g.set_offset(1, 1.0)
	g.set_color(1, Color(colore, 0.0))
	g.add_point(dentro, colore)
	t.gradient = g
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.position = centro - Vector2(lato, lato) / 2.0
	r.size = Vector2(lato, lato)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func _pannello(r: Rect2, st: StyleBox) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", st)
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


class Tratteggio:
	extends Control

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		Piano3D.tratteggio(self, Piano3D.contorno(r.grow(-1.5), Stile.RAGGIO_RIQUADRO - 1.5), Stile.COMBATTIMENTO, 3.0)


class Casella:
	extends Control

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var fondo := StyleBoxFlat.new()
		fondo.bg_color = Color(Stile.OMBRA, 0.32)
		fondo.set_corner_radius_all(Stile.RAGGIO_ZONA)
		draw_style_box(fondo, r)
		Piano3D.tratteggio(self, Piano3D.contorno(r.grow(-1.0), Stile.RAGGIO_ZONA - 1.0), Color(Stile.OTTONE_CHIARO, 0.55), 2.0)


## Contorno di un rettangolo con gli angoli arrotondati, come elenco di punti chiuso.
static func contorno(r: Rect2, raggio: float, passi: int = 8) -> PackedVector2Array:
	var punti := PackedVector2Array()
	var raggio_vero := minf(raggio, minf(r.size.x, r.size.y) / 2.0)
	var centri := [
		[Vector2(r.position.x + raggio_vero, r.position.y + raggio_vero), PI],
		[Vector2(r.end.x - raggio_vero, r.position.y + raggio_vero), PI * 1.5],
		[Vector2(r.end.x - raggio_vero, r.end.y - raggio_vero), 0.0],
		[Vector2(r.position.x + raggio_vero, r.end.y - raggio_vero), PI * 0.5],
	]
	for c in centri:
		for k in passi + 1:
			var a: float = c[1] + PI * 0.5 * k / passi
			punti.append(c[0] + Vector2(cos(a), sin(a)) * raggio_vero)
	punti.append(punti[0])
	return punti


## Linea tratteggiata lungo una serie di punti (la cucitura dei tappetini).
static func tratteggio(dove: CanvasItem, punti: PackedVector2Array, colore: Color, spessore: float,
		tratto: float = 7.0, vuoto: float = 5.0) -> void:
	var acceso := true
	var resta := tratto
	for i in punti.size() - 1:
		var a := punti[i]
		var b := punti[i + 1]
		var lungo := a.distance_to(b)
		var fatto := 0.0
		while fatto < lungo - 0.001:
			var passo := minf(resta, lungo - fatto)
			if acceso:
				dove.draw_line(a.lerp(b, fatto / lungo), a.lerp(b, (fatto + passo) / lungo), colore, spessore, true)
			fatto += passo
			resta -= passo
			if resta <= 0.001:
				acceso = not acceso
				resta = tratto if acceso else vuoto


# ---------------------------------------------------------------- prospettiva

## Il punto dello schermo dove si vede il punto «p» del piano.
static func sullo_schermo(p: Vector2) -> Vector2:
	var a := deg_to_rad(INCLINAZIONE)
	var l := MISURA.y - p.y  # distanza dal bordo vicino, lungo il piano
	var x := BORDO_VICINO.x + p.x
	var y := BORDO_VICINO.y - l * cos(a)
	var z := -l * sin(a)
	var s := DISTANZA / (DISTANZA - z)
	return Vector2(FUGA.x + (x - FUGA.x) * s, FUGA.y + (y - FUGA.y) * s)


## Il punto del piano che si vede nel punto «q» dello schermo (anche fuori dal disegno: il piano è infinito).
static func sul_piano(q: Vector2) -> Vector2:
	var a := deg_to_rad(INCLINAZIONE)
	# Il raggio dall'occhio (FUGA, DISTANZA) al punto dello schermo (q, 0), fino al piano inclinato
	var t := (cos(a) * DISTANZA + sin(a) * (BORDO_VICINO.y - FUGA.y)) / (sin(a) * (q.y - FUGA.y) + cos(a) * DISTANZA)
	var x := FUGA.x + t * (q.x - FUGA.x)
	var z := DISTANZA * (1.0 - t)
	var l := -z / sin(a)
	return Vector2(x - BORDO_VICINO.x, MISURA.y - l)


## Quanto è rimpicciolito il piano nel punto «p» (1 sul bordo vicino, meno di 1 lontano).
static func scala_in(p: Vector2) -> float:
	var a := deg_to_rad(INCLINAZIONE)
	return DISTANZA / (DISTANZA + (MISURA.y - p.y) * sin(a))


## Il rettangolo dritto dello schermo che contiene il rettangolo «r» del piano, girato di «radianti» attorno al centro.
static func rettangolo_sullo_schermo(r: Rect2, radianti := 0.0) -> Rect2:
	var c := r.get_center()
	var meta := r.size / 2.0
	var angoli: Array = [Vector2(-meta.x, -meta.y), Vector2(meta.x, -meta.y), Vector2(meta.x, meta.y), Vector2(-meta.x, meta.y)]
	var fuori := Rect2(sullo_schermo(c + (angoli[0] as Vector2).rotated(radianti)), Vector2.ZERO)
	for k in range(1, 4):
		fuori = fuori.expand(sullo_schermo(c + (angoli[k] as Vector2).rotated(radianti)))
	return fuori


## Per la prova: dove la telecamera di Godot disegna il punto «p» del piano, in punti dello schermo.
func sullo_schermo_secondo_godot(p: Vector2) -> Vector2:
	var locale := Vector3(p.x - MISURA.x / 2.0, MISURA.y / 2.0 - p.y, 0.0)
	var mondo := trasformazione_tavola() * locale
	return _telecamera.unproject_position(mondo) * SCHERMO.x / float(_vista_3d.size.x)


## Il punto della trama del piano (pixel del SubViewport) per un punto del piano.
func in_pixel(p: Vector2) -> Vector2:
	return p * _scala_piano


## Dove si trova adesso il mouse nel disegno del piano, in pixel della sua trama (come get_global_transform dei
## controlli del piano). FUORI se il mouse è su un pannello sopra il tavolo.
func mouse_in_pixel() -> Vector2:
	return in_pixel(_mouse_piano) if _mouse_piano != FUORI else FUORI


## Il controllo appartiene al disegno del piano?
func contiene(c: Node) -> bool:
	return c != null and c.is_inside_tree() and c.get_viewport() == _vista_piano


## Il punto dello schermo dove si vede il centro del controllo «c» del piano (per i clic veri della prova).
func centro_sullo_schermo(c: Control) -> Vector2:
	var centro: Vector2 = c.get_global_transform() * (c.size / 2.0)
	return sullo_schermo(centro / _scala_piano)


# ---------------------------------------------------------------- mouse e clic

func _gui_input(evento: InputEvent) -> void:
	if not evento is InputEventMouse:
		return
	var e := evento.duplicate() as InputEventMouse
	_mouse_piano = sul_piano(e.position)
	e.position = in_pixel(_mouse_piano)
	e.global_position = e.position
	if e is InputEventMouseMotion:
		var m := e as InputEventMouseMotion
		var s := scala_in(_mouse_piano)
		m.relative = m.relative / s * _scala_piano
		m.velocity = m.velocity / s * _scala_piano
	var prima := _vista_piano.gui_get_hovered_control()
	_vista_piano.push_input(e, true)
	# Un movimento sopra la stessa carta non cambia il disegno; un suggerimento invece compare dopo mezzo secondo
	var sotto := _vista_piano.gui_get_hovered_control()
	if not e is InputEventMouseMotion or (sotto != null and sotto.get_tooltip() != "") \
			or (prima != null and sotto != prima and prima.get_tooltip() != ""):
		sveglia(800)
	elif sotto != prima:
		sveglia(0)
	accept_event()


func _notification(cosa: int) -> void:
	if cosa == NOTIFICATION_MOUSE_EXIT:
		esci_col_mouse()
	elif cosa == NOTIFICATION_VISIBILITY_CHANGED:
		sveglia()


## Il piano è la parte più pesante del disegno (una trama grande più la scena 3D): si ridisegna solo quando può
## essere cambiato, non a ogni fotogramma (prova del responsabile del 23/12/2026 su un portatile lento).
## Lo chiama chi cambia qualcosa sul piano. Con 0 il piano si ridipinge una volta sola, nel prossimo fotogramma: basta,
## perché Godot dipinge nello stesso fotogramma prima il piano, poi la scena 3D, poi lo schermo (fino alla 0.7.0-alpha.57
## erano tre, due per niente). Con «ms» si ridipinge a ogni fotogramma per quel tempo, per chi cambia anche dopo.
## Da solo si sveglia con il mouse sul piano, mentre c'è un'animazione sul piano (segui), e ogni CONTROLLO_MS se intanto
## si è disegnato qualcosa: una modifica dimenticata si vede in ritardo, mai persa.
func sveglia(ms := 200) -> void:
	if ms > 0:
		_sveglio_fino_ms = maxi(_sveglio_fino_ms, Time.get_ticks_msec() + ms)
	_sveglio_da_disegno = Engine.get_frames_drawn()
	_sveglio_alle_ms = Time.get_ticks_msec()
	_disegna_se_visibile()


## Un'animazione che muove «nodo»: se il nodo sta sul piano, il piano si ridisegna finché l'animazione non finisce. Quelle sopra il
## tavolo (carte in volo, mano, numeri) no: ridisegnare anche il piano, uguale a prima, era il lavoro più pesante per la
## scheda video proprio mentre qualcosa si muove (23/12/2026).
func segui(animazione: Tween, nodo: Node) -> void:
	# Se il nodo sta sul piano si guarda dopo (_animato): spesso l'animazione nasce prima che la sua carta sia sul tavolo
	_animazioni.append([animazione, nodo])


## Il tavolo trema (urti.gd): si sposta l'immagine già dipinta, il piano non si ridipinge.
func scuoti(di: Vector2) -> void:
	_immagine.position = di


func scossa() -> Vector2:
	return _immagine.position


## «nodo» sta sul piano, fra le carte del tavolo o fra quelle appena morte.
func sul_disegno(nodo: Node) -> bool:
	return contiene(nodo) or nodo.get_parent() == _caduti


## Una carta che non c'è più resta ferma sul piano per «secondi», poi sparisce. Il piano si ridipinge due volte sole: quando
## compare e quando va via.
func saluta(carta: Control, secondi: float) -> void:
	_caduti.add_child(carta)
	var t := carta.create_tween()
	t.tween_interval(secondi)
	t.tween_callback(func() -> void:
		carta.queue_free()
		sveglia(0))
	sveglia(0)


## Dopo un ridisegno del tavolo: il piano si ridipinge solo se quello che ci sta sopra è cambiato. I pezzi riusati (riuso.gd) sono
## gli stessi nodi di prima e dentro non cambiano, quindi basta guardare quali sono, in che ordine e dove stanno: se è cambiata
## solo la mano, un ritratto o «Ultime azioni», il lavoro più pesante per la scheda video non si fa (23/12/2026).
func sveglia_se_cambiato() -> void:
	var sopra: Array = []
	for n in radice.get_children():
		sopra.append(n.get_instance_id())
		if n is Control:
			var c := n as Control
			sopra.append_array([c.position, c.size, c.rotation, c.scale, c.modulate, c.visible])
	if sopra != _sopra_prima:
		_sopra_prima = sopra
		sveglia(0)


func _animato() -> bool:
	if _animazioni.is_empty():
		return false
	_animazioni = _animazioni.filter(func(a: Array) -> bool: return (a[0] as Tween).is_valid() and is_instance_valid(a[1]))
	return _animazioni.any(func(a: Array) -> bool: return sul_disegno(a[1]))


const CONTROLLO_MS := 1000


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var ora := Time.get_ticks_msec()
	var disegnati := Engine.get_frames_drawn()
	if _animato() or ora < _sveglio_fino_ms:
		_sveglio_alle_ms = ora
		_sveglio_da_disegno = disegnati
		_disegna(SubViewport.UPDATE_ALWAYS)
	elif _acceso and disegnati > _sveglio_da_disegno:
		_disegna(SubViewport.UPDATE_DISABLED)  # il piano è stato ridipinto
	elif not _acceso and ora > _sveglio_alle_ms + CONTROLLO_MS and disegnati > _sveglio_da_disegno + 1:
		sveglia(0)  # dopo l'ultima volta si è disegnato altro: se qualcuno ha dimenticato di svegliare il piano, si vede qui


## Il prossimo fotogramma ridipinge il piano?
func sveglio() -> bool:
	return _acceso


## Nascosto (menu, «Nuova partita», mazzi) il piano non si disegna: niente lavoro in più per la scheda video.
func _disegna_se_visibile() -> void:
	if not (is_inside_tree() and is_visible_in_tree()):
		_disegna(SubViewport.UPDATE_DISABLED)
	elif not _acceso or _vista_piano.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
		_disegna(SubViewport.UPDATE_ONCE)


func _disegna(modo: SubViewport.UpdateMode) -> void:
	_acceso = modo != SubViewport.UPDATE_DISABLED
	# Dopo un UPDATE_ONCE Godot smette da solo: spegnere di nuovo farebbe disegnare un fotogramma in più per niente
	if not _acceso and _vista_piano.render_target_update_mode == SubViewport.UPDATE_ONCE and is_visible_in_tree():
		return
	if _vista_piano.render_target_update_mode == modo and modo != SubViewport.UPDATE_ONCE:
		return
	_vista_piano.render_target_update_mode = modo
	_vista_3d.render_target_update_mode = modo


## Il mouse è andato su un pannello sopra il tavolo: per il disegno del piano è uscito da ogni carta.
func esci_col_mouse() -> void:
	_mouse_piano = FUORI
	var e := InputEventMouseMotion.new()
	e.position = FUORI
	e.global_position = FUORI
	if _vista_piano.is_inside_tree():  # alla chiusura del gioco il piano è già via
		_vista_piano.push_input(e, true)
	sveglia()
