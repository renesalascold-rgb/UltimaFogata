// Prueba el servidor sin el juego. Uso: node pruebas/prueba.mjs [ws://127.0.0.1:8787]
const BASE = process.argv[2] || "ws://127.0.0.1:8787";
let fallos = 0;
const ok = (c, n) => { console.log((c ? "  bien   " : "  FALLA  ") + n); if (!c) fallos++; };
const espera = (ms) => new Promise((r) => setTimeout(r, ms));

function abrir(ruta) {
  const ws = new WebSocket(BASE + ruta);
  ws.binaryType = "arraybuffer";
  const c = { ws, textos: [], datos: [], codigoCierre: 0 };
  ws.onmessage = (e) => typeof e.data === "string" ? c.textos.push(JSON.parse(e.data)) : c.datos.push(...leer(e.data));
  ws.onclose = (e) => { c.codigoCierre = e.code; };
  ws.onerror = () => {};
  return c;
}
function leer(b) {
  const v = new DataView(b), res = [];
  for (let p = 0; p < b.byteLength;) { const n = v.getUint32(p + 4, true); res.push([v.getInt32(p, true), Buffer.from(b, p + 8, n).toString()]); p += 8 + n; }
  return res;
}
function registro(destinos, texto) {
  const t = Buffer.from(texto), b = Buffer.alloc(5 + destinos.length * 4 + t.length);
  b.writeUInt8(destinos.length, 0); destinos.forEach((d, i) => b.writeInt32LE(d, 1 + i * 4));
  b.writeUInt32LE(t.length, 1 + destinos.length * 4); t.copy(b, 5 + destinos.length * 4);
  return b;
}
async function hasta(f, ms = 5000) { const t = Date.now(); while (!f()) { if (Date.now() - t > ms) return false; await espera(10); } return true; }

const salud = await fetch(BASE.replace("ws", "http") + "/");
ok(salud.status === 200 && (await salud.text()).includes("listo"), "la página principal contesta");
const a = abrir("/crear");
ok(await hasta(() => a.textos.length), "el anfitrión abre una sala");
const codigo = a.textos[0].codigo;
ok(a.textos[0].id === 1 && /^[2-9A-HJKMNP-Z]{5}$/.test(codigo), `con código ${codigo}`);
const x = abrir("/sala/22222"), mal = abrir("/sala/O0O0O");
ok(await hasta(() => x.codigoCierre && mal.codigoCierre) && x.codigoCierre === 4004 && mal.codigoCierre === 4004, "un código que no existe se rechaza con su motivo");
const b = abrir("/sala/" + codigo.toLowerCase()), c = abrir("/sala/" + codigo);
ok(await hasta(() => b.textos.length && c.textos.length && a.textos.length === 3), "entran dos y el anfitrión se entera");
const idB = b.textos[0].id, idC = c.textos[0].id;
a.ws.send(Buffer.concat([registro([idB, idC], "para los dos"), registro([idC], "solo C")]));
ok(await hasta(() => b.datos.length === 1 && c.datos.length === 2) && c.datos[1][1] === "solo C" && b.datos[0][0] === 1, "reparte a quien toca, en orden y con remitente");
b.ws.send(Buffer.concat([registro([idC], "espía"), registro([1], "hola")]));
ok(await hasta(() => a.datos.length) && a.datos[0][0] === idB && a.datos[0][1] === "hola", "el invitado le habla al anfitrión");
await espera(150);
ok(c.datos.length === 2, "pero no a otro invitado");
b.ws.send(Buffer.from([9, 1, 2, 3])); b.ws.send(Buffer.from([1, 1, 0, 0, 0, 255, 255, 255, 255, 7])); b.ws.send(""); b.ws.send("{mal"); b.ws.send('{"t":"saca","id":' + idC + "}"); b.ws.send(new Uint8Array(0));
await espera(200);
ok(a.datos.length === 1 && b.ws.readyState === 1 && c.ws.readyState === 1, "la basura se ignora y un invitado no puede sacar a nadie");
const grande = "x".repeat(200000);
a.ws.send(registro([idB], grande));
ok(await hasta(() => b.datos.length === 2) && b.datos[1][1].length === 200000, "pasa un mensaje de 200 KB");
c.ws.send(new Uint8Array(0)); await espera(50);
a.ws.send(JSON.stringify({ t: "saca", id: idC }));
ok(await hasta(() => c.codigoCierre && a.textos.at(-1).t === "sale") && c.codigoCierre === 4002, "el anfitrión saca a uno");
const mas = []; for (let i = 0; i < 7; i++) { mas.push(abrir("/sala/" + codigo)); await hasta(() => mas[i].textos.length || mas[i].codigoCierre); }
ok(mas[6].codigoCierre === 4003 && mas[5].textos.length === 1, "la novena conexión no cabe");
for (let i = 0; i < 400; i++) mas[0].ws.send(registro([1], "inundar"));
ok(await hasta(() => mas[0].codigoCierre) && mas[0].codigoCierre === 4008, "a quien inunda se le corta");
ok(b.ws.readyState === 1, "los demás siguen");
a.ws.close();
ok(await hasta(() => b.codigoCierre) && b.codigoCierre === 4001, "si se va el anfitrión, se cierra la sala");
await espera(200);
const otra = abrir("/sala/" + codigo);
ok(await hasta(() => otra.codigoCierre) && otra.codigoCierre === 4004, "y su código deja de servir");
console.log("\nFallos: " + fallos);
process.exit(fallos ? 1 : 0);
