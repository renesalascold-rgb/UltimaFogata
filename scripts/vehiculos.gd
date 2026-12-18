class_name Vehiculos extends Node
## Reparte los vehículos, sube y baja gente, y resuelve atropellos, gasolina y roturas.
## Decide el anfitrión; cada cambio viaja como la ficha completa del vehículo.

@export var alcance_subir := 26.0
@export var dano_caida := 6 ## Al pegarle a un zombie en bici o patineta
@export var segundos_caida := 0.9
@export var dia_pista := 2 ## Cuándo empieza a hablar la radio del camión

var mundo: Mundo
var lista := {} ## id → Vehiculo
var _siguiente := 1
var _bombas: Array[Vector2] = []
var _pausa := 0.0
var _pausa_aviso := 0.0


func cercano(p: Vector2) -> Vehiculo:
	var mejor: Vehiculo = null
	var dist := 999.0
	for v: Vehiculo in lista.values():
		var d := v.position.distance_to(p) - v.datos.radio
		if d < alcance_subir - 5.0 and d < dist and v.ocupantes.size() < v.datos.asientos:
			dist = d
			mejor = v
	return mejor


func conocido(tipo: String) -> Vehiculo:
	for v: Vehiculo in lista.values():
		if v.datos.id == tipo:
			return v
	return null


# --- Reparto: solo el anfitrión ---------------------------------------------------------

func repartir() -> void:
	for d: DatosVehiculo in mundo.vehiculos_datos.values():
		for i in d.cuantos:
			_colocar(d, i == 0 and d.id == "bicicleta")


func _colocar(d: DatosVehiculo, junto_al_inicio := false) -> void:
	var lugares := mundo.mapa.estacionamientos.filter(func(e: Dictionary) -> bool: return e.tipo == d.id)
	lugares.shuffle()
	if junto_al_inicio:
		lugares.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.celda.distance_squared_to(mundo.mapa.inicio) < b.celda.distance_squared_to(mundo.mapa.inicio))
	for e in lugares:
		var p := Mundo.centro(e.celda)
		var libre := not mundo.estructuras.has(e.celda)
		for v: Vehiculo in lista.values():
			libre = libre and v.position.distance_to(p) > 60.0
		if libre and (junto_al_inicio or mundo._lejania(p) > 230.0):
			poner(d.id, p)
			return


func poner(tipo: String, p: Vector2) -> Vehiculo:
	var d: DatosVehiculo = mundo.vehiculos_datos[tipo]
	var f := { "id": _siguiente, "tipo": tipo, "px": p.x, "py": p.y, "ang": 0.0, "vida": d.vida, "gas": d.tanque * 0.6, "visto": false, "ocupantes": [] }
	var v := imponer(f)
	avisar(v)
	return v


func amanecer(dia: int) -> void:
	if dia == 1:
		repartir()
		return
	for d: DatosVehiculo in mundo.vehiculos_datos.values():
		var hay := lista.values().filter(func(v: Vehiculo) -> bool: return v.datos == d).size()
		if d.repone and hay < d.cuantos:
			_colocar(d)
	_pista(dia)


## La radio va soltando dónde quedó el camión.
func _pista(dia: int) -> void:
	var v := conocido("camion")
	if v == null or v.visto or dia < dia_pista:
		return
	await get_tree().create_timer(7.0).timeout # Después del rumor del día
	if not is_instance_valid(v) or not is_inside_tree():
		return
	var z := mundo.mapa.zona(Mundo.a_celda(v.position))
	var paso := (dia - dia_pista) / 2
	if paso == 0:
		mundo.hallazgos._anunciar("Radio", "El camión 13 nunca llegó a la escuela")
	elif paso == 1:
		mundo.hallazgos._anunciar("Radio: el camión 13", "Lo escondieron en: %s" % (mundo.mapa.zonas[z].nombre if z >= 0 else "las afueras"))
	else:
		v.visto = true
		avisar(v)
		mundo.hallazgos._anunciar("El camión 13", "Ya está marcado en tu mapa")


# --- Subir y bajar ------------------------------------------------------------------------

func subir(j: Jugador, v: Vehiculo) -> void:
	if j.vehiculo or v.ocupantes.size() >= v.datos.asientos or j.aturdido > 0.0:
		return
	var nuevos := v.ocupantes.duplicate()
	nuevos.append(j.id)
	_acomodar(v, nuevos)
	v.visto = true
	avisar(v)
	Canal.efecto(v.datos.sonido, v.position)


func bajar(j: Jugador) -> void:
	var v := j.vehiculo
	if v == null:
		return
	var nuevos := v.ocupantes.duplicate()
	nuevos.erase(j.id)
	_acomodar(v, nuevos)
	avisar(v)


## En todos los aparatos: quién va arriba de qué.
func _acomodar(v: Vehiculo, nuevos: Array) -> void:
	for j: Jugador in mundo.jugadores.values():
		if j.vehiculo == v and not nuevos.has(j.id):
			j.bajarse()
	v.ocupantes.assign(nuevos)
	for id in nuevos:
		var j: Jugador = mundo.jugadores.get(int(id))
		if j and j.vehiculo != v:
			j.subirse(v)


## Un lugar libre junto al vehículo, para bajarse sin quedar dentro de una pared.
func salida(v: Vehiculo) -> Vector2:
	if v.datos.radio < 8.0:
		return v.position + Vector2(0, 1)
	for d in [Vector2(0, 22), Vector2(0, -22), Vector2(26, 0), Vector2(-26, 0), Vector2(22, 18), Vector2(-22, 18), Vector2(22, -18), Vector2(-22, -18)]:
		var p: Vector2 = v.position + d
		if not (mundo.solido_en(p.x - 5, p.y - 5) or mundo.solido_en(p.x + 5, p.y - 5) or mundo.solido_en(p.x - 5, p.y + 5) or mundo.solido_en(p.x + 5, p.y + 5)):
			return p
	return v.position


# --- Mientras andan: solo el anfitrión --------------------------------------------------------

func _physics_process(delta: float) -> void:
	if mundo == null or not mundo.es_servidor:
		return
	_pausa -= delta
	_pausa_aviso -= delta
	var revisar := _pausa <= 0.0
	if revisar:
		_pausa = 0.5
	for v: Vehiculo in lista.values():
		if revisar and not v.visto:
			for j in mundo.activos():
				if j.position.distance_to(v.position) < (50.0 if v.datos.escondido else 150.0):
					v.visto = true
					v.por_avisar = true
		var c := v.conductor()
		if c == null:
			continue
		if v.datos.tanque > 0.0:
			_gastar(v, delta, revisar)
		if v.rapidez > v.datos.velocidad * 0.3:
			_atropellar(v, c)
			if revisar and is_instance_valid(v) and v.datos.ruido > 0.0:
				mundo.combate._despertar(v.position, v.datos.ruido)
	if _pausa_aviso <= 0.0:
		_pausa_aviso = 0.4
		for v: Vehiculo in lista.values():
			if v.por_avisar:
				avisar(v)


func _gastar(v: Vehiculo, delta: float, revisar: bool) -> void:
	if revisar:
		if _bombas.is_empty():
			for r: PuntoRecurso in mundo.recursos.values():
				if r.datos.id == "bomba":
					_bombas.append(r.position)
		if v.gas < v.datos.tanque - 1.0:
			for b in _bombas:
				if b.distance_to(v.position) < 44.0:
					v.gas = minf(v.gas + v.datos.tanque / 12.0, v.datos.tanque)
					v.por_avisar = true
					Canal.efecto("agua", v.position, "Tanque lleno" if v.gas >= v.datos.tanque - 1.0 else "Cargando", Color("f6d64a"))
					return
	if v.rapidez > 15.0 and v.gas > 0.0:
		v.gas = maxf(v.gas - delta, 0.0)
		v.por_avisar = true
		if v.gas <= 0.0:
			Canal.efecto("error", v.position, "¡Sin gasolina!", Color("f08a2a"))


func _atropellar(v: Vehiculo, c: Jugador) -> void:
	var ahora := Time.get_ticks_msec()
	for z in mundo.combate._cerca(v.position, v.datos.alcance):
		mundo.autor = c
		if ahora - int(v.golpeados.get(z.indice, -9999)) < 600:
			continue
		v.golpeados[z.indice] = ahora
		var lado := v.position.direction_to(z.position)
		if not v.datos.mata:
			# Bici y patineta: al primero, al suelo los dos.
			z.recibir_dano(4, (v.rumbo + lado).normalized() * 260.0)
			z.paralizar(1.2)
			mundo.autor = null
			_tirar(c)
			return
		if z.datos.jefe:
			# Contra un titán no hay carrocería que alcance.
			z.recibir_dano(mundo.ciclo.vida_de(90), Vector2.ZERO)
			mundo.autor = null
			Canal.efecto("golpe", z.position)
			desgastar(v, 25.0)
			if is_instance_valid(c) and c.vehiculo == v and v.datos.resistencia == 0.0:
				_tirar(c)
			return
		z.recibir_dano(9999, (v.rumbo * 1.4 + lado).normalized() * 300.0)
		mundo.autor = null
		Canal.efecto("golpe", z.position)
		desgastar(v, 1.0)
		if v.vida <= 0.0:
			return


func _tirar(j: Jugador) -> void:
	bajar(j)
	Canal.caida(j.id)
	j.ver_caida()
	Canal.efecto("golpe", j.position, ["¡Zape!", "¡Auch!", "¡Ay, güey!", "¡Mi rodilla!"].pick_random(), Color("f08a2a"))
	j.recibir_dano(dano_caida, Vector2.ZERO)


func desgastar(v: Vehiculo, cuanto: float) -> void:
	if v.datos.vida <= 0.0 or v.vida <= 0.0:
		return
	v.vida -= cuanto
	v.por_avisar = true
	if v.vida <= 0.0:
		_romper(v)


func _romper(v: Vehiculo) -> void:
	var p := v.position
	for id in v.ocupantes.duplicate():
		if mundo.jugadores.has(id):
			bajar(mundo.jugadores[id])
	Canal.vehiculo_quitado(v.id, true)
	borrar(v.id, true)
	for z in mundo.combate._cerca(p, 60.0):
		z.recibir_dano(mundo.ciclo.vida_de(20), p.direction_to(z.position) * 260.0)
	mundo.recibir("chatarra", 5)


# --- Alta, baja y copia -------------------------------------------------------------------------

func avisar(v: Vehiculo) -> void:
	v.por_avisar = false
	Canal.vehiculo(v.ficha())


func imponer(f: Dictionary) -> Vehiculo:
	var id := int(f.id)
	_siguiente = maxi(_siguiente, id + 1)
	var v: Vehiculo = lista.get(id)
	if v == null:
		v = Vehiculo.desde(mundo, f)
		lista[id] = v
		mundo.entidades.add_child(v)
	else:
		v.leer(f)
	_acomodar(v, f.ocupantes)
	return v


func borrar(id: int, roto := false) -> void:
	if not lista.has(id):
		return
	var v: Vehiculo = lista[id]
	_acomodar(v, [])
	lista.erase(id)
	if roto:
		Sonido.tocar("explosion")
		mundo.sacudir(6.0)
		mundo.texto_flotante(v.position, "¡Tronó!", Color("f08a2a"))
		EfectoArma.crear(mundo.efectos, "explosion", PackedVector2Array([v.position]), Color("ffb040"), 0.6, 60.0)
	v.queue_free()


## Vuelve a sentar a la gente (quien entra tarde recibe los vehículos antes que a los jugadores).
func reacomodar(fichas_v: Array) -> void:
	for f in fichas_v:
		if lista.has(int(f.id)):
			_acomodar(lista[int(f.id)], f.ocupantes)


func fichas() -> Array:
	return lista.values().map(func(v: Vehiculo) -> Dictionary: return v.ficha())


func restaurar(todas: Array, guardada: bool) -> void:
	for id in lista.keys():
		borrar(id)
	for f in todas:
		if mundo.vehiculos_datos.has(f.tipo):
			if guardada:
				f.ocupantes = [] # Los ids cambian de una sesión a otra
			imponer(f)
