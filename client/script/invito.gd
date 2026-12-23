## L'invito al tavolo di un amico (Fase 9, Issue #138): lo scrive il ponte di chi ospita
## (bridge/src/main/java/frg/bridge/Invito.java, dove c'è il formato), qui si rilegge. I due vanno cambiati insieme.
## Dentro ci sono gli indirizzi del PC che ospita e la chiave per entrare: non va mai scritto nella console né nei registri.
class_name Invito
extends RefCounted

const FORMATO := 1
const INDIRIZZI_MAX := 4
const BYTE_CHIAVE := 10
const BYTE_CONTROLLO := 2
const SEGNI := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

var indirizzi: PackedStringArray = []
var porta := 0
var chiave := PackedByteArray()


## L'invito scritto in «testo», con o senza trattini, spazi e a capo; null se è sbagliato o incompleto.
static func leggi(testo: String) -> Invito:
	var b := PackedByteArray()
	var resto := 0
	var bit := 0
	for c in testo.to_upper():
		if c == "-" or c.strip_edges() == "":
			continue
		var v := SEGNI.find(c)
		if v < 0:
			return null
		resto = resto << 5 | v
		bit += 5
		if bit >= 8:
			bit -= 8
			b.append(resto >> bit & 0xff)
		resto &= (1 << bit) - 1
	if b.is_empty() or b[0] >> 4 != FORMATO:
		return null
	var quanti := b[0] & 0x0f
	var corpo := 3 + quanti * 4 + BYTE_CHIAVE
	if quanti < 1 or quanti > INDIRIZZI_MAX or b.size() != corpo + BYTE_CONTROLLO:
		return null
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(b.slice(0, corpo))
	if h.finish().slice(0, BYTE_CONTROLLO) != b.slice(corpo):
		return null
	var i := Invito.new()
	i.porta = b[1] << 8 | b[2]
	for k in quanti:
		var p := 3 + k * 4
		i.indirizzi.append("%d.%d.%d.%d" % [b[p], b[p + 1], b[p + 2], b[p + 3]])
	i.chiave = b.slice(corpo - BYTE_CHIAVE, corpo)
	return i
