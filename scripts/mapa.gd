class_name Mapa extends RefCounted
## Lee datos/mapa.txt: suelo, objetos, zonas, edificios, accesos de la horda e inicio.

## Letra del suelo → casilla en arte/suelo.png. Las paredes (# y W) dependen del edificio.
const SUELOS := {
	".": Vector2i(0, 0), ",": Vector2i(13, 0), ":": Vector2i(4, 0), "a": Vector2i(5, 0), "-": Vector2i(6, 0),
	"|": Vector2i(7, 0), "_": Vector2i(8, 0), "v": Vector2i(9, 0), "q": Vector2i(10, 0), "k": Vector2i(11, 0),
	"c": Vector2i(12, 0), "=": Vector2i(15, 0), "H": Vector2i(13, 1), "z": Vector2i(14, 1), "~": Vector2i(0, 2),
	"^": Vector2i(2, 3), "M": Vector2i(4, 3), "o": Vector2i(6, 3), "e": Vector2i(7, 3), "d": Vector2i(8, 3), "s": Vector2i(0, 3),
}
const PAREDES := ["ladrillo", "blanco", "verde", "lamina", "granero", "piedra"]
const TOPE := Vector2i(12, 1) ## Pared vista desde arriba
## Detalles planos, sin choque: letra de objeto → casilla
const DETALLES := { "h": Vector2i(4, 2), "l": Vector2i(5, 2), "g": Vector2i(6, 2), "m": Vector2i(7, 2), "j": Vector2i(8, 2) }
const PASTO := ".,"
const PARED := "#W"
const SOLIDOS := "#W~^M" ## Roca (^) y maíz alto (M) tampoco dejan pasar
## Colores del mapa en pantalla
const COLORES := {
	".": Color("4d6b3c"), ",": Color("34492d"), ":": Color("7a6348"), "a": Color("4b4b52"), "-": Color("4b4b52"), "|": Color("4b4b52"),
	"z": Color("6f6f78"), "_": Color("8a6a4c"), "v": Color("6f7482"), "q": Color("7d7468"), "k": Color("a2a9a5"), "c": Color("6d6a66"),
	"=": Color("a8812f"), "H": Color("a87a50"), "~": Color("2f5568"), "#": Color("2e2a38"), "W": Color("2e2a38"),
	"^": Color("5b5652"), "M": Color("66822f"), "o": Color("8a4f3c"), "e": Color("5c5c66"), "d": Color("8a8a90"), "s": Color("b89c6a"),
}

var tamano := Vector2i.ZERO
var inicio := Vector2i.ZERO
var suelo: PackedStringArray
var objetos: PackedStringArray
var zonas: Array[Dictionary] = [] ## {nombre, rect, peligro}; gana la primera que contenga la casilla
var edificios: Array[Dictionary] = [] ## {rect, pared, techo, letrero}
var estacionamientos: Array[Dictionary] = [] ## {tipo, celda}: dónde puede aparecer cada vehículo
var accesos: Array[Dictionary] = [] ## {nombre, celda}


func _init(ruta: String) -> void:
	var partes := {}
	var actual := ""
	for linea in FileAccess.get_file_as_string(ruta).split("\n", false):
		if linea.begins_with("[") and linea.ends_with("]"):
			actual = linea
			partes[actual] = PackedStringArray()
		elif actual != "":
			partes[actual].append(linea)
	suelo = partes["[suelo]"]
	objetos = partes["[objetos]"]
	tamano = Vector2i(suelo[0].length(), suelo.size())
	for l: String in partes["[zonas]"]:
		var c := l.split("|")
		zonas.append({ "nombre": c[0].strip_edges(), "rect": _rect(c[1]), "peligro": int(c[2]) })
	for l: String in partes["[edificios]"]:
		var c := l.split("|")
		var estilo := c[1].strip_edges().split(" ")
		edificios.append({ "rect": _rect(c[0]), "pared": estilo[0], "techo": estilo[1], "letrero": c[2].strip_edges() })
	for l: String in partes["[vehiculos]"]:
		var c := l.split("|")
		estacionamientos.append({ "tipo": c[0].strip_edges(), "celda": _par(c[1]) })
	for l: String in partes["[accesos]"]:
		var c := l.split("|")
		accesos.append({ "nombre": c[0].strip_edges(), "celda": _par(c[1]) })
	inicio = _par(partes["[inicio]"][0])


func _numeros(t: String) -> PackedStringArray:
	return t.strip_edges().split(" ", false)


func _par(t: String) -> Vector2i:
	var n := _numeros(t)
	return Vector2i(int(n[0]), int(n[1]))


func _rect(t: String) -> Rect2i:
	var n := _numeros(t)
	return Rect2i(int(n[0]), int(n[1]), int(n[2]), int(n[3]))


func dentro(c: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, tamano).has_point(c)


func letra(c: Vector2i) -> String:
	return suelo[c.y][c.x] if dentro(c) else ""


func es_solido(c: Vector2i) -> bool:
	return not dentro(c) or suelo[c.y][c.x] in SOLIDOS


func zona(c: Vector2i) -> int:
	for i in zonas.size():
		if zonas[i].rect.has_point(c):
			return i
	return -1


## Casilla de arte/suelo.png que toca dibujar.
func casilla(c: Vector2i) -> Vector2i:
	var l := letra(c)
	if l in PARED:
		# Se ve el frente cuando abajo no hay otra pared.
		if letra(c + Vector2i.DOWN) in ["#", "W"]:
			return TOPE
		var estilo := 0
		for e in edificios:
			if e.rect.has_point(c):
				estilo = maxi(PAREDES.find(e.pared), 0)
		return Vector2i(estilo * 2 + (1 if l == "W" else 0), 1)
	if l == ".":
		return Vector2i([0, 0, 1, 2, 3][absi(hash(c)) % 5], 0)
	if l in "^M" and letra(c + Vector2i.DOWN) == l:
		return SUELOS[l] + Vector2i.RIGHT # Visto desde arriba
	if l == "s":
		return Vector2i(absi(hash(c)) % 2, 3)
	if l == ",":
		return Vector2i(13 + absi(hash(c)) % 2, 0)
	if l == "a" and absi(hash(c)) % 23 == 0:
		return Vector2i(15, 1)
	return SUELOS.get(l, Vector2i.ZERO)


## Orilla de pasto o de río para esta casilla, o (-1, -1).
func borde(c: Vector2i) -> Vector2i:
	var l := letra(c)
	if l in PASTO or l in PARED or l in "_kcHq^Mo":
		return Vector2i(-1, -1)
	var m := 0
	var lados := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
	for i in 4:
		var otra := letra(c + lados[i])
		if otra != "" and (otra in PASTO or (l == "~" and not otra in "~H")):
			m |= 1 << i
	return Vector2i(m, 1 if l == "~" else 0) if m > 0 else Vector2i(-1, -1)


## Imagen de una casilla por píxel para el mapa en pantalla.
func imagen() -> ImageTexture:
	var img := Image.create(tamano.x, tamano.y, false, Image.FORMAT_RGB8)
	for y in tamano.y:
		for x in tamano.x:
			var color: Color = COLORES.get(suelo[y][x], Color.BLACK)
			if objetos[y][x] in "TPS":
				color = Color("2f4a30")
			img.set_pixel(x, y, color)
	for e in edificios:
		var r: Rect2i = e.rect
		img.fill_rect(Rect2i(r.position, r.size - Vector2i(0, 1)), { "teja": Color("8a4a38"), "pizarra": Color("4e5560"),
				"azul": Color("3f5f7c"), "lamina": Color("7a8288"), "blanco": Color("a8a89e") }.get(e.techo, Color.GRAY))
	return ImageTexture.create_from_image(img)
