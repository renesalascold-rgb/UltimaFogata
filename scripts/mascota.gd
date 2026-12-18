class_name Mascota extends Node2D
## La mascota que sigue a un jugador. Es solo dibujo: el daño lo resuelve mascotas.gd en el anfitrión.

const HUEVO := preload("res://arte/huevo.png")
const PLASTA := preload("res://arte/plasta.png")

var mundo: Mundo
var dueno: Jugador
var datos: DatosMascota
var _sprite := Sprite2D.new()
var _anim := 0.0
var _mira := 1.0
var _hablar := randf_range(5.0, 12.0)
# Poder en curso
var _t := -1.0
var _pts := PackedVector2Array()
var _ang := 0.0
var _origen := Vector2.ZERO
var _hechos := 0


static func crear(m: Mundo, j: Jugador, d: DatosMascota) -> Mascota:
	var x := Mascota.new()
	x.mundo = m
	x.dueno = j
	x.datos = d
	x.position = j.position + Vector2(-14, 2)
	return x


func _ready() -> void:
	_sprite.texture = datos.textura
	_sprite.hframes = 4
	_sprite.offset.y = -6.0
	add_child(_sprite)
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = m # Los rayos brillan de noche; el sprite conserva su luz normal


func ocupada() -> bool:
	return _t >= 0.0


func poder(pts: PackedVector2Array, ang: float) -> void:
	_t = 0.0
	_pts = pts
	_ang = ang
	_origen = dueno.position
	_hechos = 0
	Sonido.tocar(datos.sonido, 0.05)
	mundo.texto_flotante(position + Vector2(0, -6), "¡%s!" % datos.voz.to_upper(), datos.color)


func _process(delta: float) -> void:
	if not is_instance_valid(dueno):
		queue_free()
		return
	if _t >= 0.0:
		_t += delta
		_mover_poder(delta)
		queue_redraw()
		if _t >= datos.dura:
			_t = -1.0
			_sprite.rotation = 0.0
			_sprite.scale = Vector2.ONE
		return
	# Camina detrás de su dueño, dando saltitos.
	var lado := -1.0 if dueno._dir.x > 0.0 else 1.0
	var meta := dueno.position + Vector2(15.0 * lado, 3.0)
	var d := position.distance_to(meta)
	if d > 120.0:
		position = meta
	var antes := position
	if d > 4.0:
		position = position.move_toward(meta, minf(d * 5.0, 130.0) * delta)
	var camina := position.distance_to(antes) > 0.15
	if camina:
		_mira = signf(position.x - antes.x) if absf(position.x - antes.x) > 0.05 else _mira
		_anim += delta * 9.0
	_sprite.frame = int(_anim) % 2 if camina else 0
	_sprite.flip_h = _mira < 0.0
	_sprite.offset.y = -6.0 - (absf(sin(_anim * 1.6)) * 3.0 if camina else 0.0)
	_hablar -= delta
	if _hablar <= 0.0:
		_hablar = randf_range(12.0, 28.0)
		mundo.texto_flotante(position, datos.voz, Interfaz.CLARO)


func _mover_poder(delta: float) -> void:
	_sprite.frame = 2
	match datos.id:
		"gato":
			# Flota y gira mientras dispara.
			position = position.lerp(dueno.position + Vector2(0, -4), 1.0 - exp(-12.0 * delta))
			_sprite.offset.y = -14.0 + sin(_t * 12.0) * 2.0
			_sprite.flip_h = cos(Mascotas.angulo_gato(_ang, _t / datos.dura)) < 0.0
			if int(_t * 12.0) > _hechos:
				_hechos = int(_t * 12.0)
				Sonido.tocar("laser", 0.15)
				mundo.sacudir(2.0)
		"perro":
			_sprite.scale = Vector2.ONE * (1.0 + 0.5 * absf(sin(_t * PI / 0.4)))
			if int(_t / 0.4) >= _hechos and _hechos < 3:
				_hechos += 1
				Sonido.tocar("ladrido", 0.1)
				mundo.sacudir(5.0)
				EfectoArma.crear(mundo.efectos, "onda", PackedVector2Array([position + Vector2(0, -5)]), datos.color, 0.45, 150.0)
				mundo.texto_flotante(position + Vector2(randf_range(-24, 24), randf_range(-14, 0)), "¡GUAU!", datos.color)
		"gallina":
			_sprite.offset.y = -6.0 - absf(sin(_t * 14.0)) * 5.0
			for i in range(_hechos, _pts.size()):
				if _t < Mascotas.hora_huevo(i):
					break
				_hechos = i + 1
				EfectoArma.crear(mundo.efectos, "explosion", PackedVector2Array([_pts[i]]), Color("ffb040"), 0.4, 38.0)
				Sonido.tocar("explosion", 0.2)
				mundo.sacudir(4.0)
		"ajolote":
			_sprite.offset.y = -6.0 - absf(sin(_t * 9.0)) * 6.0
			if _t >= 0.3 and _hechos == 0:
				_hechos = 1
				EfectoArma.crear(mundo.efectos, "onda", PackedVector2Array([position + Vector2(0, -5)]), Color("7fd8f0"), 0.7, 130.0)
				EfectoArma.crear(mundo.efectos, "onda", PackedVector2Array([position + Vector2(0, -5)]), datos.color, 1.0, 100.0)
		"burro":
			var p := Mascotas.lugar_burro(_origen, _ang, _t / datos.dura)
			_mira = 1.0 if p.x >= position.x else -1.0
			position = p
			_sprite.flip_h = _mira < 0.0
			_sprite.offset.y = -6.0 - absf(sin(_t * 26.0)) * 4.0
			_sprite.rotation = sin(_t * 26.0) * 0.25
			if int(_t * 10.0) > _hechos:
				_hechos = int(_t * 10.0)
				mundo.sacudir(3.0)
				Sonido.tocar("golpe", 0.2)
				EfectoArma.crear(mundo.efectos, "explosion", PackedVector2Array([position]), Color("b8a890"), 0.25, 14.0)
		"paloma":
			_sprite.frame = 2 + int(_t * 14.0) % 2
			# Va de un blanco al siguiente por arriba.
			var i := clampi(int((_t - 0.2) / 0.14), 0, _pts.size() - 1)
			if not _pts.is_empty():
				var meta := _pts[i] + Vector2(0, -46)
				_sprite.flip_h = meta.x < position.x
				position = position.lerp(meta, 1.0 - exp(-11.0 * delta))
			for k in range(_hechos, _pts.size()):
				if _t < Mascotas.hora_plasta(k):
					break
				_hechos = k + 1
				Sonido.tocar("plaf", 0.25)
				EfectoArma.crear(mundo.efectos, "explosion", PackedVector2Array([_pts[k]]), Color("f4f6ea"), 0.3, 26.0)
				_mancha(_pts[k])
		"tortuga":
			_sprite.offset.y = -8.0 + sin(_t * 6.0) * 2.0
			if _hechos == 0:
				_hechos = 1
				for r: float in [90.0, 200.0]:
					EfectoArma.crear(mundo.efectos, "onda", PackedVector2Array([position + Vector2(0, -5)]), datos.color, 0.5 + r / 200.0, r)
			if _t > 0.75 and _hechos == 1:
				_hechos = 2
				mundo.texto_flotante(position, "El tiempo no existe", datos.color)


func _mancha(p: Vector2) -> void:
	var s := Sprite2D.new()
	s.texture = PLASTA
	s.position = p
	s.flip_h = randf() < 0.5
	mundo.efectos.add_child(s)
	var t := s.create_tween()
	t.tween_interval(3.0)
	t.tween_property(s, "modulate:a", 0.0, 1.0)
	t.tween_callback(s.queue_free)


func _draw() -> void:
	if _t < 0.0:
		return
	match datos.id:
		"gato":
			var dir := Vector2.from_angle(Mascotas.angulo_gato(_ang, _t / datos.dura))
			var c := Vector2(0, -16) + Vector2(_sprite.offset.x, _sprite.offset.y + 14.0)
			for ojo: float in [-2.5, 2.5]:
				var a := c + dir.orthogonal() * ojo
				var b := a + dir * Mascotas.ALCANCE_GATO
				draw_line(a, b, Color(1.0, 0.2, 0.15, 0.35), 8.0)
				draw_line(a, b, Color(1.0, 0.35, 0.2), 4.0)
				draw_line(a, b, Color(1.0, 0.95, 0.8), 1.0)
		"gallina":
			# Los huevos salen volando y se quedan parpadeando.
			for i in _pts.size():
				if i < _hechos:
					continue
				var sale := 0.06 * i
				var u := clampf((_t - sale) / 0.4, 0.0, 1.0)
				if u <= 0.0:
					continue
				var p := Vector2(0, -6).lerp(_pts[i] - position, u) + Vector2(0, -sin(u * PI) * 30.0)
				var rojo := u >= 1.0 and fmod(_t * 10.0, 2.0) < 1.0
				draw_texture(HUEVO, (p - Vector2(4, 6)).round(), Color(2.0, 0.5, 0.4) if rojo else Color.WHITE)
		"paloma":
			for i in _pts.size():
				var falta := Mascotas.hora_plasta(i) - _t
				if falta > 0.0 and falta < 0.22:
					var p := _pts[i] - position + Vector2(0, -46.0 * falta / 0.22)
					draw_rect(Rect2(p.round() - Vector2(1, 3), Vector2(3, 5)), Color.WHITE)
