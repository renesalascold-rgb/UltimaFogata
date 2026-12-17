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
	if "solo=mascotas" in OS.get_cmdline_user_args():
		await _mascotas(m)
		get_tree().quit()
		return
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
	# Cada arma en acción, de noche.
	m.ciclo.fase = Ciclo.Fase.NOCHE
	m.accesos.assign([2])
	m.jugador.aguas.assign(["jamaica", "horchata", "cafe"])
	var j := m.jugador
	j.position = Mundo.centro(m.mapa.inicio)
	for par in [["escopeta", 1, 0.03], ["rifle", 1, 0.03], ["bengalas", 1, 0.5], ["brasas", 5, 0.15], ["escarcha", 5, 0.2], ["trueno", 4, 0.05], ["carmesi", 5, 0.12], ["cometa", 1, 0.22], ["aurora", 1, 0.04], ["singularidad", 1, 1.3]]:
		for z in m.zombies: z.apagar()
		j.armas.clear()
		j.activa = 0
		j.recibir_arma("machete", 12)
		j.recibir_arma(par[0], m.armas[par[0]].usos / 2)
		j.vida = 130.0
		for i in 9:
			var z := m.soltar_zombie(m.tipos_zombie["corredor" if i % 3 == 0 else "caminante"], j.position + Vector2(18 + i * 9, -18 + (i * 17) % 40), true)
			z.vida = 300
		await get_tree().create_timer(0.25).timeout
		for i in par[1]:
			j._pausa_golpe = 0.0
			j.golpear()
		await get_tree().create_timer(par[2]).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ruta.path_join("a_%s.png" % par[0]))
	# Escondites y carrito, de día.
	m.ciclo.fase = Ciclo.Fase.DIA
	m.ciclo.tiempo = 30.0
	for z in m.zombies: z.apagar()
	for h in m.hallazgos.lista.values(): m.hallazgos.borrar(h.id)
	var c := m.mapa.inicio
	for x in [["caja", -5, "revolver"], ["maleta", -3, "escopeta"], ["monticulo", 3, "trueno"], ["baul", 5, "cometa"]]:
		m.hallazgos.poner(x[0], c + Vector2i(x[1], 1), { "c": "arma", "id": x[2], "usos": 20 }, 1)
		var h := m.hallazgos.poner(x[0], c + Vector2i(x[1], -2), { "c": "arma", "id": x[2], "usos": 20 }, 1)
		h.abierto = true
		h.actualizar()
	m.hallazgos.poner("carrito", c + Vector2i(0, -1), { "c": "agua", "id": "tamarindo" }, 1)
	m.hallazgos.poner("crater", c + Vector2i(0, 3), { "c": "arma", "id": "aurora", "usos": 20 }, 1, true)
	await get_tree().create_timer(3.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ruta.path_join("a_escondites.png"))
	for i in 7: m.zonas_vistas[i] = true
	m.hud.abrir_mapa()
	await get_tree().create_timer(0.3, true).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ruta.path_join("z_mapa.png"))
	get_tree().quit()


## Cada poder en tres momentos y cada despedida en cuatro.
func _mascotas(m: Mundo) -> void:
	var j := m.jugador
	j.position = Mundo.centro(m.mapa.inicio)
	m.hud._pista.hide()
	for x in [["gato", [0.3, 0.9, 1.5]], ["perro", [0.15, 0.5, 1.0]], ["gallina", [0.3, 0.75, 1.6]], ["ajolote", [0.2, 0.45, 0.9]], ["burro", [0.3, 0.9, 1.5]], ["paloma", [0.5, 1.1, 1.9]], ["tortuga", [0.15, 0.4, 1.0]]]:
		m.ciclo.fase = Ciclo.Fase.NOCHE if x[0] in ["gato", "gallina", "ajolote"] else Ciclo.Fase.DIA
		m.ciclo.tiempo = 5.0 if x[0] in ["gato", "gallina", "ajolote"] else 30.0
		m.accesos.assign([2])
		m._pendientes.assign([5])
		for z in m.zombies: z.apagar()
		j.adoptar(x[0])
		j.vida = 5000.0
		m.hud._aviso.modulate.a = 0.0
		if m.hud._aviso_tween: m.hud._aviso_tween.kill()
		for i in 45:
			m.soltar_zombie(m.tipos_zombie["corredor" if i % 3 == 0 else "caminante"], j.position + Vector2.from_angle(i * 2.4) * Vector2(1.5, 0.9) * (32.0 + i * 1.6), true)
		await get_tree().create_timer(0.3).timeout
		j.vida = 5000.0
		m.hud.usar_mascota()
		var t := 0.0
		for k in 3:
			await get_tree().create_timer(x[1][k] - t).timeout
			t = x[1][k]
			j.vida = 100.0
			await get_tree().process_frame
			await _toma("m_%s_%d" % [x[0], k])
			j.vida = 5000.0
		await get_tree().create_timer(m.mascotas_datos[x[0]].dura - t + 0.3).timeout
		for z in m.zombies: z.apagar()
		j.vida = 100.0
		j.mascota = {}
		j.avisar_equipo()
		m.ciclo.fase = Ciclo.Fase.DIA
		m.ciclo.tiempo = 30.0
		await get_tree().create_timer(1.0).timeout
		m.mascotas.ver_adios(x[0], j.position + Vector2(16, 4))
		t = 0.0
		for k in 4:
			var h: float = [0.5, 1.15, 1.9, 2.8][k]
			await get_tree().create_timer(h - t).timeout
			t = h
			await _toma("n_%s_%d" % [x[0], k])
		await get_tree().create_timer(2.0).timeout
	m.mascotas.soltar(j.position + Vector2(32, 0), "gato")
	await get_tree().create_timer(1.6).timeout
	await _toma("m_caja")


func _toma(nombre: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ruta.path_join(nombre + ".png"))
