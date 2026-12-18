class_name ParRelevo
extends MultiplayerPeerExtension
## Conexión por internet a través del servidor intermediario (relevo, carpeta `servidor/`).
## El anfitrión sigue siendo el servidor (id 1) y decide todo: el relevo solo une a los
## jugadores por código de sala y pasa los paquetes. Usa WebSocket, así que funciona
## igual en el navegador, en Android y en PC.
##
## Paquete binario: [id: int32][canal: u8][modo: u8][datos]. Al mandar, id es el destino;
## al recibir, es quien lo mandó. Los avisos del relevo viajan como texto JSON.

signal codigo_listo(codigo: String) ## El relevo abrió la sala (solo anfitrión)

## La copia de la partida para quien llega tarde puede ser grande.
const TAM_BUFER := 1 << 22
## El servidor gratis tarda cerca de un minuto en despertar: mientras, se reintenta.
const REINTENTAR_MS := 60000

var codigo := "" ## Código de la sala que se comparte
var motivo := "" ## Por qué se cortó, si el relevo lo dijo
var _ws: WebSocketPeer
var _url := ""
var _limite := 0 ## Hasta cuándo se reintenta la primera conexión
var _reintento := 0 ## Cuándo volver a intentar
var _anfitrion := false
var _saludo := {}
var _saludado := false
var _id := 0
var _estado := MultiplayerPeer.CONNECTION_DISCONNECTED
var _clientes: Array[int] = []
var _entrada := [] ## Cada uno: [de, canal, modo, datos]
var _destino := 0
var _canal := 0
var _modo := MultiplayerPeer.TRANSFER_MODE_RELIABLE
var _negar := false


## saludo: {"t": "crear", ...} para el anfitrión o {"t": "unirse", "codigo": ...} para los demás.
func abrir(url: String, anfitrion: bool, saludo: Dictionary) -> Error:
	_anfitrion = anfitrion
	_id = 1 if anfitrion else 0
	_saludo = saludo
	_url = url
	_limite = Time.get_ticks_msec() + REINTENTAR_MS
	var error := _conectar()
	_estado = MultiplayerPeer.CONNECTION_CONNECTING if error == OK else MultiplayerPeer.CONNECTION_DISCONNECTED
	return error


func _conectar() -> Error:
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = TAM_BUFER
	_ws.outbound_buffer_size = TAM_BUFER
	_ws.max_queued_packets = 4096
	_saludado = false
	_reintento = 0
	return _ws.connect_to_url(_url)


## El anfitrión avisa al relevo cómo va su sala, para la lista de salas abiertas.
func anunciar(info: Dictionary) -> void:
	if _anfitrion and _estado == MultiplayerPeer.CONNECTION_CONNECTED:
		_mandar(info.merged({ "t": "info" }))


func _mandar(aviso: Dictionary) -> void:
	if _ws and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(aviso))


func _poll() -> void:
	if _estado == MultiplayerPeer.CONNECTION_DISCONNECTED:
		return
	if _reintento > 0:
		if Time.get_ticks_msec() >= _reintento and _conectar() != OK:
			_terminar()
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _saludado:
				_saludado = true
				_mandar(_saludo)
			while _ws.get_available_packet_count() > 0:
				var p := _ws.get_packet()
				if _ws.was_string_packet():
					_aviso(p.get_string_from_utf8())
					if _estado == MultiplayerPeer.CONNECTION_DISCONNECTED:
						return
				elif p.size() >= 6 and _estado == MultiplayerPeer.CONNECTION_CONNECTED:
					var de := p.decode_s32(0)
					# El cliente solo oye al anfitrión; el anfitrión, a los que ya entraron.
					if (_anfitrion and _clientes.has(de)) or (not _anfitrion and de == 1):
						_entrada.append([de, p[4], p[5], p.slice(6)])
		WebSocketPeer.STATE_CLOSED:
			if motivo == "" and _ws.get_close_reason() != "":
				motivo = _ws.get_close_reason()
			if _estado == MultiplayerPeer.CONNECTION_CONNECTING and motivo == "" and Time.get_ticks_msec() < _limite:
				_reintento = Time.get_ticks_msec() + 3000 # Aún despertando o sin señal
			else:
				_terminar()


func _aviso(texto: String) -> void:
	var a: Variant = JSON.parse_string(texto)
	if not (a is Dictionary):
		return
	var id := int(a.get("id", 0))
	match str(a.get("t", "")):
		"sala": # Anfitrión: el relevo ya abrió la sala
			if _anfitrion:
				codigo = str(a.get("codigo", ""))
				_estado = MultiplayerPeer.CONNECTION_CONNECTED
				codigo_listo.emit(codigo)
		"dentro": # Cliente: ya está en la sala
			if not _anfitrion and id > 1:
				_id = id
				_estado = MultiplayerPeer.CONNECTION_CONNECTED
				peer_connected.emit(1)
		"entra":
			if not _anfitrion or id < 2 or _clientes.has(id):
				return
			if _negar:
				_mandar({ "t": "echar", "id": id })
				return
			_clientes.append(id)
			peer_connected.emit(id)
		"sale":
			if _clientes.has(id):
				_clientes.erase(id)
				_entrada = _entrada.filter(func(q: Array) -> bool: return q[0] != id)
				peer_disconnected.emit(id)
		"error":
			motivo = str(a.get("motivo", ""))
			_terminar()


func _terminar() -> void:
	if _estado == MultiplayerPeer.CONNECTION_DISCONNECTED:
		return
	_estado = MultiplayerPeer.CONNECTION_DISCONNECTED
	_entrada.clear()
	_clientes.clear()
	if _ws and _ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		_ws.close()


# --- Lo que pide MultiplayerPeer --------------------------------------------------

func _close() -> void:
	_terminar()


func _disconnect_peer(id: int, force: bool) -> void:
	if not _anfitrion or not _clientes.has(id):
		return
	_mandar({ "t": "echar", "id": id })
	if force: # Sin aviso de salida, igual que ENet
		_clientes.erase(id)


func _get_available_packet_count() -> int:
	return _entrada.size()


func _get_max_packet_size() -> int:
	return TAM_BUFER - 6


func _get_packet_script() -> PackedByteArray:
	if _entrada.is_empty():
		return PackedByteArray()
	return _entrada.pop_front()[3]


func _get_packet_peer() -> int:
	return _entrada[0][0] if not _entrada.is_empty() else 0


func _get_packet_channel() -> int:
	return _entrada[0][1] if not _entrada.is_empty() else 0


func _get_packet_mode() -> MultiplayerPeer.TransferMode:
	return _entrada[0][2] if not _entrada.is_empty() else MultiplayerPeer.TRANSFER_MODE_RELIABLE


func _put_packet_script(datos: PackedByteArray) -> Error:
	if _estado != MultiplayerPeer.CONNECTION_CONNECTED:
		return ERR_UNCONFIGURED
	# WebSocket siempre llega completo y en orden, aunque el paquete se pida "unreliable".
	var cabeza := PackedByteArray([0, 0, 0, 0, _canal, _modo])
	cabeza.encode_s32(0, _destino if _anfitrion else 1)
	return _ws.put_packet(cabeza + datos)


func _set_target_peer(id: int) -> void:
	_destino = id


func _set_transfer_channel(canal: int) -> void:
	_canal = clampi(canal, 0, 255)


func _get_transfer_channel() -> int:
	return _canal


func _set_transfer_mode(modo: MultiplayerPeer.TransferMode) -> void:
	_modo = modo


func _get_transfer_mode() -> MultiplayerPeer.TransferMode:
	return _modo


func _get_unique_id() -> int:
	return _id


func _is_server() -> bool:
	return _anfitrion


func _is_server_relay_supported() -> bool:
	return true # Los clientes se hablan a través del anfitrión, como con ENet


func _set_refuse_new_connections(negar: bool) -> void:
	_negar = negar


func _is_refusing_new_connections() -> bool:
	return _negar


func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
	return _estado
