## Il tavolo dipinto e la scelta fra i due temi, pietra e legno (mockup «Tavoli dipinti», approvato il 24/12/2026).
##
## Ogni tema sono quattro immagini in client/tavoli/, dipinte per uno schermo 16:9: «piano» è il tavolo nudo, «2», «3» e
## «4» sono i riquadri e il simbolo al centro per quel numero di giocatori, con il resto trasparente. Su uno schermo di
## un'altra forma si allarga solo la parte liscia in mezzo ai pezzi: bordi, angoli e simbolo restano com'erano.
##
## La scelta resta salvata sul PC di chi gioca, in user://impostazioni.cfg.
class_name TemaTavolo
extends RefCounted

const SCELTE := ["pietra", "legno"]
const NOMI := {"pietra": "Pietra", "legno": "Legno"}
const FILE := "user://impostazioni.cfg"
const IMMAGINE := "res://tavoli/%s-%s.webp"
## Pixel delle immagini per punto del piano (a uno schermo QHD sono i pixel della trama del piano)
const PIXEL := 2.0
## Quanto era largo lo schermo per cui sono dipinte
const LARGO_DIPINTO := 1600.0
## Quanto resta fermo ai lati quando un pezzo si allarga, in punti: il bordo e gli angoli tondi
const BORDO_PIANO := 64.0
const BORDO_RIQUADRO := 58.0
## La cornice d'ottone sporge dal riquadro
const SPORGE := 18.0
## Quanto è larga la sponda dipinta tutto intorno, in punti: le crepe del comandante si fermano lì (entrate.gd)
const SPONDA := 27.0
## Dove sono dipinti i riquadri, per numero di giocatori: gli stessi di CampoTavolo quando lo schermo è largo
## LARGO_DIPINTO. Se un riquadro cambia posto le immagini vanno ridipinte (la prova del client lo controlla).
const DIPINTI := {
	2: [Rect2(150, 40, 1210, 330), Rect2(400, 690, 710, 280)],
	3: [Rect2(36, 40, 346, 750), Rect2(1128, 40, 346, 750), Rect2(400, 690, 710, 280)],
	4: [Rect2(36, 40, 346, 750), Rect2(409, 40, 692, 270), Rect2(1128, 40, 346, 750), Rect2(400, 690, 710, 280)],
}
## Il simbolo, la rosa dei venti con una punta per ogni posto a tavola: altezza del centro sul piano e raggio
const SIMBOLO := {2: [530.0, 138.0], 3: [400.0, 154.0], 4: [500.0, 154.0]}

static var scelta := "pietra"


static func carica() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) == OK:
		var s := String(cfg.get_value("tavolo", "tema", "pietra"))
		if s in SCELTE:
			scelta = s


## Mette il tema dato e lo salva; uno che non esiste non cambia niente. Il tavolo già disegnato lo ridipinge
## Piano3D.ridipingi_fondo().
static func scegli(quale: String) -> void:
	if not quale in SCELTE:
		return
	scelta = quale
	var cfg := ConfigFile.new()
	cfg.load(FILE)
	cfg.set_value("tavolo", "tema", scelta)
	cfg.save(FILE)


static func prossimo() -> void:
	scegli(SCELTE[(SCELTE.find(scelta) + 1) % SCELTE.size()])


## I riquadri dei giocatori sullo schermo di adesso, nello stesso ordine di DIPINTI.
static func riquadri(giocatori: int) -> Array:
	match giocatori:
		2:
			return [CampoTavolo.RIQUADRO_3D_UNO, CampoTavolo.RIQUADRO_3D_MIO]
		3:
			return [CampoTavolo.RIQUADRO_3D_SX, CampoTavolo.RIQUADRO_3D_DX, CampoTavolo.RIQUADRO_3D_MIO]
		4:
			return [CampoTavolo.RIQUADRO_3D_SX, CampoTavolo.RIQUADRO_3D_SU, CampoTavolo.RIQUADRO_3D_DX, CampoTavolo.RIQUADRO_3D_MIO]
	return []


## Il tavolo del tema scelto, in punti del piano. Con 0 giocatori (la partita non è ancora arrivata) è nudo.
static func fondo(giocatori: int) -> Control:
	var c := Control.new()
	c.name = "Fondo"
	c.size = Piano3D.MISURA
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var piano: Texture2D = load(IMMAGINE % [scelta, "piano"])
	c.add_child(_pezzo(piano, Rect2(Vector2.ZERO, piano.get_size() / PIXEL), Rect2(Vector2.ZERO, Piano3D.MISURA), BORDO_PIANO))
	if not giocatori in DIPINTI:
		return c
	var sopra: Texture2D = load(IMMAGINE % [scelta, str(giocatori)])
	var dove := riquadri(giocatori)
	for k in dove.size():
		c.add_child(_pezzo(sopra, (DIPINTI[giocatori][k] as Rect2).grow(SPORGE), (dove[k] as Rect2).grow(SPORGE), BORDO_RIQUADRO + SPORGE))
	var raggio := float(SIMBOLO[giocatori][1])
	var simbolo := Rect2(sopra.get_size().x / PIXEL / 2.0 - raggio, float(SIMBOLO[giocatori][0]) - raggio, raggio * 2.0, raggio * 2.0)
	c.add_child(_pezzo(sopra, simbolo, Rect2(Vector2(Piano3D.MISURA.x / 2.0 - raggio, simbolo.position.y), simbolo.size), 0.0))
	return c


## Un pezzo dell'immagine (in punti) messo nel posto dato: ai lati resta com'è per «fermo» punti, in mezzo si allarga.
static func _pezzo(immagine: Texture2D, da: Rect2, a: Rect2, fermo: float) -> NinePatchRect:
	var p := NinePatchRect.new()
	p.texture = immagine
	p.region_rect = Rect2(da.position * PIXEL, da.size * PIXEL)
	p.patch_margin_left = int(fermo * PIXEL)
	p.patch_margin_right = int(fermo * PIXEL)
	p.position = a.position
	p.size = a.size * PIXEL
	p.scale = Vector2.ONE / PIXEL
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Per la prova: le immagini ci sono tutte, della misura giusta, e i riquadri sono dipinti dove si gioca. Torna il primo
## difetto trovato, o "".
static func controlla() -> String:
	var largo := Schermo.largo
	Schermo.largo = LARGO_DIPINTO
	var misura := Piano3D.MISURA * PIXEL
	var difetto := ""
	for giocatori: int in DIPINTI:
		if riquadri(giocatori) != DIPINTI[giocatori]:
			difetto = "a %d giocatori i riquadri sono %s e le immagini sono dipinte per %s" % [
					giocatori, str(riquadri(giocatori)), str(DIPINTI[giocatori])]
	Schermo.largo = largo
	for tema: String in SCELTE:
		for quale: String in ["piano", "2", "3", "4"]:
			var t := load(IMMAGINE % [tema, quale]) as Texture2D
			if t == null or t.get_size() != misura:
				difetto = "l'immagine %s-%s manca o non misura %s" % [tema, quale, str(misura)]
	return difetto
