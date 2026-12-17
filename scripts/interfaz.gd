class_name Interfaz
## Ayudas para crear la interfaz en pixel art. La fuente Tiny5 se ve nítida en 8, 16, 24...

const ICONOS := preload("res://arte/iconos.png")
const NOMBRES: Array[String] = ["madera", "chatarra", "comida", "vida", "hambre", "golpe", "mano", "martillo",
		"reparar", "sol", "luna", "candado", "pausa", "demoler", "cerrar", "calavera", "mapa", "fogata", "estrella", "meteoro",
		"casa", "volante", "bajar", "gasolina", "claxon", "patineta", "bicicleta", "moto", "camion"]
const CLARO := Color("dcdcd0")
const AMARILLO := Color("f6d64a")
const NARANJA := Color("f08a2a")
const ROJO := Color("e0525a")
const OSCURO := Color("1a1720")
const FONDO := Color("2e2a38")


static func icono(nombre: String) -> AtlasTexture:
	var a := AtlasTexture.new()
	a.atlas = ICONOS
	a.region = Rect2(NOMBRES.find(nombre) * 12, 0, 12, 12)
	return a


static func etiqueta(texto: String, tam := 8, color := CLARO) -> Label:
	var l := Label.new()
	l.text = texto
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", OSCURO)
	l.add_theme_constant_override("outline_size", 2 * tam / 8)
	l.add_theme_constant_override("line_spacing", 1)
	return l


static func imagen(textura: Texture2D) -> TextureRect:
	var t := TextureRect.new()
	t.texture = textura
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func caja(fondo: Color, borde: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fondo
	s.border_color = borde
	s.set_border_width_all(1)
	s.anti_aliasing = false
	return s


## Espacio que hay que dejar a los lados por la cámara o las esquinas redondas.
static func margen(nodo: Node) -> float:
	if not OS.has_feature("mobile"):
		return 4.0
	var segura := DisplayServer.get_display_safe_area()
	var pantalla := DisplayServer.screen_get_size()
	var escala := nodo.get_viewport().get_visible_rect().size.x / maxf(pantalla.x, 1.0)
	var lado := maxi(segura.position.x, pantalla.x - segura.end.x)
	return clampf(lado * escala, 6.0, 28.0)
