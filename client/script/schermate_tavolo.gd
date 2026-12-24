## Le schermate fuori dalla partita viste dal tavolo: apre e chiude menu, «Nuova partita», «Online», «Mazzi», editor e
## menu di pausa, e salva le impostazioni.
class_name SchermateTavolo
extends RefCounted

var tavolo: Tavolo

## Schermata «Nuova partita» (Fase 5, Issue #21 parte 1): c'è finché la partita non parte
var _nuova_partita: NuovaPartita = null
## Fase 7, menu iniziale (Issue #21 parte 2): c'è prima di «Nuova partita»; _dati_mazzi è l'ultimo elenco del ponte
var _menu: Menu = null
## Fase 7: «Mazzi» e l'editor; una sola delle due alla volta.
var _mazzi_utente: MazziUtente = null
var _editor: EditorMazzo = null
var _mazzi_in_attesa: Array = []  # risposte arrivate a mouse premuto, vedi _ricevi_mazzi
var _dati_mazzi := {}
var _menu_provato := false
var _editor_provato := false
var _foto_menu_fatte := false
## Dopo «Abbandona»: a fine partita si torna subito al menu
var _torna_al_menu := false
var _pausa: MenuPausa = null  # menu di pausa aperto con Esc durante la partita (17/12/2026)
var _pause_viste := 0  # prova: menu di pausa aperti
var _menu_visto := false
const FILE_IMPOSTAZIONI := "user://impostazioni.cfg"
var _priorita_inviata := false
const RISPOSTE_MAZZI := ["mazziUtente", "mazzo", "carte", "verifica", "mazzoSalvato", "mazzoEliminato", "mazzoImportato",
	"versioni"]


func _init(t: Tavolo) -> void:
	tavolo = t


# Regole del mockup approvato: ogni movimento racconta qualcosa che il motore ha già deciso,
# dura meno di mezzo secondo (la carta dell'IA si ferma 0,6 s, saltabile con un clic) e non blocca i comandi.

func _invia_priorita() -> void:
	if tavolo.stato.miei.is_empty() or tavolo.stato.e_finita():
		return
	_priorita_inviata = true
	tavolo._comando({"azione": "passaggioAutomatico", "attivo": Tavolo.priorita_automatica})


func _carica_priorita() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FILE_IMPOSTAZIONI) == OK:
		Tavolo.priorita_automatica = String(cfg.get_value("tavolo", "priorita", "automatica")) != "completa"


func _salva_priorita() -> void:
	var cfg := ConfigFile.new()
	cfg.load(FILE_IMPOSTAZIONI)
	cfg.set_value("tavolo", "priorita", "automatica" if Tavolo.priorita_automatica else "completa")
	cfg.save(FILE_IMPOSTAZIONI)


func _apri_menu() -> void:
	_chiudi_schermate_mazzi()
	tavolo._regia.chiudi()
	if _nuova_partita != null:
		_nuova_partita.queue_free()
		_nuova_partita = null
	if _menu != null:
		_menu.queue_free()
	_menu = Menu.new()
	_menu.illustrazioni = tavolo.illustrazioni
	_menu.ricorda = not tavolo._prova
	_menu.valori_impostazioni = _valori_impostazioni()
	_menu.gioca.connect(func() -> void: _apri_nuova_partita(_dati_mazzi))
	_menu.gioca_di_nuovo.connect(func(d: Dictionary) -> void:
		if not tavolo._connessione.invia("nuovaPartita", d):
			_menu.avvisa("Il gioco non risponde: chiudilo e riaprilo.")
		else:
			_menu.attendi("Preparo la partita…"))
	_menu.online.connect(_apri_online)
	_menu.mazzi.connect(_apri_mazzi_utente)
	_menu.scarica_tutte_attivo = _scarica_tutte_attivo()
	_menu.scarica_tutte.connect(func(attiva: bool) -> void:
		_salva_scarica_tutte(attiva)
		if attiva:
			_invia_mazzi("tutteLeCarte", {})
		else:
			tavolo.illustrazioni.ferma_sfondo())
	# All'avvio del gioco (e a ogni ritorno al menu) si preparano in sottofondo le carte dei tuoi mazzi; quelle già
	# sul PC si saltano. Con «Scarica tutte» acceso, poi tutte le altre, finché non sono tutte sul PC.
	if Illustrazioni.attive and not tavolo._prova:
		tavolo._connessione.invia("precaricaMazzi", {})
		if _scarica_tutte_attivo():
			tavolo._connessione.invia("tutteLeCarte", {})
	_menu.impostazione.connect(func(quale: String, valore: String) -> void:
		match quale:
			"animazioni":
				Movimenti.scegli(valore)
			"suoni":
				Suoni.scegli(valore)
			"priorita":
				Tavolo.priorita_automatica = valore == "si"
				_salva_priorita()
			"schermo":
				Schermo.scegli(valore == "si")
			"tavolo":
				TemaTavolo.scegli(valore)
				tavolo._piano.ridipingi_fondo()
		_menu.valori_impostazioni = _valori_impostazioni())
	tavolo.add_child(_menu)
	if tavolo._prova:
		# Il pilota passa dal menu come una persona: «Gioca» apre «Nuova partita»
		_menu_provato = _menu.has_node("voce_gioca") and not _menu.ha_ultima()
		if not _menu_provato:
			tavolo.prova._errori_menu.append("menu iniziale: manca «Gioca» o c'è un'ultima partita nella prova")
		# Paternità (LICENZE.md): il nome dell'autore nel menu e «Riconoscimenti» con i crediti dovuti
		var autore := _menu.get_node_or_null("autore") as Label
		if autore == null or not autore.text.contains(Menu.AUTORE):
			tavolo.prova._errori_menu.append("menu iniziale: manca «di %s»" % Menu.AUTORE)
		for dovuto in [Menu.AUTORE, "Forge", "GPL-3.0", "Scryfall", "Wizards of the Coast", "Kenney"]:
			if not _menu.testo_riconoscimenti().contains(dovuto):
				tavolo.prova._errori_menu.append("Riconoscimenti: manca «%s»" % dovuto)
		_menu.apri_riconoscimenti(true)
		if not _menu.has_node("riconoscimenti"):
			tavolo.prova._errori_menu.append("Riconoscimenti: la finestra non si apre")
		_menu.apri_riconoscimenti(false)
		await tavolo.prova_menu._prova_schermo_intero(_menu)
		await tavolo.prova_menu._prova_tema_tavolo(_menu)
		await tavolo.get_tree().create_timer(0.2).timeout
		if tavolo._cartella_foto != "" and not _foto_menu_fatte:
			_foto_menu_fatte = true
			await tavolo.prova._scatta("menu-iniziale.png")
			_menu.apri_impostazioni(true)
			await tavolo.prova._scatta("menu-impostazioni.png")
			_menu.apri_impostazioni(false)
			_menu.apri_riconoscimenti(true)
			await tavolo.prova._scatta("menu-riconoscimenti.png")
			_menu.apri_riconoscimenti(false)
		if tavolo._prova_editor and not _editor_provato:
			_editor_provato = true
			await tavolo.prova_menu._prova_editor_mazzi()
			_apri_menu()
			return
		if tavolo._prova_online != "":
			await tavolo.prova._clic_vero(_menu.get_node("voce_online"))
			await tavolo.prova._aspetta(func() -> bool: return tavolo._regia.aperta(), 5)
			tavolo.prova._errori_menu.append_array(await tavolo._regia.prova(tavolo._prova_da_ospite, tavolo._prova_online, tavolo._prova_mazzi, tavolo.prova._clic_vero, tavolo.prova._aspetta, tavolo.prova_menu._foto_online))
			if not tavolo.prova._errori_menu.is_empty():
				tavolo.prova_menu._prova_online_fallita()
			return
		await tavolo.prova_menu._prova_carta_gioca()


## «Scarica tutte le carte», salvato in impostazioni.cfg: resta acceso finché il giocatore non lo spegne.
func _scarica_tutte_attivo() -> bool:
	var cfg := ConfigFile.new()
	return cfg.load(Menu.FILE_IMPOSTAZIONI) == OK and bool(cfg.get_value("carte", "scarica_tutte", false))


func _salva_scarica_tutte(attiva: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load(Menu.FILE_IMPOSTAZIONI)
	cfg.set_value("carte", "scarica_tutte", attiva)
	cfg.save(Menu.FILE_IMPOSTAZIONI)


func _valori_impostazioni() -> Dictionary:
	return {
		"animazioni": Movimenti.scelta,
		"suoni": Suoni.scelta,
		"priorita": "si" if Tavolo.priorita_automatica else "no",
		"schermo": "si" if Schermo.pieno else "no",
		"tavolo": TemaTavolo.scelta,
	}


## Una regolazione è cambiata da tastiera (F11): se le Opzioni sono aperte mostrano la scelta nuova.
func _aggiorna_opzioni() -> void:
	if _menu != null:
		_menu.aggiorna_impostazioni(_valori_impostazioni())


## Il menu di pausa si apre solo con la partita sul tavolo: non nel menu, in «Nuova partita», nei mazzi o nell'editor
## (lì Esc ha già i suoi compiti) e non mentre si aspetta il ponte.
func _pausa_possibile() -> bool:
	return tavolo.stato.giocatori().size() >= 2 and _menu == null and _nuova_partita == null \
			and _mazzi_utente == null and _editor == null and not tavolo._regia.aperta()


func _apri_pausa() -> void:
	if _pausa != null:
		return
	tavolo.zoom._togli_dettaglio()
	_pausa = MenuPausa.new()
	# «Menu principale» c'è quando giochi tu; nello spettatore IA contro IA solo a partita finita
	_pausa.costruisci(not tavolo.stato.e_finita(), not tavolo.stato.miei.is_empty() or tavolo.stato.e_finita(), _regolazioni(),
			"" if not tavolo._regia.in_partita() else "ospite" if tavolo._regia.ospito() else "amico")
	_pausa.torna.connect(_chiudi_pausa)
	_pausa.menu_principale.connect(_pausa_menu_principale)
	_pausa.esci.connect(_pausa_esci)
	tavolo.add_child(_pausa)
	_pause_viste += 1


## Le regolazioni della partita nel menu di pausa: la scritta di ogni pulsante e l'azione, che passa alla scelta
## successiva e dice la scritta nuova.
func _regolazioni() -> Array:
	return [
		[_scritta_animazioni(), func() -> String:
			Movimenti.prossima()
			return _scritta_animazioni()],
		[_scritta_suoni(), func() -> String:
			Suoni.prossima()
			return _scritta_suoni()],
		[_scritta_priorita(), func() -> String:
			Tavolo.priorita_automatica = not Tavolo.priorita_automatica
			_salva_priorita()
			_invia_priorita()
			return _scritta_priorita()],
		[_scritta_tema(), func() -> String:
			TemaTavolo.prossimo()
			tavolo._piano.ridipingi_fondo()
			return _scritta_tema()],
	]


static func _scritta_tema() -> String:
	return "Tavolo: " + String(TemaTavolo.NOMI[TemaTavolo.scelta])


static func _scritta_animazioni() -> String:
	return "Animazioni: " + String(Movimenti.NOMI[Movimenti.scelta])


static func _scritta_suoni() -> String:
	return "Suoni: " + String(Suoni.NOMI[Suoni.scelta])


static func _scritta_priorita() -> String:
	return "Priorità: " + ("Automatica" if Tavolo.priorita_automatica else "Completa")


func _chiudi_pausa() -> void:
	if _pausa != null:
		_pausa.queue_free()
	_pausa = null


## «Menu principale»: a partita in corso è una resa. Il ponte fa arrendere il
## giocatore, Forge chiude la partita e il registro, e all'arrivo della «fine» il client ricarica la scena (menu).
## Se la fine non arriva (ponte scollegato o bloccato),
## dopo 5 secondi si torna al menu lo stesso: la connessione si chiude e il ponte fa arrendere il giocatore.
func _pausa_menu_principale() -> void:
	_chiudi_pausa()
	if tavolo.stato.e_finita() or tavolo.stato.miei.is_empty():
		tavolo.get_tree().reload_current_scene()
		return
	_torna_al_menu = true
	if not tavolo._connessione.invia("comando", {"azione": "abbandona"}):
		tavolo.get_tree().reload_current_scene()
		return
	# Un Timer figlio del tavolo: se la fine arriva prima, sparisce con la scena e non scatta più
	var riserva := Timer.new()
	riserva.one_shot = true
	riserva.wait_time = 5.0
	riserva.timeout.connect(func() -> void: tavolo.get_tree().reload_current_scene())
	tavolo.add_child(riserva)
	riserva.start()


## «Esci dal gioco»: chiude il gioco. Il ponte vede il client scollegarsi e fa arrendere il giocatore, chiudendo
## partita e registro; nel pacchetto (GIOCA.exe) AvvioPonte aspetta il registro e poi ferma il ponte.
## In una partita con gli amici lo si dice prima di andare: agli altri risulta che hai abbandonato, non che sei caduto.
func _pausa_esci() -> void:
	_chiudi_pausa()
	tavolo._saluta()
	tavolo.get_tree().quit()


## Il tavolo dell'amico non c'è più: la partita non può continuare.
func _partita_persa(testo: String) -> void:
	if tavolo.stato.e_finita():
		return
	_chiudi_pausa()
	if _torna_al_menu:
		tavolo.get_tree().reload_current_scene()
		return
	if tavolo._prova:
		tavolo.prova._errori_menu.append(testo)
		tavolo.prova_menu._prova_online_fallita()
		return
	var f := Pezzi.finestra("Partita interrotta", Vector2(560, 214))
	var p := Pezzi.pannello(f)
	var t := Pezzi.paragrafo(testo, Stile.TESTO_L, Stile.TAVOLO_TESTO, Vector2(32, Pezzi.CONTENUTO - 6.0), 496.0)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(t)
	var b := Pezzi.principale("Torna al menu", Vector2(180, 136), Vector2(200, 50), Stile.TAVOLO_SIGLA)
	b.pressed.connect(func() -> void: tavolo.get_tree().reload_current_scene())
	p.add_child(b)
	tavolo.add_child(f)


## Dopo «Inizia la partita»: la scelta, con titolo e illustrazione per il menu.
func _ricorda_scelta(d: Dictionary) -> void:
	if tavolo._prova:
		return
	var nome := String(d.get("tu", ""))
	var voce := {}
	var elenco: Array = _dati_mazzi.get("utente", []) if String(d.get("origineTu", "")) == "utente" else _dati_mazzi.get("commander", [])
	for v in elenco:
		if String(v.get("nome", "")) == nome:
			voce = v
	if String(d.get("formato", "")) == "semplici":
		Menu.salva_scelta(d, String(_dati_mazzi.get("semplici", {}).get("tu", "Mazzi semplici")), "")
	else:
		var titolo := String(voce.get("titolo", nome))
		Menu.salva_scelta(d, titolo, String(voce.get("comandante", {}).get("Scryfall", "")))


func _chiudi_schermate_mazzi() -> void:
	if _mazzi_utente != null:
		_mazzi_utente.queue_free()
		_mazzi_utente = null
	if _editor != null:
		_editor.queue_free()
		_editor = null


## Le risposte del ponte all'editor vanno alla schermata aperta; l'elenco aggiorna anche «Nuova partita».
## Con il mouse premuto aspettano il rilascio: ridisegnare la schermata a metà clic toglie il pulsante da sotto il
## mouse e il clic va perso (succedeva con «+» e «−» dell'editor, soprattutto sui PC lenti).
func _ricevi_mazzi(m: Dictionary) -> void:
	if tavolo._mouse_premuto:
		_mazzi_in_attesa.append(m)
		return
	if String(m.get("tipo", "")) == "mazziUtente":
		_dati_mazzi["utente"] = m.get("dati", {}).get("mazzi", [])
	if _editor != null:
		_editor.ricevi(m)
	elif _mazzi_utente != null:
		_mazzi_utente.ricevi(m)


func _invia_mazzi(tipo: String, dati: Dictionary) -> void:
	if not tavolo._connessione.invia(tipo, dati):
		var avviso := {"tipo": "messaggio", "dati": {"testo": "Ponte non collegato: riavvia con GIOCA.bat", "errore": true}}
		_ricevi_mazzi(avviso)


func _apri_online() -> void:
	if _menu != null:
		_menu.queue_free()
		_menu = null
	_menu_visto = true
	tavolo._regia.apri(_dati_mazzi)


func _apri_mazzi_utente(scelto := "") -> void:
	_chiudi_schermate_mazzi()
	if _menu != null:
		_menu.queue_free()
		_menu = null
	_mazzi_utente = MazziUtente.new()
	_mazzi_utente.illustrazioni = tavolo.illustrazioni
	_mazzi_utente.precostruiti = _dati_mazzi.get("commander", [])
	_mazzi_utente.richiesta.connect(_invia_mazzi)
	_mazzi_utente.indietro.connect(_apri_menu)
	_mazzi_utente.modifica.connect(_apri_editor)
	_mazzi_utente.gioca.connect(func(nome: String) -> void:
		_apri_nuova_partita(_dati_mazzi)
		_nuova_partita.scegli_formato("commander")
		_nuova_partita.scegli_per("tu")
		_nuova_partita.scegli_mazzo(NuovaPartita.UTENTE + nome))
	_mazzi_utente.preferito = scelto
	tavolo.add_child(_mazzi_utente)


func _apri_editor(nome: String, origine: String) -> void:
	_chiudi_schermate_mazzi()
	_editor = EditorMazzo.new()
	_editor.illustrazioni = tavolo.illustrazioni
	_editor.richiesta.connect(_invia_mazzi)
	_editor.indietro.connect(func(salvato: String) -> void: _apri_mazzi_utente(salvato))
	tavolo.add_child(_editor)
	_editor.apri(nome, origine)


func _apri_nuova_partita(dati: Dictionary) -> void:
	_chiudi_schermate_mazzi()
	if _nuova_partita != null:
		_nuova_partita.queue_free()
	_menu_visto = true
	# Il menu se ne va: la carta «Gioca» appena tappata sta sopra a tutto e resterebbe disegnata su questa schermata
	if _menu != null:
		_menu.queue_free()
		_menu = null
	_nuova_partita = NuovaPartita.new()
	_nuova_partita.illustrazioni = tavolo.illustrazioni
	_nuova_partita.ricorda = not tavolo._prova
	_nuova_partita.scelta.connect(func(d: Dictionary) -> void:
		if not tavolo._connessione.invia("nuovaPartita", d):
			_nuova_partita.avvisa("Il gioco non risponde: chiudilo e riaprilo.")
		else:
			_ricorda_scelta(d))
	_nuova_partita.indietro.connect(_apri_menu)
	tavolo.add_child(_nuova_partita)
	_nuova_partita.carica(dati)
	if tavolo._prova:
		tavolo.prova_menu._prova_nuova_partita()
