## Quanto pesa una carta sul tavolo (chiesto dal responsabile il 24/12/2026: «se gioco un 1/1 è un conto, se gioco un 12/12
## deve avere un peso diverso»). Una scala sola, da 0 a 1, per l'entrata, l'attacco e i suoni:
##   - fino a 5 non pesa niente: resta tutto com'era (soglia scelta dal responsabile il 24/12/2026);
##   - a 6 si comincia a sentire, poi cresce, e a 12 è al massimo.
## All'entrata conta il più alto fra forza e costituzione (uno 0/12 è grosso); quando colpisce conta il danno che fa (un 10/1
## picchia forte, uno 0/12 no).
class_name Peso
extends RefCounted

const PESANTE := 6
const MASSIMA := 12
const PRIMO := 0.32  # quanto pesa un 6: poco, ma si deve sentire
## Il comandante si sente sempre, anche quando è un 1/1
const COMANDANTE := 0.75


static func da_numero(n: int) -> float:
	if n < PESANTE:
		return 0.0
	return lerpf(PRIMO, 1.0, minf(1.0, float(n - PESANTE) / (MASSIMA - PESANTE)))


## Il peso di una creatura che entra. Le altre carte (terre, artefatti, incantesimi) si posano come sempre.
static func di_carta(stato: Dictionary) -> float:
	if stato.is_empty() or not TestiTavolo._parola(stato.get("Type")).contains("Creature"):
		return 0.0
	return da_numero(maxi(TestiTavolo._numero(stato.get("Power")), TestiTavolo._numero(stato.get("Toughness"))))
