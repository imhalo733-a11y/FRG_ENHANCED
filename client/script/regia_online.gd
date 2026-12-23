## La regia dell'online nel client (Fase 9, Issue #138): apre e chiude le schermate «Online», «Ospita» ed «Entra», tiene il
## collegamento con il tavolo di un amico e avvisa il tavolo (tavolo.gd) quando la partita comincia o cade.
##
## Chi ospita parla solo con il ponte di casa, come sempre: è il ponte che fa entrare gli amici. Un amico ha due
## collegamenti: il ponte di casa, che gli apre i mazzi, e il tavolo di chi ospita. A partita cominciata il gioco segue il
## secondo; il primo resta aperto, perché senza client il ponte di casa si chiuderebbe.
class_name RegiaOnline
extends Node

## «‹ Menu» nella schermata «Online».
signal al_menu
## Per un amico la partita è cominciata: da qui il gioco parla con questo collegamento.
signal comincia(tavolo: Connessione)
## Un messaggio della partita dal tavolo dell'amico.
signal messaggio(m: Dictionary)
## A metà partita il collegamento è caduto, o chi ospita se n'è andato: perché.
signal perso(testo: String)

const FILE_IMPOSTAZIONI := "user://impostazioni.cfg"
const LEGGI_MAZZO := ["mazzo", "messaggio"]

## Il collegamento con il ponte di casa.
var casa: Connessione
var illustrazioni: Illustrazioni
var ricorda := true
## Dove si disegnano le schermate.
var schermo: Node

var _mazzi := {}
var _online: Online
var _sala: SalaOnline
var _amico: ConnessioneOnline
var _nome_ospite := ""
var _in_partita := false
var _aspetto_mazzo := false
var _mandato_mazzo := false


## Vero con una di queste schermate aperta.
func aperta() -> bool:
	return _online != null or _sala != null


## Vero in una partita con altre persone, da una parte o dall'altra.
func in_partita() -> bool:
	return _in_partita


## Vero per chi ospita, dal tavolo aperto in poi: chiudere il gioco vuol dire mandare via gli amici.
func ospito() -> bool:
	return _amico == null and (_in_partita or (_sala != null and _sala.ospite))


## «dati»: quelli di «mazzi», con la versione del gioco.
func apri(dati: Dictionary, avviso := "") -> void:
	chiudi()
	_mazzi = dati
	_online = Online.new()
	_online.ricorda = ricorda
	_online.indietro.connect(func() -> void: al_menu.emit())
	_online.ospita.connect(_ospita)
	_online.entra.connect(_entra)
	_online.annulla.connect(_stacca)
	schermo.add_child(_online)
	_online.avvisa(avviso)


## Toglie le schermate; un tavolo aperto si chiude, da un tavolo altrui ci si alza.
func chiudi() -> void:
	if _online != null:
		_online.queue_free()
		_online = null
	if _sala != null:
		if _sala.ospite and not _in_partita and casa.collegato():
			casa.invia("tavoloChiudi", {})
		_sala.queue_free()
		_sala = null
	if not _in_partita:
		_stacca()


## La partita è sul tavolo: via la schermata, il collegamento resta.
func partita_aperta() -> void:
	if _sala != null:
		_sala.queue_free()
		_sala = null


## A partita finita non serve più niente dal tavolo dell'amico.
func partita_finita() -> void:
	if _amico != null:
		_amico.chiudi()


## Un messaggio del ponte di casa: vero se riguarda l'online, e il resto del gioco non deve vederlo.
func dal_ponte_di_casa(m: Dictionary) -> bool:
	var tipo := String(m.get("tipo", ""))
	if _amico != null and _in_partita:
		return true  # giochi a un altro tavolo
	if tipo == "tavolo":
		_tavolo(m.get("dati", {}))
		return true
	if _aspetto_mazzo and tipo in LEGGI_MAZZO:
		_aspetto_mazzo = false
		if tipo == "mazzo":
			_amico.invia("pronto", {"mazzo": RegiaOnline.compatto(m.get("dati", {}))})
		else:
			_sala.avvisa(String(m.get("dati", {}).get("testo", "")))
		return true
	return false


# ---------------------------------------------------------------- ospitare

func _ospita(nome: String) -> void:
	_online.queue_free()
	_online = null
	_apri_sala(true)
	var avversari := 3
	var cfg := ConfigFile.new()
	if ricorda and cfg.load(FILE_IMPOSTAZIONI) == OK:
		avversari = clampi(int(cfg.get_value("online", "avversari", 3)), 1, 3)
	if not casa.invia("ospita", {"nome": nome, "avversari": avversari}):
		_sala.avvisa("Il gioco non risponde: chiudilo e riaprilo.")


func _richiesta(tipo: String, dati: Dictionary) -> void:
	if tipo == "tavoloAvversari" and ricorda:
		var cfg := ConfigFile.new()
		cfg.load(FILE_IMPOSTAZIONI)
		cfg.set_value("online", "avversari", dati["n"])
		cfg.save(FILE_IMPOSTAZIONI)
	casa.invia(tipo, dati)


func _apri_sala(ospite: bool) -> void:
	_mandato_mazzo = false
	_sala = SalaOnline.new()
	_sala.ospite = ospite
	_sala.illustrazioni = illustrazioni
	_sala.ricorda = ricorda
	_sala.richiesta.connect(_richiesta)
	_sala.pronto.connect(_pronto)
	_sala.indietro.connect(func() -> void: apri(_mazzi))
	schermo.add_child(_sala)
	_sala.carica(_mazzi)


## Com'è il tavolo adesso, per chi ospita e per un amico.
func _tavolo(dati: Dictionary) -> void:
	if _in_partita:
		return
	if _sala == null:
		if _amico == null:
			return  # un messaggio partito prima che il tavolo si chiudesse
		_online.queue_free()
		_online = null
		_apri_sala(false)
	_sala.aggiorna(dati)
	if _sala.ospite and not _mandato_mazzo:
		_mandato_mazzo = true
		_sala.manda_mazzo()
	if not dati.get("posti", []).is_empty():
		_nome_ospite = String(dati["posti"][0].get("nome", ""))
	if bool(dati.get("iniziata", false)):
		_in_partita = true
		if _amico != null:
			comincia.emit(_amico)


# ---------------------------------------------------------------- entrare

func _entra(invito: Invito, nome: String) -> void:
	_stacca()
	_amico = ConnessioneOnline.new()
	_amico.invito = invito
	_amico.ingresso = {"nome": nome, "versione": String(_mazzi.get("versione", ""))}
	_amico.messaggio.connect(_dall_amico)
	_amico.chiusa.connect(_chiusa)
	add_child(_amico)


func _dall_amico(m: Dictionary) -> void:
	if String(m.get("tipo", "")) == "tavolo":
		_tavolo(m.get("dati", {}))
		messaggio.emit(m)  # azzera la numerazione dei messaggi della partita
	elif _in_partita:
		messaggio.emit(m)
	elif String(m.get("tipo", "")) == "messaggio" and _sala != null:
		_sala.avvisa(String(m.get("dati", {}).get("testo", "")))


## «Ci sono»: il mazzo sta sul PC dell'amico, quindi lo apre il suo ponte e poi va al tavolo tutto intero.
func _pronto(mazzo: String) -> void:
	if mazzo == "":
		_aspetto_mazzo = false
		_amico.invia("nonPronto", {})
		return
	var mio := mazzo.begins_with(NuovaPartita.UTENTE)
	_aspetto_mazzo = casa.invia("apriMazzo", {"nome": mazzo.trim_prefix(NuovaPartita.UTENTE), "origine": "utente" if mio else "precostruito"})
	if not _aspetto_mazzo:
		_sala.avvisa("Il gioco non risponde: chiudilo e riaprilo.")


## Di un mazzo aperto restano solo i nomi e le stampe: quello che serve al ponte di chi ospita per rifarlo.
static func compatto(mazzo: Dictionary) -> Dictionary:
	var stampa := func(c: Dictionary, dove: Dictionary) -> Dictionary:
		return {"nome": c.get("Name", ""), "set": dove.get("set", ""), "numero": dove.get("numero", "")}
	var comandanti := []
	for c in mazzo.get("comandanti", []):
		comandanti.append(stampa.call(c, c))
	var carte := []
	for r in mazzo.get("carte", []):
		var c: Dictionary = stampa.call(r.get("carta", {}), r)
		c["quantita"] = int(r.get("quantita", 1))
		carte.append(c)
	return {"comandanti": comandanti, "carte": carte}


func _stacca() -> void:
	_aspetto_mazzo = false
	if _amico == null:
		return
	_amico.chiudi()
	# Ancora un attimo in vita: la chiusura parte con il prossimo giro
	var via := _amico
	_amico = null
	via.messaggio.disconnect(_dall_amico)
	via.chiusa.disconnect(_chiusa)
	get_tree().create_timer(1.0).timeout.connect(via.queue_free)


func _chiusa(codice: int) -> void:
	var perche := "Il tavolo di %s non risponde più." % _nome_ospite
	match codice:
		ConnessioneOnline.TOLTO:
			perche = "%s ti ha tolto dal tavolo." % _nome_ospite
		ConnessioneOnline.TAVOLO_CHIUSO:
			perche = "%s ha chiuso il tavolo." % _nome_ospite
	if _in_partita:
		perso.emit(perche)
		return
	_stacca()
	if _sala != null:
		apri(_mazzi, perche)
	elif _online != null:
		_online.non_entrato({ConnessioneOnline.PIENO: "Il tavolo è pieno.",
				ConnessioneOnline.VERSIONE_DIVERSA: "Avete due versioni diverse del gioco."}.get(codice, Online.NON_RISPONDE))


# ---------------------------------------------------------------- pilota della prova

## Prova con due giochi veri (strumenti/prova-partite.sh online): chi ospita scrive l'invito in «file», l'amico lo legge.
## Tutto passa dai clic, come per una persona. «clic» e «aspetta» sono quelli del tavolo; torna gli errori.
func prova(ospite: bool, file: String, mazzo: String, clic: Callable, aspetta: Callable, foto: Callable) -> Array:
	if ospite:
		return await _prova_ospita(file, mazzo, clic, aspetta, foto)
	return await _prova_entra(file, mazzo, clic, aspetta, foto)


func _prova_ospita(file: String, mazzo: String, clic: Callable, aspetta: Callable, foto: Callable) -> Array:
	_online.scrivi_nome("Dani")
	await foto.call("online.png")
	await clic.call(_online.get_node("voce_ospita"))
	if not await aspetta.call(func() -> bool: return _sala != null and _sala.invito() != "", 20):
		return ["ospita: l'invito non arriva"]
	await foto.call("ospita.png")
	await clic.call(_sala.get_node("avversari/scelta_2"))
	if not await aspetta.call(func() -> bool: return _sala.avversari() == 2, 5):
		return ["ospita: il clic su 2 avversari non cambia i posti"]
	await clic.call(_sala.pulsante("posto_2/scelte/scelta_ia"))
	if not await aspetta.call(func() -> bool: return _sala.pulsante("posto_2/cambia") != null, 5):
		return ["ospita: il clic su «IA» non dà il posto all'IA"]
	await clic.call(_sala.pulsante("posto_2/cambia"))
	if _sala.scelgo_per() != "IA 2" or _sala.pulsante("posto_2/a_caso") == null:
		return ["ospita: «Cambia» dell'IA non sceglie il suo mazzo"]
	_sala.scegli_mazzo("Draconic Domination [C17] [2017]")
	if not await aspetta.call(func() -> bool: return _sala._di(2).get("mazzo") is Dictionary, 5):
		return ["ospita: il mazzo scelto per l'IA non arriva al tavolo"]
	await foto.call("ospita-ia.png")
	await clic.call(_sala.get_node("avversari/scelta_1"))
	if not await aspetta.call(func() -> bool: return _sala.avversari() == 1, 5):
		return ["ospita: il clic su 1 avversario non cambia i posti"]
	# È rimasta l'IA (se ne vanno prima i posti liberi): il posto torna all'amico, e con lui l'invito
	await clic.call(_sala.pulsante("posto_1/scelte/scelta_amico"))
	if not await aspetta.call(func() -> bool: return _sala.pulsante("invito/copia") != null, 5):
		return ["ospita: il clic su «Amico» non libera il posto"]
	for l in _sala.find_children("*", "Label", true, false):
		if (l as Label).text == "Mazzo dell'IA":
			return ["ospita: il posto è di un amico ma l'elenco sceglie ancora il mazzo dell'IA"]
	_sala.scegli_mazzo(mazzo)
	await clic.call(_sala.pulsante("invito/copia"))
	if _sala.puo_iniziare():
		return ["ospita: si può iniziare senza l'amico"]
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_string(_sala.invito())
	f.close()
	if not await aspetta.call(func() -> bool: return _sala.pulsante("posto_1/togli") != null, 120):
		return ["ospita: l'amico non arriva"]
	await foto.call("ospita-amico.png")
	if not await aspetta.call(func() -> bool: return _sala.puo_iniziare(), 60):
		return ["ospita: l'amico non è mai pronto"]
	# L'amico preme «Cambia» e poi di nuovo «Ci sono»
	await aspetta.call(func() -> bool: return not _sala.puo_iniziare(), 10)
	if not await aspetta.call(func() -> bool: return _sala.puo_iniziare(), 30):
		return ["ospita: dopo «Cambia» l'amico non è più pronto"]
	await foto.call("ospita-pronti.png")
	await clic.call(_sala.pulsante("inizia"))
	return []


func _prova_entra(file: String, mazzo: String, clic: Callable, aspetta: Callable, foto: Callable) -> Array:
	var errori: Array = []
	if not await aspetta.call(func() -> bool: return FileAccess.file_exists(file) and FileAccess.get_file_as_string(file) != "", 200):
		return ["entra: l'invito non c'è"]
	var codice := FileAccess.get_file_as_string(file)
	_online.scrivi_nome("Marco")
	await clic.call(_online.get_node("voce_entra"))
	if not await aspetta.call(func() -> bool: return _online.has_node("entra"), 5):
		return ["entra: il clic su «Entra» non apre la finestra"]
	await foto.call("entra.png")
	_online.incolla(codice.left(12))
	_online.prova_a_entrare()
	if _online.errore() != Online.NON_VALIDO:
		errori.append("entra: un invito a metà dà «%s»" % _online.errore())
	# La chiave di un altro tavolo: il ponte chiude e qui si vede l'errore
	var sbagliato := Invito.leggi(codice)
	sbagliato.chiave[0] ^= 1
	_entra(sbagliato, "Marco")
	if not await aspetta.call(func() -> bool: return _online.errore() == Online.NON_RISPONDE, 15):
		errori.append("entra: con la chiave sbagliata si legge «%s»" % _online.errore())
	await foto.call("entra-errore.png")
	_online.incolla(" " + codice.to_lower() + "\n")
	await clic.call(_online.get_node("entra/pannello/vai"))
	if not await aspetta.call(func() -> bool: return _sala != null, 20):
		return errori + ["entra: con l'invito giusto si legge «%s»" % _online.errore()]
	_sala.scegli_mazzo(mazzo)
	await foto.call("tavolo-amico.png")
	for scritta in ["inizia", "posto_tu/cambia", "inizia"]:
		var pronto_prima := _sala._pronto_io()
		await clic.call(_sala.pulsante(scritta))
		if not await aspetta.call(func() -> bool: return _in_partita or _sala._pronto_io() != pronto_prima, 20):
			return errori + ["entra: il clic su «%s» non cambia niente" % scritta]
		if scritta == "inizia" and _sala != null:
			await foto.call("tavolo-amico-pronto.png")
		await aspetta.call(func() -> bool: return false, 0.5)
	return errori
