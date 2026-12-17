# Última Fogata (nombre provisional)

Supervivencia zombie en pixel art para Android. Prototipo, etapa 1. Hecho en Godot 4.8.

## Abrirlo
1. Descarga Godot 4.8 (versión estándar, no .NET) de https://godotengine.org
2. En Godot: Importar > elige `project.godot` > Importar y editar.
3. F5 para jugar. En la computadora: WASD o flechas, Espacio golpea, E interactúa,
   B construye, F come, 1 2 3 cambian de arma, R usa la mascota, Esc pausa. El ratón funciona como un dedo.

## Cambiar cosas sin programar
| Quiero cambiar | Dónde |
| --- | --- |
| Duración del día, tamaño de la horda | `escenas/mundo.tscn`, nodo Ciclo |
| Vida, golpe, hambre, mochila | `escenas/jugador.tscn`, nodo Jugador |
| Zombies | `datos/zombies/*.tres` |
| Piezas y sus costos | `datos/piezas/*.tres` |
| Cuánto da cada árbol, auto, etc. | `datos/recursos/*.tres` |
| Las cuatro dificultades | `datos/dificultades/*.tres` |
| Armas: daño, alcance, usos, rareza | `datos/armas/*.tres` |
| Aguas frescas | `datos/aguas/*.tres` |
| Cuántos escondites, carritos y meteoritos salen | `escenas/mundo.tscn`, nodo Hallazgos |
| Mascotas: usos, espera, frases | `datos/mascotas/*.tres` |
| Cada cuántos zombies sale una mascota | `escenas/mundo.tscn`, nodo Mascotas |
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

## Pruebas
    godot --headless res://pruebas/prueba.tscn
    bash pruebas/lan.sh
    godot --headless --fixed-fps 60 res://pruebas/bot.tscn -- partidas=3 dificultad=media

La primera revisa las reglas, la segunda abre varios juegos conectados por LAN y la tercera juega partidas sola
para medir la dificultad. La primera y la tercera borran la partida guardada y el récord de esa computadora.

## Mascotas
Cada zombie eliminado tiene 1 oportunidad en 1000 de soltar una caja con hoyitos, y a los 1000 sale segura.
La cuenta sigue de una partida a otra. Cada mascota tiene 5 usos y luego se va.
Para probarlas sin esperar: en el menú, toca 7 veces la fogata; la siguiente partida empieza con una al lado.

## Antes de publicar
- Quitar el truco de la fogata: `TRUCO := false` en `scripts/menu.gd`.
- El identificador `com.rene.ultimafogata` ya no se puede cambiar una vez publicado.
- `herramientas/prueba.keystore` es solo para probar. Google Play necesita tu propia llave.
- Para Google Play: formato AAB con compilación Gradle.

Fuente Tiny5: licencia SIL OFL (`fuentes/Tiny5-LICENCIA.txt`).
