class_name Mundo extends Node2D
## Une todo: mapa, construcción, rutas de los zombies, hordas y guardado.
## En LAN el anfitrión lleva la partida real (es_servidor) y los demás, una copia.

signal inventario_cambiado

const T := 16
const ESCENA_JUGADOR := preload("res://escenas/jugador.tscn")
const ESCENA_ZOMBIE := preload("res://escenas/zombie.tscn")
const ESCENA_ESTRUCTURA := preload("res://escenas/estructura.tscn")
const ESCENA_RECURSO := preload("res://escenas/punto_recurso.tscn")
const ALCANCE_CONSTRUIR := 5.5 ## Casillas
const RUTAS_POR_CUADRO := 4
const FOTOS_POR_SEGUNDO := 15.0
@export var mochila := 20 ## Tope de cada recurso
@export var mochila_grande := 35
@export var mochila_por_companero := 10 ## El almacén es del grupo: crece con cada jugador

var es_servidor := true
var sincronizado := true ## En los clientes, ya llegó la partida del anfitrión
var jugadores := {} ## id → Jugador
var jugador: Jugador ## El de este aparato
var inventario := { "madera": 0, "chatarra": 0, "comida": 0 } ## De todo el grupo
var mejoras := {} ## Recetas fabricadas, también de todos
var piezas := {}
var tipos_zombie := {}
var tipos_recurso := {}
var recetas := {}
var armas := {}
var aguas := {}
var mascotas_datos := {}
static var SIN_SOMBRA := _sin_sombra()
var dificultad: DatosDificultad
var equipos := {} ## Armas y aguas de quien se fue, por nombre, por si vuelve
var mapa: Mapa
var tamano := Vector2i.ZERO ## Del mapa, en casillas
var accesos: Array[int] = [] ## Por dónde llega la horda esta noche (índices de mapa.accesos)
var zonas_vistas := {} ## Índices de zonas que el grupo ya pisó
var estructuras := {} ## Vector2i → Estructura
var recursos := {} ## Vector2i → PuntoRecurso
var zombies: Array[Zombie] = []
var rutas := {} ## id del tipo de zombie → AStarGrid2D
var muertos_noche := 0
var muertos_total := 0
var piezas_perdidas := 0
var solidos := PackedByteArray() ## Por casilla: 0 libre, 1 pared u objeto, 2 pieza que bloquea
var vivos := 0 ## Zombies vivos, contados junto con la malla
var _malla := {} ## Casilla → zombies que están ahí; se rehace varias veces por segundo
var _cola_rutas: Array[Zombie] = []
var _en_cola := {}
var _pendientes: Array[int] = [] ## Zombies por oleada que faltan por salir
var _por_salir := 0
var _pausa_salida := 0.0
var _sacudida := 0.0
var _adornos := {} ## Casillas con farolas, bancas, lápidas...
var _farolas: Array[PointLight2D] = []
var _zona_actual := -2
var _pausa_zona := 0.0
var _noche_limpia := 0.0
var _vidas_nuevas := {} ## Estructuras con daño por avisar
var _pausa_vidas := 0.0
var _pausa_foto := 0.0
var _listos_dia := {}
var _terminada := false

@onready var suelo: TileMapLayer = $Suelo
@onready var detalles: TileMapLayer = $Detalles
@onready var techos: Node2D = $Techos
@onready var a_ras: Node2D = $ARas
@onready var entidades: Node2D = $Entidades
@onready var efectos: Node2D = $Efectos
@onready var oscuridad: CanvasModulate = $Oscuridad
@onready var ciclo: Ciclo = $Ciclo
@onready var camara: Camera2D = Camera2D.new()
@onready var hud: Hud = $Hud
@onready var combate: Combate = $Combate
@onready var hallazgos: Hallazgos = $Hallazgos
@onready var mascotas: Mascotas = $Mascotas


static func a_celda(p: Vector2) -> Vector2i:
	return Vector2i((p / T).floor())


static func centro(c: Vector2i) -> Vector2:
	return Vector2(c) * T + Vector2(T, T) / 2.0


func _ready() -> void:
	piezas = Juego.cargar_datos("res://datos/piezas")
	tipos_zombie = Juego.cargar_datos("res://datos/zombies")
	tipos_recurso = Juego.cargar_datos("res://datos/recursos")
	recetas = Juego.cargar_datos("res://datos/recetas")
	armas = Juego.cargar_datos("res://datos/armas")
	aguas = Juego.cargar_datos("res://datos/aguas")
	dificultad = Juego.dificultades[Juego.dificultad]
	ciclo.dificultad = dificultad
	combate.mundo = self
	hallazgos.mundo = self
	mascotas_datos = Juego.cargar_datos("res://datos/mascotas")
	mascotas.mundo = self
	es_servidor = Red.soy_anfitrion()
	sincronizado = es_servidor
	ciclo.replica = not es_servidor
	Canal.mundo = self
	Canal.ultimo_paquete = Time.get_ticks_msec()
	Red.conexion_perdida.connect(_al_perder_conexion)
	ciclo.fase_cambiada.connect(_al_cambiar_fase)
	_crear_mapa()
	for i in ciclo.tope_zombies + 10:
		var z: Zombie = ESCENA_ZOMBIE.instantiate()
		z.mundo = self
		z.indice = i
		entidades.add_child(z)
		z.apagar()
		zombies.append(z)
	var guardada := Juego.leer_partida() if es_servidor and Juego.cargar_partida else {}
	var yo := Red.mi_id()
	crear_jugador(yo, _ficha(yo, centro(mapa.inicio)))
	camara.make_current()
	if not guardada.is_empty():
		_restaurar(guardada)
		jugador.position = Vector2(guardada.x, guardada.y)
		jugador.vida = guardada.vida
		jugador.hambre = guardada.hambre
		jugador.imponer_equipo(equipos.get("anfitrion", {}))
	hud.iniciar(self)
	if es_servidor:
		_zombies_sueltos()
		if guardada.is_empty():
			hallazgos.amanecer(1)
		if Juego.regalo:
			Juego.regalo = false
			mascotas.soltar(jugador.position + Vector2(24, 0))
		# Los que cargaron más rápido que el anfitrión.
		for id in Red.listos:
			entra(id)
	else:
		Red.avisar_listo()


## Cliente: el anfitrión se fue. Todo queda quieto detrás del aviso.
func _al_perder_conexion() -> void:
	hud.mostrar_desconexion()


func _exit_tree() -> void:
	if Canal.mundo == self:
		Canal.mundo = null


# --- Jugadores --------------------------------------------------------------

func _ficha(id: int, pos: Vector2) -> Dictionary:
	var datos: Dictionary = Red.jugadores.get(id, { "nombre": Juego.nombre, "color": 0 })
	var f := { "nombre": datos.nombre, "color": datos.color, "pos": pos, "equipo": {} }
	if jugadores.has(id):
		f.equipo = jugadores[id].equipo()
	return f


func crear_jugador(id: int, ficha: Dictionary) -> Jugador:
	if jugadores.has(id):
		return jugadores[id]
	var j: Jugador = ESCENA_JUGADOR.instantiate()
	j.mundo = self
	j.id = id
	j.name = "Jugador%d" % id
	j.nombre = ficha.nombre
	j.color = ficha.color
	j.position = ficha.pos
	j.es_local = id == Red.mi_id()
	jugadores[id] = j
	entidades.add_child(j)
	if j.es_local:
		jugador = j
		j.add_child(camara)
	ciclo.jugadores = jugadores.size()
	inventario_cambiado.emit()
	return j


func quitar_jugador(id: int) -> void:
	var j: Jugador = jugadores.get(id)
	if j == null or j.es_local:
		return
	jugadores.erase(id)
	ciclo.jugadores = jugadores.size()
	if sincronizado:
		hud.aviso("%s se fue" % j.nombre)
	mascotas.quitar(j)
	j.queue_free()
	inventario_cambiado.emit()


## Anfitrión: un cliente ya cargó el mapa.
func entra(id: int) -> void:
	var j := crear_jugador(id, _ficha(id, _lugar_libre()))
	j.imponer_equipo(equipos.get(j.nombre, {}))
	if _terminada:
		j.estado = Jugador.Estado.FUERA
	var d := _empaquetar()
	d["fase"] = ciclo.fase
	d["tiempo"] = ciclo.tiempo
	d["jugadores"] = {}
	for otro in jugadores:
		d.jugadores[otro] = _ficha(otro, jugadores[otro].position)
	Canal.mandar_estado(id, d)
	Canal.entra(id, d.jugadores[id])
	hud.aviso("Llegó %s" % j.nombre)


## Anfitrión: alguien se desconectó.
func sale(id: int) -> void:
	if jugadores.has(id):
		equipos[jugadores[id].nombre] = jugadores[id].equipo().duplicate(true)
	quitar_jugador(id)
	Canal.sale(id)
	revisar_derrota()
	_revisar_listos()


## Cliente: llega la partida completa.
func recibir_estado(d: Dictionary) -> void:
	_restaurar(d)
	for id in d.jugadores:
		var j := crear_jugador(id, d.jugadores[id])
		j.fijar_posicion(d.jugadores[id].pos)
		j.imponer_equipo(d.jugadores[id].equipo)
	ciclo.imponer(int(d.numero), int(d.fase), d.tiempo, false)
	sincronizado = true
	hud.al_sincronizar()


func _lugar_libre() -> Vector2:
	var base := a_celda(jugador.position)
	for radio in range(1, 6):
		for y in range(-radio, radio + 1):
			for x in range(-radio, radio + 1):
				var c := base + Vector2i(x, y)
				if Rect2i(Vector2i.ZERO, tamano).has_point(c) and not rutas["caminante"].is_point_solid(c) and not estructuras.has(c):
					var ocupada := false
					for j: Jugador in jugadores.values():
						ocupada = ocupada or a_celda(j.position) == c
					if not ocupada:
						return centro(c)
	return jugador.position


func activos() -> Array[Jugador]:
	var res: Array[Jugador] = []
	for j: Jugador in jugadores.values():
		if not j.muerto:
			res.append(j)
	return res


func presa_cercana(p: Vector2) -> Jugador:
	var mejor: Jugador = null
	for j in activos():
		if mejor == null or j.position.distance_squared_to(p) < mejor.position.distance_squared_to(p):
			mejor = j
	return mejor


# --- Almacén del grupo ------------------------------------------------------

func capacidad() -> int:
	return (mochila_grande if mejoras.has("mochila") else mochila) + mochila_por_companero * (jugadores.size() - 1)


func tiene(costo: Dictionary) -> bool:
	for k in costo:
		if inventario[k] < costo[k]:
			return false
	return true


func pagar(costo: Dictionary) -> void:
	for k in costo:
		inventario[k] -= int(costo[k])
	_avisar_almacen()


## Guarda lo que quepa y devuelve cuánto entró.
func recibir(recurso: String, cantidad: int) -> int:
	var cabe := maxi(mini(cantidad, capacidad() - int(inventario[recurso])), 0)
	if cabe > 0:
		inventario[recurso] += cabe
		_avisar_almacen()
	return cabe


func _avisar_almacen() -> void:
	inventario_cambiado.emit()
	Canal.almacen(inventario, mejoras.keys())


func imponer_almacen(nuevo: Dictionary, lista: Array) -> void:
	for k in inventario:
		inventario[k] = int(nuevo.get(k, 0))
	for m in lista:
		if not mejoras.has(m):
			mejoras[m] = true
			if sincronizado and recetas.has(m):
				hud.aviso(recetas[m].nombre)
	for j: Jugador in jugadores.values():
		j.actualizar_arma()
	inventario_cambiado.emit()


# --- Mapa -------------------------------------------------------------------

func _crear_mapa() -> void:
	mapa = Mapa.new("res://datos/mapa.txt")
	tamano = mapa.tamano
	solidos.resize(tamano.x * tamano.y)
	for id in tipos_zombie:
		var a := AStarGrid2D.new()
		a.region = Rect2i(Vector2i.ZERO, tamano)
		a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		a.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		a.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		a.update()
		rutas[id] = a
	var por_letra := {}
	for r: Resource in tipos_recurso.values() + Juego.cargar_datos("res://datos/adornos").values():
		por_letra[r.letra] = r
	for y in tamano.y:
		for x in tamano.x:
			var c := Vector2i(x, y)
			suelo.set_cell(c, 0, mapa.casilla(c))
			if mapa.es_solido(c):
				_marcar_solido(c)
			var borde_c := mapa.borde(c)
			var letra := mapa.objetos[y][x]
			if borde_c.x >= 0:
				detalles.set_cell(c, 1, borde_c)
			elif Mapa.DETALLES.has(letra):
				detalles.set_cell(c, 0, Mapa.DETALLES[letra])
			var cosa: Resource = por_letra.get(letra)
			if cosa is DatosRecurso:
				_poner_recurso(cosa, c)
			elif cosa is DatosAdorno:
				_poner_adorno(cosa, c)
	for e in mapa.edificios:
		techos.add_child(Techo.crear(e, mapa))
	# Paredes invisibles alrededor del mapa.
	var borde := $Borde as StaticBody2D
	var tam := Vector2(tamano * T)
	for datos in [[Vector2.DOWN, 0.0], [Vector2.RIGHT, 0.0], [Vector2.UP, -tam.y], [Vector2.LEFT, -tam.x]]:
		var f := CollisionShape2D.new()
		var plano := WorldBoundaryShape2D.new()
		plano.normal = datos[0]
		plano.distance = datos[1]
		f.shape = plano
		borde.add_child(f)
	camara.limit_left = 0
	camara.limit_top = 0
	camara.limit_right = int(tam.x)
	camara.limit_bottom = int(tam.y)


## Rápido a propósito: los zombies lo llaman miles de veces por segundo.
func solido_en(x: float, y: float) -> bool:
	var cx := int(x) >> 4
	var cy := int(y) >> 4
	if x < 0.0 or y < 0.0 or cx >= tamano.x or cy >= tamano.y:
		return true
	return solidos[cy * tamano.x + cx] != 0


func _marcar_solido(c: Vector2i) -> void:
	if not mapa.dentro(c):
		return
	solidos[c.y * tamano.x + c.x] = 1
	for a: AStarGrid2D in rutas.values():
		a.set_point_solid(c)


func _poner_recurso(tipo: DatosRecurso, c: Vector2i) -> void:
	var r: PuntoRecurso = ESCENA_RECURSO.instantiate()
	r.preparar(tipo, c)
	r.position = centro(c) + Vector2((tipo.ancho - 1) * T / 2.0, 0)
	entidades.add_child(r)
	for i in tipo.ancho:
		recursos[c + Vector2i(i, 0)] = r
		if tipo.solido:
			_marcar_solido(c + Vector2i(i, 0))


func _poner_adorno(tipo: DatosAdorno, c: Vector2i) -> void:
	var cuerpo := StaticBody2D.new()
	cuerpo.collision_layer = 1
	cuerpo.collision_mask = 0
	var tam := Vector2(tipo.ancho, tipo.alto) * T
	cuerpo.position = Vector2(c) * T + tam / 2.0
	var forma := CollisionShape2D.new()
	var caja := RectangleShape2D.new()
	caja.size = tam - Vector2(4, 4)
	forma.shape = caja
	cuerpo.add_child(forma)
	var dibujo := Sprite2D.new()
	dibujo.texture = tipo.textura
	dibujo.offset.y = tam.y / 2.0 - tipo.textura.get_height() / 2.0
	cuerpo.add_child(dibujo)
	if tipo.luz > 0.0:
		var l := PointLight2D.new()
		l.texture = preload("res://arte/luz.png")
		l.texture_scale = tipo.luz
		l.color = Color(1.0, 0.85, 0.55)
		l.energy = 0.0
		l.visible = false
		cuerpo.add_child(l)
		_farolas.append(l)
	entidades.add_child(cuerpo)
	for y in tipo.alto:
		for x in tipo.ancho:
			_adornos[c + Vector2i(x, y)] = true
			_marcar_solido(c + Vector2i(x, y))


func _es_pared(c: Vector2i) -> bool:
	return mapa.es_solido(c) or _adornos.has(c)


# --- Construcción -----------------------------------------------------------

## Texto con el motivo por el que no se puede construir, o "" si se puede.
func motivo_no_construir(pieza: DatosPieza, c: Vector2i, quien: Jugador = jugador) -> String:
	if pieza.pide_banco and not hay_banco():
		return "Primero haz un banco"
	if not tiene(pieza.costo):
		return "Te faltan materiales"
	if not Rect2i(Vector2i.ZERO, tamano).has_point(c) or _es_pared(c) or recursos.has(c) or estructuras.has(c) or hallazgos.en(c):
		return "Casilla ocupada"
	if centro(c).distance_to(quien.position) > ALCANCE_CONSTRUIR * T:
		return "Muy lejos"
	if pieza.bloquea:
		if not pieza.es_puerta:
			for j: Jugador in jugadores.values():
				if Rect2(Vector2(c) * T, Vector2(T, T)).grow(3.0).has_point(j.position):
					return "Estás parado ahí" if j == quien else "%s está ahí" % j.nombre
		for z in zombies:
			if z.vivo() and a_celda(z.position) == c:
				return "Hay un zombie ahí"
	return ""


func construir(pieza: DatosPieza, c: Vector2i) -> bool:
	if motivo_no_construir(pieza, c) != "":
		return false
	Canal.pedir("construir", [pieza.id, c])
	return true


func poner_estructura(pieza: DatosPieza, c: Vector2i, vida := -1) -> Estructura:
	if estructuras.has(c):
		quitar_estructura(estructuras[c])
	var e: Estructura = ESCENA_ESTRUCTURA.instantiate()
	e.preparar(pieza, c)
	if vida > 0:
		e.vida = mini(vida, pieza.vida)
	e.position = centro(c)
	(entidades if pieza.bloquea else a_ras).add_child(e)
	if es_servidor:
		e.destruida.connect(_al_destruir)
		e.vida_cambiada.connect(func(x: Estructura) -> void: _vidas_nuevas[x.celda] = x)
		Canal.pieza_puesta(pieza.id, c, e.vida)
	estructuras[c] = e
	_actualizar_peso(c)
	return e


## Quita una pieza y devuelve la mitad de lo que costó.
func demoler(c: Vector2i) -> bool:
	if not _puede_demoler(c, jugador):
		return false
	Canal.pedir("demoler", [c])
	return true


func _puede_demoler(c: Vector2i, quien: Jugador) -> bool:
	return estructuras.has(c) and estructuras[c].position.distance_to(quien.position) <= ALCANCE_CONSTRUIR * T


func _al_destruir(e: Estructura) -> void:
	piezas_perdidas += 1
	sacudir(2.0)
	Canal.pieza_quitada(e.celda, true)
	quitar_estructura(e)


func quitar_estructura(e: Estructura) -> void:
	estructuras.erase(e.celda)
	_vidas_nuevas.erase(e.celda)
	_actualizar_peso(e.celda)
	e.queue_free()


## Los muros no son sólidos para las rutas: cuestan más. Así el zombie rodea
## si hay un hueco cerca y, si no lo hay, ataca lo que le estorba.
func _actualizar_peso(c: Vector2i) -> void:
	var e: Estructura = estructuras.get(c)
	solidos[c.y * tamano.x + c.x] = 2 if e and e.datos.bloquea else 0
	for id in rutas:
		var peso := 1.0
		if e and e.datos.bloquea:
			peso = (tipos_zombie[id] as DatosZombie).costo_muro
		(rutas[id] as AStarGrid2D).set_point_weight_scale(c, peso)


func estructura_bloquea(c: Vector2i) -> Estructura:
	var e: Estructura = estructuras.get(c)
	return e if e and e.datos.bloquea else null


func hay_banco() -> bool:
	for e: Estructura in estructuras.values():
		if e.datos.es_banco:
			return true
	return false


func fogata_cercana(p: Vector2, radio: float) -> Estructura:
	var mejor: Estructura = null
	for e: Estructura in estructuras.values():
		if e.datos.luz > 0.0 and e.position.distance_to(p) < radio:
			radio = e.position.distance_to(p)
			mejor = e
	return mejor


# --- Interacción ------------------------------------------------------------

## Lo que el botón Interactuar usaría ahora: [tipo, objeto] o [].
## tipo: "levantar", "abrir", "tomar", "comprar", "adoptar", "recolectar", "reparar" o "banco".
func objetivo(quien: Jugador = jugador) -> Array:
	var mejor: Array = []
	var dist := 24.0
	var base := a_celda(quien.position)
	for j: Jugador in jugadores.values():
		if j != quien and j.estado == Jugador.Estado.CAIDO and j.position.distance_to(quien.position) < dist:
			return ["levantar", j]
	var h := hallazgos.cercano(quien.position, 22.0)
	if h:
		mejor = ["adoptar" if h.tipo == "mascota" else ("comprar" if h.tipo == "carrito" else ("tomar" if h.abierto else "abrir")), h]
		dist = h.position.distance_to(quien.position)
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var c := base + Vector2i(dx, dy)
			var d := centro(c).distance_to(quien.position)
			if d >= dist:
				continue
			if recursos.has(c) and recursos[c].queda > 0:
				mejor = ["recolectar", recursos[c]]
				dist = d
			elif estructuras.has(c):
				var e: Estructura = estructuras[c]
				if e.danada() and inventario[e.datos.material] > 0:
					mejor = ["reparar", e]
					dist = d
				elif e.datos.es_banco:
					mejor = ["banco", e]
					dist = d
	return mejor


## Botón Interactuar del jugador local. `nuevo` es false si la mano ya venía presionada:
## así no se compran ni se cambian armas sin querer.
func interactuar(nuevo := true) -> void:
	var o := objetivo()
	if o.is_empty():
		return
	if o[0] in ["banco", "tomar", "comprar", "adoptar"] and not nuevo:
		return
	if o[0] == "banco":
		hud.abrir_banco()
	elif o[0] == "adoptar" and not jugador.mascota.is_empty():
		Sonido.tocar("error")
		texto_flotante(jugador.position, "Ya traes mascota", Color("f08a2a"))
	elif o[0] == "comprar" and hallazgos.motivo_no_comprar(jugador, o[1]) != "":
		Sonido.tocar("error")
		texto_flotante(jugador.position, hallazgos.motivo_no_comprar(jugador, o[1]), Color("f08a2a"))
	elif o[0] == "recolectar" and inventario[o[1].datos.recurso] >= capacidad():
		Sonido.tocar("error")
		texto_flotante(jugador.position, "Mochila llena", Color("f08a2a"))
	else:
		Canal.pedir("interactuar")


func fabricar(r: Receta) -> bool:
	if mejoras.has(r.id) or not tiene(r.costo):
		return false
	Canal.pedir("fabricar", [r.id])
	return true


# --- Acciones: solo el anfitrión las ejecuta ----------------------------------

## Todo lo que un jugador quiere hacer pasa por aquí. Los datos pueden venir
## de otro aparato, así que se revisan antes de usarlos.
func ejecutar(id: int, accion: String, datos: Array, pos: Vector2) -> void:
	var j: Jugador = jugadores.get(id)
	if j == null or not es_servidor or not pos.is_finite():
		return
	if accion == "listo":
		_listos_dia[id] = true
		_revisar_listos()
		return
	if j.muerto:
		return
	if not j.es_local:
		j.fijar_posicion(pos)
	var d: Variant = datos[0] if datos.size() > 0 else null
	match accion:
		"golpe":
			if d is Vector2 and d.is_finite():
				combate.atacar(j, d)
		"mascota":
			mascotas.usar(j)
		"arma":
			if d is int:
				j.elegir_arma(d)
		"interactuar":
			_interactuar(j)
		"comer":
			_comer(j)
		"construir":
			if datos.size() == 2 and piezas.has(d) and datos[1] is Vector2i and motivo_no_construir(piezas[d], datos[1], j) == "":
				pagar(piezas[d].costo)
				poner_estructura(piezas[d], datos[1])
				Canal.efecto("construir", centro(datos[1]))
		"demoler":
			if d is Vector2i and _puede_demoler(d, j):
				var e: Estructura = estructuras[d]
				for k in e.datos.costo:
					recibir(k, int(e.datos.costo[k]) / 2)
				Canal.pieza_quitada(d, false)
				quitar_estructura(e)
				Canal.efecto("madera", centro(d))
		"fabricar":
			if recetas.has(d) and not mejoras.has(d) and hay_banco() and tiene(recetas[d].costo):
				mejoras[d] = true
				pagar(recetas[d].costo)
				for otro: Jugador in jugadores.values():
					otro.actualizar_arma()
				hud.aviso(recetas[d].nombre)
				Canal.efecto("amanecer", j.position)


func _comer(j: Jugador) -> void:
	if inventario.comida <= 0:
		return
	pagar({ "comida": 1 })
	# Junto a la fogata la comida se cocina: llena más y cura el doble.
	var cocinada := fogata_cercana(j.position, 40.0) != null
	j.alimentar(40.0 if cocinada else 25.0, 20.0 if cocinada else 10.0)
	Canal.efecto("comer", j.position, "¡Caliente!" if cocinada else "Ñam", Color("f6d64a"))


func _interactuar(j: Jugador) -> void:
	var o := objetivo(j)
	if o.is_empty():
		return
	match o[0]:
		"levantar":
			var caido: Jugador = o[1]
			caido.rescate += 1.0
			Canal.efecto("recolectar", caido.position)
			if caido.rescate >= caido.toques_rescate - 0.75:
				caido.levantar(35.0)
				Canal.efecto("amanecer", caido.position, "¡De pie!", Color("f6d64a"))
		"abrir", "tomar", "comprar", "adoptar":
			hallazgos.usar(j, o[1])
		"recolectar":
			var r: PuntoRecurso = o[1]
			if recibir(r.datos.recurso, 1) == 0:
				return
			r.recolectar(ciclo.numero + dificultad.dias_reaparicion)
			Canal.recurso(r.celda, r.queda)
			Canal.efecto("madera" if r.datos.recurso == "madera" else "recolectar", r.position, "+1 " + r.datos.recurso)
		"reparar":
			var e: Estructura = o[1]
			pagar({ e.datos.material: 1 })
			e.reparar()
			Canal.efecto("construir", e.position)


# --- Zombies ----------------------------------------------------------------

func es_noche() -> bool:
	return ciclo.fase == Ciclo.Fase.NOCHE


func zombies_vivos() -> int:
	var n := 0
	for z in zombies:
		if z.vivo():
			n += 1
	return n


func pedir_ruta(z: Zombie) -> void:
	if not _en_cola.has(z):
		_en_cola[z] = true
		_cola_rutas.append(z)


func _calcular_ruta(z: Zombie) -> void:
	if z.estado != Zombie.Estado.PERSEGUIR or not is_instance_valid(z.presa):
		return
	var limite := tamano - Vector2i.ONE
	var desde := a_celda(z.position).clamp(Vector2i.ZERO, limite)
	var ahora := Time.get_ticks_msec() / 1000.0
	# Si un vecino acaba de calcular por aquí, se aprovecha su camino.
	for o: Zombie in _malla.get(desde, []):
		if o != z and o.datos == z.datos and o.presa == z.presa and ahora - o.ruta_hora < 0.5 and o.vivo() and a_celda(o.position) == desde:
			z.ruta = o.ruta.duplicate()
			return
	var a: AStarGrid2D = rutas[z.datos.id]
	var camino := a.get_id_path(desde, a_celda(z.presa.position).clamp(Vector2i.ZERO, limite), true)
	if camino.size() > 1:
		camino.pop_front() # La casilla donde ya está
	z.ruta = camino
	z.ruta_hora = ahora


func _rehacer_malla() -> void:
	_malla.clear()
	vivos = 0
	for z in zombies:
		if z.vivo():
			vivos += 1
			var c := Vector2i(int(z.position.x) >> 4, int(z.position.y) >> 4)
			if _malla.has(c):
				_malla[c].append(z)
			else:
				_malla[c] = [z]


## Zombies en la casilla de un punto y en las ocho de alrededor.
func cerca_de(p: Vector2) -> Array:
	var cx := int(p.x) >> 4
	var cy := int(p.y) >> 4
	var res := []
	for y in range(cy - 1, cy + 2):
		for x in range(cx - 1, cx + 2):
			var l: Variant = _malla.get(Vector2i(x, y))
			if l != null:
				res.append_array(l)
	return res


func separacion(z: Zombie) -> Vector2:
	var s := Vector2.ZERO
	for o: Zombie in cerca_de(z.position):
		if o != z:
			var d := z.position - o.position
			if absf(d.x) < 9.0 and absf(d.y) < 9.0:
				var l := maxf(d.length(), 0.5)
				if l < 9.0:
					s += d / l * (9.0 - l) * 3.0
	return s.limit_length(18.0)


func soltar_zombie(tipo: DatosZombie, pos: Vector2, perseguir: bool) -> Zombie:
	for z in zombies:
		if z.estado == Zombie.Estado.INACTIVO:
			z.activar(tipo, pos, perseguir)
			return z
	return null


## Distancia al jugador activo más cercano.
func _lejania(p: Vector2) -> float:
	var j := presa_cercana(p)
	return (j if j else jugador).position.distance_to(p)


## De día cada zona tiene sus zombies según su peligro. Con los días hay algunos más.
func _zombies_sueltos() -> void:
	var libres := ciclo.tope_zombies - 6
	for i in mapa.zonas.size():
		var zona: Dictionary = mapa.zonas[i]
		var cuantos := roundi((zona.peligro * 3 + (mini(ciclo.numero / 2, 3) if zona.peligro > 0 else 0)) * dificultad.sueltos)
		var intentos := 40
		while cuantos > 0 and libres > 0 and intentos > 0:
			intentos -= 1
			var r: Rect2i = zona.rect
			var c := r.position + Vector2i(randi() % r.size.x, randi() % r.size.y)
			if not mapa.dentro(c) or mapa.zona(c) != i or recursos.has(c) or _es_pared(c) or estructuras.has(c):
				continue
			if _lejania(centro(c)) < 150.0 or fogata_cercana(centro(c), 160.0):
				continue
			# En lo más peligroso, a partir del tercer día también hay corredores.
			var rapido: bool = zona.peligro >= 3 and ciclo.numero >= primera_noche(tipos_zombie["corredor"]) and randf() < 0.35
			soltar_zombie(tipos_zombie["corredor" if rapido else "caminante"], centro(c), false)
			cuantos -= 1
			libres -= 1


## Noche en que aparece un tipo, según la dificultad.
func primera_noche(t: DatosZombie) -> int:
	return maxi(t.desde_noche - dificultad.adelanto, 1)


func _elegir_tipo() -> DatosZombie:
	var total := 0.0
	var posibles: Array[DatosZombie] = []
	for t: DatosZombie in tipos_zombie.values():
		if ciclo.numero >= primera_noche(t):
			posibles.append(t)
			total += t.peso
	var r := randf() * total
	for t in posibles:
		r -= t.peso
		if r <= 0.0:
			return t
	return posibles.back()


func _preparar_horda() -> void:
	_pendientes.clear()
	var n := ciclo.tamano_horda()
	var partes := ciclo.oleadas.size()
	for i in partes:
		_pendientes.append(n / partes + (1 if i < n % partes else 0))
	_por_salir = 0
	_noche_limpia = 0.0


## Se decide al atardecer para que dé tiempo de reforzar ese lado.
func _elegir_accesos() -> void:
	var todos := range(mapa.accesos.size())
	todos.shuffle()
	var cuantos := 1 if ciclo.numero < 3 else (2 if ciclo.numero < 7 else 3)
	accesos.assign(todos.slice(0, mini(cuantos + dificultad.accesos_extra, 3)))
	Canal.accesos(accesos)


func texto_accesos() -> String:
	var nombres := PackedStringArray()
	for i in accesos:
		nombres.append(mapa.accesos[i].nombre)
	return " y ".join(nombres) if nombres.size() < 3 else "%s, %s y %s" % [nombres[0], nombres[1], nombres[2]]


## Los zombies vienen desde su acceso, pero salen ya avanzados en el camino para no tardar
## un minuto en llegar. Nunca aparecen a la vista de un jugador.
func _punto_de_salida() -> Vector2:
	if accesos.is_empty():
		_elegir_accesos()
	var desde: Vector2i = mapa.accesos[accesos.pick_random()].celda
	var presa := presa_cercana(centro(desde))
	if presa == null:
		return centro(desde)
	var a: AStarGrid2D = rutas["caminante"]
	var camino := a.get_id_path(desde, a_celda(presa.position), true)
	for i in range(maxi(camino.size() - 26, 0), -1, -1):
		if i < camino.size() and _lejania(centro(camino[i])) > 215.0 and estructura_bloquea(camino[i]) == null:
			return centro(camino[i])
	return centro(desde)


func _procesar_horda(delta: float) -> void:
	var oleada := ciclo.oleadas.size() - _pendientes.size()
	if not _pendientes.is_empty() and ciclo.avance() >= ciclo.oleadas[oleada]:
		_por_salir += _pendientes.pop_front()
		Canal.efecto("grunido", jugador.position)
	_pausa_salida -= delta
	if _por_salir > 0 and _pausa_salida <= 0.0:
		_pausa_salida = 0.13
		if soltar_zombie(_elegir_tipo(), _punto_de_salida(), true):
			_por_salir -= 1
	# Si ya no queda ninguno, no se hace esperar al jugador.
	if _pendientes.is_empty() and _por_salir == 0 and zombies_vivos() == 0:
		_noche_limpia += delta
		if _noche_limpia > 3.0:
			ciclo.avanzar()


func zombie_muerto(pos: Vector2) -> void:
	mascotas.zombie_eliminado(pos)
	muertos_total += 1
	if es_noche():
		muertos_noche += 1


# --- Ciclo ------------------------------------------------------------------

func _process(delta: float) -> void:
	oscuridad.color = ciclo.color_ambiente()
	# El halo de cada jugador solo se nota cuando oscurece.
	var halo := 0.55 * clampf((0.95 - oscuridad.color.b) * 2.0, 0.0, 1.0)
	for j: Jugador in jugadores.values():
		j.luz.energy = halo
	for l in _farolas:
		l.visible = halo > 0.05
		l.energy = halo * 1.5
	_pausa_zona -= delta
	if _pausa_zona <= 0.0:
		_pausa_zona = 0.2
		_revisar_zonas()
	if es_servidor and es_noche() and not _terminada:
		_procesar_horda(delta)
	_sacudida = move_toward(_sacudida, 0.0, delta * 14.0)
	camara.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)).round() * ceilf(_sacudida) if _sacudida > 0.0 else Vector2.ZERO
	# Quien está fuera mira a un compañero.
	var visto := presa_cercana(jugador.position) if jugador.estado == Jugador.Estado.FUERA else null
	camara.position = visto.position - jugador.position if visto else Vector2.ZERO


func _revisar_zonas() -> void:
	if not sincronizado:
		return
	var visto := presa_cercana(jugador.position) if jugador.estado == Jugador.Estado.FUERA else null
	var celda := a_celda(visto.position if visto else jugador.position)
	for t: Techo in techos.get_children():
		t.revisar(celda)
	if es_servidor:
		for j: Jugador in jugadores.values():
			var z := mapa.zona(a_celda(j.position))
			if z >= 0 and not zonas_vistas.has(z):
				zonas_vistas[z] = true
				Canal.zona(z)
	var mia := mapa.zona(celda)
	if mia != _zona_actual:
		if mia >= 0 and _zona_actual != -2:
			hud.mostrar_zona(mapa.zonas[mia])
		_zona_actual = mia


func _physics_process(delta: float) -> void:
	if not es_servidor:
		return
	for i in mini(RUTAS_POR_CUADRO, _cola_rutas.size()):
		var z: Zombie = _cola_rutas.pop_front()
		_en_cola.erase(z)
		_calcular_ruta(z)
	if Engine.get_physics_frames() % 3 == 0:
		_rehacer_malla()
	for e: Estructura in a_ras.get_children():
		if e.lista():
			e.intentar_trampa(cerca_de(e.position))
	if not Red.listos.is_empty():
		_difundir(delta)


func _al_cambiar_fase(fase: int) -> void:
	if es_servidor:
		_cambiar_fase_servidor(fase)
		Canal.fase(ciclo.numero, fase, muertos_noche, piezas_perdidas)
	match fase:
		Ciclo.Fase.ATARDECER:
			Sonido.tocar("alarma", 0.0)
			hud.aviso("¡Vuelve a tu base!", "Vienen por " + texto_accesos())
		Ciclo.Fase.NOCHE:
			hud.aviso("Noche %d" % ciclo.numero)
		Ciclo.Fase.AMANECER:
			Sonido.tocar("amanecer", 0.0)
			hud.mostrar_recuento(Juego.registrar_noches(ciclo.numero))
		Ciclo.Fase.DIA:
			hud.cerrar_ventana()


func _cambiar_fase_servidor(fase: int) -> void:
	match fase:
		Ciclo.Fase.ATARDECER:
			_elegir_accesos()
		Ciclo.Fase.NOCHE:
			muertos_noche = 0
			piezas_perdidas = 0
			_preparar_horda()
			hallazgos.anochecer(ciclo.numero)
			# Los que andaban sueltos cerca se suman a la horda; los lejanos se retiran.
			for z in zombies:
				if z.vivo() and _lejania(z.position) > 260.0:
					z.apagar()
				elif z.vivo():
					z.estado = Zombie.Estado.PERSEGUIR
		Ciclo.Fase.AMANECER:
			_listos_dia.clear()
			accesos.clear()
			Canal.accesos(accesos)
			for z in zombies:
				if z.vivo():
					z.morir()
			for j: Jugador in jugadores.values():
				if j.muerto:
					j.levantar(50.0)
			if Red.activa:
				_empezar_dia_solo(ciclo.numero)
		Ciclo.Fase.DIA:
			for c: Vector2i in recursos:
				var r: PuntoRecurso = recursos[c]
				if r.celda == c and r.revisar_dia(ciclo.numero):
					Canal.recurso(c, r.queda)
			_zombies_sueltos()
			hallazgos.amanecer(ciclo.numero)
			guardar()


## En grupo nadie puede detener a los demás: a los 20 segundos el día empieza igual.
func _empezar_dia_solo(numero: int) -> void:
	await get_tree().create_timer(20.0, true).timeout
	if is_inside_tree() and ciclo.fase == Ciclo.Fase.AMANECER and ciclo.numero == numero:
		ciclo.avanzar()


func _revisar_listos() -> void:
	if ciclo.fase != Ciclo.Fase.AMANECER:
		return
	for id in jugadores:
		if not _listos_dia.has(id):
			return
	ciclo.avanzar()


## Se pierde cuando ya no queda nadie de pie.
func revisar_derrota() -> void:
	if not es_servidor or _terminada or not activos().is_empty():
		return
	for j: Jugador in jugadores.values():
		if j.renace > 0.0:
			return # El café de olla todavía lo levanta
	_terminada = true
	Juego.guardar_ajustes()
	ciclo.set_process(false)
	Juego.borrar_partida()
	await get_tree().create_timer(1.6).timeout
	if not is_inside_tree():
		return
	Canal.fin(ciclo.numero - 1, muertos_total)
	ver_final(ciclo.numero - 1)


func ver_final(noches: int) -> void:
	hud.mostrar_final(noches, Juego.registrar_noches(noches))


# --- Copia para los clientes --------------------------------------------------

func _difundir(delta: float) -> void:
	_pausa_vidas -= delta
	if _pausa_vidas <= 0.0 and not _vidas_nuevas.is_empty():
		_pausa_vidas = 0.1
		var lista := PackedInt32Array()
		for c: Vector2i in _vidas_nuevas:
			lista.append_array([c.x, c.y, _vidas_nuevas[c].vida])
		_vidas_nuevas.clear()
		Canal.vidas(lista)
	_pausa_foto -= delta
	if _pausa_foto <= 0.0:
		_pausa_foto += 1.0 / FOTOS_POR_SEGUNDO
		Canal.foto(_tomar_foto())


## Reloj, jugadores y zombies en pocos bytes: cabe en un solo paquete de red.
func _tomar_foto() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_float(ciclo.tiempo)
	b.put_u8(jugadores.size())
	for j: Jugador in jugadores.values():
		b.put_u32(j.id)
		_poner_pos(b, j.position)
		b.put_u8(int(fposmod(j._dir.angle(), TAU) / TAU * 255.0))
		b.put_u8(j.estado | (4 if (j.velocity.length() > 10.0 if j.es_local else j._red_mueve) else 0))
		b.put_u8(ceili(clampf(j.vida, 0.0, 255.0)))
		b.put_u8(ceili(j.hambre))
		b.put_u8(int(maxf(j.desangre, 0.0)))
		b.put_u8(int(j.rescate * 10.0))
	var tipos := tipos_zombie.keys()
	for z in zombies:
		if z.estado == Zombie.Estado.INACTIVO:
			continue
		b.put_u8(z.indice)
		b.put_u8(tipos.find(z.datos.id))
		_poner_pos(b, z.position)
		b.put_u8(z.sprite.frame)
		b.put_u8((1 if z.sprite.flip_h else 0) | (2 if not z.vivo() else 0) | (4 if z.herido else 0) | (8 if z.ardiendo() else 0) | (16 if z.helado() else 0))
		z.herido = false
	return b.data_array


func _poner_pos(b: StreamPeerBuffer, p: Vector2) -> void:
	b.put_u16(int(clampf(p.x, 0.0, 2047.0) * 32.0))
	b.put_u16(int(clampf(p.y, 0.0, 2047.0) * 32.0))


func leer_foto(bytes: PackedByteArray) -> void:
	var b := StreamPeerBuffer.new()
	b.data_array = bytes
	ciclo.tiempo = b.get_float()
	for i in b.get_u8():
		var j: Jugador = jugadores.get(b.get_u32())
		var pos := Vector2(b.get_u16(), b.get_u16()) / 32.0
		var dir := Vector2.from_angle(b.get_u8() / 255.0 * TAU)
		var marcas := b.get_u8()
		var vida := b.get_u8()
		var hambre := b.get_u8()
		var desangre := b.get_u8()
		var rescate := b.get_u8() / 10.0
		if j == null:
			continue
		j.estado = (marcas & 3) as Jugador.Estado
		j.vida = vida
		j.hambre = hambre
		j.desangre = desangre
		j.rescate = rescate
		if not j.es_local:
			j.recibir_posicion(pos, dir, marcas & 4 != 0)
	var tipos := tipos_zombie.values()
	var vistos := {}
	while b.get_available_bytes() >= 8:
		var i := b.get_u8()
		var tipo: DatosZombie = tipos[b.get_u8()]
		var pos := Vector2(b.get_u16(), b.get_u16()) / 32.0
		var cuadro := b.get_u8()
		var marcas := b.get_u8()
		zombies[i].seguir(tipo, pos, cuadro, marcas & 1 != 0, marcas & 2 != 0, marcas & 4 != 0, marcas & 8 != 0, marcas & 16 != 0)
		vistos[i] = true
	for z in zombies:
		if z.estado != Zombie.Estado.INACTIVO and not vistos.has(z.indice):
			z.apagar()


# --- Guardado: cada amanecer --------------------------------------------------

func guardar() -> void:
	Juego.guardar_ajustes() # La cuenta para la siguiente mascota
	var d := _empaquetar()
	d["x"] = jugador.position.x
	d["y"] = jugador.position.y
	d["vida"] = jugador.vida
	d["hambre"] = jugador.hambre
	for j: Jugador in jugadores.values():
		equipos["anfitrion" if j.es_local else j.nombre] = j.equipo().duplicate(true)
	d["equipos"] = equipos
	Juego.escribir_partida(d)


## La partida sin jugadores ni zombies. Sirve para guardar y para quien entra por LAN.
func _empaquetar() -> Dictionary:
	var e := []
	for s: Estructura in estructuras.values():
		e.append([s.datos.id, s.celda.x, s.celda.y, s.vida])
	var r := []
	for c: Vector2i in recursos:
		var p: PuntoRecurso = recursos[c]
		if p.celda == c and p.queda < p.datos.cantidad:
			r.append([c.x, c.y, p.queda, p.vuelve_el_dia])
	return {
		"numero": ciclo.numero, "muertos": muertos_total, "dificultad": dificultad.id,
		"inventario": inventario, "mejoras": mejoras.keys(),
		"estructuras": e, "recursos": r, "zonas": zonas_vistas.keys(), "accesos": accesos,
		"hallazgos": hallazgos.fichas(),
	}


func _restaurar(d: Dictionary) -> void:
	ciclo.numero = int(d.numero)
	muertos_total = int(d.muertos)
	var antes := sincronizado
	sincronizado = false # Para no anunciar las mejoras que ya se tenían
	imponer_almacen(d.inventario, d.mejoras)
	sincronizado = antes
	for e in d.estructuras:
		if piezas.has(e[0]):
			poner_estructura(piezas[e[0]], Vector2i(int(e[1]), int(e[2])), int(e[3]))
	for z in d.zonas:
		zonas_vistas[int(z)] = true
	equipos = d.get("equipos", {})
	hallazgos.restaurar(d.hallazgos)
	accesos.clear()
	for i in d.accesos:
		accesos.append(int(i))
	for r in d.recursos:
		var p: PuntoRecurso = recursos.get(Vector2i(int(r[0]), int(r[1])))
		if p:
			p.queda = int(r[2])
			p.vuelve_el_dia = int(r[3])
			p.actualizar()


## Aviso grande para todos: rumores y meteoritos.
func anuncio(titulo: String, detalle: String) -> void:
	Sonido.tocar("hallazgo", 0.0)
	hud.aviso(titulo, detalle)


# --- Efectos ----------------------------------------------------------------

func ver_efecto(sonido: String, pos: Vector2, texto: String, color: Color) -> void:
	if pos.distance_to(jugador.position) > 230.0:
		return
	if sonido != "":
		Sonido.tocar(sonido)
	if texto != "":
		texto_flotante(pos, texto, color)


func ver_golpe(j: Jugador, dir: Vector2, acerto: bool) -> void:
	if not j.es_local:
		j.mostrar_golpe(dir)
	if acerto:
		Sonido.tocar("golpe")
		if j.es_local:
			sacudir(1.5)


func sacudir(fuerza: float) -> void:
	_sacudida = maxf(_sacudida, fuerza)


func sangre(p: Vector2) -> void:
	if efectos.get_child_count() > 140:
		return # Con tantos zombies, ya hay suficiente
	for i in 5:
		var g := ColorRect.new()
		g.color = Color("b3202a") if i % 2 else Color("7a1420")
		g.size = Vector2.ONE * randi_range(1, 2)
		g.position = p + Vector2(randf_range(-3, 3), randf_range(-8, -2))
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		efectos.add_child(g)
		var t := g.create_tween()
		t.tween_property(g, "position", p + Vector2(randf_range(-11, 11), randf_range(-2, 7)), 0.2)
		t.tween_interval(1.2)
		t.tween_property(g, "modulate:a", 0.0, 0.5)
		t.tween_callback(g.queue_free)


static func _sin_sombra() -> CanvasItemMaterial:
	var x := CanvasItemMaterial.new()
	x.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return x


func texto_flotante(p: Vector2, texto: String, color: Color) -> void:
	var l := Interfaz.etiqueta(texto, 8, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.material = SIN_SOMBRA # Que se lea de noche
	efectos.add_child(l)
	l.size = Vector2(140, 10)
	l.position = p + Vector2(-70, -26)
	var t := l.create_tween()
	# Los chistes largos duran más, para que dé tiempo de leerlos.
	t.tween_property(l, "position:y", l.position.y - 12.0, clampf(texto.length() * 0.085, 0.6, 1.8))
	t.tween_callback(l.queue_free)
