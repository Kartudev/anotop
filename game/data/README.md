# Datos del juego

Todo el contenido vive aquí, en JSON. **Para añadir contenido no hace falta tocar el motor**: crea un archivo nuevo y aparece solo (se detectan todos los `.json` de cada carpeta). Reglas comunes:

- Un elemento por archivo; el `id` debe ser igual al nombre del archivo (`zasca.json` → `"id": "zasca"`).
- Los archivos que empiezan por `_` se ignoran (plantillas, borradores).
- Las rutas son `res://...` (el arte está en `assets/`, generado por `tools/art/`).
- Al arrancar se valida todo (`GameData._validate`): los errores salen en la consola y en el menú; los tests fallan si hay alguno. **Nunca nombres reales de políticos**: arquetipos y apodos.

| Archivo / carpeta | Qué es |
|---|---|
| `stats.json` | Estadísticas del jugador: nombre, icono, valor por defecto, formato. |
| `progression.json` | Curva de nivel, número de mejoras ofrecidas, re-rolls por partida, huecos de armas/pasivas, papeletas, café. |
| `characters/` | Personajes jugables. |
| `weapons/` | Armas. |
| `passives/` | Mejoras pasivas. |
| `enemies/` | Enemigos. |
| `stages/` | Fases (mapas): suelo, decorado, rompibles, oleadas, eventos, hordas, enjambres y escalado. |
| `pickups/` | Objetos del mapa: café, tortilla, folleto, moción, urna, comisión... |
| `meta.json` | Meta-progresión: moneda (comisiones), mejoras permanentes de la tienda (por grupos, una por estadística y los re-rolls) y subida de dificultad tras cada jefe. |
| `achievements.json` | Logros: categorías, plantillas (uno por arma, candidato y mapa) y lista; cada uno da 1 comisión una vez. El de cada arma abre su limit break. |
| `changelog.json` | Notas de parche del menú principal y **versión del juego** (no es contenido: no lo valida `GameData`, sino `Changelog`). |
| `contributors.json` | Contribuidores del repositorio para *Menú → Contribuir* (lo regenera el CI; lo lee `Contributors`). |

## Contribuidores (`contributors.json`)

Lista de la pantalla *Menú → Contribuir*. La lee `scripts/core/contributors.gd`
(`Contributors`) y la regenera el workflow de despliegue en cada release con
`tools/update_contributors.py` a partir de `gh api repos/<repo>/contributors`
(ver [`docs/desarrollo.md`](../../docs/desarrollo.md#contribuidores-en-el-juego)).
El juego nunca llama a la API de GitHub.

```json
{
  "updated": "2026-12-04",
  "contributors": [{"login": "Kartudev", "contributions": 102}]
}
```

- `login`: usuario de GitHub (letras, números y guiones). Los bots
  (`…[bot]`) y los nombres raros se descartan al generar y al leer.
- `contributions`: número de commits que GitHub atribuye a esa cuenta.
- De más a menos aportaciones. Si el archivo falta o está mal, el juego enseña
  al menos al autor. Los tests comprueban que se parsea y valida.

## Notas de parche (`changelog.json`)

Es la **única fuente de verdad de la versión del juego**: el menú principal enseña como versión actual la primera entrada publicada, con sus notas, y debajo (bajando) la hemeroteca con todas las anteriores. Lo leen `scripts/core/changelog.gd` (`Changelog`) y el recuadro `scripts/ui/changelog_panel.gd`.

```json
{
  "entries": [
    {"version": "0.11.0", "date": "", "pending": true, "title": "En tramitación", "notes": ["Lo que ya está hecho para la próxima."]},
    {"version": "0.10.2", "date": "2026-12-04", "title": "Préstame tu voto", "notes": ["Frijol estrena arma inicial…", "…"]}
  ]
}
```

- `version`: `X.Y.Z`, la misma que la etiqueta de la release sin la `v` (`v0.10.2` → `"0.10.2"`).
- `date`: `AAAA-MM-DD`, el día de la release. Obligatoria salvo en la pendiente.
- `title`: titular corto de la versión (sale entre comillas: «Préstame tu voto»).
- `notes`: una línea por cambio, para jugadores: qué notan, no cómo está hecho (nada de nombres de funciones, `kind` ni milisegundos). Con el tono del juego si encaja, sin pasarse.
- `pending: true` (opcional): la próxima versión, que se va rellenando mientras se trabaja. Va siempre la primera, no sale en el menú y no cuenta como versión actual.
- Orden: de la más reciente a la más antigua, sin repetir versiones; las fechas nunca suben al bajar. Lo comprueba `test_changelog` (y `test_changelog_menu`, que el menú enseña esa versión).

### En cada release

1. En `game/data/changelog.json`, la entrada `pending` pasa a ser la nueva versión: pon `version` (la de la etiqueta que vas a crear), `date` (hoy), repasa `title` y `notes` y **quita `"pending": true`**. Si no había pendiente, añade la entrada nueva **arriba del todo**.
2. Opcional: deja una entrada `pending` nueva encima para la siguiente.
3. Pasa los tests (`godot --headless --path game --script res://tests/run_tests.gd`) y haz commit.
4. Crea la release con la misma versión (`gh release create vX.Y.Z ...`). Las notas de la release de GitHub pueden ser las mismas líneas.

## Estadísticas (`stats.json`)

`max_hp`, `move_speed` (px/s), `might` (multiplica el daño), `cooldown` (multiplica la recarga; menos es mejor, mínimo 0,2; 0,1 con un objeto de recarga activo), `area` (multiplica tamaño y radios), `amount` (proyectiles extra), `armor` (resta a cada golpe, mínimo 1 de daño), `regen` (vida/s), `pickup` (radio de atracción de papeletas, px), `growth` (multiplica los votos), `recovery` (multiplica toda la vida que recuperas: objetos, regeneración, armas que curan; la mejora permanente «Tila institucional» la sube). Cada una tiene `name`, `icon`, `default`, `format` (`int`, `dec` o `pct`) y `description`. Añadir una estadística nueva requiere usarla en el motor.

Las de los rasgos de los candidatos (cualquiera puede subirlas con su pasiva):

| Stat | Por defecto | Qué hace | Dónde (motor) |
|---|---|---|---|
| `luck` (Suerte) | 1 | Multiplica la probabilidad de los objetos (`kill_drops`, `drops`, élites; en `drop_table` el peso de los objetos) y el peso de las urnas de 3 y 5 mejoras. También la sube la mejora permanente «Enchufe» | `World.drop_chance`, `_table_weight`, `_roll_weight` |
| `duration` (Duración) | 1 | Multiplica la vida de lo que se queda en el suelo (charcos, minas, rastros, torretas, señuelos, remolinos; no los golpes del cielo, los anillos ni los aliados) y el tiempo activo de órbitas y láseres | `World.spawn_zone`, `Weapon._orbit`, `_beam` |
| `thorns` (Querella) | 0 | Cada 0,5 s, daño × contundencia a todos los rivales que te tocan | `World._update_enemies` |
| `fury` (Indignación) | 0 | Tope de contundencia extra: cada baja suma +2 %; sin bajas durante 3 s se apaga a 10 %/s. Las armas usan `World.might_now()` | `World._on_death`, `_update_buffs` |
| `revival` (Resurrección) | 0 | Veces que te levantas al caer: media vida, 2 s intocable y aparta a los que tienes a menos de 90 px | `World.revive` |

## Personaje (`characters/<id>.json`)

```json
{
  "order": 1,
  "id": "perro_farsez",
  "name": "Perro Farsez",
  "title": "El Superviviente",
  "description": "Texto de la ficha.",
  "quote": "Frase que le define (bocadillo en la selección de candidato; opcional).",
  "perk": "Resumen de su rasgo (en verde).",
  "portrait": "res://assets/sprites/characters/perro_farsez.png",
  "sprite": "res://assets/sprites/field/perro_farsez.png",
  "color": "#c8283a",
  "start_weapon": "carta_a_la_ciudadania",
  "role": "Superviviente · cadencia",
  "stats": {"max_hp": 100, "move_speed": 72, "cooldown": 0.85, "regen": 0.5, "luck": 1.3, "revival": 1},
  "affinity": {
    "weapons": {"zasca": 3, "tasa_turistica": 3},
    "passives": {"agenda_apretada": 3, "baraka": 3, "querella": 0.5},
    "pickups": {"decretazo": 3}
  }
}
```

`start_weapon` es su arma emblemática (una de las suyas): la que elige el bot de balance y `--autopick` si sale entre las opciones iniciales, y con la que empiezan los mundos de los tests que no piden elegir. En partida, el arma inicial se elige al empezar (ver `start_choices` en `progression.json`). `stats` solo lleva lo que cambia respecto a `stats.json`. `sprite` es una tira de 2 fotogramas del mismo tamaño puestos en horizontal, mirando a la derecha. `order` fija el orden en la lista. `role` (opcional) es su estilo de juego, en la ficha junto al título.

`affinity` (opcional) son las **sinergias** del candidato: multiplicadores del peso con el que le salen las cosas (1 = normal; > 1 más; < 1 menos, nunca 0). `weapons`: armas comunes (o suyas) al ofrecerse nuevas y al subirlas (se multiplica con `common_weight`: una común con 3 sale como una propia; las que no nombra siguen saliendo, con menos peso). `passives`: pasivas en las subidas de nivel. Las dos valen también para lo que da la urna. `pickups`: probabilidad de que le caigan esos objetos (con la suerte; ver `World.drop_chance`). La selección de candidato pinta en verde las comunes afines y enseña las estadísticas básicas más las que cambia. La validación exige ids existentes, multiplicadores > 0 y que las armas nombradas le puedan salir (ni fusiones, ni ultras, ni de otro).

### Los cuatro candidatos

| Candidato | Rol | Estadísticas (respecto a la base) | Rasgo | Le salen más |
|---|---|---|---|---|
| Perro Farsez | Superviviente · cadencia | recarga 85 %, regenera 0,5, suerte 130 % | `revival` 1: cae de pie una vez | Zasca, Tasa turística, Puertas giratorias · Agenda apretada, Asesores, Tila, Baraka · Decreto ley, Décimo |
| Almendro Truñez Frijol | Tanque · cuerpo a cuerpo | vida 170, velocidad 60, blindaje 3, regenera 0,3, contundencia y área 110 %, recarga 110 %, alcance 40 | `thorns` 6: querella a quien le toca | Derogar, No me consta · Escolta, Café para todos, Querella, Argumentario · Coche blindado, Tortilla |
| Sanvago Abrahamscal | Cañón de cristal · furia | vida 70, velocidad 86, contundencia 130 % | `fury` 0,4: +2 % por baja, hasta +40 % | Banderazo, Bulo, Encuesta de cocina · Argumentario, Coche oficial, Crispación · Subidón |
| Fumada Colgau | Zonas · invocaciones | vida 90, contundencia 90 %, área 125 %, alcance 72, crecimiento 110 % | `duration` 1,3: lo del suelo dura +30 % | Cortina de humo, Escrache · Megáfono, Acampada, Puerta a puerta, Encuestas cocinadas · Cordón sanitario, Fondos europeos |

Cada común es afín a un solo candidato. Pasivas de los rasgos: **Baraka** (suerte), **Querella** (`thorns`), **Crispación** (`fury`) y **Acampada** (duración).

## Arma (`weapons/<id>.json`)

```json
{
  "id": "carta_a_la_ciudadania",
  "name": "Carta a la ciudadanía",
  "description": "Cartas a la ciudadanía directas al rival más cercano.",
  "owner": "perro_farsez",
  "order": 1,
  "icon": "res://assets/sprites/weapons/carta.png",
  "sprite": "res://assets/sprites/weapons/carta.png",
  "kind": "nearest",
  "base": {"damage": 10, "cooldown": 1.1, "amount": 1, "speed": 190, "pierce": 1, "duration": 1.6, "area": 1.0, "knockback": 40, "spread": 10},
  "levels": [
    {"amount": 1, "desc": "+1 carta"},
    {"damage": 5, "desc": "+5 daño"}
  ],
  "evolution": {"with": "maquina_del_fango", "into": "cinco_dias_de_reflexion"}
}
```

- `owner`: marca si el arma es **específica** o **común**:
  - con `"owner": "<id de personaje>"` es **específica** de ese candidato: solo le sale a él (al subir de nivel y en las urnas). Su arma inicial debe ser una de las suyas.
  - **sin `owner`** (la clave no está) es **común**: le puede salir a cualquiera. Al ofrecerse como arma nueva su peso se multiplica por `progression.common_weight`.
  - `order` ordena las listas: las específicas usan 1–8 (y 11–13 sus fusiones, 30 la ultra); las comunes, 51 en adelante (61+ sus fusiones).
  - Para la interfaz, `GameData` da: `is_common(dict)` (estático), `own_weapons(personaje)` (sus específicas, sin fusiones ni ultra, en orden), `common_weapons()` (las comunes, sin fusiones), `arsenal(personaje)` (todo lo que le puede salir: sus específicas y detrás las comunes; igual que antes), `fusions_for(personaje)` (sus fusiones + las comunes) y `ultra_requires(personaje)`.
- `kind`: cómo dispara (tabla de abajo y en `game/README.md`).
- `base`: valores del nivel 1. Cada entrada de `levels` es el paso al nivel siguiente y **suma** sus valores a los acumulados (`desc` es el texto que se ve al elegirla). Nivel máximo = `levels` + 1.
- Solo visual: `draw_scale` (agranda el dibujo, no el golpe), `trail` (color de la estela de disparos y órbitas), `spark` (color de la chispa al impactar) y `fx` (efecto propio: `billetes`, `tierra`, `cascotes`, `pancartas`, `confeti`, `humo`, `papeles`, `zbe`, `firmas`, `refugio`). `fan` n: la torreta dispara n en abanico; `amount` en `chain`: descargas a la vez.
- `sprite` es la imagen del proyectil, de la mina, de lo que cae, de lo que cruza la pantalla, del aliado, del señuelo o de las cargas de la barrera (puede ir vacío en `aura`, `chain`, `cone`, `nova`, `screen`, `beam`, `mark`, `trail` y `vortex`, que se dibujan solos); `icon` la de la interfaz. Los de `line` miran a la derecha (se ponen en espejo al ir a la izquierda).
- Opcionales de dibujo: `car_sprite` (el vagón de los trenes de `line` con `cars`; `sprite` es la locomotora), `zone_sprite` (lo que cae en los golpes del cielo si no es `sprite`, las bombas del avión; la torreta de `turret`), `colors` (`["#rrggbb[aa]", "#rrggbb"]`: relleno y brillo del charco, del rastro, del aura, del láser, del remolino o de la barrera, o las dos rayas del anillo), `style` (`screen`: `"flash"` destello de foto, `"superilla"` damero de lunares pintados en el suelo).
- `evolution` (opcional): `{"with": "<id de otra arma de la misma clase>", "into": "<id de la fusión>"}`; también admite `"passive": "<id>"` en lugar de `with` o además. Ver «Fusiones».

| kind | Qué hace | Claves propias · interruptores (cuentan para la mecánica) |
|---|---|---|
| `nearest` | Proyectiles al enemigo más cercano (hasta 360 px) | `speed`, `pierce`, `duration`, `spread`, `ram` · los de proyectil (abajo); `charm` s = **voto prestado**: el que recibe el golpe se pasa a tu bando s segundos (× duración; jefes y rompibles no): no te pega, hace de escolta yendo a por los rivales que más se te acercan y cada 0,5 s embiste a los que toca (hasta 3, daño del arma × `ram`); el arma no vuelve a disparar a los ya convencidos |
| `facing` | Proyectiles hacia donde miras, con puntería de 75° | igual · `back` 1 = también hacia atrás |
| `random` | Proyectiles en direcciones al azar | igual · `spiral` g = repartidos por igual y girando g grados en cada ráfaga |
| `orbit` | Giran a tu alrededor `duration` s y descansan `cooldown` s | `radius`, `rot_speed`, `hit_interval` · `permanent` 1 = no descansan; `rings` 2 = la mitad en un anillo exterior al revés; `expand` v = el radio se aleja y se acerca (v = rapidez) |
| `aura` | Daña cada `cooldown` s dentro de `radius` | `slow`, `muffle` (estados) · `leech` h = te cura h por rival tocado (5 como mucho por pulso); `repel` v = nadie entra: el que cruza el borde sale despedido a v px/s |
| `chain` | Rayo al más cercano a `range` px que salta `jumps` veces a otros a `jump_range` px | `falloff` · `branch` 2 = cada salto se divide en dos; `storm` 1 = `amount` rayos caen sobre rivales al azar de toda la pantalla y saltan desde ahí |
| `cone` | Abanico de `angle` grados y `range` px hacia donde miras | · `angle` 360 = en redondo; `alternate` 1 = tajos en horizontal, un lado y luego el otro (`amount` 2: los dos a la vez) |
| `puddle` | `amount` charcos cerca de enemigos; duran `duration` s, dañan cada `tick` s | `radius`, `slow`, `max_active` |
| `mine` | `amount` minas a tus pies; estallan si un enemigo pasa a `trigger` px; duran `duration` s | `radius`, `max_active` · `child` n = suelta n minas pequeñas al estallar; `persist` 1 = no se gasta: se rearma a los `tick` s |
| `strike` | `amount` golpes del cielo sobre enemigos a 260 px o menos, `delay` s después de la sombra | `radius` · `cluster` n = al caer se parte en n trozos que caen alrededor |
| `nova` | `amount` anillos separados `ring_delay` s que crecen hasta `radius` a `speed` px/s | · `shield` s = invulnerable al lanzar; `remote` 1 = brotan entre los rivales y no te siguen |
| `line` | `amount` cuerpos que cruzan la pantalla en línea recta a `speed` px/s y atraviesan a todos | `spread`, `crash_radius`, `crash_damage`, `wall_gap`, `lay` · `cars` n = **tren**: locomotora + n vagones (`car_sprite`) por unas vías que antes caen del cielo durante `lay` s y se recogen tras su paso; cada coche golpea una vez a cada rival; si dos trenes se tocan descarrilan: los coches saltan, rebotan, atropellan y estallan (`crash_radius` × 0,7, daño × `crash_damage` × 0,6; el choque en sí, `crash_radius` y × `crash_damage`) · `crash` p = parejas de frente que chocan (con `cars`, por la misma vía); `aim` 1 = salen de detrás de ti hacia donde miras; `wall` 1 = en columna; `bombs` n = golpes del cielo por el camino; `derail` 1 = a mitad de camino cambian de vía 45° (con `cars`, la vía tiene un desvío); `wake` s = **estela de agua**: cada cuerpo deja una estela que se abre en V, frena (`slow`, 0,4 por defecto) a los que la pisan y se desvanece a los s segundos (con la duración); `chase` s = **persigue**: entra recto `enter` s (2 por defecto), luego persigue al rival más cercano s segundos (× duración) y vuelve a arrollar al mismo cada 0,6 s, y al acabar sale recto de la pantalla · Trenes (`cars`), retrasos: `late_big_chance` pb + `late_big` s y `late_chance` p + `late` s = en cada salida, UNA tirada para el siguiente tren (se excluyen): con probabilidad pb llega `late_big` s tarde, con p llega `late` s tarde y si no, puntual; cuando tocaba que pasara sale un aviso («¡Retraso!») |
| `screen` | Golpe a todos los enemigos en pantalla (no a los rompibles) cada `cooldown` s | `slow` + `slow_time`, `muffle` · `grid` 1 = solo la mitad de un damero de casillas de 48 px, alternando |
| `beam` | `amount` láseres de `range` px y `width` px desde ti, activos `duration` s y luego descansan `cooldown` s; cada rival recibe como mucho un golpe cada `hit_interval` s | `rot_speed` (grados/s) · por defecto barren girando; `aim` 1 = cada haz sigue a uno de los más cercanos; `swing` g = van y vienen delante de ti abriéndose g grados (`spread` entre haces) |
| `turret` | Planta `amount` torretas que duran `duration` s y disparan cada `rate` s al más cercano a `range` px (proyectil con `speed`, `pierce`; vida = alcance) | `radius`, `max_active`, `zone_sprite` (la torreta) · los de proyectil; `heal` h = te cura h/s si estás a menos de `radius` |
| `pet` | Mantiene `amount` aliados que persiguen al rival más cercano (sin alejarse más de `range` px de ti) a `speed` px/s y muerden a lo que tocan (`radius`) cada `hit_interval` s | · `hive` r = además, cada `cooldown` s el enjambre **levanta un panal** de r px donde hay una abeja persiguiendo (o sobre un rival): crece celda a celda durante `lay` s, lo de dentro va pegado (`slow`) y recibe daño cada `tick` s durante `duration` s, y al final revienta (daño × `burst`, r × 1,15 px); como mucho `max_active` panales |
| `vortex` | `amount` remolinos sobre rivales que atraen a `pull` px/s todo lo que hay en `radius` y dañan cada `tick` s durante `duration` s | `max_active` · `explode` r = al acabar estalla en r px (daño × `burst`, 4 por defecto); `star` 1 = **estrella de seis puntas** de `radius` px que se traza trazo a trazo (0,7 s), gira y late: atrae hacia sus trazos en vez de al centro y daña solo a lo que está encima de un trazo; al acabar estalla en el centro y en sus seis puntas |
| `mark` | Marca a `amount` rivales al azar a `range` px; a los `delay` s (o al caer antes) estallan en `radius` px | `max_active` (tope de marcas) · `contagion` 1 = la explosión marca a los de alrededor (reacción en cadena) |
| `trail` | Mientras andas, deja una mancha cada `gap` px que daña cada `tick` s durante `duration` s. Quieto no hace nada | `radius`, `slow`, `max_active` |
| `decoy` | `amount` señuelos cerca de ti durante `duration` s: los rivales a menos de `range` px van a por él y no a por ti; el que lo toca (`radius`) recibe daño cada `tick` s | `max_active` · `explode` r = al acabar estalla en r px (daño × `burst`) |
| `barrier` | Hasta `amount` cargas; cada una para un golpe entero. Se recupera una cada `cooldown` s. Al parar un golpe, empuja a todos a `radius` px con daño | · `reflect` m = en vez de empujar, devuelve daño × m al que pegaba y a los que te tocan |

Claves comunes: `damage`, `cooldown` (s), `amount`, `area` (escala), `knockback` (empuje). Interruptores de los proyectiles (`nearest`, `facing`, `random` y los disparos de `turret`):

- `bounces` + `bounce_range` (px): al golpear rebota hacia el enemigo más cercano que aún no ha tocado.
- `returns` 1: bumerán; frena, vuelve a ti golpeando otra vez y desaparece al llegar. `heal_on_return` cura esa vida cada vez que vuelve.
- `split` 1: cada enemigo que mata suelta otro proyectil igual (como mucho `max_active` vivos de esa arma).
- `homing` g: teledirigido; gira hasta g grados/s hacia el rival más cercano que aún no ha tocado.
- `fork` n: al golpear se divide en n trozos en abanico (más pequeños y flojos, que ya no se dividen).
- `pause` s: a los 0,3 s se para en el aire s segundos y luego sale lanzado al más cercano, más rápido.
- `explode` r: cada golpe estalla en r px (60 % del daño a los de alrededor).
- `grow` g: crece según avanza; al final de su vida, tamaño y daño × (1 + g).
- `walls` 1: rebota en los bordes de la pantalla (y puede volver a golpear al mismo).

Cualquier kind admite además `kill_bonus` d (+d de daño por cada baja de esa arma, hasta `kill_cap`). `max_active` limita también los proyectiles vivos de un arma.

### Regla: una mecánica, un arma

**No puede haber dos armas que hagan lo mismo**, tampoco entre comunes, específicas, fusiones y ultras. La **mecánica** de un arma es su `kind` más los interruptores de comportamiento (los de la tabla, tras el ·) que tiene activos (distintos de 0) a su nivel máximo: por ejemplo `nearest+bounces` o `line+aim+wall`. `angle` 360 cuenta como `full`, `rings` y `branch` desde 2. **No cuentan** los números (daño, recarga, cantidad, velocidad, radio, área, atraviesa, duración...), los estados (`slow`, `muffle`) ni el dibujo (`sprite`, `colors`, `style`): un arma que solo cambia eso es un re-skin de otra.

`GameData.mechanic_signature()` la calcula y la validación da error si dos armas la comparten (sale en la consola, en el menú y hace fallar los tests; además `test_unique_mechanics` lo comprueba aparte). Las listas están en `GameData.MECHANIC_FLAGS`. Para un arma nueva: elige un kind y una combinación de interruptores que no exista (o añade al motor un comportamiento nuevo y su interruptor). Las fichas y la guía de fusiones enseñan la mecánica en palabras (`InfoText.mechanic_name`).

### Fusiones

Un arma fusionada es otro archivo de `weapons/` con `"evolved": true`, `"levels": []` y el mismo `owner` que sus dos armas (o sin `owner` si las dos son comunes: es una **fusión común**, que puede conseguir cualquiera). No hay fusiones mixtas común + específica. Nunca sale como arma nueva al subir de nivel. Se llega a ella desde el arma base:

```json
"evolution": {"with": "maquina_del_fango", "into": "cinco_dias_de_reflexion"}
```

Cuando el arma base está al nivel máximo y llevas su compañera `with` (a cualquier nivel, o ya fusionada), la siguiente subida de nivel ofrece la fusión como primera opción (carta dorada) y la urna la entrega la primera. Al elegirla sustituye al arma en su hueco; la compañera se queda y el arma base ya no vuelve a salir. Con `"passive"` hace falta además esa pasiva (a cualquier nivel). La validación comprueba que la compañera, la pasiva y la fusión existan, que la compañera y la fusión sean del mismo personaje (o comunes las tres), que la fusión lleve `evolved` y que no haya dos armas que lleven a la misma fusión; ningún personaje puede empezar con una fusión.

### Ultra fusión

Un arma con `"ultra": true`, `"levels": []` y `owner` (una por personaje), y opcionalmente `"requires": N`. Se desbloquea al llevar **N armas específicas del personaje al nivel máximo** (las ya fusionadas cuentan como completas; **las comunes no cuentan**); sin `requires`, hacen falta todas las de su arsenal. Ahora las cuatro piden 4, para que queden 2 huecos para comunes. La validación exige que `requires` quepa en `progression.max_weapons` y en el arsenal. Al cumplirlo cae una urna a tus pies con aviso, y la ultra sale la primera en esa urna o en la siguiente subida de nivel (carta púrpura). Va en un hueco extra, aparte de `max_weapons`.

## Pasiva (`passives/<id>.json`)

```json
{
  "id": "argumentario",
  "name": "Argumentario",
  "description": "+10 % de contundencia por nivel.",
  "icon": "res://assets/icons/strength.png",
  "max_level": 5,
  "per_level": {"might": 0.1}
}
```

`per_level` suma a las estadísticas por cada nivel (puede llevar varias; negativo para `cooldown`). El peso con que sale a cada candidato lo cambia su `affinity.passives`.

## Enemigo (`enemies/<id>.json`)

```json
{
  "id": "troll",
  "name": "Troll",
  "description": "Rápido, frágil y pesado. Viene en manada.",
  "sprite": "res://assets/sprites/field/troll.png",
  "portrait": "res://assets/sprites/enemies/troll.png",
  "scale": 1,
  "hp": 6,
  "speed": 54,
  "damage": 2,
  "radius": 5,
  "xp": 1,
  "knockback_resist": 0
}
```

`damage` es por golpe (tras cada golpe el jugador es invulnerable `progression.invulnerability` s). `xp` = votos que suelta (la papeleta cambia de color a partir de 5 y 25; 0 = nada). `scale` agranda el sprite (los jefes usan 2); `radius` es el círculo de colisión en px. `knockback_resist` de 0 a 1. `portrait` sale en «Te tumbó».

Claves opcionales:

- `"boss": true`: jefe. La moción de censura solo le quita una parte de la vida.
- `"drops": {"urna": 1}`: objetos que suelta al caer, cada uno con su probabilidad (0–1), aparte de `progression.kill_drops`.
- `"breakable": true`: **rompible** del escenario (la saca del voto por correo). No se mueve, no hace daño, no cuenta como baja ni para `max_alive`, las armas `nearest` no le apuntan y su vida no crece con el tiempo. Si se queda a más de 700 px, desaparece sin soltar nada. Al romperse hace una tirada de `drop_table`, una lista por peso con entradas `{"pickup": "<id>", "weight": w}` o `{"votes": n, "weight": w}`:

```json
"drop_table": [{"votes": 5, "weight": 35}, {"pickup": "cafe", "weight": 20}, {"pickup": "mocion", "weight": 4}]
```

## Fase (`stages/<id>.json`)

```json
{
  "order": 1,
  "id": "las_calles",
  "name": "Las calles",
  "subtitle": "Acto I",
  "description": "Texto corto.",
  "duration": 600,
  "unlock": "",
  "enemy_hp_mult": 1,
  "boss_commissions": 1,
  "ground": "res://assets/stage/calles/suelo.png",
  "props": [{"sprite": "res://assets/stage/calles/farola.png", "weight": 3}],
  "props_per_chunk": 1.6,
  "scaling": {"hp": [[0, 1.0], [300, 3.4], [600, 8.5]], "density": [[0, 1.0], [600, 3.4]], "max_enemies": 900},
  "hordes": {"from": 75, "every": 60, "duration": 10, "rate": 3, "alive_mult": 1.5, "announce": ["¡Manifestación!"]},
  "swarms": {"from": 105, "every": 50, "radius": 350, "count": [[105, 18], [600, 70]], "enemies": {"troll": 3, "tertuliano": 1}},
  "breakables": {"enemy": "saca_de_correos", "max": 4, "interval": 4, "min_dist": 340, "max_dist": 460},
  "waves": [
    {"from": 0, "to": 60, "interval": 1.2, "count": 2, "max_alive": 20, "enemies": {"troll": 3, "tertuliano": 1}}
  ],
  "events": [
    {"time": 150, "enemy": "cacique", "count": 1, "pattern": "edge", "elite": true, "announce": "¡Un cacique élite!"},
    {"time": 240, "enemy": "baron_de_los_pactos", "count": 1, "pattern": "edge", "announce": "¡Aparece el Barón de los Pactos!"}
  ]
}
```

- **Ganar un mapa = sobrevivir `duration` segundos** (10 min en los tres). No hace falta tumbar a los jefes, pero son los que dan comisiones; al ganar, las comisiones que queden en el suelo se recogen solas.
- Mapas y meta-progresión (ver [Meta-progresión](#meta-progresión-metajson)):
  - `unlock`: id de la fase que hay que **ganar** para poder jugar esta (vacío o sin la clave = abierta desde el principio). Las fases se ordenan por `order`; la validación pide al menos una abierta y que no haya ciclos.
  - `enemy_hp_mult`: multiplica la vida de todo lo que sale en la fase (jefes incluidos, rompibles no). Mapa 1: 1, mapa 2: 2, mapa 3: 4.
  - `boss_commissions`: comisiones que suelta **cada jefe** (`"boss": true`) al caer, en una sola saca (objeto con `effect` `commission`). Mapa 1: 1, mapa 2: 4, mapa 3: 16.
  - `boss_spike` (opcional): la subida de dificultad tras cada jefe en esta fase; si no está, la de `meta.json`.
- `ground` es un mosaico que encaja consigo mismo (64x64). `props` se reparten al azar (por peso) en trozos de 256 px, siempre igual para el mismo trozo.
- `waves`: mientras `from <= t < to`, cada `interval` s aparecen `count` enemigos elegidos por peso de `enemies`, si hay menos de `max_alive` vivos en total. Pueden solaparse. `count` y `max_alive` se multiplican por la curva `scaling.density`.
- `events`: en `time` aparecen `count` enemigos de golpe, en corro alrededor del jugador (`ring`) o en grupo por un borde (`edge`); `announce` se muestra en pantalla. Con `"elite": true` salen como **élites** (ver `progression.elite`): más vida, más grandes, aro dorado y una urna seguro.
- `breakables` (opcional): mantiene hasta `max` rompibles (`enemy`, que debe tener `"breakable": true`) a entre `min_dist` y `max_dist` px del jugador, fuera de pantalla y por delante si te mueves. Pone uno cada `interval` s mientras falten.
- Escalado, hordas y enjambres: ver abajo. (Sin `scaling.hp`, la vida se multiplica como antes por `1 + hp_growth_per_minute × minutos`.)
- Hay tres: **Las calles** (Acto I, abierta), **Campaña** (Acto II: pabellón de mitin; influencers, asesores y el Gurú demoscópico; se abre ganando Las calles) y **La Moncloa** (Acto III: jardines de palacio; asesores, fontaneros, el Gurú y El Inquilino; se abre ganando Campaña). Se eligen en la pantalla *Elige mapa* (menú → Jugar).

### Escalado, hordas y enjambres

Todo es opcional. Una **curva** es una lista `[[segundo, valor], ...]` con los segundos en orden; entre dos puntos se interpola en línea recta, y antes del primero o después del último vale el extremo.

`scaling`:

| Clave | Qué es |
|---|---|
| `hp` | Curva: multiplica la vida de los enemigos que salen en ese momento (no la de los rompibles). Los élites multiplican además por `progression.elite.hp_mult`. |
| `hp_per_level` | Vida extra por cada nivel del jugador por encima del 1 (0,025 = +2,5 % por nivel; a nivel 21, ×1,5). Así quien sube mucho no arrasa sin más. |
| `damage` | Curva: multiplica el daño de contacto de todos los enemigos vivos. |
| `speed` | Curva: multiplica la velocidad de todos los enemigos vivos. Conviene subirla poco (el jugador corre ~70 px/s y los trolls 54). |
| `density` | Curva: multiplica `count` y `max_alive` de las oleadas (más enemigos y más a la vez). La parte decimal no se pierde: se acumula entre salidas. |
| `max_enemies` | Tope de enemigos activos (por defecto 600). Con el tope lleno, los nuevos reciclan a los lejanos (a más de 470 px; nunca jefes, élites ni rompibles). |
| `max_enemies_mobile` | El tope en móviles (Android/iOS, también en el navegador). |

`hordes` (picos periódicos): la primera en `from` s y luego cada `every` s, durante `duration` s las oleadas salen `rate` veces más rápido y caben `alive_mult` veces más enemigos. `announce` es una lista de avisos que se usan por turnos. `every` debe ser mayor que `duration`.

`swarms` (enjambres que rodean al jugador): el primero en `from` s y luego cada `every` s, sale de golpe un corro de `count` enemigos (curva por tiempo) a `radius` px del jugador (fuera de la pantalla, que mide 640x360), elegidos por peso de `enemies`. `announce` igual que en las hordas.

Los eventos (`events`) siguen saliendo aparte, a su hora. Para ver el efecto de un cambio sin jugar: `godot --headless --path game --script res://tests/balance.gd` (ver `game/README.md`).

## Progresión (`progression.json`)

Votos para pasar del nivel L al siguiente: `xp_first + xp_step·(L−1) + xp_quad·(L−1)²`. `choices` = mejoras ofrecidas; `rerolls` = re-rolls con los que empieza cada partida (3; la tienda suma más, ver [Meta-progresión](#meta-progresión-metajson)): el botón «Re-roll» de la subida de nivel (tecla R, botón Y del mando, clic o toque) gasta uno y vuelve a sortear las opciones con las mismas reglas de siempre (huecos, máximos, limit break con su logro, fusiones), dejando al final lo que ya se ofrecía (solo repite si no hay bastante nuevo; las fusiones y la ultra salen siempre que estén); también sirve en la elección del arma inicial (otras 2 propias + 1 común). Las urnas no tienen re-roll: aplican sus mejoras solas, no hay nada que elegir. Con solo recompensas de consolación el botón se apaga (no gasta). Los bots de balance no los usan; `start_choices` = arma inicial a elegir al empezar la partida: `own` armas específicas del candidato (2) y `common` comunes (1), **al azar en cada partida** (con la semilla de la partida: misma semilla, mismas opciones), sin fusiones ni ultra; se elige en la misma ventana que la subida de nivel, con su ficha (nombre, descripción, stats y fusiones); `owned_weight` = cuánto más probable es que te ofrezca mejorar algo que ya tienes frente a algo nuevo (1 = igual); `weapon_weight` = cuánto más salen las armas que las pasivas (se multiplica con el anterior; 2 para que dé tiempo a completar el arsenal y llegar a la ultra); `common_weight` = multiplica el peso de un arma común cuando se ofrece nueva (menos de 1: salen menos que las específicas; subir de nivel una común que ya llevas pesa igual que cualquier otra); `max_weapons`/`max_passives` = huecos; `max_gems` = papeletas en el suelo; pasado el tope, la papeleta más lejana fuera de pantalla (más de 400 px) se recicla donde cae el enemigo sumando los votos nuevos, y si todas están en pantalla se suman a la más cercana; `gem_tiers` = sprite según valor; `fallback_rewards` = qué se ofrece cuando ya no queda nada por mejorar (`heal` o `votes`).

Objetos del mapa:

```json
"kill_drops": [{"pickup": "cafe", "chance": 0.012}, {"pickup": "folleto", "chance": 0.001}],
"elite": {"hp_mult": 5, "scale": 1.5, "drops": {"urna": 1}},
"chest": {
  "rolls": [{"count": 1, "weight": 75}, {"count": 3, "weight": 20}, {"count": 5, "weight": 5}],
  "fallback": ["tortilla", "sobre"]
}
```

- `kill_drops`: cada baja (no los rompibles) tira cada entrada con su probabilidad (× suerte × `affinity.pickups` del candidato, como mucho 1).
- `elite`: multiplicador de vida, escala (sprite y radio) y objetos que suelta un élite.
- `chest`: la urna da `count` mejoras, elegido por peso (el de las tiradas de más de 1 mejora, × suerte). Si está la ultra fusión disponible, la da la primera; si no, una fusión disponible (arma al máximo + su compañera); el resto sube armas y pasivas que ya llevas; si no queda nada que mejorar, aplica los objetos de `fallback`.

## Objeto del mapa (`pickups/<id>.json`)

```json
{
  "order": 5,
  "id": "mocion",
  "name": "Moción de censura",
  "description": "Tumba a todos los rivales en pantalla. Los jefes pierden un 20 % de su vida.",
  "sprite": "res://assets/sprites/pickups/mocion.png",
  "effect": "nuke",
  "boss_pct": 0.2,
  "limit": 2,
  "announce": "¡Moción de censura aprobada!"
}
```

Se recogen como las papeletas (radio `pickup`). Los sueltan las bajas (`progression.kill_drops`), los enemigos (`drops`), los élites, los rompibles (`drop_table`) y las urnas (`chest.fallback`). Claves comunes: `limit` = máximo de ese objeto en el suelo a la vez (0 o sin poner = sin tope); `announce` = aviso en pantalla al cogerlo; `pointer: true` = flecha en el borde de la pantalla si queda fuera (la urna).

| `effect` | Qué hace | Claves |
|---|---|---|
| `heal` | Cura | `amount` |
| `votes` | Da votos | `amount` fijos y/o `pct_next` (fracción de lo que pide el nivel actual) |
| `level` | Sube niveles enteros | `amount` |
| `magnet` | Todas las papeletas del mapa vuelan hacia ti (el triple de rápido) | — |
| `nuke` | Tumba a los enemigos en pantalla (sus votos caen); a los jefes les quita `boss_pct` de la vida máxima; no toca rompibles | `boss_pct` |
| `freeze` | Enemigos quietos y sin hacer daño; tus armas siguen pegando | `duration` (s) |
| `invuln` | No recibes daño | `duration` (s) |
| `chest` | Urna: pausa y abre el escrutinio (`World.open_chest`) | — |
| `buff` | Durante un rato, una estadística × `mult` y/o + `add`. Coger otro igual renueva el tiempo (no se acumula); distintos sí se suman | `stat`, `mult` y/o `add`, `duration` |
| `stat` | Suma a una estadística para el resto de la partida | `stat`, `add` |
| `blast` | Explosión a tu alrededor: `damage` × contundencia a todos en `radius` × área (también a los jefes; no a los rompibles) | `damage`, `radius` |
| `repel` | Cordón: durante `duration` s ningún rival entra en `radius` × área (se les saca al borde) | `radius`, `duration` |
| `rain` | Caen `count` papeletas de `value` votos repartidas en corro hasta `radius` px | `count`, `value`, `radius` |
| `commission` | Suma comisiones a la partida (se guardan al acabar). Las sueltan los jefes con el valor de `stage.boss_commissions` en la saca; si no lleva valor, `amount` | `amount` |

Objetos con estos efectos: **Decreto ley** (`decretazo`, recarga × 0,5 10 s), **Subidón en las encuestas** (`subidon`, contundencia × 1,5 12 s), **Coche blindado** (`coche_blindado`, +4 de blindaje 20 s), **Cordón sanitario** (`cordon_sanitario`, 64 px 8 s), **Traca de fin de mitin** (`traca`, 120 de daño en 130 px), **Fondos europeos** (`fondos_europeos`, 30 papeletas de 2) y **Décimo premiado** (`decimo`, +10 % de suerte). Caen poco de las bajas (`kill_drops`) y de las sacas; a cada candidato le caen más los suyos (`affinity.pickups`).

Los efectos con duración (`freeze`, `invuln`, `buff`, `repel`) salen arriba a la derecha con los segundos que quedan (`World.pickup_time_left`). Un efecto nuevo se añade en `World.collect_pickup()` y en `GameData.PICKUP_EFFECTS`.

**Ganchos de la urna:** `World.chest_hooks` es una lista de `Callable(world)`. Cada una devuelve `{}` o una recompensa que ya ha aplicado (`{"type", "id", "name", "desc", "icon"}`). La primera que da algo va la primera en la urna y cuenta como una de sus mejoras (pensado para fusiones de armas).

## Meta-progresión (`meta.json`)

Lo que se conserva entre partidas (lo guarda el autoload `Meta` en `user://progreso.cfg`; en el navegador, IndexedDB): las **comisiones**, las **mejoras permanentes** compradas y los **mapas ganados**.

```json
{
  "currency": {"name": "Comisiones", "singular": "comisión", "icon": "res://assets/sprites/pickups/comision.png"},
  "price_base": 1,
  "price_factor": 2,
  "bonus": 0.05,
  "max_level": 8,
  "groups": [{"id": "aguante", "name": "Aguante", "description": "..."}],
  "upgrades": [
    {"id": "vida", "group": "aguante", "stat": "max_hp", "name": "Escaño blindado", "description": "+5 % de vida máxima por compra."},
    {"id": "cadencia", "group": "ofensiva", "stat": "cooldown", "name": "Agenda exprés", "description": "...", "invert": true},
    {"id": "blindaje", "group": "aguante", "stat": "armor", "add": 1, "max_level": 2, "name": "Seguridad privada", "description": "..."},
    {"id": "recuento", "group": "campana", "effect": "rerolls", "add": 1, "max_level": 5, "icon": "res://assets/icons/reroll.png", "name": "Recuento de votos", "description": "..."}
  ],
  "boss_spike": {"hp": 1.5, "damage": 1.25, "density": 1.2, "speed": 1.03, "announce": ["¡Se tensa la legislatura!"]}
}
```

- **Comisiones**: cada jefe suelta una saca con `stage.boss_commissions` (1, 4, 16 según el mapa). Hay que recogerla; al acabar la partida (ganes, pierdas o abandones) lo recogido se suma a la cartera. Al ganar, lo que quede en el suelo se recoge solo.
- **Mejoras permanentes** (`upgrades`, tienda del menú): hay una por cada estadística del candidato (`stats.json`) y una de re-rolls; 17 en total. Tres formas:
  - **Porcentaje** (lo normal): cada compra suma `bonus` (0,05 = +5 %) a su estadística `stat`, multiplicando el valor del personaje ya con sus pasivas: con `n` compras, `valor × (1 + 0,05·n)` (al máximo, 8 compras, +40 %); con `"invert": true` divide (la recarga: `÷ (1 + 0,05·n)`, dispara un 5 % más a menudo por compra). Hasta la v0.11 daban +25 % por compra; se bajó a +5 % para que la tienda empuje poco y el progreso venga sobre todo de jugar mejor (y de los logros).
  - **Suma** (`"add"`): para las estadísticas que no son un multiplicador (empiezan en 0 o cuentan unidades), cada compra suma esa cantidad fija, con un tope propio (`max_level`) para que no se dispare: es el «equivalente razonable» a +5 %, más o menos la mitad de lo que da un nivel de la pasiva que sube lo mismo.
  - **Efecto** (`"effect": "rerolls"`, sin `stat`): no toca estadísticas; cada compra da `add` re-rolls por partida más (sobre `progression.rerolls`).
  - Cada mejora va en un grupo (`group`, uno de `groups`: id, nombre y descripción), que la tienda enseña como sección con su título; `icon` opcional (si no, el de su estadística). La compra `n` (desde 0) cuesta `price_base × price_factor^n` = 1, 2, 4, 8...; como mucho `max_level` compras (la de la mejora o la general). Se puede **reembolsar todo** (devuelve lo gastado). Al leer las compras (`GameData.meta_level`), cada una se cuenta como mucho hasta su tope: un guardado viejo o de la nube con más compras de la cuenta no da más efecto ni hace que lo gastado (`meta_spent`) se dispare.

  | Grupo | Mejora | Estadística | Por compra | Máx. |
  |---|---|---|---|---|
  | Aguante | Escaño blindado | Vida máxima | +5 % | 8 |
  | Aguante | Tila institucional | Recuperación | +5 % | 8 |
  | Aguante | Dietas de desplazamiento | Regeneración | +0,1 vida/s | 5 |
  | Aguante | Seguridad privada | Blindaje | +1 | 2 |
  | Aguante | Cementerio de elefantes | Resurrección | +1 | 1 |
  | Ofensiva | Argumentario afilado | Contundencia | +5 % | 8 |
  | Ofensiva | Agenda exprés | Recarga | ÷1,05 | 8 |
  | Ofensiva | Mitin multitudinario | Área | +5 % | 8 |
  | Ofensiva | Prórroga presupuestaria | Duración | +5 % | 8 |
  | Ofensiva | Cargos de confianza | Cantidad (proyectiles) | +1 | 1 |
  | Ofensiva | Bufete de cabecera | Querella | +2 | 4 |
  | Ofensiva | Tertulia de sobremesa | Indignación | +5 % (suma: empieza en 0) | 8 |
  | Campaña | Coche oficial | Velocidad | +5 % | 8 |
  | Campaña | Red clientelar | Alcance de votos | +5 % | 8 |
  | Campaña | Cocina demoscópica | Crecimiento (votos) | +5 % | 8 |
  | Campaña | Enchufe | Suerte | +5 % | 8 |
  | Campaña | Recuento de votos | Re-rolls por partida | +1 | 5 |

  Por qué esas sumas: blindaje +1 (la pasiva da +1 por nivel y hay rivales que pegan 2-4: dos compras ya se notan mucho); regeneración +0,1/s (la pasiva da 0,25); cantidad y resurrección son saltos enteros que no se pueden partir, así que una sola compra (en *Vampire Survivors* son de las más caras; aquí cuestan 1 como todas, pero no se repiten); querella +2 (la pasiva da 4); indignación empieza en 0, así que +5 % se suma en vez de multiplicar. Estadísticas que el código no tiene (velocidad de proyectil, codicia de comisiones...) no llevan mejora: no hay nada que subir.
- **Subida tras jefe** (`boss_spike`): cada jefe tumbado multiplica la vida (`hp`), el daño (`damage`), la densidad (`density`: cuántos salen y caben) y la velocidad (`speed`) de lo que sale **después**; se acumula (con 3 jefes, `hp^3`). Se anuncia con `announce` (en rueda). Una fase puede llevar su propio `boss_spike`.
- **Mapas**: el 2 se abre ganando el 1 y el 3 ganando el 2 (`stage.unlock`); cada uno empieza con el doble de vida de enemigos que el anterior (`enemy_hp_mult`) y sus jefes sueltan 4 veces más comisiones (`boss_commissions`).

### Modos de partida (`meta.json` → `modes`)

Tres opciones que se abren ganando cada mapa y se eligen **antes de la partida**, en la pantalla *Elige mapa* (una ficha bajo el mapa que la abre; cerradas, con candado y «Gana X para abrirlo»). El desbloqueo sale de los mapas ganados (`Meta.won`, en `user://progreso.cfg`) y lo elegido se guarda en la misma partida guardada (sección `modos`). Se pueden combinar. La selección de candidato y el aviso al empezar dicen cuáles van activos.

```json
"modes": {
  "limit_break": {"unlock": "las_calles", "name": "Limit break", "description": "...", "enemy_hp": 1.5, "enemy_damage": 1.5,
    "options": [{"id": "damage", "stat": "damage", "name": "Daño", "per": 0.10, "max": 20, "desc": "+10 % de daño del arma"}, ...]},
  "slots": {"unlock": "campana", "name": "Huecos restringidos", "description": "...", "xp_per_slot": 0.10, "min_slots": 1},
  "endless": {"unlock": "la_moncloa", "name": "Modo ilimitado", "description": "...", "hp_growth_per_minute": 1.4142,
    "damage_growth_per_minute": 1.08, "event_cycle": 300, "announce": "¡Mandato indefinido! ..."}
}
```

Claves comunes: `unlock` (fase que hay que ganar), `name`, `description` (tooltip de la ficha).

**1. Limit break** (ganar el mapa 1).
- **Rivales un 50 % más poderosos en vida y en daño**: `enemy_hp` multiplica la vida de todo lo que sale (jefes incluidos, rompibles no) y `enemy_damage` el daño de contacto. Las dos cosas, porque solo vida haría el modo lento pero no peligroso, y la recompensa (armas sin tope) es sobre todo daño.
- **A cambio**, cuando un arma llega a su nivel máximo (las fusiones y la ultra lo están siempre), las subidas de nivel y las urnas ofrecen mejoras **más allá del máximo** (carta naranja, «Límite n/máx»). Cada opción de `options` es una carta distinta, así que eliges qué subir:

  | Opción | Qué da por mejora | Tope por arma | Total al tope |
  |---|---|---|---|
  | Daño | +10 % del daño del arma (lineal: ×(1 + 0,10·n)) | 20 | ×3 |
  | Cadencia | −4 % de recarga (×(1 − 0,04·n)) | 10 | ×0,6 (dispara 1,67 veces más) |
  | Área | +8 % de área y radio (×(1 + 0,08·n)) | 10 | ×1,8 |
  | Disparos | +1 en `amount` | 3 | +3 |

  `per` multiplica la estadística del arma (`stat`, y las de `also`) por 1 + per·n; `add` le suma add·n. Se aplica en `Weapon.recompute()` (`Weapon.apply_limit`), antes de las estadísticas del jugador, así que todo lo demás (contundencia, recarga, área) sigue multiplicando encima. Solo se ofrecen las opciones que el arma usa (`GameData.limit_options_for`: el daño si pega, los disparos si tiene `amount`, el área si tiene `area` o `radius`). Al llegar a su `max` una opción deja de salir; con todo al tope, el arma ya no ofrece nada.
- Peso: las opciones de un arma al máximo pesan, entre todas, lo mismo que subir de nivel un arma que llevas (`owned_weight × weapon_weight × afinidad`); en la urna, lo mismo que una mejora de arma.
- Al **fusionar**, lo ganado con el limit break pasa a la fusión.
- **Solo pasan del máximo las armas cuyo logro especial ya tiene el jugador** («Máster en …», «Mata N con el arma»; ver [Logros](#logros-achievementsjson)). Las demás se quedan al máximo: la subida de nivel y la urna lo avisan en naranja («Limit break en espera hasta su logro: Arma 1.234/9.500 bajas») y la ficha del arma (pausa, guía, selección) dice qué logro falta y cuánto llevas. Si el logro se consigue a mitad de partida, el arma se abre en ese momento. Una fusión necesita su propio logro (lo ganado antes de fusionar pasa igual). Sin restricción (`World.lb_restricted` falso, como en los bots de `balance.gd`) todas pueden.
- La ficha de la subida (y la de la urna) enseña el arma, la opción, la vez (n/máx) y sus stats antes » después con tus estadísticas; la de la pausa y el HUD, lo que lleva («M+n», en naranja).

**2. Huecos de arma restringidos** (ganar el mapa 2).
- Eliges cuántos huecos de arma quitas (izquierda/derecha, clic o clic derecho en la ficha). Como mucho `max_weapons − min_slots` (5): **siempre queda el del arma inicial**.
- Cada hueco quitado da **+`xp_per_slot` (10 %) de votos** en la partida: multiplica la estadística `growth` (después de la tienda), así que se ve en la pausa.
- La gracia: menos armas = sus niveles se reparten entre menos líneas, se llenan antes y con el limit break activo se llega antes a él (el test `test_slots_and_xp` lo comprueba). Ojo: la **ultra fusión** pide 4 armas propias al máximo; con menos de 4 huecos no sale.

**3. Modo ilimitado** (ganar el mapa 3).
- **No hay límite de 10 minutos**. Al pasar `duration` el mapa cuenta como ganado (desbloqueos, comisiones del suelo recogidas, aviso `announce`), pero se sigue jugando hasta caer o abandonar. El fin de partida dice «¡Mandato indefinido!».
- **Curva de vida** a partir del minuto 10: la de la fase (×8,5 en el 10) multiplicada por `hp_growth_per_minute`^(minutos pasados) = **×√2 por minuto: se dobla cada 2 minutos** (×2 en el 12, ×4 en el 14, ×32 en el 20, ×1024 en el 30). En los tres últimos minutos normales la vida sube ×1,63; en tres minutos de ilimitado, ×2,83. El daño de los rivales sube aparte ×1,08 por minuto (`damage_growth_per_minute`; ×4,7 en el minuto 30), para que tampoco se pueda aguantar eternamente esquivando.
- **Oleadas**: las que llegaban al final (`to` ≥ `duration`) siguen sin fin; las hordas y los enjambres siguen con su `every` (el corro se queda en su último `count`). El tope de enemigos (`max_enemies`, 550 en móvil) no cambia: con la pantalla llena, los nuevos reciclan a los lejanos.
- **Jefes y eventos**: los eventos de los últimos `event_cycle` s (300: del minuto 5 al 10, con sus jefes y élites) se repiten en bucle cada `event_cycle` s. En Las calles, el Barón de los Pactos vuelve en el 13:00, 18:00, 23:00... Cada jefe sigue soltando comisiones y sumando la subida tras jefe (`boss_spike`), encima de la curva.

## Logros (`achievements.json`)

Cada logro mira **un contador** del progreso y se cumple al llegar a su meta (`goal`). Al cumplirse da `reward` (1) **comisión, una sola vez**. Se ven en *Menú → Logros* (categorías, pendientes ordenados por lo avanzados que van, barra y contador por logro), salen en un aviso pequeño arriba a la derecha al conseguirse (también en partida, sin parar el juego) y en el fin de partida.

```json
{
  "reward": 1,
  "categories": [{"id": "armas", "name": "Armas", "icon": "res://..."}, ...],
  "weapon_kills": {"cat": "armas", "runs": 3.5, "name": {"base": "Máster en {arma}", "evolved": "...", "ultra": "..."},
    "desc": "Tumba {n} rivales con {arma}...", "default": {"base": 4000, "evolved": 6000, "ultra": 8000}, "goals": {"alijo": 11500, ...}},
  "per_character": [{"stat": "max_survive:{char}", "goal": 120, "name": "{corto}: cien días de gracia", "desc": "..."},
    {"stat": "win:{stage}:{char}", "per_stage": true, "names": {"las_calles": "{corto} toma la calle"}, "desc": "..."}],
  "per_stage": [{"stat": "win_lb:{stage}", "name": "{mapa} sin techo de gasto", "desc": "..."}],
  "list": [{"id": "partidas_1", "cat": "trayectoria", "stat": "runs", "goal": 1, "name": "Primer mitin", "desc": "...", "icon": "res://..."}]
}
```

- **De arma** (`weapon_kills`): uno por arma, fusiones y ultras incluidas (id `arma_<arma>`, contador `kills_w:<arma>`). Es el **logro especial** del arma: abre su limit break. Meta en `goals` (si falta, la de `default` por tipo).
- **Plantillas**: `per_character` se repite por candidato (`{char}` id, `{cand}` nombre, `{corto}` primera palabra) y, con `per_stage`, también por mapa; `per_stage` se repite por mapa (`{stage}` id, `{mapa}` nombre). `names` da un nombre propio por mapa. Ids: `cand_<contador>` / `mapa_<contador>` (con `:` → `_`), más `_<goal>` si la meta pasa de 1.
- **Lista** (`list`): el resto, con su `id`. `icon` opcional (si falta, el de la categoría).

Contadores (`Meta.run_stats`; los `max_*` guardan **el mejor de una partida**, el resto **suman**):

| Contador | Qué cuenta |
|---|---|
| `runs`, `runs:<cand>` | partidas jugadas (en total / con ese candidato) |
| `wins`, `losses`, `abandons` | victorias, derrotas y abandonos |
| `kills`, `kills:<cand>`, `max_kills_run` | bajas (rompibles no) |
| `kills_w:<arma>` | bajas con esa arma (`World.kills_by`; la fusión cuenta aparte de su arma base) |
| `bosses`, `fusions`, `ultras`, `revivals` | jefes tumbados, fusiones, ultras y resurrecciones |
| `max_level`, `max_lb` | nivel alcanzado y mejoras de limit break en una partida |
| `max_survive:<cand>` | segundos aguantados con ese candidato (cualquier mapa) |
| `win:<mapa>`, `win:<mapa>:<cand>` | victorias en el mapa (con ese candidato) |
| `win_lb:<mapa>`, `win_slots:<mapa>`, `win_slots_max:<mapa>` | victorias con limit break, con algún hueco quitado y con un solo hueco |
| `win_no_heal`, `win_no_urna`, `win_few_weapons` | victorias sin café ni tortilla, sin abrir urnas y con 2 armas o menos |
| `max_endless` | segundos aguantados en el modo ilimitado |
| `pick:<objeto>` | objetos del mapa recogidos |
| `earned`, `spent` | comisiones cobradas a los jefes y gastadas en la tienda |
| `masteries`, `achievements` | logros de arma y logros en total (se calculan, no se guardan) |

**Guardado** (`user://progreso.cfg`, sección `logros`): `progreso` = contador → número y `hechos` = ids conseguidos. Solo contadores, nunca listas de eventos (pensado para sincronizarlo con un servidor). En partida, `Meta.check_run` mira los logros cada segundo con los contadores **proyectados** (lo guardado + la partida): los conseguidos se apuntan y pagan en el momento, pero los contadores solo se suman al acabar (`record_run`), así que nada se cuenta dos veces. Borrar el progreso borra también los logros.

### Calibración de N (logros de arma)

La meta de cada arma sale de `tests/achievement_calib.gd` + `tools/achievement_calib.py`: para cada arma base, partidas de 10 min en Las calles con el bot de los tests, empezando con esa arma (con su candidato; las comunes, con los cuatro) y subiéndola siempre la primera («la usa»), con una compra de cada mejora de la tienda; 2 semillas. Se cuentan sus bajas por partida (hasta que se fusiona: la fusión cuenta aparte). Fusiones y ultras: las partidas en que se consiguen. **N = media de bajas por partida × 3,5** (`runs`), redondeado (centenas hasta 2.000, luego 250, 500 y 1.000): sale en unas 3 o 4 partidas usándola. Con menos de 2 partidas medidas, la mediana de su tipo.

```powershell
godot --headless --path game --script res://tests/achievement_calib.gd -- --seeds=2 --shard=0/5   # y 1/5 ... 4/5 en paralelo
python tools/achievement_calib.py salida*.txt          # tabla; --json para el bloque "goals"
```

Resultado (144 partidas, 2026-12-04; 132 llegaron al minuto 10). Medianas por partida: armas base 2.524 bajas, fusiones 2.944, ultras 6.415; `default` = mediana × 3,5 (9.000 / 10.500 / 22.500). Las armas de apoyo (escudos, curas, señuelos) matan poco y su N es bajo (Sentada 400, Obra social 1.100); las que barren la pantalla, alto (Reenviado muchas veces 39.000). Las bases que se fusionan pronto (Gorras de importación, 2,9 min con ella) también tienen N bajo: sus bajas tras fusionarse van a la fusión.

| Arma | Tipo | Partidas | Bajas/partida | Min con ella | N |
|---|---|---|---|---|---|
| `alijo` | base | 2 | 3.277 | 10,0 | **11.500** |
| `alta_velocidad` | base | 2 | 7.448 | 10,0 | **26.000** |
| `apoyo_incondicional` | base | 2 | 1.554 | 10,0 | **5.500** |
| `banderazo` | base | 8 | 4.255 | 10,0 | **15.000** |
| `bendicion_de_neyantahu` | base | 2 | 5.624 | 10,0 | **19.500** |
| `bulo` | base | 8 | 1.413 | 8,9 | **5.000** |
| `cambio_de_opinion` | base | 2 | 2.506 | 10,0 | **8.750** |
| `carta_a_la_ciudadania` | base | 2 | 2.010 | 7,2 | **7.000** |
| `cierre_de_chiringuitos` | base | 2 | 2.722 | 10,0 | **9.500** |
| `colchon_nuevo` | base | 2 | 4.842 | 10,0 | **17.000** |
| `colmena_del_barrio` | base | 2 | 3.314 | 10,0 | **11.500** |
| `cortina_de_humo` | base | 8 | 1.745 | 9,9 | **6.000** |
| `depende` | base | 2 | 2.542 | 10,0 | **9.000** |
| `derogar` | base | 8 | 3.407 | 10,0 | **12.000** |
| `encierro` | base | 2 | 1.650 | 5,8 | **5.750** |
| `encuesta_de_cocina` | base | 8 | 2.012 | 9,9 | **7.000** |
| `escrache` | base | 8 | 5.318 | 9,8 | **18.500** |
| `gaviotas` | base | 2 | 2.710 | 10,0 | **9.500** |
| `geometria_variable` | base | 2 | 2.344 | 10,0 | **8.250** |
| `gorras_de_importacion` | base | 2 | 852 | 2,9 | **3.000** |
| `levantar_un_muro` | base | 2 | 1.119 | 10,0 | **4.000** |
| `lista_mas_votada` | base | 2 | 3.590 | 10,0 | **12.500** |
| `macetones` | base | 2 | 3.084 | 10,0 | **11.000** |
| `manual_de_resistencia` | base | 2 | 657 | 10,0 | **2.250** |
| `maquina_del_fango` | base | 2 | 3.732 | 10,0 | **13.000** |
| `mayoria_absoluta` | base | 2 | 1.339 | 10,0 | **4.750** |
| `motosierra` | base | 2 | 2.112 | 10,0 | **7.500** |
| `ni_si_ni_no` | base | 2 | 5.868 | 9,2 | **20.500** |
| `no_me_consta` | base | 8 | 2.786 | 9,1 | **9.750** |
| `nomina_publica` | base | 2 | 2.544 | 10,0 | **9.000** |
| `prestame_tu_voto` | base | 2 | 1.970 | 6,2 | **7.000** |
| `puertas_giratorias` | base | 8 | 3.395 | 8,8 | **12.000** |
| `reconquista` | base | 2 | 1.962 | 6,4 | **6.750** |
| `sentada` | base | 2 | 115 | 10,0 | **400** |
| `si_se_puede` | base | 2 | 3.274 | 5,9 | **11.500** |
| `sobres_en_b` | base | 2 | 1.758 | 6,3 | **6.250** |
| `stop_desahucios` | base | 2 | 366 | 3,0 | **1.300** |
| `superilla` | base | 2 | 1.811 | 6,1 | **6.250** |
| `tasa_turistica` | base | 8 | 2.754 | 9,9 | **9.750** |
| `todos_y_todas` | base | 2 | 1.144 | 10,0 | **4.000** |
| `yate_de_un_amigo` | base | 2 | 2.578 | 10,0 | **9.000** |
| `zasca` | base | 8 | 2.281 | 8,2 | **8.000** |
| `caja_b` | fusión | 6 | 3.735 | 3,7 | **13.000** |
| `caos_ferroviario` | fusión | 3 | 3.039 | 2,5 | **10.500** |
| `cinco_dias_de_reflexion` | fusión | 16 | 1.952 | 3,6 | **6.750** |
| `comision_de_investigacion` | fusión | 5 | 3.800 | 5,5 | **13.500** |
| `consejo_de_administracion` | fusión | 8 | 3.483 | 5,2 | **12.000** |
| `covadonga` | fusión | 5 | 2.276 | 3,8 | **8.000** |
| `crucero_por_las_rias` | fusión | 15 | 2.849 | 3,8 | **10.000** |
| `ganamos_las_elecciones` | fusión | 5 | 275 | 2,8 | **1.000** |
| `marea_violeta` | fusión | 3 | 8.272 | 5,1 | **29.000** |
| `moratoria_hotelera` | fusión | 4 | 1.018 | 4,4 | **3.500** |
| `obra_social` | fusión | 13 | 308 | 4,4 | **1.100** |
| `reenviado_muchas_veces` | fusión | 10 | 11.239 | 4,4 | **39.000** |
| `resistir_es_vencer` | fusión | 1 | 2.944 | 3,5 | **10.500** (mediana de su tipo) |
| `sanfermines` | fusión | 5 | 4.600 | 4,4 | **16.000** |
| `toma_de_posesion` | fusión | 11 | 2.457 | 4,4 | **8.500** |
| `zasca_en_toda_la_boca` | fusión | 8 | 7.761 | 4,2 | **27.000** |
| `zona_de_bajas_emisiones` | fusión | 5 | 2.847 | 4,4 | **10.000** |
| `falcon_presidencial` | ultra | 21 | 5.877 | 2,5 | **20.500** |
| `la_foto_del_yate` | ultra | 26 | 5.959 | 2,4 | **21.000** |
| `santiago_y_cierra` | ultra | 18 | 7.463 | 2,7 | **26.000** |
| `superilla_total` | ultra | 16 | 6.872 | 2,9 | **24.000** |

