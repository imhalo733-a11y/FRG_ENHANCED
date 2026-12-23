## Il tavolo online prima della partita (Fase 9, Issue #138; mockup docs/mockup/ospita.dc.html e tavolo-amico.dc.html,
## approvati dal responsabile il 23/12/2026). Chi ospita decide i posti, copia l'invito e fa partire la partita; un amico
## sceglie il mazzo e preme «Ci sono». È «Nuova partita» con altri posti a destra: elenco dei mazzi, ricerca e colori
## sono gli stessi.
##
## Chi è seduto e chi è pronto lo dice il ponte di chi ospita, con «tavolo»: qui si disegna e si mandano richieste.
class_name SalaOnline
extends NuovaPartita

## Una richiesta di chi ospita al suo ponte («tavoloPosto», «tavoloMazzo»…).
signal richiesta(tipo: String, dati: Dictionary)
## L'amico ha premuto «Ci sono»: con questo mazzo (nome interno). Vuoto: ha premuto «Cambia».
signal pronto(mazzo: String)

const INVITO := Rect2(508, 750, 580, 66)
## Dove finiscono i pulsanti di una riga: a destra resta il posto per la spunta.
const DESTRA := 826.0

## Vero per chi ospita, falso per un amico.
var ospite := true

var _tavolo := {}
var _copiato := false
var _premuto := false
var _in_attesa := {}


## Quello che dice il ponte di chi ospita: {io, posti: [{chi, nome, pronto, mazzo}], invito, raggiungibile, completo}.
## Con il mouse premuto aspetta il rilascio: rifare le righe a metà clic toglierebbe il pulsante da sotto il puntatore.
func aggiorna(dati: Dictionary) -> void:
	if _premuto and not bool(dati.get("iniziata", false)):
		_in_attesa = dati
		return
	_in_attesa = {}
	var da_rifare := _tavolo.is_empty() or bool(dati.get("iniziata", false))
	var prima := _pronto_io()
	_tavolo = dati
	_avviso = ""
	_avversari = maxi(1, _posti_tavolo().size() - 1)
	if _scelgo_per == "ia" and (_posto + 1 >= _posti_tavolo().size() or _di(_posto + 1).get("chi") != "ia"):
		_scelgo_per = "tu"  # quel posto non è più di un'IA: l'elenco torna al tuo mazzo
		da_rifare = true
	_avviata = bool(dati.get("iniziata", false))
	if da_rifare or prima != _pronto_io():
		_costruisci()
	else:
		_aggiorna_scelta_avversari()
		_costruisci_posti()


func _input(e: InputEvent) -> void:
	if e is InputEventMouse:
		_premuto = e.button_mask != 0


func _process(_delta: float) -> void:
	if not _premuto and not _in_attesa.is_empty():
		aggiorna(_in_attesa)


func invito() -> String:
	var i: Variant = _tavolo.get("invito")
	return i if i is String else ""


func completo() -> bool:
	return bool(_tavolo.get("completo", false))


func mazzo_tuo() -> String:
	return _tu


## Chi ospita dice subito al ponte con che mazzo gioca: quello dell'ultima volta.
func manda_mazzo() -> void:
	if ospite and _indice(_tu) >= 0:
		richiesta.emit("tavoloMazzo", {"nome": _tu.trim_prefix(UTENTE), "origine": "utente" if _tu.begins_with(UTENTE) else "precostruito"})


## «Ci sono», o «Cambia» se eri già pronto.
func ci_sono(si: bool) -> void:
	if si and _indice(_tu) < 0:
		return
	_salva_scelte()
	pronto.emit(_tu if si else "")


# ---------------------------------------------------------------- scelte

func scegli_mazzo(nome: String) -> void:
	if _indice(nome) < 0 or (_scelgo_per == "ia" and nome.begins_with(UTENTE)) or (not ospite and _pronto_io()):
		return
	if _scelgo_per == "ia":
		_ie[_posto] = nome
		richiesta.emit("tavoloPosto", {"posto": _posto + 1, "chi": "ia", "mazzo": nome})
	else:
		_tu = nome
		if ospite:
			_salva_scelte()
			manda_mazzo()
	_avviso = ""
	_aggiorna_elenco()
	_costruisci_posti()


func scegli_avversari(n: int) -> void:
	richiesta.emit("tavoloAvversari", {"n": n})


func puo_iniziare() -> bool:
	return ospite and completo() and not _avviata


func inizia() -> void:
	if puo_iniziare():
		richiesta.emit("tavoloInizia", {})


func copia() -> void:
	if invito() == "":
		return
	DisplayServer.clipboard_set(invito())
	_copiato = true
	_costruisci_posti()
	await get_tree().create_timer(2.0).timeout
	_copiato = false
	_costruisci_posti()


# ---------------------------------------------------------------- disegno

func _costruisci() -> void:
	for f in get_children():
		remove_child(f)
		f.queue_free()
	_pulsanti_filtro.clear()
	_cerca = null
	_elenco = null
	_formato = "commander"
	add_child(Pezzi.sfondo())
	Pezzi.testata(self, "‹ Online", "Ospita" if ospite else "Tavolo di " + _nome_ospite(), func() -> void: indietro.emit())
	_aggiorna_scelta_avversari()
	_costruisci_elenco()
	if not ospite and _pronto_io():
		# Il mazzo è scelto: l'elenco si spegne finché non premi «Cambia»
		var velo := Panel.new()
		velo.name = "velo"
		velo.add_theme_stylebox_override("panel", Pezzi.stile(Color(Stile.TAVOLO_PANNELLO, 0.55), Stile.RIGA_BORDO, Stile.RAGGIO_FINESTRA_3D, 2))
		velo.position = PANNELLO.position
		velo.size = PANNELLO.size
		add_child(velo)
	_posti = Control.new()
	_posti.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_posti)
	_costruisci_posti()
	if _avviata:
		add_child(Pezzi.attesa("Preparo la partita…"))


## In alto a destra, solo per chi ospita.
func _aggiorna_scelta_avversari() -> void:
	for n in ["avversari", "scritta_avversari"]:
		Pezzi.togli(get_node_or_null(n))
	if not ospite:
		return
	var quanti := Pezzi.scelte([["1", "1"], ["2", "2"], ["3", "3"]], str(_avversari), Vector2(1412, 31),
			func(n: String) -> void: scegli_avversari(int(n)))
	quanti.name = "avversari"
	add_child(quanti)
	var scritta := Pezzi.testo("Avversari", Stile.MENU_TESTO, Stile.TAVOLO_TESTO)
	scritta.name = "scritta_avversari"
	add_child(scritta)
	scritta.position = Vector2(quanti.position.x - 11.0 - scritta.get_minimum_size().x, 40)


func _costruisci_posti() -> void:
	if _posti == null or not is_instance_valid(_posti):
		return
	for f in _posti.get_children():
		_posti.remove_child(f)
		f.queue_free()
	_attese_posti.clear()
	for k in _posti_tavolo().size():
		_riga_posto(k)
	if _avviso != "":
		var a := Pezzi.paragrafo(_avviso, Stile.TESTO_L, Stile.MENU_AVVISO, Vector2(INVITO.position.x, 758), INVITO.size.x)
		a.name = "avviso"
		_posti.add_child(a)
	elif ospite and _posti_tavolo().any(func(p: Dictionary) -> bool: return p.get("chi") == "libero"):
		_riquadro_invito()
	var b: Button
	if ospite:
		b = Pezzi.principale("Inizia la partita", Vector2(1112, 750), Vector2(300, 66), Stile.TAVOLO_PASSA, not puo_iniziare())
		b.pressed.connect(inizia)
	elif _pronto_io():
		b = Pezzi.principale("Aspetto " + _nome_ospite(), Vector2(1112, 750), Vector2(300, 66), Stile.TAVOLO_PASSA, true)
		b.clip_text = true
	else:
		b = Pezzi.principale("Ci sono", Vector2(1112, 750), Vector2(300, 66), Stile.TAVOLO_PASSA, _indice(_tu) < 0)
		b.pressed.connect(func() -> void: ci_sono(true))
	b.name = "inizia"
	_posti.add_child(b)


## L'invito da mandare agli amici: si vede finché c'è un posto libero.
func _riquadro_invito() -> void:
	var p := Pezzi.riquadro(INVITO, Stile.OTTONE_CHIARO, 2)
	p.name = "invito"
	_posti.add_child(p)
	var scritta := Pezzi.testo("Invito", Stile.TAVOLO_SIGLA, Stile.OTTONE_CHIARO, Stile.TITOLO)
	p.add_child(scritta)
	scritta.position = Vector2(22, 17)
	var x := 22.0 + scritta.get_minimum_size().x + 18.0
	var largo_copia := 90.0
	var codice := invito()
	p.add_child(Pezzi.riga(codice if codice != "" else "Lo preparo…", Stile.TAVOLO_NOME_MIO, Stile.TAVOLO_TESTO if codice != "" else Stile.TAVOLO_TESTO_TENUE,
			Rect2(x, 11, INVITO.size.x - x - largo_copia - 29.0, 44)))
	var b := Pezzi.pulsante("Copiato" if _copiato else "Copia", Vector2(INVITO.size.x - largo_copia - 11.0, 11), Vector2(largo_copia, 44))
	b.name = "copia"
	b.disabled = codice == ""
	b.pressed.connect(copia)
	p.add_child(b)
	if not bool(_tavolo.get("raggiungibile", true)):
		var a := Pezzi.testo("Da fuori casa tua gli amici potrebbero non entrare.", Stile.MENU_TESTO, Stile.MENU_AVVISO)
		a.name = "raggiungibile"
		a.position = Vector2(INVITO.position.x, INVITO.end.y + 10.0)
		_posti.add_child(a)


## Una riga, uguale per tutti: anello del posto, comandante, nome, pulsanti e la spunta di chi è pronto. «k» conta da te
## in poi, nel giro del tavolo: così ognuno sta dove sarà in partita, con il suo colore.
func _riga_posto(k: int) -> void:
	var p_dati := _di(k)
	var chi := String(p_dati.get("chi", "libero"))
	var io := k == 0
	var libero := chi == "libero"
	var lato: String = "tu" if io else String(LATI[_avversari][k - 1])
	var colore: Color = COLORI_POSTI[lato][0]
	var scelgo := (_scelgo_per == "tu" and (ospite or not _pronto_io())) if io else (_scelgo_per == "ia" and _posto == k - 1)
	var r := Rect2(POSTI.position + Vector2(0, k * PASSO_POSTI), POSTI.size)
	var p := Pezzi.riquadro(r, colore if scelgo else Stile.RIGA_BORDO, 2, colore if scelgo else Color.TRANSPARENT)
	p.name = "posto_tu" if io else "posto_%d" % k
	_posti.add_child(p)
	if libero:
		var vuoto := Control.new()
		vuoto.position = Vector2(24, 30)
		vuoto.size = Vector2(78, 78)
		vuoto.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vuoto.draw.connect(func() -> void:
			Pezzi.tratteggio(vuoto, Rect2(Vector2.ZERO, vuoto.size).grow(-1.5), 37.5, Stile.OTTONE_SPENTO, 3.0))
		p.add_child(vuoto)
	else:
		var nome := String(p_dati.get("nome", ""))
		var anello := Pezzi.anello("Tu" if io else ("IA" if chi == "ia" else nome.left(2)), Vector2(63, 69), 78.0, COLORI_POSTI[lato][1], colore, scelgo)
		anello.name = "anello"
		anello.mouse_filter = Control.MOUSE_FILTER_IGNORE
		anello.focus_mode = Control.FOCUS_NONE
		p.add_child(anello)
	var m := _mazzo_mostrato(k, p_dati)
	_quadro(p, m, libero, libero)

	var destra := DESTRA
	if io and ((ospite and _scelgo_per != "tu") or (not ospite and _pronto_io())):
		destra = _pulsante_riga(p, "cambia", "Cambia", destra, func() -> void:
			if ospite:
				scegli_per("tu")
			else:
				ci_sono(false))
	elif ospite and chi == "amico":
		destra = _pulsante_riga(p, "togli", "Togli", destra, func() -> void: richiesta.emit("tavoloTogli", {"posto": k}))
	elif ospite and not io:
		var gruppo := Pezzi.scelte([["amico", "Amico"], ["ia", "IA"]], "ia" if chi == "ia" else "amico", Vector2(destra, 50),
				func(s: String) -> void: richiesta.emit("tavoloPosto", {"posto": k, "chi": s, "mazzo": ""}))
		gruppo.name = "scelte"
		p.add_child(gruppo)
		destra = gruppo.position.x - 20.0
		if chi == "ia":
			if scelgo:
				destra = _pulsante_riga(p, "a_caso", "A caso", destra, func() -> void:
					richiesta.emit("tavoloPosto", {"posto": k, "chi": "ia", "mazzo": ""})
					scegli_per("tu"))
			else:
				destra = _pulsante_riga(p, "cambia", "Cambia", destra, func() -> void: scegli_per("ia", k - 1))
	if bool(p_dati.get("pronto", false)):
		var spunta := Spunta.new()
		spunta.name = "pronto"
		spunta.position = Vector2(846, 52)
		p.add_child(spunta)

	const X := 284.0
	if libero:
		p.add_child(Pezzi.riga("Posto libero", Stile.MENU_NOME, Stile.TAVOLO_TESTO_TENUE, Rect2(X, 49, destra - X, 40), Stile.TITOLO))
		return
	var comandante := ", ".join(PackedStringArray(m.get("comandanti", [])))
	var y := 24.0 if not m.is_empty() else 38.0
	p.add_child(Pezzi.riga(String(p_dati.get("nome", "")), Stile.MENU_NOME, Stile.TAVOLO_TESTO_FORTE, Rect2(X, y, destra - X, 34), Stile.TITOLO))
	y += 34.0
	if m.is_empty():
		comandante = "Mazzo a caso" if chi == "ia" else "Sceglie il mazzo" if not io else "Scegli un mazzo"
	p.add_child(Pezzi.riga(comandante, Stile.TESTO_L, Stile.TAVOLO_TESTO_TENUE, Rect2(X, y, destra - X, 24)))
	if not m.is_empty():
		var colori := Mana.icone(ElencoMazzi.simboli(m), 22.0)
		colori.position = Vector2(X, y + 29.0)
		p.add_child(colori)


## Un pulsante di una riga, che finisce a «destra»; torna dove può finire quello dopo.
func _pulsante_riga(p: Panel, nome: String, scritta: String, destra: float, fai: Callable) -> float:
	var largo := roundf(Stile.SANS_MEDIO.get_string_size(scritta, HORIZONTAL_ALIGNMENT_LEFT, -1, Stile.MENU_TESTO).x) + 38.0
	var b := Pezzi.pulsante(scritta, Vector2(destra - largo, 47), Vector2(largo, 44))
	b.name = nome
	b.pressed.connect(fai)
	p.add_child(b)
	return destra - largo - 20.0


## Il mazzo di una riga: quello che dice il tavolo; per te, finché non sei pronto, quello acceso nell'elenco.
func _mazzo_mostrato(k: int, p_dati: Dictionary) -> Dictionary:
	if k == 0 and not _pronto_io():
		return _voce(_tu)
	var m: Variant = p_dati.get("mazzo")
	return m if m is Dictionary else {}


func _titolo_elenco() -> String:
	return "Il tuo mazzo" if _scelgo_per == "tu" else "Mazzo dell'IA"


func _colore_scelta(m: Dictionary) -> Color:
	var nome := String(m.get("nome", ""))
	if nome == (String(_ie[_posto]) if _scelgo_per == "ia" else _tu):
		return COLORI_POSTI[_lato_acceso()][0]
	return Color.TRANSPARENT


# ---------------------------------------------------------------- aiuti

func _posti_tavolo() -> Array:
	return _tavolo.get("posti", [])


## Il posto «k» contando da te, nel giro del tavolo.
func _di(k: int) -> Dictionary:
	var posti := _posti_tavolo()
	return posti[(int(_tavolo.get("io", 0)) + k) % posti.size()] if not posti.is_empty() else {}


func _pronto_io() -> bool:
	return bool(_di(0).get("pronto", false))


func _nome_ospite() -> String:
	return String(_posti_tavolo()[0].get("nome", "")) if not _posti_tavolo().is_empty() else ""


## Solo il mazzo: formato, avversari e mazzi delle IA salvati restano quelli di «Nuova partita».
func _leggi_scelte() -> void:
	if not ricorda:
		return
	var cfg := ConfigFile.new()
	if cfg.load(FILE_IMPOSTAZIONI) != OK:
		return
	for sezione in ["online", "nuova_partita"]:
		var tu := String(cfg.get_value(sezione, "tu", ""))
		if _indice(tu) >= 0:
			_tu = tu
			return


func _salva_scelte() -> void:
	if not ricorda:
		return
	var cfg := ConfigFile.new()
	cfg.load(FILE_IMPOSTAZIONI)
	cfg.set_value("online", "tu", _tu)
	cfg.save(FILE_IMPOSTAZIONI)


## La spunta verde di chi è pronto.
class Spunta:
	extends Control

	func _init() -> void:
		size = Vector2(34, 34)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_circle(Vector2(17, 17), 16.75, Stile.GIOCATORE_TU, true, -1.0, true)
		draw_circle(Vector2(17, 17), 14.25, Stile.POSTO_TU, true, -1.0, true)
		draw_polyline(PackedVector2Array([Vector2(10, 17.5), Vector2(15, 22.5), Vector2(24.5, 12)]), Stile.TAVOLO_TESTO_FORTE, 3.2, true)
