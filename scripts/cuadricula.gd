class_name Cuadricula extends Node2D
## Marca las casillas donde cabe la pieza elegida.

var mundo: Mundo
var pieza: DatosPieza ## null = modo demoler
var _tiempo := 0.0


func _process(delta: float) -> void:
	_tiempo -= delta
	if visible and _tiempo <= 0.0:
		_tiempo = 0.15
		queue_redraw()


func _draw() -> void:
	if mundo == null:
		return
	var base := Mundo.a_celda(mundo.jugador.position)
	for dy in range(-6, 7):
		for dx in range(-6, 7):
			var c := base + Vector2i(dx, dy)
			if Mundo.centro(c).distance_to(mundo.jugador.position) > Mundo.ALCANCE_CONSTRUIR * Mundo.T:
				continue
			var r := Rect2(Vector2(c) * Mundo.T + Vector2.ONE, Vector2(14, 14))
			if pieza == null:
				if mundo.estructuras.has(c):
					draw_rect(r, Color(0.9, 0.3, 0.3, 0.45))
			elif mundo.motivo_no_construir(pieza, c) == "":
				draw_rect(r, Color(0.6, 0.9, 0.5, 0.16))
				draw_rect(Rect2(r.position + Vector2(6, 6), Vector2(2, 2)), Color(0.8, 1.0, 0.7, 0.6))
