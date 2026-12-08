// Inicio de sesión con Google (OpenID Connect, authorization code + PKCE, todo
// en el servidor) y sesiones por cookie. Detalles en docs/cuentas.md.
//
// Solo se pide `openid`: del id_token solo se usa `sub`, y se guarda su hash.
// Sin GOOGLE_CLIENT_ID y GOOGLE_CLIENT_SECRET la función está apagada.

import { SECURITY_HEADERS, crossSite, rateLimited, tooMany, error } from "./http.js";
import { dailyQuotaFull, countNew } from "./quota.js";

export const SESSION_COOKIE = "__Host-anotop_s";
export const OAUTH_COOKIE = "__Host-anotop_o";
export const SESSION_DAYS = 60;
const SESSION_MS = SESSION_DAYS * 86_400_000;
const OAUTH_SECONDS = 600;

const GOOGLE = {
  authUrl: "https://accounts.google.com/o/oauth2/v2/auth",
  tokenUrl: "https://oauth2.googleapis.com/token",
  issuers: ["https://accounts.google.com", "accounts.google.com"],
};

// Los proveedores alternativos (OIDC_*) solo valen si son locales: sirven para
// los tests y para `wrangler dev`, nunca para apuntar producción a otro sitio.
function localUrl(u) {
  try {
    const h = new URL(u).hostname;
    return h === "localhost" || h === "127.0.0.1" || h.endsWith(".test");
  } catch {
    return false;
  }
}

export function googleConfig(env) {
  const clientId = env.GOOGLE_CLIENT_ID;
  const secret = env.GOOGLE_CLIENT_SECRET;
  if (!clientId || !secret) return null;
  const cfg = { clientId, secret, ...GOOGLE };
  if (localUrl(env.OIDC_AUTH_URL) && localUrl(env.OIDC_TOKEN_URL) && localUrl(env.OIDC_ISSUER)) {
    cfg.authUrl = env.OIDC_AUTH_URL;
    cfg.tokenUrl = env.OIDC_TOKEN_URL;
    cfg.issuers = [env.OIDC_ISSUER];
  }
  return cfg;
}

export const b64url = (bytes) =>
  btoa(String.fromCharCode(...bytes)).replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");

export const randomToken = () => b64url(crypto.getRandomValues(new Uint8Array(32)));

export async function sha256hex(text) {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

export const playerForSub = async (sub) => "g:" + (await sha256hex("google:" + sub));

export function cookie(request, name) {
  for (const part of (request.headers.get("cookie") || "").split(";")) {
    const i = part.indexOf("=");
    if (i > 0 && part.slice(0, i).trim() === name) return part.slice(i + 1).trim();
  }
  return "";
}

const setCookie = (name, value, maxAge) =>
  `${name}=${value}; Path=/; Max-Age=${maxAge}; HttpOnly; Secure; SameSite=Lax`;

export const clearSessionCookie = () => setCookie(SESSION_COOKIE, "", 0);

// Jugador de la sesión de la cookie, o null. Anti-CSRF: para escribir con la
// cookie hace falta además un Origin propio (los navegadores siempre lo mandan).
export async function sessionPlayer(request, env) {
  const token = cookie(request, SESSION_COOKIE);
  if (!token || token.length > 100) return null;
  const url = new URL(request.url);
  if (crossSite(request, url)) return null;
  if (request.method !== "GET" && request.headers.get("origin") !== url.origin) return null;
  const row = await env.SAVES.prepare("SELECT player FROM sessions WHERE token_hash = ?1 AND expires_at > ?2")
    .bind(await sha256hex(token), Date.now())
    .first();
  return row ? row.player : null;
}

export async function endSession(request, env) {
  const token = cookie(request, SESSION_COOKIE);
  if (token) await env.SAVES.prepare("DELETE FROM sessions WHERE token_hash = ?1").bind(await sha256hex(token)).run();
}

function redirect(location, cookies = []) {
  const headers = new Headers({ ...SECURITY_HEADERS, location });
  for (const c of cookies) headers.append("set-cookie", c);
  return new Response(null, { status: 302, headers });
}

// El resultado vuelve al juego en ?login=; nunca se redirige a otro sitio.
const back = (result, cookies = []) => redirect(`/?login=${result}`, [setCookie(OAUTH_COOKIE, "", 0), ...cookies]);

const redirectUri = (url, env) => `${env.PUBLIC_ORIGIN || url.origin}/api/auth/google/callback`;

export async function startLogin(request, env) {
  const cfg = googleConfig(env);
  if (!cfg) return error(404, "not_found", "Inicio de sesión no disponible");
  if (await rateLimited(request, env, "auth")) return tooMany();
  const state = randomToken();
  const nonce = randomToken();
  const verifier = randomToken();
  const challenge = b64url(new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(verifier))));
  const auth = new URL(cfg.authUrl);
  auth.search = new URLSearchParams({
    client_id: cfg.clientId,
    redirect_uri: redirectUri(new URL(request.url), env),
    response_type: "code",
    scope: "openid",
    state,
    nonce,
    code_challenge: challenge,
    code_challenge_method: "S256",
    prompt: "select_account",
  }).toString();
  return redirect(auth.toString(), [setCookie(OAUTH_COOKIE, `${state}.${nonce}.${verifier}`, OAUTH_SECONDS)]);
}

// Claims del id_token. No se verifica la firma: llega directamente del endpoint
// de token por TLS con nuestro client secret (OIDC Core 3.1.3.7, punto 6).
function claims(idToken) {
  try {
    const part = String(idToken).split(".")[1].replaceAll("-", "+").replaceAll("_", "/");
    const bytes = Uint8Array.from(atob(part), (c) => c.charCodeAt(0));
    return JSON.parse(new TextDecoder().decode(bytes));
  } catch {
    return null;
  }
}

export function validClaims(c, cfg, nonce, now = Date.now()) {
  if (!c || typeof c.sub !== "string" || !c.sub || c.sub.length > 255) return false;
  if (!cfg.issuers.includes(c.iss)) return false;
  const aud = Array.isArray(c.aud) ? c.aud : [c.aud];
  if (aud.length !== 1 || aud[0] !== cfg.clientId) return false;
  if (typeof c.exp !== "number" || c.exp * 1000 < now - 60_000) return false;
  return c.nonce === nonce;
}

export async function finishLogin(request, env) {
  const cfg = googleConfig(env);
  if (!cfg) return error(404, "not_found", "Inicio de sesión no disponible");
  if (await rateLimited(request, env, "auth")) return tooMany();
  const url = new URL(request.url);
  const [state, nonce, verifier] = cookie(request, OAUTH_COOKIE).split(".");
  const code = url.searchParams.get("code");
  if (url.searchParams.get("error")) return back("cancel");
  if (!state || !verifier || !code || url.searchParams.get("state") !== state) return back("error");
  let token;
  try {
    const res = await fetch(cfg.tokenUrl, {
      method: "POST",
      headers: { "content-type": "application/x-www-form-urlencoded", accept: "application/json" },
      body: new URLSearchParams({
        grant_type: "authorization_code",
        code,
        client_id: cfg.clientId,
        client_secret: cfg.secret,
        redirect_uri: redirectUri(url, env),
        code_verifier: verifier,
      }).toString(),
    });
    if (!res.ok) return back("error");
    token = await res.json();
  } catch {
    return back("error");
  }
  const c = claims(token && token.id_token);
  if (!validClaims(c, cfg, nonce)) return back("error");

  const player = await playerForSub(c.sub);
  const now = Date.now();
  const exists = await env.SAVES.prepare("SELECT 1 FROM saves WHERE code_hash = ?1").bind(player).first();
  if (!exists) {
    if (await dailyQuotaFull(env)) return back("full");
    await env.SAVES.prepare(
      "INSERT INTO saves (code_hash, data, version, created_at, updated_at, win_start, win_count) " +
        "VALUES (?1, ?2, 1, ?3, ?3, ?3, 0) ON CONFLICT(code_hash) DO NOTHING",
    )
      .bind(player, JSON.stringify({ v: 1 }), now)
      .run();
    await countNew(env);
  }
  const session = randomToken();
  await env.SAVES.batch([
    env.SAVES.prepare("DELETE FROM sessions WHERE expires_at <= ?1").bind(now),
    env.SAVES.prepare("INSERT INTO sessions (token_hash, player, created_at, expires_at) VALUES (?1, ?2, ?3, ?4)").bind(
      await sha256hex(session),
      player,
      now,
      now + SESSION_MS,
    ),
  ]);
  return back("ok", [setCookie(SESSION_COOKIE, session, SESSION_MS / 1000)]);
}
