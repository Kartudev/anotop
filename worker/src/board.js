// Identidad pública (apodo), clasificaciones, antitrampas de partidas y borrado
// de la cuenta. Reglas y límites en docs/clasificacion.md.

import { json, error, tooMany, readObject, rateLimited, limited } from "./http.js";
import { sessionPlayer, endSession, clearSessionCookie, googleConfig, randomToken, sha256hex } from "./auth.js";
import { normalizeCode, hashCode } from "./code.js";
import { checkNickname } from "./nickname.js";
import { CHARACTERS, STAGES, MAX_SLOTS } from "./gamedata.js";

export const TOP = 100;
export const RANK_CAP = 10_000; // más allá, la posición es «10000+»
export const CACHE_SECONDS = 120;
export const MODES = ["normal", "endless"];
export const NICK_COOLDOWN_MS = 60_000;
// Antitrampas: margen de reloj, duración máxima del ilimitado y ritmo de bajas.
export const CLOCK_SLACK_S = 15;
export const MAX_ENDLESS_S = 4 * 3600;
export const MAX_KILLS_PER_S = 40;
export const KILLS_SLACK = 1500;
const RUN_TTL_MS = 12 * 3600 * 1000;
const OPEN_RUNS = 3;

// Orden de la clasificación: tiempo; a igualdad, mapa más difícil; luego bajas.
export const scoreOf = (time, stageOrder, kills) => time * 10_000_000 + stageOrder * 1_000_000 + Math.min(kills, 999_999);

const UPSERT_BETTER =
  "ON CONFLICT(board, player) DO UPDATE SET score = excluded.score, time = excluded.time, kills = excluded.kills, " +
  "character = excluded.character, stage = excluded.stage, limit_break = excluded.limit_break, " +
  "slots = excluded.slots, created_at = excluded.created_at WHERE excluded.score > scores.score";
const SCORE_COLS = "board, player, score, time, kills, character, stage, limit_break, slots, created_at";

// --- Identidad ---------------------------------------------------------------

// Jugador por la cabecera del código (el guardado tiene que existir).
async function codePlayer(request, env) {
  const code = normalizeCode(request.headers.get("x-anotop-code") || "");
  if (!code) return null;
  const hash = await hashCode(code);
  const row = await env.SAVES.prepare("SELECT 1 FROM saves WHERE code_hash = ?1").bind(hash).first();
  return row ? hash : null;
}

// Si la petición trae código, manda el código; si no, la sesión de Google.
function identify(request, env) {
  if (request.headers.has("x-anotop-code")) return codePlayer(request, env);
  return sessionPlayer(request, env);
}

const noIdentity = () => error(401, "no_identity", "Entra con Google o usa un código de sincronización");
const banned = () => error(403, "banned", "Esta cuenta no puede publicar en la clasificación");
const noNickname = () => error(409, "no_nickname", "Elige un apodo para publicar");

const playerRow = (env, id) =>
  env.SAVES.prepare("SELECT nickname, nick_key, nick_changed_at, banned FROM players WHERE id = ?1").bind(id).first();

// --- Cuenta ------------------------------------------------------------------

export async function getAccount(request, env) {
  if (await rateLimited(request, env, "account")) return tooMany();
  const id = await identify(request, env);
  const row = id ? await playerRow(env, id) : null;
  return json({
    google_enabled: !!googleConfig(env),
    google: !!(await sessionPlayer(request, env)),
    nickname: row?.nickname ?? null,
  });
}

export async function setNickname(request, env) {
  if (await rateLimited(request, env, "nick")) return tooMany();
  const { body, res } = await readObject(request);
  if (res) return res;
  const id = await identify(request, env);
  if (!id) return noIdentity();
  const nick = checkNickname(body.nickname);
  if (nick.error) return error(400, "bad_nickname", nick.error);
  const now = Date.now();
  const row = await playerRow(env, id);
  if (row?.banned) return banned();
  if (row?.nickname === nick.nickname) return json({ nickname: nick.nickname });
  if (row && now - row.nick_changed_at < NICK_COOLDOWN_MS) return tooMany("Espera un minuto para cambiar otra vez");
  try {
    await env.SAVES.prepare(
      "INSERT INTO players (id, nickname, nick_key, nick_changed_at, created_at) VALUES (?1, ?2, ?3, ?4, ?4) " +
        "ON CONFLICT(id) DO UPDATE SET nickname = ?2, nick_key = ?3, nick_changed_at = ?4",
    )
      .bind(id, nick.nickname, nick.key, now)
      .run();
  } catch (e) {
    if (String(e).includes("UNIQUE")) return error(409, "taken", "Ese apodo ya está cogido");
    throw e;
  }
  return json({ nickname: nick.nickname });
}

// Tras entrar con Google desde un dispositivo con código: las marcas y el apodo
// del código pasan a la cuenta, para no salir dos veces. El guardado del código
// no se toca (el cliente ya lo ha fusionado y sigue valiendo en otros sitios).
export async function linkCode(request, env) {
  if (await rateLimited(request, env, "link")) return tooMany();
  const { res } = await readObject(request);
  if (res) return res;
  const account = await sessionPlayer(request, env);
  if (!account) return noIdentity();
  const old = await codePlayer(request, env);
  if (!old) return error(404, "not_found", "Código desconocido");
  const from = await playerRow(env, old);
  if (from) {
    const to = await playerRow(env, account);
    const nick = to?.nickname ? null : from.nickname;
    const key = nick ? from.nick_key : null;
    await env.SAVES.batch([
      env.SAVES.prepare(
        `INSERT INTO scores (${SCORE_COLS}) SELECT board, ?2, score, time, kills, character, stage, limit_break, ` +
          `slots, created_at FROM scores WHERE player = ?1 ${UPSERT_BETTER}`,
      ).bind(old, account),
      env.SAVES.prepare("DELETE FROM scores WHERE player = ?1").bind(old),
      env.SAVES.prepare("DELETE FROM runs WHERE player = ?1").bind(old),
      env.SAVES.prepare("DELETE FROM players WHERE id = ?1").bind(old),
      env.SAVES.prepare(
        "INSERT INTO players (id, nickname, nick_key, banned, created_at) VALUES (?1, ?2, ?3, ?4, ?5) " +
          "ON CONFLICT(id) DO UPDATE SET nickname = COALESCE(players.nickname, ?2), " +
          "nick_key = COALESCE(players.nick_key, ?3), banned = MAX(players.banned, ?4)",
      ).bind(account, nick, key, from.banned, Date.now()),
    ]);
  }
  const row = await playerRow(env, account);
  return json({ nickname: row?.nickname ?? null });
}

const eraseStatements = (env, id) =>
  ["scores WHERE player", "runs WHERE player", "sessions WHERE player", "players WHERE id", "saves WHERE code_hash"].map(
    (from) => env.SAVES.prepare(`DELETE FROM ${from} = ?1`).bind(id),
  );

// Borra todo lo de la identidad: la cuenta de Google (si hay sesión) y el
// código que mande la cabecera (si lo hay).
export async function deleteAccount(request, env) {
  if (await rateLimited(request, env, "delete")) return tooMany();
  const { res } = await readObject(request);
  if (res) return res;
  const ids = [await sessionPlayer(request, env), await codePlayer(request, env)].filter(Boolean);
  if (ids.length === 0) return noIdentity();
  await env.SAVES.batch(ids.flatMap((id) => eraseStatements(env, id)));
  return json({ deleted: ids.length }, 200, { "set-cookie": clearSessionCookie() });
}

export async function logout(request, env) {
  if (await rateLimited(request, env, "logout")) return tooMany();
  const { res } = await readObject(request);
  if (res) return res;
  if (await sessionPlayer(request, env)) await endSession(request, env);
  return json({ ok: true }, 200, { "set-cookie": clearSessionCookie() });
}

// --- Partidas ----------------------------------------------------------------

export async function startRun(request, env) {
  if (await rateLimited(request, env, "run")) return tooMany();
  const { body, res } = await readObject(request);
  if (res) return res;
  const { character, stage, endless = false, limit_break: lb = false, slots = 0 } = body;
  if (!CHARACTERS.includes(character) || typeof stage !== "string" || !Object.hasOwn(STAGES, stage))
    return error(400, "bad_run", "Partida no válida");
  if (typeof endless !== "boolean" || typeof lb !== "boolean" || !Number.isInteger(slots) || slots < 0 || slots > MAX_SLOTS)
    return error(400, "bad_run", "Modos no válidos");
  const id = await identify(request, env);
  if (!id) return noIdentity();
  if (await limited(env.RUN_LIMITER, `run:${id}`)) return tooMany();
  const row = await playerRow(env, id);
  if (row?.banned) return banned();
  if (!row?.nickname) return noNickname();
  const token = randomToken();
  const now = Date.now();
  await env.SAVES.batch([
    env.SAVES.prepare(
      "INSERT INTO runs (token_hash, player, character, stage, endless, limit_break, slots, started_at) " +
        "VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8)",
    ).bind(await sha256hex(token), id, character, stage, +endless, +lb, slots, now),
    // como mucho OPEN_RUNS abiertas por jugador y ninguna de hace más de 12 h
    env.SAVES.prepare(
      "DELETE FROM runs WHERE player = ?1 AND (started_at < ?2 OR token_hash NOT IN " +
        "(SELECT token_hash FROM runs WHERE player = ?1 ORDER BY started_at DESC, rowid DESC LIMIT ?3))",
    ).bind(id, now - RUN_TTL_MS, OPEN_RUNS),
  ]);
  return json({ token }, 201);
}

// ¿Es creíble lo declarado? null si sí; si no, el motivo.
export function implausible(run, time, kills, elapsedS) {
  if (time > elapsedS + CLOCK_SLACK_S) return "Más tiempo del que ha pasado";
  const max = run.endless ? MAX_ENDLESS_S : STAGES[run.stage].duration + 2;
  if (time > max) return "Más tiempo del que dura la partida";
  if (kills > time * MAX_KILLS_PER_S + KILLS_SLACK) return "Demasiadas bajas";
  return null;
}

export async function finishRun(request, env) {
  if (await rateLimited(request, env, "finish")) return tooMany();
  const { body, res } = await readObject(request);
  if (res) return res;
  const { token, time, kills } = body;
  if (typeof token !== "string" || token.length > 100) return error(400, "bad_run", "Falta el token");
  if (!Number.isFinite(time) || time < 0 || !Number.isInteger(kills) || kills < 0)
    return error(400, "bad_run", "Marca no válida");
  const id = await identify(request, env);
  if (!id) return noIdentity();
  // se gasta aquí, de forma atómica: una sola subida por partida
  const run = await env.SAVES.prepare("DELETE FROM runs WHERE token_hash = ?1 AND player = ?2 RETURNING *")
    .bind(await sha256hex(token), id)
    .first();
  if (!run) return error(404, "unknown_run", "Esta partida ya se subió o no existe");
  const now = Date.now();
  const why = implausible(run, time, kills, (now - run.started_at) / 1000);
  if (why) return error(422, "implausible", why);
  const row = await playerRow(env, id);
  if (row?.banned) return banned();
  if (!row?.nickname) return noNickname();
  const secs = Math.floor(run.endless ? time : Math.min(time, STAGES[run.stage].duration));
  const score = scoreOf(secs, STAGES[run.stage].order, kills);
  const mode = run.endless ? "endless" : "normal";
  const results = await env.SAVES.batch(
    ["global", run.character].map((who) =>
      env.SAVES.prepare(
        `INSERT INTO scores (${SCORE_COLS}) VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10) ${UPSERT_BETTER}`,
      ).bind(`${who}:${mode}`, id, score, secs, kills, run.character, run.stage, run.limit_break, run.slots, now),
    ),
  );
  // best: ha mejorado la marca del candidato
  return json({ time: secs, best: results[1].meta.changes > 0 });
}

// --- Clasificación -----------------------------------------------------------

const publicRow = (r) => ({
  nickname: r.nickname,
  time: r.time,
  kills: r.kills,
  character: r.character,
  stage: r.stage,
  limit_break: !!r.limit_break,
  slots: r.slots,
});

const COLS = "p.nickname, s.time, s.kills, s.character, s.stage, s.limit_break, s.slots";

// El top se guarda en la caché de Cloudflare: no lee D1 en cada visita.
async function topRows(env, url, board) {
  const ttl = Number(env.LEADERBOARD_TTL ?? CACHE_SECONDS);
  const key = new Request(`${url.origin}/api/_cache/leaderboard/${encodeURIComponent(board)}`);
  if (ttl > 0) {
    const hit = await caches.default.match(key);
    if (hit) return hit.json();
  }
  const { results } = await env.SAVES.prepare(
    `SELECT ${COLS} FROM scores s JOIN players p ON p.id = s.player ` +
      "WHERE s.board = ?1 AND p.nickname IS NOT NULL ORDER BY s.score DESC, s.created_at LIMIT ?2",
  )
    .bind(board, TOP)
    .all();
  const rows = results.map(publicRow);
  if (ttl > 0) {
    await caches.default.put(
      key,
      new Response(JSON.stringify(rows), { headers: { "cache-control": `public, max-age=${ttl}` } }),
    );
  }
  return rows;
}

async function ownRow(env, board, id) {
  const mine = await env.SAVES.prepare(
    `SELECT ${COLS}, s.score, s.created_at FROM scores s JOIN players p ON p.id = s.player ` +
      "WHERE s.board = ?1 AND s.player = ?2",
  )
    .bind(board, id)
    .first();
  if (!mine) return null;
  const ahead = await env.SAVES.prepare(
    "SELECT COUNT(*) AS n FROM (SELECT 1 FROM scores WHERE board = ?1 AND score >= ?2 " +
      "AND (score > ?2 OR created_at < ?3) LIMIT ?4)",
  )
    .bind(board, mine.score, mine.created_at, RANK_CAP)
    .first();
  return { rank: ahead.n + 1, ...publicRow(mine) };
}

export async function getLeaderboard(request, env) {
  if (await rateLimited(request, env, "board")) return tooMany();
  const url = new URL(request.url);
  const who = url.searchParams.get("who") || "global";
  const mode = url.searchParams.get("mode") || "normal";
  if ((who !== "global" && !CHARACTERS.includes(who)) || !MODES.includes(mode))
    return error(400, "bad_board", "Clasificación desconocida");
  const board = `${who}:${mode}`;
  const id = await identify(request, env);
  const player = id ? await playerRow(env, id) : null;
  return json({
    who,
    mode,
    rows: await topRows(env, url, board),
    identified: !!id,
    nickname: player?.nickname ?? null,
    me: id ? await ownRow(env, board, id) : null,
  });
}
