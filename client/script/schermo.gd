## Quanto è largo lo schermo, in punti. L'altezza è sempre di 900 punti; la larghezza segue la forma della finestra
## (1440 a 16:10, 1600 a 16:9, circa 1744 sul portatile con la barra delle applicazioni), così il gioco riempie lo
## schermo senza bande nere ai lati. Mai meno di 1440: su una finestra più stretta le bande stanno sopra e sotto.
##
## Il tavolo si allarga davvero (riquadri e piano); i menu restano larghi 1440 punti al centro (Pezzi.al_centro) e
## solo lo sfondo riempie i lati.
class_name Schermo
extends RefCounted

const BASE := Vector2(1440, 900)
const FILE := "user://impostazioni.cfg"

static var largo := BASE.x
## Schermo intero o finestra massimizzata: la scelta delle Opzioni e di F11, salvata sul PC
static var pieno := true
## Spento nelle prove senza grafica e in quelle con le foto, che scelgono da sé la misura della finestra
static var comanda_finestra := true


static func carica() -> void:
	var cfg := ConfigFile.new()
	pieno = cfg.load(FILE) != OK or bool(cfg.get_value("tavolo", "schermo_intero", true))


## La scelta del giocatore: si vede subito e resta per le prossime volte.
static func scegli(intero: bool) -> void:
	pieno = intero
	var cfg := ConfigFile.new()
	cfg.load(FILE)
	cfg.set_value("tavolo", "schermo_intero", pieno)
	cfg.save(FILE)
	metti()


## Torna alla finestra con la X per chiuderla, senza cambiare la scelta salvata: per i cartelli d'errore, dove non
## c'è nessun pulsante «Esci».
static func mostra_la_x() -> void:
	if pieno:
		pieno = false
		metti()


## «FULLSCREEN» e non «EXCLUSIVE_FULLSCREEN»: è una finestra senza bordi grande quanto lo schermo, così con Alt+Tab
## si passa a un altro programma senza che lo schermo diventi nero per un attimo.
static func metti() -> void:
	if not comanda_finestra:
		return
	var modo := DisplayServer.WINDOW_MODE_FULLSCREEN if pieno else DisplayServer.WINDOW_MODE_MAXIMIZED
	if DisplayServer.window_get_mode() != modo:
		DisplayServer.window_set_mode(modo)


## I punti in più rispetto alla larghezza base: di tanto si sposta chi sta sul bordo destro.
static func extra() -> float:
	return floorf(largo - BASE.x)


## Metà dei punti in più: di tanto si sposta chi sta al centro.
static func lato() -> float:
	return floorf(extra() / 2.0)


## Da chiamare all'avvio e quando la finestra cambia misura. Dice se la larghezza è cambiata.
static func adatta(finestra: Window) -> bool:
	var reale := Vector2(finestra.size)
	if reale.x <= 0.0 or reale.y <= 0.0:
		return false  # finestra ridotta a icona
	var stretta := reale.x / reale.y < BASE.x / BASE.y
	var modo := Window.CONTENT_SCALE_ASPECT_KEEP if stretta else Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT
	if finestra.content_scale_aspect != modo:
		finestra.content_scale_aspect = modo
	var nuovo := BASE.x if stretta else maxf(BASE.x, finestra.get_visible_rect().size.x)
	if is_equal_approx(nuovo, largo):
		return false
	largo = nuovo
	return true
