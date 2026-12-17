extends Node
## Pruebas automáticas. Correr con: godot --headless res://pruebas/prueba.tscn
## Con "-- fotos=/carpeta" además guarda capturas (necesita ventana).

var m: Mundo
var fallos := 0
var fotos := ""


func ok(cond: bool, nombre: String) -> void:
	print(("  bien   " if cond else "  FALLA  ") + nombre)
	if not cond:
		fallos += 1


func esperar(seg: float) -> void:
	await get_tree().create_timer(seg, true, true).timeout


func nuevo(continuar := false) -> void:
	if m:
		m.queue_free()
		await get_tree().process_frame
	Juego.cargar_partida = continuar
	m = load("res://escenas/mundo.tscn").instantiate()
	m.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(m)
	await get_tree().physics_frame


func sin_zombies() -> void:
	for z in m.zombies:
		z.apagar()


func dar(n := 20) -> void:
	for k in m.inventario:
		m.inventario[k] = n
	m.inventario_cambiado.emit()


func tocar(pos: Vector2, dedo := 0, abajo := true) -> void:
	var e := InputEventScreenTouch.new()
	e.position = pos
	e.index = dedo
	e.pressed = abajo
	get_viewport().push_input(e, true)


func arrastrar(pos: Vector2, dedo := 0) -> void:
	var e := InputEventScreenDrag.new()
	e.position = pos
	e.index = dedo
	get_viewport().push_input(e, true)


func foto(nombre: String) -> void:
	if fotos == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(fotos.path_join(nombre + ".png"))


func pantalla(c: Vector2i) -> Vector2:
	return m.get_canvas_transform() * Mundo.centro(c)


func cerco(c: Vector2i, hueco := Vector2i(99, 99)) -> void:
	for y in range(-2, 3):
		for x in range(-2, 3):
			var d := Vector2i(x, y)
			if maxi(absi(x), absi(y)) == 2 and d != hueco:
				m.poner_estructura(m.piezas["muro"], c + d)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("fotos="):
			fotos = a.trim_prefix("fotos=")
	Juego.borrar_partida()
	seed(5)
	await nuevo()
	var base := Mundo.a_celda(m.jugador.position)

	print("Mapa")
	var a: AStarGrid2D = m.rutas["caminante"]
	var malas := 0
	for o in m.mapa.accesos:
		if a.get_id_path(o.celda, base).is_empty():
			malas += 1
	ok(malas == 0, "desde todo acceso se llega a la base (%d sin camino)" % malas)
	var sin_acceso := 0
	for c: Vector2i in m.recursos:
		var accesible := false
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if a.region.has_point(c + d) and not a.is_point_solid(c + d) and not a.get_id_path(base, c + d).is_empty():
				accesible = true
		if not accesible:
			sin_acceso += 1
	ok(sin_acceso == 0, "todos los recursos son alcanzables (%d no)" % sin_acceso)
	await esperar(0.3)
	await foto("01_dia")

	print("Toques con dos dedos")
	sin_zombies()
	var p0 := m.jugador.position
	tocar(Vector2(50, 130), 0)
	arrastrar(Vector2(90, 130), 0)
	tocar(m.hud._atacar.global_position + Vector2(20, 20), 1)
	await esperar(0.5)
	ok(m.jugador.position.x > p0.x + 15, "camina a la derecha")
	ok(m.jugador.quiere_atacar and m.jugador._pausa_golpe > 0.0, "golpea mientras camina")
	tocar(Vector2(90, 130), 0, false)
	tocar(m.hud._atacar.global_position, 1, false)
	await esperar(0.2)
	ok(m.jugador.velocity == Vector2.ZERO and not m.jugador.quiere_atacar, "al soltar se detiene")

	print("Construir con el dedo")
	dar()
	m.jugador.position = Mundo.centro(base)
	await esperar(0.1)
	tocar(m.hud._construir.global_position + Vector2(16, 16), 2)
	tocar(m.hud._construir.global_position + Vector2(16, 16), 2, false)
	ok(m.hud.construyendo, "se abre la barra")
	await get_tree().process_frame
	await get_tree().physics_frame
	tocar(pantalla(base + Vector2i(-2, -2)), 3)
	for x in range(-1, 3):
		arrastrar(pantalla(base + Vector2i(x, -2)), 3)
	tocar(pantalla(base + Vector2i(2, -2)), 3, false)
	ok(m.estructuras.size() == 5, "arrastrar pone 5 muros (%d)" % m.estructuras.size())
	ok(m.inventario.madera == 10, "cobra 10 de madera (quedan %d)" % m.inventario.madera)
	ok(m.motivo_no_construir(m.piezas["trampa"], base + Vector2i(1, 1)) != "", "la trampa pide banco")
	ok(m.motivo_no_construir(m.piezas["muro"], base) != "", "no deja encerrarse dentro de un muro")
	await esperar(0.3)
	await foto("02_construir")
	m.hud.elegir_pieza(5)
	tocar(pantalla(base + Vector2i(2, -2)), 3)
	tocar(pantalla(base + Vector2i(2, -2)), 3, false)
	ok(m.estructuras.size() == 4 and m.inventario.madera == 11, "quitar devuelve la mitad")
	m.hud.alternar_construccion()

	print("Puerta")
	m.poner_estructura(m.piezas["puerta"], base + Vector2i(0, 2))
	var z := m.soltar_zombie(m.tipos_zombie["caminante"], Mundo.centro(base + Vector2i(0, 3)), false)
	z.set_physics_process(false)
	ok(z.test_move(z.transform, Vector2(0, -14)), "detiene al zombie")
	z.apagar()
	m.jugador.position = Mundo.centro(base + Vector2i(0, 1))
	m.jugador.mover = Vector2.DOWN
	m.hud.set_process(false)
	await esperar(0.7)
	m.hud.set_process(true)
	ok(Mundo.a_celda(m.jugador.position).y >= base.y + 3, "deja pasar al jugador")

	print("Zombies y muros")
	await nuevo()
	sin_zombies()
	m.ciclo.set_process(false)
	m.ciclo.fase = Ciclo.Fase.NOCHE
	m.set_process(false)
	m.oscuridad.color = Color.WHITE
	m.jugador.hambre_por_segundo = 0.0
	cerco(base)
	z = m.soltar_zombie(m.tipos_zombie["caminante"], Mundo.centro(base + Vector2i(6, 0)), true)
	await esperar(6.0)
	var danado := false
	for e: Estructura in m.estructuras.values():
		danado = danado or e.danada()
	ok(danado, "encerrado: el Caminante ataca el muro")
	ok(m.jugador.vida == 100.0, "el muro protege al jugador")
	z.apagar()
	for e: Estructura in m.estructuras.values():
		e.reparar(); e.reparar(); e.reparar()
	m.quitar_estructura(m.estructuras[base + Vector2i(-2, 0)])
	z = m.soltar_zombie(m.tipos_zombie["corredor"], Mundo.centro(base + Vector2i(6, 0)), true)
	await esperar(7.0)
	danado = false
	for e: Estructura in m.estructuras.values():
		danado = danado or e.danada()
	ok(not danado and m.jugador.vida < 100.0, "el Corredor rodea y entra por el hueco")
	z.apagar()

	print("Trampa, golpe y reparación")
	m.jugador.vida = 100.0
	var t := m.poner_estructura(m.piezas["trampa"], base + Vector2i(-2, 0))
	z = m.soltar_zombie(m.tipos_zombie["caminante"], t.position, true)
	z.set_physics_process(false)
	await esperar(0.2)
	ok(z.vida == 18 and t.danada(), "la trampa hiere y se gasta (vida %d)" % z.vida)
	z.set_physics_process(true)
	z.position = m.jugador.position + Vector2(18, 0)
	m.jugador.golpear()
	ok(z.vida == 8, "el bate quita 10")
	m.jugador.golpear()
	ok(not z.vivo(), "muere al segundo golpe")
	var muro: Estructura = m.estructuras[base + Vector2i(1, -2)]
	muro.recibir_dano(40)
	dar(5)
	m.jugador.position = muro.position + Vector2(0, 14)
	await esperar(0.05)
	m.interactuar()
	ok(muro.vida == 44 and m.inventario.madera == 4, "reparar cuesta 1 y da 40%% (vida %d)" % muro.vida)

	print("Recolectar y hambre")
	var arbol: PuntoRecurso
	for r: PuntoRecurso in m.recursos.values():
		if r.datos.id == "arbol" and _solo(r): arbol = r; break
	m.jugador.position = arbol.position + Vector2(0, 14)
	for i in 8:
		m.interactuar()
	ok(m.inventario.madera == 9 and arbol.queda == 0, "un árbol da 5 y se agota")
	arbol.revisar_dia(arbol.vuelve_el_dia)
	ok(arbol.queda == 5, "reaparece días después")
	m.jugador.hambre = 50.0
	m.jugador.comer()
	ok(is_equal_approx(m.jugador.hambre, 75.0), "comer llena 25")
	m.inventario.madera = 20
	m.interactuar()
	ok(m.inventario.madera == 20, "respeta el tope de la mochila")

	print("Guardado")
	m.ciclo.numero = 4
	m.mejoras["bate_clavos"] = true
	m.jugador.vida = 63.0
	var n_est := m.estructuras.size()
	arbol.queda = 2
	var ca := arbol.celda
	m.guardar()
	await nuevo(true)
	ok(m.ciclo.numero == 4 and m.estructuras.size() == n_est and is_equal_approx(m.jugador.vida, 63.0), "recupera día, base y vida")
	ok(m.mejoras.has("bate_clavos") and m.recursos[ca].queda == 2, "recupera mejoras y recursos")

	print("Noche completa con 50 zombies")
	await nuevo()
	sin_zombies()
	cerco(base, Vector2i(0, 2))
	m.poner_estructura(m.piezas["fogata"], base + Vector2i(1, -1))
	m.poner_estructura(m.piezas["banco"], base + Vector2i(-1, -1))
	m.poner_estructura(m.piezas["trampa"], base + Vector2i(0, 2))
	m.ciclo.numero = 12
	m.ciclo.zombies_por_noche = 4
	ok(m.ciclo.tamano_horda() == 50, "horda de la noche 12 = 50")
	m.ciclo.fase = Ciclo.Fase.ATARDECER
	m.ciclo.oleadas = [0.0] as Array[float]
	m.jugador.vida = 100000.0
	m.jugador.vida_maxima = 100000.0
	m.ciclo.avanzar()
	await esperar(12.0)
	await foto("03_noche")
	await esperar(10.0)
	var n := m.zombies_vivos()
	var peor := 0.0
	var suma := 0.0
	for i in 120:
		await get_tree().physics_frame
		var x := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		peor = maxf(peor, x)
		suma += x
	print("         %d vivos, física %.2f ms promedio, %.2f ms peor (límite 16.6)" % [n, suma / 120.0, peor])
	ok(suma / 120.0 < 5.0, "deja margen para un celular")
	await foto("04_noche_horda")
	m.ciclo.avanzar()
	await get_tree().process_frame
	ok(m.zombies_vivos() == 0 and get_tree().paused, "al amanecer mueren y sale el recuento")
	await esperar(0.2)
	await foto("05_recuento")
	m.hud.cerrar_ventana()
	m.ciclo.avanzar()
	ok(m.ciclo.numero == 13 and Juego.hay_partida(), "empieza el día 13 y se guarda")
	m.hud.abrir_banco()
	await esperar(0.2)
	await foto("06_banco")
	m.hud.cerrar_ventana()
	m.hud.abrir_pausa()
	await esperar(0.2)
	await foto("07_pausa")
	m.hud.cerrar_ventana()

	print("Muerte")
	m.jugador.recibir_dano(1000000, Vector2.ZERO)
	await esperar(2.0)
	ok(not Juego.hay_partida() and Juego.record == 12, "borra la partida y guarda récord 12 (%d)" % Juego.record)
	await foto("08_final")
	get_tree().paused = false
	m.queue_free()
	if fotos != "":
		var menu: Node = load("res://escenas/menu.tscn").instantiate()
		add_child(menu)
		await esperar(0.5)
		await foto("09_menu")
	Juego.record = 0
	Juego.guardar_ajustes()
	print("\nFallos: %d" % fallos)
	get_tree().quit(fallos)


## Un árbol sin otros recursos pegados, para que la mano no elija otra cosa.
func _solo(r: PuntoRecurso) -> bool:
	for y in range(-1, 4):
		for x in range(-2, 3):
			var c := r.celda + Vector2i(x, y)
			if c != r.celda and (m.recursos.has(c) or m._es_pared(c)):
				return false
	return true
