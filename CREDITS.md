# Créditos

## Anotop

- Diseño, código, arte, música y textos: **Kartudev** (<https://github.com/Kartudev>)
  y [quienes han contribuido](https://github.com/Kartudev/anotop/graphs/contributors)
  (también en el juego: *Menú → Contribuir*).
- Licencias: código **AGPL-3.0** ([`LICENSE`](LICENSE)); arte, música, efectos
  propios y textos **CC BY-NC-SA 4.0** ([`LICENSE-ASSETS.md`](LICENSE-ASSETS.md)).

## Terceros

| Qué | Dónde | Autor | Licencia |
|---|---|---|---|
| Motor **Godot Engine** 4.7.2 (va dentro del export web: `index.js`, `index.wasm`) | — | Juan Linietsky, Ariel Manzur y colaboradores de Godot | MIT (<https://godotengine.org/license>). Godot incluye a su vez bibliotecas de terceros con sus licencias: <https://github.com/godotengine/godot/blob/master/COPYRIGHT.txt> |
| Efectos de interfaz «Interface Sounds» 1.0 | `game/assets/audio/sfx/ui_*.ogg` | Kenney (<https://kenney.nl/assets/interface-sounds>) | CC0 1.0 (atribución no obligatoria; se agradece igualmente) |
| Melodía de la **Marcha Real** | `game/assets/audio/music/himno.ogg` | Anónima, s. XVIII | Dominio público. El arreglo chiptune es propio (CC BY-NC-SA 4.0) y no sigue las armonizaciones oficiales |

Detalle de cada archivo de audio (origen, evento y licencia):
[`game/assets/audio/CREDITS.md`](game/assets/audio/CREDITS.md).

## Herramientas y servicios (no se distribuyen con el juego)

- [Cloudflare Workers, D1 y R2](https://www.cloudflare.com/) (alojamiento, API de
  guardado y CDN) y [Wrangler](https://github.com/cloudflare/workers-sdk)
  (MIT OR Apache-2.0).
- [Vitest](https://vitest.dev/) y `@cloudflare/vitest-plugin` (MIT) para los tests
  del Worker.
- Python, [Pillow](https://python-pillow.org/), [NumPy](https://numpy.org/) y
  [FFmpeg](https://ffmpeg.org/) para generar el arte y el audio.

## Inspiración

Anotop es un *survivors-like*: el género lo popularizó *Vampire Survivors*
(poncle). Anotop no usa nada de ese juego (ni arte, ni sonidos, ni código, ni
nombres); solo comparte el género.
