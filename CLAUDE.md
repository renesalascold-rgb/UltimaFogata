# Guía para trabajar este proyecto

Juego Android de supervivencia zombie en pixel art. Godot 4.8, GDScript, renderizador Compatibilidad,
320×180 con escala entera. Todo (código, comentarios, textos) en español. Responder breve.

Para ahorrar: leer solo los archivos de la tarea, no todo el proyecto. No abrir `arte/`, `sonido/` ni `*.import`.

## Dónde está cada cosa
- `scripts/mundo.gd`: une todo (mapa, construcción, acciones, hordas, guardado, copia para clientes). Es largo:
  buscar por sección `# ---`.
- `scripts/hud.gd`: interfaz y ventanas. `boton_tactil.gd`, `joystick.gd`: controles con varios dedos.
- `scripts/jugador.gd`, `zombie.gd`, `estructura.gd`, `punto_recurso.gd`, `ciclo.gd`.
- `scripts/combate.gd`: puntería, daño y habilidades de las armas; `efecto_arma.gd` las dibuja.
- `scripts/hallazgos.gd`: reparto diario de escondites, carritos de aguas y meteoritos; `hallazgo.gd` es cada uno.
- `scripts/red.gd` (autoload): salas, conexión y búsqueda LAN. `scripts/canal.gd` (autoload): todos los RPC.
- `scripts/juego.gd` (autoload): guardado, récords, ajustes, cambio de escena.
- `datos/**/*.tres`: números del juego. `datos/mapa.txt`: mapa; lo lee `scripts/mapa.gd`
  y lo arma `herramientas/generar_mapa.py`. `scripts/techo.gd`: techos que se abren al entrar.

## Reglas que no hay que romper
- El anfitrión decide todo. Jugando solo, uno mismo es el anfitrión: es el mismo código.
- Una acción nueva del jugador: `Canal.pedir("accion", [...])` y su caso en `Mundo.ejecutar()`, validando los datos.
- Un cambio que deban ver todos necesita su aviso en `canal.gd` y entrar en `_empaquetar()`/`_restaurar()`,
  para quien llega tarde y para el guardado.
- Si cambia lo que viaja por la red, subir `Red.VERSION`. Si cambia el guardado, `Juego.VERSION_PARTIDA`.
- Los muros no son sólidos en AStarGrid2D: cuestan más (`costo_muro`). Así el zombie rodea o rompe.
- Nada de `Button`: solo atiende un dedo. Usar `BotonTactil`.
- La horda entra por `mapa.accesos`, elegidos al atardecer (`_elegir_accesos`). De día cada zona tiene zombies según su peligro.
- Arma nueva: un `.tres` en `datos/armas/` con uno de los tipos que ya existen; no hace falta código.
- Armas y aguas son de cada jugador (`Jugador.equipo()`); al cambiarlas, `avisar_equipo()`.
- Nombres y diseños propios: nada que copie marcas, armas o perks de otros juegos.
- El almacén (`Mundo.inventario`) y las mejoras son de todo el grupo.

## Probar antes de entregar
    godot --headless --import .
    godot --headless res://pruebas/prueba.tscn
    bash pruebas/lan.sh
    xvfb-run -a godot --rendering-driver opengl3 res://pruebas/fotos.tscn -- fotos=/tmp   # retratos del mapa y zonas
Todo debe terminar en `Fallos: 0`.

## Estado
Etapa 1 completa, más LAN cooperativo (2 a 4) mapa grande por zonas, 13 armas que se rompen,
escondites, meteoritos y aguas frescas (perks). Dificultad medida con `pruebas/bot.tscn`: 9 a 11 noches con armas, 7 a 10 sin ellas.
Sigue la etapa 2: Gordo, cofre, muro metálico, arte y
música definitivos. Pendiente de decidir: nombre (provisional "Última Fogata"), anuncios y compra para quitarlos.
