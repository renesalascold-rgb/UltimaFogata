class_name DatosVehiculo extends Resource
## Un vehículo. Se edita en datos/vehiculos/*.tres; los lugares donde aparece están en datos/mapa.txt

@export var id := ""
@export var nombre := ""
@export var descripcion := ""
@export var textura: Texture2D ## 2 cuadros de ruedas x 3 filas: de frente, de espaldas y a la derecha
@export var icono := "" ## Su nombre en arte/iconos.png
@export var cuantos := 2 ## Cuántos hay en el mapa
@export var repone := true ## Si se rompe, al amanecer aparece otro
@export_group("Manejo")
@export var velocidad := 110.0 ## A pie son 62
@export var fuera_de_calle := 0.7 ## Qué tanto corre en pasto, tierra o arena
@export var aceleracion := 220.0
@export var radio := 4.5 ## Para chocar con paredes
@export var asientos := 1
@export var tanque := 0.0 ## Segundos de marcha; 0 = no usa gasolina
@export_group("Contra zombies")
@export var mata := false ## Atropella y elimina; si no, al pegarle a uno te caes
@export var alcance := 10.0 ## A qué distancia del centro atropella
@export var vida := 0.0 ## Cada zombie atropellado gasta 1. 0 = no se rompe
@export var resistencia := 0.0 ## Parte del golpe de un zombie que sí le afecta; 0 = le pega a quien maneja
@export var ruido := 0.0 ## Hasta dónde lo oyen
## "todo": se pelea igual que a pie. "pasajeros": quien maneja toca el claxon y los demás disparan
@export_enum("todo", "pasajeros") var armas := "todo"
@export_group("Detalles")
@export var alto := 4.0 ## Cuánto sube el jugador al montarse
@export var escondido := false ## Sale en el mapa solo si alguien llega hasta él
@export var sonido := ""
@export var motor := ""
@export var faro := 0.0
