## Il tavolo dipinto come una mappa: una terra a testa, il mare in mezzo e la rosa dei venti (mockup «La mappa», scelto
## dal responsabile il 26/12/2026 al posto dei tappetini e dei tavoli di pietra e di legno).
##
## In client/tavoli/ c'è una mappa per 2, 3 e 4 giocatori, dipinta per uno schermo 16:9, e per ogni terra una piccola
## immagine che dice quanto è lontana la costa: con quella si accendono la costa di chi è di turno e quella di chi è
## attaccato. I punti «dipinti» sono quelli delle immagini; x() dice dove cadono sullo schermo di adesso.
class_name MappaTavolo
extends RefCounted

const MAPPA := "res://tavoli/mappa-%d.webp"
const COSTA := "res://tavoli/costa-%d-%s.webp"
const DIPINTA := Vector2(1510, 1000)
## Pixel delle immagini per punto del piano: la mappa (a uno schermo QHD sono i pixel del piano) e le coste
const PIXEL := 2.0
const PIXEL_COSTA := 0.5
## Quanto è larga la sponda di legno tutto intorno, in punti: le crepe del comandante si fermano lì (entrate.gd)
const SPONDA := 27.0
## Dove si taglia la mappa per allargarla. Fermi: la sponda ai due lati e la rosa, fra 590 e 920.
const TAGLI: Array[float] = [0.0, 30.0, 396.0, 590.0, 920.0, 1114.0, 1480.0, 1510.0]
## Dove stanno le terre, con il posto per la luce attorno: si ridipinge solo quella parte
const TERRE := {
	2: {"su": Rect2(0, 0, 1510, 440), "giu": Rect2(0, 590, 1510, 410)},
	3: {"sx": Rect2(0, 0, 580, 860), "dx": Rect2(930, 0, 580, 860), "giu": Rect2(190, 620, 1130, 380)},
	4: {"sx": Rect2(0, 0, 560, 860), "su": Rect2(350, 0, 810, 400), "dx": Rect2(950, 0, 560, 860), "giu": Rect2(190, 620, 1130, 380)},
}
## Il pezzo di costa che guarda il centro del tavolo, da un capo all'altro: lì arrivano le frecce d'attacco
const RIVE := {
	2: {"su": [Vector2(190, 380), Vector2(1320, 380)], "giu": [Vector2(190, 652), Vector2(1320, 652)]},
	3: {"sx": [Vector2(520, 210), Vector2(498, 660)], "dx": [Vector2(990, 210), Vector2(1012, 660)], "giu": [Vector2(440, 684), Vector2(1070, 684)]},
	4: {"sx": [Vector2(500, 370), Vector2(496, 660)], "su": [Vector2(440, 352), Vector2(1070, 352)],
			"dx": [Vector2(1010, 370), Vector2(1014, 660)], "giu": [Vector2(440, 684), Vector2(1070, 684)]},
}
enum Segno { TURNO, ATTACCO, FUORI }
## Le immagini delle coste sono grigie: 0,5 è la riva, più scuro è terra, più chiaro è mare; 96 punti dal nero al bianco.
const LUCE := """shader_type canvas_item;
uniform vec4 colore : source_color;
uniform int segno;
varying vec2 punto;
void vertex() {
	punto = VERTEX;
}
void fragment() {
	float d = (texture(TEXTURE, UV).r - 0.5) * 96.0;
	if (segno == 2) {
		COLOR = vec4(0.0, 0.0, 0.0, 0.5 * smoothstep(1.0, -1.0, d));
	} else {
		float filo = exp(-pow((d + 1.2) / 2.3, 2.0));
		float alone = d < 0.0 ? 0.30 * exp(d / 26.0) + 0.07 : 0.42 * exp(-d / 9.0);
		if (segno == 1) {
			// Tratteggiata come il vecchio bordo di chi è attaccato: il passo si conta lungo la costa
			vec2 verso = abs(vec2(dFdx(d), dFdy(d))) + 0.0001;
			float lungo = verso.x > verso.y ? punto.y : punto.x;
			filo = exp(-pow((d + 1.2) / 3.4, 2.0)) * smoothstep(0.62, 0.52, abs(fract(lungo / 24.0) - 0.5) * 2.0);
			alone *= 1.5;
		}
		COLOR = vec4(mix(colore.rgb, colore.rgb * 0.6 + 0.4, filo * 0.5), max(filo * 0.95, alone) * colore.a);
	}
}
"""

static var _luce: Shader
static var _materiali := {}  # segno e colore → il suo materiale, sempre lo stesso


## Dove cade sullo schermo di adesso un punto della mappa dipinta. I punti in più vanno metà al centro e un quarto a
## ogni lato, come i riquadri di CampoTavolo.
static func x(dipinto: float) -> float:
	var tagli := _tagli()
	for k in TAGLI.size() - 1:
		if dipinto <= TAGLI[k + 1]:
			return remap(dipinto, TAGLI[k], TAGLI[k + 1], tagli[k], tagli[k + 1])
	return Piano3D.MISURA.x


static func _tagli() -> Array[float]:
	var in_piu := Piano3D.MISURA.x - DIPINTA.x
	var lato := CampoTavolo.RIQUADRO_3D_SX.end.x - 382.0
	return [0.0, 30.0, 396.0 + lato, 590.0 + in_piu / 2.0, 920.0 + in_piu / 2.0, 1114.0 + in_piu - lato, 1480.0 + in_piu, 1510.0 + in_piu]


## La mappa per quel numero di giocatori. Con 0 (la partita non è ancora arrivata) è quella a 2.
static func fondo(giocatori: int) -> Control:
	return Pezzo.new(load(MAPPA % (giocatori if giocatori in TERRE else 2)), Rect2(Vector2.ZERO, DIPINTA), PIXEL)


## La luce sulla costa di un giocatore: il suo turno, sotto attacco, o la terra spenta di chi è fuori dalla partita.
static func costa(giocatori: int, lato: String, segno: Segno, colore := Color.BLACK) -> Control:
	if _luce == null:
		_luce = Shader.new()
		_luce.code = LUCE
	if not _materiali.has([segno, colore]):
		var materiale := ShaderMaterial.new()
		materiale.shader = _luce
		materiale.set_shader_parameter("colore", colore)
		materiale.set_shader_parameter("segno", segno)
		_materiali[[segno, colore]] = materiale
	var p := Pezzo.new(load(COSTA % [giocatori, lato]), TERRE[giocatori][lato], PIXEL_COSTA)
	p.material = _materiali[[segno, colore]]
	return p


## I due capi, sul piano, della costa di un giocatore che guarda il centro del tavolo.
static func riva(giocatori: int, lato: String) -> Array:
	return RIVE[giocatori][lato].map(func(p: Vector2) -> Vector2: return Vector2(x(p.x), p.y))


## Per la prova: le immagini ci sono tutte, della misura giusta, e le aree di gioco cadono dentro le terre dipinte, a
## ogni larghezza dello schermo. Torna il primo difetto trovato, o "".
static func controlla() -> String:
	var largo := Schermo.largo
	var difetto := ""
	for giocatori: int in TERRE:
		var mappa := load(MAPPA % giocatori) as Texture2D
		if mappa == null or mappa.get_size() != DIPINTA * PIXEL:
			difetto = "la mappa per %d giocatori manca o non misura %s" % [giocatori, str(DIPINTA * PIXEL)]
		for lato: String in TERRE[giocatori]:
			var costa_t := load(COSTA % [giocatori, lato]) as Texture2D
			if costa_t == null or costa_t.get_size() != DIPINTA * PIXEL_COSTA:
				difetto = "la costa %d-%s manca o non misura %s" % [giocatori, lato, str(DIPINTA * PIXEL_COSTA)]
				continue
			var immagine := costa_t.get_image()
			if immagine.is_compressed():
				immagine.decompress()
			for schermo: float in [1440.0, 1600.0, 1744.0, 2100.0]:
				Schermo.largo = schermo
				for area: Rect2 in PostiCarte.aree(giocatori, lato):
					for angolo: Vector2 in [area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)]:
						var p := Vector2(_dipinto(angolo.x), angolo.y) * PIXEL_COSTA
						if immagine.get_pixelv(Vector2i(p).clamp(Vector2i.ZERO, immagine.get_size() - Vector2i.ONE)).r > 0.5 + SPORGE / 96.0:
							difetto = "a %d giocatori, schermo largo %d, le carte di «%s» finiscono in mare a %s" % [giocatori, int(schermo), lato, str(angolo)]
	Schermo.largo = largo
	return difetto


## Quanto può sporgere sull'acqua l'angolo di un'area prima che la prova lo dica, in punti
const SPORGE := 12.0


## Il contrario di x().
static func _dipinto(sullo_schermo: float) -> float:
	var tagli := _tagli()
	for k in TAGLI.size() - 1:
		if sullo_schermo <= tagli[k + 1]:
			return remap(sullo_schermo, tagli[k], tagli[k + 1], TAGLI[k], TAGLI[k + 1])
	return DIPINTA.x


## Una parte di un'immagine dipinta, a strisce: ognuna si allarga quanto serve, la rosa e la sponda restano com'erano.
class Pezzo:
	extends Control

	var immagine: Texture2D
	var parte: Rect2
	var pixel: float

	func _init(i: Texture2D, p: Rect2, px: float) -> void:
		immagine = i
		parte = p
		pixel = px
		size = Piano3D.MISURA
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for k in MappaTavolo.TAGLI.size() - 1:
			var da := maxf(MappaTavolo.TAGLI[k], parte.position.x)
			var a := minf(MappaTavolo.TAGLI[k + 1], parte.end.x)
			if a <= da:
				continue
			var x0 := MappaTavolo.x(da)
			draw_texture_rect_region(immagine, Rect2(x0, parte.position.y, MappaTavolo.x(a) - x0, parte.size.y),
					Rect2(Vector2(da, parte.position.y) * pixel, Vector2(a - da, parte.size.y) * pixel))
