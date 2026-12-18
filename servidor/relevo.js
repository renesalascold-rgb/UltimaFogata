// Servidor intermediario (relevo) de Última Fogata para jugar por internet.
// No sabe nada del juego: une a los jugadores por código de sala y pasa los
// paquetes entre el anfitrión (id 1) y los demás. El anfitrión decide todo.
// El otro lado está en scripts/par_relevo.gd.
//
// Paquete binario: [id int32][canal u8][modo u8][datos]. Al llegar, id es el
// destino; al reenviarlo, el relevo pone ahí quién lo mandó.
// Avisos en texto JSON: crear, unirse, listar, info, echar → sala, dentro,
// entra, sale, salas, error.

'use strict';
const http = require('http');
const crypto = require('crypto');
const { WebSocketServer } = require('ws');

const PUERTO = Number(process.env.PORT) || 8080;
const JUEGO = 'ultima-fogata';
const MAX_PAQUETE = 4 * 1024 * 1024; // La copia de la partida para quien llega tarde
const MAX_POR_SALA = 8; // El anfitrión avisa "sala llena" a partir de 4
const MAX_SALAS = 300;
const MAX_CONEXIONES = 1500;
const MAX_MENSAJES_SEG = 600;
const LETRAS = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // Sin O/0 ni I/1
const LARGO_CODIGO = 4;

/** codigo → { codigo, anfitrion, clientes: Map(id → ws), info, creada } */
const salas = new Map();

const web = http.createServer((req, res) => {
  // Render revisa aquí que el servidor esté vivo.
  res.writeHead(200, { 'Content-Type': 'text/plain; charset=utf-8' });
  res.end(`Relevo de Última Fogata: ${salas.size} salas abiertas\n`);
});
const wss = new WebSocketServer({ server: web, maxPayload: MAX_PAQUETE + 6 });

function mandar(ws, aviso) {
  if (ws && ws.readyState === ws.OPEN) ws.send(JSON.stringify(aviso));
}

function cortar(ws, motivo) {
  mandar(ws, { t: 'error', motivo });
  ws.close(4000, motivo);
}

function nuevoCodigo() {
  for (let intento = 0; intento < 50; intento++) {
    let c = '';
    for (let i = 0; i < LARGO_CODIGO; i++) c += LETRAS[crypto.randomInt(LETRAS.length)];
    if (!salas.has(c)) return c;
  }
  return null;
}

function nuevoId(sala) {
  let id;
  do id = crypto.randomInt(2, 2 ** 31 - 1); while (sala.clientes.has(id));
  return id;
}

function texto(v, largo) {
  return String(v ?? '').replace(/[\u0000-\u001f]/g, '').slice(0, largo);
}

function entero(v, min, max) {
  const n = Math.trunc(Number(v));
  return Number.isFinite(n) ? Math.min(max, Math.max(min, n)) : min;
}

function aviso(ws, m) {
  switch (m.t) {
    case 'crear': {
      if (ws.sala || m.juego !== JUEGO) return;
      if (salas.size >= MAX_SALAS) return cortar(ws, 'El servidor está lleno, intenta en un rato');
      const codigo = nuevoCodigo();
      if (!codigo) return cortar(ws, 'No se pudo abrir la sala, intenta otra vez');
      salas.set(codigo, {
        codigo,
        anfitrion: ws,
        clientes: new Map(),
        info: { nombre: texto(m.nombre, 12), version: entero(m.version, 0, 1e6), jugadores: 1, dia: 0 },
        creada: Date.now(),
      });
      ws.sala = codigo;
      ws.rol = 'anfitrion';
      return mandar(ws, { t: 'sala', codigo });
    }
    case 'unirse': {
      if (ws.sala || m.juego !== JUEGO) return;
      const sala = salas.get(texto(m.codigo, LARGO_CODIGO).toUpperCase());
      if (!sala) return cortar(ws, 'No hay ninguna sala con ese código');
      if (sala.clientes.size >= MAX_POR_SALA) return cortar(ws, 'La sala está llena');
      const id = nuevoId(sala);
      sala.clientes.set(id, ws);
      ws.sala = sala.codigo;
      ws.rol = 'cliente';
      ws.id = id;
      // Primero al anfitrión, para que ya lo conozca cuando lleguen sus paquetes.
      mandar(sala.anfitrion, { t: 'entra', id });
      return mandar(ws, { t: 'dentro', id });
    }
    case 'listar': {
      const lista = [...salas.values()]
        .filter((s) => s.info.jugadores < 4)
        .sort((a, b) => b.creada - a.creada)
        .slice(0, 20)
        .map((s) => ({ codigo: s.codigo, ...s.info }));
      return mandar(ws, { t: 'salas', lista });
    }
    case 'info': {
      const sala = ws.rol === 'anfitrion' && salas.get(ws.sala);
      if (!sala) return;
      sala.info = {
        nombre: texto(m.nombre, 12),
        version: entero(m.version, 0, 1e6),
        jugadores: entero(m.jugadores, 1, MAX_POR_SALA + 1),
        dia: entero(m.dia, 0, 1e6),
      };
      return;
    }
    case 'echar': {
      const sala = ws.rol === 'anfitrion' && salas.get(ws.sala);
      const otro = sala && sala.clientes.get(entero(m.id, 0, 2 ** 31));
      if (otro) otro.close(4001, 'Saliste de la sala');
      return;
    }
  }
}

function pasar(ws, datos) {
  if (datos.length < 6 || !ws.sala) return;
  const sala = salas.get(ws.sala);
  if (!sala) return;
  if (ws.rol === 'cliente') {
    datos.writeInt32LE(ws.id, 0);
    enviar(sala.anfitrion, datos);
    return;
  }
  const destino = datos.readInt32LE(0);
  datos.writeInt32LE(1, 0);
  if (destino > 0) return enviar(sala.clientes.get(destino), datos);
  for (const [id, otro] of sala.clientes) if (id !== -destino) enviar(otro, datos);
}

function enviar(ws, datos) {
  if (!ws || ws.readyState !== ws.OPEN) return;
  // Si alguien no alcanza a recibir (conexión muy lenta), se le corta para no llenar la memoria.
  if (ws.bufferedAmount > 4 * MAX_PAQUETE) return ws.terminate();
  ws.send(datos, { binary: true });
}

function salir(ws) {
  const sala = ws.sala && salas.get(ws.sala);
  if (!sala) return;
  if (ws.rol === 'anfitrion') {
    salas.delete(sala.codigo);
    for (const otro of sala.clientes.values()) otro.close(4002, 'Se cerró la sala');
  } else if (sala.clientes.get(ws.id) === ws) {
    sala.clientes.delete(ws.id);
    mandar(sala.anfitrion, { t: 'sale', id: ws.id });
  }
}

wss.on('connection', (ws) => {
  if (wss.clients.size > MAX_CONEXIONES) return ws.close(1013, 'El servidor está lleno');
  ws.vivo = true;
  ws.cuenta = 0;
  ws.on('pong', () => (ws.vivo = true));
  ws.on('message', (datos, binario) => {
    if (++ws.cuenta > MAX_MENSAJES_SEG) return ws.terminate();
    if (binario) return pasar(ws, datos);
    let m;
    try {
      m = JSON.parse(datos.toString());
    } catch {
      return;
    }
    if (m && typeof m === 'object') aviso(ws, m);
  });
  ws.on('close', () => salir(ws));
  ws.on('error', () => ws.terminate());
});

// Cada segundo se reinicia la cuenta de mensajes; cada 25 s se revisa quién sigue vivo.
setInterval(() => wss.clients.forEach((ws) => (ws.cuenta = 0)), 1000);
setInterval(() => {
  wss.clients.forEach((ws) => {
    if (!ws.vivo) return ws.terminate();
    ws.vivo = false;
    ws.ping();
  });
}, 25000);

web.listen(PUERTO, () => console.log(`Relevo escuchando en el puerto ${PUERTO}`));
module.exports = { web, wss, salas };
