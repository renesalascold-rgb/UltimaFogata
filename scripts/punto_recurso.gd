class_name PuntoRecurso extends StaticBody2D
## Árbol, auto, arbusto... Se agota y reaparece unos días después.

var datos: DatosRecurso
var celda := Vector2i.ZERO
var queda := 0
var vuelve_el_dia := 0

@onready var sprite: Sprite2D = $Sprite
@onready var forma: CollisionShape2D = $Forma


func preparar(tipo: DatosRecurso, en_celda: Vector2i) -> void:
	datos = tipo
	celda = en_celda
	queda = tipo.cantidad


func _ready() -> void:
	sprite.texture = datos.textura
	# La base del dibujo queda alineada con la base de la casilla.
	sprite.offset.y = 8.0 - datos.textura.get_height() / 2.0
	forma.disabled = not datos.solido
	if datos.ancho > 1:
		var r := RectangleShape2D.new()
		r.size = Vector2(16 * datos.ancho - 2, 13)
		forma.shape = r
	actualizar()


func actualizar() -> void:
	sprite.frame = 0 if queda > 0 else 1


## Saca una unidad. `dia` sirve para calcular cuándo reaparece.
func recolectar(dia: int) -> void:
	queda -= 1
	if queda <= 0:
		vuelve_el_dia = dia + randi_range(3, 4)
	_temblar()
	actualizar()


## En los clientes: lo que queda según el anfitrión.
func imponer(nuevo: int) -> void:
	if nuevo < queda:
		_temblar()
	queda = nuevo
	actualizar()


func _temblar() -> void:
	var t := create_tween()
	t.tween_property(sprite, "offset:x", 1.0, 0.04)
	t.tween_property(sprite, "offset:x", -1.0, 0.06)
	t.tween_property(sprite, "offset:x", 0.0, 0.04)


## Devuelve true si reapareció.
func revisar_dia(dia: int) -> bool:
	if queda > 0 or dia < vuelve_el_dia:
		return false
	queda = datos.cantidad
	actualizar()
	return true
