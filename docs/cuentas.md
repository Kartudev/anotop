# Cuentas de Google

Opcionales: se puede jugar sin nada, con un [código de sincronización](guardado-nube.md) o entrando con Google. Código: `worker/src/auth.js` y `board.js`; cliente: `cloud_save.gd` y `cloud_panel.gd`.

## Cómo funciona

- OpenID Connect por redirección, todo en el Worker: authorization code + PKCE (S256), `state` y `nonce` en una cookie `__Host-` de 10 minutos. La página no carga nada de Google y la CSP no cambia.
- Solo se pide `openid`. Se guarda `g:` + SHA-256 de `google:<sub>`. La firma del `id_token` no se verifica porque llega directamente del endpoint de token por TLS con el client secret (OIDC Core 3.1.3.7, punto 6); sí se comprueban `iss`, `aud`, `exp` y `nonce`.
- Sesión: cookie `__Host-anotop_s` (HttpOnly, Secure, SameSite=Lax, 60 días); en D1 solo su hash. Para escribir con ella hace falta un `Origin` propio y `Content-Type: application/json` (CSRF).
- Al entrar, el juego funde el progreso local, el del código (si lo había) y el de la cuenta con las reglas de `CloudMerge` (no se duplican comisiones). Las marcas y el apodo del código pasan a la cuenta. El guardado del código no se toca y sigue valiendo.
- «Cerrar sesión» vuelve al código si lo había. «Borrar mis datos» borra la cuenta y el código del dispositivo, con guardado, apodo, marcas y sesiones.
- Sin `GOOGLE_CLIENT_ID` y `GOOGLE_CLIENT_SECRET` el botón no aparece y las rutas de Google dan 404.

## Crear las credenciales (una vez, a mano)

En [Google Cloud Console](https://console.cloud.google.com/):

1. Crea un proyecto (por ejemplo `anotop`).
2. *Google Auth Platform → Branding* (pantalla de consentimiento): nombre «Anotop», correo de asistencia, página principal `https://jugar.anotop.app`, política de privacidad `https://jugar.anotop.app/privacidad`, dominio autorizado `anotop.app` y correo de contacto.
3. *Audience*: tipo **External**.
4. *Data Access*: solo el permiso `openid`.
5. *Clients → Create client → Web application*. En *Authorized redirect URIs*:
   - `https://jugar.anotop.app/api/auth/google/callback`
   - `http://localhost:8787/api/auth/google/callback` (solo si vas a probar en local contra Google de verdad)
6. Copia el *Client ID* y el *Client secret*. **No los escribas en el repo** (es público).
7. *Audience → Publish app* (estado *In production*). En pruebas solo entran los usuarios de prueba. Con `openid` no hay permisos sensibles; Google puede pedir verificar la marca para mostrar el nombre y el logo.

Cárgalos en el Worker (cada orden pide el valor):

```powershell
npx wrangler secret put GOOGLE_CLIENT_ID
```

```powershell
npx wrangler secret put GOOGLE_CLIENT_SECRET
```

La migración `0003` la aplica el workflow de despliegue.

## Probar en local

Con un proveedor falso, sin credenciales reales: copia `.dev.vars.example` a `.dev.vars` (ignorado por git), aplica las migraciones y arranca los dos servidores, cada uno en su terminal.

```powershell
npx wrangler d1 migrations apply SAVES --local
```

```powershell
node tools/mock_oidc.mjs
```

```powershell
npx wrangler dev --local-upstream localhost:8787 --upstream-protocol http
```

Abre `http://localhost:8787/` (ver [desarrollo.md](desarrollo.md#en-local) para el export). Las variables `OIDC_*` solo se aceptan si apuntan a `localhost`, `127.0.0.1` o `*.test`. Para usar Google de verdad en local, quita las `OIDC_*` y pon las credenciales reales en `.dev.vars`.
