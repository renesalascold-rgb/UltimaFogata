class_name DatosAdorno extends Resource
## Algo del mapa que estorba pero no se recolecta. Se edita en datos/adornos/*.tres

@export var id := ""
@export var letra := "" ## Con qué letra se dibuja en datos/mapa.txt
@export var textura: Texture2D
@export var ancho := 1 ## Casillas
@export var alto := 1
@export var luz := 0.0 ## Tamaño de la luz de noche (0 = sin luz)
