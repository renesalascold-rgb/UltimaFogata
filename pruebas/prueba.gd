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
	m.hud.elegir_pieza(5)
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
	await _dificultades()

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
	ok(encontrables.size() == 13, "hay %d armas para encontrar" % encontrables.size())
	for a: DatosArma in encontrables:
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
	var j := _con("rifle")
	var zs := _fila_zombies(5, 30.0, 15.0)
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
	j.position = Mundo.centro(Vector2i(19, 10))
	var afuera := m.soltar_zombie(m.tipos_zombie["caminante"], Mundo.centro(Vector2i(19, 5)), true)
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
