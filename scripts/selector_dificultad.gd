class_name SelectorDificultad extends Control
## Cuatro tarjetas para elegir la dificultad. La usan el menú y la sala.

signal elegida ## Ya quedó guardada en Juego.dificultad
signal cancelada

var nota := ""
var _tarjetas := {}


static func crear(aviso: String) -> SelectorDificultad:
	var s := SelectorDificultad.new()
	s.nota = aviso
	s.mouse_filter = MOUSE_FILTER_IGNORE
	return s


func _ready() -> void:
	var v := get_viewport().get_visible_rect().size
	var titulo := _texto("Dificultad", Vector2(0, 5), v.x, 16, Interfaz.AMARILLO, self)
	titulo.name = "Titulo"
	var lista := Juego.lista_dificultades()
	var ancho := minf(floorf((v.x - Interfaz.margen(self) * 2.0 - 4.0) / lista.size()) - 4.0, 92.0)
	var x := floorf((v.x - (ancho + 4.0) * lista.size() + 4.0) / 2.0)
	for d: DatosDificultad in lista:
		var b := BotonTactil.crear(Vector2(ancho, 106), false)
		b.position = Vector2(x, 28)
		b.pulsado.connect(_elegir.bind(d.id))
		add_child(b)
		_tarjetas[d.id] = b
		_texto(d.nombre, Vector2(0, 7), ancho, 8, d.color, b)
		# Calaveras: de una a cuatro.
		for i in d.orden + 1:
			var c := Interfaz.imagen(Interfaz.icono("calavera"))
			c.modulate = d.color
			c.position = Vector2(floorf(ancho / 2.0 - (d.orden + 1) * 6.5 + i * 13.0), 22)
			b.add_child(c)
		_texto(d.descripcion, Vector2(0, 43), ancho, 8, Interfaz.CLARO, b)
		var r := Juego.record_de(d.id)
		_texto("Récord: %d" % r if r > 0 else "Sin récord", Vector2(0, 90), ancho, 8, Interfaz.AMARILLO if r > 0 else Color("9aa0a8"), b)
		x += ancho + 4.0
	_texto(nota, Vector2(0, 137), v.x, 8, Interfaz.NARANJA, self)
	_boton("Volver", Vector2(v.x / 2.0 - 104, v.y - 28), cancelada.emit)
	_boton("Empezar", Vector2(v.x / 2.0 + 4, v.y - 28), func() -> void:
		Juego.guardar_ajustes()
		elegida.emit())
	_elegir(Juego.dificultad)


func _elegir(id: String) -> void:
	Juego.elegir_dificultad(id)
	for k in _tarjetas:
		_tarjetas[k].elegido = k == id
		_tarjetas[k].queue_redraw()


func _boton(t: String, pos: Vector2, accion: Callable) -> void:
	var b := BotonTactil.crear(Vector2(100, 24), false)
	b.texto = t
	b.position = pos.floor()
	b.soltado.connect(func() -> void:
		Sonido.tocar("boton")
		accion.call())
	add_child(b)


func _texto(t: String, pos: Vector2, ancho: float, tam: int, color: Color, en: Control) -> Label:
	var l := Interfaz.etiqueta(t, tam, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	en.add_child(l)
	l.size = Vector2(ancho, tam + 4)
	l.position = pos
	return l
