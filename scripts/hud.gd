class_name Hud extends CanvasLayer
## Interfaz de la partida: barras, reloj, controles táctiles, construcción y ventanas.

const ZONA_JOYSTICK := Rect2(0, 84, 92, 96) ## En modo construcción solo se mueve desde aquí

var mundo: Mundo
var construyendo := false
var pieza: DatosPieza ## Elegida en la barra; null = demoler
var _margen := 4.0
var _ultima_celda := Vector2i(-99, -99)
var _dedo_obra := -1
var _pausa_revision := 0.0
var _piezas_orden: Array = []
var _slots: Array[BotonTactil] = []
var _numeros := {}
var _paso_pista := 0

var _raiz := Control.new()
var _joystick := Joystick.new()
var _atacar := BotonTactil.crear(Vector2(40, 40))
var _interactuar := BotonTactil.crear(Vector2(32, 32))
var _construir := BotonTactil.crear(Vector2(32, 32))
var _pausa := BotonTactil.crear(Vector2(24, 24), false)
var _comer := BotonTactil.crear(Vector2(28, 30), false)
var _barra := Control.new()
var _barras := Control.new()
var _reloj := Control.new()
var _companeros := Control.new() ## Nombres, vida y flechas hacia los demás
var _estado := Interfaz.etiqueta("", 8, Interfaz.AMARILLO) ## Caído, esperando, etc.
var _es_recuento := false
var _aviso: Label
var _pista: Label
var _ventana: Control


func iniciar(m: Mundo) -> void:
	mundo = m
	_crear()
	get_viewport().size_changed.connect(_acomodar)
	_acomodar()
	_companeros.draw.connect(_dibujar_companeros)
	mundo.inventario_cambiado.connect(_actualizar_inventario)
	_actualizar_inventario()
	if mundo.sincronizado:
		al_sincronizar()


func al_sincronizar() -> void:
	if mundo.ciclo.numero > 1:
		_paso_pista = 99
		aviso("%s %d" % ["Noche" if mundo.es_noche() else "Día", mundo.ciclo.numero])
	_actualizar_inventario()


func _crear() -> void:
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_raiz)
	_raiz.add_child(_joystick)
	_barras.draw.connect(_dibujar_barras)
	_raiz.add_child(_barras)
	_reloj.draw.connect(_dibujar_reloj)
	_raiz.add_child(_reloj)
	_companeros.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(_companeros)
	_estado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_raiz.add_child(_estado)
	var y := 30
	for r in ["madera", "chatarra", "comida"]:
		var i := Interfaz.imagen(Interfaz.icono(r))
		i.position = Vector2(0, y)
		_barras.add_child(i)
		var l := Interfaz.etiqueta("0")
		l.position = Vector2(15, y)
		_barras.add_child(l)
		_numeros[r] = l
		y += 13

	_atacar.icono = Interfaz.icono("golpe")
	_atacar.escala_icono = 2
	_atacar.pulsado.connect(func() -> void: mundo.jugador.quiere_atacar = true)
	_atacar.soltado.connect(func() -> void: mundo.jugador.quiere_atacar = false)
	_interactuar.icono = Interfaz.icono("mano")
	_interactuar.pulsado.connect(func() -> void: mundo.jugador.quiere_interactuar = true)
	_interactuar.soltado.connect(func() -> void: mundo.jugador.quiere_interactuar = false)
	_construir.icono = Interfaz.icono("martillo")
	_construir.pulsado.connect(alternar_construccion)
	_pausa.icono = Interfaz.icono("pausa")
	_pausa.pulsado.connect(abrir_pausa)
	_comer.icono = Interfaz.icono("comida")
	_comer.pulsado.connect(func() -> void: mundo.jugador.comer())
	for b in [_atacar, _interactuar, _construir, _pausa, _comer]:
		_raiz.add_child(b)

	_raiz.add_child(_barra)
	_barra.hide()
	_piezas_orden = mundo.piezas.values()
	_piezas_orden.sort_custom(func(a: DatosPieza, b: DatosPieza) -> bool: return a.orden < b.orden)
	_piezas_orden.append(null)
	for i in _piezas_orden.size():
		var b := BotonTactil.crear(Vector2(29, 32), false)
		b.position = Vector2(i * 30, 0)
		b.pulsado.connect(elegir_pieza.bind(i))
		_barra.add_child(b)
		_slots.append(b)

	_aviso = Interfaz.etiqueta("", 16, Interfaz.AMARILLO)
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_raiz.add_child(_aviso)
	_pista = Interfaz.etiqueta("", 8)
	_pista.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_raiz.add_child(_pista)


func _acomodar() -> void:
	var v := get_viewport().get_visible_rect().size
	_margen = Interfaz.margen(self)
	_barras.position = Vector2(_margen, 4)
	_reloj.position = Vector2(floorf(v.x / 2.0) - 40, 3)
	_pausa.position = Vector2(v.x - _margen - 24, 4)
	_atacar.position = Vector2(v.x - _margen - 44, v.y - 46)
	_interactuar.position = Vector2(v.x - _margen - 82, v.y - 36)
	_construir.position = Vector2(v.x - _margen - 38, v.y - 84)
	_comer.position = Vector2(floorf(v.x / 2.0) - 14, v.y - 33)
	_barra.position = Vector2(maxf(floorf((v.x - 180.0) / 2.0), _margen + 80.0), v.y - 35)
	_aviso.position = Vector2(0, 36)
	_aviso.size = Vector2(v.x, 20)
	_pista.position = Vector2(60, 24)
	_pista.size = Vector2(v.x - 120, 10)
	_estado.position = Vector2(0, 23)
	_estado.size = Vector2(v.x, 24)
	_joystick.reposo = Vector2(_margen + 38, v.y - 42)
	_joystick.soltar()


# --- Entrada táctil fuera de los botones --------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if mundo == null or mundo.jugador.muerto or _ventana:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			var mitad := get_viewport().get_visible_rect().size.x / 2.0
			if construyendo and not ZONA_JOYSTICK.grow_side(SIDE_RIGHT, _margen).has_point(event.position):
				_dedo_obra = event.index
				_obra(event.position, true)
			elif event.position.x < mitad:
				_joystick.tomar(event.index, event.position)
		elif event.index == _dedo_obra:
			_dedo_obra = -1
			_ultima_celda = Vector2i(-99, -99)
	elif event is InputEventScreenDrag and event.index == _dedo_obra and construyendo:
		_obra(event.position, false)
	elif event.is_action_pressed("construir"):
		alternar_construccion()
	elif event.is_action_pressed("comer"):
		mundo.jugador.comer()
	elif event.is_action_pressed("pausa"):
		abrir_pausa()


## Pone o quita la pieza en la casilla tocada. Arrastrar el dedo coloca varias.
func _obra(pos: Vector2, avisar: bool) -> void:
	var c := Mundo.a_celda(mundo.get_canvas_transform().affine_inverse() * pos)
	if c == _ultima_celda:
		return
	_ultima_celda = c
	if pieza == null:
		mundo.demoler(c)
		return
	var motivo := mundo.motivo_no_construir(pieza, c)
	if motivo == "":
		mundo.construir(pieza, c)
	elif avisar:
		Sonido.tocar("error")
		mundo.texto_flotante(Mundo.centro(c), motivo, Interfaz.NARANJA)


func alternar_construccion() -> void:
	construyendo = not construyendo
	_dedo_obra = -1
	_barra.visible = construyendo
	for b in [_atacar, _interactuar, _comer]:
		b.visible = not construyendo
		b.soltar()
	mundo.jugador.quiere_atacar = false
	mundo.jugador.quiere_interactuar = false
	_construir.icono = Interfaz.icono("cerrar" if construyendo else "martillo")
	_construir.queue_redraw()
	if construyendo:
		elegir_pieza(_piezas_orden.find(pieza) if pieza else 0)
	mundo.get_node("Cuadricula").visible = construyendo
	Sonido.tocar("boton")


func elegir_pieza(i: int) -> void:
	pieza = _piezas_orden[i]
	for k in _slots.size():
		_slots[k].elegido = k == i
		_slots[k].queue_redraw()
	var cuad: Cuadricula = mundo.get_node("Cuadricula")
	cuad.mundo = mundo
	cuad.pieza = pieza
	cuad.queue_redraw()
	_actualizar_inventario()


# --- Información ----------------------------------------------------------------

func _process(delta: float) -> void:
	if mundo == null:
		return
	var j := mundo.jugador
	j.mover = _joystick.valor
	_barras.queue_redraw()
	_reloj.queue_redraw()
	if Red.activa:
		_companeros.queue_redraw()
	_actualizar_estado()
	_pausa_revision -= delta
	if _pausa_revision > 0.0:
		return
	_pausa_revision = 0.1
	var o := mundo.objetivo()
	var nombres := { "levantar": "vida", "recolectar": "mano", "reparar": "reparar", "banco": "martillo" }
	var nombre: String = "mano" if o.is_empty() else nombres[o[0]]
	_interactuar.poner(_icono_fijo(nombre), "", Interfaz.CLARO, o.is_empty())
	_revisar_pista()
	if construyendo:
		_actualizar_inventario()


var _iconos := {}
func _icono_fijo(nombre: String) -> AtlasTexture:
	if not _iconos.has(nombre):
		_iconos[nombre] = Interfaz.icono(nombre)
	return _iconos[nombre]


func _actualizar_inventario() -> void:
	var j := mundo.jugador
	for r in _numeros:
		var l: Label = _numeros[r]
		var lleno: bool = mundo.inventario[r] >= mundo.capacidad()
		l.text = "%d%s" % [mundo.inventario[r], " lleno" if lleno else ""]
		l.add_theme_color_override("font_color", Interfaz.NARANJA if lleno else Interfaz.CLARO)
	_comer.poner(_icono_fijo("comida"), str(mundo.inventario.comida), Interfaz.CLARO, mundo.inventario.comida == 0)
	if not _barra.visible:
		return
	for i in _slots.size():
		var p: DatosPieza = _piezas_orden[i]
		if p == null:
			_slots[i].poner(_icono_fijo("demoler"), "quitar", Interfaz.CLARO, false)
			continue
		if not _iconos.has(p.id):
			var a := AtlasTexture.new()
			a.atlas = p.textura
			a.region = Rect2(0, 0, 16, 16)
			_iconos[p.id] = a
		if p.pide_banco and not mundo.hay_banco():
			_slots[i].poner(_icono_fijo("candado"), "banco", Interfaz.NARANJA, false)
		else:
			_slots[i].poner(_iconos[p.id], "", Interfaz.CLARO, not mundo.tiene(p.costo))
			_slots[i].pie = " " # Deja lugar para el costo
	if not _barra.draw.is_connected(_dibujar_costos):
		# Se dibuja encima de los botones.
		var capa := Control.new()
		capa.name = "Costos"
		capa.draw.connect(_dibujar_costos.bind(capa))
		_barra.add_child(capa)
		_barra.draw.connect(_dibujar_costos.bind(null))
	_barra.get_node("Costos").queue_redraw()


func _dibujar_costos(capa: Control) -> void:
	if capa == null:
		return
	var fuente := ThemeDB.fallback_font if _aviso == null else _aviso.get_theme_font("font")
	for i in _slots.size():
		var p: DatosPieza = _piezas_orden[i]
		if p == null or (p.pide_banco and not mundo.hay_banco()):
			continue
		# Costo: número café = madera, número gris = chatarra.
		var partes := p.costo.keys()
		var ancho := partes.size() * 11
		var x := i * 30 + floorf((29 - ancho) / 2.0) + 1
		for k in partes:
			var falta: bool = mundo.inventario[k] < p.costo[k]
			capa.draw_rect(Rect2(x, 23, 3, 5), Color("a87a50") if k == "madera" else Color("9aa8b4"))
			capa.draw_string(fuente, Vector2(x + 5, 28), str(int(p.costo[k])), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Interfaz.ROJO if falta else Interfaz.CLARO)
			x += 11
	if pieza:
		capa.draw_string_outline(fuente, Vector2(0, -4), pieza.nombre, HORIZONTAL_ALIGNMENT_CENTER, 180, 8, 2, Interfaz.OSCURO)
		capa.draw_string(fuente, Vector2(0, -4), pieza.nombre, HORIZONTAL_ALIGNMENT_CENTER, 180, 8, Interfaz.AMARILLO)


func _dibujar_barras() -> void:
	var j := mundo.jugador
	var datos := [["vida", j.vida / j.vida_maxima, Color("b3202a")], ["hambre", j.hambre / 100.0, Color("c08040")]]
	for i in 2:
		var y := i * 13
		var p: float = datos[i][1]
		_barras.draw_texture(_icono_fijo(datos[i][0]), Vector2(0, y))
		_barras.draw_rect(Rect2(14, y + 3, 52, 7), Interfaz.OSCURO)
		_barras.draw_rect(Rect2(15, y + 4, 50, 5), Interfaz.FONDO)
		var parpadea := p < 0.25 and fmod(Time.get_ticks_msec() / 250.0, 2.0) < 1.0
		_barras.draw_rect(Rect2(15, y + 4, ceilf(50 * p), 5), Color.WHITE if parpadea else datos[i][2])
	if j.con_frio:
		var f := _aviso.get_theme_font("font")
		_barras.draw_string_outline(f, Vector2(69, 22), "Frío", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 2, Interfaz.OSCURO)
		_barras.draw_string(f, Vector2(69, 22), "Frío", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("9ac8f0"))


func _dibujar_reloj() -> void:
	var c := mundo.ciclo
	var noche := c.fase == Ciclo.Fase.NOCHE
	var nombre: String = ["Día %d", "Atardece", "Noche %d", "Amanece"][c.fase]
	if nombre.contains("%d"):
		nombre = nombre % c.numero
	if noche:
		nombre += "  ·  %d zombies" % mundo.zombies_vivos()
	var f := _aviso.get_theme_font("font")
	_reloj.draw_string_outline(f, Vector2(-20, 7), nombre, HORIZONTAL_ALIGNMENT_CENTER, 120, 8, 2, Interfaz.OSCURO)
	_reloj.draw_string(f, Vector2(-20, 7), nombre, HORIZONTAL_ALIGNMENT_CENTER, 120, 8, Interfaz.CLARO)
	_reloj.draw_rect(Rect2(8, 12, 64, 5), Interfaz.OSCURO)
	var color := Color("7d93c8") if noche else (Interfaz.NARANJA if c.fase == Ciclo.Fase.ATARDECER else Interfaz.AMARILLO)
	_reloj.draw_rect(Rect2(9, 13, ceilf(62 * (1.0 - c.avance())), 3), color)
	_reloj.draw_texture(_icono_fijo("luna" if noche else "sol"), Vector2(-6, 8))


## Flechas en la orilla hacia los compañeros, y su vida debajo del botón de pausa.
func _dibujar_companeros() -> void:
	var f := _aviso.get_theme_font("font")
	var v := get_viewport().get_visible_rect().size
	var y := 36.0
	for j: Jugador in mundo.jugadores.values():
		if j.es_local:
			continue
		var c := Red.COLORES[j.color]
		var x := v.x - _margen - 60
		_companeros.draw_string_outline(f, Vector2(x, y), j.nombre, HORIZONTAL_ALIGNMENT_RIGHT, 60, 8, 2, Interfaz.OSCURO)
		_companeros.draw_string(f, Vector2(x, y), j.nombre, HORIZONTAL_ALIGNMENT_RIGHT, 60, 8, c)
		_companeros.draw_rect(Rect2(x + 28, y + 2, 32, 4), Interfaz.OSCURO)
		if j.muerto:
			_companeros.draw_rect(Rect2(x + 29, y + 3, ceilf(30.0 * j.desangre / j.segundos_caido), 2), Interfaz.NARANJA)
		else:
			_companeros.draw_rect(Rect2(x + 29, y + 3, ceilf(30.0 * j.vida / 100.0), 2), Color("b3202a"))
		y += 17
		var p := mundo.get_canvas_transform() * j.position
		if not Rect2(Vector2.ZERO, v).has_point(p):
			var d := v / 2.0 - Vector2(16, 16)
			var dir := p - v / 2.0
			var borde := v / 2.0 + dir * minf(d.x / maxf(absf(dir.x), 0.01), d.y / maxf(absf(dir.y), 0.01))
			var a := dir.normalized()
			var lado := a.orthogonal() * 4.0
			var punta := PackedVector2Array([borde + a * 6.0, borde - a * 3.0 + lado, borde - a * 3.0 - lado])
			_companeros.draw_colored_polygon(punta, Interfaz.ROJO if j.estado == Jugador.Estado.CAIDO else c)


func _actualizar_estado() -> void:
	var j := mundo.jugador
	var texto := ""
	if Red.activa and not mundo.es_servidor and Time.get_ticks_msec() - Canal.ultimo_paquete > 2500:
		texto = "Esperando a %s..." % Red.nombre_de(1)
	elif not mundo.sincronizado:
		texto = "Entrando a la partida..."
	elif Red.activa and j.estado == Jugador.Estado.CAIDO:
		if j.rescate > 0.5:
			texto = "Te están levantando..."
		else:
			texto = "Estás en el suelo. Que alguien te levante\n%d" % ceili(j.desangre)
	elif j.estado == Jugador.Estado.FUERA:
		texto = "Vuelves al amanecer"
	elif Red.activa:
		for otro: Jugador in mundo.jugadores.values():
			if otro != j and otro.estado == Jugador.Estado.CAIDO:
				texto = "%s cayó. Acércate y deja presionado el corazón" % otro.nombre
	if _estado.text != texto:
		_estado.text = texto


func aviso(texto: String) -> void:
	_aviso.text = texto
	_aviso.modulate.a = 1.0
	var t := create_tween()
	t.tween_interval(2.0)
	t.tween_property(_aviso, "modulate:a", 0.0, 0.6)


## Pistas del primer día: cada una se quita al cumplirla.
func _revisar_pista() -> void:
	var j := mundo.jugador
	if mundo.ciclo.fase != Ciclo.Fase.DIA or mundo.ciclo.numero > 1 or _paso_pista > 4:
		_pista.text = ""
		return
	match _paso_pista:
		0:
			_pista.text = "Mueve el pulgar izquierdo para caminar"
			if j.velocity.length() > 10.0: _paso_pista = 1
		1:
			_pista.text = "Deja presionada la mano junto a un árbol (%d/15)" % mundo.inventario.madera
			if mundo.inventario.madera >= 15: _paso_pista = 2
		2:
			_pista.text = "Toca el martillo y pon una fogata"
			if mundo.fogata_cercana(j.position, 9999.0): _paso_pista = 3
		3:
			_pista.text = "Rodéala de muros y deja una puerta"
			if mundo.estructuras.size() >= 8: _paso_pista = 4
		4:
			_pista.text = "Busca chatarra en autos para el banco y las trampas"
			if mundo.hay_banco(): _paso_pista = 5


# --- Ventanas ---------------------------------------------------------------------

func _abrir(titulo: String, lineas: Array, botones: Array, color := Interfaz.CLARO) -> void:
	cerrar_ventana()
	_joystick.soltar()
	for b in [_atacar, _interactuar, _construir, _pausa, _comer]:
		b.soltar()
	mundo.jugador.quiere_atacar = false
	mundo.jugador.quiere_interactuar = false
	if Red.activa:
		# En grupo el juego no se detiene; solo se apagan los botones de atrás.
		_raiz.process_mode = Node.PROCESS_MODE_DISABLED
	else:
		get_tree().paused = true
	_ventana = Control.new()
	_ventana.process_mode = Node.PROCESS_MODE_ALWAYS
	_ventana.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_ventana)
	var v := get_viewport().get_visible_rect().size
	var sombra := ColorRect.new()
	sombra.color = Color(0.05, 0.04, 0.08, 0.65)
	sombra.size = v
	_ventana.add_child(sombra)
	var alto := 34 + lineas.size() * 11 + 30
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", Interfaz.caja(Interfaz.FONDO, Color("6f7482")))
	panel.size = Vector2(220, alto)
	panel.position = ((v - panel.size) / 2.0).floor()
	_ventana.add_child(panel)
	var t := Interfaz.etiqueta(titulo, 16, color)
	t.size = Vector2(220, 20)
	t.position.y = 7
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(t)
	for i in lineas.size():
		var l := Interfaz.etiqueta(lineas[i])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		panel.add_child(l)
		l.size = Vector2(220, 10)
		l.position = Vector2(0, 31 + i * 11)
	var ancho := (212 - (botones.size() - 1) * 4) / botones.size()
	for i in botones.size():
		var b := BotonTactil.crear(Vector2(ancho, 24), false)
		b.texto = botones[i][0]
		b.position = Vector2(4 + i * (ancho + 4), alto - 28)
		b.soltado.connect(func() -> void:
			Sonido.tocar("boton")
			botones[i][1].call())
		panel.add_child(b)


func cerrar_ventana() -> void:
	if _ventana:
		_ventana.queue_free()
		_ventana = null
	_es_recuento = false
	_raiz.process_mode = Node.PROCESS_MODE_INHERIT
	get_tree().paused = false


func abrir_pausa() -> void:
	if _ventana or (mundo.jugador.muerto and not Red.activa):
		return
	var nota := "Se guarda sola en cada amanecer."
	if Red.activa:
		nota = "En grupo el juego sigue corriendo." if not mundo.es_servidor else "Si sales, se cierra la sala para todos."
	_abrir("Pausa", [nota], [
		["Seguir", cerrar_ventana],
		["Sonido: sí" if Juego.sonido_activo else "Sonido: no", func() -> void:
			Juego.sonido_activo = not Juego.sonido_activo
			Juego.guardar_ajustes()
			cerrar_ventana()
			abrir_pausa()],
		["Salir" if Red.activa else "Menú", Juego.ir_al_menu],
	])


func mostrar_recuento(nuevo_record: bool) -> void:
	if construyendo:
		alternar_construccion()
	var c := mundo.ciclo
	var lineas := ["Zombies eliminados: %d" % mundo.muertos_noche, "Piezas perdidas: %d" % mundo.piezas_perdidas]
	var danadas := 0
	for e: Estructura in mundo.estructuras.values():
		if e.danada():
			danadas += 1
	lineas.append("Piezas por reparar: %d" % danadas)
	for t: DatosZombie in mundo.tipos_zombie.values():
		if t.desde_noche == c.numero + 1:
			lineas.append("Hoy en la noche llega: %s" % t.nombre)
	if nuevo_record:
		lineas.append("¡Nuevo récord!")
	_abrir("Noche %d superada" % c.numero, lineas, [["Empezar el día", func() -> void:
		cerrar_ventana()
		if Red.activa:
			aviso("Esperando a los demás")
		Canal.pedir("listo")]], Interfaz.AMARILLO)


func mostrar_final(n: int, nuevo_record: bool) -> void:
	var botones := [["Otra partida", Juego.jugar.bind(false)], ["Menú", Juego.ir_al_menu]]
	if Red.activa and mundo.es_servidor:
		botones = [["Otra partida", Red.empezar.bind(false)], ["Cerrar sala", Juego.ir_al_menu]]
	elif Red.activa:
		botones = [["Salir", Juego.ir_al_menu]]
	_abrir("Los alcanzaron" if Red.activa else "Te alcanzaron", [
		"Noches sobrevividas: %d" % n,
		"¡Nuevo récord!" if nuevo_record else "Récord%s: %d" % [" en grupo" if Red.activa else "", Juego.record_actual()],
		"Zombies eliminados: %d" % mundo.muertos_total,
	] + (["Espera a que %s empiece otra" % Red.nombre_de(1)] if Red.activa and not mundo.es_servidor else []), botones, Interfaz.ROJO)


func mostrar_desconexion() -> void:
	_abrir("Se cortó", ["Se perdió la conexión con el anfitrión."], [["Menú", Juego.ir_al_menu]], Interfaz.NARANJA)


func abrir_banco() -> void:
	if _ventana:
		return
	var j := mundo.jugador
	var lineas := []
	var botones := []
	for r: Receta in mundo.recetas.values():
		if mundo.mejoras.has(r.id):
			lineas.append("%s: listo" % r.nombre)
			continue
		var costo := PackedStringArray()
		for k in r.costo:
			costo.append("%d %s" % [r.costo[k], k])
		lineas.append("%s: %s" % [r.nombre, " + ".join(costo)])
		lineas.append("(%s)" % r.descripcion)
		botones.append([r.nombre, func() -> void:
			if mundo.fabricar(r):
				cerrar_ventana()
				aviso(r.nombre)
			else:
				Sonido.tocar("error")])
	botones.append(["Cerrar", cerrar_ventana])
	_abrir("Banco de trabajo", lineas, botones)


func _notification(que: int) -> void:
	# Llamada, cambio de app o botón Atrás: se pausa solo.
	if que in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_GO_BACK_REQUEST] and mundo:
		abrir_pausa()
