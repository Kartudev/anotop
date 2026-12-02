# Anotop

Juego web hecho con Godot, servido en https://jugar.anotop.app (Cloudflare Workers + Access).

- `game/`  proyecto Godot
- `web/`   export Web (lo que se publica)
- Despliegue: al publicar una *Release* en GitHub, Actions ejecuta `wrangler deploy`.
- Secrets necesarios: `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID`.
- Nota: el `.wasm` de Godot puede superar 25 MiB; en ese caso va a R2.
