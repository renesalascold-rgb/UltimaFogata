class_name Vehiculo extends Node2D
## Una patineta, bici, moto o el camión. Mientras alguien maneja, sigue a esa persona:
## quien conduce se mueve en su propio aparato, igual que a pie.

var mundo: Mundo
var id := 0
var datos: DatosVehiculo
var vida := 0.0
var gas := 0.0
var visto := false ## Ya sale en el mapa
var ocupantes: Array[int] = [] ## Ids de jugadores; el primero maneja
var rapidez := 0.0
var rumbo := Vector2.RIGHT
var golpeados := {} ## Índice de zombie → cuándo, para no contarlo dos veces
var por_avisar := false
var _antes := Vector2.ZERO
var _anim := 0.0
var _motor := 0.0
var _sprite := Sprite2D.new()
var _luz: PointLight2D


static func desde(m: Mundo, f: Dictionary) -> Vehiculo:
	var v := Vehiculo.new()
	v.mundo = m
	v.datos = m.vehiculos_datos[f.tipo]
	v.position = Vector2(f.px, f.py)
	v.rumbo = Vector2.from_angle(f.ang)
	v._antes = v.position
	v.leer(f)
	return v


func leer(f: Dictionary) -> void:
	id = int(f.id)
	vida = f.vida
	gas = f.gas
	visto = f.visto
	if f.ocupantes.is_empty():
		position = Vector2(f.px, f.py)
		rumbo = Vector2.from_angle(f.ang)


func ficha() -> Dictionary:
	return { "id": id, "tipo": datos.id, "px": position.x, "py": position.y, "ang": rumbo.angle(), "vida": vida, "gas": gas, "visto": visto, "ocupantes": ocupantes.duplicate() }


func _ready() -> void:
	_sprite.texture = datos.textura
	_sprite.hframes = 2
	_sprite.vframes = 3
	_sprite.offset.y = datos.radio + 1.0 - datos.textura.get_height() / 6.0
	add_child(_sprite)
	if datos.faro > 0.0:
		_luz = PointLight2D.new()
		_luz.texture = preload("res://arte/luz.png")
		_luz.texture_scale = datos.faro
		_luz.color = Color(1.0, 0.92, 0.7)
		_luz.visible = false
		add_child(_luz)


func conductor() -> Jugador:
	return mundo.jugadores.get(ocupantes[0]) if not ocupantes.is_empty() else null


## Qué puede hacer con el botón de atacar quien va arriba: "atacar", "claxon" o "" (nada).
func accion(j: Jugador) -> String:
	if datos.armas == "todo":
		return "atacar"
	if conductor() == j:
		return "claxon"
	return "" if j.arma_actual().es_cuerpo() else "atacar"


func tope() -> float:
	if datos.tanque > 0.0 and gas <= 0.0:
		return 24.0 # Sin gasolina, a empujar
	return datos.velocidad * (datos.fuera_de_calle if mundo.mapa.letra(Mundo.a_celda(position)) in ".,:=s" else 1.0)


func _physics_process(delta: float) -> void:
	var c := conductor()
	if c:
		position = c.position + Vector2(0, -0.5) # Un poco atrás: el jugador se dibuja encima
		if c._dir != Vector2.ZERO:
			rumbo = c._dir
	var v := position.distance_to(_antes) / delta
	_antes = position
	rapidez = lerpf(rapidez, v if v < 600.0 else 0.0, 0.35) if c else 0.0


func _process(delta: float) -> void:
	var fila := 2 if absf(rumbo.x) >= absf(rumbo.y) else (0 if rumbo.y > 0.0 else 1)
	if rapidez > 8.0:
		_anim += delta * rapidez * 0.12
	_sprite.frame = fila * 2 + int(_anim) % 2
	_sprite.flip_h = fila == 2 and rumbo.x < 0.0
	# Los motores vibran.
	_sprite.position.y = 0.5 + (float(int(Time.get_ticks_msec() / 60) % 2) if datos.motor != "" and not ocupantes.is_empty() and gas > 0.0 else 0.0)
	if _luz:
		_luz.visible = not ocupantes.is_empty() and gas > 0.0 and mundo.oscuridad.color.b < 0.9
		_luz.energy = 0.9
		_luz.position = rumbo.normalized() * datos.faro * 46.0
	if datos.motor != "" and not ocupantes.is_empty() and gas > 0.0:
		_motor -= delta * (0.5 + rapidez / datos.velocidad)
		if _motor <= 0.0 and position.distance_to(mundo.jugador.position) < 260.0:
			_motor = 0.2
			Sonido.tocar(datos.motor, 0.06 + 0.1 * rapidez / datos.velocidad)
	if mundo.efectos.get_child_count() < 140 and datos.vida > 0.0 and vida < datos.vida * 0.25 and randf() < delta * 8.0:
		_humo()


## Avisa que está por romperse.
func _humo() -> void:
	var h := ColorRect.new()
	h.color = Color(0.25, 0.24, 0.28, 0.7)
	h.size = Vector2(4, 4)
	h.position = position + Vector2(randf_range(-6, 6), -14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mundo.efectos.add_child(h)
	var t := h.create_tween()
	t.tween_property(h, "position:y", h.position.y - 18.0, 0.8)
	t.parallel().tween_property(h, "modulate:a", 0.0, 0.8)
	t.tween_callback(h.queue_free)
