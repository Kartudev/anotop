# Anotop

Juego web hecho con Godot, servido en https://jugar.anotop.app (Cloudflare Workers + Access).

- `game/`  proyecto Godot (ver [`game/README.md`](game/README.md))
- `game/cards/`  cartas, una por archivo JSON (formato en [`game/cards/README.md`](game/cards/README.md))
- `tools/card-maker/`  creador de cartas: abre `index.html` con doble clic ([README](tools/card-maker/README.md))
- `tools/art/`  generador del pixel art y la fuente (`python tools/art/generate.py`)
- `web/`   export Web (lo que se publica)
- Despliegue: al publicar una *Release* en GitHub, Actions ejecuta `wrangler deploy`.
- Secrets necesarios: `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID`.
- Nota: el `.wasm` de Godot puede superar 25 MiB; en ese caso va a R2.
