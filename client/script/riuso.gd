## Riuso dei pezzi del tavolo fra un ridisegno e l'altro (23/12/2026, gioco fluido sui PC deboli).
##
## Prima ogni ridisegno buttava via tutto il tavolo e lo rifaceva da capo, anche quando era cambiata una carta sola:
## era la parte più lenta del client. Ora ogni pezzo (una carta, un mucchio, un ritratto…) ha una «chiave» con tutto
## quello da cui dipende il suo aspetto. Se la chiave è la stessa del ridisegno prima, il pezzo resta quello che c'è
## già e si sposta soltanto; se è cambiata, si butta e si rifà come sempre.
##
## Come si usa, dentro _ridisegna di tavolo.gd:
##   inizia([livelli])                   toglie tutto quello che non è un pezzo
##   prendi(nome, chiave, livello)       il pezzo di prima se è ancora buono, altrimenti {} (e quello vecchio sparisce)
##   tieni(nome, chiave, livello, da)    ricorda come pezzo i nodi aggiunti al livello dal posto «da» in poi
##   finisci()                           toglie i pezzi che questo ridisegno non ha usato
##
## Regola: nella chiave va TUTTO ciò che cambia l'aspetto, i clic e i suggerimenti del pezzo, e mai un Dictionary o un
## Array dello stato (cambiano sul posto e la chiave sembrerebbe sempre uguale): si mette il loro hash().
## La prova del client confronta ogni tanto il tavolo riusato con uno rifatto da capo (Riuso.impronta): se una chiave
## dimentica qualcosa, la CI fallisce e dice quale nodo è diverso.
class_name Riuso
extends RefCounted

var _pezzi := {}   # nome → {"chiave": Array, "nodi": Array, "livello": Node, …}
var _usati := {}   # nomi già presi o rifatti in questo ridisegno
var riusati := 0   # per la prova e per le misure: pezzi rimasti e pezzi rifatti
var rifatti := 0


func inizia(livelli: Array) -> void:
	_usati.clear()
	var tenuti := {}
	for nome in _pezzi.keys():
		var p: Dictionary = _pezzi[nome]
		if not _sano(p):
			_butta(nome)
			continue
		for n in p["nodi"]:
			tenuti[n] = true
	for livello: Node in livelli:
		for figlio in livello.get_children():
			if not tenuti.has(figlio):
				livello.remove_child(figlio)
				figlio.queue_free()


## Il pezzo va in cima al livello, come se fosse stato aggiunto adesso: l'ordine del disegno resta quello di sempre.
func prendi(nome: String, chiave: Array, livello: Node) -> Dictionary:
	if not _pezzi.has(nome):
		return {}
	var p: Dictionary = _pezzi[nome]
	if _usati.has(nome) or p["livello"] != livello or p["chiave"] != chiave or not _sano(p):
		if not _usati.has(nome):
			_butta(nome)
		return {}
	for n: Node in p["nodi"]:
		livello.move_child(n, -1)
	_usati[nome] = true
	riusati += 1
	return p


func tieni(nome: String, chiave: Array, livello: Node, da: int) -> Dictionary:
	rifatti += 1
	if _usati.has(nome):
		return {}  # disegnato due volte nello stesso ridisegno: il secondo non si riusa
	var nodi: Array = []
	for i in range(da, livello.get_child_count()):
		nodi.append(livello.get_child(i))
	var p := {"chiave": chiave, "nodi": nodi, "livello": livello}
	_pezzi[nome] = p
	_usati[nome] = true
	return p


func usato(nome: String) -> bool:
	return _usati.has(nome)


## Butta tutti i pezzi: il prossimo ridisegno rifà il tavolo da capo (la finestra ha cambiato forma).
func dimentica() -> void:
	for nome in _pezzi.keys():
		_butta(nome)


## Il pezzo di prima non serve più (la carta si rifà ogni volta, per esempio mentre il suo alone sfuma).
func lascia(nome: String) -> void:
	if _pezzi.has(nome) and not _usati.has(nome):
		_butta(nome)


func finisci() -> void:
	for nome in _pezzi.keys():
		if not _usati.has(nome):
			_butta(nome)


## Dimentica tutto: il prossimo ridisegno rifà il tavolo da capo (i nodi di adesso li toglie «inizia»).
func svuota() -> void:
	_usati.clear()
	_pezzi.clear()


func _sano(p: Dictionary) -> bool:
	if not is_instance_valid(p["livello"]):
		return false
	for n in p["nodi"]:
		if not is_instance_valid(n) or (n as Node).is_queued_for_deletion() or (n as Node).get_parent() != p["livello"]:
			return false
	return true


func _butta(nome: String) -> void:
	for n in _pezzi[nome]["nodi"]:
		if is_instance_valid(n):
			if (n as Node).get_parent() != null:
				(n as Node).get_parent().remove_child(n)
			(n as Node).queue_free()
	_pezzi.erase(nome)


# ---------------------------------------------------------------- prova: il tavolo riusato è uguale a quello rifatto

const _PROPRIETA := ["position", "size", "rotation", "scale", "pivot_offset", "modulate", "self_modulate", "visible",
	"clip_contents", "clip_children", "mouse_filter", "mouse_default_cursor_shape", "tooltip_text", "texture",
	"material", "color", "text", "disabled", "horizontal_alignment", "vertical_alignment", "autowrap_mode",
	"theme_override_styles/panel", "theme_override_styles/normal", "theme_override_fonts/font",
	"theme_override_font_sizes/font_size", "theme_override_colors/font_color"]


## Una riga per ogni nodo sotto «radice», con tutto quello che si vede e quello che succede con un clic.
static func impronta(radice: Node) -> PackedStringArray:
	var r := PackedStringArray()
	_scrivi_impronta(radice, 0, r)
	return r


## La prima riga diversa fra due impronte, per il messaggio della prova.
static func differenza(riusato: PackedStringArray, rifatto: PackedStringArray) -> String:
	for i in mini(riusato.size(), rifatto.size()):
		if riusato[i] != rifatto[i]:
			var da := 0
			while da < mini(riusato[i].length(), rifatto[i].length()) and riusato[i][da] == rifatto[i][da]:
				da += 1
			da = maxi(0, da - 40)
			return "nodo %d «%s»: riusato «…%s», rifatto «…%s»" % [i, riusato[i].strip_edges().left(60),
					riusato[i].substr(da, 200), rifatto[i].substr(da, 200)]
	var piu := riusato if riusato.size() > rifatto.size() else rifatto
	var troppi := PackedStringArray()
	for i in range(mini(riusato.size(), rifatto.size()), mini(piu.size(), mini(riusato.size(), rifatto.size()) + 4)):
		troppi.append("«%s»" % piu[i].strip_edges().left(300))
	return "riusato con %d nodi, rifatto con %d; in più: %s" % [riusato.size(), rifatto.size(), ", ".join(troppi)]


## Una risorsa si confronta per quello che contiene: stili e sfumature si rifanno a ogni disegno, ma sono uguali.
## Immagini, caratteri e materiali invece si tengono, quindi basta sapere che sono gli stessi.
static func _descrivi(risorsa: Resource) -> String:
	if risorsa is GradientTexture2D:
		(risorsa as GradientTexture2D).gradient.sample(0.0)  # Godot mette in ordine i punti solo quando servono
	elif not (risorsa is StyleBox or risorsa is Gradient):
		return "%s#%d" % [risorsa.get_class(), risorsa.get_instance_id()]
	var r := PackedStringArray()
	for p in risorsa.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_STORAGE and String(p["name"]) not in ["resource_name", "resource_path", "script"]:
			var v: Variant = risorsa.get(p["name"])
			r.append("%s:%s" % [p["name"], _descrivi(v) if v is Resource else str(v)])
	return "%s(%s)" % [risorsa.get_class(), " ".join(r)]


static func _scrivi_impronta(n: Node, livello: int, r: PackedStringArray) -> void:
	if n.is_queued_for_deletion():
		return
	var riga := "%s%s" % [" ".repeat(livello), n.get_class()]
	# Il perno conta solo se il nodo è girato o ingrandito: dopo un'animazione finita resta, ma non si vede
	var figura := n as Control
	var dritto := figura != null and figura.rotation == 0.0 and figura.scale == Vector2.ONE
	for nome in _PROPRIETA:
		if nome == "pivot_offset" and dritto:
			continue
		var v: Variant = n.get(nome)
		if v is Resource:
			riga += " %s=%s" % [nome, _descrivi(v)]
		elif v is Vector2:
			riga += " %s=%.2f,%.2f" % [nome, v.x, v.y]  # spostare un nodo cambia l'ultimo decimale delle misure
		elif v != null:
			riga += " %s=%s" % [nome, str(v)]
	for segnale in ["gui_input", "pressed", "mouse_entered"]:
		if n.has_signal(segnale):
			for c in n.get_signal_connection_list(segnale):
				var azione: Callable = c["callable"]
				riga += " %s:%s%s" % [segnale, azione.get_method(), str(azione.get_bound_arguments())]
	r.append(riga)
	for figlio in n.get_children():
		_scrivi_impronta(figlio, livello + 1, r)
