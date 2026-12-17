class_name Combate extends Node
## Resuelve los ataques en el anfitrión y muestra sus efectos en todos los aparatos.

const ANCHO_BALA := 7.0 ## Qué tan cerca de la línea cuenta como acierto
const DURA_AGUJERO := 2.4

var mundo: Mundo
var _agujeros: Array[Dictionary] = [] ## {pos, queda, arma}
var _vuelos: Array[Dictionary] = [] ## Proyectiles en camino: {pos, falta, arma}


# --- Puntería (en el aparato de quien ataca) ------------------------------------

## El zombie más cercano que el arma alcanza y que no está detrás de una pared, o null.
func blanco(j: Jugador, arma: DatosArma) -> Zombie:
	var mejor: Zombie = null
	var dist := arma.alcance + (8.0 if arma.es_cuerpo() else 0.0)
	for z in mundo.zombies:
		if not z.vivo():
			continue
		var d := z.position.distance_to(j.position)
		if d < dist and (arma.es_cuerpo() or hay_linea(j.position, z.position)):
			dist = d
			mejor = z
	return mejor


## Las paredes de los edificios tapan; los muros del jugador, árboles y autos no.
func hay_linea(a: Vector2, b: Vector2) -> bool:
	return tope_de_linea(a, b).distance_squared_to(b) < 1.0


## Hasta dónde llega una línea antes de chocar con un edificio.
func tope_de_linea(a: Vector2, b: Vector2) -> Vector2:
	var pasos := ceili(a.distance_to(b) / 5.0)
	var antes := a
	for i in range(1, pasos + 1):
		var p := a.lerp(b, float(i) / pasos)
		if mundo.mapa.letra(Mundo.a_celda(p)) in ["#", "W"]:
			return antes
		antes = p
	return b


# --- Ataque (solo en el anfitrión) ------------------------------------------------

func atacar(j: Jugador, dir: Vector2) -> void:
	var arma := j.arma_actual()
	dir = dir.normalized() if dir != Vector2.ZERO else Vector2.DOWN
	var acerto := false
	match arma.tipo:
		"cuerpo": acerto = _golpe(j, arma, dir)
		"bala": _balas(j, arma, dir)
		"haz": _haz(j, arma, dir)
		"orbe", "vacio": _lanzar(j, arma, dir)
	mundo.ver_golpe(j, dir, acerto)
	Canal.golpe(j.id, dir, acerto)
	if arma.ruido > 0.0:
		_despertar(j.position, arma.ruido)
	if acerto or not arma.es_cuerpo():
		j.gastar_arma()


func _golpe(j: Jugador, arma: DatosArma, dir: Vector2) -> bool:
	# Un poco más de alcance para los clientes: ven a los zombies con algo de retraso.
	var alcance := arma.alcance + (0.0 if j.es_local else 5.0)
	var tocados: Array[Zombie] = []
	for z in _cerca(j.position, alcance):
		if absf(dir.angle_to(j.position.direction_to(z.position))) < 1.2:
			tocados.append(z)
	for z in tocados:
		_herir(z, arma.dano, j.position.direction_to(z.position) * arma.empuje, arma.efecto)
	if arma.efecto == "vampiro":
		j.curar(2.0 * tocados.size())
	if not tocados.is_empty() and j.cargar_especial():
		_especial(j, arma, dir)
	return not tocados.is_empty()


## Habilidad mágica de las espadas.
func _especial(j: Jugador, arma: DatosArma, dir: Vector2) -> void:
	var pos := j.position + Vector2(0, -4)
	match arma.efecto:
		"fuego":
			for z in _cerca(j.position, 62.0):
				if absf(dir.angle_to(j.position.direction_to(z.position))) < 0.9:
					_herir(z, 18, dir * 90.0, "fuego")
			_mostrar("cono", [pos, dir], arma, 0.45, 62.0, "fuego")
		"hielo":
			for z in _cerca(j.position, 52.0):
				_herir(z, 10, Vector2.ZERO, "hielo")
				z.congelar(3.5)
			_mostrar("onda", [pos], arma, 0.45, 52.0, "hielo")
		"trueno":
			var pts := [pos]
			var usados := {}
			var desde := j.position
			for i in 6:
				var sig: Zombie = null
				var dist := 62.0
				for z in _cerca(desde, dist):
					if not usados.has(z) and z.position.distance_to(desde) < dist:
						dist = z.position.distance_to(desde)
						sig = z
				if sig == null:
					break
				usados[sig] = true
				desde = sig.position
				pts.append(sig.position + Vector2(0, -5))
				_herir(sig, 32, Vector2.ZERO, "")
			if pts.size() > 1:
				_mostrar("rayos", pts, arma, 0.22, 0.0, "trueno")
		"vampiro":
			var fin := tope_de_linea(j.position, j.position + dir * 105.0)
			var tocados := _en_linea(j.position, fin, 13.0)
			for z in tocados:
				_herir(z, 30, dir * 60.0, "")
			j.curar(3.0 * tocados.size())
			_mostrar("tajo", [pos, fin + Vector2(0, -4)], arma, 0.3, 0.0, "filo")


func _balas(j: Jugador, arma: DatosArma, dir: Vector2) -> void:
	var pos := _boca(j, dir)
	var pts := []
	for i in arma.perdigones:
		var giro := deg_to_rad(arma.dispersion) * (randf() - 0.5 if arma.perdigones == 1 else (i + 0.5) / arma.perdigones - 0.5)
		var d := dir.rotated(giro)
		var fin := tope_de_linea(j.position, j.position + d * arma.alcance)
		var tocados := _en_linea(j.position, fin, ANCHO_BALA + (0.0 if j.es_local else 3.0))
		for k in mini(arma.atraviesa, tocados.size()):
			_herir(tocados[k], arma.dano, d * arma.empuje, arma.efecto)
			if k == arma.atraviesa - 1:
				fin = tocados[k].position
		pts.append_array([pos, fin + Vector2(0, -4)])
	_mostrar("bala", pts, arma, 0.08)


func _haz(j: Jugador, arma: DatosArma, dir: Vector2) -> void:
	var fin := tope_de_linea(j.position, j.position + dir * arma.alcance)
	for z in _en_linea(j.position, fin, 9.0):
		_herir(z, arma.dano, dir * arma.empuje, arma.efecto)
	_mostrar("haz", [_boca(j, dir), fin + Vector2(0, -4)], arma, 0.1)


## El proyectil viaja hasta el primer zombie de la línea (o hasta la pared) y ahí estalla.
func _lanzar(j: Jugador, arma: DatosArma, dir: Vector2) -> void:
	var fin := tope_de_linea(j.position, j.position + dir * arma.alcance)
	var tocados := _en_linea(j.position, fin, 9.0)
	if not tocados.is_empty():
		fin = tocados[0].position
	var tiempo := maxf(j.position.distance_to(fin) / arma.velocidad, 0.04)
	_vuelos.append({ "pos": fin, "falta": tiempo, "arma": arma })
	_mostrar("orbe", [_boca(j, dir), fin + Vector2(0, -4)], arma, tiempo)


func _physics_process(delta: float) -> void:
	if not mundo.es_servidor:
		return
	for v in _vuelos.duplicate():
		v.falta -= delta
		if v.falta > 0.0:
			continue
		_vuelos.erase(v)
		if v.arma.tipo == "vacio":
			_agujeros.append({ "pos": v.pos, "queda": DURA_AGUJERO, "arma": v.arma })
			_mostrar("agujero", [v.pos], v.arma, DURA_AGUJERO, v.arma.radio, "vacio")
		else:
			_estallar(v.pos, v.arma)
	for a in _agujeros.duplicate():
		a.queda -= delta
		for z in _cerca(a.pos, a.arma.radio):
			z.jalar(a.pos, 75.0)
		if a.queda <= 0.0:
			_agujeros.erase(a)
			_estallar(a.pos, a.arma)


func _estallar(pos: Vector2, arma: DatosArma) -> void:
	for z in _cerca(pos, arma.radio):
		_herir(z, arma.dano, pos.direction_to(z.position) * arma.empuje, arma.efecto)
	_mostrar("explosion", [pos], arma, 0.35, arma.radio, "explosion")


func _herir(z: Zombie, dano: int, empuje: Vector2, efecto: String) -> void:
	if efecto == "fuego":
		z.quemar(3.0)
	elif efecto == "hielo":
		z.congelar(1.8)
	z.recibir_dano(dano, empuje)


func _cerca(p: Vector2, radio: float) -> Array[Zombie]:
	var res: Array[Zombie] = []
	for z in mundo.zombies:
		if z.vivo() and z.position.distance_to(p) <= radio:
			res.append(z)
	return res


## Zombies sobre una línea, del más cercano al más lejano.
func _en_linea(a: Vector2, b: Vector2, ancho: float) -> Array[Zombie]:
	var res: Array[Zombie] = []
	for z in mundo.zombies:
		if z.vivo() and Geometry2D.get_closest_point_to_segment(z.position, a, b).distance_to(z.position) <= ancho:
			res.append(z)
	res.sort_custom(func(x: Zombie, y: Zombie) -> bool: return x.position.distance_squared_to(a) < y.position.distance_squared_to(a))
	return res


## El ruido atrae a los zombies sueltos de alrededor.
func _despertar(pos: Vector2, distancia: float) -> void:
	for z in _cerca(pos, distancia):
		if z.estado == Zombie.Estado.VAGAR:
			z.estado = Zombie.Estado.PERSEGUIR


func _boca(j: Jugador, dir: Vector2) -> Vector2:
	return j.position + Vector2(0, -4) + dir * 13.0


# --- Lo que ven todos --------------------------------------------------------------

func _mostrar(clase: String, pts: Array, arma: DatosArma, tiempo: float, radio := 0.0, sonido := "") -> void:
	var lista := PackedVector2Array(pts)
	ver(clase, lista, arma.color, tiempo, radio, sonido)
	Canal.disparo(clase, lista, arma.color, tiempo, radio, sonido)


func ver(clase: String, pts: PackedVector2Array, color: Color, tiempo: float, radio: float, sonido: String) -> void:
	if pts.is_empty() or pts[0].distance_to(mundo.jugador.position) > 330.0:
		return
	if sonido != "":
		Sonido.tocar(sonido)
	if clase == "explosion":
		mundo.sacudir(2.5)
	if clase == "bala":
		for i in range(0, pts.size() - 1, 2):
			EfectoArma.crear(mundo.efectos, clase, PackedVector2Array([pts[i], pts[i + 1]]), color, tiempo)
	else:
		EfectoArma.crear(mundo.efectos, clase, pts, color, tiempo, radio)
