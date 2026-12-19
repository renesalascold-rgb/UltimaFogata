class_name BotonTactil extends Control
## Botón que funciona con varios dedos a la vez (los Button normales solo atienden uno).

signal pulsado
signal soltado

const FONDO := preload("res://arte/boton.png")

var redondo := true
var texto := ""
var icono: Texture2D
var escala_icono := 1
var pie := "" ## Texto pequeño abajo
var color_pie := Interfaz.CLARO
var apagado := false
var elegido := false
var barra := -1.0 ## De 0 a 1: cuánto le queda (armas); -1 = sin barra
var presionado := false
var _dedo := -1


static func crear(tam: Vector2, es_redondo := true) -> BotonTactil:
	var b := BotonTactil.new()
	b.size = tam
	b.custom_minimum_size = tam
	b.redondo = es_redondo
	b.mouse_filter = MOUSE_FILTER_IGNORE
	return b


func _input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch):
		return
	if event.pressed and _dedo == -1 and is_visible_in_tree() and get_global_rect().grow(2.0).has_point(event.position):
		_dedo = event.index
		presionado = true
		queue_redraw()
		get_viewport().set_input_as_handled()
		pulsado.emit()
	elif not event.pressed and event.index == _dedo:
		get_viewport().set_input_as_handled()
		soltar()
		soltado.emit()


func soltar() -> void:
	_dedo = -1
	presionado = false
	queue_redraw()


## Cambia el aspecto y solo redibuja si algo cambió.
func poner(nuevo_icono: Texture2D, nuevo_pie: String, color: Color, esta_apagado: bool) -> void:
	if icono != nuevo_icono or pie != nuevo_pie or color_pie != color or apagado != esta_apagado:
		icono = nuevo_icono
		pie = nuevo_pie
		color_pie = color
		apagado = esta_apagado
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if redondo:
		draw_texture_rect_region(FONDO, r, Rect2(40 if presionado else 0, 0, 40, 40))
	else:
		var fondo := Interfaz.FONDO
		fondo.a = 0.92
		if presionado or elegido:
			fondo = Color("5c3826")
		var borde := Interfaz.AMARILLO if elegido else Interfaz.BORDE
		# Esquinas redondas de un pixel, marco de madera y bisel: brillo arriba, sombra abajo.
		draw_rect(r.grow_individual(-1, 0, -1, 0), Interfaz.OSCURO)
		draw_rect(r.grow_individual(0, -1, 0, -1), Interfaz.OSCURO)
		draw_rect(r.grow(-1), borde)
		draw_rect(r.grow(-2), fondo)
		draw_rect(Rect2(2, 2, size.x - 4, 1), Color(0, 0, 0, 0.35) if presionado else Color(borde.lightened(0.4), 0.45))
		draw_rect(Rect2(2, size.y - 3, size.x - 4, 1), Color(0, 0, 0, 0.35))
	var tinte := Color(1, 1, 1, 0.35) if apagado else Color.WHITE
	if icono:
		var t := icono.get_size() * escala_icono
		var p := ((size - t) / 2.0).floor()
		if pie != "":
			p.y = 4.0
		draw_texture_rect(icono, Rect2(p, t), false, tinte)
	if barra >= 0.0:
		var bajo := barra < 0.25
		Interfaz.barra(self, Rect2(5, size.y - 6, size.x - 10, 3), barra, Interfaz.ROJO if bajo else Color("8fc878"))
	var fuente := get_theme_default_font()
	if texto != "":
		draw_string(fuente, Vector2(0, floorf(size.y / 2.0) + 3), texto, HORIZONTAL_ALIGNMENT_CENTER, size.x, 8, Color(Interfaz.CLARO, tinte.a))
	if pie != "":
		draw_string_outline(fuente, Vector2(0, size.y - 4), pie, HORIZONTAL_ALIGNMENT_CENTER, size.x, 8, 2, Interfaz.OSCURO)
		draw_string(fuente, Vector2(0, size.y - 4), pie, HORIZONTAL_ALIGNMENT_CENTER, size.x, 8, color_pie)
