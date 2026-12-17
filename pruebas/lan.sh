#!/bin/bash
# Abre varios juegos conectados entre sí. Uso: bash pruebas/lan.sh [carpeta para capturas]
cd "$(dirname "$0")/.."
uno() { # cada juego con su propia carpeta de datos
	mkdir -p "$T/$1"
	local v="--headless"; [ -n "$FOTOS" ] && v="--rendering-driver opengl3 --resolution 1600x720"
	XDG_DATA_HOME="$T/$1" timeout 200 ${FOTOS:+xvfb-run -a} godot $v --audio-driver Dummy res://pruebas/lan.tscn -- rol=$1 ${FOTOS:+fotos=$FOTOS} > "$T/$1.log" 2>&1
}
if [ "$1" = uno ]; then uno "$2"; exit; fi
export T=$(mktemp -d) FOTOS=$1
uno ana & uno beto &
uno anfitrion
sleep 2
cat "$T/anfitrion.log"; grep -hE '^\[|ERROR' "$T"/{ana,beto,cris,dora}.log
echo "Registros en $T"
