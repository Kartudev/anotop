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
| Ver un objeto del suelo | pasar el ratón por encima | — | mantener el dedo quieto encima |

Las acciones se registran por código en `scripts/core/controls.gd` (no en el editor).

## Estructura

| Carpeta | Contenido |
|---|---|
| `data/` | **Todo el contenido**: personajes, armas, pasivas, enemigos, fases, objetos del mapa, estadísticas y progresión. Formato en [`data/README.md`](data/README.md). |
| `scripts/core/` | `GameData` (carga y valida el JSON), autoloads `Database` y `Session` (elección y resultado de la partida, navegación), `Controls`. |
| `scripts/survivors/` | El motor: `World` (simulación), `Weapon` (tipos de disparo), `WaveDirector` (oleadas, eventos, hordas, enjambres, escalado, élites y rompibles), `WorldView` (dibujo). |
| `scripts/ui/` | Autoload `UI` (tema, transiciones, helpers), `Hud`, `LevelUpPanel`, `ChestPanel` (escrutinio de las urnas), `PausePanel`, `TouchJoystick`, `TipBox`, la UI de información (ver abajo) y las pantallas en `screens/`. Autoload `Settings` (en `core/`): opciones y fusiones conseguidas. |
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
- Armas por personaje (tests): ~3-3,5 ms con 10 fusiones y ultras de todos los personajes a la vez y 600 enemigos (tests de rendimiento); una partida de 10 minutos simulada va a ~0,3 ms por tick de media. Los trenes y caballos viven poco (cruzan la pantalla y se van) y el golpe a toda la pantalla es una pasada por los enemigos cada pocos segundos.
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
| `line` | Cuerpos que cruzan la pantalla en línea recta y lo atraviesan todo (trenes, caballos, el avión). Pueden ir de frente y chocar (`crash`), salir de detrás de ti (`aim`), ir en muralla (`wall`) o soltar bombas al pasar (`bombs`). |
| `screen` | Golpea a todos los enemigos en pantalla cada `cooldown` s (y puede ralentizarlos). Solo lo usan dos ultra fusiones. |

Los proyectiles (`nearest`, `facing`, `random`) admiten además rebote (`bounces`), bumerán (`returns`), multiplicarse al matar (`split`) y disparo hacia atrás (`back`). Un tipo nuevo se añade en `Weapon.update()` y en `GameData.WEAPON_KINDS`. Todo lo demás (armas concretas, niveles, números, fusiones) es dato.

### Armas de cada personaje, fusiones y ultra fusiones

Cada candidato tiene **su propio arsenal de 6 armas** (`owner` en los datos) y al subir de nivel o abrir una urna **solo le salen las suyas**. Caben las 6 a la vez (`progression.max_weapons`). Las pasivas son comunes a todos: son estadísticas (área, recarga, vida...) que sirven a cualquier arsenal, así que el personaje se nota en las armas y no hace falta repartir pasivas.

- **Fusión** (carta dorada): un arma al nivel máximo + su **compañera** (otra arma del mismo personaje, a cualquier nivel) se convierte en la fusión, en el mismo hueco; la compañera se queda. Cada personaje tiene 3. Salen las primeras al subir de nivel y en la urna.
- **Ultra fusión** (carta púrpura): cuando llevas **las 6 armas del personaje al nivel máximo** (las ya fusionadas cuentan como completas), cae una urna a tus pies con aviso en pantalla; la ultra sale la primera en esa urna o en la siguiente subida de nivel, lo que llegue antes. Va en un hueco extra (no sustituye a ninguna arma) y es la más fuerte de su personaje. Es el premio de final de partida: con el bot de pruebas, eligiendo siempre armas, llega hacia el minuto 9.

Todo es sátira con apodos y temas públicos; ningún nombre real.

#### Perro Farsez (El Superviviente)

| Arma | Tipo | Parodia de |
|---|---|---|
| Carta a la ciudadanía (inicial) | proyectil al más cercano | las cartas abiertas a la ciudadanía |
| Alta velocidad | cruza la pantalla en línea, choques de frente | los retrasos e incidencias de los trenes |
| Levantar un muro | anillos | «levantar un muro» frente al rival |
| Manual de resistencia | órbita | su libro de memorias |
| Máquina del fango | charcos | «la máquina del fango» |
| Cambio de opinión | proyectil al más cercano (bumerán) | los cambios de opinión |

| Arma al máximo | + Compañera | → Fusión | Qué hace |
|---|---|---|---|
| Carta a la ciudadanía | Máquina del fango | **Cinco días de reflexión** | cinco cartas a la vez que lo atraviesan todo. Tras pensarlo mucho, sigues. |
| Alta velocidad | Cambio de opinión | **Caos ferroviario** | tres trenes por tanda y la mitad chocan de frente. Retrasos en toda la red. |
| Levantar un muro | Manual de resistencia | **Resistir es vencer** | tres muros seguidos y, mientras se levantan, nadie te toca. |

**Ultra fusión: Falcon presidencial** (cruza la pantalla en línea soltando bombas). el avión oficial cruza la pantalla y suelta una alfombra de explosiones a su paso. Viaje institucional.

#### Almendro Truñez Frijol (El Registrador)

| Arma | Tipo | Parodia de |
|---|---|---|
| El yate de un amigo (inicial) | órbita | la foto en el yate de un amigo |
| Planeadora | proyectil al más cercano con rebote | las planeadoras de las rías |
| Sobres en B | minas | la caja B de su partido |
| Alijo | golpes del cielo | los alijos de las rías |
| Mayoría absoluta | rayo encadenado | sus mayorías absolutas en casa |
| No me consta | aura que amordaza | «no sabía a qué se dedicaba» |

| Arma al máximo | + Compañera | → Fusión | Qué hace |
|---|---|---|---|
| El yate de un amigo | Planeadora | **Crucero por las rías** | seis yates en dos anillos que no amarran nunca. |
| Sobres en B | Alijo | **Caja B** | cada sobre que estalla suelta tres sobres más pequeños. |
| Mayoría absoluta | No me consta | **Ganamos las elecciones** | la descarga se reparte entre dos en cada salto, hasta quince escaños, sin perder fuerza. Gobernar ya es otra cosa. |

**Ultra fusión: La foto** (toda la pantalla). cada pocos segundos alguien saca la foto. Destello en toda la pantalla: daño a todos y se quedan de piedra.

#### Sanvago Abrahamscal (El Indignado)

| Arma | Tipo | Parodia de |
|---|---|---|
| Zasca (inicial) | proyectil hacia donde miras | los zascas en el escaño |
| Reconquista | cruza la pantalla en línea desde detrás de ti | el vídeo a caballo y la «reconquista» |
| Banderazo | órbita | las banderas en todo acto |
| Encierro | proyectiles al azar | la defensa de los toros |
| Cierre de chiringuitos | golpes del cielo | «cerrar chiringuitos» |
| Derogar | abanico | «derogaremos» todo |

| Arma al máximo | + Compañera | → Fusión | Qué hace |
|---|---|---|---|
| Zasca | Derogar | **Zasca en toda la boca** | zascas gigantes delante y detrás que lo atraviesan todo. |
| Reconquista | Banderazo | **Covadonga** | cargas de cuatro caballos enormes, una tras otra. Desde aquí empieza todo. |
| Encierro | Cierre de chiringuitos | **Sanfermines** | toros que rebotan, y cada rival que cae suelta otro toro. |

**Ultra fusión: ¡Santiago y cierra!** (muralla que barre la pantalla). una muralla de caballería barre la pantalla de lado a lado una y otra vez.

#### Fumada Colgau (La Desconectada)

| Arma | Tipo | Parodia de |
|---|---|---|
| Cortina de humo (inicial) | aura | el apodo (humo) |
| Superilla | charcos | las supermanzanas y el urbanismo táctico |
| Macetones | minas | los macetones y bloques en las calles |
| ¡Sí se puede! | anillos | el «sí se puede» del activismo |
| Escrache | rayo encadenado | los escraches |
| Tasa turística | proyectil al más cercano con rebote | la tasa turística |

| Arma al máximo | + Compañera | → Fusión | Qué hace |
|---|---|---|---|
| Cortina de humo | Superilla | **Zona de bajas emisiones** | humo más amplio; dentro se va más lento y se muerde la mitad. Irónico, sí. |
| ¡Sí se puede! | Escrache | **Marea ciudadana** | cuatro gritos seguidos que crecen hasta media pantalla. |
| Tasa turística | Macetones | **Moratoria hotelera** | tres maletas que rebotan sin parar durante ocho segundos. |

**Ultra fusión: Superilla total** (toda la pantalla). toda la pantalla es una superilla. Los rivales van a paso de peatón y reciben sin parar.

## Abrir y ejecutar

1. Abre Godot 4.7.x, *Importar* y elige `game/project.godot`.
2. Pulsa F5.

Atajos de desarrollo (argumentos tras `--`, solo escritorio):

```powershell
godot --path game -- --start=perro_farsez --time=240 --autopick --god
```

`--start=<personaje>` empieza la partida directamente (`--stage=<fase>` opcional); `--time=<s>` empieza en ese segundo (oleadas más duras); `--autopick` elige sola la primera mejora; `--god` no recibes daño; `--weapons=<id[:nivel],...>` y `--passives=...` cambian lo que llevas; `--drop=<id,...>` suelta esos objetos del mapa alrededor del jugador al empezar; `--perf` muestra el medidor de rendimiento (también **F3** en partida: FPS, enemigos, papeletas, reciclados, coste del tick y del dibujo; con él visible escribe una línea `[perf]` por segundo en la consola); `--lowend` usa el tope de enemigos de móvil; `--scene=res://scenes/<x>.tscn` abre otra escena; `--shot=<png>` guarda una captura tras `--frames=N` (60) y sale.

En el export Web los mismos atajos van en la URL, **solo si se sirve desde `localhost` o `127.0.0.1`** (en jugar.anotop.app se ignoran): `http://localhost:8000/?start=perro_farsez&time=300&god&autopick&perf`.

## Tests

```powershell
godot --headless --path game --script res://tests/run_tests.gd
```

Validan los datos (y que la validación detecta datos rotos), la curva de nivel, los niveles de las armas, que cada tipo de arma mata, los arsenales (6 armas de formas distintas, 3 fusiones y 1 ultra por personaje; a cada uno solo le salen las suyas en subidas y urnas), los trenes que chocan, la muralla de caballería, el avión con bombas, el golpe a toda la pantalla, la ultra fusión (cuándo se desbloquea, urna, hueco extra), las elecciones al subir de nivel (sin repetir, topes de armas/pasivas, consolación), las pasivas, papeletas y su fusión, daño por contacto, invulnerabilidad y muerte, oleadas y eventos, el escalado (curvas, vida por nivel, más daño con el tiempo, densidad a mitad de partida, hordas, enjambres que rodean, tope de enemigos con reciclado y móvil, papeletas que se suman a la más cercana), los objetos del mapa (cada efecto, topes en el suelo, moción con jefes y fuera de pantalla, congelación, aforamiento, sacas y sus proporciones, élites, urnas con sus pesos 1/3/5, ganchos y consolación), una partida simulada de 3 minutos con cada personaje (un bot sencillo) y el rendimiento con 500 enemigos, con el tope lleno y con todas las fusiones y ultras. Salen con código 1 si algo falla.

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

## UI de información y opciones

Todo se lee de los datos, sin listas escritas a mano: si cambian las armas, las fusiones o los objetos, la UI lo recoge sola. Los textos salen de `InfoText` (`scripts/ui/info_text.gd`, sin dependencias de la UI, con tests) y las fichas de `InfoCards`.

- **Guía de fusiones** (menú principal y pausa, `FusionGuide`): cada receta (arma al máximo + compañera o pasiva → fusión) y cada ultra fusión con iconos, requisito y efecto; filtro por candidato (y «Comunes» si alguna fusión es de un arma común). Marca las que ya has conseguido alguna vez.
- **Pausa** (`PausePanel`): armas y mejoras que llevas; al señalar una (ratón, foco del teclado/mando o tocarla) la ficha de la derecha da nivel, stats actuales con tus estadísticas aplicadas, qué da el siguiente nivel y en qué fusiones entra. En táctil no hay tooltips, por eso la ficha es fija.
- **Objetos del suelo** (`GroundInspector`): nombre y efecto de cualquier objeto del mapa o saca rompible al pasar el ratón (si se ha movido en los últimos 3 s) o manteniendo el dedo quieto 0,35 s; no se come eventos, así que el joystick flotante funciona igual.
- **Selección de candidato**: las armas que le pueden salir, separadas en propias y comunes (común = arma sin `owner`, o con `"common": true` o `"pool": "common"`), con recuadro de detalle y tooltip con la ficha completa.
- **Opciones** (`OptionsPanel`, menú y pausa): números de daño apagados, discretos, normales o grandes (con muestra) y transiciones normales, rápidas o sin animar. El juego no tiene sonido todavía, así que no hay volumen.
- **Guardado**: `user://ajustes.cfg` (en el navegador, IndexedDB): opciones y fusiones conseguidas.
- Capturas de estas pantallas: `godot --path game --script res://tests/ui_shots.gd -- --out=<carpeta>` (necesita ventana).
