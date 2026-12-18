class_name EfectoArma extends Node2D
## Dibujos de disparos, explosiones y magia. Se ven brillantes aunque sea de noche y se borran solos.

const LUZ := preload("res://arte/luz.png")

var clase := ""
var puntos := PackedVector2Array()
var color := Color.WHITE
var radio := 0.0
var dura := 0.1
var _t := 0.0
var _luz: PointLight2D


static func crear(en: Node, que: String, pts: PackedVector2Array, tono: Color, tiempo: float, r := 0.0) -> EfectoArma:
	var e := EfectoArma.new()
	e.clase = que
	e.puntos = pts
	e.color = tono
	e.dura = maxf(tiempo, 0.03)
	e.radio = r
	en.add_child(e)
	return e


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = m
	if clase in ["orbe", "explosion", "agujero", "onda", "nube"]:
		_luz = PointLight2D.new()
		_luz.texture = LUZ
		_luz.color = color
		_luz.energy = 0.9
		_luz.texture_scale = 0.5 if clase == "orbe" else maxf(radio / 40.0, 0.5)
		_luz.position = puntos[0]
		add_child(_luz)


func _process(delta: float) -> void:
	_t += delta
	if _t >= dura:
		queue_free()
		return
	if _luz:
		_luz.position = puntos[0].lerp(puntos[-1], _t / dura)
		if clase != "orbe":
			_luz.energy = 0.9 * (1.0 - _t / dura) if not clase in ["agujero", "nube"] else 0.5
	queue_redraw()


func _draw() -> void:
	var p := _t / dura
	match clase:
		"bala":
			# Un trazo corto que recorre la línea.
			var a := puntos[0].lerp(puntos[1], p)
			draw_line(a, a + (puntos[1] - puntos[0]).limit_length(14.0), color, 1.0)
		"haz":
			draw_line(puntos[0], puntos[1], Color(color, 0.35), 5.0)
			draw_line(puntos[0], puntos[1], color, 2.0)
			draw_line(puntos[0], puntos[1], Color.WHITE, 1.0)
		"orbe":
			var c := puntos[0].lerp(puntos[1], p)
			var d := puntos[0].direction_to(puntos[1])
			for i in 4:
				draw_circle((c - d * i * 5.0).round(), 4.0 - i, Color(color, 0.8 - i * 0.2))
			draw_circle(c.round(), 2.0, Color.WHITE)
		"explosion":
			draw_circle(puntos[0], radio * minf(p * 2.5, 1.0), Color(color, 0.45 * (1.0 - p)))
			draw_arc(puntos[0], radio * minf(p * 2.0, 1.0), 0, TAU, 20, Color(Color.WHITE.lerp(color, p), 1.0 - p), 2.0)
		"onda":
			draw_arc(puntos[0], radio * p, 0, TAU, 20, Color(color, 1.0 - p), 3.0)
			for i in 8:
				var q := puntos[0] + Vector2.from_angle(i * TAU / 8.0 + 0.3) * radio * p
				draw_rect(Rect2(q.round() - Vector2.ONE, Vector2(3, 3)), Color(Color.WHITE, 1.0 - p))
		"marca":
			# Aquí va a caer algo: hay que quitarse.
			draw_circle(puntos[0], radio * p, Color(color, 0.25))
			draw_arc(puntos[0], radio, 0, TAU, 20, Color(1.0, 0.35, 0.3, 0.5 + 0.5 * absf(sin(_t * 14.0))), 1.0)
		"cono":
			# puntos: origen y dirección
			for i in 9:
				var ang := (puntos[1].angle()) + (i - 4) * 0.2
				var q := puntos[0] + Vector2.from_angle(ang) * radio * (0.3 + 0.7 * p)
				draw_rect(Rect2(q.round() - Vector2(2, 2), Vector2(5, 5) * (1.1 - p)), Color(color.lerp(Color("b8321c"), p), 1.0 - p * 0.7))
		"rayos":
			for i in puntos.size() - 1:
				var a := puntos[i]
				for k in 4:
					var b := puntos[i].lerp(puntos[i + 1], (k + 1) / 4.0)
					if k < 3:
						b += Vector2(randf_range(-4, 4), randf_range(-4, 4))
					draw_line(a, b, color, 2.0)
					draw_line(a, b, Color.WHITE, 1.0)
					a = b
		"tajo":
			var c := puntos[0].lerp(puntos[1], p)
			var ang := puntos[0].direction_to(puntos[1]).angle()
			draw_arc(c, 11.0, ang - 1.1, ang + 1.1, 10, Color(color, 1.0 - p * 0.6), 3.0)
			draw_arc(c, 10.0, ang - 0.8, ang + 0.8, 8, Color(Color.WHITE, 1.0 - p), 1.0)
		"nube":
			# Pedo de gato: bolitas verdes que se inflan y se mueven despacio.
			var a := minf(p * 5.0, 1.0) * (1.0 if p < 0.75 else (1.0 - p) / 0.25)
			draw_circle(puntos[0], radio * 0.9, Color(color, 0.18 * a))
			for i in 12:
				var ang := i * 2.4 + _t * (0.6 + (i % 3) * 0.3)
				var q := puntos[0] + Vector2.from_angle(ang) * radio * (0.25 + 0.6 * fmod(i * 0.37 + _t * 0.15, 1.0))
				draw_circle(q.round(), 3.0 + (i % 3), Color(color.lerp(Color("88b83a"), (i % 2) * 0.5), 0.55 * a))
		"agujero":
			var r := radio * 0.22 * (minf(p * 6.0, 1.0) if p < 0.85 else (1.0 - p) / 0.15)
			for i in 10:
				var fase := fmod(_t * 1.6 + i / 10.0, 1.0)
				var q := puntos[0] + Vector2.from_angle(i * 2.4 + _t * 4.0 + fase * 3.0) * lerpf(radio * 0.8, r, fase)
				draw_rect(Rect2(q.round(), Vector2(2, 2)), Color(color, fase))
			draw_circle(puntos[0], r + 2.0, color)
			draw_circle(puntos[0], r, Color("120a1c"))
