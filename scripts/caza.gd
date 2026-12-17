class_name Caza extends Node
## Ataque aéreo: cada jugador se gana uno al eliminar 1250 zombies. La cuenta sigue de una partida a otra.

const AVION := preload("res://arte/caza.png")
const PASADAS := 3
const PUNTOS := 11 ## Bombas por pasada
const LARGO := 250.0 ## A cada lado de quien lo pidió
const ESPERA := 1.3 ## De que se pide a la primera pasada
const ENTRE := 1.05
const VUELO := 0.75 ## Lo que tarda en cruzar la zona

@export var meta := 1250
@export var maximo := 3 ## Cuántos se pueden guardar
@export var radio := 62.0
@export var dano := 80 ## Crece con las noches
@export var a_jefes := 0.06 ## Parte de la vida de un titán que quita cada bomba

var mundo: Mundo
var _bombas: Array[Dictionary] = [] ## {falta, pos, de}
var _pausa := 0.0
var _por_avisar := {}


## Anfitrión: se le cuenta un zombie a alguien.
func contar(j: Jugador, n := 1) -> void:
	j.racha += n
	if j.racha >= meta:
		j.racha -= meta
		if j.cazas < maximo:
			j.cazas += 1
			var quien := "Tienes" if not Red.activa else "%s tiene" % j.nombre
			mundo.hallazgos._anunciar("¡Ataque aéreo listo!", "%s un caza esperando la orden" % quien)
			j.avisar_equipo()
	_por_avisar[j.id] = true


func _physics_process(delta: float) -> void:
	if mundo == null or not mundo.es_servidor:
		return
	_pausa -= delta
	if _pausa <= 0.0 and not _por_avisar.is_empty():
		_pausa = 4.0
		for id in _por_avisar:
			if mundo.jugadores.has(id):
				Canal.equipo(id, mundo.jugadores[id].equipo())
		_por_avisar.clear()
	for b in _bombas.duplicate():
		b.falta -= delta
		if b.falta <= 0.0:
			_bombas.erase(b)
			mundo.autor = b.de if is_instance_valid(b.de) else null
			for z in mundo.combate._cerca(b.pos, radio):
				var golpe: int = ceili(z.vida_maxima * a_jefes) if z.datos.jefe else mundo.ciclo.vida_de(dano)
				z.recibir_dano(golpe, b.pos.direction_to(z.position) * 280.0)
			mundo.autor = null


func llamar(j: Jugador) -> void:
	if j.cazas <= 0 or not _bombas.is_empty():
		return
	j.cazas -= 1
	var pts := PackedVector2Array()
	var cerca := mundo.combate._cerca(j.position, LARGO)
	for k in PASADAS:
		# Cada pasada busca la fila con más zombies.
		var y: float = j.position.y + [-50.0, 50.0, 0.0][k]
		var mejor := 0
		for z in cerca:
			var n := cerca.filter(func(o: Zombie) -> bool: return absf(o.position.y - z.position.y) < radio * 0.7).size()
			var repetida := false
			for q in k:
				repetida = repetida or absf(pts[q * PUNTOS].y - z.position.y) < radio
			if n > mejor and not repetida:
				mejor = n
				y = z.position.y
		for i in PUNTOS:
			var x := lerpf(-LARGO, LARGO, float(i) / (PUNTOS - 1)) * (-1.0 if k % 2 else 1.0)
			pts.append(Vector2(j.position.x + x, y))
			_bombas.append({ "falta": hora(k, i), "pos": pts[-1], "de": j })
	ver(pts, j.nombre)
	Canal.caza(pts, j.nombre)
	j.avisar_equipo()


static func hora(pasada: int, i: int) -> float:
	return ESPERA + ENTRE * pasada + VUELO * (float(i) / (PUNTOS - 1)) + 0.12


func ver(pts: PackedVector2Array, _quien: String) -> void:
	mundo.hud.aviso("¡Ataque aéreo!", "Aquí Águila 13. Agáchense todos")
	Sonido.tocar("alarma")
	mundo.techos.add_sibling(Vuelo.crear(mundo, pts))


## El avión, su sombra y las explosiones. Solo dibujo.
class Vuelo extends Node2D:
	var mundo: Mundo
	var pts: PackedVector2Array
	var _t := 0.0
	var _hechas := 0
	var _sonadas := 0
	var _avion := Sprite2D.new()
	var _sombra := Sprite2D.new()

	static func crear(m: Mundo, p: PackedVector2Array) -> Vuelo:
		var v := Vuelo.new()
		v.mundo = m
		v.pts = p
		return v

	func _ready() -> void:
		_sombra.texture = AVION
		_sombra.modulate = Color(0, 0, 0, 0.35)
		_avion.texture = AVION
		_avion.scale = Vector2(1.5, 1.5)
		_avion.material = Mundo.SIN_SOMBRA
		for s in [_sombra, _avion]:
			s.hide()
			add_child(s)

	func _process(delta: float) -> void:
		_t += delta
		if _sonadas < PASADAS and _t > ESPERA + ENTRE * _sonadas - 0.5:
			_sonadas += 1
			Sonido.tocar("caza", 0.05)
		var k := clampi(int((_t - ESPERA + 0.3) / ENTRE), 0, PASADAS - 1)
		var u := (_t - ESPERA - ENTRE * k) / VUELO
		var a := pts[k * PUNTOS]
		var b := pts[k * PUNTOS + PUNTOS - 1]
		# Entra y sale bastante más allá de la pantalla.
		var p := a + (b - a) * (u * 1.0)
		var ver_avion := u > -0.6 and u < 1.7
		_avion.visible = ver_avion
		_sombra.visible = ver_avion
		_avion.flip_h = b.x < a.x
		_sombra.flip_h = _avion.flip_h
		_avion.position = p + Vector2(0, -34)
		_sombra.position = p + Vector2(0, 10)
		while _hechas < pts.size() and _t >= Caza.hora(_hechas / PUNTOS, _hechas % PUNTOS):
			EfectoArma.crear(mundo.efectos, "explosion", PackedVector2Array([pts[_hechas]]), Color("ffb040"), 0.45, 62.0)
			Sonido.tocar("explosion", 0.2)
			mundo.sacudir(5.0)
			_hechas += 1
		if _t > ESPERA + ENTRE * PASADAS + 1.0:
			queue_free()
