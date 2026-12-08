// Worker anotop-jugar: assets estáticos del juego (./web) + API de guardado en
// la nube bajo /api/*. Detalles y reglas en docs/guardado-nube.md.
//
//   POST /api/save/new     -> 201 {code, version, updated_at}   (cuerpo opcional: {data})
//   GET  /api/save/:code   -> 200 {version, updated_at, data} | 404
//   PUT  /api/save/:code   -> 200 {version, updated_at}        cuerpo {version, data}
//                             409 {version, updated_at, data} si `version` no es la actual
//   GET/PUT /api/save/me   -> igual, con la sesión de Google (401 sin ella)
//
// Cuentas (auth.js): /api/auth/google/start y /callback, /api/auth/logout.
// Identidad y clasificación (board.js): /api/account (GET, DELETE), /nickname,
// /link; /api/run/start y /finish; /api/leaderboard.
//
// En D1 solo va el SHA-256 del código. Las IPs solo se usan en memoria, en los
// limitadores de Workers (bindings *_LIMITER), y nunca se guardan.
//
// Defensas (auditoría de seguridad, docs/seguridad.md):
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
import { MAX_BYTES, json, error, tooMany, readBody, crossSite, isJson, isPlainObject, limited, clientIp, rateLimited } from "./http.js";
import { dailyQuotaFull, countNew, today } from "./quota.js";
import { startLogin, finishLogin, sessionPlayer } from "./auth.js";
import { getAccount, setNickname, linkCode, deleteAccount, logout, startRun, finishRun, getLeaderboard } from "./board.js";

export { MAX_BYTES, error };
export { DEFAULT_NEW_PER_DAY } from "./quota.js";
// Escrituras por código y ventana (además del límite por IP del binding).
export const WRITES_PER_WINDOW = 30;
export const WINDOW_MS = 60_000;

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

async function createSave(request, env) {
  if (await rateLimited(request, env, "new")) return tooMany();
  const ip = clientIp(request);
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
  const day = today();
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

// `hash` es la clave de la fila: la del código o la de la cuenta.
async function getSave(request, env, hash) {
  if (await rateLimited(request, env, "get")) return tooMany();
  const row = await env.SAVES.prepare("SELECT data, version, updated_at FROM saves WHERE code_hash = ?1")
    .bind(hash)
    .first();
  if (!row) return error(404, "not_found", "Código desconocido");
  return json({ version: row.version, updated_at: row.updated_at, data: JSON.parse(row.data) });
}

async function putSave(request, env, hash) {
  if (await rateLimited(request, env, "put")) return tooMany();
  const body = await readBody(request);
  if (body.tooLarge) return error(413, "too_large", "Guardado demasiado grande");
  if (body.invalid) return error(400, "bad_json", "JSON no válido");
  const b = body.value;
  if (!isPlainObject(b) || !Number.isInteger(b.version) || b.version < 1)
    return error(400, "bad_request", "Falta version (entero) en el cuerpo");
  const bad = validateData(b.data);
  if (bad) return error(400, "bad_data", bad);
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

// Rutas fijas fuera de /api/save: método -> manejador.
const ROUTES = {
  "auth/google/start": { GET: startLogin },
  "auth/google/callback": { GET: finishLogin },
  "auth/logout": { POST: logout },
  account: { GET: getAccount, DELETE: deleteAccount },
  "account/nickname": { PUT: setNickname },
  "account/link": { POST: linkCode },
  "run/start": { POST: startRun },
  "run/finish": { POST: finishRun },
  leaderboard: { GET: getLeaderboard },
};
// Navegaciones de ida y vuelta a Google: llegan de otro sitio por definición.
const NAVIGATIONS = ["auth/google/start", "auth/google/callback"];

const badMethod = (allowed) => error(405, "method", `Usa ${allowed.join(" o ")}`, { allow: allowed.join(", ") });

export async function handleApi(request, env) {
  const url = new URL(request.url);
  const parts = url.pathname.split("/").filter(Boolean); // ["api", ...]
  if (parts[0] !== "api") return error(404, "not_found", "Ruta desconocida");
  const route = parts.slice(1).join("/");
  const isSave = parts[1] === "save" && parts.length === 3;
  if (!isSave && !Object.hasOwn(ROUTES, route)) return error(404, "not_found", "Ruta desconocida");
  const isNew = isSave && parts[2] === "new";
  const allowed = isSave ? (isNew ? ["POST"] : ["GET", "PUT"]) : Object.keys(ROUTES[route]);
  if (!allowed.includes(request.method)) return badMethod(allowed);
  if (!NAVIGATIONS.includes(route) && crossSite(request, url)) return error(403, "forbidden", "Solo desde el propio juego");
  if (request.method !== "GET" && !isJson(request))
    return error(415, "content_type", "Content-Type debe ser application/json");
  if (!isSave) return ROUTES[route][request.method](request, env);
  if (isNew) return createSave(request, env);
  let key;
  if (parts[2] === "me") {
    key = await sessionPlayer(request, env);
    if (!key) return error(401, "no_session", "La sesión ha caducado");
  } else {
    let raw;
    try {
      raw = decodeURIComponent(parts[2]);
    } catch {
      return error(400, "bad_code", "Código no válido");
    }
    const code = normalizeCode(raw);
    if (!code) return error(400, "bad_code", "Código no válido");
    key = await hashCode(code);
  }
  if (request.method === "GET") return getSave(request, env, key);
  return putSave(request, env, key);
}
