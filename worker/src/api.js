// Worker anotop-jugar: assets estáticos del juego (./web) + API de guardado en
// la nube bajo /api/*. Detalles y reglas en README.md, «Guardado en la nube».
//
//   POST /api/save/new     -> 201 {code, version, updated_at}   (cuerpo opcional: {data})
//   GET  /api/save/:code   -> 200 {version, updated_at, data} | 404
//   PUT  /api/save/:code   -> 200 {version, updated_at}        cuerpo {version, data}
//                             409 {version, updated_at, data} si `version` no es la actual
//
// En D1 solo va el SHA-256 del código. Las IPs solo se usan en memoria, en los
// limitadores de Workers (bindings *_LIMITER), y nunca se guardan.
//
// Defensas (auditoría de seguridad, README «Seguridad»):
//   - límite por IP en todo /api (RATE_LIMITER, 60/min) y otro más estricto
//     para crear guardados (NEW_LIMITER, 5/min por IP);
//   - tope global de creación: NEW_GLOBAL_LIMITER (por colo, en memoria) y un
//     cupo diario en D1 (vars.NEW_SAVES_PER_DAY, tabla counters) contra el
//     llenado del almacenamiento de D1;
//   - límite de escrituras por código (WRITES_PER_WINDOW por WINDOW_MS);
//   - anti-CSRF: solo mismo origen (Origin / Sec-Fetch-Site) y POST/PUT con
//     Content-Type: application/json (fuerza preflight CORS, que no se concede);
//   - cuerpo leído en streaming con tope (MAX_BYTES), JSON validado en
//     tamaño, profundidad y forma; sentencias preparadas siempre.

import { generateCode, normalizeCode, hashCode } from "./code.js";

export const MAX_BYTES = 32 * 1024;
// Cupo diario de guardados nuevos si no viene en vars.NEW_SAVES_PER_DAY.
export const DEFAULT_NEW_PER_DAY = 5000;
const DAY_MS = 86_400_000;
// Escrituras por código y ventana (además del límite por IP del binding).
export const WRITES_PER_WINDOW = 30;
export const WINDOW_MS = 60_000;

const JSON_HEADERS = {
  "content-type": "application/json; charset=utf-8",
  "cache-control": "no-store",
  // Sin comprimir: el HTTPRequest de Godot en la web recibe el cuerpo ya
  // descomprimido por el navegador pero vería "gzip" y lo intentaría otra vez.
  "content-encoding": "identity",
  // La API nunca sirve HTML ni se embebe: cabeceras cerradas.
  "x-content-type-options": "nosniff",
  "content-security-policy": "default-src 'none'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'",
  "x-frame-options": "DENY",
  "referrer-policy": "no-referrer",
  "strict-transport-security": "max-age=31536000",
  "cross-origin-resource-policy": "same-origin",
};

function json(body, status = 200, extra = {}) {
  return new Response(JSON.stringify(body), { status, headers: { ...JSON_HEADERS, ...extra } });
}

export function error(status, code, message, extra = {}) {
  return json({ error: code, message }, status, extra);
}

// Lee el cuerpo con tope de tamaño, en streaming: no se fía de content-length
// ni carga en memoria más de lo permitido aunque llegue troceado.
async function readBody(request) {
  const cap = MAX_BYTES + 1024;
  const len = Number(request.headers.get("content-length") || 0);
  if (len > cap) return { tooLarge: true };
  const chunks = [];
  let total = 0;
  if (request.body) {
    const reader = request.body.getReader();
    for (;;) {
      const { done, value } = await reader.read();
      if (done) break;
      total += value.byteLength;
      if (total > cap) {
        await reader.cancel().catch(() => {});
        return { tooLarge: true };
      }
      chunks.push(value);
    }
  }
  if (total === 0) return { value: undefined };
  const buf = new Uint8Array(total);
  let off = 0;
  for (const c of chunks) {
    buf.set(c, off);
    off += c.byteLength;
  }
  try {
    return { value: JSON.parse(new TextDecoder("utf-8", { fatal: true }).decode(buf)) };
  } catch {
    return { invalid: true };
  }
}

// Anti-CSRF: la API es solo para el propio juego (mismo origen). Un navegador
// manda Origin en POST/PUT y Sec-Fetch-Site en todo; si dicen otro sitio, fuera.
// Sin esas cabeceras (curl, Godot de escritorio con --nube) se deja pasar: no
// hay cookies ni sesión que robar, solo se protege del abuso desde otras webs.
function crossSite(request, url) {
  const origin = request.headers.get("origin");
  if (origin && origin !== url.origin) return true;
  const site = request.headers.get("sec-fetch-site");
  return site === "cross-site" || site === "same-site";
}

function isJson(request) {
  const ct = (request.headers.get("content-type") || "").toLowerCase();
  return ct.split(";")[0].trim() === "application/json";
}

function isPlainObject(v) {
  return v !== null && typeof v === "object" && !Array.isArray(v);
}

// Validación básica del guardado: objeto JSON con "v" numérico, <= 64 KB
// serializado y sin anidar demasiado.
export function validateData(data) {
  if (!isPlainObject(data)) return "data debe ser un objeto";
  if (!Number.isInteger(data.v) || data.v < 1 || data.v > 1000)
    return "data.v (versión del formato) debe ser un entero";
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

async function limited(limiter, key) {
  if (!limiter) return false;
  const { success } = await limiter.limit({ key });
  return !success;
}

async function rateLimited(request, env, key) {
  const ip = request.headers.get("cf-connecting-ip") || "local";
  return limited(env.RATE_LIMITER, `${key}:${ip}`);
}

const tooMany = (msg = "Demasiadas peticiones") => error(429, "rate_limited", msg, { "retry-after": "60" });

// Cupo diario de guardados nuevos (global, en D1: una fila en `counters`).
function newPerDay(env) {
  const n = Number(env.NEW_SAVES_PER_DAY);
  return Number.isFinite(n) && n >= 0 ? n : DEFAULT_NEW_PER_DAY;
}

async function dailyQuotaFull(env, day) {
  const row = await env.SAVES.prepare("SELECT bucket, n FROM counters WHERE name = ?1").bind("new").first();
  return !!row && row.bucket === day && row.n >= newPerDay(env);
}

async function countNew(env, day) {
  await env.SAVES.prepare(
    "INSERT INTO counters (name, bucket, n) VALUES (?1, ?2, 1) ON CONFLICT(name) DO UPDATE SET " +
      "n = CASE WHEN counters.bucket = excluded.bucket THEN counters.n + 1 ELSE 1 END, bucket = excluded.bucket",
  )
    .bind("new", day)
    .run();
}

async function createSave(request, env) {
  if (await rateLimited(request, env, "new")) return tooMany();
  const ip = request.headers.get("cf-connecting-ip") || "local";
  if (await limited(env.NEW_LIMITER, `new:${ip}`)) return tooMany("Demasiados códigos nuevos; espera un minuto");
  if (await limited(env.NEW_GLOBAL_LIMITER, "new:global"))
    return error(503, "busy", "La nube está saturada; prueba en un rato", { "retry-after": "60" });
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
  const day = Math.floor(now / DAY_MS);
  if (await dailyQuotaFull(env, day))
    return error(503, "quota", "Hoy ya no se pueden crear más códigos; prueba mañana", { "retry-after": "3600" });
  for (let attempt = 0; attempt < 5; attempt++) {
    const code = generateCode();
    const hash = await hashCode(code);
    const res = await env.SAVES.prepare(
      "INSERT INTO saves (code_hash, data, version, created_at, updated_at, win_start, win_count) " +
        "VALUES (?1, ?2, 1, ?3, ?3, ?3, 1) ON CONFLICT(code_hash) DO NOTHING",
    )
      .bind(hash, text, now)
      .run();
    if (res.meta.changes === 1) {
      await countNew(env, day);
      return json({ code, version: 1, updated_at: now }, 201);
    }
  }
  return error(500, "collision", "No se pudo generar un código");
}

async function getSave(request, env, code) {
  if (await rateLimited(request, env, "get")) return tooMany();
  const hash = await hashCode(code);
  const row = await env.SAVES.prepare("SELECT data, version, updated_at FROM saves WHERE code_hash = ?1")
    .bind(hash)
    .first();
  if (!row) return error(404, "not_found", "Código desconocido");
  return json({ version: row.version, updated_at: row.updated_at, data: JSON.parse(row.data) });
}

async function putSave(request, env, code) {
  if (await rateLimited(request, env, "put")) return tooMany();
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
    return tooMany("Demasiadas escrituras para este código");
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
  if (parts[0] !== "api" || parts[1] !== "save" || parts.length !== 3) return error(404, "not_found", "Ruta desconocida");
  const isNew = parts[2] === "new";
  const allowed = isNew ? ["POST"] : ["GET", "PUT"];
  if (!allowed.includes(request.method))
    return error(405, "method", `Usa ${allowed.join(" o ")}`, { allow: allowed.join(", ") });
  if (crossSite(request, url)) return error(403, "forbidden", "Solo desde el propio juego");
  if (request.method !== "GET" && !isJson(request))
    return error(415, "content_type", "Content-Type debe ser application/json");
  if (isNew) return createSave(request, env);
  let raw;
  try {
    raw = decodeURIComponent(parts[2]);
  } catch {
    return error(400, "bad_code", "Código no válido");
  }
  const code = normalizeCode(raw);
  if (!code) return error(400, "bad_code", "Código no válido");
  if (request.method === "GET") return getSave(request, env, code);
  return putSave(request, env, code);
}

