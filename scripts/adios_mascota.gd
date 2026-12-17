class_name AdiosMascota extends Node2D
## La salida ridícula de cada mascota cuando se le acaban los usos. Solo es dibujo.

const PEDO := preload("res://arte/nube_pedo.png")
const OVNI := preload("res://arte/ovni.png")

var mundo: Mundo
var datos: DatosMascota
var _t := 0.0
var _o := Vector2.ZERO ## Donde empezó
var _s := Sprite2D.new()
var _extra := Sprite2D.new()
var _hechos := {}
var _humo: Array = [] ## [posición, velocidad, edad, escala, textura o color]


static func crear(m: Mundo, d: DatosMascota, pos: Vector2) -> AdiosMascota:
	var a := AdiosMascota.new()
	a.mundo = m
	a.datos = d
	a._o = pos
	return a


func _ready() -> void:
	_s.texture = datos.textura
	_s.hframes = 4
	_s.position = _o + Vector2(0, -6)
	add_child(_s)
	_extra.visible = false
	add_child(_extra)


## Devuelve true una sola vez, cuando pasa el segundo indicado.
func _al(seg: float) -> bool:
	if _t < seg or _hechos.has(seg):
		return false
	_hechos[seg] = true
	return true


func _di(texto: String, donde := Vector2(0, -8)) -> void:
	mundo.texto_flotante(_s.position + donde, texto, datos.color)


func _nube(vel: Vector2, escala := 1.0) -> void:
	_humo.append([_s.position, vel, 0.0, escala, PEDO])


func _chispa(color: Color, vel: Vector2) -> void:
	_humo.append([_s.position, vel, 0.3, 1.0, color])


func _process(delta: float) -> void:
	_t += delta
	_s.frame = 3
	call("_" + datos.id, delta)
	for h in _humo:
		h[0] += h[1] * delta
		h[2] += delta
	_humo = _humo.filter(func(h: Array) -> bool: return h[2] < 1.2)
	queue_redraw()
	if _t > 4.5:
		queue_free()


func _draw() -> void:
	for h in _humo:
		var a: float = 1.0 - h[2] / 1.2
		if h[4] is Texture2D:
			var l: float = 10.0 * h[3] * (1.0 + h[2])
			draw_texture_rect(h[4], Rect2((h[0] - Vector2(l, l) / 2.0).round(), Vector2(l, l).round()), false, Color(1, 1, 1, a))
		else:
			draw_rect(Rect2(h[0].round(), Vector2(3, 3)), Color(h[4], a))
	if datos.id == "gallina" and _t > 0.8 and _t < 2.2:
		var p := _extra.position + Vector2(0, 5)
		draw_colored_polygon(PackedVector2Array([p + Vector2(-5, 0), p + Vector2(5, 0), _o + Vector2(16, 2), _o + Vector2(-16, 2)]), Color(0.7, 1.0, 0.9, 0.35 + 0.1 * sin(_t * 30.0)))
	elif datos.id == "ajolote" and _t > 0.2 and _t < 2.6:
		var r := minf((_t - 0.2) * 24.0, 13.0)
		draw_arc(_s.position, r, 0, TAU, 20, Color(0.7, 0.95, 1.0, 0.9), 1.0)
		draw_circle(_s.position, r, Color(0.6, 0.9, 1.0, 0.22))
		draw_rect(Rect2(_s.position + Vector2(-r * 0.5, -r * 0.6), Vector2(3, 2)), Color.WHITE)


## Se agacha, se echa un pedo y sale volando como cohete.
func _gato(_d: float) -> void:
	if _t < 0.8:
		_s.scale = Vector2(1.0 + _t * 0.3, 1.0 - _t * 0.35)
		_s.position.x = _o.x + sin(_t * 60.0) * _t * 2.0
		if _al(0.1): _di("Mmmmh...")
		return
	if _al(0.8):
		Sonido.tocar("pedo", 0.05)
		mundo.sacudir(4.0)
		_di("¡PRRRRT!", Vector2(0, 8))
		for i in 9: _nube(Vector2(randf_range(-45, 45), randf_range(5, 40)), 1.6)
		_s.scale = Vector2.ONE
	var u := _t - 0.8
	_s.position = _o + Vector2(sin(u * 5.0) * (14.0 + u * 22.0), -6.0 - u * u * 62.0 - u * 20.0)
	_s.rotation = sin(u * 5.0) * 0.9 + u * u * 1.6
	if int(_t * 18.0) % 2 == 0 and u < 2.4: _nube(Vector2(randf_range(-8, 8), 30), 0.8)
	if _al(1.9):
		Sonido.tocar("pedo", 0.25)
		_di("prt")


## Se persigue la cola hasta volverse helicóptero.
func _perro(_d: float) -> void:
	var giro := _t * _t * 5.0
	if _t < 1.7:
		_s.position = _o + Vector2(cos(giro) * 7.0, -6.0 + sin(giro) * 3.0)
		_s.flip_h = sin(giro) > 0.0
		_s.frame = int(_t * 12.0) % 2
		if _al(0.2): _di("¿Y esa cola?")
		return
	if _al(1.7):
		Sonido.tocar("ladrido", 0.1)
		_di("¡Despego!")
	var u := _t - 1.7
	_s.frame = 2
	_s.flip_h = int(_t * 26.0) % 2 == 0
	_s.position = _o + Vector2(sin(u * 4.0) * 16.0, -6.0 - u * u * 55.0)
	if int(_t * 20.0) % 3 == 0: _chispa(Color("cfc4b0"), Vector2(randf_range(-70, 70), 18))


## Se la lleva un ovni.
func _gallina(d: float) -> void:
	_extra.texture = OVNI
	_extra.visible = true
	if _t < 0.8:
		_extra.position = _o + Vector2(0, lerpf(-190.0, -62.0, ease(_t / 0.8, 0.3)))
		_s.frame = int(_t * 6.0) % 2
		if _al(0.1):
			Sonido.tocar("ovni")
			_di("¿Coc?")
	elif _t < 2.2:
		var u := (_t - 0.8) / 1.4
		_extra.position = _o + Vector2(sin(_t * 8.0) * 2.0, -62.0)
		_s.position = _o + Vector2(sin(_t * 10.0) * 3.0, lerpf(-6.0, -58.0, u))
		_s.rotation = u * TAU * 2.0
		_s.scale = Vector2.ONE * (1.0 - u * 0.8)
		if _al(1.1):
			Sonido.tocar("cacareo")
			_di("¡COOOC!")
	else:
		_s.hide()
		_extra.position += Vector2(420.0 * (_t - 2.1), -160.0 * (_t - 2.1)) * d * 6.0
		if _al(2.25): mundo.texto_flotante(_o, "...", Interfaz.CLARO)


## Sube en una burbuja, se revienta y se va nadando en el aire.
func _ajolote(_d: float) -> void:
	if _t < 2.6:
		_s.position = _o + Vector2(sin(_t * 2.5) * 10.0, -6.0 - maxf(_t - 0.3, 0.0) * 26.0)
		_s.rotation = sin(_t * 3.0) * 0.3
		if _al(0.1):
			Sonido.tocar("burbuja")
			_di("blub")
		return
	if _al(2.6):
		Sonido.tocar("plaf")
		_di("¡Plop!")
		for i in 10: _chispa(Color("bff0ff"), Vector2.from_angle(i * 0.63) * 50.0)
	var u := _t - 2.6
	_s.frame = int(_t * 10.0) % 2
	_s.rotation = sin(_t * 14.0) * 0.2
	_s.position = _o + Vector2(sin(6.5) * 10.0 + u * u * 110.0, -66.0 + sin(_t * 9.0) * 5.0 - u * 12.0)


## Se pone lentes y se va caminando hacia atrás.
func _burro(_d: float) -> void:
	if _t < 0.9:
		if _al(0.1): _di("Trabajo hecho")
		_s.position.y = _o.y - 6.0
		return
	if _al(0.9): Sonido.tocar("rebuzno", 0.1)
	if _al(1.8): _di("¡Ahí nos vidrios!")
	# Mira a la derecha y se desliza a la izquierda.
	var u := _t - 0.9
	_s.position = _o + Vector2(-u * 62.0, -6.0 - absf(sin(u * 9.0)) * 2.0)
	_s.rotation = sin(u * 9.0) * 0.08
	if int(_t * 10.0) % 3 == 0: _chispa(Color("d8ccb0"), Vector2(20, -6))


## Te roba una lata de comida.
func _paloma(_d: float) -> void:
	_extra.texture = preload("res://arte/iconos.png")
	_extra.region_enabled = true
	_extra.region_rect = Rect2(Interfaz.NOMBRES.find("comida") * 12, 0, 12, 12)
	_extra.visible = _t > 0.5
	if _t < 0.9:
		_s.frame = int(_t * 8.0) % 2
		if _al(0.2): _di("Me llevo esto")
	else:
		if _al(0.9): Sonido.tocar("arrullo")
		if _al(1.6): _di("¡Gracias por la lata!")
		var u := _t - 0.9
		_s.frame = 2 + int(_t * 16.0) % 2
		# Pesa mucho: sube a tirones.
		_s.position = _o + Vector2(u * 34.0 + sin(u * 3.0) * 8.0, -6.0 - u * 34.0 - u * u * 12.0 + absf(sin(u * 7.0)) * 12.0)
	_extra.position = _s.position + Vector2(2, 12)


## La más lenta se va a toda velocidad.
func _tortuga(_d: float) -> void:
	if _t < 1.3:
		_s.position = _o + Vector2(randf_range(-1, 1) * _t * 2.0, -6.0 + randf_range(-1, 1) * _t)
		if _al(0.1):
			_di("Brum... brum...")
			Sonido.tocar("motor", 0.0)
		if int(_t * 16.0) % 2 == 0: _chispa(Color("9a94a0"), Vector2(-40, -12))
		return
	if _al(1.3):
		Sonido.tocar("explosion", 0.1)
		mundo.sacudir(6.0)
		_di("¡ADIÓS, LENTOS!")
	var u := _t - 1.3
	_s.position = _o + Vector2(u * u * 900.0 + u * 120.0, -6.0)
	for i in 3: _chispa([Color("ffd75a"), Color("f07a24"), Color("b8321c")][i], Vector2(randf_range(-90, -20), randf_range(-22, 14)))
