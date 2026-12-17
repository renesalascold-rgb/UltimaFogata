extends Node
## Prueba del multijugador con juegos reales conectados entre sí. La lanza pruebas/lan.sh
## El anfitrión da órdenes a los clientes, y al final compara las copias.

var rol := "anfitrion"
var fotos := ""
var via := "" ## "servidor" = por el servidor intermediario, con el código en un archivo
var fallos := 0
var respuestas := {}
var m: Mundo:
	get: return Canal.mundo


func ok(cond: bool, nombre: String) -> void:
	print(("  bien   " if cond else "  FALLA  ") + nombre)
	if not cond: fallos += 1


func esperar(s: float) -> void:
	await get_tree().create_timer(s, true).timeout


func hasta(f: Callable, limite := 8.0) -> bool:
	var t := Time.get_ticks_msec()
	while not f.call():
		if Time.get_ticks_msec() - t > limite * 1000.0: return false
		await get_tree().process_frame
	return true


func foto(nombre: String) -> void:
	if fotos == "": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(fotos.path_join("lan_%s_%s.png" % [nombre, rol]))


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("rol="): rol = a.trim_prefix("rol=")
		if a.begins_with("via="): via = a.trim_prefix("via=")
		if a.begins_with("retraso="): Enlace.retraso = int(a.trim_prefix("retraso="))
		if a.begins_with("fotos="): fotos = a.trim_prefix("fotos=")
	name = "PruebaLan"
	_preparar.call_deferred()


func _preparar() -> void:
	# Queda fuera de la escena para sobrevivir a los cambios de pantalla.
	get_tree().current_scene = null
	Juego.nombre = { "anfitrion": "René", "ana": "Ana", "beto": "Beto", "cris": "Cris", "dora": "Dora" }[rol]
	if via != "": Juego.servidor = OS.get_environment("SERVIDOR")
	get_tree().change_scene_to_file("res://escenas/sala.tscn")
	await esperar(0.3)
	if rol == "anfitrion":
		await anfitrion()
		print("\nFallos: %d" % fallos)
		get_tree().quit(fallos)
	else:
		await cliente()


# --- Cliente ---------------------------------------------------------------------

func cliente() -> void:
	Red.conexion_perdida.connect(func() -> void:
		print("[%s] aviso de conexión perdida" % rol)
		await esperar(0.3)
		await foto("desconexion")
		get_tree().quit())
	Red.fallo.connect(func(motivo: String) -> void:
		print("[%s] rechazado: %s" % [rol, motivo])
		get_tree().quit())
	if via != "":
		var archivo := OS.get_environment("T") + "/codigo"
		await hasta(func() -> bool: return FileAccess.file_exists(archivo), 20.0)
		var c := FileAccess.get_file_as_string(archivo).strip_edges()
		print("[%s] entra con el código %s" % [rol, c])
		get_tree().current_scene._entrar(c.to_lower())
		return
	# Entra como una persona: espera a que la sala aparezca en la lista.
	if not await hasta(func() -> bool: return not Red.salas.is_empty(), 20.0):
		print("[%s] no encontró ninguna sala" % rol)
		get_tree().quit(1)
		return
	if rol == "ana": await foto("lista")
	var ip: String = Red.salas.keys()[0]
	print("[%s] encontró la sala de %s en %s" % [rol, Red.salas[ip].nombre, ip])
	get_tree().current_scene._entrar(ip)


@rpc("authority", "reliable")
func orden(codigo: String, datos: Array) -> void:
	var r: Variant = null
	match codigo:
		"mover": m.jugador.position = datos[0]
		"caminar":
			m.hud.set_process(datos[0] == Vector2.ZERO)
			m.jugador.mover = datos[0]
		"golpear": m.jugador.golpear()
		"mascota": m.hud.usar_mascota()
		"ve_vehiculo": r = [m.jugadores[datos[0]].vehiculo.datos.id if m.jugadores[datos[0]].vehiculo else "", m.jugadores[datos[0]].position, m.vehiculos.lista.size()]
		"caza": m.hud.llamar_caza()
		"ve_caza":
			var t := m.zombies.filter(func(z: Zombie) -> bool: return z.datos and z.datos.jefe and z.estado != Zombie.Estado.INACTIVO)
			r = [m.get_children().any(func(n: Node) -> bool: return n is Caza.Vuelo), t[0].fraccion if not t.is_empty() else -1.0]
		"ve_carrito": r = m.hallazgos.lista[datos[0]].position
		"ve_mascota": r = [m.mascotas.nodo(m.jugadores[datos[0]]) != null, m.mascotas.nodo(m.jugadores[datos[0]]) != null and m.mascotas.nodo(m.jugadores[datos[0]]).ocupada(), m.get_children().any(func(n: Node) -> bool: return n is AdiosMascota)]
		"construir": r = m.construir(m.piezas[datos[0]], datos[1])
		"interactuar": m.interactuar()
		"arma": m.hud.elegir_arma(datos[0])
		"fabricar": r = m.fabricar(m.recetas[datos[0]])
		"listo": m.hud._ventana.find_children("*", "BotonTactil", true, false)[0].soltado.emit()
		"basura":
			Canal._pedir.rpc_id(1, "construir", ["banco", Vector2i(3, 3)], Vector2(INF, 0))
			Canal._pedir.rpc_id(1, "construir", [5, "x"], m.jugador.position)
			Canal._pedir.rpc_id(1, "golpe", [], m.jugador.position)
		"foto": await foto(datos[0])
		"resumen": r = resumen()
	if Red.activa:
		respuesta.rpc_id(1, codigo, r)


@rpc("any_peer", "reliable")
func respuesta(codigo: String, r: Variant) -> void:
	respuestas[[multiplayer.get_remote_sender_id(), codigo]] = r


func pedir(id: int, codigo: String, datos := []) -> Variant:
	respuestas.erase([id, codigo])
	orden.rpc_id(id, codigo, datos)
	if not await hasta(func() -> bool: return respuestas.has([id, codigo]), 5.0):
		ok(false, "%d no contestó a %s" % [id, codigo])
		return null
	return respuestas[[id, codigo]]


func resumen() -> Dictionary:
	var e := []
	for c in m.estructuras: e.append("%s %s %d" % [c, m.estructuras[c].datos.id, m.estructuras[c].vida])
	e.sort()
	var r := []
	for c in m.recursos: r.append("%s %d" % [c, m.recursos[c].queda])
	var j := {}
	for id in m.jugadores: j[id] = [m.jugadores[id].position.round(), m.jugadores[id].estado, m.jugadores[id].nombre, m.jugadores[id].color]
	var h := m.hallazgos.lista.values().map(func(x: Hallazgo) -> String: return "%d %s %s %s" % [x.id, x.celda, x.abierto, x.contenido.get("id", "")])
	h.sort()
	var q := {}
	var ids := m.jugadores.keys()
	ids.sort()
	for id in ids: q[id] = [m.jugadores[id].armas.map(func(x: Dictionary) -> String: return "%s %d" % [x.id, x.usos]), m.jugadores[id].activa, m.jugadores[id].aguas, m.jugadores[id].mascota]
	var vs := m.vehiculos.lista.values().map(func(v: Vehiculo) -> String: return "%d %s %d %s %s" % [v.id, v.datos.id, v.vida, v.visto, v.ocupantes])
	vs.sort()
	return { "dificultad": m.dificultad.id, "hallazgos": hash(h), "nh": h.size(), "vehiculos": str(vs), "equipos": str(q), "estructuras": hash(e), "n": e.size(), "recursos": hash(r), "inventario": m.inventario.duplicate(), "mejoras": m.mejoras.keys(),
		"numero": m.ciclo.numero, "fase": m.ciclo.fase, "zombies": m.zombies_vivos(), "jugadores": j,
		"capacidad": m.capacidad(), "ventana": m.hud._ventana != null, "estado": m.hud._estado.text }


## Sin zombies sueltos: aquí se compara la copia, y salen en momentos distintos.
func _calmar() -> void:
	m._pausa_poblar = 1e9
	for q in m.zombies: q.apagar()


func comparar(ids: Array, momento: String) -> void:
	await esperar(0.6)
	var mio := resumen()
	for id in ids:
		var suyo: Variant = await pedir(id, "resumen")
		if suyo == null: continue
		var iguales := true
		for k in ["dificultad", "vehiculos", "hallazgos", "nh", "equipos", "estructuras", "n", "recursos", "inventario", "mejoras", "numero", "fase", "zombies", "capacidad"]:
			if mio[k] != suyo[k]:
				iguales = false
				print("         %s: anfitrión %s, %s %s" % [k, mio[k], Red.nombre_de(id), suyo[k]])
		for j in mio.jugadores:
			if not suyo.jugadores.has(j) or suyo.jugadores[j][0].distance_to(mio.jugadores[j][0]) > 3.0 or suyo.jugadores[j].slice(1) != mio.jugadores[j].slice(1):
				iguales = false
				print("         jugador %s: %s / %s" % [j, mio.jugadores[j], suyo.jugadores.get(j)])
		ok(iguales, "%s: la copia de %s es idéntica" % [momento, Red.nombre_de(id)])


func id_de(nombre: String) -> int:
	for id in Red.jugadores:
		if Red.jugadores[id].nombre == nombre: return id
	return 0


# --- Anfitrión --------------------------------------------------------------------

func anfitrion() -> void:
	seed(9)
	print("Sala")
	if via == "":
		ok(Red.crear_sala() == "", "se abre la sala")
	else:
		get_tree().current_scene._crear_internet()
		ok(await hasta(func() -> bool: return Red.activa, 12.0) and Red.es_codigo(Red.codigo), "se abre la sala con el código %s" % Red.codigo)
		var f := FileAccess.open(OS.get_environment("T") + "/codigo", FileAccess.WRITE)
		f.store_string(Red.codigo)
		f.close()
	ok(await hasta(func() -> bool: return Red.jugadores.size() == 3, 25.0), "dos jugadores la encuentran solos y entran (%d)" % Red.jugadores.size())
	var colores := {}
	for j in Red.jugadores.values(): colores[j.color] = true
	ok(colores.size() == 3, "cada quien con su color")
	await esperar(0.3)
	await foto("sala")
	if via == "": Red.abrir_internet()
	if via == "": ok(await hasta(func() -> bool: return Red._hilo == null, 12.0) and Red.codigo == "" and Red.aviso_internet != "", "sin módem compatible avisa y la sala sigue: \"%s\"" % Red.aviso_internet)
	Juego.elegir_dificultad("dificil")
	Red.empezar(false)
	ok(await hasta(func() -> bool: return m != null and m.jugadores.size() == 3), "los tres aparecen en el mapa")
	if m == null: return
	m.ciclo.set_process(false)
	_calmar()
	for v in m.vehiculos.lista.values():
		Canal.vehiculo_quitado(v.id, false)
		m.vehiculos.borrar(v.id)
	var ana := id_de("Ana")
	var beto := id_de("Beto")
	var base := Mundo.a_celda(m.jugador.position)
	await comparar([ana, beto], "Al empezar")
	ok(m.capacidad() == 40, "el almacén crece con el grupo (%d)" % m.capacidad())

	print("Moverse y construir")
	var x0: float = m.jugadores[ana].position.x
	await pedir(ana, "caminar", [Vector2.RIGHT])
	await esperar(0.8)
	await pedir(ana, "caminar", [Vector2.ZERO])
	ok(m.jugadores[ana].position.x > x0 + 25.0, "el anfitrión ve caminar a Ana")
	for k in m.inventario: m.inventario[k] = 40
	m._avisar_almacen()
	await pedir(ana, "mover", [Mundo.centro(base + Vector2i(1, 0))])
	await pedir(beto, "mover", [Mundo.centro(base + Vector2i(-1, 0))])
	await esperar(0.3)
	ok(await pedir(ana, "construir", ["fogata", base + Vector2i(1, 1)]), "Ana construye una fogata")
	await pedir(beto, "construir", ["banco", base + Vector2i(-1, 1)])
	await esperar(0.2)
	ok(m.inventario.madera == 29 and m.estructuras.size() == 2, "sale del almacén común (quedan %d)" % m.inventario.madera)
	orden.rpc_id(ana, "construir", ["muro", base + Vector2i(0, -2)])
	orden.rpc_id(beto, "construir", ["puerta", base + Vector2i(0, -2)])
	await esperar(0.4)
	ok(m.estructuras.size() == 3 and m.inventario.madera in [26, 27], "misma casilla a la vez: solo se pone y se cobra una")
	await pedir(beto, "fabricar", ["bate_clavos"])
	await esperar(0.2)
	ok(m.mejoras.has("bate_clavos"), "Beto fabrica una mejora para todos")
	var antes: int = m.estructuras.size()
	await pedir(ana, "basura")
	await esperar(0.3)
	ok(m.estructuras.size() == antes and m.jugadores[ana].position.is_finite(), "mensajes inválidos se ignoran")
	var arbol: PuntoRecurso
	for r: PuntoRecurso in m.recursos.values():
		if r.datos.id == "arbol" and _solo(r): arbol = r; break
	await pedir(beto, "mover", [arbol.position + Vector2(0, 14)])
	await esperar(0.3)
	for i in 3: await pedir(beto, "interactuar")
	await esperar(0.2)
	ok(arbol.queda == 2, "Beto tala y el árbol baja para todos (%d)" % arbol.queda)
	await comparar([ana, beto], "Después de construir")

	print("Zombies")
	m.ciclo.fase = Ciclo.Fase.NOCHE
	Canal.fase(1, Ciclo.Fase.NOCHE, 0, 0)
	m.set_process(false) # Sin horda automática
	m.oscuridad.color = m.ciclo.color_noche
	await pedir(beto, "mover", [Mundo.centro(base + Vector2i(-1, 3))])
	await esperar(0.5)
	var z := m.soltar_zombie(m.tipos_zombie["caminante"], Mundo.centro(base + Vector2i(-1, 5)), true)
	await esperar(0.9)
	ok(z.presa == m.jugadores[beto], "el zombie persigue al más cercano (Beto)")
	ok(await hasta(func() -> bool: return m.jugadores[beto].vida < 100.0, 10.0), "lo hiere")
	for i in 4:
		await pedir(beto, "golpear")
		await esperar(0.5)
	ok(not z.vivo(), "Beto lo mata desde su celular")
	await comparar([beto], "Tras la pelea")

	print("Armas y aguas en grupo")
	var pb := base + Vector2i(-3, 3)
	await pedir(beto, "mover", [Mundo.centro(pb)])
	await esperar(0.3)
	m.hallazgos.poner("caja", pb + Vector2i(1, 0), { "c": "arma", "id": "cometa", "usos": 10 }, 1)
	for i in 3:
		await pedir(beto, "interactuar")
		await esperar(0.15)
	ok(m.jugadores[beto].arma_actual().id == "cometa", "Beto abre una caja y toma la Pistola Cometa")
	var zc := m.soltar_zombie(m.tipos_zombie["caminante"], Mundo.centro(pb + Vector2i(0, 4)), true)
	await esperar(0.3)
	await pedir(beto, "golpear")
	await esperar(0.15)
	await pedir(ana, "foto", ["plasma"])
	await esperar(0.5)
	ok(not zc.vivo() and int(m.jugadores[beto].armas[0].usos) == 9, "le dispara a un zombie y gasta un uso")
	await pedir(beto, "arma", [0])
	await esperar(0.2)
	ok(m.jugadores[beto].activa == 0, "Beto vuelve al bate")
	for k in m.inventario: m.inventario[k] = 30
	m._avisar_almacen()
	m.hallazgos.poner("carrito", pb + Vector2i(1, 0), { "c": "agua", "id": "jamaica" }, 1)
	await esperar(0.2)
	await pedir(beto, "interactuar")
	await esperar(0.2)
	ok(m.jugadores[beto].aguas == ["jamaica"] and m.jugadores[beto].vida > 110.0, "Beto compra jamaica")
	await comparar([ana, beto], "Con armas y aguas")

	print("Mascotas en red")
	m.mascotas.soltar(m.jugadores[beto].position + Vector2(16, 0), "gato")
	await esperar(0.3)
	await pedir(beto, "mover", [m.hallazgos.lista.values().back().position])
	await esperar(0.2)
	await pedir(beto, "interactuar")
	await esperar(0.3)
	ok(m.jugadores[beto].mascota.get("id", "") == "gato" and (await pedir(ana, "ve_mascota", [beto]))[0], "Beto adopta al gato y Ana lo ve")
	for i in 12: m.soltar_zombie(m.tipos_zombie["caminante"], m.jugadores[beto].position + Vector2.from_angle(i * 0.52) * 70.0, true)
	await pedir(beto, "mascota")
	await esperar(0.5)
	ok((await pedir(ana, "ve_mascota", [beto]))[1], "Ana ve el láser mientras dispara")
	await esperar(2.0)
	ok(m.zombies_vivos() <= 2 and int(m.jugadores[beto].mascota.usos) == 4, "el láser limpia la zona (quedan %d)" % m.zombies_vivos())
	await comparar([ana, beto], "Con mascota")
	m.jugadores[beto].mascota.usos = 1
	m.jugadores[beto].avisar_equipo()
	await esperar(6.0)
	await pedir(beto, "mascota")
	await esperar(2.6)
	ok(m.jugadores[beto].mascota.is_empty() and (await pedir(ana, "ve_mascota", [beto]))[2], "al acabarse los usos, Ana la ve irse")
	_calmar()

	print("Vehículos en red")
	var calle := Mundo.centro(Vector2i(74, 67))
	await pedir(beto, "mover", [calle])
	await pedir(ana, "mover", [calle + Vector2(-8, 4)])
	await esperar(0.4)
	var moto := m.vehiculos.poner("moto", calle)
	await esperar(0.3)
	await pedir(beto, "interactuar")
	await esperar(0.3)
	await pedir(ana, "interactuar")
	await esperar(0.4)
	ok(moto.ocupantes == ([beto, ana] as Array[int]), "Beto maneja y Ana va de copiloto %s" % [moto.ocupantes])
	m.jugadores[ana].recibir_arma("revolver", 20)
	var x1 := moto.position.x
	await pedir(beto, "caminar", [Vector2.RIGHT])
	await esperar(1.2)
	var va: Array = await pedir(ana, "ve_vehiculo", [beto])
	await pedir(beto, "caminar", [Vector2.ZERO])
	ok(moto.position.x > x1 + 90.0 and va[0] == "moto", "Ana ve avanzar la moto (%d px)" % (moto.position.x - x1))
	await esperar(0.8)
	var pa: Array = await pedir(ana, "ve_vehiculo", [ana])
	ok(pa[1].distance_to(moto.position) < 6.0, "y viaja con ella (a %d px)" % pa[1].distance_to(moto.position))
	var zm := m.soltar_zombie(m.tipos_zombie["caminante"], moto.position + Vector2(0, -60), true)
	await esperar(0.3)
	await pedir(ana, "golpear")
	await esperar(0.4)
	ok(zm.vida < m.ciclo.vida_de(zm.datos.vida) or not zm.vivo(), "Ana dispara desde atrás")
	await comparar([ana, beto], "Con moto")
	await pedir(ana, "interactuar")
	await esperar(0.3)
	await pedir(beto, "interactuar")
	await esperar(0.4)
	ok(moto.ocupantes.is_empty(), "se bajan los dos")
	m.vehiculos._romper(moto)
	_calmar()
	var carro := m.hallazgos.poner("carrito", Vector2i(60, 67), { "c": "agua", "id": "tamarindo" }, 1)
	await pedir(beto, "mover", [carro.position - Vector2(14, 0)])
	await esperar(0.4)
	var x2 := carro.position.x
	await pedir(beto, "caminar", [Vector2.RIGHT])
	await esperar(2.0)
	await pedir(beto, "caminar", [Vector2.ZERO])
	await esperar(0.6)
	ok(carro.position.x > x2 + 15.0 and (await pedir(ana, "ve_carrito", [carro.id])).distance_to(carro.position) < 1.0, "Beto empuja un carrito y Ana lo ve (%d px)" % (carro.position.x - x2))
	await comparar([ana, beto], "Sin moto")

	print("Ataque aéreo y titán en red")
	_calmar()
	m.jugadores[beto].cazas = 1
	m.jugadores[beto].avisar_equipo()
	var jefe := m.soltar_zombie(m.tipos_zombie["titan"], m.jugadores[beto].position + Vector2(80, 20), true)
	jefe.paralizar(99.0)
	for i in 10: m.soltar_zombie(m.tipos_zombie["reptador"], m.jugadores[beto].position + Vector2(-80 + i * 12, 60), true)
	await esperar(0.3)
	m.jugadores[beto].escudo = 20.0
	await pedir(beto, "caza")
	await esperar(1.6)
	ok((await pedir(ana, "ve_caza"))[0], "Beto llama al caza y Ana lo ve pasar")
	await esperar(4.0)
	var vt: Array = await pedir(ana, "ve_caza")
	ok(jefe.fraccion < 0.95 and absf(vt[1] - jefe.fraccion) < 0.02, "Ana ve la vida del titán (%d %% y %d %%)" % [vt[1] * 100, jefe.fraccion * 100])
	ok(m.jugadores[beto].racha >= 8 and m.jugadores[beto].cazas == 0, "los eliminados le cuentan a Beto (%d)" % m.jugadores[beto].racha)
	_calmar()

	print("Caer y levantarse")
	await pedir(ana, "mover", [Mundo.centro(base + Vector2i(1, 0))])
	await pedir(beto, "mover", [Mundo.centro(base + Vector2i(2, 0))])
	await esperar(0.3)
	m.jugadores[ana].recibir_dano(500, Vector2.LEFT)
	await esperar(0.4)
	ok(m.jugadores[ana].estado == Jugador.Estado.CAIDO and not m._terminada, "Ana cae y la partida sigue")
	var ra: Dictionary = await pedir(ana, "resumen")
	ok("en el suelo" in ra.estado, "Ana ve el aviso")
	await pedir(ana, "foto", ["caida"])
	await pedir(beto, "foto", ["caida"])
	for i in 8:
		await pedir(beto, "interactuar")
		await esperar(0.4)
	ok(not m.jugadores[ana].muerto and m.jugadores[ana].vida > 30.0, "Beto la levanta (vida %d)" % m.jugadores[ana].vida)

	print("Entrar a media partida")
	OS.create_process("bash", ["pruebas/lan.sh", "uno", "cris"])
	ok(await hasta(func() -> bool: return m.jugadores.size() == 4, 25.0), "Cris entra con la partida empezada")
	OS.create_process("bash", ["pruebas/lan.sh", "uno", "dora"])
	await esperar(9.0)
	ok(m.jugadores.size() == 4 and Red.jugadores.size() == 4, "una quinta persona no cabe")
	var cris := id_de("Cris")
	await comparar([ana, beto, cris], "Con cuatro")

	print("Horda de 140 con cuatro jugadores")
	for j: Jugador in m.jugadores.values(): j.vida = 5000.0 # Que aguanten: aquí se mide la red
	for y in range(-3, 4):
		for x in range(-3, 4):
			if maxi(absi(x), absi(y)) == 3: m.poner_estructura(m.piezas["muro"], base + Vector2i(x, y))
	await pedir(beto, "mover", [Mundo.centro(base + Vector2i(1, -1))])
	await pedir(cris, "mover", [Mundo.centro(base + Vector2i(0, 1))])
	for i in 140:
		m.soltar_zombie(m.tipos_zombie["corredor" if i % 3 == 0 else "caminante"], m._punto_de_salida(), true)
	await esperar(4.0)
	var peso := m._tomar_foto().size()
	print("         un paquete con %d zombies pesa %d bytes; %.1f KB/s por jugador" % [m.zombies_vivos(), peso, peso * Mundo.FOTOS_POR_SEGUNDO / 1024.0])
	ok(peso < 1300, "cabe en un paquete de red")
	await esperar(9.0)
	for q in m.zombies: q.set_physics_process(false)
	await foto("horda")
	await pedir(beto, "foto", ["horda"])
	await comparar([ana, beto, cris], "En plena horda")

	print("Amanecer")
	for j: Jugador in m.jugadores.values():
		j.levantar(100.0)
	m.jugadores[cris].recibir_dano(500, Vector2.ZERO)
	m.jugadores[cris].desangre = 0.1
	await esperar(0.5)
	ok(m.jugadores[cris].estado == Jugador.Estado.FUERA, "Cris queda fuera si nadie llega")
	m.ciclo.avanzar()
	await esperar(0.5)
	ok(not m.jugadores[cris].muerto, "vuelve al amanecer")
	var rb: Dictionary = await pedir(beto, "resumen")
	ok(rb.ventana and rb.fase == Ciclo.Fase.AMANECER, "todos ven el recuento")
	for id in [ana, beto, cris]: await pedir(id, "listo")
	ok(m.ciclo.fase == Ciclo.Fase.AMANECER, "el día espera al anfitrión")
	m.hud._ventana.find_children("*", "BotonTactil", true, false)[0].soltado.emit()
	await esperar(0.4)
	ok(m.ciclo.numero == 2 and m.ciclo.fase == Ciclo.Fase.DIA, "cuando todos están listos empieza el día 2")
	ok(FileAccess.file_exists(Juego.RUTA_PARTIDA_LAN) and not FileAccess.file_exists(Juego.RUTA_PARTIDA), "se guarda aparte de la partida de un jugador")
	_calmar()
	await comparar([ana, beto, cris], "Día 2")

	print("Derrota y otra partida")
	ok(not m._terminada, "la partida seguía viva")
	m.ciclo.set_process(false)
	for j: Jugador in m.jugadores.values(): j.recibir_dano(500, Vector2.ZERO)
	await esperar(2.3)
	var rc: Dictionary = await pedir(ana, "resumen")
	ok(m._terminada and rc.ventana, "al caer todos sale el final en todos")
	await pedir(ana, "foto", ["final"])
	Red.empezar(false)
	await esperar(0.5)
	ok(await hasta(func() -> bool: return m != null and m.jugadores.size() == 4 and m.ciclo.numero == 1 and not m._terminada), "otra partida con los mismos")
	m.ciclo.set_process(false)
	_calmar()
	await comparar([ana, beto, cris], "Segunda partida")

	print("Desconexión")
	multiplayer.multiplayer_peer.disconnect_peer(cris)
	ok(await hasta(func() -> bool: return m.jugadores.size() == 3), "si alguien se va, los demás siguen")
	await comparar([ana, beto], "Sin Cris")
	Juego.ir_al_menu()
	await esperar(1.5)


## Un árbol sin otros recursos pegados, para que la mano no elija otra cosa.
func _solo(r: PuntoRecurso) -> bool:
	for y in range(-1, 4):
		for x in range(-2, 3):
			var c := r.celda + Vector2i(x, y)
			if c != r.celda and (m.recursos.has(c) or m._es_pared(c)):
				return false
	return true
