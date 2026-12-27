## La prova automatica del client (solo con --prova): guida il pilota al posto della persona, tiene il conto di ciò
## che si è visto durante la partita e a fine partita fa tutti i controlli (_concludi_prova).
## Qui ci sono anche i clic veri e le foto, usati dagli altri file di prova. Durante una partita vera non fa nulla.
class_name ProvaTavolo
extends RefCounted

var tavolo: Tavolo

var _tempo_prova := 0.0
## Ridisegni fra un confronto e l'altro (_prova_riuso): a due spesso, a più giocatori meno, perché lì ridisegni ce ne sono migliaia
const RIUSO_OGNI := 3
const RIUSO_OGNI_A_PIU := 10
var _riuso_attesa := RIUSO_OGNI
var _riuso_provati := 0
var _riuso_errore := ""
var _mie_con_percorso := {}  # percorso Scryfall di una mia carta vista → era fra quelle preparate
var _pedine_viste := {}  # id pedina → ha l'illustrazione
var _errori_menu: Array = []
var _foto_meta_fatta := false
var _versione_vista := -1
var _quiete := 0.0
var _versione_agita := -1
# Cosa si è visto durante la partita, per i controlli di fine prova
var _visto := {"terra_mia": false, "creatura_mia": false, "attacco_mio": false, "blocco_mio": false}
## Prova: ridisegni durante un pagamento con la carta visibile nella pila (true) o sparita (false)
var _pagamenti := {true: 0, false: 0}
var _paga_a_mano := false  ## Prova: «Automatica» spenta un momento, per pagare con il pulsante la magia appena giocata
var _pagamento_sparito := ""  ## la prima carta sparita durante un pagamento, per il messaggio della prova
var _foto_animazioni := {}
var _pila_vista_ms := {}
var _finestra_dopo := Vector2i.ZERO  # --prova-finestra-dopo=
var _giocatori_attesi := 2
var _difensori_miei: Dictionary = {}  # prova a più giocatori: giocatori attaccati dalle tue creature
var _zone_provate := false
var _due_clic_riusciti: Dictionary = {}  # prova: creature del pilota arrivate in attacco con i due clic
var _spostamenti_riusciti: Dictionary = {}  # prova: creature spostate con un clic su un altro avversario
## Prova: fermate di Forge su una priorità con qualcosa da giocare (utili) e senza (inutili)
var _fermate := {"utili": 0, "inutili": 0}
## Prova: ridisegni con una scelta sul tavolo, e carte con il segno sbagliato (contorno o velo)
var _scelte_tavolo_disegnate := 0
var _segni_sbagliati := {}
var _riquadri_chiusi_dal_pilota := 0  # dove è disegnato il riquadro «ti ha preso di mira», vuoto se non c'è
var _prospettiva_provata := false
var _visto_3d := false  # la prova ha visto il tavolo 3D almeno una volta
## Protezione generale della prova (Issue #66): se il pilota risponde troppe volte di fila alla stessa domanda
## di Forge (stesso turno, stessa fase, stesso testo), è in un ciclo che Forge rifiuta. La prova si ferma
## subito, con la domanda e le ultime azioni, invece di aspettare i 15 minuti senza dire perché.
const PILOTA_MAX_RIPETIZIONI := 250
var _pilota_chiave := ""
var _pilota_ripetizioni := 0
var _pilota_ultime: Array = []
## Prova del mouse vero sul tavolo 3D: un movimento del mouse sullo schermo, dove si vede una carta del piano, deve
## aprire l'ingrandimento proprio di quella carta (il mouse passa davvero dalla prospettiva). Si provano fino a sei
## carte: basta che una riesca, perché le altre possono stare sotto un pannello dritto sopra il tavolo (la pila, un
## ritratto, una finestra di Forge) che giustamente si prende il mouse. Se non riesce si riprova due secondi dopo;
## a fine partita è un errore se non è mai riuscita (_verifica_mouse_3d).
var _mouse_3d_riuscito := false
var _mouse_3d_in_corso := false
var _mouse_3d_prossimo_ms := 0
var _mouse_3d_tentativi := 0
var _mouse_3d_ultimo := ""
## Prova della mano: la prima terra del pilota si trascina con il mouse vero, la seconda si gioca con un clic vero. Il
## comandante si trascina la prima volta che si lancia
var _trascina_passo := 0
var _comandante_trascinato := false
var _trascina_in_corso := false


func _init(t: Tavolo) -> void:
	tavolo = t


func _pilota_in_ciclo(azione: Dictionary) -> bool:
	if azione.is_empty():
		return false
	var chiave := "%s|%s|%s" % [str(tavolo.stato.partita().get("Turn")), str(tavolo.stato.partita().get("Phase")),
		TestiTavolo._parola(tavolo.stato.prompt.get("testo"))]
	if chiave != _pilota_chiave:
		_pilota_chiave = chiave
		_pilota_ripetizioni = 0
		_pilota_ultime.clear()
	_pilota_ripetizioni += 1
	_pilota_ultime.append(String(azione.get("azione", "-")))
	if _pilota_ultime.size() > 12:
		_pilota_ultime.pop_front()
	if _pilota_ripetizioni < PILOTA_MAX_RIPETIZIONI:
		return false
	print("PROVA CLIENT FALLITA: il pilota ha risposto %d volte di fila alla stessa domanda di Forge senza andare avanti (turno, fase, testo: %s; ultime azioni %s; azioni del pilota %s; richiesta %s)" % [
		_pilota_ripetizioni, chiave, str(_pilota_ultime), str(tavolo._pilota.conteggi), str(tavolo.stato.richiesta).left(300)])
	tavolo.get_tree().quit(2)
	return true


## Prova del client: ogni tanto il tavolo con i pezzi riusati (riuso.gd) si confronta con lo stesso tavolo rifatto da capo.
## Devono essere uguali nodo per nodo: se un pezzo non si è aggiornato, la prova fallisce e dice quale.
func _prova_riuso() -> void:
	_riuso_attesa -= 1
	if _riuso_attesa > 0 or not tavolo.voli._in_volo.is_empty() or tavolo._colpi.in_fila() or not tavolo._colpi._slanci.is_empty() or not tavolo.get_tree().get_processed_tweens().is_empty():
		return  # a metà di un'animazione le due misure non cadono nello stesso istante
	# Lo stesso per quello che si accende per un attimo: la vita rossa dopo un danno, la richiesta che lampeggia, gli avvisi
	var ora := Time.get_ticks_msec()
	if tavolo._lampeggio_fino > 0 or tavolo._avviso_fino > 0 or tavolo.voli._scossa_fino.values().any(func(fino: int) -> bool: return ora < fino):
		return
	# E per l'avviso del combattimento saltato, se sta per scadere: può sparire fra i due disegni messi a confronto
	# (23/12/2026, una partita su dieci: «riusato con 128 nodi, rifatto con 126»)
	var resta := tavolo.storia._resta_avviso_combattimento()
	if resta >= 0 and resta < 2000:
		return
	if _alone_che_sfuma():
		return
	# Qualcosa si decide a fine ridisegno e si vede dal successivo (l'alone delle carte prese di mira): prima ci si mette alla pari
	tavolo._ridisegna()
	# Proprio questo ridisegno può accendere l'alone di una carta appena giocata: si confronta alla prossima
	if _alone_che_sfuma():
		return
	_riuso_attesa = RIUSO_OGNI_A_PIU if tavolo._a_piu else RIUSO_OGNI
	var livelli: Array = [tavolo._piano.radice, tavolo._livello_schermo]
	var riusato := livelli.map(func(l: Node) -> PackedStringArray: return Riuso.impronta(l))
	tavolo._riuso.svuota()
	tavolo._ridisegna()
	_riuso_provati += 1
	for k in livelli.size():
		var rifatto := Riuso.impronta(livelli[k])
		if _riuso_errore == "" and riusato[k] != rifatto:
			_riuso_errore = Riuso.differenza(riusato[k], rifatto)


## L'alone di una carta appena giocata sfuma con il tempo: due disegni a pochi millesimi l'uno dall'altro sono diversi
## (23/12/2026, PR #151: «riusato modulate 1.0, rifatto 0.924»). Quello che non sfuma si confronta.
func _alone_che_sfuma() -> bool:
	return tavolo.voli._alone.values().any(func(alone: Dictionary) -> bool: return Time.get_ticks_msec() < int(alone["fino"]))


## Prova (una volta per partita sul tavolo 3D): la telecamera di Godot disegna i punti del piano dove li mette il
## calcolo a mano, e un punto dello schermo torna al punto del piano da cui viene. Se non fosse così, i clic
## finirebbero su carte diverse da quelle che si vedono.
func _prova_prospettiva() -> void:
	for p in [Vector2.ZERO, Piano3D.MISURA, Vector2(Piano3D.MISURA.x, 0), CampoTavolo.RIQUADRO_3D_SU.get_center(), CampoTavolo.RIQUADRO_3D_MIO.position]:
		var mano := Piano3D.sullo_schermo(p)
		var godot := tavolo._piano.sullo_schermo_secondo_godot(p)
		var ritorno := Piano3D.sul_piano(mano)
		if mano.distance_to(godot) > 0.5 or ritorno.distance_to(p) > 0.5:
			tavolo.storia._scritte_sbagliate["prospettiva"] = "tavolo 3D: il punto %s del piano è a %s per il calcolo e a %s per la telecamera (ritorno %s)" % [
					str(p), str(mano), str(godot), str(ritorno)]
			return
	print("[client] tavolo 3D: prospettiva della telecamera uguale al calcolo dei clic")
	var sfocato := tavolo._piano.controlla_nitidezza()
	if sfocato != "":
		tavolo.storia._scritte_sbagliate["nitidezza"] = "tavolo 3D sfocato: " + sfocato
		return
	print("[client] tavolo 3D: lettere del piano disegnate alla taglia vera, dalla finestra piccola all'8K")


## «--prova-finestra=1366x705»: la misura scritta nell'argomento.
static func misura_finestra(argomento: String) -> Vector2i:
	var m := argomento.get_slice("=", 1)
	return Vector2i(int(m.get_slice("x", 0)), int(m.get_slice("x", 1)))


## Prova («--prova-finestra-dopo=»): la finestra cambia forma a partita iniziata, come quando la si ingrandisce. Il tavolo
## deve allargarsi e i clic cadere ancora sulle carte giuste; tutto il resto della partita si gioca a questa misura.
func _prova_cambia_finestra() -> void:
	var prima := Schermo.largo
	tavolo.get_window().size = _finestra_dopo
	for i in 3:
		await tavolo.get_tree().process_frame
	var visibile := tavolo.get_viewport_rect().size
	if is_equal_approx(prima, Schermo.largo) or not is_equal_approx(visibile.x, Schermo.largo) or tavolo._piano.size.x != Schermo.largo:
		tavolo.storia._scritte_sbagliate["finestra"] = "finestra %s: largo %s, prima %s, visibile %s, piano %s" % [
				str(_finestra_dopo), str(Schermo.largo), str(prima), str(visibile), str(tavolo._piano.size)]
		return
	print("[client] finestra cambiata a partita iniziata: tavolo largo %d punti" % int(Schermo.largo))
	_prova_prospettiva()


func _prova_mouse_3d() -> void:
	var provate: Array = []
	for v in tavolo.zoom._viste_zoom.duplicate():
		if provate.size() >= 6:
			break
		var c: Variant = v[0]
		if not is_instance_valid(c) or not tavolo._piano.contiene(c as Control) or not (c as Control).is_visible_in_tree():
			continue
		var id := int(v[1])
		var punto := tavolo._piano.centro_sullo_schermo(c as Control)
		provate.append("%d a %s" % [id, str(punto.round())])
		await _muovi_mouse_vero(punto)
		if tavolo.zoom._dettaglio_id == id and tavolo.zoom._carta_sotto_il_mouse(id):
			_mouse_3d_riuscito = true
			print("[client] tavolo 3D: il mouse sopra la carta %d del piano ne apre l'ingrandimento" % id)
			break
	await _muovi_mouse_vero(Vector2(-50, -50))
	if not provate.is_empty():
		_mouse_3d_tentativi += 1
		_mouse_3d_ultimo = ", ".join(provate)
	_mouse_3d_prossimo_ms = Time.get_ticks_msec() + 2000
	_mouse_3d_in_corso = false


## Prova della mano con il mouse vero. La prima terra: portata sul tavolo e riportata in mano non deve dire niente a Forge;
## lasciata sul tavolo si gioca. La seconda: un clic con la mano che trema e il tavolo che si ridisegna a metà vale lo stesso.
func _prova_trascina(id: int) -> void:
	var v: Control = tavolo.mano._voce(id)["vista"]
	var da := v.get_global_transform() * (v.size / 2.0)
	var campo := Vector2(Schermo.lato() + 640.0, 560.0)
	var in_mano := func() -> bool: return id in tavolo.stato.zona(tavolo.stato.io(), "Hand")
	_trascina_passo += 1
	if _trascina_passo == 1:
		var versione := tavolo.stato.versione_richieste
		# Con una carta dell'IA ancora mostrata al centro la tua non si lasciava prendere (GitHub, 26/12/2026)
		var mostrata := tavolo.create_tween()
		mostrata.tween_interval(60.0)
		tavolo.voli._rivelazioni.append(mostrata)
		_premi_punto(da, true)
		tavolo.voli._rivelazioni.erase(mostrata)
		mostrata.kill()
		await tavolo.get_tree().process_frame
		var presa := "premuta %d, in mano %s" % [tavolo.mano._premuta, str(tavolo.mano._mano_3d.map(func(e: Dictionary) -> int: return int(e["id"])))]
		var sotto := str(tavolo.get_viewport().gui_get_hovered_control())
		for punto in [da + Vector2(20, -40), campo, campo + Vector2(60, 0)]:
			await _trascina_a(punto)
		tavolo._ridisegna()
		var tirata: Control = tavolo.mano._voce(id)["vista"]
		if not tavolo.mano.trascina() or (tirata.position + tirata.size / 2.0).distance_to(campo + Vector2(60, 0)) > 60.0:
			# Una volta sola su GitHub (PR #184, 25/12/2026), mai rifatto in locale in 20 partite: se torna, qui c'è il perché
			_errori_menu.append("trascinare: la carta %d non segue il mouse (presa in %s: %s, sotto il mouse %s; adesso premuta %d, trascina %s, carta in %s)" % [
					id, str(da.round()), presa, sotto, tavolo.mano._premuta, str(tavolo.mano.trascina()), str((tirata.position + tirata.size / 2.0).round())])
		if tavolo.zoom._dettaglio_id >= 0:
			_errori_menu.append("trascinare: l'ingrandimento resta aperto")
		await _trascina_a(da)
		await _premi_punto(da, false)
		await tavolo.get_tree().create_timer(0.5).timeout
		if not in_mano.call() or tavolo.stato.versione_richieste != versione or tavolo.mano.trascina():
			_errori_menu.append("trascinare: riportare la carta in mano non annulla")
		await _premi_punto(da, true)
		await _trascina_a(campo)
		await _premi_punto(campo, false)
	else:
		await _premi_punto(da, true)
		await _trascina_a(da + Vector2(4, 3))
		tavolo._ridisegna()
		await _premi_punto(da + Vector2(4, 3), false)
	# Forge può anche chiedere come giocarla (Secluded Steppe: terra o Cycling): risponde il pilota
	if await _aspetta(func() -> bool: return not in_mano.call() or not tavolo.stato.richiesta.is_empty(), 5.0):
		print("[client] mano: carta %d giocata %s con il mouse vero" % [id, "trascinandola" if _trascina_passo == 1 else "con un clic"])
	else:
		_errori_menu.append("mano: la carta %d resta in mano (passo %d)" % [id, _trascina_passo])
	_trascina_in_corso = false


## Il comandante con il mouse vero: rimesso nella sua cornice non deve dire niente a Forge; lasciato sul tavolo si lancia.
func _prova_comandante(id: int) -> void:
	var da := tavolo._piano.centro_sullo_schermo(tavolo.mano._voce(id)["vista"])
	var campo := Vector2(Schermo.lato() + 640.0, 500.0)
	var versione := tavolo.stato.versione_richieste
	await _premi_punto(da, true)
	await _trascina_a(da + Vector2(-20, -40))
	await _trascina_a(campo)
	tavolo._ridisegna()
	await _trascina_a(campo + Vector2(30, 0))
	if not tavolo.mano.trascina() or tavolo.mano._tira_copia == null or (tavolo.mano._voce(id)["vista"] as Control).modulate.a > 0.0:
		_errori_menu.append("trascinare: il comandante non segue il mouse")
	await _trascina_a(da)
	await _premi_punto(da, false)
	await tavolo.get_tree().create_timer(0.5).timeout
	if not tavolo.mano.al_comando(id) or tavolo.stato.versione_richieste != versione or (tavolo.mano._voce(id)["vista"] as Control).modulate.a < 1.0:
		_errori_menu.append("trascinare: rimettere il comandante nella sua zona non annulla")
	await _premi_punto(da, true)
	await _trascina_a(campo)
	await _premi_punto(campo, false)
	if await _aspetta(func() -> bool: return not tavolo.mano.al_comando(id) or not tavolo.stato.richiesta.is_empty(), 5.0):
		print("[client] comandante %d lanciato trascinandolo con il mouse vero" % id)
	else:
		_errori_menu.append("trascinare: il comandante %d resta nella sua zona" % id)
	_trascina_in_corso = false


## Il mouse si muove con il pulsante sinistro giù.
func _trascina_a(punto: Vector2) -> void:
	var mossa := InputEventMouseMotion.new()
	mossa.position = punto
	mossa.global_position = punto
	mossa.button_mask = MOUSE_BUTTON_MASK_LEFT
	tavolo.get_viewport().push_input(mossa, true)
	await tavolo.get_tree().process_frame


func _verifica_mouse_3d() -> Array:
	if not _visto_3d or _mouse_3d_riuscito:
		return []
	return ["tavolo 3D: il mouse sopra le carte del piano non ne apre mai l'ingrandimento (%d tentativi, l'ultimo: %s)" % [
			_mouse_3d_tentativi, _mouse_3d_ultimo]]


func _muovi_mouse_vero(punto: Vector2) -> void:
	var mossa := InputEventMouseMotion.new()
	mossa.position = punto
	mossa.global_position = punto
	tavolo.get_viewport().push_input(mossa, true)
	await tavolo.get_tree().process_frame


## Prova: con almeno due carte nel tuo cimitero si sfogliano cimitero ed esilio di tutti con clic veri. Ogni zona deve
## mostrare tante carte quante ne ha, con il dorso per quelle che non puoi vedere. Intanto il pilota aspetta.
## Le carte si contano adesso, non all'inizio: nel frattempo il comandante può essere tornato nella zona di comando
## (partite automatiche del 23/12/2026: «1 carte disegnate su 1», e il tavolo aveva ragione).
func _prova_zone(io: int) -> void:
	# Il clic sul cimitero passa dal tavolo inclinato; un volo o un ridisegno a metà lo può perdere: tre tentativi
	for _i in 3:
		var pila: Node = tavolo._piano.radice.get_node_or_null("mucchio_Graveyard_%d" % io)
		if pila != null:
			var p := pila as Control
			await _clic_punto(Piano3D.rettangolo_sullo_schermo(Rect2(p.position, p.size)).get_center())
		if tavolo.zone.aperta():
			break
		await tavolo.get_tree().create_timer(0.3).timeout
	if not tavolo.zone.aperta():
		_errori_menu.append("cimitero: il clic sul mucchio non apre la finestra")
		return
	# L'esilio si apre allo stesso modo, dal suo mucchio (partita del responsabile del 26/12/2026: non si capiva come)
	tavolo.zone.chiudi()
	for _i in 3:
		var pila: Node = tavolo._piano.radice.get_node_or_null("mucchio_Exile_%d" % io)
		if pila != null:
			var p := pila as Control
			await _clic_punto(Piano3D.rettangolo_sullo_schermo(Rect2(p.position, p.size)).get_center())
		if tavolo.zone.aperta():
			break
		await tavolo.get_tree().create_timer(0.3).timeout
	if tavolo.zone._zona != "Exile" or not tavolo.zone.aperta():
		_errori_menu.append("esilio: il clic sul mucchio non apre la finestra")
		return
	var viste := 0
	for g in tavolo.zone._giocatori():
		for zona in ZoneTavolo.NOMI:
			for scelta in ["persone/scelta_%d" % g, "quali/scelta_%s" % zona]:
				await _clic_vero(_pezzo_zone(scelta))
			if not tavolo.zone.aperta():
				_errori_menu.append("cimitero ed esilio: la finestra si è chiusa mentre si sfogliava")
				return
			viste += _controlla_zona(g, zona)
			if tavolo._cartella_foto != "":
				await _scatta("zone-%d-%s.png" % [g, zona.to_lower()])
	# Partita di prova del 24/12/2026: una creatura muore mentre tieni premuto «Esilio», la finestra si rifà e il clic
	# andava perso. Con gli attaccanti ancora in fila (26/12/2026) il clic saltava la fila e il pulsante non rispondeva
	tavolo.zone.apri(io, "Graveyard")
	var esilio: Control = _pezzo_zone("quali/scelta_Exile")
	var punto := esilio.get_global_rect().get_center()
	var in_arrivo := {"da": -100, "a": io, "giocatore": true, "quanto": 1, "scontro": true, "di": -100}
	tavolo._colpi._danni.append(in_arrivo)
	_premi_punto(punto, true)  # senza aspettare: l'attaccante finto se ne va prima che il tavolo si ridisegni
	tavolo._colpi._danni.erase(in_arrivo)
	await tavolo.get_tree().process_frame
	tavolo.zone._rifai(true)
	await _premi_punto(punto, false)
	if tavolo.zone._zona != "Exile":
		_errori_menu.append("cimitero ed esilio: il clic si perde se la finestra si rifà mentre premi")
	_controlla_zona_giocabile(io)
	await _tasto_vero(KEY_SPACE)
	if not tavolo.zone.aperta():
		_errori_menu.append("cimitero ed esilio: la barra spaziatrice chiude la finestra")
	await _tasto_vero(KEY_ESCAPE)
	if tavolo.zone.aperta() or tavolo.schermate._pausa != null:
		_errori_menu.append("cimitero ed esilio: Esc non chiude la finestra o apre il menu")
	# Il mouse via dal cimitero: il suo suggerimento comparirebbe dentro il mucchio, che il confronto dei pezzi guarda
	await _muovi_mouse_vero(Vector2(720, 330))
	print("[client] cimitero ed esilio di tutti: %d carte sfogliate" % viste)


## Un pezzo della testata della finestra, per esempio «quali/scelta_Exile».
func _pezzo_zone(percorso: String) -> Control:
	return tavolo.zone._finestra.find_child(percorso.get_slice("/", 0), true, false).get_node_or_null(percorso.get_slice("/", 1)) \
			if tavolo.zone.aperta() else null


func _controlla_zona(g: int, zona: String) -> int:
	var attese := tavolo.stato.zona(g, zona)
	attese.reverse()
	var viste := tavolo.zone._griglia.get_children().map(func(v: Node) -> int: return int(v.get_meta("carta", -1)))
	if tavolo.zone._chi != g or tavolo.zone._zona != zona or viste != attese:
		_errori_menu.append("%s del giocatore %d: carte %s, attese %s" % [ZoneTavolo.NOMI[zona], g, str(viste), str(attese)])
	return viste.size()


## Una carta che Forge dice giocabile dal cimitero ha il contorno giallo (con una selezione inventata).
func _controlla_zona_giocabile(io: int) -> void:
	var carte := tavolo.stato.zona(io, "Graveyard")
	if carte.is_empty():
		return
	var vera := tavolo.stato.selezione
	tavolo.stato.selezione = {"agibili": [carte[0]]}
	tavolo.zone.apri(io, "Graveyard")
	var accese := tavolo.zone._griglia.get_children().filter(func(v: Node) -> bool: return v.has_node("Luce")) \
			.map(func(v: Node) -> int: return int(v.get_meta("carta")))
	tavolo.stato.selezione = vera
	tavolo.zone.apri(io, "Graveyard")
	if accese != [carte[0]]:
		_errori_menu.append("cimitero: accese %s invece della sola carta giocabile %d" % [str(accese), carte[0]])


## Per la revisione grafica: una foto della tua carta ferma nella pila mentre paghi.
func _foto_pila(transito: Array) -> void:
	if tavolo._cartella_foto == "" or _foto_animazioni.has("pila-pagamento.png"):
		return
	var adesso := Time.get_ticks_msec()
	for c in transito:
		if TestiTavolo._numero(tavolo.stato.carta(c).get("Controller")) != tavolo._basso:
			continue
		if not _pila_vista_ms.has(c):
			_pila_vista_ms[c] = adesso
			tavolo.voli._ridisegna_tra(550)
		elif adesso > int(_pila_vista_ms[c]) + 500:
			_foto_una("pila-pagamento.png")


func _foto_una(nome: String) -> void:
	if tavolo._cartella_foto != "" and not _foto_animazioni.has(nome):
		_foto_animazioni[nome] = true
		_scatta(nome)


## Prova: con una scelta sul tavolo, ogni carta valida brilla e ogni carta in campo non valida
## (salvo le terre) ha il velo; senza scelta nessuna carta ha il velo.
func _controlla_segni_scelta() -> void:
	var scelta := tavolo.stato.scelta_sul_tavolo()
	if scelta:
		_scelte_tavolo_disegnate += 1
		for x in tavolo.stato.selezione.get("carte", []):
			var c := int(x.get("id", -1)) if typeof(x) == TYPE_DICTIONARY else int(x)
			if c >= 0 and not tavolo.voli._disegnata(c) and c != TestiTavolo._numero(tavolo.stato.prompt.get("carta"), -1) \
					and not _segni_sbagliati.has("invisibile"):
				_segni_sbagliati["invisibile"] = "carta %d sceglibile ma non disegnata (zona %s)" % [c, tavolo.stato.carta(c).get("Zone")]
	for id in tavolo._viste:
		var vista: Control = tavolo._viste[id]
		if not is_instance_valid(vista) or tavolo.stato.stato_carta(id).is_empty():
			continue
		var velata := vista.has_node("Velo")
		var valida := tavolo.stato.in_selezione("carte", id) or tavolo.stato.in_selezione("bersagli", id)
		var deve_velo := tavolo.campo._spenta(id, tavolo.stato.stato_carta(id))
		if velata != deve_velo and not _segni_sbagliati.has("velo"):
			_segni_sbagliati["velo"] = "carta %d: velo %s, atteso %s (scelta sul tavolo %s)" % [id, velata, deve_velo, scelta]
		if scelta and valida and not vista.has_node("Valida") and not tavolo.stato.in_selezione("scelte", id) \
				and not tavolo.mano.tutta_da_scegliere() and not _segni_sbagliati.has("valida"):
			_segni_sbagliati["valida"] = "carta %d sceglibile ma senza il contorno azzurro che brilla" % id
		# Nella mano una carta scelta si riconosce dalla spunta, le altre non ce l'hanno
		var in_mano := not tavolo.mano._voce(id).is_empty() and not tavolo.mano._voce(id).has("comando")
		if scelta and in_mano and vista.has_node("Spunta") != tavolo.stato.in_selezione("scelte", id) \
				and not _segni_sbagliati.has("spunta"):
			_segni_sbagliati["spunta"] = "carta %d della mano: spunta %s, scelta %s" % [id, vista.has_node("Spunta"), tavolo.stato.in_selezione("scelte", id)]


## Prova: le scritte del tavolo (fase, turno, pila, richiesta, avvisi) restano dentro lo schermo
## e non coprono nessuna carta disegnata. Le carte tappate sono ruotate attorno al centro.
func _controlla_scritte() -> void:
	var schermo := Rect2(0, 0, Tavolo.LARGHEZZA, Tavolo.ALTEZZA)
	var carte: Array = []
	for id in tavolo._viste:
		# Le carte della finestra delle carte fuori dal tavolo stanno sopra il tavolo scurito: le scritte sotto
		# la finestra non le coprono
		if not tavolo._dove.has(id) or tavolo.finestre._in_finestra.has(id):
			continue
		var d: Dictionary = tavolo._dove[id]
		var misura: Vector2 = d["misura"]
		if absf(sin(float(d["rot"]))) > 0.5:
			misura = Vector2(misura.y, misura.x)
		var centro: Vector2 = d["pos"] + Vector2(d["misura"]) / 2.0
		carte.append([id, Rect2(centro - misura / 2.0, misura)])
	for scritta in tavolo._scritte:
		var c: Control = scritta
		var r := Rect2(c.position, c.size)
		var nome: String = (c as Label).text if c is Label else "pillola della fase"
		if not schermo.encloses(r) and not tavolo.storia._scritte_sbagliate.has("fuori"):
			tavolo.storia._scritte_sbagliate["fuori"] = "«%s» esce dallo schermo: %s" % [nome, str(r)]
		for carta in carte:
			if r.grow(-1).intersects(carta[1]) and not tavolo.storia._scritte_sbagliate.has("sopra"):
				tavolo.storia._scritte_sbagliate["sopra"] = "«%s» copre la carta %d (zona %s, di %s): %s su %s" % [nome, carta[0],
						str(tavolo.stato.carta(carta[0]).get("Zone")), str(tavolo.stato.carta(carta[0]).get("Controller")), str(r), str(carta[1])]


## Prova: durante il pagamento la carta lanciata deve essere nella pila, non sparita.
func _controlla_pagamento(giocatori: Array, transito: Array) -> void:
	var c := TestiTavolo._numero(tavolo.stato.prompt.get("carta"), -1)
	if not tavolo._prova or c < 0 or not tavolo.voli._zona_prima.has(c) or String(tavolo.voli._zona_prima[c]["zona"]) not in VoliTavolo.PRIMA_DEL_LANCIO:
		return
	for g in giocatori:
		for z in VoliTavolo.ZONE:
			if c in tavolo.stato.zona(g, z):
				return
	# Issue #99 e #102: chi ha perso non riceve più richieste da Forge, quindi la sua ultima resta quella di prima, anche
	# per tutto il resto della partita. Le sue carte escono dal gioco (regola 800.4a) e il tavolo non le mostra apposta
	# (_in_transito): non c'è nessun pagamento in corso e nessuna carta sparita.
	var carta := tavolo.stato.carta(c)
	var chi := TestiTavolo._numero(carta.get("Controller"), TestiTavolo._numero(tavolo.voli._zona_prima[c]["chi"], -1))
	if tavolo.stato.eliminato(chi) or tavolo.stato.eliminato(TestiTavolo._numero(carta.get("Owner"), chi)):
		return
	_pagamenti[c in transito] = int(_pagamenti[c in transito]) + 1
	if not c in transito and _pagamento_sparito.is_empty():
		_pagamento_sparito = "la prima: %s (#%d, era in %s, ora %s) al turno %s, richiesta «%s»" % [
			str(carta.get("Name", "?")), c, String(tavolo.voli._zona_prima[c]["zona"]), str(carta.get("Zone")),
			str(tavolo.stato.partita().get("Turn")), String(tavolo.stato.prompt.get("testo", "")).left(120)]


## Agisce quando le richieste del motore sono ferme da un attimo (prompt, pulsanti e selezione
## arrivano in messaggi separati); se per 2 secondi non cambia nulla, riprova.
func _guida_pilota(delta: float) -> void:
	if tavolo.zone.aperta() or _trascina_in_corso:
		return
	if tavolo.stato.versione_richieste != _versione_vista:
		_versione_vista = tavolo.stato.versione_richieste
		_quiete = 0.0
		return
	_quiete += delta
	if _quiete >= 2.0:
		_versione_agita = -1
		_quiete = 0.0
	# Riquadro «ti ha preso di mira»: il pilota lo legge e preme OK, come farebbe il responsabile (con le foto,
	# prima lo fotografa). Il riquadro non ferma Forge, ma copre il tuo campo.
	if not tavolo._cronistoria.riquadri.is_empty() and tavolo.storia._riquadro_area.has_area():
		if tavolo._cartella_foto != "" and not _foto_animazioni.has("riquadro-vero.png"):
			if _quiete > 0.6:
				_foto_una("riquadro-vero.png")
			return
		if _quiete > (1.5 if tavolo._cartella_foto != "" else 0.3):
			_riquadri_chiusi_dal_pilota += 1
			tavolo.storia._chiudi_riquadro()
		return
	# Con le foto attive il pilota paga con calma la prima volta, per fotografare la pila
	var attesa := 0.15
	if tavolo._cartella_foto != "" and not _foto_animazioni.has("pila-pagamento.png") \
			and not tavolo.voli._in_transito(tavolo.stato.giocatori()).is_empty():
		attesa = 1.2
	# ...e la prima scelta sul tavolo (bersagli, sacrifici), per fotografare contorni e veli
	if tavolo._cartella_foto != "" and not _foto_animazioni.has("scelta-sul-tavolo.png") and tavolo.stato.scelta_sul_tavolo():
		attesa = 1.2
		if _quiete > 0.6:
			_foto_una("scelta-sul-tavolo.png")
	# ...e, a più giocatori, la dichiarazione degli attacchi dopo che il pilota ha scelto chi attaccare
	if tavolo._cartella_foto != "" and tavolo._a_piu and not _foto_animazioni.has("attacco-scelta-avversario.png") \
			and tavolo.combattimento._in_dichiarazione_attacchi() and _scelto_dal_pilota():
		attesa = 1.2
		if _quiete > 0.6:
			_foto_una("attacco-scelta-avversario.png")
	# ...e la finestra delle carte da scegliere fuori dal tavolo (Nascondere, scava)
	if tavolo._cartella_foto != "" and not _foto_animazioni.has("carte-fuori.png") and not tavolo.finestre._carte_fuori().is_empty():
		attesa = 1.2
		if _quiete > 0.6:
			_foto_una("carte-fuori.png")
	if _quiete < attesa or _versione_agita == tavolo.stato.versione_richieste:
		return
	_versione_agita = tavolo.stato.versione_richieste
	# La richiesta di pagamento è arrivata: si riaccende «Automatica», che non deve pagare al posto del pilota
	if _paga_a_mano:
		_paga_a_mano = false
		tavolo._comando({"azione": "passaggioAutomatico", "attivo": true})
	var azione := tavolo._pilota.decidi(tavolo.stato)
	if _pilota_in_ciclo(azione):
		return
	if not _comandante_trascinato and not _mouse_3d_in_corso and String(azione.get("azione", "")) == "carta" and tavolo.mano._si_gioca() \
			and tavolo.mano._voce(int(azione["id"])).has("comando"):
		_comandante_trascinato = true
		_trascina_in_corso = true
		_prova_comandante.call_deferred(int(azione["id"]))
		return
	if _trascina_passo < 2 and not _mouse_3d_in_corso and String(azione.get("azione", "")) == "carta" and tavolo.mano._si_gioca() \
			and not tavolo.mano._voce(int(azione["id"])).is_empty() and CartaVista.e_terra(tavolo.stato.stato_carta(int(azione["id"]))):
		_trascina_in_corso = true
		_prova_trascina.call_deferred(int(azione["id"]))
		return
	match String(azione.get("azione", "")):
		"carta":
			# Il pilota manda il clic nativo di Forge: i blocchi in due clic sono per le persone
			if tavolo.stato.richiesta.is_empty():
				# Con «Automatica» il mana si paga da solo: una magia sì e una no il pilota la paga con il pulsante, come
				# con «Completa», per provare anche la richiesta di pagamento
				if Tavolo.priorita_automatica and tavolo.mano._si_gioca() and tavolo._pilota.conteggi["magie"] % 2 == 1 \
						and not CartaVista.e_terra(tavolo.stato.stato_carta(int(azione["id"]))):
					_paga_a_mano = true
					tavolo._comando({"azione": "passaggioAutomatico", "attivo": false})
				tavolo._comando({"azione": "carta", "id": int(azione["id"])})
		"ok", "annulla":
			tavolo._premi(String(azione["azione"]))
		"giocatore", "pila":
			tavolo._comando({"azione": String(azione["azione"]), "id": int(azione["id"])})
		"attaccaConTutti":
			tavolo._comando({"azione": "attaccaConTutti"})
		"attaccoInDueClic":
			# Gli stessi due clic di una persona: la creatura, poi il ritratto dell'avversario
			tavolo.combattimento._bersaglio_di.erase(int(azione["carta"]))
			tavolo._clic_carta(int(azione["carta"]))
			# Da un mucchio il clic prende una creatura uguale a quella toccata: da qui in poi si segue quella
			var scelte := tavolo.combattimento._attaccanti_scelti
			if scelte.size() == 1 and int(scelte[0]) != int(azione["carta"]):
				tavolo._pilota.due_clic.erase(int(azione["carta"]))
				tavolo._pilota.due_clic[int(scelte[0])] = int(azione["giocatore"])
				tavolo._pilota._ultima_due_clic = int(scelte[0])
			tavolo._clic_giocatore(int(azione["giocatore"]))
		"spostaAttacco":
			# Lo stesso clic di una persona sul ritratto di un altro avversario, a creatura già in attacco
			tavolo._clic_giocatore(int(azione["giocatore"]))
		"risposta":
			tavolo.finestre._rispondi(azione["scelte"])
		"danno":
			tavolo.finestre._rispondi_danno(azione["danni"])
		"dividi":
			tavolo.finestre._rispondi_con({"quantita": azione["quantita"]})
		"scrivi":
			tavolo.finestre._rispondi_testo(azione["testo"])


## Registra ciò che succede al giocatore controllato, per i controlli di fine prova.
func _osserva() -> void:
	var io := tavolo.stato.io()
	if io < 0:
		return
	for zona in ["Hand", "Battlefield"]:
		for c in tavolo.stato.zona(io, zona):
			var percorso := str(tavolo.stato.stato_carta(c).get("Scryfall", ""))
			if percorso != "" and tavolo.stato.carta(c).get("Token") != true:
				_mie_con_percorso[percorso] = tavolo._precarica_percorsi.has(percorso)
	# Pedine in campo (di tutti): quante hanno il percorso dell'illustrazione di Scryfall
	for g in tavolo.stato.giocatori():
		for c in tavolo.stato.zona(g, "Battlefield"):
			if tavolo.stato.carta(c).get("Token") == true and not _pedine_viste.has(c):
				_pedine_viste[c] = str(tavolo.stato.stato_carta(c).get("Scryfall", "")) != ""
	for c in tavolo.stato.zona(io, "Battlefield"):
		var carta := tavolo.stato.carta(c)
		if CartaVista.e_terra(tavolo.stato.stato_carta(c)):
			_visto["terra_mia"] = true
		elif not tavolo.stato.stato_carta(c).is_empty():
			_visto["creatura_mia"] = true
		if carta.get("Attacking") == true:
			_visto["attacco_mio"] = true
		if carta.get("Blocking") == true:
			_visto["blocco_mio"] = true
	# A più giocatori: chi attaccano le tue creature, secondo il combattimento che arriva dal ponte
	for gruppo in tavolo.combattimento._combattimento():
		var att := Tavolo._ids(gruppo.get("attaccanti"))
		var d: Variant = gruppo.get("difensore")
		if not att.is_empty() and TestiTavolo._numero(tavolo.stato.carta(att[0]).get("Controller"), -1) == io and d is Dictionary \
				and String(d.get("rif", "")) == "giocatore":
			_difensori_miei[int(d.get("id", -1))] = true
			for a in att:
				if int(tavolo._pilota.due_clic.get(a, -2)) == int(d.get("id", -1)):
					_due_clic_riusciti[a] = true
					# Il combattimento mostra la creatura contro il ritratto toccato: Forge ha accettato
					# quell'avversario anche se il pilota non torna più nella dichiarazione (prova locale del
					# 13/12/2026: con una sola creatura, eliminato presto, il controllo falliva a torto)
					tavolo._pilota.difensori_attaccati[int(d.get("id", -1))] = true
				if int(tavolo._pilota.spostamenti.get(a, -2)) == int(d.get("id", -1)):
					_spostamenti_riusciti[a] = true


## Se il pulsante della finestra con quel testo è spento (o manca, così i controlli falliscono).
func _spento(testo: String) -> bool:
	for b in tavolo._livello.find_children("*", "Button", true, false):
		if (b as Button).text == testo:
			return (b as Button).disabled
	return true


## Prova: il tavolo e sopra la finestra della richiesta inventata (a partita finita non si disegna da sola).
func _finestra_prova() -> void:
	tavolo._ridisegna()
	tavolo.finestre._finestra_richiesta()
	tavolo._da_ridisegnare = false


## C'è un'etichetta con proprio questo testo nella finestra o sul tavolo?
func _testo_presente(testo: String) -> bool:
	for l in tavolo._livello.find_children("*", "Label", true, false):
		if (l as Label).text == testo:
			return true
	return false


func _conta_pulsanti(testo: String, nodo: Node = null) -> int:
	var n := 0
	for figlio in (tavolo._livello if nodo == null else nodo).get_children():
		if figlio is Button and (figlio as Button).text == testo:
			n += 1
		n += _conta_pulsanti(testo, figlio)
	return n


func _scatta(nome: String) -> void:
	# Da fermo il gioco non disegna (project.godot, low_processor_mode): per la foto si torna a disegnare sempre
	OS.low_processor_usage_mode = false
	tavolo._piano.sveglia()
	for i in 3:
		await RenderingServer.frame_post_draw
	OS.low_processor_usage_mode = true
	var immagine := tavolo.get_viewport().get_texture().get_image()
	if immagine == null:
		print("Foto non disponibile (nessun disegno, per esempio con --headless)")
		return
	DirAccess.make_dir_recursive_absolute(tavolo._cartella_foto)
	var percorso := tavolo._cartella_foto.path_join(nome)
	immagine.save_png(percorso)
	print("Foto salvata: " + percorso)


func _scelto_dal_pilota() -> bool:
	for g in tavolo._pilota.difensori_chiesti:
		if tavolo.stato.giocatore_in_selezione("scelte", int(g)):
			return true
	return false


## Controlli di fine partita per la CI: stato coerente, nessuna carta nascosta con il nome, disegno riuscito.
func _concludi_prova() -> void:
	var errori: Array = []
	var giocatori := tavolo.stato.giocatori()
	if giocatori.size() != _giocatori_attesi:
		errori.append("giocatori attesi %d, trovati %d" % [_giocatori_attesi, giocatori.size()])
	if _giocatori_attesi > 2:
		errori.append_array(tavolo.verifiche._verifica_attacchi_a_piu())
	if not tavolo.stato.fine.get("finita", false):
		errori.append("il ponte dice che la partita non è finita")
	if tavolo.stato.buchi_nella_numerazione != 0:
		errori.append("messaggi persi: %d buchi" % tavolo.stato.buchi_nella_numerazione)
	var carte_viste := 0
	for g in giocatori:
		for zona in VoliTavolo.ZONE:
			for c in tavolo.stato.zona(g, zona):
				var carta := tavolo.stato.carta(c)
				if carta.get("Zone") != null and String(carta.get("Zone")) != zona:
					errori.append("carta %d: zona %s ma elenco %s" % [c, carta.get("Zone"), zona])
				if tavolo.stato.nascosta_per_me(c) and (carta.has("Name") or not tavolo.stato.stato_carta(c).is_empty()):
					errori.append("carta %d nascosta (%s) ma con i dati" % [c, zona])
				if not tavolo.stato.stato_carta(c).is_empty():
					carte_viste += 1
	if carte_viste == 0:
		errori.append("nessuna carta scoperta: il disegno non avrebbe nulla da mostrare")
	if tavolo._livello.get_child_count() == 0:
		errori.append("il tavolo non ha disegnato nulla")
	print("Riuso dei pezzi del tavolo: %d riusati, %d rifatti, %d confronti con il tavolo rifatto da capo"
			% [tavolo._riuso.riusati, tavolo._riuso.rifatti, _riuso_provati])
	if _riuso_errore != "":
		errori.append("un pezzo del tavolo non si è aggiornato (riuso.gd): %s" % _riuso_errore)
	if _riuso_provati == 0:
		errori.append("il riuso dei pezzi del tavolo non è mai stato confrontato con il tavolo rifatto da capo")
	if tavolo.stato.fughe > 0:
		errori.append("informazioni nascoste ricevute durante la partita: %d (prima: %s)" % [tavolo.stato.fughe, tavolo.stato.prima_fuga])
	if not tavolo.stato.richieste_non_gestite.is_empty():
		errori.append("richieste di fasi successive arrivate: %s" % str(tavolo.stato.richieste_non_gestite))
	if tavolo.stato.io() >= 0:
		# Fase 4: il pilota ha giocato davvero, attraverso il client
		var mano_vista := false
		for c in tavolo.stato.zona(tavolo.stato.io(), "Hand"):
			mano_vista = mano_vista or not tavolo.stato.stato_carta(c).is_empty()
		if not mano_vista and not tavolo.stato.zona(tavolo.stato.io(), "Hand").is_empty():
			errori.append("la mano del giocatore è coperta: il filtro copre troppo")
		# Nella tua mano la carta intera (o la cornice che la aspetta), anche al tavolo a più giocatori:
		# il 17/12/2026 a 4 giocatori la mano usava ancora la cornice (prova del responsabile)
		for c in tavolo.stato.zona(tavolo.stato.io(), "Hand"):
			var v: Variant = tavolo._viste.get(c)
			if not tavolo.stato.stato_carta(c).is_empty() and v is Control and is_instance_valid(v) \
					and not (v is CartaVista.InteraInAttesa or (v as Control).has_meta("intera")):
				errori.append("la mano non usa la carta intera (%d giocatori)" % tavolo.stato.giocatori().size())
				break
		if not _visto["terra_mia"]:
			errori.append("nessuna terra giocata dal giocatore")
		if not _visto["creatura_mia"]:
			errori.append("nessuna magia lanciata e pagata dal giocatore")
		for e in tavolo.storia._scritte_sbagliate.values():
			errori.append(e)
		errori.append_array(_verifica_mouse_3d())
		# Passaggio automatico: Forge non deve fermare il pilota quando non ha niente da giocare
		if Tavolo.priorita_automatica and int(_fermate["inutili"]) > 0:
			errori.append("priorità automatica: fermate senza niente da giocare %d (con qualcosa: %d)" % [
				_fermate["inutili"], _fermate["utili"]])
		if int(_pagamenti[false]) > 0 or int(_pagamenti[true]) == 0:
			errori.append("carta lanciata durante il pagamento: nella pila %d volte, sparita %d volte %s" % [
				_pagamenti[true], _pagamenti[false], _pagamento_sparito])
		if not _visto["attacco_mio"]:
			errori.append("il giocatore non ha mai attaccato")
		if tavolo._pilota.conteggi["blocchi"] > 0 and not _visto["blocco_mio"]:
			errori.append("il pilota ha bloccato ma nessuna creatura risulta in blocco")
		if tavolo.stato.fine.get("vincitore") == null:
			errori.append("nessun vincitore")
		# Issue #13: frecce e movimenti sono partiti davvero durante la partita
		if not Movimenti.spente():
			for tipo in ["gioca", "pesca", "tappa", "rivela", "freccia", "danno", "pila", "mana"]:
				if int(tavolo.voli._conteggio_animazioni[tipo]) == 0:
					errori.append("animazione mai partita: %s" % tipo)
		errori.append_array(await tavolo.verifiche_finestre._verifica_finestre())
		errori.append_array(await tavolo.verifiche_finestre._verifica_pila())
		errori.append_array(tavolo.verifiche._verifica_commander())
		errori.append_array(tavolo.verifiche._verifica_colpi())
		errori.append_array(tavolo.verifiche._verifica_mana_usato())
		errori.append_array(tavolo.verifiche._verifica_pausa_e_ritmo())
		errori.append_array(tavolo.verifiche._verifica_fila())
		errori.append_array(tavolo.verifiche._verifica_posti_carte())
		errori.append_array(tavolo.verifiche._verifica_mano_piena())
		errori.append_array(tavolo.verifiche._verifica_peso())
		errori.append_array(tavolo.verifiche._verifica_entrata())
		errori.append_array(tavolo.verifiche_finestre._verifica_ventaglio())
		errori.append_array(await tavolo.verifiche_finestre._verifica_mira())
		errori.append_array(await tavolo.verifiche_finestre._verifica_mano_iniziale())
		if tavolo._prova_mazzi != "":
			if not tavolo.schermate._menu_visto:
				errori.append("la schermata «Nuova partita» non è mai comparsa")
			elif tavolo.stato.e_commander() != (tavolo._prova_mazzi != "semplici"):
				errori.append("partita Commander %s, ma nella schermata il pilota ha scelto «%s»" % [tavolo.stato.e_commander(), tavolo._prova_mazzi])
		errori.append_array(_errori_menu)
		errori.append_array(await tavolo.verifiche._verifica_attaccate_e_testo())
		errori.append_array(tavolo.verifiche._verifica_testi_e_forza())
		if tavolo._precarica_ricevute < 1:
			errori.append("il ponte non ha mandato le illustrazioni del mazzo da preparare (%d)" % tavolo._precarica_ricevute)
		var preparate := _mie_con_percorso.values().count(true)
		if not _mie_con_percorso.is_empty() and preparate < _mie_con_percorso.size() * 0.9:
			errori.append("illustrazioni preparate in anticipo: solo %d delle %d carte mie viste" % [preparate, _mie_con_percorso.size()])
		var pedine_con := _pedine_viste.values().count(true)
		if not _pedine_viste.is_empty() and pedine_con == 0:
			errori.append("nessuna delle %d pedine viste ha l'illustrazione di Scryfall" % _pedine_viste.size())
		for e in _segni_sbagliati.values():
			errori.append(e)
		if int(tavolo._pilota.conteggi["selezioni"]) > 0 and _scelte_tavolo_disegnate == 0:
			errori.append("il pilota ha scelto carte sul tavolo ma il tavolo non ha mai mostrato la scelta")
		errori.append_array(await tavolo.verifiche._verifica_attacco_ripetuto())
		errori.append_array(await tavolo.verifiche._verifica_cronistoria())
		errori.append_array(await tavolo.verifiche._verifica_menu_pausa())
		# Suoni base: tutti caricati e ognuno partito almeno una volta (anche a volume spento si contano)
		if tavolo._suoni.caricati() != Suoni.ELENCO.size():
			errori.append("suoni caricati %d su %d" % [tavolo._suoni.caricati(), Suoni.ELENCO.size()])
		for nome in Suoni.ELENCO:
			# L'aria spostata da una carta che cade: con le animazioni spente non cade niente, e non deve sentirsi
			if nome == "aria" and Movimenti.spente():
				if int(tavolo._suoni.conteggio[nome]) > 0:
					errori.append("animazioni spente, ma l'aria di una carta che cade è suonata")
			elif int(tavolo._suoni.conteggio[nome]) == 0:
				errori.append("suono mai partito: %s" % nome)
	errori.append_array(tavolo.verifiche._verifica_comandi_blocco())
	errori.append_array(tavolo.verifiche._verifica_pilota_blocco_rifiutato())
	errori.append_array(tavolo.verifiche._verifica_pilota_attacco_rifiutato())
	errori.append_array(tavolo.verifiche._verifica_illustrazioni())
	errori.append_array(tavolo.verifiche._verifica_prova_a_4())
	errori.append_array(tavolo.verifiche._verifica_mucchi_in_attacco())
	errori.append_array(tavolo.verifiche._verifica_cima_del_grimorio())
	var riepilogo := "messaggi %d, turno %d, vincitore %s, carte scoperte %d, elementi disegnati %d" % [
		tavolo.stato.messaggi_ricevuti, TestiTavolo._numero(tavolo.stato.partita().get("Turn")), str(tavolo.stato.fine.get("vincitore")),
		carte_viste, tavolo._livello.get_child_count()]
	if tavolo.stato.io() >= 0:
		riepilogo += ", azioni del pilota %s, visto %s, azioni non valide %d" % [
			str(tavolo._pilota.conteggi), str(_visto), tavolo.stato.azioni_non_valide]
		riepilogo += ", pagamenti con la carta nella pila %d" % _pagamenti[true]
		riepilogo += ", priorità %s %s" % ["automatica" if Tavolo.priorita_automatica else "completa", str(_fermate)]
		riepilogo += ", pila più lunga vista %d, ridisegni con scelta sul tavolo %d (con la carta grande %d)" % [tavolo.pila._pila_piena_vista, _scelte_tavolo_disegnate, tavolo.zoom._carte_scelta_mostrate]
		riepilogo += ", pillole dei segnalini %d" % tavolo.campo._segnalini_disegnati
		riepilogo += ", finestre carte fuori dal tavolo %d, attacchi in due clic %d su %d" % [tavolo.finestre._finestre_carte_fuori,
				_due_clic_riusciti.size(), tavolo._pilota.due_clic.size()]
		riepilogo += ", attacchi spostati con un clic %d su %d" % [_spostamenti_riusciti.size(), tavolo._pilota.spostamenti.size()]
		riepilogo += ", carte attaccate disegnate %d, pedine con illustrazione %d su %d, illustrazioni da preparare %d (usate %d su %d)" % [tavolo.campo._attaccate_disegnate, _pedine_viste.values().count(true), _pedine_viste.size(), tavolo._precarica_ricevute, _mie_con_percorso.values().count(true), _mie_con_percorso.size()]
		riepilogo += ", mano iniziale disegnata %d, fila degli attaccanti mentre blocchi %d" % [tavolo.finestre._mano_iniziale_disegnata, tavolo.combattimento._fila_attaccanti_disegnate]
		riepilogo += ", cronistoria: voci %d, riquadri veri %d (chiusi dal pilota %d), combattimenti saltati spiegati %d" % [
			tavolo._cronistoria.voci.size(), tavolo._cronistoria.riquadri_creati, _riquadri_chiusi_dal_pilota, tavolo._cronistoria.avvisi_creati]
		if tavolo.stato.e_commander():
			riepilogo += ", tassa più alta vista %d, danni da comandante ricevuti %d" % [
				tavolo.campo._tassa_vista, tavolo.stato.danni_da_comandante(tavolo.stato.io())]
	riepilogo += ", animazioni (%s) %s" % [Movimenti.scelta, str(tavolo.voli._conteggio_animazioni)]
	riepilogo += ", suoni %s, carte con illustrazione %d" % [str(tavolo._suoni.conteggio), CartaVista.disegnate_con_illustrazione]
	if errori.is_empty():
		print("PROVA CLIENT OK: " + riepilogo)
		tavolo.get_tree().quit(0)
	else:
		print("PROVA CLIENT FALLITA: " + riepilogo)
		for e in errori.slice(0, 20):
			print("  - " + str(e))
		tavolo.get_tree().quit(1)


func _tasto_vero(tasto: Key) -> void:
	for giu in [true, false]:
		var e := InputEventKey.new()
		e.keycode = tasto
		e.pressed = giu
		tavolo.get_viewport().push_input(e)
		await tavolo.get_tree().process_frame


## Aspetta che «condizione» sia vera, al massimo «secondi». Per le prove.
func _aspetta(condizione: Callable, secondi: float) -> bool:
	var fino := Time.get_ticks_msec() + int(secondi * 1000)
	while Time.get_ticks_msec() < fino:
		if condizione.call():
			return true
		await tavolo.get_tree().create_timer(0.1).timeout
	return bool(condizione.call())


## Un clic vero del mouse al centro di un controllo: passa da Godot come quello di una persona, quindi si accorge
## se qualcosa copre il controllo o si prende il clic.
func _clic_vero(c: Control, maiusc := false, tasto := MOUSE_BUTTON_LEFT) -> void:
	if c == null:
		_errori_menu.append("clic vero: controllo mancante")
		return
	# Il mouse si lascia dove si è premuto: il pulsante intanto può essersi spostato o non esserci più
	var punto := c.get_global_rect().get_center()
	await _premi_punto(punto, true, maiusc, tasto)
	await _premi_punto(punto, false, maiusc, tasto)


func _premi_vero(c: Control, giu: bool, maiusc := false, tasto := MOUSE_BUTTON_LEFT) -> void:
	await _premi_punto(c.get_global_rect().get_center(), giu, maiusc, tasto)


## Lo stesso clic in un punto dello schermo: per ciò che sta sul tavolo inclinato.
func _clic_punto(punto: Vector2) -> void:
	await _premi_punto(punto, true)
	await _premi_punto(punto, false)


func _premi_punto(punto: Vector2, giu: bool, maiusc := false, tasto := MOUSE_BUTTON_LEFT) -> void:
	if giu:
		var mossa := InputEventMouseMotion.new()
		mossa.position = punto
		mossa.global_position = punto
		tavolo.get_viewport().push_input(mossa, true)
	var e := InputEventMouseButton.new()
	e.button_index = tasto
	e.pressed = giu
	e.position = punto
	e.global_position = punto
	e.shift_pressed = maiusc
	e.button_mask = (MOUSE_BUTTON_MASK_LEFT if tasto == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT) if giu else 0
	tavolo.get_viewport().push_input(e, true)
	await tavolo.get_tree().process_frame


func _contiene_testo(nodo: Node, cercato: String) -> bool:
	if nodo is Label and String(nodo.text) == cercato:
		return true
	for figlio in nodo.get_children():
		if _contiene_testo(figlio, cercato):
			return true
	return false
