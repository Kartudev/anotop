// Utilidades HTTP comunes de la API: respuestas con cabeceras cerradas, cuerpo
// con tope, anti-CSRF y limitadores.

export const MAX_BYTES = 32 * 1024;

export const SECURITY_HEADERS = {
  "cache-control": "no-store",
  // La API nunca sirve HTML ni se embebe: cabeceras cerradas.
  "x-content-type-options": "nosniff",
  "content-security-policy": "default-src 'none'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'",
  "x-frame-options": "DENY",
  "referrer-policy": "no-referrer",
  "strict-transport-security": "max-age=31536000",
  "cross-origin-resource-policy": "same-origin",
};

const JSON_HEADERS = {
  ...SECURITY_HEADERS,
  "content-type": "application/json; charset=utf-8",
  // Sin comprimir: el HTTPRequest de Godot en la web recibe el cuerpo ya
  // descomprimido por el navegador pero vería "gzip" y lo intentaría otra vez.
  "content-encoding": "identity",
};

export function json(body, status = 200, extra = {}) {
  return new Response(JSON.stringify(body), { status, headers: { ...JSON_HEADERS, ...extra } });
}

export function error(status, code, message, extra = {}) {
  return json({ error: code, message }, status, extra);
}

export const tooMany = (msg = "Demasiadas peticiones") => error(429, "rate_limited", msg, { "retry-after": "60" });

export function isPlainObject(v) {
  return v !== null && typeof v === "object" && !Array.isArray(v);
}

// Lee el cuerpo con tope de tamaño, en streaming: no se fía de content-length
// ni carga en memoria más de lo permitido aunque llegue troceado.
export async function readBody(request) {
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

// Cuerpo que debe ser un objeto JSON: {body} o {res} con el error.
export async function readObject(request) {
  const body = await readBody(request);
  if (body.tooLarge) return { res: error(413, "too_large", "Cuerpo demasiado grande") };
  if (body.invalid) return { res: error(400, "bad_json", "JSON no válido") };
  if (!isPlainObject(body.value)) return { res: error(400, "bad_request", "Cuerpo no válido") };
  return { body: body.value };
}

// Anti-CSRF: la API es solo para el propio juego (mismo origen). Un navegador
// manda Origin en POST/PUT/DELETE y Sec-Fetch-Site en todo; si dicen otro sitio,
// fuera. Sin esas cabeceras (curl, Godot de escritorio con --nube) se deja pasar
// salvo que se use la cookie de sesión (ver auth.js, sessionPlayer).
export function crossSite(request, url) {
  const origin = request.headers.get("origin");
  if (origin && origin !== url.origin) return true;
  const site = request.headers.get("sec-fetch-site");
  return site === "cross-site" || site === "same-site";
}

export function isJson(request) {
  const ct = (request.headers.get("content-type") || "").toLowerCase();
  return ct.split(";")[0].trim() === "application/json";
}

export async function limited(limiter, key) {
  if (!limiter) return false;
  const { success } = await limiter.limit({ key });
  return !success;
}

export const clientIp = (request) => request.headers.get("cf-connecting-ip") || "local";

export function rateLimited(request, env, key) {
  return limited(env.RATE_LIMITER, `${key}:${clientIp(request)}`);
}
