import { env } from "cloudflare:test";
import { describe, it, expect, afterEach, beforeEach, vi } from "vitest";
import { CHARACTERS, STAGES, MAX_SLOTS } from "../src/gamedata.js";
import { checkNickname } from "../src/nickname.js";
import { implausible, scoreOf, CLOCK_SLACK_S, TOP } from "../src/board.js";
import { playerForSub } from "../src/auth.js";
import { hashCode } from "../src/code.js";
import { api, testEnv, login, newCode } from "./helpers.js";

afterEach(() => vi.unstubAllGlobals());
beforeEach(async () => {
  for (const t of ["scores", "runs", "players"]) await env.SAVES.prepare(`DELETE FROM ${t}`).run();
});

const characterFiles = import.meta.glob("../../game/data/characters/*.json", { eager: true });
const stageFiles = import.meta.glob("../../game/data/stages/*.json", { eager: true });

async function player(nickname) {
  const code = await newCode();
  expect((await api("PUT", "/api/account/nickname", { code, body: { nickname } })).status).toBe(200);
  return code;
}

// Envejece la partida abierta para poder declarar `time` segundos.
const age = (secs) => env.SAVES.prepare("UPDATE runs SET started_at = started_at - ?1").bind(secs * 1000).run();

async function play(who, { time = 100, kills = 50, character = "perro_farsez", stage = "las_calles", ...modes } = {}) {
  const start = await api("POST", "/api/run/start", { ...who, body: { character, stage, ...modes } });
  expect(start.status).toBe(201);
  await age(Math.ceil(time) + 1);
  return api("POST", "/api/run/finish", { ...who, body: { token: start.body.token, time, kills } });
}

const board = async (query = "", who = {}) => (await api("GET", `/api/leaderboard${query}`, who)).body;

describe("datos del juego", () => {
  it("el Worker conoce todos los candidatos y mapas", () => {
    expect([...CHARACTERS].sort()).toEqual(Object.values(characterFiles).map((m) => m.default.id).sort());
    expect(Object.keys(STAGES).sort()).toEqual(Object.values(stageFiles).map((m) => m.default.id).sort());
    expect(MAX_SLOTS).toBe(5);
  });
});

describe("apodos", () => {
  it("longitud y caracteres", () => {
    for (const ok of ["Perro Xanxe", "María_92", "Año Nuevo", "El.Diputado", "Computadora", "La Disputa"])
      expect(checkNickname(ok).nickname, ok).toBe(ok);
    for (const bad of ["ab", "x".repeat(17), "<script>", "hola😀", "12345", "a1", "", 7, "salto\nlínea"])
      expect(checkNickname(bad).error, String(bad)).toBeTruthy();
    expect(checkNickname("  Pepe   Pérez ").nickname).toBe("Pepe Pérez");
    expect(checkNickname("Pepe Pérez").key).toBe(checkNickname("PEPE_PEREZ").key);
  });

  it("filtro de palabrotas e insultos, con los trucos habituales", () => {
    for (const bad of ["PUTA", "p.u.t.a", "puuuta", "put4", "M1erda", "gilipollas", "Hijo de puta", "coño", "El culo", "n4zi", "admin", "Anotop", "fuck you"])
      expect(checkNickname(bad).error, bad).toBeTruthy();
    for (const ok of ["Calculo", "Penedo", "Anochecer", "Pisarello", "Un año más"])
      expect(checkNickname(ok).nickname, ok).toBe(ok);
  });

  it("hace falta identidad, es único, se puede cambiar (con pausa)", async () => {
    expect((await api("PUT", "/api/account/nickname", { body: { nickname: "Nadie" } })).status).toBe(401);
    expect((await api("PUT", "/api/account/nickname", { code: "PERRO-2222-3333-4444", body: { nickname: "Nadie" } })).status).toBe(401);
    const a = await player("Candidata");
    const b = await newCode();
    const taken = await api("PUT", "/api/account/nickname", { code: b, body: { nickname: "candidáta" } });
    expect(taken.status).toBe(409);
    expect((await api("PUT", "/api/account/nickname", { code: a, body: { nickname: "mierda" } })).status).toBe(400);
    expect((await api("PUT", "/api/account/nickname", { code: a, body: { nickname: "Otra" } })).status).toBe(429);
    await env.SAVES.prepare("UPDATE players SET nick_changed_at = 0").run();
    expect((await api("PUT", "/api/account/nickname", { code: a, body: { nickname: "Otra" } })).status).toBe(200);
    expect((await api("GET", "/api/account", { code: a })).body.nickname).toBe("Otra");
  });
});

describe("antitrampas", () => {
  it("sin apodo o sin identidad no hay token", async () => {
    const body = { character: "perro_farsez", stage: "las_calles" };
    expect((await api("POST", "/api/run/start", { body })).status).toBe(401);
    const r = await api("POST", "/api/run/start", { code: await newCode(), body });
    expect(r.status).toBe(409);
    expect(r.body.error).toBe("no_nickname");
  });

  it("valida candidato, mapa y modos", async () => {
    const code = await player("Validador");
    for (const body of [
      { character: "nadie", stage: "las_calles" },
      { character: "perro_farsez", stage: "toString" },
      { character: "perro_farsez", stage: "las_calles", slots: 6 },
      { character: "perro_farsez", stage: "las_calles", endless: "sí" },
    ])
      expect((await api("POST", "/api/run/start", { code, body })).status, JSON.stringify(body)).toBe(400);
  });

  it("límites de plausibilidad", () => {
    const run = { stage: "las_calles", endless: 0 };
    expect(implausible(run, 600, 3000, 700)).toBeNull();
    expect(implausible(run, 100, 10, 100 - CLOCK_SLACK_S - 1)).toMatch(/pasado/);
    expect(implausible(run, 900, 10, 1000)).toMatch(/dura/);
    expect(implausible({ ...run, endless: 1 }, 900, 10, 1000)).toBeNull();
    expect(implausible({ ...run, endless: 1 }, 20000, 10, 30000)).toMatch(/dura/);
    expect(implausible(run, 10, 5000, 100)).toMatch(/bajas/);
  });

  it("una sola subida por partida y solo de quien la empezó", async () => {
    const code = await player("Tramposo");
    const other = await player("Mirón");
    const start = await api("POST", "/api/run/start", { code, body: { character: "perro_farsez", stage: "las_calles" } });
    const body = { token: start.body.token, time: 1, kills: 0 };
    expect((await api("POST", "/api/run/finish", { code: other, body })).status).toBe(404);
    expect((await api("POST", "/api/run/finish", { code, body })).status).toBe(200);
    expect((await api("POST", "/api/run/finish", { code, body })).status).toBe(404);
    expect((await api("POST", "/api/run/finish", { code, body: { ...body, token: "inventado" } })).status).toBe(404);
  });

  it("rechaza más tiempo del transcurrido y quema el token", async () => {
    const code = await player("Rapidillo");
    const start = await api("POST", "/api/run/start", { code, body: { character: "perro_farsez", stage: "las_calles" } });
    const r = await api("POST", "/api/run/finish", { code, body: { token: start.body.token, time: 500, kills: 10 } });
    expect(r.status).toBe(422);
    await age(600);
    expect((await api("POST", "/api/run/finish", { code, body: { token: start.body.token, time: 500, kills: 10 } })).status).toBe(404);
    expect((await board()).rows).toEqual([]);
    for (const bad of [{ time: -1, kills: 0 }, { time: "9", kills: 0 }, { time: 9, kills: 1.5 }])
      expect((await api("POST", "/api/run/finish", { code, body: { token: "x", ...bad } })).status).toBe(400);
  });

  it("como mucho 3 partidas abiertas por jugador y límite por minuto", async () => {
    const code = await player("Acaparador");
    const body = { character: "perro_farsez", stage: "las_calles" };
    for (let i = 0; i < 6; i++) await api("POST", "/api/run/start", { code, body });
    expect((await env.SAVES.prepare("SELECT COUNT(*) AS n FROM runs").first()).n).toBe(3);
    const full = { limit: async () => ({ success: false }) };
    expect((await api("POST", "/api/run/start", { code, body, env: testEnv({ RUN_LIMITER: full }) })).status).toBe(429);
  });
});

describe("clasificación", () => {
  it("cada jugador una vez por pestaña, con su mejor marca", async () => {
    const code = await player("Constante");
    await play({ code }, { time: 100, character: "perro_farsez" });
    await play({ code }, { time: 80, character: "perro_farsez" }); // peor: no cambia
    await play({ code }, { time: 300, character: "fumada_colgau" });
    const global = await board("", { code });
    expect(global.rows).toEqual([
      { nickname: "Constante", time: 300, kills: 50, character: "fumada_colgau", stage: "las_calles", limit_break: false, slots: 0 },
    ]);
    expect(global.me.rank).toBe(1);
    expect(global.nickname).toBe("Constante");
    expect((await board("?who=perro_farsez")).rows[0].time).toBe(100);
    expect((await board("?who=sanvago_abrahamscal")).rows).toEqual([]);
  });

  it("desempata por mapa y luego por bajas; el ilimitado va aparte", async () => {
    const a = await player("Calles muchas");
    const b = await player("Moncloa pocas");
    const c = await player("Calles pocas");
    const d = await player("Indefinido");
    await play({ code: a }, { time: 600, kills: 5000, stage: "las_calles" });
    await play({ code: b }, { time: 600, kills: 100, stage: "la_moncloa" });
    await play({ code: c }, { time: 601, kills: 100, stage: "las_calles" }); // se recorta a 600
    await play({ code: d }, { time: 900, kills: 100, endless: true, limit_break: true, slots: 2 });
    expect((await board()).rows.map((r) => r.nickname)).toEqual(["Moncloa pocas", "Calles muchas", "Calles pocas"]);
    expect((await board()).rows[2].time).toBe(600);
    const endless = (await board("?mode=endless")).rows;
    expect(endless).toHaveLength(1);
    expect(endless[0]).toMatchObject({ nickname: "Indefinido", time: 900, limit_break: true, slots: 2 });
    expect(scoreOf(601, 1, 0)).toBeGreaterThan(scoreOf(600, 3, 999999));
  });

  it("top 100 y posición propia aunque quede fuera", async () => {
    const code = await player("El último");
    await play({ code }, { time: 10 });
    const stmts = [];
    for (let i = 0; i < TOP + 5; i++) {
      stmts.push(env.SAVES.prepare("INSERT INTO players (id, nickname, nick_key, created_at) VALUES (?1, ?2, ?2, 0)").bind(`p${i}`, `bot${i}`));
      stmts.push(
        env.SAVES.prepare(
          "INSERT INTO scores VALUES ('global:normal', ?1, ?2, 200, 0, 'perro_farsez', 'las_calles', 0, 0, ?3)",
        ).bind(`p${i}`, scoreOf(200, 1, i), i),
      );
    }
    await env.SAVES.batch(stmts);
    const r = await board("", { code });
    expect(r.rows).toHaveLength(TOP);
    expect(r.rows[0].nickname).toBe(`bot${TOP + 4}`);
    expect(r.me).toMatchObject({ rank: TOP + 6, nickname: "El último", time: 10 });
    // sin identidad se ve igual, sin posición propia
    const anon = await board();
    expect(anon.rows).toHaveLength(TOP);
    expect(anon).toMatchObject({ identified: false, me: null, nickname: null });
    // nada de hashes ni identificadores en la respuesta
    expect(JSON.stringify(r)).not.toContain(await hashCode(code));
  });

  it("la tabla se cachea y la posición propia no", async () => {
    const cached = testEnv({ LEADERBOARD_TTL: "60" });
    const code = await player("Cacheado");
    const first = await api("GET", "/api/leaderboard?who=almendro_trunez_frijol", { env: cached, code });
    expect(first.body.rows).toEqual([]);
    await play({ code }, { time: 50, character: "almendro_trunez_frijol" });
    const second = await api("GET", "/api/leaderboard?who=almendro_trunez_frijol", { env: cached, code });
    expect(second.body.rows).toEqual([]);
    expect(second.body.me.time).toBe(50);
    expect(second.res.headers.get("cache-control")).toBe("no-store");
  });

  it("rechaza tablas desconocidas", async () => {
    expect((await api("GET", "/api/leaderboard?who=nadie")).status).toBe(400);
    expect((await api("GET", "/api/leaderboard?mode=otro")).status).toBe(400);
  });

  it("un jugador vetado no publica", async () => {
    const code = await player("Vetado");
    await env.SAVES.prepare("UPDATE players SET banned = 1").run();
    expect((await api("POST", "/api/run/start", { code, body: { character: "perro_farsez", stage: "las_calles" } })).status).toBe(403);
    expect((await api("PUT", "/api/account/nickname", { code, body: { nickname: "Vuelvo" } })).status).toBe(403);
  });
});

describe("vincular un código con Google", () => {
  it("las marcas y el apodo pasan a la cuenta sin duplicarse", async () => {
    const code = await player("Mudanza");
    await play({ code }, { time: 400 });
    await play({ code }, { time: 100, character: "fumada_colgau" });
    const session = await login("mudanza");
    expect((await api("POST", "/api/account/link", { session, code, body: {} })).body.nickname).toBe("Mudanza");
    const r = await board("", { session });
    expect(r.rows).toHaveLength(1);
    expect(r.me).toMatchObject({ nickname: "Mudanza", time: 400, rank: 1 });
    expect((await api("GET", "/api/account", { code })).body.nickname).toBeNull();
    expect((await api("GET", `/api/save/${code}`)).status).toBe(200); // el código sigue valiendo
    // repetirlo no cambia nada
    expect((await api("POST", "/api/account/link", { session, code, body: {} })).status).toBe(200);
    expect((await board()).rows).toHaveLength(1);
  });

  it("si la cuenta ya tenía apodo y marca, se queda la mejor", async () => {
    const session = await login("ya-tenia");
    await api("PUT", "/api/account/nickname", { session, body: { nickname: "Mi cuenta" } });
    await play({ session }, { time: 200 });
    const code = await player("Del código");
    await play({ code }, { time: 500 });
    await api("POST", "/api/account/link", { session, code, body: {} });
    const r = await board();
    expect(r.rows).toEqual([expect.objectContaining({ nickname: "Mi cuenta", time: 500 })]);
    const owner = await env.SAVES.prepare("SELECT DISTINCT player FROM scores").all();
    expect(owner.results).toEqual([{ player: await playerForSub("ya-tenia") }]);
  });

  it("hace falta sesión y un código que exista", async () => {
    const code = await newCode();
    expect((await api("POST", "/api/account/link", { code, body: {} })).status).toBe(401);
    const session = await login("sin-codigo");
    expect((await api("POST", "/api/account/link", { session, code: "PERRO-2222-3333-4444", body: {} })).status).toBe(404);
  });
});
