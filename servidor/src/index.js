// Servidor intermediario de Última Fogata. No sabe nada del juego: junta al anfitrión con los
// demás por medio de un código y pasa los mensajes de un lado a otro. No guarda nada.
//
// Mensaje del juego (binario, little endian), uno o varios registros seguidos:
//   [u8 cuántos destinos][i32 destino]...[u32 largo][datos]
// Mensaje que recibe el juego:
//   [i32 quién lo manda][u32 largo][datos]
// Un mensaje vacío solo avisa que la conexión sigue viva.

import { DurableObject } from "cloudflare:workers";

const LETRAS = "23456789ABCDEFGHJKMNPQRSTUVWXYZ"; // Sin 0/O ni 1/I/L
const LARGO_CODIGO = 5;
const MAXIMO = 8; // Conexiones por sala. El juego admite 4; las demás son para avisar que está llena
const MAXIMO_BYTES = 512 * 1024;
const MAXIMO_POR_SEGUNDO = 150; // El juego manda 25
const SILENCIO = 30000; // Sin noticias en este tiempo, se da por perdido

// Motivos de cierre: el juego los traduce (scripts/enlace.gd)
const NO_EXISTE = 4004, LLENA = 4003, CERRADA = 4001, FUERA = 4002, ABUSO = 4008, SIN_SENAL = 4009;

export default {
  async fetch(peticion, env) {
    const url = new URL(peticion.url);
    const partes = url.pathname.split("/").filter(Boolean);
    if (peticion.headers.get("Upgrade")?.toLowerCase() !== "websocket") {
      return new Response(partes.length ? "No hay nada aquí" : "Última Fogata: el servidor está listo.", {
        status: partes.length ? 404 : 200, headers: { "content-type": "text/plain; charset=utf-8" },
      });
    }
    if (partes[0] === "crear" && partes.length === 1) {
      for (let i = 0; i < 6; i++) {
        const codigo = nuevoCodigo();
        const r = await entrar(env, peticion, codigo, "anfitrion");
        if (r.status !== 409) return r; // 409: ese código ya está en uso
      }
      return new Response("No se pudo crear la sala", { status: 503 });
    }
    if (partes[0] === "sala" && partes.length === 2) {
      const codigo = partes[1].toUpperCase();
      if (codigo.length !== LARGO_CODIGO || [...codigo].some((c) => !LETRAS.includes(c))) return rechazar(NO_EXISTE);
      return entrar(env, peticion, codigo, "invitado");
    }
    return new Response("No hay nada aquí", { status: 404 });
  },
};

function nuevoCodigo() {
  const azar = crypto.getRandomValues(new Uint32Array(LARGO_CODIGO));
  return [...azar].map((n) => LETRAS[n % LETRAS.length]).join("");
}

function entrar(env, peticion, codigo, papel) {
  const url = new URL(peticion.url);
  url.pathname = `/${papel}/${codigo}`;
  return env.SALA.get(env.SALA.idFromName(codigo)).fetch(new Request(url, peticion));
}

// Acepta y cierra enseguida: así el juego recibe el motivo.
function rechazar(motivo) {
  const [fuera, dentro] = Object.values(new WebSocketPair());
  dentro.accept();
  dentro.close(motivo, "");
  return new Response(null, { status: 101, webSocket: fuera });
}

export class Sala extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.gente = new Map(); // id → { ws, visto, segundo, cuenta }
    this.revisado = Date.now();
    // Si la sala estuvo dormida, se arma otra vez con las conexiones que siguen abiertas.
    for (const ws of ctx.getWebSockets()) {
      const id = ws.deserializeAttachment()?.id;
      if (id && ws.readyState === WebSocket.OPEN) this.gente.set(id, this.ficha(ws));
    }
  }

  ficha(ws) {
    return { ws, visto: Date.now(), segundo: 0, cuenta: 0 };
  }

  async fetch(peticion) {
    const [papel, codigo] = new URL(peticion.url).pathname.split("/").filter(Boolean);
    let id = 1;
    if (papel === "anfitrion") {
      if (this.gente.size > 0) return new Response("ocupada", { status: 409 });
    } else {
      if (!this.gente.has(1)) return rechazar(NO_EXISTE);
      if (this.gente.size >= MAXIMO) return rechazar(LLENA);
      do id = crypto.getRandomValues(new Uint32Array(1))[0] & 0x7fffffff; while (id < 2 || this.gente.has(id));
    }
    const [fuera, dentro] = Object.values(new WebSocketPair());
    this.ctx.acceptWebSocket(dentro);
    dentro.serializeAttachment({ id });
    this.gente.set(id, this.ficha(dentro));
    this.decir(id, { t: "dentro", id, codigo });
    if (id !== 1) this.decir(1, { t: "entra", id });
    return new Response(null, { status: 101, webSocket: fuera });
  }

  webSocketMessage(ws, mensaje) {
    const de = ws.deserializeAttachment()?.id;
    const yo = this.gente.get(de);
    if (!yo || yo.ws !== ws) return;
    const ahora = Date.now();
    yo.visto = ahora;
    const segundo = Math.floor(ahora / 1000);
    if (segundo !== yo.segundo) { yo.segundo = segundo; yo.cuenta = 0; }
    if (++yo.cuenta > MAXIMO_POR_SEGUNDO) return this.sacar(de, ABUSO);
    if (ahora - this.revisado > 5000) this.revisar(ahora);
    if (typeof mensaje === "string") {
      if (de !== 1 || mensaje.length > 200) return;
      let orden;
      try { orden = JSON.parse(mensaje); } catch { return; }
      if (orden?.t === "saca" && orden.id !== 1) this.sacar(orden.id, FUERA);
      return;
    }
    if (mensaje.byteLength > MAXIMO_BYTES) return this.sacar(de, ABUSO);
    this.repartir(de, mensaje);
  }

  // Junta en un solo mensaje todo lo que va para la misma persona.
  repartir(de, mensaje) {
    const vista = new DataView(mensaje);
    const fin = mensaje.byteLength;
    const sobres = new Map(); // destino → { total, partes }
    let p = 0;
    while (p < fin) {
      const n = vista.getUint8(p);
      const datos = p + 1 + n * 4 + 4;
      if (n === 0 || datos > fin) break;
      const largo = vista.getUint32(datos - 4, true);
      if (datos + largo > fin) break;
      for (let i = 0; i < n; i++) {
        const a = vista.getInt32(p + 1 + i * 4, true);
        // Los invitados solo le hablan al anfitrión.
        if (a === de || (de !== 1 && a !== 1) || !this.gente.has(a)) continue;
        let s = sobres.get(a);
        if (!s) sobres.set(a, (s = { total: 0, partes: [] }));
        s.total += 8 + largo;
        s.partes.push([datos, largo]);
      }
      p = datos + largo;
    }
    const origen = new Uint8Array(mensaje);
    for (const [a, s] of sobres) {
      const sale = new Uint8Array(s.total);
      const v = new DataView(sale.buffer);
      let q = 0;
      for (const [desde, largo] of s.partes) {
        v.setInt32(q, de, true);
        v.setUint32(q + 4, largo, true);
        sale.set(origen.subarray(desde, desde + largo), q + 8);
        q += 8 + largo;
      }
      this.mandar(a, sale.buffer);
    }
  }

  webSocketClose(ws) { this.seFue(ws); }
  webSocketError(ws) { this.seFue(ws); }

  seFue(ws) {
    try { ws.close(1000, ""); } catch { /* ya estaba cerrada */ }
    const id = ws.deserializeAttachment()?.id;
    if (this.gente.get(id)?.ws === ws) this.olvidar(id); // Si lo sacaron, ya se avisó
  }

  olvidar(id) {
    this.gente.delete(id);
    if (id !== 1) return this.decir(1, { t: "sale", id });
    // Sin anfitrión no hay partida.
    for (const otro of [...this.gente.keys()]) this.sacar(otro, CERRADA);
  }

  sacar(id, motivo) {
    const x = this.gente.get(id);
    if (!x) return;
    try { x.ws.close(motivo, ""); } catch (e) { console.log("no cerró", id, motivo, String(e)); }
    this.olvidar(id);
  }

  revisar(ahora) {
    this.revisado = ahora;
    for (const [id, x] of [...this.gente]) if (ahora - x.visto > SILENCIO) this.sacar(id, SIN_SENAL);
  }

  decir(id, objeto) { this.mandar(id, JSON.stringify(objeto)); }

  mandar(id, que) {
    try { this.gente.get(id)?.ws.send(que); } catch { /* se está cerrando: webSocketClose se encarga */ }
  }
}
