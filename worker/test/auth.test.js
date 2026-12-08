import { env } from "cloudflare:test";
import { describe, it, expect, afterEach, vi } from "vitest";
import { googleConfig, playerForSub, SESSION_COOKIE, OAUTH_COOKIE, SESSION_DAYS } from "../src/auth.js";
import { hashCode } from "../src/code.js";
import { api, testEnv, mockProvider, startFlow, callback, login, cookieValue, newCode, OIDC, BASE } from "./helpers.js";

afterEach(() => vi.unstubAllGlobals());

const count = async (table, where = "1", ...args) =>
  (await env.SAVES.prepare(`SELECT COUNT(*) AS n FROM ${table} WHERE ${where}`).bind(...args).first()).n;

describe("Google sin configurar", () => {
  it("no se ofrece y las rutas no existen", async () => {
    const off = testEnv({ GOOGLE_CLIENT_ID: undefined, GOOGLE_CLIENT_SECRET: undefined });
    expect((await api("GET", "/api/account", { env: off })).body).toEqual({ google_enabled: false, google: false, nickname: null });
    expect((await api("GET", "/api/auth/google/start", { env: off })).status).toBe(404);
    expect((await api("GET", "/api/auth/google/callback?code=x&state=y", { env: off })).status).toBe(404);
    // con una sola de las dos tampoco
    expect(googleConfig({ GOOGLE_CLIENT_ID: "a" })).toBeNull();
    expect((await api("GET", "/api/account")).body.google_enabled).toBe(true);
  });

  it("los proveedores alternativos solo valen si son locales", () => {
    const base = { GOOGLE_CLIENT_ID: "a", GOOGLE_CLIENT_SECRET: "b" };
    const evil = { OIDC_AUTH_URL: "https://evil.example/a", OIDC_TOKEN_URL: "https://evil.example/t", OIDC_ISSUER: "https://evil.example" };
    expect(googleConfig({ ...base, ...evil }).tokenUrl).toBe("https://oauth2.googleapis.com/token");
    expect(googleConfig({ ...base, ...OIDC }).tokenUrl).toBe(OIDC.OIDC_TOKEN_URL);
  });
});

describe("OAuth / OpenID Connect", () => {
  it("pide solo openid, con state, nonce y PKCE, y cookie cerrada", async () => {
    const { to, res } = await startFlow(null);
    expect(to.origin + to.pathname).toBe(OIDC.OIDC_AUTH_URL);
    const q = Object.fromEntries(to.searchParams);
    expect(q.scope).toBe("openid");
    expect(q.response_type).toBe("code");
    expect(q.redirect_uri).toBe(`${BASE}/api/auth/google/callback`);
    expect(q.code_challenge_method).toBe("S256");
    for (const k of ["state", "nonce", "code_challenge"]) expect(q[k].length).toBeGreaterThanOrEqual(43);
    const cookie = res.headers.getSetCookie()[0];
    for (const attr of ["HttpOnly", "Secure", "SameSite=Lax", "Path=/", "Max-Age=600"]) expect(cookie).toContain(attr);
    expect(cookie.startsWith(OAUTH_COOKIE + "=")).toBe(true);
    expect(res.headers.get("location")).not.toContain(OIDC.GOOGLE_CLIENT_SECRET);
  });

  it("entra: sesión con caducidad, y solo guarda hashes", async () => {
    const sub = "sub-secreto-42";
    const provider = mockProvider({ sub });
    const flow = await startFlow(provider);
    const res = await callback(flow.oauth, { code: "abc", state: flow.to.searchParams.get("state") });
    expect(res.status).toBe(302);
    expect(res.headers.get("location")).toBe("/?login=ok");
    expect(provider.calls[0].code).toBe("abc");
    const set = res.headers.getSetCookie().find((c) => c.startsWith(SESSION_COOKIE + "="));
    for (const attr of ["HttpOnly", "Secure", "SameSite=Lax", "Path=/", `Max-Age=${SESSION_DAYS * 86400}`])
      expect(set).toContain(attr);
    expect(cookieValue(res, OAUTH_COOKIE)).toBe(""); // la de ida se borra
    const player = await playerForSub(sub);
    expect(await count("saves", "code_hash = ?1", player)).toBe(1);
    const token = cookieValue(res, SESSION_COOKIE);
    const dump = JSON.stringify([
      (await env.SAVES.prepare("SELECT * FROM sessions").all()).results,
      (await env.SAVES.prepare("SELECT * FROM saves").all()).results,
    ]);
    expect(dump).not.toContain(sub);
    expect(dump).not.toContain(token);
    // entrar otra vez no crea otro guardado
    await login(sub);
    expect(await count("saves", "code_hash = ?1", player)).toBe(1);
    expect(await count("sessions", "player = ?1", player)).toBe(2);
  });

  it("rechaza state equivocado, sin cookie o cancelado", async () => {
    const provider = mockProvider();
    const flow = await startFlow(provider);
    const state = flow.to.searchParams.get("state");
    for (const [oauth, query, expected] of [
      [flow.oauth, { code: "abc", state: "otro" }, "error"],
      ["", { code: "abc", state }, "error"],
      [flow.oauth, { state }, "error"],
      [flow.oauth, { error: "access_denied", state }, "cancel"],
    ]) {
      const res = await callback(oauth, query);
      expect(res.headers.get("location")).toBe(`/?login=${expected}`);
      expect(cookieValue(res, SESSION_COOKIE)).toBeNull();
    }
    expect(provider.calls.length).toBe(0); // ni se llega a canjear el código
  });

  it("rechaza un verificador PKCE que no cuadra y los id_token malos", async () => {
    for (const bad of [
      { claims: { nonce: "otro" } },
      { claims: { aud: "otra-app" } },
      { claims: { iss: "https://evil.test" } },
      { claims: { exp: 1000 } },
      { claims: { sub: "" } },
      { fail: true },
    ]) {
      const provider = mockProvider(bad);
      const flow = await startFlow(provider);
      const res = await callback(flow.oauth, { code: "abc", state: flow.to.searchParams.get("state") });
      expect(res.headers.get("location"), JSON.stringify(bad)).toBe("/?login=error");
      expect(cookieValue(res, SESSION_COOKIE)).toBeNull();
    }
    const provider = mockProvider();
    const flow = await startFlow(provider);
    const [state, nonce] = flow.oauth.split(".");
    const res = await callback(`${state}.${nonce}.verificador-falso`, { code: "abc", state });
    expect(res.headers.get("location")).toBe("/?login=error");
  });

  it("la sesión lee y escribe su guardado en /api/save/me", async () => {
    const session = await login("guardado");
    let r = await api("GET", "/api/save/me", { session });
    expect(r.status).toBe(200);
    expect(r.body.data).toEqual({ v: 1 });
    r = await api("PUT", "/api/save/me", { session, body: { version: r.body.version, data: { v: 1, n: 7 } } });
    expect(r.status).toBe(200);
    expect((await api("GET", "/api/save/me", { session })).body.data.n).toBe(7);
    expect((await api("GET", "/api/save/me")).status).toBe(401);
    expect((await api("GET", "/api/save/me", { session: "inventada" })).status).toBe(401);
    expect((await api("GET", "/api/account", { session })).body.google).toBe(true);
  });

  it("CSRF: escribir con la cookie exige el propio origen y JSON", async () => {
    const session = await login("csrf");
    const body = { version: 1, data: { v: 1 } };
    const evil = { origin: "https://evil.example", "sec-fetch-site": "cross-site" };
    expect((await api("PUT", "/api/save/me", { session, body, headers: evil })).status).toBe(403);
    expect((await api("PUT", "/api/save/me", { session, body, headers: { origin: "https://cdn.anotop.app", "sec-fetch-site": "same-site" } })).status).toBe(403);
    // sin Origin la cookie no vale para escribir
    expect((await api("PUT", "/api/save/me", { session, body, headers: { origin: "" } })).status).toBe(401);
    expect((await api("DELETE", "/api/account", { session, body: {}, headers: { origin: "" } })).status).toBe(401);
    expect((await api("DELETE", "/api/account", { session, body: {}, headers: { "content-type": "text/plain" } })).status).toBe(415);
    expect((await api("GET", "/api/account", { session })).body.google).toBe(true);
  });

  it("caduca y se puede cerrar", async () => {
    const session = await login("caduca");
    const player = await playerForSub("caduca");
    expect((await api("POST", "/api/auth/logout", { session, body: {} })).status).toBe(200);
    expect(await count("sessions", "player = ?1", player)).toBe(0);
    expect((await api("GET", "/api/save/me", { session })).status).toBe(401);
    const again = await login("caduca");
    await env.SAVES.prepare("UPDATE sessions SET expires_at = 1 WHERE player = ?1").bind(player).run();
    expect((await api("GET", "/api/save/me", { session: again })).status).toBe(401);
    await login("otra-persona"); // al entrar se limpian las caducadas
    expect(await count("sessions", "player = ?1", player)).toBe(0);
  });

  it("borrar la cuenta se lleva guardado, sesiones, apodo y marcas", async () => {
    const session = await login("borrame");
    const player = await playerForSub("borrame");
    const code = await newCode();
    const codeHash = await hashCode(code);
    expect((await api("PUT", "/api/account/nickname", { session, body: { nickname: "Borrable" } })).status).toBe(200);
    const run = await api("POST", "/api/run/start", { session, body: { character: "perro_farsez", stage: "las_calles" } });
    await api("POST", "/api/run/finish", { session, body: { token: run.body.token, time: 5, kills: 3 } });
    await api("POST", "/api/run/start", { session, body: { character: "perro_farsez", stage: "las_calles" } });
    expect(await count("scores", "player = ?1", player)).toBe(2);
    const r = await api("DELETE", "/api/account", { session, code, body: {} });
    expect(r.status).toBe(200);
    expect(r.body.deleted).toBe(2);
    expect(r.res.headers.get("set-cookie")).toContain("Max-Age=0");
    for (const [table, col] of [["saves", "code_hash"], ["players", "id"], ["scores", "player"], ["runs", "player"], ["sessions", "player"]])
      expect(await count(table, `${col} IN (?1, ?2)`, player, codeHash), table).toBe(0);
    expect((await api("GET", "/api/save/me", { session })).status).toBe(401);
    expect((await api("DELETE", "/api/account", { body: {} })).status).toBe(401);
  });

  it("borrar con solo un código", async () => {
    const code = await newCode();
    const other = await newCode();
    expect((await api("DELETE", "/api/account", { code, body: {} })).status).toBe(200);
    expect((await api("GET", `/api/save/${code}`)).status).toBe(404);
    expect((await api("GET", `/api/save/${other}`)).status).toBe(200);
  });
});
