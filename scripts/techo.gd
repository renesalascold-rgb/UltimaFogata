class_name Techo extends Node2D
## Techo de un edificio. Se abre cuando el jugador de este aparato está adentro.

const TEXTURA := preload("res://arte/techos.png")
const ESTILOS := ["teja", "pizarra", "azul", "lamina", "blanco"]

var rect := Rect2i()
var estilo := 0
var _puertas := {} ## Casillas abiertas en la orilla: ahí no hay techo
var _abierto := false


static func crear(datos: Dictionary, mapa: Mapa) -> Techo:
	var t := Techo.new()
	t.rect = datos.rect
	t.estilo = maxi(ESTILOS.find(datos.techo), 0)
	t.position = Vector2(t.rect.position) * Mundo.T
	for y in t.rect.size.y:
		for x in t.rect.size.x:
			var orilla := x == 0 or y == 0 or x == t.rect.size.x - 1 or y == t.rect.size.y - 1
			if orilla and not mapa.letra(t.rect.position + Vector2i(x, y)) in ["#", "W"]:
				t._puertas[Vector2i(x, y)] = true
	if datos.letrero != "":
		var l := Interfaz.etiqueta(datos.letrero, 16, Interfaz.CLARO)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.add_child(l)
		l.size = Vector2(t.rect.size.x * Mundo.T, 20)
		l.position = Vector2(0, (t.rect.size.y - 1) * Mundo.T / 2.0 - 10).floor()
	return t


func _draw() -> void:
	# La última fila es la fachada: queda a la vista.
	var alto := rect.size.y - 1
	for y in alto:
		for x in rect.size.x:
			if _puertas.has(Vector2i(x, y)):
				continue
			var px := 0 if x == 0 else (2 if x == rect.size.x - 1 else 1)
			var py := 0 if y == 0 else (2 if y == alto - 1 else 1)
			draw_texture_rect_region(TEXTURA, Rect2(x * 16, y * 16, 16, 16), Rect2(estilo * 48 + px * 16, py * 16, 16, 16))
	draw_rect(Rect2(0, alto * 16, rect.size.x * 16, 2), Color(0, 0, 0, 0.35)) # Sombra sobre la fachada


func revisar(celda: Vector2i) -> void:
	var adentro := rect.has_point(celda)
	if adentro != _abierto:
		_abierto = adentro
		create_tween().tween_property(self, "modulate:a", 0.0 if adentro else 1.0, 0.2)
