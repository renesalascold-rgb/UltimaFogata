class_name Hallazgos extends Node
## Reparte cada día los escondites, los carritos de aguas y los meteoritos. Decide el anfitrión.

@export var escondites := 12 ## Los que hay en el mapa cada mañana
@export var escondites_por_companero := 3
@export var carritos := 3
@export var dias_meteorito := 3 ## Cae uno cada tantas noches (la primera vez, en la 2)
@export var precio_chatarra := 12
@export var precio_extra := 4 ## Por cada agua que ya traes
@export var precio_comida := 3
@export var maximo_aguas := 4
@export var paso_carrito := 20.0 ## Velocidad al empujar un carrito; a pie son 62
@export var radio_base := 170.0 ## Un carrito empujado hasta aquí de una fogata se queda
## Probabilidad de cada rareza (común, rara, mágica, espacial) según el peligro de la zona (0 a 4)
@export var rarezas: Array[PackedFloat32Array] = [
	PackedFloat32Array([90, 10, 0, 0]), PackedFloat32Array([70, 28, 2, 0]), PackedFloat32Array([45, 45, 10, 0]),
	PackedFloat32Array([15, 50, 32, 3]), PackedFloat32Array([5, 35, 50, 10]),
]

var mundo: Mundo
var lista := {} ## id → Hallazgo
var _siguiente := 1
var _meteoro_en := -1.0


func en(c: Vector2i) -> Hallazgo:
	for h: Hallazgo in lista.values():
		if h.celda == c:
			return h
	return null


func cercano(p: Vector2, dist: float) -> Hallazgo:
	var mejor: Hallazgo = null
	for h: Hallazgo in lista.values():
		if h.abierto and h.arma() == null and h.agua() == null:
			continue
		if h.position.distance_to(p) < dist:
			dist = h.position.distance_to(p)
			mejor = h
	return mejor


func precio(j: Jugador) -> Dictionary:
	return { "chatarra": precio_chatarra + precio_extra * j.aguas.size(), "comida": precio_comida }


# --- Reparto: solo el anfitrión -----------------------------------------------------

func amanecer(dia: int) -> void:
	for h: Hallazgo in lista.values():
		var vacio := h.abierto and h.arma() == null
		if h.tipo == "carrito" and _se_queda(h, dia):
			continue
		if h.tipo == "carrito" or vacio or dia - h.dia >= { "crater": 3, "mascota": 4 }.get(h.tipo, 2):
			quitar(h)
	if dia == 1:
		# El primero, cerca del inicio, para que se conozca el sistema.
		var c := _buscar_lugar(Rect2i(mundo.mapa.inicio - Vector2i(9, 6), Vector2i(19, 13)), 60.0)
		if c.x >= 0:
			poner("caja", c, _arma_al_azar(0), dia)
	var meta := roundi((escondites + escondites_por_companero * (mundo.jugadores.size() - 1)) * mundo.dificultad.escondites)
	var cerrados := lista.values().filter(func(h: Hallazgo) -> bool: return not h.abierto).size()
	var intentos := 80
	while cerrados < meta and intentos > 0:
		intentos -= 1
		var z := _zona_al_azar()
		var c := _buscar_lugar(z.rect, 90.0)
		if c.x < 0:
			continue
		poner(_tipo_para(c), c, _premio(z.peligro), dia)
		cerrados += 1
	_rumor(dia)
	_poner_carritos(dia)


func _premio(peligro: int) -> Dictionary:
	if randf() < 0.3:
		return { "c": "recurso", "id": ["madera", "chatarra", "comida"].pick_random(), "n": randi_range(5, 8) + peligro }
	return _arma_al_azar(peligro)


func _arma_al_azar(peligro: int) -> Dictionary:
	var tabla := rarezas[clampi(peligro + mundo.dificultad.suerte, 0, rarezas.size() - 1)]
	var r := randf() * 100.0
	var rareza := 0
	for i in tabla.size():
		r -= tabla[i]
		if r <= 0.0:
			rareza = i
			break
	return _arma_de(rareza)


func _arma_de(rareza: int) -> Dictionary:
	var posibles := mundo.armas.values().filter(func(a: DatosArma) -> bool: return a.rareza == rareza and a.usos > 0)
	var a: DatosArma = posibles.pick_random()
	# Vienen usadas: entre 70 % y 100 %.
	return { "c": "arma", "id": a.id, "usos": ceili(a.usos * randf_range(0.7, 1.0)) }


## Cada día, un arma mágica o espacial en una zona peligrosa, anunciada a todos.
func _rumor(dia: int) -> void:
	var zonas := mundo.mapa.zonas.filter(func(z: Dictionary) -> bool: return z.peligro >= 3)
	var z: Dictionary = zonas.pick_random()
	var c := _buscar_lugar(z.rect, 90.0)
	if c.x < 0:
		return
	poner("baul", c, _arma_de(3 if randf() < 0.25 else 2), dia, true)
	_anunciar("Algo valioso", "Dicen que está en: %s" % z.nombre)


func _poner_carritos(dia: int) -> void:
	var tipos := mundo.aguas.keys()
	for h: Hallazgo in lista.values():
		if h.tipo == "carrito":
			tipos.erase(h.contenido.id)
	tipos.shuffle()
	for id in tipos.slice(0, carritos):
		for i in 20:
			var c := _buscar_lugar(_zona_al_azar().rect, 60.0, true)
			if c.x >= 0:
				poner("carrito", c, { "c": "agua", "id": id }, dia)
				break


# --- Empujar carritos -----------------------------------------------------------------

## Los que llevaron a la base se quedan; los que dejaron a medio camino, un día más.
func _se_queda(h: Hallazgo, dia: int) -> bool:
	return h.movido and (mundo.fogata_cercana(h.position, radio_base) != null or dia - h.dia < 2)


## El carrito contra el que está caminando, o null.
func empujado(j: Jugador) -> Hallazgo:
	if j.vehiculo or j.muerto or j.empuja.length() < 0.3:
		return null
	for h: Hallazgo in lista.values():
		if h.tipo == "carrito":
			var hacia := h.position - j.position
			if hacia.length() < 15.0 and hacia.normalized().dot(j.empuja.normalized()) > 0.65:
				return h
	return null


func _pisable(x: float, y: float) -> bool:
	if not mundo.solido_en(x, y):
		return true
	var e := mundo.estructura_bloquea(Vector2i(int(x) >> 4, int(y) >> 4))
	return e != null and e.datos.es_puerta # Por la puerta sí pasa


## ¿Hay lugar para que avance hacia ese lado?
func cabe(h: Hallazgo, dir: Vector2) -> bool:
	return _avance(h, dir.normalized()) != Vector2.ZERO


func _avance(h: Hallazgo, paso: Vector2) -> Vector2:
	var p := h.position
	var r := 5.0
	if paso.x != 0.0:
		var x := p.x + paso.x + signf(paso.x) * r
		if not (_pisable(x, p.y - r) and _pisable(x, p.y + r)):
			paso.x = 0.0
	if paso.y != 0.0:
		var y := p.y + paso.y + signf(paso.y) * r
		if not (_pisable(p.x + paso.x - r, y) and _pisable(p.x + paso.x + r, y)):
			paso.y = 0.0
	return paso


var _pausa_carritos := 0.0
func _physics_process(delta: float) -> void:
	if mundo == null or not mundo.es_servidor:
		return
	_pausa_carritos -= delta
	var tocados := {}
	for j in mundo.activos():
		var h := empujado(j)
		if h == null:
			continue
		tocados[h] = true
		h.empujado += delta
		if h.empujado < 0.2:
			continue # Pegarle de paso no lo mueve
		var paso := _avance(h, j.empuja.normalized() * paso_carrito * delta)
		if paso != Vector2.ZERO:
			h.position += paso
			h.movido = true
			h.dia = mundo.ciclo.numero
			h.celda = Mundo.a_celda(h.position)
			if _pausa_carritos <= 0.0:
				_pausa_carritos = 0.08
				Canal.carrito(h.id, h.position)
				if int(h.position.x + h.position.y) % 6 == 0:
					Canal.efecto("paso", h.position)
	for h: Hallazgo in lista.values():
		if h.empujado > 0.0 and not tocados.has(h):
			h.empujado = 0.0
			if h.movido:
				avisar(h) # Posición final, sin falta


func anochecer(noche: int) -> void:
	_meteoro_en = randf_range(15.0, 50.0) if noche % dias_meteorito == 2 % dias_meteorito else -1.0


func _process(delta: float) -> void:
	if _meteoro_en > 0.0 and mundo.es_servidor and mundo.es_noche():
		_meteoro_en -= delta
		if _meteoro_en <= 0.0:
			caer_meteorito()


func caer_meteorito() -> void:
	for i in 30:
		var z := _zona_al_azar()
		var c := _buscar_lugar(z.rect, 170.0, true)
		if c.x < 0:
			continue
		poner("crater", c, _arma_de(3), mundo.ciclo.numero, true)
		Canal.meteorito(Mundo.centro(c))
		ver_meteorito(Mundo.centro(c))
		_anunciar("¡Cayó un meteorito!", "En: %s" % z.nombre)
		return


func ver_meteorito(pos: Vector2) -> void:
	Sonido.tocar("meteoro", 0.0)
	mundo.sacudir(7.0)
	var desde := pos + Vector2(140, -260)
	EfectoArma.crear(mundo.efectos, "orbe", PackedVector2Array([desde, pos]), Color("c48aff"), 0.6)
	await get_tree().create_timer(0.6, false).timeout
	if is_inside_tree():
		EfectoArma.crear(mundo.efectos, "explosion", PackedVector2Array([pos]), Color("c48aff"), 0.8, 60.0)


func _anunciar(titulo: String, detalle: String) -> void:
	mundo.anuncio(titulo, detalle)
	Canal.anuncio(titulo, detalle)


func _zona_al_azar() -> Dictionary:
	var total := 0
	for z in mundo.mapa.zonas:
		total += z.peligro + 1
	var r := randi() % total
	for z in mundo.mapa.zonas:
		r -= z.peligro + 1
		if r < 0:
			return z
	return mundo.mapa.zonas[0]


func _tipo_para(c: Vector2i) -> String:
	var l := mundo.mapa.letra(c)
	if l in ".,:=":
		return ["monticulo", "monticulo", "caja", "maleta"].pick_random()
	return ["caja", "maleta", "baul"].pick_random()


## Una casilla libre y alcanzable. De varias al azar, se queda con la más tapada por
## paredes, árboles o muebles. `abierta` busca lo contrario: calle o pasto despejado.
func _buscar_lugar(r: Rect2i, lejos: float, abierta := false) -> Vector2i:
	var mejor := Vector2i(-1, -1)
	var puntos := -1.0
	for i in 40:
		var c := r.position + Vector2i(randi() % r.size.x, randi() % r.size.y)
		if not _libre(c) or mundo._lejania(Mundo.centro(c)) < lejos:
			continue
		var tapado := 0.0
		for y in range(-1, 2):
			for x in range(-1, 2):
				if not _libre(c + Vector2i(x, y)):
					tapado += 1.0
		if abierta:
			tapado = 8.0 - tapado
			if mundo.mapa.letra(c) in "_k":
				continue # Los carritos y meteoritos van afuera
		elif mundo.mapa.letra(c) in "_kc":
			tapado += 1.5 # Dentro de los edificios se esconde mejor
		tapado += randf()
		if tapado > puntos and mundo.alcanzable(c):
			puntos = tapado
			mejor = c
	return mejor


func _libre(c: Vector2i) -> bool:
	return mundo.mapa.dentro(c) and not mundo._es_pared(c) and not mundo.recursos.has(c) and not mundo.estructuras.has(c) and en(c) == null and mundo.mapa.letra(c) != "H"


# --- Uso ---------------------------------------------------------------------------

## El anfitrión resuelve lo que pasa al interactuar.
func usar(j: Jugador, h: Hallazgo) -> void:
	if h.tipo == "carrito":
		_comprar(j, h)
		return
	if h.tipo == "mascota":
		if j.mascota.is_empty():
			j.adoptar(h.contenido.id)
			Canal.efecto(mundo.mascotas_datos[h.contenido.id].sonido, j.position)
			quitar(h)
		return
	if h.abierto:
		_tomar(j, h)
		return
	h.progreso += 1.0
	h.sacudir()
	Canal.efecto("madera", h.position)
	if h.progreso < h.toques() - 0.5:
		return
	h.abierto = true
	h.marca = false
	if h.contenido.c == "recurso":
		var n := mundo.recibir(h.contenido.id, int(h.contenido.n))
		Canal.efecto("recolectar", h.position, "+%d %s" % [n, h.contenido.id], Color.WHITE)
		h.contenido = {}
	else:
		Canal.efecto("hallazgo", h.position, h.arma().nombre, Hallazgo.COLORES[h.arma().rareza])
	avisar(h)


func _tomar(j: Jugador, h: Hallazgo) -> void:
	var nueva := h.contenido
	if not mundo.armas.has(nueva.get("id", "")):
		return
	var suelta := j.recibir_arma(nueva.id, int(nueva.usos), nueva.get("carga", 0))
	h.contenido = suelta # Si traía dos, deja la que tenía en la mano
	h.dia = mundo.ciclo.numero
	Canal.efecto("hallazgo", j.position)
	if suelta.is_empty():
		quitar(h)
	else:
		avisar(h)


func _comprar(j: Jugador, h: Hallazgo) -> void:
	var p := precio(j)
	if j.aguas.has(h.contenido.id) or j.aguas.size() >= maximo_aguas or not mundo.tiene(p):
		return
	mundo.pagar(p)
	j.beber(h.contenido.id)
	Canal.efecto("agua", j.position, h.agua().nombre, h.agua().color)


## Por qué no se puede comprar, o "".
func motivo_no_comprar(j: Jugador, h: Hallazgo) -> String:
	if j.aguas.has(h.contenido.id):
		return "Ya la tomaste"
	if j.aguas.size() >= maximo_aguas:
		return "No te cabe otra"
	if not mundo.tiene(precio(j)):
		return "Te faltan materiales"
	return ""


# --- Alta, baja y copia ---------------------------------------------------------------

func poner(tipo: String, c: Vector2i, contenido: Dictionary, dia: int, marca := false) -> Hallazgo:
	var f := { "id": _siguiente, "tipo": tipo, "x": c.x, "y": c.y, "abierto": false, "contenido": contenido, "marca": marca, "dia": dia }
	_siguiente += 1
	var h := imponer(f)
	avisar(h)
	return h


func avisar(h: Hallazgo) -> void:
	h.actualizar()
	Canal.hallazgo(h.ficha())


func quitar(h: Hallazgo) -> void:
	Canal.hallazgo_quitado(h.id)
	borrar(h.id)


func borrar(id: int) -> void:
	if lista.has(id):
		lista[id].queue_free()
		lista.erase(id)


## Crea o actualiza uno a partir de su ficha (clientes y partidas guardadas).
func imponer(f: Dictionary) -> Hallazgo:
	var id := int(f.id)
	_siguiente = maxi(_siguiente, id + 1)
	if lista.has(id):
		lista[id].leer(f)
		lista[id].actualizar()
		return lista[id]
	var h := Hallazgo.desde(mundo, f)
	lista[id] = h
	mundo.entidades.add_child(h)
	return h


func fichas() -> Array:
	return lista.values().map(func(h: Hallazgo) -> Dictionary: return h.ficha())


func restaurar(todas: Array) -> void:
	for id in lista.keys():
		borrar(id)
	for f in todas:
		if f.contenido.get("c") == "mascota" and not mundo.mascotas_datos.has(f.contenido.id):
			continue
		if f.contenido.get("c") == "arma" and not mundo.armas.has(f.contenido.id):
			continue
		imponer(f)
