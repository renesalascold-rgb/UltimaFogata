class_name Mascotas extends Node
## Cuándo sueltan mascota los zombies y qué hace cada poder. El daño se resuelve en el anfitrión;
## las funciones static las comparten el dibujo (mascota.gd) y el daño, para que coincidan.

const ALCANCE_GATO := 210.0

@export var una_en := 1000 ## Cada zombie eliminado tiene 1 oportunidad entre tantas
@export var garantia := 1000 ## Y si la suerte no ayuda, sale al llegar a esta cuenta

var mundo: Mundo
var _nodos := {} ## Jugador → Mascota
var _poderes: Array[Dictionary] = []


# --- Cuándo aparecen ---------------------------------------------------------------

func zombie_eliminado(pos: Vector2) -> void:
	Juego.sin_mascota += 1
	if randi() % una_en == 0 or Juego.sin_mascota >= garantia:
		soltar(pos)


## Cuántos zombies faltan, como máximo, para la siguiente.
func faltan() -> int:
	return maxi(garantia - Juego.sin_mascota, 1)


func soltar(pos: Vector2, cual := "") -> Hallazgo:
	if cual == "":
		cual = mundo.mascotas_datos.keys().pick_random()
	var base := mundo.a_celda(pos)
	for radio in 8:
		for y in range(-radio, radio + 1):
			for x in range(-radio, radio + 1):
				var c := base + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == radio and mundo.hallazgos._libre(c):
					Juego.sin_mascota = 0
					Juego.guardar_ajustes()
					var h := mundo.hallazgos.poner("mascota", c, { "c": "mascota", "id": cual }, mundo.ciclo.numero, true)
					mundo.hallazgos._anunciar("¡Se le cayó algo!", mundo.mascotas_datos[cual].pista)
					return h
	return null


# --- Nodo que sigue al jugador -------------------------------------------------------

func actualizar(j: Jugador) -> void:
	var id: String = j.mascota.get("id", "")
	var n: Mascota = _nodos.get(j)
	if n and (not is_instance_valid(n) or n.datos.id != id):
		if is_instance_valid(n):
			n.queue_free()
		_nodos.erase(j)
		n = null
	if n == null and mundo.mascotas_datos.has(id):
		n = Mascota.crear(mundo, j, mundo.mascotas_datos[id])
		_nodos[j] = n
		mundo.entidades.add_child(n)


func quitar(j: Jugador) -> void:
	if _nodos.has(j) and is_instance_valid(_nodos[j]):
		_nodos[j].queue_free()
	_nodos.erase(j)


func nodo(j: Jugador) -> Mascota:
	return _nodos.get(j)


# --- Poderes -------------------------------------------------------------------------

## El anfitrión acepta el uso, prepara los blancos y avisa a todos.
func usar(j: Jugador) -> void:
	if j.mascota.is_empty() or j.pausa_mascota > 0.0 or int(j.mascota.usos) <= 0:
		return
	var d: DatosMascota = mundo.mascotas_datos[j.mascota.id]
	j.mascota.usos = int(j.mascota.usos) - 1
	var cerca := mundo.combate._cerca(j.position, 170.0)
	cerca.shuffle()
	var ang := j._dir.angle()
	if not cerca.is_empty():
		ang = j.position.direction_to(cerca[0].position).angle()
	var pts := PackedVector2Array()
	match d.id:
		"gallina":
			for i in 8:
				pts.append(cerca[i].position if i < cerca.size() else j.position + Vector2.from_angle(TAU * i / 8.0) * 60.0)
		"paloma":
			for i in 15:
				pts.append(cerca[i].position if i < cerca.size() else j.position + Vector2(randf_range(-120, 120), randf_range(-70, 70)))
		"burro":
			ang = 0.0 if cos(ang) >= 0.0 else PI # Siempre de lado a lado, que se luzca
	_poderes.append({ "id": d.id, "j": j, "t": 0.0, "dura": d.dura, "pts": pts, "ang": ang, "origen": j.position, "hechos": 0, "ultimo": ang })
	ver_poder(j, d.id, pts, ang)
	Canal.mascota_poder(j.id, d.id, pts, ang)
	j.avisar_equipo()


## En todos los aparatos: animación, espera del botón y escudo.
func ver_poder(j: Jugador, id: String, pts: PackedVector2Array, ang: float) -> void:
	var d: DatosMascota = mundo.mascotas_datos.get(id)
	if d == null:
		return
	j.pausa_mascota = d.espera
	if nodo(j):
		nodo(j).poder(pts, ang)
	if id == "ajolote":
		for otro: Jugador in mundo.jugadores.values():
			otro.escudo = maxf(otro.escudo, 6.0)


func _physics_process(delta: float) -> void:
	if mundo == null or not mundo.es_servidor:
		return
	for p in _poderes.duplicate():
		p.t += delta
		if is_instance_valid(p.j):
			mundo.autor = p.j
			_aplicar(p)
			mundo.autor = null
		if p.t >= p.dura:
			_poderes.erase(p)
			if is_instance_valid(p.j) and int(p.j.mascota.get("usos", 1)) <= 0:
				_despedir(p.j)


## Daño que crece con las noches y la dificultad, para que siempre se sienta poderosa.
func _dano(base: int) -> int:
	return mundo.ciclo.vida_de(base)


func _aplicar(p: Dictionary) -> void:
	var j: Jugador = p.j
	match p.id:
		"gato":
			var ahora := angulo_gato(p.ang, p.t / p.dura)
			for z in mundo.combate._cerca(j.position, ALCANCE_GATO):
				var a := (z.position - j.position).angle()
				# Lo que barrió desde el cuadro anterior, más el ancho del rayo.
				if angle_difference(p.ultimo, a) > -0.06 and angle_difference(a, ahora) > -0.06 and absf(angle_difference(ahora, a)) < 0.6:
					z.quemar(2.0)
					z.recibir_dano(_dano(34), Vector2.from_angle(a) * 90.0)
			p.ultimo = ahora
		"perro":
			while p.hechos < 3 and p.t >= p.hechos * 0.4:
				p.hechos += 1
				for z in mundo.combate._cerca(j.position, 150.0):
					z.paralizar(3.0)
					z.recibir_dano(_dano(6), j.position.direction_to(z.position) * 330.0)
		"gallina":
			while p.hechos < p.pts.size() and p.t >= hora_huevo(p.hechos):
				_explotar(p.pts[p.hechos], 38.0, 40, 160.0)
				p.hechos += 1
		"paloma":
			while p.hechos < p.pts.size() and p.t >= hora_plasta(p.hechos):
				_explotar(p.pts[p.hechos], 28.0, 40, 40.0)
				p.hechos += 1
		"ajolote":
			if p.hechos == 0 and p.t >= 0.3:
				p.hechos = 1
				for otro: Jugador in mundo.jugadores.values():
					if otro.estado == Jugador.Estado.CAIDO:
						otro.levantar(60.0)
					if not otro.muerto:
						otro.vida = otro.tope_vida()
						otro.hambre = maxf(otro.hambre, 60.0)
				for e: Estructura in mundo.estructuras.values():
					if e.position.distance_to(j.position) < 220.0:
						e.restaurar()
				for z in mundo.combate._cerca(j.position, 120.0):
					z.recibir_dano(_dano(8), j.position.direction_to(z.position) * 260.0)
		"burro":
			var b := lugar_burro(p.origen, p.ang, p.t / p.dura)
			for z in mundo.combate._cerca(b, 24.0):
				z.recibir_dano(_dano(34), (b.direction_to(z.position) + Vector2.UP).normalized() * 320.0)
		"tortuga":
			if p.hechos == 0:
				p.hechos = 1
				for z in mundo.zombies:
					if z.vivo():
						z.paralizar(7.0)


func _explotar(pos: Vector2, radio: float, dano: int, empuje: float) -> void:
	for z in mundo.combate._cerca(pos, radio):
		z.recibir_dano(_dano(dano), pos.direction_to(z.position) * empuje)


# --- Trayectorias compartidas ----------------------------------------------------------

## Vuelta completa y un poco más.
static func angulo_gato(inicio: float, avance: float) -> float:
	return inicio - 0.3 + (TAU + 0.6) * clampf(avance, 0.0, 1.0)


static func hora_huevo(i: int) -> float:
	return 0.7 + 0.22 * i


static func hora_plasta(i: int) -> float:
	return 0.42 + 0.14 * i


## Sale, va hasta un lado, cruza hasta el otro y regresa.
static func lugar_burro(origen: Vector2, ang: float, avance: float) -> Vector2:
	var u := clampf(avance, 0.0, 1.0) * 4.0
	var x := u if u <= 1.0 else (2.0 - u if u <= 3.0 else u - 4.0)
	return origen + Vector2.from_angle(ang) * x * 165.0


# --- Despedida -------------------------------------------------------------------------

func _despedir(j: Jugador) -> void:
	var id: String = j.mascota.id
	var pos := nodo(j).position if nodo(j) else j.position
	j.mascota = {}
	if id == "paloma" and mundo.inventario.comida > 0:
		mundo.pagar({ "comida": 1 }) # Se lleva una lata
	j.avisar_equipo()
	ver_adios(id, pos)
	Canal.mascota_adios(id, pos)


func ver_adios(id: String, pos: Vector2) -> void:
	if mundo.mascotas_datos.has(id):
		mundo.techos.add_sibling(AdiosMascota.crear(mundo, mundo.mascotas_datos[id], pos))
