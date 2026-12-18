class_name DatosDificultad extends Resource
## Una dificultad. Se edita en datos/dificultades/*.tres. Los multiplicadores en 1 no cambian nada.

@export var id := "media"
@export var nombre := "Media"
@export_multiline var descripcion := "" ## Tres renglones cortos para la tarjeta
@export var orden := 1
@export var color := Color.WHITE
@export_group("Zombies")
@export var vida := 1.0
@export var dano := 1.0
@export var velocidad := 1.0
@export var horda := 1.0 ## Cuántos llegan de noche
@export var sueltos := 1.0 ## Cuántos hay de día
@export var adelanto := 0 ## Noches que se adelantan los tipos nuevos
@export var accesos_extra := 0 ## Lados adicionales por donde llega la horda
@export_group("Supervivencia")
@export var dia := 1.0 ## Duración del día
@export var hambre := 1.0
@export var dias_reaparicion := 0 ## Días que se suman a lo que tardan en volver los recursos
@export_group("Armas")
@export var escondites := 1.0
@export var desgaste := 1.0 ## 0.7 = a veces no se gastan; 1.3 = a veces se gastan doble
@export var suerte := 0 ## Las armas salen como si la zona fuera así de más peligrosa
@export_group("")
@export var tono_noche := Color.WHITE
