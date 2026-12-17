# Servidor de Última Fogata

Junta a los jugadores por internet con un código de cinco letras. No guarda nada y no sabe nada del juego: solo pasa
mensajes entre el anfitrión y los demás. Corre en Cloudflare Workers.

[![Deploy to Cloudflare](https://deploy.workers.cloudflare.com/button)](https://deploy.workers.cloudflare.com/?url=https://github.com/renesalascold-rgb/UltimaFogata/tree/main/servidor)

## Publicarlo
1. Toca el botón de arriba y entra a Cloudflare (con el plan gratis, Workers Free, es suficiente).
2. Conecta tu GitHub, deja los nombres como vienen y toca Deploy. Cloudflare crea un repositorio aparte con esta carpeta.
3. Al terminar da una dirección como `ultima-fogata.tucuenta.workers.dev`. Ábrela: debe decir "el servidor está listo".
4. Pon esa dirección en `SERVIDOR`, en `scripts/red.gd`, y compila. Mientras tanto, el juego la pide la primera vez.

Desde una computadora, sin el botón: `cd servidor && npm install && npx wrangler deploy`.

## Cuánto aguanta gratis
100,000 solicitudes al día; 20 mensajes cuentan como una. Cada jugador manda hasta 25 mensajes por segundo: son unas
5 horas diarias de juego con cuatro personas, u 11 con dos. Si se acaba, deja de funcionar hasta el día siguiente
(6 p. m. en la Ciudad de México); en el plan gratis no cobra.

## Probarlo
    npm install
    npm run dev          # lo deja en http://127.0.0.1:8787
    npm run prueba       # en otra terminal

Con el juego completo, desde la carpeta principal: `VIA=servidor bash pruebas/lan.sh`. `RETRASO=80` simula una conexión lenta.
