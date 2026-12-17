class_name Ciclo extends Node
## Reloj de la partida: día, atardecer, noche y amanecer.

signal fase_cambiada(fase: int)

enum Fase { DIA, ATARDECER, NOCHE, AMANECER }

@export_group("Duración en segundos")
@export var dia := 150.0
@export var atardecer := 20.0
@export var noche := 120.0

@export_group("Horda")
@export var zombies_primera_noche := 14
@export var zombies_por_noche := 12
@export var extra_por_companero := 0.6 ## Horda: 0.6 = 60 % más por cada jugador adicional
@export var tope_zombies := 140
## Vida y daño extra de los zombies por cada noche (0.08 = 8 % más)
@export var vida_extra := 0.08
@export var dano_extra := 0.02
## En qué momento de la noche sale cada oleada (0 = al inicio, 1 = al final)
@export var oleadas: Array[float] = [0.0, 0.3, 0.6]

@export_group("Color")
@export var color_dia := Color.WHITE
@export var color_atardecer := Color(0.85, 0.55, 0.45)
@export var color_noche := Color(0.2, 0.22, 0.4)

var numero := 1 ## Noche que viene o que se está jugando
var fase := Fase.DIA
var tiempo := 0.0
var jugadores := 1
var dificultad := DatosDificultad.new()
var replica := false ## En los clientes el anfitrión decide cuándo cambia la fase


func _process(delta: float) -> void:
	if fase == Fase.AMANECER:
		return
	tiempo += delta
	if replica:
		tiempo = minf(tiempo, duracion())
		return
	if tiempo >= duracion():
		avanzar()


func duracion() -> float:
	match fase:
		Fase.DIA: return dia * dificultad.dia
		Fase.ATARDECER: return atardecer
		Fase.NOCHE: return noche
	return 1.0


func avance() -> float:
	return clampf(tiempo / duracion(), 0.0, 1.0)


func avanzar() -> void:
	tiempo = 0.0
	fase = ((fase + 1) % 4) as Fase
	if fase == Fase.DIA:
		numero += 1
	fase_cambiada.emit(fase)


func imponer(nuevo_numero: int, nueva_fase: int, nuevo_tiempo: float, avisar: bool) -> void:
	numero = nuevo_numero
	fase = nueva_fase as Fase
	tiempo = nuevo_tiempo
	if avisar:
		fase_cambiada.emit(fase)


## Cuánto más fuerte pega un zombie esta noche.
func fuerza() -> float:
	return (1.0 + dano_extra * (numero - 1)) * dificultad.dano


## Vida de un zombie esta noche, a partir de la de su tipo.
func vida_de(base: int) -> int:
	return roundi(base * (1.0 + vida_extra * (numero - 1)) * dificultad.vida)


func tamano_horda() -> int:
	var base := zombies_primera_noche + zombies_por_noche * (numero - 1)
	return mini(roundi(base * dificultad.horda * (1.0 + extra_por_companero * (jugadores - 1))), tope_zombies)


func color_ambiente() -> Color:
	var de_noche := color_noche * dificultad.tono_noche
	match fase:
		Fase.ATARDECER:
			return color_dia.lerp(color_atardecer, minf(avance() * 2.0, 1.0)).lerp(de_noche, maxf(avance() * 2.0 - 1.0, 0.0))
		Fase.NOCHE:
			return de_noche
		Fase.DIA:
			# Los primeros segundos aclaran poco a poco.
			return de_noche.lerp(color_dia, clampf(tiempo / 4.0, 0.0, 1.0)) if numero > 1 else color_dia
	return de_noche
