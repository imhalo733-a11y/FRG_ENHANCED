## Disegno di una carta: cornice nostra con l'illustrazione di Scryfall, se è già sul PC.
class_name CartaVista
extends RefCounted

## Misure approvate con il mockup del 07/12/2026: 96×134 in campo e in mano (prima 84×118).
const GRANDE := Vector2(96, 134)
const PICCOLA := Vector2(56, 78)
const BASE := GRANDE
## Prova del responsabile del 16/12/2026 con le carte intere: a 250×350 il testo si leggeva a fatica, ora 300×419
## (le proporzioni di una carta vera, 63×88 mm).
const DETTAGLIO := Vector2(300, 419)
## Fra la carta ingrandita e la striscia sotto
const STACCO_STRISCIA := 4.0
## Altezza minima dell'illustrazione nella carta ingrandita, quando il testo è lungo
const ARTE_MINIMA := 96.0

const COLORI := Mana.CORNICI
const MULTICOLORE := Mana.CORNICE_MULTI
const INCOLORE := Mana.CORNICE_INCOLORE
const BORDO := Stile.CARTA_BORDO
const INCHIOSTRO := Stile.INCHIOSTRO

## La taglia più piccola del nome su una carta del piano
const NOME_MINIMO := 7
## Nomi già misurati da nome_3d
static var _nomi_3d := {}

## Fonte delle illustrazioni (la crea il tavolo); senza, le carte restano senza immagine.
static var illustrazioni: Illustrazioni = null
## Quante carte sono state disegnate con l'illustrazione vera (per le prove).
static var disegnate_con_illustrazione := 0
## Quante carte intere sono state disegnate (per le prove).
static var disegnate_intere := 0


static func e_terra(stato: Dictionary) -> bool:
	return _testo_di(stato.get("Type")).contains("Land")


static func colore_di(stato: Dictionary) -> Color:
	if e_terra(stato):
		return INCOLORE
	var c := _testo_di(stato.get("Colors"))
	if c.length() == 1 and COLORI.has(c):
		return COLORI[c]
	if c.length() > 1:
		return MULTICOLORE
	return INCOLORE


## Dorso di una carta coperta.
static func dorso(misura: Vector2 = PICCOLA) -> Control:
	var p := Panel.new()
	p.custom_minimum_size = misura
	p.size = misura
	p.add_theme_stylebox_override("panel", _stile(Stile.DORSO, Stile.OTTONE_CHIARO, Stile.RAGGIO_CARTA + 1))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Una cornice più piccola dentro: anche minuscola si legge come il dorso di una carta, non come una casella vuota
	var margine := roundf(misura.x * 0.16)
	var dentro := Panel.new()
	dentro.add_theme_stylebox_override("panel", _stile(Stile.DORSO_DENTRO, Stile.OTTONE_SCURO, Stile.RAGGIO_CARTA - 1))
	dentro.position = Vector2(margine, margine)
	dentro.size = misura - Vector2(margine, margine) * 2.0
	dentro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(dentro)
	return p


## Fronte di una carta, con la cornice approvata il 07/12/2026 (canvas, tavola «Carte illustrate»):
## nome e costo in alto, illustrazione, tipo, forza/costituzione, illustratore in basso.
## Si disegna alla misura BASE e si scala: in mano dell'avversario e in volo la carta è più piccola.
## «tappata» la ruota di 90 gradi e scurisce la cornice, mai l'illustrazione (regola di Scryfall).
static func fronte(stato: Dictionary, tappata: bool, misura: Vector2 = GRANDE, scarica_arte: bool = true) -> Control:
	var radice := Control.new()
	radice.custom_minimum_size = misura
	radice.size = misura
	var dentro := Control.new()
	dentro.size = BASE
	dentro.scale = Vector2.ONE * (misura.x / BASE.x)
	dentro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radice.add_child(dentro)

	var terra := e_terra(stato)
	var cornice := colore_di(stato)
	if tappata:
		cornice = cornice.darkened(0.18)
	var p := Panel.new()
	p.size = BASE
	p.add_theme_stylebox_override("panel", _stile(cornice, BORDO, 7))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.clip_contents = true
	dentro.add_child(p)

	# Costo con le nostre icone di mana (Fase 7, Issue #26): a questa misura si leggono soprattutto dal colore
	var spazio_costo := 0.0
	var icone := Mana.icone(stato.get("ManaCost"), 11.0, 50.0)
	if icone.size.x > 0.0:
		icone.position = Vector2(BASE.x - 4 - icone.size.x, 3 + (11.0 - icone.size.y) / 2.0)
		p.add_child(icone)
		spazio_costo = icone.size.x + 3.0
	else:
		icone.free()
	var nome := _etichetta("", 10, true)
	_adatta(nome, _testo_di(stato.get("Name"), "?"), BASE.x - 10 - spazio_costo, 10, 8)
	nome.position = Vector2(5, 2)
	nome.size = Vector2(BASE.x - 10 - spazio_costo, 15)
	p.add_child(nome)

	_arte(p, stato, area_arte(terra), scarica_arte)

	if not terra:
		var tipo := _etichetta(_tipo_breve(stato.get("Type")), 8, false)
		tipo.position = Vector2(5, 92)
		tipo.size = Vector2(BASE.x - 10, 13)
		tipo.clip_text = true
		tipo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		p.add_child(tipo)

	var artista := _testo_di(stato.get("Artista"))
	if artista != "":
		var ill := _etichetta("Ill. " + artista, 7, false)
		ill.add_theme_color_override("font_color", Stile.INCHIOSTRO_TENUE)
		ill.position = Vector2(5, BASE.y - 15)
		ill.size = Vector2(BASE.x - 46 if not terra else BASE.x - 10, 12)
		ill.clip_text = true
		ill.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		p.add_child(ill)

	if ha_forza(stato) and not terra:
		_forza(p, stato, Vector2(BASE.x - 38, BASE.y - 22), 11)

	if tappata:
		radice.pivot_offset = misura / 2
		radice.rotation_degrees = 90
	return radice


## Il bordo di una carta sul tavolo 3D, come nel mockup del 19/12/2026: il colore della carta, pieno; le terre base
## il colore del loro mana, le altre terre un grigio bruno.
static func colore_3d(stato: Dictionary) -> Color:
	if e_terra(stato):
		var tipo := _testo_di(stato.get("Type"))
		if tipo.contains("Basic"):
			for coppia in [["Plains", "W"], ["Island", "U"], ["Swamp", "B"], ["Mountain", "R"], ["Forest", "G"]]:
				if tipo.contains(coppia[0]):
					return Mana.CORNICI_3D[coppia[1]]
		return Mana.CORNICE_3D_TERRA
	var c := _testo_di(stato.get("Colors"))
	if c.length() == 1 and Mana.CORNICI_3D.has(c):
		return Mana.CORNICI_3D[c]
	if c.length() > 1:
		return Mana.CORNICE_3D_MULTI
	return Mana.CORNICE_3D_INCOLORE


## La taglia del nome sul piano: quella del mockup per le carte medie, in proporzione per le altre.
static func taglia_nome_3d(misura: Vector2) -> int:
	return clampi(roundi(Stile.TAVOLO_CARTA * misura.x / 64.0), 8, 15)


## Come scrivere il nome su una carta del piano perché si legga tutto: [testo, taglia, righe]. Al massimo due righe e
## mai una parola spezzata. Prima il nome intero, anche di poco più piccolo; poi, se ha una virgola («Lathril, Blade
## of the Elves»), solo la parte prima, come già fa «Lathril in campo» nella zona di comando; poi si rimpicciolisce
## fino a NOME_MINIMO. Se non basta nemmeno così restano i puntini: il nome intero è nell'ingrandimento.
static func nome_3d(nome: String, largo: float, taglia: int) -> Array:
	var chiave := "%s|%.1f|%d" % [nome, largo, taglia]
	if _nomi_3d.has(chiave):
		return _nomi_3d[chiave]
	var corto := nome.get_slice(",", 0)
	var prove: Array = []
	for t in range(taglia, maxi(NOME_MINIMO, taglia - 2) - 1, -1):
		prove.append([nome, t])
	for t in range(taglia, NOME_MINIMO - 1, -1):
		prove.append([corto, t])
	var r := [corto, mini(taglia, NOME_MINIMO), 2]
	for p in prove:
		var righe := righe_nome(p[0], largo, p[1])
		if righe > 0:
			r = [p[0], p[1], righe]
			break
	_nomi_3d[chiave] = r
	return r


## Quante righe servono al nome (1 o 2); 0 se non ci sta: più di due righe, o una parola più larga dello spazio.
static func righe_nome(nome: String, largo: float, taglia: int) -> int:
	var paragrafo := TextParagraph.new()
	paragrafo.add_string(nome, Stile.CARATTERE_CARTA, taglia)
	paragrafo.width = largo
	paragrafo.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
	var righe := paragrafo.get_line_count()
	for i in righe:
		if paragrafo.get_line_size(i).x > largo:
			return 0
	return righe if righe <= 2 else 0


## La carta appoggiata sul piano del tavolo 3D, come nel mockup approvato (docs/mockup/tavolo-3d.dc.html): il bordo
## del colore della carta, l'illustrazione che la riempie (finché non arriva, il colore pieno), il nome su una
## fascia scura in alto, forza/costituzione su un'etichetta chiara in basso a destra e, per un mucchio di carte
## uguali, «×N» su un'etichetta d'ottone in basso a sinistra. Niente costo, tipo e illustratore: a questa misura non
## si leggono, e l'ingrandimento li mostra. «tappata» la gira di 90 gradi e scurisce bordo e fascia, mai
## l'illustrazione (regola di Scryfall). L'altezza della fascia è nel meta «fascia»: i segnalini vanno sotto.
static func sul_tavolo(stato: Dictionary, tappata: bool, misura: Vector2, quante := 1) -> Control:
	var radice := Control.new()
	radice.custom_minimum_size = misura
	radice.size = misura
	var colore := colore_3d(stato)
	var bordo := colore.darkened(0.2) if tappata else colore
	var p := Panel.new()
	p.size = misura
	var st := StyleBoxFlat.new()
	st.bg_color = colore
	st.border_color = bordo
	st.set_border_width_all(2)
	st.set_corner_radius_all(Stile.RAGGIO_CARTA)
	st.shadow_color = Color(Stile.TAVOLO_INCHIOSTRO, 0.6)
	st.shadow_offset = Vector2(0, 4)
	st.shadow_size = 4
	st.anti_aliasing_size = 1.0
	p.add_theme_stylebox_override("panel", st)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radice.add_child(p)
	var dentro := Rect2(Vector2(2, 2), misura - Vector2(4, 4))
	var t: Texture2D = null
	if illustrazioni != null:
		t = illustrazioni.trama(_testo_di(stato.get("Scryfall")))
	if t != null:
		var arte := TextureRect.new()
		Illustrazioni.metti(arte, t)
		arte.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		arte.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		arte.position = dentro.position
		arte.size = dentro.size
		arte.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var taglio := Control.new()
		taglio.clip_contents = true
		taglio.position = Vector2.ZERO
		taglio.size = misura
		taglio.mouse_filter = Control.MOUSE_FILTER_IGNORE
		taglio.add_child(arte)
		radice.add_child(taglio)
		disegnate_con_illustrazione += 1

	# Il nome: una o due righe sulla fascia scura (mockup: rgba(18,12,8,.86), testo #f1e6cf)
	var margine := 4.0 if misura.x > 70.0 else 2.0
	var largo := dentro.size.x - margine * 2.0
	var scelto := nome_3d(_testo_di(stato.get("Name"), "?"), largo, taglia_nome_3d(misura))
	var nome: String = scelto[0]
	var taglia: int = scelto[1]
	var righe: int = scelto[2]
	# Le righe un poco strette (mockup: line-height 1.12); l'etichetta è alta quanto il suo testo, la fascia 3 punti
	# in più sopra e sotto
	var alto_testo := righe * Stile.CARATTERE_CARTA.get_height(taglia) - (righe - 1) * 2.0
	var fascia_alta := alto_testo + 6.0
	var fascia := ColorRect.new()
	fascia.color = Color(Stile.TAVOLO_PANNELLO, 0.86).darkened(0.2 if tappata else 0.0)
	fascia.position = dentro.position
	fascia.size = Vector2(dentro.size.x, fascia_alta)
	fascia.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radice.add_child(fascia)
	var l := _etichetta(nome, taglia, false)
	l.add_theme_font_override("font", Stile.CARATTERE_CARTA)
	l.add_theme_color_override("font_color", Stile.TAVOLO_TESTO)
	l.add_theme_constant_override("line_spacing", -2)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.max_lines_visible = 2
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.position = Vector2(margine, 3)
	l.size = Vector2(largo, alto_testo + 1.0)
	fascia.add_child(l)
	radice.set_meta("fascia", dentro.position.y + fascia_alta)

	var taglia_forza := Stile.TAVOLO_FORZA if misura.x <= 70.0 else Stile.TESTO_S + 1
	if ha_forza(stato) and not e_terra(stato):
		var fc := cartellino("%d/%d" % [_valore(stato.get("Power")), _valore(stato.get("Toughness"))], taglia_forza,
				Stile.TAVOLO_TESTO)
		fc.position = misura - fc.size - Vector2(3, 3)
		radice.add_child(fc)
	if quante > 1:
		var conto := cartellino("×%d" % quante, taglia_forza, Stile.OTTONE)
		conto.name = "Conto"
		conto.position = Vector2(3, misura.y - conto.size.y - 3)
		radice.add_child(conto)

	if tappata:
		radice.pivot_offset = misura / 2
		radice.rotation_degrees = 90
	return radice


## Un'etichetta piena del piano, con la scritta in grassetto al centro: forza/costituzione, «×N», «attacca»…
## Il fondo è un pannello alto quanto la scritta: un'etichetta di Godot, misurata prima di entrare nella scena, usa
## il carattere di base e resta più alta del suo testo.
static func cartellino(testo: String, taglia: int, fondo: Color, colore := Stile.TAVOLO_INCHIOSTRO,
		raggio := Stile.RAGGIO_CARTELLINO, margine := Vector2(4, 0)) -> Panel:
	var p := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = fondo
	st.set_corner_radius_all(raggio)
	p.add_theme_stylebox_override("panel", st)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size = (Stile.CARATTERE_FORTE.get_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, -1, taglia) + margine * 2.0).ceil()
	var l := _etichetta(testo, taglia, true)
	l.name = "Testo"
	l.add_theme_font_override("font", Stile.CARATTERE_FORTE)
	l.add_theme_color_override("font_color", colore)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.add_child(l)
	return p


## Il velo di una carta del piano che ora non puoi scegliere: copre bordo e fascia del nome, mai l'illustrazione
## (regola di Scryfall). Si chiama «Velo» come quello di fronte(): la prova lo cerca per nome.
static func velo_3d(misura: Vector2, fascia: float) -> Control:
	var radice := Control.new()
	radice.name = "Velo"
	radice.size = misura
	radice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for r in [Rect2(0, 0, misura.x, fascia), Rect2(0, misura.y - 3, misura.x, 3), Rect2(0, fascia, 3, misura.y - fascia),
			Rect2(misura.x - 3, fascia, 3, misura.y - fascia)]:
		var pezzo := ColorRect.new()
		pezzo.color = Color(Stile.TAVOLO_INCHIOSTRO, 0.62)
		pezzo.position = r.position
		pezzo.size = r.size
		pezzo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		radice.add_child(pezzo)
	return radice


## La carta intera di Scryfall (in inglese), come nella mano e nello zoom di un gioco di carte
## digitale: richiesta del responsabile del 16/12/2026. Sul tavolo resta fronte(): a 96 pixel il testo di una carta
## intera non si legge. Finché l'immagine non è sul PC (o senza rete) si disegna fronte(), come prima.
## Mai scurita né ricolorata (regola di Scryfall): una carta che ora non puoi scegliere non ha il velo.
static func intera(stato: Dictionary, misura: Vector2 = GRANDE) -> Control:
	var t := trama_intera(stato)
	if t == null:
		# In attesa della carta intera: la cornice, con il ritaglio solo se è già sul PC (non si scarica due volte).
		# Quando l'immagine arriva prende il posto della cornice da sola: le finestre di scelta non si ridisegnano.
		var attesa := InteraInAttesa.new()
		attesa.custom_minimum_size = misura
		attesa.size = misura
		attesa.percorso = Illustrazioni.intera(_testo_di(stato.get("Scryfall")))
		attesa.cornice = fronte(stato, false, misura, false)
		# Il mouse lo gestisce chi usa la carta (clic, «tieni premuto»): la cornice dentro non deve prenderselo
		attesa.cornice.mouse_filter = Control.MOUSE_FILTER_IGNORE
		attesa.add_child(attesa.cornice)
		return attesa
	var radice := Control.new()
	radice.custom_minimum_size = misura
	radice.size = misura
	radice.set_meta("intera", true)
	radice.add_child(_immagine_intera(t, misura))
	disegnate_intere += 1
	return radice


## Le immagini con cui si disegna adesso la carta (numeri delle trame, 0 se manca): quando ne arriva una, la carta va rifatta.
static func immagini_di(stato: Dictionary, tutta: bool) -> Array:
	var percorso := _testo_di(stato.get("Scryfall"))
	if illustrazioni == null or percorso == "":
		return []
	var r: Array = []
	if tutta:
		var t := trama_intera(stato)
		if t != null:
			return [t.get_instance_id()]
		r.append(0)
	var arte: Texture2D = illustrazioni.sul_pc(percorso) if tutta else illustrazioni.trama(percorso)
	r.append(arte.get_instance_id() if arte != null else 0)
	return r


## L'immagine della carta intera se è già sul PC; intanto la chiede (arriva col segnale «pronta»).
static func trama_intera(stato: Dictionary) -> Texture2D:
	var percorso := _testo_di(stato.get("Scryfall"))
	if illustrazioni == null or percorso == "":
		return null
	return illustrazioni.trama(Illustrazioni.intera(percorso))


## L'immagine stirata alla misura (la carta ha già le proporzioni giuste) con gli angoli arrotondati come una carta vera.
static func _immagine_intera(t: Texture2D, misura: Vector2) -> Control:
	var cornice := Panel.new()
	var sf := StyleBoxFlat.new()
	# Il fondo deve essere pieno: i figli si vedono solo dove il pannello è disegnato (angoli arrotondati compresi)
	sf.bg_color = BORDO
	sf.set_corner_radius_all(int(round(misura.x * 0.045)))
	cornice.add_theme_stylebox_override("panel", sf)
	cornice.size = misura
	cornice.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	cornice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var immagine := TextureRect.new()
	Illustrazioni.metti(immagine, t)
	immagine.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	immagine.stretch_mode = TextureRect.STRETCH_SCALE
	immagine.size = misura
	immagine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cornice.add_child(immagine)
	return cornice


## Velo scuro sulla cornice di una carta che ora non puoi scegliere (Fase 5, mockup «Bersagli»).
## Copre nome, tipo e bordo ma lascia libera l'illustrazione: Scryfall non permette di scurirla.
## Si aggiunge come figlio della carta, quindi gira con lei se è tappata.
static func velo(misura: Vector2, terra: bool) -> Control:
	var radice := Control.new()
	radice.name = "Velo"
	radice.size = misura
	radice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var k := misura.x / BASE.x
	for r in pezzi_velo(terra):
		var pezzo := ColorRect.new()
		pezzo.color = Color(Stile.RIQUADRO_FONDO, 0.62)
		pezzo.position = r.position * k
		pezzo.size = r.size * k
		pezzo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		radice.add_child(pezzo)
	return radice


## I quattro pezzi del velo alla misura BASE: sopra, sotto, a sinistra e a destra dell'illustrazione.
static func pezzi_velo(terra: bool) -> Array:
	var arte := area_arte(terra)
	return [
		Rect2(0, 0, BASE.x, arte.position.y),
		Rect2(0, arte.end.y, BASE.x, BASE.y - arte.end.y),
		Rect2(0, arte.position.y, arte.position.x, arte.size.y),
		Rect2(arte.end.x, arte.position.y, BASE.x - arte.end.x, arte.size.y),
	]


## Dove sta l'illustrazione sulla carta alla misura BASE (la stessa di fronte()).
static func area_arte(terra: bool) -> Rect2:
	return Rect2(3, 18, BASE.x - 6, 96.0 if terra else 72.0)


## La carta in grande al passaggio del mouse: la carta intera di Scryfall se è sul PC, altrimenti la nostra
## cornice con il testo intero, l'illustratore e il copyright. «in_gioco»: la carta è sul tavolo, quindi
## forza e costituzione possono essere cambiate e altre carte possono averle dato parole chiave.
static func dettaglio(stato: Dictionary, in_gioco: bool = true) -> Control:
	var t := trama_intera(stato)
	if t != null:
		return _dettaglio_intero(stato, t, in_gioco)
	var terra := e_terra(stato)
	var p := Panel.new()
	p.size = DETTAGLIO
	p.add_theme_stylebox_override("panel", _stile(colore_di(stato), BORDO, 12))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.clip_contents = true
	var icone := Mana.icone(stato.get("ManaCost"), 18.0, 120.0)
	var spazio := DETTAGLIO.x - 20 - (icone.size.x + 8.0 if icone.size.x > 0.0 else 0.0)
	var nome := _etichetta("", 16, true)
	_adatta(nome, _testo_di(stato.get("Name"), "?"), spazio, 16, 12)
	nome.position = Vector2(10, 5)
	nome.size = Vector2(spazio, 24)
	p.add_child(nome)
	if icone.size.x > 0.0:
		icone.position = Vector2(DETTAGLIO.x - 10 - icone.size.x, 8 + (18.0 - icone.size.y) / 2.0)
		p.add_child(icone)
	else:
		icone.free()
	# Testo intero (prova del 08/12/2026): Forge separa i paragrafi con righe vuote («\r\n\r\n»), che qui
	# diventano un solo a capo. Se il testo è lungo, l'illustrazione si accorcia e poi il carattere rimpicciolisce.
	var regole := testo_regole(stato)
	# Prova a 4 del 13/12/2026: le Sliver di IA 2 non morivano per i danni perché Sliver Hivelord dà loro
	# indistruttibile, ma il testo stampato non lo dice. Le parole chiave ricevute da altre carte in una riga.
	var ricevute := parole_ricevute(stato)
	if not ricevute.is_empty():
		regole = (regole + "\n" if regole != "" else "") + "Da altre carte: " + ", ".join(ricevute)
	var alta := (240.0 if terra else 176.0) * DETTAGLIO.y / 350.0
	var taglia_testo := 11
	while regole != "":
		var spazio_testo := DETTAGLIO.y - (32.0 + alta + 6.0) - 20 - 44
		# Misura come la fa l'etichetta: righe a capo × (altezza del carattere + spazio fra le righe).
		# Un'etichetta fuori dalla scena non sa ancora quante righe avrà: si misura con il paragrafo.
		var font := ThemeDB.fallback_font
		var paragrafo := TextParagraph.new()
		paragrafo.add_string(regole, font, taglia_testo)
		paragrafo.width = DETTAGLIO.x - 20
		paragrafo.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		var riga := font.get_height(taglia_testo) + ThemeDB.get_default_theme().get_constant("line_spacing", "Label")
		var righe := paragrafo.get_line_count()
		var stanno := int(floor((spazio_testo + 0.5) / riga))
		if righe <= stanno:
			break
		if alta > ARTE_MINIMA:
			alta = maxf(ARTE_MINIMA, alta - (righe - stanno) * riga)
		elif taglia_testo > 8:
			taglia_testo -= 1
		else:
			break
	_arte(p, stato, Rect2(6, 32, DETTAGLIO.x - 12, alta))
	var y := 32.0 + alta + 6.0
	var tipo := _etichetta(_testo_di(stato.get("Type")), 12, true)
	tipo.position = Vector2(10, y)
	tipo.size = Vector2(DETTAGLIO.x - 20, 18)
	tipo.clip_text = true
	tipo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	p.add_child(tipo)
	var testo := _testo_regole_in(regole, taglia_testo, Vector2(DETTAGLIO.x - 20, DETTAGLIO.y - y - 20 - 44))
	testo.position = Vector2(10, y + 20)
	p.add_child(testo)
	if ha_forza(stato) and not terra:
		_forza(p, stato, Vector2(DETTAGLIO.x - 58, DETTAGLIO.y - 46), 15)
	var credito := "™ & © Wizards of the Coast"
	var artista := _testo_di(stato.get("Artista"))
	if artista != "":
		credito = "Ill. %s · %s" % [artista, credito]
	var ill := _etichetta(credito, 9, false)
	ill.add_theme_color_override("font_color", Stile.INCHIOSTRO_TENUE)
	ill.position = Vector2(10, DETTAGLIO.y - 20)
	ill.size = Vector2(DETTAGLIO.x - 20, 14)
	ill.clip_text = true
	ill.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	p.add_child(ill)
	return p


## Lo zoom con la carta intera. Sopra la carta non si scrive niente (chiesto dal responsabile il 25/12/2026: il
## bollino della forza ne copriva un angolo). Quello che è cambiato in partita sta in una striscia sotto: forza e
## costituzione di adesso, solo se diverse da quelle stampate, e le parole chiave date da altre carte.
static func _dettaglio_intero(stato: Dictionary, t: Texture2D, in_gioco: bool) -> Control:
	var radice := Control.new()
	radice.size = DETTAGLIO
	radice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radice.set_meta("intera", true)
	radice.add_child(_immagine_intera(t, DETTAGLIO))
	disegnate_intere += 1
	if not in_gioco:
		return radice
	var forza := forza_cambiata(stato)
	var ricevute := parole_ricevute(stato)
	if forza == "" and ricevute.is_empty():
		return radice
	var striscia := Panel.new()
	striscia.name = "striscia"
	striscia.add_theme_stylebox_override("panel", _stile(Stile.CARTA_BORDO, Stile.CARTA_BORDO, 6))
	striscia.position = Vector2(0, DETTAGLIO.y + STACCO_STRISCIA)
	striscia.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var y := 4.0
	if forza != "":
		var adesso := _etichetta("Adesso " + forza, 15, true)
		adesso.add_theme_color_override("font_color", Color.WHITE)
		adesso.position = Vector2(8, y)
		adesso.size = Vector2(DETTAGLIO.x - 16, 20)
		striscia.add_child(adesso)
		y += 22.0
	if not ricevute.is_empty():
		var testo := _etichetta("Da altre carte: " + ", ".join(ricevute), 11, true)
		testo.add_theme_color_override("font_color", Color.WHITE)
		testo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		testo.position = Vector2(8, y)
		testo.size = Vector2(DETTAGLIO.x - 16, 16)
		striscia.add_child(testo)
		var font := ThemeDB.fallback_font
		var righe := ceili(font.get_string_size(testo.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x / (DETTAGLIO.x - 24.0))
		y += maxi(1, righe) * 17
	striscia.size = Vector2(DETTAGLIO.x, y + 6.0)
	radice.add_child(striscia)
	return radice


## Lo spazio che occupa una carta ingrandita: la carta e, se c'è, la striscia sotto.
static func misura_dettaglio(vista: Control) -> Vector2:
	var striscia := vista.get_node_or_null("striscia") as Control
	return DETTAGLIO if striscia == null else Vector2(DETTAGLIO.x, striscia.position.y + striscia.size.y)


## Forza e costituzione di adesso («6/6») se non sono quelle scritte sulla carta; "" se sono uguali o non le ha.
static func forza_cambiata(stato: Dictionary) -> String:
	if not ha_forza(stato) or e_terra(stato):
		return ""
	var adesso := "%d/%d" % [_valore(stato.get("Power")), _valore(stato.get("Toughness"))]
	return "" if adesso == _testo_di(stato.get("ForzaStampata")) else adesso


## Riquadro dell'illustrazione: l'immagine di Scryfall se è già sul PC, altrimenti un fondo scuro.
## L'immagine copre il riquadro senza deformarsi (si tagliano i bordi, mai si stira).
static func _arte(p: Control, stato: Dictionary, r: Rect2, scarica: bool = true) -> void:
	var fondo := Panel.new()
	var sf := StyleBoxFlat.new()
	sf.bg_color = colore_di(stato).darkened(0.45)
	sf.set_corner_radius_all(3)
	fondo.add_theme_stylebox_override("panel", sf)
	fondo.position = r.position
	fondo.size = r.size
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fondo.clip_contents = true
	p.add_child(fondo)
	var t: Texture2D = null
	if illustrazioni != null:
		t = illustrazioni.trama(_testo_di(stato.get("Scryfall"))) if scarica else illustrazioni.sul_pc(_testo_di(stato.get("Scryfall")))
	if t == null:
		return
	var arte := TextureRect.new()
	Illustrazioni.metti(arte, t)
	arte.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arte.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	arte.size = r.size
	arte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fondo.add_child(arte)
	disegnate_con_illustrazione += 1


static func _forza(p: Control, stato: Dictionary, dove: Vector2, taglia: int) -> void:
	var fc := _etichetta("%d/%d" % [_valore(stato.get("Power")), _valore(stato.get("Toughness"))], taglia, true)
	fc.add_theme_color_override("font_color", Color.WHITE)
	fc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sfondo := Panel.new()
	sfondo.add_theme_stylebox_override("panel", _stile(INCHIOSTRO, INCHIOSTRO, 4))
	sfondo.size = Vector2(taglia * 3 + 1, taglia + 7)
	sfondo.position = dove
	sfondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fc.size = sfondo.size
	fc.position = Vector2(0, 1)
	sfondo.add_child(fc)
	p.add_child(sfondo)


## Forza o costituzione: un valore mancante (Forge non manda lo 0) vale 0.
static func _valore(v: Variant) -> int:
	return 0 if v == null else int(v)


static func _larghezza(testo: String, taglia: int) -> float:
	return ThemeDB.fallback_font.get_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, -1, taglia).x


## Scrive «testo» nello spazio dato: prima rimpicciolisce il carattere fino a «minima»,
## poi accorcia con i puntini. Così il nome non finisce mai sopra il costo.
static func _adatta(l: Label, testo: String, spazio: float, massima: int, minima: int) -> void:
	var taglia := massima
	while taglia > minima and _larghezza(testo, taglia) > spazio:
		taglia -= 1
	var t := testo
	while t.length() > 1 and _larghezza(t, taglia) > spazio:
		t = t.left(t.length() - 2) + "…"
	l.text = t
	l.add_theme_font_size_override("font_size", taglia)


## «{2}{R}» → «2R»: in piccolo le graffe rubano spazio. «no cost» → nulla.
## L'etichetta del testo delle regole, già della sua misura.
static func _testo_regole_in(regole: String, taglia: int, misura: Vector2) -> Label:
	var testo := _etichetta(regole, taglia, false)
	# A capo prima della misura: altrimenti l'etichetta si allarga alla riga intera ed esce dalla carta
	testo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	testo.clip_text = true
	testo.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	testo.size = misura
	return testo


## Forza e costituzione si mostrano per ogni creatura. Forge non manda i valori uguali al predefinito:
## una forza 0 (Polygoyf con i cimiteri vuoti, prova del 08/12/2026) arriva come «mancante» e vale 0.
static func ha_forza(stato: Dictionary) -> bool:
	if _testo_di(stato.get("Type")).contains("Creature"):
		return true
	return stato.get("Power") != null and stato.get("Toughness") != null


## Testo delle regole da mostrare: paragrafi su righe singole, senza righe vuote.
## Senza testo stampato (effetti della zona di comando, alcune pedine) si usa il testo delle abilità che
## Forge scrive per la carta in gioco (prova a 4 del 13/12/2026: zoom di «Radiation» col riquadro vuoto).
static func testo_regole(stato: Dictionary) -> String:
	var grezzo := _testo_di(stato.get("OracleText"))
	if grezzo.strip_edges() == "":
		grezzo = _testo_di(stato.get("AbilityText"))
	var t := grezzo.replace("\r\n", "\n").replace("\r", "\n").replace("\\n", "\n")
	while t.contains("\n\n"):
		t = t.replace("\n\n", "\n")
	return t.strip_edges()


## Le parole chiave che la carta ha adesso ma che il suo testo non dice: date da altre carte (Sliver Hivelord dà
## «Indestructible» alle Sliver) o da effetti. Il ponte manda «Keywords» come elenco di {"keyword", "title", ...}.
static func parole_ricevute(stato: Dictionary) -> PackedStringArray:
	var r := PackedStringArray()
	var parole: Variant = stato.get("Keywords")
	if not parole is Array:
		return r
	var proprio := testo_regole(stato).to_lower()
	for k in parole:
		if not k is Dictionary:
			continue
		var nome := _testo_di(k.get("title")).strip_edges()
		if nome == "":
			nome = _testo_di(k.get("original")).strip_edges()
		if nome == "" or nome.contains("$") or nome.contains("|") or nome in r:
			continue
		# Voci interne di Forge, non parole chiave da leggere (prova sulla 0.7.0-alpha.18, Ingenious Prodigy:
		# «etbCounter:P1P1:X», cioè «entra con X segnalini +1/+1», che il testo della carta dice già)
		if voce_interna(nome):
			continue
		if proprio.contains(nome.to_lower()):
			continue
		# Akroma: «protection from black and from red» dice tutte e due le protezioni
		if nome.begins_with("Protection from ") and proprio.contains("protection") and proprio.contains(nome.to_lower().trim_prefix("protection ")):
			continue
		r.append(nome)
	return r


## Una voce interna di Forge scritta come «nome:valore:...» (etbCounter:P1P1:X, ecc.): una parola attaccata ai
## due punti, senza spazio dopo. Le parole chiave vere non sono scritte così.
static func voce_interna(nome: String) -> bool:
	var due_punti := nome.find(":")
	if due_punti <= 0 or due_punti == nome.length() - 1 or nome[due_punti + 1] == " ":
		return false
	return not nome.substr(0, due_punti).contains(" ")


static func _tipo_breve(v: Variant) -> String:
	return _testo_di(v).replace("Creature - ", "").replace("Creature — ", "")


static func _testo_di(v: Variant, predefinito: String = "") -> String:
	return predefinito if v == null else str(v)


static func _etichetta(testo: String, taglia: int, grassetto: bool) -> Label:
	var l := Label.new()
	l.text = testo
	l.add_theme_font_size_override("font_size", taglia)
	l.add_theme_color_override("font_color", INCHIOSTRO)
	if grassetto:
		l.add_theme_constant_override("outline_size", 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func _stile(sfondo: Color, bordo: Color, raggio: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = sfondo
	s.border_color = bordo
	s.set_border_width_all(2)
	s.set_corner_radius_all(raggio)
	return s


## Una carta intera che aspetta la sua immagine: intanto mostra la cornice, poi la sostituisce senza toccare
## quello che il tavolo ci ha messo sopra (segni, segnalini, alone). Il collegamento al segnale «pronta» si
## scioglie da solo quando la carta sparisce.
class InteraInAttesa:
	extends Control
	var percorso := ""
	var cornice: Control

	func _ready() -> void:
		if CartaVista.illustrazioni != null and percorso != "":
			CartaVista.illustrazioni.pronta.connect(_arrivata)

	func _arrivata(arrivato: String) -> void:
		if arrivato != percorso or cornice == null:
			return
		var t: Texture2D = CartaVista.illustrazioni.trama(percorso)
		if t == null:
			return
		CartaVista.illustrazioni.pronta.disconnect(_arrivata)
		# La cornice e il suo eventuale velo: la carta intera non si scurisce mai
		var velo := get_node_or_null("Velo")
		if velo != null:
			velo.queue_free()
		cornice.queue_free()
		cornice = null
		var immagine := CartaVista._immagine_intera(t, size)
		add_child(immagine)
		move_child(immagine, 0)
		set_meta("intera", true)
		CartaVista.disegnate_intere += 1
