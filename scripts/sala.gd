extends Control
## Pantalla para jugar en grupo, por Wi-Fi o por internet: crear una sala, buscarla
## o entrar por IP o por código, y esperar a los demás.

var _contenido := Control.new()
var _nombre: LineEdit
var _ip: LineEdit
var _mensaje := ""
var _esperando := false
var _eligiendo := false ## El anfitrión está escogiendo la dificultad


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var fondo := ColorRect.new()
	fondo.color = Color("1d1a2b")
	fondo.set_anchors_preset(PRESET_FULL_RECT)
	fondo.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(fondo)
	add_child(_contenido)
	Red.jugadores_cambiaron.connect(_ver_sala)
	Red.conectado.connect(_ver_sala)
	Red.salas_cambiaron.connect(_ver_lista)
	Red.fallo.connect(func(motivo: String) -> void:
		_mensaje = motivo
		Sonido.tocar("error")
		_ver_inicio())
	get_viewport().size_changed.connect(_redibujar)
	_ver_inicio()


func _redibujar() -> void:
	if _eligiendo:
		_elegir_dificultad()
	elif Red.activa and not _esperando:
		_ver_sala()
	elif not (_nombre and _nombre.has_focus()) and not (_ip and _ip.has_focus()):
		_ver_inicio() # Con el teclado abierto no se rehace, para no perder lo escrito


func _limpiar() -> Vector2:
	for n in _contenido.get_children():
		n.queue_free()
	return get_viewport().get_visible_rect().size


func _texto(t: String, pos: Vector2, ancho: float, tam := 8, color := Interfaz.CLARO, centro := false) -> Label:
	var l := Interfaz.etiqueta(t, tam, color)
	if centro:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	_contenido.add_child(l)
	l.position = pos
	l.size = Vector2(ancho, tam + 4)
	return l


func _boton(t: String, pos: Vector2, tam: Vector2, accion: Callable, apagado := false) -> BotonTactil:
	var b := BotonTactil.crear(tam, false)
	b.texto = t
	b.position = pos
	b.apagado = apagado
	b.soltado.connect(func() -> void:
		if apagado:
			Sonido.tocar("error")
			return
		Sonido.tocar("boton")
		accion.call())
	_contenido.add_child(b)
	return b


func _campo(valor: String, ayuda: String, pos: Vector2, ancho: float, largo: int) -> LineEdit:
	var c := LineEdit.new()
	c.text = valor
	c.placeholder_text = ayuda
	c.max_length = largo
	c.add_theme_font_size_override("font_size", 8)
	c.add_theme_color_override("font_color", Interfaz.CLARO)
	for estilo in ["normal", "focus"]:
		var caja := Interfaz.caja(Color("2e2a38"), Interfaz.AMARILLO if estilo == "focus" else Color("6f7482"))
		caja.set_content_margin_all(4)
		c.add_theme_stylebox_override(estilo, caja)
	_contenido.add_child(c)
	c.position = pos
	c.size = Vector2(ancho, 20)
	return c


# --- Inicio: nombre, crear o buscar ----------------------------------------------

func _online() -> bool:
	return Red.preferir_online or not Red.hay_lan()


func _ver_inicio() -> void:
	_esperando = false
	if Red.hay_lan() and not Red._buscador:
		Red.buscar()
	Red.buscar_online()
	var v := _limpiar()
	var m := Interfaz.margen(self) + 6.0
	var online := _online()
	_texto("Jugar en grupo", Vector2(0, 5), v.x, 16, Interfaz.AMARILLO, true)
	if Red.hay_lan():
		for i in 2:
			var pestana := _boton(["Wi-Fi", "Internet"][i], Vector2(m + i * 57, 25), Vector2(55, 17), _elegir_modo.bind(i == 1))
			pestana.elegido = online == (i == 1)
	else:
		_texto("Por internet", Vector2(m, 29), 110, 8, Interfaz.AMARILLO)
	_texto("Tu nombre", Vector2(m, 45), 110)
	_nombre = _campo(Juego.nombre, "Nombre", Vector2(m, 55), 112, 12)
	_boton("Crear sala", Vector2(m, 79), Vector2(112, 22), _crear)
	if online:
		_texto("¿Tienes un código?", Vector2(m, 105), 130)
		_ip = _campo("", "ABCD", Vector2(m, 115), 74, Red.LARGO_CODIGO)
	else:
		_texto("¿No aparece? Escribe su IP", Vector2(m, 105), 130)
		_ip = _campo("", "192.168.1.5", Vector2(m, 115), 74, 15)
		_ip.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	_boton("Entrar", Vector2(m + 77, 114), Vector2(35, 22), func() -> void: _entrar(_ip.text))
	_boton("Volver", Vector2(m, v.y - 28), Vector2(60, 22), func() -> void:
		_guardar_nombre()
		Juego.ir_al_menu())
	if _mensaje != "":
		_texto(_mensaje, Vector2(m + 68, v.y - 22), v.x - m * 2 - 68, 8, Interfaz.NARANJA)
		_mensaje = ""
	_lista = Control.new()
	_lista.position = Vector2(m + 132, 32)
	_contenido.add_child(_lista)
	_ver_lista()


func _elegir_modo(online: bool) -> void:
	Red.preferir_online = online
	_guardar_nombre()
	_ver_inicio()


var _lista: Control
func _ver_lista() -> void:
	if not is_instance_valid(_lista) or Red.activa:
		return
	for n in _lista.get_children():
		n.queue_free()
	var ancho := get_viewport().get_visible_rect().size.x - _lista.position.x - Interfaz.margen(self) - 6.0
	var online := _online()
	var salas: Dictionary = Red.salas_online if online else Red.salas
	var titulo := "Salas en tu Wi-Fi" if not salas.is_empty() else "Buscando salas en tu Wi-Fi..."
	if online:
		titulo = "Salas abiertas en internet" if not salas.is_empty() else (
			"No hay salas abiertas: crea una" if Red.vestibulo_listo() else "Conectando al servidor...")
	var t := Interfaz.etiqueta(titulo)
	_lista.add_child(t)
	var y := 11
	for clave in salas.keys().slice(0, 4):
		var s: Dictionary = salas[clave]
		var llena: bool = s.jugadores >= Red.MAXIMO or s.version != Red.VERSION
		var b := BotonTactil.crear(Vector2(ancho, 25), false)
		b.texto = "%s   %d/%d%s" % [s.nombre, s.jugadores, Red.MAXIMO, ("   día %d, %s" % [s.dia, Juego.dificultades[s.get("dificultad", "")].nombre if Juego.dificultades.has(s.get("dificultad", "")) else ""]) if s.dia > 0 else ""]
		if s.version != Red.VERSION:
			b.texto = "%s   otra versión" % s.nombre
		b.apagado = llena
		b.position = Vector2(0, y)
		if not llena:
			b.soltado.connect(_entrar.bind(clave))
		_lista.add_child(b)
		y += 28


func _guardar_nombre() -> void:
	if is_instance_valid(_nombre):
		Juego.nombre = Juego.limpiar_nombre(_nombre.text)
		Juego.guardar_ajustes()


func _crear() -> void:
	_guardar_nombre()
	if _online():
		Red.crear_sala_online()
		return
	var error := Red.crear_sala()
	if error != "":
		_mensaje = error
		_ver_inicio()


## Por Wi-Fi es la IP; por internet, el código de la sala.
func _entrar(cual: String) -> void:
	_guardar_nombre()
	_esperando = true
	if _online():
		Red.unirse_online(cual)
	else:
		Red.unirse(cual)
	if Red.activa:
		var v := _limpiar()
		_texto("Conectando...", Vector2(0, v.y / 2 - 10), v.x, 16, Interfaz.CLARO, true)
		if Red.online:
			_texto("Si nadie jugaba, el servidor tarda hasta un minuto en despertar", Vector2(0, v.y / 2 + 12), v.x, 8, Interfaz.CLARO, true)
		_boton("Cancelar", Vector2(floorf(v.x / 2) - 40, v.y - 34), Vector2(80, 26), _cerrar)


# --- Sala: esperar a los demás ------------------------------------------------------

func _ver_sala() -> void:
	if not Red.activa or Red.jugadores.is_empty() or _eligiendo:
		return
	_esperando = false
	var v := _limpiar()
	var soy := Red.soy_anfitrion()
	_texto("Sala de %s" % Red.nombre_de(1), Vector2(0, 5), v.x, 16, Interfaz.AMARILLO, true)
	if Red.abriendo():
		_texto("Abriendo la sala en internet... (puede tardar un minuto)", Vector2(0, 26), v.x, 8, Interfaz.CLARO, true)
	elif Red.online:
		_texto("Código de la sala: %s%s" % [Red.codigo, "  (pásaselo a tus amigos)" if soy else ""], Vector2(0, 26), v.x, 8, Interfaz.AMARILLO, true)
	elif soy:
		var ips := Red.mis_ips()
		_texto("IP: %s" % "  o  ".join(ips) if not ips.is_empty() else "Conéctate a un Wi-Fi o activa tu zona Wi-Fi", Vector2(0, 26), v.x, 8, Interfaz.CLARO, true)
	var ids := Red.jugadores.keys()
	var x := floorf(v.x / 2.0 - 150.0)
	for i in Red.MAXIMO:
		var caja := Panel.new()
		caja.mouse_filter = MOUSE_FILTER_IGNORE
		caja.add_theme_stylebox_override("panel", Interfaz.caja(Interfaz.FONDO, Color("6f7482") if i < ids.size() else Color("3b3747")))
		_contenido.add_child(caja)
		caja.position = Vector2(x + i * 76, 42)
		caja.size = Vector2(72, 70)
		if i >= ids.size():
			_texto("libre", caja.position + Vector2(0, 30), 72, 8, Color("6f7482"), true)
			continue
		var j: Dictionary = Red.jugadores[ids[i]]
		var a := AtlasTexture.new()
		a.atlas = load("res://arte/jugador%s.png" % ("" if j.color == 0 else "_%d" % (j.color + 1)))
		a.region = Rect2(0, 0, 16, 16)
		var t := TextureRect.new()
		t.texture = a
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.mouse_filter = MOUSE_FILTER_IGNORE
		_contenido.add_child(t)
		t.position = caja.position + Vector2(12, 5)
		t.size = Vector2(48, 48)
		_texto(j.nombre, caja.position + Vector2(2, 56), 68, 8, Red.COLORES[j.color], true)
	var y := v.y - 34
	if not soy:
		_texto("Espera a que %s empiece" % Red.nombre_de(1), Vector2(0, 120), v.x, 8, Interfaz.CLARO, true)
		_boton("Salir", Vector2(floorf(v.x / 2) - 40, y), Vector2(80, 26), _cerrar)
		return
	_texto("Pueden entrar también con la partida empezada", Vector2(0, 120), v.x, 8, Interfaz.CLARO, true)
	var guardada := Juego.leer_partida()
	var botones := [["Cerrar", _cerrar], ["Partida nueva", _elegir_dificultad]]
	if Red.abriendo():
		botones = [["Cerrar", _cerrar]] # Se puede empezar en cuanto llegue el código
	elif not guardada.is_empty():
		botones.insert(1, ["Continuar (día %d)" % int(guardada.numero), Red.empezar.bind(true)])
	var ancho := 300.0 / botones.size()
	for i in botones.size():
		_boton(botones[i][0], Vector2(x + i * ancho, y), Vector2(ancho - 4, 26), botones[i][1])


func _elegir_dificultad() -> void:
	_eligiendo = true
	_limpiar()
	var guardada := Juego.leer_partida()
	var s := SelectorDificultad.crear("Reemplaza la partida del grupo, del día %d" % int(guardada.numero) if not guardada.is_empty() else "Los demás ven la que elijas al empezar")
	s.elegida.connect(Red.empezar.bind(false))
	s.cancelada.connect(_volver_a_sala)
	_contenido.add_child(s)


func _volver_a_sala() -> void:
	_eligiendo = false
	_ver_sala()


func _cerrar() -> void:
	_eligiendo = false
	Red.salir()
	_ver_inicio()


func _notification(que: int) -> void:
	if que == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _eligiendo:
			_volver_a_sala()
		elif Red.activa:
			_cerrar()
		else:
			Juego.ir_al_menu()


func _exit_tree() -> void:
	Red.dejar_de_buscar()
