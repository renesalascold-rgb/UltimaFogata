extends Node
## Autoload: reproduce efectos con unas cuantas voces compartidas.

const VOCES := 10
var _voces: Array[AudioStreamPlayer] = []
var _sonidos := {}
var _ultimo := {}


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for i in VOCES:
		var v := AudioStreamPlayer.new()
		add_child(v)
		_voces.append(v)


func tocar(nombre: String, tono := 0.08) -> void:
	if not Juego.sonido_activo:
		return
	# Evita que 20 zombies suenen a la vez.
	var ahora := Time.get_ticks_msec()
	if ahora - int(_ultimo.get(nombre, -1000)) < 60:
		return
	_ultimo[nombre] = ahora
	if not _sonidos.has(nombre):
		_sonidos[nombre] = load("res://sonido/%s.wav" % nombre)
	for v in _voces:
		if not v.playing:
			v.stream = _sonidos[nombre]
			v.pitch_scale = randf_range(1.0 - tono, 1.0 + tono)
			v.play()
			return
