class_name Hud extends CanvasLayer
## Interfaz de la partida: barras, reloj, controles táctiles, construcción y ventanas.

const MINI := Vector2(64, 46) ## Minimapa: una casilla por píxel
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
var _en_casilla: Array = [] ## Lo que muestra cada casilla: la pieza o su versión reforzada
var _refuerzos := {} ## Id de pieza → su versión reforzada (comparten casilla)
var _numeros := {}
var _paso_pista := 0

var _raiz := Control.new()
var _joystick := Joystick.new()
var _atacar := BotonTactil.crear(Vector2(40, 40))
var _interactuar := BotonTactil.crear(Vector2(32, 32))
var _construir := BotonTactil.crear(Vector2(32, 32))
var _pausa := BotonTactil.crear(Vector2(24, 24), false)
var _mapa := BotonTactil.crear(Vector2(24, 24), false)
var _mini := Control.new() ## Minimapa (se apaga en Pausa)
var _mascota := BotonTactil.crear(Vector2(32, 32))
var _caza := BotonTactil.crear(Vector2(32, 32)) ## Ataque aéreo, cuando hay uno listo
var _comer := BotonTactil.crear(Vector2(28, 30), false)
var _ranuras: Array[BotonTactil] = [] ## Bate y las dos armas encontradas
var _barra := Control.new()
var _barras := Control.new()
var _reloj := Control.new()
var _companeros := Control.new() ## Nombres, vida y flechas hacia los demás
var _estado := Interfaz.etiqueta("", 8, Interfaz.AMARILLO) ## Caído, esperando, etc.
var _es_recuento := false
var _aviso: Label
var _aviso_detalle: Label
var _aviso_tween: Tween
var _textura_mapa: ImageTexture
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
		aviso("%s %d" % ["Noche" if mundo.es_noche() else "Día", mundo.ciclo.numero], mundo.dificultad.nombre)
	else:
		aviso("Día 1", "Dificultad: %s" % mundo.dificultad.nombre)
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
	_mapa.icono = Interfaz.icono("mapa")
	_mapa.pulsado.connect(abrir_mapa)
	_textura_mapa = mundo.mapa.imagen()
	_mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini.size = MINI
	_mini.draw.connect(_dibujar_mini)
	_raiz.add_child(_mini)
	_comer.icono = Interfaz.icono("comida")
	_comer.pulsado.connect(func() -> void: mundo.jugador.comer())
	for b in [_atacar, _interactuar, _construir, _pausa, _mapa, _comer]:
		_raiz.add_child(b)

	_mascota.pulsado.connect(usar_mascota)
	_mascota.draw.connect(_dibujar_mascota)
	_mascota.hide()
	_raiz.add_child(_mascota)
	_caza.icono = Interfaz.icono("caza")
	_caza.escala_icono = 2
	_caza.pulsado.connect(llamar_caza)
	_caza.draw.connect(_dibujar_caza)
	_caza.hide()
	_raiz.add_child(_caza)
	for i in 3:
		var b := BotonTactil.crear(Vector2(28, 30), false)
		b.pulsado.connect(elegir_arma.bind(i))
		_raiz.add_child(b)
		_ranuras.append(b)
	_atacar.draw.connect(_dibujar_carga)
	_raiz.add_child(_barra)
	_barra.hide()
	# Las versiones reforzadas no ocupan casilla: se eligen tocando otra vez la de su pieza.
	_piezas_orden = mundo.piezas.values().filter(func(p: DatosPieza) -> bool: return p.reforzar == "")
	_piezas_orden.sort_custom(func(a: DatosPieza, b: DatosPieza) -> bool: return a.orden < b.orden)
	_piezas_orden.append(null)
	_en_casilla = _piezas_orden.duplicate()
	for p: DatosPieza in mundo.piezas.values():
		if p.reforzar != "":
			_refuerzos[p.reforzar] = p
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
	# Con minimapa, el botón del mapa es el minimapa mismo.
	_mini.visible = Juego.minimapa
	_mini.position = Vector2(v.x - _margen - 28 - MINI.x, 5)
	_mapa.self_modulate.a = 0.0 if Juego.minimapa else 1.0
	_mapa.size = MINI if Juego.minimapa else Vector2(24, 24)
	_mapa.position = _mini.position if Juego.minimapa else Vector2(v.x - _margen - 51, 4)
	_atacar.position = Vector2(v.x - _margen - 44, v.y - 46)
	_interactuar.position = Vector2(v.x - _margen - 82, v.y - 36)
	_mascota.position = Vector2(v.x - _margen - 78, v.y - 74)
	_caza.position = Vector2(v.x - _margen - 114, v.y - 68)
	_construir.position = Vector2(v.x - _margen - 38, v.y - 84)
	var x0 := floorf(v.x / 2.0) - 58
	for i in 3:
		_ranuras[i].position = Vector2(x0 + i * 29, v.y - 33)
	_comer.position = Vector2(x0 + 87, v.y - 33)
	_barra.position = Vector2(maxf(floorf((v.x - _slots.size() * 30.0) / 2.0), _margen + 80.0), v.y - 35)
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
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_R:
		usar_mascota()
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_T:
		llamar_caza()
	elif event is InputEventKey and event.pressed and event.physical_keycode in [KEY_1, KEY_2, KEY_3]:
		elegir_arma(event.physical_keycode - KEY_1)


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
	if not construyendo and mundo.jugador.vehiculo:
		Sonido.tocar("error")
		mundo.texto_flotante(mundo.jugador.position, "Bájate para construir", Interfaz.NARANJA)
		return
	construyendo = not construyendo
	_dedo_obra = -1
	_barra.visible = construyendo
	for b: BotonTactil in [_atacar, _interactuar, _comer] + _ranuras:
		b.visible = not construyendo
		b.soltar()
	mundo.jugador.quiere_atacar = false
	mundo.jugador.quiere_interactuar = false
	_mascota.visible = not construyendo and not mundo.jugador.mascota.is_empty()
	_mascota.soltar()
	_caza.visible = not construyendo and mundo.jugador.cazas > 0
	_caza.soltar()
	_construir.icono = Interfaz.icono("cerrar" if construyendo else "martillo")
	_construir.queue_redraw()
	if construyendo:
		elegir_pieza(maxi(_en_casilla.find(pieza), 0) if pieza else 0, false)
	mundo.get_node("Cuadricula").visible = construyendo
	Sonido.tocar("boton")


## `alternar`: tocar la casilla ya elegida cambia entre la pieza y su versión reforzada.
func elegir_pieza(i: int, alternar := true) -> void:
	var base: DatosPieza = _piezas_orden[i]
	if alternar and base and pieza == _en_casilla[i] and _refuerzos.has(base.id):
		_en_casilla[i] = _refuerzos[base.id] if _en_casilla[i] == base else base
		Sonido.tocar("boton")
	pieza = _en_casilla[i]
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
	_companeros.queue_redraw()
	if _mini.visible and Engine.get_process_frames() % 4 == 0:
		_mini.queue_redraw()
	_actualizar_estado()
	_pausa_revision -= delta
	if _pausa_revision > 0.0:
		return
	_pausa_revision = 0.1
	_reloj.queue_redraw() # Cuenta zombies y dibuja letras: con 10 veces por segundo sobra
	var o := mundo.objetivo()
	var nombres := { "subir": "volante", "bajar": "bajar", "levantar": "vida", "abrir": "mano", "tomar": "mano", "comprar": "mano", "adoptar": "mano", "recolectar": "mano", "reparar": "reparar", "banco": "martillo" }
	var nombre: String = "mano" if o.is_empty() else nombres[o[0]]
	var dibujo: Texture2D = _icono_fijo(nombre)
	if not o.is_empty() and o[0] == "tomar":
		dibujo = o[1].arma().textura
	elif not o.is_empty() and o[0] == "comprar":
		dibujo = o[1].agua().textura
	_interactuar.poner(dibujo, "", Interfaz.CLARO, o.is_empty())
	_actualizar_ranuras()
	_mascota.visible = not construyendo and not j.mascota.is_empty()
	_mascota.queue_redraw()
	_caza.visible = not construyendo and j.cazas > 0
	_caza.queue_redraw()
	_revisar_pista()
	if construyendo:
		_actualizar_inventario()


var _iconos := {}
func _icono_fijo(nombre: String) -> AtlasTexture:
	if not _iconos.has(nombre):
		_iconos[nombre] = Interfaz.icono(nombre)
	return _iconos[nombre]


func usar_mascota() -> void:
	var j := mundo.jugador
	if j.mascota.is_empty() or j.muerto:
		return
	if j.pausa_mascota > 0.0:
		Sonido.tocar("error")
		return
	Canal.pedir("mascota")


func llamar_caza() -> void:
	if mundo.jugador.cazas > 0 and not mundo.jugador.muerto:
		Canal.pedir("caza")


func _dibujar_caza() -> void:
	_caza.draw_arc(Vector2(16, 16), 15.0, 0, TAU, 28, Color(Interfaz.ROJO, 0.55 + 0.45 * sin(Time.get_ticks_msec() / 160.0)), 2.0)
	if mundo.jugador.cazas > 1:
		_caza.draw_string(_aviso.get_theme_font("font"), Vector2(22, 29), str(mundo.jugador.cazas), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Interfaz.AMARILLO)


func _texto_racha() -> String:
	return "Ataque aéreo: %d de %d zombies" % [mundo.jugador.racha, mundo.caza.meta]


func llego_mascota(d: DatosMascota) -> void:
	if _aviso == null:
		return
	aviso(d.nombre, d.descripcion)
	Sonido.tocar(d.sonido)


## Cara de la mascota, sus usos y la espera.
func _dibujar_mascota() -> void:
	var j := mundo.jugador
	if j.mascota.is_empty():
		return
	var d: DatosMascota = mundo.mascotas_datos[j.mascota.id]
	var lista := j.pausa_mascota <= 0.0
	_mascota.draw_texture_rect_region(d.textura, Rect2(8, 5, 16, 16), Rect2(0, 0, 16, 16), Color.WHITE if lista else Color(0.5, 0.5, 0.6))
	if lista:
		_mascota.draw_arc(Vector2(16, 16), 15.0, 0, TAU, 28, Color(d.color, 0.55 + 0.45 * sin(Time.get_ticks_msec() / 160.0)), 2.0)
	else:
		_mascota.draw_arc(Vector2(16, 16), 14.0, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - j.pausa_mascota / d.espera), 24, d.color, 2.0)
	for i in d.usos:
		var p := Vector2(16 - d.usos * 2.5 + i * 5, 23)
		_mascota.draw_rect(Rect2(p, Vector2(4, 4)), Interfaz.OSCURO)
		_mascota.draw_rect(Rect2(p + Vector2(0.5, 0.5), Vector2(3, 3)), d.color if i < int(j.mascota.usos) else Color("4a4a5a"))


func elegir_arma(i: int) -> void:
	if i <= mundo.jugador.armas.size():
		Sonido.tocar("boton")
		Canal.pedir("arma", [i])


## Las armas cambiaron: avisa si llegó una nueva.
func cambio_equipo(antes: Array) -> void:
	if _aviso == null:
		return
	_actualizar_ranuras()
	var j := mundo.jugador
	for x in j.armas:
		if antes.count(x.id) < j.armas.filter(func(y: Dictionary) -> bool: return y.id == x.id).size():
			var a: DatosArma = mundo.armas[x.id]
			aviso(a.nombre, a.descripcion)
			return


func _actualizar_ranuras() -> void:
	var j := mundo.jugador
	for i in 3:
		var b := _ranuras[i]
		var dibujo: Texture2D = null
		var barra := -1.0
		if i == 0:
			dibujo = mundo.armas["bate_clavos" if mundo.mejoras.has("bate_clavos") else "bate"].textura
		elif i <= j.armas.size():
			var a: DatosArma = mundo.armas[j.armas[i - 1].id]
			dibujo = a.textura
			barra = clampf(float(j.armas[i - 1].usos) / a.usos, 0.0, 1.0)
		if b.icono != dibujo or b.barra != barra or b.elegido != (i == j.activa):
			b.icono = dibujo
			b.barra = barra
			b.elegido = i == j.activa
			b.queue_redraw()
	var actual: Texture2D = _icono_fijo("golpe") if j.activa == 0 else j.arma_actual().textura
	var toca := j.vehiculo != null and j.vehiculo.accion(j) == "claxon"
	if toca:
		actual = _icono_fijo("claxon")
	if _atacar.icono != actual:
		_atacar.icono = actual
		_atacar.escala_icono = 2 if j.activa == 0 or toca else 1
	_atacar.queue_redraw()


## Puntos sobre el botón: golpes que faltan para la habilidad de la espada.
func _dibujar_carga() -> void:
	var j := mundo.jugador
	if j.activa == 0 or j.activa > j.armas.size() or (j.vehiculo and j.vehiculo.accion(j) != "atacar"):
		return
	var cada := j.arma_actual().golpes_especial
	for i in cada:
		var lleno: bool = i < int(j.armas[j.activa - 1].get("carga", 0))
		var p := Vector2(20 - cada * 3 + i * 6, 30)
		_atacar.draw_rect(Rect2(p - Vector2(1, 1), Vector2(6, 6)), Interfaz.OSCURO)
		_atacar.draw_rect(Rect2(p, Vector2(4, 4)), j.arma_actual().color if lleno else Color("4a4a5a"))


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
		var p: DatosPieza = _en_casilla[i]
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
	if not _barra.has_node("Costos"):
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
		var p: DatosPieza = _en_casilla[i]
		if _piezas_orden[i] and _refuerzos.has(_piezas_orden[i].id):
			# Dos puntitos arriba: esta casilla tiene versión reforzada; el encendido es el que está puesto.
			for k in 2:
				var encendido: bool = (k == 1) == (p != _piezas_orden[i])
				capa.draw_rect(Rect2(i * 30 + 20 + k * 3, 3, 2, 2), Interfaz.AMARILLO if encendido else Color(Interfaz.CLARO, 0.35))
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
		var texto := pieza.nombre
		var base := _piezas_orden[maxi(_en_casilla.find(pieza), 0)] as DatosPieza
		if base and _refuerzos.has(base.id):
			texto += "  (toca otra vez: %s)" % ("madera" if pieza != base else "lámina")
		var ancho := _slots.size() * 30.0
		capa.draw_string_outline(fuente, Vector2(0, -4), texto, HORIZONTAL_ALIGNMENT_CENTER, ancho, 8, 2, Interfaz.OSCURO)
		capa.draw_string(fuente, Vector2(0, -4), texto, HORIZONTAL_ALIGNMENT_CENTER, ancho, 8, Interfaz.AMARILLO)


func _dibujar_barras() -> void:
	var j := mundo.jugador
	var datos := [["vida", j.vida / j.tope_vida(), Color("b3202a")], ["hambre", j.hambre / 100.0, Color("c08040")]]
	for i in 2:
		var y := i * 13
		var p: float = datos[i][1]
		_barras.draw_texture(_icono_fijo(datos[i][0]), Vector2(0, y))
		var parpadea := p < 0.25 and fmod(Time.get_ticks_msec() / 250.0, 2.0) < 1.0
		Interfaz.barra(_barras, Rect2(15, y + 4, 50, 5), p, Color.WHITE if parpadea else datos[i][2])
	for i in j.aguas.size():
		_barras.draw_texture(mundo.aguas[j.aguas[i]].textura, Vector2(i * 13, 69))
	if j.vehiculo:
		_dibujar_tablero(j.vehiculo)
	if j.con_frio:
		var f := _aviso.get_theme_font("font")
		_barras.draw_string_outline(f, Vector2(69, 22), "Frío", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 2, Interfaz.OSCURO)
		_barras.draw_string(f, Vector2(69, 22), "Frío", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("9ac8f0"))


## Aguante y gasolina de lo que se maneja.
func _dibujar_tablero(v: Vehiculo) -> void:
	var o := Vector2(0, 83)
	_barras.draw_texture(_icono_fijo(v.datos.icono), o)
	var y := o.y + 1
	for x in [[v.vida, v.datos.vida, Color("8a94a0")], [v.gas, v.datos.tanque, Interfaz.AMARILLO]]:
		if x[1] <= 0.0:
			continue
		var p: float = clampf(x[0] / x[1], 0.0, 1.0)
		Interfaz.barra(_barras, Rect2(15, y + 1, 50, 3), p, Interfaz.ROJO if p < 0.2 else x[2])
		y += 6


func subio(v: Vehiculo) -> void:
	if _aviso == null:
		return
	if construyendo:
		alternar_construccion()
	aviso(v.datos.nombre, v.datos.descripcion)


## Lo que rodea al jugador. Tocarlo abre el mapa completo.
func _dibujar_mini() -> void:
	var visto := mundo.presa_cercana(mundo.jugador.position) if mundo.jugador.estado == Jugador.Estado.FUERA else null
	var yo := (visto if visto else mundo.jugador).position / Mundo.T
	var o := (yo - MINI / 2.0).clamp(Vector2.ZERO, Vector2(mundo.tamano) - MINI).floor()
	_mini.draw_rect(Rect2(Vector2(-2, -2), MINI + Vector2(4, 4)), Interfaz.OSCURO)
	_mini.draw_rect(Rect2(Vector2(-1, -1), MINI + Vector2(2, 2)), Color("6f7482"))
	_mini.draw_texture_rect_region(_textura_mapa, Rect2(Vector2.ZERO, MINI), Rect2(o, MINI))
	if mundo.es_noche():
		_mini.draw_rect(Rect2(Vector2.ZERO, MINI), Color(0.05, 0.05, 0.2, 0.4))
	var dentro := Rect2(Vector2.ZERO, MINI - Vector2.ONE)
	for c: Vector2i in mundo.estructuras:
		if dentro.has_point(Vector2(c) - o):
			_mini.draw_rect(Rect2(Vector2(c) - o, Vector2.ONE), Color("f0c88a"))
	for z in mundo.zombies:
		if z.estado != Zombie.Estado.INACTIVO and z.estado != Zombie.Estado.MURIENDO:
			var p := (z.position / Mundo.T - o).floor()
			if dentro.has_point(p):
				_mini.draw_rect(Rect2(p, Vector2(2, 2)), Interfaz.ROJO)
	for h: Hallazgo in mundo.hallazgos.lista.values():
		if h.marca or (h.tipo == "carrito" and h.movido):
			_punto_mini(h.position / Mundo.T - o, Interfaz.AMARILLO if h.marca else h.agua().color, h.marca)
	for v: Vehiculo in mundo.vehiculos.lista.values():
		if v.visto and v.ocupantes.is_empty():
			_punto_mini(v.position / Mundo.T - o, Color("7ad0f0"), false)
	for j: Jugador in mundo.jugadores.values():
		if not j.es_local:
			_punto_mini(j.position / Mundo.T - o, Red.COLORES[j.color], true)
	var b := mundo.base()
	if b.is_finite():
		# Casita: si queda lejos, se pega a la orilla del lado de la base.
		var p := (b / Mundo.T - o).clamp(Vector2(3, 3), MINI - Vector2(4, 4)).floor()
		_mini.draw_rect(Rect2(p - Vector2(3, 3), Vector2(7, 7)), Interfaz.OSCURO)
		_mini.draw_rect(Rect2(p + Vector2(0, -2), Vector2(1, 1)), Interfaz.ROJO)
		_mini.draw_rect(Rect2(p + Vector2(-1, -1), Vector2(3, 1)), Interfaz.ROJO)
		_mini.draw_rect(Rect2(p + Vector2(-2, 0), Vector2(5, 1)), Interfaz.ROJO)
		_mini.draw_rect(Rect2(p + Vector2(-1, 1), Vector2(3, 2)), Color.WHITE)
	var m := (yo - o).floor()
	_mini.draw_rect(Rect2(m - Vector2(1, 1), Vector2(4, 4)), Interfaz.OSCURO)
	_mini.draw_rect(Rect2(m, Vector2(2, 2)), Color.WHITE)


func _punto_mini(p: Vector2, color: Color, en_orilla: bool) -> void:
	if en_orilla:
		p = p.clamp(Vector2(1, 1), MINI - Vector2(2, 2))
	elif not Rect2(Vector2.ONE, MINI - Vector2(2, 2)).has_point(p):
		return
	p = p.floor()
	_mini.draw_rect(Rect2(p - Vector2(1, 1), Vector2(4, 4)), Interfaz.OSCURO)
	_mini.draw_rect(Rect2(p, Vector2(2, 2)), color)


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
	var color := Color("7d93c8") if noche else (Interfaz.NARANJA if c.fase == Ciclo.Fase.ATARDECER else Interfaz.AMARILLO)
	Interfaz.barra(_reloj, Rect2(9, 13, 62, 3), 1.0 - c.avance(), color)
	_reloj.draw_texture(_icono_fijo("luna" if noche else "sol"), Vector2(-6, 8))
	# Vida de los titanes.
	var y := 21.0
	for z in mundo.zombies:
		if z.datos and z.datos.jefe and z.estado in [Zombie.Estado.PERSEGUIR, Zombie.Estado.VAGAR]:
			Interfaz.barra(_reloj, Rect2(-9, y + 1, 98, 4), z.fraccion, z.datos.color.lerp(Interfaz.ROJO, 0.6))
			_reloj.draw_string_outline(f, Vector2(-20, y + 14), z.datos.nombre, HORIZONTAL_ALIGNMENT_CENTER, 120, 8, 2, Interfaz.OSCURO)
			_reloj.draw_string(f, Vector2(-20, y + 14), z.datos.nombre, HORIZONTAL_ALIGNMENT_CENTER, 120, 8, Interfaz.CLARO)
			y += 17.0


## Flechas en la orilla hacia los compañeros, y su vida debajo del botón de pausa.
func _dibujar_companeros() -> void:
	var f := _aviso.get_theme_font("font")
	var v := get_viewport().get_visible_rect().size
	var y := 60.0 if Juego.minimapa else 38.0
	var b := mundo.base()
	if b.is_finite() and not _ventana:
		_en_la_orilla(b, Interfaz.AMARILLO, _icono_fijo("casa"), "%d m" % roundi(b.distance_to(mundo.jugador.position) / Mundo.T))
	# De dónde viene la horda.
	if mundo.ciclo.fase in [Ciclo.Fase.ATARDECER, Ciclo.Fase.NOCHE] and not _ventana:
		for i in mundo.accesos:
			_en_la_orilla(Mundo.centro(mundo.mapa.accesos[i].celda), Interfaz.ROJO, _icono_fijo("calavera"))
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
			_companeros.draw_rect(Rect2(x + 29, y + 3, ceilf(30.0 * clampf(j.vida / j.tope_vida(), 0.0, 1.0)), 2), Color("b3202a"))
		y += 17
		_en_la_orilla(j.position, Interfaz.ROJO if j.estado == Jugador.Estado.CAIDO else c)


## Flecha alrededor del jugador hacia un punto que no se ve.
func _en_la_orilla(punto: Vector2, color: Color, icono: Texture2D = null, texto := "") -> void:
	var v := get_viewport().get_visible_rect().size
	var p := mundo.get_canvas_transform() * punto
	if Rect2(Vector2.ZERO, v).has_point(p):
		return
	# Un óvalo alrededor del jugador: así no queda detrás de los botones ni de las barras.
	var dir := p - v / 2.0
	var borde := v / 2.0 + dir.normalized() * Vector2(v.x / 2.0 - 62.0, v.y / 2.0 - 40.0)
	var a := dir.normalized()
	var lado := a.orthogonal() * 4.0
	_companeros.draw_colored_polygon(PackedVector2Array([borde + a * 10.0, borde + a * 2.0 + lado, borde + a * 2.0 - lado]), color)
	if icono:
		_companeros.draw_texture(icono, (borde - a * 7.0 - Vector2(6, 6)).floor())
	if texto != "":
		var f := _aviso.get_theme_font("font")
		var t := (borde - a * 20.0 + Vector2(-20, 3)).floor()
		_companeros.draw_string_outline(f, t, texto, HORIZONTAL_ALIGNMENT_CENTER, 40, 8, 2, Interfaz.OSCURO)
		_companeros.draw_string(f, t, texto, HORIZONTAL_ALIGNMENT_CENTER, 40, 8, color)


func _actualizar_estado() -> void:
	var j := mundo.jugador
	var texto := ""
	if Red.activa and not mundo.es_servidor and Time.get_ticks_msec() - Canal.ultimo_paquete > 2500:
		texto = "Esperando a %s..." % Red.nombre_de(1)
	elif not mundo.sincronizado:
		texto = "Entrando a la partida..."
	elif (Red.activa or j.renace > 0.0) and j.estado == Jugador.Estado.CAIDO:
		if j.rescate > 0.5:
			texto = "Te estás levantando..."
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


func mostrar_zona(zona: Dictionary) -> void:
	var peligro: String = ["Tranquilo", "Pocos zombies", "Zombies", "Peligroso", "Muy peligroso"][clampi(zona.peligro, 0, 4)]
	aviso(zona.nombre, peligro)


func aviso(texto: String, detalle := "") -> void:
	if _aviso_detalle == null:
		_aviso_detalle = Interfaz.etiqueta("", 8)
		_aviso_detalle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_aviso.add_child(_aviso_detalle)
	_aviso_detalle.text = detalle
	_aviso_detalle.position = Vector2(0, 20)
	_aviso_detalle.size = Vector2(_aviso.size.x, 10)
	if _aviso_tween:
		_aviso_tween.kill()
	_aviso.text = texto
	_aviso.modulate.a = 1.0
	_aviso_tween = create_tween()
	_aviso_tween.tween_interval(3.5 if detalle.length() > 14 else 2.0)
	_aviso_tween.tween_property(_aviso, "modulate:a", 0.0, 0.6)


## Pistas del primer día: cada una se quita al cumplirla.
func _revisar_pista() -> void:
	var j := mundo.jugador
	if mundo.ciclo.fase != Ciclo.Fase.DIA or mundo.ciclo.numero > 1 or _paso_pista > 5:
		_pista.text = ""
		return
	match _paso_pista:
		0:
			_pista.text = "Mueve el pulgar izquierdo para caminar"
			if j.velocity.length() > 10.0: _paso_pista = 1
		1:
			_pista.text = "Golpea un árbol o usa la mano junto a él (%d/15)" % mundo.inventario.madera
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
		5:
			_pista.text = "Busca cajas que destellan: esconden armas"
			if not j.armas.is_empty(): _paso_pista = 6


# --- Ventanas ---------------------------------------------------------------------

func _abrir(titulo: String, lineas: Array, botones: Array, color := Interfaz.CLARO) -> void:
	cerrar_ventana()
	_joystick.soltar()
	for b in [_atacar, _interactuar, _construir, _pausa, _mapa, _comer, _mascota, _caza]:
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
	var columnas := botones.size() if botones.size() < 4 else 2
	var filas := ceili(float(botones.size()) / maxi(columnas, 1))
	var alto := 34 + lineas.size() * 11 + 2 + filas * 28
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", Interfaz.caja(Interfaz.FONDO, Interfaz.BORDE))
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
	var ancho := (212 - (columnas - 1) * 4) / columnas
	for i in botones.size():
		var b := BotonTactil.crear(Vector2(ancho, 24), false)
		b.texto = botones[i][0]
		b.position = Vector2(4 + i % columnas * (ancho + 4), alto - 28 * (filas - i / columnas))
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


## El pueblo completo. Las zonas muestran su nombre cuando alguien del grupo ya fue.
func abrir_mapa() -> void:
	if _ventana:
		return
	Sonido.tocar("boton")
	_abrir("", [], [["Cerrar", cerrar_ventana]])
	for n in _ventana.get_children():
		n.queue_free()
	var hoja := Control.new()
	hoja.set_anchors_preset(Control.PRESET_FULL_RECT)
	hoja.draw.connect(_dibujar_mapa.bind(hoja))
	_ventana.add_child(hoja)
	var reloj := Timer.new()
	reloj.wait_time = 0.25
	reloj.autostart = true
	reloj.timeout.connect(hoja.queue_redraw)
	_ventana.add_child(reloj)
	# Se arrastra con el dedo; tocar sin arrastrar lo cierra.
	_vista_mapa = mundo.jugador.position / 8.0
	_arrastre = 0.0
	hoja.gui_input.connect(_mover_mapa.bind(hoja))
	hoja.mouse_filter = Control.MOUSE_FILTER_STOP


var _vista_mapa := Vector2.ZERO ## Punto del mapa al centro de la pantalla, en píxeles del dibujo
var _arrastre := 0.0
var _dedo_mapa := Vector2.ZERO

func _mover_mapa(event: InputEvent, hoja: Control) -> void:
	if event is InputEventScreenDrag:
		_vista_mapa -= event.position - _dedo_mapa
		_arrastre += event.position.distance_to(_dedo_mapa)
		_dedo_mapa = event.position
		hoja.queue_redraw()
	elif event is InputEventScreenTouch and event.pressed:
		_arrastre = 0.0
		_dedo_mapa = event.position
	elif event is InputEventScreenTouch and _arrastre < 6.0:
		cerrar_ventana()


func _dibujar_mapa(hoja: Control) -> void:
	var v := get_viewport().get_visible_rect().size
	var tam := Vector2(mundo.tamano) * 2.0
	# Si no cabe, se queda dentro de sus orillas.
	var mitad := (v / 2.0 - Vector2(8, 8)).min(tam / 2.0)
	_vista_mapa = _vista_mapa.clamp(mitad, tam - mitad)
	var o := (v / 2.0 - _vista_mapa).floor()
	var f := _aviso.get_theme_font("font")
	hoja.draw_rect(Rect2(Vector2.ZERO, v), Color(0.05, 0.04, 0.08, 0.8))
	hoja.draw_rect(Rect2(o - Vector2(3, 3), tam + Vector2(6, 6)), Color("6f7482"))
	hoja.draw_rect(Rect2(o - Vector2(2, 2), tam + Vector2(4, 4)), Interfaz.OSCURO)
	hoja.draw_texture_rect(_textura_mapa, Rect2(o, tam), false)
	for c: Vector2i in mundo.estructuras:
		hoja.draw_rect(Rect2(o + Vector2(c) * 2.0, Vector2(2, 2)), Color("e0b070"))
	for e: Estructura in mundo.estructuras.values():
		if e.datos.luz > 0.0 and e.position != mundo.base():
			hoja.draw_texture(_icono_fijo("fogata"), (o + e.position / 8.0 - Vector2(6, 8)).floor())
	for i in mundo.mapa.zonas.size():
		var z: Dictionary = mundo.mapa.zonas[i]
		if z.rect.size.x >= mundo.tamano.x: # La carretera cruza todo: sin nombre
			continue
		var visto := mundo.zonas_vistas.has(i)
		var p := o + Vector2(z.rect.get_center()) * 2.0 + Vector2(-50, 3)
		p.x = clampf(p.x, o.x - 12.0, o.x + tam.x - 88.0)
		var nombre: String = z.nombre if visto else "?"
		hoja.draw_string_outline(f, p.floor(), nombre, HORIZONTAL_ALIGNMENT_CENTER, 100, 8, 2, Interfaz.OSCURO)
		hoja.draw_string(f, p.floor(), nombre, HORIZONTAL_ALIGNMENT_CENTER, 100, 8, (Interfaz.CLARO if z.peligro < 3 else Interfaz.NARANJA) if visto else Color("9aa0a8"))
	for h: Hallazgo in mundo.hallazgos.lista.values():
		if h.marca:
			hoja.draw_texture(_icono_fijo("meteoro" if h.tipo == "crater" else ("vida" if h.tipo == "mascota" else "estrella")), (o + h.position / 8.0 - Vector2(6, 6)).floor())
	for x: Vehiculo in mundo.vehiculos.lista.values():
		if x.visto:
			hoja.draw_texture(_icono_fijo(x.datos.icono), (o + x.position / 8.0 - Vector2(6, 6)).floor())
	if mundo.base().is_finite():
		hoja.draw_texture(_icono_fijo("casa"), (o + mundo.base() / 8.0 - Vector2(6, 8)).floor())
	var guia := "Arrastra para ver todo. Toca para cerrar"
	hoja.draw_string_outline(f, Vector2(0, v.y - 5), guia, HORIZONTAL_ALIGNMENT_CENTER, v.x, 8, 2, Interfaz.OSCURO)
	hoja.draw_string(f, Vector2(0, v.y - 5), guia, HORIZONTAL_ALIGNMENT_CENTER, v.x, 8, Interfaz.AMARILLO)
	for i in mundo.accesos:
		hoja.draw_texture(_icono_fijo("calavera"), (o + Vector2(mundo.mapa.accesos[i].celda) * 2.0 - Vector2(6, 6)).floor())
	for j: Jugador in mundo.jugadores.values():
		var p := (o + j.position / 8.0).floor()
		hoja.draw_rect(Rect2(p - Vector2(2, 2), Vector2(5, 5)), Interfaz.OSCURO)
		hoja.draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), Color.WHITE if j.es_local else Red.COLORES[j.color])


func abrir_pausa() -> void:
	if _ventana or (mundo.jugador.muerto and not Red.activa):
		return
	var nota := "Se guarda sola en cada amanecer."
	if Red.activa:
		nota = "En grupo el juego sigue corriendo." if not mundo.es_servidor else "Si sales, se cierra la sala para todos."
	if Red.codigo != "":
		nota = "Código para entrar: %s" % Red.codigo
	_abrir("Pausa", ["Dificultad: %s" % mundo.dificultad.nombre, _texto_racha(), nota], [
		["Seguir", cerrar_ventana],
		["Sonido: sí" if Juego.sonido_activo else "Sonido: no", func() -> void:
			Juego.sonido_activo = not Juego.sonido_activo
			Juego.guardar_ajustes()
			cerrar_ventana()
			abrir_pausa()],
		["Minimapa: sí" if Juego.minimapa else "Minimapa: no", func() -> void:
			Juego.minimapa = not Juego.minimapa
			Juego.guardar_ajustes()
			_acomodar()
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
		if not t.jefe and c.numero + 1 == mundo.primera_noche(t):
			lineas.append("Hoy en la noche llega: %s" % t.nombre)
	var grandes := mundo.titanes_de(c.numero + 1)
	if not grandes.is_empty():
		lineas.append("¡Prepárate! En la noche viene un %s" % grandes[0].nombre)
	lineas.append(_texto_racha())
	if mundo.es_servidor:
		lineas.append("Mascota segura en %d zombies o menos" % mundo.mascotas.faltan())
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
		"Dificultad: %s" % mundo.dificultad.nombre,
		"Noches sobrevividas: %d" % n,
		"¡Nuevo récord!" if nuevo_record else "Récord%s en %s: %d" % [" en grupo" if Red.activa else "", mundo.dificultad.nombre, Juego.record_actual()],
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
