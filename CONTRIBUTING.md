# Cómo contribuir a Anotop

Gracias por querer echar una mano. Anotop es un *survivors-like* satírico sobre
una política española muy, muy ficticia: se aceptan fallos arreglados, ideas,
armas, rivales, mapas, mejoras de rendimiento y traducciones del humor a mejor
humor.

- [Antes de empezar](#antes-de-empezar)
- [Montar el entorno](#montar-el-entorno)
- [Normas del proyecto](#normas-del-proyecto)
- [Cómo proponer cambios](#cómo-proponer-cambios)
- [Acuerdo de contribución (CLA)](#acuerdo-de-contribución-cla)
- [Licencias](#licencias)

## Antes de empezar

- **¿Un fallo?** Abre un [issue de fallo](https://github.com/Kartudev/anotop/issues/new?template=fallo.yml)
  con qué pasó, cómo repetirlo, navegador o sistema y, si puedes, una captura.
- **¿Una idea?** Abre un [issue de idea](https://github.com/Kartudev/anotop/issues/new?template=idea.yml)
  antes de programarla, sobre todo si es grande (arma, mapa, modo). Así
  hablamos de la mecánica y del chiste antes de que inviertas horas.
- **¿Una vulnerabilidad?** Nada de issues públicos: sigue [`SECURITY.md`](SECURITY.md).

## Montar el entorno

### El juego (Godot)

1. Instala **Godot 4.7.2** (versión estándar, no .NET):
   <https://godotengine.org/download/archive/4.7.2-stable/>.
2. Clona el repo y abre `game/project.godot` con el editor (la primera vez
   importa los recursos). F5 para jugar.
3. **Tests** (headless, desde la raíz del repo):

   ```sh
   godot --headless --path game --script res://tests/run_tests.gd
   ```

   Tienen que terminar en `N comprobaciones, 0 fallos` (código de salida 0).
   Validan los datos, cada arma, la regla de una mecánica por arma, las
   fusiones, la meta-progresión, el guardado en la nube y el rendimiento.
4. Atajos útiles para probar (lista completa en
   [`game/README.md`](game/README.md#abrir-y-ejecutar)):
   `--start=perro_farsez --time=300 --god --unlock`.

### Arte y audio (Python)

El arte y la música se **generan** con scripts deterministas. Si cambias o
añades arte, cambia el generador y regenera; no edites los PNG a mano.

```sh
pip install pillow numpy
python tools/art/generate.py               # todo game/assets/ (arte y fuente)
python tools/audio/compose.py              # música y efectos (necesita ffmpeg)
```

### El Worker (API de guardado en la nube)

Necesitas **Node.js 22**.

```sh
npm install
npm test                                   # Vitest en el runtime de Workers
npx wrangler d1 migrations apply SAVES --local
npx wrangler dev                           # http://127.0.0.1:8787
```

Para probar el export web contra `wrangler dev` (con la CSP real), sigue
[`docs/desarrollo.md`](docs/desarrollo.md#en-local). No hace falta ninguna
cuenta de Cloudflare para trabajar en local.

## Normas del proyecto

### Juego

- **Una mecánica única por arma.** No puede haber dos armas con la misma
  mecánica (tipo de disparo + interruptores de comportamiento). Los tests
  fallan si se repite (`test_unique_mechanics`); ver
  [`game/data/README.md`](game/data/README.md#regla-una-mecánica-un-arma).
- El contenido va en datos (`game/data/*.json`) siempre que se pueda; el código
  solo cuando hace falta una mecánica nueva.
- Que corra bien en el navegador: export **single-thread**, cientos de enemigos
  a 60 FPS. Nada de nodos por enemigo; mira la sección de rendimiento de
  [`game/README.md`](game/README.md#motor-y-rendimiento).
- Mantén el estilo de la interfaz (`UI` en `game/scripts/ui/ui_kit.gd`) y que
  todo se pueda usar con teclado, mando y pantalla táctil.

### Humor

Anotop se ríe de la política, no de la gente.

- **Sin nombres reales.** Personajes, partidos e instituciones son ficticios:
  apodos y arquetipos, nunca el nombre de una persona real ni de un partido
  real. Tampoco sus logos ni imágenes.
- **Sin ataques a religiones ni a colectivos** (por origen, etnia, género,
  orientación, discapacidad…). Se satiriza el poder, las promesas y los vicios
  de la política; no a quién se es.
- Nada de contenido sexual, odio, violencia real ni desinformación presentada
  como cierta. El chiste tiene que funcionar aunque no te caiga bien nadie.

### Assets

- Todo lo que aportes tiene que poder usarse **también comercialmente** (el
  juego puede llevar anuncios): obra tuya, CC0, CC BY o MIT. Nada de
  CC BY-NC, «solo uso personal», *rips* de otros juegos, música o sintonías con
  derechos, ni imágenes generadas a partir de obras ajenas.
- **Nada de voces ni grabaciones de políticos reales**, ni imitaciones o voces
  sintéticas que los suplanten. Las frases de los candidatos van en texto.
- Indica autor y licencia de cualquier material de terceros en
  [`CREDITS.md`](CREDITS.md) (y en `game/assets/audio/CREDITS.md` si es audio).

## Cómo proponer cambios

1. Haz un **fork** y crea una rama con un nombre claro (`arma-cacerolada`,
   `fix-rebote-pared`).
2. Haz cambios pequeños y enfocados. Si tocas datos, añade o ajusta tests en
   `game/tests/run_tests.gd`; si tocas el Worker, en `worker/test/`.
3. Comprueba que pasan **los tests de Godot y `npm test`**.
4. Si cambia algo que el jugador nota, añade una línea a la entrada pendiente de
   `game/data/changelog.json` (`"pending": true`; formato en
   [`game/data/README.md`](game/data/README.md#notas-de-parche-changelogjson)).
5. Abre el **pull request** contra `main` y rellena la plantilla. Con capturas
   si cambia algo visible.
6. Firma el **acuerdo de contribución** (abajo) cuando el bot te lo pida.

Los commits y PR pueden ir en español o en inglés. Sé amable en las revisiones:
aquí las tertulias se quedan en el juego.

## Acuerdo de contribución (CLA)

Para que el proyecto pueda seguir adelante (incluido el uso comercial y un
posible cambio de licencia), al contribuir aceptas el
[**Acuerdo de contribución**](CLA.md). En resumen:

> Concedes al titular del proyecto (**Kartudev**) una licencia **perpetua,
> mundial, irrevocable y sin regalías** para usar, modificar, sublicenciar y
> relicenciar tu aportación, **incluido el uso comercial**. **Conservas tus
> propios derechos** sobre ella y puedes usarla donde quieras.

**Cómo se firma:** en tu primer pull request, el bot *CLA Assistant* te pedirá
que escribas un comentario con esta frase exacta:

```
I have read the CLA Document and I hereby sign the CLA
```

Se registra una sola vez (tu usuario, la fecha y el enlace al comentario) y
vale para tus siguientes aportaciones. Si el check no se actualiza, comenta
`recheck`.

## Licencias

- Código: **AGPL-3.0** ([`LICENSE`](LICENSE)).
- Arte, música, efectos propios, textos y diálogos: **CC BY-NC-SA 4.0**
  ([`LICENSE-ASSETS.md`](LICENSE-ASSETS.md), que detalla qué rutas cubre cada una).
- El nombre «Anotop» y su logo son marca reservada: un fork público debe usar
  otro nombre y otro logo.
