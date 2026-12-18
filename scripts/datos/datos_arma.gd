class_name DatosArma extends Resource
## Un arma. Se edita en datos/armas/*.tres

@export var id := ""
@export var nombre := ""
@export var descripcion := ""
@export var textura: Texture2D ## Apunta a la derecha, con el mango a la izquierda
## 0 común, 1 rara, 2 mágica, 3 espacial
@export_range(0, 3) var rareza := 0
## cuerpo: golpe en arco. bala: tiro instantáneo. haz: línea que atraviesa todo.
## orbe: proyectil que estalla. vacio: proyectil que abre un agujero negro.
## gato: lanza un gato que deja una nube de pedo. varita: cada tiro es un truco al azar.
@export_enum("cuerpo", "bala", "haz", "orbe", "vacio", "gato", "varita") var tipo := "cuerpo"
@export var dano := 10
@export var alcance := 27.0 ## Píxeles
@export var pausa := 0.42 ## Segundos entre golpes
@export var usos := 0 ## Golpes o tiros antes de romperse (0 = nunca)
@export var empuje := 0.0
@export var atraviesa := 1 ## Cuántos zombies alcanza cada bala
@export var perdigones := 1
@export var dispersion := 0.0 ## Grados
@export var radio := 0.0 ## De la explosión o del agujero
@export var velocidad := 0.0 ## Del proyectil
@export var efecto := "" ## fuego, hielo, trueno, vampiro o nada
@export var golpes_especial := 0 ## Cada cuántos golpes sale la habilidad (0 = no tiene)
@export var ruido := 0.0 ## A qué distancia despierta a los zombies sueltos
@export var color := Color.WHITE
@export var sonido := "aire"


func es_cuerpo() -> bool:
	return tipo == "cuerpo"
