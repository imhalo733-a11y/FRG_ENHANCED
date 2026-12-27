## I movimenti: carte che volano da una zona all'altra, aloni, vita che cambia, suoni delle carte tappate. Qui si
## ricorda anche dov'era ogni carta prima del ridisegno.
class_name VoliTavolo
extends RefCounted

var tavolo: Tavolo

const ZONE := ["Hand", "Library", "Battlefield", "Graveyard", "Exile", "Command"]
const PRIMA_DEL_LANCIO: Array[String] = ["Hand", "Command", "Exile", "Graveyard", "Library"]  # da dove si lancia una carta
## id carta -> {zona, chi}: zona all'ultimo ridisegno (resta anche quando la carta è sulla pila)
var _zona_prima: Dictionary = {}
var _transito_dal: Dictionary = {}  # carta in lancio → «turno|fase» in cui è stata vista in lancio la prima volta
## Carte che stanno volando sul livello degli effetti: la carta vera resta invisibile
var _in_volo: Dictionary = {}
## id carta -> {fino (ms, 0 = finché non agisci), colore}: alone dell'ultima carta giocata
var _alone: Dictionary = {}
var _vita_prima: Dictionary = {}
var _scossa_fino: Dictionary = {}
var _rivelazioni: Array = []
## Per ogni carta che sta volando: quante copie volano ancora e quando finisce l'ultima (ms)
var _voli_attivi: Dictionary = {}
var _volo_fino: Dictionary = {}
var _tap_prima := {}
var _conteggio_animazioni := {"gioca": 0, "pesca": 0, "tappa": 0, "rivela": 0, "freccia": 0, "danno": 0, "cimitero": 0, "pila": 0, "colpo": 0, "morte": 0, "comandante": 0, "mana": 0}
var _nelle_zone: Dictionary = {}  # carta → {"zona", "chi"}, per _firma_zone
var _firma_zone: Array = []


func _init(t: Tavolo) -> void:
	tavolo = t


func _conta(tipo: String) -> void:
	_conteggio_animazioni[tipo] = int(_conteggio_animazioni.get(tipo, 0)) + 1


func _ridisegna_tra(ms: int) -> void:
	var quando: int = Time.get_ticks_msec() + maxi(0, ms)
	if tavolo._ridisegna_alle == 0 or quando < tavolo._ridisegna_alle:
		tavolo._ridisegna_alle = quando


func _centro_carta(id: int) -> Vector2:
	return tavolo._dove[id]["pos"] + tavolo._dove[id]["misura"] / 2.0


## La carta parte da dove si trovava prima del ridisegno e scivola al suo posto nuovo:
## rotazione sola (tappare, stappare) in 0,15 s, spostamento in 0,25 s.
func _muovi(vista: Control, id: int) -> void:
	if _in_volo.has(id):
		vista.modulate.a = 0.0
		return
	if tavolo._colpi.continua(id, vista):
		return
	if not tavolo._attuale.has(id) or Movimenti.spente():
		return
	var a: Dictionary = tavolo._attuale[id]
	var sul_piano := tavolo._piano.contiene(vista)
	if bool(a.get("piano", false)) != sul_piano:
		# Tavolo 3D: dalla mano (schermo) al campo (piano) o al contrario, la carta parte dal punto dove si vedeva
		var centro: Vector2 = Vector2(a["schermo"]) + vista.size / 2.0
		a = a.duplicate()
		a["pos"] = (Piano3D.sul_piano(centro) if sul_piano else centro) - vista.size / 2.0
	var fine_pos := vista.position
	var fine_rot := vista.rotation
	var sposta: bool = (a["pos"] as Vector2).distance_to(fine_pos) > 1.5
	var gira: bool = absf(float(a["rot"]) - fine_rot) > 0.01
	var scala: bool = a["scala"] != Vector2.ONE
	if not (sposta or gira or scala):
		return
	vista.position = a["pos"]
	vista.rotation = a["rot"]
	vista.scale = a["scala"]
	var durata := Movimenti.durata(0.15 if gira and not sposta else 0.25)
	var t := vista.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(vista, "position", fine_pos, durata)
	t.tween_property(vista, "rotation", fine_rot, durata)
	t.tween_property(vista, "scale", Vector2.ONE, durata)
	vista.set_meta("moto", t)
	vista.set_meta("arrivo", [fine_pos, fine_rot])
	tavolo._piano.segui(t, vista)
	# (solo una carta che si tappa o si stappa: le carte della mano a ventaglio girano anche quando cambia la mano)
	if gira and (absf(fine_rot) > 1.0 or absf(float(a["rot"])) > 1.0):
		_conta("tappa")


## Un tocco quando una carta in campo si tappa (anche con le animazioni spente).
func _suoni_tappate(giocatori: Array) -> void:
	var adesso := {}
	for g in giocatori:
		for c in tavolo.stato.zona(g, "Battlefield"):
			adesso[c] = tavolo.campo._tappata(c)
			if adesso[c] and _tap_prima.has(c) and not _tap_prima[c]:
				tavolo._suoni.suona("tappa")
	_tap_prima = adesso


## Alone sulla carta appena giocata: dorato per le tue (sfuma in 1 s), rosso per l'ultima dell'IA
## (resta finché non agisci).
func _metti_alone(vista: Control, id: int, misura: Vector2) -> void:
	if not _alone.has(id):
		return
	var al: Dictionary = _alone[id]
	var fino := int(al["fino"])
	var ora := Time.get_ticks_msec()
	if fino != 0 and ora >= fino:
		_alone.erase(id)
		return
	var bordo := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color.TRANSPARENT
	st.border_color = al["colore"]
	# Fase 8: un contorno pieno, senza il bagliore al neon che non appartiene al tavolo di casa
	st.set_border_width_all(3)
	st.set_corner_radius_all(Stile.RAGGIO)
	st.expand_margin_left = 4
	st.expand_margin_right = 4
	st.expand_margin_top = 4
	st.expand_margin_bottom = 4
	bordo.add_theme_stylebox_override("panel", st)
	bordo.size = misura
	bordo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vista.add_child(bordo)
	if fino != 0:
		var resta := (fino - ora) / 1000.0
		bordo.modulate.a = clampf(resta, 0.0, 1.0)
		var t := bordo.create_tween()
		t.tween_property(bordo, "modulate:a", 0.0, resta)
		tavolo._piano.segui(t, bordo)
		_ridisegna_tra(fino - ora)


## Per quanto il disco della vita resta rosso dopo un danno: finché si legge il numero (colpi.gd)
const VITA_ROSSA_MS := 1500


## La vita è cambiata: il numero compare sul ritratto (colpi.gd) e, se è scesa, il disco della vita resta rosso un
## momento. Quella tolta dagli attaccanti in fila scende dopo, un colpo alla volta (_vita_colpita).
func _cambio_vita(id: int, vita_ora: int) -> void:
	if _vita_prima.has(id) and int(_vita_prima[id]) != vita_ora:
		var differenza := vita_ora - int(_vita_prima[id])
		tavolo._colpi.vita(id, differenza)
		if differenza < 0:
			if tavolo._colpi.vita_da_vedere(id, vita_ora) < int(_vita_prima[id]):
				_scossa_fino[id] = Time.get_ticks_msec() + VITA_ROSSA_MS
			_conta("danno")
	_vita_prima[id] = vita_ora


## Il colpo di un attaccante in fila è arrivato: la vita scende e diventa rossa. Si cambia il numero già sul tavolo, senza
## ridisegnarlo tutto a ogni colpo: il ridisegno arriva quando il rosso si deve spegnere.
func _vita_colpita(id: int, vita_ora: int) -> void:
	_scossa_fino[id] = Time.get_ticks_msec() + VITA_ROSSA_MS
	_ridisegna_tra(VITA_ROSSA_MS)
	if tavolo.stato.eliminato(id):
		tavolo._da_ridisegnare = true
	var numero: Variant = tavolo.ritratti._numeri_vita.get(id)
	if is_instance_valid(numero):
		(numero as Label).text = str(vita_ora)
		(numero as Label).add_theme_color_override("font_color", Stile.TAVOLO_DANNO)
		((numero as Label).get_parent().get_theme_stylebox("panel") as StyleBoxFlat).border_color = Tavolo.ROSSO


## Se la vita è scesa da poco il disco è rosso. Dice se lo è.
func _vita_rossa(id: int, stile: StyleBoxFlat) -> bool:
	var ora := Time.get_ticks_msec()
	var fino := int(_scossa_fino.get(id, 0))
	if ora < fino:
		stile.border_color = Tavolo.ROSSO
		_ridisegna_tra(fino - ora)
	return ora < fino


## La carta è disegnata in questo ridisegno, da sola o dentro un mucchio di terre uguali.
## _dove ricorda anche i posti vecchi: da solo non basta (la freccia blu puntava nel vuoto).
func _disegnata(id: int) -> bool:
	if tavolo._viste.has(id):
		return tavolo._dove.has(id)
	for primo in tavolo._membri:
		if id in tavolo._membri[primo]:
			return tavolo._dove.has(id)
	return false


## Il rettangolo occupato da una carta disegnata (una carta tappata è girata attorno al centro).
func _rettangolo(id: int) -> Rect2:
	var d: Dictionary = tavolo._dove[id]
	var misura: Vector2 = d["misura"]
	if absf(sin(float(d["rot"]))) > 0.5:
		misura = Vector2(misura.y, misura.x)
	return Rect2(Vector2(d["pos"]) + Vector2(d["misura"]) / 2.0 - misura / 2.0, misura)


## Carte che hanno cambiato zona dall'ultimo ridisegno: pescare, giocare, morire.
## La zona precedente resta ricordata anche mentre la carta è sulla pila.
func _movimenti_di_zona(giocatori: Array, transito: Array) -> void:
	var adesso := _carte_nelle_zone(giocatori)
	if transito.is_empty() and not _zona_prima.is_empty() and is_same(adesso, tavolo._zone_mostrate):
		return  # nessuna carta ha cambiato zona dal ridisegno di prima
	if not transito.is_empty():
		adesso = adesso.duplicate()
	for c in transito:
		adesso[c] = {"zona": "Pila", "chi": TestiTavolo._numero(tavolo.stato.carta(c).get("Controller"), TestiTavolo._numero(_zona_prima[c]["chi"]))}
	var primo := _zona_prima.is_empty()
	tavolo._zone_mostrate = adesso
	# Una pedina che muore non arriva in nessuna zona: Forge la toglie e basta. (_attuale: era sul tavolo fino a ora)
	for c in tavolo._attuale:
		if not adesso.has(c) and _zona_prima.has(c) and String(_zona_prima[c]["zona"]) == "Battlefield" \
				and tavolo.stato.carta(c).get("Token") == true and not tavolo.stato.eliminato(int(_zona_prima[c]["chi"])):
			_muore(c, int(_zona_prima[c]["chi"]))
	for c in adesso:
		var prima: Variant = _zona_prima.get(c)
		_zona_prima[c] = adesso[c]
		if not primo and prima == null and String(adesso[c]["zona"]) == "Battlefield" and tavolo.stato.carta(c).get("Token") == true:
			_nasce(c)
			continue
		if primo or prima == null or String(prima["zona"]) == String(adesso[c]["zona"]):
			continue
		_cambio_zona(c, String(prima["zona"]), String(adesso[c]["zona"]), int(adesso[c]["chi"]))


## Una pedina nasce già in campo. Compare e basta, come sempre, salvo quando è pesante: allora cade sul tavolo da sopra il suo
## posto. Le pedine uguali di un mucchio stanno in una carta sola, e cadono una volta sola.
func _nasce(c: int) -> void:
	if tavolo._viste.has(c) and tavolo._dove.has(c):
		tavolo._entrate.entra(c, tavolo._dove[c]["pos"], tavolo._dove[c]["misura"], false)


## In che zona sta ogni carta e di chi è. A quattro sono centinaia di carte: si rifà solo se qualcuna si è mossa.
func _carte_nelle_zone(giocatori: Array) -> Dictionary:
	var firma: Array = []
	for g in giocatori:
		var dati := tavolo.stato.giocatore(g)
		firma.append(g)
		for z in ZONE:
			firma.append(hash(dati.get(z)))
	if firma != _firma_zone:
		_firma_zone = firma
		_nelle_zone = {}
		for g in giocatori:
			for z in ZONE:
				for c in tavolo.stato.zona(g, z):
					_nelle_zone[c] = {"zona": z, "chi": g}
	return _nelle_zone


## Carte uscite da dove si lanciano, o dalla pila, e ora sulla pila di Forge: lanciate, anche durante il pagamento.
func _in_transito(giocatori: Array) -> Array:
	var nelle_zone := _carte_nelle_zone(giocatori)
	# Mentre paghi, Forge ha già tolto la carta dalla mano ma la segna sulla pila solo a
	# pagamento finito: la carta di cui parla la richiesta in corso è già in lancio.
	var in_lancio := TestiTavolo._numero(tavolo.stato.prompt.get("carta"), -1)
	# Prova a 4 del 13/12/2026: «The Wise Mothman, IA 1 — in pagamento» restava nella pila per sempre, anche
	# dopo l'eliminazione di IA 1. Forge aveva tolto la carta dal gioco senza cambiarne più la zona, che restava
	# «Stack». Un lancio dura al massimo una fase: una carta ferma «in lancio» da una fase precedente, o di un
	# giocatore che non è più in partita, non è un lancio ma un ricordo vecchio e non si mostra.
	var fase := "%s|%s" % [str(tavolo.stato.partita().get("Turn")), str(tavolo.stato.partita().get("Phase"))]
	for c in _transito_dal.keys():
		if nelle_zone.has(c):
			_transito_dal.erase(c)
	var r: Array = []
	for c in _zona_prima:
		if nelle_zone.has(c) or String(_zona_prima[c]["zona"]) not in PRIMA_DEL_LANCIO + ["Pila"]:
			continue
		if TestiTavolo._parola(tavolo.stato.carta(c).get("Zone")) != "Stack" and c != in_lancio:
			continue
		var chi := TestiTavolo._numero(tavolo.stato.carta(c).get("Controller"), TestiTavolo._numero(_zona_prima[c]["chi"], -1))
		if tavolo.stato.eliminato(chi) or tavolo.stato.eliminato(TestiTavolo._numero(tavolo.stato.carta(c).get("Owner"), chi)):
			continue
		if not _transito_dal.has(c):
			_transito_dal[c] = fase
		elif String(_transito_dal[c]) != fase and c != in_lancio:
			continue
		r.append(c)
	r.sort()
	return r


func _cambio_zona(c: int, da: String, a: String, chi: int) -> void:
	if da == "Battlefield" and a != "Graveyard" and tavolo._colpi.aspetta(c):
		_resta_in_campo(c)
	var mio := chi == tavolo._basso
	var terra := CartaVista.e_terra(tavolo.stato.stato_carta(c))
	var partenza := _posto_prima(c, da, chi)
	if a == "Pila":
		# Lanciata: vola nella pila. Quella dell'IA prima si mostra al centro.
		_conta("pila")
		if tavolo._dove.has(c):
			var arrivo: Dictionary = tavolo._dove[c]
			_vola(c, partenza, arrivo["pos"], 0.0, arrivo["misura"], not mio, false, true)
	elif a == "Command":
		# Il comandante torna nella zona di comando: vola nel riquadro dorato e resta visibile
		if tavolo._dove.has(c):
			var arrivo: Dictionary = tavolo._dove[c]
			_vola(c, partenza, arrivo["pos"], 0.0, arrivo["misura"], false, false)
	elif a == "Hand" and da == "Pila":
		# Lancio annullato: la carta torna in mano
		if tavolo._dove.has(c):
			var arrivo: Dictionary = tavolo._dove[c]
			_vola(c, partenza, arrivo["pos"], 0.0, arrivo["misura"], false, false)
	elif a == "Battlefield":
		_conta("gioca")
		var comandante := tavolo._entrate.e_comandante(c, da)
		if comandante:
			_conta("comandante")
		var misura_prima: Vector2 = tavolo._dove_prima[c]["misura"] if tavolo._dove_prima.has(c) else CartaVista.GRANDE
		var suono := "gioca" if mio else "gioca_ia"
		# Una carta dell'IA che arriva dalla mano senza passare dalla pila prima si mostra al centro
		var mostra := da == "Hand" and not mio and not terra
		# Si solleva e si posa; una carta pesante cade. Il suono arriva quando tocca il tavolo (entrate.gd)
		var entra := tavolo._entrate.entra(c, partenza, misura_prima, comandante, "" if mostra else suono)
		if not entra:
			tavolo._suoni.suona(suono)
		if mio:
			_alone[c] = {"fino": Time.get_ticks_msec() + 1300, "colore": Stile.CHIARO}
		else:
			# Resta finché non agisci; da spettatore sfuma dopo 4 secondi
			_alone[c] = {"fino": 0 if tavolo.stato.io() >= 0 else Time.get_ticks_msec() + 4000, "colore": Stile.PENNA_ROSSA_CHIARA}
		tavolo._da_ridisegnare = true
		if not entra and tavolo._dove.has(c):
			var arrivo: Dictionary = tavolo._dove[c]
			_vola(c, partenza, arrivo["pos"], arrivo["rot"], arrivo["misura"], mostra, false)
	elif a == "Exile" and c in tavolo.stato.giocabili_dall_esilio():
		# La puoi giocare: vola accanto alla mano e resta lì (_mano_ventaglio)
		if tavolo._dove.has(c):
			var arrivo: Dictionary = tavolo._dove[c]
			_vola(c, partenza, arrivo["pos"], 0.0, arrivo["misura"], false, false)
	elif a == "Hand" and da == "Library":
		_conta("pesca")
		tavolo._suoni.suona("pesca")
		if tavolo._dove.has(c):
			var arrivo: Dictionary = tavolo._dove[c]
			_vola(c, partenza, arrivo["pos"], 0.0, arrivo["misura"], false, false)
	else:
		# Verso cimitero, esilio, grimorio o mano: la carta vola al mucchio e sparisce.
		# Una magia dell'IA risolta (dalla mano al cimitero) si mostra prima al centro.
		if a == "Graveyard":
			_conta("cimitero")
			if da == "Battlefield":
				_muore(c, chi)
				return
		var misura: Vector2 = tavolo._dove_prima[c]["misura"] if tavolo._dove_prima.has(c) else CartaVista.GRANDE
		_vola(c, partenza, _posto_mucchio(chi, a), 0.0, misura, da == "Hand" and not mio and not terra, true)


## Un permanente va dal campo al cimitero. Una creatura resta un attimo dov'era, sul piano, così si vede il colpo che la
## uccide (colpi.gd), e poi vola via. Le altre carte volano subito.
func _muore(c: int, chi: int) -> void:
	if not tavolo._colpi.aspetta(c):
		tavolo._suoni.suona("muore")  # se no suona quando il colpo arriva
	var misura: Vector2 = tavolo._dove_prima[c]["misura"] if tavolo._dove_prima.has(c) else CartaVista.GRANDE
	var partenza := _posto_prima(c, "Battlefield", chi)
	if misura.x > misura.y:
		# Era tappata: a volare è la carta dritta, dallo stesso centro
		partenza += Vector2(misura.x - misura.y, misura.y - misura.x) / 2.0
		misura = Vector2(misura.y, misura.x)
	if _resta_in_campo(c):
		_conta("morte")
	_vola(c, partenza, _posto_mucchio(chi, "Graveyard"), 0.0, misura, false, true)


## La creatura ha già lasciato il campo, ma una copia resta ferma dov'era finché si vede il colpo: il volo che segue parte dopo.
## Se il suo turno nella fila degli attaccanti non è ancora arrivato, copia e volo lo aspettano (colpi.gd, trattieni).
func _resta_in_campo(c: int) -> bool:
	var s := tavolo.stato.stato_carta(c)
	var prima: Dictionary = tavolo._attuale.get(c, {})
	var aspetta := tavolo._colpi.aspetta(c)
	if Movimenti.spente() or not prima.get("piano", false) or not (CartaVista.ha_forza(s) or aspetta):
		return false
	var girata := absf(float(prima["rot"])) > 0.5
	var resta := CartaVista.sul_tavolo(s, girata, prima["misura"], 1)
	resta.position = prima["pos"]
	resta.pivot_offset = Vector2(prima["misura"]) / 2.0
	resta.rotation = prima["rot"]
	resta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tavolo._colpi._cadute[c] = resta
	var quanto := Movimenti.durata(Colpi.ADDIO_DOPO if aspetta else Colpi.ADDIO)
	var saluto := tavolo._piano.saluta(resta, quanto)
	if aspetta:
		tavolo._colpi.trattieni(c, saluto)
	_volo_fino[c] = Time.get_ticks_msec() + int(quanto * 1000)
	return true


## Dove si trovava la carta prima di cambiare zona: il suo ultimo posto disegnato, o il mucchio.
func _posto_prima(c: int, zona: String, chi: int) -> Vector2:
	if tavolo.mano._lasciate.has(c):
		return Vector2(tavolo.mano._lasciate[c]["centro"]) - ManoTavolo.MANO_3D / 2.0  # trascinata dalla mano
	if tavolo._attuale.has(c):
		return tavolo._attuale[c].get("schermo", tavolo._attuale[c]["pos"])
	if tavolo._dove_prima.has(c):
		return tavolo._dove_prima[c]["pos"]
	return _posto_mucchio(chi, zona)


func _posto_mucchio(chi: int, zona: String) -> Vector2:
	if tavolo._posti_mucchi.has(chi) and tavolo._posti_mucchi[chi].has(zona):
		return tavolo._posti_mucchi[chi][zona]
	var basso := chi == tavolo._basso
	match zona:
		# Pile di 56×78 (Fase 7): le tue in fila prima della zona di comando, quelle dell'avversario in alto a destra
		"Library":
			return Vector2(48, 630) if basso else Vector2(1100.0 + Schermo.extra(), 50)
		"Graveyard":
			return Vector2(122, 630) if basso else Vector2(1180.0 + Schermo.extra(), 50)
		"Exile":
			return Vector2(196, 630) if basso else Vector2(1260.0 + Schermo.extra(), 50)
		"Command":
			return Vector2(274, 606) if basso else Vector2(Schermo.lato() + 944.0, 30)
		"Hand":
			return Vector2(Tavolo.LARGHEZZA / 2 - 42, 762) if basso else Vector2(Tavolo.LARGHEZZA / 2 - 28, -40)
	return Vector2(Tavolo.LARGHEZZA / 2 - 42, 380)


## Una copia della carta vola sul livello degli effetti; la carta vera resta invisibile finché non atterra.
## «rivela»: la carta esce coperta, si gira in grande e resta 0,6 s (un clic salta): al suo posto nella pila se
## «nella_pila», altrimenti al centro del tavolo.
## «sparisce»: all'arrivo la copia si scurisce e svanisce (cimitero, esilio).
func _vola(c: int, da: Vector2, arrivo: Vector2, rotazione: float, misura: Vector2, rivela: bool, sparisce: bool,
		nella_pila := false) -> void:
	if Movimenti.spente():
		return
	if tavolo.mano._lasciate.has(c):
		da = Vector2(tavolo.mano._lasciate[c]["centro"]) - misura / 2.0  # trascinata: il centro resta dove l'hai lasciata
	var s := tavolo.stato.stato_carta(c)
	var volo := Control.new()
	volo.size = misura
	volo.pivot_offset = misura / 2
	volo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# (tavolo 3D: la carta intera, come in mano e nell'ingrandimento)
	var faccia := CartaVista.dorso(misura) if s.is_empty() \
			else (CartaVista.intera(s, misura))
	faccia.mouse_filter = Control.MOUSE_FILTER_IGNORE
	volo.add_child(faccia)
	volo.position = da
	tavolo._effetti.add_child(volo)
	if not sparisce:
		_in_volo[c] = true
		_voli_attivi[c] = int(_voli_attivi.get(c, 0)) + 1
		if tavolo._viste.has(c) and is_instance_valid(tavolo._viste[c]):
			tavolo._viste[c].modulate.a = 0.0
	var t := volo.create_tween()
	# Se la stessa carta sta ancora volando (per esempio mostrata al centro e poi in pila),
	# questo volo aspetta la fine del precedente
	var ora := Time.get_ticks_msec()
	var attesa := maxi(0, int(_volo_fino.get(c, 0)) - ora) / 1000.0
	var totale := attesa + Movimenti.durata(0.35 if sparisce else 0.25)
	if attesa > 0.0:
		volo.visible = false
		t.tween_interval(attesa)
		t.tween_callback(func() -> void: volo.visible = true)
	if rivela and not s.is_empty():
		totale += Movimenti.durata(0.9)
		_conta("rivela")
		var dorso := CartaVista.dorso(misura)
		volo.add_child(dorso)
		volo.scale = Vector2(0.6, 0.6)
		# Verso la pila si gira già al suo posto: la carta va dritta lì, senza passare dal centro (chiesto dal
		# responsabile il 13/12/2026). Le altre si girano al centro del tavolo.
		var centro := arrivo if nella_pila else Vector2(Tavolo.LARGHEZZA / 2, 430) - misura / 2
		t.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(volo, "position", centro, Movimenti.durata(0.2))
		t.parallel().tween_property(volo, "scale", Vector2(0.04, 1.6), Movimenti.durata(0.2))
		t.tween_callback(dorso.queue_free)
		t.tween_property(volo, "scale", Vector2(1.6, 1.6), Movimenti.durata(0.1))
		t.tween_callback(tavolo.prova._foto_una.bind("animazione-carta-ia.png"))
		t.tween_interval(Movimenti.durata(0.6))
		_rivelazioni.append(t)
	elif not sparisce:
		volo.scale = Vector2(1.08, 1.08)
	if sparisce:
		t.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		t.tween_property(volo, "position", arrivo, Movimenti.durata(0.35))
		t.parallel().tween_property(volo, "scale", Vector2(0.6, 0.6), Movimenti.durata(0.35))
		t.parallel().tween_property(volo, "modulate", Stile.CARTA_IN_VOLO_SPENTA, Movimenti.durata(0.35))
	else:
		t.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(volo, "position", arrivo, Movimenti.durata(0.25))
		t.parallel().tween_property(volo, "scale", Vector2.ONE, Movimenti.durata(0.25))
		t.parallel().tween_property(volo, "rotation", rotazione, Movimenti.durata(0.25))
	t.tween_callback(_atterra.bind(c, volo, t, sparisce))
	_volo_fino[c] = ora + int(totale * 1000)
	if tavolo._colpi.aspetta(c):
		tavolo._colpi.trattieni(c, t)


func _atterra(c: int, volo: Control, t: Tween, sparisce: bool) -> void:
	volo.queue_free()
	_rivelazioni.erase(t)
	if sparisce:
		return
	_voli_attivi[c] = int(_voli_attivi.get(c, 1)) - 1
	if int(_voli_attivi[c]) > 0:
		return
	_voli_attivi.erase(c)
	_in_volo.erase(c)
	if tavolo._viste.has(c) and is_instance_valid(tavolo._viste[c]):
		tavolo._viste[c].modulate.a = 1.0
		if tavolo._piano.contiene(tavolo._viste[c]):
			tavolo._piano.sveglia(0)
