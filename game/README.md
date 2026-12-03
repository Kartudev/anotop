# Anotop (juego)

Survivors-like (estilo *Vampire Survivors*) satírico sobre la política española: **sin nombres reales**, solo arquetipos y apodos. Eliges candidato, te mueves por la calle y tus armas disparan solas contra oleadas de trolls, tertulianos y caciques; recoges papeletas (votos = experiencia) y al subir de nivel eliges 1 de 3 mejoras. Por el mapa hay objetos: rompe las sacas del voto por correo y coge cafés, folletos de propaganda (imán), mociones de censura (limpian la pantalla), jornadas de reflexión (congelan), aforamientos (invencible), sobres en B, puertas giratorias y las urnas doradas que sueltan jefes y élites (escrutinio: 1, 3 o 5 mejoras). Aguanta los 10 minutos de la fase para ganar.

> El deckbuilder anterior (v0.3.1) sigue en el historial de git (`main` hasta el commit 65f524e). En local hay una copia en `A:\Otros\Anotop-deckbuilder-archivo\` y la etiqueta local `archivo-deckbuilder`.

- Motor: Godot 4.7.2, renderer Compatibility (GL), export Web **single-thread**.
- **Pixel art**: viewport base **640x360**, stretch `viewport` + aspecto `keep` + escalado **entero**, filtro `Nearest`, snap 2D. Fuente bitmap propia (CC0).
- Física a 60 ticks/s (`max_physics_steps_per_frame=4`).

## Controles

| | Teclado | Mando | Táctil |
|---|---|---|---|
| Moverse | WASD / flechas | stick izquierdo / cruceta | arrastra el dedo (joystick flotante) |
| Pausa | Esc / P | Start | botón «II» arriba a la derecha |
| Menús y mejoras | flechas + Intro, ratón, 1/2/3 | cruceta + A | tocar |

Las acciones se registran por código en `scripts/core/controls.gd` (no en el editor).

## Estructura

| Carpeta | Contenido |
|---|---|
| `data/` | **Todo el contenido**: personajes, armas, pasivas, enemigos, fases, objetos del mapa, estadísticas y progresión. Formato en [`data/README.md`](data/README.md). |
| `scripts/core/` | `GameData` (carga y valida el JSON), autoloads `Database` y `Session` (elección y resultado de la partida, navegación), `Controls`. |
| `scripts/survivors/` | El motor: `World` (simulación), `Weapon` (tipos de disparo), `WaveDirector` (oleadas, eventos, hordas, enjambres, escalado, élites y rompibles), `WorldView` (dibujo). |
| `scripts/ui/` | Autoload `UI` (tema, transiciones, helpers), `Hud`, `LevelUpPanel`, `ChestPanel` (escrutinio de las urnas), `PausePanel`, `TouchJoystick`, `TipBox` y las pantallas en `screens/`. |
| `scenes/` | Una escena mínima por pantalla: `menu`, `character_select`, `game`, `game_over`. |
| `assets/` | Arte generado por `tools/art/` (retratos, sprites de campo, armas, papeletas, decorado de fases, iconos, fuente). |
| `tests/` | Tests headless (no se exportan). |

Flujo: menú → selección de candidato → partida (pausa, urnas, subidas de nivel) → fin de partida (estadísticas) → otra vez / cambiar / menú.

## Motor y rendimiento

Pensado para cientos de enemigos en navegador (single-thread, GDScript):

- **Sin nodos por entidad.** Enemigos, papeletas y números de daño son arrays empaquetados (`PackedVector2Array`, `PackedFloat32Array`...) en `World`; los muertos se compactan una vez por tick. Los disparos son objetos `Shot` reutilizados (pool).
- **Colisiones = círculos** sobre una **rejilla espacial** de celdas de 32 px centrada en el jugador (listas enlazadas en arrays, se rehace cada tick sin reservar memoria). Las armas preguntan `enemies_in_circle()` y `nearest_enemies()`.
- La separación entre enemigos es aproximada: la mitad de ellos por tick y como mucho `SEPARATION_CHECKS` (4) vecinos. Los enemigos que se alejan más de 700 px reaparecen por delante.
- **Tope de enemigos activos** por fase (`scaling.max_enemies`, 900 en Las calles; `max_enemies_mobile`, 550, en móviles). Con el tope lleno, un enemigo nuevo **recicla** el hueco de uno normal que esté a más de 470 px (nunca jefes, élites ni rompibles); si no hay ninguno, no sale. Los datos por tipo de enemigo (velocidad, daño, empuje) están copiados en arrays para no leer diccionarios en los bucles calientes.
- **Papeletas**: pasado `progression.max_gems` (300), los votos nuevos se suman a la papeleta más cercana: nunca se pierden y el suelo no se satura.
- **Dibujo inmediato**: `WorldView._draw()` pinta suelo en mosaico (una llamada con `tile`), decorado por trozos deterministas, papeletas, enemigos (solo los visibles), jugador, disparos y números.
- **Zonas** (charcos, minas, golpes del cielo, anillos) son objetos `Zone` reutilizados, con tope global de 96; los rayos, conos y explosiones son efectos visuales breves (`Fx`) que no tocan la simulación.
- Medido en escritorio (tests): ~0,7 ms por tick con 500 enemigos, ~1,2 ms con el tope de 900 lleno y ~3 ms con 8 fusiones y 600 enemigos.
- Medido en el export Web (Chromium, PC normal, medidor `?perf`): **60 FPS estables con 900 enemigos en pantalla** (tick ~2 ms, dibujo ~1 ms) y con 4 fusiones moviéndose entre 500 y 650 enemigos (tick ~2 ms). Con la CPU frenada ×4 (aproximación a un móvil modesto) y el tope de móvil: 44–60 FPS en el peor caso (550 enemigos encima, quieto).

### Escalado de enemigos

Todo en `data/stages/<fase>.json` (formato en [`data/README.md`](data/README.md#escalado-hordas-y-enjambres)):

- **Curvas por tiempo** (`scaling`): vida, daño, velocidad y **densidad** (multiplica cuántos salen en cada oleada y cuántos caben); la vida suma además un poco por cada nivel del jugador (`hp_per_level`).
- **Hordas** (`hordes`): cada minuto, 10 s en que las oleadas salen el triple de rápido y caben un 50 % más, con aviso («¡Manifestación!», «¡Cacerolada!»...).
- **Enjambres** (`swarms`): cada 50 s un corro de bots y tertulianos que rodea al jugador, cada vez más grande.

En Las calles: ~45 enemigos el primer minuto, 200–300 a los 3 min, 250–500 a mitad de partida (picos de 560 en las hordas) y el tope de 900 lleno desde el minuto 6–7; a los 10 min tienen ×8,5 de vida, ×1,9 de daño y ×1,15 de velocidad. Para ajustar las curvas:

```powershell
godot --headless --path game --script res://tests/balance.gd -- --seeds=2
```

juega partidas de 10 minutos con el bot de los tests (elige siempre la primera mejora) y saca, minuto a minuto, enemigos vivos, nivel, vida, bajas, papeletas, reciclados y coste del tick. Con las curvas actuales el bot aguanta los primeros 5 minutos siempre y llega al final en 5 de 8 partidas.

Los objetos del mapa van en los mismos arrays que las papeletas (`g_kind` 0 = votos; `k` ≥ 1 = `data/pickups` en orden). Los rompibles y los élites son enemigos con una marca, así que las armas les pegan sin código aparte. Si hay una urna y una subida de nivel a la vez, la pantalla de juego abre antes la urna.

`World` no depende de la UI: los tests crean un `World`, llaman a `setup()` y avanzan con `step(dt, dirección)`.

### Tipos de arma (`kind`)

| kind | Comportamiento |
|---|---|
| `nearest` | Dispara `amount` proyectiles al enemigo más cercano (hasta 360 px). |
| `facing` | Dispara hacia donde miras; corrige la puntería si hay un enemigo a menos de 75°. |
| `random` | Dispara en direcciones al azar. |
| `orbit` | Objetos que giran a tu alrededor durante `duration` s y descansan `cooldown` s. |
| `aura` | Daña cada `cooldown` s a todo lo que esté dentro de `radius` (puede ralentizar y amordazar). |
| `chain` | Rayo instantáneo al más cercano que salta de enemigo en enemigo (puede ramificarse). |
| `cone` | Golpe instantáneo en abanico hacia donde miras (o en círculo con `angle` 360). |
| `puddle` | Charcos cerca de los enemigos que dañan cada `tick` s y ralentizan. |
| `mine` | Minas que dejas a tu paso y estallan cuando las pisa un enemigo. |
| `strike` | Golpes desde el cielo sobre enemigos al azar, con sombra de aviso. |
| `nova` | Anillos que crecen desde ti y golpean una vez a cada enemigo. |

Los proyectiles (`nearest`, `facing`, `random`) admiten además rebote (`bounces`), bumerán (`returns`), multiplicarse al matar (`split`) y disparo hacia atrás (`back`). Un tipo nuevo se añade en `Weapon.update()` y en `GameData.WEAPON_KINDS`. Todo lo demás (armas concretas, niveles, números, fusiones) es dato.

### Fusiones

Cada arma base tiene una fusión: con el arma al nivel máximo y su pasiva (a cualquier nivel), la siguiente subida de nivel ofrece siempre, la primera, una carta dorada de **«¡Fusión!»** que cambia el arma por la evolucionada en el mismo hueco.

| Arma | + Pasiva | → Fusión |
|---|---|---|
| Rueda de prensa | Megáfono | Comparecencia en plasma |
| Zasca | Argumentario | Zasca en toda la boca |
| Bulo viral | Encuestas cocinadas | Granja de bots |
| Hemeroteca | Agenda apretada | La hemeroteca no perdona |
| Cortina de humo | Escolta | Ley mordaza |
| Pasar la pelota | Tila | Comisión de investigación |
| Enchufe | Asesores | Red clientelar |
| Hilillos de plastilina | Megáfono | Marea negra |
| Sobres en B | Puerta a puerta | Caja B |
| Puerta giratoria | Coche oficial | Consejo de administración |
| Tirar de ventilador | Argumentario | Filtración del sumario |
| Lluvia de millones | Café para todos | Financiación autonómica |
| Cordón sanitario | Escolta | Frente común |

## Abrir y ejecutar

1. Abre Godot 4.7.x, *Importar* y elige `game/project.godot`.
2. Pulsa F5.

Atajos de desarrollo (argumentos tras `--`, solo escritorio):

```powershell
godot --path game -- --start=perro_farsez --time=240 --autopick --god
```

`--start=<personaje>` empieza la partida directamente (`--stage=<fase>` opcional); `--time=<s>` empieza en ese segundo (oleadas más duras); `--autopick` elige sola la primera mejora; `--god` no recibes daño; `--weapons=<id[:nivel],...>` y `--passives=...` cambian lo que llevas; `--perf` muestra el medidor de rendimiento (también **F3** en partida: FPS, enemigos, papeletas, reciclados, coste del tick y del dibujo; con él visible escribe una línea `[perf]` por segundo en la consola); `--lowend` usa el tope de enemigos de móvil; `--scene=res://scenes/<x>.tscn` abre otra escena; `--shot=<png>` guarda una captura tras `--frames=N` (60) y sale.

En el export Web los mismos atajos van en la URL, **solo si se sirve desde `localhost` o `127.0.0.1`** (en jugar.anotop.app se ignoran): `http://localhost:8000/?start=perro_farsez&time=300&god&autopick&perf`.

## Tests

```powershell
godot --headless --path game --script res://tests/run_tests.gd
```

Validan los datos (y que la validación detecta datos rotos), la curva de nivel, los niveles de las armas, que cada tipo de arma mata, las elecciones al subir de nivel (sin repetir, topes de armas/pasivas, consolación), las pasivas, papeletas y su fusión, daño por contacto, invulnerabilidad y muerte, oleadas y eventos, el escalado (curvas, vida por nivel, más daño con el tiempo, densidad a mitad de partida, hordas, enjambres que rodean, tope de enemigos con reciclado y móvil, papeletas que se suman a la más cercana), los objetos del mapa (cada efecto, topes en el suelo, moción con jefes y fuera de pantalla, congelación, aforamiento, sacas y sus proporciones, élites, urnas con sus pesos 1/3/5, ganchos y consolación), una partida simulada de 3 minutos con cada personaje (un bot sencillo) y el rendimiento con 500 enemigos, con el tope lleno y con 8 fusiones. Salen con código 1 si algo falla.

## Arte

Todo el arte es pixel art generado por script (Pillow):

```powershell
python tools/art/generate.py
```

`generate.py` escribe retratos (48x48), fondos de menú (320x180), iconos (9x9), el título y la fuente; al final llama a `survivors.py`, que genera los sprites de campo (tira de 2 fotogramas de 16x24 mirando a la derecha), proyectiles, papeletas, iconos de pasivas y el suelo y decorado de la fase, y a `objetos.py` (objetos del mapa, urna dorada y la saca rompible).

## Exportar a Web (single-thread)

Requiere las plantillas de exportación de la misma versión. El preset `Web` está en `export_presets.cfg` (sin threads ni extensions, salida a `../web/index.html`). Incluye `data/*.json` (filtro de no-recursos) y excluye `tests/`.

```powershell
godot --headless --path game --export-release Web
```

No cambies `variant/thread_support` ni `extensions_support`: así no hacen falta cabeceras COOP/COEP (necesario para poder poner anuncios).

### Despliegue (.wasm en R2)

El `.wasm` (~38 MB) supera el límite de 25 MiB de Cloudflare static assets, así que no va en el Worker. `tools/post_export.py` (lo ejecuta el CI tras el export) lo mueve a `build/r2/index.<hash>.wasm` y deja `web/index.html` cargándolo desde `https://cdn.anotop.app/` (bucket R2 `anotop-assets`). `web/` es salida generada y no se versiona (solo `_headers` y `.assetsignore`). Para probarlo en local sin CDN, sirve `web/` tal cual sale del export (`python -m http.server --directory web`).
