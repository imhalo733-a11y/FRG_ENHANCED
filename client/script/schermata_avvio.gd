## La schermata di caricamento (mockup approvato dal responsabile il 25/12/2026): la rosa dei venti del tavolo che si
## riempie di luce gialla mentre il gioco si prepara, sullo stesso sfondo del menu. Al posto del tavolo vuoto con un
## riquadro nero.
##
## A che punto è lo dice Avanzamento. Quando il menu è pronto la rosa finisce di riempirsi, dà un lampo e si dissolve
## sopra il menu. Se il gioco non parte si spegne, e davanti compare il cartello di avvio_ponte.gd.
class_name SchermataAvvio
extends Control

const CENTRO := Vector2(720, 392)
const LATO := 600.0  ## l'immagine della rosa, con il margine per la luce attorno
const OMBRA := 700.0
const CHIARORE := 1500.0
const SCRITTA_Y := 712.0
const PAZIENZA_S := 10.0  ## dopo quanto si dice che la prima volta è lunga
## Trenta disegni al secondo bastano: su un PC con due processori, qui il lavoro vero è quello di Java
const PASSO_S := 1.0 / 30.0
const PIENA_S := 0.35
const LAMPO_S := 0.5
const DISSOLVENZA_S := 0.4

var avanzamento := Avanzamento.new(Time.get_ticks_msec())
var _rosa: TextureRect
var _materiale := ShaderMaterial.new()
var _chiarore: TextureRect
var _titolo: Label
var _pazienza: Label
var _punto := 0.0
var _passato := 0.0
var _da_disegnare := 0.0
var _spenta := false
var _finita := false


func _init() -> void:
	name = "SchermataAvvio"
	Pezzi.al_centro(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(Pezzi.sfondo())
	add_child(_tondo(OMBRA, Color(Stile.TAVOLO_SFONDO, 0.75), 0.66))
	_chiarore = _tondo(CHIARORE, Stile.AVVIO_CHIARORE, 0.0)
	_chiarore.modulate.a = 0.0
	add_child(_chiarore)
	_materiale.shader = load("res://script/rosa_avvio.gdshader")
	for quale in ["accesa", "alone"]:
		_materiale.set_shader_parameter(quale, load("res://avvio/%s.webp" % quale))
	_materiale.set_shader_parameter("soglia", load("res://avvio/soglia.res"))
	_materiale.set_shader_parameter("luce", Stile.AVVIO_LUCE)
	_materiale.set_shader_parameter("fronte", Stile.AVVIO_FRONTE)
	_rosa = _immagine(load("res://avvio/spenta.webp"), LATO)
	_rosa.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_rosa.material = _materiale
	add_child(_rosa)
	_titolo = _scritta("Preparo il gioco…", Stile.MENU_SCHERMATA, Stile.OTTONE_CHIARO, SCRITTA_Y, Stile.TITOLO)
	_pazienza = _scritta("La prima volta può volerci un minuto.", Stile.MENU_VOCE, Stile.TAVOLO_TESTO_TENUE, SCRITTA_Y + 50.0)
	_pazienza.modulate.a = 0.0


func _process(delta: float) -> void:
	_da_disegnare += delta
	if _finita or _da_disegnare < PASSO_S:
		return
	var passo := _da_disegnare
	_da_disegnare = 0.0
	_passato += passo
	var meta := 0.0 if _spenta else maxf(_punto, avanzamento.punto(Time.get_ticks_msec()))
	mostra(lerpf(_punto, meta, 1.0 - exp(-passo / 0.22)))
	_pazienza.modulate.a = 0.0 if _spenta else clampf((_passato - PAZIENZA_S) / 0.6, 0.0, 1.0)
	_materiale.set_shader_parameter("respiro", 0.0 if Movimenti.spente() else sin(_passato * 1.9))


## La rosa piena fino a «punto» (da 0 a 1).
func mostra(punto: float) -> void:
	_punto = punto
	_materiale.set_shader_parameter("punto", punto)
	_chiarore.modulate.a = punto


func punto() -> float:
	return _punto


## Il gioco non è partito: la luce se ne va e resta solo la rosa spenta dietro il cartello.
func spegni() -> void:
	_spenta = true
	_titolo.visible = false
	_pazienza.visible = false


## Il menu (o la partita) è pronto, sotto questa schermata: la rosa finisce di riempirsi e si dissolve.
func pronto() -> void:
	if _finita:
		return
	_finita = true
	move_to_front()  # il menu è nato dopo
	if Movimenti.spente():
		queue_free()
		return
	var t := create_tween()
	t.tween_method(mostra, _punto, 1.0, Movimenti.durata(PIENA_S)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_method(func(x: float) -> void: _materiale.set_shader_parameter("lampo", sin(x * PI)), 0.0, 1.0, Movimenti.durata(LAMPO_S))
	t.parallel().tween_property(self, "modulate:a", 0.0, Movimenti.durata(DISSOLVENZA_S)).set_delay(Movimenti.durata(LAMPO_S * 0.6))
	t.tween_callback(queue_free)


func _scritta(testo: String, taglia: int, colore: Color, y: float, carattere: Font = null) -> Label:
	var l := Pezzi.testo(testo, taglia, colore, carattere)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0, y)
	l.size = Vector2(Pezzi.SCHERMO.x, 0)
	add_child(l)
	return l


## Un tondo che sfuma verso il bordo: pieno fino a «fermo» (in parti del raggio).
static func _tondo(largo: float, colore: Color, fermo: float) -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([fermo, lerpf(fermo, 1.0, 0.45), 1.0])
	g.colors = PackedColorArray([colore, Color(colore, colore.a * 0.3), Color(colore, 0.0)])
	var trama := GradientTexture2D.new()
	trama.gradient = g
	trama.width = 256
	trama.height = 256
	trama.fill = GradientTexture2D.FILL_RADIAL
	trama.fill_from = Vector2(0.5, 0.5)
	trama.fill_to = Vector2(1.0, 0.5)
	return _immagine(trama, largo)


static func _immagine(trama: Texture2D, largo: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = trama
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.position = CENTRO - Vector2.ONE * largo / 2.0
	r.size = Vector2.ONE * largo
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
