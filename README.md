# Anotop

Juego web hecho con Godot, servido en https://jugar.anotop.app (Cloudflare Workers + Access). Survivors-like satírico sobre la política española (todo ficticio, solo apodos).

- `game/`  proyecto Godot (ver [`game/README.md`](game/README.md))
- `game/data/`  contenido en JSON: personajes, armas, pasivas, enemigos y fases (formato en [`game/data/README.md`](game/data/README.md))
- `tools/art/`  generador del pixel art y la fuente (`python tools/art/generate.py`)
- `web/`   export Web (lo que se publica)
- Despliegue: al publicar una *Release* en GitHub, Actions exporta, sube el `.wasm` a R2 y ejecuta `wrangler deploy`.
- Secrets necesarios: `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID`.
- Nota: el `.wasm` de Godot supera 25 MiB; va a R2 (`tools/post_export.py`).
- Pantalla: el juego llena toda la ventana (escala entera o fraccional con `Nearest`) y la plantilla del export (`game/web_shell.html`) reserva huecos para anuncios: `#ad-left`, `#ad-right` y `#ad-bottom`. Ver [Pantalla y escalado](game/README.md#pantalla-y-escalado).
- El deckbuilder anterior (v0.3.1) está en el historial de git; el creador de cartas (`tools/card-maker/`) se retiró con él.

## Guardado en la nube

El progreso (comisiones, mejoras, mapas, modos, logros y fusiones descubiertas) se puede sincronizar entre dispositivos con un **código de sincronización**, sin cuentas ni correos. En el juego: indicador «Nube: …» arriba a la derecha del menú, o *Opciones → Guardado en la nube…*.

### Arquitectura

- **Worker `anotop-jugar`** (`wrangler.jsonc`, `main: worker/src/index.js`): `/api/*` lo atiende la API (`worker/src/api.js`, `run_worker_first`); el resto son los assets de `./web` (`env.ASSETS`). Mismo origen que el juego, así que no hay CORS y la cookie de Cloudflare Access viaja sola.
- **D1** (binding `SAVES`, base `anotop-saves`, esquema en `migrations/`): una fila por código con `code_hash` (SHA-256 del código canónico; el código en claro no se guarda nunca), `data` (blob JSON), `version`, fechas y la ventana del límite de escrituras. Sin IPs ni datos personales.
- **Endpoints**:
  - `POST /api/save/new` (cuerpo opcional `{data}`) → `201 {code, version, updated_at}`
  - `GET /api/save/:code` → `{version, updated_at, data}` o `404`
  - `PUT /api/save/:code` con `{version, data}` → `{version, updated_at}`; si `version` no es la actual, `409` con lo que hay (concurrencia optimista: el cliente fusiona y reintenta).
- **Códigos**: `PALABRA-XXXX-XXXX-XXXX` (p. ej. `CONGRESO-V4Q3-7J8T-8C2H`): una de 32 palabras temáticas + 12 caracteres de un alfabeto de 30 sin ambiguos (sin `0 O 1 I L U`) ≈ 64 bits. Se aceptan en minúsculas, con espacios o sin guiones.
- **Límites**: 32 KB por guardado, JSON objeto con `v` entero y anidación ≤ 16; 30 escrituras por código y minuto (contador en la propia fila); 60 peticiones por IP y minuto en toda la API y 5 códigos nuevos por IP y minuto con el [Rate Limiting de Workers](https://developers.cloudflare.com/workers/runtime-apis/bindings/rate-limit/) (bindings `RATE_LIMITER` y `NEW_LIMITER`, en memoria: no persisten la IP); 30 códigos nuevos por minuto y colo (`NEW_GLOBAL_LIMITER`) y un cupo diario global de códigos nuevos (`vars.NEW_SAVES_PER_DAY`, 5000; tabla `counters` de D1). Detalles en [Seguridad](#seguridad).
- **Cliente** (Godot): autoload `CloudSave` (`game/scripts/core/cloud_save.gd`, red y estado propio en `user://nube.cfg`), fusión en `CloudMerge` (`game/scripts/core/cloud_merge.gd`, estático y testeable) y la ventana `CloudPanel` (`game/scripts/ui/cloud_panel.gd`). El guardado local (`progreso.cfg`, IndexedDB en el navegador) sigue siendo la copia de trabajo y el respaldo sin conexión. Sincroniza al abrir el juego (descarga, fusiona, sube si hay algo nuevo) y tras cada `Meta.changed` (fin de partida, compra, logro...) con 4 s de retardo; sin red reintenta cada 60 s. Solo en el export Web (o con `--nube=<origen>` para probar desde el editor); en el editor y en headless no hace nada.
- En el navegador, «Pegar» abre el cuadro de texto del sistema (`window.prompt`), que deja pegar también en el móvil; con teclado se puede escribir en el campo.

### Reglas de fusión

El blob lleva los ConfigFile tal cual (`files`: `progreso.cfg` entero y la sección `guia` de `ajustes.cfg`), un `ledger` y unas `epochs`. Las reglas van por `archivo/sección/clave` en `CloudMerge.SCHEMA`; lo que no aparece usa la regla genérica, así que los campos nuevos (los logros, por ejemplo) se sincronizan sin tocar la fusión:

| Regla | Para | Cómo |
|---|---|---|
| `deep` (por defecto) | desbloqueos, mapas ganados, contadores de logros, fusiones descubiertas, secciones desconocidas | números: máximo; booleanos: OR; diccionarios: clave a clave; listas: unión; texto: el local (o el remoto si no hay) |
| `counter` | `cartera/ganadas`, `cartera/partidas` | cada dispositivo suma su parte en el ledger (`[suma, resta]`, solo crecen); valor = Σsuma − Σresta |
| `balance` | `cartera/comisiones` | el ledger lleva *comisiones + gastado(mejoras)*, que no cambia al comprar ni al reembolsar; saldo = ledger − gastado(mejoras fusionadas) |
| `levels` | `mejoras/compras` | máximo por mejora; reembolsar sube la época y la época mayor gana entera |
| `local` | `modos/elegidos` | preferencia de cada dispositivo (la remota solo si aquí no hay) |
| `deep` | `logros/progreso` (contadores de logros) | máximo por contador (los «max_*» y los que suman en cada partida) |
| `deep` | `logros/hechos` (logros conseguidos) | unión |

**Logros y comisiones**: cada logro paga 1 comisión (`achievements.json` → `reward`) y suma a «ganadas». Esos premios no entran en el ledger: la cantidad del ledger les resta `reward × |hechos|` y el valor fusionado se la vuelve a sumar con los `hechos` fusionados (`CloudMerge.REWARDS`). Así un logro conseguido en dos dispositivos sin conexión se cobra una sola vez, y uno conseguido en un solo dispositivo llega a los demás con su comisión.

Consecuencias: las comisiones ganadas en dos dispositivos se suman; lo gastado en dos dispositivos se descuenta de las mejoras que quedan (comprar la misma mejora en los dos se cobra una vez); nunca se crean comisiones de la nada. Si se gasta lo mismo dos veces sin conexión, el saldo queda en 0 con una deuda oculta que se paga con lo próximo que se gane. Repetir una sincronización no cambia nada (idempotente). Un cliente viejo que no conoce un campo no lo borra de la nube. Para que un campo nuevo se **sume** entre dispositivos en vez de tomar el máximo, añádelo a `SCHEMA` como `counter`.

### Crear la base D1 (una vez)

```powershell
npx wrangler d1 create anotop-saves
```

Copia el `database_id` que devuelve en `wrangler.jsonc` (`d1_databases[0].database_id`; la de producción ya está: `34f6cac4-…`, región WEUR) y aplica el esquema:

```powershell
npx wrangler d1 migrations apply SAVES --remote
```

El workflow de despliegue ejecuta los tests del Worker y aplica las migraciones pendientes (`d1 migrations apply SAVES --remote`) antes de `wrangler deploy`. El token de `CLOUDFLARE_API_TOKEN` necesita permiso de edición de D1.

### En local

```powershell
npm install
npm test
npx wrangler d1 migrations apply SAVES --local
npx wrangler dev
```

`npm test` ejecuta los tests del Worker (`worker/test/`, Vitest en el runtime de Workers con `@cloudflare/vitest-plugin`). Para probar el juego contra `wrangler dev`: exporta a Web, ejecuta `python tools/post_export.py --cdn http://127.0.0.1:8790` y sirve `build/r2` en ese puerto con CORS (el `.wasm` no va en los assets), y abre `http://127.0.0.1:8787/`. `post_export.py` también escribe la CSP del juego en `web/_headers` (con los hashes del `index.html` recién exportado): `wrangler dev` no recarga `_headers` en caliente, así que reinícialo tras cada export, y no subas al repo el bloque «CSP del juego» que queda al final de `_headers`. Para tener dos «dispositivos» en el mismo navegador, usa `127.0.0.1` y `localhost` (son orígenes distintos, cada uno con su IndexedDB).

## Seguridad

Auditoría previa a abrir el juego al público (diciembre de 2026). Resumen de las defensas y de lo que hay que mantener.

### API de guardado (`worker/src/api.js`)

- **Códigos**: generados con `crypto.getRandomValues` (CSPRNG) sin sesgo de módulo; ≈ 64 bits. Con un millón de guardados, acertar uno al azar cuesta ~1,8·10¹³ intentos de media: la enumeración no es viable aunque la API distinga «existe» (200) de «no existe» (404), así que no se oculta esa diferencia. El código se normaliza antes de usarse y en D1 solo está su SHA-256.
- **SQL**: todas las consultas son sentencias preparadas con parámetros (`?1`…); el código llega ya normalizado a un alfabeto cerrado.
- **Concurrencia**: `UPDATE … WHERE version = ?` (optimista); una versión vieja da `409` con lo actual. El contador por código solo sube en escrituras buenas.
- **Cuerpos**: se leen en streaming con tope (MAX_BYTES + 1 KB) aunque no haya `content-length`, y se rechaza UTF-8 inválido, JSON que no sea objeto, `v` no entero, más de 32 KB o más de 16 niveles.
- **Abuso de almacenamiento** (D1 gratis: 5 GB, 100 000 filas escritas/día): 5 códigos nuevos por IP y minuto, 30 por colo y minuto y un cupo diario global (`NEW_SAVES_PER_DAY`, 503 al llenarse). Peor caso sostenido: 5000 × 32 KB ≈ 160 MB/día, un mes para llenar D1. Vigilar el tamaño en el panel de D1 y bajar el cupo si hace falta (es una variable de `wrangler.jsonc`, no requiere tocar código).
- **CSRF / CORS**: la API no manda `Access-Control-Allow-Origin` (todo es del mismo origen). Se rechaza (`403`) lo que llega con un `Origin` distinto o `Sec-Fetch-Site: cross-site/same-site`, y POST/PUT exigen `Content-Type: application/json` (`415`), que obliga a un preflight que nunca se concede: otra web no puede crear ni escribir guardados desde el navegador de un jugador. Métodos no permitidos → `405` con `Allow`.
- **Errores**: mensajes cortos sin detalles; un fallo interno da `500 {"error":"internal"}` y el detalle solo va a `console.error` del Worker (sin IP ni código).
- **Cabeceras de la API**: `nosniff`, CSP `default-src 'none'`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`, HSTS, `Cross-Origin-Resource-Policy: same-origin`, `Cache-Control: no-store`.

### Limpieza de guardados abandonados (política; no automatizada todavía)

Los guardados sin actualizar en **12 meses** se pueden borrar (el aviso de privacidad lo avisa: «podrán borrarse»). Hoy no se ejecuta nada: cuando haga falta, a mano (comprobar antes con el `SELECT`):

```powershell
npx wrangler d1 execute SAVES --remote --command "SELECT COUNT(*) FROM saves WHERE updated_at < (unixepoch() - 365*86400) * 1000"
npx wrangler d1 execute SAVES --remote --command "DELETE FROM saves WHERE updated_at < (unixepoch() - 365*86400) * 1000"
```

Si se automatiza, un Cron Trigger del Worker que borre por lotes (`… LIMIT 1000`) una vez al día; no hace falta índice en `updated_at` (cada índice cuesta una escritura más por `PUT`).

### Cliente (Godot)

- Lo que llega del servidor pasa por `CloudMerge.sanitize` antes de fusionarse: solo los archivos y secciones conocidos, nombres `[A-Za-z0-9_.-]{1,64}`, números finitos acotados a ±10⁹, textos ≤ 256, listas/diccionarios ≤ 1024 elementos y 3 niveles, tipos obligatorios para lo que Meta y Settings leen con tipo fijo (`CloudMerge.TYPES`) y un ledger con forma `[n, n]`. Un guardado malicioso (alguien te pasa «su» código) no rompe el juego ni deja valores que desborden; como mucho te da progreso inventado.
- ConfigFile escapa claves y valores al guardar (probado: no se puede inyectar `Object(...)` en `progreso.cfg` desde una clave), y de todas formas las claves raras se descartan antes.
- **Sin `JavaScriptBridge.eval`**: el juego usa `JavaScriptBridge.get_interface` (`location`, `navigator.clipboard`, `window.prompt`), así la CSP no necesita `'unsafe-eval'`. No volver a usar `eval` (rompería el juego con la CSP actual).

### Cabeceras de la web (`web/_headers` y `tools/post_export.py`)

- Todo el sitio: `X-Content-Type-Options: nosniff`, `Referrer-Policy: strict-origin-when-cross-origin`, `X-Frame-Options: SAMEORIGIN`, HSTS (1 año) y una `Permissions-Policy` que niega cámara, micro, geolocalización, pagos, USB, etc. (deja `fullscreen`, `gamepad` y `clipboard-write` al propio sitio).
- **CSP del juego** (`/` y `/index.html`), generada por `post_export.py` en cada export: `script-src 'self' 'wasm-unsafe-eval'` + el hash SHA-256 de cada `<script>` en línea (cambian en cada export: llevan los tamaños de los archivos), `style-src 'self'` + hash del `<style>`, `connect-src 'self' https://cdn.anotop.app` (el `.wasm` se descarga con `fetch`), `object-src 'none'`, `base-uri 'self'`, `form-action 'none'`, `frame-ancestors 'self'`. Probada en el export contra `wrangler dev`: carga, `.wasm` desde la CDN, audio, guardado en la nube, Copiar y Pegar, sin violaciones en la consola.
- **Anuncios**: cuando se integre una red, añadir sus orígenes a `script-src`, `frame-src` (hoy `'none'`), `img-src` y `connect-src` en `game_csp()` de `post_export.py`, y revisar la `Permissions-Policy` (algunas redes piden `attribution-reporting` o `browsing-topics`). Actualizar también el aviso de privacidad.
- **Embeber en portales** (itch.io, CrazyGames, Poki…): hoy solo se deja enmarcar en el propio sitio. Para un portal, quitar `X-Frame-Options` de `_headers` y poner su origen en `frame-ancestors` (en `_headers` y en `game_csp()`).
- La CDN (`cdn.anotop.app`, bucket R2 `anotop-assets`): CORS solo `GET/HEAD` desde `https://jugar.anotop.app`, sin listado (la raíz da 404), `r2.dev` desactivado, un solo objeto (el `.wasm`).

### Aviso de privacidad

Página estática `web/privacidad.html` (servida en `/privacidad`, versionada en el repo como excepción de `web/*`), enlazada desde la ventana del guardado en la nube («Qué se guarda (privacidad)»). Si cambia lo que se guarda (anuncios, analítica…), actualizarla antes.

### Repositorio y CI

- Sin secretos en el historial (revisado: tokens, `.env`, `settings.local.json`, claves). `.gitignore` cubre `.env*`, `.dev.vars*`, `*.pem`, `*.key`, `.claude/settings.local.json` y `export_credentials.cfg`.
- `deploy.yml`: `permissions: contents: read`, `persist-credentials: false`, acciones fijadas por SHA, checksum de Godot también con la caché, `wrangler` del `package-lock.json` (sin `wrangler-action` ni `npx wrangler@4` flotante), un despliegue a la vez y una comprobación de que `web/` solo lleva los archivos esperados (nada de mapas de fuentes, tests ni restos). No usa datos del evento (`github.event.*`) en `run:`, así que no hay inyección por títulos o ramas.
- `npm audit`: 0 vulnerabilidades (diciembre de 2026).
- `anotop-redirect` redirige siempre a `https://jugar.anotop.app` (host fijo) y reduce las barras iniciales a una, así que no es una redirección abierta.

