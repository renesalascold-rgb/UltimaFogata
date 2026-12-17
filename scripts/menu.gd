extends Control
## Pantalla de inicio.

var _t := 0.0


func _ready() -> void:
	get_viewport().size_changed.connect(_crear)
	_crear()


func _crear() -> void:
	for n in get_children():
		n.queue_free()
	var v := get_viewport().get_visible_rect().size
	var titulo := Interfaz.etiqueta("Última Fogata", 32, Interfaz.AMARILLO)
	titulo.position = Vector2(0, 18)
	titulo.size = Vector2(v.x, 40)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(titulo)
	var texto := "Aguanta todas las noches que puedas"
	if Juego.record > 0:
		texto = "Récord: %d %s" % [Juego.record, "noche" if Juego.record == 1 else "noches"]
	var sub := Interfaz.etiqueta(texto)
	sub.position = Vector2(0, 58)
	sub.size = Vector2(v.x, 10)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(sub)
	var botones := []
	var guardada := Juego.leer_partida()
	if not guardada.is_empty():
		botones.append(["Continuar (día %d)" % int(guardada.numero), Juego.jugar.bind(true)])
	botones.append(["Partida nueva", Juego.jugar.bind(false)])
	botones.append(["Jugar en grupo (LAN)", func() -> void: get_tree().change_scene_to_file("res://escenas/sala.tscn")])
	var y := v.y - 4 - botones.size() * 27
	for b in botones:
		var bt := BotonTactil.crear(Vector2(110, 24), false)
		bt.texto = b[0]
		bt.position = Vector2(floorf(v.x / 2.0 - 55), y)
		bt.soltado.connect(b[1])
		add_child(bt)
		y += 27


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var v := get_viewport_rect().size
	var piso := v.y - 46
	draw_rect(Rect2(0, 0, v.x, v.y), Color("1d1a2b"))
	draw_rect(Rect2(0, piso, v.x, 46), Color("26352a"))
	var f := Vector2(floorf(v.x * 0.3), piso)
	for i in 4:
		draw_circle(f + Vector2(0, 2), 62.0 - i * 14.0 + sin(_t * 5.0) * 1.5, Color(0.95, 0.5, 0.2, 0.07), true, -1.0, false)
	var fog: Texture2D = preload("res://arte/fogata.png")
	var jug: Texture2D = preload("res://arte/jugador.png")
	var zom: Texture2D = preload("res://arte/caminante.png")
	draw_texture_rect_region(fog, Rect2(f.x - 16, f.y - 18, 32, 32), Rect2(int(_t * 7.0) % 3 * 16, 0, 16, 16))
	draw_texture_rect_region(jug, Rect2(f.x - 50, f.y - 20, 32, 32), Rect2(0, 32, 16, 16))
	# Siluetas que se acercan en la oscuridad.
	for i in 5:
		var x := fposmod(v.x + i * 37.0 - _t * (5.0 + i), v.x * 0.5) + v.x * 0.5
		var r := Rect2(floorf(x), piso - 26 + i % 3 * 4, -32, 32)
		draw_texture_rect_region(zom, r, Rect2(int(_t * 4.0 + i) % 4 * 16, 32, 16, 16), Color(0.28, 0.3, 0.42))


func _notification(que: int) -> void:
	if que == NOTIFICATION_WM_GO_BACK_REQUEST:
		get_tree().quit()
