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
const PANNELLO_ICONA := Color("#1d3026")  ## tondo delle icone del menu
const FONDO_SENZA_COLORI := Color("#2a3a32")  ## «ultima partita» del menu con un mazzo senza colori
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
const TESTO_INFO := Color("#e3e6ee")
const TESTO_CHIARO := Color("#c9cfdd")
const TESTO_GRIGIO := Color("#a9b2c6")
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
const PULSANTE_SOPRA := Color("#23332a")
const PULSANTE_DISATTIVO := Color("#3a3f4c")
const RIGA_SOPRA := Color("#1a2a21")
const RIQUADRO_SOPRA := Color("#14231b")
const VOCE_SOPRA := Color("#2a3d31")
const RIGA_SCELTA := Color("#22392c")
const RIGA_SCELTA_SOPRA := Color("#1c2f24")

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


# --- Caratteri (client/caratteri, licenza OFL: vedi FONTI.md) ---
# Source Sans 3 per tutta l'interfaccia; Kalam solo dove al tavolo si scriverebbe a mano
# (segnapunti e nastro dei turni). CARATTERE diventa il carattere di tutta la finestra con applica().
# Si caricano all'avvio del gioco e non nelle impostazioni del progetto: alla prima importazione (CI, primo
# avvio di GIOCA.bat) i file non sono ancora importati e Godot darebbe errore.
static var CARATTERE: Font = load("res://caratteri/SourceSans3-Regular.ttf")
static var CARATTERE_FORTE: Font = load("res://caratteri/SourceSans3-Semibold.ttf")  ## pulsanti, nomi, «grassetto»
static var CARATTERE_PENNA: Font = load("res://caratteri/Kalam-Bold.ttf")  ## numeri del segnapunti
static var CARATTERE_PENNA_LEGGERO: Font = load("res://caratteri/Kalam-Regular.ttf")  ## nastro dei turni

# --- Taglie dei caratteri: sei, non di più (docs/STILE_GRAFICO.md, sezione 5.1) ---
const TESTO_XS := 11  ## didascalie, illustratore
const TESTO_S := 13  ## testo normale
const TESTO_M := 15  ## pulsanti, testo importante
const TESTO_L := 18  ## titoletti dei pannelli
const TESTO_XL := 24  ## titoli delle schermate
const NUMERO := 40  ## vita e numeri da leggere da lontano

# --- Raggi degli angoli (sezione 5.3) ---
const RAGGIO_CARTA := 5
const RAGGIO := 8  ## pulsanti, campi, riquadri piccoli
const RAGGIO_TAPPETINO := 22  ## tappetini dei giocatori e finestre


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
	return t
