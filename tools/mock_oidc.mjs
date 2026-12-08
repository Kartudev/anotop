// Proveedor OpenID Connect DE MENTIRA para probar «Entrar con Google» contra
// `wrangler dev` sin credenciales (docs/cuentas.md). Solo local: no autentica a
// nadie, entra siempre como el usuario de la variable MOCK_SUB.
//   node tools/mock_oidc.mjs   (puerto 8788)
import { createServer } from "node:http";
import { createHash, randomBytes } from "node:crypto";

const PORT = Number(process.env.PORT || 8788);
const ISSUER = `http://localhost:${PORT}`;
const codes = new Map();
const enc = (o) => Buffer.from(JSON.stringify(o)).toString("base64url");

createServer((req, res) => {
  const url = new URL(req.url, ISSUER);
  if (url.pathname === "/authorize") {
    const q = url.searchParams;
    const code = randomBytes(16).toString("hex");
    codes.set(code, { nonce: q.get("nonce"), challenge: q.get("code_challenge"), client: q.get("client_id") });
    const back = new URL(q.get("redirect_uri"));
    back.search = new URLSearchParams({ code, state: q.get("state") }).toString();
    res.writeHead(302, { location: back.toString() }).end();
    return;
  }
  if (url.pathname === "/token" && req.method === "POST") {
    let body = "";
    req.on("data", (c) => (body += c));
    req.on("end", () => {
      const form = new URLSearchParams(body);
      const saved = codes.get(form.get("code"));
      codes.delete(form.get("code"));
      const challenge = createHash("sha256").update(form.get("code_verifier") || "").digest("base64url");
      if (!saved || saved.challenge !== challenge) {
        res.writeHead(400).end("{}");
        return;
      }
      const claims = {
        iss: ISSUER,
        aud: saved.client,
        sub: process.env.MOCK_SUB || "jugador-de-prueba",
        nonce: saved.nonce,
        exp: Math.floor(Date.now() / 1000) + 300,
      };
      res.writeHead(200, { "content-type": "application/json" });
      res.end(JSON.stringify({ id_token: `${enc({ alg: "none" })}.${enc(claims)}.x` }));
    });
    return;
  }
  res.writeHead(404).end();
}).listen(PORT, () => console.log(`OIDC de mentira en ${ISSUER}`));
