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
