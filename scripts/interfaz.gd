class_name Interfaz
## Ayudas para crear la interfaz en pixel art. La fuente Tiny5 se ve nítida en 8, 16, 24...

const ICONOS := preload("res://arte/iconos.png")
const NOMBRES: Array[String] = ["madera", "chatarra", "comida", "vida", "hambre", "golpe", "mano", "martillo",
		"reparar", "sol", "luna", "candado", "pausa", "demoler", "cerrar", "calavera", "mapa", "fogata", "estrella", "meteoro",
		"casa", "volante", "bajar", "gasolina", "claxon", "patineta", "bicicleta", "moto", "camion"]
## Paleta de fogata: fondos de carbón morado, marcos de madera y luces de brasa.
const CLARO := Color("ece3cf")
const AMARILLO := Color("ffcf5a")
const NARANJA := Color("f2883a")
const ROJO := Color("e5505c")
const OSCURO := Color("150f19")
const FONDO := Color("2b2130")
const BORDE := Color("8a5e44") ## Madera: el marco de botones y ventanas
const HUNDIDO := Color("0d0a10") ## Fondo vacío de las barras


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
	s.set_corner_radius_all(2)
	s.shadow_color = Color(OSCURO, 0.85)
	s.shadow_size = 1
	s.shadow_offset = Vector2(0, 2)
	s.anti_aliasing = false
	return s


## Barra con marco de esquinas redondas, brillo arriba, sombra abajo y una rayita cada 10 px.
static func barra(ci: CanvasItem, r: Rect2, p: float, color: Color) -> void:
	ci.draw_rect(r.grow_individual(1, 0, 1, 0), OSCURO)
	ci.draw_rect(r.grow_individual(0, 1, 0, 1), OSCURO)
	ci.draw_rect(r, HUNDIDO)
	var lleno := Rect2(r.position, Vector2(ceilf(r.size.x * clampf(p, 0.0, 1.0)), r.size.y))
	if lleno.size.x > 0.0:
		ci.draw_rect(lleno, color)
		if r.size.y >= 3.0:
			ci.draw_rect(Rect2(lleno.position, Vector2(lleno.size.x, 1)), color.lightened(0.35))
			ci.draw_rect(Rect2(lleno.position + Vector2(0, r.size.y - 1), Vector2(lleno.size.x, 1)), color.darkened(0.3))
	for x in range(10, int(r.size.x), 10):
		ci.draw_rect(Rect2(r.position + Vector2(x, 0), Vector2(1, r.size.y)), Color(OSCURO, 0.4))


## Espacio que hay que dejar a los lados por la cámara o las esquinas redondas.
static func margen(nodo: Node) -> float:
	if not OS.has_feature("mobile"):
		return 4.0
	var segura := DisplayServer.get_display_safe_area()
	var pantalla := DisplayServer.screen_get_size()
	var escala := nodo.get_viewport().get_visible_rect().size.x / maxf(pantalla.x, 1.0)
	var lado := maxi(segura.position.x, pantalla.x - segura.end.x)
	return clampf(lado * escala, 6.0, 28.0)
