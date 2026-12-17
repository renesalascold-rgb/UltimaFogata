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
| El mapa | `datos/mapa.txt` (arriba el suelo, abajo los objetos) |
| Los dibujos | `arte/*.png`, con el mismo tamaño y acomodo |

Letras del mapa. Suelo: `.` pasto, `:` tierra, `a - |` calle, `v` banqueta, `_` piso, `#` pared.
Objetos: `T` árbol, `M` mueble, `C` cerca, `A` auto (ocupa 2), `B` bote, `E` estante, `F` arbusto, `D` despensa, `·` nada.

No corras `herramientas/generar_arte.py` si ya cambiaste dibujos o el mapa: los sobrescribe.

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
    godot --headless --fixed-fps 60 res://pruebas/bot.tscn -- partidas=3

La primera revisa las reglas, la segunda abre varios juegos conectados por LAN y la tercera juega partidas sola
para medir la dificultad. La primera y la tercera borran la partida guardada y el récord de esa computadora.

## Antes de publicar
- El identificador `com.rene.ultimafogata` ya no se puede cambiar una vez publicado.
- `herramientas/prueba.keystore` es solo para probar. Google Play necesita tu propia llave.
- Para Google Play: formato AAB con compilación Gradle.

Fuente Tiny5: licencia SIL OFL (`fuentes/Tiny5-LICENCIA.txt`).
