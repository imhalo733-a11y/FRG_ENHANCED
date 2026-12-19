## Menu iniziale (Fase 7, Issue #21 parte 2; mockup «Menu iniziale» approvato dal responsabile il 09/12/2026).
## Lo apre il tavolo quando il ponte manda l'elenco dei mazzi («mazzi»), prima della schermata «Nuova partita».
## A sinistra le quattro scelte (Gioca, I miei mazzi, Impostazioni, Esci), a destra l'ultima partita con
## «Gioca di nuovo»: riparte con la stessa scelta in un clic.
##
## Come le altre schermate non conosce le regole: «Gioca di nuovo» rimanda al ponte la scelta salvata e il
## ponte la controlla (un mazzo che non c'è più torna come avviso).
##
## Paternità (16/12/2026, LICENZE.md): sotto il titolo «Client di Daniele Diciolla»; in basso a destra
## «Riconoscimenti» (tasto R) apre l'autore del client, le licenze e i crediti dovuti: Forge (GPL-3.0),
## Scryfall e Wizards of the Coast, suoni Kenney, trame, caratteri, Godot.
class_name Menu
extends Control

signal gioca                        ## apre «Nuova partita»
signal gioca_di_nuovo(dati: Dictionary)   ## manda di nuovo l'ultima «nuovaPartita»
signal mazzi                        ## apre «I miei mazzi»
signal impostazione(quale: String)  ## «animazioni», «suoni» o «priorita»: il tavolo cambia e salva
signal scarica_tutte(attiva: bool)   ## «Scarica tutte le carte» acceso o spento: il tavolo chiede l'elenco e salva

const SFONDO := Stile.LEGNO
const PANNELLO := Stile.TAPPETINO
const PANNELLO_ICONA := Stile.TAPPETINO_SOPRA
const BORDO := Stile.CUCITURA
const ORO := Stile.EVIDENZIATORE
const TESTO := Stile.CHIARO
const TESTO_CHIARO := Stile.CHIARO
const TESTO_SPENTO := Stile.SPENTO
const INCHIOSTRO := Stile.MATITA
const FILE_IMPOSTAZIONI := "user://impostazioni.cfg"
const PALLINI := Mana.PALLINI
const AUTORE := "Daniele Diciolla"
## Righe di «Riconoscimenti»: [titoletto, testo]. Le stesse parti di LICENZE.md e del LICENZE.txt del pacchetto.
const RICONOSCIMENTI := [
	["Client di gioco", "Ideato e diretto da " + AUTORE + ". © 2026 " + AUTORE + ", tutti i diritti riservati: schermate, tavolo, editor dei mazzi, animazioni e simboli di mana."],
	["Motore delle regole", "Forge, del team di Forge (github.com/Card-Forge/forge), licenza GPL-3.0. Il ponte fra Forge e questo gioco è GPL-3.0 come Forge: il codice è su github.com/imhalo733-a11y/FRG_ENHANCED."],
	["Illustrazioni delle carte", "Scaricate da Scryfall (scryfall.com) mentre giochi. Magic: The Gathering, nomi, testi e illustrazioni delle carte appartengono a Wizards of the Coast."],
	["Suoni", "Kenney Vleugels (kenney.nl), licenza CC0."],
	["Trame del tavolo", "ambientCG e Poly Haven, licenza CC0."],
	["Caratteri", "Source Sans 3 (Adobe) e Kalam (Indian Type Foundry), SIL Open Font License 1.1."],
	["Motore grafico", "Godot Engine (godotengine.org), licenza MIT."],
]

var illustrazioni: Illustrazioni
## Nella prova della CI l'ultima partita non si legge dal PC.
var ricorda := true
## Testi delle tre impostazioni, dal tavolo: {"animazioni": "Normali", …}
var valori_impostazioni := {}

## Scaricamento di tutte le carte (Impostazioni): acceso, e quante carte ha il catalogo di Forge.
var scarica_tutte_attivo := false
## Carte del catalogo (percorsi, con i retri delle carte a due facce): misurate sul catalogo di Forge del 16/12/2026,
## poi quelle vere quando arriva l'elenco.
var carte_catalogo := 33138

var _ultima := {}
var _avviso := ""
var _impostazioni_aperte := false
var _riconoscimenti_aperti := false
var _riga_carte: Label
var _in_cache := -1
var _prossimo_aggiornamento_ms := 0


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(1440, 900)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if illustrazioni != null:
		illustrazioni.pronta.connect(func(p: String) -> void:
			if p == String(_ultima.get("illustrazione", "")):
				_costruisci())
	_ultima = Menu.leggi_ultima() if ricorda else {}
	_costruisci()


## Un avviso del ponte (per esempio «Gioca di nuovo» con un mazzo che non c'è più).
func avvisa(testo: String) -> void:
	_avviso = testo
	_costruisci()


func ha_ultima() -> bool:
	return not _ultima.get("dati", {}).is_empty()


## Tasti del mockup: Invio = Gioca, M = I miei mazzi, I = Impostazioni, Esc = Esci (o chiude le impostazioni).
## R apre e chiude «Riconoscimenti».
func _unhandled_key_input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	match k.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			gioca.emit()
		KEY_M:
			mazzi.emit()
		KEY_I:
			apri_impostazioni(not _impostazioni_aperte)
		KEY_R:
			apri_riconoscimenti(not _riconoscimenti_aperti)
		KEY_ESCAPE:
			if _riconoscimenti_aperti:
				apri_riconoscimenti(false)
			elif _impostazioni_aperte:
				apri_impostazioni(false)
			else:
				get_tree().quit()
		_:
			return
	get_viewport().set_input_as_handled()


func apri_impostazioni(aperte: bool) -> void:
	_impostazioni_aperte = aperte
	if aperte:
		_riconoscimenti_aperti = false
	_costruisci()


func apri_riconoscimenti(aperti: bool) -> void:
	_riconoscimenti_aperti = aperti
	if aperti:
		_impostazioni_aperte = false
	_costruisci()


## Mentre le Impostazioni sono aperte, la riga delle carte si aggiorna una volta al secondo.
func _process(_delta: float) -> void:
	if not _impostazioni_aperte or _riga_carte == null or not is_instance_valid(_riga_carte) \
			or Time.get_ticks_msec() < _prossimo_aggiornamento_ms:
		return
	_prossimo_aggiornamento_ms = Time.get_ticks_msec() + 1000
	_riga_carte.text = testo_carte()


## La riga sotto «Carte»: quanto pesa scaricarle tutte, o a che punto è lo scaricamento.
func testo_carte() -> String:
	if illustrazioni == null:
		return "Scaricamento non disponibile"
	if _in_cache < 0:
		_in_cache = DirAccess.get_files_at(Illustrazioni.CARTELLA).size() if DirAccess.dir_exists_absolute(Illustrazioni.CARTELLA) else 0
	if scarica_tutte_attivo:
		var mancano := illustrazioni.sfondo_mancanti()
		if mancano == 0 and illustrazioni.sfondo_totale == 0:
			return "Preparo l'elenco delle carte…"
		if mancano == 0:
			return "Tutte le carte sono sul PC"
		var gb := float(mancano) * illustrazioni.peso_medio() / 1073741824.0
		return "Ne mancano %s (circa %s) · scaricate %s MB" % [Menu.migliaia(mancano), Menu.peso(gb),
			Menu.migliaia(illustrazioni.byte_scaricati / 1048576)]
	var mancano_stima := maxi(0, carte_catalogo * 2 - _in_cache)
	var gb_stima := float(mancano_stima) * illustrazioni.peso_medio() / 1073741824.0
	return "Tutte le %s carte, ritaglio e carta intera:\ncirca %s sul disco, da mezz'ora a qualche ora" % [
		Menu.migliaia(carte_catalogo), Menu.peso(gb_stima)]


static func peso(gb: float) -> String:
	return ("%.1f GB" % gb).replace(".", ",") if gb >= 1.0 else "%d MB" % int(round(gb * 1024.0))


static func migliaia(n: int) -> String:
	var t := str(n)
	var r := ""
	while t.length() > 3:
		r = "." + t.right(3) + r
		t = t.left(t.length() - 3)
	return t + r


# ---------------------------------------------------------------- l'ultima partita, salvata sul PC

## Dopo «Inizia la partita»: la scelta e quello che serve per mostrarla nel menu.
static func salva_scelta(dati: Dictionary, titolo: String, comandante: String, colori: String, illustrazione: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(FILE_IMPOSTAZIONI)
	cfg.set_value("ultima", "dati", dati)
	cfg.set_value("ultima", "titolo", titolo)
	cfg.set_value("ultima", "comandante", comandante)
	cfg.set_value("ultima", "colori", colori)
	cfg.set_value("ultima", "illustrazione", illustrazione)
	cfg.set_value("ultima", "esito", "")
	cfg.save(FILE_IMPOSTAZIONI)


## A fine partita: «vittoria al turno 12» o «sconfitta al turno 14», con la data.
static func salva_esito(vinta: bool, turno: int) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FILE_IMPOSTAZIONI) != OK or not cfg.has_section_key("ultima", "dati"):
		return
	var d := Time.get_date_dict_from_system()
	cfg.set_value("ultima", "esito", "%s al turno %d, %d/%d" % ["vittoria" if vinta else "sconfitta", turno, d.day, d.month])
	cfg.save(FILE_IMPOSTAZIONI)


static func leggi_ultima() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(FILE_IMPOSTAZIONI) != OK or not cfg.has_section("ultima"):
		return {}
	var r := {}
	for k in cfg.get_section_keys("ultima"):
		r[k] = cfg.get_value("ultima", k)
	return r


# ---------------------------------------------------------------- disegno

func _costruisci() -> void:
	for f in get_children():
		f.queue_free()
	var sfondo := ColorRect.new()
	sfondo.color = SFONDO
	sfondo.size = size
	add_child(sfondo)
	# Fase 8: il legno del tavolo di casa, come sotto la partita
	var legno := Casa.legno()
	legno.size = size
	add_child(legno)

	var titolo := _testo("FRG Enhanced", 52, TESTO, true)
	titolo.position = Vector2(56, 48)
	add_child(titolo)
	var sotto := _testo("Commander contro l'IA, con il motore di Forge.", 15, TESTO_CHIARO)
	sotto.position = Vector2(56, 118)
	add_child(sotto)
	var autore := _testo("Client di " + AUTORE, Stile.TESTO_S, ORO, true)
	autore.name = "autore"
	autore.position = Vector2(56, 142)
	add_child(autore)

	var voci := [
		["gioca", "Gioca", "Scegli mazzo e avversari", "Invio", true],
		["mazzi", "I miei mazzi", "Crea, modifica, copia un precostruito", "M", false],
		["impostazioni", "Impostazioni", "Animazioni, suoni, priorità", "I", false],
		["esci", "Esci", "Chiude il gioco e il ponte", "Esc", false],
	]
	var y := 180.0
	for v in voci:
		var b := _voce(String(v[1]), String(v[2]), String(v[3]), bool(v[4]))
		b.position = Vector2(56, y)
		b.name = "voce_" + String(v[0])
		var quale := String(v[0])
		b.pressed.connect(func() -> void: _scelta(quale))
		add_child(b)
		y += 102.0

	_costruisci_ultima()
	if _impostazioni_aperte:
		_costruisci_impostazioni()

	if _avviso != "":
		var a := _testo(_avviso, 14, Stile.AMBRA_TESTO)
		a.position = Vector2(56, 600)
		a.size = Vector2(520, 60)
		a.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(a)

	var linea := ColorRect.new()
	linea.color = BORDO
	linea.position = Vector2(56, 852)
	linea.size = Vector2(1328, 1)
	add_child(linea)
	var piede := _testo("Client © 2026 " + AUTORE + ", tutti i diritti riservati · motore Forge GPL-3.0 · illustrazioni da Scryfall · gratuito e non ufficiale, non affiliato a Wizards of the Coast né a Forge", 12, TESTO_SPENTO)
	piede.position = Vector2(56, 862)
	add_child(piede)
	var crediti := Button.new()
	crediti.name = "voce_riconoscimenti"
	crediti.text = "Riconoscimenti (R)"
	crediti.flat = true
	crediti.focus_mode = Control.FOCUS_NONE
	crediti.add_theme_font_size_override("font_size", Stile.TESTO_XS)
	for n in ["font_color", "font_hover_color", "font_pressed_color"]:
		crediti.add_theme_color_override(n, ORO)
	crediti.position = Vector2(1244, 856)
	crediti.size = Vector2(140, 28)
	crediti.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	crediti.pressed.connect(func() -> void: apri_riconoscimenti(not _riconoscimenti_aperti))
	add_child(crediti)
	# Le finestre sopra tutto, anche sopra il piede
	if _riconoscimenti_aperti:
		_costruisci_riconoscimenti()


func _scelta(quale: String) -> void:
	match quale:
		"gioca":
			gioca.emit()
		"mazzi":
			mazzi.emit()
		"impostazioni":
			apri_impostazioni(not _impostazioni_aperte)
		"esci":
			get_tree().quit()


func _voce(t: String, s: String, tasto: String, prima: bool) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size = Vector2(520, 88)
	var stile := _stile(ORO if prima else PANNELLO, ORO if prima else BORDO, 14)
	stile.set_border_width_all(1)
	var sopra := stile.duplicate()
	sopra.bg_color = ORO.lightened(0.12) if prima else Stile.RIGA_SOPRA
	b.add_theme_stylebox_override("normal", stile)
	b.add_theme_stylebox_override("hover", sopra)
	b.add_theme_stylebox_override("pressed", sopra)
	var icona := Panel.new()
	icona.add_theme_stylebox_override("panel", _stile(INCHIOSTRO if prima else PANNELLO_ICONA, Color.TRANSPARENT, 14))
	icona.position = Vector2(16, 16)
	icona.size = Vector2(56, 56)
	icona.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(icona)
	var segno := Icona.new()
	segno.tipo = t
	segno.colore = ORO if t != "Esci" else TESTO_CHIARO
	segno.size = icona.size
	segno.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icona.add_child(segno)
	var nome := _testo(t, 24, INCHIOSTRO if prima else TESTO, true)
	nome.position = Vector2(92, 14)
	b.add_child(nome)
	var desc := _testo(s, 14, Stile.TESTO_SU_ORO if prima else Stile.TESTO_GRIGIO)
	desc.position = Vector2(92, 50)
	b.add_child(desc)
	var k := _testo(tasto, 13, Stile.TESTO_SU_ORO if prima else TESTO_SPENTO)
	k.position = Vector2(450, 32)
	k.size = Vector2(50, 20)
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.add_child(k)
	return b


func _costruisci_ultima() -> void:
	var x := 624.0
	var w := 760.0
	var lab := _testo("Ultima partita", 13, TESTO_CHIARO, true)
	lab.position = Vector2(x, 48)
	add_child(lab)
	var riquadro := Panel.new()
	riquadro.add_theme_stylebox_override("panel", _stile(PANNELLO, BORDO, 18))
	riquadro.position = Vector2(x, 76)
	riquadro.size = Vector2(w, 740)
	riquadro.clip_contents = true
	add_child(riquadro)
	if not ha_ultima():
		var vuoto := _testo("Nessuna partita ancora.\nPremi «Gioca» per scegliere il mazzo e gli avversari.", 18, TESTO_CHIARO)
		vuoto.position = Vector2(40, 320)
		vuoto.size = Vector2(w - 80, 100)
		vuoto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		riquadro.add_child(vuoto)
		return
	# L'illustrazione del comandante a tutto riquadro (da Scryfall, mai scurita: il velo sta sotto il testo)
	var colori := String(_ultima.get("colori", ""))
	var fondo := ColorRect.new()
	fondo.color = PALLINI.get(colori.substr(0, 1), Stile.BORDO_RIQUADRO).darkened(0.55) if colori != "" else Stile.FONDO_SENZA_COLORI
	fondo.size = Vector2(w, 740)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	riquadro.add_child(fondo)
	var t: Texture2D = illustrazioni.trama(String(_ultima.get("illustrazione", ""))) if illustrazioni != null else null
	if t != null:
		var arte := TextureRect.new()
		arte.texture = t
		arte.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		arte.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		arte.size = Vector2(w, 560)
		arte.mouse_filter = Control.MOUSE_FILTER_IGNORE
		riquadro.add_child(arte)
	var fascia := ColorRect.new()
	fascia.color = Color(PANNELLO, 0.94)
	fascia.position = Vector2(0, 540)
	fascia.size = Vector2(w, 200)
	fascia.mouse_filter = Control.MOUSE_FILTER_IGNORE
	riquadro.add_child(fascia)
	var nome := _testo(String(_ultima.get("titolo", "")), 34, TESTO, true)
	nome.position = Vector2(32, 560)
	riquadro.add_child(nome)
	var dx := 32.0 + nome.get_minimum_size().x + 14.0
	for c in colori:
		var p := Panel.new()
		p.add_theme_stylebox_override("panel", _stile(PALLINI.get(c, Color.GRAY), Color.TRANSPARENT, 10))
		p.position = Vector2(dx, 574)
		p.size = Vector2(20, 20)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		riquadro.add_child(p)
		dx += 24.0
	var dati: Dictionary = _ultima.get("dati", {})
	var quanti := int(dati.get("avversari", 1))
	var righe: Array = []
	if String(_ultima.get("comandante", "")) != "":
		righe.append(String(_ultima.get("comandante")))
	righe.append("contro %s" % ("l'IA" if quanti == 1 else "%d IA" % quanti))
	if String(_ultima.get("esito", "")) != "":
		righe.append(String(_ultima.get("esito")))
	var info := _testo(" · ".join(righe), 15, Stile.TESTO_INFO)
	info.position = Vector2(32, 612)
	riquadro.add_child(info)
	var di_nuovo := _bottone("Gioca di nuovo", true)
	di_nuovo.name = "gioca_di_nuovo"
	di_nuovo.position = Vector2(w - 32 - di_nuovo.size.x, 660)
	di_nuovo.pressed.connect(func() -> void: gioca_di_nuovo.emit(dati))
	riquadro.add_child(di_nuovo)
	var cambia := _bottone("Cambia qualcosa", false)
	cambia.position = Vector2(di_nuovo.position.x - 12 - cambia.size.x, 660)
	cambia.pressed.connect(func() -> void: gioca.emit())
	riquadro.add_child(cambia)


func _costruisci_impostazioni() -> void:
	var velo := ColorRect.new()
	velo.color = Color(Stile.NERO, 0.5)
	velo.size = size
	velo.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			apri_impostazioni(false))
	add_child(velo)
	var p := Panel.new()
	var st := _stile(PANNELLO, ORO, 16)
	st.set_border_width_all(1)
	p.add_theme_stylebox_override("panel", st)
	p.position = Vector2(440, 185)
	p.size = Vector2(560, 510)
	add_child(p)
	var t := _testo("Impostazioni", 28, TESTO, true)
	t.position = Vector2(28, 22)
	p.add_child(t)
	var righe := [
		["animazioni", "Animazioni", "Velocità dei movimenti sul tavolo"],
		["suoni", "Suoni", "Volume dei suoni dei gesti"],
		["priorita", "Priorità", "Automatica: si passa da solo\nse non hai niente da giocare"],
		["tavolo3d", "Tavolo 3D (in prova)", "Il tavolo nuovo in prospettiva,\nancora in costruzione (Issue #114)"],
	]
	var y := 82.0
	for r in righe:
		var nome := _testo(String(r[1]), 17, TESTO, true)
		nome.position = Vector2(28, y)
		p.add_child(nome)
		var d := _testo(String(r[2]), 12, TESTO_SPENTO)
		d.position = Vector2(28, y + 26)
		p.add_child(d)
		var quale := String(r[0])
		var b := _bottone(String(valori_impostazioni.get(quale, "…")), false)
		b.position = Vector2(560 - 28 - 170, y + 2)
		b.size = Vector2(170, 40)
		b.name = "impostazione_" + quale
		b.pressed.connect(func() -> void:
			impostazione.emit(quale)
			_costruisci())
		p.add_child(b)
		y += 72.0
	# Scaricare tutte le carte (richiesta del responsabile, 16/12/2026): spento finché non lo si accende,
	# perché sono gigabyte. All'avvio si scaricano comunque le carte dei tuoi mazzi.
	var nome_carte := _testo("Carte", 17, TESTO, true)
	nome_carte.position = Vector2(28, y)
	p.add_child(nome_carte)
	_riga_carte = _testo(testo_carte(), 12, TESTO_SPENTO)
	_riga_carte.position = Vector2(28, y + 26)
	_riga_carte.name = "riga_carte"
	p.add_child(_riga_carte)
	var scarica := _bottone("Ferma" if scarica_tutte_attivo else "Scarica tutte", false)
	scarica.position = Vector2(560 - 28 - 170, y + 2)
	scarica.size = Vector2(170, 40)
	scarica.name = "impostazione_carte"
	scarica.pressed.connect(func() -> void:
		scarica_tutte_attivo = not scarica_tutte_attivo
		scarica_tutte.emit(scarica_tutte_attivo)
		_costruisci())
	p.add_child(scarica)
	var chiudi := _bottone("Chiudi", true)
	chiudi.position = Vector2(560 - 28 - chiudi.size.x, 446)
	chiudi.pressed.connect(func() -> void: apri_impostazioni(false))
	p.add_child(chiudi)


## «Riconoscimenti»: chi ha fatto il client e i crediti dovuti (LICENZE.md). Si chiude con Chiudi, Esc, R o un clic fuori.
func _costruisci_riconoscimenti() -> void:
	var velo := ColorRect.new()
	velo.color = Color(Stile.NERO, 0.5)
	velo.size = size
	velo.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			apri_riconoscimenti(false))
	add_child(velo)
	var p := Panel.new()
	p.name = "riconoscimenti"
	var st := _stile(PANNELLO, ORO, Stile.RAGGIO_TAPPETINO)
	st.set_border_width_all(1)
	p.add_theme_stylebox_override("panel", st)
	p.position = Vector2(320, 110)
	p.size = Vector2(800, 680)
	add_child(p)
	var t := _testo("Riconoscimenti", 28, TESTO, true)
	t.position = Vector2(32, 22)
	p.add_child(t)
	var y := 82.0
	for r in RICONOSCIMENTI:
		var titoletto := _testo(String(r[0]), Stile.TESTO_M, ORO if r == RICONOSCIMENTI[0] else TESTO, true)
		titoletto.position = Vector2(32, y)
		p.add_child(titoletto)
		var d := _testo(String(r[1]), Stile.TESTO_S, Stile.TESTO_GRIGIO)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.position = Vector2(32, y + 24)
		d.custom_minimum_size = Vector2(736, 0)
		p.add_child(d)
		y += 24.0 + maxf(d.get_minimum_size().y, 20.0) + 16.0
	var nota := _testo("Progetto gratuito e non ufficiale: non è affiliato a Wizards of the Coast, a Scryfall né al team di Forge. Licenze complete nella cartella gioco\\LICENZE.", Stile.TESTO_XS, TESTO_SPENTO)
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nota.position = Vector2(32, 680 - 74)
	nota.custom_minimum_size = Vector2(560, 0)
	p.add_child(nota)
	var chiudi := _bottone("Chiudi", true)
	chiudi.position = Vector2(800 - 32 - chiudi.size.x, 680 - 72)
	chiudi.pressed.connect(func() -> void: apri_riconoscimenti(false))
	p.add_child(chiudi)


## Testo di «Riconoscimenti» tutto insieme, per il controllo della CI.
func testo_riconoscimenti() -> String:
	var righe: Array = []
	for r in RICONOSCIMENTI:
		righe.append(String(r[0]) + ": " + String(r[1]))
	return "\n".join(righe)


func _bottone(t: String, oro: bool) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 17)
	var colore := INCHIOSTRO if oro else ORO
	for n in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(n, colore)
	var s := _stile(ORO if oro else Color.TRANSPARENT, ORO, 24)
	s.set_border_width_all(1)
	var sopra := s.duplicate()
	sopra.bg_color = ORO.lightened(0.12) if oro else Stile.PULSANTE_SOPRA
	b.add_theme_stylebox_override("normal", s)
	b.add_theme_stylebox_override("hover", sopra)
	b.add_theme_stylebox_override("pressed", sopra)
	var font := b.get_theme_font("font")
	var larghezza := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x if font != null else t.length() * 10.0
	b.size = Vector2(larghezza + 52.0, 48)
	return b


func _testo(t: String, taglia: int, colore: Color, grassetto: bool = false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", taglia)
	l.add_theme_color_override("font_color", colore)
	if grassetto:
		l.add_theme_font_override("font", Stile.CARATTERE_FORTE)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _stile(sfondo: Color, bordo: Color, raggio: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = sfondo
	s.border_color = bordo
	s.set_corner_radius_all(raggio)
	return s


## Le icone delle quattro scelte, disegnate a linee come nel mockup (niente immagini da fuori).
class Icona:
	extends Control
	var tipo := ""
	var colore := Color.WHITE

	func _draw() -> void:
		var c := size / 2.0
		match tipo:
			"Gioca":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -12), c + Vector2(13, 0), c + Vector2(-8, 12)]), colore)
			"I miei mazzi":
				draw_rect(Rect2(c + Vector2(-6, -13), Vector2(17, 22)), colore, false, 2.5)
				draw_polyline(PackedVector2Array([c + Vector2(-10, -9), c + Vector2(-10, 13), c + Vector2(7, 13)]), colore, 2.5)
			"Impostazioni":
				draw_arc(c, 6, 0, TAU, 24, colore, 2.5)
				for k in 8:
					var a := k * TAU / 8.0
					draw_line(c + Vector2.from_angle(a) * 9.5, c + Vector2.from_angle(a) * 14.0, colore, 3.5)
			"Esci":
				draw_polyline(PackedVector2Array([c + Vector2(-2, -13), c + Vector2(-13, -13), c + Vector2(-13, 13), c + Vector2(-2, 13)]), colore, 2.5)
				draw_line(c + Vector2(-5, 0), c + Vector2(13, 0), colore, 2.5)
				draw_polyline(PackedVector2Array([c + Vector2(7, -6), c + Vector2(13, 0), c + Vector2(7, 6)]), colore, 2.5)
