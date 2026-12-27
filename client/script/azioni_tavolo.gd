## La colonna in basso a destra: fase del turno, che cosa chiede Forge, i pulsanti «Passa» e simili, il mana in
## riserva, e l'annuncio di fine partita.
class_name AzioniTavolo
extends RefCounted

var tavolo: Tavolo

const FASI := {
	"UNTAP": "Stappa",
	"UPKEEP": "Mantenimento",
	"DRAW": "Acquisizione",
	"MAIN1": "Prima fase principale",
	"COMBAT_BEGIN": "Inizio del combattimento",
	"COMBAT_DECLARE_ATTACKERS": "Dichiarazione degli attaccanti",
	"COMBAT_DECLARE_BLOCKERS": "Dichiarazione dei bloccanti",
	"COMBAT_FIRST_STRIKE_DAMAGE": "Danno da attacco improvviso",
	"COMBAT_DAMAGE": "Danno da combattimento",
	"COMBAT_END": "Fine del combattimento",
	"MAIN2": "Seconda fase principale",
	"END_OF_TURN": "Fine del turno",
	"CLEANUP": "Cancellazione",
}
## I nomi corti delle fasi nel pannello sopra «Passa» del tavolo 3D (mockup: «Principale 1», «Bloccanti»).
const FASI_3D := {
	"MAIN1": "Principale 1",
	"COMBAT_BEGIN": "Inizio combattimento",
	"COMBAT_DECLARE_ATTACKERS": "Dichiara attaccanti",
	"COMBAT_DECLARE_BLOCKERS": "Bloccanti",
	"COMBAT_FIRST_STRIKE_DAMAGE": "Attacco improvviso",
	"COMBAT_DAMAGE": "Danni",
	"COMBAT_END": "Fine combattimento",
	"MAIN2": "Principale 2",
	"END_OF_TURN": "Fine del turno",
}
## (la richiesta di Forge: larga come il riquadro del combattimento del mockup, finisce sopra la fase e cresce in su)
static var RICHIESTA_3D: Rect2:
	get:
		return Rect2(1064.0 + Schermo.extra(), 600, 349, 130)
## Quanto può crescere: più su comincia il riquadro dell'avversario di destra, con le sue carte (Issue #152)
const RICHIESTA_3D_MASSIMA := 140.0
## Colonna in basso a destra (mockup: x 1300, larga 270, sul nostro schermo più stretto): fase, «Passa», secondo.
static var FASE_3D: Rect2:
	get:
		return Rect2(1166.0 + Schermo.extra(), 742, 254, 30)
static var PASSA_3D: Rect2:
	get:
		return Rect2(1166.0 + Schermo.extra(), 780, 254, 62)
static var PASSA_3D_SECONDO: Rect2:
	get:
		return Rect2(1166.0 + Schermo.extra(), 850, 254, 34)


func _init(t: Tavolo) -> void:
	tavolo = t


## Tavolo 3D, come nel mockup: sopra «Passa» un pannello scuro con il numero del turno e chi lo gioca in ottone a
## sinistra («Turno 9 · Tu», «Turno 9 · IA») e la fase a destra, con i nomi corti del mockup. Se non ci stanno, resta chi
## gioca. Il numero è quello del giro (_giro): sale quando hanno giocato tutti. A chi gioca si dice «turno» perché è più
## chiaro (responsabile, 27/12/2026).
func _fase_3d(io: int) -> void:
	var p := tavolo.stato.partita()
	var di_turno := TestiTavolo._numero(p.get("PlayerTurn"), -1)
	var r := FASE_3D
	var chi := "Tu" if di_turno == io and not tavolo.stato.miei.is_empty() \
			else TestiTavolo._parola(tavolo.stato.giocatore(di_turno).get("Name"), "?")
	var fase := String(p.get("Phase", "")) if p.get("Phase") != null else ""
	var destra := String(FASI_3D.get(fase, FASI.get(fase, fase)))
	var sinistra := "Turno %d · %s" % [tavolo._giro(), chi]
	var largo_destra := Stile.CARATTERE.get_string_size(destra, HORIZONTAL_ALIGNMENT_LEFT, -1, Stile.TESTO_S).x
	var spazio := r.size.x - 24.0 - largo_destra - 10.0
	if Stile.TITOLO.get_string_size(sinistra, HORIZONTAL_ALIGNMENT_LEFT, -1, Stile.TESTO_M).x > spazio:
		sinistra = chi
	tavolo._pezzo("fase", [sinistra, destra], _rifai_fase_3d.bind(r, sinistra, destra, spazio))


func _rifai_fase_3d(r: Rect2, sinistra: String, destra: String, spazio: float) -> void:
	var pannello := Piano3D.pannello_scuro(r, Stile.TAVOLO_FILO, 0.85, 6, false)
	pannello.name = "fase_3d"
	tavolo._livello.add_child(pannello)
	tavolo._fisso(pannello)
	var t := tavolo._testo(sinistra, Stile.TESTO_M, Stile.OTTONE_CHIARO)
	t.add_theme_font_override("font", Stile.TITOLO)
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.position = Vector2(12, 0)
	t.size = Vector2(spazio, r.size.y)
	pannello.add_child(t)
	var f := tavolo._testo(destra, Stile.TESTO_S, Stile.TAVOLO_TESTO)
	f.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	f.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	f.position = Vector2(12, 0)
	f.size = Vector2(r.size.x - 24.0, r.size.y)
	pannello.add_child(f)


func _annuncia_fine() -> void:
	var velo := ColorRect.new()
	velo.color = Color(Stile.OMBRA, 0.6)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tavolo._livello.add_child(velo)
	var vincitore: Variant = tavolo.stato.fine.get("vincitore")
	var testo := "Partita finita" if vincitore == null else "Vince %s" % String(vincitore)
	# Il fondo si allarga con il riquadro
	var riquadro := Panel.new()
	riquadro.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var fondo_f := tavolo.finestre._fondo_finestra(Rect2())
	fondo_f.set_anchors_preset(Control.PRESET_FULL_RECT)
	riquadro.add_child(fondo_f)
	riquadro.position = Vector2(Schermo.lato() + 420.0, 380)
	riquadro.size = Vector2(600, 100)
	riquadro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tavolo._livello.add_child(riquadro)
	var t := tavolo._scrivi(testo, Vector2(0, 400), 48, tavolo.finestre._c_accento())
	t.add_theme_font_override("font", Stile.TITOLO_NERO)  # Alegreya, come i nomi e «Passa»
	t.size = Vector2(Tavolo.LARGHEZZA, 60)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not tavolo._prova and not tavolo.stato.miei.is_empty():
		# Fase 7: il ponte aspetta un'altra partita; ricaricando la scena il client torna al menu da capo
		var torna := Button.new()
		torna.text = "Torna al menu"
		torna.focus_mode = Control.FOCUS_NONE
		torna.add_theme_font_size_override("font_size", 18)
		torna.position = Vector2(Schermo.lato() + 620.0, 496)
		torna.size = Vector2(200, 48)
		tavolo.finestre._stile_finestra_3d(torna, true)
		torna.pressed.connect(func() -> void: tavolo.get_tree().reload_current_scene())
		tavolo._livello.add_child(torna)


## Testo della richiesta e i due pulsanti, in basso a destra vicino alla mano (mockup approvato).
## Prova del 09/12/2026: il testo sta in un riquadro con un titolo (la carta o chi deve agire), senza i numeri
## interni delle carte e senza il riepilogo tecnico della priorità.
func _pannello_azioni() -> void:
	var lampeggia := Time.get_ticks_msec() < tavolo._lampeggio_fino
	var etichette := _etichette()
	var titolo := ""
	var testo := ""
	var effetto := ""  # la riga che dice che cosa fa la carta: si accorcia se il testo è troppo lungo
	var mucchi := not tavolo.combattimento._linguette_disegnate.is_empty()  # il numero sopra i mucchi si può cliccare
	# Con la fila «Attaccanti» nella colonna di destra (prova a 4 del 13/12/2026) l'attaccante si clicca anche lì
	var anche_sopra := " (anche qui sopra)" if tavolo.combattimento._mostra_fila_attaccanti() else ""
	if not tavolo.combattimento._bloccanti_preparati.is_empty() and tavolo.combattimento._attacco_contro_di_me_aperto():
		titolo = "Pronte a bloccare"
		testo = "%s %s quando premi «%s». Nel passo dei blocchi potrai ancora cambiare idea; un clic su una creatura segnata la toglie." % \
				[tavolo._nomi_carte(tavolo.combattimento._bloccanti_preparati), "bloccherà" if tavolo.combattimento._bloccanti_preparati.size() == 1 else "bloccheranno",
				etichette["ok"]]
	elif not tavolo.combattimento._bloccanti_scelti.is_empty():
		titolo = "Blocco"
		testo = "Ora clicca l'attaccante%s da bloccare con %s. Puoi aggiungere altre tue creature; un clic su una scelta la toglie." % \
				[anche_sopra, tavolo._nomi_carte(tavolo.combattimento._bloccanti_scelti)]
	elif not tavolo.combattimento._attaccanti_scelti.is_empty():
		titolo = "Attacco"
		testo = "Ora clicca l'avversario (o il suo planeswalker) da attaccare con %s. Puoi aggiungere altre creature; un clic su una scelta la toglie." % \
				tavolo._nomi_carte(tavolo.combattimento._attaccanti_scelti)
	elif not tavolo.combattimento._richiamate.is_empty() and tavolo.combattimento._attacco_in_due_clic():
		titolo = "Attacco"
		testo = ("Hai richiamato %s. Clicca un avversario per mandarla lì, o lasciala ferma." if tavolo.combattimento._richiamate.size() == 1 \
				else "Hai richiamato %s. Clicca un avversario per mandarle lì, o lasciale ferme.") % tavolo._nomi_carte(tavolo.combattimento._richiamate)
	elif tavolo.combattimento._attacco_in_due_clic() and tavolo.stato.richiesta.is_empty():
		titolo = "Attacco"
		testo = ("Clic sul numero: tutto il mucchio. Clic sulla carta: una. Poi l'avversario. %s" if mucchi \
				else "Clicca le creature con cui attaccare, poi l'avversario. Un altro clic le toglie. %s") % \
				TestiTavolo.frase_conferma(etichette["ok"])
	elif tavolo.combattimento._in_dichiarazione_blocchi() and tavolo.combattimento._attaccanti().size() > 1 and tavolo.stato.richiesta.is_empty():
		titolo = "Blocco"
		testo = "Clicca le tue creature, poi l'attaccante da bloccare%s. Un altro clic le toglie. %s" % \
				[anche_sopra, TestiTavolo.frase_conferma(etichette["ok"])]
	elif tavolo.combattimento._in_dichiarazione_attacchi() and tavolo.stato.richiesta.is_empty():
		# 1 contro 1 (un solo avversario): mai il testo grezzo di Forge (seconda prova del 10/12/2026)
		titolo = "Attacco"
		testo = ("Clic sul numero: tutto il mucchio. Clic sulla carta: una. Un altro clic le toglie. %s" if mucchi \
				else "Clicca le creature con cui attaccare. Un altro clic le toglie. %s") % \
				TestiTavolo.frase_conferma(etichette["ok"])
	elif tavolo.combattimento._in_dichiarazione_blocchi() and tavolo.stato.richiesta.is_empty() \
			and (TestiTavolo._parola(tavolo.stato.prompt.get("testo")).contains("da bloccare") or TestiTavolo._parola(tavolo.stato.prompt.get("testo")).contains("dichiarare i difensori")):
		titolo = "Blocco"
		testo = "Clicca le tue creature che bloccano. Un altro clic le toglie. %s" % \
				TestiTavolo.frase_conferma(etichette["ok"])
	elif not tavolo.stato.richiesta.is_empty():
		titolo = "Tocca a te"
		testo = "Rispondi nella finestra al centro."
	elif tavolo.stato.tocca_a_me():
		var d := TestiTavolo.descrizione_forge(TestiTavolo._parola(tavolo.stato.prompt.get("testo")), tavolo.stato.pila().size())
		titolo = d["titolo"]
		testo = d["corpo"]
		if testo.contains("\n"):
			effetto = testo.get_slice("\n", 0)
		if titolo == "":
			var carta := TestiTavolo._numero(tavolo.stato.prompt.get("carta"), -1)
			titolo = TestiTavolo._parola(tavolo.stato.stato_carta(carta).get("Name")) if carta >= 0 else ""
		if titolo == "":
			titolo = "Tocca a te"
		# Prova sulla 0.7.0-alpha.18: con l'attacco di un'IA appena dichiarato, «Tocca a te» generico faceva credere
		# che non si potesse bloccare. In Forge i bloccanti si scelgono nel passo dopo: lo si dice chiaro.
		var attacco := TestiTavolo.attacco_contro_di_me(TestiTavolo._parola(tavolo.stato.partita().get("Phase")),
				TestiTavolo._numero(tavolo.stato.partita().get("PlayerTurn"), -1) != tavolo.stato.io(), tavolo.stato.pila().size(), tavolo.combattimento._attaccanti().size(),
				tavolo._chi_agisce(), etichette["ok"])
		if not attacco.is_empty():
			titolo = attacco["titolo"]
			testo = attacco["corpo"]
		var scarto := TestiTavolo.scarto_fine_turno(TestiTavolo._parola(tavolo.stato.prompt.get("testo")),
				tavolo.stato.selezione.get("scelte", []).size())
		if not scarto.is_empty():
			titolo = scarto["titolo"]
			testo = scarto["corpo"]
		elif tavolo.stato.scelta_sul_tavolo() and not tavolo.mano.solo_dalla_mano():
			testo = TestiTavolo.con_dove_scegliere(testo, tavolo.pila._scelte_nella_pila(), tavolo.pila._scelte_fuori_dalla_pila())
		if TestiTavolo.senza_pagamento_automatico(tavolo.stato.pulsanti):
			testo += ("\n" if testo != "" else "") + TestiTavolo.avviso_senza_mana(etichette["ok"], etichette["annulla"])
		var condizione := tavolo.storia._condizione_pagamento()
		if condizione != "":
			titolo = "Adesso non farà nulla"
			testo = TestiTavolo.avviso_condizione(condizione, etichette["annulla"])
			effetto = "«%s»" % condizione
			lampeggia = true
	elif not tavolo.stato.e_finita():
		titolo = "Attendi"
		testo = "Tocca all'avversario…" if not tavolo._a_piu else "Sta giocando %s…" % tavolo._chi_agisce()
	if titolo == "" and testo == "":
		return
	var combattimento := titolo in ["Attacco", "Blocco", "Pronte a bloccare"] or tavolo.combattimento._attacco_contro_di_me_aperto()
	_richiesta_3d(titolo, testo, lampeggia, combattimento, effetto)
	if not tavolo.stato.tocca_a_me():
		return
	var ok: Dictionary = tavolo.stato.pulsanti.get("ok", {})
	var annulla: Dictionary = tavolo.stato.pulsanti.get("annulla", {})
	var evidenziato := String(tavolo.stato.pulsanti.get("evidenziato", "ok"))
	if tavolo.storia._condizione_pagamento() != "":
		evidenziato = "annulla"  # giallo su «Lascia stare»: pagando non succederebbe nulla
	_pulsanti_3d(etichette, ok, annulla, evidenziato)


## Tavolo 3D, come il riquadro del combattimento del mockup: un pannello scuro sopra il pannello della fase, alto
## quanto il suo testo, con il titolo in Alegreya e il testo centrati. Bordo d'ottone; arancione con la luce
## durante il combattimento; rosa chiaro quando lampeggia (un avviso).
## Mai più alto di RICHIESTA_3D_MASSIMA: se il testo non ci sta si accorcia «effetto», quello che fa la carta.
func _richiesta_3d(titolo: String, testo: String, lampeggia: bool, combattimento: bool, effetto := "") -> void:
	var largo := RICHIESTA_3D.size.x
	# Nel combattimento, come il riquadro del mockup: chi attacca chi, con quante creature, e quanti danni
	if combattimento:
		var riassunto := tavolo.combattimento._riassunto_combattimento_3d()
		if not riassunto.is_empty():
			if Stile.TITOLO.get_string_size(riassunto[0], HORIZONTAL_ALIGNMENT_LEFT, -1, Stile.TAVOLO_NOME).x <= largo - 32.0:
				titolo = riassunto[0]
			testo = riassunto[1] + ("\n" + testo if testo != "" else "")
	tavolo._pezzo("richiesta", [titolo, testo, lampeggia, combattimento, effetto],
			_rifai_richiesta_3d.bind(titolo, testo, lampeggia, combattimento, largo, effetto))


func _rifai_richiesta_3d(titolo: String, testo: String, lampeggia: bool, combattimento: bool, largo: float,
		effetto: String) -> void:
	var alto_testo := 0.0
	var alto_titolo := Stile.TITOLO.get_height(Stile.TAVOLO_NOME)
	var intero := testo
	testo = TestiTavolo.accorcia(testo, effetto, largo - 32.0, RICHIESTA_3D_MASSIMA - 23.0 - alto_titolo)
	if testo != "":
		alto_testo = TestiTavolo.alto_richiesta(testo, largo - 32.0)
	var alto := 10.0 + alto_titolo + (3.0 + alto_testo if testo != "" else 0.0) + 10.0
	var r := Rect2(RICHIESTA_3D.position.x, RICHIESTA_3D.end.y - alto, largo, alto)
	var bordo := Stile.OTTONE_SCURO
	var colore_titolo := Stile.OTTONE_CHIARO
	if lampeggia:
		bordo = Stile.TAVOLO_DANNO
		colore_titolo = Stile.TAVOLO_DANNO
	elif combattimento:
		bordo = Stile.COMBATTIMENTO
		colore_titolo = Stile.COMBATTIMENTO_TITOLO
	var fondo := Piano3D.pannello_scuro(r, bordo)
	fondo.name = "richiesta_3d"
	if testo != intero:
		# Il testo intero resta a portata di mouse
		fondo.tooltip_text = TestiTavolo.a_capo(intero)
		fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	if combattimento and not lampeggia:
		var st := fondo.get_theme_stylebox("panel") as StyleBoxFlat
		st.shadow_color = Color(Stile.COMBATTIMENTO, 0.35)
		st.shadow_size = 22
		st.shadow_offset = Vector2.ZERO
	tavolo._livello.add_child(fondo)
	tavolo._fisso(fondo)
	var t := tavolo._testo(titolo, Stile.TAVOLO_NOME, colore_titolo)
	t.add_theme_font_override("font", Stile.TITOLO)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.position = Vector2(16, 10)
	t.size = Vector2(largo - 32.0, alto_titolo)
	fondo.add_child(t)
	if testo != "":
		var righe := tavolo._testo(testo, Stile.TESTO_S, Stile.TAVOLO_TESTO_RIGA)
		# Le righe come le conta alto_richiesta: con lo spazio in più di Godot l'ultima usciva dal riquadro
		righe.add_theme_constant_override("line_spacing", 0)
		righe.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		righe.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		righe.position = Vector2(16, 10.0 + alto_titolo + 3.0)
		righe.size = Vector2(largo - 32.0, alto_testo)
		fondo.add_child(righe)


## I due pulsanti del tavolo 3D (mockup): il principale grande, arancione e tondo, dice l'azione vera («Attacca»,
## «Vai ai blocchi», «Fine turno»…); con la pila dice «Risolvi» e sotto, in piccolo, la carta in cima. Il secondo, scuro con la
## scritta d'ottone. Il giallo di Forge («evidenziato») resta: il pulsante evidenziato è quello arancione.
func _pulsanti_3d(etichette: Dictionary, ok: Dictionary, annulla: Dictionary, evidenziato: String) -> void:
	tavolo._pezzo("pulsanti", [etichette.hash(), ok.hash(), annulla.hash(), evidenziato, TestiTavolo._parola(tavolo.stato.stato_carta(tavolo.pila._cima_pila()).get("Name"))],
			_rifai_pulsanti_3d.bind(etichette, ok, annulla, evidenziato))


func _rifai_pulsanti_3d(etichette: Dictionary, ok: Dictionary, annulla: Dictionary, evidenziato: String) -> void:
	# Il posto non cambia mai: il grande in basso a destra è sempre quello che manda
	# avanti (OK di Forge), il piccolo sotto è sempre «Annulla». Arancione è solo il pulsante che Forge evidenzia:
	# quando l'evidenziato è «Annulla» il grande resta scuro e il piccolo prende il bordo arancione.
	for chiave in ["ok", "annulla"]:
		var dati: Dictionary = ok if chiave == "ok" else annulla
		if TestiTavolo._parola(dati.get("testo")) == "" or String(etichette[chiave]) == "":
			continue
		var grande: bool = chiave == "ok"
		var testo: String = etichette[chiave]
		var sotto := ""
		if grande and testo == "Risolvi":
			sotto = TestiTavolo._parola(tavolo.stato.stato_carta(tavolo.pila._cima_pila()).get("Name"))
		var r := PASSA_3D if grande else PASSA_3D_SECONDO
		var acceso: bool = chiave == evidenziato
		if grande:
			# Mockup: un filo scuro di 3 punti attorno al pulsante e, quando è quello da premere, la luce arancione
			var alone := Piano3D.pannello_scuro(r.grow(3.0), Color.TRANSPARENT, 1.0, int(r.size.y / 2.0) + 3, false)
			var st_alone := alone.get_theme_stylebox("panel") as StyleBoxFlat
			st_alone.bg_color = Stile.TAVOLO_INCHIOSTRO
			if acceso and bool(dati.get("attivo", false)):
				st_alone.shadow_color = Color(Stile.PASSA_LUCE, 0.55)
				st_alone.shadow_size = 24
			tavolo._livello.add_child(alone)
		var b := _pulsante(testo, r.position, r.size, Stile.TAVOLO_PASSA if grande else Stile.TESTO_S,
				bool(dati.get("attivo", false)), false, tavolo._premi.bind(chiave))
		_stile_pulsante_3d(b, grande, acceso)
		if grande and sotto != "":
			b.text = ""
			var titolo := tavolo._testo(testo, Stile.TAVOLO_PASSA, Stile.PASSA_TESTO if acceso else Stile.TAVOLO_TESTO_FORTE)
			titolo.add_theme_font_override("font", Stile.TITOLO_NERO)
			titolo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			titolo.position = Vector2(0, 3)
			titolo.size = Vector2(r.size.x, 32)
			b.add_child(titolo)
			var riga := tavolo._testo(sotto, Stile.TESTO_S, Stile.PASSA_SOTTO if acceso else Stile.TAVOLO_TESTO_TENUE)
			riga.add_theme_font_override("font", Stile.SANS_MEDIO)
			riga.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			riga.clip_text = true
			riga.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			riga.position = Vector2(14, 36)
			riga.size = Vector2(r.size.x - 28, 18)
			b.add_child(riga)


## «grande»: il pulsante principale in basso a destra; «acceso»: quello che Forge evidenzia (arancione).
func _stile_pulsante_3d(b: Button, grande: bool, acceso := true) -> void:
	# Misure e colori del mockup: il grande arancione tondo con il bordo chiaro, il secondo scuro con il filo
	# d'ottone spento e la scritta d'ottone chiaro
	var st := StyleBoxFlat.new()
	var testo := Stile.OTTONE_CHIARO
	var sopra_colore := Color.TRANSPARENT
	if grande and acceso:
		st.bg_color = Stile.PASSA
		st.border_color = Stile.PASSA_BORDO
		st.set_border_width_all(2)
		testo = Stile.PASSA_TESTO
		sopra_colore = Stile.PASSA_SOPRA
	elif grande:
		st.bg_color = Color(Stile.TAVOLO_INCHIOSTRO, 0.9)
		st.border_color = Stile.OTTONE
		st.set_border_width_all(2)
		testo = Stile.TAVOLO_TESTO_FORTE
	else:
		st.bg_color = Color(Stile.TAVOLO_INCHIOSTRO, 0.85)
		st.border_color = Stile.PASSA_BORDO if acceso else Stile.OTTONE_SPENTO
		st.set_border_width_all(2 if acceso else 1)
		if acceso:
			st.shadow_color = Color(Stile.PASSA_LUCE, 0.45)
			st.shadow_size = 10
			testo = Stile.PASSA_SOTTO
	st.set_corner_radius_all(int(b.size.y / 2.0))
	st.content_margin_left = 10
	st.content_margin_right = 10
	for nome in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(nome, testo)
	b.add_theme_font_override("font", Stile.TITOLO_NERO if grande else Stile.CARATTERE)
	var sopra := st.duplicate() as StyleBoxFlat
	sopra.bg_color = sopra_colore if sopra_colore.a > 0.0 else st.bg_color.lightened(0.12)
	var spento := st.duplicate() as StyleBoxFlat
	spento.bg_color = st.bg_color.darkened(0.35)
	spento.shadow_size = 0
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", sopra)
	b.add_theme_stylebox_override("pressed", sopra)
	b.add_theme_stylebox_override("disabled", spento)
	b.add_theme_color_override("font_disabled_color", Color(Stile.TAVOLO_TESTO_TENUE, 0.6))


func _pulsante(testo: String, dove: Vector2, misura: Vector2, taglia: int, attivo: bool, principale: bool, azione: Callable) -> Button:
	var b := Button.new()
	b.text = testo
	b.position = dove
	b.size = misura
	b.disabled = not attivo
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", taglia)
	tavolo.finestre._stile_finestra_3d(b, principale)
	b.pressed.connect(azione)
	tavolo._livello.add_child(b)
	return b


## Mana nella riserva, accanto al ritratto: un clic lo usa per pagare.
func _riserva_mana(id: int) -> void:
	var riserva := tavolo.stato.riserva_mana(id)
	for colore in riserva:
		var posto := Vector2(24.0 + riserva.keys().find(colore) * 66.0, 740.0)
		var b := _pulsante("     ×%d" % riserva[colore], posto, Vector2(60, 26), 12,
				tavolo.stato.tocca_a_me(), false, tavolo._comando.bind({"azione": "mana", "colore": colore}))
		b.tooltip_text = "Usa questo mana %s dalla riserva" % Mana.NOMI.get(colore, colore)
		# Il simbolo nostro al posto della lettera (Fase 7, Issue #26)
		var icona := Mana.icone("{%s}" % colore, 18.0)
		icona.position = Vector2(8, 4)
		b.add_child(icona)


## Hai in campo almeno una creatura che può attaccare in questo turno.
func _posso_attaccare() -> bool:
	return tavolo.stato.zona(tavolo.stato.io(), "Battlefield").any(_puo_attaccare)


## Una creatura stappata, senza Defender, che c'era già o che ha rapidità.
func _puo_attaccare(id: int) -> bool:
	var c := tavolo.stato.carta(id)
	var s := tavolo.stato.stato_carta(id)
	return CartaVista.ha_forza(s) and c.get("Tapped") != true and not TestiTavolo.ha_parola_chiave(s, "DEFENDER") \
			and (c.get("Sickness") != true or Cronistoria.ha_rapidita(s))


## Una tua creatura arrivata in questo turno che può già attaccare, prima dell'attacco: sulla carta c'è scritto
## (mockup approvato il 23/12/2026). Delle altre si sa, qui no: Hellkite Charger è rimasto fermo per un turno. Non
## mentre dichiari gli attaccanti: lì sono gialle tutte quelle che possono, e la scritta su una sola confonderebbe.
func _puo_attaccare_subito(id: int) -> bool:
	var p := tavolo.stato.partita()
	return p.get("Phase") in ["MAIN1", "COMBAT_BEGIN"] \
			and tavolo.stato.io() >= 0 and TestiTavolo._numero(p.get("PlayerTurn"), -1) == tavolo.stato.io() \
			and TestiTavolo._numero(tavolo.stato.carta(id).get("Controller"), -1) == tavolo.stato.io() \
			and tavolo.stato.carta(id).get("Sickness") == true and _puo_attaccare(id)


## In combattimento ci sono attaccanti, tuoi o di un avversario.
func _qualcuno_attacca() -> bool:
	for g in tavolo.stato.giocatori():
		for id in tavolo.stato.zona(g, "Battlefield"):
			if tavolo.stato.carta(int(id)).get("Attacking") == true:
				return true
	return false


## Le scritte dei due pulsanti in questo momento (etichette_pulsanti con lo stato della partita).
func _etichette() -> Dictionary:
	var priorita := TestiTavolo._parola(tavolo.stato.prompt.get("testo")).begins_with("Priorità:")
	var fase := TestiTavolo._parola(tavolo.stato.partita().get("Phase"))
	var c := {
		"pagamento": tavolo.stato.prompt.get("pagamento", {}),
		"annullare": TestiTavolo._parola(tavolo.stato.prompt.get("annullare")),
		"testo": TestiTavolo._parola(tavolo.stato.prompt.get("testo")),
		"priorita": priorita,
		"prossimo": TestiTavolo.prossimo_passo(fase, TestiTavolo._numero(tavolo.stato.partita().get("PlayerTurn"), -1) == tavolo.stato.io(),
				_posso_attaccare(), _qualcuno_attacca()),
		"pila": tavolo.stato.pila().size(),
		"attacco_contro": tavolo.combattimento._attacco_contro_di_me_aperto(),
		"attacco": tavolo.combattimento._in_dichiarazione_attacchi(),
		"miei_attaccanti": tavolo.combattimento._miei_attaccanti().size(),
		"blocchi": tavolo.combattimento._in_dichiarazione_blocchi() and not priorita,
		"miei_bloccanti": tavolo.combattimento._miei_bloccanti().size(),
	}
	return TestiTavolo.etichette_pulsanti(TestiTavolo._parola(tavolo.stato.pulsanti.get("ok", {}).get("testo")),
			TestiTavolo._parola(tavolo.stato.pulsanti.get("annulla", {}).get("testo")), c)
