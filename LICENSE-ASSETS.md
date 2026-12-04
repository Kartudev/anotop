# Licencias de Anotop: qué cubre cada una

Anotop tiene **dos licencias**: una para el código y otra para el contenido
(arte, música, sonido y textos). Además hay material de terceros con su propia
licencia y una marca que no cubre ninguna de las dos.

| Qué | Licencia | Texto |
|---|---|---|
| Código | **GNU AGPL-3.0** (solo la versión 3) | [`LICENSE`](LICENSE) |
| Arte, música, efectos de sonido propios, textos, diálogos y documentación | **CC BY-NC-SA 4.0** | este archivo y <https://creativecommons.org/licenses/by-nc-sa/4.0/legalcode.es> |
| Material de terceros | La suya (CC0, MIT…) | [`CREDITS.md`](CREDITS.md) |
| Nombre «Anotop» y su logo | **Reservados**: ninguna licencia los cubre | [Marca](#marca) |

Titular de los derechos: **Kartudev** (<https://github.com/Kartudev>) y, en su
caso, quienes hayan contribuido (ver [`CONTRIBUTING.md`](CONTRIBUTING.md)).

## Código: GNU AGPL-3.0

Todo lo que se ejecuta o sirve para construir el juego, salvo lo que la tabla
de contenido de abajo marca como asset:

- `game/scripts/**`, `game/tests/**`, `game/scenes/**` (escenas `.tscn`),
  `game/project.godot`, `game/export_presets.cfg`, `game/web_shell.html` y los
  archivos de metadatos de Godot (`*.import`, `*.uid`).
- `worker/**`, `redirect/**`, `migrations/**`, `wrangler.jsonc`,
  `vitest.config.js`, `package.json`, `package-lock.json`.
- `tools/**`, incluidos los **generadores** `tools/art/*.py` y
  `tools/audio/compose.py`, y `tools/post_export.py`.
- `.github/**` (workflows y plantillas), `web/_headers`, `web/.assetsignore`.

La AGPL obliga, entre otras cosas, a ofrecer el código fuente completo
(con tus cambios) a quien juegue a una versión modificada a través de la red.

## Contenido: CC BY-NC-SA 4.0

Licencia [Creative Commons Atribución-NoComercial-CompartirIgual 4.0
Internacional](https://creativecommons.org/licenses/by-nc-sa/4.0/deed.es)
([texto legal](https://creativecommons.org/licenses/by-nc-sa/4.0/legalcode.es)).
Cubre:

- **Arte**: todo `game/assets/**` salvo el audio de terceros y la fuente (ver
  excepciones): retratos, sprites, armas, fondos, decorado, iconos, interfaz y
  logo (el logo, además, es marca reservada). También `game/icon.png`,
  `web/og.png` y las capturas de `docs/`.
- **Música y efectos propios**: `game/assets/audio/music/**` y
  `game/assets/audio/sfx/**` salvo `sfx/ui_*.ogg` (Kenney, CC0).
- **Textos y diseño de contenido**: todos los JSON de `game/data/` (nombres,
  descripciones, frases y diálogos de los candidatos, armas, rivales, mapas,
  objetos, logros, notas de parche…) y los textos que el juego muestra desde los
  scripts (`game/scripts/**`: el código es AGPL, pero las frases y los nombres de
  ficción que contiene se pueden reutilizar también bajo esta licencia).
- **Documentación**: `README.md`, `docs/**`, los `README.md` de `game/` y
  `game/data/`, `CONTRIBUTING.md`, `SECURITY.md` y `web/privacidad.html`.

### Lo generado por código

`tools/art/*.py` y `tools/audio/compose.py` son **código (AGPL-3.0)**, pero lo
que producen (los PNG, la fuente y los OGG de `game/assets/`) es **contenido
(CC BY-NC-SA 4.0)**: los dibujos, las melodías y los sonidos están descritos en
esos scripts, así que regenerarlos no cambia su licencia. Si usas los
generadores para hacer arte o música nuevos *con tus propios datos*, lo que
salga es tuyo.

### Excepciones (terceros y casos especiales)

- `game/assets/audio/sfx/ui_*.ogg`: Kenney, «Interface Sounds», **CC0 1.0**.
- `game/assets/fonts/**` (fuente pixel generada por `tools/art/font.py`):
  **CC0 1.0**, como se publicó desde el principio. Úsala para lo que quieras.
- Melodía de la **Marcha Real** (en `game/assets/audio/music/himno.ogg`):
  anónima del s. XVIII, **dominio público**. El arreglo es propio y sí está bajo
  CC BY-NC-SA 4.0.
- Detalle de todo lo de terceros: [`CREDITS.md`](CREDITS.md).

### Cómo atribuir

Al reutilizar contenido de Anotop, indica: «Anotop, de Kartudev y
colaboradores (https://github.com/Kartudev/anotop), CC BY-NC-SA 4.0», enlaza la
licencia y di si lo has cambiado. Lo que hagas con ello se comparte con la misma
licencia y no puede tener uso comercial.

### Uso comercial

El titular (Kartudev) se reserva el uso comercial del contenido (por ejemplo,
el propio juego con anuncios). Si quieres usarlo comercialmente, pide permiso
abriendo un issue. El código AGPL sí permite uso comercial dentro de sus
condiciones; lo que no permite es usar el contenido NC comercialmente.

## Marca

El nombre **«Anotop»** y su **logo** (`game/assets/ui/title.png`, el icono y
sus variantes) identifican el juego oficial de <https://jugar.anotop.app> y
**no están cubiertos** ni por la AGPL-3.0 ni por la CC BY-NC-SA 4.0. Puedes
decir que tu proyecto está «basado en Anotop», pero **un fork público debe
cambiar el nombre y el logo** y no presentarse como el juego oficial.

## Aviso

Anotop es sátira. Todos los personajes, partidos e instituciones del juego son
ficticios. Cualquier parecido con la realidad es pura casualidad (o no).
