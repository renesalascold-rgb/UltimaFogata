# Guía para trabajar este proyecto

Juego Android de supervivencia zombie en pixel art. Godot 4.8, GDScript, renderizador Compatibilidad,
320×180 con escala entera. Todo (código, comentarios, textos) en español. Responder breve.

Para ahorrar: leer solo los archivos de la tarea, no todo el proyecto. No abrir `arte/`, `sonido/` ni `*.import`.

## Dónde está cada cosa
- `scripts/mundo.gd`: une todo (mapa, construcción, acciones, hordas, guardado, copia para clientes). Es largo:
  buscar por sección `# ---`.
- `scripts/hud.gd`: interfaz y ventanas. `boton_tactil.gd`, `joystick.gd`: controles con varios dedos.
- `scripts/jugador.gd`, `zombie.gd`, `estructura.gd`, `punto_recurso.gd`, `ciclo.gd`.
- `scripts/red.gd` (autoload): salas, conexión y búsqueda LAN. `scripts/canal.gd` (autoload): todos los RPC.
- `scripts/juego.gd` (autoload): guardado, récords, ajustes, cambio de escena.
- `datos/**/*.tres`: números del juego. `datos/mapa.txt`: mapa.

## Reglas que no hay que romper
- El anfitrión decide todo. Jugando solo, uno mismo es el anfitrión: es el mismo código.
- Una acción nueva del jugador: `Canal.pedir("accion", [...])` y su caso en `Mundo.ejecutar()`, validando los datos.
- Un cambio que deban ver todos necesita su aviso en `canal.gd` y entrar en `_empaquetar()`/`_restaurar()`,
  para quien llega tarde y para el guardado.
- Si cambia lo que viaja por la red, subir `Red.VERSION`. Si cambia el guardado, `Juego.VERSION_PARTIDA`.
- Los muros no son sólidos en AStarGrid2D: cuestan más (`costo_muro`). Así el zombie rodea o rompe.
- Nada de `Button`: solo atiende un dedo. Usar `BotonTactil`.
- El almacén (`Mundo.inventario`) y las mejoras son de todo el grupo.

## Probar antes de entregar
    godot --headless --import .
    godot --headless res://pruebas/prueba.tscn
    bash pruebas/lan.sh
Todo debe terminar en `Fallos: 0`.

## Estado
Etapa 1 completa, más LAN cooperativo (2 a 4). Sigue la etapa 2: pistola, Gordo, cofre, muro metálico, arte y
música definitivos. Pendiente de decidir: nombre (provisional "Última Fogata"), anuncios y compra para quitarlos.
