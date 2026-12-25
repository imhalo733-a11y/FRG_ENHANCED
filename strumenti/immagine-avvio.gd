## Rifà client/avvio/avvio.png, l'immagine che Godot mostra appena si apre la finestra, prima che parta il gioco: è la
## schermata di caricamento (schermata_avvio.gd) con la rosa ancora spenta. Va rifatta quando quella schermata cambia,
## altrimenti all'avvio si vede uno scatto fra le due.
## Uso, con uno schermo (o xvfb-run) di almeno 2560x1440, dopo «godot --import»:
##   godot --path client --resolution 2560x1440 -s "$PWD/strumenti/immagine-avvio.gd"
extends SceneTree

const MISURA := Vector2i(2560, 1440)


func _initialize() -> void:
	root.size = MISURA
	var schermata := SchermataAvvio.new()
	schermata.set_process(false)
	root.add_child(schermata)
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	var foto := root.get_texture().get_image()
	foto.convert(Image.FORMAT_RGB8)
	var esito := foto.save_png("res://avvio/avvio.png") if foto.get_size() == MISURA else ERR_INVALID_DATA
	print("avvio.png: %s, %s" % [foto.get_size(), error_string(esito)])
	quit(esito)
