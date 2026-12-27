## I controlli di fine partita della prova automatica (solo con --prova): ogni funzione «_verifica_…» disegna o usa una
## parte del tavolo, spesso con dati inventati, e dice gli errori trovati. Le chiama ProvaTavolo._concludi_prova.
class_name VerificheTavolo
extends RefCounted

var tavolo: Tavolo


func _init(t: Tavolo) -> void:
	tavolo = t


## Prova: dichiari un attaccante, lo togli e lo rimetti: il suono dell'attacco parte due volte.
## Le frecce vere del tavolo (la partita può finire durante un combattimento) restano intatte e
## ogni suono si conta subito dopo la sua freccia, così i ridisegni nel frattempo non contano.
func _verifica_attacco_ripetuto() -> Array:
	var f := Frecce.new()
	var volte := 0
	for giro in 2:
		# La pausa fra due suoni uguali si misura con l'orologio, come fa suoni.gd: un timer di Godot conta anche il
		# fotogramma lento che c'era prima, e su un PC carico scadeva troppo presto. Vale anche per un attacco vero appena suonato
		while Time.get_ticks_msec() - int(tavolo._suoni._ultimo.get("attacco", -100000)) < int(tavolo._suoni.PAUSA_MS["attacco"]):
			await tavolo.get_tree().process_frame
		var prima := int(tavolo._suoni.conteggio["attacco"])
		tavolo.combattimento._aggiungi_freccia(f, "a-prova", Vector2.ZERO, Vector2(100, 0), "attacco", 0.0)
		volte += int(tavolo._suoni.conteggio["attacco"]) - prima
		# L'attaccante viene tolto: la sua freccia non è più disegnata e va dimenticata
		tavolo.combattimento._frecce_disegnate.erase("a-prova")
		tavolo.combattimento._dimentica_frecce_tolte()
	f.free()
	return [] if volte == 2 else ["attaccante tolto e rimesso: suono dell'attacco %d volte invece di 2" % volte]


## Controllo fisso della traduzione «creatura → attaccante» nei clic che Forge si aspetta.
func _verifica_comandi_blocco() -> Array:
	var errori: Array = []
	var gruppi := [
		{"attaccanti": [5], "bloccanti": []},
		{"attaccanti": [7], "bloccanti": [9]},
		{"attaccanti": [8], "bloccanti": []},
	]
	var casi := [
		[11, 5, [5, 11]],      # creatura libera: scegli l'attaccante, poi la creatura
		[9, 8, [7, 9, 8, 9]],  # blocca già il 7: prima la si toglie, poi va sull'8
		[9, 7, [7, 9]],        # blocca già il 7 e riclicchi il 7: il blocco si toglie
	]
	for caso in casi:
		var ottenuto := CombattimentoTavolo._comandi_blocco(caso[0], caso[1], gruppi)
		if ottenuto != caso[2]:
			errori.append("blocco %d→%d: clic %s, attesi %s" % [caso[0], caso[1], str(ottenuto), str(caso[2])])
	return errori


## Controllo fisso del pilota (Issue #64): Forge accetta un bloccante al clic ma rifiuta il blocco all'OK
## (minaccia). Il pilota deve togliere la creatura dopo due OK, provare la successiva e poi smettere,
## mai premere OK all'infinito; e non deve toccare un blocco accettato.
func _verifica_pilota_blocco_rifiutato() -> Array:
	var s := StatoPartita.new()
	var combattimento := {"attaccanti": [20], "difensore": {"rif": "giocatore", "id": 1}, "bloccanti": null, "bloccantiPrevisti": null}
	s.oggetti = {
		"partita:1": {"Players": [1, 2], "Turn": 5, "Phase": "COMBAT_DECLARE_BLOCKERS", "PlayerTurn": 2,
			"Stack": [], "CombatView": [combattimento]},
		"carta:10": {"Controller": 1, "Zone": "Battlefield"},
		"carta:11": {"Controller": 1, "Zone": "Battlefield"},
		"carta:20": {"Controller": 2, "Zone": "Battlefield", "Attacking": true},
	}
	s.miei = [1]
	s.pulsanti = {"giocatore": 1, "ok": {"testo": "OK", "attivo": true}, "annulla": {"testo": "Annulla", "attivo": false}}
	s.selezione = {"agibili": [10, 11]}
	var p := PilotaAutomatico.new()
	var azioni: Array = []
	for i in 12:
		var a := p.decidi(s)
		azioni.append("%s%s" % [a.get("azione", "-"), (" " + str(a["id"])) if a.has("id") else ""])
		# Forge: un clic sulla creatura la mette fra i previsti, un secondo clic la toglie; l'OK non passa mai
		if a.get("azione") == "carta":
			var id := int(a["id"])
			var previsti: Variant = combattimento["bloccantiPrevisti"]
			combattimento["bloccantiPrevisti"] = null if previsti is Array and previsti == [id] else [id]
	var attese := ["carta 10", "ok", "ok", "carta 10", "carta 11", "ok", "ok", "carta 11", "ok", "ok", "ok", "ok"]
	var errori: Array = []
	if azioni != attese:
		errori.append("pilota con blocco rifiutato all'OK: %s, attese %s" % [str(azioni), str(attese)])
	if int(p.conteggi["blocchi"]) != 0:
		errori.append("pilota con blocco rifiutato all'OK: %d blocchi contati, attesi 0" % int(p.conteggi["blocchi"]))
	# Blocco accettato (bloccanti dichiarati): solo OK, nessun clic che lo tolga
	combattimento["bloccantiPrevisti"] = [10]
	combattimento["bloccanti"] = [10]
	var dopo := PilotaAutomatico.new()
	dopo._provate_in_blocco = [10]
	dopo._blocco_nel_turno = 5
	for i in 4:
		var a := dopo.decidi(s)
		if a.get("azione") != "ok":
			errori.append("pilota con blocco accettato: %s invece di OK" % str(a))
			break
	return errori


## Controllo fisso del pilota (Issue #66): Forge rifiuta ogni attacco (a 4, tutto il giro: OK, ritira, altro
## avversario, attacco totale). Il pilota deve rinunciare e confermare senza attaccanti, non girare all'infinito.
func _verifica_pilota_attacco_rifiutato() -> Array:
	var s := StatoPartita.new()
	var creatura := {"Controller": 1, "Zone": "Battlefield", "Attacking": false}
	s.oggetti = {
		"partita:1": {"Players": [1, 2, 3, 4], "Turn": 9, "Phase": "COMBAT_DECLARE_ATTACKERS", "PlayerTurn": 1, "Stack": []},
		"giocatore:1": {"Battlefield": [10]}, "giocatore:2": {}, "giocatore:3": {}, "giocatore:4": {},
		"carta:10": creatura,
	}
	s.miei = [1]
	s.pulsanti = {"giocatore": 1, "ok": {"testo": "OK", "attivo": true}, "annulla": {"testo": "Ritira", "attivo": true}}
	s.selezione = {"agibili": [10], "scelte": [{"rif": "giocatore", "id": 2}]}
	var p := PilotaAutomatico.new()
	var azioni: Array = []
	for i in 60:
		var a := p.decidi(s)
		var nome := String(a.get("azione", "-"))
		azioni.append(nome)
		if nome in ["attaccaConTutti", "attaccoInDueClic"]:
			creatura["Attacking"] = true
		elif nome == "annulla":
			creatura["Attacking"] = false
		elif nome == "carta":
			creatura["Attacking"] = not bool(creatura["Attacking"])
		elif nome == "ok" and not bool(creatura["Attacking"]):
			return []  # Forge accetta la dichiarazione senza attaccanti: il pilota ne è uscito
	return ["pilota con attacco sempre rifiutato: dopo 60 azioni ancora nella dichiarazione (%s)" % str(azioni.slice(-14))]


## Controlli fissi delle illustrazioni, senza rete: indirizzi accettati, nomi dei file, lettura.
func _verifica_illustrazioni() -> Array:
	var errori: Array = []
	var buoni := ["m10/31/en?format=image&version=art_crop", "khm/123a/en?format=image&version=art_crop&face=back"]
	var cattivi := ["https://altro.sito/x", "m10/31/en?format=image&version=large", "../m10/31/en?format=image&version=art_crop", ""]
	for p in buoni:
		if not Illustrazioni.valido(p):
			errori.append("illustrazione: percorso valido rifiutato: %s" % p)
	for p in cattivi:
		if Illustrazioni.valido(p):
			errori.append("illustrazione: percorso non valido accettato: %s" % p)
	if Illustrazioni.file_di(buoni[0]) != "user://illustrazioni/m10_31_en.jpg":
		errori.append("illustrazione: nome del file in cache %s" % Illustrazioni.file_di(buoni[0]))
	if not Illustrazioni.file_di(buoni[1]).ends_with("_retro.jpg"):
		errori.append("illustrazione: il retro non ha un file suo")
	var prova := Image.create(8, 6, false, Image.FORMAT_RGB8)
	prova.fill(Color.ORANGE)
	if Illustrazioni.immagine_da(prova.save_jpg_to_buffer()) == null:
		errori.append("illustrazione: un JPEG valido non si legge")
	if Illustrazioni.immagine_da(prova.save_webp_to_buffer(true)) == null:
		errori.append("illustrazione: un WebP valido non si legge")
	if Illustrazioni.immagine_da(PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8, 9])) != null:
		errori.append("illustrazione: dati non validi letti come immagine")
	# Disegno: con l'immagine in memoria la carta la mostra, tappata o no, mai scurita (regola di Scryfall),
	# e lo zoom mostra illustratore e copyright
	var percorso := "prv/1/en?format=image&version=art_crop"
	var trama := ImageTexture.create_from_image(prova)
	tavolo.illustrazioni._memoria[percorso] = trama
	var finta := {"Name": "Carta di prova con un nome lungo", "ManaCost": "{2}{R}", "Type": "Creature - Prova",
		"Scryfall": percorso, "Artista": "Nome Artista", "Power": 2, "Toughness": 2}
	for tappata in [false, true]:
		var vista := CartaVista.fronte(finta, tappata)
		var arti := vista.find_children("*", "TextureRect", true, false)
		if arti.size() != 1 or (arti[0] as TextureRect).texture != trama:
			errori.append("illustrazione: la carta (tappata %s) non mostra l'immagine" % tappata)
		else:
			var n: CanvasItem = arti[0]
			while n != null:
				if n.modulate != Color.WHITE or n.self_modulate != Color.WHITE:
					errori.append("illustrazione: immagine scurita o ricolorata (tappata %s)" % tappata)
					break
				n = n.get_parent() as CanvasItem
		vista.free()
	var zoom := CartaVista.dettaglio(finta)
	var scritte := ""
	for l in zoom.find_children("*", "Label", true, false):
		scritte += (l as Label).text + "|"
	if not scritte.contains("Ill. Nome Artista") or not scritte.contains("Wizards of the Coast"):
		errori.append("illustrazione: lo zoom non mostra illustratore e copyright (%s)" % scritte)
	zoom.free()
	# Carta intera (16/12/2026): stesso percorso con «version=normal», file suo, immagine mai scurita; lo zoom
	# non scrive niente sopra la carta: sotto, forza e costituzione se sono cambiate e le parole date da altre carte
	var tutta := Illustrazioni.intera(percorso)
	if tutta != "prv/1/en?format=image&version=normal" or not Illustrazioni.valido(tutta):
		errori.append("carta intera: percorso %s" % tutta)
	if Illustrazioni.file_di(Illustrazioni.intera(buoni[1])) != "user://illustrazioni/khm_123a_en_retro_intera.jpg":
		errori.append("carta intera: nome del file in cache %s" % Illustrazioni.file_di(Illustrazioni.intera(buoni[1])))
	var senza_intera := CartaVista.intera(finta)
	if senza_intera.has_meta("intera"):
		errori.append("carta intera: disegnata senza l'immagine")
	tavolo.add_child(senza_intera)
	var trama_tutta := ImageTexture.create_from_image(prova)
	tavolo.illustrazioni._memoria[tutta] = trama_tutta
	# Quando l'immagine arriva, la cornice in attesa diventa la carta intera da sola
	tavolo.illustrazioni.pronta.emit(tutta)
	if not senza_intera.has_meta("intera"):
		errori.append("carta intera: la cornice in attesa non diventa carta intera quando l'immagine arriva")
	senza_intera.free()
	var vista_tutta := CartaVista.intera(finta)
	var immagini := vista_tutta.find_children("*", "TextureRect", true, false)
	if not vista_tutta.has_meta("intera") or immagini.size() != 1 or (immagini[0] as TextureRect).texture != trama_tutta:
		errori.append("carta intera: la mano non mostra l'immagine intera")
	else:
		# Prova della CI del 16/12/2026: con il pannello che ritaglia trasparente la carta spariva del tutto
		var ritaglio := (immagini[0] as Control).get_parent() as Panel
		var fondo := ritaglio.get_theme_stylebox("panel") as StyleBoxFlat if ritaglio != null else null
		if ritaglio == null or ritaglio.clip_children != CanvasItem.CLIP_CHILDREN_AND_DRAW or fondo == null or fondo.bg_color.a < 1.0:
			errori.append("carta intera: il ritaglio degli angoli nasconde l'immagine")
		var n2: CanvasItem = immagini[0]
		while n2 != null:
			if n2.modulate != Color.WHITE or n2.self_modulate != Color.WHITE:
				errori.append("carta intera: immagine scurita o ricolorata")
				break
			n2 = n2.get_parent() as CanvasItem
	vista_tutta.free()
	var con_parole := finta.duplicate()
	con_parole["Keywords"] = [{"title": "Indestructible"}]
	var zoom_tutto := CartaVista.dettaglio(con_parole)
	var scritte_tutto := ""
	for l in zoom_tutto.find_children("*", "Label", true, false):
		scritte_tutto += (l as Label).text + "|"
	if not zoom_tutto.has_meta("intera") or not scritte_tutto.contains("Adesso 2/2") or not scritte_tutto.contains("Da altre carte: Indestructible"):
		errori.append("carta intera: lo zoom non dice forza e parole ricevute (%s)" % scritte_tutto)
	for l in zoom_tutto.find_children("*", "Label", true, false):
		if ((l as Label).get_parent() as Control).position.y < CartaVista.DETTAGLIO.y:
			errori.append("carta intera: lo zoom scrive sopra la carta (%s)" % (l as Label).text)
	if CartaVista.misura_dettaglio(zoom_tutto).y <= CartaVista.DETTAGLIO.y:
		errori.append("carta intera: la misura dello zoom non conta la striscia sotto")
	zoom_tutto.free()
	# Con la forza stampata non si ripete niente: resta la carta e basta
	var stampata := finta.duplicate()
	stampata["ForzaStampata"] = "2/2"
	var zoom_pulito := CartaVista.dettaglio(stampata)
	if zoom_pulito.find_children("*", "Label", true, false).size() != 0:
		errori.append("carta intera: lo zoom ripete la forza già stampata")
	zoom_pulito.free()
	var zoom_editor := CartaVista.dettaglio(con_parole, false)
	if zoom_editor.find_children("*", "Label", true, false).size() != 0:
		errori.append("carta intera: lo zoom dell'editor scrive sopra la carta")
	zoom_editor.free()
	tavolo.illustrazioni._memoria.erase(tutta)
	# Scaricamento in sottofondo: le carte si chiedono a Scryfall per set e numero, 75 alla volta
	var id := Illustrazioni.identificatore("plst/MH2%2D132/en?format=image&version=art_crop")
	if id != {"set": "plst", "collector_number": "MH2-132"}:
		errori.append("sottofondo: identificatore %s" % str(id))
	var semplice := {"set": "m10", "collector_number": "31", "image_uris": {"art_crop": "https://cards.scryfall.io/art_crop/a.jpg", "normal": "https://cards.scryfall.io/normal/a.jpg"}}
	var due_facce := {"card_faces": [{"image_uris": {"normal": "https://cards.scryfall.io/normal/f.jpg"}},
		{"image_uris": {"normal": "https://cards.scryfall.io/normal/r.jpg"}}]}
	if str(Illustrazioni.indirizzi_di(semplice, false).get("normal")) != "https://cards.scryfall.io/normal/a.jpg" \
			or str(Illustrazioni.indirizzi_di(due_facce, true).get("normal")) != "https://cards.scryfall.io/normal/r.jpg" \
			or not Illustrazioni.indirizzi_di(null, false).is_empty():
		errori.append("sottofondo: indirizzi delle immagini sbagliati")
	errori.append_array(_verifica_indirizzi_scryfall())
	if Menu.migliaia(33138) != "33.138" or Menu.migliaia(512) != "512" or Menu.peso(6.25) != "6,2 GB" and Menu.peso(6.25) != "6,3 GB":
		errori.append("impostazioni: numeri scritti male (%s, %s)" % [Menu.migliaia(33138), Menu.peso(6.25)])
	tavolo.illustrazioni._memoria.erase(percorso)
	# Le carte coperte non hanno mai l'indirizzo: arriva solo nello stato della carta, che per loro non parte
	var con_indirizzo := 0
	for g in tavolo.stato.giocatori():
		for zona in ["Battlefield", "Graveyard", "Hand"]:
			for c in tavolo.stato.zona(g, zona):
				if tavolo.stato.nascosta_per_me(c) and tavolo.stato.stato_carta(c).has("Scryfall"):
					errori.append("carta %d coperta ma con l'illustrazione" % c)
				elif not tavolo.stato.nascosta_per_me(c) and tavolo.stato.stato_carta(c).has("Scryfall"):
					con_indirizzo += 1
	if con_indirizzo == 0:
		errori.append("nessuna carta scoperta con l'indirizzo dell'illustrazione")
	return errori


## Scryfall cambia nomi e formato delle immagini il 1° gennaio 2027: le stesse carte devono avere l'indirizzo giusto con
## le risposte di prima, di adesso (nomi vecchi e nuovi insieme) e di dopo. Senza rete: le risposte sono finte.
func _verifica_indirizzi_scryfall() -> Array:
	var errori: Array = []
	var s := "https://cards.scryfall.io/"
	var prima := {"art_crop": s + "art_crop/a.jpg", "normal": s + "normal/a.jpg", "large": s + "large/a.jpg"}
	var dopo := {"art": s + "art/a.webp", "grid": s + "grid/a.webp", "jpeg": s + "jpeg/a.jpg", "display": s + "display/a.webp"}
	var adesso := prima.merged(dopo)
	var attesi := [[prima, "art_crop/a.jpg", "normal/a.jpg"], [adesso, "art/a.webp", "grid/a.webp"], [dopo, "art/a.webp", "grid/a.webp"],
		[{"jpeg": s + "jpeg/a.jpg"}, "", "jpeg/a.jpg"], [{"art": "https://altro.sito/a.webp", "grid": "http://cards.scryfall.io/a.webp"}, "", ""]]
	var ritaglio := "m10/31/en?format=image&version=art_crop"
	var tutta := Illustrazioni.intera(ritaglio)
	var erano_attive := Illustrazioni.attive
	Illustrazioni.attive = true
	for caso in attesi:
		var ill := Illustrazioni.new()  # fuori dalla scena: nessuna richiesta vera
		ill._in_coda = {ritaglio: true, tutta: true}
		ill._senza_indirizzo = {ritaglio: true, tutta: true}
		ill._da_chiedere = [ritaglio, ritaglio]
		ill._collezione_in_corso = ill._prossime()
		if ill._collezione_in_corso != [ritaglio]:
			errori.append("indirizzi: la stessa carta chiesta più volte (%s)" % str(ill._collezione_in_corso))
		var risposta := {"data": [{"set": "m10", "collector_number": "31", "image_uris": caso[0]}]}
		ill._collezione_finita(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), JSON.stringify(risposta).to_utf8_buffer())
		for coppia in [[ritaglio, caso[1]], [tutta, caso[2]]]:
			var atteso: String = s + coppia[1] if coppia[1] != "" else ""
			if str(ill._diretti.get(coppia[0], "")) != atteso or ill._coda.has(coppia[0]) != (atteso != "") \
					or ill._fallite.has(coppia[0]) != (atteso == ""):
				errori.append("indirizzi: %s con %s dà «%s»" % [coppia[0], str(caso[0].keys()), str(ill._diretti.get(coppia[0], ""))])
		if not ill._senza_indirizzo.is_empty():
			errori.append("indirizzi: carte rimaste in attesa")
		ill.free()
	# Una richiesta rifiutata si divide a metà; una carta che non serve più non si chiede
	var altra := Illustrazioni.new()
	altra._risolvendo = {"a/1/en?format=image&version=art_crop": true, "a/2/en?format=image&version=art_crop": true}
	altra._da_risolvere = altra._risolvendo.keys() + [ritaglio]
	altra._collezione_in_corso = altra._prossime()
	if altra._collezione_in_corso.size() != 2:
		errori.append("indirizzi: chieste carte che non servono più")
	altra._collezione_finita(HTTPRequest.RESULT_SUCCESS, 400, PackedStringArray(), PackedByteArray())
	if altra._prossime().size() != 1 or not altra._fallite.is_empty():
		errori.append("indirizzi: una richiesta rifiutata non si divide")
	altra.free()
	Illustrazioni.attive = erano_attive
	return errori


## Commander: zone di comando disegnate per tutti e due, comandante lanciato dal client, tassa salita.
func _verifica_commander() -> Array:
	if not tavolo.stato.e_commander():
		return []
	var errori: Array = []
	for g in tavolo.stato.giocatori():
		if not tavolo.campo._comando_visto.has(g):
			errori.append("zona di comando mai disegnata per il giocatore %d" % g)
	if int(tavolo._pilota.conteggi["comandante"]) == 0:
		errori.append("il pilota non ha mai lanciato il comandante dalla zona di comando")
	elif tavolo.campo._tassa_vista < 2:
		errori.append("comandante lanciato ma la tassa mostrata non è mai salita (massimo %d)" % tavolo.campo._tassa_vista)
	return errori


## Tavolo a più giocatori: il pilota ha scelto chi attaccare toccando un ritratto; Forge deve averlo
## accettato, il combattimento deve mostrare l'attacco verso quel giocatore e gli anelli devono essersi visti.
func _verifica_attacchi_a_piu() -> Array:
	var errori: Array = []
	var chiesti: Dictionary = tavolo._pilota.difensori_chiesti
	if tavolo._pilota.conteggi["attacchi"] > 0 and tavolo.ritratti._anelli_di_attacco == 0:
		errori.append("dichiarando gli attacchi non si è mai visto l'anello sugli avversari attaccabili")
	if not tavolo._pilota.due_clic.is_empty() and tavolo.prova._due_clic_riusciti.is_empty():
		errori.append("attacco in due clic (creatura, poi avversario) mai riuscito: provate %s" % str(tavolo._pilota.due_clic))
	if not tavolo._pilota.spostamenti.is_empty() and tavolo.prova._spostamenti_riusciti.is_empty():
		errori.append("il clic su un altro avversario non ha mai spostato l'attacco: provati %s" % str(tavolo._pilota.spostamenti))
	if chiesti.is_empty():
		return errori
	var accettati := false
	var visti := false
	for g in chiesti:
		accettati = accettati or tavolo._pilota.difensori_attaccati.has(g)
		visti = visti or tavolo.prova._difensori_miei.has(g)
	if not accettati:
		errori.append("Forge non ha mai accettato l'avversario scelto toccando il ritratto (chiesti %s)" % str(chiesti.keys()))
	elif not visti:
		errori.append("nessun attacco verso l'avversario scelto nel combattimento (chiesti %s, visti %s)" % [
				str(chiesti.keys()), str(tavolo.prova._difensori_miei.keys())])
	return errori


## Prova del 17/12/2026: Esc apre e chiude il menu di pausa con tasti e clic veri, e lascia la precedenza
## alla cronistoria grande. «Menu principale» ed «Esci dal gioco» non si premono: chiuderebbero la prova.
func _verifica_menu_pausa() -> Array:
	var errori: Array = []
	tavolo.storia._apri_cronistoria()
	await tavolo.prova._tasto_vero(KEY_ESCAPE)
	if tavolo.storia._cronistoria_grande != null or tavolo.schermate._pausa != null:
		errori.append("menu di pausa: con la cronistoria grande aperta Esc non la chiude o apre il menu")
	await tavolo.prova._tasto_vero(KEY_ESCAPE)
	if tavolo.schermate._pausa == null:
		return errori + ["menu di pausa: Esc non lo apre"]
	for v in ["Torna a giocare", "Menu principale", "Esci dal gioco"]:
		if tavolo.schermate._pausa.voce(v) == null:
			errori.append("menu di pausa: manca «%s»" % v)
	if tavolo._cartella_foto != "":
		await tavolo.prova._scatta("menu-pausa.png")
	await tavolo.prova._tasto_vero(KEY_SPACE)
	if tavolo.schermate._pausa == null:
		errori.append("menu di pausa: la barra spaziatrice lo chiude o arriva al tavolo")
	var pieno := Schermo.pieno
	await tavolo.prova._tasto_vero(KEY_F11)
	if Schermo.pieno == pieno or tavolo.schermate._pausa == null:
		errori.append("schermo intero: F11 in partita non lo cambia o chiude il menu di pausa")
	await tavolo.prova._tasto_vero(KEY_F11)
	await tavolo.prova._tasto_vero(KEY_ESCAPE)
	if tavolo.schermate._pausa != null:
		errori.append("menu di pausa: Esc non lo chiude")
	await tavolo.prova._tasto_vero(KEY_ESCAPE)
	if tavolo.schermate._pausa == null:
		return errori + ["menu di pausa: Esc non lo riapre"]
	await tavolo.prova._clic_vero(tavolo.schermate._pausa.voce("Torna a giocare"))
	if tavolo.schermate._pausa != null:
		errori.append("menu di pausa: «Torna a giocare» non lo chiude")
	errori.append_array(await _verifica_pulsante_menu())
	return errori


## Tavolo 3D (Issue #114): il pulsante «Menu» in alto a sinistra apre lo stesso menu di pausa, con le tre regolazioni
## che prima stavano in alto (Animazioni, Suoni, Priorità). Tre clic su «Suoni» fanno il giro delle tre scelte e
## tornano a quella di partenza, quindi la prova non cambia niente.
func _verifica_pulsante_menu() -> Array:
	if not tavolo._pulsante_menu.is_visible_in_tree():
		return ["tavolo 3D: il pulsante «Menu» non si vede"]
	await tavolo.prova._clic_vero(tavolo._pulsante_menu)
	if tavolo.schermate._pausa == null:
		return ["tavolo 3D: il pulsante «Menu» non apre il menu di pausa"]
	var errori: Array = []
	for v in ["Animazioni", "Suoni", "Priorità"]:
		if tavolo.schermate._pausa.voce(v) == null:
			errori.append("tavolo 3D: nel menu di pausa manca la regolazione «%s»" % v)
	var suoni := tavolo.schermate._pausa.voce("Suoni")
	if suoni != null:
		var prima := suoni.text
		await tavolo.prova._clic_vero(suoni)
		if suoni.text == prima or suoni.text != SchermateTavolo._scritta_suoni():
			errori.append("tavolo 3D: «%s» nel menu di pausa non cambia i suoni" % prima)
		await tavolo.prova._clic_vero(suoni)
		await tavolo.prova._clic_vero(suoni)
		if suoni.text != prima:
			errori.append("tavolo 3D: tre clic su «Suoni» non tornano a «%s»" % prima)
	if tavolo._cartella_foto != "":
		await tavolo.prova._scatta("menu-pausa-3d.png")
	await tavolo.prova._clic_vero(tavolo.schermate._pausa.voce("Torna a giocare"))
	if tavolo.schermate._pausa != null:
		errori.append("tavolo 3D: «Torna a giocare» non chiude il menu aperto da «Menu»")
	return errori


## Prova del 15/12/2026: la cronistoria si è riempita con la partita vera; riquadro «ti ha preso di mira»,
## avviso del combattimento saltato e cronistoria grande si disegnano e si chiudono (con dati veri della partita,
## perché nelle partite della CI le IA possono non prendere mai di mira il pilota).
func _verifica_cronistoria() -> Array:
	var errori: Array = []
	var io := tavolo.stato.io()
	var voci := tavolo._cronistoria.voci
	if voci.is_empty():
		return ["cronistoria vuota a fine partita"]
	# Seconda partita a 4 sul tavolo 3D (19/12/2026, 72 turni): le righe del pilota, eliminato presto, erano già
	# uscite dalla cronistoria (tiene le ultime 600 voci). Conta ogni riga aggiunta, anche quelle uscite.
	for k in ["gioca", "lancia"]:
		if not tavolo._cronistoria.verbi_visti.has("%d %s" % [io, k]):
			errori.append("cronistoria: nessuna riga «%s» del pilota" % k)
	if TestiTavolo.testo_voce({"testo": "lancia Despark su Lathliss"}, true) != "lanci Despark su Lathliss":
		errori.append("cronistoria: il verbo non passa alla seconda persona")
	# Riquadro con una carta vera di un avversario contro una tua carta vera
	var fonte := -1
	var bersaglio := -1
	for g in tavolo.stato.giocatori():
		for zona in VoliTavolo.ZONE:
			for c in tavolo.stato.zona(g, zona):
				if tavolo.stato.stato_carta(c).is_empty():
					continue
				if g == io and bersaglio < 0:
					bersaglio = c
				elif g != io and fonte < 0:
					fonte = c
	# Pilota eliminato a più giocatori: Forge toglie le sue carte dalla partita (prima CI della 0.7.0-alpha.21).
	# Per provare il disegno del riquadro basta un'altra carta scoperta come bersaglio.
	if bersaglio < 0 and fonte >= 0:
		for g in tavolo.stato.giocatori():
			for zona in VoliTavolo.ZONE:
				for c in tavolo.stato.zona(g, zona):
					if bersaglio < 0 and c != fonte and not tavolo.stato.stato_carta(c).is_empty():
						bersaglio = c
	if fonte < 0 or bersaglio < 0:
		return errori + ["cronistoria: niente carte scoperte per provare il riquadro"]
	# Prova del 19/12/2026: a fine partita può esserci ancora un riquadro vero da leggere («1 di 2»): OK chiudeva
	# quello e il riquadro della prova restava. Quelli veri si mettono da parte e tornano dopo la prova.
	# Lo stesso per un messaggio di Forge arrivato negli ultimi secondi: sta allo stesso posto dell'avviso del combattimento
	# saltato e viene prima, quindi l'avviso della prova non si disegnava (CI del 25/12/2026, partita online)
	var messaggio_vero := tavolo._ultimo_avviso
	tavolo._ultimo_avviso = ""
	var veri: Array = tavolo._cronistoria.riquadri.duplicate()
	tavolo._cronistoria.riquadri.clear()
	tavolo._cronistoria.riquadri.append({"pila": -1, "fonte": fonte, "chi": TestiTavolo._numero(tavolo.stato.carta(fonte).get("Controller"), -1),
		"verbo": "lancia", "carte": [bersaglio], "te": true,
		"zone": {bersaglio: "Battlefield"}, "vita": TestiTavolo._numero(tavolo.stato.giocatore(io).get("Life")) + 3, "descrizione": ""})
	tavolo._cronistoria._avvisa_attacco(tavolo._giro(), "Blor the Impervious non può attaccare IA 3 (Promise of Loyalty).", false)
	var prima := tavolo.storia._riquadri_disegnati
	var avvisi_prima := tavolo.storia._avvisi_combattimento_disegnati
	# Un messaggio di Forge arrivato negli ultimi secondi (nell'online, chi lascia la partita) sta nello stesso posto e viene
	# prima: qui si prova l'altro (Verifica della PR #188, 25/12/2026)
	tavolo._avviso_fino = 0
	tavolo._ridisegna()
	tavolo.storia._riquadro_bersaglio()
	if tavolo.storia._riquadri_disegnati == prima:
		errori.append("riquadro «ti ha preso di mira» non disegnato")
	if tavolo.storia._avvisi_combattimento_disegnati == avvisi_prima:
		errori.append("avviso del combattimento saltato non disegnato")
	if not tavolo._livello.find_children("*", "Label", true, false).any(func(l: Node) -> bool: return (l as Label).text.contains("ha preso di mira")):
		errori.append("riquadro senza il titolo «ha preso di mira»")
	if tavolo.prova._conta_pulsanti("OK") < 1:
		errori.append("riquadro senza il pulsante OK")
	if tavolo._cartella_foto != "":
		await tavolo.prova._scatta("riquadro-bersaglio.png")
	tavolo.storia._chiudi_riquadro()
	if not tavolo._cronistoria.riquadri.is_empty():
		errori.append("OK non ha chiuso il riquadro")
	tavolo._cronistoria.riquadri.append_array(veri)
	tavolo._ultimo_avviso = messaggio_vero
	# Prova del 16/12/2026 (Spinerock Knoll): un'abilità che adesso non farebbe nulla si dice anche al centro
	var prompt_prima := tavolo.stato.prompt
	var pulsanti_prima := tavolo.stato.pulsanti
	tavolo.stato.prompt = {"testo": "Spinerock Knoll - Paga il costo in mana: {R}", "pagamento": {"tipo": "abilita",
		"condizione": "{R}, {T}: You may play the exiled card without paying its mana cost if an opponent was dealt 7 or more damage this turn"}}
	tavolo.stato.pulsanti = {"ok": {"testo": "Auto", "attivo": true}, "annulla": {"testo": "Annulla", "attivo": true}, "evidenziato": "ok"}
	tavolo._ridisegna()
	var condizioni_prima := tavolo.storia._avvisi_condizione_disegnati
	tavolo.storia._riquadro_area = Rect2()  # il riquadro del bersaglio è appena stato chiuso
	tavolo.storia._avviso_condizione_al_centro(true)
	if tavolo.storia._avvisi_condizione_disegnati == condizioni_prima:
		errori.append("avviso «Adesso non farà nulla» al centro non disegnato")
	elif tavolo.prova._conta_pulsanti("Lascia stare") < 1 or tavolo.prova._conta_pulsanti("Paga lo stesso") < 1:
		errori.append("avviso al centro senza «Lascia stare» o «Paga lo stesso»")
	if tavolo._cartella_foto != "":
		await tavolo.prova._scatta("avviso-condizione.png")
	tavolo.stato.prompt = prompt_prima
	tavolo.stato.pulsanti = pulsanti_prima
	tavolo.storia._apri_cronistoria()
	await tavolo.get_tree().process_frame
	await tavolo.get_tree().process_frame
	if tavolo.storia._righe_grandi == null or tavolo.storia._righe_grandi.get_child_count() < voci.size():
		errori.append("cronistoria grande: righe %d per %d voci" % [
			-1 if tavolo.storia._righe_grandi == null else tavolo.storia._righe_grandi.get_child_count(), voci.size()])
	elif tavolo.storia._scorri_grande.get_v_scroll_bar().max_value > tavolo.storia._scorri_grande.size.y \
			and tavolo.storia._scorri_grande.scroll_vertical < tavolo.storia._scorri_grande.get_v_scroll_bar().max_value - tavolo.storia._scorri_grande.size.y - 30:
		errori.append("cronistoria grande: non parte dall'ultima azione (scorrimento %d di %d)" % [
			tavolo.storia._scorri_grande.scroll_vertical, tavolo.storia._scorri_grande.get_v_scroll_bar().max_value])
	if tavolo._cartella_foto != "":
		await tavolo.prova._scatta("cronistoria-grande.png")
	tavolo.storia._chiudi_cronistoria()
	return errori


## Prova del 08/12/2026: testo intero nella carta ingrandita e carte attaccate dietro il loro ospite.
func _verifica_attaccate_e_testo() -> Array:
	var errori: Array = []
	var t := CartaVista.testo_regole({"OracleText": "Choose one —\r\n\r\n• Abrade deals 3 damage to target creature.\r\n\r\n• Destroy target artifact."})
	if t != "Choose one —\n• Abrade deals 3 damage to target creature.\n• Destroy target artifact.":
		errori.append("testo della carta ingrandita: %s" % t.c_escape())
	# Testo lungo: deve stare tutto dentro la carta (si accorcia l'illustrazione, poi il carattere)
	for lungo in ["Trample\nWhenever Wyleth, Soul of Steel attacks, draw a card for each Aura and Equipment attached to it.",
			"Flying, vigilance, trample. " + "Whenever this creature attacks, draw a card for each Aura and Equipment you control. ".repeat(6)]:
		errori.append_array(await _verifica_testo_ingrandito(lungo))
	# Carte attaccate: dietro l'ospite (prima nell'elenco) e spostate a destra
	var vecchie := tavolo.campo._attaccate.duplicate(true)
	tavolo.campo._attaccate = {900001: [900002, 900003]}
	var posti := tavolo.campo._metti_attaccate([[900001, Vector2(500, 474), CartaVista.GRANDE]])
	tavolo.campo._attaccate = vecchie
	if posti.size() != 3 or int(posti[2][0]) != 900001:
		errori.append("carte attaccate: ordine di disegno sbagliato %s" % str(posti))
	elif not (posti[0][1].x > posti[1][1].x and posti[1][1].x > 500.0):
		errori.append("carte attaccate: non spuntano a destra dell'ospite %s" % str(posti))
	if not CampoTavolo._in_seconda_fila({"Type": "Legendary Artifact"}) or CampoTavolo._in_seconda_fila({"Type": "Artifact Creature - Golem"}) \
			or not CampoTavolo._in_seconda_fila({"Type": "Enchantment - Aura"}) or CampoTavolo._in_seconda_fila({"Type": "Legendary Planeswalker - Chandra"}):
		errori.append("fila dietro: tipi di carta divisi male")
	return errori


func _verifica_testo_ingrandito(lungo: String) -> Array:
	var errori: Array = []
	var d := CartaVista.dettaglio({"Name": "Prova", "Type": "Legendary Creature", "OracleText": lungo, "Power": 2, "Toughness": 2})
	tavolo.add_child(d)
	await tavolo.get_tree().process_frame
	var trovato := false
	for figlio in d.get_children():
		if figlio is Label and String(figlio.text) == CartaVista.testo_regole({"OracleText": lungo}):
			trovato = true
			if figlio.get_line_count() > figlio.get_visible_line_count() or figlio.position.y + figlio.size.y > CartaVista.DETTAGLIO.y:
				errori.append("testo fuori dalla carta ingrandita: %d righe, ne stanno %d («%s…»)" % [figlio.get_line_count(), figlio.get_visible_line_count(), lungo.left(30)])
	if not trovato:
		errori.append("testo della carta ingrandita non trovato")
	d.queue_free()
	return errori


## Prova del 08/12/2026: «Poni 1 carta» al singolare e forza 0 visibile (Forge non manda i valori a 0).
func _verifica_testi_e_forza() -> Array:
	var errori: Array = []
	var prove := {"Poni 1 carte in fondo al tuo grimorio": "Poni 1 carta in fondo al tuo grimorio",
			"Poni 11 carte in fondo": "Poni 11 carte in fondo", "Scarta 2 carte": "Scarta 2 carte",
			"Scegli 1 carte. Pesca 1 carte": "Scegli 1 carta. Pesca 1 carta"}
	for prima in prove:
		if TestiTavolo.testo_forge(prima) != prove[prima]:
			errori.append("testo di Forge corretto male: «%s» diventa «%s»" % [prima, TestiTavolo.testo_forge(prima)])
	var descrizioni := {
		"Poggio Spina Rocciosa (85)\n - \nScegli la carta o le carte da mettere in esilio": ["Poggio Spina Rocciosa", "Scegli la carta o le carte da mettere in esilio"],
		"Lightning Bolt (12) - Seleziona i bersagli": ["Lightning Bolt", "Seleziona i bersagli"],
		"Miara, Thorn of the Glade (12) -\nPaga il costo in mana: {1}": ["Miara, Thorn of the Glade", "Paga il costo in mana: {1}"],
		"Volcanic Offering (7) - Volcanic Offering deals 7 damage. [Cambio di zona: Volcanic Offering]\nSelect target creature\nParent Targeted:[Mobilized District (9)]":
			["Volcanic Offering", "Volcanic Offering deals 7 damage.\nSelect target creature"],
		"Scegli 1 carte da scartare.": ["", "Scegli 1 carta da scartare."],
		"Lathliss, Dragon Queen: If a commander is in a graveyard or in exile and that card was put into that zone since the last time state-based actions were checked, its owner may put it into the command zone.":
			["Lathliss, Dragon Queen", "Il tuo comandante è finito nel cimitero o in esilio. Vuoi rimetterlo nella zona di comando? Da lì potrai lanciarlo di nuovo, pagando 2 in più per ogni volta che l'hai già lanciato."]}
	for prima in descrizioni:
		var d := TestiTavolo.descrizione_forge(prima, 0)
		if [d["titolo"], d["corpo"]] != descrizioni[prima]:
			errori.append("descrizione di Forge divisa male: «%s» diventa %s" % [prima.c_escape(), d])
	# Vocale del beta tester (23/12/2026): se si sceglie nella pila la richiesta lo dice
	var dove := "Clicca nella pila, al centro del tavolo: ciò che puoi scegliere ha il contorno rosa."
	for caso in [["Select target card", true, false, dove], ["Choose target ability", true, false, "Choose target ability\n" + dove],
			["Select target creature or card", true, true, "Select target creature or card\nLe scelte valide hanno il contorno rosa, sul tavolo e nella pila."],
			["Select target creature", false, true, "Select target creature\nLe scelte valide hanno il contorno rosa."]]:
		var scritta := TestiTavolo.con_dove_scegliere(caso[0], caso[1], caso[2])
		if scritta != caso[3]:
			errori.append("dove si sceglie, scritto male: «%s» diventa «%s»" % [caso[0], scritta])
	# Parere del beta tester (27/12/2026): lo scarto di fine turno conta quante carte mancano ancora
	var fine_turno := "Sottofase di cancellazione\nScegli %s da scartare: a fine turno puoi tenere in mano al massimo 7 carte."
	for caso in [["22 carte", 0, "Scarta 22 carte"], ["22 carte", 5, "Scarta ancora 17 carte"], ["2 carte", 1, "Scarta ancora 1 carta"],
			["1 carta", 0, "Scarta 1 carta"]]:
		var scarto := TestiTavolo.scarto_fine_turno(fine_turno % caso[0], caso[1])
		if scarto != {"titolo": caso[2], "corpo": "A fine turno puoi tenerne al massimo 7."}:
			errori.append("scarto di fine turno scritto male: %s diventa %s" % [caso, scarto])
	if not TestiTavolo.scarto_fine_turno("Scegli 1 carta da scartare.", 0).is_empty():
		errori.append("lo scarto per un effetto è preso per quello di fine turno")
	# Ordine del Monarca: testo comune sopra una volta, righe senza numeri interni
	var monarca := "Whenever a creature deals combat damage to you, its controller becomes the monarch."
	var ordine := TestiTavolo.testi_ordine([monarca + " [Fonte del danno: Mostruosità Ammuffita (154), Danneggiato: Giocatore, Quantità: 5]",
			monarca + " [Fonte del danno: Titania, Potenza della Natura (189), Danneggiato: Giocatore, Quantità: 6]"],
			func(c: int) -> String: return "IA 1" if c == 154 else "IA 3")
	if ordine["righe"] != ["IA 1 diventa il Monarca: Mostruosità Ammuffita ti ha inflitto 5 danni",
			"IA 3 diventa il Monarca: Titania, Potenza della Natura ti ha inflitto 6 danni"] \
			or not String(ordine["comune"]).contains("diventa il Monarca"):
		errori.append("ordine del Monarca scritto male: %s" % ordine)
	if TestiTavolo.testi_ordine(["Pesca una carta (12).", "Guadagni 2 punti vita."], func(_c: int) -> String: return "")["righe"] \
			!= ["Pesca una carta.", "Guadagni 2 punti vita."]:
		errori.append("ordine con testi diversi scritto male")
	# Zona di comando: monarca ed effetti diventano segnalini con nomi italiani, senza numeri né «'s Effect»
	var effetti := {"The Monarch": "Monarca", "Dragonhawk, Fate's Tempest (21)'s Effect": "Effetto"}
	for nome in effetti:
		var e := TestiTavolo.descrizione_effetto({"Name": nome, "OracleText": "Testo"})
		if e.get("nome") != effetti[nome] or String(e.get("spiegazione")).contains("(21)") or String(e.get("spiegazione")).contains("'s Effect"):
			errori.append("segnalino della zona di comando sbagliato per «%s»: %s" % [nome, e])
	# Giri: a 4 con un eliminato (il 3 salta); collegati a partita iniziata, turno diviso i giocatori in vita
	var visti := {1: 10, 2: 11, 3: 12, 4: 13, 5: 10, 6: 11, 7: 13, 8: 10, 9: 11}
	for coppia in [[1, 1], [4, 1], [5, 2], [7, 2], [8, 3], [9, 3]]:
		if Tavolo.giro_da(visti, coppia[0], 3) != coppia[1]:
			errori.append("giro sbagliato al turno %d: %d invece di %d" % [coppia[0], Tavolo.giro_da(visti, coppia[0], 3), coppia[1]])
	if Tavolo.giro_da({}, 11, 4) != 3 or Tavolo.giro_da({}, 0, 4) != 0:
		errori.append("giro sbagliato senza il primo turno")
	var segni := TestiTavolo.testi_segnalini({"P1P1": 3, "GOLD": 2, "MANABOOST": 1, "TIME": 0})
	var dal_ponte := TestiTavolo.testi_segnalini(["P1P1", "GOLD", "P1P1", "GOLD", "MANABOOST", "P1P1"])
	if segni != ["Oro 2", "Manaboost 1", "+3/+3"] or dal_ponte != segni:
		errori.append("segnalini scritti male: %s, %s" % [str(segni), str(dal_ponte)])
	# +1/+1 e −1/−1 si sommano; se si annullano non resta niente
	for prova in [[["M1M1"], ["−1/−1"]], [["P1P1", "P1P1", "M1M1"], ["+1/+1"]], [["P1P1", "M1M1", "CHARGE", "CHARGE"], ["Carica 2"]]]:
		if TestiTavolo.testi_segnalini(prova[0]) != prova[1]:
			errori.append("segnalini +1/+1 e −1/−1 sommati male: %s diventa %s" % [str(prova[0]), str(TestiTavolo.testi_segnalini(prova[0]))])
	# Valori che non sono testo (segnalini-abilità come oggetto, null, numeri) non devono fermare il disegno
	var misti := TestiTavolo.testi_segnalini(["P1P1", null, 3, {"keyword": {"original": "Vigilance"}}, &"GOLD", []])
	if misti != ["Oro 1", "+1/+1", "Vigilance 1"]:
		errori.append("segnalini con valori non di testo letti male: %s" % str(misti))
	# X di Magmaquake (prova sulla 0.7.0-alpha.18): massimo di X già senza {R}{R}, e oltre non si conferma
	var magma := {"colore": "", "puoi": 9, "riserva": 0, "effetto": "", "fisso": "{R}{R}"}
	var righe_magma := TestiTavolo.righe_mana(magma, 11)
	if not String(righe_magma["disponibile"]).contains("X può valere al massimo 9 (paghi anche {R}{R})") \
			or not righe_magma["troppo"] or TestiTavolo.numero_pagabile(magma, 11) or not TestiTavolo.numero_pagabile(magma, 9) \
			or not TestiTavolo.numero_pagabile({}, 50) or String(TestiTavolo.righe_mana(magma, 4)["scelta"]) != "Paghi X = 4 più {R}{R}.":
		errori.append("scelta di X di una magia spiegata male: %s" % str(righe_magma))
	# Attacco di un'IA (prova sulla 0.7.0-alpha.18): il riquadro dice che i bloccanti si scelgono dopo «OK»
	var attacco := TestiTavolo.attacco_contro_di_me("COMBAT_DECLARE_ATTACKERS", true, 0, 2, "IA 2", "OK")
	if not String(attacco.get("corpo", "")).contains("creature che bloccheranno") or attacco.get("titolo") != "IA 2 ti attacca" \
			or not TestiTavolo.attacco_contro_di_me("COMBAT_DECLARE_ATTACKERS", false, 0, 2, "IA 2", "OK").is_empty() \
			or not TestiTavolo.attacco_contro_di_me("COMBAT_DECLARE_ATTACKERS", true, 1, 2, "IA 2", "OK").is_empty() \
			or not TestiTavolo.attacco_contro_di_me("COMBAT_DECLARE_ATTACKERS", true, 0, 0, "IA 2", "OK").is_empty() \
			or not TestiTavolo.attacco_contro_di_me("MAIN1", true, 0, 2, "IA 2", "OK").is_empty():
		errori.append("attacco di un'IA spiegato male: %s" % str(attacco))
	# Pulsanti che dicono che cosa fanno (prova sulla 0.7.0-alpha.20): Hellkite Charger, Spinerock Knoll, blocchi, attacchi
	var casi_pulsanti := [
		["Auto", "Annulla", {"pagamento": {"tipo": "effetto"}}, "Paga in automatico", "Non pagare"],
		["Auto", "Annulla", {"pagamento": {"tipo": "magia"}}, "Paga in automatico", "Annulla il lancio"],
		["Auto", "Annulla", {"pagamento": {"tipo": "abilita"}}, "Paga in automatico", "Annulla l'attivazione"],
		["Auto", "Annulla", {"pagamento": {"tipo": "abilita", "condizione": "{R}, {T}: You may play"}}, "Paga in automatico", "Lascia stare"],
		["Auto", "Annulla", {}, "Paga in automatico", "Annulla"],
		["OK", "Annulla", {"blocchi": true}, "Non bloccare", "Annulla"],
		["OK", "Annulla", {"blocchi": true, "miei_bloccanti": 1}, "Blocca", "Annulla"],
		["OK", "Alpha Strike", {"attacco": true}, "Non attaccare", "Attacca con tutte"],
		["OK", "Ritira", {"attacco": true, "miei_attaccanti": 2}, "Attacca", "Ritira tutte"],
		["OK", "Concludi il turno", {"priorita": true, "attacco_contro": true}, "Vai ai blocchi", "Concludi il turno"],
		["OK", "Concludi il turno", {"priorita": true, "pila": 2}, "Risolvi", "Concludi il turno"],
		["OK", "Concludi il turno", {"priorita": true, "prossimo": "Fine turno"}, "Fine turno", ""],
		["OK", "Concludi il turno", {"priorita": true, "prossimo": "Vai all'attacco"}, "Vai all'attacco", "Concludi senza attaccare"],
		["OK", "Annulla", {"annullare": "effetto", "testo": "Scegli 1 carta da scartare."}, "OK", "Non scartare"],
		["OK", "Annulla", {"annullare": "effetto", "testo": "Scegli una carta"}, "OK", "Salta"],
		["OK", "Annulla", {"annullare": "magia", "testo": "Scegli 1 carta da scartare."}, "OK", "Annulla il lancio"],
		["OK", "Concludi il turno", {"priorita": true}, "Avanti", "Concludi il turno"],
		["Tieni", "Mulligan", {}, "Tieni", "Mulligan"],
		["OK", "Annulla", {}, "OK", "Annulla"],
	]
	for caso in casi_pulsanti:
		var e := TestiTavolo.etichette_pulsanti(caso[0], caso[1], caso[2])
		if e["ok"] != caso[3] or e["annulla"] != caso[4]:
			errori.append("pulsanti «%s»/«%s» con %s: «%s»/«%s», attesi «%s»/«%s»" % [caso[0], caso[1], str(caso[2]),
					e["ok"], e["annulla"], caso[3], caso[4]])
	var casi_passi := [["MAIN1", true, true, false, "Vai all'attacco"], ["MAIN1", true, false, false, "Avanti"],
		["MAIN1", false, true, false, "Avanti"], ["COMBAT_DECLARE_ATTACKERS", true, true, true, "Vai ai blocchi"],
		["COMBAT_DECLARE_BLOCKERS", false, false, true, "Vai ai danni"], ["MAIN2", true, true, false, "Fine turno"],
		["MAIN2", false, false, false, "Avanti"], ["UPKEEP", true, true, false, "Avanti"]]
	for caso in casi_passi:
		if TestiTavolo.prossimo_passo(caso[0], caso[1], caso[2], caso[3]) != caso[4]:
			errori.append("prossimo passo sbagliato: %s" % str(caso))
	var inizio := "IA comincia.\nGiocatore, giochi per 2º.\n\nVuoi tenere la mano?"
	if TestiTavolo.testo_inizio(inizio, "Giocatore", 2) != "IA comincia.\n\nVuoi tenere la mano?" \
			or TestiTavolo.testo_inizio(inizio, "Giocatore", 4) != "IA comincia.\nGiochi per 2º.\n\nVuoi tenere la mano?":
		errori.append("domanda della mano iniziale scritta male")
	if TestiTavolo.frase_conferma("Non bloccare") != "Se non vuoi bloccare premi «Non bloccare»." \
			or not TestiTavolo.avviso_senza_mana("Paga in automatico", "Non pagare").contains("premi «Non pagare»") \
			or not TestiTavolo.avviso_condizione("{R}, {T}: x", "Lascia stare").contains("non succederà nulla"):
		errori.append("frasi dei pulsanti scritte male")
	# I nomi lunghi sulle carte del piano: due righe intere, senza puntini né parole spezzate (alla misura delle
	# terre, delle creature a più giocatori e del comandante nella sua cornice)
	for nome: String in ["Lathril, Blade of the Elves", "Thrummingbird", "Dragonspeaker Shaman", "Temple of Enlightenment",
			"Commodore Guff", "Leori, Sparktouched Hunter"]:
		for largo: float in [36.0, 48.0, 56.0]:
			var n := CartaVista.nome_3d(nome, largo, 11)
			var entra: bool = largo > 36.0 or nome not in ["Thrummingbird", "Dragonspeaker Shaman", "Temple of Enlightenment"]
			if entra and CartaVista.righe_nome(n[0], largo, n[1]) == 0:
				errori.append("il nome «%s» non sta su una carta larga %d: «%s» a %d" % [nome, largo, n[0], n[1]])
			if not nome.begins_with(n[0]) or (n[0] != nome and not nome.contains(",")):
				errori.append("il nome «%s» sulla carta è diventato «%s»" % [nome, n[0]])
	# Issue #152: la richiesta non sale mai fino alle carte dell'avversario di destra; si accorcia l'effetto della carta
	var fine_dx := Piano3D.sullo_schermo(CampoTavolo.RIQUADRO_3D_DX.end).y
	if AzioniTavolo.RICHIESTA_3D.end.y - AzioniTavolo.RICHIESTA_3D_MASSIMA < fine_dx:
		errori.append("il riquadro della richiesta può arrivare sulle carte dell'avversario di destra")
	var effetto := "Return target creature card from your graveyard to the battlefield. ".repeat(6).strip_edges()
	var domanda := "Paga il costo in mana: {4}{B}\n" + TestiTavolo.avviso_senza_mana("Paga in automatico", "Annulla il lancio")
	var accorciato := TestiTavolo.accorcia(effetto + "\n" + domanda, effetto, 317.0, 90.0)
	if TestiTavolo.alto_richiesta(accorciato, 317.0) > 90.0 or not accorciato.ends_with("…\n" + domanda):
		errori.append("richiesta lunga accorciata male: «%s»" % accorciato)
	for lungo: String in [effetto.repeat(3), "\n".join([effetto, effetto, effetto, effetto])]:
		if TestiTavolo.alto_richiesta(TestiTavolo.accorcia(lungo, "", 317.0, 90.0), 317.0) > 90.0:
			errori.append("richiesta lunga ancora troppo alta: «%s»" % lungo.left(60))
	if TestiTavolo.accorcia(domanda, "", 317.0, 90.0) != domanda:
		errori.append("richiesta corta accorciata senza motivo")
	var strategia := {"Name": "Stolen Strategy", "Type": "Enchantment", "OracleText": "At the beginning of your upkeep, exile the top card of each opponent's library.\nUntil end of turn, you may cast spells from among those exiled cards."}
	var innesco := "At the beginning of your upkeep, exile the top card of each opponent's library. Until end of turn, you may cast spells from among those exiled cards."
	if not TestiTavolo.gia_sulla_carta(innesco, strategia) or TestiTavolo.gia_sulla_carta("Draw a card.", strategia) \
			or TestiTavolo.gia_sulla_carta(innesco, {}):
		errori.append("suggerimento della pila: ripete il testo della carta o nasconde quello che non c'è scritto")
	for riga in TestiTavolo.a_capo(innesco).split("\n"):
		if riga.length() > TestiTavolo.SUGGERIMENTO_LARGO:
			errori.append("suggerimento troppo largo: «%s»" % riga)
	if TestiTavolo.a_capo(innesco).replace("\n", " ") != innesco:
		errori.append("suggerimento andato a capo perdendo parole")
	var priorita := TestiTavolo.descrizione_forge("Priorità: Giocatore\nTurno: 11 (IA 2)\nFase: Mantenimento\nPila: Vuoto", 0)
	if priorita != {"titolo": "Tocca a te", "corpo": ""}:
		errori.append("il riepilogo tecnico della priorità resta nella descrizione")
	var polygoyf := {"Name": "Polygoyf", "Type": "Creature - Lhurgoyf", "Toughness": 1}
	if not CartaVista.ha_forza(polygoyf) or CartaVista.ha_forza({"Name": "Sol Ring", "Type": "Artifact"}):
		errori.append("forza e costituzione: creature e non creature divise male")
	for vista in [CartaVista.fronte(polygoyf, false), CartaVista.dettaglio(polygoyf)]:
		if not tavolo.prova._contiene_testo(vista, "0/1"):
			errori.append("Polygoyf senza «0/1» (forza 0 non mostrata)")
		vista.free()
	return errori


## Difetti della prova a 4 del 13/12/2026, con dati inventati: zoom sulle carte tappate, carta «in pagamento»
## rimasta nella pila, fila degli attaccanti, danno scritto in parole, testo delle radiazioni.
func _verifica_prova_a_4() -> Array:
	var errori: Array = []
	# Zoom: una carta tappata (girata di 90 gradi attorno al centro) è sotto il mouse anche dove sporge
	var c := Control.new()
	c.size = CampoTavolo.MEDIA
	c.position = Vector2(300, 300)
	c.pivot_offset = CampoTavolo.MEDIA / 2.0
	c.rotation_degrees = 90
	tavolo.add_child(c)
	var sporge := Vector2(300, 300) + CampoTavolo.MEDIA / 2.0 + Vector2(-CampoTavolo.MEDIA.y / 2.0 + 4.0, 0)
	if not ZoomTavolo.contiene_punto(c, sporge) or ZoomTavolo.contiene_punto(c, Vector2(300 + 2, 300 + 2)):
		errori.append("zoom: la carta tappata non è riconosciuta dove sporge (o lo è dove non c'è)")
	c.free()
	# Zoom durante una scelta (Gadrak, 13/12/2026 sera): mai sopra un bersaglio valido, se c'è un posto libero
	var dz := CartaVista.DETTAGLIO
	var posti_zoom: Array = [ZoomTavolo.POSTO_DETTAGLIO, Vector2(40, Tavolo.ALTEZZA - dz.y - 8), Vector2(Tavolo.LARGHEZZA - dz.x - 14, 110)]
	var bersaglio := Rect2(Vector2(200, 130), CampoTavolo.MEDIA)
	var scelto := ZoomTavolo.posto_libero(posti_zoom, [bersaglio], dz)
	if Rect2(scelto, dz).intersects(bersaglio) or scelto == ZoomTavolo.POSTO_DETTAGLIO:
		errori.append("zoom: copre il bersaglio valido in alto a sinistra (posto %s)" % str(scelto))
	if ZoomTavolo.posto_libero(posti_zoom, [], dz) != ZoomTavolo.POSTO_DETTAGLIO:
		errori.append("zoom: senza scelte non resta al suo posto in alto a sinistra")
	# Tutti i posti coperti: quello che copre meno
	var piccolo := Rect2(posti_zoom[1] + Vector2(10, 10), Vector2(20, 20))
	var ovunque: Array = [Rect2(posti_zoom[0], dz), piccolo, Rect2(posti_zoom[2], dz)]
	if ZoomTavolo.posto_libero(posti_zoom, ovunque, dz) != posti_zoom[1]:
		errori.append("zoom: con tutti i posti coperti non sceglie quello che copre meno")
	# Zoom fuori dalle scelte (prova sulla 0.7.0-alpha.18): mai sopra le carte di IA 1 in alto a sinistra, se c'è posto
	var carte_ia1: Array = [Rect2(Vector2(150, 120), CampoTavolo.MEDIA), Rect2(Vector2(220, 120), CampoTavolo.MEDIA), Rect2(Vector2(150, 220), CampoTavolo.MEDIA)]
	var pesi_ia1: Array = [1.0, 1.0, 1.0]
	var guardata := Vector2(200, 160)
	var posto_zoom := ZoomTavolo.posto_migliore([ZoomTavolo.POSTO_DETTAGLIO] + ZoomTavolo.griglia_posti(dz), carte_ia1, pesi_ia1, dz, guardata)
	for r in carte_ia1:
		if Rect2(posto_zoom, dz).intersects(r):
			errori.append("zoom: copre le carte di IA 1 anche se c'è un posto libero (posto %s)" % str(posto_zoom))
			break
	if Rect2(posto_zoom, dz).end.x > Tavolo.LARGHEZZA or Rect2(posto_zoom, dz).end.y > Tavolo.ALTEZZA:
		errori.append("zoom: esce dal tavolo (posto %s)" % str(posto_zoom))
	# Carta in lancio: si vede nella fase in cui è partita, poi non più; mai se il suo giocatore è fuori
	var finta := 990001
	var fuori := 990009
	var p := tavolo.stato.partita()
	var fase_vera: Variant = p.get("Phase")
	var giocatori := tavolo.stato.giocatori()
	# A partita finita quasi tutti hanno perso: un giocatore finto ancora in gioco e uno eliminato
	var chi := 990008
	tavolo.stato.oggetti["carta:%d" % finta] = {"Zone": "Stack", "Controller": chi, "Owner": chi}
	tavolo.stato.oggetti["giocatore:%d" % chi] = {"HasLost": false}
	tavolo.stato.oggetti["giocatore:%d" % fuori] = {"HasLost": true}
	tavolo.voli._zona_prima[finta] = {"zona": "Command", "chi": chi}
	var vista_prima := finta in tavolo.voli._in_transito(giocatori)
	p["Phase"] = "PROVA_FASE_DOPO"
	var vista_dopo := finta in tavolo.voli._in_transito(giocatori)
	p["Phase"] = fase_vera
	tavolo.voli._transito_dal.erase(finta)
	for da in VoliTavolo.PRIMA_DEL_LANCIO:
		tavolo.voli._zona_prima[finta] = {"zona": da, "chi": chi}
		if finta not in tavolo.voli._in_transito(giocatori):
			errori.append("carta lanciata da «%s»: durante il pagamento non si vede nella pila" % da)
		tavolo.voli._transito_dal.erase(finta)
	tavolo.stato.oggetti["carta:%d" % finta] = {"Zone": "Stack", "Controller": fuori, "Owner": fuori}
	var vista_fuori := finta in tavolo.voli._in_transito(giocatori)
	# Issue #99 e #102: la richiesta resta quella di prima anche quando il suo giocatore ha perso (Forge non ne manda
	# altre a chi è fuori). La carta di cui parlava è uscita dal gioco con lui (regola 800.4a) e il tavolo, giustamente,
	# non la mostra: per la prova del pagamento non è una carta «sparita». Con il giocatore in gioco invece sì che conta.
	var pagamenti_veri := tavolo.prova._pagamenti.duplicate()
	var prompt_vero := tavolo.stato.prompt
	var prova_vera := tavolo._prova
	tavolo._prova = true
	tavolo.prova._pagamenti = {true: 0, false: 0}
	tavolo.stato.prompt = {"carta": finta}
	tavolo.voli._zona_prima[finta] = {"zona": "Hand", "chi": fuori}
	tavolo.prova._controlla_pagamento(giocatori, tavolo.voli._in_transito(giocatori))
	var contati_fuori := tavolo.prova._pagamenti.duplicate()
	tavolo.prova._pagamenti = {true: 0, false: 0}
	tavolo.stato.oggetti["carta:%d" % finta] = {"Zone": "Stack", "Controller": chi, "Owner": chi}
	tavolo.voli._zona_prima[finta] = {"zona": "Hand", "chi": chi}
	tavolo.prova._controlla_pagamento(giocatori, tavolo.voli._in_transito(giocatori))
	var contati_in_gioco := tavolo.prova._pagamenti.duplicate()
	tavolo.prova._pagamenti = pagamenti_veri
	tavolo.stato.prompt = prompt_vero
	tavolo._prova = prova_vera
	if int(contati_fuori[false]) + int(contati_fuori[true]) != 0 or int(contati_in_gioco[true]) != 1:
		errori.append("pagamento: con il giocatore eliminato contati %s (attesi nessuno), in gioco %s (atteso 1 nella pila)" % [
			str(contati_fuori), str(contati_in_gioco)])
	tavolo.stato.oggetti.erase("carta:%d" % finta)
	tavolo.stato.oggetti.erase("giocatore:%d" % fuori)
	tavolo.stato.oggetti.erase("giocatore:%d" % chi)
	tavolo.voli._zona_prima.erase(finta)
	tavolo.voli._transito_dal.erase(finta)
	if not vista_prima or vista_dopo or vista_fuori:
		errori.append("carta in lancio: nella pila %s, dopo un cambio di fase %s, con il giocatore eliminato %s" % [vista_prima, vista_dopo, vista_fuori])
	# Fila degli attaccanti: tutti dentro il pannello; fino a 24 senza sovrapporsi, oltre ne resta una parte larga
	var area := CombattimentoTavolo.FILA_ATTACCANTI_3D.grow_individual(-12, -16, -12, -10)
	if Rect2(CombattimentoTavolo.posti_fila_attaccanti(12, area)[0]).size != CartaVista.PICCOLA:
		errori.append("fila degli attaccanti: con 12 attaccanti le carte non sono di misura piccola")
	for quanti in [2, 6, 10, 12, 21, 24, 30]:
		var posti := CombattimentoTavolo.posti_fila_attaccanti(quanti, area)
		if posti.size() != quanti:
			errori.append("fila degli attaccanti: %d posti per %d attaccanti" % [posti.size(), quanti])
			continue
		for i in quanti:
			var r: Rect2 = posti[i]
			if not area.grow(0.5).encloses(r):
				errori.append("fila degli attaccanti: con %d attaccanti il %d° esce dal pannello %s" % [quanti, i + 1, str(r)])
				break
			if i > 0:
				var prima: Rect2 = posti[i - 1]
				var visibile := r.position.x - prima.position.x if is_equal_approx(r.position.y, prima.position.y) else prima.size.x
				if (quanti <= 24 and r.intersects(prima)) or visibile < 12.0:
					errori.append("fila degli attaccanti: con %d attaccanti il %d° copre il precedente" % [quanti, i + 1])
					break
	# Danno in parole e testo delle radiazioni
	if TestiTavolo.testo_danno(1) != "1 danno" or TestiTavolo.testo_danno(3) != "3 danni":
		errori.append("danno scritto male: %s, %s" % [TestiTavolo.testo_danno(1), TestiTavolo.testo_danno(3)])
	# L'avviso di Forge, anche il più lungo, non copre la pila né le creature, tue o dell'avversario di fronte
	var creature_di_fronte := Piano3D.sullo_schermo(Vector2(0, PostiCarte.DI_FRONTE_2)).y
	if PilaTavolo.PILA_3D.end.y > Piano3D.sullo_schermo(Vector2(0, 660)).y:
		errori.append("la pila copre i nomi delle tue creature")
	for con_pila in [false, true]:
		var avviso := StoriaTavolo.rettangolo_avviso(StoriaTavolo.AVVISO_ALTO_MAX, con_pila)
		if (con_pila and avviso.intersects(PilaTavolo.PILA_3D)) or avviso.end.y > PilaTavolo.PILA_3D.end.y or avviso.position.y < creature_di_fronte:
			errori.append("avviso di Forge fuori posto: %s (pila: %s)" % [str(avviso), con_pila])
	# ...né quelle degli avversari ai lati, quando le loro carte arrivano fino alla penisola e vanno avanti per attaccare
	var largo_schermo := Schermo.largo
	for schermo: float in [1440.0, 1600.0, 1744.0, 2100.0]:
		Schermo.largo = schermo
		for quanti: int in [3, 4]:
			for lato: String in ["sx", "dx"]:
				var penisola: Rect2 = PostiCarte.aree(quanti, lato)[1]
				var bordo := penisola.end.x if lato == "sx" else penisola.position.x
				var largo := PostiCarte.largo_fino_a(bordo, penisola.position.y, lato)
				for con_pila: bool in [false, true]:
					var avviso := StoriaTavolo.rettangolo_avviso(StoriaTavolo.AVVISO_ALTO_MAX, con_pila, largo)
					var avanti := bordo + (CampoTavolo.AVANTI if lato == "sx" else -CampoTavolo.AVANTI)
					var carta := Piano3D.sullo_schermo(Vector2(avanti, maxf(penisola.position.y, Piano3D.sul_piano(avviso.position).y))).x
					if largo < 300.0 or (avviso.position.x < carta - 0.5 if lato == "sx" else avviso.end.x > carta + 0.5):
						errori.append("a %d giocatori, schermo largo %d, l'avviso copre le carte a %s: %s, carte fino a %d" % [quanti, int(schermo), lato, str(avviso), int(carta)])
	Schermo.largo = largo_schermo
	# Il segno di un colpo si può sempre riempire, anche nel primo istante (0.7.0-alpha.61: errori di Godot nel registro)
	for aperto: float in [0.0, 0.00001, 0.001, 0.0101, 0.1, 1.0]:
		for giro in 12:
			var taglio := Colpi.forma_taglio(Vector2(900, 400), Vector2.from_angle(giro * 0.5), 34.0, 4.0, aperto)
			if not taglio.is_empty() and Geometry2D.triangulate_polygon(taglio).is_empty():
				errori.append("il segno di un colpo aperto a %s non si può disegnare" % aperto)
				break
	# Indistruttibile (anche data da un'altra carta): la creatura con danni pari alla costituzione resta in campo
	var sliver := {"Toughness": 3, "Keywords": [{"tipo": "DefaultKeywordView", "original": "Indestructible",
			"keyword": "INDESTRUCTIBLE", "title": "Indestructible", "reminderText": ""}]}
	if not TestiTavolo.ha_parola_chiave(sliver, "INDESTRUCTIBLE") or not TestiTavolo.ha_parola_chiave({"Keywords": ["Indestructible"]}, "INDESTRUCTIBLE") \
			or TestiTavolo.ha_parola_chiave({"Keywords": [{"keyword": "FLYING"}]}, "INDESTRUCTIBLE") or TestiTavolo.ha_parola_chiave({}, "INDESTRUCTIBLE"):
		errori.append("parola chiave «indistruttibile» letta male")
	sliver["OracleText"] = "Sliver creatures you control have \"Whenever this creature deals combat damage to a player, exile the top card of your library.\""
	var hivelord := {"OracleText": "Sliver creatures you control have indestructible.", "Keywords": sliver["Keywords"]}
	if CartaVista.parole_ricevute(sliver) != PackedStringArray(["Indestructible"]) or not CartaVista.parole_ricevute(hivelord).is_empty() \
			or not CartaVista.parole_ricevute({"OracleText": "Flying"}).is_empty():
		errori.append("parole chiave da altre carte sbagliate: %s, %s" % [CartaVista.parole_ricevute(sliver), CartaVista.parole_ricevute(hivelord)])
	# Ingenious Prodigy (prova sulla 0.7.0-alpha.18): la voce interna «etbCounter:P1P1:X» non va nello zoom
	var prodigio := {"OracleText": "Skulk", "Keywords": [{"original": "etbCounter:P1P1:X", "title": "etbCounter:P1P1:X"}]}
	if not CartaVista.parole_ricevute(prodigio).is_empty() or CartaVista.voce_interna("Protection: red") \
			or CartaVista.voce_interna("Ward 2") or not CartaVista.voce_interna("etbCounter:P1P1:X"):
		errori.append("voci interne di Forge nello zoom: %s" % str(CartaVista.parole_ricevute(prodigio)))
	errori.append_array(_verifica_attacco_saltato())
	errori.append_array(_verifica_dall_esilio())
	errori.append_array(_verifica_chi_esilia())
	errori.append_array(_verifica_parole_chiave())
	var radiazioni := TestiTavolo.descrizione_effetto({"Name": "Radiation"})
	if radiazioni.get("tipo") != "radiazioni" or not String(radiazioni.get("spiegazione")).contains("macina"):
		errori.append("radiazioni senza spiegazione: %s" % str(radiazioni))
	if CartaVista.testo_regole({"OracleText": "", "AbilityText": "At the beginning of your precombat main phase, mill."}) == "":
		errori.append("carta senza testo stampato: lo zoom non usa il testo delle abilità")
	if TestiTavolo.conta_segnalini(["RAD", "RAD", "POISON"], "RAD") != 2 or TestiTavolo.conta_segnalini({"RAD": 4}, "RAD") != 4:
		errori.append("segnalini radiazione contati male")
	return errori


## Partita del responsabile del 23/12/2026: le due carte esiliate da Dragonhawk si potevano giocare e non si notava.
func _verifica_dall_esilio() -> Array:
	var errori: Array = []
	var s := StatoPartita.new()
	s.oggetti = {"carta:5": {"Zone": "Exile"}, "carta:6": {"Zone": "Library"}, "carta:22": {"Zone": "Exile"}}
	s.applica({"n": 1, "tipo": "dallEsilio", "dati": {"giocabili": [{"carta": 5, "scadenza": "questoTurno"},
			{"carta": 6, "scadenza": "questoTurno"}, {"carta": 22, "scadenza": ""}]}})
	if s.giocabili_dall_esilio() != [5, 22]:
		errori.append("carte giocabili dall'esilio: %s invece di [5, 22]" % str(s.giocabili_dall_esilio()))
	s.applica({"n": 2, "tipo": "dallEsilio", "dati": {"giocabili": []}})
	if not s.giocabili_dall_esilio().is_empty():
		errori.append("carte giocabili dall'esilio rimaste dopo la scadenza")
	for caso in [
		[[], ""], [["questoTurno", "questoTurno"], "solo in questo turno"], [["ancheProssimoTurno"], "anche nel prossimo turno"],
		[["finoAlProssimoTurno"], "fino al prossimo turno"], [[""], ""],
		[["questoTurno", ""], "alcune solo in questo turno"], [["ancheProssimoTurno", ""], ""],
	]:
		if TestiTavolo.testo_scadenza(caso[0]) != caso[1]:
			errori.append("scadenza dall'esilio: «%s» invece di «%s»" % [TestiTavolo.testo_scadenza(caso[0]), caso[1]])
	return errori


## Partita del responsabile del 26/12/2026: in esilio la carta nascosta da Spinerock Knoll era una «?» 2/2, e di nessuna si
## capiva chi l'aveva esiliata.
func _verifica_chi_esilia() -> Array:
	var errori: Array = []
	var s := StatoPartita.new()
	s.oggetti = {
		"carta:1": {"Zone": "Battlefield", "CurrentState": 0}, "statoCarta:16": {"Name": "Spinerock Knoll"},
		"carta:2": {"Zone": "Exile", "Facedown": true, "CurrentState": 1, "AlternateState": 0, "ExiledWith": 1},
		"statoCarta:32": {"Name": "Shivan Dragon"}, "statoCarta:33": {"Name": "", "Power": 2, "Toughness": 2},
		"carta:3": {"Zone": "Battlefield", "Facedown": true, "CurrentState": 1, "AlternateState": 0},
		"statoCarta:48": {"Name": "Willbender"}, "statoCarta:49": {"Name": "", "Power": 2, "Toughness": 2},
		"carta:4": {"Zone": "Exile", "Nascosta": true}, "carta:5": {"Zone": "Exile", "CurrentState": 0, "ExiledWith": 5},
		"carta:6": {"Zone": "Exile", "CurrentState": 0, "ExiledWith": 4}}
	if s.stato_carta(2).get("Name") != "Shivan Dragon":
		errori.append("carta coperta in esilio che puoi guardare: si vede %s" % str(s.stato_carta(2)))
	if s.stato_carta(3).get("Power") != 2:
		errori.append("creatura a faccia in giù sul campo: non è più la 2/2 coperta")
	if not s.stato_carta(4).is_empty():
		errori.append("carta coperta altrui in esilio: ha uno stato")
	var da := [2, 4, 5, 6].map(s.esiliata_da)
	if da != ["Spinerock Knoll", "", "", ""]:
		errori.append("chi ha esiliato le carte: %s" % str(da))
	for caso in [
		[["Outpost Siege", false, "questoTurno"], ["Da Outpost Siege", "solo in questo turno"]],
		[["Spinerock Knoll", true, null], ["Da Spinerock Knoll", "coperta, la vedi solo tu"]],
		[["", true, ""], ["", "puoi giocarla"]], [["Dragonhawk, Fate's Tempest", false, null], ["Da Dragonhawk", ""]],
	]:
		var righe: Array = TestiTavolo.righe_esilio.callv(caso[0])
		if righe != caso[1]:
			errori.append("righe sotto la carta in esilio: %s invece di %s" % [str(righe), str(caso[1])])
	for caso in [[[], ""], [["A, B", "A, B"], "grazie a A"], [["A", "B"], "da carte diverse"], [["A", ""], ""]]:
		if TestiTavolo.fonti_esilio(caso[0]) != caso[1]:
			errori.append("fonti dell'esilio di %s: «%s»" % [str(caso[0]), TestiTavolo.fonti_esilio(caso[0])])
	return errori


## La scala del peso (peso.gd), con la soglia scelta dal responsabile il 24/12/2026: fino a un 5/5 non si sente, da 6 in su sì.
func _verifica_peso() -> Array:
	var errori: Array = []
	var prima := 0.0
	for n in 20:
		var p := Peso.da_numero(n)
		if (n <= 5 and p != 0.0) or (n >= 6 and p <= 0.0) or p < prima or p > 1.0:
			errori.append("il peso di %d è %.2f" % [n, p])
		prima = p
	for caso in [
		[{"Type": "Creature", "Power": 5, "Toughness": 5}, false], [{"Type": "Creature", "Toughness": 12}, true],
		[{"Type": "Creature", "Power": 10, "Toughness": 1}, true], [{"Type": "Land"}, false], [{}, false],
		[{"Type": "Artifact Vehicle", "Power": 8, "Toughness": 8}, false],
	]:
		if (Peso.di_carta(caso[0]) > 0.0) != caso[1]:
			errori.append("il peso di %s è %.2f" % [str(caso[0]), Peso.di_carta(caso[0])])
	return errori


## Una carta leggera si solleva e si posa: più in alto del suo posto a metà strada, con il suo suono solo quando tocca il tavolo,
## senza schianto né tremore. Una pedina leggera (senza suono) non si solleva.
func _verifica_entrata_leggera(c: int) -> Array:
	var errori: Array = []
	var entrate := tavolo._entrate
	var suoni := tavolo._suoni
	var carta: Dictionary = tavolo.stato.stato_carta(c)
	var vera := {}
	for k in ["Power", "Toughness"]:
		if carta.has(k):
			vera[k] = carta[k]
			carta[k] = 1
	suoni._ultimo.clear()
	tavolo._urti.svuota()
	var tocchi := int(suoni.conteggio["gioca"])
	var schianti := int(suoni.conteggio["schianto"])
	if entrate.entra(c, Vector2(200, 700), ManoTavolo.MANO_3D, false):
		errori.append("carta leggera: una pedina non deve sollevarsi")
	if not entrate.entra(c, Vector2(200, 700), ManoTavolo.MANO_3D, false, "gioca"):
		errori.append("carta leggera: non si è sollevata")
	else:
		var e: Dictionary = entrate._entrate[c]
		e["t"] = e["salita"]
		entrate._vola(c, e)
		var posto := Piano3D.sullo_schermo((e["forma"] as Rect2).get_center())
		var copia: Control = e["carta"]
		var alta := posto.y - (copia.position.y + copia.size.y / 2.0)
		# (vicino al bordo di sopra non c'è posto per salire tutta)
		if alta < Entrate.LEGGERA_ALZATA - 1.0 and posto.y > 200.0:
			errori.append("carta leggera: a metà sta %.0f punti sopra il suo posto" % alta)
		if int(suoni.conteggio["gioca"]) != tocchi:
			errori.append("carta leggera: il suono parte prima che tocchi il tavolo")
		for i in 20:
			entrate._process(0.05)
		if int(suoni.conteggio["gioca"]) != tocchi + 1 or int(suoni.conteggio["schianto"]) != schianti or not tavolo._urti._urti.is_empty():
			errori.append("carta leggera: suoni %d, schianti %d, urti %d" % [int(suoni.conteggio["gioca"]) - tocchi, int(suoni.conteggio["schianto"]) - schianti, tavolo._urti._urti.size()])
		if not entrate._entrate.is_empty() or tavolo._viste[c].modulate.a < 1.0 or tavolo.voli._in_volo.has(c):
			errori.append("carta leggera: la carta vera non torna")
	carta.merge(vera, true)
	return errori


## Il comandante che entra: la carta sospesa sta tutta nello schermo, resiste ai fotogrammi lenti, tocca il tavolo una volta
## sola con il suo suono, ridà la carta vera e lascia il tavolo fermo dov'era. Poi un colpo pesante in combattimento.
func _verifica_entrata() -> Array:
	var errori: Array = []
	var entrate := tavolo._entrate
	var urti := tavolo._urti
	var colpi := tavolo._colpi
	var suoni := tavolo._suoni
	entrate.svuota()
	urti.svuota()
	colpi.svuota()
	tavolo.voli._in_volo.clear()
	tavolo.voli._voli_attivi.clear()
	suoni._ultimo.clear()
	var prima := int(suoni.conteggio["comandante"])
	var in_campo := tavolo._viste.keys().filter(func(id: int) -> bool: return entrate._in_campo(id) and not tavolo.stato.stato_carta(id).is_empty())
	if Movimenti.spente() or in_campo.is_empty():
		entrate._suona(1.0, true)
		entrate._suona(1.0, false)
		if not Movimenti.spente():
			suoni.suona("aria", 1.0)
		return errori
	var schermo := Rect2(Vector2.ZERO, Vector2(Schermo.largo, Schermo.BASE.y))
	for posto in [Vector2.ZERO, schermo.size, Vector2(schermo.size.x, 0), schermo.size / 2.0]:
		var r := Rect2(Entrate.sospesa_in(posto) - Entrate.IN_ALTO / 2.0, Entrate.IN_ALTO)
		if not schermo.encloses(r):
			errori.append("comandante sospeso fuori dallo schermo: %s" % str(r))
	var c: int = in_campo[0]
	if not entrate.entra(c, Vector2(200, 200), CartaVista.GRANDE, true):
		errori.append("il comandante non è entrato")
		return errori
	if tavolo._viste[c].modulate.a > 0.0:
		errori.append("comandante: la carta vera si vede già mentre la copia vola")
	for i in 5:
		entrate._process(0.5)
	if entrate._entrate.is_empty() or entrate._entrate[c]["caduta"]:
		errori.append("comandante: cinque fotogrammi lenti hanno consumato l'entrata")
	for i in 60:
		entrate._process(0.5)
		urti._process(0.5)
	if int(suoni.conteggio["comandante"]) != prima + 1:
		errori.append("comandante: il suo suono è partito %d volte" % (int(suoni.conteggio["comandante"]) - prima))
	if not entrate._entrate.is_empty() or entrate.is_processing() or urti.is_processing() or tavolo._piano.scossa() != Vector2.ZERO:
		errori.append("comandante: l'entrata non finisce o il tavolo resta spostato")
	if tavolo._viste[c].modulate.a < 1.0 or tavolo.voli._in_volo.has(c):
		errori.append("comandante: la carta vera resta invisibile")
	# Interrotta a metà (partita nuova): la carta vera torna subito
	entrate.entra(c, Vector2(200, 200), CartaVista.GRANDE, true)
	entrate._process(0.05)
	entrate.svuota()
	if tavolo._viste[c].modulate.a < 1.0 or tavolo.voli._in_volo.has(c):
		errori.append("comandante: entrata interrotta, la carta vera resta invisibile")
	errori.append_array(_verifica_entrata_leggera(c))
	# Lo stesso colpo da 5 e da 12: il primo non scuote il tavolo, il secondo sì, una volta, e ha il suo schianto, con l'aria prima
	var g: int = tavolo.stato.giocatori()[0]
	for danno in [5, 12]:
		colpi.svuota()
		urti.svuota()
		suoni._ultimo.clear()
		var schianti := int(suoni.conteggio["schianto"])
		var arie := int(suoni.conteggio["aria"])
		colpi._danni.append({"da": c, "a": g, "giocatore": true, "quanto": danno, "scontro": true, "di": c})
		colpi.prepara()
		colpi.vita(g, -danno)
		colpi.parti()
		var urtati := 0
		for i in 12:
			colpi._process(0.05)
			urtati = maxi(urtati, urti._urti.size())
		if urtati != (1 if danno == 12 else 0) or int(suoni.conteggio["schianto"]) - schianti != urtati \
				or int(suoni.conteggio["aria"]) - arie != urtati:
			errori.append("un colpo da %d: urti sul tavolo %d, schianti %d, arie %d" % [danno, urtati, int(suoni.conteggio["schianto"]) - schianti, int(suoni.conteggio["aria"]) - arie])
	# Il tavolo si ridisegna a metà dello slancio (il turno va avanti): l'attacco si vede lo stesso, e la carta torna a posto
	colpi.svuota()
	var fermo: Vector2 = Colpi._riposo(tavolo._viste[c])[0]
	colpi._danni.append({"da": c, "a": g, "giocatore": true, "quanto": 1, "scontro": true, "di": c})
	colpi.prepara()
	colpi.vita(g, -1)
	colpi.parti()
	colpi._process(0.05)
	tavolo._ridisegna()
	for i in 4:
		colpi._process(0.05)
	if (tavolo._viste[c] as Control).position.distance_to(fermo) < 20.0:
		errori.append("un ridisegno ha fermato la creatura che attacca")
	for i in 40:
		colpi._process(0.05)
	if (tavolo._viste[c] as Control).position.distance_to(Colpi._riposo(tavolo._viste[c])[0]) > 0.5 or not colpi._slanci.is_empty():
		errori.append("la creatura che attacca non torna al suo posto")
	colpi.svuota()
	urti.svuota()
	return errori


## Gli attaccanti colpiscono uno alla volta: mai due insieme, la vita scende a ogni colpo e alla fine è quella vera; tanti
## attaccanti non durano più di FILA; chi è morto resta in campo fino al suo colpo e poi se ne va.
func _verifica_fila() -> Array:
	if Movimenti.spente():
		return []
	var errori: Array = []
	var colpi := tavolo._colpi
	var g: int = tavolo.stato.giocatori()[0]
	for quanti in [1, 3, 20]:
		colpi.svuota()
		# Creature che non esistono: contano solo i tempi e la vita
		for i in quanti:
			colpi._danni.append({"da": -100 - i, "a": g, "giocatore": true, "quanto": 2, "scontro": true, "di": -100 - i})
		colpi.prepara()
		colpi.vita(g, -2 * quanti - 1)
		if colpi.vita_da_vedere(g, 10) != 10 + 2 * quanti or int(colpi._vite.get(g, 0)) != -1:
			errori.append("%d attaccanti: prima dei colpi la vita scritta è %d" % [quanti, colpi.vita_da_vedere(g, 10)])
		var trattenuto := tavolo.create_tween()
		trattenuto.tween_interval(60.0)
		colpi.trattieni(-100 - quanti + 1, trattenuto)
		colpi.parti()
		var viste: Array = [colpi.vita_da_vedere(g, 10)]
		var tempo := 0.0
		while colpi.in_fila() and tempo < 10.0:
			colpi._process(0.02 * Movimenti.durata(1.0))
			tempo += 0.02
			var ora := colpi.vita_da_vedere(g, 10)
			if ora != viste[-1]:
				if quanti <= 3 and viste[-1] - ora != 2:
					errori.append("%d attaccanti: due colpi insieme, la vita passa da %d a %d" % [quanti, viste[-1], ora])
				viste.append(ora)
			if trattenuto.is_running() and ora != 10:
				errori.append("%d attaccanti: chi muore se ne va prima del suo colpo" % quanti)
				trattenuto.pause()
		if viste[-1] != 10 or tempo > Colpi.FILA + 0.5 or not colpi._trattenuti.is_empty():
			errori.append("%d attaccanti: la fila dura %.1f s e la vita finisce a %d" % [quanti, tempo, viste[-1]])
		trattenuto.kill()
	# Interrotta a metà (partita nuova): la vita è subito quella vera
	colpi._danni.append({"da": -100, "a": g, "giocatore": true, "quanto": 2, "scontro": true, "di": -100})
	colpi.prepara()
	colpi.vita(g, -2)
	colpi.svuota()
	if colpi.vita_da_vedere(g, 10) != 10 or colpi.in_fila():
		errori.append("la fila interrotta lascia la vita di prima")
	tavolo.voli._scossa_fino.erase(g)
	tavolo._ridisegna()
	return errori


## Prova del 27/12/2026: con la cronistoria o il menu aperti i messaggi di Forge aspettano, e fra due azioni degli
## avversari passa almeno un secondo. Le tue azioni non aspettano mai.
func _verifica_pausa_e_ritmo() -> Array:
	var errori: Array = []
	# Prima si consegna quello che aspetta ancora: senza la fine, il nuovo elenco dei mazzi aprirebbe il menu
	tavolo._colpi.svuota()
	tavolo._consegna_sospesi()
	var fine_vera := tavolo.stato.fine
	tavolo.stato.fine = {}  # la prova gira a partita finita, quando non c'è più niente da fermare
	if tavolo._si_puo_fermare():
		var apri := {"cronistoria": tavolo.storia._apri_cronistoria, "menu": tavolo.schermate._apri_pausa}
		var chiudi := {"cronistoria": tavolo.storia._chiudi_cronistoria, "menu": tavolo.schermate._chiudi_pausa}
		for k in apri:
			apri[k].call()
			var prima := tavolo.stato.messaggi_ricevuti
			tavolo._su_messaggio({"tipo": "provaPausa"})
			if tavolo.stato.messaggi_ricevuti != prima:
				errori.append("pausa: con %s il gioco va avanti" % k)
			chiudi[k].call()
			tavolo._consegna_sospesi()
			if tavolo.stato.messaggi_ricevuti != prima + 1 or not tavolo._in_sospeso.is_empty():
				errori.append("pausa: chiuso %s il gioco non riparte" % k)
	tavolo.stato.fine = fine_vera
	if tavolo.stato.miei.is_empty() or Movimenti.spente():
		return errori
	var io := tavolo.stato.io()
	var messaggio := func(chi: int, fonte: int) -> Dictionary:
		return {"tipo": "delta", "dati": {"nuovi": [{"tipo": "pila", "id": 999999, "proprieta": {"ActivatingPlayer": chi, "SourceCard": fonte}}]}}
	var altro: int = tavolo.stato.giocatori().filter(func(g: int) -> bool: return g != io)[0]
	if not Ritmo.azioni(messaggio.call(io, 1), tavolo.stato).is_empty():
		errori.append("ritmo: aspetta anche le tue azioni")
	var ritmo := Ritmo.new()
	var prima_azione := Ritmo.azioni(messaggio.call(altro, 1), tavolo.stato)
	var seconda := Ritmo.azioni(messaggio.call(altro, 2), tavolo.stato)
	var attesa := int(Movimenti.durata(Ritmo.MOSSA) * 1000.0)
	if prima_azione.is_empty() or ritmo.presto(prima_azione, 5000):
		errori.append("ritmo: la prima azione di un avversario non si vede subito")
	ritmo.segna(prima_azione, 5000)
	if not ritmo.presto(seconda, 5000 + attesa - 1) or ritmo.presto(seconda, 5000 + attesa):
		errori.append("ritmo: fra due azioni degli avversari non passa il tempo giusto")
	if ritmo.presto(prima_azione, 5000 + int(Movimenti.durata(Ritmo.UGUALE) * 1000.0)):
		errori.append("ritmo: gli inneschi uguali non scorrono in fretta")
	return errori


## Il mana usato: conta il colore del mana prodotto, va alla carta messa sulla pila, e finisce. Il mana senza una carta
## tappata prima non parte da nessuna terra.
func _verifica_mana_usato() -> Array:
	if Movimenti.spente():
		return []
	var errori: Array = []
	var mana := tavolo._mana_usato
	mana.svuota()
	var tappa := func(id: int, si: bool) -> Dictionary: return {"tipo": "GameEventCardTapped", "card": {"rif": "carta", "id": id}, "tapped": si}
	var produce := func(colore: String) -> Dictionary: return {"tipo": "GameEventManaPool", "mode": "Added", "colors": [colore]}
	mana.ricevi({"eventi": [tappa.call(1, true), produce.call("RED"), tappa.call(2, true), produce.call("COLORLESS"),
			produce.call("GREEN"), tappa.call(3, false), produce.call("BLUE"),
			{"tipo": "GameEventZone", "zoneType": "Stack", "mode": "Added", "card": {"rif": "carta", "id": 9}}]})
	var visti := mana._usati.map(func(u: Dictionary) -> Array: return [u["terra"], u["colore"], u["magia"]])
	if visti != [[1, "R", 9], [2, "C", 9]]:
		errori.append("mana usato: atteso rosso dalla 1 e incolore dalla 2 verso la 9, visto %s" % str(visti))
	for i in 60:
		mana._process(0.5)
	if not mana._usati.is_empty() or mana.is_processing():
		errori.append("il mana usato non finisce mai")
	return errori


## Registro del beta tester del 20/12/2026: Blor non poteva attaccare per Promise of Loyalty e il gioco non lo diceva.
func _verifica_colpi() -> Array:
	if Movimenti.spente():
		return []
	var errori: Array = []
	var colpi := tavolo._colpi
	colpi.svuota()
	# Il difetto del 23/12/2026: il numero dell'avversario di fronte usciva dal bordo alto dello schermo
	var schermo := Rect2(Vector2(0, -12), Vector2(Schermo.largo, Schermo.BASE.y + 12.0))
	for g in tavolo.stato.giocatori():
		colpi.vita(g, -15)
	colpi.parti()
	if colpi._colpi.size() != tavolo.stato.giocatori().size():
		errori.append("vita persa da %d giocatori, numeri %d" % [tavolo.stato.giocatori().size(), colpi._colpi.size()])
	for k in colpi._colpi:
		if not schermo.encloses(colpi.riquadro_numero(colpi._colpi[k])):
			errori.append("il numero della vita persa esce dallo schermo: %s" % str(colpi.riquadro_numero(colpi._colpi[k])))
	# Un secondo colpo mentre il numero si legge ancora si somma
	var primo: int = tavolo.stato.giocatori()[0]
	colpi.vita(primo, -2)
	colpi.parti()
	if int(colpi._colpi["g%d" % primo]["quanto"]) != -17:
		errori.append("due colpi vicini: −15 e −2 fanno %s" % str(colpi._colpi["g%d" % primo]["quanto"]))
	# Un PC che si blocca: cinque fotogrammi da mezzo secondo non bastano a consumare l'effetto, che però finisce
	for i in 5:
		colpi._process(0.5)
	if colpi._colpi.is_empty():
		errori.append("cinque fotogrammi lenti hanno consumato il numero del danno")
	for i in 60:
		colpi._process(0.5)
	if not colpi._colpi.is_empty() or colpi.is_processing():
		errori.append("i colpi non finiscono mai")
	colpi.svuota()
	return errori


func _verifica_attacco_saltato() -> Array:
	var errori: Array = []
	var s := StatoPartita.new()
	s.oggetti = {"carta:7": {"CurrentState": 0}, "statoCarta:112": {"Name": "Blor the Impervious"}, "giocatore:3": {"Name": "IA 3"}}
	for caso in [
		[{"carta": 7, "altre": 0, "avversario": 3, "cause": ["Promise of Loyalty"]}, "Blor the Impervious non può attaccare IA 3 (Promise of Loyalty)."],
		[{"carta": 7, "altre": 1, "avversario": null, "cause": ["Moat", "Peacekeeper"]}, "Blor the Impervious e un'altra creatura non possono attaccare (Moat, Peacekeeper)."],
		[{"carta": 7, "altre": 2, "avversario": null, "cause": ["Blor the Impervious"]}, "Blor the Impervious e altre 2 creature non possono attaccare."],
	]:
		var detto := Cronistoria.perche_niente_attacco(s, 0, caso[0])
		if detto != caso[1]:
			errori.append("attacco saltato: «%s» invece di «%s»" % [detto, caso[1]])
	# Turno 12 della partita del responsabile del 23/12/2026: Hellkite Charger appena entrato ha rapidità, quindi
	# «Concludi il turno» ha saltato l'attacco. Dire «nessuna tua creatura può attaccare» era falso.
	var rapidita := {"tipo": "DefaultKeywordView", "keyword": "HASTE", "original": "Haste", "title": "Haste"}
	for caso in [
		# [la creatura appena entrata ha rapidità, tappata, altra creatura pronta, testo]
		[true, false, false, ""],
		[false, false, true, ""],
		[false, false, false, "nessuna creatura può attaccare, Hellkite Charger è appena entrata in campo."],
		[true, true, false, "le tue creature sono tutte tappate."],
	]:
		var campo := StatoPartita.new()
		campo.oggetti = {
			"giocatore:0": {"Battlefield": [7, 8] if caso[2] else [7]},
			"carta:7": {"CurrentState": 0, "Sickness": true, "Tapped": caso[1]},
			"statoCarta:112": {"Name": "Hellkite Charger", "Type": "Creature - Dragon", "OracleText": "Flying, haste",
					"Keywords": [rapidita] if caso[0] else []},
			"carta:8": {"CurrentState": 0, "Sickness": false},
			"statoCarta:128": {"Name": "Dragonmaster Outcast", "Type": "Creature - Human Shaman"},
		}
		var perche := Cronistoria.perche_niente_attacco(campo, 0)
		if perche != caso[3]:
			errori.append("attacco saltato con una creatura appena entrata: «%s» invece di «%s»" % [perche, caso[3]])
	# L'avviso resta quello anche quando il turno dopo aggiunge tante voci in fretta
	var storia := Cronistoria.new()
	storia._avvisa_attacco(1, "prova.", false)
	for i in 20:
		storia._aggiungi(1, 1, "gioca Island", -1)
	if storia.ultimo_avviso().get("testo") != "Attacco saltato: prova.":
		errori.append("avviso dell'attacco saltato perso dopo altre voci")
	# Al centro il perché se a fermarla è una carta, niente se il motivo è ovvio (25/12/2026)
	if storia.ultimo_avviso().get("al_centro") != "prova.":
		errori.append("attacco saltato per una carta: al centro non c'è il perché")
	storia._avvisa_attacco(2, "Shivan Dragon è appena entrata in campo.", true)
	if not storia.ultimo_avviso().is_empty() or not String(storia.voci[-1].get("testo")).contains("Shivan Dragon"):
		errori.append("attacco saltato per un motivo ovvio: c'è ancora un avviso al centro, o la cronistoria ha perso la frase intera")
	return errori


## Il riquadro delle parole chiave (mockup del 23/12/2026): spiega ogni parola una volta, senza le voci interne di
## Forge, sta nella sua larghezza e non copre mai una scelta valida.
func _verifica_parole_chiave() -> Array:
	var errori: Array = []
	var volare := {"title": "Flying", "reminderText": "This creature can't be blocked except by creatures with flying or reach."}
	var akroma := {"Name": "Akroma", "OracleText": "Flying, protection from black and from red", "Keywords": [volare, volare,
			{"title": "etbCounter:P1P1:X", "reminderText": "x"}, {"title": "MayFlashSac", "reminderText": "x"}, {"title": "", "reminderText": ""},
			{"title": "Assist", "reminderText": "Another player can pay up to %s of this spell's cost."},
			{"title": "Equip {1}", "reminderText": "{1}: Attach to target creature you control. Equip only as a sorcery."},
			{"title": "Protection from black", "reminderText": ""}, {"title": "Protection from red", "reminderText": ""}]}
	var voci := ParoleChiave.voci(akroma)
	if voci.size() != 2 or voci[0][0] != "Flying" or voci[1][0] != "Equip {1}":
		errori.append("parole chiave: voci sbagliate %s" % str(voci))
	if not CartaVista.parole_ricevute(akroma).has("Equip {1}") or CartaVista.parole_ricevute(akroma).has("Protection from red"):
		errori.append("parole chiave: la protezione scritta sulla carta sembra data da altre carte")
	if ParoleChiave.riquadro({"OracleText": "Draw a card."}, 800.0) != null:
		errori.append("parole chiave: riquadro vuoto su una carta che non ne ha")
	var p := ParoleChiave.riquadro(akroma, 800.0)
	var corto := ParoleChiave.riquadro(akroma, p.size.y - 1.0)
	if p.get_child_count() != 4 or corto == null or corto.get_child_count() != 2:
		errori.append("parole chiave: il riquadro non rispetta l'altezza che ha")
	for figlio in p.get_children():
		for q in (figlio as ParoleChiave.Scritta)._pezzi:
			if q[1].x + q[2] > ParoleChiave.LARGO - 2.0 * ParoleChiave.BORDO.x:
				errori.append("parole chiave: «%s» esce dal riquadro" % q[0])
	p.free()
	corto.free()
	# Sul tavolo: con una scelta in mezzo carta e riquadro la lasciano scoperta; senza posto resta solo la carta
	var vera: Dictionary = tavolo.stato.selezione
	var zoom := tavolo.zoom
	for k in tavolo._dove:
		if not tavolo.voli._disegnata(int(k)):
			continue
		tavolo.stato.selezione = {"carte": [k]}
		var riquadro := ParoleChiave.riquadro(akroma, 800.0)
		var alto := riquadro.size.y
		if zoom._con_le_parole(-1, riquadro):
			var area := Rect2(zoom._dettaglio.position, CartaVista.DETTAGLIO).merge(Rect2(zoom._dettaglio.position + riquadro.position, Vector2(ParoleChiave.LARGO, alto)))
			if area.intersects(tavolo.voli._rettangolo(int(k))):
				errori.append("parole chiave: il riquadro copre una scelta valida")
			if not Rect2(0, 0, Tavolo.LARGHEZZA, Tavolo.ALTEZZA).encloses(area):
				errori.append("parole chiave: il riquadro esce dallo schermo (%s)" % str(area))
			zoom._togli_dettaglio()
		else:
			errori.append("parole chiave: nessun posto con una sola scelta sul tavolo")
		break
	tavolo.stato.selezione = vera
	return errori


## Forge in piccolo per la prova dei mucchi: capisce i clic come InputAttack (prima il difensore, poi le creature; lo
## stesso clic due volte toglie la creatura) e risponde solo quando la prova lo dice, come una partita vera.
class ForgeFinta extends Connessione:
	var stato: StatoPartita
	var comandi: Array = []
	var _difensore := 2
	var _da_fare: Array = []

	func invia(_tipo: String, dati: Dictionary) -> bool:
		comandi.append(dati)
		_da_fare.append(dati)
		return true

	func rispondi() -> void:
		for d in _da_fare:
			var id := int(d.get("id", -1))
			if d["azione"] == "giocatore":
				_difensore = id
			elif d["azione"] == "carta":
				stato.carta(id)["Attacking"] = null if stato.carta(id).get("Attacking") == true else true
				stato.carta(id)["difensore"] = _difensore
		_da_fare.clear()
		var gruppi: Array = []
		var libere: Array = []
		for c in stato.zona(1, "Battlefield"):
			if stato.carta(c).get("Attacking") == true:
				gruppi.append({"attaccanti": [c], "difensore": {"rif": "giocatore", "id": stato.carta(c)["difensore"]}, "bloccanti": null, "bloccantiPrevisti": null})
			else:
				libere.append(c)
		stato.partita()["CombatView"] = gruppi
		stato.selezione = {"agibili": libere, "carte": [], "bersagli": [], "scelte": []}

	## Quante creature attaccano ogni avversario
	func divise() -> Dictionary:
		var r := {}
		for g in stato.partita()["CombatView"]:
			r[g["difensore"]["id"]] = int(r.get(g["difensore"]["id"], 0)) + 1
		return r


## Mucchi come in Arena (23/12/2026): 28 Goblin divisi 10, 9 e 9 con i clic veri del mouse, anche più veloci delle
## risposte di Forge; pezzi di mucchio richiamati e mandati a un altro; una freccia sola per mucchio.
func _verifica_mucchi_in_attacco() -> Array:
	var errori: Array = []
	var stato_vero := tavolo.stato
	var connessione_vera := tavolo._connessione
	var forge := ForgeFinta.new()
	var s := StatoPartita.new()
	forge.stato = s
	s.miei = [1]
	s.oggetti = {"partita:1": {"Players": [1, 2, 3, 4], "Turn": 8, "Phase": "COMBAT_DECLARE_ATTACKERS", "PlayerTurn": 1, "Stack": [], "CombatView": []}}
	for g in 4:
		s.oggetti["giocatore:%d" % (g + 1)] = {"Name": "Tu" if g == 0 else "IA %d" % g, "Life": 40, "Battlefield": []}
	for i in 28:
		var id := 9001 + i
		s.oggetti["carta:%d" % id] = {"CurrentState": 0, "Controller": 1, "Owner": 1, "Zone": "Battlefield", "Token": true}
		s.oggetti["statoCarta:%d" % (id * 16)] = {"Name": "Goblin Token", "Type": "Creature - Goblin", "Power": 1, "Toughness": 1}
		s.giocatore(1)["Battlefield"].append(id)
	s.prompt = {"testo": "Seleziona le creature con cui attaccare"}
	s.pulsanti = {"giocatore": 1, "ok": {"testo": "OK", "attivo": true}, "annulla": {"testo": "Attacco totale", "attivo": true}}
	forge.rispondi()
	tavolo.stato = s
	tavolo._connessione = forge
	var k := tavolo.combattimento
	var disegna := func() -> void:
		forge.rispondi()
		tavolo._ridisegna()
	# Il mucchio di un certo tipo: la carta in cima
	var mucchio := func(tipo: String) -> int:
		for id in k._tipo_mucchio:
			if String(k._tipo_mucchio[id]).begins_with(tipo):
				return id
		return -1
	# (senza aspettare: _premi_punto manda il clic subito, l'attesa del fotogramma viene dopo)
	var clic := func(punto: Vector2) -> void:
		tavolo.prova._premi_punto(punto, true)
	var clic_numero := func(tipo: String) -> void:
		var id: int = mucchio.call(tipo)
		if not k._linguette_disegnate.has(id):
			errori.append("mucchi in attacco: manca il numero da cliccare sul mucchio «%s»" % tipo)
			return
		clic.call((k._linguette_disegnate[id] as Control).get_global_rect().get_center())
	var clic_carta := func(tipo: String, volte: int) -> void:
		var id: int = mucchio.call(tipo)
		if id < 0:
			errori.append("mucchi in attacco: nessun mucchio «%s»" % tipo)
			return
		for i in volte:
			clic.call(tavolo.voli._centro_carta(id))
	var clic_giocatore := func(id: int) -> void:
		clic.call(tavolo.ritratti._centri_giocatore[id])
	var aspettato := func(che_cosa: String, divise: Dictionary, frecce: int) -> void:
		disegna.call()
		var attaccanti := k._arrivi_attacco_3d(k._combattimento(), tavolo.campo._sotto_ai_mucchi()).size()
		if forge.divise() != divise or attaccanti != frecce:
			errori.append("mucchi in attacco, %s: attaccano %s con %d frecce, attesi %s con %d" % [che_cosa, str(forge.divise()), attaccanti, str(divise), frecce])
	var animazioni := Movimenti.scelta
	Movimenti.scelta = "spente"  # le carte sono subito al loro posto
	disegna.call()
	# Dieci clic veloci sulla carta, senza ridisegni in mezzo: dieci creature diverse
	clic_carta.call("libera", 10)
	disegna.call()
	clic_giocatore.call(2)
	aspettato.call("dieci al primo", {2: 10}, 1)
	# Nove clic nello stesso punto, con il tavolo ridisegnato ogni volta: il mucchio resta fermo sotto il mouse
	var fermo := tavolo.voli._centro_carta(mucchio.call("libera"))
	# e la creatura appena presa ancora sopra il mucchio, all'inizio del suo movimento: il clic non deve lasciarla
	Movimenti.scelta = "normali"
	for i in 9:
		clic.call(fermo)
		disegna.call()
	Movimenti.scelta = "spente"
	disegna.call()
	clic_giocatore.call(3)
	aspettato.call("nove al secondo", {2: 10, 3: 9}, 2)
	clic_numero.call("libera")
	disegna.call()
	clic_giocatore.call(4)
	aspettato.call("il resto al terzo", {2: 10, 3: 9, 4: 9}, 3)
	# Tre richiamate dal primo, prima che Forge risponda, e mandate al terzo
	clic_carta.call("attacca|giocatore|2", 3)
	clic_giocatore.call(4)
	aspettato.call("tre spostate in fretta", {2: 7, 3: 9, 4: 12}, 3)
	# Lo stesso, con il tavolo ridisegnato fra un clic e l'altro: nessun mucchio si sposta da sotto il mouse
	for tipo in ["attacca|giocatore|4", "attacca|giocatore|3", "attacca|giocatore|2"]:
		fermo = tavolo.voli._centro_carta(mucchio.call(tipo))
		for i in 2:
			clic.call(fermo)
			disegna.call()
		var richiamate: Array = k._richiamate.duplicate()
		if richiamate.size() != 2 or richiamate.any(func(c): return not k._tipo_in_attacco(c).ends_with(tipo.get_slice("|", 2))):
			errori.append("mucchi in attacco: due clic sul mucchio «%s» hanno richiamato %d creature" % [tipo, richiamate.size()])
		clic_giocatore.call(int(tipo.get_slice("|", 2)))
		disegna.call()
	aspettato.call("tre spostate", {2: 7, 3: 9, 4: 12}, 3)
	# Richiamate e lasciate a casa; un clic sul loro numero le rimanda dove erano
	clic_numero.call("attacca|giocatore|3")
	aspettato.call("un mucchio richiamato", {2: 7, 4: 12}, 2)
	clic_numero.call("richiamata")
	aspettato.call("rimandato dov'era", {2: 7, 3: 9, 4: 12}, 3)
	# Scelte e poi lasciate: nessun comando a Forge
	clic_numero.call("attacca|giocatore|3")
	disegna.call()
	k._bersaglio_di.clear()
	disegna.call()
	var mandati := forge.comandi.size()
	clic_numero.call("libera")
	disegna.call()
	clic_numero.call("scelta")
	disegna.call()
	if forge.comandi.size() != mandati or not k._attaccanti_scelti.is_empty():
		errori.append("mucchi in attacco: scegliere e lasciare un mucchio ha mandato comandi a Forge")
	# Uno contro uno: il numero manda tutte, la carta ne richiama una per clic
	for c in s.zona(1, "Battlefield"):
		s.carta(c)["Attacking"] = null
	s.partita()["Players"] = [1, 2]
	k._bersaglio_di.clear()
	k._richiamate.clear()
	k._in_volo.clear()
	disegna.call()
	forge._difensore = 2
	clic_numero.call("libera")
	aspettato.call("uno contro uno, tutte", {2: 28}, 1)
	clic_carta.call("attacca", 2)
	aspettato.call("uno contro uno, due richiamate", {2: 26}, 1)
	# Con un bloccante la creatura bloccata esce dal mucchio
	s.partita()["Phase"] = "COMBAT_DECLARE_BLOCKERS"
	s.partita()["CombatView"][0]["bloccanti"] = [9028]
	tavolo._ridisegna()
	if tavolo._membri.values().any(func(m): return s.partita()["CombatView"][0]["attaccanti"][0] in m):
		errori.append("mucchi in attacco: una creatura bloccata è rimasta nel mucchio")
	tavolo.stato = stato_vero
	tavolo._connessione = connessione_vera
	forge.free()
	Movimenti.scelta = animazioni
	var via := InputEventMouseMotion.new()  # il mouse via dal tavolo
	via.position = Vector2(5, 5)
	via.global_position = via.position
	tavolo.get_viewport().push_input(via, true)
	tavolo._ridisegna()
	return errori


## Bolas's Citadel e simili (segnalazione del beta tester del 27/12/2026: non riusciva a lanciare la prima carta del
## grimorio). La prima carta che puoi guardare si vede sul mucchio e un clic vero la gioca; coperta, o mentre cerchi
## nel grimorio e le vedi tutte, il mucchio resta quello di sempre e il clic non fa niente.
func _verifica_cima_del_grimorio() -> Array:
	var errori: Array = []
	var stato_vero := tavolo.stato
	var connessione_vera := tavolo._connessione
	var animazioni := Movimenti.scelta
	Movimenti.scelta = "spente"
	var forge := ForgeFinta.new()
	var s := StatoPartita.new()
	s.miei = [1]
	s.oggetti = {"partita:1": {"Players": [1, 2], "Turn": 8, "Phase": "MAIN1", "PlayerTurn": 1, "Stack": []}}
	for g in [1, 2]:
		s.oggetti["giocatore:%d" % g] = {"Name": "Tu" if g == 1 else "IA", "Life": 40, "Battlefield": [], "Library": []}
		for i in 3:
			var id: int = 9100 + g * 10 + i
			s.giocatore(g)["Library"].append(id)
			s.oggetti["carta:%d" % id] = {"Nascosta": true, "Zone": "Library", "Controller": g, "Owner": g}
	s.prompt = {"testo": "Priorità"}
	s.pulsanti = {"giocatore": 1, "ok": {"testo": "OK", "attivo": true}, "annulla": {"testo": "", "attivo": false}}
	tavolo.stato = s
	tavolo._connessione = forge
	var scopri := func(id: int) -> void:
		s.carta(id).erase("Nascosta")
		s.carta(id)["CurrentState"] = 0
		s.oggetti["statoCarta:%d" % (id * 16)] = {"Name": "Shivan Dragon", "Type": "Creature - Dragon", "Power": 5, "Toughness": 5}
	var prova := func(che_cosa: String, chi: int, agibili: Array, cima: int, accesa: bool, comandi: Array) -> void:
		s.selezione = {"agibili": agibili, "carte": [], "bersagli": [], "scelte": []}
		forge.comandi.clear()
		tavolo._ridisegna()
		var p: Control = tavolo._piano.radice.get_node_or_null("mucchio_Library_%d" % chi)
		if p == null:
			errori.append("cima del grimorio, %s: il mucchio non c'è" % che_cosa)
			return
		tavolo.prova._premi_punto(Piano3D.rettangolo_sullo_schermo(Rect2(p.position, p.size)).get_center(), true)
		var mandati := forge.comandi.map(func(d: Dictionary) -> int: return int(d.get("id", -1)))
		if s.cima_del_grimorio(chi) != cima or p.has_node("Luce") != accesa or mandati != comandi:
			errori.append("cima del grimorio, %s: si vede %d (attesa %d), accesa %s, il clic gioca %s (atteso %s)" % [
					che_cosa, s.cima_del_grimorio(chi), cima, str(p.has_node("Luce")), str(mandati), str(comandi)])
	prova.call("coperta", 1, [], -1, false, [])
	scopri.call(9110)
	prova.call("giocabile", 1, [9110], 9110, true, [9110])
	prova.call("non giocabile adesso", 1, [], 9110, false, [])
	scopri.call(9120)
	prova.call("scoperta di un avversario", 2, [], 9120, false, [])
	scopri.call(9111)
	prova.call("mentre cerchi nel grimorio", 1, [], -1, false, [])
	tavolo.stato = stato_vero
	tavolo._connessione = connessione_vera
	forge.free()
	Movimenti.scelta = animazioni
	tavolo._ridisegna()
	return errori


## I posti delle carte sulla mappa, con carte inventate, a ogni forma di schermo: a tavolo pieno le creature non si
## coprono e il nome delle terre resta fuori, chi ha poche carte le ha grandi, e una carta che va e viene al limite non fa
## cambiare misura ogni volta.
func _verifica_posti_carte() -> Array:
	var errori: Array = []
	var largo := Schermo.largo
	var inventate := func(da: int, quante: int) -> Array: return range(da, da + quante)
	for schermo: float in [1440.0, 1600.0, 1744.0]:
		Schermo.largo = schermo
		var riquadro := AzioniTavolo.RICHIESTA_3D
		riquadro = Rect2(riquadro.position.x, riquadro.end.y - AzioniTavolo.RICHIESTA_3D_MASSIMA, riquadro.size.x, AzioniTavolo.RICHIESTA_3D_MASSIMA)
		var mucchi := CampoTavolo.testata_3d(CampoTavolo.RIQUADRO_3D_MIO, "giu")
		if Piano3D.rettangolo_sullo_schermo(mucchi).intersects(riquadro):
			errori.append("posti: schermo largo %d, il riquadro della richiesta copre i tuoi mucchi" % int(schermo))
		for quanti: int in [2, 3, 4]:
			for lato: String in MappaTavolo.TERRE[quanti]:
				var r := CampoTavolo.RIQUADRO_3D_UNO if lato == "su" and quanti == 2 else CampoTavolo._rettangolo_riquadro_3d(lato)
				var dove := "a %d, «%s», schermo largo %d" % [quanti, lato, int(schermo)]
				var p := PostiCarte.new(tavolo)
				# Poche carte: le più grandi
				var poche: Array = p._scegli(1, quanti, [inventate.call(910000, 2), [], inventate.call(930000, 2)], r, lato)
				if (poche[0] as PostiCarte.Gruppo).misura != p._misure(quanti)[0][0] and (poche[-1] as PostiCarte.Gruppo).misura != p._misure(quanti)[0][0]:
					errori.append("posti: %s con quattro carte non sono le più grandi" % dove)
				# Tavolo pieno: nessuna creatura coperta, di ogni terra si vede il nome
				for creature: int in ([6, 9, 12] if quanti > 2 else [6, 8, 9, 10, 12, 15]):
					var carte := [inventate.call(910000, 7), inventate.call(920000, 4), inventate.call(930000, creature)]
					p._gruppi[1] = [lato, p._scegli(1, quanti, carte, r, lato)]
					var posti: Array = []
					p.metti(1, 0.0, posti)
					if lato == "giu" and posti.any(func(q: Array) -> bool:
						return Piano3D.rettangolo_sullo_schermo(Rect2(q[1], q[2])).intersects(riquadro)):
						errori.append("posti: %s con %d creature il riquadro della richiesta copre una carta" % [dove, creature])
					if posti.size() != 11 + creature:
						errori.append("posti: %s con %d creature ci sono %d carte invece di %d" % [dove, creature, posti.size(), 11 + creature])
					for i in posti.size():
						var a := Rect2(posti[i][1], posti[i][2])
						var nome := Rect2(a.position, Vector2(a.size.x, a.size.y * 0.3))
						for k in posti.size():
							var b := Rect2(posti[k][1], posti[k][2])
							if k != i and (int(posti[i][0]) >= 930000 and a.grow(-0.5).intersects(b) or k > i and nome.grow(-0.5).intersects(b)):
								errori.append("posti: %s con %d creature una carta ne copre un'altra" % [dove, creature])
								break
				# Al limite fra due misure: la carta va e viene, la misura no
				for creature in range(3, 14):
					var q := PostiCarte.new(tavolo)
					for giro in 6:
						q._scegli(1, quanti, [inventate.call(910000, 6), [], inventate.call(930000, creature + giro % 2)], r, lato)
					if q._cambi > 1:
						errori.append("posti: %s fra %d e %d creature la misura cambia %d volte" % [dove, creature, creature + 1, q._cambi])
	Schermo.largo = largo
	return errori


## Prova: con 29 carte in mano il mouse trova la striscia di ognuna, in alto e in fondo allo schermo, anche con una carta
## vicina alzata o scelta (beta tester, 27/12/2026: scorrendo la mano se ne alzavano 6).
func _verifica_mano_piena() -> Array:
	var errori: Array = []
	var mano := tavolo.mano
	var vera := mano._mano_3d
	var finta := Control.new()
	mano._mano_3d = []
	for i in 29:
		var k := i - 14.0
		var gradi := k * ManoTavolo.MANO_3D_ANGOLO_MAX / 14.0
		var pos := Vector2(300.0 + 25.0 * i, ManoTavolo.MANO_3D_Y + 0.2 * gradi * gradi) + (ManoTavolo.MANO_3D_SCELTA if i % 5 == 0 else Vector2.ZERO)
		mano._mano_3d.append({"vista": finta, "id": i, "pos": pos, "rot": deg_to_rad(gradi), "indice": i})
	for e in mano._mano_3d:
		for giu in [50.0, 110.0]:
			var perno := ManoTavolo.MANO_3D_PERNO
			var punto: Vector2 = Vector2(e["pos"]) + perno + (Vector2(10.0, giu) - perno).rotated(e["rot"])
			if mano._a_riposo_sotto(punto) != int(e["id"]):
				errori.append("mano di 29 carte: sulla carta %d il mouse prende la %d" % [e["id"], mano._a_riposo_sotto(punto)])
	mano._mano_3d = vera
	finta.free()
	return errori
