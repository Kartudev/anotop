# Anotop (juego)

Survivors-like (estilo *Vampire Survivors*) satírico sobre la política española: **sin nombres reales**, solo arquetipos y apodos. Eliges candidato, te mueves por la calle y tus armas disparan solas contra oleadas de trolls, tertulianos y caciques; recoges papeletas (votos = experiencia) y al subir de nivel eliges 1 de 3 mejoras. Por el mapa hay objetos: rompe las sacas del voto por correo y coge cafés, folletos de propaganda (imán), mociones de censura (limpian la pantalla), jornadas de reflexión (congelan), aforamientos (invencible), sobres en B, puertas giratorias, decretos ley (recarga doble), subidones en las encuestas (más daño), coches blindados, cordones sanitarios (nadie se acerca), tracas, fondos europeos (lluvia de papeletas), décimos premiados (suerte) y las urnas doradas que sueltan jefes y élites (escrutinio: 1, 3 o 5 mejoras). Aguanta los 10 minutos de la fase para ganar. Los jefes sueltan **comisiones**, que se guardan entre partidas para comprar mejoras permanentes en la **tienda de favores**; ganar un mapa abre el siguiente (Las calles → Campaña → La Moncloa).

Cada candidato juega distinto: estadísticas propias, un rasgo (Perro cae de pie una vez, Almendro devuelve daño a quien le toca, Sanvago se indigna y pega más con cada baja, a Fumada le dura más lo que deja en el suelo) y **sinergias**: le salen más las armas comunes, pasivas y objetos que encajan con su estilo (`affinity` en `data/characters`, ver [`data/README.md`](data/README.md)).

> El deckbuilder anterior (v0.3.1) sigue en el historial de git (`main` hasta el commit 65f524e).

- Motor: Godot 4.7.2, renderer Compatibility (GL), export Web **single-thread**.
- **Pixel art**: viewport base **640x360**, stretch `viewport` + aspecto `expand`, filtro `Nearest`, snap 2D. El juego llena toda la ventana sin bandas: ver [Pantalla y escalado](#pantalla-y-escalado). Fuente bitmap propia (CC0; el resto del arte, CC BY-NC-SA 4.0: ver [`LICENSE-ASSETS.md`](../LICENSE-ASSETS.md)).
- **Interfaz**: un solo tema en el autoload `UI` (`scripts/ui/ui_kit.gd`). Botones y fichas usan marcos 9-slice de `assets/ui/` (generados por `tools/art/ui.py`: esquinas recortadas, contorno de tinta, luz y sombra); cabecera común de pantalla (`UI.header`), sellos (`UI.stamp`) y entrada escalonada (`UI.enter`, respeta las opciones de animación). El menú principal lleva las notas de parche y la versión del juego, leídas de `data/changelog.json` (única fuente de verdad de la versión; ver [data/README.md](data/README.md#notas-de-parche-changelogjson)). Capturas de todas las pantallas, mapas y candidatos: `godot --path game --script res://tests/tour_shots.gd -- --out=<carpeta>`.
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

Flujo: menú → elegir mapa → selección de candidato → partida (pausa, urnas, subidas de nivel) → fin de partida (estadísticas, comisiones, mapa desbloqueado) → otra vez / cambiar / tienda / menú. Desde el menú, también la **tienda de favores** (mejoras permanentes).

## Meta-progresión

Datos en `data/meta.json` y en cada `data/stages/<mapa>.json` (formato en [`data/README.md`](data/README.md#meta-progresión-metajson)); estado del jugador en el autoload `Meta` (`scripts/core/meta.gd`, `user://progreso.cfg`).

- **Comisiones**: las sueltan los jefes al caer (1 en Las calles, 4 en Campaña, 16 en La Moncloa; hay 3 jefes por mapa) en una saca que hay que recoger. Se guardan al acabar la partida, ganes, pierdas o abandones; al ganar, las que queden en el suelo se recogen solas. Se ven en el HUD (bajo las bajas), en el fin de partida y en el menú.
- **Tienda de favores** (menú, `scenes/shop.tscn`): 17 mejoras permanentes en tres grupos con scroll (Aguante, Ofensiva, Campaña; rueda, arrastrar con el dedo o foco de teclado/mando): una por cada estadística del candidato y «Recuento de votos» (+1 re-roll por partida, hasta 5). Las de porcentaje dan **+5 %** por compra (vida máxima, recuperación, daño, recarga, área, duración, velocidad, alcance de votos, votos y suerte; hasta 8 compras); las que no son porcentaje suman una cantidad fija con tope propio (regeneración +0,1/s hasta 5, blindaje +1 hasta 2, querella +2 hasta 4, indignación +5 % hasta 8, y un solo +1 de proyectiles y de resurrección). Cada compra cuesta el **doble** que la anterior (1, 2, 4, 8...). «Reembolsar todo» devuelve lo gastado. Detalle y tabla en [`data/README.md`](data/README.md#meta-progresión-metajson). Las mejoras se aplican en `World._recompute_stats` (tras las pasivas) y se ven en la selección de candidato (en dorado, con el valor sin mejoras en el tooltip) y en la pausa.
- **Subida tras jefe**: cada jefe tumbado multiplica la vida (×1,5), el daño (×1,25), la densidad (×1,2) y la velocidad (×1,03) de lo que sale después, y se acumula. Sin mejoras, el tramo final se vuelve muy duro: es lo que empuja a comprar. Con el bot de `balance.gd` (4 candidatos × 3 semillas, 10 min) y las 17 mejoras de la v0.13: Las calles 5/12 sin mejoras, 10/12 con 1 compra de cada (17 comisiones), 9/12 con 2 (51) y 10/12 con 4; Campaña 2/12, 6/12, 10/12 y 11/12; La Moncloa 2/12, 5/12, 7/12 y 11/12. Con 2 compras solo de las 9 mejoras de antes: Campaña 9/12 y La Moncloa 2/12, así que las 8 nuevas pesan sobre todo en La Moncloa (allí los jefes pagan 16 y salen baratas). Con 12 partidas por cifra el ruido es de ±1-2. Medido en la v0.12 (9 mejoras): Las calles 6/12, 9/12 (m2), 10/12 (m4), 12/12 (m8); Campaña 5/12, 7/12, 8/12, 11/12; La Moncloa 1/12, 6/12, 5/12, 9/12. Los bots no usan re-rolls (eligen siempre la primera opción). Con la tienda a +25 % (hasta la v0.11), 2 compras de cada ya daban 12/12 en Las calles y Campaña y 8/12 en La Moncloa. `--stage=<mapa>` y `--meta=<n>` (o `--meta=vida:2,dano:1`) para medirlo.
- **Mapas** (`scenes/map_select.tscn`, menú → Jugar): Las calles (abierto), Campaña (se abre ganando Las calles; vida de enemigos ×2) y La Moncloa (se abre ganando Campaña; ×4). Cada uno con su suelo, decorado, enemigos y jefes (`tools/art/mapas.py`). **Ganar un mapa = aguantar sus 10 minutos.**
- **Modos de partida** (pantalla *Elige mapa*, una ficha bajo el mapa que la abre; detalle en `data/README.md`, «Modos de partida»): ganar Las calles abre el **limit break** (rivales ×1,5 de vida y daño; las armas al máximo siguen mejorando daño, cadencia, área o disparos, con tope por opción), ganar Campaña los **huecos de arma restringidos** (quitas hasta 5; +10 % de votos por hueco) y ganar La Moncloa el **modo ilimitado** (sin límite de 10 min; la vida de los rivales se dobla cada 2 min y los jefes vuelven cada 5). Lo elegido se guarda. Balance (bot de `balance.gd`, Las calles, 8 partidas, 601 s; medido con la tienda aún a +25 % por compra, así que las cifras con mejoras hoy son algo más bajas): sin modos gana 4/8; limit break sin mejoras 1/8 (es un reto); con 1 compra de cada mejora, 6/8 sin modo, 3/8 con limit break y 4/8 con limit break + 3 huecos quitados (llega al limit break hacia el minuto 2-4 en vez del 5-8). Ilimitado con 3 compras de cada (daño de los rivales ×1,08/min): pasan del minuto 10 y caen entre el 24 y el 35 (con ×1,05/min uno seguía vivo en el 30; por eso se subió). Atajo: `--modos=limit_break,slots:3,endless` (o `?modos=...` en el export Web local; no se guarda; con `--unlock` para que no estén cerrados).
- **Logros** (*Menú → Logros*, `scenes/achievements.tscn`; datos en `data/achievements.json`, formato y calibración en [`data/README.md`](data/README.md#logros-achievementsjson)): más de 150, en cinco categorías (armas, candidatos, mapas, ilimitado y trayectoria). Uno por arma («Máster en …»: tumbar N rivales con ella, N calibrado con los bots para unas 3-4 partidas usándola), sobrevivir y ganar cada mapa con cada candidato, ganar cada mapa (también con limit break o con huecos quitados), minutos en el ilimitado y otros (partidas, bajas, jefes, fusiones, nivel, comisiones gastadas, ganar sin cafés ni urnas...). Cada uno da **1 comisión, una vez**; en partida salen en un aviso arriba a la derecha. **El limit break solo deja pasar del máximo las armas cuyo logro ya tienes** (la subida de nivel, la urna y la ficha del arma dicen qué falta). Se guardan como contadores en `user://progreso.cfg` (sección `logros`).
- **Guardado en la nube** (autoload `CloudSave`, fusión en `CloudMerge`, ventana `CloudPanel`): sincroniza el progreso con un código o una cuenta de Google ([`docs/cuentas.md`](../docs/cuentas.md)) y sube las marcas de la [clasificación](../docs/clasificacion.md), solo en el export Web. Reglas y despliegue en [`docs/guardado-nube.md`](../docs/guardado-nube.md). Al añadir progreso nuevo a `progreso.cfg` se sincroniza solo (máximo / OR / unión); si es un contador que se debe sumar entre dispositivos, añádelo a `CloudMerge.SCHEMA`.
- Atajos de desarrollo: `--unlock` abre todos los mapas y modos (sin guardarlo) y `--comisiones=<n>` suma comisiones a la cartera (sí se guarda); en el export Web, `?unlock&comisiones=20` (solo en local). Para desbloquear de verdad el mapa 2: `?start=perro_farsez&time=595&god` y aguantar 5 s.

## Motor y rendimiento

Pensado para cientos de enemigos en navegador (single-thread, GDScript):

- **Sin nodos por entidad.** Enemigos, papeletas y números de daño son arrays empaquetados (`PackedVector2Array`, `PackedFloat32Array`...) en `World`; los muertos se compactan una vez por tick. Los disparos son objetos `Shot` reutilizados (pool).
- **Colisiones = círculos** sobre una **rejilla espacial** de celdas de 32 px centrada en el jugador (listas enlazadas en arrays, se rehace cada tick sin reservar memoria). Las armas preguntan `enemies_in_circle()` y `nearest_enemies()`.
- La separación entre enemigos es aproximada: la mitad de ellos por tick y como mucho `SEPARATION_CHECKS` (4) vecinos. Los enemigos que se alejan más de 700 px reaparecen por delante.
- **Tope de enemigos activos** por fase (`scaling.max_enemies`, 900 en Las calles; `max_enemies_mobile`, 550, en móviles). Con el tope lleno, un enemigo nuevo **recicla** el hueco de uno normal que esté a más de 470 px (nunca jefes, élites ni rompibles); si no hay ninguno, no sale. Los datos por tipo de enemigo (velocidad, daño, empuje) están copiados en arrays para no leer diccionarios en los bucles calientes.
- **Papeletas**: pasado `progression.max_gems` (300), la papeleta más lejana fuera de pantalla se recicla donde cae el enemigo (con sus votos y los nuevos), y solo si todas están en pantalla se suman a la más cercana: cada baja sigue soltando su papeleta, nunca se pierden votos y el suelo no se satura.
- **Dibujo inmediato**: `WorldView._draw()` pinta suelo en mosaico (una llamada con `tile`), decorado por trozos deterministas, papeletas, enemigos (solo los visibles), jugador, disparos y números.
- **Zonas** (charcos, minas, golpes del cielo, anillos) son objetos `Zone` reutilizados, con tope global de 96; los rayos, conos y explosiones son efectos visuales breves (`Fx`) que no tocan la simulación.
- Medido en escritorio (tests): ~0,7 ms por tick con 500 enemigos, ~1,2 ms con el tope de 900 lleno y ~3 ms con 8 fusiones y 600 enemigos.
- Armas por personaje (tests): ~3-3,5 ms con 10 fusiones y ultras de todos los personajes a la vez y 600 enemigos (tests de rendimiento); una partida de 10 minutos simulada va a ~0,3 ms por tick de media. Los trenes y caballos viven poco (cruzan la pantalla y se van; los vagones descarrilados, como mucho 48, estallan en un segundo o dos: ~1,4 ms por tick con trenes chocando sin parar y 900 enemigos) y el golpe a toda la pantalla es una pasada por los enemigos cada pocos segundos.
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

juega partidas de 10 minutos con el bot de los tests (elige siempre la primera mejora) y saca, minuto a minuto, enemigos vivos, nivel, vida, bajas, papeletas, reciclados y coste del tick; al final, cuándo llegó la ultra y con qué armas acabó (`*` = común). `--char=<id>` juega solo con ese candidato; `--modos=limit_break,slots:3,endless` con modos de partida (con el ilimitado, sube `--secs` para pasar del minuto 10). Con las curvas actuales el bot aguanta los primeros 5 minutos siempre y llega al final en 5 de 8 partidas.

Los objetos del mapa van en los mismos arrays que las papeletas (`g_kind` 0 = votos; `k` ≥ 1 = `data/pickups` en orden). Los rompibles y los élites son enemigos con una marca, así que las armas les pegan sin código aparte. Si hay una urna y una subida de nivel a la vez, la pantalla de juego abre antes la urna.

`World` no depende de la UI: los tests crean un `World`, llaman a `setup()` y avanzan con `step(dt, dirección)`.

### Tipos de arma (`kind`)

| kind | Comportamiento |
|---|---|
| `nearest` | Dispara `amount` proyectiles al enemigo más cercano (hasta 360 px). |
| `facing` | Dispara hacia donde miras; corrige la puntería si hay un enemigo a menos de 75°. |
| `random` | Dispara en direcciones al azar (o en espiral con `spiral`). |
| `orbit` | Objetos que giran a tu alrededor durante `duration` s y descansan `cooldown` s. |
| `aura` | Daña cada `cooldown` s a todo lo que esté dentro de `radius` (puede curarte o no dejar entrar). |
| `chain` | Rayo instantáneo que salta de enemigo en enemigo (puede ramificarse o caer al azar en pantalla). |
| `cone` | Golpe instantáneo en abanico hacia donde miras (en redondo, o a un lado y al otro). |
| `puddle` | Charcos cerca de los enemigos que dañan cada `tick` s y ralentizan. |
| `mine` | Minas que dejas a tu paso y estallan cuando las pisa un enemigo (o que se quedan y se rearman). |
| `strike` | Golpes desde el cielo sobre enemigos al azar, con sombra de aviso (o en racimo). |
| `nova` | Anillos que crecen desde ti (o entre los rivales) y golpean una vez a cada enemigo. |
| `line` | Cuerpos que cruzan la pantalla en línea recta y lo atraviesan todo (caballos, lanchas, el avión). Con `cars`, trenes de varios coches por vías que caen del cielo antes de que pasen; si dos se tocan, los vagones descarrilan, rebotan y estallan. Con `wake`, dejan una estela de agua que frena y se desvanece. |
| `screen` | Golpea a todos los enemigos en pantalla cada `cooldown` s (o a medio damero). Solo las ultras. |
| `beam` | Láseres desde ti que barren girando, apuntan al más cercano o van y vienen. |
| `turret` | Torretas que plantas y disparan solas (una cura). |
| `pet` | Aliados que persiguen al rival más cercano y le muerden. Con `hive`, además levantan panales que pegan a los rivales y revientan. |
| `vortex` | Remolinos que atraen a los rivales a un punto y los dañan (y pueden estallar al final). Con `star`, una estrella de seis puntas que se traza, atrae a sus trazos y daña a lo largo de ellos. |
| `mark` | Marca rivales que estallan al rato o al caer (y la marca puede contagiarse). |
| `trail` | Rastro que daña por donde andas: quieto no hace nada. |
| `decoy` | Señuelos a los que van los rivales en vez de a ti (y pueden estallar). |
| `barrier` | Cargas que paran golpes enteros y empujan (o devuelven el daño). |

Los proyectiles (`nearest`, `facing`, `random` y los disparos de las torretas) admiten además rebote (`bounces`), bumerán (`returns`), multiplicarse al matar (`split`), disparo hacia atrás (`back`), teledirigido (`homing`), dividirse al dar (`fork`), pararse y salir lanzados (`pause`), estallar (`explode`), crecer (`grow`) y rebotar en los bordes de la pantalla (`walls`). Un tipo nuevo se añade en `Weapon.update()`, en `GameData.WEAPON_KINDS` y en `GameData.MECHANIC_FLAGS`. Todo lo demás (armas concretas, niveles, números, fusiones) es dato.

**Regla permanente: no hay dos armas con la misma mecánica.** La mecánica es el `kind` más los interruptores de comportamiento activos al nivel máximo (en las tablas, en código entre paréntesis); los números y el dibujo no cuentan. La validación de datos da error y `test_unique_mechanics` falla si un arma nueva repite la de otra (ver [data/README.md](data/README.md#regla-una-mecánica-un-arma)).

### Armas comunes, armas de cada personaje, fusiones y ultra fusiones

Hay dos clases de armas (ver `owner` en [data/README.md](data/README.md)):

- **Comunes** (sin `owner`): sátira de la política en general. **Le pueden salir a cualquier candidato** al subir de nivel o en una urna. Cuando son nuevas salen algo menos que las específicas (`progression.common_weight`, 0,35) para que cada partida tenga la personalidad de su candidato.
- **Específicas** (`owner` = el personaje): **solo le salen a él**. Cada candidato tiene 8, cada una con una mecánica distinta (y distinta de las de los demás); empieza con una de ellas.

Huecos: 6 armas (`progression.max_weapons`), mezclando comunes y específicas como quieras; no caben todas, así que hay que elegir. Las pasivas son de todos: son estadísticas (área, recarga, vida...) que sirven a cualquier arsenal.

- **Fusión** (carta dorada): un arma al nivel máximo + su **compañera** (a cualquier nivel) se convierte en la fusión, en el mismo hueco; la compañera se queda. Las fusiones van siempre entre armas de la misma clase: **específica + específica del mismo candidato** (3 por candidato) o **común + común** (5 fusiones comunes, que puede conseguir cualquiera). No hay fusiones mixtas. Salen las primeras al subir de nivel y en la urna. Cada fusión tiene también una mecánica propia que no repite ninguna otra arma.
- **Ultra fusión** (carta púrpura): cuando llevas **4 armas específicas del candidato al nivel máximo** (`requires` en la ultra; las ya fusionadas cuentan como completas; **las comunes no cuentan**), cae una urna a tus pies con aviso en pantalla; la ultra sale la primera en esa urna o en la siguiente subida de nivel, lo que llegue antes. Va en un hueco extra y es la más fuerte de su candidato. Con 4 específicas quedan 2 huecos libres para comunes sin renunciar a la ultra. Para que el arsenal no se diluya entre tantas armas, lo que ya llevas sale 4 veces más (`owned_weight`). Además, cada candidato tiene **afinidad** con 2 o 3 comunes y con varias pasivas (`affinity`): le salen unas 3 veces más (una común afín sale como una propia) sin que desaparezcan las demás.

Todo es sátira con apodos sobre posiciones y temas públicos; ningún nombre real. La columna «Inspiración» dice de qué survivor-like viene la idea de la mecánica (solo la idea de juego: nada de nombres, arte ni números de esos juegos).

#### Armas comunes

| Arma | Mecánica | Parodia de | Inspiración |
|---|---|---|---|
| Zasca | hacia donde miras (`facing`) | los zascas en el escaño y en redes | disparo frontal (Vampire Survivors: Knife) |
| Derogar | golpe en abanico (`cone`) | el «derogaremos» de toda oposición | golpe en abanico, cuerpo a cuerpo (idea habitual del género) |
| No me consta | aura (`aura`) | «no sabía a qué se dedicaba» | aura de daño (Vampire Survivors: Garlic) |
| Cortina de humo | señuelo (`decoy`) | la polémica nueva para tapar la de ayer | señuelo que atrae a los enemigos (idea habitual del género) |
| Escrache | marca y detona (`mark`) | las protestas en la puerta | marca que detona tras un retardo (idea habitual del género) |
| Banderazo | golpe en abanico · a un lado y al otro (`cone+alternate`) | las banderas en todo mitin | latigazo alterno a un lado y otro (Vampire Survivors: Whip) |
| Tasa turística | al más cercano · rebota (`nearest+bounces`) | las tasas turísticas municipales | proyectil que rebota entre enemigos (idea habitual del género) |
| Bulo | al más cercano · se divide al dar (`nearest+fork`) | los bulos que se reenvían sin comprobar | proyectil que se bifurca al impactar (idea habitual del género) |
| Encuesta de cocina | rayo encadenado · cae al azar en pantalla (`chain+storm`) | las encuestas «cocinadas» | rayos que caen y saltan (Vampire Survivors: Lightning Ring, con cadena) |
| Puertas giratorias | láser (`beam`) | del escaño al consejo de administración | láser que barre girando (HoloCure: Fan Beam) |

| Arma al máximo | + Compañera | → Fusión | Mecánica | Qué hace |
|---|---|---|---|---|
| Zasca | Derogar | **Zasca en toda la boca** | hacia donde miras · estalla (`facing+explode`) | zascas gigantes que lo atraviesan todo y revientan en cada boca. |
| No me consta | Cortina de humo | **Comisión de investigación** | agujero que atrae (`vortex`) | un agujero negro que se lo traga todo durante años y no concluye nada. |
| Tasa turística | Escrache | **Moratoria hotelera** | en direcciones al azar · rebota en los bordes (`random+walls`) | maletas que rebotan contra los bordes de la pantalla sin parar. No cabe ni una más. |
| Bulo | Encuesta de cocina | **Reenviado muchas veces** | marca y detona · en cadena (`mark+contagion`) | cada bulo que estalla marca a los de alrededor, y esos a los suyos. |
| Puertas giratorias | Banderazo | **Consejo de administración** | órbita · se aleja y vuelve · sin descanso (`orbit+expand+permanent`) | sillones del consejo que giran sin descanso, se alejan y vuelven. Vitalicio. |

#### Perro Farsez (El Superviviente)

| Arma | Mecánica | Parodia de | Inspiración |
|---|---|---|---|
| Carta a la ciudadanía (inicial) | al más cercano (`nearest`) | las cartas abiertas a la ciudadanía | proyectil al más cercano (Vampire Survivors: Magic Wand) |
| Alta velocidad | cruza la pantalla · con vagones que descarrilan · chocan de frente (`line+cars+crash`) | los retrasos e incidencias de los trenes | tren por vías que caen del cielo; al cruzarse, descarrila y estalla (propia). Sale uno cada 3 s, pero en cada salida hay una tirada: 10 % llega 5 s tarde, 25 % 3 s tarde (con aviso «¡Retraso!») |
| Levantar un muro | barrera que para golpes (`barrier`) | «levantar un muro» frente al rival | escudo con cargas que bloquea golpes (propia) |
| Manual de resistencia | torretas (`turret`) | su libro de memorias y las firmas | torreta desplegable (Brotato: torretas del Engineer) |
| Máquina del fango | charcos (`puddle`) | «la máquina del fango» | charcos que dañan y ralentizan (Vampire Survivors: Santa Water) |
| Cambio de opinión | al más cercano · bumerán (`nearest+returns`) | los cambios de opinión | bumerán (Vampire Survivors: Cross) |
| Geometría variable | órbita · se aleja y vuelve (`orbit+expand`) | los apoyos parlamentarios cambiantes | órbita que se abre y se cierra (propia) |
| Colchón nuevo | hacia donde miras · rebota en los bordes (`facing+walls`) | cambiar el colchón al llegar | rebota en los bordes (Vampire Survivors: Runetracer) |

| Arma al máximo | + Compañera | → Fusión | Mecánica | Qué hace |
|---|---|---|---|---|
| Carta a la ciudadanía | Máquina del fango | **Cinco días de reflexión** | al más cercano · se para y sale lanzado (`nearest+pause`) | cinco cartas se paran a reflexionar en el aire y luego salen lanzadas. Sigues. |
| Alta velocidad | Cambio de opinión | **Caos ferroviario** | cruza la pantalla · con vagones que descarrilan · chocan de frente · cambia de vía (`line+cars+crash+derail`) | trenes de cinco coches con desvíos a mitad de vía; la mitad se cruzan y descarrilan. |
| Levantar un muro | Manual de resistencia | **Resistir es vencer** | anillos · te protege (`nova+shield`) | tres muros seguidos y, mientras se levantan, nadie te toca. |

**Ultra fusión: Falcon presidencial** — cruza la pantalla · bombardea (`line+bombs`). el avión oficial cruza la pantalla soltando una alfombra de bombas. Viaje institucional. Inspiración: bombardeo a lo largo de un recorrido (propia).

#### Almendro Truñez Frijol (El Registrador)

| Arma | Mecánica | Parodia de | Inspiración |
|---|---|---|---|
| Préstame tu voto (inicial) | al más cercano · se pasa a tu bando (`nearest+charm`) | el «préstame tu voto» a los votantes del rival | el rival alcanzado se pasa a tu bando unos segundos, te escolta y embiste a los suyos (propia) |
| El yate de un amigo | cruza la pantalla · deja estela que frena · persigue un rato (`line+chase+wake`) | la foto en el yate de un amigo | entra recto, persigue 2 s (más con la duración) y se va, con estela de agua que frena (propia) |
| Sobres en B | minas (`mine`) | la caja B de su partido | minas (Brotato: Landmines) |
| Alijo | golpes desde el cielo (`strike`) | los alijos de las rías | golpe del cielo con aviso previo (idea habitual del género) |
| Mayoría absoluta | rayo encadenado (`chain`) | sus mayorías absolutas en casa | rayo encadenado (idea habitual del género) |
| La lista más votada | golpe en abanico · en redondo (`cone+full`) | «debe gobernar la lista más votada» | golpe en redondo (idea habitual del género) |
| Gaviotas | en direcciones al azar · en espiral (`random+spiral`) | el pájaro de los carteles de su partido | disparo en espiral (patrón de bullet hell) |
| Depende | hacia donde miras · también hacia atrás (`facing+back`) | la retranca del «depende» | disparo delante y detrás (Vampire Survivors: Knife con proyectil trasero) |

| Arma al máximo | + Compañera | → Fusión | Mecánica | Qué hace |
|---|---|---|---|---|
| Préstame tu voto | El yate de un amigo | **Crucero por las rías** | órbita · sin descanso · doble anillo (`orbit+permanent+rings`) | seis yates en dos anillos que no amarran nunca. |
| Sobres en B | Alijo | **Caja B** | minas · suelta minas (`mine+child`) | cada sobre que estalla suelta tres sobres más pequeños. |
| Mayoría absoluta | La lista más votada | **Ganamos las elecciones** | rayo encadenado · se ramifica (`chain+branch`) | la descarga se parte en dos en cada salto, hasta quince escaños. Gobernar es otra cosa. |

**Ultra fusión: La foto** — toda la pantalla (`screen`). alguien saca la foto. Destello en toda la pantalla: daño a todos y se quedan de piedra. Inspiración: golpe a toda la pantalla (Vampire Survivors: Pentagram).

#### Sanvago Abrahamscal (El Indignado)

| Arma | Mecánica | Parodia de | Inspiración |
|---|---|---|---|
| Gorras de importación (inicial) | hacia donde miras · crece al avanzar (`facing+grow`) | su cercanía a la derecha de EE. UU. y sus convenciones | proyectil que crece al avanzar (propia) |
| Reconquista | cruza la pantalla · apunta (`line+aim`) | el vídeo a caballo y la «reconquista» | carga desde detrás de ti (propia) |
| Encierro | en direcciones al azar (`random`) | la defensa de los toros | disparos al azar en parábola (Vampire Survivors: Axe) |
| Cierre de chiringuitos | señuelo · estalla (`decoy+explode`) | «cerrar chiringuitos» (que conoce por dentro) | señuelo que estalla (idea habitual del género) |
| Bendición de Neyantahu | agujero que atrae · estalla · en estrella (`vortex+explode+star`) | su alineamiento con el gobierno de su aliado de Oriente Próximo (la estrella, con los colores de esa bandera) | estrella que se traza, atrae a sus trazos y estalla (propia) |
| Apoyo incondicional | aura · te cura (`aura+leech`) | su apoyo sin matices a un gobierno extranjero | aura que roba vida (idea habitual del género) |
| Nómina pública | órbita · crece con las bajas (`orbit+kill_bonus`) | no haber cotizado fuera de la política | arma que escala con las bajas (idea habitual del género) |
| Motosierra importada | láser · apunta (`beam+aim`) | la motosierra del amigo argentino | láser que apunta al más cercano (idea habitual del género) |

| Arma al máximo | + Compañera | → Fusión | Mecánica | Qué hace |
|---|---|---|---|---|
| Gorras de importación | Bendición de Neyantahu | **Toma de posesión** | al más cercano · estalla (`nearest+explode`) | fuegos artificiales de la toma de posesión del amigo americano. Estallan en los rivales. |
| Reconquista | Apoyo incondicional | **Covadonga** | golpes desde el cielo · en racimo (`strike+cluster`) | peñas que caen del monte sobre los rivales y se parten en pedruscos. Aquí empieza todo. |
| Encierro | Cierre de chiringuitos | **Sanfermines** | en direcciones al azar · rebota · se multiplica al matar (`random+bounces+split`) | toros que rebotan, y cada rival que cae suelta otro toro. El chiringuito, abierto. |

**Ultra fusión: ¡Santiago y cierra!** — cruza la pantalla · apunta · en muralla (`line+aim+wall`). una muralla de caballería barre la pantalla de lado a lado una y otra vez. Inspiración: muralla que barre la pantalla (propia).

#### Fumada Colgau (La Activista)

| Arma | Mecánica | Parodia de | Inspiración |
|---|---|---|---|
| ¡Stop desahucios! (inicial) | al más cercano · teledirigido (`nearest+homing`) | su etapa de activista contra los desahucios | proyectil teledirigido (idea habitual del género) |
| Superilla | rastro al andar (`trail`) | las supermanzanas y el urbanismo táctico | rastro al andar (idea habitual del género) |
| Macetones | minas · no se gasta (`mine+persist`) | los macetones y bloques de hormigón | obstáculos que se quedan y golpean (propia) |
| ¡Sí se puede! | anillos (`nova`) | el grito de las sentadas, ahora en el ayuntamiento | anillo expansivo (idea habitual del género) |
| Todos y todas | hacia donde miras · se divide al dar (`facing+fork`) | el femenino genérico de su alcaldía | proyectil que se bifurca, en abanico (propia) |
| Sentada en el portal | barrera que para golpes · devuelve el golpe (`barrier+reflect`) | las sentadas ante los portales | escudo que devuelve el golpe (idea habitual del género: espinas) |
| La colmena del barrio | aliados que persiguen · levantan panales (`pet+hive`) | el disfraz de abeja de sus protestas | invocaciones (idea habitual del género) que levantan panales que atrapan y revientan (propia) |
| Ni sí ni no | láser · va y viene (`beam+swing`) | «ni sí ni no, sino todo lo contrario» | láser que va y viene (propia, variante de HoloCure: Fan Beam) |

| Arma al máximo | + Compañera | → Fusión | Mecánica | Qué hace |
|---|---|---|---|---|
| ¡Stop desahucios! | Sentada en el portal | **Obra social** | torretas · te cura cerca (`turret+heal`) | abres un local de obra social que dispara pancartas y te cura si estás cerca. |
| Superilla | Macetones | **Zona de bajas emisiones** | aura · no deja entrar (`aura+repel`) | a tu alrededor, zona de bajas emisiones. El que entra sale despedido y tosiendo. |
| ¡Sí se puede! | Todos y todas | **Marea violeta** | anillos · brota entre los rivales (`nova+remote`) | cuatro olas violetas brotan entre los rivales y crecen hasta arrasar. Todas a una. |

**Ultra fusión: Superilla total** — toda la pantalla · en damero (`screen+grid`). la pantalla es un damero de superillas que se encienden por turnos. Paso de peatón. Inspiración: golpe a toda la pantalla en damero (propia).

La sátira va contra los políticos y sus posiciones públicas, nunca contra ninguna religión ni pueblo: nada de símbolos religiosos ni estereotipos.

## Abrir y ejecutar

1. Abre Godot 4.7.x, *Importar* y elige `game/project.godot`.
2. Pulsa F5.

Atajos de desarrollo (argumentos tras `--`, solo escritorio):

```powershell
godot --path game -- --start=perro_farsez --time=240 --autopick --god
```

`--start=<personaje>` empieza la partida directamente (`--stage=<fase>` opcional); `--time=<s>` empieza en ese segundo (oleadas más duras); `--autopick` elige sola la primera mejora; `--god` no recibes daño; `--weapons=<id[:nivel],...>` y `--passives=...` cambian lo que llevas; `--drop=<id,...>` suelta esos objetos del mapa alrededor del jugador al empezar; `--levels=<n>` empieza con n subidas de nivel pendientes (para probar la elección); `--perf` muestra el medidor de rendimiento (también **F3** en partida: FPS, enemigos, papeletas, reciclados, coste del tick y del dibujo; con él visible escribe una línea `[perf]` por segundo en la consola); `--lowend` usa el tope de enemigos de móvil; `--unlock` abre todos los mapas y modos; `--modos=limit_break,slots:3,endless` juega con esos modos de partida (sin guardarlo); `--comisiones=<n>` suma comisiones; `--scene=res://scenes/<x>.tscn` abre otra escena; `--shot=<png>` guarda una captura tras `--frames=N` (60) y sale.

En el export Web los mismos atajos van en la URL, **solo si se sirve desde `localhost` o `127.0.0.1`** (en jugar.anotop.app se ignoran): `http://localhost:8000/?start=perro_farsez&time=300&god&autopick&perf`.

## Tests

```powershell
godot --headless --path game --script res://tests/run_tests.gd
```

Validan los datos (y que la validación detecta datos rotos), la curva de nivel, los niveles de las armas, que cada tipo de arma mata, los arsenales (7 armas específicas de formas distintas, 3 fusiones y 1 ultra por personaje; a cada uno solo le salen las suyas y las comunes en subidas y urnas), la pool común (sus fusiones con cualquier personaje, que sale menos que lo específico y que no cuenta para la ultra), los trenes (vías que caen antes, vagones por nivel, un golpe por coche, choques que descarrilan, vagones que saltan, rebotan y estallan), la muralla de caballería, el avión con bombas, el golpe a toda la pantalla, la ultra fusión (cuándo se desbloquea con 4 específicas, urna, hueco extra), las elecciones al subir de nivel (sin repetir, topes de armas/pasivas, consolación), las pasivas, papeletas y su fusión, daño por contacto, invulnerabilidad y muerte, oleadas y eventos, el escalado (curvas, vida por nivel, más daño con el tiempo, densidad a mitad de partida, hordas, enjambres que rodean, tope de enemigos con reciclado y móvil, papeletas que se suman a la más cercana), los objetos del mapa (cada efecto, topes en el suelo, moción con jefes y fuera de pantalla, congelación, aforamiento, sacas y sus proporciones, élites, urnas con sus pesos 1/3/5, ganchos y consolación), las sinergias (rasgo único y estadísticas distintas por candidato, afinidades en subidas y urnas sin perder variedad, suerte, resurrección, querella, indignación, duración, los objetos nuevos y sus fichas en el suelo, rendimiento con querella y cordón con el tope lleno), la meta-progresión (precio que se duplica, +5 % por compra, guardado, reembolso, desbloqueo de mapas, vida ×2/×4 y comisiones ×4 por mapa, subida tras jefe y que se acumula, recogida al ganar), los modos de partida (desbloqueo por mapa y guardado, limit break: rivales ×1,5, opciones solo al máximo, cuánto da cada una, topes, en subidas y urnas, pasa a la fusión; huecos: mínimo uno, +10 % de votos por hueco, no se ofrecen armas de más y se llega antes al limit break; ilimitado: no acaba a los 10 min, la vida se dobla cada 2 min, oleadas y jefes que vuelven, rendimiento en el minuto 20 con el tope lleno), una partida simulada de 3 minutos con cada personaje (un bot sencillo) y el rendimiento con 500 enemigos, con el tope lleno y con todas las fusiones y ultras. Salen con código 1 si algo falla.

## Arte

Todo el arte es pixel art generado por script (Pillow):

```powershell
python tools/art/generate.py
```

`generate.py` escribe retratos (48x48), fondos de menú (320x180), iconos (9x9), el título y la fuente; al final llama a `survivors.py`, que genera los sprites de campo (tira de 2 fotogramas de 16x24 mirando a la derecha), proyectiles, papeletas, iconos de pasivas y el suelo y decorado de la fase, a `objetos.py` (objetos del mapa, urna dorada y la saca rompible) y a `mapas.py` (suelo y decorado de Campaña y La Moncloa, sprites de campo de sus enemigos, la comisión e iconos de suerte y recuperación).

## Sonido

Música y efectos se definen en `data/audio.json` y los toca el autoload `Audio` (`scripts/core/audio.gd`):

- Buses `Musica`, `Efectos` y `Voz` (este, preparado para cuando haya voces). Volumen en Opciones → Sonido (No / Bajo / Medio / Alto / Máx.), guardado en `user://ajustes.cfg`.
- Música por pantalla (`screens`), por fase (`stages`) y la del jefe (`boss`, mientras haya uno vivo), con fundido cruzado. Las pistas en bucle llevan `loop=true` en su `.ogg.import`.
- Efectos con tope de copias (`voices`), tiempo mínimo (`cooldown`) y variación de tono (`pitch`). El mundo no emite señales por golpe: suma contadores (`snd_hits`, `snd_kills`...) y la pantalla de juego lanza como mucho un efecto de cada tipo por fotograma. Las papeletas seguidas suben de tono.
- Los botones suenan solos (pulsar, pasar por encima, moverse con teclado/mando); las ventanas, al abrir y cerrar.
- En el navegador no suena nada hasta la primera pulsación (autoplay); la música pedida antes arranca entonces.
- La selección de candidato enseña su `quote` en un bocadillo.

El audio propio se regenera con `python tools/audio/compose.py --kenney <carpeta de Kenney Interface Sounds>` (necesita numpy y ffmpeg). Fuentes y licencias de cada archivo: `assets/audio/CREDITS.md`.

## Exportar a Web (single-thread)

Requiere las plantillas de exportación de la misma versión. El preset `Web` está en `export_presets.cfg` (sin threads ni extensions, salida a `../web/index.html`). Incluye `data/*.json` (filtro de no-recursos) y excluye `tests/`.

```powershell
godot --headless --path game --export-release Web
```

No cambies `variant/thread_support` ni `extensions_support`: así no hacen falta cabeceras COOP/COEP (necesario para poder poner anuncios).

## Pantalla y escalado

El juego llena todo el lienzo del navegador, sin bandas negras, en cualquier proporción (16:9, 21:9, 4:3, móvil en vertical u horizontal).

- **Lienzo lógico**: `project.godot` usa stretch `viewport` + aspect `expand`. El lienzo mide como mínimo 640x360 y crece por el lado que sobra: en 21:9 se ve más mundo a los lados; en 4:3 y en vertical, más arriba y abajo.
- **Escala** (`scripts/core/pixel_scale.gd`, autoload `PixelScale`): cada vez que cambia la ventana elige cuántos píxeles físicos mide un píxel del juego.
  - **Entero** (x2, x3...) si así el lado corto enseña como mucho un 20 % más que la base. Todos los píxeles miden igual y no "bailan" al mover la cámara. Es lo normal en móviles con devicePixelRatio 2-3 y en 1080p/1440p a pantalla completa.
  - **Fraccional con filtro `Nearest`** en el resto. Con un entero la vista crecería demasiado: una ventana de 1920x969 (1080p con las barras del navegador) a x2 enseñaría 960x484, más del doble de mundo, y la UI quedaría diminuta. Con `Nearest` no se emborrona; los píxeles miden n o n+1 píxeles físicos, algo que casi no se nota a partir de x2,5.
  - El navegador da el lienzo en píxeles físicos (CSS x devicePixelRatio), así que en pantallas hidpi también se ve nítido.
- **Mundo**: `World.set_view()` recibe el tamaño del lienzo (lo llama `game.gd` al cambiar la ventana). La aparición, el reciclado y la desaparición de enemigos y papeletas se alejan lo justo para seguir fuera de pantalla; con 640x360 todo queda como antes (tests y balance no cambian).
- **UI**: las pantallas y ventanas siguen diseñadas a 640x360. `UI.design_frame()` las centra en el lienzo y `UI.bleed()` estira a todo el lienzo los fondos, los velos de las ventanas y las franjas. El fondo usa el múltiplo entero que cubre el lienzo. El HUD (barra de votos, reloj, pausa, efectos, aviso inferior) va anclado a los bordes del lienzo.

### Huecos para anuncios

La plantilla del export (`game/web_shell.html`, `html/custom_html_shell` en `export_presets.cfg`) reserva tres contenedores HTML fuera del lienzo. Están vacíos, sin ningún script, y colapsados (`hidden`) hasta que se integre una red de anuncios:

| id | Dónde | Tamaño |
| --- | --- | --- |
| `#ad-left`, `#ad-right` | Bandas laterales | 160 px de ancho (rascacielos 160x600). Solo en ventanas apaisadas de 1280 px o más; en las demás se ocultan aunque estén activadas. |
| `#ad-bottom` | Banner inferior | 90 px de alto (728x90). 50 px (320x50) si la ventana mide menos de 768 px de ancho o menos de 500 de alto. |

- El lienzo (`#game`) ocupa todo lo que dejan libre los huecos visibles (CSS grid). Godot reescala solo al cambiar su tamaño.
- Para enseñar o colapsar un hueco: `anotopAds.show('bottom')` / `anotopAds.hide('bottom')` (también `left` y `right`), o quitar o poner el atributo `hidden`. `anotopAds.slot('bottom')` devuelve el elemento donde la red de anuncios pinta el anuncio.
- Al integrar la red: el script del proveedor va en la plantilla (o en `html/head_include`), y la CSP (la genera `tools/post_export.py`, `game_csp()`; ver [`docs/seguridad.md`](../docs/seguridad.md)) debe permitir sus dominios. Lo recomendable es mostrar el hueco solo cuando haya anuncio (para no dejar bandas vacías) y no mostrar anuncios durante la partida en móvil, donde el banner quita mucho alto.
- `html/canvas_resize_policy` es `0` (None): el tamaño del lienzo lo pone la plantilla (`fitCanvas`), no Godot. No lo cambies a `2` (Adaptive): Godot estiraría el lienzo a toda la ventana, por encima de los huecos.
- La plantilla parte de la de Godot 4.7.2. El script de arranque del final es el original, y `tools/post_export.py` busca en él la línea que crea el `Engine`. Al actualizar Godot, compara ese script con el `godot.html` de las plantillas nuevas.

### Despliegue (.wasm en R2)

El `.wasm` (~38 MB) supera el límite de 25 MiB de Cloudflare static assets, así que no va en el Worker. `tools/post_export.py` (lo ejecuta el CI tras el export) lo mueve a `build/r2/index.<hash>.wasm` y deja `web/index.html` cargándolo desde `https://cdn.anotop.app/` (bucket R2 `anotop-assets`). `web/` es salida generada y no se versiona (solo `_headers`, `.assetsignore` y `privacidad.html`). Para probarlo en local sin CDN, sirve `web/` tal cual sale del export (`python -m http.server --directory web`).

## UI de información y opciones

Todo se lee de los datos, sin listas escritas a mano: si cambian las armas, las fusiones o los objetos, la UI lo recoge sola. Los textos salen de `InfoText` (`scripts/ui/info_text.gd`, sin dependencias de la UI, con tests) y las fichas de `InfoCards`.

- **Guía de fusiones** (menú principal y pausa, `FusionGuide`): cada receta (arma al máximo + compañera o pasiva → fusión) y cada ultra fusión con iconos, requisito y efecto; filtro por candidato (y «Comunes» si alguna fusión es de un arma común). Marca las que ya has conseguido alguna vez.
- **Pausa** (`PausePanel`): armas y mejoras que llevas; al señalar una (ratón, foco del teclado/mando o tocarla) la ficha de la derecha da nivel, stats actuales con tus estadísticas aplicadas, qué da el siguiente nivel y en qué fusiones entra. En táctil no hay tooltips, por eso la ficha es fija.
- **Subida de nivel** (`LevelUpPanel`): opciones a la izquierda y, a la derecha, la ficha de la que señales (`InfoCards.choice`): nivel actual » siguiente, qué da este nivel, las stats que cambian (antes » después, con tus estadísticas; las que se quedan igual en una línea aparte, y también las secundarias como velocidad o ángulo si son lo que sube), descripción, mecánica y en qué fusiones y ultra entra con lo que **tienes** y lo que **te falta** (contando la opción como elegida). Pasivas: lo que dan antes » después y tu total. Fusiones: las stats frente al arma que sustituyen. Ratón: señalar enfoca la opción y clic elige; teclado/mando: el foco enseña la ficha, aceptar o 1/2/3 eligen; **táctil: el primer toque solo enseña la ficha y el segundo sobre la misma la elige** (no se elige por error). La ficha larga se desplaza con la rueda o arrastrando. Debajo de las opciones, el botón **«Re-roll (n) · R / Y»** vuelve a sortearlas (gasta uno; también en la elección del arma inicial): clic, un toque, la tecla **R** o el botón **Y** del mando (acción `reroll` en `Controls`), con su sonido (`reroll`). Enseña los que quedan y se apaga a 0 (o si solo hay consolación). Cada partida empieza con 3 (`progression.rerolls`) y «Recuento de votos» de la tienda suma +1 por compra. Las urnas no tienen re-roll (aplican sus mejoras solas).
- **Urna** (`ChestPanel`): las mejoras ya vienen dadas; con el ratón encima de una sale su ficha como tooltip.
- **Objetos del suelo** (`GroundInspector`): nombre y efecto de cualquier objeto del mapa o saca rompible al pasar el ratón (si se ha movido en los últimos 3 s) o manteniendo el dedo quieto 0,35 s; no se come eventos, así que el joystick flotante funciona igual.
- **Selección de candidato**: su rol, sus estadísticas (las básicas y las que cambia, en verde o rojo frente a la base) y las armas que le pueden salir, separadas en propias y comunes (las afines a su estilo, primero y en verde) (común = arma sin `owner`, o con `"common": true` o `"pool": "common"`), con recuadro de detalle y tooltip con la ficha completa.
- **Opciones** (`OptionsPanel`, menú y pausa): números de daño apagados, discretos, normales o grandes (con muestra) y transiciones normales, rápidas o sin animar. El juego no tiene sonido todavía, así que no hay volumen.
- **Contribuir** (`ContributePanel`, menú principal): enlaces al perfil del autor, al repositorio y a `CONTRIBUTING.md` (con `OS.shell_open`: pestaña nueva en el navegador), cómo contribuir en cuatro pasos y la lista de contribuidores con scroll (rueda, arrastre y, con el foco, teclado o mando), leída de `data/contributors.json` (`Contributors`, sin red: la regenera el CI; ver [`docs/desarrollo.md`](../docs/desarrollo.md#contribuidores-en-el-juego)).
- **Guardado**: `user://ajustes.cfg` (en el navegador, IndexedDB): opciones y fusiones conseguidas. La meta-progresión (comisiones, mejoras, mapas ganados) va aparte, en `user://progreso.cfg`.
- Capturas de estas pantallas: `godot --path game --script res://tests/ui_shots.gd -- --out=<carpeta>` (necesita ventana).
