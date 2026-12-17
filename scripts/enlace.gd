class_name Enlace extends MultiplayerPeerExtension
## Conexión por internet a través del servidor intermediario (carpeta servidor/). Para el resto del
## juego es igual que la conexión LAN: el anfitrión sigue siendo el id 1 y el que decide todo.
## Los mensajes se juntan y salen 25 veces por segundo: gasta menos datos y menos cuota del servidor.

const ENTRE_ENVIOS := 40 ## Milisegundos
const LATIDO := 4000 ## Si no hay nada que mandar, avisa que sigue ahí
const ATORADO := 12000 ## Bytes sin salir a partir de los cuales se saltan las posiciones viejas
const MOTIVOS := {
	4001: "El anfitrión cerró la sala", 4002: "Te sacaron de la sala", 4003: "La sala está llena",
	4004: "No existe esa sala. Revisa el código", 4008: "El servidor cortó la conexión", 4009: "Se perdió la conexión",
}

static var retraso := 0 ## Solo para pruebas: milisegundos que tarda en llegar cada mensaje

var codigo := ""
var motivo := "" ## Por qué se cerró
var _ws := WebSocketPeer.new()
var _id := 1
var _estado := MultiplayerPeer.CONNECTION_CONNECTING
var _llegaron: Array = [] ## [de quién, datos, desde cuándo se puede leer]
var _salen: Array = [] ## [destinos, datos]
var _destino := 0
var _modo := MultiplayerPeer.TRANSFER_MODE_RELIABLE
var _canal := 0
var _otros := {} ## Anfitrión: ids conectados
var _no_mas := false
var _ultimo := 0
var _abierto := false


## `codigo_sala` vacío = abrir una sala nueva como anfitrión.
static func crear(servidor: String, codigo_sala := "") -> Enlace:
	var e := Enlace.new()
	e._id = 1 if codigo_sala == "" else 0
	e._ws.inbound_buffer_size = 1 << 20
	e._ws.outbound_buffer_size = 1 << 20
	e._ws.max_queued_packets = 4096
	e._ws.heartbeat_interval = 5.0
	if e._ws.connect_to_url(servidor + ("/crear" if codigo_sala == "" else "/sala/" + codigo_sala)) != OK:
		e._estado = MultiplayerPeer.CONNECTION_DISCONNECTED
		e.motivo = "La dirección del servidor no es válida"
	return e


func _poll() -> void:
	if _estado == MultiplayerPeer.CONNECTION_DISCONNECTED:
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _abierto:
				_abierto = true
				_ws.set_no_delay(true)
			_recibir()
			_mandar()
		WebSocketPeer.STATE_CLOSED:
			_recibir() # Lo último que alcanzó a llegar
			if motivo == "":
				motivo = MOTIVOS.get(_ws.get_close_code(), "Se perdió la conexión" if _abierto else "El servidor no contestó. ¿Tienes internet?")
			_estado = MultiplayerPeer.CONNECTION_DISCONNECTED


func _recibir() -> void:
	while _ws.get_available_packet_count() > 0:
		var b := _ws.get_packet()
		if _ws.was_string_packet():
			_aviso(JSON.parse_string(b.get_string_from_utf8()))
			continue
		var p := 0
		while p + 8 <= b.size():
			var largo := b.decode_u32(p + 4)
			if p + 8 + largo > b.size():
				break
			_llegaron.append([b.decode_s32(p), b.slice(p + 8, p + 8 + largo), Time.get_ticks_msec() + retraso])
			p += 8 + largo


func _aviso(d: Variant) -> void:
	if not (d is Dictionary):
		return
	var quien := int(d.get("id", 0))
	match d.get("t"):
		"dentro":
			_id = quien
			codigo = str(d.get("codigo", ""))
			_estado = MultiplayerPeer.CONNECTION_CONNECTED
			if _id != 1:
				peer_connected.emit(1)
		"entra":
			if _no_mas:
				_disconnect_peer(quien, true)
				return
			_otros[quien] = true
			peer_connected.emit(quien)
		"sale":
			_llegaron = _llegaron.filter(func(x: Array) -> bool: return x[0] != quien)
			if _otros.erase(quien):
				peer_disconnected.emit(quien)


func _mandar() -> void:
	var ahora := Time.get_ticks_msec()
	if ahora - _ultimo < (ENTRE_ENVIOS if not _salen.is_empty() else LATIDO):
		return
	_ultimo = ahora
	var b := StreamPeerBuffer.new()
	for s in _salen:
		b.put_u8(s[0].size())
		for id: int in s[0]:
			b.put_32(id)
		b.put_u32(s[1].size())
		b.put_data(s[1])
	_salen.clear()
	_ws.send(b.data_array)


func _put_packet_script(datos: PackedByteArray) -> Error:
	if _estado != MultiplayerPeer.CONNECTION_CONNECTED:
		return ERR_UNCONFIGURED
	# Con mala señal, más vale saltarse posiciones que mandarlas tarde.
	if _modo != MultiplayerPeer.TRANSFER_MODE_RELIABLE and _ws.get_current_outbound_buffered_amount() > ATORADO:
		return OK
	var a := PackedInt32Array()
	if _destino > 0:
		a.append(_destino)
	else:
		# 0 = todos; negativo = todos menos ese.
		for id: int in (_otros.keys() if _id == 1 else [1]):
			if id != -_destino:
				a.append(id)
	if a.is_empty():
		return OK
	# La misma copia para varios se manda una sola vez.
	if not _salen.is_empty() and _salen[-1][1] == datos and not _salen[-1][0].has(a[0]):
		_salen[-1][0].append_array(a)
	else:
		_salen.append([a, datos.duplicate()])
	return OK


func _get_available_packet_count() -> int:
	if retraso > 0:
		var ahora := Time.get_ticks_msec()
		var n := 0
		while n < _llegaron.size() and _llegaron[n][2] <= ahora:
			n += 1
		return n
	return _llegaron.size()


func _get_packet_script() -> PackedByteArray:
	return _llegaron.pop_front()[1] if not _llegaron.is_empty() else PackedByteArray()


func _get_packet_peer() -> int:
	return _llegaron[0][0] if not _llegaron.is_empty() else 0


func _disconnect_peer(id: int, _a_la_fuerza: bool) -> void:
	if _id == 1 and _abierto:
		_ws.send_text(JSON.stringify({ "t": "saca", "id": id }))
	elif id == 1:
		_close()


func _close() -> void:
	if _estado == MultiplayerPeer.CONNECTION_CONNECTED:
		_ultimo = 0
		_mandar()
	_ws.close()
	_ws.poll()
	_estado = MultiplayerPeer.CONNECTION_DISCONNECTED


func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
	return _estado


func _get_unique_id() -> int:
	return _id


func _is_server() -> bool:
	return _id == 1


func _is_server_relay_supported() -> bool:
	return false # Los invitados nunca se hablan entre sí


func _get_max_packet_size() -> int:
	return 1 << 19


func _get_packet_channel() -> int:
	return 0


func _get_packet_mode() -> MultiplayerPeer.TransferMode:
	return MultiplayerPeer.TRANSFER_MODE_RELIABLE


func _set_target_peer(id: int) -> void:
	_destino = id


func _set_transfer_mode(modo: MultiplayerPeer.TransferMode) -> void:
	_modo = modo


func _get_transfer_mode() -> MultiplayerPeer.TransferMode:
	return _modo


func _set_transfer_channel(canal: int) -> void:
	_canal = canal


func _get_transfer_channel() -> int:
	return _canal


func _set_refuse_new_connections(si: bool) -> void:
	_no_mas = si


func _is_refusing_new_connections() -> bool:
	return _no_mas
