## Velocità delle animazioni del tavolo (mockup «Animazioni di gioco», Issue #13).
##
## Tre scelte: normali, veloci (metà tempo) e spente (lo stato finale compare subito).
## La scelta resta salvata sul PC di chi gioca, in user://impostazioni.cfg.
class_name Movimenti
extends RefCounted

const SCELTE := ["normali", "veloci", "spente"]
const NOMI := {"normali": "Normali", "veloci": "Veloci", "spente": "Spente"}
const FILE := "user://impostazioni.cfg"

static var scelta := "normali"


static func carica() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) == OK:
		var s := String(cfg.get_value("tavolo", "animazioni", "normali"))
		if s in SCELTE:
			scelta = s


static func salva() -> void:
	var cfg := ConfigFile.new()
	cfg.load(FILE)
	cfg.set_value("tavolo", "animazioni", scelta)
	cfg.save(FILE)


## Mette la scelta data (dalle Opzioni del menu) e la salva; una che non esiste non cambia niente.
static func scegli(quale: String) -> void:
	if quale in SCELTE:
		scelta = quale
		salva()


## Passa alla scelta successiva (normali → veloci → spente → normali) e la salva.
static func prossima() -> void:
	scelta = SCELTE[(SCELTE.find(scelta) + 1) % SCELTE.size()]
	salva()


static func spente() -> bool:
	return scelta == "spente"


## Durata reale di un movimento che dura «secondi» a velocità normale.
static func durata(secondi: float) -> float:
	match scelta:
		"veloci":
			return secondi * 0.5
		"spente":
			return 0.0
	return secondi
