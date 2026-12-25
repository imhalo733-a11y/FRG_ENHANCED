## Prova della luce della schermata di caricamento (client/script/avanzamento.gd): con le righe che scrive il ponte
## (bridge/.../Avvio.java) il punto sale sempre, va al posto giusto a ogni tappa e non è mai pieno prima del gioco.
## Uso, dopo «godot --import»: godot --headless --path client -s "$PWD/strumenti/pacchetto/prova_avvio.gd"
extends SceneTree

var _errori := 0


func _initialize() -> void:
	# Avvio normale, lento il doppio del previsto, veloce, e fermo a metà per due minuti
	_avvio("normale", 10.0, 10000, 0)
	_avvio("lento", 10.0, 20000, 0)
	_avvio("veloce", 60.0, 5000, 0)
	_avvio("mai misurato", 0.0, 30000, 0)
	_avvio("fermo a metà", 10.0, 10000, 120000)
	_file_a_pezzi()
	var a := Avanzamento.new(0, 10.0)
	a.solo_tempo = true
	_controlla(a.punto(5000) > 0.4 and a.punto(600000) <= Avanzamento.FINE[Avanzamento.Tappa.REGOLE], "senza registro va a tempo e si ferma prima")
	print("avvio: %s" % ("OK" if _errori == 0 else "%d ERRORI" % _errori))
	quit(1 if _errori else 0)


func _avvio(nome: String, previsto: float, totale: int, pausa: int) -> void:
	var a := Avanzamento.new(0, previsto)
	var fine := Avanzamento.FINE
	var righe := [[fine[0], "[avvio] carte 0 (1 ms)"], [lerpf(fine[0], fine[1], 0.5), "[avvio] carte 400 (2 ms)"],
		[fine[1], "[avvio] carte 800 (3 ms)"], [lerpf(fine[2], fine[3], 0.5), "[avvio] carte 850 (4 ms)"],
		[fine[3], "[avvio] carte 900 (5 ms)"], [fine[4], "[avvio] regole (6 ms)"]]
	var prima := 0.0
	var ora := 0
	var spostamento := 0
	while ora <= totale + spostamento:
		while not righe.is_empty() and ora - spostamento >= int(righe[0][0] * totale):
			var riga: Array = righe.pop_front()
			a.segnale("[ponte] una riga qualunque", ora)
			a.segnale(riga[1], ora)
			_controlla(absf(a.punto(ora) - float(riga[0])) < 0.02, "%s: dopo «%s» il punto è %.3f" % [nome, riga[1], a.punto(ora)])
			if riga[0] == fine[1]:
				spostamento = pausa
		var punto := a.punto(ora)
		_controlla(punto >= prima - 0.0001 and punto < 1.0, "%s: a %d ms il punto passa da %.3f a %.3f" % [nome, ora, prima, punto])
		prima = punto
		ora += 50
	_controlla(a.tappa == Avanzamento.Tappa.MAZZI, "%s: tappe finite" % nome)


## Il ponte scrive mentre il client legge: una riga può arrivare a metà.
func _file_a_pezzi() -> void:
	var dove := "user://prova-avvio.log"
	var a := Avanzamento.new(0, 10.0)
	for pezzo in ["[ponte] Avvio del ponte\r\n[avvio] car", "te 800 (12 ms)\r\n[avvio] reg", "ole (13 ms)\r\n"]:
		var f := FileAccess.open(dove, FileAccess.READ_WRITE if FileAccess.file_exists(dove) else FileAccess.WRITE)
		f.seek_end()
		f.store_string(pezzo)
		f.close()
		a.leggi(dove, 5000)
	DirAccess.remove_absolute(dove)
	_controlla(a.tappa == Avanzamento.Tappa.MAZZI, "righe arrivate a metà: tappa %d" % a.tappa)


func _controlla(vero: bool, che_cosa: String) -> void:
	if not vero:
		_errori += 1
		print("avvio: FALLITA, " + che_cosa)
