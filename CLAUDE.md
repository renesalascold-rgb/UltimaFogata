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
- `scripts/mascotas.gd`: cuándo salen y daño de sus poderes (anfitrión); `mascota.gd` la dibuja siguiendo al dueño,
  `adios_mascota.gd` es la despedida.
- `scripts/vehiculos.gd`: reparto, subir y bajar, atropellos, gasolina y pistas del camión; `vehiculo.gd` es cada uno.
- `scripts/caza.gd`: cuenta de zombies por jugador y ataque aéreo.
- `scripts/red.gd` (autoload): salas, conexión y búsqueda, LAN (ENet) o internet (`par_relevo.gd`, WebSocket
  al relevo de `servidor/`, en Node). En la web no hay ENet: no nombrar sus clases en el código.
  `scripts/canal.gd` (autoload): todos los RPC.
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
- La mascota viaja dentro de `Jugador.equipo()`. Las trayectorias `static` de `mascotas.gd` las usan dibujo y daño: cambiarlas ahí.
- Zombies: sin física de Godot; chocan con `Mundo.solidos` y se buscan con `cerca_de()`. Tope 140: si sube, revisar que
  `_tomar_foto()` quepa en un paquete (menos de 1300 bytes) y que el índice quepa en un byte.
- El mapa es de 192×136. `_a_trozo()` oculta lo quieto que está lejos: todo adorno o recurso nuevo pasa por ahí.
- Los zombies sueltos de día salen al acercarse (`_poblar()`), no al amanecer. Rutas: una cuadrícula por `costo_muro`.
- Zombie nuevo: un `.tres` en `datos/zombies/`, con hoja de 11×3 cuadros del tamaño que sea; especiales en `DatosZombie.especial`.
- Todo daño de un jugador va con `mundo.autor = j` (y `null` al terminar), para contarle el zombie.
- Quien maneja mueve el vehículo en su propio aparato; el vehículo sigue a su conductor y los pasajeros al vehículo.
- Nombres y diseños propios: nada que copie marcas, armas o perks de otros juegos.
- Dificultad: `Mundo.dificultad` (`datos/dificultades/*.tres`), con multiplicadores; el balance base es Media. Cada una tiene su récord.
- El almacén (`Mundo.inventario`) y las mejoras son de todo el grupo.
- Un golpe sin zombies enfrente saca recursos (`Mundo.sacar()`); una pieza con `reforzar` se pone encima de otra y comparte su casilla en la barra (se toca otra vez); `guarda` agranda el almacén (cofre).
- Arte: todo sale de `herramientas/generar_arte.py`; `guardar()` le aplica el color, `contorno()` el volumen y `sombra()` la sombra.

## Probar antes de entregar
    godot --headless --import .
    godot --headless res://pruebas/prueba.tscn
    bash pruebas/lan.sh
    ONLINE=1 bash pruebas/lan.sh                 # por el relevo; antes: cd servidor && npm test
    xvfb-run -a godot --rendering-driver opengl3 res://pruebas/fotos.tscn -- fotos=/tmp   # retratos del mapa y zonas
Todo debe terminar en `Fallos: 0`.

## Estado
Etapa 1 completa, más LAN cooperativo (2 a 4) mapa grande por zonas, 13 armas que se rompen,
escondites, meteoritos y aguas frescas (perks), cuatro dificultades, siete mascotas, hordas de hasta 140, vehículos, 7 tipos de zombie, 3 titanes,
ataque aéreo, minimapa y salas por internet con código (falta publicar el servidor y poner su dirección). Noches que aguanta
`pruebas/bot.tscn` (4 partidas, tope 15): Fácil 11 a 15+, Media 5 a 8, Difícil 3 a 6, Apocalipsis 2 a 4 (no usa vehículos, mascotas ni caza).
Sigue la etapa 2: arte y
música definitivos. Pendiente de decidir: nombre (provisional "Última Fogata"), anuncios y compra para quitarlos.
