# Última Fogata (nombre provisional)

Supervivencia zombie en pixel art para Android. Prototipo, etapa 1. Hecho en Godot 4.8.

## Abrirlo
1. Descarga Godot 4.8 (versión estándar, no .NET) de https://godotengine.org
2. En Godot: Importar > elige `project.godot` > Importar y editar.
3. F5 para jugar. En la computadora: WASD o flechas, Espacio golpea, E interactúa,
   B construye, F come, Esc pausa. El ratón funciona como un dedo.

## Cambiar cosas sin programar
| Quiero cambiar | Dónde |
| --- | --- |
| Duración del día, tamaño de la horda | `escenas/mundo.tscn`, nodo Ciclo |
| Vida, golpe, hambre, mochila | `escenas/jugador.tscn`, nodo Jugador |
| Zombies | `datos/zombies/*.tres` |
| Piezas y sus costos | `datos/piezas/*.tres` |
| Cuánto da cada árbol, auto, etc. | `datos/recursos/*.tres` |
| Mejoras del banco | `datos/recetas/*.tres` |
| El mapa | `datos/mapa.txt` |
| Farolas, bancas y demás | `datos/adornos/*.tres` |
| Los dibujos | `arte/*.png`, con el mismo tamaño y acomodo |

### El mapa
`datos/mapa.txt` tiene seis partes: `[suelo]` y `[objetos]` (96×72 letras), `[zonas]` (nombre, casillas, peligro de
0 a 4), `[edificios]` (casillas, pared, techo, letrero), `[accesos]` de la horda e `[inicio]`.
Suelo: `.` pasto, `,` bosque, `:` tierra, `a - |` calle, `z` cruce, `v` banqueta, `q` adoquín, `_` madera, `k` azulejo,
`c` cemento, `=` cultivo, `H` puente, `~` agua, `#` pared, `W` ventana.
Objetos: la letra viene en cada archivo de `datos/recursos/` y `datos/adornos/`. `·` es nada.

Para rehacerlo con código: `herramientas/generar_mapa.py`, que además revisa que todo se pueda alcanzar.
`generar_arte.py` y `generar_mapa.py` sobrescriben: no los corras si ya cambiaste dibujos o mapa a mano.

## Jugar en grupo (LAN)
De 2 a 4 personas en el mismo Wi-Fi, o conectadas a la zona Wi-Fi de uno de los celulares. No usa internet.
1. Todos: Jugar en grupo (LAN).
2. Uno toca Crear sala. A los demás les aparece en la lista; si no, escriben la IP que se ve en la sala.
3. El anfitrión empieza. Se puede entrar con la partida ya empezada.

Todos necesitan la misma versión. Si el anfitrión sale, se acaba la partida; se guarda en su celular en cada
amanecer. Algunos Wi-Fi públicos o de escuela no dejan que los aparatos se vean entre sí: ahí usen la zona Wi-Fi.
Por Bluetooth, sin probar: activar "Anclaje a red por Bluetooth" en el anfitrión y conectar a los demás.

## Jugar en grupo por internet
Igual que en LAN, pero en la pestaña Internet: el anfitrión toca Crear sala y les pasa el código de 4 letras,
o los demás la eligen en la lista de salas abiertas. Se pueden juntar celulares, PC y navegador.
Pasa por un servidor intermediario (relevo, carpeta `servidor/`, ver su `LEEME.md`); el anfitrión sigue
decidiendo todo. La dirección del servidor está en `scripts/red.gd` (`SERVIDOR`).

## Versión web
Cada cambio en `main` se exporta solo y se publica en <https://renesalascold-rgb.github.io/UltimaFogata/>
(`.github/workflows/web.yml`). En el navegador solo hay juego por internet: no hay LAN.
Una sola vez: en GitHub, Settings > Pages > Source: GitHub Actions.

## Pruebas
    godot --headless res://pruebas/prueba.tscn
    bash pruebas/lan.sh
    ONLINE=1 bash pruebas/lan.sh   # lo mismo, por el relevo (necesita Node)
    godot --headless --fixed-fps 60 res://pruebas/bot.tscn -- partidas=3

La primera revisa las reglas, la segunda abre varios juegos conectados por LAN y la tercera juega partidas sola
para medir la dificultad. La primera y la tercera borran la partida guardada y el récord de esa computadora.

## Antes de publicar
- El identificador `com.rene.ultimafogata` ya no se puede cambiar una vez publicado.
- `herramientas/prueba.keystore` es solo para probar. Google Play necesita tu propia llave.
- Para Google Play: formato AAB con compilación Gradle.

Fuente Tiny5: licencia SIL OFL (`fuentes/Tiny5-LICENCIA.txt`).
