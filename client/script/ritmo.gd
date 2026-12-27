## Il ritmo degli avversari: fra una loro azione e la seguente passa almeno un secondo, così si riesce a seguirla
## (chiesto dal beta tester, scelto dal responsabile il 27/12/2026). In 60 giri su 113 delle partite a 4 registrate
## c'erano almeno cinque azioni in cinque secondi.
##
## Forge gioca alla sua velocità: è il tavolo che trattiene i messaggi (tavolo.gd, _in_sospeso) e li mostra con calma.
## Si contano a parte le cose che arrivano (magie, abilità, terre, attacchi) e quelle che si risolvono: una magia
## lanciata e risolta costa un'attesa sola, dieci inneschi messi insieme sulla pila si risolvono uno alla volta.
class_name Ritmo
extends RefCounted

## Secondi a velocità normale (Movimenti.durata() li adatta: metà con «Veloci», niente con «Spente»)
const MOSSA := 1.0
const UGUALE := 0.3  ## la stessa carta di fila: come le tue abilità uguali, che il ponte risolve in fretta
const TERRA := -2
const ATTACCO := -3

var _ultime: Dictionary = {}  # «arriva» o «esce» → {ms, fonte}


## Che cosa fanno gli avversari in un messaggio non ancora applicato: «arriva» e «esce» → la carta da cui viene.
## Vuoto se il messaggio non mostra nessuna loro azione, o se stai solo guardando una partita fra IA.
static func azioni(m: Dictionary, stato: StatoPartita) -> Dictionary:
	var trovate := {}
	if String(m.get("tipo", "")) != "delta" or stato.miei.is_empty():
		return trovate
	var io := stato.io()
	var dati: Dictionary = m.get("dati", {})
	var partita := {}
	for o in dati.get("modificati", []):
		if String(o.get("tipo", "")) == "partita":
			partita = o.get("proprieta", {})
	for o in dati.get("nuovi", []):
		if String(o.get("tipo", "")) == "pila" and _di_un_altro(o.get("proprieta", {}), io):
			trovate["arriva"] = Cronistoria._numero(o["proprieta"].get("SourceCard"), -1)
	if partita.get("Stack") is Array:
		var resta: Array = partita["Stack"].map(func(n: Variant) -> int: return int(n))
		var prima: Variant = stato.partita().get("Stack")
		for n in (prima if prima is Array else []):
			var oggetto := stato.prendi("pila", int(n))
			if not int(n) in resta and _di_un_altro(oggetto, io):
				trovate["esce"] = Cronistoria._numero(oggetto.get("SourceCard"), -1)
	if Cronistoria._numero(partita.get("PlayerTurn", stato.partita().get("PlayerTurn")), -1) != io:
		for e in dati.get("eventi", []):
			var evento := String(e.get("tipo", ""))
			if evento.ends_with("LandPlayed"):
				trovate["arriva"] = TERRA
			elif evento.ends_with("AttackersDeclared") and partita.get("CombatView") is Array and not partita["CombatView"].is_empty():
				trovate["arriva"] = ATTACCO
	return trovate


static func _di_un_altro(oggetto: Dictionary, io: int) -> bool:
	var chi := Cronistoria._numero(oggetto.get("ActivatingPlayer"), -1)
	return chi >= 0 and chi != io


## Vero se è troppo presto per mostrare queste azioni. «ora» in millisecondi.
func presto(trovate: Dictionary, ora: int) -> bool:
	for k in trovate:
		if _ultime.has(k):
			var uguale: bool = trovate[k] >= 0 and trovate[k] == _ultime[k]["fonte"]
			if ora < int(_ultime[k]["ms"]) + int(Movimenti.durata(UGUALE if uguale else MOSSA) * 1000.0):
				return true
	return false


func segna(trovate: Dictionary, ora: int) -> void:
	for k in trovate:
		_ultime[k] = {"ms": ora, "fonte": trovate[k]}


func svuota() -> void:
	_ultime.clear()
