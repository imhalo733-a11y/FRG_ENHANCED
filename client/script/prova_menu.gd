## La prova automatica delle schermate fuori dalla partita (solo con --prova): menu, «Nuova partita», «Online»,
## «Mazzi» ed editor, usati con clic veri come farebbe una persona.
class_name ProvaMenu
extends RefCounted

var tavolo: Tavolo

var _mazzo_prova := ""


func _init(t: Tavolo) -> void:
	tavolo = t


## Il pilota preme la carta «Gioca» con il mouse vero: sotto il puntatore la carta si inclina di 15 gradi e la zona
## che sente il mouse resta ferma; al clic si tappa e si apre «Nuova partita».
func _prova_carta_gioca() -> void:
	var carta := tavolo.schermate._menu.get_node("voce_gioca") as Menu.Carta
	var zona := carta.get_global_rect()
	await tavolo.prova._premi_vero(carta, true)
	await tavolo.get_tree().create_timer(0.3).timeout
	if absf(carta.gradi() - Menu.Carta.MEZZO_TAP) > 0.5 or carta.get_global_rect() != zona:
		tavolo.prova._errori_menu.append("menu iniziale: «Gioca» sotto il mouse sta a %.1f gradi, zona %s invece di %s" % [
			carta.gradi(), carta.get_global_rect(), zona])
	await tavolo.prova._premi_vero(carta, false)
	for _i in 20:
		if tavolo.schermate._nuova_partita != null:
			if tavolo.schermate._menu != null:
				tavolo.prova._errori_menu.append("menu iniziale: resta aperto sotto «Nuova partita»")
			return
		await tavolo.get_tree().create_timer(0.05).timeout
	tavolo.prova._errori_menu.append("menu iniziale: il clic su «Gioca» non apre «Nuova partita»")
	tavolo.schermate._menu.gioca.emit()


## Nella prova con due giochi, senza tavolo non c'è partita: gli errori si dicono subito, senza aspettare il tempo massimo.
func _prova_online_fallita() -> void:
	print("PROVA CLIENT FALLITA: online")
	for e in tavolo.prova._errori_menu:
		print("  - " + str(e))
	tavolo.get_tree().quit(1)


func _foto_online(nome: String) -> void:
	if tavolo._cartella_foto != "":
		await tavolo.get_tree().create_timer(0.3).timeout
		await tavolo.prova._scatta(nome)


## Prova dell'editor (Fase 7, --prova-editor): «Mazzi» → copia del primo mazzo di --prova-mazzi →
## ricerca, togli e annulla, scelta del comandante → salva con un nome → torna all'elenco. Poi si gioca con quel mazzo.
func _prova_editor_mazzi() -> void:
	var nome := "Prova FRG"
	var precostruito := tavolo._prova_mazzi.split(";")[0]
	tavolo.schermate._apri_mazzi_utente()
	var mu := tavolo.schermate._mazzi_utente
	if not await tavolo.prova._aspetta(func() -> bool: return is_instance_valid(mu) and mu.caricati(), 20):
		tavolo.prova._errori_menu.append("Mazzi: l'elenco non è arrivato")
		return
	if nome in mu.nomi():
		# Rimasto da una prova precedente sullo stesso PC: si elimina (e così si prova anche Elimina)
		mu.scegli(nome)
		mu.elimina(true)
		if not await tavolo.prova._aspetta(func() -> bool: return not nome in mu.nomi(), 20):
			tavolo.prova._errori_menu.append("Mazzi: «%s» non si elimina" % nome)
			return
	# «Copia un precostruito» con il mouse vero: si cerca il mazzo e si preme la sua riga
	await tavolo.prova._clic_vero(mu.find_child("copia_precostruito", true, false) as Control)
	var elenco := mu.find_child("elenco", true, false) as ElencoMazzi
	if elenco == null:
		tavolo.prova._errori_menu.append("Mazzi: il clic su «Copia un precostruito» non apre l'elenco")
		return
	(mu.get_node("finestra").find_child("cerca", true, false) as LineEdit).text_changed.emit(precostruito)
	await tavolo.get_tree().process_frame
	await tavolo.prova._clic_vero(elenco.riga(0))
	var ed := tavolo.schermate._editor
	if ed == null or not await tavolo.prova._aspetta(func() -> bool: return is_instance_valid(ed) and ed.aperto(), 20):
		tavolo.prova._errori_menu.append("editor: «%s» non si apre" % precostruito)
		return
	if ed.totale() != 100 or ed.comandanti().size() != 1 or ed.problema() != "" or not ed.modificato():
		tavolo.prova._errori_menu.append("editor: copia di «%s» con %d carte, comandanti %s, problema «%s», modificato %s" % [
			precostruito, ed.totale(), str(ed.comandanti()), ed.problema(), str(ed.modificato())])
	ed.cerca("Sol Ring")
	if not await tavolo.prova._aspetta(func() -> bool: return not ed.risultati().is_empty() and ed.risultati()[0] == "Sol Ring", 20):
		tavolo.prova._errori_menu.append("editor: la ricerca «Sol Ring» dà %s" % str(ed.risultati().slice(0, 5)))
	var prima := String(ed.nomi_carte()[0]) if not ed.nomi_carte().is_empty() else ""
	ed.togli(prima)
	if ed.totale() != 99 or not await tavolo.prova._aspetta(func() -> bool: return ed.verificato() and ed.problema().begins_with("Servono almeno"), 20):
		tavolo.prova._errori_menu.append("editor: tolta «%s», %d carte e problema «%s»" % [prima, ed.totale(), ed.problema()])
	ed.annulla_modifiche()
	if ed.totale() != 100 or ed.problema() != "":
		tavolo.prova._errori_menu.append("editor: «Annulla modifiche» lascia %d carte e «%s»" % [ed.totale(), ed.problema()])
	ed.cambia_comandante()
	if not await tavolo.prova._aspetta(func() -> bool: return ed.sceglie_comandante() and ed.totale_risultati() > 0 and ed.risultati().size() > 0, 20):
		tavolo.prova._errori_menu.append("editor: la scelta del comandante non mostra carte")
	ed.cambia_comandante()
	ed.scegli_tipo("Artifact")
	await tavolo.prova._aspetta(func() -> bool: return ed.totale_risultati() > 0, 20)
	if tavolo._cartella_foto != "":
		await tavolo.prova._aspetta(func() -> bool: return not tavolo.illustrazioni.occupata(), 10)
		await tavolo.prova._scatta("editor-mazzo.png")
	ed.rinomina(nome)
	ed.salva()
	if not await tavolo.prova._aspetta(func() -> bool: return is_instance_valid(ed) and not ed.modificato(), 20):
		tavolo.prova._errori_menu.append("editor: «%s» non si salva" % nome)
		return
	ed.esci()
	mu = tavolo.schermate._mazzi_utente
	if mu == null or not await tavolo.prova._aspetta(func() -> bool: return is_instance_valid(mu) and nome in mu.nomi() \
			and mu.scelto() == nome and not mu.dettaglio().is_empty(), 20):
		tavolo.prova._errori_menu.append("Mazzi: dopo il salvataggio manca «%s»" % nome)
		return
	if int(mu.dettaglio().get("totale", 0)) != 100 or mu.dettaglio().has("problema"):
		tavolo.prova._errori_menu.append("Mazzi: «%s» salvato con %s carte" % [nome, str(mu.dettaglio().get("totale"))])
	if tavolo._cartella_foto != "":
		await tavolo.prova._aspetta(func() -> bool: return not tavolo.illustrazioni.occupata(), 10)
		await tavolo.prova._scatta("mazzi-utente.png")
	_mazzo_prova = nome
	print("[client] prova editor: «%s» copiato, cambiato, salvato" % nome)
	await _prova_nuovo_mazzo()


## Prova del 16/12/2026: un mazzo nuovo fatto solo con clic veri del mouse, come una persona. Prima la prova chiamava
## le funzioni dell'editor direttamente e non si accorgeva che i clic sulle carte non arrivavano.
## «Nuovo mazzo» → tieni premuto (ingrandisce, non sceglie) → clic sul comandante → Maiusc+clic sulle terre base →
## clic, tasto destro, «+» e «−» della lista → Salva → l'elenco lo mostra pronto da giocare.
func _prova_nuovo_mazzo() -> void:
	var nome := "Prova nuova FRG"
	var comandante := "Wyleth, Soul of Steel"
	var mu := tavolo.schermate._mazzi_utente
	if mu == null or not await tavolo.prova._aspetta(func() -> bool: return is_instance_valid(mu) and mu.caricati(), 20):
		tavolo.prova._errori_menu.append("nuovo mazzo: l'elenco dei mazzi non c'è")
		return
	if nome in mu.nomi():
		mu.scegli(nome)
		mu.elimina(true)
		await tavolo.prova._aspetta(func() -> bool: return not nome in mu.nomi(), 20)
	await tavolo.prova._clic_vero(mu.find_child("nuovo_mazzo", true, false) as Control)
	var ed := tavolo.schermate._editor
	if ed == null or not await tavolo.prova._aspetta(func() -> bool: return is_instance_valid(ed) and ed.aperto() \
			and ed.sceglie_comandante() and ed.risultati().size() > 0 and ed.cella_catalogo(String(ed.risultati()[0])) != null, 20):
		tavolo.prova._errori_menu.append("nuovo mazzo: il clic su «Nuovo mazzo» non apre la scelta del comandante")
		return
	for n in ed.risultati():
		if String(n).begins_with("A-"):
			tavolo.prova._errori_menu.append("nuovo mazzo: carta solo digitale fra i comandanti: %s" % n)
			break
	# Tieni premuto: si apre la carta grande e al rilascio non si sceglie niente
	var prima: Control = ed.cella_catalogo(String(ed.risultati()[0]))
	await tavolo.prova._premi_vero(prima, true)
	await tavolo.get_tree().create_timer(EditorMazzo.TIENI_MS / 1000.0 + 0.3).timeout
	var ingrandita := ed.zoom_aperto()
	await tavolo.prova._premi_vero(prima, false)
	if not ingrandita or ed.zoom_aperto() or not ed.comandanti().is_empty():
		tavolo.prova._errori_menu.append("nuovo mazzo: tieni premuto → ingrandita %s, chiusa dopo %s, comandanti %s" % [
			str(ingrandita), str(not ed.zoom_aperto()), str(ed.comandanti())])
	# Una carta con sette parole chiave, ingrandita, le spiega tutte (testi di Forge, dal ponte)
	var angelo := "Akroma, Angel of Wrath"
	ed.cerca(angelo)
	if await tavolo.prova._aspetta(func() -> bool: return ed.cella_catalogo(angelo) != null, 20):
		await tavolo.prova._premi_vero(ed.cella_catalogo(angelo), true)
		await tavolo.get_tree().create_timer(EditorMazzo.TIENI_MS / 1000.0 + 0.3).timeout
		var spiegate := ed.parole_spiegate()
		await tavolo.prova._premi_vero(ed.cella_catalogo(angelo), false)
		if spiegate != 7 or ed.parole_spiegate() != 0:
			tavolo.prova._errori_menu.append("nuovo mazzo: %s spiega %d parole chiave su 7, dopo il rilascio %d" % [angelo, spiegate, ed.parole_spiegate()])
	else:
		tavolo.prova._errori_menu.append("nuovo mazzo: «%s» non è fra i comandanti" % angelo)
	# Clic sul comandante
	ed.cerca(comandante)
	if not await tavolo.prova._aspetta(func() -> bool: return ed.cella_catalogo(comandante) != null, 20):
		tavolo.prova._errori_menu.append("nuovo mazzo: «%s» non è fra i comandanti" % comandante)
		return
	await tavolo.prova._clic_vero(ed.cella_catalogo(comandante))
	if not await tavolo.prova._aspetta(func() -> bool: return ed.comandanti() == [comandante] and not ed.sceglie_comandante(), 10):
		tavolo.prova._errori_menu.append("nuovo mazzo: il clic sul comandante non lo sceglie (%s)" % str(ed.comandanti()))
		return
	# 90 Montagne con Maiusc+clic, 10 Pianure con clic, una tolta col tasto destro: 1 + 90 + 9 = 100
	for terra in [["Mountain", 9, true], ["Plains", 10, false]]:
		var t := String(terra[0])
		ed.cerca(t)
		if not await tavolo.prova._aspetta(func() -> bool: return ed.cella_catalogo(t) != null, 20):
			tavolo.prova._errori_menu.append("nuovo mazzo: «%s» non si trova" % t)
			return
		for i in int(terra[1]):
			await tavolo.prova._clic_vero(ed.cella_catalogo(t), bool(terra[2]))
	await tavolo.prova._clic_vero(ed.cella_catalogo("Plains"), false, MOUSE_BUTTON_RIGHT)
	if ed.quantita("Mountain") != 90 or ed.quantita("Plains") != 9 or ed.totale() != 100:
		tavolo.prova._errori_menu.append("nuovo mazzo: dopo i clic %d Montagne, %d Pianure, %d carte" % [
			ed.quantita("Mountain"), ed.quantita("Plains"), ed.totale()])
	# «+» e «−» della lista: non si sovrappongono e funzionano
	await tavolo.get_tree().process_frame
	var piu := ed.pulsante_riga("Plains", true)
	var meno := ed.pulsante_riga("Plains", false)
	if piu == null or meno == null:
		tavolo.prova._errori_menu.append("nuovo mazzo: mancano «+» e «−» nella riga delle Pianure")
	else:
		var riga := (piu.get_parent() as Control).get_global_rect()
		if piu.get_global_rect().intersects(meno.get_global_rect()) or piu.size.y > riga.size.y or meno.size.y > riga.size.y:
			tavolo.prova._errori_menu.append("nuovo mazzo: «+» %s e «−» %s si sovrappongono o escono dalla riga %s" % [
				str(piu.get_global_rect()), str(meno.get_global_rect()), str(riga)])
		await tavolo.prova._clic_vero(piu)
		var dopo_piu := ed.quantita("Plains")
		await tavolo.get_tree().process_frame
		await tavolo.prova._clic_vero(ed.pulsante_riga("Plains", false))
		if dopo_piu != 10 or ed.quantita("Plains") != 9:
			tavolo.prova._errori_menu.append("nuovo mazzo: «+» porta le Pianure a %d, «−» a %d" % [dopo_piu, ed.quantita("Plains")])
	if not await tavolo.prova._aspetta(func() -> bool: return ed.verificato() and ed.problema() == "" and ed.totale() == 100, 20):
		tavolo.prova._errori_menu.append("nuovo mazzo: Forge non lo accetta: «%s»" % ed.problema())
	if tavolo._cartella_foto != "":
		ed.cerca("")
		await tavolo.prova._aspetta(func() -> bool: return ed.risultati().size() > 0, 20)
		await tavolo.prova._aspetta(func() -> bool: return not tavolo.illustrazioni.occupata(), 10)
		await tavolo.prova._scatta("editor-nuovo-mazzo.png")
	ed.rinomina(nome)
	await tavolo.prova._clic_vero(ed.find_child("salva", true, false) as Control)
	if not await tavolo.prova._aspetta(func() -> bool: return is_instance_valid(ed) and not ed.modificato(), 20):
		tavolo.prova._errori_menu.append("nuovo mazzo: il clic su Salva non salva")
		return
	await _prova_copia_incolla(ed, comandante)
	await _prova_versioni(ed, comandante)
	ed.esci()
	mu = tavolo.schermate._mazzi_utente
	if mu == null or not await tavolo.prova._aspetta(func() -> bool: return is_instance_valid(mu) and nome in mu.nomi() \
			and mu.scelto() == nome and not mu.dettaglio().is_empty(), 20):
		tavolo.prova._errori_menu.append("nuovo mazzo: dopo il salvataggio manca «%s» nell'elenco" % nome)
		return
	if int(mu.dettaglio().get("totale", 0)) != 100 or mu.dettaglio().has("problema"):
		tavolo.prova._errori_menu.append("nuovo mazzo: «%s» salvato con %s carte, problema %s" % [nome,
			str(mu.dettaglio().get("totale")), str(mu.dettaglio().get("problema", ""))])
	print("[client] prova editor: «%s» fatto con i clic, 100 carte, salvato" % nome)


## Issue #97: «Copia lista» e «Incolla lista» con clic veri. Senza finestra (CI) Godot non ha appunti veri: l'editor
## usa appunti finti nello stesso punto, i pulsanti e il ponte sono quelli veri.
## 1) Copia: il comandante è la prima riga. 2) Una lista come quelle di Moxfield, con il comandante nella sezione
## «Commander» in fondo, una riserva e una carta inventata: comandante giusto, riserva fuori, carta inventata elencata.
## 3) Il giro completo: la lista copiata torna lo stesso mazzo. Poi «Annulla modifiche» torna al mazzo salvato.
func _prova_copia_incolla(ed: EditorMazzo, comandante: String) -> void:
	await tavolo.prova._clic_vero(ed.find_child("copia_lista", true, false) as Control)
	var copiata := EditorMazzo.leggi_appunti()
	var righe := copiata.split("\n", false)
	var montagne := Array(righe).filter(func(r: String) -> bool: return r.begins_with("90 Mountain ("))
	var pianure := Array(righe).filter(func(r: String) -> bool: return r.begins_with("9 Plains ("))
	if righe.is_empty() or not righe[0].begins_with("1 " + comandante + " (") or montagne.size() != 1 or pianure.size() != 1:
		tavolo.prova._errori_menu.append("copia lista: appunti %s" % str(righe))
		return
	EditorMazzo.scrivi_appunti("Deck\n90 Mountain\n9 Plains\n1 Carta Inventata FRG\n\nSideboard\n1 Lightning Bolt\n\nCommander\n1 %s\n" % comandante)
	await tavolo.prova._clic_vero(ed.find_child("incolla_lista", true, false) as Control)
	if not await tavolo.prova._aspetta(func() -> bool: return not ed.ultimo_incolla().is_empty() and ed.finestra_aperta() != null, 20):
		tavolo.prova._errori_menu.append("incolla lista: il ponte non risponde o la finestra con le carte non riconosciute non si apre")
		return
	var esito := ed.ultimo_incolla()
	if ed.comandanti() != [comandante] or ed.totale() != 100 or String(esito.get("comandanteDa", "")) != "intestazione" \
			or esito.get("nonRiconosciute", []) != ["Carta Inventata FRG"] or esito.get("fuori", []) != ["Lightning Bolt"] \
			or not ed.testo_finestra().contains("Carta Inventata FRG") or not ed.testo_finestra().contains("Lightning Bolt"):
		tavolo.prova._errori_menu.append("incolla lista (sezione Commander): comandanti %s, %d carte, da %s, non riconosciute %s, fuori %s" % [
			str(ed.comandanti()), ed.totale(), str(esito.get("comandanteDa")), str(esito.get("nonRiconosciute")), str(esito.get("fuori"))])
	if tavolo._cartella_foto != "":
		await tavolo.prova._aspetta(func() -> bool: return not tavolo.illustrazioni.occupata(), 10)
		await tavolo.prova._scatta("editor-incolla.png")
	await tavolo.prova._clic_vero(ed.finestra_aperta().find_child("chiudi", true, false) as Control)
	if ed.finestra_aperta() != null:
		tavolo.prova._errori_menu.append("incolla lista: «Chiudi» non chiude la finestra")
	# Il giro completo: la lista copiata da qui, senza intestazioni, ha il comandante in prima riga
	EditorMazzo.scrivi_appunti(copiata)
	await tavolo.prova._clic_vero(ed.find_child("incolla_lista", true, false) as Control)
	if not await tavolo.prova._aspetta(func() -> bool: return String(ed.ultimo_incolla().get("comandanteDa", "")) == "prima", 20):
		tavolo.prova._errori_menu.append("incolla lista (giro completo): %s" % str(ed.ultimo_incolla().get("comandanteDa")))
		return
	if ed.comandanti() != [comandante] or ed.totale() != 100 or ed.quantita("Mountain") != 90 or not ed.modificato() \
			or not ed.ultimo_incolla().get("nonRiconosciute", [1]).is_empty():
		tavolo.prova._errori_menu.append("incolla lista (giro completo): comandanti %s, %d carte, %d Montagne" % [
			str(ed.comandanti()), ed.totale(), ed.quantita("Mountain")])
	ed.annulla_modifiche()
	if ed.modificato():
		tavolo.prova._errori_menu.append("incolla lista: «Annulla modifiche» non torna al mazzo salvato")
	print("[client] prova editor: copia e incolla della lista, comandante per primo")


## Scelta della versione grafica (16/12/2026), con clic veri: la sigla del set nella riga delle Pianure apre la
## finestra con la versione in uso già scelta e le immagini chieste solo per le carte che si vedono; un clic su
## un'altra stampa e «Usa» la mettono nel mazzo; Esc chiude la finestra del comandante senza uscire
## dall'editor; «Copia lista» scrive la versione nuova e il salvataggio la tiene.
func _prova_versioni(ed: EditorMazzo, comandante: String) -> void:
	await tavolo.get_tree().process_frame
	var prima := ed.versione("Plains")
	await tavolo.prova._clic_vero(ed.pulsante_versione("Plains"))
	var fv := ed.versioni_aperte()
	if fv == null or not await tavolo.prova._aspetta(func() -> bool: return is_instance_valid(fv) and fv.caricate(), 20):
		tavolo.prova._errori_menu.append("versioni: il clic sulla sigla delle Pianure non apre la finestra o il ponte non risponde")
		return
	var stampe := fv.stampe()
	var in_uso := fv.indice_scelto()
	if stampe.size() < 10 or in_uso < 0 or String(stampe[in_uso].get("set")) != String(prima.get("set")) \
			or String(stampe[in_uso].get("numero")) != String(prima.get("numero")):
		tavolo.prova._errori_menu.append("versioni: %d stampe delle Pianure, in uso %d (%s), nel mazzo %s" % [stampe.size(), in_uso,
			str(stampe[in_uso] if in_uso >= 0 else {}), str(prima)])
		return
	await tavolo.get_tree().process_frame
	await tavolo.get_tree().process_frame
	var chieste := fv.immagini_chieste()
	if chieste < 8 or chieste >= stampe.size():
		tavolo.prova._errori_menu.append("versioni: chieste %d immagini su %d stampe (solo quelle che si vedono)" % [chieste, stampe.size()])
	if tavolo._cartella_foto != "":
		await tavolo.prova._aspetta(func() -> bool: return not tavolo.illustrazioni.occupata(), 15)
		await tavolo.prova._scatta("editor-versioni.png")
	var altra := 1 if in_uso == 0 else 0
	await tavolo.prova._clic_vero(fv.cella(altra))
	if fv.indice_scelto() != altra:
		tavolo.prova._errori_menu.append("versioni: il clic sulla stampa %d non la sceglie (%d)" % [altra, fv.indice_scelto()])
	await tavolo.prova._clic_vero(fv.find_child("usa", true, false) as Control)
	var nuova := {"set": String(stampe[altra].get("set")), "numero": String(stampe[altra].get("numero"))}
	if ed.versioni_aperte() != null or ed.versione("Plains") != nuova or not ed.modificato():
		tavolo.prova._errori_menu.append("versioni: dopo «Usa» finestra %s, Pianure %s invece di %s" % [
			str(ed.versioni_aperte() != null), str(ed.versione("Plains")), str(nuova)])
		return
	# Il comandante: la finestra si apre anche dal suo riquadro; il filtro dei set; Esc chiude solo la finestra
	await tavolo.get_tree().process_frame
	await tavolo.prova._clic_vero(ed.pulsante_versione(comandante))
	fv = ed.versioni_aperte()
	if fv == null or not await tavolo.prova._aspetta(func() -> bool: return is_instance_valid(fv) and fv.caricate(), 20):
		tavolo.prova._errori_menu.append("versioni: la sigla del comandante non apre la finestra")
		return
	fv.filtra("zzzz")
	if fv.cella(0) != null:
		tavolo.prova._errori_menu.append("versioni: il filtro «zzzz» lascia delle stampe")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	tavolo.get_viewport().push_input(esc)
	await tavolo.get_tree().process_frame
	if ed.versioni_aperte() != null or tavolo.schermate._editor != ed or not ed.aperto():
		tavolo.prova._errori_menu.append("versioni: Esc non chiude la finestra o chiude l'editor")
		return
	await tavolo.prova._clic_vero(ed.find_child("copia_lista", true, false) as Control)
	var riga := "9 Plains (%s) %s" % [nuova["set"], nuova["numero"]]
	if not riga in EditorMazzo.leggi_appunti().split("\n", false):
		tavolo.prova._errori_menu.append("versioni: la lista copiata non ha «%s»" % riga)
	await tavolo.prova._clic_vero(ed.find_child("salva", true, false) as Control)
	if not await tavolo.prova._aspetta(func() -> bool: return is_instance_valid(ed) and not ed.modificato(), 20):
		tavolo.prova._errori_menu.append("versioni: il mazzo con la versione nuova non si salva")
		return
	ed.annulla_modifiche()  # torna al mazzo come l'ha salvato il ponte
	if ed.versione("Plains") != nuova:
		tavolo.prova._errori_menu.append("versioni: salvate le Pianure %s invece di %s" % [str(ed.versione("Plains")), str(nuova)])
	print("[client] prova editor: versione delle Pianure cambiata in %s #%s e salvata" % [nuova["set"], nuova["numero"]])


## I due tavoli dipinti: le immagini combaciano con i riquadri, si parte dalla pietra, dalle Opzioni si passa al legno con
## un clic e la scelta resta salvata.
func _prova_tema_tavolo(menu: Menu) -> void:
	var errori := tavolo.prova._errori_menu
	var difetto := TemaTavolo.controlla()
	if difetto != "":
		errori.append("tavolo dipinto: " + difetto)
	for tema: String in ["legno", "pietra"]:
		menu.apri_impostazioni(true)
		await tavolo.get_tree().process_frame
		await tavolo.prova._clic_vero(menu.find_child("impostazione_tavolo", true, false).get_node("scelta_" + tema) as Control)
		TemaTavolo.carica()
		if TemaTavolo.scelta != tema or menu.valori_impostazioni.get("tavolo") != tema or not tavolo._piano.tema_dipinto().contains(tema):
			errori.append("tavolo dipinto: «%s» nelle Opzioni non cambia il tavolo o non resta salvato" % TemaTavolo.NOMI[tema])
		menu.apri_impostazioni(false)
	if errori.is_empty():
		print("[client] tavolo dipinto: immagini a posto, pietra e legno si scambiano dalle Opzioni")


## Lo schermo intero: acceso la prima volta, si cambia dalle Opzioni con un clic e con F11, e la scelta resta salvata.
func _prova_schermo_intero(menu: Menu) -> void:
	var errori := tavolo.prova._errori_menu
	if not Schermo.pieno:
		errori.append("schermo intero: la prima volta è spento")
	menu.apri_impostazioni(true)
	await tavolo.get_tree().process_frame
	await tavolo.prova._clic_vero(menu.find_child("impostazione_schermo", true, false).get_node("scelta_no") as Control)
	Schermo.carica()
	if Schermo.pieno:
		errori.append("schermo intero: «No» nelle Opzioni non resta salvato")
	await tavolo.prova._tasto_vero(KEY_F11)
	Schermo.carica()
	if not Schermo.pieno or menu.valori_impostazioni.get("schermo") != "si":
		errori.append("schermo intero: F11 non lo riaccende o le Opzioni non lo dicono")
	menu.apri_impostazioni(false)


## Pilota della prova nella schermata: ricerca, filtro dei colori, poi la scelta di --prova-mazzi.
func _prova_nuova_partita() -> void:
	var np := tavolo.schermate._nuova_partita
	await tavolo.get_tree().create_timer(0.3).timeout
	var arm := "Arm for Battle [CMR] [2020]"
	var tutti := np.nomi_visibili().size()
	if tutti < 100:
		tavolo.prova._errori_menu.append("schermata «Nuova partita»: solo %d mazzi nell'elenco" % tutti)
	np.cerca("arm for")
	if not arm in np.nomi_visibili():
		tavolo.prova._errori_menu.append("ricerca «arm for»: manca %s (%s)" % [arm, str(np.nomi_visibili())])
	np.cerca("wyleth")
	# I mazzi dell'utente (per esempio «Prova FRG» salvato da una prova precedente sullo stesso PC) non contano:
	# fra i precostruiti con Wyleth c'è solo Arm for Battle
	var precostruiti_wyleth := np.nomi_visibili().filter(func(n: String) -> bool: return not n.begins_with(NuovaPartita.UTENTE))
	if precostruiti_wyleth != [arm] or (_mazzo_prova != "" and not NuovaPartita.UTENTE + _mazzo_prova in np.nomi_visibili()):
		tavolo.prova._errori_menu.append("ricerca per comandante «wyleth»: %s" % str(np.nomi_visibili()))
	np.cerca("")
	np.scambia_colore("R")
	np.scambia_colore("W")
	var rw := np.nomi_visibili().size()
	if rw == 0 or rw >= tutti or not arm in np.nomi_visibili():
		tavolo.prova._errori_menu.append("filtro dei colori R+W: %d mazzi su %d" % [rw, tutti])
	np.scambia_colore("R")
	np.scambia_colore("W")
	if np.nomi_visibili().size() != tutti:
		tavolo.prova._errori_menu.append("filtro dei colori tolto: %d mazzi su %d" % [np.nomi_visibili().size(), tutti])
	if tavolo._prova_mazzi == "" or tavolo._prova_mazzi == "semplici":
		np.scegli_formato("semplici")
	else:
		# «tu;IA 1;IA 2;IA 3»: un nome vuoto lascia quel posto a caso. Gli avversari sono --prova-giocatori meno uno.
		var nomi := tavolo._prova_mazzi.split(";")
		if _mazzo_prova != "":
			# Con --prova-editor giochi con il mazzo appena salvato (la copia del primo precostruito)
			nomi[0] = NuovaPartita.UTENTE + _mazzo_prova
		if tavolo.prova._giocatori_attesi > 2:
			np.scegli_avversari(tavolo.prova._giocatori_attesi - 1)
			if np.avversari() != tavolo.prova._giocatori_attesi - 1:
				tavolo.prova._errori_menu.append("avversari: %d invece di %d" % [np.avversari(), tavolo.prova._giocatori_attesi - 1])
		np.scegli_mazzo(nomi[0])
		for k in range(1, mini(nomi.size(), np.avversari() + 1)):
			if nomi[k] != "":
				np.avversario_a_caso(false, k - 1)
				np.scegli_mazzo(nomi[k])
		if np.mazzo_scelto("tu") != nomi[0]:
			tavolo.prova._errori_menu.append("scelta dei mazzi: tu «%s»" % np.mazzo_scelto("tu"))
		for k in range(1, mini(nomi.size(), np.avversari() + 1)):
			if np.mazzo_scelto("ia", k - 1) != nomi[k]:
				tavolo.prova._errori_menu.append("scelta dei mazzi: IA %d «%s» invece di «%s»" % [k, np.mazzo_scelto("ia", k - 1), nomi[k]])
		tavolo.prova._errori_menu.append_array(await _prova_clic_nuova_partita(np))
	if not np.puo_iniziare():
		tavolo.prova._errori_menu.append("«Inizia la partita» spento dopo la scelta")
	if tavolo._cartella_foto != "":
		# Le illustrazioni dei comandanti visibili arrivano da Scryfall una alla volta
		var attesa := 0.0
		while attesa < 8.0 and tavolo.illustrazioni.occupata():
			await tavolo.get_tree().create_timer(0.25).timeout
			attesa += 0.25
		np._costruisci()
		await tavolo.prova._scatta("nuova-partita.png")
	np.inizia()


## In «Nuova partita» con il mouse vero: «Scegli» di IA 1 accende la sua riga e toglie i tuoi mazzi dall'elenco, il
## clic su una riga dell'elenco le dà quel mazzo. Alla fine tutto torna com'era.
func _prova_clic_nuova_partita(np: NuovaPartita) -> Array:
	var errori: Array = []
	var prima := np.mazzo_scelto("ia", 0)
	await tavolo.prova._clic_vero(np.pulsante("posto_1/scelte/scelta_scegli"))
	var elenco := np.nomi_visibili()
	if np.scelgo_per() != "IA 1" or elenco.any(func(n: String) -> bool: return n.begins_with(NuovaPartita.UTENTE)):
		errori.append("«Nuova partita»: dopo «Scegli» di IA 1 si sceglie per «%s»" % np.scelgo_per())
	np.cerca("arm for")
	await tavolo.get_tree().process_frame
	await tavolo.prova._clic_vero(np.riga(0))
	if np.mazzo_scelto("ia", 0) != String(np.nomi_visibili()[0]):
		errori.append("«Nuova partita»: il clic su una riga dà a IA 1 «%s»" % np.mazzo_scelto("ia", 0))
	np.cerca("")
	if prima != "":
		np.scegli_mazzo(prima)
		np.scegli_per("tu")
	else:
		np.avversario_a_caso(true, 0)
	if np.mazzo_scelto("ia", 0) != prima:
		errori.append("«Nuova partita»: IA 1 non torna a «%s»" % prima)
	return errori
