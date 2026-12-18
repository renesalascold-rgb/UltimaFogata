class_name Hallazgo extends Node2D
## Un escondite, un arma tirada, un cráter o un carrito de aguas.

const TOQUES := { "crater": 4, "baul": 3 } ## Veces que hay que interactuar; los demás, 2
const COLORES := [Color("dcdcd0"), Color("6fb0e8"), Color("e8a040"), Color("7affea")] ## Por rareza

var mundo: Mundo
var id := 0
var tipo := "caja" ## caja, maleta, baul, monticulo, crater, carrito
var celda := Vector2i.ZERO
var abierto := false
var contenido := {} ## {"c": "arma", "id", "usos"}, {"c": "recurso", "id", "n"} o {"c": "agua", "id"}
var marca := false ## Sale en el mapa con una estrella
var dia := 1 ## Cuándo apareció
var progreso := 0.0
var movido := false ## Carrito que alguien ya empujó
var empujado := 0.0 ## Segundos que lleva recibiendo empuje
var _meta := Vector2.INF
var _t := randf() * 5.0
var _sprite := Sprite2D.new()
var _premio := Sprite2D.new()
var _texto: Label
var _luz: PointLight2D


static func desde(m: Mundo, f: Dictionary) -> Hallazgo:
	var h := Hallazgo.new()
	h.mundo = m
	h.leer(f)
	return h


func leer(f: Dictionary) -> void:
	id = int(f.id)
	tipo = f.tipo
	celda = Vector2i(int(f.x), int(f.y))
	abierto = f.abierto
	contenido = f.contenido
	marca = f.marca
	dia = int(f.dia)
	movido = f.get("movido", false)
	position = Vector2(f.px, f.py) if movido else Mundo.centro(celda)
	_meta = Vector2.INF


func ficha() -> Dictionary:
	return { "id": id, "tipo": tipo, "x": celda.x, "y": celda.y, "abierto": abierto, "contenido": contenido, "marca": marca, "dia": dia, "movido": movido, "px": position.x, "py": position.y }


## Clientes: el carrito va rodando hacia donde dice el anfitrión.
func ir_a(pos: Vector2) -> void:
	_meta = pos
	movido = true


func toques() -> int:
	return TOQUES.get(tipo, 2)


func arma() -> DatosArma:
	return mundo.armas.get(contenido.id) if contenido.get("c") == "arma" else null


func agua() -> DatosAgua:
	return mundo.aguas.get(contenido.id) if contenido.get("c") == "agua" else null


func _ready() -> void:
	_sprite.hframes = 2
	add_child(_sprite)
	_premio.visible = false
	add_child(_premio)
	_texto = Interfaz.etiqueta("", 8)
	_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texto.visible = false
	_texto.z_index = 5
	add_child(_texto)
	actualizar()


func actualizar() -> void:
	_sprite.texture = load("res://arte/escondite_%s.png" % tipo)
	_sprite.offset.y = 8.0 - _sprite.texture.get_height() / 2.0
	_sprite.frame = 1 if abierto else 0
	var a := arma()
	var w := agua()
	_premio.visible = abierto and a != null
	if _premio.visible:
		_premio.texture = a.textura
	if w:
		_texto.text = "%s\n%s" % [w.nombre, w.descripcion]
	elif a and abierto:
		_texto.text = a.nombre
		_texto.add_theme_color_override("font_color", COLORES[a.rareza])
	if tipo == "mascota":
		_texto.text = mundo.mascotas_datos[contenido.id].pista
	var brilla: bool = tipo == "mascota" or (abierto and a != null and a.rareza >= 2) or tipo == "crater" and contenido.get("c") == "arma"
	if brilla and _luz == null:
		_luz = PointLight2D.new()
		_luz.texture = preload("res://arte/luz.png")
		_luz.texture_scale = 0.45
		_luz.color = COLORES[a.rareza] if a else Color("ffd0e8")
		_luz.energy = 0.6
		add_child(_luz)
	elif not brilla and _luz:
		_luz.queue_free()
		_luz = null


func sacudir() -> void:
	var t := create_tween()
	t.tween_property(_sprite, "position:x", 1.5, 0.04)
	t.tween_property(_sprite, "position:x", -1.5, 0.06)
	t.tween_property(_sprite, "position:x", 0.0, 0.04)


func _process(delta: float) -> void:
	_t += delta
	if _meta.is_finite():
		position = position.lerp(_meta, 1.0 - exp(-12.0 * delta))
		celda = Mundo.a_celda(position)
	progreso = maxf(progreso - delta * 0.4, 0.0)
	var d := mundo.jugador.position.distance_to(position)
	_texto.visible = d < 30.0 and _texto.text != ""
	if _texto.visible:
		_texto.size = Vector2(120, 20)
		_texto.position = Vector2(-60, -36 if tipo != "carrito" else -40)
		if agua():
			var p := mundo.hallazgos.precio(mundo.jugador)
			_texto.text = "%s: %s\n%d chatarra + %d comida" % [agua().nombre, agua().descripcion, p.chatarra, p.comida] if fmod(_t, 6.0) < 4.2 else "Camina contra el carrito\npara empujarlo a tu base"
			_texto.size.x = 170
			_texto.position.x = -85
	if _premio.visible:
		_premio.position = Vector2(0, -8 + roundf(sin(_t * 3.0) * 1.5))
	if tipo == "mascota":
		# La caja se sacude: hay alguien adentro.
		var brinco := fmod(_t, 1.4)
		_sprite.position = Vector2(sin(_t * 50.0) * 1.2, -absf(sin(_t * 22.0)) * 3.0) if brinco < 0.5 else Vector2.ZERO
		_sprite.frame = 1 if brinco < 0.9 else 0
	# Los escondites cerrados solo destellan de cerca: hay que buscarlos.
	if d < 100.0 and not abierto and tipo != "carrito":
		queue_redraw()


func _draw() -> void:
	if abierto or tipo == "carrito":
		return
	var f := fmod(_t, 2.2)
	if f < 0.5:
		var l := roundf(sin(f / 0.5 * PI) * 3.0)
		var c := Vector2(4, -4)
		draw_line(c - Vector2(l, 0), c + Vector2(l, 0), Color.WHITE, 1.0)
		draw_line(c - Vector2(0, l), c + Vector2(0, l), Color.WHITE, 1.0)
