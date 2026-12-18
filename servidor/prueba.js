// Prueba del relevo sin Godot: un anfitrión y dos clientes falsos. Uso: npm test
'use strict';
process.env.PORT = process.env.PORT || '8099';
const WebSocket = require('ws');
const { web, wss } = require('./relevo');

const URL = `ws://127.0.0.1:${process.env.PORT}`;
let fallos = 0;
const ok = (c, n) => { console.log((c ? '  bien   ' : '  FALLA  ') + n); if (!c) fallos++; };

function abrir() {
  return new Promise((listo, mal) => {
    const ws = new WebSocket(URL);
    ws.cola = [];
    ws.esperando = [];
    ws.on('message', (d, bin) => {
      const m = bin ? { bin: Buffer.from(d) } : JSON.parse(d.toString());
      const i = ws.esperando.findIndex((e) => e.f(m));
      if (i >= 0) ws.esperando.splice(i, 1)[0].listo(m); else ws.cola.push(m);
    });
    ws.on('open', () => listo(ws));
    ws.on('error', mal);
  });
}

// Espera un mensaje que cumpla f (o null si no llega a tiempo).
function recibir(ws, f, ms = 2000) {
  const i = ws.cola.findIndex(f);
  if (i >= 0) return Promise.resolve(ws.cola.splice(i, 1)[0]);
  return new Promise((listo) => {
    const e = { f, listo };
    ws.esperando.push(e);
    setTimeout(() => { const j = ws.esperando.indexOf(e); if (j >= 0) { ws.esperando.splice(j, 1); listo(null); } }, ms);
  });
}

// [id int32][canal 1][modo 2][datos]
function paquete(id, texto) {
  const b = Buffer.concat([Buffer.alloc(6), Buffer.from(texto)]);
  b.writeInt32LE(id, 0);
  b[4] = 1;
  b[5] = 2;
  return b;
}
const enviar = (ws, m) => ws.send(JSON.stringify(m));
const cerrado = (ws) => new Promise((listo) => (ws.readyState === ws.CLOSED ? listo() : ws.on('close', (c, r) => listo(r.toString()))));

(async () => {
  await new Promise((r) => setTimeout(r, 200));
  const a = await abrir();
  enviar(a, { t: 'crear', juego: 'ultima-fogata', version: 3, nombre: 'René' });
  const sala = await recibir(a, (m) => m.t === 'sala');
  ok(sala && /^[A-Z2-9]{4}$/.test(sala.codigo), `el anfitrión abre la sala ${sala && sala.codigo}`);
  enviar(a, { t: 'info', nombre: 'René', version: 3, jugadores: 1, dia: 2 });

  const v = await abrir();
  enviar(v, { t: 'listar', juego: 'ultima-fogata' });
  const lista = await recibir(v, (m) => m.t === 'salas');
  ok(lista && lista.lista.some((s) => s.codigo === sala.codigo && s.nombre === 'René' && s.dia === 2), 'la sala sale en la lista');
  v.close();

  const b = await abrir();
  enviar(b, { t: 'unirse', juego: 'ultima-fogata', codigo: sala.codigo.toLowerCase() });
  const entra = await recibir(a, (m) => m.t === 'entra');
  const dentro = await recibir(b, (m) => m.t === 'dentro');
  ok(entra && dentro && entra.id === dentro.id && dentro.id > 1, 'el cliente entra y el anfitrión se entera');
  const idB = dentro.id;

  b.send(paquete(1, 'hola anfitrión'));
  let p = await recibir(a, (m) => m.bin);
  ok(p && p.bin.readInt32LE(0) === idB && p.bin[4] === 1 && p.bin[5] === 2 && p.bin.slice(6).toString() === 'hola anfitrión', 'del cliente al anfitrión, con quién lo mandó');

  a.send(paquete(idB, 'hola cliente'));
  p = await recibir(b, (m) => m.bin);
  ok(p && p.bin.readInt32LE(0) === 1 && p.bin.slice(6).toString() === 'hola cliente', 'del anfitrión al cliente');

  const c = await abrir();
  enviar(c, { t: 'unirse', juego: 'ultima-fogata', codigo: sala.codigo });
  const idC = (await recibir(c, (m) => m.t === 'dentro')).id;
  await recibir(a, (m) => m.t === 'entra');
  a.send(paquete(-idB, 'a todos menos B'));
  ok(!!(await recibir(c, (m) => m.bin)), 'a todos menos uno: le llega a C');
  ok(!(await recibir(b, (m) => m.bin, 400)), 'a todos menos uno: a B no');

  const grande = 'x'.repeat(2 * 1024 * 1024);
  a.send(paquete(idC, grande));
  p = await recibir(c, (m) => m.bin, 4000);
  ok(p && p.bin.length === grande.length + 6, 'pasa un paquete de 2 MB (copia de la partida)');

  const n = await abrir();
  enviar(n, { t: 'unirse', juego: 'ultima-fogata', codigo: 'ZZZZ' });
  const e = await recibir(n, (m) => m.t === 'error');
  ok(e && e.motivo.includes('código'), 'código que no existe: avisa');

  enviar(a, { t: 'echar', id: idC });
  ok((await cerrado(c)) === 'Saliste de la sala', 'el anfitrión puede sacar a alguien');
  const sale = await recibir(a, (m) => m.t === 'sale');
  ok(sale && sale.id === idC, 'el anfitrión se entera de que salió');

  a.close();
  ok((await cerrado(b)) === 'Se cerró la sala', 'si el anfitrión se va, se cierra la sala');

  const w = await abrir();
  enviar(w, { t: 'listar', juego: 'ultima-fogata' });
  ok((await recibir(w, (m) => m.t === 'salas')).lista.length === 0, 'la sala ya no sale en la lista');
  w.close();

  console.log(`\nFallos: ${fallos}`);
  wss.close();
  web.close();
  process.exit(fallos ? 1 : 0);
})();
