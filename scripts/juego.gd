extends Node
## Autoload: récord, ajustes, partida guardada y cambio de escenas.

const RUTA_PARTIDA := "user://partida.json"
const RUTA_PARTIDA_LAN := "user://partida_lan.json" ## La guarda solo el anfitrión
const RUTA_AJUSTES := "user://ajustes.cfg"
const VERSION_PARTIDA := 4

var records := {} ## Más noches sobrevividas, por dificultad ("media") y en grupo ("lan_media")
var dificultades := {} ## id → DatosDificultad
var dificultad := "media" ## La de la partida abierta, o la última elegida
var sin_mascota := 0 ## Zombies eliminados desde la última mascota; sigue de una partida a otra
var racha := 0 ## Igual, hacia el siguiente ataque aéreo de quien usa este aparato
var cazas := 0
var regalo := false ## Truco de pruebas: la siguiente partida empieza con una mascota
var nombre := "Jugador"
var servidor := "" ## Dirección escrita a mano, si Red.SERVIDOR está vacía
var sonido_activo := true
var minimapa := true
var cargar_partida := false ## El menú lo activa al tocar "Continuar"


func _ready() -> void:
	dificultades = cargar_datos("res://datos/dificultades")
	var cfg := ConfigFile.new()
	if cfg.load(RUTA_AJUSTES) == OK:
		records = cfg.get_value("juego", "records", {})
		if not cfg.has_section_key("juego", "records"):
			# Antes de la 0.5 había un solo récord: cuenta como dificultad media.
			records = { "media": cfg.get_value("juego", "record", 0), "lan_media": cfg.get_value("juego", "record_lan", 0) }
		elegir_dificultad(cfg.get_value("juego", "dificultad", "media"))
		nombre = limpiar_nombre(cfg.get_value("juego", "nombre", nombre))
		sin_mascota = cfg.get_value("juego", "sin_mascota", 0)
		racha = cfg.get_value("juego", "racha", 0)
		cazas = cfg.get_value("juego", "cazas", 0)
		servidor = cfg.get_value("juego", "servidor", "")
		minimapa = cfg.get_value("juego", "minimapa", true)
		sonido_activo = cfg.get_value("juego", "sonido", true)


func guardar_ajustes() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("juego", "records", records)
	cfg.set_value("juego", "dificultad", dificultad)
	cfg.set_value("juego", "sin_mascota", sin_mascota)
	cfg.set_value("juego", "racha", racha)
	cfg.set_value("juego", "cazas", cazas)
	cfg.set_value("juego", "nombre", nombre)
	cfg.set_value("juego", "sonido", sonido_activo)
	cfg.set_value("juego", "minimapa", minimapa)
	cfg.set_value("juego", "servidor", servidor)
	cfg.save(RUTA_AJUSTES)


## Devuelve true si las noches sobrevividas superan el récord.
func registrar_noches(noches: int) -> bool:
	if noches <= record_actual():
		return false
	records[("lan_" if Red.activa else "") + dificultad] = noches
	guardar_ajustes()
	return true


## Récord de una dificultad; solo o en grupo, según cómo se esté jugando.
func record_de(id: String) -> int:
	return int(records.get(("lan_" if Red.activa else "") + id, 0))


func record_actual() -> int:
	return record_de(dificultad)


func elegir_dificultad(id: String) -> void:
	dificultad = id if dificultades.has(id) else "media"


## Las dificultades de la más fácil a la más difícil.
func lista_dificultades() -> Array:
	var l := dificultades.values()
	l.sort_custom(func(a: DatosDificultad, b: DatosDificultad) -> bool: return a.orden < b.orden)
	return l


## Al continuar vale la dificultad con la que se empezó esa partida.
func dificultad_guardada() -> String:
	return leer_partida().get("dificultad", "media")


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
	if continuar:
		elegir_dificultad(dificultad_guardada())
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
