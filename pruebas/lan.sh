#!/bin/bash
# Abre varios juegos conectados entre sí. Uso: bash pruebas/lan.sh [carpeta para capturas]
# Con ONLINE=1 se conectan por internet a través del relevo (servidor/), que se abre aquí mismo.
cd "$(dirname "$0")/.."
uno() { # cada juego con su propia carpeta de datos
	mkdir -p "$T/$1"
	local v="--headless"; [ -n "$FOTOS" ] && v="--rendering-driver opengl3 --resolution 1600x720"
	XDG_DATA_HOME="$T/$1" timeout 260 ${FOTOS:+xvfb-run -a} godot $v --audio-driver Dummy res://pruebas/lan.tscn -- rol=$1 ${FOTOS:+fotos=$FOTOS} ${ONLINE:+online=1 servidor=ws://127.0.0.1:8090} > "$T/$1.log" 2>&1
}
if [ "$1" = uno ]; then uno "$2"; exit; fi
export T=$(mktemp -d) FOTOS=$1
if [ -n "$ONLINE" ]; then
	export ONLINE
	(cd servidor && npm install --silent --no-audit --no-fund)
	PORT=8090 node servidor/relevo.js > "$T/relevo.log" 2>&1 &
	RELEVO=$!
	sleep 1
fi
uno ana & uno beto &
uno anfitrion
sleep 2
cat "$T/anfitrion.log"; grep -hE '^\[|ERROR' "$T"/{ana,beto,cris,dora}.log
[ -n "$RELEVO" ] && kill $RELEVO
echo "Registros en $T"
