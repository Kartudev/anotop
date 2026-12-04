import { env } from "cloudflare:test";
import { exports } from "cloudflare:workers";
import { describe, it, expect } from "vitest";
import { generateCode, normalizeCode, hashCode, PREFIXES, ALPHABET } from "../src/code.js";
import { MAX_BYTES, WRITES_PER_WINDOW } from "../src/api.js";

const BASE = "https://jugar.anotop.app";
let ipN = 0;
// Cada prueba usa su propia IP para no chocar con el límite por IP.
function call(method, path, body, ip) {
  const headers = { "cf-connecting-ip": ip || `10.0.0.${++ipN % 250}` };
  let payload;
  if (body !== undefined) {
    headers["content-type"] = "application/json";
    payload = typeof body === "string" ? body : JSON.stringify(body);
  }
  return exports.default.fetch(new Request(BASE + path, { method, headers, body: payload }));
}

async function newSave(data) {
  const res = await call("POST", "/api/save/new", data === undefined ? undefined : { data });
  expect(res.status).toBe(201);
  return res.json();
}

describe("códigos", () => {
  it("tienen el formato PALABRA-XXXX-XXXX-XXXX y >= 60 bits", () => {
    const bits = Math.log2(PREFIXES.length) + 12 * Math.log2(ALPHABET.length);
    expect(bits).toBeGreaterThanOrEqual(60);
    expect(ALPHABET).not.toMatch(/[01ILOU]/);
    const seen = new Set();
    for (let i = 0; i < 200; i++) {
      const c = generateCode();
      expect(c).toMatch(/^[A-Z]+-[2-9A-HJKMNP-TV-Z]{4}-[2-9A-HJKMNP-TV-Z]{4}-[2-9A-HJKMNP-TV-Z]{4}$/);
      expect(PREFIXES).toContain(c.split("-")[0]);
      seen.add(c);
    }
    expect(seen.size).toBe(200);
  });

  it("se normalizan (minúsculas, espacios, sin guiones) y se rechazan los malos", () => {
    expect(normalizeCode("perro-7k2f-9qxm-4htr")).toBe("PERRO-7K2F-9QXM-4HTR");
    expect(normalizeCode(" Perro 7K2F 9QXM 4HTR ")).toBe("PERRO-7K2F-9QXM-4HTR");
    expect(normalizeCode("PERRO7K2F9QXM4HTR")).toBe("PERRO-7K2F-9QXM-4HTR");
    expect(normalizeCode("PERRO-7K2F-9QXM")).toBeNull(); // corto
    expect(normalizeCode("PERRO-7K2F-9QXM-4HT0")).toBeNull(); // 0 no está en el alfabeto
    expect(normalizeCode("GATO-7K2F-9QXM-4HTR")).toBeNull(); // prefijo desconocido
    expect(normalizeCode(42)).toBeNull();
  });

  it("el hash es SHA-256 en hex", async () => {
    const h = await hashCode("PERRO-7K2F-9QXM-4HTR");
    expect(h).toMatch(/^[0-9a-f]{64}$/);
    expect(await hashCode("PERRO-7K2F-9QXM-4HTR")).toBe(h);
  });
});

describe("API", () => {
  it("crea, lee y escribe un guardado", async () => {
    const { code, version } = await newSave({ v: 1, files: { progreso: { cartera: { comisiones: 3 } } } });
    expect(version).toBe(1);
    let res = await call("GET", `/api/save/${code}`);
    expect(res.status).toBe(200);
    expect(res.headers.get("cache-control")).toBe("no-store");
    let body = await res.json();
    expect(body.version).toBe(1);
    expect(body.data.files.progreso.cartera.comisiones).toBe(3);

    res = await call("PUT", `/api/save/${code}`, { version: 1, data: { v: 1, files: { x: 1 } } });
    expect(res.status).toBe(200);
    expect((await res.json()).version).toBe(2);
    // el código también vale en minúsculas y sin guiones
    res = await call("GET", `/api/save/${code.toLowerCase().replaceAll("-", "")}`);
    body = await res.json();
    expect(body.version).toBe(2);
    expect(body.data.files.x).toBe(1);
  });

  it("sin cuerpo crea un guardado vacío", async () => {
    const { code } = await newSave();
    const body = await (await call("GET", `/api/save/${code}`)).json();
    expect(body.data).toEqual({ v: 1 });
  });

  it("en D1 solo está el hash del código", async () => {
    const { code } = await newSave({ v: 1, files: {} });
    const rows = await env.SAVES.prepare("SELECT * FROM saves").all();
    const dump = JSON.stringify(rows.results);
    expect(dump).not.toContain(code);
    const hash = await hashCode(code);
    expect(rows.results.some((r) => r.code_hash === hash)).toBe(true);
    const cols = Object.keys(rows.results[0]);
    expect(cols.sort()).toEqual(["code_hash", "created_at", "data", "updated_at", "version", "win_count", "win_start"].sort());
  });

  it("concurrencia: una versión vieja devuelve 409 con lo actual", async () => {
    const { code } = await newSave({ v: 1, n: 0 });
    expect((await call("PUT", `/api/save/${code}`, { version: 1, data: { v: 1, n: 1 } })).status).toBe(200);
    const res = await call("PUT", `/api/save/${code}`, { version: 1, data: { v: 1, n: 99 } });
    expect(res.status).toBe(409);
    const body = await res.json();
    expect(body.version).toBe(2);
    expect(body.data.n).toBe(1);
  });

  it("códigos desconocidos o mal formados", async () => {
    expect((await call("GET", "/api/save/PERRO-2222-3333-4444")).status).toBe(404);
    expect((await call("PUT", "/api/save/PERRO-2222-3333-4444", { version: 1, data: { v: 1 } })).status).toBe(404);
    expect((await call("GET", "/api/save/hola")).status).toBe(400);
    expect((await call("GET", "/api/otra")).status).toBe(404);
    expect((await call("DELETE", "/api/save/PERRO-2222-3333-4444")).status).toBe(405);
    expect((await call("GET", "/api/save/new")).status).toBe(405);
  });

  it("valida el JSON y el tamaño", async () => {
    const { code } = await newSave({ v: 1 });
    expect((await call("PUT", `/api/save/${code}`, "{no es json")).status).toBe(400);
    expect((await call("PUT", `/api/save/${code}`, { data: { v: 1 } })).status).toBe(400); // sin version
    expect((await call("PUT", `/api/save/${code}`, { version: 1, data: [1, 2] })).status).toBe(400);
    expect((await call("PUT", `/api/save/${code}`, { version: 1, data: { sin: "v" } })).status).toBe(400);
    expect((await call("POST", "/api/save/new", { data: "texto" })).status).toBe(400);
    const big = { v: 1, pad: "x".repeat(MAX_BYTES) };
    const res = await call("PUT", `/api/save/${code}`, { version: 1, data: big });
    expect([400, 413]).toContain(res.status);
    const huge = { v: 1, pad: "x".repeat(MAX_BYTES * 2) };
    expect((await call("POST", "/api/save/new", { data: huge })).status).toBe(413);
    let deep = { v: 1 };
    for (let i = 0; i < 30; i++) deep = { v: 1, d: deep };
    expect((await call("PUT", `/api/save/${code}`, { version: 1, data: deep })).status).toBe(400);
    // lo de dentro de 64 KB sí entra
    const ok = await call("PUT", `/api/save/${code}`, { version: 1, data: { v: 1, pad: "x".repeat(MAX_BYTES - 100) } });
    expect(ok.status).toBe(200);
  });

  it("limita las escrituras por código", async () => {
    const { code } = await newSave({ v: 1 });
    let version = 1;
    let limited = 0;
    for (let i = 0; i < WRITES_PER_WINDOW + 3; i++) {
      const res = await call("PUT", `/api/save/${code}`, { version, data: { v: 1, i } });
      if (res.status === 429) limited++;
      else version = (await res.json()).version;
    }
    expect(limited).toBeGreaterThan(0);
  });

  it("limita las peticiones por IP (sin guardarla)", async () => {
    let limited = false;
    for (let i = 0; i < 80 && !limited; i++) {
      const res = await call("GET", "/api/save/PERRO-2222-3333-4444", undefined, "203.0.113.7");
      if (res.status === 429) limited = true;
    }
    expect(limited).toBe(true);
    // otra IP sigue pudiendo
    expect((await call("GET", "/api/save/PERRO-2222-3333-4444", undefined, "203.0.113.8")).status).toBe(404);
  });

  it("lo que no es /api va a los assets", async () => {
    const res = await call("GET", "/no-existe.txt");
    expect(res.headers.get("content-type") || "").not.toContain("application/json");
  });
});
