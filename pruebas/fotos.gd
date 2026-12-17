extends Node
## Retrata el mapa completo y varias zonas. godot res://pruebas/fotos.tscn -- fotos=/carpeta

var ruta := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("fotos="): ruta = a.trim_prefix("fotos=")
	var m: Mundo = load("res://escenas/mundo.tscn").instantiate()
	add_child(m)
	m.ciclo.set_process(false)
	m.jugador.hambre_por_segundo = 0.0
	await get_tree().create_timer(0.5).timeout
	var sv := SubViewport.new()
	sv.size = m.tamano * 16
	sv.world_2d = get_viewport().world_2d
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(sv)
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	sv.get_texture().get_image().save_png(ruta.path_join("mapa.png"))
	sv.queue_free()
	var noche := ["iglesia", "super"]
	for p in [["parque", 54, 43], ["plaza", 36, 44], ["barrio", 20, 15], ["casa", 20, 10], ["cabana", 7, 29], ["granja", 20, 63], ["iglesia", 52, 66], ["muelle", 65, 64], ["gas", 75, 29], ["desguace", 88, 13], ["clinica", 76, 13], ["super", 89, 50], ["puente", 62, 35]]:
		m.jugador.position = Mundo.centro(Vector2i(p[1], p[2]))
		m.jugador.vida = 100.0
		m.ciclo.fase = Ciclo.Fase.NOCHE if p[0] in noche else Ciclo.Fase.DIA
		m._pendientes.assign([5])
		m.ciclo.tiempo = 0.0 if p[0] in noche else 30.0
		m.ciclo.oleadas = [0.9] as Array[float]
		if p[0] in noche and m.accesos.is_empty(): m.accesos.assign([0, 3])
		await get_tree().create_timer(0.7).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ruta.path_join("z_%s.png" % p[0]))
	for i in 7: m.zonas_vistas[i] = true
	m.hud.abrir_mapa()
	await get_tree().create_timer(0.3, true).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ruta.path_join("z_mapa.png"))
	get_tree().quit()
