## Il canale cifrato con chi ospita (Fase 9): il lato dell'amico. Come funziona è scritto nell'altra metà,
## bridge/src/main/java/frg/bridge/Cifra.java: le due vanno cambiate insieme.
class_name CifraOnline
extends RefCounted

const SALE := 16
const IV := 16
const FIRMA := 32
const TESTO := 0
const COMPRESSO := 1
## Quanto può diventare grande un messaggio compresso: un tavolo a quattro sta molto sotto.
const MASSIMO := 16 * 1024 * 1024

var _crypto := Crypto.new()
var _cifra_in: PackedByteArray
var _firma_in: PackedByteArray
var _cifra_out: PackedByteArray
var _firma_out: PackedByteArray
var _ricevuti := 0
var _inviati := 0


func _init(chiave: PackedByteArray, sale_amico: PackedByteArray, sale_tavolo: PackedByteArray) -> void:
	var sali := sale_amico + sale_tavolo
	_cifra_out = _hmac(chiave, "frg1 amico cifra".to_utf8_buffer() + sali)
	_firma_out = _hmac(chiave, "frg1 amico firma".to_utf8_buffer() + sali)
	_cifra_in = _hmac(chiave, "frg1 tavolo cifra".to_utf8_buffer() + sali)
	_firma_in = _hmac(chiave, "frg1 tavolo firma".to_utf8_buffer() + sali)


func chiudi(testo: String) -> PackedByteArray:
	var chiaro := PackedByteArray([TESTO]) + testo.to_utf8_buffer()
	# PKCS#7: da 1 a 16 byte in fondo, ognuno dice quanti sono
	var manca := 16 - chiaro.size() % 16
	for _i in manca:
		chiaro.append(manca)
	var iv := _crypto.generate_random_bytes(IV)
	var cifrato := _aes(AESContext.MODE_CBC_ENCRYPT, _cifra_out, iv, chiaro)
	var m := iv + cifrato
	m.append_array(_hmac(_firma_out, _contatore(_inviati) + iv + cifrato))
	_inviati += 1
	return m


## Il testo di un messaggio arrivato; vuoto se la firma non torna (chiave sbagliata, o messaggio toccato per strada).
func apri(m: PackedByteArray) -> String:
	if m.size() < IV + 16 + FIRMA or (m.size() - IV - FIRMA) % 16 != 0:
		return ""
	var firmato := m.slice(0, m.size() - FIRMA)
	if not _crypto.constant_time_compare(_hmac(_firma_in, _contatore(_ricevuti) + firmato), m.slice(m.size() - FIRMA)):
		return ""
	_ricevuti += 1
	var chiaro := _aes(AESContext.MODE_CBC_DECRYPT, _cifra_in, m.slice(0, IV), firmato.slice(IV))
	var fine := chiaro.size() - chiaro[chiaro.size() - 1]
	if fine < 1:
		return ""
	var corpo := chiaro.slice(1, fine)
	if chiaro[0] == COMPRESSO:
		corpo = corpo.decompress_dynamic(MASSIMO, FileAccess.COMPRESSION_GZIP)
	return corpo.get_string_from_utf8()


static func _aes(modo: int, chiave: PackedByteArray, iv: PackedByteArray, dati: PackedByteArray) -> PackedByteArray:
	var a := AESContext.new()
	a.start(modo, chiave, iv)
	var r := a.update(dati)
	a.finish()
	return r


func _hmac(chiave: PackedByteArray, dati: PackedByteArray) -> PackedByteArray:
	return _crypto.hmac_digest(HashingContext.HASH_SHA256, chiave, dati)


## Il numero del messaggio in 8 byte, dal più grande, come lo scrive Java.
static func _contatore(n: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(8)
	b.encode_u64(0, n)
	b.reverse()
	return b
