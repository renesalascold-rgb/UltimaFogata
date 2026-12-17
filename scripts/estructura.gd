class_name Estructura extends StaticBody2D
## Una pieza ya construida en el mapa.

signal destruida(estructura: Estructura)
signal vida_cambiada(estructura: Estructura) ## Solo en el anfitrión

const GRIETAS := preload("res://arte/grietas.png")
const LUZ := preload("res://arte/luz.png")

var datos: DatosPieza
var celda := Vector2i.ZERO
var vida := 1
var _recarga := 0.0
var _anim := 0.0
var _dano: Sprite2D

@onready var sprite: Sprite2D = $Sprite
@onready var forma: CollisionShape2D = $Forma


func preparar(pieza: DatosPieza, en_celda: Vector2i) -> void:
	datos = pieza
	celda = en_celda
	vida = pieza.vida


func _ready() -> void:
	sprite.texture = datos.textura
	sprite.hframes = datos.cuadros
	# Capa 1: detiene a todos. Capa 2: solo a los zombies (puertas).
	collision_layer = 0 if not datos.bloquea else (2 if datos.es_puerta else 1)
	forma.disabled = not datos.bloquea
	_dano = Sprite2D.new()
	_dano.texture = GRIETAS
	_dano.hframes = 2
	_dano.visible = false
	add_child(_dano)
	if datos.luz > 0.0:
		var luz := PointLight2D.new()
		luz.texture = LUZ
		luz.texture_scale = datos.luz
		luz.color = Color(1.0, 0.72, 0.4)
		luz.energy = 1.05
		luz.name = "Luz"
		add_child(luz)
	_actualizar_grietas()


func _process(delta: float) -> void:
	_recarga = maxf(_recarga - delta, 0.0)
	if datos.dano > 0:
		sprite.frame = 1 if _recarga > 0.4 else 0
	elif datos.cuadros > 1:
		_anim += delta * 7.0
		sprite.frame = int(_anim) % datos.cuadros


func lista() -> bool:
	return datos.dano > 0 and _recarga <= 0.0


## Para trampas: hiere a los zombies que estén encima.
func intentar_trampa(zombies: Array) -> void:
	if datos.dano <= 0 or _recarga > 0.0:
		return
	var golpeo := false
	for z: Zombie in zombies:
		if z.vivo() and z.position.distance_squared_to(position) < 100.0:
			z.recibir_dano(datos.dano, Vector2.ZERO)
			golpeo = true
	if golpeo:
		_recarga = 0.8
		recibir_dano(4)


func recibir_dano(cantidad: int) -> void:
	if vida <= 0:
		return
	vida -= cantidad
	if vida <= 0:
		Sonido.tocar("romper")
		destruida.emit(self)
	else:
		_ver_dano()
		vida_cambiada.emit(self)


func _ver_dano() -> void:
	sprite.modulate = Color(1.6, 1.3, 1.3)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.15)
	if datos.dano <= 0:
		Sonido.tocar("madera")
	_actualizar_grietas()


## En los clientes: la vida que manda el anfitrión.
func imponer_vida(nueva: int) -> void:
	var bajo := nueva < vida
	vida = nueva
	if bajo:
		_ver_dano()
		if datos.dano > 0:
			_recarga = 0.8 # Muestra las púas
	_actualizar_grietas()


## Como nueva.
func restaurar() -> void:
	if danada():
		vida = datos.vida
		_actualizar_grietas()
		vida_cambiada.emit(self)


func danada() -> bool:
	return vida < datos.vida


func reparar() -> void:
	vida = mini(vida + ceili(datos.vida * 0.4), datos.vida)
	_actualizar_grietas()
	vida_cambiada.emit(self)


func _actualizar_grietas() -> void:
	var p := float(vida) / datos.vida
	_dano.visible = p < 0.7
	_dano.frame = 1 if p < 0.35 else 0
