## Schermata «Online» (Fase 9, Issue #138; mockup docs/mockup/online.dc.html ed entra.dc.html, approvati dal
## responsabile il 23/12/2026): il tuo nome, e due carte: «Ospita» apre un tavolo, «Entra» chiede l'invito di un amico.
class_name Online
extends Control

signal indietro
signal ospita(nome: String)
## Un invito scritto bene: il collegamento lo apre il tavolo.
signal entra(invito: Invito, nome: String)
## «Annulla» mentre ci si sta collegando.
signal annulla

const FILE_IMPOSTAZIONI := "user://impostazioni.cfg"
const NOME_MASSIMO := 16  ## lo stesso di TavoloOnline.java
const MISURA := Vector2(300, 396)
const SCALA := 1.875
const NON_RISPONDE := "Il tavolo non risponde. Fatti mandare un invito nuovo."
const NON_VALIDO := "Questo non è un invito. Copialo di nuovo, tutto."

## Nella prova della CI il nome non si legge né si salva sul PC.
var ricorda := true

var _nome: LineEdit
var _carte := {}
var _in_corso := false
var _finestra: Control
var _campo: LineEdit
var _errore: Label
var _vai: Button
var _no: Button
var _collegando := false
var _avviso: Label


func _ready() -> void:
	position = Vector2.ZERO
	size = Pezzi.SCHERMO
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(Pezzi.sfondo())
	Pezzi.testata(self, "‹ Menu", "Online", func() -> void: indietro.emit())
	_nome = Pezzi.campo("Giocatore", Rect2(1182, 28, 230, 44))
	_nome.name = "nome"
	_nome.max_length = NOME_MASSIMO
	_nome.clear_button_enabled = false
	_nome.text = Online.nome_salvato() if ricorda else ""
	add_child(_nome)
	var scritta := Pezzi.testo("Il tuo nome", Stile.MENU_RIGA, Stile.TAVOLO_TESTO)
	add_child(scritta)
	scritta.position = Vector2(1168.0 - scritta.get_minimum_size().x, 41)
	var x := 384.0
	for v in [["ospita", "Ospita", Stile.MENU_GIOCA], ["entra", "Entra", Stile.MENU_ONLINE]]:
		var chiave := String(v[0])
		var c := Menu.Carta.new()
		c.name = "voce_" + chiave
		c.costruisci(chiave, String(v[1]), v[2], MISURA, SCALA)
		c.position = Vector2(x, 226)
		c.pressed.connect(func() -> void: _tocca(chiave))
		add_child(c)
		_carte[chiave] = c
		x += MISURA.x + 72.0
	_avviso = Pezzi.testo("", Stile.TESTO_L, Stile.MENU_AVVISO)
	_avviso.name = "avviso"
	_avviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_avviso.position = Vector2(320, 680)
	_avviso.size = Vector2(800, 30)
	add_child(_avviso)


func nome() -> String:
	return _nome.text.strip_edges()


func scrivi_nome(n: String) -> void:
	_nome.text = n


## Perché si è tornati qui: «Dani ha chiuso il tavolo.», per esempio.
func avvisa(testo: String) -> void:
	_avviso.text = testo


func _unhandled_key_input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k == null or not k.pressed or k.echo or k.keycode != KEY_ESCAPE:
		return
	get_viewport().set_input_as_handled()
	if _finestra != null:
		chiudi_finestra()
	else:
		indietro.emit()


func _tocca(chiave: String) -> void:
	if _in_corso or _finestra != null:
		return
	_in_corso = true
	_avviso.text = ""
	_salva_nome()
	var c: Menu.Carta = _carte[chiave]
	var attesa := c.tappa()
	if attesa > 0.0:
		await get_tree().create_timer(attesa).timeout
	_in_corso = false
	if chiave == "ospita":
		ospita.emit(nome())
	else:
		c.raddrizza()
		apri_finestra()


# ---------------------------------------------------------------- finestra «Entra»

func apri_finestra() -> void:
	_finestra = Pezzi.finestra("Entra", Vector2(640, 310))
	_finestra.name = "entra"
	add_child(_finestra)
	for chiave in _carte:
		(_carte[chiave] as Menu.Carta).ferma(true)
	var p := Pezzi.pannello(_finestra)
	(p.get_node("titolo") as Label).position.y = 28
	var scritta := Pezzi.testo("Incolla l'invito", Stile.MENU_VOCE, Stile.TAVOLO_TESTO, Stile.CARATTERE_FORTE)
	scritta.position = Vector2(40, 94)
	p.add_child(scritta)
	_campo = Pezzi.campo("", Rect2(40, 130, 560, 54))
	_campo.name = "invito"
	_campo.clear_button_enabled = false
	_campo.select_all_on_focus = true  # un invito sbagliato si cambia incollandoci sopra quello nuovo
	_campo.add_theme_font_size_override("font_size", Stile.TAVOLO_SIGLA)
	_campo.text_changed.connect(func(_t: String) -> void: _mostra_errore(""))
	_campo.text_submitted.connect(func(_t: String) -> void: prova_a_entrare())
	p.add_child(_campo)
	_errore = Pezzi.testo("", Stile.TESTO_L, Stile.MENU_AVVISO)
	_errore.name = "errore"
	_errore.position = Vector2(40, 196)
	p.add_child(_errore)
	_no = Pezzi.pulsante("Annulla", Vector2(156, 222), Vector2(88, 44))
	_no.name = "annulla"
	_no.pressed.connect(chiudi_finestra)
	p.add_child(_no)
	_rifai_pulsante("Entra")
	_campo.grab_focus()


func chiudi_finestra() -> void:
	if _finestra == null:
		return
	Pezzi.togli(_finestra)
	_finestra = null
	for chiave in _carte:
		(_carte[chiave] as Menu.Carta).ferma(false)
	if _collegando:
		_collegando = false
		annulla.emit()


func incolla(testo: String) -> void:
	_campo.text = testo
	_mostra_errore("")


func errore() -> String:
	return _errore.text if _finestra != null else ""


func prova_a_entrare() -> void:
	if _collegando or _campo.text.strip_edges() == "":
		return
	var i := Invito.leggi(_campo.text)
	if i == null:
		_mostra_errore(NON_VALIDO)
		return
	_mostra_errore("")
	_collegando = true
	_rifai_pulsante("Entro…", true)
	entra.emit(i, nome())


## Il collegamento non è andato: la finestra resta aperta con il perché.
func non_entrato(perche: String) -> void:
	if _finestra == null:
		return
	_collegando = false
	_mostra_errore(perche)
	_rifai_pulsante("Riprova")


## Con l'errore la finestra si allunga di una riga, sopra e sotto (docs/mockup/entra-errore.dc.html).
func _mostra_errore(testo: String) -> void:
	_errore.text = testo
	var p := Pezzi.pannello(_finestra)
	p.size.y = 346.0 if testo != "" else 310.0
	p.position.y = roundf((Pezzi.SCHERMO.y - p.size.y) / 2.0)
	_no.position.y = p.size.y - 88.0
	_vai.position.y = p.size.y - 94.0
	for n in ["normal", "focus"]:
		var st := _campo.get_theme_stylebox(n) as StyleBoxFlat
		st.border_color = Stile.MENU_AVVISO if testo != "" else (Stile.OTTONE_SPENTO if n == "normal" else Stile.OTTONE_CHIARO)


func _rifai_pulsante(scritta: String, spento := false) -> void:
	Pezzi.togli(_vai)
	_vai = Pezzi.principale(scritta, Vector2(264, Pezzi.pannello(_finestra).size.y - 94.0), Vector2(220, 56), Stile.TAVOLO_SIGLA, spento)
	_vai.name = "vai"
	_vai.pressed.connect(prova_a_entrare)
	Pezzi.pannello(_finestra).add_child(_vai)


# ---------------------------------------------------------------- il nome, ricordato sul PC

static func nome_salvato() -> String:
	var cfg := ConfigFile.new()
	return String(cfg.get_value("online", "nome", "")) if cfg.load(FILE_IMPOSTAZIONI) == OK else ""


func _salva_nome() -> void:
	if not ricorda:
		return
	var cfg := ConfigFile.new()
	cfg.load(FILE_IMPOSTAZIONI)
	cfg.set_value("online", "nome", nome())
	cfg.save(FILE_IMPOSTAZIONI)
