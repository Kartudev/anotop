# Seguridad (detalle técnico)

Auditoría previa a abrir el juego al público (diciembre de 2026). Resumen de las defensas y de lo que hay que mantener. Para avisar de una vulnerabilidad, ver [`SECURITY.md`](../SECURITY.md).

## API de guardado (`worker/src/api.js`)

- **Códigos**: generados con `crypto.getRandomValues` (CSPRNG) sin sesgo de módulo; ≈ 64 bits. Con un millón de guardados, acertar uno al azar cuesta ~1,8·10¹³ intentos de media: la enumeración no es viable aunque la API distinga «existe» (200) de «no existe» (404), así que no se oculta esa diferencia. El código se normaliza antes de usarse y en D1 solo está su SHA-256.
- **SQL**: todas las consultas son sentencias preparadas con parámetros (`?1`…); el código llega ya normalizado a un alfabeto cerrado.
- **Concurrencia**: `UPDATE … WHERE version = ?` (optimista); una versión vieja da `409` con lo actual. El contador por código solo sube en escrituras buenas.
- **Cuerpos**: se leen en streaming con tope (MAX_BYTES + 1 KB) aunque no haya `content-length`, y se rechaza UTF-8 inválido, JSON que no sea objeto, `v` no entero, más de 32 KB o más de 16 niveles.
- **Abuso de almacenamiento** (D1 gratis: 5 GB, 100 000 filas escritas/día): 5 códigos nuevos por IP y minuto, 30 por colo y minuto y un cupo diario global (`NEW_SAVES_PER_DAY`, 503 al llenarse). Peor caso sostenido: 5000 × 32 KB ≈ 160 MB/día, un mes para llenar D1. Vigilar el tamaño en el panel de D1 y bajar el cupo si hace falta (es una variable de `wrangler.jsonc`, no requiere tocar código).
- **CSRF / CORS**: la API no manda `Access-Control-Allow-Origin` (todo es del mismo origen). Se rechaza (`403`) lo que llega con un `Origin` distinto o `Sec-Fetch-Site: cross-site/same-site`, y POST/PUT exigen `Content-Type: application/json` (`415`), que obliga a un preflight que nunca se concede: otra web no puede crear ni escribir guardados desde el navegador de un jugador. Métodos no permitidos → `405` con `Allow`.
- **Errores**: mensajes cortos sin detalles; un fallo interno da `500 {"error":"internal"}` y el detalle solo va a `console.error` del Worker (sin IP ni código).
- **Cabeceras de la API**: `nosniff`, CSP `default-src 'none'`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`, HSTS, `Cross-Origin-Resource-Policy: same-origin`, `Cache-Control: no-store`.

## Cuentas y clasificación

Flujo OAuth, cookies y CSRF en [cuentas.md](cuentas.md); antitrampas y moderación en [clasificacion.md](clasificacion.md). Los secretos de Google van con `wrangler secret put`, nunca en el repo; `.dev.vars.example` solo lleva valores falsos. La CSP del juego no cambia.

## Limpieza de guardados abandonados (política; no automatizada todavía)

Los guardados sin actualizar en **12 meses** se pueden borrar (el aviso de privacidad lo avisa: «podrán borrarse»). Hoy no se ejecuta nada: cuando haga falta, a mano (comprobar antes con el `SELECT`):

```powershell
npx wrangler d1 execute SAVES --remote --command "SELECT COUNT(*) FROM saves WHERE updated_at < (unixepoch() - 365*86400) * 1000"
npx wrangler d1 execute SAVES --remote --command "DELETE FROM saves WHERE updated_at < (unixepoch() - 365*86400) * 1000"
```

Después, borrar lo que quede de esas identidades:

```powershell
npx wrangler d1 execute SAVES --remote --command "DELETE FROM scores WHERE player NOT IN (SELECT code_hash FROM saves); DELETE FROM runs WHERE player NOT IN (SELECT code_hash FROM saves); DELETE FROM sessions WHERE player NOT IN (SELECT code_hash FROM saves); DELETE FROM players WHERE id NOT IN (SELECT code_hash FROM saves)"
```

Si se automatiza, un Cron Trigger del Worker que borre por lotes (`… LIMIT 1000`) una vez al día; no hace falta índice en `updated_at` (cada índice cuesta una escritura más por `PUT`).

## Cliente (Godot)

- Lo que llega del servidor pasa por `CloudMerge.sanitize` antes de fusionarse: solo los archivos y secciones conocidos, nombres `[A-Za-z0-9_.-]{1,64}`, números finitos acotados a ±10⁹, textos ≤ 256, listas/diccionarios ≤ 1024 elementos y 3 niveles, tipos obligatorios para lo que Meta y Settings leen con tipo fijo (`CloudMerge.TYPES`) y un ledger con forma `[n, n]`. Un guardado malicioso (alguien te pasa «su» código) no rompe el juego ni deja valores que desborden; como mucho te da progreso inventado.
- ConfigFile escapa claves y valores al guardar (probado: no se puede inyectar `Object(...)` en `progreso.cfg` desde una clave), y de todas formas las claves raras se descartan antes.
- **Sin `JavaScriptBridge.eval`**: el juego usa `JavaScriptBridge.get_interface` (`location`, `navigator.clipboard`, `window.prompt`), así la CSP no necesita `'unsafe-eval'`. No volver a usar `eval` (rompería el juego con la CSP actual).

## Cabeceras de la web (`web/_headers` y `tools/post_export.py`)

- Todo el sitio: `X-Content-Type-Options: nosniff`, `Referrer-Policy: strict-origin-when-cross-origin`, `X-Frame-Options: SAMEORIGIN`, HSTS (1 año) y una `Permissions-Policy` que niega cámara, micro, geolocalización, pagos, USB, etc. (deja `fullscreen`, `gamepad` y `clipboard-write` al propio sitio).
- **CSP del juego** (`/` y `/index.html`), generada por `post_export.py` en cada export: `script-src 'self' 'wasm-unsafe-eval'` + el hash SHA-256 de cada `<script>` en línea (cambian en cada export: llevan los tamaños de los archivos), `style-src 'self'` + hash del `<style>`, `connect-src 'self' https://cdn.anotop.app` (el `.wasm` se descarga con `fetch`), `object-src 'none'`, `base-uri 'self'`, `form-action 'none'`, `frame-ancestors 'self'`. Probada en el export contra `wrangler dev`: carga, `.wasm` desde la CDN, audio, guardado en la nube, Copiar y Pegar, sin violaciones en la consola.
- **Anuncios**: cuando se integre una red, añadir sus orígenes a `script-src`, `frame-src` (hoy `'none'`), `img-src` y `connect-src` en `game_csp()` de `post_export.py`, y revisar la `Permissions-Policy` (algunas redes piden `attribution-reporting` o `browsing-topics`). Actualizar también el aviso de privacidad.
- **Embeber en portales** (itch.io, CrazyGames, Poki…): hoy solo se deja enmarcar en el propio sitio. Para un portal, quitar `X-Frame-Options` de `_headers` y poner su origen en `frame-ancestors` (en `_headers` y en `game_csp()`).
- La CDN (`cdn.anotop.app`, bucket R2 `anotop-assets`): CORS solo `GET/HEAD` desde `https://jugar.anotop.app`, sin listado (la raíz da 404), `r2.dev` desactivado, un solo objeto (el `.wasm`).

## Aviso de privacidad

Página estática `web/privacidad.html` (servida en `/privacidad`, versionada en el repo como excepción de `web/*`), enlazada desde la ventana del guardado en la nube («Qué se guarda (privacidad)»). Si cambia lo que se guarda (anuncios, analítica…), actualizarla antes.

## Repositorio y CI

- Sin secretos en el historial (revisado: tokens, `.env`, `settings.local.json`, claves). `.gitignore` cubre `.env*`, `.dev.vars*`, `*.pem`, `*.key`, `.claude/settings.local.json` y `export_credentials.cfg`.
- `deploy.yml`: `permissions: contents: read`, `persist-credentials: false`, acciones fijadas por SHA, checksum de Godot también con la caché, `wrangler` del `package-lock.json` (sin `wrangler-action` ni `npx wrangler@4` flotante), un despliegue a la vez y una comprobación de que `web/` solo lleva los archivos esperados (nada de mapas de fuentes, tests ni restos). No usa datos del evento (`github.event.*`) en `run:`, así que no hay inyección por títulos o ramas.
- `deploy.yml` lee la lista de contribuidores con `gh api` y el `GITHUB_TOKEN` del propio workflow (solo `contents: read`); si falla, sigue con el archivo del repo.
- `cla.yml` (acuerdo de contribución) corre en `pull_request_target` con permisos de escritura, pero **no hace checkout ni ejecuta código del PR**: solo lee comentarios y escribe las firmas en la rama `cla-signatures`. No añadir pasos que hagan checkout del PR en ese workflow.
- `npm audit`: 0 vulnerabilidades (diciembre de 2026).
- `anotop-redirect` redirige siempre a `https://jugar.anotop.app` (host fijo) y reduce las barras iniciales a una, así que no es una redirección abierta.

