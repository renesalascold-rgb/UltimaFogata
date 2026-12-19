extends Node
## Autoload: mensajes dentro de la partida. El anfitrión decide todo y avisa a los demás;
## los clientes solo mandan dónde están y qué quieren hacer.
## Jugando solo, pedir() llega directo al mundo y los avisos no salen a ningún lado.

const PAUSA_POSICION := 0.05

var mundo: Mundo ## La partida abierta, o null
var ultimo_paquete := 0 ## Para avisar si el anfitrión deja de responder


func _remotos() -> Array[int]:
	return Red.listos if Red.activa and multiplayer.is_server() else ([] as Array[int])


func _a_todos(metodo: StringName, args: Array) -> void:
	for id in _remotos():
		callv("rpc_id", [id, metodo] + args)


# --- Cliente → anfitrión ----------------------------------------------------------

## Una acción del jugador local: golpe, arma, interactuar, comer, construir, demoler, fabricar, listo.
func pedir(accion: String, datos := []) -> void:
	if mundo.es_servidor:
		mundo.ejecutar(mundo.jugador.id, accion, datos, mundo.jugador.position)
	else:
		_pedir.rpc_id(1, accion, datos, mundo.jugador.position)


@rpc("any_peer", "reliable")
func _pedir(accion: String, datos: Array, pos: Vector2) -> void:
	if mundo and multiplayer.is_server():
		mundo.ejecutar(multiplayer.get_remote_sender_id(), accion, datos, pos)


func mandar_posicion(pos: Vector2, dir: Vector2, mueve: bool) -> void:
	_posicion.rpc_id(1, pos, dir, mueve)


@rpc("any_peer", "unreliable_ordered")
func _posicion(pos: Vector2, dir: Vector2, mueve: bool) -> void:
	if mundo and multiplayer.is_server() and pos.is_finite() and dir.is_finite():
		var j: Jugador = mundo.jugadores.get(multiplayer.get_remote_sender_id())
		if j:
			j.recibir_posicion(pos, dir, mueve)


# --- Anfitrión → clientes: cosas que siempre deben llegar ----------------------------

func mandar_estado(id: int, estado: Dictionary) -> void:
	_estado.rpc_id(id, Red.partida, estado)


@rpc("authority", "reliable")
func _estado(partida: int, estado: Dictionary) -> void:
	if mundo and partida == Red.partida:
		mundo.recibir_estado(estado)


func entra(id: int, ficha: Dictionary) -> void:
	for otro in _remotos():
		if otro != id:
			_entra.rpc_id(otro, id, ficha)


@rpc("authority", "reliable")
func _entra(id: int, ficha: Dictionary) -> void:
	if mundo and mundo.sincronizado:
		mundo.crear_jugador(id, ficha).imponer_equipo(ficha.get("equipo", {}))
		mundo.hud.aviso("Llegó %s" % ficha.nombre)


func sale(id: int) -> void:
	_a_todos(&"_sale", [id])


@rpc("authority", "reliable")
func _sale(id: int) -> void:
	if mundo:
		mundo.quitar_jugador(id)


func fase(numero: int, nueva: int, muertos: int, perdidas: int) -> void:
	_a_todos(&"_fase", [numero, nueva, muertos, perdidas])


@rpc("authority", "reliable")
func _fase(numero: int, nueva: int, muertos: int, perdidas: int) -> void:
	if mundo and mundo.sincronizado:
		mundo.muertos_noche = muertos
		mundo.piezas_perdidas = perdidas
		mundo.ciclo.imponer(numero, nueva, 0.0, true)


func pieza_puesta(id: String, c: Vector2i, vida: int) -> void:
	_a_todos(&"_pieza_puesta", [id, c, vida])


@rpc("authority", "reliable")
func _pieza_puesta(id: String, c: Vector2i, vida: int) -> void:
	if mundo and mundo.sincronizado and mundo.piezas.has(id):
		mundo.poner_estructura(mundo.piezas[id], c, vida)


func pieza_quitada(c: Vector2i, rota: bool) -> void:
	_a_todos(&"_pieza_quitada", [c, rota])


@rpc("authority", "reliable")
func _pieza_quitada(c: Vector2i, rota: bool) -> void:
	if mundo and mundo.estructuras.has(c):
		if rota:
			Sonido.tocar("romper")
			mundo.sacudir(2.0)
		mundo.quitar_estructura(mundo.estructuras[c])


## Vidas de piezas que cambiaron, juntas: [x, y, vida, x, y, vida...]
func vidas(lista: PackedInt32Array) -> void:
	_a_todos(&"_vidas", [lista])


@rpc("authority", "reliable")
func _vidas(lista: PackedInt32Array) -> void:
	if mundo == null:
		return
	for i in range(0, lista.size() - 2, 3):
		var e: Estructura = mundo.estructuras.get(Vector2i(lista[i], lista[i + 1]))
		if e:
			e.imponer_vida(lista[i + 2])


func accesos(lista: Array[int]) -> void:
	_a_todos(&"_accesos", [PackedInt32Array(lista)])


@rpc("authority", "reliable")
func _accesos(lista: PackedInt32Array) -> void:
	if mundo:
		mundo.accesos.assign(lista)


func zona(i: int) -> void:
	_a_todos(&"_zona", [i])


@rpc("authority", "reliable")
func _zona(i: int) -> void:
	if mundo:
		mundo.zonas_vistas[i] = true


func equipo(id: int, e: Dictionary) -> void:
	_a_todos(&"_equipo", [id, e])


@rpc("authority", "reliable")
func _equipo(id: int, e: Dictionary) -> void:
	if mundo and mundo.jugadores.has(id):
		mundo.jugadores[id].imponer_equipo(e)


func mascota_poder(id: int, cual: String, pts: PackedVector2Array, ang: float) -> void:
	_a_todos(&"_mascota_poder", [id, cual, pts, ang])


@rpc("authority", "reliable")
func _mascota_poder(id: int, cual: String, pts: PackedVector2Array, ang: float) -> void:
	if mundo and mundo.jugadores.has(id):
		mundo.mascotas.ver_poder(mundo.jugadores[id], cual, pts, ang)


func mascota_adios(cual: String, pos: Vector2) -> void:
	_a_todos(&"_mascota_adios", [cual, pos])


@rpc("authority", "reliable")
func _mascota_adios(cual: String, pos: Vector2) -> void:
	if mundo:
		mundo.mascotas.ver_adios(cual, pos)


func vehiculo(ficha: Dictionary) -> void:
	_a_todos(&"_vehiculo", [ficha])


@rpc("authority", "reliable")
func _vehiculo(ficha: Dictionary) -> void:
	if mundo and mundo.sincronizado and mundo.vehiculos_datos.has(ficha.tipo):
		mundo.vehiculos.imponer(ficha)


func vehiculo_quitado(id: int, roto: bool) -> void:
	_a_todos(&"_vehiculo_quitado", [id, roto])


@rpc("authority", "reliable")
func _vehiculo_quitado(id: int, roto: bool) -> void:
	if mundo:
		mundo.vehiculos.borrar(id, roto)


func caza(pts: PackedVector2Array, quien: String) -> void:
	_a_todos(&"_caza", [pts, quien])


@rpc("authority", "reliable")
func _caza(pts: PackedVector2Array, quien: String) -> void:
	if mundo and pts.size() == Caza.PASADAS * Caza.PUNTOS:
		mundo.caza.ver(pts, quien)


func caida(id: int) -> void:
	_a_todos(&"_caida", [id])


@rpc("authority", "reliable")
func _caida(id: int) -> void:
	if mundo and mundo.jugadores.has(id):
		mundo.jugadores[id].ver_caida()


func carrito(id: int, pos: Vector2) -> void:
	_a_todos(&"_carrito", [id, pos])


@rpc("authority", "unreliable")
func _carrito(id: int, pos: Vector2) -> void:
	if mundo and mundo.hallazgos.lista.has(id):
		mundo.hallazgos.lista[id].ir_a(pos)


func hallazgo(ficha: Dictionary) -> void:
	_a_todos(&"_hallazgo", [ficha])


@rpc("authority", "reliable")
func _hallazgo(ficha: Dictionary) -> void:
	if mundo and mundo.sincronizado:
		mundo.hallazgos.imponer(ficha)


func hallazgo_quitado(id: int) -> void:
	_a_todos(&"_hallazgo_quitado", [id])


@rpc("authority", "reliable")
func _hallazgo_quitado(id: int) -> void:
	if mundo:
		mundo.hallazgos.borrar(id)


func meteorito(pos: Vector2) -> void:
	_a_todos(&"_meteorito", [pos])


@rpc("authority", "reliable")
func _meteorito(pos: Vector2) -> void:
	if mundo:
		mundo.hallazgos.ver_meteorito(pos)


func anuncio(titulo: String, detalle: String) -> void:
	_a_todos(&"_anuncio", [titulo, detalle])


@rpc("authority", "reliable")
func _anuncio(titulo: String, detalle: String) -> void:
	if mundo:
		mundo.anuncio(titulo, detalle)


func recurso(c: Vector2i, queda: int) -> void:
	_a_todos(&"_recurso", [c, queda])


@rpc("authority", "reliable")
func _recurso(c: Vector2i, queda: int) -> void:
	if mundo and mundo.recursos.has(c):
		mundo.recursos[c].imponer(queda)


func almacen(inventario: Dictionary, mejoras: Array) -> void:
	_a_todos(&"_almacen", [inventario, mejoras])


@rpc("authority", "reliable")
func _almacen(inventario: Dictionary, mejoras: Array) -> void:
	if mundo:
		mundo.imponer_almacen(inventario, mejoras)


func herida(id: int, dir: Vector2) -> void:
	_a_todos(&"_herida", [id, dir])


@rpc("authority", "reliable")
func _herida(id: int, dir: Vector2) -> void:
	if mundo and mundo.jugadores.has(id):
		mundo.jugadores[id].ver_herida(dir)


func fin(noches: int, muertos: int) -> void:
	_a_todos(&"_fin", [noches, muertos])


@rpc("authority", "reliable")
func _fin(noches: int, muertos: int) -> void:
	if mundo:
		mundo.muertos_total = muertos
		mundo.ver_final(noches)


# --- Anfitrión → clientes: efectos y posiciones (si se pierde uno no importa) -----------

## Sonido y texto que ven todos, también el anfitrión.
func efecto(sonido: String, pos: Vector2, texto := "", color := Color.WHITE) -> void:
	mundo.ver_efecto(sonido, pos, texto, color)
	_a_todos(&"_efecto", [sonido, pos, texto, color])


@rpc("authority", "unreliable")
func _efecto(sonido: String, pos: Vector2, texto: String, color: Color) -> void:
	if mundo:
		mundo.ver_efecto(sonido, pos, texto, color)


func disparo(clase: String, pts: PackedVector2Array, color: Color, tiempo: float, radio: float, sonido: String) -> void:
	_a_todos(&"_disparo", [clase, pts, color, tiempo, radio, sonido])


@rpc("authority", "unreliable")
func _disparo(clase: String, pts: PackedVector2Array, color: Color, tiempo: float, radio: float, sonido: String) -> void:
	if mundo:
		mundo.combate.ver(clase, pts, color, tiempo, radio, sonido)


func sangre(pos: Vector2) -> void:
	mundo.sangre(pos)
	_a_todos(&"_sangre", [pos])


@rpc("authority", "unreliable")
func _sangre(pos: Vector2) -> void:
	if mundo:
		mundo.sangre(pos)


func golpe(id: int, dir: Vector2, acerto: bool) -> void:
	_a_todos(&"_golpe", [id, dir, acerto])


@rpc("authority", "unreliable")
func _golpe(id: int, dir: Vector2, acerto: bool) -> void:
	if mundo and mundo.jugadores.has(id):
		mundo.ver_golpe(mundo.jugadores[id], dir, acerto)


func foto(bytes: PackedByteArray) -> void:
	_a_todos(&"_foto", [Red.partida, bytes])


@rpc("authority", "unreliable_ordered")
func _foto(partida: int, bytes: PackedByteArray) -> void:
	ultimo_paquete = Time.get_ticks_msec()
	if mundo and mundo.sincronizado and partida == Red.partida:
		mundo.leer_foto(bytes)
