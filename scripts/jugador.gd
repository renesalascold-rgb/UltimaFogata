class_name Jugador extends CharacterBody2D
## Un superviviente. El local se mueve con los controles; los demás siguen lo que llega por la red.
## La vida y el hambre las decide el anfitrión.

enum Estado { ACTIVO, CAIDO, FUERA }

@export var velocidad := 62.0
@export var vida_maxima := 100.0
@export var pausa_recolectar := 0.5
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
var armas: Array[Dictionary] = [] ## Hasta dos encontradas: {"c": "arma", "id", "usos", "carga"}
var activa := 0 ## 0 = bate, 1 o 2 = arma encontrada
var aguas: Array[String] = [] ## Mejoras compradas; se pierden al caer
var mascota := {} ## {"id", "usos"} o vacío
var racha := 0 ## Zombies eliminados hacia el siguiente ataque aéreo
var cazas := 0 ## Ataques aéreos guardados
var pausa_mascota := 0.0 ## Espera para volver a usarla
var escudo := 0.0 ## Segundos sin recibir daño
var vehiculo: Vehiculo ## Donde va montado, o null
var aturdido := 0.0 ## Segundos en el suelo tras caerse de la bici
var empuja := Vector2.ZERO ## Hacia dónde camina; sirve para empujar carritos
var renace := 0.0 ## Segundos para levantarse solo (café de olla)
var muerto: bool: ## Caído o fuera: no puede actuar y los zombies lo ignoran
	get: return estado != Estado.ACTIVO
var _dir := Vector2.DOWN
var _dir_golpe := Vector2.DOWN ## Al manejar se puede golpear hacia otro lado
var _anim := 0.0
var _pausa_golpe := 0.0
var _t_golpe := 0.0 ## Lo que dura el dibujo del golpe
var _sostenido := false ## La mano sigue presionada desde antes
var _pausa_nada := 0.0
var _destello := PointLight2D.new()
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
	$Forma.shape = $Forma.shape.duplicate() # Cambia de tamaño al subirse al camión
	move_child(arma, sprite.get_index()) # Encima del cuerpo, salvo cuando mira hacia arriba
	_destello.texture = luz.texture
	_destello.texture_scale = 0.45
	_destello.energy = 0.0
	add_child(_destello)
	actualizar_arma()
	if not es_local:
		var l := Interfaz.etiqueta(nombre, 8, Red.COLORES[color])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(l)
		l.size = Vector2(80, 10)
		l.position = Vector2(-40, -24)


func actualizar_arma() -> void:
	if not is_node_ready():
		return
	var a := arma_actual()
	arma.texture = a.textura
	arma.offset = Vector2(a.textura.get_width() / 2.0 - 2.0, 0)
	# Las armas mágicas y espaciales tiñen la luz de quien las lleva.
	luz.color = a.color if a.rareza >= 2 else Color(0.75, 0.8, 1.0)
	_destello.color = a.color


func arma_actual() -> DatosArma:
	if activa > 0 and activa <= armas.size() and mundo.armas.has(armas[activa - 1].id):
		return mundo.armas[armas[activa - 1].id]
	return mundo.armas["bate_clavos" if mundo.mejoras.has("bate_clavos") else "bate"]


func tope_vida() -> float:
	return vida_maxima + (60.0 if aguas.has("jamaica") else 0.0)


func equipo() -> Dictionary:
	return { "armas": armas, "activa": activa, "aguas": aguas, "mascota": mascota, "racha": racha, "cazas": cazas }


## Copia armas y aguas: clientes, quien vuelve a entrar y partidas guardadas.
func imponer_equipo(e: Dictionary) -> void:
	var antes := armas.map(func(x: Dictionary) -> String: return x.id)
	armas.clear()
	for x in e.get("armas", []):
		if mundo.armas.has(x.id) and armas.size() < 2:
			armas.append({ "c": "arma", "id": x.id, "usos": int(x.usos), "carga": int(x.get("carga", 0)) })
	activa = clampi(int(e.get("activa", 0)), 0, armas.size())
	aguas.clear()
	for x in e.get("aguas", []):
		if mundo.aguas.has(x):
			aguas.append(x)
	racha = int(e.get("racha", 0))
	cazas = int(e.get("cazas", 0))
	if es_local:
		Juego.racha = racha
		Juego.cazas = cazas
	var antes_m: String = mascota.get("id", "")
	mascota = {}
	var m: Dictionary = e.get("mascota", {})
	if mundo.mascotas_datos.has(m.get("id", "")):
		mascota = { "id": m.id, "usos": int(m.usos) }
	actualizar_arma()
	if is_node_ready():
		mundo.mascotas.actualizar(self)
	if es_local and mundo.hud and mundo.hud.is_node_ready() and mundo.sincronizado and not mascota.is_empty() and mascota.id != antes_m:
		mundo.hud.llego_mascota(mundo.mascotas_datos[mascota.id])
	if es_local and mundo.hud and mundo.sincronizado:
		mundo.hud.cambio_equipo(antes)


func _physics_process(delta: float) -> void:
	_pausa_golpe = maxf(_pausa_golpe - delta, 0.0)
	_t_golpe = maxf(_t_golpe - delta, 0.0)
	_pausa_nada = maxf(_pausa_nada - delta, 0.0)
	pausa_mascota = maxf(pausa_mascota - delta, 0.0)
	aturdido = maxf(aturdido - delta, 0.0)
	if escudo > 0.0:
		escudo = maxf(escudo - delta, 0.0)
		queue_redraw()
	_destello.energy = maxf(_destello.energy - delta * 12.0, 0.0)
	var andar := Vector2.ZERO
	if es_local:
		if not muerto:
			andar = _controlar(delta)
		if not mundo.es_servidor:
			_pausa_red -= delta
			if _pausa_red <= 0.0:
				_pausa_red = Canal.PAUSA_POSICION
				Canal.mandar_posicion(position, _dir, andar.length() > 0.1)
	elif vehiculo == null or maneja():
		# Suaviza entre una posición recibida y la siguiente.
		if position.distance_to(_red_pos) > 60.0:
			position = _red_pos
		position = position.lerp(_red_pos, 1.0 - exp(-16.0 * delta))
		andar = _dir if _red_mueve and not muerto else Vector2.ZERO
	if vehiculo and not maneja():
		position = vehiculo.position # De pasajero
		_red_pos = position
		andar = Vector2.ZERO
	if not es_local:
		empuja = andar
	con_frio = mundo.es_noche() and not muerto and not (vehiculo and vehiculo.datos.resistencia > 0.0) and mundo.fogata_cercana(position, radio_calor) == null
	if mundo.es_servidor:
		_necesidades(delta)
	_animar(delta, andar)


func _controlar(delta: float) -> Vector2:
	var d := mover
	if d == Vector2.ZERO:
		d = Input.get_vector("izquierda", "derecha", "arriba", "abajo")
	if aturdido > 0.0:
		d = Vector2.ZERO
	empuja = d
	if vehiculo and not maneja():
		velocity = Vector2.ZERO
	elif vehiculo:
		# Con inercia: arranca y frena poco a poco.
		var meta := d.limit_length() * vehiculo.tope()
		velocity = velocity.move_toward(meta, vehiculo.datos.aceleracion * (1.8 if d == Vector2.ZERO else 1.0) * delta)
		move_and_slide()
		if velocity.length() > 6.0:
			_dir = velocity.normalized()
	else:
		velocity = d.limit_length() * velocidad * (1.25 if aguas.has("horchata") else 1.0)
		var carro := mundo.hallazgos.empujado(self)
		if carro:
			velocity = d.normalized() * mundo.hallazgos.paso_carrito if mundo.hallazgos.cabe(carro, d) else Vector2.ZERO
		velocity += _empuje
		move_and_slide()
	_empuje = _empuje.move_toward(Vector2.ZERO, 600.0 * delta)
	_pausa_accion = maxf(_pausa_accion - delta, 0.0)
	if aturdido > 0.0:
		return Vector2.ZERO
	if (quiere_atacar or Input.is_action_pressed("atacar")) and _pausa_golpe <= 0.0:
		golpear()
	elif not (quiere_interactuar or Input.is_action_pressed("interactuar")):
		_sostenido = false
	elif _pausa_accion <= 0.0:
		_pausa_accion = pausa_recolectar * (0.55 if aguas.has("limon") else 1.0)
		mundo.interactuar(not _sostenido)
		_sostenido = true
	return d


func maneja() -> bool:
	return vehiculo != null and vehiculo.conductor() == self


func subirse(v: Vehiculo) -> void:
	vehiculo = v
	velocity = Vector2.ZERO
	_empuje = Vector2.ZERO
	position = v.position
	_red_pos = position
	if maneja():
		($Forma.shape as CircleShape2D).radius = v.datos.radio
		_dir = v.rumbo
	if es_local and mundo.hud:
		mundo.hud.subio(v)


func bajarse() -> void:
	var v := vehiculo
	vehiculo = null
	velocity = Vector2.ZERO
	($Forma.shape as CircleShape2D).radius = 4.5
	position = mundo.vehiculos.salida(v)
	_red_pos = position
	sprite.show()


## Se cayó de la bici: queda en el suelo un momento.
func ver_caida() -> void:
	aturdido = mundo.vehiculos.segundos_caida
	if es_local:
		mundo.sacudir(5.0)


func recibir_posicion(pos: Vector2, dir: Vector2, mueve: bool) -> void:
	_red_pos = pos.clamp(Vector2.ZERO, Vector2(mundo.tamano * Mundo.T))
	_red_mueve = mueve
	if _t_golpe <= 0.0:
		_dir = dir


## El anfitrión coloca al jugador donde él mismo dice estar al hacer una acción.
func fijar_posicion(pos: Vector2) -> void:
	_red_pos = pos.clamp(Vector2.ZERO, Vector2(mundo.tamano * Mundo.T))
	position = _red_pos


# --- Solo en el anfitrión ------------------------------------------------------------

func _necesidades(delta: float) -> void:
	if estado == Estado.CAIDO and renace > 0.0:
		renace -= delta
		rescate = 1.0
		if renace <= 0.0:
			levantar(50.0)
			for z in mundo.combate._cerca(position, 55.0):
				z.recibir_dano(5, position.direction_to(z.position) * 220.0)
			Canal.efecto("agua", position, "¡Café!", Color("f6d64a"))
		return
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
	hambre = maxf(hambre - hambre_por_segundo * mundo.dificultad.hambre * (frio if con_frio else 1.0) * delta, 0.0)
	if _curacion > 0.0:
		var c := minf(_curacion, 5.0 * delta)
		_curacion -= c
		vida = minf(vida + c, tope_vida())
	if hambre <= 0.0:
		vida -= dano_por_hambre * delta
		if vida <= 0.0:
			_caer()


func alimentar(llena: float, cura: float) -> void:
	hambre = minf(hambre + llena, 100.0)
	_curacion += cura


func recibir_dano(cantidad: int, dir: Vector2) -> void:
	if muerto or escudo > 0.0:
		return
	if vehiculo and vehiculo.datos.resistencia > 0.0:
		# Dentro del camión los golpes los aguanta la lámina.
		mundo.vehiculos.desgastar(vehiculo, cantidad * vehiculo.datos.resistencia)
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
	renace = 3.0 if aguas.has("cafe") else 0.0
	if not aguas.is_empty():
		aguas.clear()
		avisar_equipo()
	mundo.vehiculos.bajar(self)
	estado = Estado.CAIDO
	Canal.efecto("muerte", position)
	mundo.revisar_derrota()


func levantar(con_vida: float) -> void:
	estado = Estado.ACTIVO
	vida = con_vida
	rescate = 0.0
	hambre = maxf(hambre, 25.0)


func curar(cantidad: float) -> void:
	vida = minf(vida + cantidad, tope_vida())


func avisar_equipo() -> void:
	actualizar_arma()
	mundo.mascotas.actualizar(self)
	Canal.equipo(id, equipo())
	if es_local:
		mundo.hud.cambio_equipo(armas.map(func(x: Dictionary) -> String: return x.id))


func adoptar(cual: String) -> void:
	var d: DatosMascota = mundo.mascotas_datos[cual]
	mascota = { "id": cual, "usos": d.usos }
	pausa_mascota = 0.0
	avisar_equipo()
	if es_local:
		mundo.hud.llego_mascota(d)


## Guarda un arma. Si ya trae dos, devuelve la que tenía en la mano para dejarla en el suelo.
func recibir_arma(que: String, usos: int, carga := 0) -> Dictionary:
	var antes := armas.map(func(x: Dictionary) -> String: return x.id)
	var nueva := { "c": "arma", "id": que, "usos": usos, "carga": carga }
	var suelta := {}
	if armas.size() < 2:
		armas.append(nueva)
		activa = armas.size()
	else:
		var lugar := maxi(activa, 1) - 1
		suelta = armas[lugar]
		armas[lugar] = nueva
		activa = lugar + 1
	actualizar_arma()
	Canal.equipo(id, equipo())
	if es_local:
		mundo.hud.cambio_equipo(antes)
	return suelta


func elegir_arma(i: int) -> void:
	if i >= 0 and i <= armas.size() and i != activa:
		activa = i
		avisar_equipo()


func gastar_arma() -> void:
	if activa == 0:
		return
	var a := armas[activa - 1]
	# El tepache perdona el desgaste, pero la carga de la espada ya cambió: hay que avisarla igual.
	if not (aguas.has("tepache") and randf() < 0.4):
		# El desgaste con decimales es una probabilidad: 1.25 gasta doble una de cada cuatro veces.
		var d := mundo.dificultad.desgaste
		a.usos -= int(d) + (1 if randf() < d - int(d) else 0)
		if a.usos <= 0:
			Canal.efecto("quiebre", position, "¡Se rompió!", Color("f08a2a"))
			armas.remove_at(activa - 1)
			activa = armas.size() # La otra arma, o el bate
	avisar_equipo()


## Cuenta los golpes de una espada mágica. Devuelve true cuando toca la habilidad.
func cargar_especial() -> bool:
	var cada := arma_actual().golpes_especial
	if activa == 0 or cada <= 0:
		return false
	var a := armas[activa - 1]
	a.carga = int(a.get("carga", 0)) + 1
	if a.carga < cada:
		return false
	a.carga = 0
	return true


func beber(que: String) -> void:
	aguas.append(que)
	if que == "jamaica":
		vida += 60.0
	avisar_equipo()


## Burbuja del Ajolote Sanador.
func _draw() -> void:
	if escudo > 0.0 and (escudo > 1.5 or int(escudo * 8.0) % 2 == 0):
		draw_circle(Vector2(0, -4), 13.0, Color(0.6, 0.9, 1.0, 0.2))
		draw_arc(Vector2(0, -4), 13.0, 0, TAU, 20, Color(0.75, 0.97, 1.0, 0.9), 1.0)
		draw_rect(Rect2(-6, -13, 3, 2), Color.WHITE)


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
	if vehiculo:
		var que := vehiculo.accion(self)
		if que == "claxon":
			_pausa_golpe = 0.9
			Canal.pedir("claxon")
			return
		if que == "":
			_pausa_golpe = 0.1
			if _pausa_nada <= 0.0:
				_pausa_nada = 1.5
				mundo.texto_flotante(position, "Desde aquí, solo armas de fuego", Interfaz.CLARO)
			return
	# Apuntado automático: el zombie más cercano al alcance del arma.
	var a := arma_actual()
	var z := mundo.combate.blanco(self, a)
	if z and maneja():
		pass # Se apunta sin cambiar de rumbo
	elif z:
		_dir = position.direction_to(z.position)
	elif not a.es_cuerpo():
		# Sin nadie a la vista no se gasta un tiro.
		_pausa_golpe = 0.1
		if _pausa_nada <= 0.0:
			_pausa_nada = 1.5
			mundo.texto_flotante(position, "Nada a la vista", Interfaz.CLARO)
		return
	if z == null and vehiculo == null:
		# Sin zombies cerca, se voltea al árbol o auto más cercano para sacarle algo.
		var r := mundo.recurso_al_alcance(position)
		if r:
			_dir = position.direction_to(r.position)
	var hacia := position.direction_to(z.position) if z else _dir
	mostrar_golpe(hacia)
	Canal.pedir("golpe", [hacia])


func mostrar_golpe(dir: Vector2) -> void:
	if not maneja():
		_dir = dir
	_dir_golpe = dir
	var a := arma_actual()
	_pausa_golpe = a.pausa * (0.7 if aguas.has("tamarindo") else 1.0)
	_t_golpe = minf(0.24, _pausa_golpe)
	Sonido.tocar(a.sonido)
	if not a.es_cuerpo():
		_destello.position = Vector2(0, -4) + dir * 14.0
		_destello.energy = 1.4


func comer() -> void:
	if muerto or mundo.inventario.comida <= 0 or (hambre > 95.0 and vida >= tope_vida()):
		Sonido.tocar("error")
		return
	Canal.pedir("comer")


func _fila() -> int:
	if absf(_dir.x) > absf(_dir.y):
		return 2
	return 0 if _dir.y > 0.0 else 1


func _animar(delta: float, d: Vector2) -> void:
	sprite.self_modulate.a = 0.35 if estado == Estado.FUERA else 1.0
	var sube := Vector2.ZERO
	if vehiculo:
		sprite.visible = vehiculo.datos.alto > 0.0
		sube = Vector2(0, -vehiculo.datos.alto)
		if not maneja():
			sube -= vehiculo.rumbo.normalized() * 6.0 # El copiloto va atrás
		d = Vector2.ZERO
	sprite.position = sube
	if aturdido > 0.0 and not muerto:
		sprite.frame = _fila() * 11 + 10
		arma.hide()
		return
	if muerto:
		if _anim < 100.0:
			_anim = 100.0
		_anim += delta
		sprite.frame = _fila() * 11 + 7 + mini(int((_anim - 100.0) * 6.0), 3)
		arma.hide()
		return
	if _anim >= 100.0:
		_anim = 0.0
	var a := arma_actual()
	var golpeando := _t_golpe > 0.0 and a.es_cuerpo()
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
	if vehiculo and not sprite.visible:
		arma.hide()
		return
	if golpeando:
		var t := 1.0 - _t_golpe / 0.24
		sprite.frame = _fila() * 11 + 4 + mini(int(t * 3.0), 2)
		arma.visible = true
		arma.flip_v = false
		arma.rotation = _dir_golpe.angle() + lerpf(-1.3, 1.3, t)
		arma.position = sube + Vector2(0, -4) + Vector2.from_angle(arma.rotation) * 5.0
		arma.show_behind_parent = _dir.y < -0.5
	else:
		sprite.frame = _fila() * 11 + int(_anim) % 4
		# Las de fuego se llevan siempre en la mano; las demás solo al golpear.
		arma.visible = not a.es_cuerpo()
		if arma.visible:
			arma.rotation = snappedf(_dir.angle(), PI / 8.0)
			arma.flip_v = _dir.x < -0.1
			arma.position = sube + Vector2(0, -2) + _dir.normalized() * (3.0 - _t_golpe * 14.0)
			arma.show_behind_parent = _dir.y < -0.5
