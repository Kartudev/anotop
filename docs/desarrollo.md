# Desarrollo y despliegue

Guía técnica del repositorio. Para empezar a contribuir, lee antes
[`CONTRIBUTING.md`](../CONTRIBUTING.md); el detalle del juego (motor, armas,
datos, pantalla) está en [`game/README.md`](../game/README.md) y el formato de
los datos en [`game/data/README.md`](../game/data/README.md).

## Repositorio

- `game/`  proyecto Godot (ver [`game/README.md`](../game/README.md))
- `game/data/`  contenido en JSON: personajes, armas, pasivas, enemigos y fases (formato en [`game/data/README.md`](../game/data/README.md))
- `tools/art/`  generador del pixel art y la fuente (`python tools/art/generate.py`); `tools/audio/compose.py`, de la música y los efectos
- `worker/`, `migrations/`, `wrangler.jsonc`  Worker de Cloudflare (assets + API `/api/*` del guardado en la nube, D1); `redirect/`, la redirección de `anotop.app`
- `web/`   export Web (lo que se publica; generado, solo se versionan `_headers`, `.assetsignore`, `privacidad.html` y `og.png`)
- `docs/`  documentación técnica y capturas
- Despliegue (`.github/workflows/deploy.yml`): al publicar una *Release* en GitHub, Actions regenera la lista de contribuidores, exporta, sube el `.wasm` a R2, pasa los tests del Worker, aplica las migraciones de D1 y ejecuta `wrangler deploy`.
- Secrets necesarios: `CLOUDFLARE_API_TOKEN` (con edición de Workers, R2 y D1) y `CLOUDFLARE_ACCOUNT_ID`. Un fork no los tiene: el workflow de despliegue solo sirve para el juego oficial.
- Nota: el `.wasm` de Godot supera 25 MiB; va a R2 (`tools/post_export.py`).
- Pantalla: el juego llena toda la ventana (escala entera o fraccional con `Nearest`) y la plantilla del export (`game/web_shell.html`) reserva huecos para anuncios: `#ad-left`, `#ad-right` y `#ad-bottom`. Ver [Pantalla y escalado](../game/README.md#pantalla-y-escalado).
- El deckbuilder anterior (v0.3.1) está en el historial de git; el creador de cartas (`tools/card-maker/`) se retiró con él.

Más documentación técnica:

- [Guardado en la nube](guardado-nube.md): API, códigos, reglas de fusión y D1.
- [Cuentas de Google](cuentas.md): inicio de sesión, credenciales y proveedor falso para pruebas.
- [Clasificaciones](clasificacion.md): reglas, antitrampas y moderación.
- [Seguridad](seguridad.md): defensas de la API, CSP, cabeceras y CI.

## En local

```powershell
npm install
npm test
npx wrangler d1 migrations apply SAVES --local
npx wrangler dev
```

`npm test` ejecuta los tests del Worker (`worker/test/`, Vitest en el runtime de Workers con `@cloudflare/vitest-plugin`). Para probar el juego contra `wrangler dev`: exporta a Web, ejecuta `python tools/post_export.py --cdn http://127.0.0.1:8790` y sirve `build/r2` en ese puerto con CORS (el `.wasm` no va en los assets), y abre `http://127.0.0.1:8787/`. `post_export.py` también escribe la CSP del juego en `web/_headers` (con los hashes del `index.html` recién exportado): `wrangler dev` no recarga `_headers` en caliente, así que reinícialo tras cada export, y no subas al repo el bloque «CSP del juego» que queda al final de `_headers`. Para tener dos «dispositivos» en el mismo navegador, usa `127.0.0.1` y `localhost` (son orígenes distintos, cada uno con su IndexedDB).

## Contribuidores en el juego

La pantalla *Menú → Contribuir* lee `game/data/contributors.json` (formato en
[`game/data/README.md`](../game/data/README.md#contribuidores-contributorsjson)).
El juego **no** llama a la API de GitHub (la CSP solo deja `connect-src 'self'`
y la CDN): el workflow de despliegue regenera el archivo antes de exportar con

```sh
gh api --paginate repos/<dueño>/<repo>/contributors > contribuidores.json
python3 tools/update_contributors.py contribuidores.json
```

que descarta los bots y nombres raros y ordena por aportaciones. Si la llamada
o el script fallan, el paso avisa y se exporta el archivo del repo tal cual.
Para actualizarlo a mano, los mismos dos comandos (con `gh` autenticado).

Los enlaces de la pantalla (perfil, repositorio, `CONTRIBUTING.md`) se abren con
`OS.shell_open`, que en el navegador es `window.open` (una pestaña nueva): es
navegación, no una petición, así que `connect-src` no la limita.

## CLA (acuerdo de contribución)

`.github/workflows/cla.yml` usa
[contributor-assistant/github-action](https://github.com/contributor-assistant/github-action)
(fijada por SHA, v2.6.1). Pide a cada autor de un PR que firme
[`CLA.md`](../CLA.md) con un comentario y guarda las firmas en este mismo
repositorio, en `signatures/version1/cla.json` de la rama **`cla-signatures`**
(no protegida, aparte de `main`). Usa el `GITHUB_TOKEN` del workflow: no hace
falta ningún secreto. Pasos manuales, una vez:

1. Crear la rama `cla-signatures` desde `main` (sin protección de rama).
2. *Settings → Actions → General → Workflow permissions*: si está en «Read
   repository contents», el workflow ya pide sus permisos explícitos; no hay
   que cambiar nada, pero no debe estar bloqueado por una política de la
   organización.
3. Opcional: en la protección de `main`, marcar el check **CLAAssistant** como
   obligatorio.

Kartudev y los bots están en la lista de exentos (`allowlist`).
