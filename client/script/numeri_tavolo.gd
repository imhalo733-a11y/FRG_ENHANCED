## Le finestre in cui scrivi o dividi un numero: il valore di X, un testo da scrivere, il danno e il mana da dividere.
## La cornice, i pulsanti e la risposta al ponte sono in FinestreTavolo.
class_name NumeriTavolo
extends RefCounted

var tavolo: Tavolo

var _danni: Array = []
## Fase 6 (Issue #36): testo o numero scritto, numero oltre l'elenco di Forge («Altro…»)
var _testo_scritto := ""
var _scrivi_attivo := false
var _numero_libero := -1
var _conferma_scritta: Button
var _riga_mana: Label  # la riga «Paghi N mana…» di una scelta di X, aggiornata mentre scrivi il numero
const NUMERO_MASSIMO := 999
const DOMANDA_DANNO := "%s infligge %d danni. Dividili tra le creature che la bloccano."
const ALTEZZA_RIGA_MANA := 52
const ALTEZZA_RIGA_DIVIDI := 84


func _init(t: Tavolo) -> void:
	tavolo = t


func _contenuto_numero(r: Dictionary, colonna: VBoxContainer) -> void:
	var opzioni: Array = r.get("opzioni", [])
	var numeri := tavolo.finestre._numeri_opzioni(opzioni)
	# Fase 6: con «altroNumero» l'ultima voce è «Altro…» di Forge e il numero può superare l'elenco
	var altro := bool(r.get("altroNumero", false))
	if _numero_libero < 0 and (tavolo.finestre._scelte_richiesta.is_empty() or not int(tavolo.finestre._scelte_richiesta[0]) in numeri):
		tavolo.finestre._scelte_richiesta = [numeri[0]]
	var posto := numeri.find(int(tavolo.finestre._scelte_richiesta[0]))
	var valore := _valore_numero()
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 24)
	fila.custom_minimum_size = Vector2(colonna.size.x, 120)
	var meno := tavolo.finestre._pulsante_finestra("−", posto > 0 or _numero_libero >= 0, func() -> void: _sposta_numero(-1))
	meno.custom_minimum_size = Vector2(64, 64)
	meno.add_theme_font_size_override("font_size", 30)
	meno.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fila.add_child(meno)
	if altro:
		# Si può anche scrivere il numero con la tastiera
		var campo := _campo_numero(str(valore))
		campo.text_changed.connect(func(t: String) -> void:
			if t.strip_edges().is_valid_int() and not t.strip_edges().begins_with("-") and not t.strip_edges().begins_with("+"):
				_imposta_numero(clampi(int(t.strip_edges()), tavolo.finestre._valore_opzione(numeri[0]), NUMERO_MASSIMO))
				if is_instance_valid(_conferma_scritta):
					_conferma_scritta.text = "Conferma · %d" % _valore_numero()
					_conferma_scritta.disabled = not TestiTavolo.numero_pagabile(r.get("mana"), _valore_numero())
				if is_instance_valid(_riga_mana) and r.get("mana") is Dictionary:
					var righe := TestiTavolo.righe_mana(r.get("mana"), _valore_numero())
					_riga_mana.text = righe["scelta"]
					_riga_mana.add_theme_color_override("font_color", Stile.PENNA_ROSSA_CHIARA if righe["troppo"] else tavolo.finestre._c_tenue()))
		fila.add_child(campo)
	else:
		var cifra := tavolo._testo(str(valore), 56, tavolo.finestre._c_testo())
		cifra.custom_minimum_size = Vector2(140, 80)
		cifra.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cifra.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fila.add_child(cifra)
	var piu := tavolo.finestre._pulsante_finestra("+", posto < numeri.size() - 1 or (altro and valore < NUMERO_MASSIMO),
			func() -> void: _sposta_numero(1))
	piu.custom_minimum_size = Vector2(64, 64)
	piu.add_theme_font_size_override("font_size", 30)
	piu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fila.add_child(piu)
	colonna.add_child(fila)
	var limiti := tavolo._testo("da %s in su: scrivi il numero o usa − e +" % TestiTavolo._parola(opzioni[numeri[0]].get("testo")) if altro \
			else "da %s a %s" % [TestiTavolo._parola(opzioni[numeri[0]].get("testo")), TestiTavolo._parola(opzioni[numeri[-1]].get("testo"))],
			13, tavolo.finestre._c_tenue())
	limiti.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	limiti.custom_minimum_size = Vector2(colonna.size.x, 0)
	colonna.add_child(limiti)
	var mana: Dictionary = r.get("mana") if r.get("mana") is Dictionary else {}
	if not mana.is_empty():
		var righe := TestiTavolo.righe_mana(mana, valore)
		var disponibile := tavolo._testo(righe["disponibile"], 15, tavolo.finestre._c_testo())
		disponibile.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		disponibile.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		disponibile.custom_minimum_size = Vector2(colonna.size.x, 0)
		colonna.add_child(disponibile)
		_riga_mana = tavolo._testo(righe["scelta"], 14, Stile.PENNA_ROSSA_CHIARA if righe["troppo"] else tavolo.finestre._c_tenue())
		_riga_mana.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_riga_mana.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_riga_mana.custom_minimum_size = Vector2(colonna.size.x, 0)
		colonna.add_child(_riga_mana)
	var pulsanti := HBoxContainer.new()
	pulsanti.alignment = BoxContainer.ALIGNMENT_END
	pulsanti.add_theme_constant_override("separation", 12)
	pulsanti.custom_minimum_size = Vector2(colonna.size.x, 0)
	if not mana.is_empty() and TestiTavolo._numero(mana.get("puoi")) > 0 and TestiTavolo._numero(mana.get("puoi")) != valore:
		var massimo := TestiTavolo._numero(mana.get("puoi"))
		pulsanti.add_child(tavolo.finestre._pulsante_secondario("Il massimo · %d" % massimo, func() -> void:
			_imposta_numero(massimo)
			tavolo._da_ridisegnare = true))
	if int(r.get("min", 1)) == 0:
		# «Uno o nessuno» di Forge: senza numero la magia o l'abilità si annulla
		pulsanti.add_child(tavolo.finestre._pulsante_secondario("Annulla", func() -> void: tavolo.finestre._rispondi([])))
	# Prova sulla 0.7.0-alpha.18 (Magmaquake): un X che non si può pagare non si conferma
	_conferma_scritta = tavolo.finestre._pulsante_finestra("Conferma · %d" % valore, TestiTavolo.numero_pagabile(mana, valore), _conferma_numero)
	pulsanti.add_child(_conferma_scritta)
	colonna.add_child(pulsanti)


## Il numero scelto: quello oltre l'elenco («Altro…») o quello dell'opzione scelta.
func _valore_numero() -> int:
	if _numero_libero >= 0:
		return _numero_libero
	return tavolo.finestre._valore_opzione(int(tavolo.finestre._scelte_richiesta[0]))


## Sceglie un valore: un'opzione dell'elenco se c'è, altrimenti «Altro…» con il numero (solo con «altroNumero»).
func _imposta_numero(v: int) -> void:
	var numeri := tavolo.finestre._numeri_opzioni(tavolo.stato.richiesta.get("opzioni", []))
	for i in numeri:
		if tavolo.finestre._valore_opzione(i) == v:
			tavolo.finestre._scelte_richiesta = [i]
			_numero_libero = -1
			return
	if bool(tavolo.stato.richiesta.get("altroNumero", false)) and v > tavolo.finestre._valore_opzione(numeri[-1]):
		tavolo.finestre._scelte_richiesta = [(tavolo.stato.richiesta.get("opzioni", []) as Array).size() - 1]
		_numero_libero = v


func _sposta_numero(passo: int) -> void:
	var numeri := tavolo.finestre._numeri_opzioni(tavolo.stato.richiesta.get("opzioni", []))
	if bool(tavolo.stato.richiesta.get("altroNumero", false)):
		_imposta_numero(clampi(_valore_numero() + passo, tavolo.finestre._valore_opzione(numeri[0]), NUMERO_MASSIMO))
	else:
		var posto := clampi(numeri.find(int(tavolo.finestre._scelte_richiesta[0])) + passo, 0, numeri.size() - 1)
		tavolo.finestre._scelte_richiesta = [numeri[posto]]
	tavolo._da_ridisegnare = true


func _conferma_numero() -> void:
	if _numero_libero >= 0:
		tavolo.finestre._rispondi_con({"scelte": [(tavolo.stato.richiesta.get("opzioni", []) as Array).size() - 1], "numero": _numero_libero})
	else:
		tavolo.finestre._rispondi(tavolo.finestre._scelte_richiesta.duplicate())


## Campo per scrivere un numero, grande e centrato; resta attivo anche quando la finestra si ridisegna.
func _campo_numero(testo: String) -> LineEdit:
	var campo := LineEdit.new()
	campo.text = testo
	campo.custom_minimum_size = Vector2(160, 80)
	campo.alignment = HORIZONTAL_ALIGNMENT_CENTER
	campo.add_theme_font_size_override("font_size", 44)
	campo.max_length = 3
	campo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	campo.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_tieni_attivo(campo)
	return campo


## Il campo da scrivere riprende il cursore dopo ogni ridisegno della finestra (se era attivo).
func _tieni_attivo(campo: LineEdit) -> void:
	if _scrivi_attivo:
		var prendi := func() -> void:
			if is_instance_valid(campo) and campo.is_inside_tree():
				campo.grab_focus()
				campo.caret_column = campo.text.length()
		prendi.call_deferred()
	campo.focus_entered.connect(func() -> void: _scrivi_attivo = true)
	campo.focus_exited.connect(func() -> void: _scrivi_attivo = false)


## Fase 6 (Issue #36): testo o numero da scrivere senza elenco. In partita è il numero che Forge chiede dopo
## «Altro…», quando il ponte non lo conosce già (per esempio perché il primo era troppo grande).
func _contenuto_scrivi(r: Dictionary, colonna: VBoxContainer) -> void:
	var numerico := bool(r.get("numerico", false))
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 24)
	fila.custom_minimum_size = Vector2(colonna.size.x, 110)
	var campo: LineEdit
	if numerico:
		var meno := tavolo.finestre._pulsante_finestra("−", _scritto_valido() and int(_testo_scritto) > 0, func() -> void: _sposta_scritto(-1))
		meno.custom_minimum_size = Vector2(64, 64)
		meno.add_theme_font_size_override("font_size", 30)
		meno.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(meno)
		campo = _campo_numero(_testo_scritto)
		campo.max_length = 9
		campo.custom_minimum_size = Vector2(220, 80)
	else:
		campo = LineEdit.new()
		campo.text = _testo_scritto
		campo.custom_minimum_size = Vector2(colonna.size.x - 40, 48)
		campo.add_theme_font_size_override("font_size", 18)
		_tieni_attivo(campo)
	campo.text_changed.connect(func(t: String) -> void:
		_testo_scritto = t
		if is_instance_valid(_conferma_scritta):
			_conferma_scritta.disabled = not _scritto_valido())
	campo.text_submitted.connect(func(_t: String) -> void:
		if _scritto_valido():
			tavolo.finestre._rispondi_testo(_testo_scritto.strip_edges()))
	fila.add_child(campo)
	if numerico:
		var piu := tavolo.finestre._pulsante_finestra("+", true, func() -> void: _sposta_scritto(1))
		piu.custom_minimum_size = Vector2(64, 64)
		piu.add_theme_font_size_override("font_size", 30)
		piu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(piu)
	colonna.add_child(fila)
	var pulsanti := HBoxContainer.new()
	pulsanti.alignment = BoxContainer.ALIGNMENT_END
	pulsanti.add_theme_constant_override("separation", 12)
	pulsanti.custom_minimum_size = Vector2(colonna.size.x, 0)
	pulsanti.add_child(tavolo.finestre._pulsante_secondario("Annulla", func() -> void: tavolo.finestre._rispondi_testo(null)))
	_conferma_scritta = tavolo.finestre._pulsante_finestra("Conferma", _scritto_valido(), func() -> void:
		tavolo.finestre._rispondi_testo(_testo_scritto.strip_edges()))
	pulsanti.add_child(_conferma_scritta)
	colonna.add_child(pulsanti)


## Un numero da scrivere vale solo se è fatto di cifre; un testo libero vale sempre.
func _scritto_valido() -> bool:
	if not bool(tavolo.stato.richiesta.get("numerico", false)):
		return true
	var t := _testo_scritto.strip_edges()
	return t.is_valid_int() and not t.begins_with("-") and not t.begins_with("+")


func _sposta_scritto(passo: int) -> void:
	var v := int(_testo_scritto.strip_edges()) if _scritto_valido() else 0
	_testo_scritto = str(maxi(0, v + passo))
	tavolo._da_ridisegnare = true


## Altezza della finestra della divisione del danno: margini, domanda, regola dell'ordine, una riga per creatura
## (e per il giocatore attaccato), «Da assegnare» e «Conferma».
func _altezza_danno(r: Dictionary) -> float:
	var attaccante := TestiTavolo._parola(tavolo.stato.stato_carta(int(r.get("attaccante", -1))).get("Name"), "La creatura")
	var alta := 36.0 + FinestreTavolo._altezza_testo(DOMANDA_DANNO % [attaccante, int(r.get("danno", 0))], 15, 512.0) + 8.0
	if TestiTavolo.testo_forge(TestiTavolo._parola(r.get("titolo"))) != "" or r.get("carta") != null:
		alta += 28.0
	if not bool(r.get("ordineLibero", false)):
		alta += 26.0
	return minf(alta + _danni.size() * 38.0 + 28.0 + 48.0, Tavolo.ALTEZZA - 40.0)


func _contenuto_danno(r: Dictionary, colonna: VBoxContainer) -> void:
	var danno := int(r.get("danno", 0))
	var attaccante := TestiTavolo._parola(tavolo.stato.stato_carta(int(r.get("attaccante", -1))).get("Name"), "La creatura")
	var assegnato := 0
	for x in _danni:
		assegnato += int(x)
	var domanda := tavolo._testo(DOMANDA_DANNO % [attaccante, danno], 15, tavolo.finestre._c_testo())
	domanda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	domanda.custom_minimum_size = Vector2(520, 0)
	colonna.add_child(domanda)
	if not bool(r.get("ordineLibero", false)):
		colonna.add_child(tavolo._testo("In ordine: una creatura riceve danno solo dopo che quelle prima hanno danno letale.", 12, tavolo.finestre._c_tenue()))
	var bloccanti: Array = r.get("bloccanti", [])
	for i in bloccanti.size():
		var b: Dictionary = bloccanti[i]
		var nome := TestiTavolo._parola(tavolo.stato.stato_carta(int(b.get("carta", -1))).get("Name"), "Creatura")
		colonna.add_child(_riga_danno("%s (letale %d)" % [nome, int(b.get("letale", 0))], i, danno - assegnato))
	if r.get("difensore") != null and _danni.size() > bloccanti.size():
		var dif: Dictionary = r.get("difensore")
		var nome_dif := TestiTavolo._parola(tavolo.stato.giocatore(int(dif.get("id", -1))).get("Name"), "Difensore")
		# Chi travolge passa al giocatore solo il danno che avanza dopo quello letale a tutti i bloccanti
		colonna.add_child(_riga_danno(nome_dif, bloccanti.size(), danno - assegnato if _bloccanti_coperti(r) else 0))
	colonna.add_child(tavolo._testo("Da assegnare: %d" % (danno - assegnato), 13, tavolo.finestre._c_accento() if danno != assegnato else tavolo.finestre._c_tenue()))
	colonna.add_child(tavolo.finestre._pulsante_finestra("Conferma", assegnato == danno, func() -> void: tavolo.finestre._rispondi_danno(_danni.duplicate())))


func _riga_danno(nome: String, i: int, resto: int) -> HBoxContainer:
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 10)
	var etichetta := tavolo._testo(nome, 14, tavolo.finestre._c_testo())
	etichetta.custom_minimum_size = Vector2(320, 30)
	etichetta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	riga.add_child(etichetta)
	var meno := Button.new()
	meno.text = "−"
	meno.custom_minimum_size = Vector2(36, 30)
	meno.disabled = int(_danni[i]) <= 0
	meno.pressed.connect(_cambia_danno.bind(i, -1))
	riga.add_child(meno)
	var valore := tavolo._testo(str(_danni[i]), 18, tavolo.finestre._c_testo())
	valore.custom_minimum_size = Vector2(40, 30)
	valore.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	valore.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	riga.add_child(valore)
	var piu := Button.new()
	piu.text = "+"
	piu.custom_minimum_size = Vector2(36, 30)
	piu.disabled = resto <= 0
	piu.pressed.connect(_cambia_danno.bind(i, 1))
	riga.add_child(piu)
	return riga


func _cambia_danno(i: int, quanto: int) -> void:
	_danni[i] = max(0, int(_danni[i]) + quanto)
	# Tolto il danno letale a un bloccante, quello al giocatore torna da assegnare (come nella finestra di Forge)
	if not _bloccanti_coperti(tavolo.stato.richiesta):
		_danni[-1] = 0
	tavolo._da_ridisegnare = true


## Se il giocatore attaccato può ricevere danno: tutti i bloccanti hanno quello letale, o la carta lo divide a scelta.
## Senza la riga del giocatore non c'è niente da controllare.
func _bloccanti_coperti(r: Dictionary) -> bool:
	var bloccanti: Array = r.get("bloccanti", [])
	if bool(r.get("aScelta", false)) or _danni.size() <= bloccanti.size():
		return true
	for i in bloccanti.size():
		if int(_danni[i]) < int((bloccanti[i] as Dictionary).get("letale", 0)):
			return false
	return true


## Fase 6 (Issue #36): dividere una quantità tra più voci (danni o segnalini «divisi come preferisci»,
## scudi di prevenzione, mana di più colori). Una riga per voce con − e +; il pulsante si accende quando
## non resta niente da assegnare. Con il danno, «letale» quando una creatura ne riceve abbastanza.
func _contenuto_dividi(r: Dictionary, colonna: VBoxContainer) -> void:
	var quantita := int(r.get("quantita", 0))
	var voci: Array = r.get("voci", [])
	var almeno := bool(r.get("almenoUno", false))
	var assegnato := 0
	for x in _danni:
		assegnato += int(x)
	var cosa := TestiTavolo._parola(r.get("etichetta"))
	if bool(r.get("danno", false)):
		cosa = "danni"
	elif cosa.to_lower() == "shield":
		cosa = "danni da prevenire" # etichetta di Forge non tradotta
	var domanda := tavolo._testo("Dividi %d %s come preferisci.%s" % [quantita, cosa,
			" Ogni bersaglio ne riceve almeno 1." if almeno else ""], 16, tavolo.finestre._c_testo())
	domanda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	domanda.custom_minimum_size = Vector2(colonna.size.x, 0)
	colonna.add_child(domanda)
	# Mana di più colori (prova del 10/12/2026): righe basse con l'icona del colore, tutte visibili senza
	# scorrere. Le altre divisioni (carte, giocatori) restano in un elenco che scorre se è lungo.
	var solo_mana := _divisione_di_mana(r)
	var scorri := ScrollContainer.new()
	scorri.custom_minimum_size = Vector2(colonna.size.x, _altezza_righe_dividi(r))
	scorri.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	if solo_mana:
		scorri.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	colonna.add_child(scorri)
	var elenco := VBoxContainer.new()
	elenco.add_theme_constant_override("separation", 8)
	scorri.add_child(elenco)
	for i in mini(voci.size(), _danni.size()):
		elenco.add_child(_riga_dividi(voci[i], i, quantita - assegnato, almeno, bool(r.get("danno", false)), colonna.size.x - 16))
	var resto := tavolo._testo("%d da assegnare, su %d" % [quantita - assegnato, quantita], 15,
			Stile.VERDE_TESTO if assegnato == quantita else tavolo.finestre._c_accento())
	resto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resto.custom_minimum_size = Vector2(colonna.size.x, 0)
	colonna.add_child(resto)
	colonna.add_child(tavolo.finestre._pulsante_finestra("Conferma", _divisione_pronta(r), func() -> void: tavolo.finestre._rispondi_con({"quantita": _danni.duplicate()})))


## Tutte le voci sono colori del mana.
func _divisione_di_mana(r: Dictionary) -> bool:
	var voci: Array = r.get("voci", [])
	for v in voci:
		if not (v is Dictionary and v.has("mana")):
			return false
	return not voci.is_empty()


## Quanto è alto l'elenco delle voci: il mana sempre intero, le altre fino a 330 (poi si scorre).
func _altezza_righe_dividi(r: Dictionary) -> int:
	var n: int = r.get("voci", []).size()
	if _divisione_di_mana(r):
		return n * (ALTEZZA_RIGA_MANA + 8)
	return mini(n * (ALTEZZA_RIGA_DIVIDI + 8), 330)


func _divisione_pronta(r: Dictionary) -> bool:
	var voci: Array = r.get("voci", [])
	if _danni.size() != voci.size():
		return false
	var somma := 0
	for i in _danni.size():
		var x := int(_danni[i])
		if x < (1 if bool(r.get("almenoUno", false)) else 0) or x > int(voci[i].get("massimo", r.get("quantita", 0))):
			return false
		somma += x
	return somma == int(r.get("quantita", 0))


## Una voce da dividere: la carta piccola (o il ritratto del giocatore), il nome, chi la controlla, − valore +.
func _riga_dividi(voce: Dictionary, i: int, resto: int, almeno: bool, danno: bool, larghezza: float) -> Control:
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 12)
	riga.custom_minimum_size = Vector2(larghezza, ALTEZZA_RIGA_DIVIDI)
	var rif: Dictionary = voce.get("rif", {}) if voce.get("rif") is Dictionary else {}
	var id := int(rif.get("id", -1))
	var nome := TestiTavolo._parola(voce.get("testo"), "?")
	var sotto := ""
	var figura: Control
	if String(rif.get("rif", "")) == "giocatore":
		var g := tavolo.stato.giocatore(id)
		nome = TestiTavolo._parola(g.get("Name"), nome)
		sotto = "giocatore · vita %d" % TestiTavolo._numero(g.get("Life"))
		figura = Panel.new()
		var st := StyleBoxFlat.new()
		st.bg_color = tavolo._colore_giocatore(id).darkened(0.64)
		st.border_color = Stile.OTTONE
		st.set_border_width_all(3)
		st.set_corner_radius_all(28)
		figura.add_theme_stylebox_override("panel", st)
		figura.custom_minimum_size = Vector2(56, 56)
		figura.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var iniziali := tavolo._testo(nome.left(2).to_upper() if not nome.begins_with("IA ") else "I" + nome.substr(3, 1), 16, tavolo.finestre._c_testo())
		iniziali.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		iniziali.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		iniziali.size = Vector2(56, 56)
		figura.add_child(iniziali)
	elif String(rif.get("rif", "")) == "carta":
		var s := tavolo.stato.stato_carta(id)
		nome = TestiTavolo._parola(s.get("Name"), nome)
		var chi := TestiTavolo._parola(tavolo.stato.giocatore(TestiTavolo._numero(tavolo.stato.carta(id).get("Controller"), -1)).get("Name"))
		sotto = ("di %s" % chi) if chi != "" else ""
		if CartaVista.ha_forza(s):
			sotto += (" · " if sotto != "" else "") + "%d/%d" % [TestiTavolo._numero(s.get("Power")), TestiTavolo._numero(s.get("Toughness"))]
		figura = Control.new()
		figura.custom_minimum_size = CartaVista.PICCOLA
		var vista := CartaVista.dorso(CartaVista.PICCOLA) if s.is_empty() else tavolo.finestre._faccia(s, CartaVista.PICCOLA)
		vista.mouse_filter = Control.MOUSE_FILTER_IGNORE
		figura.add_child(vista)
		if not s.is_empty():
			figura.mouse_filter = Control.MOUSE_FILTER_STOP
			tavolo.zoom._zoom_su(figura, id)
	elif voce.has("mana"):
		# Un colore del mana: la nostra icona, accanto al nome del colore
		riga.custom_minimum_size = Vector2(larghezza, ALTEZZA_RIGA_MANA)
		figura = Mana.icone("{%s}" % TestiTavolo._parola(voce.get("mana"), "C"), 40)
		figura.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		figura = Control.new()
		figura.custom_minimum_size = Vector2(56, 56)
	riga.add_child(figura)
	var nomi := VBoxContainer.new()
	nomi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nomi.alignment = BoxContainer.ALIGNMENT_CENTER
	var titolo := HBoxContainer.new()
	titolo.add_theme_constant_override("separation", 8)
	titolo.add_child(tavolo._testo(nome, 15, tavolo.finestre._c_testo()))
	var letale := int(voce.get("letale", 0))
	if danno and letale > 0 and int(_danni[i]) >= letale:
		var tag := tavolo._testo("letale", 11, Color.WHITE)
		var st_tag := StyleBoxFlat.new()
		st_tag.bg_color = Tavolo.ROSSO
		st_tag.set_corner_radius_all(8)
		st_tag.content_margin_left = 6
		st_tag.content_margin_right = 6
		tag.add_theme_stylebox_override("normal", st_tag)
		titolo.add_child(tag)
	nomi.add_child(titolo)
	if sotto != "":
		nomi.add_child(tavolo._testo(sotto, 12, tavolo.finestre._c_tenue()))
	riga.add_child(nomi)
	var massimo := int(voce.get("massimo", 999))
	var meno := tavolo.finestre._pulsante_finestra("−", int(_danni[i]) > (1 if almeno else 0), _cambia_danno.bind(i, -1))
	var piu := tavolo.finestre._pulsante_finestra("+", resto > 0 and int(_danni[i]) < massimo, _cambia_danno.bind(i, 1))
	for b in [meno, piu]:
		b.custom_minimum_size = Vector2(44, 44)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size", 22)
	riga.add_child(meno)
	var valore := tavolo._testo(str(_danni[i]), 28, tavolo.finestre._c_testo())
	valore.custom_minimum_size = Vector2(48, 0)
	valore.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	valore.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	riga.add_child(valore)
	riga.add_child(piu)
	return riga
