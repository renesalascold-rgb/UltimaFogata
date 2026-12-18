class_name DatosMascota extends Resource
## Una mascota. Los textos y tiempos se editan en datos/mascotas/*.tres;
## lo que hace su poder está en scripts/mascotas.gd y su despedida en scripts/adios_mascota.gd

@export var id := ""
@export var nombre := ""
@export var descripcion := ""
@export var textura: Texture2D ## Cuatro cuadros: caminar A, caminar B, poder, despedida
@export var usos := 5 ## Después se va
@export var espera := 6.0 ## Segundos entre un uso y otro
@export var dura := 1.5 ## Lo que tarda su poder
@export var pista := "" ## Lo que se anuncia cuando un zombie la suelta
@export var voz := ""
@export var sonido := ""
@export var color := Color.WHITE
