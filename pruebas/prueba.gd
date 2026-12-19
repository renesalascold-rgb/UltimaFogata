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
	Juego.records = {}
	Juego.elegir_dificultad("media")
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
	m.hud.elegir_pieza(m.hud._piezas_orden.size() - 1) # Quitar
	tocar(pantalla(base + Vector2i(2, -2)), 3)
	tocar(pantalla(base + Vector2i(2, -2)), 3, false)
	ok(m.estructuras.size() == 4 and m.inventario.madera == 11, "quitar devuelve la mitad")
	m.hud.alternar_construccion()

	print("Puerta")
	m.poner_estructura(m.piezas["puerta"], base + Vector2i(0, 2))
	var z := m.soltar_zombie(m.tipos_zombie["caminante"], Mundo.centro(base + Vector2i(0, 3)), false)
	z.set_physics_process(false)
	z._mover(Vector2(0, -7))
	z._mover(Vector2(0, -7))
	ok(Mundo.a_celda(z.position) == base + Vector2i(0, 3), "detiene al zombie")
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
	z.vida = 30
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
	sin_zombies()
	var madera_antes: int = m.inventario.madera
	m.jugador._dir = Vector2.LEFT # De lado: el golpe se voltea solo hacia el árbol
	m.jugador.golpear()
	ok(m.inventario.madera == madera_antes + 1 and arbol.queda == 4, "un golpe al árbol saca madera")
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

	await _armas()

	await _mascotas()
	await _tipos()
	await _vehiculos()
	await _carritos()
	await _dificultades()

	print("Muro de lámina")
	await nuevo()
	sin_zombies()
	dar()
	var cb := Mundo.a_celda(m.jugador.position)
	m.poner_estructura(m.piezas["banco"], cb + Vector2i(-2, -2))
	var cl := cb + Vector2i(2, 0)
	m.poner_estructura(m.piezas["muro"], cl)
	ok(m.motivo_no_construir(m.piezas["muro_lamina"], cl) == "", "la lámina se pone sobre un muro de madera")
	ok(m.motivo_no_construir(m.piezas["puerta"], cl) != "", "otras piezas no")
	m.ejecutar(m.jugador.id, "construir", ["muro_lamina", cl], m.jugador.position)
	ok(m.estructuras[cl].datos.id == "muro_lamina" and m.estructuras[cl].vida == 150 and m.inventario.chatarra == 17, "lo refuerza y cobra 3 de chatarra")
	m.poner_estructura(m.piezas["trampa"], cb + Vector2i(0, 2))
	ok(m.motivo_no_construir(m.piezas["puas_lamina"], cb + Vector2i(0, 2)) == "", "las púas se ponen sobre la trampa")

	print("Cofre y barra de construcción")
	var cap := m.capacidad()
	var cc := cb + Vector2i(-2, 2)
	m.poner_estructura(m.piezas["cofre"], cc)
	ok(m.capacidad() == cap + 15, "un cofre agranda el almacén (%d)" % m.capacidad())
	m.quitar_estructura(m.estructuras[cc])
	ok(m.capacidad() == cap, "y al perderlo se encoge")
	m.hud.alternar_construccion()
	ok(m.hud.pieza == m.piezas["muro"] and m.hud._piezas_orden.size() == 7, "abre con el muro y 7 casillas")
	m.hud.elegir_pieza(0)
	ok(m.hud.pieza == m.piezas["muro_lamina"], "tocar otra vez la casilla del muro elige la lámina")
	m.hud.elegir_pieza(0)
	ok(m.hud.pieza == m.piezas["muro"], "y otra vez regresa a madera")
	m.hud.elegir_pieza(0)
	m.hud.alternar_construccion()
	m.hud.alternar_construccion()
	ok(m.hud.pieza == m.piezas["muro_lamina"], "al reabrir recuerda la lámina")
	m.hud.alternar_construccion()

	print("Noche completa con 140 zombies")
	await nuevo()
	sin_zombies()
	cerco(base, Vector2i(0, 2))
	m.poner_estructura(m.piezas["fogata"], base + Vector2i(1, -1))
	m.poner_estructura(m.piezas["banco"], base + Vector2i(-1, -1))
	m.poner_estructura(m.piezas["trampa"], base + Vector2i(0, 2))
	m.ciclo.numero = 12
	ok(m.ciclo.tamano_horda() == 140, "horda de la noche 12 = 140")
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
	ok(not Juego.hay_partida() and Juego.record_actual() == 12, "borra la partida y guarda récord 12 (%d)" % Juego.record_actual())
	await foto("08_final")
	get_tree().paused = false
	m.queue_free()
	if fotos != "":
		var menu: Node = load("res://escenas/menu.tscn").instantiate()
		add_child(menu)
		await esperar(0.5)
		await foto("09_menu")
	Juego.records = {}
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


# --- Armas, escondites y aguas ------------------------------------------------------

func _fila_zombies(n: int, dist: float, sep: float) -> Array[Zombie]:
	for z in m.zombies: z.apagar()
	var res: Array[Zombie] = []
	for i in n:
		var z := m.soltar_zombie(m.tipos_zombie["caminante"], m.jugador.position + Vector2(dist + sep * i, 0), true)
		z.set_physics_process(false)
		z.vida = 200
		res.append(z)
	return res


func _con(id: String) -> Jugador:
	var j := m.jugador
	j.armas.clear()
	j.activa = 0
	j.recibir_arma(id, m.armas[id].usos)
	j._pausa_golpe = 0.0
	return j


func _armas() -> void:
	print("Armas")
	await nuevo()
	m.ciclo.set_process(false)
	m.jugador.hambre_por_segundo = 0.0
	for h in m.hallazgos.lista.values(): m.hallazgos.borrar(h.id)
	var encontrables := m.armas.values().filter(func(a: DatosArma) -> bool: return a.usos > 0)
	ok(encontrables.size() == 15, "hay %d armas para encontrar" % encontrables.size())
	for a: DatosArma in encontrables:
		if a.tipo == "varita":
			continue # Sale un truco al azar: se prueba aparte
		var j := _con(a.id)
		var zs := _fila_zombies(3, 20.0, 6.0)
		j.golpear()
		await esperar(0.5)
		var heridos := zs.filter(func(z: Zombie) -> bool: return z.vida < 200).size()
		if a.tipo == "vacio":
			ok(m.combate._agujeros.size() == 1 and m.efectos.get_children().any(func(n: Node) -> bool: return n is EfectoArma), "%s: abre un agujero" % a.nombre)
			await esperar(2.6)
			heridos = zs.filter(func(z: Zombie) -> bool: return z.vida < 200).size()
		ok(heridos >= 1 and int(j.armas[0].usos) == a.usos - 1, "%s: hiere a %d y se gasta" % [a.nombre, heridos])
	var j := _con("gatos")
	var zs := _fila_zombies(2, 30.0, 4.0)
	j.golpear()
	await esperar(0.6)
	ok(m.combate._nubes.size() == 1 and zs.all(func(z: Zombie) -> bool: return z.helado()), "el gato deja una nube de pedo que marea")
	var vida_gato := zs[0].vida
	await esperar(1.1)
	ok(zs[0].vida < vida_gato, "y la nube sigue lastimando")
	await esperar(2.5)
	ok(m.combate._nubes.is_empty(), "hasta que se va el olor")
	j = _con("varita")
	var trucos := {}
	seed(4)
	for i in 40:
		zs = _fila_zombies(3, 20.0, 6.0)
		j._pausa_golpe = 0.0
		j.golpear()
		trucos[m.combate.TRUCOS.find(m.combate.ultimo_truco)] = true
		await esperar(0.05)
	ok(trucos.size() == m.combate.TRUCOS.size() and int(j.armas[0].usos) == 5, "la varita hace todos sus trucos al azar (%d de %d)" % [trucos.size(), m.combate.TRUCOS.size()])
	await esperar(1.5)
	j = _con("rifle")
	zs = _fila_zombies(5, 30.0, 15.0)
	j.golpear()
	ok(zs.filter(func(z: Zombie) -> bool: return z.vida < 200).size() == 3, "el rifle atraviesa a tres")
	j = _con("escarcha")
	zs = _fila_zombies(1, 20.0, 0.0)
	j.golpear()
	ok(zs[0].helado() and zs[0]._velocidad() < 10.0, "la escarcha frena")
	j = _con("brasas")
	zs = _fila_zombies(1, 20.0, 0.0)
	j.golpear()
	zs[0].set_physics_process(true)
	var v := zs[0].vida
	m.jugador.vida = 100000.0
	await esperar(1.2)
	ok(zs[0].vida < v, "las brasas siguen quemando")
	j = _con("trueno")
	zs = _fila_zombies(4, 20.0, 40.0)
	for i in 4:
		j._pausa_golpe = 0.0
		j.golpear()
	ok(zs[3].vida < 200, "al cuarto golpe el trueno salta al más lejano")
	j = _con("carmesi")
	j.vida = 50.0
	zs = _fila_zombies(2, 18.0, 4.0)
	j.golpear()
	ok(j.vida > 50.0, "la hoja carmesí cura")
	j = _con("revolver")
	zs = _fila_zombies(0, 0.0, 0.0)
	j.golpear()
	ok(int(j.armas[0].usos) == m.armas["revolver"].usos, "sin nadie a la vista no gasta tiros")
	# Detrás de una pared no se puede apuntar.
	j.position = Mundo.centro(Vector2i(67, 42))
	var afuera := m.soltar_zombie(m.tipos_zombie["caminante"], Mundo.centro(Vector2i(67, 37)), true)
	afuera.set_physics_process(false)
	ok(m.combate.blanco(j, j.arma_actual()) == null, "las paredes tapan los tiros")
	j.position = Mundo.centro(m.mapa.inicio)
	j = _con("revolver")
	j.armas[0].usos = 1
	_fila_zombies(1, 40.0, 0.0)
	j.golpear()
	ok(j.armas.is_empty() and j.activa == 0, "al último uso se rompe y vuelve el bate")
	j.recibir_arma("machete", 10)
	j.recibir_arma("rifle", 5)
	ok(j.activa == 2, "caben dos")
	var suelta := j.recibir_arma("cometa", 20)
	ok(suelta.id == "rifle" and j.armas.size() == 2, "la tercera cambia la que traes en la mano")
	tocar(m.hud._ranuras[1].global_position + Vector2(10, 10), 4)
	tocar(m.hud._ranuras[1].global_position + Vector2(10, 10), 4, false)
	ok(j.activa == 1, "se elige tocando la ranura")

	print("Escondites")
	m.hallazgos.amanecer(1)
	var l := m.hallazgos.lista.values()
	var celdas := {}
	for h: Hallazgo in l: celdas[h.celda] = true
	ok(l.size() >= 12 and celdas.size() == l.size(), "aparecen %d, cada uno en su lugar" % l.size())
	ok(l.filter(func(h: Hallazgo) -> bool: return h.tipo == "carrito").size() == 3, "hay tres carritos")
	ok(l.any(func(h: Hallazgo) -> bool: return h.arma() and h.position.distance_to(j.position) < 170.0), "el primer día hay un arma cerca")
	var antes := celdas
	m.hallazgos.amanecer(3)
	ok(m.hallazgos.lista.values().any(func(h: Hallazgo) -> bool: return not antes.has(h.celda)), "días después cambian de lugar")
	ok(m.hallazgos.lista.values().any(func(h: Hallazgo) -> bool: return h.marca), "hay un rumor marcado en el mapa")
	var cuenta := [0, 0, 0, 0]
	for i in 400: cuenta[m.armas[m.hallazgos._arma_al_azar(4).id].rareza] += 1
	ok(cuenta[2] > cuenta[0], "en lo más peligroso salen mejores armas %s" % [cuenta])
	for h in m.hallazgos.lista.values(): m.hallazgos.borrar(h.id)
	var cofre := m.hallazgos.poner("caja", m.mapa.inicio + Vector2i(1, 0), { "c": "arma", "id": "aurora", "usos": 50 }, 3)
	m.interactuar()
	m.interactuar(false)
	ok(cofre.abierto, "se abre interactuando")
	m.interactuar(false)
	ok(cofre.arma() != null and cofre.arma().id == "aurora", "con la mano sostenida no se cambia el arma sin querer")
	m.interactuar()
	ok(j.arma_actual().id == "aurora" and cofre.arma().id == "machete", "al tocar de nuevo la intercambia")
	m.hallazgos.caer_meteorito()
	ok(m.hallazgos.lista.values().any(func(h: Hallazgo) -> bool: return h.tipo == "crater" and h.arma().rareza == 3), "el meteorito trae un arma espacial")

	print("Aguas")
	m.hallazgos.borrar(cofre.id)
	dar(20)
	j.vida = 100.0
	var carrito := m.hallazgos.poner("carrito", m.mapa.inicio + Vector2i(1, 0), { "c": "agua", "id": "jamaica" }, 3)
	m.interactuar()
	ok(j.aguas == ["jamaica"] and m.inventario.chatarra == 8 and is_equal_approx(j.tope_vida(), 160.0), "jamaica: cuesta 12 y sube la vida")
	m.interactuar()
	ok(m.inventario.chatarra == 8, "no se compra dos veces")
	m.hallazgos.borrar(carrito.id)
	j.beber("cafe")
	m.guardar()
	await nuevo(true)
	j = m.jugador
	ok(j.aguas.size() == 2 and j.armas.size() == 2 and j.arma_actual().id == "aurora", "se guardan armas y aguas")
	for z in m.zombies: z.apagar()
	j.recibir_dano(5000, Vector2.ZERO)
	await esperar(1.0)
	ok(j.muerto and not m._terminada and j.aguas.is_empty(), "al caer se pierden las aguas")
	await esperar(2.6)
	ok(not j.muerto and j.vida >= 45.0, "el café de olla lo levanta solo")


func _dificultades() -> void:
	print("Dificultad")
	var vidas := []
	var hordas := []
	for d: DatosDificultad in Juego.lista_dificultades():
		Juego.elegir_dificultad(d.id)
		await nuevo()
		sin_zombies()
		m.ciclo.numero = 5
		vidas.append(m.ciclo.vida_de(30))
		hordas.append(m.ciclo.tamano_horda())
	ok(vidas.size() == 4 and vidas[0] < vidas[1] and vidas[1] < vidas[2] and vidas[2] < vidas[3], "los zombies aguantan más en cada una %s" % [vidas])
	ok(hordas[0] < hordas[1] and hordas[1] < hordas[2] and hordas[2] < hordas[3], "la horda de la noche 5 crece %s" % [hordas])
	ok(m.primera_noche(m.tipos_zombie["corredor"]) == 1 and m.dificultad.id == "apocalipsis", "en Apocalipsis los corredores llegan desde la noche 1")
	m.ciclo.numero = 2
	m._elegir_accesos()
	ok(m.accesos.size() == 2, "y por un lado más")
	Juego.registrar_noches(3)
	ok(Juego.record_de("apocalipsis") == 3 and Juego.record_de("media") == 0, "cada dificultad tiene su récord")
	m.guardar()
	Juego.elegir_dificultad("facil")
	ok(Juego.dificultad_guardada() == "apocalipsis", "la partida recuerda su dificultad")
	# Partidas de la 0.4: no traían dificultad.
	var vieja := Juego.leer_partida()
	vieja.erase("dificultad")
	Juego.escribir_partida(vieja)
	ok(Juego.dificultad_guardada() == "media", "una partida anterior cuenta como Media")
	Juego.borrar_partida()
	# El menú: tocar una tarjeta y empezar.
	m.queue_free()
	m = null
	var menu: Node = load("res://escenas/menu.tscn").instantiate()
	add_child(menu)
	await esperar(0.2)
	menu._elegir_dificultad()
	await esperar(0.2)
	await foto("10_dificultad")
	var sel: SelectorDificultad = menu.get_children().filter(func(n: Node) -> bool: return n is SelectorDificultad)[0]
	tocar(sel._tarjetas["dificil"].global_position + Vector2(20, 40))
	tocar(sel._tarjetas["dificil"].global_position + Vector2(20, 40), 0, false)
	ok(Juego.dificultad == "dificil", "se elige tocando la tarjeta")
	menu.queue_free()
	Juego.elegir_dificultad("media")
	Juego.records = {}


# --- Mascotas -------------------------------------------------------------------------

func _mascotas() -> void:
	print("Mascotas")
	await nuevo()
	m.ciclo.set_process(false)
	m._terminada = true
	m.jugador.hambre_por_segundo = 0.0
	sin_zombies()
	for h in m.hallazgos.lista.values(): m.hallazgos.borrar(h.id)
	var j := m.jugador
	ok(m.mascotas_datos.size() == 7, "hay 7 mascotas")
	# Rareza: se simulan muchas muertes sin tocar el mapa.
	Juego.sin_mascota = 0
	m.mascotas.una_en = 1000000
	for i in 999: m.mascotas.zombie_eliminado(j.position)
	ok(m.hallazgos.lista.is_empty() and m.mascotas.faltan() == 1, "a los 999 todavía nada")
	m.mascotas.zombie_eliminado(j.position)
	ok(m.hallazgos.lista.size() == 1 and Juego.sin_mascota == 0, "al zombie 1000 sale segura y la cuenta vuelve a cero")
	var caja: Hallazgo = m.hallazgos.lista.values()[0]
	j.position = caja.position
	m.interactuar()
	ok(not j.mascota.is_empty() and int(j.mascota.usos) == 5 and m.mascotas.nodo(j) != null and m.hallazgos.lista.is_empty(), "se adopta tocando la caja")
	await esperar(0.2)
	ok(m.hud._mascota.visible, "aparece su botón")
	j.position = Mundo.centro(m.mapa.inicio)
	for d: DatosMascota in m.mascotas_datos.values():
		j.adoptar(d.id)
		j.vida = 60.0
		j.escudo = 0.0 if d.id == "ajolote" else 30.0
		sin_zombies()
		for i in 40:
			m.soltar_zombie(m.tipos_zombie["caminante"], j.position + Vector2.from_angle(i * 2.4) * (35.0 + i * 2.0), true)
		var muro := m.poner_estructura(m.piezas["muro"], m.mapa.inicio + Vector2i(3, 0))
		muro.recibir_dano(30)
		j.pausa_mascota = 0.0
		m.hud.usar_mascota()
		if d.id in ["perro", "tortuga"]:
			await esperar(0.5)
			ok(m.zombies.any(func(z: Zombie) -> bool: return z.vivo() and z._paro > 0.0), "%s: los deja quietos" % d.nombre)
		await esperar(d.dura + 0.2)
		var quedan := m.zombies_vivos()
		if d.id == "ajolote":
			ok(j.vida >= 100.0 and j.escudo > 3.0 and not muro.danada(), "%s: cura, da escudo y repara" % d.nombre)
		elif d.id != "tortuga":
			ok(quedan < 40, "%s: elimina a %d de 40" % [d.nombre, 40 - quedan])
		ok(int(j.mascota.usos) == 4, "%s: le quedan 4 usos" % d.nombre)
		m.hud.usar_mascota()
		ok(int(j.mascota.usos) == 4, "%s: hay que esperar para repetir" % d.nombre) if d.id == "gato" else null
		j.mascota.usos = 1
		j.pausa_mascota = 0.0
		m.hud.usar_mascota()
		await esperar(d.dura + 0.3)
		ok(j.mascota.is_empty() and m.get_children().any(func(n: Node) -> bool: return n is AdiosMascota), "%s: al quinto uso se va" % d.nombre)
		await esperar(0.1)
	await esperar(4.8)
	ok(not m.get_children().any(func(n: Node) -> bool: return n is AdiosMascota), "las despedidas terminan solas")
	j.adoptar("gato")
	m.guardar()
	await nuevo(true)
	ok(m.jugador.mascota.get("id", "") == "gato" and m.mascotas.nodo(m.jugador) != null, "se guarda con la partida")
	Juego.borrar_partida()
	Juego.sin_mascota = 0


# --- Vehículos, base y carritos ------------------------------------------------------------

## Pone al jugador en un tramo despejado de la carretera, sin nadie alrededor.
func _a_la_calle() -> void:
	sin_zombies()
	m.jugador.position = Mundo.centro(Vector2i(74, 67))
	m.jugador.vida = 100.0
	m.jugador.mover = Vector2.ZERO


func _vehiculos() -> void:
	print("Vehículos")
	var t0 := Time.get_ticks_msec()
	await nuevo()
	print("         cargar la partida tarda %d ms" % (Time.get_ticks_msec() - t0))
	m.ciclo.set_process(false)
	m.hud.set_process(false) # El joystick escribe en jugador.mover
	m.jugador.hambre_por_segundo = 0.0
	var j := m.jugador
	var cuenta := {}
	for v: Vehiculo in m.vehiculos.lista.values(): cuenta[v.datos.id] = cuenta.get(v.datos.id, 0) + 1
	ok(cuenta == { "patineta": 3, "bicicleta": 4, "moto": 2, "camion": 1 }, "hay patinetas, bicis, motos y un solo camión %s" % cuenta)
	var bus := m.vehiculos.conocido("camion")
	ok(not bus.visto, "el camión está escondido")
	var cerca := 999.0
	for v: Vehiculo in m.vehiculos.lista.values():
		if v.datos.id == "bicicleta": cerca = minf(cerca, v.position.distance_to(j.position))
	ok(cerca < 200.0, "hay una bici cerca del inicio")
	for e in m.mapa.estacionamientos:
		if not m.alcanzable(e.celda): ok(false, "lugar inalcanzable %s" % e)

	# Velocidades: medio segundo a pie y en cada cosa.
	var medidas := {}
	for tipo in ["", "patineta", "bicicleta", "moto", "camion"]:
		_a_la_calle()
		if tipo != "":
			m.vehiculos.poner(tipo, j.position + Vector2(10, 0))
			m.interactuar()
		await esperar(0.1)
		if tipo != "": ok(j.vehiculo != null and j.vehiculo.datos.id == tipo and j.maneja(), "se sube: %s" % tipo)
		j.mover = Vector2.RIGHT
		await esperar(1.0)
		var x0 := j.position.x
		await esperar(0.5)
		medidas[tipo if tipo != "" else "a pie"] = roundi((j.position.x - x0) * 2.0)
		j.mover = Vector2.ZERO
		if tipo == "moto":
			ok(j.vehiculo.gas < j.vehiculo.datos.tanque * 0.6, "gasta gasolina")
			j.vehiculo.gas = 0.0
			ok(j.vehiculo.tope() < 30.0, "sin gasolina solo se empuja")
		if tipo != "":
			var v := j.vehiculo
			await esperar(0.5)
			m.interactuar()
			ok(j.vehiculo == null and v.ocupantes.is_empty() and v.position.distance_to(j.position) < 30.0, "se baja y lo deja ahí: %s" % tipo)
			m.vehiculos.borrar(v.id)
	print("         velocidad por segundo: %s" % medidas)
	ok(medidas["a pie"] < medidas.patineta and medidas.patineta < medidas.bicicleta and medidas.bicicleta < medidas.moto, "cada uno es más rápido que el anterior")

	# Bici y patineta: al primer zombie, al suelo.
	for tipo in ["patineta", "bicicleta"]:
		_a_la_calle()
		var v := m.vehiculos.poner(tipo, j.position)
		m.interactuar()
		var z := m.soltar_zombie(m.tipos_zombie["caminante"], j.position + Vector2(90, 0), false)
		z.paralizar(5.0)
		j.mover = Vector2.RIGHT
		await hasta_que(func() -> bool: return j.vehiculo == null, 2.0)
		ok(j.vehiculo == null and j.aturdido > 0.0 and j.vida < 100.0, "%s: chocar con un zombie te tira (vida %d)" % [tipo, j.vida])
		j.mover = Vector2.ZERO
		await esperar(1.1)
		ok(j.aturdido == 0.0 and m.vehiculos.lista.has(v.id), "%s: te levantas y sigue ahí" % tipo)
		m.vehiculos.borrar(v.id)

	# La moto elimina a 100 y truena.
	_a_la_calle()
	var moto := m.vehiculos.poner("moto", j.position)
	m.interactuar()
	var antes := m.muertos_total
	j.escudo = 999.0
	moto.gas = 80.0
	for vuelta in 140:
		if not is_instance_valid(moto) or moto.is_queued_for_deletion(): break
		j.position = Mundo.centro(Vector2i(74, 67))
		moto.rapidez = 150.0
		moto._antes = j.position - Vector2(2.5, 0)
		moto.golpeados.clear()
		for z in m.zombies:
			if z.estado == Zombie.Estado.MURIENDO: z.apagar()
		m.soltar_zombie(m.tipos_zombie["corredor"], j.position + Vector2(6, 0), true)
		m.vehiculos._atropellar(moto, j)
	ok(m.muertos_total - antes >= 100 and m.muertos_total - antes <= 103 and j.vehiculo == null, "la moto atropella a %d y truena" % (m.muertos_total - antes))

	# El camión protege y aguanta muchísimo.
	_a_la_calle()
	j.escudo = 0.0
	bus.position = j.position
	m.vehiculos.subir(j, bus)
	ok(bus.visto and not j.sprite.visible or j.vehiculo == bus, "se sube al camión")
	for i in 20:
		m.soltar_zombie(m.tipos_zombie["caminante"], j.position + Vector2.from_angle(i * 0.31) * 30.0, true)
	await esperar(5.0)
	ok(j.vida == 100.0 and bus.vida < bus.datos.vida and bus.vida > bus.datos.vida * 0.85, "20 zombies lo golpean 5 s: nadie herido, le queda %d de %d" % [bus.vida, bus.datos.vida])
	ok(bus.accion(j) == "claxon", "quien maneja toca el claxon")
	j.golpear()
	antes = m.muertos_total
	j.mover = Vector2.RIGHT
	await esperar(1.2)
	j.mover = Vector2.ZERO
	ok(m.muertos_total - antes >= 3, "al arrancar se lleva a %d" % (m.muertos_total - antes))
	bus.vida = 0.5
	m.vehiculos.desgastar(bus, 1.0)
	ok(j.vehiculo == null and m.vehiculos.conocido("camion") == null and not j.muerto, "al acabarse truena y todos bajan")
	m.vehiculos.amanecer(4)
	ok(m.vehiculos.conocido("camion") == null and m.vehiculos.lista.values().filter(func(v: Vehiculo) -> bool: return v.datos.id == "moto").size() == 2, "no sale otro camión; las motos sí se reponen")

	# Copiloto: dispara solo quien no maneja.
	_a_la_calle()
	moto = m.vehiculos.poner("moto", j.position)
	m.vehiculos.subir(j, moto)
	ok(moto.accion(j) == "claxon", "en la moto, quien maneja no dispara")
	var copiloto := m.crear_jugador(77, { "nombre": "Copi", "color": 1, "pos": j.position, "equipo": {} })
	m.vehiculos.subir(copiloto, moto)
	copiloto.recibir_arma("revolver", 20)
	ok(moto.ocupantes.size() == 2 and moto.accion(copiloto) == "atacar", "el copiloto sí")
	sin_zombies()
	var blanco := m.soltar_zombie(m.tipos_zombie["caminante"], j.position + Vector2(50, 0), true)
	blanco.vida = 5
	m.ejecutar(77, "golpe", [Vector2.RIGHT], copiloto.position)
	ok(not blanco.vivo(), "y le atina a un zombie")
	copiloto.activa = 0
	ok(moto.accion(copiloto) == "", "con el bate no alcanza")
	m.quitar_jugador(77)
	ok(moto.ocupantes.size() == 1, "si el copiloto se va, queda su lugar")
	m.vehiculos.bajar(j)

	print("Base y minimapa")
	await nuevo()
	ok(not m.base().is_finite(), "sin construir no hay base")
	dar()
	m.poner_estructura(m.piezas["fogata"], m.mapa.inicio + Vector2i(1, 1))
	m._base_hasta = 0
	ok(m.base() == Mundo.centro(m.mapa.inicio + Vector2i(1, 1)), "la fogata marca la base")
	m.vehiculos.lista.values()[0].visto = true
	m.vehiculos.lista.values()[0].gas = 12.0
	var fichas := m.vehiculos.fichas().map(func(f: Dictionary) -> String: return "%s %d %d %s %d" % [f.tipo, f.px, f.py, f.visto, f.gas])
	m.guardar()
	await nuevo(true)
	ok(m.vehiculos.fichas().map(func(f: Dictionary) -> String: return "%s %d %d %s %d" % [f.tipo, f.px, f.py, f.visto, f.gas]) == fichas, "los vehículos se guardan donde quedaron")
	ok(m.hud._mini.visible, "hay minimapa")
	Juego.minimapa = false
	m.hud._acomodar()
	ok(not m.hud._mini.visible and m.hud._mapa.size == Vector2(24, 24), "y se puede quitar")
	Juego.minimapa = true
	m.hud._acomodar()
	m.hud.abrir_mapa()
	await get_tree().process_frame
	tocar(Vector2(160, 90), 5)
	arrastrar(Vector2(160, 50), 5)
	await get_tree().process_frame
	tocar(Vector2(160, 50), 5, false)
	await get_tree().process_frame
	ok(m.hud._ventana != null, "arrastrar el mapa no lo cierra")
	tocar(Vector2(160, 90), 5)
	await get_tree().process_frame
	tocar(Vector2(160, 90), 5, false)
	await get_tree().process_frame
	ok(m.hud._ventana == null, "tocarlo sí")
	Juego.borrar_partida()


func hasta_que(f: Callable, limite: float) -> void:
	var t := 0.0
	while t < limite and not f.call():
		await get_tree().physics_frame
		t += 1.0 / 60.0


func _carritos() -> void:
	print("Empujar carritos")
	await nuevo()
	m.ciclo.set_process(false)
	m.hud.set_process(false)
	m.jugador.hambre_por_segundo = 0.0
	for h in m.hallazgos.lista.values(): m.hallazgos.borrar(h.id)
	var j := m.jugador
	_a_la_calle()
	var c := m.hallazgos.poner("carrito", Vector2i(76, 67), { "c": "agua", "id": "jamaica" }, 1)
	var x0 := c.position.x
	j.mover = Vector2.RIGHT
	await esperar(3.0)
	var avance := c.position.x - x0
	ok(avance > 25.0 and avance < 60.0 and j.position.x < c.position.x, "se empuja despacio: %d px en 3 s" % avance)
	j.mover = Vector2.ZERO
	await esperar(0.2)
	ok(c.celda == Mundo.a_celda(c.position) and c.movido, "su casilla se actualiza")
	dar()
	m.interactuar()
	ok(j.aguas == (["jamaica"] as Array[String]), "se le puede comprar ahí mismo")
	# Contra un muro no pasa; por una puerta, sí.
	m.poner_estructura(m.piezas["muro"], c.celda + Vector2i(2, 0))
	for y in [-1, 1]: m.poner_estructura(m.piezas["muro"], c.celda + Vector2i(2, y))
	var muro := c.celda + Vector2i(2, 0)
	j.mover = Vector2.RIGHT
	await esperar(2.5)
	ok(c.celda.x < muro.x, "un muro lo detiene")
	m.quitar_estructura(m.estructuras[muro])
	m.poner_estructura(m.piezas["puerta"], muro)
	await esperar(3.0)
	ok(c.celda.x >= muro.x, "por la puerta sí entra")
	j.mover = Vector2.ZERO
	await esperar(0.2)
	m.poner_estructura(m.piezas["fogata"], c.celda + Vector2i(0, 2))
	for dia in [2, 3, 4, 5]: m.hallazgos.amanecer(dia)
	ok(m.hallazgos.lista.has(c.id), "junto a la fogata se queda para siempre")
	ok(m.hallazgos.lista.values().filter(func(h: Hallazgo) -> bool: return h.tipo == "carrito" and h.contenido.id == "jamaica").size() == 1, "y no sale otro igual")
	var pos := c.position.round()
	m.guardar()
	await nuevo(true)
	ok(m.hallazgos.lista.values().any(func(h: Hallazgo) -> bool: return h.tipo == "carrito" and h.position.round() == pos), "se guarda donde quedó")
	Juego.borrar_partida()


# --- Tipos de zombie, titanes y ataque aéreo -----------------------------------------------

func _tipos() -> void:
	print("Tipos de zombie")
	Juego.racha = 0
	Juego.cazas = 0
	await nuevo()
	m.ciclo.set_process(false)
	m.hud.set_process(false)
	m._terminada = true
	m.jugador.hambre_por_segundo = 0.0
	var j := m.jugador
	_a_la_calle()
	ok(m.tipos_zombie.size() == 10, "hay 7 tipos y 3 titanes")
	ok(m._cuadriculas.size() == 3, "comparten %d cuadrículas de rutas" % m._cuadriculas.size())
	for noche in [1, 2, 4, 7]:
		m.ciclo.numero = noche
		var vistos := {}
		for i in 300: vistos[m._elegir_tipo().id] = true
		print("         noche %d: %s" % [noche, ", ".join(vistos.keys())])
		ok(not vistos.keys().any(func(x: String) -> bool: return x.begins_with("titan")), "noche %d: los titanes no salen en el montón" % noche)
	m.ciclo.numero = 5
	# Escupidor: se queda lejos y su escupitajo se puede esquivar.
	var z := m.soltar_zombie(m.tipos_zombie["escupidor"], j.position + Vector2(80, 0), true)
	z._pausa_especial = 0.0
	await hasta_que(func() -> bool: return j.vida < 100.0, 2.5)
	ok(j.vida < 100.0 and z.position.distance_to(j.position) > 45.0, "el escupidor pega de lejos")
	j.vida = 100.0
	z._pausa_especial = 0.0
	await esperar(0.1)
	z.apagar()
	j.position += Vector2(0, -40)
	await esperar(1.2)
	ok(j.vida == 100.0, "si te quitas, no te da")
	_a_la_calle()
	var tapa := m.a_celda(j.position) + Vector2i(2, 0)
	for y in range(-2, 3): m.poner_estructura(m.piezas["muro"], tapa + Vector2i(0, y))
	z = m.soltar_zombie(m.tipos_zombie["escupidor"], j.position + Vector2(62, 0), true)
	z._pausa_especial = 0.0
	await esperar(1.5)
	ok(j.vida == 100.0 and m.estructuras[tapa].danada(), "un muro detiene el escupitajo")
	for e in m.estructuras.values(): m.quitar_estructura(e)
	# Gritona
	_a_la_calle()
	var g := m.soltar_zombie(m.tipos_zombie["gritona"], j.position + Vector2(110, 0), true)
	z = m.soltar_zombie(m.tipos_zombie["caminante"], j.position + Vector2(140, 0), true)
	var normal := z._velocidad()
	g._pausa_especial = 0.0
	await esperar(0.2)
	ok(z._velocidad() > normal * 1.5, "la gritona apura a los demás")
	# Antimotines y Gordo
	_a_la_calle()
	z = m.soltar_zombie(m.tipos_zombie["antimotines"], j.position + Vector2(200, 0), false)
	var v0 := z.vida
	z.recibir_dano(10, Vector2.ZERO)
	ok(v0 - z.vida == 5, "el antimotines recibe la mitad")
	z = m.soltar_zombie(m.tipos_zombie["gordo"], j.position + Vector2(200, 60), false)
	var junto := m.soltar_zombie(m.tipos_zombie["caminante"], z.position + Vector2(15, 0), false)
	z.recibir_dano(9999, Vector2.ZERO)
	ok(not junto.vivo(), "el gordo revienta y se lleva a otros")

	print("Titanes")
	ok(m.titanes_de(4).is_empty() and m.titanes_de(5).size() == 1 and m.titanes_de(10)[0].id == "titan_chatarra" and m.titanes_de(15)[0].id == "titan_brasa", "cada cinco noches, uno nuevo")
	for id in ["titan", "titan_chatarra", "titan_brasa"]:
		_a_la_calle()
		for h in m.hallazgos.lista.values(): m.hallazgos.borrar(h.id)
		for k in m.inventario: m.inventario[k] = 0
		var c := m.a_celda(j.position) + Vector2i(3, 0)
		for y in range(-3, 4): m.poner_estructura(m.piezas["muro"], c + Vector2i(0, y))
		z = m.soltar_zombie(m.tipos_zombie[id], j.position + Vector2(110, 0), true)
		var antes_p := m.estructuras.size()
		j.escudo = 99.0
		await hasta_que(func() -> bool: return m.estructuras.size() < antes_p, 14.0)
		ok(m.estructuras.size() < antes_p, "%s: rompe muros" % z.datos.nombre)
		z.recibir_dano(10, Vector2(300, 0))
		ok(z.vivo() and z._empuje == Vector2.ZERO, "%s: nada lo mueve" % z.datos.nombre)
		j.racha = 0
		m.autor = j
		z.recibir_dano(9999, Vector2.ZERO)
		m.autor = null
		ok(j.racha == 25 and m.inventario.madera == 8 and m.hallazgos.lista.values().any(func(h: Hallazgo) -> bool: return h.tipo == "baul" and h.arma().rareza >= 2), "%s: al caer deja un arma y cuenta por 25" % z.datos.nombre)
		for e in m.estructuras.values(): m.quitar_estructura(e)
	# Contra la moto
	_a_la_calle()
	j.escudo = 0.0
	var moto := m.vehiculos.poner("moto", j.position)
	m.vehiculos.subir(j, moto)
	z = m.soltar_zombie(m.tipos_zombie["titan"], j.position + Vector2(18, 0), true)
	moto.rapidez = 150.0
	m.vehiculos._atropellar(moto, j)
	ok(z.vivo() and moto.vida == 75.0 and j.vehiculo == null, "chocar en moto con un titán te tira y la daña")
	m.vehiculos.borrar(moto.id)

	print("Ataque aéreo")
	_a_la_calle()
	j.racha = 1249
	j.cazas = 0
	z = m.soltar_zombie(m.tipos_zombie["caminante"], j.position + Vector2(14, 0), true)
	z.vida = 1
	m.ejecutar(1, "golpe", [Vector2.RIGHT], j.position)
	ok(j.cazas == 1 and j.racha == 0, "al zombie 1250 se gana el caza")
	await esperar(0.2)
	m.hud.set_process(true)
	await esperar(0.2)
	ok(m.hud._caza.visible, "aparece su botón")
	m.hud.set_process(false)
	sin_zombies()
	j.escudo = 99.0
	for i in 60: m.soltar_zombie(m.tipos_zombie["caminante"], j.position + Vector2.from_angle(i * 2.4) * (40.0 + i * 2.5), true)
	var titan := m.soltar_zombie(m.tipos_zombie["titan"], j.position + Vector2(70, 10), true)
	var r0 := j.racha
	m.hud.llamar_caza()
	await esperar(5.5)
	ok(m.zombies_vivos() <= 12, "limpia la zona: quedan %d de 61" % m.zombies_vivos())
	ok(titan.vivo() and titan.fraccion < 0.9, "al titán solo lo lastima (%d %%)" % (titan.fraccion * 100))
	ok(j.racha > r0 + 40 and j.cazas == 0, "esos también le cuentan (%d)" % (j.racha - r0))
	await esperar(0.6)
	ok(not m.get_children().any(func(n: Node) -> bool: return n is Caza.Vuelo), "el avión se va")
	# Se conserva de una partida a otra.
	j.racha = 321
	m.guardar()
	ok(Juego.racha == 321, "la cuenta se guarda")
	Juego.borrar_partida()
	await nuevo()
	ok(m.jugador.racha == 321, "y sigue en la partida siguiente")
	Juego.racha = 0
	Juego.cazas = 0

