class_name DatosRecurso extends Resource
## Un punto de recolección. Se edita en datos/recursos/*.tres

@export var id := ""
@export var letra := "" ## Con qué letra se dibuja en datos/mapa.txt
@export var nombre := ""
@export var textura: Texture2D ## Dos cuadros: lleno y agotado
@export var recurso := "madera" ## madera, chatarra o comida
@export var cantidad := 3
@export var ancho := 1 ## Casillas que ocupa a lo ancho
@export var solido := true
