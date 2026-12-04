// Worker anotop-jugar: assets estáticos del juego (./web) + API de guardado en
// la nube bajo /api/*. Detalles y reglas en README.md, «Guardado en la nube».
//
//   POST /api/save/new     -> 201 {code, version, updated_at}   (cuerpo opcional: {data})
//   GET  /api/save/:code   -> 200 {version, updated_at, data} | 404
//   PUT  /api/save/:code   -> 200 {version, updated_at}        cuerpo {version, data}
//                             409 {version, updated_at, data} si `version` no es la actual
//
// En D1 solo va el SHA-256 del código. Las IPs solo se usan en memoria, en el
// limitador de Workers (binding RATE_LIMITER), y nunca se guardan.

import { generateCode, normalizeCode, hashCode } from "./code.js";

export const MAX_BYTES = 64 * 1024;
// Escrituras por código y ventana (además del límite por IP del binding).
export const WRITES_PER_WINDOW = 30;
export const WINDOW_MS = 60_000;

const JSON_HEADERS = {
  "content-type": "application/json; charset=utf-8",
  "cache-control": "no-store",
  // Sin comprimir: el HTTPRequest de Godot en la web recibe el cuerpo ya
  // descomprimido por el navegador pero vería "gzip" y lo intentaría otra vez.
  "content-encoding": "identity",
};

function json(body, status = 200, extra = {}) {
  return new Response(JSON.stringify(body), { status, headers: { ...JSON_HEADERS, ...extra } });
}

export function error(status, code, message) {
  return json({ error: code, message }, status);
}

// Lee el cuerpo con tope de tamaño (sin fiarse de content-length).
async function readBody(request) {
  const len = Number(request.headers.get("content-length") || 0);
  if (len > MAX_BYTES + 1024) return { tooLarge: true };
  const buf = await request.arrayBuffer();
  if (buf.byteLength > MAX_BYTES + 1024) return { tooLarge: true };
  if (buf.byteLength === 0) return { value: undefined };
  try {
    return { value: JSON.parse(new TextDecoder().decode(buf)) };
  } catch {
    return { invalid: true };
  }
}

function isPlainObject(v) {
  return v !== null && typeof v === "object" && !Array.isArray(v);
}

// Validación básica del guardado: objeto JSON con "v" numérico, <= 64 KB
// serializado y sin anidar demasiado.
export function validateData(data) {
  if (!isPlainObject(data)) return "data debe ser un objeto";
  if (typeof data.v !== "number") return "data.v (versión del formato) debe ser un número";
  const text = JSON.stringify(data);
  if (new TextEncoder().encode(text).byteLength > MAX_BYTES) return "guardado demasiado grande";
  const depth = (v, d) => {
    if (d > 16) return false;
    if (v !== null && typeof v === "object") return Object.values(v).every((x) => depth(x, d + 1));
    return true;
  };
  if (!depth(data, 0)) return "guardado demasiado anidado";
  return null;
}

async function rateLimited(request, env, key) {
  if (!env.RATE_LIMITER) return false;
  const ip = request.headers.get("cf-connecting-ip") || "local";
  const { success } = await env.RATE_LIMITER.limit({ key: `${key}:${ip}` });
  return !success;
}

async function createSave(request, env) {
  if (await rateLimited(request, env, "new")) return error(429, "rate_limited", "Demasiadas peticiones");
  const body = await readBody(request);
  if (body.tooLarge) return error(413, "too_large", "Guardado demasiado grande");
  if (body.invalid) return error(400, "bad_json", "JSON no válido");
  let data = { v: 1 };
  if (body.value !== undefined) {
    if (!isPlainObject(body.value)) return error(400, "bad_request", "Cuerpo no válido");
    if (body.value.data !== undefined) data = body.value.data;
  }
  const bad = validateData(data);
  if (bad) return error(400, "bad_data", bad);
  const text = JSON.stringify(data);
  const now = Date.now();
  for (let attempt = 0; attempt < 5; attempt++) {
    const code = generateCode();
    const hash = await hashCode(code);
    const res = await env.SAVES.prepare(
      "INSERT INTO saves (code_hash, data, version, created_at, updated_at, win_start, win_count) " +
        "VALUES (?1, ?2, 1, ?3, ?3, ?3, 1) ON CONFLICT(code_hash) DO NOTHING",
    )
      .bind(hash, text, now)
      .run();
    if (res.meta.changes === 1) return json({ code, version: 1, updated_at: now }, 201);
  }
  return error(500, "collision", "No se pudo generar un código");
}

async function getSave(request, env, code) {
  if (await rateLimited(request, env, "get")) return error(429, "rate_limited", "Demasiadas peticiones");
  const hash = await hashCode(code);
  const row = await env.SAVES.prepare("SELECT data, version, updated_at FROM saves WHERE code_hash = ?1")
    .bind(hash)
    .first();
  if (!row) return error(404, "not_found", "Código desconocido");
  return json({ version: row.version, updated_at: row.updated_at, data: JSON.parse(row.data) });
}

async function putSave(request, env, code) {
  if (await rateLimited(request, env, "put")) return error(429, "rate_limited", "Demasiadas peticiones");
  const body = await readBody(request);
  if (body.tooLarge) return error(413, "too_large", "Guardado demasiado grande");
  if (body.invalid) return error(400, "bad_json", "JSON no válido");
  const b = body.value;
  if (!isPlainObject(b) || !Number.isInteger(b.version) || b.version < 1)
    return error(400, "bad_request", "Falta version (entero) en el cuerpo");
  const bad = validateData(b.data);
  if (bad) return error(400, "bad_data", bad);
  const hash = await hashCode(code);
  const row = await env.SAVES.prepare(
    "SELECT data, version, updated_at, win_start, win_count FROM saves WHERE code_hash = ?1",
  )
    .bind(hash)
    .first();
  if (!row) return error(404, "not_found", "Código desconocido");
  const now = Date.now();
  const sameWindow = now - row.win_start < WINDOW_MS;
  if (sameWindow && row.win_count >= WRITES_PER_WINDOW)
    return error(429, "rate_limited", "Demasiadas escrituras para este código");
  if (row.version !== b.version)
    return json({ version: row.version, updated_at: row.updated_at, data: JSON.parse(row.data) }, 409);
  const winStart = sameWindow ? row.win_start : now;
  const winCount = sameWindow ? row.win_count + 1 : 1;
  // Solo escribe si nadie lo ha cambiado entretanto (concurrencia optimista).
  const res = await env.SAVES.prepare(
    "UPDATE saves SET data = ?1, version = version + 1, updated_at = ?2, win_start = ?3, win_count = ?4 " +
      "WHERE code_hash = ?5 AND version = ?6",
  )
    .bind(JSON.stringify(b.data), now, winStart, winCount, hash, b.version)
    .run();
  if (res.meta.changes !== 1) {
    const cur = await env.SAVES.prepare("SELECT data, version, updated_at FROM saves WHERE code_hash = ?1")
      .bind(hash)
      .first();
    return json({ version: cur.version, updated_at: cur.updated_at, data: JSON.parse(cur.data) }, 409);
  }
  return json({ version: b.version + 1, updated_at: now });
}

export async function handleApi(request, env) {
  const url = new URL(request.url);
  const parts = url.pathname.split("/").filter(Boolean); // ["api", "save", ...]
  if (parts[1] !== "save" || parts.length !== 3) return error(404, "not_found", "Ruta desconocida");
  if (parts[2] === "new") {
    if (request.method !== "POST") return error(405, "method", "Usa POST");
    return createSave(request, env);
  }
  const code = normalizeCode(decodeURIComponent(parts[2]));
  if (!code) return error(400, "bad_code", "Código no válido");
  if (request.method === "GET") return getSave(request, env, code);
  if (request.method === "PUT") return putSave(request, env, code);
  return error(405, "method", "Usa GET o PUT");
}

