## I controlli di fine partita (solo con --prova) su finestre delle richieste, pila, mano iniziale e freccia dei bersagli:
## si disegnano con dati inventati, perché nelle partite della CI alcune richieste non capitano mai.
class_name VerificheFinestre
extends RefCounted

var tavolo: Tavolo


func _init(t: Tavolo) -> void:
	tavolo = t


## Prova: la mano iniziale si è vista grande al centro durante la partita (la domanda «Vuoi tenere la mano?»).
## Poi, con una mano finta, la carta scelta per il fondo del grimorio (mulligan) si disegna abbassata.
## Il pilota non fa mulligan: cambierebbe tutta la partita della CI. Il clic sulla carta è quello del tavolo.
func _verifica_mano_iniziale() -> Array:
	var errori: Array = []
	if tavolo.finestre._mano_iniziale_disegnata == 0:
		errori.append("la mano iniziale non si è mai vista al centro")
	var io := tavolo.stato.io()
	var finta: Array = []
	# Carte scoperte, dritte e non raggruppate, come in una mano vera
	for g in tavolo.stato.giocatori():
		for c in tavolo.stato.zona(g, "Graveyard") + tavolo.stato.zona(g, "Battlefield"):
			if not tavolo.stato.stato_carta(c).is_empty() and not tavolo.campo._tappata(c) and int(tavolo._quante.get(c, 1)) == 1 \
					and not tavolo._membri.has(c) and finta.size() < 7:
				finta.append(c)
	if finta.size() < 2:
		return errori + ["carte insufficienti per la prova della mano iniziale"]
	var giocatore := tavolo.stato.giocatore(io)
	var mano_vera: Variant = giocatore.get("Hand")
	var selezione_vera := tavolo.stato.selezione
	var prompt_vero := tavolo.stato.prompt
	var pulsanti_veri := tavolo.stato.pulsanti
	giocatore["Hand"] = finta
	tavolo.stato.selezione = {"scelte": [{"rif": "carta", "id": finta[1]}]}
	tavolo.stato.prompt = {"testo": "Poni 1 carte in fondo al tuo grimorio"}
	tavolo.stato.pulsanti = {"ok": {"testo": "OK", "attivo": true}, "annulla": {"testo": "Auto", "attivo": false}}
	tavolo._ridisegna()
	tavolo._quante.clear()
	tavolo.finestre._mano_iniziale(io)
	tavolo._da_ridisegnare = false
	var prima: Dictionary = tavolo._dove.get(finta[0], {})
	var scelta: Dictionary = tavolo._dove.get(finta[1], {})
	if prima.is_empty() or scelta.is_empty() or prima["misura"] != FinestreTavolo.MANO_GRANDE:
		errori.append("mano iniziale: carte non disegnate grandi")
	elif float(scelta["pos"].y) - float(prima["pos"].y) < 20.0:
		errori.append("mano iniziale: la carta scelta per il fondo non è abbassata (%s contro %s)" % [scelta["pos"], prima["pos"]])
	if tavolo._cartella_foto != "":
		await tavolo.prova._scatta("mano-iniziale.png")
	# Chi inizia la partita (a più giocatori): i giocatori sono pulsanti cliccabili dentro la finestra
	giocatore["Hand"] = []
	var bersagli: Array = []
	for g in tavolo.stato.giocatori():
		bersagli.append({"rif": "giocatore", "id": g})
	tavolo.stato.selezione = {"bersagli": bersagli, "scelte": [bersagli[-1]]}
	tavolo.stato.prompt = {"testo": "Giocatore, hai vinto il lancio della moneta.\n\nChi vuoi che inizi la partita? (Clicca sul ritratto)"}
	tavolo.stato.pulsanti = {"ok": {"testo": "OK", "attivo": true}, "annulla": {"testo": "Annulla", "attivo": false}}
	tavolo.finestre._pulsanti_giocatori_iniziali.clear()
	tavolo._ridisegna()
	tavolo.finestre._mano_iniziale(io)
	tavolo._da_ridisegnare = false
	if tavolo.finestre._pulsanti_giocatori_iniziali.size() != bersagli.size():
		errori.append("chi inizia: %d pulsanti per %d giocatori" % [tavolo.finestre._pulsanti_giocatori_iniziali.size(), bersagli.size()])
	for b in tavolo.finestre._pulsanti_giocatori_iniziali:
		var pulsante: Button = b
		if pulsante.disabled or pulsante.text == "" or not pulsante.is_inside_tree():
			errori.append("chi inizia: pulsante «%s» non cliccabile" % pulsante.text)
		if not tavolo.finestre._finestra_inizio.encloses(Rect2(pulsante.position, pulsante.size)):
			errori.append("chi inizia: pulsante «%s» fuori dalla finestra" % pulsante.text)
	if tavolo._cartella_foto != "":
		await tavolo.prova._scatta("chi-inizia.png")
	giocatore["Hand"] = mano_vera
	tavolo.stato.selezione = selezione_vera
	tavolo.stato.prompt = prompt_vero
	tavolo.stato.pulsanti = pulsanti_veri
	tavolo._ridisegna()
	return errori


## Prova: le frecce d'attacco verso lo stesso bersaglio stanno in un ventaglio, con le punte vicine ma staccate, e non si
## tagliano mai: di fronte e di fianco, con pochi e con tanti attaccanti. Un attaccante bloccato divide il gruppo.
func _verifica_ventaglio() -> Array:
	var errori: Array = []
	for quanti in [1, 2, 5, 12]:
		var partenze: Array = range(quanti).map(func(i: int) -> Vector2: return Vector2(100.0 + 80.0 * i, 500.0))
		var x := StradeFrecce.arrivi_di_fronte(partenze.map(func(p: Vector2) -> float: return p.x), 40.0, 1300.0)
		var lati := StradeFrecce.in_fila(200.0, quanti, StradeFrecce.PASSO_LATI, 0.0, 400.0)
		var di_fronte: Array = []
		var di_fianco: Array = []
		for i in quanti:
			di_fronte.append(StradeFrecce.strada(partenze[i], Vector2.UP, Vector2(x[i], 200.0), Vector2.UP))
			di_fianco.append(StradeFrecce.strada(partenze[i], Vector2.UP, Vector2(60.0, 400.0 - lati[i]), Vector2.LEFT))
			if i > 0 and (x[i] - x[i - 1] < StradeFrecce.PASSO - 0.1 or absf(x[i] - partenze[i].x) > StradeFrecce.SPOSTAMENTO + 0.1):
				errori.append("ventaglio di %d frecce: la %d arriva a %.0f, la precedente a %.0f" % [quanti, i, x[i], x[i - 1]])
		for strade in [di_fronte, di_fianco]:
			for i in quanti:
				for j in range(i + 1, quanti):
					if _si_tagliano(strade[i], strade[j]):
						errori.append("ventaglio di %d frecce: la %d e la %d si tagliano" % [quanti, i, j])
	if StradeFrecce.vicini([1, 2, 3, 4, 5], [1, 2, 4, 5]) != [[1, 2], [4, 5]]:
		errori.append("ventaglio: chi è bloccato non divide il gruppo")
	return errori


static func _si_tagliano(una: PackedVector2Array, altra: PackedVector2Array) -> bool:
	for i in range(1, una.size()):
		for j in range(1, altra.size()):
			if Geometry2D.segment_intersects_segment(una[i - 1], una[i], altra[j - 1], altra[j]) != null:
				return true
	return false


## Prova: la freccia del bersaglio con dati fissi, sul tavolo vero di fine partita.
## Il velo non tocca mai l'illustrazione; il tratteggio alterna pieni e vuoti e finisce sulla punta.
func _verifica_mira() -> Array:
	var errori: Array = []
	for terra in [false, true]:
		for r in CartaVista.pezzi_velo(terra):
			if (r as Rect2).intersects(CartaVista.area_arte(terra)):
				errori.append("il velo copre l'illustrazione (terra %s): %s" % [terra, str(r)])
	var linea := Frecce.punti(Vector2(1176, 205), Vector2(700, 360))
	var tratti := Frecce.tratteggio(linea, 14.0, 10.0)
	var lunghezza := 0.0
	for i in range(1, linea.size()):
		lunghezza += linea[i - 1].distance_to(linea[i])
	if tratti.size() < int(lunghezza / 24.0) or (tratti[-1] as PackedVector2Array)[-1] != linea[linea.size() - 1]:
		errori.append("tratteggio della freccia sbagliato: %d tratti su %d punti di linea" % [tratti.size(), int(lunghezza)])
	# Una carta in campo come scelta valida e la pila vuota: la freccia parte dalla prima riga della pila.
	# Solo carte disegnate adesso: _dove ricorda anche posti vecchi (dalla 0.5.0-alpha.7 la freccia li ignora)
	var carta := -1
	for c in tavolo._dove:
		if TestiTavolo._parola(tavolo.stato.carta(c).get("Zone")) == "Battlefield" and tavolo.voli._disegnata(c):
			carta = c
			break
	if carta < 0:
		return errori + ["nessuna carta in campo per la prova della freccia del bersaglio"]
	var selezione_vera := tavolo.stato.selezione
	tavolo.stato.selezione = {"carte": [carta], "bersagli": []}
	var m := tavolo.combattimento._mira_su(tavolo.voli._centro_carta(carta))
	if m.is_empty() or m["a"] != tavolo.voli._centro_carta(carta):
		errori.append("freccia del bersaglio: la carta %d sotto il mouse non è stata trovata" % carta)
	if not tavolo.combattimento._mira_su(Vector2(5, 895)).is_empty():
		errori.append("freccia del bersaglio su un punto vuoto del tavolo")
	if tavolo._cartella_foto != "" and not m.is_empty():
		var dir: Vector2 = (m["a"] - m["da"]).normalized()
		tavolo.combattimento._mira.frecce = [{"da": m["da"], "a": m["a"] - dir * 30.0, "tipo": "bersaglio", "inizio": 0, "durata": 1}]
		tavolo.combattimento._mira.queue_redraw()
		await tavolo.prova._scatta("freccia-bersaglio.png")
	tavolo.combattimento._mira.frecce.clear()
	tavolo.combattimento._mira.queue_redraw()
	tavolo.stato.selezione = selezione_vera
	return errori


## Le richieste a scelta e la divisione del danno sono rare con i mazzi semplici: qui si disegnano
## con dati inventati e si usano i loro comandi, perché ogni riga di codice del riquadro giri nella CI.
func _verifica_finestre() -> Array:
	var errori: Array = []
	var io := tavolo.stato.io()
	var carte: Array = []
	for g in tavolo.stato.giocatori():
		for c in tavolo.stato.zona(g, "Battlefield") + tavolo.stato.zona(g, "Graveyard"):
			if not tavolo.stato.stato_carta(c).is_empty():
				carte.append(c)
	if carte.size() < 3:
		return ["carte scoperte insufficienti per la verifica dei riquadri"]

	# Foto della carta ingrandita al passaggio del mouse: cornice, testo, illustratore e copyright
	if tavolo._cartella_foto != "":
		var scelta: int = carte[0]
		for c in carte:
			if tavolo.stato.stato_carta(c).get("Power") != null:
				scelta = c
				break
		tavolo._ridisegna()
		tavolo.zoom._mostra_dettaglio(scelta, false)
		tavolo._da_ridisegnare = false
		await tavolo.prova._scatta("carta-ingrandita.png")
		tavolo.zoom._togli_dettaglio()
		# Foto della fila «Attaccanti» mentre blocchi (prova a 4 del 13/12/2026), con le carte del tavolo
		if tavolo._a_piu:
			tavolo.combattimento._attaccanti_finti = carte.slice(0, mini(carte.size(), 12))
			tavolo._ridisegna()
			tavolo._da_ridisegnare = false
			await tavolo.prova._scatta("fila-attaccanti.png")
			tavolo.combattimento._attaccanti_finti = []

	tavolo.stato.richiesta = {"tipo": "assegnaDanno", "richiesta": -10, "attaccante": carte[0],
		"bloccanti": [{"carta": carte[1], "letale": 2}, {"carta": carte[2], "letale": 1}],
		"difensore": {"rif": "giocatore", "id": io}, "danno": 4, "ordineLibero": false, "proposta": [2, 1, 1]}
	tavolo._ridisegna()
	tavolo.finestre._finestra_richiesta()
	if tavolo.prova._conta_pulsanti("Conferma") != 1 or tavolo.prova._conta_pulsanti("+") != 3:
		errori.append("riquadro del danno incompleto")
	if tavolo._cartella_foto != "":
		tavolo._da_ridisegnare = false
		await tavolo.prova._scatta("riquadro-danno.png")
	tavolo.numeri._cambia_danno(2, -1)
	tavolo.numeri._cambia_danno(0, 1)
	if tavolo.numeri._danni != [3, 1, 0]:
		errori.append("divisione del danno non aggiornata: %s" % str(tavolo.numeri._danni))
	# Il danno al giocatore c'è solo finché ogni bloccante ha quello letale
	tavolo.numeri._cambia_danno(0, -1)
	tavolo.numeri._cambia_danno(2, 1)
	tavolo.numeri._cambia_danno(1, -1)
	if tavolo.numeri._danni != [2, 0, 0]:
		errori.append("danno al giocatore con un bloccante scoperto: %s" % str(tavolo.numeri._danni))
	tavolo.numeri._cambia_danno(1, 1)

	# Testi lunghi (modalità): due da scegliere su tre, poi Conferma
	tavolo.stato.richiesta = {"tipo": "richiesta", "richiesta": -11, "metodo": "getChoices", "testo": "Scegli due modalità",
		"titolo": "", "carta": carte[0],
		"opzioni": [{"testo": "uno"}, {"testo": "due"}, {"testo": "tre"}], "min": 1, "max": 2, "predefinite": [0]}
	tavolo.prova._finestra_prova()
	if tavolo.finestre._forma_vista != "testi" or tavolo.prova._conta_pulsanti("Conferma · 1 (da 1 a 2)") != 1 or tavolo.prova._conta_pulsanti("✓  uno") != 1 \
			or tavolo.prova._conta_pulsanti("tre") != 1:
		errori.append("riquadro delle modalità incompleto: forma %s, Conferma %d, «✓  uno» %d, «tre» %d" % [tavolo.finestre._forma_vista,
			tavolo.prova._conta_pulsanti("Conferma · 1 (da 1 a 2)"), tavolo.prova._conta_pulsanti("✓  uno"), tavolo.prova._conta_pulsanti("tre")])
	tavolo.finestre._scegli_opzione(2, false, 2)
	if tavolo._cartella_foto != "":
		tavolo.prova._finestra_prova()
		await tavolo.prova._scatta("riquadro-scelta.png")
	if tavolo.finestre._scelte_richiesta != [0, 2]:
		errori.append("scelta multipla non aggiornata: %s" % str(tavolo.finestre._scelte_richiesta))

	# Carte (cercare nel grimorio): 14 carte vere, la ricerca per nome nasconde le altre senza ridisegnare
	var opzioni: Array = []
	for i in 14:
		opzioni.append({"testo": "carta", "rif": {"rif": "carta", "id": carte[i % carte.size()]}})
	tavolo.stato.richiesta = {"tipo": "richiesta", "richiesta": -12, "metodo": "getChoices", "testo": "Cerca una carta",
		"titolo": "", "carta": null, "opzioni": opzioni, "min": 1, "max": 1, "predefinite": []}
	tavolo.prova._finestra_prova()
	if tavolo.finestre._forma_vista != "carte" or tavolo.finestre._griglia_richiesta.get_child_count() != 14 or tavolo.prova._conta_pulsanti("Conferma · 0 di 1") != 1:
		errori.append("riquadro delle carte incompleto: forma %s, celle %d" % [tavolo.finestre._forma_vista, tavolo.finestre._griglia_richiesta.get_child_count()])
	tavolo.finestre._scegli_opzione(3, false, 1)
	tavolo.prova._finestra_prova()
	if tavolo.finestre._scelte_richiesta != [3] or tavolo.prova._conta_pulsanti("Conferma · 1 di 1") != 1:
		errori.append("scelta della carta non aggiornata: %s" % str(tavolo.finestre._scelte_richiesta))
	var nome := String(tavolo.finestre._griglia_richiesta.get_child(0).get_meta("nome"))
	tavolo.finestre._filtro_richiesta = nome.left(4)
	tavolo.finestre._filtra_carte()
	var visibili := 0
	for cella in tavolo.finestre._griglia_richiesta.get_children():
		if (cella as Control).visible:
			visibili += 1
			if not String(cella.get_meta("nome")).to_lower().contains(nome.left(4).to_lower()):
				errori.append("ricerca «%s»: resta visibile «%s»" % [nome.left(4), cella.get_meta("nome")])
	if visibili == 0:
		errori.append("ricerca «%s»: nessuna carta visibile" % nome.left(4))
	tavolo.finestre._filtro_richiesta = ""
	tavolo.finestre._filtra_carte()
	if tavolo._cartella_foto != "":
		await tavolo.prova._scatta("riquadro-carte.png")

	# Numero (quanto vale X): da 0 a 5 più «Altro numero», − e + spostano il valore
	var numeri: Array = []
	for i in 6:
		numeri.append({"testo": str(i)})
	numeri.append({"testo": "Altro numero…"})
	tavolo.stato.richiesta = {"tipo": "richiesta", "richiesta": -13, "metodo": "getChoices", "testo": "Quanto vale X?",
		"titolo": "", "carta": carte[0], "opzioni": numeri, "min": 0, "max": 1, "predefinite": []}
	tavolo.prova._finestra_prova()
	for passo in [1, 1, -1, 1, 1]:
		tavolo.numeri._sposta_numero(passo)
	tavolo.prova._finestra_prova()
	if tavolo.finestre._forma_vista != "numero" or tavolo.finestre._scelte_richiesta != [3] or tavolo.prova._conta_pulsanti("Conferma · 3") != 1 \
			or tavolo.prova._conta_pulsanti("Annulla") != 1:
		errori.append("riquadro del numero sbagliato: forma %s, scelta %s" % [tavolo.finestre._forma_vista, str(tavolo.finestre._scelte_richiesta)])
	for k in 10:
		tavolo.numeri._sposta_numero(1)
	if tavolo.finestre._scelte_richiesta != [5]:
		errori.append("il numero supera il massimo o tocca «Altro numero»: %s" % str(tavolo.finestre._scelte_richiesta))
	if tavolo._cartella_foto != "":
		tavolo.prova._finestra_prova()
		await tavolo.prova._scatta("riquadro-numero.png")

	# Carte rivelate: niente da scegliere, solo «Ho visto»
	tavolo.stato.richiesta = {"tipo": "richiesta", "richiesta": -14, "metodo": "getChoices", "testo": "L'IA rivela",
		"titolo": "", "carta": null, "opzioni": opzioni.slice(0, 3), "min": 0, "max": 0, "predefinite": []}
	tavolo.prova._finestra_prova()
	if tavolo.finestre._forma_vista != "rivela" or tavolo.prova._conta_pulsanti("Ho visto") != 1 or tavolo.finestre._griglia_richiesta.get_child_count() != 3:
		errori.append("riquadro delle carte rivelate incompleto: forma %s" % tavolo.finestre._forma_vista)
	if tavolo._cartella_foto != "":
		await tavolo.prova._scatta("riquadro-rivela.png")

	# Domanda sì/no: un clic risponde subito
	tavolo.stato.richiesta = {"tipo": "richiesta", "richiesta": -15, "metodo": "confirm", "testo": "Vuoi pagare?",
		"titolo": "", "carta": carte[0], "opzioni": [{"testo": "Sì"}, {"testo": "No"}], "min": 1, "max": 1,
		"predefinite": [0], "coinvolte": [carte[1]]}
	tavolo.prova._finestra_prova()
	if tavolo.finestre._forma_vista != "domanda" or tavolo.prova._conta_pulsanti("✓  Sì") != 1 or tavolo.prova._conta_pulsanti("No") != 1:
		errori.append("riquadro della domanda incompleto: forma %s" % tavolo.finestre._forma_vista)
	if tavolo.prova._conta_pulsanti("Annulla") != 0:
		errori.append("la domanda sì/no ha «Annulla»: Forge vuole una risposta")

	# Prova a 4 del 13/12/2026 (War Room): la scelta dell'abilità si può annullare
	tavolo.stato.richiesta = {"tipo": "richiesta", "richiesta": -27, "metodo": "getAbilityToPlay",
		"testo": "Che cosa vuoi fare con questa carta?", "titolo": "", "carta": carte[0], "min": 0, "max": 1,
		"predefinite": [0], "opzioni": [{"testo": "{T}: Add {C}."}, {"testo": "{3}, {T}: Draw a card."}]}
	tavolo.prova._finestra_prova()
	if tavolo.finestre._forma_vista != "domanda" or tavolo.prova._conta_pulsanti("Annulla") != 1:
		errori.append("la scelta dell'abilità non si può annullare: forma %s" % tavolo.finestre._forma_vista)

	# Ordinare tre abilità: ◀ ▶ e lo scambio (quello del trascinamento) cambiano l'ordine,
	# «Ordine predefinito» lo rimette come lo propone Forge
	tavolo.stato.richiesta = {"tipo": "richiesta", "richiesta": -16, "metodo": "order", "titolo": "Ordina le abilità",
		"testo": "Si risolve per prima: il primo in alto", "carta": null, "min": 3, "max": 3, "predefinite": [0, 1, 2],
		"opzioni": [{"testo": "Abilità innescata A", "carta": carte[0]},
			{"testo": "B", "rif": {"rif": "carta", "id": carte[1]}}, {"testo": "C"}]}
	tavolo.prova._finestra_prova()
	if tavolo.finestre._forma_vista != "ordina" or tavolo.prova._conta_pulsanti("Conferma l'ordine") != 1 or tavolo.prova._conta_pulsanti("▲") != 3:
		errori.append("riquadro dell'ordine incompleto: forma %s" % tavolo.finestre._forma_vista)
	tavolo.finestre._sposta_ordine(0, 1)
	tavolo.finestre._scambia_ordine(2, 0)
	tavolo.finestre._sposta_ordine(0, -1)
	if tavolo.finestre._scelte_richiesta != [2, 0, 1]:
		errori.append("ordine non aggiornato: %s invece di [2, 0, 1]" % str(tavolo.finestre._scelte_richiesta))
	tavolo.prova._finestra_prova()
	if tavolo._cartella_foto != "":
		await tavolo.prova._scatta("riquadro-ordine.png")
	for b in tavolo._livello.find_children("*", "Button", true, false):
		if (b as Button).text == "Ordine predefinito":
			(b as Button).pressed.emit()
	if tavolo.finestre._scelte_richiesta != [0, 1, 2]:
		errori.append("«Ordine predefinito» non rimette l'ordine di Forge: %s" % str(tavolo.finestre._scelte_richiesta))
	errori.append_array(await _verifica_finestre_fase6(carte))
	tavolo.stato.richiesta = {}
	tavolo._ridisegna()
	return errori


## Le tre finestre della Issue #36 (Fase 6): dividere, scegliere alcune carte in ordine, numero oltre l'elenco
## e numero scritto. Richieste inventate con carte e giocatori veri della partita.
func _verifica_finestre_fase6(carte: Array) -> Array:
	var errori: Array = []
	var altri: Array = []
	for g in tavolo.stato.giocatori():
		if g != tavolo.stato.io():
			altri.append(g)
	# Dividere 3 danni tra una creatura e un giocatore, almeno 1 ciascuno (Arc Lightning)
	tavolo.stato.richiesta = {"tipo": "dividi", "richiesta": -20, "carta": carte[0], "etichetta": "danno", "danno": true,
		"quantita": 3, "almenoUno": true, "proposta": [2, 1],
		"voci": [{"testo": "creatura", "rif": {"rif": "carta", "id": carte[1]}, "massimo": 3, "letale": 2},
			{"testo": "giocatore", "rif": {"rif": "giocatore", "id": altri[0]}, "massimo": 3}]}
	tavolo.prova._finestra_prova()
	if tavolo.prova._conta_pulsanti("Conferma") != 1 or tavolo.prova._conta_pulsanti("+") != 2 or tavolo.prova._spento("Conferma"):
		errori.append("finestra «dividi» incompleta o Conferma spenta con la proposta valida")
	if not tavolo.prova._contiene_testo(tavolo._livello, "letale"):
		errori.append("finestra «dividi»: manca «letale» sulla creatura con 2 danni su 2")
	if tavolo._cartella_foto != "":
		await tavolo.prova._scatta("riquadro-dividi.png")
	tavolo.numeri._cambia_danno(1, -1)
	tavolo.prova._finestra_prova()
	if tavolo.numeri._danni != [2, 0] or not tavolo.prova._spento("Conferma"):
		errori.append("finestra «dividi»: con un bersaglio a 0 Conferma deve spegnersi (%s)" % str(tavolo.numeri._danni))
	tavolo.numeri._cambia_danno(1, 1)
	tavolo.numeri._cambia_danno(0, -1)
	tavolo.numeri._cambia_danno(1, 1)
	tavolo.prova._finestra_prova()
	if tavolo.numeri._danni != [1, 2] or tavolo.prova._spento("Conferma"):
		errori.append("finestra «dividi»: divisione 1 e 2 non accettata (%s)" % str(tavolo.numeri._danni))
	# La carta che causa la scelta, grande a sinistra della finestra (prova del 10/12/2026)
	if tavolo.finestre._carta_che_chiede_vista != carte[0]:
		errori.append("finestra «dividi»: manca la carta grande che causa la scelta (%d)" % tavolo.finestre._carta_che_chiede_vista)

	# Mana di tre colori (Orb of Dragonkind, prova del 10/12/2026): icone, righe tutte visibili, Conferma leggibile
	tavolo.stato.richiesta = {"tipo": "dividi", "richiesta": -24, "carta": null, "fonte": carte[1], "etichetta": "mana",
		"danno": false, "quantita": 2, "almenoUno": false, "proposta": [2, 0, 0],
		"voci": [{"testo": "Rosso", "mana": "R", "massimo": 2}, {"testo": "Verde", "mana": "G", "massimo": 2},
			{"testo": "Blu", "mana": "U", "massimo": 2}]}
	tavolo.finestre._carta_che_chiede_vista = -1
	tavolo.prova._finestra_prova()
	var scorrevoli := tavolo._livello.find_children("*", "ScrollContainer", true, false).filter(
			func(x): return (x as ScrollContainer).vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED)
	if tavolo.prova._conta_pulsanti("+") != 3 or not scorrevoli.is_empty() or tavolo.finestre._carta_che_chiede_vista != carte[1]:
		errori.append("finestra del mana: + %d, elenchi che scorrono %d, carta %d" % [tavolo.prova._conta_pulsanti("+"), scorrevoli.size(), tavolo.finestre._carta_che_chiede_vista])
	if tavolo._cartella_foto != "":
		await tavolo.prova._scatta("riquadro-mana.png")

	# Profetizza 2: da nessuna a tutte in fondo; il numero è l'ordine di scelta
	tavolo.stato.richiesta = {"tipo": "richiesta", "richiesta": -21, "metodo": "order", "testo": "Seleziona le carte da mettere in fondo al tuo grimorio",
		"titolo": "", "carta": null, "gruppo": "Carte da mettere sul fondo", "min": 0, "max": 2, "predefinite": [],
		"opzioni": [{"testo": "a", "rif": {"rif": "carta", "id": carte[0]}}, {"testo": "b", "rif": {"rif": "carta", "id": carte[1]}}]}
	tavolo.prova._finestra_prova()
	if tavolo.finestre._forma_vista != "sottoinsieme" or tavolo.prova._conta_pulsanti("Conferma · 0") != 1 or not tavolo.prova._contiene_testo(tavolo._livello, "Carte da mettere sul fondo"):
		errori.append("finestra del sottoinsieme incompleta: forma %s" % tavolo.finestre._forma_vista)
	tavolo.finestre._scegli_opzione(1, false, 2)
	tavolo.finestre._scegli_opzione(0, false, 2)
	tavolo.prova._finestra_prova()
	if tavolo.finestre._scelte_richiesta != [1, 0] or tavolo.prova._conta_pulsanti("Conferma · 2") != 1:
		errori.append("sottoinsieme: scelte %s invece di [1, 0]" % str(tavolo.finestre._scelte_richiesta))
	tavolo.finestre._scegli_opzione(1, false, 2)
	tavolo.prova._finestra_prova()
	if tavolo.finestre._scelte_richiesta != [0]:
		errori.append("sottoinsieme: un secondo clic non rimette la carta fra quelle che restano (%s)" % str(tavolo.finestre._scelte_richiesta))
	if tavolo._cartella_foto != "":
		await tavolo.prova._scatta("riquadro-sottoinsieme.png")

	# Quanto vale X, oltre 9: «Altro…» con il numero
	var numeri: Array = []
	for i in 10:
		numeri.append({"testo": str(i)})
	numeri.append({"testo": "Altro..."})
	tavolo.stato.richiesta = {"tipo": "richiesta", "richiesta": -22, "metodo": "getChoices", "testo": "Quanto vale X?",
		"titolo": "", "carta": carte[0], "opzioni": numeri, "min": 0, "max": 1, "predefinite": [], "altroNumero": true}
	tavolo.prova._finestra_prova()
	for k in 12:
		tavolo.numeri._sposta_numero(1)
	tavolo.prova._finestra_prova()
	if tavolo.finestre._forma_vista != "numero" or tavolo.numeri._numero_libero != 12 or tavolo.finestre._scelte_richiesta != [10] or tavolo.prova._conta_pulsanti("Conferma · 12") != 1:
		errori.append("numero oltre l'elenco: valore %d, scelta %s" % [tavolo.numeri._numero_libero, str(tavolo.finestre._scelte_richiesta)])
	if tavolo._livello.find_children("*", "LineEdit", true, false).is_empty():
		errori.append("numero oltre l'elenco: manca il campo per scriverlo")
	for k in 4:
		tavolo.numeri._sposta_numero(-1)
	if tavolo.numeri._numero_libero != -1 or tavolo.finestre._scelte_richiesta != [8]:
		errori.append("numero oltre l'elenco: tornando a 8 deve valere l'opzione 8 (%d, %s)" % [tavolo.numeri._numero_libero, str(tavolo.finestre._scelte_richiesta)])
	tavolo.numeri._imposta_numero(25)
	if tavolo._cartella_foto != "":
		tavolo.prova._finestra_prova()
		await tavolo.prova._scatta("riquadro-numero-oltre.png")

	# X da pagare con il mana (Leyline Tyrant, prova a 4 del 13/12/2026): quanto puoi pagare, che cosa ottieni,
	# avviso se scegli troppo e «Il massimo»
	var con_mana := numeri.duplicate(true)
	tavolo.stato.richiesta = {"tipo": "richiesta", "richiesta": -24, "metodo": "getChoices",
		"testo": "Scegli any amount of red mana to pay per Leyline Tyrant", "titolo": "", "carta": carte[0],
		"opzioni": con_mana, "min": 1, "max": 1, "predefinite": [], "altroNumero": true,
		"mana": {"colore": "R", "puoi": 2, "riserva": 1, "effetto": "When you do, Leyline Tyrant deals that much damage to any target."}}
	tavolo.prova._finestra_prova()  # la richiesta nuova azzera il numero scelto: si sceglie dopo averla aperta
	tavolo.numeri._imposta_numero(3)
	tavolo.prova._finestra_prova()
	if not tavolo.prova._testo_presente("Puoi pagare ancora al massimo 2 mana rosso (1 già nella tua riserva).") \
			or not tavolo.prova._testo_presente("Con 3 non riuscirai a pagare: il massimo è 2.") or tavolo.prova._conta_pulsanti("Il massimo · 2") != 1:
		var viste: Array = []
		for l in tavolo._livello.find_children("*", "Label", true, false):
			if (l as Label).text.contains("pagare") or (l as Label).text.contains("Paghi"):
				viste.append((l as Label).text)
		errori.append("scelta di X: mancano il mana che puoi pagare, l'avviso o «Il massimo» (forma %s, scritte %s, pulsanti %d)" % [
				tavolo.finestre._forma_vista, str(viste), tavolo.prova._conta_pulsanti("Il massimo · 2")])
	tavolo.numeri._imposta_numero(2)
	tavolo.prova._finestra_prova()
	if not tavolo.prova._testo_presente("Paghi 2 mana rosso: X = 2 per «When you do, Leyline Tyrant deals that much damage to any target.»") \
			or tavolo.prova._conta_pulsanti("Il massimo · 2") != 0:
		errori.append("scelta di X: con 2 deve dire che cosa ottieni, senza «Il massimo»")
	if tavolo._cartella_foto != "":
		await tavolo.prova._scatta("riquadro-numero-mana.png")
	if not TestiTavolo.senza_pagamento_automatico({"ok": {"testo": "Auto", "attivo": false}}) \
			or TestiTavolo.senza_pagamento_automatico({"ok": {"testo": "Auto", "attivo": true}}) \
			or TestiTavolo.senza_pagamento_automatico({"ok": {"testo": "OK", "attivo": false}}):
		errori.append("pagamento: l'avviso «Auto spento» non riconosce il pulsante")

	# Numero scritto (dopo «Altro…», quando il ponte non lo conosce già)
	tavolo.stato.richiesta = {"tipo": "richiesta", "richiesta": -23, "metodo": "showInputDialog",
		"testo": "Inserisci un numero compreso tra 0 e 30:", "titolo": "Quante volte?", "carta": null, "opzioni": [],
		"min": 0, "max": 0, "predefinite": [], "numerico": true, "iniziale": ""}
	tavolo.prova._finestra_prova()
	if tavolo.finestre._forma_vista != "scrivi" or tavolo.prova._conta_pulsanti("Annulla") != 1 or not tavolo.prova._spento("Conferma"):
		errori.append("finestra del numero scritto: forma %s, Conferma deve essere spenta senza numero" % tavolo.finestre._forma_vista)
	tavolo.numeri._sposta_scritto(1)
	tavolo.numeri._sposta_scritto(1)
	tavolo.prova._finestra_prova()
	if tavolo.numeri._testo_scritto != "2" or tavolo.prova._spento("Conferma"):
		errori.append("numero scritto: − e + non funzionano (%s)" % tavolo.numeri._testo_scritto)
	tavolo.numeri._testo_scritto = "dodici"
	if tavolo.numeri._scritto_valido():
		errori.append("numero scritto: «dodici» non deve valere")
	if PilotaAutomatico.numero_suggerito(tavolo.stato.richiesta) != "0":
		errori.append("pilota: per «tra 0 e 30» deve scrivere 0, non %s" % PilotaAutomatico.numero_suggerito(tavolo.stato.richiesta))
	tavolo.numeri._testo_scritto = "14"
	if tavolo._cartella_foto != "":
		tavolo.prova._finestra_prova()
		await tavolo.prova._scatta("riquadro-scrivi.png")
	return errori


## Pila con molti oggetti (rara con i mazzi della CI): si disegna con righe inventate e si controlla
## che si vedano 3 righe più «…e altri N sotto», tutte sopra il testo della richiesta (y 470; a più giocatori y 584).
func _verifica_pila() -> Array:
	var errori: Array = []
	var carte: Array = []
	for g in tavolo.stato.giocatori():
		for c in tavolo.stato.zona(g, "Battlefield") + tavolo.stato.zona(g, "Graveyard"):
			if not tavolo.stato.stato_carta(c).is_empty():
				carte.append(c)
	if carte.is_empty():
		return ["nessuna carta scoperta per la verifica della pila"]
	var lungo := "Un testo molto lungo che deve andare a capo e poi fermarsi con i puntini, senza uscire dalla riga " \
			+ "né coprire la riga sotto, anche se continua ancora."
	var righe: Array = []
	for i in 6:
		righe.append({"carta": carte[i % carte.size()], "chi": tavolo.stato.giocatori()[i % 2], "testo": lungo,
			"tipo": ["lancio", "magia", "innescata", "attivata", "magia", "magia"][i], "magia": i in [0, 1, 4, 5]})
	tavolo._ridisegna()
	var prima := tavolo.pila._righe_pila_disegnate
	var scritte_prima := tavolo._scritte.size()
	tavolo._livello.add_child(Piano3D.pannello_scuro(tavolo.pila._rettangolo_pila(), Stile.OTTONE_SCURO))
	var quante := tavolo.pila._disegna_pila(righe, false)
	if quante != PilaTavolo.RIGHE_PILA or tavolo.pila._righe_pila_disegnate - prima != PilaTavolo.RIGHE_PILA:
		errori.append("pila con 6 oggetti: righe disegnate %d invece di %d" % [quante, PilaTavolo.RIGHE_PILA])
	var altri := false
	for k in range(scritte_prima, tavolo._scritte.size()):
		var c: Control = tavolo._scritte[k]
		if c is Label and (c as Label).text == "…e altri %d sotto" % (6 - PilaTavolo.RIGHE_PILA):
			altri = true
		var fondo_pila: Rect2 = tavolo.pila._rettangolo_pila()
		if c.position.y + c.size.y > fondo_pila.end.y or c.position.x + c.size.x > Tavolo.LARGHEZZA:
			errori.append("pila: «%s» esce dal suo spazio: %s" % [(c as Label).text if c is Label else "?", str(Rect2(c.position, c.size))])
			break
	if not altri:
		errori.append("pila con 6 oggetti: manca «…e altri %d sotto»" % (6 - PilaTavolo.RIGHE_PILA))
	if tavolo._cartella_foto != "":
		tavolo._da_ridisegnare = false
		await tavolo.prova._scatta("pila-piena.png")
	errori.append_array(await _verifica_scelta_in_pila(righe))
	tavolo._ridisegna()
	return errori


## Issue #139: gli oggetti della pila che Forge fa scegliere si vedono tutti e si toccano, gli altri no.
func _verifica_scelta_in_pila(righe: Array) -> Array:
	var errori: Array = []
	var selezione_vera := tavolo.stato.selezione
	for i in righe.size():
		righe[i]["oggetto"] = 990100 + i
	tavolo.stato.selezione = {"bersagli": [{"rif": "pila", "id": 990101}, {"rif": "pila", "id": 990105}]}
	tavolo._ridisegna()
	tavolo._livello.add_child(Piano3D.pannello_scuro(tavolo.pila._rettangolo_pila(), Stile.OTTONE_SCURO))
	tavolo.pila._disegna_pila(righe, false)
	var toccabili := tavolo._livello.get_children().filter(func(n: Node) -> bool: return n.has_meta("pila")) \
			.map(func(n: Node) -> int: return n.get_meta("pila"))
	if toccabili != [990101, 990105]:
		errori.append("bersagli nella pila: si toccano gli oggetti %s invece di [990101, 990105]" % str(toccabili))
	if tavolo._cartella_foto != "":
		tavolo._da_ridisegnare = false
		await tavolo.prova._scatta("pila-scelta.png")
	# Più oggetti di quanti ce ne stanno: quello che puoi scegliere, in fondo, si vede lo stesso
	var tante: Array = []
	for i in PilaTavolo.RIGHE_PILA_SCELTA + 4:
		tante.append((righe[i % righe.size()] as Dictionary).merged({"oggetto": 990200 + i}, true))
	var ultimo := tante.size() - 1
	tavolo.stato.selezione = {"bersagli": [{"rif": "pila", "id": 990200 + ultimo}]}
	var attesi := range(PilaTavolo.RIGHE_PILA_SCELTA - 1) + [ultimo]
	var posti := tavolo.pila._posti_mostrati(tante, PilaTavolo.RIGHE_PILA_SCELTA)
	if posti != attesi:
		errori.append("pila con %d oggetti: mostrati i posti %s invece di %s" % [tante.size(), str(posti), str(attesi)])
	if not tavolo.pila._scelte_nella_pila() or tavolo.pila._scelte_fuori_dalla_pila():
		errori.append("bersagli nella pila: non riconosciuti come scelte solo nella pila")
	tavolo.stato.selezione = selezione_vera
	return errori
