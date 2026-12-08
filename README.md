# Anotop

**Un *survivors-like* sobre una política muy, muy ficticia.** Elige candidato,
sal a la calle y aguanta diez minutos de precampaña mientras tus armas
(zascas, cartas a la ciudadanía, trenes con retraso, cortinas de humo…)
disparan solas contra oleadas de trolls, tertulianos y caciques.

### ▶ Juega gratis en el navegador: **<https://jugar.anotop.app>**

Sin instalar nada, sin cuentas. Funciona en ordenador y en móvil.

![Menú principal de Anotop](docs/capturas/menu.png)

| | |
|---|---|
| ![Una partida en Las calles: cientos de rivales, trenes que descarrilan y explosiones](docs/capturas/partida.png) | ![Selección de candidato con estadísticas y armas](docs/capturas/candidatos.png) |
| ![Elige mapa: Las calles, Campaña y La Moncloa](docs/capturas/mapas.png) | ![Pantalla Contribuir con el autor, los pasos y los contribuidores](docs/capturas/contribuir.png) |

## Qué hay

- **4 candidatos**, cada uno con su rasgo, sus estadísticas y su repertorio:
  Perro Farsez (cae siempre de pie), Almendro Truñez Frijol (devuelve el daño),
  Sanvago Abrahamscal (se indigna y pega más) y Fumada Colgau (lo que deja en
  el suelo le dura más).
- **Más de 60 armas, cada una con una mecánica única**: no hay dos que hagan lo
  mismo. Comunes para todos y propias de cada candidato.
- **Fusiones y ultrafusiones**: un arma al máximo más su compañera se
  convierte en otra; con cuatro armas propias al máximo llega la ultra.
- **3 mapas**: Las calles, Campaña y La Moncloa, cada uno más duro y con sus
  rivales y jefes.
- **Tienda de favores**: las comisiones que sueltan los jefes compran mejoras
  permanentes entre partidas.
- **Más de 150 logros**, uno por arma, y cada uno paga su comisión.
- **Modos desbloqueables**: *limit break*, huecos de arma restringidos y modo
  ilimitado.
- **Guardado en la nube** (opcional) con un código o con tu cuenta de Google:
  lleva tu progreso a otro dispositivo sin dar nombre ni correo.
- **Clasificaciones globales** y por candidato, con apodo.
- Objetos por el mapa (mociones de censura, aforamientos, sobres, cafés…),
  hordas, enjambres, élites y urnas doradas.
- Teclado, mando y pantalla táctil.

## Cómo se juega

Te mueves; las armas disparan solas. Los rivales caídos sueltan **papeletas**
(votos = experiencia) y al subir de nivel eliges 1 de 3 mejoras. Aguanta los
**10 minutos** del mapa para ganar y abrir el siguiente.

| | Teclado | Mando | Táctil |
|---|---|---|---|
| Moverse | WASD / flechas | stick izquierdo / cruceta | arrastra el dedo |
| Pausa | Esc / P | Start | botón «II» |
| Menús y mejoras | flechas + Intro, ratón, 1/2/3 | cruceta + A | tocar |

## Compilar y ejecutar

Necesitas **[Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/)**
(versión estándar).

```sh
# jugar desde el editor: abre game/project.godot y pulsa F5
godot --path game

# tests (headless)
godot --headless --path game --script res://tests/run_tests.gd

# export web (necesita las plantillas de exportación 4.7.2)
godot --headless --path game --export-release Web
```

La API del guardado en la nube es un Worker de Cloudflare que se prueba en
local, sin cuenta: `npm install`, `npm test` y `npx wrangler dev`. Todos los
pasos (y cómo probar el export con la CSP real) en
[`CONTRIBUTING.md`](CONTRIBUTING.md) y [`docs/desarrollo.md`](docs/desarrollo.md).

## Arquitectura

- **Juego**: Godot 4.7.2, renderer Compatibility, **export web
  *single-thread*** (sin COOP/COEP). Pixel art a 640x360 que llena cualquier
  pantalla. Cientos de enemigos a 60 FPS sin un nodo por enemigo: arrays
  empaquetados y rejilla espacial. Todo el contenido (armas, candidatos,
  rivales, mapas, logros) es JSON en `game/data/`.
- **Arte y audio generados por código** (`tools/art/`, `tools/audio/`): los
  scripts de Python dibujan cada sprite y componen cada melodía.
- **Worker de Cloudflare** (`worker/`): sirve los assets del juego y la API
  `/api/*` del guardado en la nube desde el mismo origen.
- **D1** (`migrations/`): una fila por código de guardado; solo el hash del
  código, sin datos personales.
- **R2 + CDN** (`cdn.anotop.app`): el `.wasm` de Godot (supera el límite de
  tamaño de los assets del Worker).
- **CI** (`.github/workflows/deploy.yml`): al publicar una *release*, exporta,
  sube el `.wasm` a R2, pasa los tests, aplica las migraciones y despliega.
  CSP estricta generada en cada export.

Más detalle: [`game/README.md`](game/README.md) (motor, armas, pantalla),
[`game/data/README.md`](game/data/README.md) (formato de los datos),
[`docs/desarrollo.md`](docs/desarrollo.md),
[`docs/guardado-nube.md`](docs/guardado-nube.md) y
[`docs/seguridad.md`](docs/seguridad.md).

## Contribuir

¿Un fallo, una idea de arma, un rival nuevo? Lee
[**CONTRIBUTING.md**](CONTRIBUTING.md): cómo montar el entorno, las normas
(una mecánica única por arma, humor sin nombres reales y sin meterse con
religiones ni colectivos, assets aptos para uso comercial) y cómo mandar un
pull request. Al contribuir aceptas el [acuerdo de contribución](CLA.md).
Vulnerabilidades, por privado: [`SECURITY.md`](SECURITY.md).

En el juego, *Menú → Contribuir* tiene los enlaces y la lista de
contribuidores.

## Licencias

- **Código**: [GNU AGPL-3.0](LICENSE).
- **Arte, música, efectos propios, textos y diálogos**:
  [CC BY-NC-SA 4.0](LICENSE-ASSETS.md). Ese archivo detalla qué rutas cubre
  cada licencia (por ejemplo, los generadores `tools/art/` son código AGPL,
  pero lo que generan es CC BY-NC-SA).
- **Terceros** (Godot, sonidos de Kenney, la melodía de la Marcha Real):
  [`CREDITS.md`](CREDITS.md).

### Marca

El nombre **«Anotop»** y su **logo** no están cubiertos por ninguna de esas
licencias. Puedes hacer un fork, pero si lo publicas, **cámbiale el nombre y
el logo** y no lo presentes como el juego oficial.

## Aviso

Anotop es sátira. **Todos los personajes son ficticios. Cualquier parecido con
la realidad es pura casualidad (o no).** Ningún personaje, partido o
institución del juego usa el nombre de una persona o un partido reales.

---

## English

**Anotop** is a free browser *survivors-like* that satirises a very, very
fictional Spanish politics. Play it at <https://jugar.anotop.app>. Built with
Godot 4.7.2 (single-threaded web export) and a Cloudflare Worker (assets +
cloud-save API on D1, `.wasm` on R2). Code is **AGPL-3.0**; art, music, sound
and text are **CC BY-NC-SA 4.0** (see [`LICENSE-ASSETS.md`](LICENSE-ASSETS.md));
the «Anotop» name and logo are reserved, so public forks must rename and
rebrand. Contributions are welcome in Spanish or English: see
[`CONTRIBUTING.md`](CONTRIBUTING.md) and the [CLA](CLA.md). All characters are
fictional.
