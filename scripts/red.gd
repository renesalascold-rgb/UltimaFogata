extends Node
## Autoload: conexión en grupo, por Wi-Fi (LAN, con ENet) o por internet (con el relevo,
## ver par_relevo.gd y la carpeta servidor/). Crear o buscar salas, entrar, salir y lista de jugadores.
## En los dos casos el anfitrión es el servidor (id 1). Lo que pasa dentro de la partida va por canal.gd.
## En el navegador no hay LAN: solo internet.

signal jugadores_cambiaron
signal salas_cambiaron
signal conectado ## Este jugador ya está dentro de la sala
signal fallo(motivo: String) ## No se pudo entrar, o se cortó antes de empezar
signal conexion_perdida ## El anfitrión se fue a media partida

const VERSION := 7 ## Súbelo cuando cambie lo que se manda por la red
const JUEGO := "ultima-fogata"
const PUERTO := 47800
const PUERTO_BUSQUEDA := 47801
## Servidor intermediario para jugar por internet (ver servidor/LEEME.md).
## Para probar con uno propio: abrir el juego con `-- servidor=ws://127.0.0.1:8080`.
const SERVIDOR := "wss://ultimafogata-relevo.onrender.com"
const ESPERA_ONLINE := 60.0 ## El servidor gratis tarda en despertar si nadie lo usaba
const LARGO_CODIGO := 4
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
var online := false ## La sala actual es por internet
var codigo := "" ## Código de la sala por internet, para compartirlo
var preferir_online := false ## Última pestaña elegida en la pantalla de grupo
var salas_online := {} ## código → {"nombre", "jugadores", "dia", "version"}
var _vestibulo: WebSocketPeer ## Pregunta al relevo qué salas hay abiertas
var _buscando_online := false
var _pausa_vestibulo := 0.0
var _vestibulo_abierto := false
var _anuncio := 0.0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	multiplayer.connected_to_server.connect(_al_conectar)
	multiplayer.connection_failed.connect(_al_fallar_conexion)
	multiplayer.server_disconnected.connect(_al_perder_servidor)
	multiplayer.peer_disconnected.connect(_al_irse)


## En el navegador no se puede abrir ni buscar salas en el Wi-Fi.
func hay_lan() -> bool:
	return not OS.has_feature("web") and ClassDB.class_exists("ENetMultiplayerPeer")


func servidor() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("servidor="):
			return arg.trim_prefix("servidor=")
	return SERVIDOR


func soy_anfitrion() -> bool:
	return not activa or multiplayer.is_server()


func mi_id() -> int:
	return multiplayer.get_unique_id() if activa else 1


func nombre_de(id: int) -> String:
	return jugadores[id].nombre if jugadores.has(id) else "Jugador"


# --- Sala ---------------------------------------------------------------------

func crear_sala() -> String:
	salir()
	if not hay_lan():
		return "Aquí solo se puede jugar por internet"
	var par: MultiplayerPeer = ClassDB.instantiate("ENetMultiplayerPeer")
	# Caben más conexiones que jugadores para poder avisar "sala llena".
	if par.call("create_server", PUERTO, MAXIMO + 4) != OK:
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
	if not hay_lan():
		_fallar.call_deferred("Aquí solo se puede jugar por internet")
		return
	var par: MultiplayerPeer = ClassDB.instantiate("ENetMultiplayerPeer")
	if par.call("create_client", ip.strip_edges(), PUERTO) != OK:
		_fallar.call_deferred("No se pudo conectar")
		return
	multiplayer.multiplayer_peer = par
	activa = true
	_espera_conexion = 6.0


## Abre una sala en el relevo. El código llega después (señal jugadores_cambiaron).
func crear_sala_online() -> void:
	salir()
	var par := ParRelevo.new()
	var saludo := { "t": "crear", "juego": JUEGO, "version": VERSION, "nombre": Juego.nombre }
	if par.abrir(servidor(), true, saludo) != OK:
		_fallar.call_deferred("No se pudo conectar al servidor")
		return
	par.codigo_listo.connect(func(c: String) -> void:
		codigo = c
		_espera_conexion = 0.0
		_anuncio = 0.0
		jugadores_cambiaron.emit())
	multiplayer.multiplayer_peer = par
	activa = true
	online = true
	jugadores = { 1: { "nombre": Juego.nombre, "color": 0 } }
	_espera_conexion = ESPERA_ONLINE
	jugadores_cambiaron.emit()


func unirse_online(cual: String) -> void:
	salir()
	cual = cual.strip_edges().to_upper()
	if cual.length() != LARGO_CODIGO:
		_fallar.call_deferred("El código tiene %d letras" % LARGO_CODIGO)
		return
	var par := ParRelevo.new()
	if par.abrir(servidor(), false, { "t": "unirse", "juego": JUEGO, "codigo": cual }) != OK:
		_fallar.call_deferred("No se pudo conectar al servidor")
		return
	multiplayer.multiplayer_peer = par
	activa = true
	online = true
	codigo = cual
	_espera_conexion = ESPERA_ONLINE


## Por internet los invitados ven a los zombies con más retraso: se les perdona más la puntería.
func holgura() -> float:
	return 9.0 if online else 5.0


## La sala abierta todavía espera su código del relevo.
func abriendo() -> bool:
	return activa and online and codigo == ""


func salir() -> void:
	dejar_de_buscar()
	if _respondedor:
		_respondedor.close()
		_respondedor = null
	if activa and multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	activa = false
	online = false
	codigo = ""
	en_partida = false
	_espera_conexion = 0.0
	jugadores.clear()
	listos.clear()


func _fallar(motivo: String) -> void:
	salir()
	fallo.emit(motivo)


## Lo que dijo el relevo al cortar, si fue por internet.
func _motivo_relevo() -> String:
	var par := multiplayer.multiplayer_peer as ParRelevo
	return par.motivo if par else ""


func _al_fallar_conexion() -> void:
	var motivo := _motivo_relevo()
	if motivo == "":
		motivo = "No se pudo conectar al servidor" if online else "No se pudo conectar"
	_fallar(motivo)


## Con ENet, aguanta cortes cortos del Wi-Fi antes de dar por perdida la conexión.
func _aguantar_cortes(id: int) -> void:
	var par: Object = multiplayer.multiplayer_peer
	if par.is_class("ENetMultiplayerPeer"):
		var otro: Object = par.call("get_peer", id)
		if otro:
			otro.call("set_timeout", 64, 12000, 25000)


func _al_conectar() -> void:
	_aguantar_cortes(1)
	_registrar.rpc_id(1, VERSION, Juego.nombre)


func _al_perder_servidor() -> void:
	var jugando := en_partida
	var motivo := _motivo_relevo()
	salir()
	if jugando:
		conexion_perdida.emit()
	else:
		fallo.emit(motivo if motivo != "" else "Se cerró la sala")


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
	_aguantar_cortes(id)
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
	_buscando_online = false
	if _vestibulo:
		_vestibulo.close()
		_vestibulo = null
	_vestibulo_abierto = false
	salas_online.clear()


## Pide al relevo la lista de salas abiertas por internet, cada pocos segundos.
func buscar_online() -> void:
	if _buscando_online:
		return
	_buscando_online = true
	_pausa_vestibulo = 0.0


## Ya hay conexión con el relevo para ver las salas.
func vestibulo_listo() -> bool:
	return _vestibulo_abierto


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
			_fallar("El servidor no respondió. Intenta otra vez" if online else "No hubo respuesta. ¿Están en el mismo Wi-Fi?")
	if _respondedor:
		_contestar()
	if _buscador:
		_preguntar(delta)
	if _buscando_online:
		_preguntar_online(delta)
	if online and activa and multiplayer.is_server():
		_anuncio -= delta
		var par := multiplayer.multiplayer_peer as ParRelevo
		if _anuncio <= 0.0 and par:
			_anuncio = 4.0
			par.anunciar({
				"nombre": Juego.nombre, "jugadores": jugadores.size(), "version": VERSION,
				"dia": Canal.mundo.ciclo.numero if Canal.mundo else 0,
			})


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


# --- Salas por internet -------------------------------------------------------------

func _preguntar_online(delta: float) -> void:
	_pausa_vestibulo -= delta
	if not _vestibulo:
		if _pausa_vestibulo > 0.0:
			return
		_vestibulo = WebSocketPeer.new()
		if _vestibulo.connect_to_url(servidor()) != OK:
			_vestibulo = null
			_pausa_vestibulo = 5.0
			return
	_vestibulo.poll()
	var estado := _vestibulo.get_ready_state()
	if estado == WebSocketPeer.STATE_CLOSED:
		# Sin internet o el servidor sigue despertando: se reintenta.
		_vestibulo = null
		_pausa_vestibulo = 5.0
		if _vestibulo_abierto or not salas_online.is_empty():
			_vestibulo_abierto = false
			salas_online.clear()
			salas_cambiaron.emit()
		return
	if estado != WebSocketPeer.STATE_OPEN:
		return
	if not _vestibulo_abierto:
		_vestibulo_abierto = true
		_pausa_vestibulo = 0.0
		salas_cambiaron.emit()
	if _pausa_vestibulo <= 0.0:
		_pausa_vestibulo = 3.0
		_vestibulo.send_text(JSON.stringify({ "t": "listar", "juego": JUEGO }))
	while _vestibulo.get_available_packet_count() > 0:
		var datos: Variant = JSON.parse_string(_vestibulo.get_packet().get_string_from_utf8())
		if not (datos is Dictionary) or datos.get("t") != "salas" or not (datos.get("lista") is Array):
			continue
		salas_online.clear()
		for s: Variant in datos.lista:
			if not (s is Dictionary) or str(s.get("codigo", "")).length() != LARGO_CODIGO:
				continue
			salas_online[str(s.codigo)] = {
				"nombre": Juego.limpiar_nombre(str(s.get("nombre", ""))),
				"jugadores": int(s.get("jugadores", 1)),
				"dia": int(s.get("dia", 0)),
				"version": int(s.get("version", 0)),
			}
		salas_cambiaron.emit()
