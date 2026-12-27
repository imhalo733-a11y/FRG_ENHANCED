## Le finestre con cui Forge ti chiede qualcosa: mano iniziale, scelta di carte o testi, ordine. Disegnano la richiesta,
## tengono ciò che hai scelto finora e mandano la risposta al ponte. Numeri, testi da scrivere e divisioni: NumeriTavolo.
class_name FinestreTavolo
extends RefCounted

var tavolo: Tavolo

## Scelte in corso nel riquadro della richiesta aperta (indici), e danni per la divisione del danno
var _richiesta_corrente := -1
## Finestre di scelta (Fase 5): testo cercato fra le carte, la griglia, se la ricerca ha il cursore,
## e la forma dell'ultima finestra disegnata (per la prova)
var _filtro_richiesta := ""
var _griglia_richiesta: GridContainer
var _cerca_attiva := false
var _forma_vista := ""
## Mano iniziale (Fase 5): carte grandi al centro prima del primo turno; contatori per la prova
const MANO_GRANDE := Vector2(120, 168)
## Finestra di inizio partita (moneta, chi inizia, mano iniziale): larghezza minima e centro verticale.
## Il centro è quello della vecchia finestra fissa 1140×520 in (150, 170).
const FINESTRA_INIZIO_MIN := 560.0
const CENTRO_INIZIO_Y := 430.0
## Dove è stata disegnata l'ultima finestra di inizio partita (per le prove)
var _finestra_inizio := Rect2()
const CARTE_DA_VEDERE_IN_FILA := 6  # carte rivelate: fino a 6 in una fila, nella finestra compatta
var _mano_iniziale_disegnata := 0
var _scelte_richiesta: Array = []
var _finestre_carte_fuori := 0
var _pulsanti_giocatori_iniziali: Array = []  # prova: i pulsanti «chi inizia» disegnati nella finestra iniziale
var _in_finestra: Dictionary = {}  # carte disegnate nella finestra delle carte fuori dal tavolo, sopra a tutto
## Prova del 10/12/2026 («come Arena»): la carta che sta causando la scelta, grande (quella dell'ingrandimento)
## a sinistra della finestra, con tutto il testo leggibile. È la carta della richiesta («carta») o, se manca,
## quella che Forge sta risolvendo («fonte», dal ponte). Finestra e carta insieme restano centrate.
const STACCO_CARTA_CHE_CHIEDE := 20.0
var _carta_che_chiede_vista := -1  # prova: l'ultima carta mostrata accanto a una finestra
## Testi lunghi (modalità di una carta, voci di Forge): riquadri grandi con il testo intero.
const ALTEZZA_ELENCO_TESTI := 340.0
const ALTEZZA_ELENCO_ORDINE := 380.0


func _init(t: Tavolo) -> void:
	tavolo = t


func _mano_iniziale(io: int) -> void:
	var velo := ColorRect.new()
	velo.color = Color(Stile.OMBRA, 0.6)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_STOP
	tavolo._livello.add_child(velo)
	# Chi inizia la partita (a più di due giocatori, se vinci il lancio della moneta): Forge chiede di toccare
	# un ritratto, ma i ritratti stanno sotto questa finestra. Prova del 09/12/2026: partita bloccata all'avvio.
	# I giocatori diventano pulsanti dentro la finestra.
	var chi_inizia := tavolo._giocatori_da_scegliere()
	var parole := TestiTavolo.testo_inizio(TestiTavolo.testo_forge(TestiTavolo._parola(tavolo.stato.prompt.get("testo"))),
			TestiTavolo._parola(tavolo.stato.giocatore(io).get("Name")), tavolo.stato.giocatori().size())
	if not chi_inizia.is_empty():
		parole = parole.replace("(Clicca sul ritratto)", "Scegli qui sotto, poi premi OK.")
	var carte := tavolo.stato.zona(io, "Hand")
	# La finestra è grande quanto serve (prima sempre 1140×520, anche per la sola domanda della moneta):
	# larga per la mano, stretta per una domanda; alta quanto testo, carte o giocatori e pulsanti.
	var largo := 1140.0 if not carte.is_empty() else maxf(FINESTRA_INIZIO_MIN, chi_inizia.size() * 236.0 + 40.0)
	var testo := tavolo._testo(parole, 16, _c_testo())
	testo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var font := testo.get_theme_font("font")
	var alto_testo := clampf(font.get_multiline_string_size(parole, HORIZONTAL_ALIGNMENT_LEFT, largo - 56.0, 16).y, 24.0, 140.0)
	var alto := 20.0 + alto_testo + 24.0
	var y_contenuto := alto
	if not carte.is_empty():
		alto += MANO_GRANDE.y + 28.0 + 24.0  # 28: la carta scelta per il fondo si abbassa
	elif not chi_inizia.is_empty():
		alto += 64.0 + 24.0
	alto += 50.0 + 26.0
	# Il fondo si allarga con il riquadro
	var riquadro := Panel.new()
	riquadro.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var fondo_f := _fondo_finestra(Rect2())
	fondo_f.set_anchors_preset(Control.PRESET_FULL_RECT)
	riquadro.add_child(fondo_f)
	riquadro.size = Vector2(largo, alto)
	riquadro.position = (Vector2(Tavolo.LARGHEZZA / 2.0, CENTRO_INIZIO_Y) - riquadro.size / 2.0).round()
	riquadro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tavolo._livello.add_child(riquadro)
	_finestra_inizio = Rect2(riquadro.position, riquadro.size)
	testo.position = riquadro.position + Vector2(28, 20)
	testo.size = Vector2(largo - 56.0, alto_testo)
	testo.clip_text = true
	tavolo._livello.add_child(testo)
	y_contenuto += riquadro.position.y
	if not chi_inizia.is_empty():
		_pulsanti_chi_inizia(chi_inizia, io, y_contenuto)
	# La mano: grande; le carte scelte (da mettere in fondo) si abbassano e hanno il contorno verde
	var passo: float = min(MANO_GRANDE.x + 12.0, (riquadro.size.x - 80.0 - MANO_GRANDE.x) / max(1, carte.size() - 1))
	var totale: float = passo * max(0, carte.size() - 1) + MANO_GRANDE.x
	var x: float = (Tavolo.LARGHEZZA - totale) / 2.0
	for c in carte:
		var abbassata := tavolo.stato.in_selezione("scelte", c)
		tavolo.campo._metti_carta(c, Vector2(x, y_contenuto + (28 if abbassata else 0)), MANO_GRANDE, true)
		x += passo
	var ok: Dictionary = tavolo.stato.pulsanti.get("ok", {})
	var annulla: Dictionary = tavolo.stato.pulsanti.get("annulla", {})
	var y := riquadro.position.y + riquadro.size.y - 76
	if TestiTavolo._parola(annulla.get("testo")) != "":
		tavolo.azioni._pulsante(TestiTavolo._parola(annulla.get("testo")), Vector2(Tavolo.LARGHEZZA / 2 - 250, y), Vector2(230, 50), 17,
				bool(annulla.get("attivo", false)), false, tavolo._premi.bind("annulla"))
	if TestiTavolo._parola(ok.get("testo")) != "":
		tavolo.azioni._pulsante(TestiTavolo._parola(ok.get("testo")), Vector2(Tavolo.LARGHEZZA / 2 + 20, y), Vector2(230, 50), 17,
				bool(ok.get("attivo", false)), true, tavolo._premi.bind("ok"))
	if tavolo._prova:
		_mano_iniziale_disegnata += 1


## Un pulsante per giocatore, in fila al centro della finestra iniziale; quello scelto ha il bordo verde.
func _pulsanti_chi_inizia(giocatori: Array, io: int, y: float) -> void:
	var largo := 220.0
	var totale := giocatori.size() * (largo + 16.0) - 16.0
	var x := (Tavolo.LARGHEZZA - totale) / 2.0
	for g in giocatori:
		var nome := "Tu" if g == io and not tavolo.stato.miei.is_empty() else TestiTavolo._parola(tavolo.stato.giocatore(g).get("Name"), "?")
		var scelto := tavolo.stato.giocatore_in_selezione("scelte", g)
		var b := tavolo.azioni._pulsante(nome, Vector2(x, y), Vector2(largo, 64), 20, true, scelto, tavolo._clic_giocatore.bind(g))
		if scelto:
			var st := b.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
			if st != null:
				st.border_color = Stile.ROSA
				st.set_border_width_all(4)
				b.add_theme_stylebox_override("normal", st)
		b.set_meta("giocatore", g)
		_pulsanti_giocatori_iniziali.append(b)
		x += largo + 16.0


## Le carte sceglibili (o già scelte) che il tavolo non mostra.
func _carte_fuori() -> Array:
	var r: Array = []
	# Con una finestra di richiesta aperta la scelta è lì, non sul tavolo
	if not tavolo.stato.scelta_sul_tavolo() or not tavolo.stato.richiesta.is_empty():
		return r
	for chiave in ["carte", "scelte"]:
		for x in tavolo.stato.selezione.get(chiave, []):
			var id := -1
			if typeof(x) == TYPE_DICTIONARY:
				if String(x.get("rif", "")) == "carta":
					id = int(x.get("id", -1))
			else:
				id = int(x)
			if id >= 0 and not r.has(id) and not tavolo.voli._disegnata(id) and id != TestiTavolo._numero(tavolo.stato.prompt.get("carta"), -1):
				r.append(id)
	return r


## Finestra al centro con le carte da scegliere che non sono sul tavolo: un clic le sceglie come
## sul tavolo (contorno verde quando sono scelte), poi OK.
func _finestra_carte_fuori() -> void:
	_in_finestra.clear()
	var carte := _carte_fuori()
	if carte.is_empty():
		return
	# Il tavolo si scurisce sotto la finestra ma resta cliccabile (una scelta può mescolare carte del tavolo
	# e carte fuori); descrizione e pulsanti si disegnano dopo, sopra il velo.
	var velo := ColorRect.new()
	velo.color = Color(Stile.NERO, 0.45)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tavolo._livello.add_child(velo)
	# A più giocatori al massimo 5 per fila: la finestra resta fra il tuo lato e la descrizione a destra (x 1040)
	var per_riga := mini(carte.size(), 5)
	var righe := ceili(carte.size() / float(per_riga))
	var misura := CartaVista.GRANDE
	var largo := per_riga * (misura.x + 12.0) - 12.0 + 48.0
	var alto := righe * (misura.y + 12.0) - 12.0 + 72.0
	var centro := Vector2(Schermo.lato() + 735.0, 470)
	var dove := centro - Vector2(largo, alto) / 2.0
	var fondo := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(Stile.TAVOLO_PANNELLO, 0.97)
	st.border_color = Stile.OTTONE_SCURO
	st.set_border_width_all(2)
	st.set_corner_radius_all(14)
	fondo.add_theme_stylebox_override("panel", st)
	fondo.position = dove
	fondo.size = Vector2(largo, alto)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	tavolo._livello.add_child(fondo)
	var zone := {}
	for c in carte:
		zone[_nome_zona(TestiTavolo._parola(tavolo.stato.carta(c).get("Zone")))] = true
	var titolo := "Scegli fra queste carte" + (" (%s)" % ", ".join(PackedStringArray(zone.keys())) if not zone.is_empty() else "")
	var t_fuori := tavolo._scrivi(titolo, dove + Vector2(24, 16), 15, Stile.OTTONE_CHIARO)
	t_fuori.add_theme_font_override("font", Stile.TITOLO)
	for i in carte.size():
		var riga := i / per_riga
		var col := i % per_riga
		tavolo.campo._metti_carta(carte[i], dove + Vector2(24 + col * (misura.x + 12.0), 48 + riga * (misura.y + 12.0)), misura)
		_in_finestra[carte[i]] = true
	if tavolo._prova:
		_finestre_carte_fuori += 1


func _nome_zona(zona: String) -> String:
	return {"Library": "dal grimorio", "Graveyard": "dal cimitero", "Exile": "dall'esilio", "Hand": "dalla mano",
		"Command": "dalla zona di comando", "Stack": "dalla pila"}.get(zona, "")


# Finestre, riquadri e avvisi sono pannelli scuri con il filo d'ottone, come i pannelli del mockup sopra il tavolo;
# il pulsante da premere è arancione come «Passa».

## Il fondo di una finestra o di un riquadro.
func _fondo_finestra(r: Rect2) -> Control:
	return Piano3D.pannello_scuro(r, Stile.OTTONE_SCURO, 0.97)


## Un riquadro dentro una finestra (il testo di una carta, la cronistoria): più chiaro e con il filo.
func _foglietto(r: Rect2) -> Control:
	var f := Piano3D.pannello_scuro(r, Stile.TAVOLO_FILO, 1.0, Stile.RAGGIO, false)
	(f.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Stile.TAVOLO_FOGLIETTO
	return f


## Colori delle scritte nelle finestre, quelli del mockup (crema, crema tenue, ottone).
func _c_testo() -> Color:
	return Stile.TAVOLO_TESTO


func _c_tenue() -> Color:
	return Stile.TAVOLO_TESTO_TENUE


func _c_accento() -> Color:
	return Stile.OTTONE_CHIARO


func _c_rosso() -> Color:
	return Stile.TAVOLO_DANNO


func _c_scelta() -> Color:
	return Stile.ROSA


## Una carta piccola fuori dal tavolo (righe delle finestre, riquadri, fila degli attaccanti): come le
## carte del piano (bordo del colore, illustrazione, fascia del nome).
func _faccia(s: Dictionary, misura: Vector2) -> Control:
	return CartaVista.sul_tavolo(s, false, misura)


## Il pulsante di una finestra: il principale arancione come «Passa», gli altri scuri con il filo
## d'ottone spento (come «Concludi il turno»). Spento resta leggibile ma tenue.
func _stile_finestra_3d(b: Button, principale: bool) -> void:
	var st := StyleBoxFlat.new()
	var scritta := Stile.OTTONE_CHIARO
	if principale:
		st.bg_color = Stile.PASSA
		st.border_color = Stile.PASSA_BORDO
		scritta = Stile.PASSA_TESTO
	else:
		st.bg_color = Color(Stile.TAVOLO_INCHIOSTRO, 0.85)
		st.border_color = Stile.OTTONE_SPENTO
	st.set_border_width_all(1)
	st.set_corner_radius_all(Stile.RAGGIO)
	st.content_margin_left = 10
	st.content_margin_right = 10
	var sopra := st.duplicate() as StyleBoxFlat
	sopra.bg_color = Stile.PASSA_SOPRA if principale else st.bg_color.lightened(0.12)
	sopra.border_color = Stile.PASSA_BORDO if principale else Stile.OTTONE
	var spento := st.duplicate() as StyleBoxFlat
	spento.bg_color = Color(st.bg_color.darkened(0.45), 0.7)
	spento.border_color = Stile.OTTONE_SPENTO
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", sopra)
	b.add_theme_stylebox_override("pressed", sopra)
	b.add_theme_stylebox_override("hover_pressed", sopra)
	b.add_theme_stylebox_override("disabled", spento)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for n in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(n, scritta)
	b.add_theme_color_override("font_disabled_color", Color(Stile.TAVOLO_TESTO_TENUE, 0.55))
	# I simboli (− + ▲ ▼) nel carattere dei testi: in Alegreya i triangoli vengono minuscoli
	b.add_theme_font_override("font", Stile.TITOLO if principale and b.text.length() > 1 else Stile.CARATTERE_FORTE)


## Riquadro per le richieste bloccanti: scelte da un elenco, sì/no, divisione del danno.
func _finestra_richiesta() -> void:
	var r := tavolo.stato.richiesta
	var numero := int(r.get("richiesta", -1))
	if numero != _richiesta_corrente:
		_richiesta_corrente = numero
		_filtro_richiesta = ""
		_cerca_attiva = false
		_scelte_richiesta = []
		for i in r.get("predefinite", []):
			_scelte_richiesta.append(int(i))
		tavolo.numeri._danni = []
		for x in r.get("proposta", []):
			tavolo.numeri._danni.append(int(x))
		tavolo.numeri._testo_scritto = TestiTavolo._parola(r.get("iniziale"))
		tavolo.numeri._scrivi_attivo = true
		tavolo.numeri._numero_libero = -1

	var velo := ColorRect.new()
	velo.color = Color(Stile.OMBRA, 0.6)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_STOP # il tavolo non si tocca finché non si risponde
	tavolo._livello.add_child(velo)
	# Fase 5 (mockup «Finestre di scelta»): finestra grande al centro, salvo la divisione del danno
	var grande := String(r.get("tipo")) != "assegnaDanno"

	# Il fondo si allarga con il riquadro
	var riquadro := Panel.new()
	riquadro.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var fondo_f := _fondo_finestra(Rect2())
	fondo_f.set_anchors_preset(Control.PRESET_FULL_RECT)
	riquadro.add_child(fondo_f)
	# Numeri e domande sì/no occupano meno posto: finestra più bassa, sempre centrata
	var bassa := grande and String(r.get("tipo")) == "richiesta" and _forma_richiesta(r) in ["numero", "domanda", "scrivi"]
	riquadro.position = Vector2(340, 270) if bassa else (Vector2(340, 160) if grande else Vector2(440, 210))
	riquadro.position.x += Schermo.lato()
	riquadro.size = Vector2(760, 360) if bassa else (Vector2(760, 580) if grande else Vector2(560, 440))
	# Scelta di X con il mana che puoi pagare (ManaPerX del ponte): due righe e «Il massimo» in più
	if bassa and _forma_richiesta(r) == "numero" and r.get("mana") is Dictionary:
		riquadro.size.y += 70.0
		riquadro.position.y -= 35.0
	# Carte solo da vedere («Ho visto»): finestra grande quanto il contenuto, con le carte più grandi
	# (prova del 09/12/2026: finestra enorme e vuota con le carte piccole in un angolo)
	if grande and String(r.get("tipo")) == "richiesta" and _forma_richiesta(r) == "rivela" \
			and r.get("opzioni", []).size() <= CARTE_DA_VEDERE_IN_FILA:
		riquadro.size = _misura_rivela(r)
		riquadro.position = (Vector2(Tavolo.LARGHEZZA, 900) - riquadro.size) / 2.0
	# Divisioni (mana, danni, segnalini): finestra alta quanto le righe, non 580 quasi vuota (prova del 10/12/2026)
	if String(r.get("tipo")) == "dividi":
		var solo_mana := tavolo.numeri._divisione_di_mana(r)
		riquadro.size = Vector2(560 if solo_mana else 760, (26 if r.get("carta") != null else 0) + 36 + 34 + tavolo.numeri._altezza_righe_dividi(r) + 30 + 8 + 52)
		riquadro.position = (Vector2(Tavolo.LARGHEZZA, Tavolo.ALTEZZA) - riquadro.size) / 2.0
	# Divisione del danno fra i bloccanti: alta quanto le righe, non 440 mezza vuota (foto del 22/12/2026)
	if String(r.get("tipo")) == "assegnaDanno":
		riquadro.size.y = tavolo.numeri._altezza_danno(r)
		riquadro.position.y = (Tavolo.ALTEZZA - riquadro.size.y) / 2.0
	# Scelte a testo (modalità di una carta, opzioni di Forge): alta quanto il contenuto, non 580 quasi vuota
	# (seconda prova del 10/12/2026)
	if grande and String(r.get("tipo")) == "richiesta" and _forma_richiesta(r) == "testi":
		var dentro := riquadro.size.x - 48.0
		var alta := 36.0 + 21.0 + _altezza_testo(TestiTavolo.testo_forge(TestiTavolo._parola(r.get("testo"))), 16, dentro) + 8.0 \
				+ minf(_altezza_elenco_testi(r.get("opzioni", []), dentro), ALTEZZA_ELENCO_TESTI) + 8.0 + 44.0 + 8.0
		riquadro.size.y = clampf(alta, 220.0, 580.0)
		riquadro.position.y = (Tavolo.ALTEZZA - riquadro.size.y) / 2.0
	_carta_che_chiede(r, riquadro)
	tavolo._livello.add_child(riquadro)

	var colonna := VBoxContainer.new()
	colonna.position = Vector2(24, 18)
	colonna.size = riquadro.size - Vector2(48, 36)
	colonna.add_theme_constant_override("separation", 8)
	riquadro.add_child(colonna)

	var titolo := TestiTavolo.testo_forge(TestiTavolo._parola(r.get("titolo")))
	if r.get("carta") != null:
		var nome := TestiTavolo._parola(tavolo.stato.stato_carta(int(r.get("carta"))).get("Name"))
		if nome != "":
			titolo = nome if titolo == "" else "%s · %s" % [titolo, nome]
	if titolo != "":
		colonna.add_child(tavolo._testo(titolo, 13, Stile.OTTONE))
	match String(r.get("tipo")):
		"assegnaDanno":
			tavolo.numeri._contenuto_danno(r, colonna)
		"dividi":
			tavolo.numeri._contenuto_dividi(r, colonna)
		_:
			_contenuto_scelta(r, colonna)


func _carta_che_chiede(r: Dictionary, riquadro: Control) -> void:
	var id := TestiTavolo._numero(r.get("carta"), -1)
	if id < 0 or tavolo.stato.stato_carta(id).is_empty():
		id = _carta_comune_ordine(r) if String(r.get("tipo")) == "richiesta" else -1
	if id < 0 or tavolo.stato.stato_carta(id).is_empty():
		id = TestiTavolo._numero(r.get("fonte"), -1)
	if id < 0 or tavolo.stato.stato_carta(id).is_empty():
		id = tavolo.zoom._carta_in_lancio()  # scelte mentre lanci (modalità, valore di X…): la carta che stai lanciando
	var s := tavolo.stato.stato_carta(id) if id >= 0 else {}
	if s.is_empty():
		return
	var misura := CartaVista.DETTAGLIO
	var largo := misura.x + STACCO_CARTA_CHE_CHIEDE + riquadro.size.x
	if largo > Tavolo.LARGHEZZA - 16.0:
		return  # non c'è posto (non succede con le finestre di oggi): meglio la finestra intera
	var x := (Tavolo.LARGHEZZA - largo) / 2.0
	riquadro.position.x = x + misura.x + STACCO_CARTA_CHE_CHIEDE
	var vista := CartaVista.dettaglio(s)
	misura = CartaVista.misura_dettaglio(vista)
	var y := clampf(riquadro.position.y + (riquadro.size.y - misura.y) / 2.0, 8.0, Tavolo.ALTEZZA - misura.y - 8.0)
	vista.position = Vector2(x, y)
	vista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tavolo._livello.add_child(vista)
	_carta_che_chiede_vista = id


## La misura della finestra compatta delle carte da vedere: le carte in una fila, il testo sopra, «Ho visto» sotto.
func _misura_rivela(r: Dictionary) -> Vector2:
	var n := maxi(1, r.get("opzioni", []).size())
	var largo := maxf(n * (MANO_GRANDE.x + 20.0) - 10.0, 420.0)
	var testo := TestiTavolo.testo_forge(TestiTavolo._parola(r.get("testo")))
	var alto := 36.0 + 8.0 + (MANO_GRANDE.y + 10.0) + 8.0 + 44.0
	if testo != "":
		alto += ThemeDB.fallback_font.get_multiline_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, largo, 16).y + 14.0
	if TestiTavolo._parola(r.get("titolo")) != "" or r.get("carta") != null:
		alto += 26.0
	return Vector2(largo + 48.0, alto)


## Una richiesta di Forge nella finestra al centro (mockup «Finestre di scelta», 08/12/2026).
## Forma decisa dalle opzioni: carte (con l'illustrazione, cercabili se sono tante), numero (− e +),
## testi lunghi (modalità), domande sì/no (si risponde con un clic). Carte solo da vedere: «Ho visto».
func _contenuto_scelta(r: Dictionary, colonna: VBoxContainer) -> void:
	var larghezza := colonna.size.x
	var domanda := tavolo._testo(TestiTavolo.testo_forge(TestiTavolo._parola(r.get("testo"))), 16, _c_testo())
	domanda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	domanda.custom_minimum_size = Vector2(larghezza, 0)
	colonna.add_child(domanda)
	var minimo := int(r.get("min", 1))
	var massimo := int(r.get("max", 1))
	var opzioni: Array = r.get("opzioni", [])
	var forma := _forma_richiesta(r)
	_forma_vista = forma
	match forma:
		"domanda":
			_contenuto_domanda(r, colonna)
			return
		"numero":
			tavolo.numeri._contenuto_numero(r, colonna)
			return
		"ordina":
			_contenuto_ordine(r, colonna)
			return
		"sottoinsieme":
			_contenuto_sottoinsieme(r, colonna)
			return
		"scrivi":
			tavolo.numeri._contenuto_scrivi(r, colonna)
			return
	if forma in ["carte", "rivela"]:
		_contenuto_carte(r, colonna, forma == "rivela")
	else:
		_contenuto_testi(opzioni, colonna, massimo)
	if forma == "rivela":
		colonna.add_child(_pulsante_finestra("Ho visto", true, func() -> void: _rispondi([])))
		return
	var pronte := _scelte_richiesta.size() >= minimo and _scelte_richiesta.size() <= massimo
	var conta := "%d di %d" % [_scelte_richiesta.size(), massimo] if minimo == massimo \
			else "%d (da %d a %d)" % [_scelte_richiesta.size(), minimo, massimo]
	colonna.add_child(_pulsante_finestra("Conferma · " + conta, pronte, func() -> void: _rispondi(_scelte_richiesta.duplicate())))


## «domanda»: sì/no e scelte di Forge che si chiudono con un clic; «numero»: un valore da un intervallo;
## «rivela»: carte da guardare (niente da scegliere); «carte»: carte o giocatori; «testi»: tutto il resto.
## Fase 6: «sottoinsieme» (alcune voci di un elenco, in ordine), «scrivi» (testo o numero senza elenco).
func _forma_richiesta(r: Dictionary) -> String:
	var opzioni: Array = r.get("opzioni", [])
	if String(r.get("metodo")) == "order":
		var tutte := int(r.get("min", 0)) == opzioni.size() and int(r.get("max", 0)) == opzioni.size()
		return "ordina" if tutte else "sottoinsieme"
	if String(r.get("metodo")) == "showInputDialog" and opzioni.is_empty():
		return "scrivi"
	if String(r.get("metodo")) in ["confirm", "confirmWithCards", "showConfirmDialog", "showOptionDialog", "getAbilityToPlay"]:
		return "domanda"
	if int(r.get("max", 1)) == 0:
		return "rivela"
	if _numeri_opzioni(opzioni).size() >= 2:
		return "numero"
	var con_rif := 0
	for o in opzioni:
		if o.get("rif") is Dictionary:
			con_rif += 1
	return "carte" if con_rif > 0 and con_rif == opzioni.size() else "testi"


## Indici delle opzioni che sono numeri. Forge chiede un numero come elenco di numeri,
## a volte con una voce finale «Altro numero»: quella si ignora (i numeri arrivano già fino a 100).
func _numeri_opzioni(opzioni: Array) -> Array:
	var r: Array = []
	for i in opzioni.size():
		if TestiTavolo._parola(opzioni[i].get("testo")).strip_edges().is_valid_int():
			r.append(i)
		elif i != opzioni.size() - 1:
			return []
	return r


func _contenuto_domanda(r: Dictionary, colonna: VBoxContainer) -> void:
	var coinvolte: Array = r.get("coinvolte", [])
	if not coinvolte.is_empty():
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 8)
		for c in coinvolte.slice(0, 7):
			fila.add_child(_cella_carta({"rif": {"rif": "carta", "id": int(c)}}, -1, false, false))
		colonna.add_child(fila)
	var opzioni: Array = r.get("opzioni", [])
	for i in opzioni.size():
		colonna.add_child(_tessera(TestiTavolo._parola(opzioni[i].get("testo"), "?"), i in _scelte_richiesta, colonna.size.x,
				_rispondi.bind([i])))
	if int(r.get("min", 1)) == 0:
		# Prova a 4 del 13/12/2026 (War Room): «Che cosa vuoi fare con questa carta?» non si poteva chiudere.
		# Con «una o nessuna» Forge accetta la risposta vuota: l'abilità non si attiva e torni alla priorità.
		var pulsanti := HBoxContainer.new()
		pulsanti.alignment = BoxContainer.ALIGNMENT_END
		pulsanti.custom_minimum_size = Vector2(colonna.size.x, 0)
		pulsanti.add_child(_pulsante_secondario("Annulla", func() -> void: _rispondi([])))
		colonna.add_child(pulsanti)


func _valore_opzione(i: int) -> int:
	return int(TestiTavolo._parola(tavolo.stato.richiesta.get("opzioni", [])[i].get("testo")))


func _pulsante_secondario(testo: String, azione: Callable) -> Button:
	var b := _pulsante_finestra(testo, true, azione)
	_rendi_secondario(b)
	return b


func _rendi_secondario(b: Button) -> void:
	_stile_finestra_3d(b, false)


## Carte (o giocatori) in una griglia che scorre; con più di 12 carte si cercano per nome.
func _contenuto_carte(r: Dictionary, colonna: VBoxContainer, solo_vedere: bool) -> void:
	var opzioni: Array = r.get("opzioni", [])
	var massimo := int(r.get("max", 1))
	if opzioni.size() > 12:
		var cerca := LineEdit.new()
		cerca.placeholder_text = "Cerca per nome…"
		cerca.text = _filtro_richiesta
		cerca.custom_minimum_size = Vector2(320, 34)
		cerca.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		colonna.add_child(cerca)
		cerca.text_changed.connect(func(t: String) -> void:
			_filtro_richiesta = t
			_filtra_carte())
		if _cerca_attiva:
			cerca.grab_focus.call_deferred()
			cerca.caret_column = cerca.text.length()
		cerca.focus_entered.connect(func() -> void: _cerca_attiva = true)
		cerca.focus_exited.connect(func() -> void: _cerca_attiva = false)
	var in_fila := solo_vedere and opzioni.size() <= CARTE_DA_VEDERE_IN_FILA
	var scorri := ScrollContainer.new()
	scorri.custom_minimum_size = Vector2(colonna.size.x, MANO_GRANDE.y + 10.0 if in_fila else 318.0)
	scorri.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	colonna.add_child(scorri)
	_griglia_richiesta = GridContainer.new()
	_griglia_richiesta.columns = maxi(1, opzioni.size()) if in_fila else 6
	_griglia_richiesta.add_theme_constant_override("h_separation", 10)
	_griglia_richiesta.add_theme_constant_override("v_separation", 10)
	scorri.add_child(_griglia_richiesta)
	for i in opzioni.size():
		_griglia_richiesta.add_child(_cella_carta(opzioni[i], i, i in _scelte_richiesta, not solo_vedere, massimo,
				MANO_GRANDE if in_fila else CartaVista.GRANDE))
	_filtra_carte()
	if opzioni.size() > 12:
		colonna.add_child(tavolo._testo("%d carte: scorri per vederle tutte." % opzioni.size(), 12, _c_tenue()))


## Una carta della finestra: con l'illustrazione, contorno verde e ✓ se scelta, ingrandita al passaggio del mouse.
func _cella_carta(opzione: Dictionary, i: int, scelta: bool, cliccabile: bool, massimo: int = 1,
		misura := CartaVista.GRANDE) -> Control:
	var cella := Control.new()
	cella.custom_minimum_size = misura + Vector2(10, 10)
	cella.set_meta("indice", i)
	var rif: Dictionary = opzione.get("rif", {})
	var id := int(rif.get("id", -1))
	var vista: Control
	if String(rif.get("rif", "")) == "giocatore":
		vista = _tessera_giocatore(id)
		cella.set_meta("nome", TestiTavolo._parola(tavolo.stato.giocatore(id).get("Name")))
	else:
		var s := tavolo.stato.stato_carta(id)
		# Nelle finestre di scelta (mano iniziale, carte da guardare o da scegliere) la carta intera, come in mano
		vista = CartaVista.dorso(misura) if s.is_empty() else CartaVista.intera(s, misura)
		cella.set_meta("nome", TestiTavolo._parola(s.get("Name"), TestiTavolo._parola(opzione.get("testo"))))
		if not s.is_empty():
			tavolo.zoom._zoom_su(cella, id)
	vista.position = Vector2(5, 5)
	vista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cella.add_child(vista)
	if scelta:
		var bordo := Panel.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color.TRANSPARENT
		st.border_color = _c_scelta()
		st.set_border_width_all(4)
		st.set_corner_radius_all(9)
		bordo.add_theme_stylebox_override("panel", st)
		bordo.position = Vector2(2, 2)
		bordo.size = CartaVista.GRANDE + Vector2(6, 6)
		bordo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cella.add_child(bordo)
		var segno := tavolo._testo("✓", 18, Stile.INCHIOSTRO)
		var ss := StyleBoxFlat.new()
		ss.bg_color = _c_scelta()
		ss.set_corner_radius_all(12)
		segno.add_theme_stylebox_override("normal", ss)
		segno.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		segno.position = Vector2(76, 104)
		segno.size = Vector2(24, 24)
		cella.add_child(segno)
	if cliccabile:
		cella.mouse_filter = Control.MOUSE_FILTER_STOP
		cella.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cella.gui_input.connect(tavolo._su_clic.bind(_scegli_opzione.bind(i, false, massimo)))
	else:
		cella.mouse_filter = Control.MOUSE_FILTER_PASS
	return cella


func _tessera_giocatore(id: int) -> Control:
	var p := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Stile.RITRATTO_TUO if id == tavolo.stato.io() else Stile.RITRATTO_AVVERSARIO
	st.border_color = Stile.TESTO_CHIARO
	st.bg_color = tavolo._colore_giocatore(id).darkened(0.64)
	st.border_color = Stile.OTTONE
	st.set_border_width_all(3)
	st.set_corner_radius_all(10)
	p.add_theme_stylebox_override("panel", st)
	p.size = CartaVista.GRANDE
	var nome := tavolo._testo(TestiTavolo._parola(tavolo.stato.giocatore(id).get("Name"), "Giocatore"), 15, _c_testo())
	nome.add_theme_font_override("font", Stile.TITOLO)
	nome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nome.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nome.size = CartaVista.GRANDE
	p.add_child(nome)
	return p


## Mostra solo le carte il cui nome contiene il testo cercato (senza ridisegnare: la ricerca resta attiva).
func _filtra_carte() -> void:
	if _griglia_richiesta == null or not is_instance_valid(_griglia_richiesta):
		return
	var cerca := _filtro_richiesta.strip_edges().to_lower()
	for cella in _griglia_richiesta.get_children():
		(cella as Control).visible = cerca == "" or String(cella.get_meta("nome", "")).to_lower().contains(cerca)


## Altezza stimata di un testo che va a capo entro «largo» punti.
static func _altezza_testo(t: String, taglia: int, largo: float) -> float:
	if t.strip_edges() == "":
		return 0.0
	var righe := 0
	for pezzo in t.split("\n"):
		righe += maxi(1, ceili(Pezzi.larghezza(pezzo, taglia) / maxf(largo, 1.0)))
	return righe * taglia * 1.45


## Altezza dell'elenco delle tessere di testo (con lo spazio fra l'una e l'altra).
func _altezza_elenco_testi(opzioni: Array, larghezza: float) -> float:
	var h := 0.0
	for o in opzioni:
		h += maxf(48.0, _altezza_testo(TestiTavolo._parola(o.get("testo"), "?"), 15, larghezza - 16.0 - 28.0) + 22.0) + 8.0
	return h


func _contenuto_testi(opzioni: Array, colonna: VBoxContainer, massimo: int) -> void:
	var scorri := ScrollContainer.new()
	scorri.custom_minimum_size = Vector2(colonna.size.x, minf(_altezza_elenco_testi(opzioni, colonna.size.x), ALTEZZA_ELENCO_TESTI))
	scorri.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	colonna.add_child(scorri)
	var elenco := VBoxContainer.new()
	elenco.add_theme_constant_override("separation", 8)
	scorri.add_child(elenco)
	for i in opzioni.size():
		elenco.add_child(_tessera(TestiTavolo._parola(opzioni[i].get("testo"), "?"), i in _scelte_richiesta, colonna.size.x - 16,
				_scegli_opzione.bind(i, false, massimo)))


## Riquadro con un testo che va a capo: verde con ✓ se scelto.
func _tessera(testo: String, scelta: bool, larghezza: float, azione: Callable) -> Button:
	var b := Button.new()
	b.text = ("✓  " if scelta else "") + testo
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(larghezza, 48)
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", Stile.TESTO_M)
	var st := StyleBoxFlat.new()
	# Righe scure con il filo; la scelta ha il contorno rosa, come le scelte sul tavolo
	st.bg_color = Stile.TAVOLO_FOGLIETTO
	st.border_color = Stile.ROSA if scelta else Stile.TAVOLO_FILO
	st.set_border_width_all(3 if scelta else 1)
	st.set_corner_radius_all(Stile.RAGGIO)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	b.add_theme_stylebox_override("normal", st)
	var sopra := st.duplicate()
	sopra.bg_color = st.bg_color.lightened(0.08)
	b.add_theme_stylebox_override("hover", sopra)
	b.add_theme_stylebox_override("pressed", sopra)
	var inchiostro := Stile.TAVOLO_TESTO_FORTE if scelta else Stile.TAVOLO_TESTO
	sopra.border_color = Stile.ROSA if scelta else Stile.OTTONE
	for n in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(n, inchiostro)
	b.pressed.connect(azione)
	return b


## Fase 6 (Issue #36): scegliere alcune voci di un elenco, in ordine. Carte da mettere in fondo dopo
## «Profetizza», attaccanti da stremare... Due file: quelle che restano e quelle scelte (con il nome che
## Forge dà al gruppo); un clic sposta la carta, il numero è l'ordine in cui la si è scelta.
func _contenuto_sottoinsieme(r: Dictionary, colonna: VBoxContainer) -> void:
	var opzioni: Array = r.get("opzioni", [])
	var minimo := int(r.get("min", 0))
	var massimo := int(r.get("max", opzioni.size()))
	var carte := true
	for o in opzioni:
		if not (o.get("rif") is Dictionary) and o.get("carta") == null:
			carte = false
	var restano: Array = []
	for i in opzioni.size():
		if not i in _scelte_richiesta:
			restano.append(i)
	var gruppo := TestiTavolo.testo_forge(TestiTavolo._parola(r.get("gruppo")))
	for parte in [["Restano", restano, false], [gruppo if gruppo != "" else "Scelte", _scelte_richiesta, true]]:
		colonna.add_child(tavolo._testo(String(parte[0]), 12, _c_accento() if parte[2] else _c_tenue()))
		var scorri := ScrollContainer.new()
		scorri.custom_minimum_size = Vector2(colonna.size.x, 150 if carte else 96)
		scorri.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		colonna.add_child(scorri)
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 8)
		scorri.add_child(fila)
		var posto := 0
		for i in parte[1]:
			posto += 1
			var i_opzione := int(i)
			if carte:
				var o: Dictionary = opzioni[i_opzione]
				if not (o.get("rif") is Dictionary):
					o = {"testo": o.get("testo"), "rif": {"rif": "carta", "id": int(o.get("carta"))}}
				var cella := _cella_carta(o, i_opzione, false, true, massimo)
				if parte[2]:
					cella.add_child(_bollino(str(posto)))
				fila.add_child(cella)
			else:
				var testo := ("%d.  " % posto if parte[2] else "") + TestiTavolo._parola(opzioni[i_opzione].get("testo"), "?")
				fila.add_child(_tessera(testo, parte[2], 220, _scegli_opzione.bind(i_opzione, false, massimo)))
		if (parte[1] as Array).is_empty():
			fila.add_child(tavolo._testo("nessuna", 12, _c_tenue()))
	colonna.add_child(tavolo._testo("Un clic sposta una carta da una fila all'altra; il numero è l'ordine in cui la scegli.", 12,
			_c_tenue()))
	var pronte := _scelte_richiesta.size() >= minimo and _scelte_richiesta.size() <= massimo
	var conta := "%d" % _scelte_richiesta.size() if minimo == 0 and massimo == opzioni.size() \
			else ("%d di %d" % [_scelte_richiesta.size(), massimo] if minimo == massimo \
			else "%d (da %d a %d)" % [_scelte_richiesta.size(), minimo, massimo])
	colonna.add_child(_pulsante_finestra("Conferma · " + conta, pronte, func() -> void: _rispondi(_scelte_richiesta.duplicate())))


## Il numero d'ordine in un cerchio oro, in alto a sinistra di una carta della finestra.
func _bollino(testo: String) -> Label:
	var n := tavolo._testo(testo, 13, Stile.INCHIOSTRO)
	var st := StyleBoxFlat.new()
	st.bg_color = _c_accento()
	st.set_corner_radius_all(11)
	n.add_theme_stylebox_override("normal", st)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	n.position = Vector2(78, 108)
	n.size = Vector2(22, 22)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return n


## Ordinare (abilità innescate insieme, carte da rimettere nel grimorio): trascina le carte, oppure
## usa ◀ e ▶. La prima a sinistra è quella che Forge chiama «in cima» (per le abilità: si risolve prima).
func _contenuto_ordine(r: Dictionary, colonna: VBoxContainer) -> void:
	var opzioni: Array = r.get("opzioni", [])
	if _scelte_richiesta.size() != opzioni.size():
		_scelte_richiesta = range(opzioni.size())
	# Prova del 10/12/2026: prima una fila di carte uguali con il testo tagliato («Whenever Flagello del…»).
	# Ora una riga per abilità, dall'alto (si risolve per prima) in giù, con il testo intero; la carta, se è
	# la stessa per tutte, è una volta sola, grande, accanto alla finestra (_carta_che_chiede).
	var comune := _carta_comune_ordine(r)
	# Seconda prova del 10/12/2026: stesso testo ripetuto con numeri interni («(154)»). Il testo comune va
	# sopra una volta sola; ogni riga dice solo cosa cambia (per il Monarca: chi lo diventa, con quale creatura)
	var testi := TestiTavolo.testi_ordine(opzioni.map(func(o): return TestiTavolo._parola(o.get("testo"), "?")), _nome_controllore_di)
	if String(testi["comune"]) != "":
		var sopra := tavolo._testo(String(testi["comune"]), 15, _c_testo())
		sopra.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sopra.custom_minimum_size = Vector2(colonna.size.x, 0)
		colonna.add_child(sopra)
	var scorri := ScrollContainer.new()
	scorri.custom_minimum_size = Vector2(colonna.size.x, ALTEZZA_ELENCO_ORDINE)
	scorri.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	colonna.add_child(scorri)
	var elenco := VBoxContainer.new()
	elenco.add_theme_constant_override("separation", 8)
	elenco.custom_minimum_size = Vector2(colonna.size.x - 16, 0)
	scorri.add_child(elenco)
	for posto in _scelte_richiesta.size():
		var quale := int(_scelte_richiesta[posto])
		elenco.add_child(_riga_ordine(opzioni[quale], posto, _scelte_richiesta.size(),
				comune < 0, colonna.size.x - 16, String(testi["righe"][quale])))
	var nota := tavolo._testo("La prima in alto si risolve per prima. Trascina una riga su un'altra per scambiarle, oppure usa ▲ e ▼.",
			12, _c_tenue())
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nota.custom_minimum_size = Vector2(colonna.size.x, 0)
	colonna.add_child(nota)
	var pulsanti := HBoxContainer.new()
	pulsanti.alignment = BoxContainer.ALIGNMENT_END
	pulsanti.add_theme_constant_override("separation", 12)
	pulsanti.custom_minimum_size = Vector2(colonna.size.x, 0)
	var predefinito := _pulsante_finestra("Ordine predefinito", true, func() -> void:
		_scelte_richiesta = []
		for i in tavolo.stato.richiesta.get("predefinite", []):
			_scelte_richiesta.append(int(i))
		tavolo._da_ridisegnare = true)
	_rendi_secondario(predefinito)
	pulsanti.add_child(predefinito)
	pulsanti.add_child(_pulsante_finestra("Conferma l'ordine", true, func() -> void: _rispondi(_scelte_richiesta.duplicate())))
	colonna.add_child(pulsanti)


## La carta delle voci da ordinare, se è la stessa per tutte (le abilità di un drago che attacca), altrimenti -1.
func _carta_comune_ordine(r: Dictionary) -> int:
	if _forma_richiesta(r) != "ordina":
		return -1
	var comune := -2
	for o in r.get("opzioni", []):
		var c := _carta_di_opzione(o)
		if c < 0 or (comune != -2 and c != comune):
			return -1
		comune = c
	return comune if comune >= 0 and not tavolo.stato.stato_carta(comune).is_empty() else -1


func _carta_di_opzione(opzione: Dictionary) -> int:
	var rif: Dictionary = opzione.get("rif", {}) if opzione.get("rif") is Dictionary else {}
	if String(rif.get("rif", "")) == "carta":
		return int(rif.get("id", -1))
	if opzione.get("carta") != null:
		return int(opzione.get("carta"))
	return -1


func _nome_controllore_di(carta: int) -> String:
	var g := TestiTavolo._numero(tavolo.stato.carta(carta).get("Controller"), -1)
	if g < 0:
		return ""
	return "Tu" if g == tavolo.stato.io() else TestiTavolo._parola(tavolo.stato.giocatore(g).get("Name"))


func _riga_ordine(opzione: Dictionary, posto: int, quante: int, con_carta: bool, larghezza: float, testo_riga := "") -> Control:
	var riga := PanelContainer.new()
	var sr := StyleBoxFlat.new()
	sr.bg_color = Stile.TAVOLO_FOGLIETTO
	sr.border_color = _c_accento() if posto == 0 else (Stile.TAVOLO_FILO)
	sr.set_border_width_all(2)
	sr.set_corner_radius_all(10)
	sr.content_margin_left = 10
	sr.content_margin_right = 10
	sr.content_margin_top = 8
	sr.content_margin_bottom = 8
	riga.add_theme_stylebox_override("panel", sr)
	riga.custom_minimum_size = Vector2(larghezza, 0)
	riga.mouse_filter = Control.MOUSE_FILTER_STOP
	riga.mouse_default_cursor_shape = Control.CURSOR_DRAG
	var dentro := HBoxContainer.new()
	dentro.add_theme_constant_override("separation", 12)
	riga.add_child(dentro)
	var numero := tavolo._testo(str(posto + 1), 15, Stile.INCHIOSTRO)
	var sn := StyleBoxFlat.new()
	sn.bg_color = _c_accento() if posto == 0 else (Stile.TAVOLO_TESTO_TENUE)
	sn.set_corner_radius_all(14)
	numero.add_theme_stylebox_override("normal", sn)
	numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	numero.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	numero.custom_minimum_size = Vector2(28, 28)
	numero.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dentro.add_child(numero)
	var carta := _carta_di_opzione(opzione)
	var s := tavolo.stato.stato_carta(carta)
	var larga_carta := 0.0
	if con_carta and carta >= 0:
		var figura := Control.new()
		figura.custom_minimum_size = CartaVista.PICCOLA
		figura.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var vista := CartaVista.dorso(CartaVista.PICCOLA) if s.is_empty() else _faccia(s, CartaVista.PICCOLA)
		vista.mouse_filter = Control.MOUSE_FILTER_IGNORE
		figura.add_child(vista)
		if not s.is_empty():
			figura.mouse_filter = Control.MOUSE_FILTER_PASS
			tavolo.zoom._zoom_su(figura, carta)
		dentro.add_child(figura)
		larga_carta = CartaVista.PICCOLA.x + 12.0
	var testo := tavolo._testo(testo_riga if testo_riga != "" else TestiTavolo._parola(opzione.get("testo"), "?"), 15, _c_testo())
	testo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	testo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	testo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	testo.custom_minimum_size = Vector2(larghezza - 20 - 40 - larga_carta - 2 * 50 - 3 * 12, 0)
	dentro.add_child(testo)
	var su := _pulsante_finestra("▲", posto > 0, _sposta_ordine.bind(posto, -1))
	var giu := _pulsante_finestra("▼", posto < quante - 1, _sposta_ordine.bind(posto, 1))
	for b in [su, giu]:
		b.custom_minimum_size = Vector2(44, 36)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size", Stile.TESTO_XL)  # i triangoli di Alegreya sono piccoli
		dentro.add_child(b)
	# Trascinare: si prende una riga e si lascia su un'altra
	riga.set_drag_forwarding(
		func(_punto: Vector2) -> Variant:
			var anteprima := tavolo._testo("%d · %s" % [posto + 1, TestiTavolo._parola(opzione.get("testo"), "?").left(40)], 13, _c_testo())
			riga.set_drag_preview(anteprima)
			return {"posto_ordine": posto},
		func(_punto: Vector2, dati: Variant) -> bool:
			return dati is Dictionary and dati.has("posto_ordine"),
		func(_punto: Vector2, dati: Variant) -> void:
			_scambia_ordine(int(dati["posto_ordine"]), posto))
	return riga


func _sposta_ordine(posto: int, passo: int) -> void:
	_scambia_ordine(posto, clampi(posto + passo, 0, _scelte_richiesta.size() - 1))


func _scambia_ordine(da: int, a: int) -> void:
	if da == a or da < 0 or a < 0 or da >= _scelte_richiesta.size() or a >= _scelte_richiesta.size():
		return
	var x = _scelte_richiesta[da]
	_scelte_richiesta[da] = _scelte_richiesta[a]
	_scelte_richiesta[a] = x
	tavolo._da_ridisegnare = true


func _scegli_opzione(i: int, subito: bool, massimo: int) -> void:
	if subito:
		_rispondi([i])
		return
	if _scelte_richiesta.has(i):
		_scelte_richiesta.erase(i)
	elif massimo == 1:
		_scelte_richiesta = [i]
	elif _scelte_richiesta.size() < massimo:
		_scelte_richiesta.append(i)
	tavolo._da_ridisegnare = true


func _pulsante_finestra(testo: String, attivo: bool, azione: Callable) -> Button:
	var b := Button.new()
	b.text = testo
	b.disabled = not attivo
	b.custom_minimum_size = Vector2(200, 44)
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", Stile.TESTO_M)
	_stile_finestra_3d(b, true)
	b.pressed.connect(azione)
	return b


func _rispondi(scelte: Array) -> void:
	if tavolo._connessione.invia("risposta", {"richiesta": int(tavolo.stato.richiesta.get("richiesta", -1)), "scelte": scelte}):
		tavolo.stato.richiesta_risposta()
		tavolo.storia._chiudi_cronistoria()
		tavolo._da_ridisegnare = true


## Risposta con dati diversi dagli indici: «numero» con «Altro…», «quantita» per «dividi».
func _rispondi_con(dati: Dictionary) -> void:
	var d := dati.duplicate()
	d["richiesta"] = int(tavolo.stato.richiesta.get("richiesta", -1))
	if tavolo._connessione.invia("risposta", d):
		tavolo.stato.richiesta_risposta()
		tavolo.storia._chiudi_cronistoria()
		tavolo._da_ridisegnare = true


## Risposta a un testo o numero da scrivere; null vuol dire Annulla.
func _rispondi_testo(testo: Variant) -> void:
	_rispondi_con({"testo": testo})


func _rispondi_danno(danni: Array) -> void:
	if tavolo._connessione.invia("risposta", {"richiesta": int(tavolo.stato.richiesta.get("richiesta", -1)), "danni": danni}):
		tavolo.stato.richiesta_risposta()
		tavolo.storia._chiudi_cronistoria()
		tavolo._da_ridisegnare = true
