class_name DatosZombie extends Resource
## Un tipo de zombie. Se edita en datos/zombies/*.tres

@export var id := ""
@export var nombre := ""
@export var textura: Texture2D
@export var vida := 30
@export var velocidad := 22.0 ## Píxeles por segundo
@export var dano := 8 ## Al jugador
@export var dano_estructura := 6
@export var pausa_ataque := 1.0 ## Segundos entre golpes
@export var desde_noche := 1 ## Primera noche en que aparece
@export var peso := 1.0 ## Qué tan seguido sale frente a los demás tipos
@export var costo_muro := 6.0 ## Casillas que prefiere rodear antes que romper un muro
