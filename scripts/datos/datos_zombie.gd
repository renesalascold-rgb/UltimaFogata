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
@export_group("Cuerpo")
@export var radio := 0.0 ## Grosor extra: los grandes son más fáciles de alcanzar
@export var alcance := 13.0 ## Desde dónde golpea
@export var armadura := 0.0 ## Parte del daño que no le hace nada (0.5 = la mitad)
@export var empujable := 1.0 ## 0 = nada lo mueve
@export var jefe := false ## Titán: sale cada cinco noches, con barra de vida
@export_group("Especial")
## escupe y lanza: tiran algo desde lejos. grita: acelera a los de alrededor. pisoton: golpea todo lo
## que tenga cerca. explota: revienta al morir
@export_enum("ninguno", "escupe", "lanza", "grita", "pisoton", "explota") var especial := "ninguno"
@export var especial_cada := 4.0
@export var especial_alcance := 90.0
@export var especial_radio := 14.0
@export var especial_dano := 8
@export var especial_dano_estructura := 6
@export var color := Color("9fc83c")
