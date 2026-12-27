## La pila al centro del tavolo: magie e abilità in attesa, con il testo di quello che fanno e i bersagli.
class_name PilaTavolo
extends RefCounted

var tavolo: Tavolo

## Fase 5 (mockup approvato l'8/12/2026): oggetti mostrati nella pila
const RIGHE_PILA := 3
var _pila_piena_vista := 0
var _righe_pila_disegnate := 0
## Sopra il tavolo (punti dello schermo): pila e fila degli attaccanti al centro, fra i riquadri; richiesta in
## basso a destra sopra i pulsanti; ultime azioni in basso a sinistra; avversari accanto ai loro riquadri.
## Finisce sopra i nomi delle tue creature. Si stringe quando ai lati le carte arrivano fino alla penisola.
static var PILA_3D: Rect2:
	get:
		return Rect2(Schermo.lato() + 510.0, 350, 420, 124) if stretta else Rect2(Schermo.lato() + 423.0, 350, 594, 124)
static var stretta := false
const PILA_OGGETTO_3D := 74.0
## Mentre scegli un bersaglio nella pila si vedono più oggetti, stretti fino alla sola carta: quello che cerchi non deve
## restare fra «gli altri sotto» (Issue #139).
const RIGHE_PILA_SCELTA := 10
## Sotto questa larghezza un oggetto mostra solo la carta, senza scritte.
const TESTO_MINIMO := 40.0


func _init(t: Tavolo) -> void:
	tavolo = t


## Pila leggibile (mockup Fase 5): una riga per oggetto, dall'alto, cioè nell'ordine in cui si risolve.
## Ogni riga ha la carta in piccolo, chi l'ha giocata e cosa fa. La carta che stai pagando va in cima.
## Dove sta la pila: al centro del tavolo.
func _rettangolo_pila() -> Rect2:
	return PILA_3D


func _pila(transito: Array) -> void:
	var righe := _righe_pila(transito)
	# Tavolo 3D (mockup): un pannello scuro al centro del tavolo, solo quando c'è qualcosa in pila
	if not righe.is_empty():
		tavolo._livello.add_child(Piano3D.pannello_scuro(_rettangolo_pila(), Stile.OTTONE_SCURO))
		_disegna_pila(righe, true)
	tavolo._pila_mostrata = righe.map(func(r: Dictionary) -> int: return int(r["carta"]))
	if tavolo._prova and righe.size() >= 2:
		_pila_piena_vista = maxi(_pila_piena_vista, righe.size())
	tavolo.prova._foto_pila(transito)


## I dati delle righe: prima le carte in lancio che Forge non ha ancora messo sulla pila, poi la pila.
func _righe_pila(transito: Array) -> Array:
	var oggetti := tavolo.stato.pila()
	var magie := {}
	for o in oggetti:
		if o.get("Ability") != true:
			magie[TestiTavolo._numero(o.get("SourceCard"), -1)] = true
	var righe: Array = []
	for c in transito:
		if not magie.has(c):
			righe.append({"carta": c, "chi": TestiTavolo._numero(tavolo.stato.carta(c).get("Controller"), -1),
				"testo": CartaVista._tipo_breve(tavolo.stato.stato_carta(c).get("Type")), "tipo": "lancio", "magia": true})
	for id in Tavolo._ids(tavolo.stato.partita().get("Stack")):
		var o := tavolo.stato.prendi("pila", id)
		var tipo := "magia"
		if o.get("Ability") == true:
			tipo = "innescata" if TestiTavolo._numero(o.get("SourceTrigger"), -1) >= 0 else "attivata"
		righe.append({"carta": TestiTavolo._numero(o.get("SourceCard"), -1), "chi": TestiTavolo._numero(o.get("ActivatingPlayer"), -1),
			"testo": _cosa_fa(o), "bersagli": _bersagli(o), "tipo": tipo, "magia": tipo == "magia", "oggetto": id})
	return righe


## L'oggetto della pila è uno di quelli che Forge ti fa scegliere (contromagie, copie). Due abilità della stessa carta
## sono oggetti diversi: conta il numero dell'oggetto, non quello della carta.
func _sceglibile_in_pila(riga: Dictionary) -> bool:
	return tavolo.stato.riferimento_in_selezione("bersagli", "pila", int(riga.get("oggetto", -1)))


## Forge ti fa scegliere almeno un oggetto della pila.
func _scelte_nella_pila() -> bool:
	return tavolo.stato.selezione.get("bersagli", []).any(func(b: Variant) -> bool:
		return b is Dictionary and String(b.get("rif", "")) == "pila")


## Si può scegliere anche altro: un giocatore, o una carta che non sta nella pila (la carta di una magia nella pila
## Forge la mette fra le carte e anche fra gli oggetti: è la stessa scelta).
func _scelte_fuori_dalla_pila() -> bool:
	return tavolo.stato.selezione.get("bersagli", []).any(func(b: Variant) -> bool:
				return b is Dictionary and String(b.get("rif", "")) != "pila") \
			or tavolo.stato.selezione.get("carte", []).any(func(c: Variant) -> bool:
				return tavolo.stato.carta(int(c)).get("Zone") != "Stack")


## I posti (nell'ordine della pila) degli oggetti da mostrare quando ce ne stanno solo «quante». Mentre scegli, prima
## quelli che puoi scegliere: una magia sotto dieci abilità innescate deve restare cliccabile.
func _posti_mostrati(righe: Array, quante: int) -> Array:
	var posti := range(righe.size())
	if righe.size() <= quante or not righe.any(_sceglibile_in_pila):
		return posti.slice(0, quante)
	var scelti := posti.filter(func(i: int) -> bool: return _sceglibile_in_pila(righe[i])).slice(0, quante)
	for i in posti:
		if scelti.size() >= quante:
			break
		if not i in scelti:
			scelti.append(i)
	scelti.sort()
	return scelti


## Cosa fa un oggetto della pila, senza le note tecniche di Forge tra parentesi quadre.
## Per una magia Forge ripete solo il nome: si mostra il tipo della carta.
func _cosa_fa(o: Dictionary) -> String:
	var testo := TestiTavolo._parola(o.get("Description")).strip_edges()
	var togli := RegEx.create_from_string("\\s*\\[[^\\]]*\\]\\s*$")
	testo = togli.sub(testo, "").strip_edges()
	var chiave := TestiTavolo._parola(o.get("Key"))
	var nome_tradotto := chiave.substr(0, chiave.find(" (")) if chiave.find(" (") > 0 else ""
	if o.get("Ability") != true and (testo == "" or testo == nome_tradotto):
		testo = CartaVista._tipo_breve(tavolo.stato.stato_carta(TestiTavolo._numero(o.get("SourceCard"), -1)).get("Type"))
	return testo


## Su chi va un oggetto della pila: «Bersagli: …», vuoto se non ne ha.
func _bersagli(o: Dictionary) -> String:
	var bersagli: Array = []
	for c in (o.get("TargetCards") if o.get("TargetCards") is Array else []):
		bersagli.append(TestiTavolo._parola(tavolo.stato.stato_carta(int(c)).get("Name"), "una carta coperta"))
	for g in (o.get("TargetPlayers") if o.get("TargetPlayers") is Array else []):
		bersagli.append("te" if int(g) == tavolo.stato.io() else TestiTavolo._parola(tavolo.stato.giocatore(int(g)).get("Name"), "un giocatore"))
	return "" if bersagli.is_empty() else "Bersagli: " + ", ".join(bersagli)


## Il suggerimento al passaggio del mouse su un oggetto della pila. Il mouse apre già la carta ingrandita: ripetere il suo
## testo faceva una striscia da un bordo all'altro del tavolo, sopra la carta e sopra la pila (partita del responsabile,
## 27/12/2026). Resta solo ciò che non si legge altrove: un'abilità che la carta non ha scritta, una carta coperta, i
## bersagli quando gli oggetti sono così stretti che si vede solo la carta.
func _suggerimento(r: Dictionary, largo: float) -> String:
	var righe: Array = []
	if largo < TESTO_MINIMO:
		righe.append(String(r.get("bersagli", "")))
	if not TestiTavolo.gia_sulla_carta(String(r["testo"]), tavolo.stato.stato_carta(int(r["carta"]))):
		righe.append(String(r["testo"]))
	return TestiTavolo.a_capo("\n".join(righe.filter(func(t: String) -> bool: return t != "")))


## La pila del tavolo 3D, come nel mockup: «Pila» in Alegreya a sinistra e a destra chi risponde a chi; sotto gli
## oggetti uno accanto all'altro, il primo a sinistra è quello in cima (si risolve per primo, bordo d'ottone).
## Ogni oggetto: la carta in piccolo (chi la lancia la vede volare qui), l'ordine, il nome e cosa fa.
## Al massimo RIGHE_PILA oggetti; se sono di più, a destra dice quanti restano sotto.
## «vere»: le carte in lancio sono quelle del tavolo (servono ai movimenti); nella prova finta no.
func _disegna_pila(righe: Array, vere: bool) -> int:
	var r := _rettangolo_pila()
	var titolo := tavolo._testo("Pila", Stile.TAVOLO_NOME, Stile.OTTONE_CHIARO)
	titolo.add_theme_font_override("font", Stile.TITOLO)
	titolo.position = r.position + Vector2(12, 8)
	tavolo._livello.add_child(titolo)
	if righe.is_empty():
		return 0
	var quante: int = mini(righe.size(), RIGHE_PILA_SCELTA if righe.any(_sceglibile_in_pila) else RIGHE_PILA)
	var destra := ""
	if righe.size() > quante:
		destra = ("…e altri %d" if righe.any(_sceglibile_in_pila) else "…e altri %d sotto") % (righe.size() - quante)
	elif righe.size() >= 2:
		var chi: int = righe[0]["chi"]
		var nome := TestiTavolo._parola(tavolo.stato.stato_carta(int(righe[0]["carta"])).get("Name"), "una carta")
		destra = ("Rispondi con %s" % nome) if chi == tavolo.stato.io() and not tavolo.stato.miei.is_empty() \
				else "%s risponde con %s" % [TestiTavolo._parola(tavolo.stato.giocatore(chi).get("Name"), "?"), nome]
	if destra != "":
		var largo_d := Stile.CARATTERE.get_string_size(destra, HORIZONTAL_ALIGNMENT_LEFT, -1, Stile.TESTO_S).x + 4.0
		largo_d = minf(largo_d, r.size.x - 90.0)
		var d := tavolo._scrivi(destra, r.position + Vector2(r.size.x - 12.0 - largo_d, 12), Stile.TESTO_S, Stile.TAVOLO_TESTO_TENUE)
		d.size = Vector2(largo_d, 18)
		d.clip_text = true
		d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tavolo._fisso(d)
	var largo := (r.size.x - 24.0 - 8.0 * (quante - 1)) / quante
	var posti := _posti_mostrati(righe, quante)
	for k in quante:
		var i: int = posti[k]
		_oggetto_pila_3d(righe[i], i, Rect2(r.position + Vector2(12.0 + k * (largo + 8.0), 40), Vector2(largo, PILA_OGGETTO_3D)), vere)
	return quante


func _oggetto_pila_3d(r: Dictionary, i: int, dove: Rect2, vera: bool) -> void:
	var c: int = r["carta"]
	var fondo := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Stile.PILA_PRIMA if i == 0 else Stile.PILA_ALTRA
	st.border_color = Stile.OTTONE_CHIARO if i == 0 else Stile.PILA_BORDO
	st.set_border_width_all(1)
	st.set_corner_radius_all(Stile.RAGGIO_PILA_3D)
	fondo.add_theme_stylebox_override("panel", st)
	fondo.position = dove.position
	fondo.size = dove.size
	fondo.mouse_filter = Control.MOUSE_FILTER_PASS
	if c >= 0 and not tavolo.stato.stato_carta(c).is_empty():
		tavolo.zoom._zoom_su(fondo, c)
	if vera and r["magia"] and tavolo.stato.scelta_sul_tavolo() and tavolo.stato.in_selezione("carte", c):
		# Una magia sulla pila che puoi scegliere (per esempio da neutralizzare): l'oggetto brilla e si tocca
		st.border_color = Stile.ROSA
		st.set_border_width_all(3)
		fondo.gui_input.connect(tavolo._su_clic.bind(tavolo._clic_carta.bind(c)))
		fondo.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tavolo._livello.add_child(fondo)
	if vera:
		tavolo._righe_pila_dove[c] = dove
	_righe_pila_disegnate += 1
	var posto := dove.position + Vector2(7, (dove.size.y - Tavolo.MINI.y) / 2.0)
	if vera and r["magia"] and c >= 0:
		tavolo.campo._metti_carta(c, posto, Tavolo.MINI)
	else:
		var s := tavolo.stato.stato_carta(c)
		var mini := CartaVista.dorso(Tavolo.MINI) if s.is_empty() else CartaVista.fronte(s, false, Tavolo.MINI)
		mini.position = posto
		mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tavolo._livello.add_child(mini)
	var chi: int = r["chi"]
	var etichetta: String = {"lancio": "in pagamento"}.get(String(r["tipo"]), "")
	var aspetta := vera and tavolo.stato.scelta_sul_tavolo() and c == TestiTavolo._numero(tavolo.stato.prompt.get("carta"), -1)
	if aspetta:
		etichetta = "tocca a te" if chi == tavolo.stato.io() else "aspetta la tua scelta"
	var ordine := ("1 · in cima" if i == 0 else str(i + 1)) + ((" · " + etichetta) if etichetta != "" else "")
	var x := Tavolo.MINI.x + 14.0
	var w := dove.size.x - x - 8.0
	fondo.tooltip_text = _suggerimento(r, w)
	if _sceglibile_in_pila(r):
		_tocco_pila(r, dove, st, fondo.tooltip_text)
	if w < TESTO_MINIMO:
		return  # tanti oggetti da scegliere: resta la carta, il testo è nello zoom e nel suggerimento
	var t_ordine := tavolo._testo(ordine.to_upper(), Stile.TESTO_XS,
			Stile.ROSA if aspetta else (Stile.OTTONE_CHIARO if etichetta != "" else Stile.PILA_ORDINE))
	t_ordine.clip_text = true
	t_ordine.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t_ordine.position = Vector2(x, 6)
	t_ordine.size = Vector2(w, 14)
	fondo.add_child(t_ordine)
	var tipo: String = {"innescata": " (innescata)", "attivata": " (attivata)"}.get(String(r["tipo"]), "")
	var t_nome := tavolo._testo(TestiTavolo._parola(tavolo.stato.stato_carta(c).get("Name"), "Carta coperta") + tipo, Stile.TESTO_M,
			Stile.TAVOLO_TESTO_FORTE)
	t_nome.add_theme_font_override("font", Stile.CARATTERE_FORTE)
	t_nome.clip_text = true
	t_nome.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t_nome.position = Vector2(x, 20)
	t_nome.size = Vector2(w, 20)
	fondo.add_child(t_nome)
	var di_chi := "tua" if chi == tavolo.stato.io() else "di " + TestiTavolo._parola(tavolo.stato.giocatore(chi).get("Name"), "?")
	# I bersagli per primi: il testo si taglia dopo due righe, e quelli non sono scritti sulla carta ingrandita
	var bersagli := String(r.get("bersagli", ""))
	var cosa := " · ".join([bersagli, String(r["testo"]).replace("\n", " · ")].filter(func(t: String) -> bool: return t != ""))
	var t_dett := tavolo._testo(di_chi + (" · " + cosa if cosa != "" else ""), Stile.TESTO_XS, Stile.PILA_DETTAGLIO)
	t_dett.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t_dett.clip_text = true
	t_dett.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t_dett.max_lines_visible = 2
	t_dett.position = Vector2(x, 41)
	t_dett.size = Vector2(w, dove.size.y - 45.0)
	fondo.add_child(t_dett)


## Un oggetto della pila da scegliere: bordo rosa come le altre scelte e un clic ovunque, anche sulla carta piccola.
func _tocco_pila(r: Dictionary, dove: Rect2, bordo: StyleBoxFlat, suggerimento: String) -> void:
	var id := int(r["oggetto"])
	bordo.border_color = Stile.ROSA
	bordo.set_border_width_all(4 if tavolo.stato.riferimento_in_selezione("scelte", "pila", id) else 3)
	var tocco := Control.new()
	tocco.position = dove.position
	tocco.size = dove.size
	tocco.tooltip_text = suggerimento
	tocco.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tocco.gui_input.connect(tavolo._su_clic.bind(tavolo._comando.bind({"azione": "pila", "id": id})))
	tocco.set_meta("pila", id)
	if not tavolo.stato.stato_carta(int(r["carta"])).is_empty():
		tavolo.zoom._zoom_su(tocco, int(r["carta"]))
	tavolo._livello.add_child(tocco)


## La carta in cima alla pila (-1 se la pila è vuota).
func _cima_pila() -> int:
	var pila := tavolo.stato.pila()
	return TestiTavolo._numero(pila[0].get("SourceCard"), -1) if not pila.is_empty() else -1
