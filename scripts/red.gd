extends Node
## Autoload: conexión en LAN o por internet (con el servidor intermediario de servidor/). Crear o buscar salas, entrar, salir y lista de jugadores.
## El anfitrión es el servidor (id 1). Lo que pasa dentro de la partida va por canal.gd.

signal jugadores_cambiaron
signal salas_cambiaron
signal conectado ## Este jugador ya está dentro de la sala
signal fallo(motivo: String) ## No se pudo entrar, o se cortó antes de empezar
signal internet_cambio ## Avanzó lo de abrir la sala por internet
signal conexion_perdida ## El anfitrión se fue a media partida

const VERSION := 6 ## Súbelo cuando cambie lo que se manda por la red
const JUEGO := "ultima-fogata"
const PUERTO := 47800
const PUERTO_BUSQUEDA := 47801
const MAXIMO := 4
## Dirección del servidor intermediario, por ejemplo "ultima-fogata.tucuenta.workers.dev".
## Si está vacía, el juego la pide la primera vez.
const SERVIDOR := ""
const LARGO_CODIGO := 5 ## Los códigos de siete letras son los de UPnP
## Para los códigos de sala: sin letras que se confundan (0/O, 1/I/L)
const LETRAS := "23456789ABCDEFGHJKMNPQRSTUVWXYZ*"
const COLORES: Array[Color] = [Color("6fa8d0"), Color("e08a6a"), Color("7fc078"), Color("c090e0")]

var activa := false ## Hay sala abierta o estamos en una
var jugadores := {} ## id → {"nombre": String, "color": int}
var salas := {} ## ip → {"nombre", "jugadores", "dia", "visto"}
var en_partida := false
var partida := 0 ## Número de partida, para ignorar paquetes de la anterior
var listos: Array[int] = [] ## Clientes que ya cargaron el mapa
var por_internet := false ## Conectados por el servidor intermediario
var _enlace: Enlace
var _despedida: Enlace ## El anterior, mientras termina de cerrarse
var codigo := "" ## Para entrar por internet; vacío si no está abierta
var aviso_internet := "" ## Por qué no se pudo, o qué está haciendo
var motivo_corte := "" ## Lo que dijo el servidor al cortarse
var _hilo: Thread
var _modem: UPNP ## El que abrió la puerta, para cerrarla al salir
var _respondedor: PacketPeerUDP
var _buscador: PacketPeerUDP
var _pausa_busqueda := 0.0
var _por_sondear: Array[String] = []
var _vueltas := 0
var _espera_conexion := 0.0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	multiplayer.connected_to_server.connect(_al_conectar)
	multiplayer.connection_failed.connect(func() -> void: _fallar(_enlace.motivo if _enlace and _enlace.motivo != "" else "No se pudo conectar"))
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


## Por internet, con código. Avisa con jugadores_cambiaron cuando la sala ya está abierta, o con fallo.
func crear_sala_internet() -> void:
	salir()
	_enlace = Enlace.crear(servidor())
	_espera_conexion = 12.0


## Lista para usarse, o "" si no hay.
func servidor() -> String:
	return normalizar_servidor(SERVIDOR if SERVIDOR != "" else Juego.servidor)


## Acepta la dirección como la da Cloudflare: con o sin https:// y con o sin diagonal al final.
func normalizar_servidor(d: String) -> String:
	d = d.strip_edges().trim_suffix("/")
	var seguro := not d.begins_with("http://") and not d.begins_with("ws://")
	for inicio in ["https://", "http://", "wss://", "ws://"]:
		d = d.trim_prefix(inicio)
	if d == "" or d.contains(" ") or d.contains("/") or not (d.contains(".") or d.begins_with("localhost")):
		return ""
	return ("wss://" if seguro else "ws://") + d


func es_codigo(texto: String) -> bool:
	var t := texto.strip_edges().to_upper()
	if t.length() != LARGO_CODIGO:
		return false
	for c in t:
		if not LETRAS.contains(c) or c == "*":
			return false
	return true


## El anfitrión ya tiene código: ahora sí hay sala.
func _abrir_con_enlace() -> void:
	_espera_conexion = 0.0
	multiplayer.multiplayer_peer = _enlace
	activa = true
	por_internet = true
	codigo = _enlace.codigo
	jugadores = { 1: { "nombre": Juego.nombre, "color": 0 } }
	jugadores_cambiaron.emit()


## Por internet los invitados ven a los zombies con más retraso: se les perdona más la puntería.
func holgura() -> float:
	return 9.0 if por_internet else 5.0


## `donde` es una IP o un código de sala.
func unirse(donde: String) -> void:
	salir()
	if es_codigo(donde):
		_enlace = Enlace.crear(servidor(), donde.strip_edges().to_upper())
		if _enlace.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
			_fallar.call_deferred(_enlace.motivo)
			return
		multiplayer.multiplayer_peer = _enlace
		activa = true
		por_internet = true
		_espera_conexion = 12.0
		return
	var ip := donde
	if not ip.contains("."):
		ip = ip_de(donde)
	if not ip.strip_edges().is_valid_ip_address():
		_fallar.call_deferred("Ese código o IP no es válido")
		return
	var par := ENetMultiplayerPeer.new()
	if par.create_client(ip.strip_edges(), PUERTO) != OK:
		_fallar.call_deferred("No se pudo conectar")
		return
	multiplayer.multiplayer_peer = par
	activa = true
	_espera_conexion = 6.0 if _es_local(ip) else 12.0


func salir() -> void:
	dejar_de_buscar()
	if _respondedor:
		_respondedor.close()
		_respondedor = null
	if activa and multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	elif _enlace:
		_enlace.close()
	_despedida = _enlace
	_enlace = null
	por_internet = false
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	activa = false
	en_partida = false
	_espera_conexion = 0.0
	jugadores.clear()
	listos.clear()
	_cerrar_internet()


func _fallar(motivo: String) -> void:
	salir()
	fallo.emit(motivo)


func _al_conectar() -> void:
	_aguantar(1)
	_registrar.rpc_id(1, VERSION, Juego.nombre)


## LAN: aguanta cortes cortos del Wi-Fi antes de dar por perdida la conexión.
func _aguantar(id: int) -> void:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var par: ENetPacketPeer = enet.get_peer(id) if enet else null
	if par:
		par.set_timeout(64, 12000, 25000)


func _al_perder_servidor() -> void:
	var jugando := en_partida
	motivo_corte = _enlace.motivo if _enlace else ""
	salir()
	if jugando:
		conexion_perdida.emit()
	else:
		fallo.emit(motivo_corte if motivo_corte != "" else "Se cerró la sala")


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
	_aguantar(id)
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


# --- Por internet -----------------------------------------------------------------
# El celular del anfitrión es el servidor. Para que le lleguen conexiones de fuera hay que
# pedirle al módem que abra el puerto (UPnP). Si el proveedor comparte una misma dirección entre
# muchos clientes (CGNAT, lo normal en datos móviles), no hay forma de recibirlas.

func abrir_internet() -> void:
	if not activa or not multiplayer.is_server() or codigo != "" or (_hilo and _hilo.is_alive()):
		return
	if _hilo:
		_hilo.wait_to_finish()
	aviso_internet = "Pidiéndole permiso al módem..."
	internet_cambio.emit()
	_hilo = Thread.new()
	_hilo.start(_pedir_puerto)


## Corre aparte: tarda varios segundos.
func _pedir_puerto() -> void:
	var u := UPNP.new()
	var ip := ""
	var motivo := ""
	if u.discover(2500, 2) != UPNP.UPNP_RESULT_SUCCESS or u.get_gateway() == null or not u.get_gateway().is_valid_gateway():
		motivo = "Tu módem no contestó. Necesitas Wi-Fi y que tenga UPnP activado"
	elif u.add_port_mapping(PUERTO, PUERTO, "Ultima Fogata", "UDP", 0) != UPNP.UPNP_RESULT_SUCCESS:
		motivo = "Tu módem no dejó abrir la sala"
	else:
		ip = u.query_external_address()
		if not ip.is_valid_ip_address() or ip.contains(":") or _es_local(ip):
			u.delete_port_mapping(PUERTO, "UDP")
			motivo = "Tu proveedor de internet no deja recibir conexiones"
			ip = ""
	_puerto_listo.call_deferred(u, ip, motivo)


func _puerto_listo(u: UPNP, ip: String, motivo: String) -> void:
	if _hilo:
		_hilo.wait_to_finish()
		_hilo = null
	if ip != "" and not (activa and multiplayer.is_server()):
		u.delete_port_mapping(PUERTO, "UDP") # Ya cerró la sala
		return
	aviso_internet = motivo
	if ip != "":
		_modem = u
		codigo = codigo_de(ip)
	internet_cambio.emit()


func _cerrar_internet() -> void:
	codigo = ""
	aviso_internet = ""
	if _modem:
		var u := _modem
		_modem = null
		WorkerThreadPool.add_task(func() -> void: u.delete_port_mapping(PUERTO, "UDP"))


## Direcciones que solo sirven dentro de una red (o que el proveedor comparte entre clientes).
func _es_local(d: String) -> bool:
	var p := d.split(".")
	return d.begins_with("192.168.") or d.begins_with("10.") or d.begins_with("127.") or _es_172_privada(d) or (p.size() == 4 and p[0] == "100" and int(p[1]) >= 64 and int(p[1]) <= 127)


## La IP como siete letras fáciles de dictar, con dígito de control.
func codigo_de(ip: String) -> String:
	var n := 0
	for parte in ip.split("."):
		n = n * 256 + int(parte)
	n = n * 8 + _control(n)
	var res := ""
	for i in 7:
		res = LETRAS[n % 32] + res
		n /= 32
	return res.left(3) + "-" + res.substr(3)


## Devuelve "" si el código no es válido.
func ip_de(texto: String) -> String:
	var limpio := texto.to_upper().replace("-", "").replace(" ", "")
	if limpio.length() != 7:
		return ""
	var n := 0
	for c in limpio:
		var v := LETRAS.find(c)
		if v < 0:
			return ""
		n = n * 32 + v
	var ip := n / 8
	if n % 8 != _control(ip):
		return ""
	return "%d.%d.%d.%d" % [ip >> 24 & 255, ip >> 16 & 255, ip >> 8 & 255, ip & 255]


func _control(n: int) -> int:
	return (n % 7 + n / 1000 % 7) % 8


## Dirección de una VPN como Tailscale o ZeroTier, si hay una: también sirve para jugar de lejos.
func ip_vpn() -> String:
	for tarjeta in IP.get_local_interfaces():
		var nombre_t := String(tarjeta.name).to_lower()
		if nombre_t.begins_with("tun") or nombre_t.begins_with("zt") or nombre_t.begins_with("tailscale"):
			for d: String in tarjeta.addresses:
				if d.is_valid_ip_address() and not d.contains(":"):
					return d
	return ""


func _exit_tree() -> void:
	if _hilo:
		_hilo.wait_to_finish()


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
			_fallar("El servidor no contestó. ¿Tienes internet?" if _enlace else "No hubo respuesta. Revisa el código o el Wi-Fi")
	if _enlace and not activa:
		# Todavía no es la conexión del juego, así que se atiende aquí.
		_enlace.poll()
		if _enlace.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			_abrir_con_enlace()
		elif _enlace.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
			_fallar(_enlace.motivo)
	if _despedida:
		_despedida._ws.poll()
		if _despedida._ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
			_despedida = null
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
