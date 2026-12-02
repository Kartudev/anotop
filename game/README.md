# Anotop (juego)

Roguelike de cartas por turnos estilo *Slay the Spire*, sátira ficticia de la política española (sin nombres reales). Esta es la **base**: combate, 10 cartas y 2 enemigos placeholder.

- Motor: Godot 4.7.2 (renderer Compatibility/GL, apto para Web).
- Resolución base 1280x720, `canvas_items` + `expand` (se adapta al navegador).

## Estructura

- `scenes/` escena principal (`main.tscn`).
- `scripts/data/` clases `Resource`: `CardData`, `EnemyData`, `IntentData`, `PlayerData`.
- `scripts/combat/combat.gd` núcleo del combate (sin UI).
- `scripts/ui/main.gd` pantalla de combate (UI por código).
- `data/` cartas (`cards/`), enemigos (`enemies/`) y `player.tres` (mazo inicial). Para añadir contenido, crea un `.tres` nuevo.
- `assets/` arte y audio (de momento vacío; el arte es placeholder).

## Abrir y ejecutar

1. Abre Godot 4.7.x, *Importar* y elige `game/project.godot`.
2. Pulsa F5.

## Exportar a Web (single-thread)

Requiere las plantillas de exportación de la misma versión (Editor > Administrar plantillas de exportación). El preset `Web` ya está en `export_presets.cfg` (sin threads ni extensions, salida a `../web/index.html`).

```powershell
godot --headless --path game --export-release Web
```

No cambies `variant/thread_support` ni `extensions_support`: así no hacen falta cabeceras COOP/COEP (necesario para poder poner anuncios).

### Despliegue (.wasm en R2)

El `.wasm` (~38 MB) supera el límite de 25 MiB de Cloudflare static assets, así que no va en el Worker. `tools/post_export.py` (lo ejecuta el CI tras el export) lo mueve a `build/r2/index.<hash>.wasm` y deja `web/index.html` cargándolo desde `https://cdn.anotop.app/` (bucket R2 `anotop-assets`). `web/` es salida generada y no se versiona (solo `_headers` y `.assetsignore`). Para probarlo en local: `python tools/post_export.py` desde la raíz tras exportar (usa `--cdn` para otra URL).
