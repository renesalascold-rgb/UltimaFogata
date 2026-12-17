class_name Jugador extends CharacterBody2D
## Un superviviente. El local se mueve con los controles; los demás siguen lo que llega por la red.
## La vida y el hambre las decide el anfitrión.

enum Estado { ACTIVO, CAIDO, FUERA }

@export var velocidad := 62.0
@export var vida_maxima := 100.0
@export var pausa_recolectar := 0.5
@export_group("Golpe")
@export var dano_bate := 10
@export var dano_bate_clavos := 16
@export var alcance := 27.0
@export var pausa_golpe := 0.42
@export_group("Hambre")
@export var hambre_por_segundo := 0.28
@export var frio := 2.5 ## Multiplica el hambre de noche, lejos de una fogata
@export var radio_calor := 72.0
@export var dano_por_hambre := 2.0
@export_group("En grupo")
@export var segundos_caido := 30.0 ## Para que un compañero lo levante
@export var toques_rescate := 6 ## Veces que hay que interactuar (una cada medio segundo)

var mundo: Mundo
var id := 1
var nombre := ""
var color := 0
var es_local := true
var estado := Estado.ACTIVO
var vida := 100.0
var hambre := 100.0
var desangre := 0.0 ## Segundos que le quedan caído
var rescate := 0.0 ## Toques de rescate que lleva
var mover := Vector2.ZERO ## Lo escribe la interfaz (joystick)
var quiere_atacar := false
var quiere_interactuar := false
var con_frio := false
var muerto: bool: ## Caído o fuera: no puede actuar y los zombies lo ignoran
	get: return estado != Estado.ACTIVO
var _dir := Vector2.DOWN
var _anim := 0.0
var _pausa_golpe := 0.0
var _pausa_accion := 0.0
var _empuje := Vector2.ZERO
var _curacion := 0.0
var _pausa_red := 0.0
var _red_pos := Vector2.ZERO
var _red_mueve := false

@onready var sprite: Sprite2D = $Sprite
@onready var arma: Sprite2D = $Arma
@onready var luz: PointLight2D = $Luz


func _ready() -> void:
	if color > 0:
		sprite.texture = load("res://arte/jugador_%d.png" % (color + 1))
	_red_pos = position
	actualizar_arma()
	if not es_local:
		var l := Interfaz.etiqueta(nombre, 8, Red.COLORES[color])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(l)
		l.size = Vector2(80, 10)
		l.position = Vector2(-40, -24)


func actualizar_arma() -> void:
	arma.texture = load("res://arte/%s.png" % ("bate_clavos" if mundo.mejoras.has("bate_clavos") else "bate"))


func _physics_process(delta: float) -> void:
	_pausa_golpe = maxf(_pausa_golpe - delta, 0.0)
	var andar := Vector2.ZERO
	if es_local:
		if not muerto:
			andar = _controlar(delta)
		if not mundo.es_servidor:
			_pausa_red -= delta
			if _pausa_red <= 0.0:
				_pausa_red = Canal.PAUSA_POSICION
				Canal.mandar_posicion(position, _dir, andar.length() > 0.1)
	else:
		# Suaviza entre una posición recibida y la siguiente.
		if position.distance_to(_red_pos) > 60.0:
			position = _red_pos
		position = position.lerp(_red_pos, 1.0 - exp(-16.0 * delta))
		andar = _dir if _red_mueve and not muerto else Vector2.ZERO
	con_frio = mundo.es_noche() and not muerto and mundo.fogata_cercana(position, radio_calor) == null
	if mundo.es_servidor:
		_necesidades(delta)
	_animar(delta, andar)


func _controlar(delta: float) -> Vector2:
	var d := mover
	if d == Vector2.ZERO:
		d = Input.get_vector("izquierda", "derecha", "arriba", "abajo")
	velocity = d.limit_length() * velocidad + _empuje
	_empuje = _empuje.move_toward(Vector2.ZERO, 600.0 * delta)
	move_and_slide()
	_pausa_accion = maxf(_pausa_accion - delta, 0.0)
	if (quiere_atacar or Input.is_action_pressed("atacar")) and _pausa_golpe <= 0.0:
		golpear()
	elif (quiere_interactuar or Input.is_action_pressed("interactuar")) and _pausa_accion <= 0.0:
		_pausa_accion = pausa_recolectar
		mundo.interactuar()
	return d


func recibir_posicion(pos: Vector2, dir: Vector2, mueve: bool) -> void:
	_red_pos = pos.clamp(Vector2.ZERO, Vector2(mundo.tamano * Mundo.T))
	_red_mueve = mueve
	if _pausa_golpe <= pausa_golpe - 0.24:
		_dir = dir


## El anfitrión coloca al jugador donde él mismo dice estar al hacer una acción.
func fijar_posicion(pos: Vector2) -> void:
	_red_pos = pos
	position = pos


# --- Solo en el anfitrión ------------------------------------------------------------

func _necesidades(delta: float) -> void:
	if estado == Estado.CAIDO:
		rescate = maxf(rescate - delta * 0.5, 0.0)
		if Red.activa:
			desangre -= delta
			if desangre <= 0.0:
				estado = Estado.FUERA
				mundo.revisar_derrota()
		return
	if estado == Estado.FUERA:
		return
	hambre = maxf(hambre - hambre_por_segundo * (frio if con_frio else 1.0) * delta, 0.0)
	if _curacion > 0.0:
		var c := minf(_curacion, 5.0 * delta)
		_curacion -= c
		vida = minf(vida + c, vida_maxima)
	if hambre <= 0.0:
		vida -= dano_por_hambre * delta
		if vida <= 0.0:
			_caer()


func alimentar(llena: float, cura: float) -> void:
	hambre = minf(hambre + llena, 100.0)
	_curacion += cura


func recibir_dano(cantidad: int, dir: Vector2) -> void:
	if muerto:
		return
	vida -= cantidad
	ver_herida(dir)
	Canal.herida(id, dir)
	if vida <= 0.0:
		_caer()


func _caer() -> void:
	vida = 0.0
	_curacion = 0.0
	rescate = 0.0
	desangre = segundos_caido
	estado = Estado.CAIDO
	Canal.efecto("muerte", position)
	mundo.revisar_derrota()


func levantar(con_vida: float) -> void:
	estado = Estado.ACTIVO
	vida = con_vida
	rescate = 0.0
	hambre = maxf(hambre, 25.0)


# --- Lo que ven todos ------------------------------------------------------------------

func ver_herida(dir: Vector2) -> void:
	Sonido.tocar("dano")
	mundo.sangre(position)
	if es_local:
		_empuje = dir * 80.0
		mundo.sacudir(3.0)
	sprite.modulate = Color(2.5, 0.8, 0.8)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.25)


func golpear() -> void:
	# Apuntado automático: el zombie vivo más cercano.
	var mejor := alcance + 8.0
	for z: Zombie in mundo.zombies:
		if z.vivo() and z.position.distance_to(position) < mejor:
			mejor = z.position.distance_to(position)
			_dir = position.direction_to(z.position)
	mostrar_golpe(_dir)
	Canal.pedir("golpe", [_dir])


func mostrar_golpe(dir: Vector2) -> void:
	_dir = dir
	_pausa_golpe = pausa_golpe
	Sonido.tocar("aire")


func comer() -> void:
	if muerto or mundo.inventario.comida <= 0 or (hambre > 95.0 and vida >= vida_maxima):
		Sonido.tocar("error")
		return
	Canal.pedir("comer")


func _fila() -> int:
	if absf(_dir.x) > absf(_dir.y):
		return 2
	return 0 if _dir.y > 0.0 else 1


func _animar(delta: float, d: Vector2) -> void:
	sprite.self_modulate.a = 0.35 if estado == Estado.FUERA else 1.0
	if muerto:
		if _anim < 100.0:
			_anim = 100.0
		_anim += delta
		sprite.frame = _fila() * 11 + 7 + mini(int((_anim - 100.0) * 6.0), 3)
		arma.hide()
		return
	if _anim >= 100.0:
		_anim = 0.0
	var golpeando := _pausa_golpe > pausa_golpe - 0.24
	if d.length() > 0.1:
		if not golpeando and es_local:
			_dir = d.normalized()
		var antes := int(_anim)
		_anim = fmod(_anim + delta * 8.0 * d.limit_length().length(), 96.0)
		if es_local and int(_anim) != antes and int(_anim) % 2 == 0:
			Sonido.tocar("paso", 0.2)
	else:
		_anim = 0.0
	sprite.flip_h = _dir.x < 0.0 and _fila() == 2
	if golpeando:
		var t := (pausa_golpe - _pausa_golpe) / 0.24
		sprite.frame = _fila() * 11 + 4 + mini(int(t * 3.0), 2)
		arma.visible = true
		arma.rotation = _dir.angle() + lerpf(-1.3, 1.3, t)
		arma.position = Vector2(0, -4) + Vector2.from_angle(arma.rotation) * 5.0
		arma.show_behind_parent = _dir.y < -0.5
	else:
		sprite.frame = _fila() * 11 + int(_anim) % 4
		arma.visible = false
