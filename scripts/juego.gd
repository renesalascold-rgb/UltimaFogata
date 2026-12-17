extends Node
## Autoload: récord, ajustes, partida guardada y cambio de escenas.

const RUTA_PARTIDA := "user://partida.json"
const RUTA_PARTIDA_LAN := "user://partida_lan.json" ## La guarda solo el anfitrión
const RUTA_AJUSTES := "user://ajustes.cfg"
const VERSION_PARTIDA := 3

var record := 0 ## Más noches sobrevividas en una partida
var record_lan := 0 ## Lo mismo, jugando en grupo
var nombre := "Jugador"
var sonido_activo := true
var cargar_partida := false ## El menú lo activa al tocar "Continuar"


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(RUTA_AJUSTES) == OK:
		record = cfg.get_value("juego", "record", 0)
		record_lan = cfg.get_value("juego", "record_lan", 0)
		nombre = limpiar_nombre(cfg.get_value("juego", "nombre", nombre))
		sonido_activo = cfg.get_value("juego", "sonido", true)


func guardar_ajustes() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("juego", "record", record)
	cfg.set_value("juego", "record_lan", record_lan)
	cfg.set_value("juego", "nombre", nombre)
	cfg.set_value("juego", "sonido", sonido_activo)
	cfg.save(RUTA_AJUSTES)


## Devuelve true si las noches sobrevividas superan el récord.
func registrar_noches(noches: int) -> bool:
	if noches <= record_actual():
		return false
	if Red.activa:
		record_lan = noches
	else:
		record = noches
	guardar_ajustes()
	return true


func record_actual() -> int:
	return record_lan if Red.activa else record


func limpiar_nombre(texto: String) -> String:
	var limpio := ""
	for c in texto.strip_edges():
		if c.unicode_at(0) >= 32:
			limpio += c
	return limpio.left(12) if limpio != "" else "Jugador"


func _ruta() -> String:
	return RUTA_PARTIDA_LAN if Red.activa else RUTA_PARTIDA


func hay_partida() -> bool:
	return not leer_partida().is_empty()


func leer_partida() -> Dictionary:
	if not FileAccess.file_exists(_ruta()):
		return {}
	var datos: Variant = JSON.parse_string(FileAccess.get_file_as_string(_ruta()))
	if datos is Dictionary and int(datos.get("version", 0)) == VERSION_PARTIDA:
		return datos
	return {}


func escribir_partida(datos: Dictionary) -> void:
	datos["version"] = VERSION_PARTIDA
	# Se escribe aparte y luego se renombra: si el celular se apaga, no se daña la anterior.
	var f := FileAccess.open(_ruta() + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("No se pudo guardar la partida")
		return
	f.store_string(JSON.stringify(datos))
	f.close()
	DirAccess.rename_absolute(_ruta() + ".tmp", _ruta())


func borrar_partida() -> void:
	if FileAccess.file_exists(_ruta()):
		DirAccess.remove_absolute(_ruta())


## Partida para un jugador.
func jugar(continuar: bool) -> void:
	Red.salir()
	abrir_mundo(continuar)


func abrir_mundo(continuar: bool) -> void:
	cargar_partida = continuar
	get_tree().paused = false
	get_tree().change_scene_to_file("res://escenas/mundo.tscn")


func ir_al_menu() -> void:
	Red.salir()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://escenas/menu.tscn")


## Carga todos los .tres de una carpeta como {id: recurso}.
func cargar_datos(carpeta: String) -> Dictionary:
	var res := {}
	for archivo in ResourceLoader.list_directory(carpeta):
		if archivo.ends_with(".tres"):
			var r: Resource = load(carpeta.path_join(archivo))
			res[r.id] = r
	return res
