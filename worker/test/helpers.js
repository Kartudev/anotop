// Navegador y proveedor OIDC de mentira para probar cuentas y clasificación.
import { env } from "cloudflare:test";
import { vi, expect } from "vitest";
import { handleApi } from "../src/api.js";
import { b64url, SESSION_COOKIE, OAUTH_COOKIE } from "../src/auth.js";

export const BASE = "https://jugar.anotop.app";
export const OIDC = {
  GOOGLE_CLIENT_ID: "cliente-de-prueba",
  GOOGLE_CLIENT_SECRET: "secreto-de-prueba",
  OIDC_AUTH_URL: "https://oidc.test/authorize",
  OIDC_TOKEN_URL: "https://oidc.test/token",
  OIDC_ISSUER: "https://oidc.test",
};

export const testEnv = (over = {}) => ({
  ...env,
  RATE_LIMITER: undefined,
  NEW_LIMITER: undefined,
  NEW_GLOBAL_LIMITER: undefined,
  RUN_LIMITER: undefined,
  LEADERBOARD_TTL: "0",
  PUBLIC_ORIGIN: undefined, // que un .dev.vars local no cambie los tests
  ...OIDC,
  ...over,
});

// Petición como las del juego en el navegador (mismo origen).
export function request(method, path, { body, code, session, headers = {} } = {}) {
  const h = { "sec-fetch-site": "same-origin", ...headers };
  if (method !== "GET") h.origin ??= BASE;
  if (body !== undefined) h["content-type"] ??= "application/json";
  if (code) h["x-anotop-code"] = code;
  if (session) h.cookie = `${SESSION_COOKIE}=${session}`;
  return new Request(BASE + path, { method, headers: h, body: body === undefined ? undefined : JSON.stringify(body) });
}

export async function api(method, path, opts = {}) {
  const res = await handleApi(request(method, path, opts), opts.env || testEnv());
  const body = res.headers.get("content-type")?.includes("json") ? await res.json() : null;
  return { status: res.status, body, res };
}

export async function newCode(data = { v: 1 }) {
  const r = await api("POST", "/api/save/new", { body: { data } });
  expect(r.status).toBe(201);
  return r.body.code;
}

export const cookieValue = (res, name) => {
  for (const c of res.headers.getSetCookie()) if (c.startsWith(name + "=")) return c.slice(name.length + 1).split(";")[0];
  return null;
};

const enc = (obj) => b64url(new TextEncoder().encode(JSON.stringify(obj)));
export const idToken = (claims) => `${enc({ alg: "RS256" })}.${enc(claims)}.firma`;

// Proveedor simulado: guarda el reto PKCE de /authorize y lo comprueba en /token.
export function mockProvider({ sub = "1234567890", claims = {}, fail = false } = {}) {
  const seen = { calls: [] };
  vi.stubGlobal("fetch", async (url, init) => {
    expect(String(url)).toBe(OIDC.OIDC_TOKEN_URL);
    const form = Object.fromEntries(new URLSearchParams(init.body));
    seen.calls.push(form);
    const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(form.code_verifier));
    const ok =
      !fail &&
      form.client_secret === OIDC.GOOGLE_CLIENT_SECRET &&
      form.client_id === OIDC.GOOGLE_CLIENT_ID &&
      form.grant_type === "authorization_code" &&
      form.redirect_uri === `${BASE}/api/auth/google/callback` &&
      b64url(new Uint8Array(digest)) === seen.challenge;
    if (!ok) return new Response("{}", { status: 400 });
    return Response.json({
      id_token: idToken({
        iss: OIDC.OIDC_ISSUER,
        aud: OIDC.GOOGLE_CLIENT_ID,
        sub,
        nonce: seen.nonce,
        exp: Math.floor(Date.now() / 1000) + 300,
        ...claims,
      }),
    });
  });
  return seen;
}

// Pasos 1 y 2: el juego navega a /start y Google devuelve a /callback.
export async function startFlow(provider, e = testEnv()) {
  const res = await handleApi(request("GET", "/api/auth/google/start"), e);
  expect(res.status).toBe(302);
  const to = new URL(res.headers.get("location"));
  if (provider) {
    provider.challenge = to.searchParams.get("code_challenge");
    provider.nonce = to.searchParams.get("nonce");
  }
  return { to, oauth: cookieValue(res, OAUTH_COOKIE), res };
}

export function callback(oauth, query, e = testEnv()) {
  return handleApi(
    new Request(`${BASE}/api/auth/google/callback?${new URLSearchParams(query)}`, {
      headers: { cookie: `${OAUTH_COOKIE}=${oauth}`, "sec-fetch-site": "cross-site" },
    }),
    e,
  );
}

export async function login(sub) {
  const provider = mockProvider({ sub });
  const flow = await startFlow(provider);
  const res = await callback(flow.oauth, { code: "abc", state: flow.to.searchParams.get("state") });
  vi.unstubAllGlobals();
  expect(res.headers.get("location")).toBe("/?login=ok");
  return cookieValue(res, SESSION_COOKIE);
}
