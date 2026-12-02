# Anotop (juego)

Roguelike de cartas por turnos, sátira ficticia de la política española: **sin nombres reales**, solo arquetipos y apodos. Una partida son 3 actos (Las calles, Campaña, La Moncloa) de 3 niveles cada uno; el último nivel de cada acto es un jefe.

- Motor: Godot 4.7.2 (renderer Compatibility/GL, apto para Web).
- **Pixel art**: viewport base **640x360**, stretch `viewport` + aspecto `keep` + escalado **entero**, filtro de texturas `Nearest`, snap 2D. Ventana de escritorio 1280x720.
- Fuente bitmap propia (`assets/fonts/anotop_pixel.fnt`, CC0, generada por script), tamaños 11 y 22 (x2).

## Estructura

| Carpeta | Contenido |
|---|---|
| `cards/` | **Una carta por archivo JSON**. Detección automática. Formato en [`cards/README.md`](cards/README.md). |
| `data/characters/` | Personajes: retrato, vida, energía, estados iniciales y mazo inicial. |
| `data/enemies/` | Enemigos: vida, patrón (`cycle`/`random`) e intenciones (con los mismos efectos que las cartas). |
| `data/acts/` | Actos y niveles: nombre, fondo, enemigos e intro de cada nivel. |
| `data/statuses.json` | Estados (Fuerza, Cintura, Vulnerable...). |
| `data/card_vocabulary.json` | Contrato del formato de cartas: acciones, objetivos, eventos, condiciones. |
| `scripts/core/` | `GameData` (carga y valida todo el JSON), autoloads `Database` y `Run` (estado de la partida). |
| `scripts/combat/` | Combate sin UI: `combat.gd`, `unit.gd`, bus de eventos tipado (`combat_event*.gd`). |
| `scripts/cards/` | `CardDef` (definición), `CardInstance` (copia en combate), `PowerInstance`. |
| `scripts/ui/` | Autoload `UI` (tema compartido, rejilla de espaciado y helpers), `card_view.gd`, `tip_box.gd` (tooltips ricos) y las pantallas en `screens/`. |
| `scenes/` | Una escena mínima por pantalla: menú, selección de personaje, mapa, combate, recompensa, final. |
| `assets/` | Arte generado (`portraits/`, `enemies/`, `backgrounds/`, `icons/`, `ui/`, `fonts/`). |
| `tests/` | Tests headless (no se exportan). |

Flujo: menú → selección de personaje → mapa del acto → combate → recompensa (elige 1 de 3 cartas) → siguiente nivel... → final.

### Bus de eventos

Todo cambio de estado del combate pasa por `Combat._emit()`, que lo publica en `CombatEventBus` (señal `event_emitted`, `subscribe(tipo, callable)`, historial) y después dispara los triggers de los poderes. Los tipos están en `CombatEvent.Type` y los payloads tipados en `combat_events.gd` (`Ev.Damage`, `Ev.Card`, `Ev.Status`...). La UI solo escucha el bus.

## Abrir y ejecutar

1. Abre Godot 4.7.x, *Importar* y elige `game/project.godot`.
2. Pulsa F5.

Atajos de desarrollo (argumentos tras `--`):

```powershell
godot --path game -- --start=perro_farsez --act=1 --level=0
```

`--give=<id,id>` añade cartas al mazo, `--draw=N` roba N más y `--stat=<estado:n,...>` pone estados a todos (pruebas de UI); `--start=<personaje>` empieza partida y va directo al combate; `--act`/`--level` (desde 0) eligen el nivel; `--scene=res://scenes/<x>.tscn` abre otra escena; `--shot=<png>` guarda una captura tras `--frames=N` (60) y sale; con `--shot`, `--click_card=N` juega antes las N primeras cartas de la mano.

## Guía de UI

Todo el estilo vive en `UI._make_theme()` (autoload `UI`): botones con variaciones `PrimaryButton` (acción recomendada, tinta sobre dorado) y `GhostButton` (secundaria), etiquetas `TitleLabel`/`HeadingLabel`/`DimLabel`, `PaperPanel` (papel claro con tinta para cartas y notas) y tooltips. Márgenes: múltiplos de 4 (`UI.S1..S4`). Texto sobre fondos de escena siempre en una banda oscura; el texto en papel usa `C_INK`. Los nombres largos pasan por `UI.fit_label` (2 líneas y «…»; el nombre completo sale en el tooltip). Las palabras clave de las cartas (Bloqueo, Agotar y los estados de `statuses.json`) se resaltan solas y se explican en el tooltip.

## Animaciones e intenciones

El combate sigue siendo síncrono; la pantalla de combate engancha el bus de eventos y encola animaciones («cues») que se reproducen en orden (embestida, golpe, números flotantes, bloqueo/curación/estados, muerte y entrada de enemigos, cartas mano↔pilas, carteles de turno). El refresco de la UI va al final de la cola, así que la vida y la mano cambian cuando acaba su animación. Botón «Anim» (normal / rápida / off) y Espacio para saltar la animación en curso. Las transiciones de pantalla son un fundido en `UI.transition_to` (lo usa `Run.goto`).

`IntentInfo.describe()` (solo lectura) genera el detalle de la intención de cada enemigo (icono, daño con golpes, bloqueo, estados que aplica con stacks, invocación) para el chip y su tooltip; tocar al enemigo (táctil) fija el mismo detalle en pantalla.

## Tests

```powershell
godot --headless --path game --script res://tests/run_tests.gd
```

Valida todos los datos y cartas, comprueba que el vocabulario coincide con el código (acciones y eventos), prueba los poderes de ejemplo y simula combates y una partida completa.

## Arte

Todo el arte es pixel art generado por script (Pillow), así que se puede regenerar o retocar en código:

```powershell
python tools/art/generate.py
```

Escribe retratos (48x48), enemigos, fondos de nivel (320x180, se dibujan a x2), iconos (9x9), el título y la fuente (`tools/art/font.py`).

## Exportar a Web (single-thread)

Requiere las plantillas de exportación de la misma versión (Editor > Administrar plantillas de exportación). El preset `Web` ya está en `export_presets.cfg` (sin threads ni extensions, salida a `../web/index.html`). Incluye `cards/*.json` y `data/*.json` (filtro de no-recursos) y excluye `tests/`.

```powershell
godot --headless --path game --export-release Web
```

No cambies `variant/thread_support` ni `extensions_support`: así no hacen falta cabeceras COOP/COEP (necesario para poder poner anuncios).

### Despliegue (.wasm en R2)

El `.wasm` (~38 MB) supera el límite de 25 MiB de Cloudflare static assets, así que no va en el Worker. `tools/post_export.py` (lo ejecuta el CI tras el export) lo mueve a `build/r2/index.<hash>.wasm` y deja `web/index.html` cargándolo desde `https://cdn.anotop.app/` (bucket R2 `anotop-assets`). `web/` es salida generada y no se versiona (solo `_headers` y `.assetsignore`). Para probarlo en local: `python tools/post_export.py` desde la raíz tras exportar (usa `--cdn` para otra URL).
