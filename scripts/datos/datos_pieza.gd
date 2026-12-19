class_name DatosPieza extends Resource
## Una pieza que el jugador puede construir. Se edita en datos/piezas/*.tres

@export var id := ""
@export var nombre := ""
@export var textura: Texture2D
@export var cuadros := 1 ## Cuadros de animación en la textura
@export var orden := 0 ## Posición en la barra de construcción
@export var costo := {} ## Por ejemplo {"madera": 2}
@export var material := "madera" ## Con qué se repara
@export var vida := 50
@export var bloquea := false ## Los zombies no pueden pasar
@export var es_puerta := false ## El jugador sí puede pasar
@export var es_banco := false
@export var pide_banco := false ## Solo se construye si ya hay un banco de trabajo
@export var dano := 0 ## Daño a los zombies que la pisan
@export var luz := 0.0 ## Tamaño de la luz (0 = sin luz)
@export var reforzar := "" ## Id de la pieza que refuerza: se pone encima y comparte su casilla en la barra
@export var guarda := 0 ## Cuánto agranda el almacén del grupo (cofres)
