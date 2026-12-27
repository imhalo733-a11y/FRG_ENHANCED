## La cronistoria sul tavolo: ultime azioni in basso a sinistra, elenco grande al clic, riquadri «ti ha preso di mira»
## e avvisi al centro. Che cosa è successo lo raccoglie Cronistoria (cronistoria.gd): qui si disegna soltanto.
class_name StoriaTavolo
extends RefCounted

var tavolo: Tavolo

## Prova: scritte trovate sopra una carta o fuori dallo schermo (solo la prima di ogni tipo)
var _scritte_sbagliate: Dictionary = {}
var _avvisi_condizione_disegnati := 0  # per le prove: quante volte è comparso l'avviso al centro
var _cronistoria_grande: Control = null
var _righe_grandi: VBoxContainer
var _scorri_grande: ScrollContainer
var _voci_grandi := 0
var _giro_grande := -1
## Prova: riquadri disegnati, cronistoria grande aperta, avvisi del combattimento saltato disegnati
var _riquadri_disegnati := 0
var _riquadro_area := Rect2()
var _cronistoria_aperta_vista := false
var _avvisi_combattimento_disegnati := 0
const AVVISO_ALTO_MAX := 66.0  ## tre righe
const ULTIME_3D := Rect2(16, 632, 340, 102)
const RIGA_ULTIME := 26.0  ## quanto è alta una riga di «Ultime azioni»
const TESTA_ULTIME := 22.0  ## il titolo
## Il combattimento del tuo turno è saltato perché una carta ferma le tue creature: lo si dice in piccolo al centro del
## tavolo, il tempo di leggere. Se sono solo appena entrate o tappate basta la cronistoria.
const DURATA_MOTIVO_MS := 5000
## Il tempo parte da quando l'avviso si vede, non da quando arriva: su un PC lento i primi secondi
## possono passare prima del disegno. Se però ha aspettato più di così non si mostra più: parlerebbe di un attacco ormai passato.
const ATTESA_AVVISO_MS := 4000
var _avviso_mostrato: Dictionary = {}
var _avviso_scade := 0


func _init(t: Tavolo) -> void:
	tavolo = t


## Chi ha fatto un'azione, in breve: «Tu» o il nome del giocatore; niente per gli avvisi.
func _chi_breve(chi: int) -> String:
	if chi < 0:
		return ""
	if chi == tavolo.stato.io() and not tavolo.stato.miei.is_empty():
		return "Tu"
	return TestiTavolo._parola(tavolo.stato.giocatore(chi).get("Name"), "?")


## «Ultime azioni» in basso a sinistra: le ultime righe della cronistoria; un clic la apre grande.
func _ultime_azioni() -> void:
	var r: Rect2 = ULTIME_3D
	var quante := int((r.size.y - TESTA_ULTIME) / RIGA_ULTIME)
	var voci: Array = tavolo._cronistoria.voci.slice(maxi(0, tavolo._cronistoria.voci.size() - quante))
	const X0 := 12.0
	tavolo._pezzo("ultime_azioni", [voci.is_empty(), tavolo._si_puo_fermare()], _rifai_ultime_azioni.bind(r, X0, voci.is_empty()))
	# Ogni riga è un pezzo: quando ne arriva una nuova le altre salgono soltanto
	for i in voci.size():
		var voce: Dictionary = voci[i]
		var carta := int(voce.get("carta", -1))
		var chi := _chi_breve(int(voce.get("chi", -1)))
		var nome := "azione_%d" % (tavolo._cronistoria.voci.size() - voci.size() + i)
		var chiave: Array = [voce.hash(), chi, tavolo._colori_posti.get(int(voce.get("chi", -1))), tavolo.stato.miei.hash(),
				carta >= 0 and not tavolo.stato.stato_carta(carta).is_empty()]
		tavolo._pezzo(nome, chiave, func() -> void: tavolo._livello.add_child(_riga_cronistoria(voce, r.size.x - X0 - 4.0)))
		(tavolo._livello.get_child(-1) as Control).position = r.position + Vector2(X0, TESTA_ULTIME + i * RIGA_ULTIME)


func _rifai_ultime_azioni(r: Rect2, x0: float, vuote: bool) -> void:
	# Un pannello scuro come i cartellini dei ritratti (il mockup non ha la cronistoria: stesse
	# forme e stessi colori degli altri pannelli sopra il tavolo)
	var fondo: Control = Piano3D.pannello_scuro(r, Stile.TAVOLO_FILO, 0.78, 6, false)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	fondo.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	fondo.gui_input.connect(tavolo._su_clic.bind(_apri_cronistoria))
	tavolo._livello.add_child(fondo)
	tavolo._fisso(fondo)
	var titolo := tavolo._testo("Ultime azioni", Stile.TESTO_M, Stile.OTTONE_CHIARO)
	titolo.add_theme_font_override("font", Stile.TITOLO)
	titolo.position = r.position + Vector2(x0, 1)
	tavolo._livello.add_child(titolo)
	var aiuto := tavolo._testo("clic: pausa e rileggi" if tavolo._si_puo_fermare() else "clic per ingrandire", Stile.TESTO_S, Stile.TAVOLO_TESTO_TENUE)
	aiuto.position = r.position + Vector2(r.size.x - 10 - aiuto.get_minimum_size().x, 3)
	tavolo._livello.add_child(aiuto)
	if vuote:
		var vuoto := tavolo._testo("Ancora niente.", Stile.TESTO_M, Stile.TAVOLO_TESTO_TENUE)
		vuoto.position = r.position + Vector2(x0, TESTA_ULTIME)
		tavolo._livello.add_child(vuoto)


## Una riga della cronistoria: chi (in grassetto) e cosa; il mouse sopra apre la carta.
func _riga_cronistoria(voce: Dictionary, largo: float) -> Control:
	var riga := Panel.new()
	riga.size = Vector2(largo, RIGA_ULTIME)
	riga.custom_minimum_size = riga.size
	var st := StyleBoxFlat.new()
	st.bg_color = Color.TRANSPARENT
	riga.add_theme_stylebox_override("panel", st)
	riga.mouse_filter = Control.MOUSE_FILTER_PASS
	var chi := int(voce.get("chi", -1))
	var avviso: bool = voce.get("avviso", false)
	# Il testo chiaro sul pannello scuro, il nome nel colore del posto di chi agisce
	var colore := Stile.TAVOLO_DANNO if avviso else Stile.TAVOLO_TESTO
	var colore_nome: Color = colore if avviso else tavolo._colori_posti.get(chi, Stile.OTTONE_CHIARO)
	var nome := tavolo._testo(_chi_breve(chi), Stile.TESTO_L, colore_nome)
	nome.add_theme_font_override("font", Stile.CARATTERE_FORTE)
	# (prima clip_text, poi la misura: un'etichetta non diventa più stretta del suo testo intero, e un avviso lungo
	# usciva dal pannello delle ultime azioni)
	nome.clip_text = true
	nome.position = Vector2(0, 0)
	nome.size = Vector2(46, RIGA_ULTIME)
	nome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	riga.add_child(nome)
	var cosa := tavolo._testo(TestiTavolo.testo_voce(voce, chi == tavolo.stato.io() and not tavolo.stato.miei.is_empty()), Stile.TESTO_L, colore)
	var x := 0.0 if avviso else 52.0
	cosa.clip_text = true
	cosa.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cosa.position = Vector2(x, 0)
	cosa.size = Vector2(largo - x, RIGA_ULTIME)
	cosa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	riga.add_child(cosa)
	riga.tooltip_text = TestiTavolo.a_capo(cosa.text) if cosa.text.length() > 40 else ""
	var carta := int(voce.get("carta", -1))
	if carta >= 0 and not tavolo.stato.stato_carta(carta).is_empty():
		tavolo.zoom._zoom_su(riga, carta)
		var sopra := Color(Stile.OTTONE, 0.22)
		riga.mouse_entered.connect(func() -> void: st.bg_color = sopra)
		riga.mouse_exited.connect(func() -> void: st.bg_color = Color.TRANSPARENT)
	return riga


## Riga della cronistoria grande: come quella piccola, ma il testo lungo va a capo invece di finire con i puntini.
func _riga_grande(voce: Dictionary, largo: float) -> Control:
	var riga := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color.TRANSPARENT
	st.content_margin_top = 1
	st.content_margin_bottom = 1
	riga.add_theme_stylebox_override("panel", st)
	riga.custom_minimum_size = Vector2(largo, 20)
	riga.mouse_filter = Control.MOUSE_FILTER_PASS
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 4)
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	riga.add_child(fila)
	var chi := int(voce.get("chi", -1))
	var avviso: bool = voce.get("avviso", false)
	var colore := tavolo.finestre._c_rosso() if avviso else tavolo.finestre._c_testo()
	if not avviso:
		# Sul tavolo 3D il nome nel colore del posto, come nelle «Ultime azioni»
		var nome := tavolo._testo(_chi_breve(chi), Stile.TESTO_M, tavolo._colore_giocatore(chi))
		nome.add_theme_font_override("font", Stile.CARATTERE_FORTE)
		nome.custom_minimum_size = Vector2(40, 0)
		fila.add_child(nome)
	var cosa := tavolo._testo(TestiTavolo.testo_voce(voce, chi == tavolo.stato.io() and not tavolo.stato.miei.is_empty()), Stile.TESTO_M, colore)
	cosa.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cosa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cosa.custom_minimum_size = Vector2(largo - (0.0 if avviso else 44.0), 0)
	fila.add_child(cosa)
	var carta := int(voce.get("carta", -1))
	if carta >= 0 and not tavolo.stato.stato_carta(carta).is_empty():
		tavolo.zoom._zoom_su(riga, carta)
		var sopra := Color(Stile.OTTONE, 0.22)
		riga.mouse_entered.connect(func() -> void: st.bg_color = sopra)
		riga.mouse_exited.connect(func() -> void: st.bg_color = Color.TRANSPARENT)
	return riga


## Cronistoria grande: tutta la partita, divisa per giri, con la barra per scorrere. Resta aperta finché non
## la chiudi; non sta sul livello del tavolo, così non riparte dall'inizio a ogni ridisegno.
func _rettangolo_cronistoria() -> Rect2:
	return Rect2(Schermo.lato() + 504.0, 90, 432, 660)


func _apri_cronistoria() -> void:
	if _cronistoria_grande != null:
		return
	var r := _rettangolo_cronistoria()
	_cronistoria_grande = Control.new()
	_cronistoria_grande.position = r.position
	_cronistoria_grande.size = r.size
	_cronistoria_grande.mouse_filter = Control.MOUSE_FILTER_STOP
	var fondo := Piano3D.pannello_scuro(Rect2(Vector2.ZERO, r.size), Stile.OTTONE_SCURO, 0.97)
	_cronistoria_grande.add_child(fondo)
	var titolo := tavolo._testo("Gioco in pausa" if tavolo._si_puo_fermare() else "Cronistoria della partita", Stile.TESTO_L, Stile.OTTONE_CHIARO)
	titolo.add_theme_font_override("font", Stile.TITOLO)
	titolo.position = Vector2(26, 6)
	_cronistoria_grande.add_child(titolo)
	var chiudi := Button.new()
	chiudi.text = "Riprendi ×" if tavolo._si_puo_fermare() else "Chiudi ×"
	chiudi.flat = true
	chiudi.focus_mode = Control.FOCUS_NONE
	chiudi.position = Vector2(r.size.x - 96, 6)
	chiudi.size = Vector2(86, 26)
	chiudi.add_theme_color_override("font_color", Stile.TAVOLO_TESTO_TENUE)
	chiudi.add_theme_color_override("font_hover_color", Stile.OTTONE_CHIARO)
	chiudi.pressed.connect(_chiudi_cronistoria)
	_cronistoria_grande.add_child(chiudi)
	_scorri_grande = ScrollContainer.new()
	_scorri_grande.position = Vector2(22, 40)
	_scorri_grande.size = r.size - Vector2(30, 50)
	_scorri_grande.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scorri_grande.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	_cronistoria_grande.add_child(_scorri_grande)
	_righe_grandi = VBoxContainer.new()
	_righe_grandi.add_theme_constant_override("separation", 2)
	_righe_grandi.custom_minimum_size = Vector2(r.size.x - 64, 0)
	_scorri_grande.add_child(_righe_grandi)
	_voci_grandi = 0
	_giro_grande = -1
	tavolo._sopra.add_child(_cronistoria_grande)
	_cronistoria_aperta_vista = true
	_aggiorna_cronistoria_grande()


func _chiudi_cronistoria() -> void:
	if _cronistoria_grande != null:
		_cronistoria_grande.queue_free()
	_cronistoria_grande = null
	_righe_grandi = null
	_scorri_grande = null


## Aggiunge le voci nuove; se eri in fondo all'elenco, resta in fondo.
func _aggiorna_cronistoria_grande() -> void:
	if _cronistoria_grande == null or _righe_grandi == null:
		return
	var voci := tavolo._cronistoria.voci
	if _voci_grandi > voci.size():
		for f in _righe_grandi.get_children():
			f.queue_free()
		_voci_grandi = 0
		_giro_grande = -1
	if _voci_grandi == voci.size():
		return
	var barra := _scorri_grande.get_v_scroll_bar()
	var in_fondo := _voci_grandi == 0 or barra.value + barra.page >= barra.max_value - 4.0
	var largo := _righe_grandi.custom_minimum_size.x
	for i in range(_voci_grandi, voci.size()):
		var voce: Dictionary = voci[i]
		if int(voce.get("giro", 0)) != _giro_grande:
			_giro_grande = int(voce.get("giro", 0))
			var giro := tavolo._testo("Turno %d" % _giro_grande, Stile.TESTO_L,
					Stile.OTTONE)
			giro.add_theme_font_override("font", Stile.TITOLO)
			giro.custom_minimum_size = Vector2(largo, 26)
			_righe_grandi.add_child(giro)
		_righe_grandi.add_child(_riga_grande(voce, largo))
	_voci_grandi = voci.size()
	if in_fondo:
		_scorri_in_fondo.call_deferred()


func _scorri_in_fondo() -> void:
	await tavolo.get_tree().process_frame
	if _scorri_grande != null:
		_scorri_grande.scroll_vertical = int(_scorri_grande.get_v_scroll_bar().max_value)


## Per quanti millisecondi resta ancora l'ultimo avviso; sotto zero se è scaduto o non ce n'è nessuno.
func _resta_avviso_combattimento() -> int:
	var voce := tavolo._cronistoria.ultimo_avviso()
	if voce.is_empty():
		return -1
	if is_same(voce, _avviso_mostrato):
		return _avviso_scade - Time.get_ticks_msec()
	if Time.get_ticks_msec() - int(voce.get("ms", 0)) > ATTESA_AVVISO_MS:
		return -1
	return DURATA_MOTIVO_MS


func _avviso_combattimento() -> void:
	var resta := _resta_avviso_combattimento()
	if resta < 0:
		return
	if Time.get_ticks_msec() <= tavolo._avviso_fino and tavolo._ultimo_avviso != "":
		return  # stesso posto: un messaggio di Forge viene prima
	if not is_same(tavolo._cronistoria.ultimo_avviso(), _avviso_mostrato):
		_avviso_mostrato = tavolo._cronistoria.ultimo_avviso()
		_avviso_scade = Time.get_ticks_msec() + resta
	var scritte_prima := tavolo._scritte.size()
	_foglietto_al_centro(String(tavolo._cronistoria.ultimo_avviso().get("al_centro", "")), true)
	_avvisi_combattimento_disegnati += 1
	tavolo._scritte.resize(scritte_prima)
	tavolo.voli._ridisegna_tra(resta + 50)


## Riquadro al centro: una magia o un'abilità di un avversario ha preso di mira te o una tua carta. Non ferma
## il gioco: resta finché premi OK. Se Forge ti chiede di scegliere qualcosa sul tavolo (bersagli, attacchi,
## blocchi) si toglie da solo per non coprire le scelte; se c'è una finestra di scelta aspetta che finisca.
func _rettangolo_riquadro() -> Rect2:
	return Rect2(Schermo.lato() + 420.0, 250, 600, 372)


func _riquadro_bersaglio() -> void:
	_riquadro_area = Rect2()
	if tavolo.stato.miei.is_empty():
		return
	if tavolo.stato.scelta_sul_tavolo() or tavolo.combattimento._in_dichiarazione_attacchi() or tavolo.combattimento._in_dichiarazione_blocchi():
		tavolo._cronistoria.chiudi_tutti()
		return
	if not tavolo.stato.richiesta.is_empty():
		return
	var r := tavolo._cronistoria.riquadro_attuale()
	if r.is_empty():
		return
	var area := _rettangolo_riquadro()
	# Il riquadro sta sopra le carte di proposito: le sue scritte non vanno nel controllo «scritta sopra una carta»
	var scritte_prima := tavolo._scritte.size()
	_riquadro_area = area
	tavolo._livello.add_child(tavolo.finestre._fondo_finestra(area))
	var bordo := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.TRANSPARENT
	sb.border_color = Stile.ROSA
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(Stile.RAGGIO_FINESTRA_3D)
	bordo.add_theme_stylebox_override("panel", sb)
	bordo.position = area.position
	bordo.size = area.size
	bordo.mouse_filter = Control.MOUSE_FILTER_STOP  # i clic sul riquadro non arrivano alle carte sotto
	tavolo._livello.add_child(bordo)
	tavolo._fisso(bordo)
	var chi := TestiTavolo._parola(tavolo.stato.giocatore(int(r["chi"])).get("Name"), "Un avversario")
	var carte: Array = r.get("carte", [])
	var cosa := "una tua carta" if carte.size() == 1 else "%d tue carte" % carte.size()
	if r.get("te", false):
		cosa = "te" if carte.is_empty() else "te e " + cosa
	var titolo := tavolo._testo("%s ha preso di mira %s" % [chi, cosa], Stile.TESTO_L, Stile.TAVOLO_TESTO_FORTE)
	titolo.add_theme_font_override("font", Stile.TITOLO)
	titolo.position = area.position + Vector2(26, 16)
	tavolo._livello.add_child(titolo)
	tavolo._fisso(titolo)
	if tavolo._cronistoria.riquadri.size() > 1:
		var conta := tavolo._testo("1 di %d" % tavolo._cronistoria.riquadri.size(), Stile.TESTO_S, tavolo.finestre._c_tenue())
		conta.position = area.position + Vector2(area.size.x - 76, 19)
		tavolo._livello.add_child(conta)
	var misura := Vector2(150, 210)
	var y := area.position.y + 54
	var fonte := int(r["fonte"])
	var s := tavolo.stato.stato_carta(fonte)
	var vista_fonte := CartaVista.dorso(misura) if s.is_empty() else tavolo.finestre._faccia(s, misura)
	vista_fonte.position = Vector2(area.position.x + 26, y)
	if not s.is_empty():
		tavolo.zoom._zoom_su(vista_fonte, fonte)
	tavolo._livello.add_child(vista_fonte)
	# Freccia rosa dalla carta dell'IA al bersaglio
	var freccia := Polygon2D.new()
	var x0 := area.position.x + 26 + misura.x + 8
	var ym := y + misura.y / 2
	freccia.polygon = PackedVector2Array([Vector2(x0, ym - 3), Vector2(x0 + 18, ym - 3), Vector2(x0 + 18, ym - 10),
			Vector2(x0 + 30, ym), Vector2(x0 + 18, ym + 10), Vector2(x0 + 18, ym + 3), Vector2(x0, ym + 3)])
	freccia.color = Stile.ROSA
	tavolo._livello.add_child(freccia)
	var x_bersaglio := x0 + 38
	if not carte.is_empty():
		var b := int(carte[0])
		var sb2 := tavolo.stato.stato_carta(b)
		var vista_b := CartaVista.dorso(misura) if sb2.is_empty() else tavolo.finestre._faccia(sb2, misura)
		vista_b.position = Vector2(x_bersaglio, y)
		if not sb2.is_empty():
			tavolo.zoom._zoom_su(vista_b, b)
		tavolo._livello.add_child(vista_b)
		var dove := String(tavolo.stato.carta(b).get("Zone", ""))
		if dove != String(r["zone"].get(b, "")) and Cronistoria.DOVE.has(dove):
			var striscia := tavolo._riquadro("ora " + String(Cronistoria.DOVE[dove]).trim_prefix("finita ").trim_prefix("tornata "),
					Vector2(x_bersaglio + 6, y + misura.y - 34), Vector2(misura.x - 12, 24), Stile.TESTO_S,
					Stile.TAVOLO_TESTO)
			var st_s := StyleBoxFlat.new()
			st_s.bg_color = Color(Stile.TAVOLO_INCHIOSTRO, 0.9)
			st_s.set_corner_radius_all(Stile.RAGGIO_CARTA)
			striscia.add_theme_stylebox_override("normal", st_s)
			striscia.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			striscia.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	else:
		var te := tavolo.finestre._foglietto(Rect2(Vector2(x_bersaglio, y), misura))
		tavolo._livello.add_child(te)
		var scritta := tavolo._riquadro("Te\n\nvita %d" % TestiTavolo._numero(tavolo.stato.giocatore(tavolo.stato.io()).get("Life")),
				Vector2(x_bersaglio + 20, y + 40), misura - Vector2(30, 60), Stile.TESTO_L, tavolo.finestre._c_testo())
		scritta.add_theme_font_override("font", Stile.TITOLO)
	# Il foglio: cosa fa, a chi, com'è finita
	var foglio_r := Rect2(Vector2(x_bersaglio + misura.x + 16, y), Vector2(area.end.x - (x_bersaglio + misura.x + 16) - 26, misura.y))
	tavolo._livello.add_child(tavolo.finestre._foglietto(foglio_r))
	var nome_fonte := TestiTavolo._parola(s.get("Name"), "Una carta coperta")
	var come: String = {"lancia": "lanciata da %s", "attiva": "abilità attivata da %s", "innesca": "abilità innescata di %s"} \
			.get(String(r.get("verbo", "lancia")), "di %s") % chi
	var bersagli: Array = []
	for c in carte:
		bersagli.append(TestiTavolo._parola(tavolo.stato.stato_carta(int(c)).get("Name"), "una tua carta"))
	if r.get("te", false):
		bersagli.append("te")
	var nome_l := tavolo._testo(nome_fonte, Stile.TESTO_S, Stile.OTTONE_CHIARO)
	nome_l.add_theme_font_override("font", Stile.CARATTERE_FORTE)
	nome_l.position = foglio_r.position + Vector2(18, 8)
	nome_l.size = Vector2(foglio_r.size.x - 26, 20)
	nome_l.clip_text = true
	nome_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tavolo._livello.add_child(nome_l)
	var corpo := tavolo._riquadro("%s\n\nBersaglio: %s" % [come, ", ".join(bersagli)], foglio_r.position + Vector2(18, 28),
			Vector2(foglio_r.size.x - 26, 100), Stile.TESTO_S, tavolo.finestre._c_testo())
	corpo.add_theme_constant_override("line_spacing", int(20.0 - Stile.CARATTERE.get_height(Stile.TESTO_S)))
	var esito := tavolo._riquadro(Cronistoria.esito_riquadro(r, tavolo.stato), foglio_r.position + Vector2(18, 142),
			Vector2(foglio_r.size.x - 26, 66), Stile.TESTO_S, tavolo.finestre._c_rosso())
	esito.add_theme_constant_override("line_spacing", int(20.0 - Stile.CARATTERE.get_height(Stile.TESTO_S)))
	var nota := tavolo._riquadro("Il gioco va avanti mentre leggi.\nSe Forge ti chiede di scegliere sul tavolo, questo riquadro si toglie.",
			Vector2(area.position.x + 26, area.end.y - 66), Vector2(360, 44), Stile.TESTO_S, tavolo.finestre._c_tenue())
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tavolo.azioni._pulsante("OK", Vector2(area.end.x - 176, area.end.y - 66), Vector2(150, 44), Stile.TESTO_L, true, true, _chiudi_riquadro)
	tavolo._scritte.resize(scritte_prima)
	_riquadri_disegnati += 1


## Testo dell'abilità che si sta pagando se la sua condizione adesso non è soddisfatta (il ponte lo manda nel
## prompt come pagamento.condizione), altrimenti "".
func _condizione_pagamento(anche_fuori_turno := false) -> String:
	if not (anche_fuori_turno or tavolo.stato.tocca_a_me()) or not (tavolo.stato.prompt.get("pagamento") is Dictionary):
		return ""
	return TestiTavolo._parola(tavolo.stato.prompt.get("pagamento", {}).get("condizione"))


## Prova del 16/12/2026: Spinerock Knoll attivata due volte senza i 7 danni. L'avviso c'era solo nel foglietto a
## destra e non si notava: adesso compare anche al centro, nel riquadro rosa (come «ti ha preso di mira»), con
## «Lascia stare» in giallo. Non blocca: puoi comunque pagare toccando le terre o con «Paga lo stesso».
## Rettangolo più basso del riquadro del bersaglio, nello stesso punto (quello resta sopra il tavolo già oggi).
func _rettangolo_avviso_condizione() -> Rect2:
	var r := _rettangolo_riquadro()
	return Rect2(r.position, Vector2(r.size.x, 236))


## «prova»: disegna anche se non tocca a te (la prova lo chiama a partita finita).
func _avviso_condizione_al_centro(prova := false) -> void:
	var condizione := _condizione_pagamento(prova)
	if condizione == "" or not tavolo.stato.richiesta.is_empty() or _riquadro_area.has_area():
		return
	var etichette := tavolo.azioni._etichette()
	var area := _rettangolo_avviso_condizione()
	var scritte_prima := tavolo._scritte.size()
	tavolo._livello.add_child(tavolo.finestre._fondo_finestra(area))
	var bordo := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.TRANSPARENT
	sb.border_color = Stile.ROSA
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(Stile.RAGGIO_FINESTRA_3D)
	bordo.add_theme_stylebox_override("panel", sb)
	bordo.position = area.position
	bordo.size = area.size
	bordo.mouse_filter = Control.MOUSE_FILTER_STOP
	tavolo._livello.add_child(bordo)
	tavolo._fisso(bordo)
	var titolo := tavolo._testo("Adesso non farà nulla", Stile.TESTO_L, Stile.TAVOLO_TESTO_FORTE)
	titolo.add_theme_font_override("font", Stile.TITOLO)
	titolo.position = area.position + Vector2(26, 16)
	tavolo._livello.add_child(titolo)
	tavolo._fisso(titolo)
	var foglio_r := Rect2(area.position + Vector2(26, 54), Vector2(area.size.x - 52, 110))
	tavolo._livello.add_child(tavolo.finestre._foglietto(foglio_r))
	var corpo := tavolo._riquadro("La condizione di questa abilità adesso non è soddisfatta: se paghi spendi il mana e non succede niente.\n«%s»" % condizione,
			foglio_r.position + Vector2(18, 4), foglio_r.size - Vector2(24, 8), Stile.TESTO_S, tavolo.finestre._c_rosso())
	corpo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var annulla: Dictionary = tavolo.stato.pulsanti.get("annulla", {})
	var ok: Dictionary = tavolo.stato.pulsanti.get("ok", {})
	var y := area.end.y - 58
	if TestiTavolo._parola(annulla.get("testo")) != "":
		tavolo.azioni._pulsante(etichette["annulla"], Vector2(area.end.x - 196, y), Vector2(170, 44), Stile.TESTO_L,
				bool(annulla.get("attivo", false)), true, tavolo._premi.bind("annulla"))
	if TestiTavolo._parola(ok.get("testo")) != "":
		tavolo.azioni._pulsante("Paga lo stesso", Vector2(area.end.x - 376, y + 6), Vector2(164, 34), 13,
				bool(ok.get("attivo", false)), false, tavolo._premi.bind("ok"))
	tavolo._scritte.resize(scritte_prima)
	_avvisi_condizione_disegnati += 1


func _chiudi_riquadro() -> void:
	tavolo._cronistoria.chiudi_riquadro()
	tavolo._da_ridisegnare = true


## Dove sta l'avviso di Forge: nel centro vuoto del tavolo, al posto della pila oppure subito sopra se la pila c'è.
## Cresce verso l'alto, così non copre mai le creature (prova a 4 del 23/12/2026).
## «largo»: meno del solito quando le carte degli avversari ai lati arrivano vicino al centro (posti_carte.gd).
static func rettangolo_avviso(alto: float, con_pila: bool, largo := PostiCarte.AVVISO_LARGO) -> Rect2:
	var fondo := PilaTavolo.PILA_3D.position.y - 4.0 if con_pila else PilaTavolo.PILA_3D.end.y
	return Rect2(Schermo.lato() + (Schermo.BASE.x - largo) / 2.0, fondo - alto - 16.0, largo, alto + 16.0)


## Messaggio informativo di Forge, al centro per qualche secondo.
func _avviso() -> void:
	if Time.get_ticks_msec() > tavolo._avviso_fino or tavolo._ultimo_avviso == "":
		return
	_foglietto_al_centro(tavolo._ultimo_avviso)


## Un avviso di poche righe al centro del tavolo. Discreto: largo quanto il testo, senza rosso, e i clic lo attraversano.
func _foglietto_al_centro(testo: String, discreto := false) -> void:
	# Centrato, su un fondo scuro e alto quanto serve: il 23/12/2026 il responsabile non ha visto perché Forge
	# rifiutava il suo blocco (una riga piccola, tagliata, senza fondo)
	var largo := floorf(tavolo.posti_carte.largo_centro) - 32.0
	if discreto:
		largo = minf(largo, ceilf(Stile.CARATTERE.get_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, -1, Stile.TESTO_M).x) + 4.0)
	# 8 in più: la Label aggiunge qualche punto fra le righe, e senza spazio taglia l'ultima
	var alto := minf(Stile.CARATTERE.get_multiline_string_size(testo, HORIZONTAL_ALIGNMENT_CENTER, largo,
			Stile.TESTO_M).y + 8.0, AVVISO_ALTO_MAX)
	# Mentre si blocca la pila non è disegnata e _pila_mostrata è null (23/12/2026: il rifiuto del blocco non compariva)
	var area := rettangolo_avviso(alto, tavolo._pila_mostrata is Array and not tavolo._pila_mostrata.is_empty())
	area = area.grow_individual((largo + 32.0 - area.size.x) / 2.0, 0, (largo + 32.0 - area.size.x) / 2.0, 0)
	var fondo := Piano3D.pannello_scuro(area, Stile.TAVOLO_FILO if discreto else Stile.TAVOLO_DANNO)
	tavolo._livello.add_child(fondo)
	var riga := tavolo._riquadro(testo, area.position + Vector2(16, 8), Vector2(largo, alto), Stile.TESTO_M,
			Stile.TAVOLO_TESTO if discreto else Stile.TAVOLO_TESTO_FORTE)
	riga.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	riga.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if not discreto:
		riga.tooltip_text = TestiTavolo.a_capo(testo)
	if tavolo._prova and alto < AVVISO_ALTO_MAX and riga.get_visible_line_count() < riga.get_line_count():
		_scritte_sbagliate["avviso"] = "l'avviso di Forge è tagliato: «%s»" % testo
	riga.mouse_filter = Control.MOUSE_FILTER_IGNORE if discreto else Control.MOUSE_FILTER_STOP
	if discreto:
		fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
