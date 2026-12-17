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
	if "solo=novedades" in OS.get_cmdline_user_args():
		await _novedades(m)
		get_tree().quit()
		return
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
	for p in [["parque", 102, 75], ["plaza", 84, 76], ["barrio", 68, 47], ["casa", 68, 42], ["cabana", 55, 61], ["granja", 68, 95], ["iglesia", 100, 98], ["muelle", 113, 96], ["gas", 123, 61], ["desguace", 136, 45], ["clinica", 124, 45], ["super", 137, 82], ["puente", 110, 67], ["mina", 22, 8], ["skate", 101, 25], ["feria", 170, 31], ["militar", 170, 53], ["pista", 172, 88], ["playa", 150, 117], ["motel", 73, 121], ["maizal", 21, 121], ["escuela", 20, 54], ["fabrica", 68, 8], ["colonia", 132, 13]]:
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


## Vehículos, tipos de zombie, titanes y ataque aéreo.
func _novedades(m: Mundo) -> void:
	var j := m.jugador
	m.hud.set_process(true)
	m._pausa_poblar = 1e9
	var calle := Mundo.centro(Vector2i(74, 67))
	var limpia := func() -> void:
		for z in m.zombies: z.apagar()
		j.vida = 100.0
		j.escudo = 0.0
		if j.vehiculo: m.vehiculos.bajar(j)
		if m.hud._aviso_tween: m.hud._aviso_tween.kill()
		m.hud._aviso.modulate.a = 0.0
	m.poner_estructura(m.piezas["fogata"], m.mapa.inicio + Vector2i(1, 1))
	for tipo in ["patineta", "bicicleta", "moto", "camion"]:
		limpia.call()
		j.position = calle
		var v := m.vehiculos.poner(tipo, j.position)
		m.vehiculos.subir(j, v)
		m.hud._aviso.modulate.a = 0.0
		if tipo == "moto" or tipo == "camion":
			m.ciclo.fase = Ciclo.Fase.NOCHE if tipo == "camion" else Ciclo.Fase.DIA
			for i in 26: m.soltar_zombie(m.tipos_zombie[["caminante", "reptador", "corredor"][i % 3]], j.position + Vector2(70 + i * 9, -22 + (i * 17) % 44), true)
		for d in [["der", Vector2.RIGHT], ["aba", Vector2.DOWN], ["arr", Vector2.UP]]:
			j.mover = d[1]
			for k in 45:
				j.mover = d[1]
				m.hud._joystick.valor = d[1]
				await get_tree().physics_frame
			await _toma("v_%s_%s" % [tipo, d[0]])
		m.hud._joystick.valor = Vector2.ZERO
		m.vehiculos.borrar(v.id)
	m.ciclo.fase = Ciclo.Fase.NOCHE
	m.ciclo.tiempo = 5.0
	m.accesos.assign([2])
	m._pendientes.assign([5])
	for t in ["titan", "titan_chatarra", "titan_brasa"]:
		limpia.call()
		j.position = calle
		j.escudo = 99.0
		for y in range(-3, 4): m.poner_estructura(m.piezas["muro"], Vector2i(78, 67 + y))
		m.soltar_zombie(m.tipos_zombie[t], calle + Vector2(105, 0), true)
		var i := 0
		for x in ["gordo", "escupidor", "gritona", "antimotines", "reptador", "gordo", "corredor"]:
			m.soltar_zombie(m.tipos_zombie[x], calle + Vector2(90 + (i * 13) % 50, -50 + i * 17), true)
			i += 1
		await get_tree().create_timer(2.2).timeout
		j.escudo = 0.0
		await _toma("t_%s" % t)
		for e in m.estructuras.values():
			if e.datos.id == "muro": m.quitar_estructura(e)
	limpia.call()
	j.position = calle
	j.cazas = 1
	j.vida = 100.0
	for i in 90: m.soltar_zombie(m.tipos_zombie[["caminante", "corredor", "reptador", "gordo"][i % 4]], calle + Vector2.from_angle(i * 2.4) * Vector2(1.6, 0.9) * (40.0 + i * 1.3), true)
	m.hud.llamar_caza()
	await get_tree().create_timer(1.62).timeout
	j.vida = 100.0
	await _toma("c_0")
	await get_tree().create_timer(1.0).timeout
	j.vida = 100.0
	await _toma("c_1")
	limpia.call()
	m.ciclo.fase = Ciclo.Fase.DIA
	m.ciclo.tiempo = 30.0
	j.position = calle
	var c := m.hallazgos.poner("carrito", Vector2i(76, 67), { "c": "agua", "id": "jamaica" }, 1)
	for k in 90:
		m.hud._joystick.valor = Vector2.RIGHT
		await get_tree().physics_frame
	m.hud._joystick.valor = Vector2.ZERO
	await _toma("carrito")
	m.hallazgos.borrar(c.id)
	m.hud.abrir_pausa()
	await get_tree().process_frame
	await _toma("pausa")
	m.hud.cerrar_ventana()
	for i in m.mapa.zonas.size(): m.zonas_vistas[i] = true
	for v in m.vehiculos.lista.values(): v.visto = true
	m.hud.abrir_mapa()
	await get_tree().create_timer(0.3, true).timeout
	await _toma("mapa_juego")
