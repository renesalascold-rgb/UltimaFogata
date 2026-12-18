# Relevo: servidor para jugar por internet

Une a los jugadores por un código de sala de 4 letras y pasa los paquetes entre el
anfitrión y los demás. No sabe nada del juego: el anfitrión sigue decidiendo todo.
El lado del juego está en `scripts/par_relevo.gd`.

## Subirlo gratis a Render

1. Entra a <https://render.com> con tu cuenta de GitHub.
2. **New > Blueprint** y elige el repo `UltimaFogata`. Render lee `render.yaml`.
3. Cuando termine, copia la dirección que te da, por ejemplo
   `https://ultimafogata-relevo.onrender.com`.
4. Si es distinta, cámbiala en `scripts/red.gd` (`SERVIDOR`), con `wss://` en vez de `https://`.

En el plan gratis el servidor se duerme tras 15 minutos sin nadie y tarda cerca de un minuto
en despertar. El juego ya lo espera y reintenta solo.

## Probarlo en tu compu

    cd servidor
    npm install
    npm test                     # prueba del relevo sin Godot
    npm start                    # lo abre en ws://127.0.0.1:8080

Y el juego contra ese servidor: `godot -- servidor=ws://127.0.0.1:8080`.
Prueba completa con varios juegos: `ONLINE=1 bash pruebas/lan.sh`.
