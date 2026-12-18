class_name Zombie extends Node2D
## Zombie reutilizable: se activa y se apaga en lugar de crearse y borrarse.
## No usa la física de Godot: choca contra la cuadrícula del mundo, que cuesta mucho menos.
## Así caben más de cien a la vez en un celular.

enum Estado { INACTIVO, VAGAR, PERSEGUIR, MURIENDO }

const VISTA := 64.0 ## A qué distancia nota al jugador de día
const VISTA_FOGATA := 150.0 ## La luz los atrae desde más lejos
const RADIO := 4.0
const LEJOS := 250.0 ## Más allá de esto se actualiza uno de cada cuatro cuadros

var mundo: Mundo
var indice := 0 ## Su lugar en mundo.zombies; es el mismo en todos los aparatos
var presa: Jugador ## A quién persigue
var datos: DatosZombie
var estado := Estado.INACTIVO
var vida := 0
var ruta: Array[Vector2i] = []
var _fuego := 0.0 ## Segundos que le quedan ardiendo
var _hielo := 0.0
var _tic := 0.0
var vida_maxima := 1
var fraccion := 1.0 ## Vida que le queda, de 0 a 1 (barra de los titanes)
var autor: Jugador ## El último que lo lastimó: a esa persona se le cuenta
var _luz: PointLight2D ## Solo los titanes
var _prisa := 0.0 ## Segundos corriendo por el grito de una Gritona
var _pausa_especial := 0.0
var _tiros := 0 ## Escupitajos que lleva: tras unos cuantos deja de esperar y avanza
var zona := -1 ## De qué zona salió, si anda suelto de día
var _paro := 0.0 ## Segundos sin poder moverse ni atacar
var herido := false ## Se avisa una vez a los clientes
var _pausa_ruta := 0.0
var _pausa_ataque := 0.0
var _anim := 0.0
var _tiempo_ataque := 0.0
var _empuje := Vector2.ZERO
var _separacion := Vector2.ZERO
var _dir := Vector2.DOWN
var _destino := Vector2.ZERO
var _pausa_vagar := 0.0
var _atorado := 0.0
var _brillo := 0.0 ## Destello blanco al recibir un golpe
var _cada := 1
var ruta_hora := -9.0 ## Cuándo calculó su ruta; los vecinos la copian

var _red_pos := Vector2.ZERO

@onready var sprite: Sprite2D = $Sprite


func activar(tipo: DatosZombie, pos: Vector2, perseguir: bool) -> void:
	datos = tipo
	position = pos
	vida = mundo.ciclo.vida_de(tipo.vida)
	if tipo.jefe:
		vida = roundi(vida * (1.0 + 0.5 * (mundo.jugadores.size() - 1)))
	vida_maxima = vida
	fraccion = 1.0
	autor = null
	_prisa = 0.0
	_tiros = 0
	_pausa_especial = randf_range(1.0, maxf(tipo.especial_cada, 1.1))
	_vestir(tipo)
	sprite.modulate = Color.WHITE
	estado = Estado.PERSEGUIR if perseguir else Estado.VAGAR
	ruta.clear()
	_pausa_ruta = randf() * 0.4
	_pausa_ataque = 0.5
	_tiempo_ataque = 0.0
	_empuje = Vector2.ZERO
	_destino = pos
	_anim = randf() * 4.0
	presa = null
	zona = -1
	_cada = 1
	_brillo = 0.0
	ruta_hora = -9.0
	_fuego = 0.0
	_hielo = 0.0
	_paro = 0.0
	sprite.self_modulate = Color.WHITE
	show()
	set_physics_process(true)


## Cada tipo trae su hoja: 11 cuadros por 3 filas, del tamaño que sea.
func _vestir(tipo: DatosZombie) -> void:
	sprite.texture = tipo.textura
	sprite.offset.y = 3.0 - tipo.textura.get_height() / 6.0
	# Un titán se tiene que ver venir, aun de noche.
	if tipo.jefe and _luz == null:
		_luz = PointLight2D.new()
		_luz.texture = preload("res://arte/luz.png")
		_luz.texture_scale = 0.75
		_luz.energy = 0.8
		_luz.position.y = -12.0
		add_child(_luz)
	if _luz:
		_luz.visible = tipo.jefe
		_luz.color = tipo.color


func apagar() -> void:
	estado = Estado.INACTIVO
	hide()
	set_physics_process(false)
	set_process(false)


func vivo() -> bool:
	return estado == Estado.VAGAR or estado == Estado.PERSEGUIR


func recibir_dano(cantidad: int, empuje: Vector2) -> void:
	if not vivo():
		return
	if mundo.autor:
		autor = mundo.autor
	if cantidad < 9000:
		cantidad = maxi(ceili(cantidad * (1.0 - datos.armadura)), 1)
	vida -= cantidad
	fraccion = clampf(float(vida) / vida_maxima, 0.0, 1.0)
	if empuje != Vector2.ZERO:
		_empuje = empuje * datos.empujable
	estado = Estado.PERSEGUIR
	Canal.sangre(position)
	if vida <= 0:
		morir()
		mundo.zombie_muerto(self)
		if datos.especial == "explota":
			mundo.combate.reventar(self)
	else:
		herido = true
		_brillar()


func quemar(segundos: float) -> void:
	_fuego = maxf(_fuego, segundos)
	_hielo = 0.0


## Una Gritona lo apura.
func apurar(segundos: float) -> void:
	_prisa = maxf(_prisa, segundos)


func congelar(segundos: float) -> void:
	if datos.jefe:
		segundos *= 0.3
	_hielo = maxf(_hielo, segundos)
	_fuego = 0.0


## Lo deja quieto (ladrido, tortuga). Se pinta de azul, como congelado.
func paralizar(segundos: float) -> void:
	if datos.jefe:
		segundos *= 0.25
	_paro = maxf(_paro, segundos)
	congelar(segundos)


func ardiendo() -> bool:
	return _fuego > 0.0


func helado() -> bool:
	return _hielo > 0.0


## Lo arrastra hacia un punto (agujero negro).
func jalar(centro: Vector2, fuerza: float) -> void:
	_empuje = position.direction_to(centro) * fuerza * datos.empujable if position.distance_to(centro) > 5.0 else Vector2.ZERO


func _velocidad() -> float:
	return datos.velocidad * mundo.dificultad.velocidad * (0.3 if _hielo > 0.0 else 1.0) * (1.6 if _prisa > 0.0 else 1.0)


func _tenir(fuego: bool, hielo: bool) -> void:
	sprite.self_modulate = Color(1.9, 1.0, 0.5) if fuego else (Color(0.6, 0.95, 1.7) if hielo else Color.WHITE)


func _brillar() -> void:
	_brillo = 1.0
	sprite.modulate = Color(2.2, 1.6, 1.6)


func _apagar_brillo(delta: float) -> void:
	if _brillo > 0.0:
		_brillo = maxf(_brillo - delta * 7.0, 0.0)
		sprite.modulate = Color.WHITE.lerp(Color(2.2, 1.6, 1.6), _brillo)


## Avanza sin meterse en paredes, muebles ni muros. Prueba cada eje por separado para resbalar.
func _mover(paso: Vector2) -> void:
	var p := position
	if not mundo.solido_en(p.x, p.y):
		if paso.x != 0.0:
			var x := p.x + paso.x + signf(paso.x) * RADIO
			if mundo.solido_en(x, p.y - RADIO + 1.0) or mundo.solido_en(x, p.y + RADIO - 1.0):
				paso.x = 0.0
		p.x += paso.x
		if paso.y != 0.0:
			var y := p.y + paso.y + signf(paso.y) * RADIO
			if mundo.solido_en(p.x - RADIO + 1.0, y) or mundo.solido_en(p.x + RADIO - 1.0, y):
				paso.y = 0.0
		p.y += paso.y
	else:
		p += paso # Quedó dentro de algo: que pueda salir
	position = p


## En los clientes: copia lo que manda el anfitrión.
func seguir(tipo: DatosZombie, pos: Vector2, cuadro: int, volteado: bool, muriendo: bool, golpeado: bool, fuego: bool, hielo: bool) -> void:
	_tenir(fuego, hielo)
	if estado == Estado.INACTIVO or datos != tipo or position.distance_to(pos) > 60.0:
		datos = tipo
		_vestir(tipo)
		sprite.modulate = Color.WHITE
		position = pos
		show()
		set_process(true)
	if muriendo and estado != Estado.MURIENDO:
		_anim = 0.0
	estado = Estado.MURIENDO if muriendo else Estado.PERSEGUIR
	_red_pos = pos
	if tipo.jefe and cuadro != sprite.frame and cuadro % 11 in [0, 2]:
		_retumbar()
	sprite.frame = cuadro
	sprite.flip_h = volteado
	if golpeado:
		_brillar()


func _process(delta: float) -> void:
	_apagar_brillo(delta)
	position = position.lerp(_red_pos, 1.0 - exp(-14.0 * delta))
	if estado == Estado.MURIENDO:
		_anim += delta
		sprite.modulate.a = clampf(2.0 - _anim, 0.0, 1.0)


## Los titanes hacen temblar la pantalla al pisar.
func _retumbar() -> void:
	if position.distance_to(mundo.jugador.position) < 230.0:
		mundo.sacudir(2.0)
		Sonido.tocar("pisoton", 0.1)


func morir() -> void:
	estado = Estado.MURIENDO
	_anim = 0.0


func _physics_process(delta: float) -> void:
	if estado == Estado.MURIENDO:
		_anim += delta
		sprite.frame = _fila() * 11 + 7 + mini(int(_anim * 8.0), 3)
		sprite.modulate.a = clampf(2.0 - _anim, 0.0, 1.0)
		if _anim > 2.0:
			apagar()
		return

	# Los que están lejos de todos se actualizan menos seguido, con pasos más grandes.
	var turno := Engine.get_physics_frames() + indice
	if turno % _cada != 0:
		return
	delta *= _cada
	_apagar_brillo(delta)
	_hielo = maxf(_hielo - delta, 0.0)
	if _fuego > 0.0:
		_fuego -= delta
		_tic -= delta
		if _tic <= 0.0:
			_tic = 0.5
			recibir_dano(4, Vector2.ZERO)
			if estado == Estado.MURIENDO:
				return
	_tenir(_fuego > 0.0, _hielo > 0.0)
	_paro = maxf(_paro - delta, 0.0)
	_prisa = maxf(_prisa - delta, 0.0)
	_pausa_especial -= delta
	_pausa_ataque = maxf(_pausa_ataque - delta, 0.0)
	_tiempo_ataque = maxf(_tiempo_ataque - delta, 0.0)
	var querer := Vector2.ZERO
	if _tiempo_ataque <= 0.0 and _paro <= 0.0:
		querer = _perseguir(delta) if estado == Estado.PERSEGUIR else _vagar(delta)

	if turno % 4 == 0:
		_separacion = mundo.separacion(self)
		if turno % 12 == 0:
			# Con mucha gente, 30 veces por segundo bastan: a esta velocidad no se nota.
			_cada = 4 if mundo._lejania(position) > LEJOS else (2 if mundo.vivos > 50 else 1)
	var antes := position
	var paso := querer + _empuje + (_separacion if querer != Vector2.ZERO else Vector2.ZERO)
	_empuje = _empuje.move_toward(Vector2.ZERO, 500.0 * delta)
	_mover(paso * delta)

	# Si quiere avanzar y no puede, busca otro camino.
	if querer != Vector2.ZERO and position.distance_to(antes) < querer.length() * delta * 0.2:
		_atorado += delta
		if _atorado > 0.6:
			_atorado = 0.0
			_pausa_ruta = 0.0
			_empuje = Vector2.from_angle(randf() * TAU) * 60.0
	else:
		_atorado = 0.0
	_animar(delta, querer)


func _vagar(delta: float) -> Vector2:
	presa = mundo.presa_cercana(position)
	if presa and position.distance_to(presa.position) < VISTA:
		estado = Estado.PERSEGUIR
		Canal.efecto("grunido", position)
		return Vector2.ZERO
	_pausa_vagar -= delta
	if _pausa_vagar <= 0.0:
		_pausa_vagar = randf_range(2.0, 5.0)
		var fogata := mundo.fogata_cercana(position, VISTA_FOGATA)
		if fogata:
			_destino = fogata.position
		else:
			_destino = position + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 40.0)
	if position.distance_to(_destino) < 20.0 and mundo.fogata_cercana(position, 24.0):
		return Vector2.ZERO
	if position.distance_to(_destino) < 3.0:
		return Vector2.ZERO
	return position.direction_to(_destino) * _velocidad() * 0.5


func _perseguir(delta: float) -> Vector2:
	if not is_instance_valid(presa) or presa.muerto:
		presa = mundo.presa_cercana(position)
		_pausa_ruta = 0.0
	if presa == null:
		estado = Estado.VAGAR
		return Vector2.ZERO
	var j := presa
	var d := position.distance_to(j.position)
	# De día, si el jugador se aleja bastante, lo pierden de vista.
	if not mundo.es_noche() and d > VISTA * 2.5:
		estado = Estado.VAGAR
		return Vector2.ZERO
	if _pausa_especial <= 0.0 and _usar_especial(j, d):
		return Vector2.ZERO
	if d < datos.alcance + (12.0 if j.vehiculo and j.vehiculo.datos.resistencia > 0.0 else 0.0): # El camión es ancho
		_dir = position.direction_to(j.position)
		if _pausa_ataque <= 0.0:
			_golpear()
			j.recibir_dano(roundi(datos.dano * mundo.ciclo.fuerza()), _dir)
		return Vector2.ZERO

	# Los que escupen se quedan a media distancia.
	if datos.especial == "escupe" and _tiros < 3 and d < datos.especial_alcance * 0.65 and mundo.combate.hay_linea(position, j.position):
		_dir = position.direction_to(j.position)
		return Vector2.ZERO

	_pausa_ruta -= delta
	if _pausa_ruta <= 0.0:
		_pausa_ruta = randf_range(0.6, 0.9)
		presa = mundo.presa_cercana(position)
		mundo.pedir_ruta(self)

	if d < 20.0 and not mundo.estructura_bloquea(mundo.a_celda(j.position)):
		return position.direction_to(j.position) * _velocidad()
	while not ruta.is_empty() and position.distance_to(Mundo.centro(ruta[0])) < 4.0:
		ruta.pop_front()
	if ruta.is_empty():
		return Vector2.ZERO

	var obstaculo := _obstaculo(ruta[0])
	if obstaculo:
		if position.distance_to(obstaculo.position) < datos.alcance + 4.0:
			_dir = position.direction_to(obstaculo.position)
			if _pausa_ataque <= 0.0:
				_golpear()
				obstaculo.recibir_dano(roundi(datos.dano_estructura * mundo.ciclo.fuerza()))
			return Vector2.ZERO
		return position.direction_to(obstaculo.position) * _velocidad()
	return position.direction_to(Mundo.centro(ruta[0])) * _velocidad()


## Devuelve true si lo usó.
func _usar_especial(j: Jugador, d: float) -> bool:
	if d > datos.especial_alcance:
		return false
	match datos.especial:
		"escupe", "lanza":
			if not mundo.combate.hay_linea(position, j.position):
				_pausa_especial = 0.5
				return false
			_tiros += 1
			mundo.combate.arrojar(self, j.position)
		"grita":
			for z in mundo.combate._cerca(position, datos.especial_radio):
				z.estado = Estado.PERSEGUIR
				if z != self:
					z.apurar(4.0)
			mundo.combate.mostrar_color("onda", [position + Vector2(0, -6)], datos.color, 0.6, datos.especial_radio, "grito")
		"pisoton":
			mundo.combate.pisoton(self)
		_:
			return false
	_pausa_especial = datos.especial_cada
	_dir = position.direction_to(j.position)
	_tiempo_ataque = 0.45
	return true


## La pieza que estorba para llegar a la siguiente casilla, o null.
func _obstaculo(sig: Vector2i) -> Estructura:
	var e := mundo.estructura_bloquea(sig)
	if e:
		return e
	var c := mundo.a_celda(position)
	if c.x == sig.x or c.y == sig.y:
		return null
	# Paso en diagonal: revisa las dos esquinas.
	var a := Vector2i(sig.x, c.y)
	var b := Vector2i(c.x, sig.y)
	var ea := mundo.estructura_bloquea(a)
	var eb := mundo.estructura_bloquea(b)
	if ea and eb:
		return ea
	if (ea and ruta[0] != b) or (eb and ruta[0] != a):
		ruta.push_front(b if ea else a)
	return null


func _golpear() -> void:
	_pausa_ataque = datos.pausa_ataque
	_tiempo_ataque = 0.3


func _fila() -> int:
	if absf(_dir.x) > absf(_dir.y):
		return 2
	return 0 if _dir.y > 0.0 else 1


func _animar(delta: float, querer: Vector2) -> void:
	if querer.length() > 1.0:
		_dir = _dir.lerp(querer.normalized(), 0.2)
		_anim += delta * (3.0 + datos.velocidad * 0.1)
	sprite.flip_h = _dir.x < 0.0 and _fila() == 2
	if _tiempo_ataque > 0.0:
		sprite.frame = _fila() * 11 + 4 + clampi(int((0.3 - _tiempo_ataque) * 10.0), 0, 2)
	else:
		var cuadro := _fila() * 11 + int(_anim) % 4
		if datos.jefe and cuadro != sprite.frame and int(_anim) % 2 == 0:
			_retumbar()
		sprite.frame = cuadro
