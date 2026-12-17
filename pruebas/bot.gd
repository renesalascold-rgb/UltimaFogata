extends Node
## Un jugador automático sencillo, para medir la dificultad.
## godot --headless --fixed-fps 60 res://pruebas/bot.tscn -- partidas=5

var m: Mundo
var base: Vector2i
var camino: Array[Vector2i] = []
var meta := Vector2i(-1, -1)
var a: AStarGrid2D
var _espera_obra := 0.0
var detalle := false ## "-- detalle" cuenta cada pelea con un titán
var buscar_armas := true ## "-- sin_armas" para medir sin ellas


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Juego.sonido_activo = false
	var n := 3
	var dif := "media"
	for x in OS.get_cmdline_user_args():
		if x == "detalle": detalle = true
		if x == "sin_armas": buscar_armas = false
		if x.begins_with("dificultad="): dif = x.trim_prefix("dificultad=")
		if x.begins_with("partidas="): n = int(x.trim_prefix("partidas="))
	for i in n:
		seed(100 + i)
		Juego.cargar_partida = false
		Juego.elegir_dificultad(dif)
		m = load("res://escenas/mundo.tscn").instantiate()
		m.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(m)
		m.hud.set_process(false)
		base = m.mapa.inicio
		print("Partida %d" % (i + 1))
		await jugar()
		get_tree().paused = false
		m.queue_free()
		await get_tree().process_frame
	Juego.borrar_partida(); Juego.records = {}; Juego.dificultad = "media"; Juego.sonido_activo = true; Juego.guardar_ajustes()
	get_tree().quit()


func cuenta(id: String) -> int:
	var n := 0
	for e: Estructura in m.estructuras.values():
		if e.datos.id == id: n += 1
	return n


func jugar() -> void:
	var j := m.jugador
	a = AStarGrid2D.new()
	a.region = Rect2i(Vector2i.ZERO, m.tamano)
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	a.update()
	for y in m.tamano.y:
		for x in m.tamano.x:
			var c := Vector2i(x, y)
			if m.rutas["caminante"].is_point_solid(c): a.set_point_solid(c)
	var ultima := -1
	while true:
		await get_tree().physics_frame
		if j.muerto:
			print("  murió en la noche/día %d, fase %d, hambre %d" % [m.ciclo.numero, m.ciclo.fase, j.hambre])
			return
		if m.ciclo.fase != ultima:
			ultima = m.ciclo.fase
			if ultima == Ciclo.Fase.NOCHE:
				print("  noche %d: vida %d hambre %d inv %s muros %d trampas %d" % [m.ciclo.numero, j.vida, j.hambre, m.inventario, cuenta("muro"), cuenta("trampa")])
			if ultima == Ciclo.Fase.AMANECER:
				print("    superada: vida %d, eliminados %d, perdidas %d, %s %s" % [j.vida, m.muertos_noche, m.piezas_perdidas, j.armas.map(func(x: Dictionary) -> String: return "%s %d" % [x.id, x.usos]), j.aguas])
				if m.ciclo.numero >= 15:
					print("  llegó a 15 noches"); return
				m.hud.cerrar_ventana()
				m.ciclo.avanzar()
		pensar(j)
		if detalle and m.es_noche() and m.ciclo.numero >= 4 and Engine.get_physics_frames() % 120 == 0:
			var t := m.zombies.filter(func(z: Zombie) -> bool: return z.vivo() and z.datos.jefe)
			print("      %.0f s: vida %d, titán %s, cerca %d, muros %d, %s %s" % [m.ciclo.tiempo, j.vida, "%d a %d px" % [t[0].vida, t[0].position.distance_to(j.position)] if t else "-", m.combate._cerca(j.position, 60.0).size(), cuenta("muro"), j.arma_actual().id, m.combate._cerca(j.position, 75.0).map(func(z: Zombie) -> String: return "%s@%d%s" % [z.datos.id, z.position.distance_to(j.position), "!" if m.combate.hay_linea(z.position, j.position) else ""])])


func pensar(j: Jugador) -> void:
	j.quiere_interactuar = false
	j.quiere_atacar = false
	if j.hambre < 55.0 or (j.vida < 60.0 and j._curacion <= 0.0 and j.hambre < 95.0):
		if m.inventario.comida > 0: j.comer()
	# Con zombies cerca usa lo mejor que traiga; el bate si están solos.
	var rivales := m.combate._cerca(j.position, 90.0).size()
	if m.zombies.any(func(z: Zombie) -> bool: return z.vivo() and z.datos.jefe and z.position.distance_to(j.position) < 140.0): rivales += 2
	var mejor_arma := 0
	for i in j.armas.size():
		if rivales >= 2 and (mejor_arma == 0 or m.armas[j.armas[i].id].rareza > m.armas[j.armas[mejor_arma - 1].id].rareza):
			mejor_arma = i + 1
	if mejor_arma != j.activa: j.elegir_arma(mejor_arma)
	if m.combate.blanco(j, j.arma_actual()): j.quiere_atacar = true
	for r in ["bate_clavos", "mochila"]:
		if m.hay_banco() and m.jugador.position.distance_to(Mundo.centro(base)) < 40.0: m.fabricar(m.recetas[r])
	var cerca := m.a_celda(j.position) == base
	if m.ciclo.fase != Ciclo.Fase.DIA or (m.ciclo.avance() > 0.85):
		ir(j, base)
		if cerca and not j.quiere_atacar:
			construir_base(j)
			var o := m.objetivo()
			if not o.is_empty() and o[0] == "reparar": j.quiere_interactuar = true
		return
	if j.quiere_atacar:
		j.mover = Vector2.ZERO
		return
	if buscar_armas and m.estructuras.size() > 16 and m.inventario.comida >= 4 and j.hambre > 40.0 and _buscar_escondite(j):
		return
	if faltante() != null and m.tiene(faltante()[0].costo):
		ir(j, base)
		if cerca: construir_base(j)
		return
	# Recolectar lo que más falta.
	var rec := "madera"
	if m.inventario.comida < 4: rec = "comida"
	elif m.inventario.madera >= 20 or (m.estructuras.size() > 12 and m.inventario.chatarra < 8 and m.inventario.madera > 6): rec = "chatarra"
	if m.inventario[rec] >= m.capacidad(): rec = "madera" if m.inventario.madera < m.capacidad() else "comida"
	var mejor := _mas_cercano(j, rec)
	if mejor == null:
		ir(j, base); return
	var o2 := m.objetivo()
	if not o2.is_empty() and o2[0] == "recolectar" and o2[1].datos.recurso == rec and m.inventario[rec] < m.capacidad():
		j.mover = Vector2.ZERO
		j.quiere_interactuar = true
	else:
		ir(j, mejor.celda)


func plan() -> Array:
	var l := [[m.piezas["fogata"], base + Vector2i(1, 1)]]
	for y in range(-2, 3):
		for x in range(-2, 3):
			if maxi(absi(x), absi(y)) == 2:
				l.append([m.piezas["puerta" if x == 0 and y == 2 else "muro"], base + Vector2i(x, y)])
	l.insert(9, [m.piezas["banco"], base + Vector2i(-1, -1)])
	for p in [Vector2i(0, 3), Vector2i(-3, 0), Vector2i(3, 0), Vector2i(0, -3), Vector2i(-1, 3), Vector2i(1, 3)]:
		l.append([m.piezas["trampa"], base + p])
	return l


func faltante() -> Variant:
	for p in plan():
		if not m.estructuras.has(p[1]): return p
	return null


func construir_base(j: Jugador) -> void:
	_espera_obra -= 1.0 / 60.0
	if _espera_obra > 0.0:
		return
	for p in plan():
		if not m.estructuras.has(p[1]) and m.construir(p[0], p[1]):
			if m.es_noche():
				_espera_obra = 1.0 # Una persona no repone piezas al instante
				return


var _cam: Array[Vector2i] = []
var _cam_meta := Vector2i(-1, -1)
var _cam_hasta := 0.0
func ir(j: Jugador, c: Vector2i) -> void:
	var yo := m.a_celda(j.position)
	if yo == c:
		var d := Mundo.centro(c) - j.position
		j.mover = d / 8.0 if d.length() > 2.0 else Vector2.ZERO
		return
	# El mapa es grande: el camino se reutiliza mientras siga pasando por aquí.
	_cam_hasta -= 1.0 / 60.0
	var k := _cam.find(yo)
	if _cam_meta != c or _cam_hasta <= 0.0 or k < 0:
		for e: Estructura in m.estructuras.values():
			a.set_point_solid(e.celda, e.datos.bloquea and not e.datos.es_puerta)
		_cam = a.get_id_path(yo, c, true)
		_cam_meta = c
		_cam_hasta = 1.5
		k = 0
	var cam := _cam.slice(k)
	if cam.size() < 2:
		j.mover = j.position.direction_to(Mundo.centro(c))
		return
	var alinear := Mundo.centro(yo) - j.position
	var s := Mundo.centro(cam[1])
	var paso := j.position.direction_to(s)
	# Centrarse en la casilla antes de doblar.
	var eje := Vector2(cam[1] - yo)
	var fuera := alinear - alinear.project(eje)
	j.mover = (paso + fuera * 0.3).normalized() if fuera.length() > 2.0 else paso


var _meta_guardada: PuntoRecurso
var _meta_hasta := 0.0
## El más cercano caminando, no en línea recta: hay río y paredes.
func _mas_cercano(j: Jugador, rec: String) -> PuntoRecurso:
	_meta_hasta -= 1.0 / 60.0
	if _meta_hasta > 0.0 and is_instance_valid(_meta_guardada) and _meta_guardada.queda > 0 and _meta_guardada.datos.recurso == rec:
		return _meta_guardada
	var lista := []
	for r: PuntoRecurso in m.recursos.values():
		if r.datos.recurso == rec and r.queda > 0: lista.append([r.position.distance_to(j.position), r])
	lista.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var mejor: PuntoRecurso = null
	var largo := 9999
	for p in lista.slice(0, 10):
		var camino := a.get_id_path(m.a_celda(j.position), p[1].celda, true)
		if camino.is_empty() or Vector2(camino[-1]).distance_to(Vector2(p[1].celda)) > 1.6: continue
		if camino.size() < largo:
			largo = camino.size(); mejor = p[1]
	_meta_guardada = mejor
	_meta_hasta = 3.0
	return mejor


var _presa: Hallazgo
var _hartazgo := 0.0
## Va por el escondite o carrito más cercano que sirva. Devuelve false si no hay a dónde ir.
func _buscar_escondite(j: Jugador) -> bool:
	_hartazgo -= 1.0 / 60.0
	if not is_instance_valid(_presa) or _presa.is_queued_for_deletion() or not _sirve(j, _presa) or _hartazgo <= 0.0:
		_presa = null
		_hartazgo = 25.0
		var largo := 70
		for h: Hallazgo in m.hallazgos.lista.values():
			if not _sirve(j, h): continue
			var c := a.get_id_path(m.a_celda(j.position), h.celda, true)
			if not c.is_empty() and c[-1] == h.celda and c.size() < largo:
				largo = c.size(); _presa = h
	if _presa == null:
		return false
	if _presa.position.distance_to(j.position) < 18.0:
		j.mover = Vector2.ZERO
		if j._pausa_accion <= 0.0:
			j._pausa_accion = 0.5
			m.interactuar()
	else:
		ir(j, _presa.celda)
	return true


func _sirve(j: Jugador, h: Hallazgo) -> bool:
	if h.tipo == "carrito": return m.hallazgos.motivo_no_comprar(j, h) == ""
	if not h.abierto: return true
	if h.arma() == null: return false
	return j.armas.size() < 2
