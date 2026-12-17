class_name Joystick extends Control
## Joystick flotante: aparece donde el pulgar toca la mitad izquierda.

const BASE := preload("res://arte/joystick_base.png")
const PERILLA := preload("res://arte/joystick_perilla.png")
const RADIO := 26.0

var valor := Vector2.ZERO
var reposo := Vector2(44, 136)
var _centro := Vector2(44, 136)
var _dedo := -1


func tomar(dedo: int, pos: Vector2) -> void:
	if _dedo != -1:
		return
	_dedo = dedo
	_centro = pos
	valor = Vector2.ZERO
	queue_redraw()


func _input(event: InputEvent) -> void:
	if _dedo == -1:
		return
	if event is InputEventScreenDrag and event.index == _dedo:
		var d: Vector2 = event.position - _centro
		# Si el dedo se sale, la base lo sigue.
		if d.length() > RADIO * 1.5:
			_centro = event.position - d.limit_length(RADIO * 1.5)
		valor = (d / RADIO).limit_length()
		if valor.length() < 0.2:
			valor = Vector2.ZERO
		queue_redraw()
	elif event is InputEventScreenTouch and event.index == _dedo and not event.pressed:
		soltar()


func soltar() -> void:
	_dedo = -1
	valor = Vector2.ZERO
	_centro = reposo
	queue_redraw()


func _draw() -> void:
	var tono := Color(1, 1, 1, 0.9 if _dedo != -1 else 0.5)
	draw_texture(BASE, (_centro - BASE.get_size() / 2.0).floor(), tono)
	draw_texture(PERILLA, (_centro + valor * RADIO - PERILLA.get_size() / 2.0).floor(), tono)
