extends Node
## Autoload: conexión LAN. Crear o buscar salas, entrar, salir y lista de jugadores.
## El anfitrión es el servidor (id 1). Lo que pasa dentro de la partida va por canal.gd.

signal jugadores_cambiaron
signal salas_cambiaron
signal conectado ## Este jugador ya está dentro de la sala
signal fallo(motivo: String) ## No se pudo entrar, o se cortó antes de empezar
signal conexion_perdida ## El anfitrión se fue a media partida

const VERSION := 5 ## Súbelo cuando cambie lo que se manda por la red
const JUEGO := "ultima-fogata"
const PUERTO := 47800
const PUERTO_BUSQUEDA := 47801
const MAXIMO := 4
const COLORES: Array[Color] = [Color("6fa8d0"), Color("e08a6a"), Color("7fc078"), Color("c090e0")]

var activa := false ## Hay sala abierta o estamos en una
var jugadores := {} ## id → {"nombre": String, "color": int}
var salas := {} ## ip → {"nombre", "jugadores", "dia", "visto"}
var en_partida := false
var partida := 0 ## Número de partida, para ignorar paquetes de la anterior
var listos: Array[int] = [] ## Clientes que ya cargaron el mapa
var _respondedor: PacketPeerUDP
var _buscador: PacketPeerUDP
var _pausa_busqueda := 0.0
var _por_sondear: Array[String] = []
var _vueltas := 0
var _espera_conexion := 0.0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	multiplayer.connected_to_server.connect(_al_conectar)
	multiplayer.connection_failed.connect(_fallar.bind("No se pudo conectar"))
	multiplayer.server_disconnected.connect(_al_perder_servidor)
	multiplayer.peer_disconnected.connect(_al_irse)


func soy_anfitrion() -> bool:
	return not activa or multiplayer.is_server()


func mi_id() -> int:
	return multiplayer.get_unique_id() if activa else 1


func nombre_de(id: int) -> String:
	return jugadores[id].nombre if jugadores.has(id) else "Jugador"


# --- Sala ---------------------------------------------------------------------

func crear_sala() -> String:
	salir()
	var par := ENetMultiplayerPeer.new()
	# Caben más conexiones que jugadores para poder avisar "sala llena".
	if par.create_server(PUERTO, MAXIMO + 4) != OK:
		return "No se pudo abrir la sala (¿ya hay otra en este aparato?)"
	multiplayer.multiplayer_peer = par
	activa = true
	jugadores = { 1: { "nombre": Juego.nombre, "color": 0 } }
	_respondedor = PacketPeerUDP.new()
	if _respondedor.bind(PUERTO_BUSQUEDA, "0.0.0.0") == OK:
		# En Android esto también pide el permiso para oír mensajes de difusión.
		_respondedor.set_broadcast_enabled(true)
	else:
		_respondedor = null # Aún se puede entrar escribiendo la IP
	jugadores_cambiaron.emit()
	return ""


func unirse(ip: String) -> void:
	salir()
	if not ip.strip_edges().is_valid_ip_address():
		_fallar.call_deferred("Esa IP no es válida")
		return
	var par := ENetMultiplayerPeer.new()
	if par.create_client(ip.strip_edges(), PUERTO) != OK:
		_fallar.call_deferred("No se pudo conectar")
		return
	multiplayer.multiplayer_peer = par
	activa = true
	_espera_conexion = 6.0


func salir() -> void:
	dejar_de_buscar()
	if _respondedor:
		_respondedor.close()
		_respondedor = null
	if activa and multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	activa = false
	en_partida = false
	_espera_conexion = 0.0
	jugadores.clear()
	listos.clear()


func _fallar(motivo: String) -> void:
	salir()
	fallo.emit(motivo)


func _al_conectar() -> void:
	# Aguanta cortes cortos del Wi-Fi antes de dar por perdida la conexión.
	var servidor: ENetPacketPeer = (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(1)
	if servidor:
		servidor.set_timeout(64, 12000, 25000)
	_registrar.rpc_id(1, VERSION, Juego.nombre)


func _al_perder_servidor() -> void:
	var jugando := en_partida
	salir()
	if jugando:
		conexion_perdida.emit()
	else:
		fallo.emit("Se cerró la sala")


func _al_irse(id: int) -> void:
	if not activa or not multiplayer.is_server():
		return
	listos.erase(id)
	if jugadores.erase(id):
		if Canal.mundo:
			Canal.mundo.sale(id)
		_difundir_lista()


@rpc("any_peer", "reliable")
func _registrar(version: int, nombre: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if jugadores.has(id):
		return
	if version != VERSION:
		_rechazar(id, "Versión distinta: actualicen el juego")
		return
	if jugadores.size() >= MAXIMO:
		_rechazar(id, "La sala está llena")
		return
	var usados := jugadores.values().map(func(j: Dictionary) -> int: return j.color)
	var color := 0
	while usados.has(color):
		color += 1
	jugadores[id] = { "nombre": Juego.limpiar_nombre(nombre), "color": color }
	var par: ENetPacketPeer = (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(id)
	if par:
		par.set_timeout(64, 12000, 25000)
	_difundir_lista()
	if en_partida:
		_iniciar.rpc_id(id, partida, Juego.dificultad)


func _rechazar(id: int, motivo: String) -> void:
	_rechazado.rpc_id(id, motivo)
	# Se le da tiempo de recibir el motivo antes de cortar.
	await get_tree().create_timer(1.0, true).timeout
	if activa and multiplayer.is_server() and multiplayer.get_peers().has(id):
		multiplayer.multiplayer_peer.disconnect_peer(id)


@rpc("authority", "reliable")
func _rechazado(motivo: String) -> void:
	_fallar.call_deferred(motivo)


func _difundir_lista() -> void:
	for id in jugadores:
		if id != 1:
			_lista.rpc_id(id, jugadores)
	jugadores_cambiaron.emit()


@rpc("authority", "reliable")
func _lista(nueva: Dictionary) -> void:
	var primera := jugadores.is_empty()
	jugadores = nueva
	_espera_conexion = 0.0
	if primera:
		conectado.emit()
	jugadores_cambiaron.emit()


# --- Empezar la partida ---------------------------------------------------------

## Solo el anfitrión. Sirve también para "Otra partida".
func empezar(continuar: bool) -> void:
	if continuar:
		Juego.elegir_dificultad(Juego.dificultad_guardada())
	partida += 1
	en_partida = true
	listos.clear()
	for id in jugadores:
		if id != 1:
			_iniciar.rpc_id(id, partida, Juego.dificultad)
	Juego.abrir_mundo(continuar)


@rpc("authority", "reliable")
func _iniciar(numero: int, dificultad: String) -> void:
	Juego.elegir_dificultad(dificultad)
	partida = numero
	en_partida = true
	Juego.abrir_mundo(false)


## El cliente avisa que ya cargó el mapa y puede recibir la partida.
func avisar_listo() -> void:
	_listo.rpc_id(1, partida)


@rpc("any_peer", "reliable")
func _listo(numero: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or numero != partida or not jugadores.has(id) or listos.has(id):
		return
	listos.append(id)
	if Canal.mundo:
		Canal.mundo.entra(id)


# --- Búsqueda de salas ------------------------------------------------------------
# El que busca pregunta y el anfitrión contesta. Pregunta por difusión y además
# a cada dirección de su red, porque muchos routers y celulares bloquean la difusión.

func buscar() -> void:
	dejar_de_buscar()
	_buscador = PacketPeerUDP.new()
	if _buscador.bind(0, "0.0.0.0") != OK:
		_buscador = null
		return
	_buscador.set_broadcast_enabled(true)
	_pausa_busqueda = 0.0
	_vueltas = 0


func dejar_de_buscar() -> void:
	if _buscador:
		_buscador.close()
		_buscador = null
	_por_sondear.clear()
	salas.clear()


## Direcciones de este aparato en la red local (sin datos móviles ni VPN).
func mis_ips() -> Array[String]:
	var res: Array[String] = []
	for tarjeta in IP.get_local_interfaces():
		var nombre := String(tarjeta.name).to_lower()
		var ajena := false
		for t in ["rmnet", "ccmni", "tun", "ppp", "docker", "veth", "dummy", "pdp", "lo", "virbr"]:
			ajena = ajena or nombre.begins_with(t)
		if ajena or nombre.contains("rmnet"):
			continue
		for d: String in tarjeta.addresses:
			if d.begins_with("192.168.") or d.begins_with("10.") or _es_172_privada(d):
				res.append(d)
	return res


func _es_172_privada(d: String) -> bool:
	var p := d.split(".")
	return p.size() == 4 and p[0] == "172" and int(p[1]) >= 16 and int(p[1]) <= 31


func _process(delta: float) -> void:
	if _espera_conexion > 0.0:
		_espera_conexion -= delta
		if _espera_conexion <= 0.0:
			_fallar("No hubo respuesta. ¿Están en el mismo Wi-Fi?")
	if _respondedor:
		_contestar()
	if _buscador:
		_preguntar(delta)


func _contestar() -> void:
	for i in mini(_respondedor.get_available_packet_count(), 20):
		var texto := _respondedor.get_packet().get_string_from_utf8()
		if texto != JUEGO + "?":
			continue
		_respondedor.set_dest_address(_respondedor.get_packet_ip(), _respondedor.get_packet_port())
		_respondedor.put_packet(JSON.stringify({
			"juego": JUEGO, "version": VERSION, "nombre": Juego.nombre, "jugadores": jugadores.size(),
			"dia": Canal.mundo.ciclo.numero if Canal.mundo else 0,
			"dificultad": Juego.dificultad if Canal.mundo else "",
		}).to_utf8_buffer())


func _preguntar(delta: float) -> void:
	var pregunta := (JUEGO + "?").to_utf8_buffer()
	_pausa_busqueda -= delta
	if _pausa_busqueda <= 0.0:
		_pausa_busqueda = 1.2
		_buscador.set_dest_address("255.255.255.255", PUERTO_BUSQUEDA)
		_buscador.put_packet(pregunta)
		for ip in mis_ips():
			var raiz := ip.substr(0, ip.rfind(".") + 1)
			_buscador.set_dest_address(raiz + "255", PUERTO_BUSQUEDA)
			_buscador.put_packet(pregunta)
			if _vueltas % 4 == 0:
				for n in range(1, 255):
					_por_sondear.append(raiz + str(n))
		_vueltas += 1
		for ip in salas.keys():
			if Time.get_ticks_msec() - int(salas[ip].visto) > 6500:
				salas.erase(ip)
				salas_cambiaron.emit()
	for i in mini(16, _por_sondear.size()):
		_buscador.set_dest_address(_por_sondear.pop_front(), PUERTO_BUSQUEDA)
		_buscador.put_packet(pregunta)
	while _buscador and _buscador.get_available_packet_count() > 0:
		var datos: Variant = JSON.parse_string(_buscador.get_packet().get_string_from_utf8())
		if not (datos is Dictionary) or datos.get("juego") != JUEGO:
			continue
		salas[_buscador.get_packet_ip()] = {
			"nombre": Juego.limpiar_nombre(str(datos.get("nombre", ""))),
			"jugadores": int(datos.get("jugadores", 1)),
			"dia": int(datos.get("dia", 0)),
			"dificultad": str(datos.get("dificultad", "")),
			"version": int(datos.get("version", 0)),
			"visto": Time.get_ticks_msec(),
		}
		salas_cambiaron.emit()
