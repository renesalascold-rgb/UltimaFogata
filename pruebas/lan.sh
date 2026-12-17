#!/bin/bash
# Abre varios juegos conectados entre sí. Uso: bash pruebas/lan.sh [carpeta para capturas]
# Por el servidor intermediario: VIA=servidor bash pruebas/lan.sh (antes, en servidor/: npm install)
# RETRASO=70 simula una conexión lenta: milisegundos que tarda cada mensaje en llegar.
cd "$(dirname "$0")/.."
uno() { # cada juego con su propia carpeta de datos
	mkdir -p "$T/$1"
	local v="--headless"; [ -n "$FOTOS" ] && v="--rendering-driver opengl3 --resolution 1600x720"
	XDG_DATA_HOME="$T/$1" timeout 260 ${FOTOS:+xvfb-run -a} godot $v --audio-driver Dummy res://pruebas/lan.tscn -- rol=$1 ${VIA:+via=$VIA} ${RETRASO:+retraso=$RETRASO} ${FOTOS:+fotos=$FOTOS} > "$T/$1.log" 2>&1
}
if [ "$1" = uno ]; then uno "$2"; exit; fi
export T=$(mktemp -d) FOTOS=$1
if [ -n "$VIA" ]; then
	export SERVIDOR=${SERVIDOR:-http://127.0.0.1:8787}
	if ! curl -s "$SERVIDOR" > /dev/null; then
		(cd servidor && exec npx wrangler dev --port 8787 --ip 127.0.0.1) > "$T/servidor.log" 2>&1 &
		PID_SERVIDOR=$!
		for i in $(seq 40); do curl -s "$SERVIDOR" > /dev/null && break; sleep 1; done
	fi
fi
uno ana & uno beto &
uno anfitrion
sleep 2
cat "$T/anfitrion.log"; grep -hE '^\[|ERROR' "$T"/{ana,beto,cris,dora}.log
[ -n "$PID_SERVIDOR" ] && kill $PID_SERVIDOR 2> /dev/null
echo "Registros en $T"
