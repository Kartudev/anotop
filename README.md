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
- **Límites**: 64 KB por guardado, JSON objeto con `v` numérico y anidación ≤ 16; 30 escrituras por código y minuto (contador en la propia fila); 60 peticiones por IP y minuto con el [Rate Limiting de Workers](https://developers.cloudflare.com/workers/runtime-apis/bindings/rate-limit/) (binding `RATE_LIMITER`, en memoria: no persiste la IP).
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

`npm test` ejecuta los tests del Worker (`worker/test/`, Vitest en el runtime de Workers con `@cloudflare/vitest-plugin`). Para probar el juego contra `wrangler dev`: exporta a Web, ejecuta `python tools/post_export.py --cdn http://127.0.0.1:8790` y sirve `build/r2` en ese puerto con CORS (el `.wasm` no va en los assets), y abre `http://127.0.0.1:8787/`. Para tener dos «dispositivos» en el mismo navegador, usa `127.0.0.1` y `localhost` (son orígenes distintos, cada uno con su IndexedDB).
