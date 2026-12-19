## Stile grafico del client: l'unico posto dove si scrivono i colori dell'interfaccia (Issue #54, passo 1).
## I colori del mana (pallini, simboli, cornici delle carte) stanno invece in mana.gd.
##
## Oggi contiene esattamente i valori che prima erano sparsi in nove file: spostarli qui non cambia nulla
## sullo schermo. Quando si sceglierà la direzione di stile si cambieranno i valori qui, non nei file
## delle schermate. La CI (strumenti/controlla-colori.sh) rifiuta un colore scritto a mano fuori da
## questo file e da mana.gd.
##
## I nomi dicono a cosa serve il colore, non che colore è: così una nuova direzione può cambiare i
## valori senza che i nomi diventino falsi.
class_name Stile
extends RefCounted

# --- Fondi ---
const SFONDO := Color("#16251c")  ## menu, «Nuova partita», «I miei mazzi», editor
const SFONDO_TAVOLO := Color("#16261d")
const SFONDO_CENTRO := Color("#24402f")  ## fascia centrale del tavolo
const PANNELLO := Color("#0f1a14")  ## riquadri e finestre
const PANNELLO_CHIARO := Color("#1d2a22")
const PANNELLO_ICONA := Color("#36404a")  ## tondo delle icone del menu
const FONDO_SENZA_COLORI := Color("#36404a")  ## «ultima partita» del menu con un mazzo senza colori
const FINESTRA_FONDO := Color(0.05, 0.08, 0.07, 0.96)
const AVVISO_FONDO := Color(0.04, 0.07, 0.06, 0.88)
const RIQUADRO_FONDO := Color(0.06, 0.1, 0.08)  ## con trasparenza: riquadri dei giocatori, velo sulle carte
const RIQUADRO_ELIMINATO := Color(0.02, 0.03, 0.03, 0.75)  ## giocatore fuori dalla partita

# --- Bordi ---
const BORDO := Color("#2c3d35")
const BORDO_SPENTO := Color("#5f6b8a")
const BORDO_RIQUADRO := Color("#3a4a44")
const BORDO_ELIMINATO := Color("#33384a")

# --- Oro (accento: turno, scelta principale, pulsante primario) ---
const ORO := Color("#f2b84b")
const ORO_SCURO := Color("#d6b25e")

# --- Testi ---
const TESTO := Color("#eef0f6")
const TESTO_INFO := Color("#efe8d8")
const TESTO_CHIARO := Color("#c9cfdd")
const TESTO_GRIGIO := Color("#cfc7b5")
const TESTO_SPENTO := Color("#8a93ad")
const TESTO_DISATTIVO := Color("#5b5b63")
const TESTO_SU_ORO := Color("#3a2f12")  ## testo secondario sopra un fondo oro
const INCHIOSTRO := Color("#1b1b1f")  ## testo scuro su fondi chiari (oro, carte, pillole)
const INCHIOSTRO_TENUE := Color("#3d3d46")  ## nome dell'illustratore sulla carta

# --- Stati: verde (va bene, scelto), ambra (attenzione), rosso (errore, attacco), azzurro (selezione) ---
const VERDE_TESTO := Color("#9fe0b0")
const VERDE_FONDO := Color("#1d3a2a")
const VERDE_BORDO := Color("#3f7a55")
const VERDE_SCELTA := Color("#7ee08a")
const AMBRA_TESTO := Color("#ffd08a")
const AMBRA_TESTO_CHIARO := Color("#ffe6b8")
const AMBRA_FONDO := Color("#3d2e12")
const AMBRA_BORDO := Color("#c99a3e")
const ROSSO := Color("#e0533d")
const ROSSO_TESTO := Color("#ffb3a3")
const ROSSO_AVVISO := Color("#ff9d8a")
const ROSSO_BORDO := Color("#7a4a40")
const AZZURRO := Color("#7fd3ff")  ## frecce, bersagli, anello di chi attacchi
const AZZURRO_TENUE := Color("#7fb0d9")  ## «Scegli il mazzo» in «Nuova partita»

# --- Ritratti dei giocatori ---
const RITRATTO_TUO := Color("#7a3b3b")
const RITRATTO_AVVERSARIO := Color("#3b4a7a")

# --- Pulsanti e righe: fondo quando il mouse ci passa sopra ---
# Fase 8: i valori sono già quelli del tappetino di «Tavolo di casa» (menu, «Nuova partita», «I miei mazzi»)
const PULSANTE_SOPRA := Color("#36404a")
const PULSANTE_DISATTIVO := Color("#3a3f4c")
const RIGA_SOPRA := Color("#36404a")
const RIQUADRO_SOPRA := Color("#323b44")
const VOCE_SOPRA := Color("#36404a")
const RIGA_SCELTA := Color("#36404a")
const RIGA_SCELTA_SOPRA := Color("#323b44")

# --- Finestre di scelta sul tavolo ---
const SCELTA_FONDO := Color("#1d3127")
const SCELTA_FONDO_ACCESA := Color("#2d4a39")
const SCELTA_BORDO := Color("#3c5a49")

# --- Pila ---
const PILA_MAGIA := Color("#20352a")
const PILA_ABILITA := Color("#2b3331")

# --- Carte (le cornici colorate dipendono dal mana: sono in mana.gd) ---
const CARTA_BORDO := Color("#2a2a33")
const CARTA_DORSO := Color("#2f3a5c")
const CARTA_BORDO_DORSO := Color("#9aa6c7")
const CARTA_DIETRO := Color(0.8, 0.8, 0.8)  ## carta sotto un'altra, un po' più scura
const CARTA_IN_VOLO_SPENTA := Color(0.35, 0.35, 0.35, 0.0)  ## fine dell'animazione di una carta che sparisce

# --- Neutri, da usare con una trasparenza: Color(Stile.NERO, 0.55) per i veli ---
const NERO := Color(0, 0, 0)
const BIANCO := Color(1, 1, 1)


# --- «Tavolo di casa» (docs/STILE_GRAFICO.md, sezione 3): i materiali e i loro significati ---
# Le schermate passano a questi colori una alla volta (Fase 8); quelli sopra spariscono quando
# nessuna schermata li usa più.
const LEGNO := Color("#4a3424")  ## il tavolo di noce sotto tutto
const LEGNO_CHIARO := Color("#5c4330")  ## tavole un po' più chiare (con trasparenza)
const LEGNO_SCURO := Color("#38261a")  ## tavole un po' più scure (con trasparenza)
const LEGNO_VENA := Color("#2c1d12")  ## venature (con trasparenza)
const LEGNO_FUGA := Color("#24170e")  ## fessura fra due tavole
const TAPPETINO := Color("#2b333a")  ## neoprene di ogni giocatore, finestre, pannelli
const TAPPETINO_SOPRA := Color("#36404a")  ## pulsante sul tappetino con il mouse sopra
const CUCITURA := Color("#b9a57c")  ## bordo cucito dei tappetini
const FOGLIO := Color("#f1ead8")  ## segnapunti, cartoncino della richiesta, nastro
const FOGLIO_RIGA := Color("#b8c7d9")  ## righe azzurre del blocchetto
const FOGLIO_MARGINE := Color("#d9534f")  ## margine rosso del blocchetto
const FOGLIO_BUCO := Color("#3a2a1d")  ## fori della spirale in cima al segnapunti
const CARTONCINO := Color("#dfe4e8")  ## righe della pila per le abilità (le magie sono su FOGLIO)
const MATITA := Color("#2f2e2c")  ## scritte sul foglio e sopra l'evidenziatore
const MATITA_TENUE := Color("#6b665c")  ## scritte secondarie sul foglio (4,8:1)
const CHIARO := Color("#efe8d8")  ## testo sul tappetino e sul legno
const SPENTO := Color("#bdb5a3")  ## dettagli e disabilitato sul tappetino
const EVIDENZIATORE := Color("#ffe14d")  ## AZIONE: ciò che puoi fare adesso, turno attivo
const ROSA := Color("#ff5fa2")  ## BERSAGLIO: cerchio a pennarello, scelta in corso
const PENNA_ROSSA := Color("#c62f2a")  ## PERICOLO sul foglio: danni, attacchi
const PENNA_ROSSA_CHIARA := Color("#ff8f80")  ## PERICOLO sul tappetino: Abbandona, errori
const OMBRA := Color("#120a05")  ## ombre dure degli oggetti sul tavolo (con trasparenza)

# --- Tavolo 3D (docs/STILE_GRAFICO.md, sezione 3bis; Issue #114): colori del mockup approvato il 19/12/2026 ---
# Il responsabile, 19/12/2026: la grafica nuova del gioco è identica a quel mockup e lo stile «Tavolo di casa» si
# abbandona. Finché il tavolo 3D è in prova (interruttore nelle Impostazioni) il vecchio resta nel tavolo classico.
const TAVOLO_SFONDO := Color("#120d09")  ## la stanza intorno al tavolo, ai bordi
const TAVOLO_SFONDO_CENTRO := Color("#3a2818")  ## la stanza intorno al tavolo, dietro il lato lontano (luce calda)
const TAVOLO_LEGNO := Color("#4a2f1c")  ## il bordo di legno del tavolo
const TAVOLO_LEGNO_FILO := Color("#2b1a0f")  ## il filo scuro attorno al legno
const FELTRO := Color("#2a251d")  ## il panno del tavolo
const FELTRO_LUCE := Color("#3a3428")  ## il panno al centro, dove arriva la luce
const OTTONE := Color("#c9a35a")  ## cornici, titoli e filo del panno
const OTTONE_CHIARO := Color("#e2c27e")  ## ottone in luce: zona di comando, titoli importanti
# Sopra il tavolo 3D: ritratti, pila, richiesta e pulsanti (mockup del 19/12/2026)
const TAVOLO_INCHIOSTRO := Color("#17110c")  ## dischi della vita, contorno dei ritratti
const TAVOLO_PANNELLO := Color("#120c08")  ## fondo dei pannelli sopra il tavolo (con trasparenza)
const TAVOLO_FILO := Color("#6e5532")  ## bordo dei cartellini dei giocatori
const TAVOLO_FOGLIETTO := Color("#241a12")  ## riquadri dentro le finestre del tavolo 3D (testo di una carta, «Te»)
const OTTONE_SCURO := Color("#b8904f")  ## bordo della pila e del filo del panno
const TAVOLO_TESTO := Color("#f1e6cf")  ## testo chiaro sopra il tavolo
const TAVOLO_TESTO_TENUE := Color("#cdbd9c")  ## testo secondario sopra il tavolo
const TAVOLO_DANNO := Color("#f0a58a")  ## danni da comandante nel cartellino
const PASSA := Color("#c4621f")  ## il pulsante principale («Passa», «Conferma l'attacco»…)
const PASSA_BORDO := Color("#f4c98a")
const PASSA_TESTO := Color("#fff7ea")
const PASSA_SOTTO := Color("#ffe9cf")  ## il sottotitolo del pulsante principale
const PASSA_LUCE := Color8(232, 140, 60)  ## la luce attorno al pulsante principale (con trasparenza)
const PASSA_SOPRA := Color("#d9782f")  ## il pulsante principale sotto il mouse
const OTTONE_SPENTO := Color("#8a6c3c")  ## bordo dei pulsanti secondari («Concludi il turno», «Menu»)
const TAVOLO_TESTO_FORTE := Color("#f6ecd6")  ## nomi, sigle e numeri sopra il tavolo
const TAVOLO_TESTO_RIGA := Color("#e8dcc0")  ## testo del riquadro di combattimento e delle richieste
const PILA_PRIMA := Color("#3a2a17")  ## l'oggetto in cima alla pila (bordo OTTONE_CHIARO)
const PILA_ALTRA := Color("#231b14")  ## gli altri oggetti della pila
const PILA_BORDO := Color("#4b3d2c")
const PILA_ORDINE := Color("#a8987a")  ## «1 · in cima»
const PILA_DETTAGLIO := Color("#d8cbb0")  ## chi l'ha lanciata e cosa fa
const COMBATTIMENTO := Color("#f2994a")  ## arancio del combattimento: bordo del riquadro, frecce d'attacco
const COMBATTIMENTO_TITOLO := Color("#f6c48f")
const COMBATTIMENTO_CHIARO := Color("#ffe2b8")  ## la punta della freccia d'attacco, dove la luce è più forte
const BLOCCO := Color("#ff5a4e")  ## rosso del blocco: freccia del bloccante e contorno delle creature che si scontrano
const BLOCCO_CHIARO := Color("#ffd0c8")  ## la punta della freccia del blocco
const BLOCCO_ETICHETTA := Color("#a3241c")  ## fondo dell'etichetta «bloccata»
const FLUSSO := Color("#fff6e6")  ## le scie di luce che corrono lungo le frecce
const SCOPPIO := Color("#ff7a3c")  ## l'esplosione dietro lo scudo, fuori
const SCOPPIO_CHIARO := Color("#ffb36b")  ## l'esplosione dietro lo scudo, dentro
const SCUDO_DENTRO := Color("#b0482c")  ## il cuore dello scudo del blocco (il bordo è OTTONE_CHIARO)
const GRIMORIO_3D := Color("#3b2a1a")  ## il grimorio sul tavolo 3D (bordo OTTONE_SCURO)
const CIMITERO_3D := Color("#2a2119")  ## il cimitero sul tavolo 3D
const MUCCHIO_OMBRA := Color("#1a120c")  ## le carte sotto, che sporgono dal grimorio e dal cimitero
const MANO_SPENTA := Color("#2b3a24")  ## bordo delle carte in mano che ora non puoi giocare
# Il colore di ogni posto al tavolo 3D: il bordo del riquadro e la luce di chi è di turno (mockup del 19/12/2026)
const GIOCATORE_TU := Color8(111, 194, 79)  ## tu, in basso: verde
const GIOCATORE_SINISTRA := Color8(91, 155, 224)  ## l'avversario a sinistra: blu
const GIOCATORE_ALTO := Color8(240, 223, 168)  ## l'avversario di fronte: crema
const GIOCATORE_DESTRA := Color8(232, 96, 58)  ## l'avversario a destra: rosso

# --- Caratteri (client/caratteri, licenza OFL: vedi FONTI.md) ---
# Source Sans 3 per tutta l'interfaccia; Kalam solo dove al tavolo si scriverebbe a mano
# (segnapunti e nastro dei turni). CARATTERE diventa il carattere di tutta la finestra con applica().
# Si caricano all'avvio del gioco e non nelle impostazioni del progetto: alla prima importazione (CI, primo
# avvio di GIOCA.bat) i file non sono ancora importati e Godot darebbe errore.
static var _SOURCE: Font = _carattere("res://caratteri/SourceSans3-Regular.ttf")
static var _SOURCE_FORTE: Font = _carattere("res://caratteri/SourceSans3-Semibold.ttf")
static var CARATTERE: Font = _SOURCE
static var CARATTERE_FORTE: Font = _SOURCE_FORTE  ## pulsanti, nomi, «grassetto»
static var CARATTERE_PENNA: Font = _carattere("res://caratteri/Kalam-Bold.ttf")  ## numeri del segnapunti
static var CARATTERE_PENNA_LEGGERO: Font = _carattere("res://caratteri/Kalam-Regular.ttf")  ## nastro dei turni

# Caratteri del mockup del tavolo 3D (Issue #114; il responsabile, 19/12/2026: la grafica nuova è identica al
# mockup): Alegreya per nomi, titoli, numeri e «Passa», Alegreya Sans per tutto il resto. Con il tavolo 3D acceso
# Alegreya Sans prende il posto di Source Sans 3 in tutta la finestra (usa_caratteri_3d).
static var TITOLO: Font = _variabile("res://caratteri/Alegreya-Variabile.ttf", 700)  ## nomi, titoli dei pannelli
static var TITOLO_NERO: Font = _variabile("res://caratteri/Alegreya-Variabile.ttf", 800)  ## vita, numeri, «Passa»
static var _SANS: Font = _carattere("res://caratteri/AlegreyaSans-Regular.ttf")
static var SANS_MEDIO: Font = _carattere("res://caratteri/AlegreyaSans-Medium.ttf")  ## sottotitolo di «Passa»
static var _SANS_FORTE: Font = _carattere("res://caratteri/AlegreyaSans-Bold.ttf")


## Il tavolo 3D usa i caratteri del mockup in tutta la finestra; il tavolo classico resta con Source Sans 3.
## Dopo, applica() li rende i caratteri del tema.
static func usa_caratteri_3d(si: bool) -> void:
	CARATTERE = _SANS if si else _SOURCE
	CARATTERE_FORTE = _SANS_FORTE if si else _SOURCE_FORTE
	scuro = si


## Con il tavolo 3D anche il tema è quello del mockup: pulsanti senza stile proprio, campi da scrivere e
## suggerimenti scuri con il filo d'ottone (blocco 5a della Issue #114).
static var scuro := false


## Un carattere variabile (Alegreya ha un solo file per tutti i pesi) al peso voluto, da 400 a 900.
static func _variabile(percorso: String, peso: int) -> Font:
	var base := _carattere(percorso)
	if not base is FontFile:
		return base
	var f := FontVariation.new()
	f.base_font = base
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): peso}
	return f


## Carica un carattere. Se l'importazione di Godot non l'ha preparato (si è interrotta a metà, come
## capita ogni tanto alla prima importazione), ripiega sul carattere di base: testo meno bello ma leggibile,
## invece di migliaia di errori e scritte che non si misurano.
static func _carattere(percorso: String) -> Font:
	var f := load(percorso) as Font
	return f if f != null else ThemeDB.fallback_font


# --- Taglie dei caratteri: sei, non di più (docs/STILE_GRAFICO.md, sezione 5.1) ---
const TESTO_XS := 11  ## didascalie, illustratore
const TESTO_S := 13  ## testo normale
const TESTO_M := 15  ## pulsanti, testo importante
const TESTO_L := 18  ## titoletti dei pannelli
const TESTO_XL := 24  ## titoli delle schermate
const NUMERO := 40  ## vita e numeri da leggere da lontano
# Taglie del tavolo 3D, dal mockup (docs/mockup/tavolo-3d.dc.html); il testo comune usa le sei qui sopra
const TAVOLO_NOME := 18  ## nome dell'avversario nel cartellino, titoli dei pannelli
const TAVOLO_NOME_MIO := 20  ## il tuo nome nel cartellino
const TAVOLO_SIGLA := 22  ## iniziali nell'anello dell'avversario, la sua vita
const TAVOLO_VITA_MIA := 27  ## la tua vita
const TAVOLO_SIGLA_MIA := 34  ## «Tu» nell'anello
const TAVOLO_PASSA := 25  ## «Passa»
const TAVOLO_MUCCHIO := 26  ## quante carte nel grimorio e nel cimitero
const TAVOLO_CARTA := 11  ## nome delle carte medie sul piano (64 punti), in proporzione per le altre
const TAVOLO_FORZA := 12  ## forza/costituzione e «×N» sulle carte del piano

# --- Raggi degli angoli (sezione 5.3) ---
const RAGGIO_CARTA := 5
const RAGGIO := 8  ## pulsanti, campi, riquadri piccoli
const RAGGIO_TAPPETINO := 22  ## tappetini dei giocatori e finestre
const RAGGIO_ZONA := 12  ## tappetini piccoli (zona di comando)
const RAGGIO_TAVOLO := 54  ## il bordo di legno del tavolo 3D
const RAGGIO_FELTRO := 36  ## il panno del tavolo 3D
const RAGGIO_RIQUADRO := 18  ## i riquadri dei giocatori sul tavolo 3D
const RAGGIO_PILA_3D := 6  ## gli oggetti della pila sul tavolo 3D
const RAGGIO_CARTELLINO := 3  ## forza/costituzione e «×N» sulle carte del tavolo 3D
const RAGGIO_FINESTRA_3D := 10  ## finestre, riquadri e pannelli sopra il tavolo 3D


# --- Movimento: tre durate a velocità normale, in secondi (sezione 8); Movimenti.durata() le adatta ---
const RAPIDO := 0.12  ## risposta a un clic
const NORMALE := 0.22  ## spostamenti
const LENTO := 0.40  ## eventi importanti (la vita che cambia sul segnapunti)


## Da chiamare una volta all'avvio (tavolo.gd, _ready): il tema unico vale per ogni controllo della finestra
## e CARATTERE anche per le scritte disegnate a mano (draw_string) e per le misure dei testi.
static func applica(finestra: Window) -> void:
	ThemeDB.fallback_font = CARATTERE
	finestra.theme = tema()


## Tema unico dell'interfaccia: ogni controllo nuovo nasce con i caratteri giusti senza impostarli a mano.
## Le schermate che non sono ancora passate allo stile «Tavolo di casa» impostano ancora colori e taglie
## pezzo per pezzo.
static func tema() -> Theme:
	var t := Theme.new()
	t.default_font = CARATTERE
	for tipo in ["Button", "OptionButton", "CheckBox", "CheckButton"]:
		t.set_font("font", tipo, CARATTERE_FORTE)
	# Pulsanti senza stile proprio (impostazioni del tavolo): un pezzo di tappetino con il bordo cucito
	var normale := StyleBoxFlat.new()
	normale.bg_color = TAPPETINO
	normale.border_color = Color(CUCITURA, 0.7)
	normale.set_border_width_all(1)
	normale.set_corner_radius_all(RAGGIO)
	normale.content_margin_left = 10
	normale.content_margin_right = 10
	var sopra := normale.duplicate()
	sopra.bg_color = TAPPETINO_SOPRA
	sopra.border_color = CUCITURA
	t.set_stylebox("normal", "Button", normale)
	t.set_stylebox("hover", "Button", sopra)
	t.set_stylebox("pressed", "Button", sopra)
	t.set_stylebox("hover_pressed", "Button", sopra)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for n in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(n, "Button", CHIARO)
	t.set_color("font_disabled_color", "Button", SPENTO)
	t.set_color("font_color", "TooltipLabel", MATITA)
	var suggerimento := StyleBoxFlat.new()
	suggerimento.bg_color = FOGLIO
	suggerimento.set_corner_radius_all(2)
	suggerimento.set_content_margin_all(8)
	t.set_stylebox("panel", "TooltipPanel", suggerimento)
	if scuro:
		_tema_scuro(t, normale, sopra, suggerimento)
	return t


## Il tema del tavolo 3D sopra quello di base: cambia solo i colori.
static func _tema_scuro(t: Theme, normale: StyleBoxFlat, sopra: StyleBoxFlat, suggerimento: StyleBoxFlat) -> void:
	normale.bg_color = Color(TAVOLO_INCHIOSTRO, 0.85)
	normale.border_color = OTTONE_SPENTO
	sopra.bg_color = normale.bg_color.lightened(0.12)
	sopra.border_color = OTTONE
	for n in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(n, "Button", OTTONE_CHIARO)
	t.set_color("font_disabled_color", "Button", TAVOLO_TESTO_TENUE)
	suggerimento.bg_color = TAVOLO_PANNELLO
	suggerimento.border_color = TAVOLO_FILO
	suggerimento.set_border_width_all(1)
	suggerimento.set_corner_radius_all(RAGGIO)
	t.set_color("font_color", "TooltipLabel", TAVOLO_TESTO)
	var campo := StyleBoxFlat.new()
	campo.bg_color = TAVOLO_FOGLIETTO
	campo.border_color = TAVOLO_FILO
	campo.set_border_width_all(1)
	campo.set_corner_radius_all(RAGGIO)
	campo.set_content_margin_all(8)
	var campo_attivo := campo.duplicate() as StyleBoxFlat
	campo_attivo.border_color = OTTONE
	t.set_stylebox("normal", "LineEdit", campo)
	t.set_stylebox("focus", "LineEdit", campo_attivo)
	t.set_color("font_color", "LineEdit", TAVOLO_TESTO)
	t.set_color("font_placeholder_color", "LineEdit", Color(TAVOLO_TESTO_TENUE, 0.7))
	t.set_color("caret_color", "LineEdit", OTTONE_CHIARO)
