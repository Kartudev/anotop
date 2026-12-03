# Datos del juego

Todo el contenido vive aquí, en JSON. **Para añadir contenido no hace falta tocar el motor**: crea un archivo nuevo y aparece solo (se detectan todos los `.json` de cada carpeta). Reglas comunes:

- Un elemento por archivo; el `id` debe ser igual al nombre del archivo (`zasca.json` → `"id": "zasca"`).
- Los archivos que empiezan por `_` se ignoran (plantillas, borradores).
- Las rutas son `res://...` (el arte está en `assets/`, generado por `tools/art/`).
- Al arrancar se valida todo (`GameData._validate`): los errores salen en la consola y en el menú; los tests fallan si hay alguno. **Nunca nombres reales de políticos**: arquetipos y apodos.

| Archivo / carpeta | Qué es |
|---|---|
| `stats.json` | Estadísticas del jugador: nombre, icono, valor por defecto, formato. |
| `progression.json` | Curva de nivel, número de mejoras ofrecidas, huecos de armas/pasivas, papeletas, café. |
| `characters/` | Personajes jugables. |
| `weapons/` | Armas. |
| `passives/` | Mejoras pasivas. |
| `enemies/` | Enemigos. |
| `stages/` | Fases (mapas): suelo, decorado, rompibles, oleadas, eventos, hordas, enjambres y escalado. |
| `pickups/` | Objetos del mapa: café, tortilla, folleto, moción, urna... |

## Estadísticas (`stats.json`)

`max_hp`, `move_speed` (px/s), `might` (multiplica el daño), `cooldown` (multiplica la recarga; menos es mejor, mínimo 0,2), `area` (multiplica tamaño y radios), `amount` (proyectiles extra), `armor` (resta a cada golpe, mínimo 1 de daño), `regen` (vida/s), `pickup` (radio de atracción de papeletas, px), `growth` (multiplica los votos). Cada una tiene `name`, `icon`, `default`, `format` (`int`, `dec` o `pct`) y `description`. Añadir una estadística nueva requiere usarla en el motor.

## Personaje (`characters/<id>.json`)

```json
{
  "order": 1,
  "id": "perro_farsez",
  "name": "Perro Farsez",
  "title": "El Superviviente",
  "description": "Texto de la ficha.",
  "perk": "Resumen de su rasgo (en verde).",
  "portrait": "res://assets/sprites/characters/perro_farsez.png",
  "sprite": "res://assets/sprites/field/perro_farsez.png",
  "color": "#c8283a",
  "start_weapon": "rueda_de_prensa",
  "stats": {"max_hp": 100, "move_speed": 72, "regen": 0.4}
}
```

`stats` solo lleva lo que cambia respecto a `stats.json`. `sprite` es una tira de 2 fotogramas del mismo tamaño puestos en horizontal, mirando a la derecha. `order` fija el orden en la lista.

## Arma (`weapons/<id>.json`)

```json
{
  "id": "rueda_de_prensa",
  "name": "Rueda de prensa",
  "description": "Lanza micrófonos al rival más cercano.",
  "icon": "res://assets/sprites/weapons/microfono.png",
  "sprite": "res://assets/sprites/weapons/microfono.png",
  "kind": "nearest",
  "base": {"damage": 10, "cooldown": 1.1, "amount": 1, "speed": 190, "pierce": 1, "duration": 1.6, "area": 1.0, "knockback": 40, "spread": 10},
  "levels": [
    {"amount": 1, "desc": "+1 micrófono"},
    {"damage": 5, "desc": "+5 daño"}
  ]
}
```

- `kind`: cómo dispara (tabla de abajo y en `game/README.md`).
- `base`: valores del nivel 1. Cada entrada de `levels` es el paso al nivel siguiente y **suma** sus valores a los acumulados (`desc` es el texto que se ve al elegirla). Nivel máximo = `levels` + 1.
- `sprite` es la imagen del proyectil, de la mina o del saco que cae (puede ir vacío en `aura`, `chain`, `cone` y `nova`, que se dibujan solos); `icon` la de la interfaz.
- `evolution` (opcional): `{"passive": "<id de pasiva>", "into": "<id de arma fusionada>"}`. Ver «Fusiones».

| kind | Qué hace | Claves propias |
|---|---|---|
| `nearest` | Proyectiles al enemigo más cercano (hasta 360 px) | `speed`, `pierce`, `duration`, `spread` |
| `facing` | Proyectiles hacia donde miras, con puntería de 75° | igual; `back` 1 = también hacia atrás |
| `random` | Proyectiles en direcciones al azar | igual |
| `orbit` | Giran a tu alrededor `duration` s y descansan `cooldown` s | `radius`, `rot_speed`, `hit_interval`; `permanent` 1 = no descansan; `rings` 2 = la mitad en un anillo exterior al revés |
| `aura` | Daña cada `cooldown` s dentro de `radius` | `slow` (0..1, ralentiza), `muffle` (0..1, quita esa parte del daño de contacto) |
| `chain` | Rayo al más cercano a `range` px que salta `jumps` veces a otros a `jump_range` px | `falloff` (daño que pierde por salto, 0..0,9), `branch` 2 = cada salto se divide en dos |
| `cone` | Abanico de `angle` grados y `range` px hacia donde miras | `angle` 360 = círculo completo |
| `puddle` | `amount` charcos cerca de enemigos; duran `duration` s, dañan cada `tick` s | `radius`, `slow`, `max_active` (tope de charcos) |
| `mine` | `amount` minas a tus pies; estallan si un enemigo pasa a `trigger` px; duran `duration` s | `radius` (explosión), `max_active`, `child` (minas pequeñas que suelta al estallar) |
| `strike` | `amount` golpes del cielo sobre enemigos a 260 px o menos, `delay` s después de la sombra | `radius` |
| `nova` | `amount` anillos separados `ring_delay` s que crecen hasta `radius` a `speed` px/s | `shield` (s de invulnerabilidad al lanzar) |

Claves comunes: `damage`, `cooldown` (s), `amount`, `area` (escala), `knockback` (empuje). Comportamientos extra de los proyectiles (`nearest`, `facing`, `random`):

- `bounces` + `bounce_range` (px): al golpear rebota hacia el enemigo más cercano que aún no ha tocado.
- `returns` 1: bumerán; frena, vuelve a ti golpeando otra vez y desaparece al llegar. `heal_on_return` cura esa vida cada vez que vuelve.
- `split` 1: cada enemigo que mata suelta otro proyectil igual (como mucho `max_active` vivos de esa arma).

Todas las claves numéricas se pueden subir en `levels`. Están en `GameData.WEAPON_KEYS`: una clave desconocida en `levels` es un error.

### Fusiones

Un arma fusionada es otro archivo de `weapons/` con `"evolved": true` y `"levels": []`. Nunca sale como arma nueva al subir de nivel. Se llega a ella desde el arma base:

```json
"evolution": {"passive": "megafono", "into": "comparecencia_en_plasma"}
```

Cuando el arma base está al nivel máximo y tienes esa pasiva (a cualquier nivel), la siguiente subida de nivel ofrece la fusión como primera opción (carta dorada). Al elegirla sustituye al arma en su hueco. La validación comprueba que la pasiva y el arma existan, que la fusión lleve `evolved` y que no haya dos armas que lleven a la misma fusión; ningún personaje puede empezar con una fusión.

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

`per_level` suma a las estadísticas por cada nivel (puede llevar varias; negativo para `cooldown`).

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

- Sobrevivir `duration` segundos = victoria.
- `ground` es un mosaico que encaja consigo mismo (64x64). `props` se reparten al azar (por peso) en trozos de 256 px, siempre igual para el mismo trozo.
- `waves`: mientras `from <= t < to`, cada `interval` s aparecen `count` enemigos elegidos por peso de `enemies`, si hay menos de `max_alive` vivos en total. Pueden solaparse. `count` y `max_alive` se multiplican por la curva `scaling.density`.
- `events`: en `time` aparecen `count` enemigos de golpe, en corro alrededor del jugador (`ring`) o en grupo por un borde (`edge`); `announce` se muestra en pantalla. Con `"elite": true` salen como **élites** (ver `progression.elite`): más vida, más grandes, aro dorado y una urna seguro.
- `breakables` (opcional): mantiene hasta `max` rompibles (`enemy`, que debe tener `"breakable": true`) a entre `min_dist` y `max_dist` px del jugador, fuera de pantalla y por delante si te mueves. Pone uno cada `interval` s mientras falten.
- Escalado, hordas y enjambres: ver abajo. (Sin `scaling.hp`, la vida se multiplica como antes por `1 + hp_growth_per_minute × minutos`.)
- Ahora solo se juega la primera fase (por `order`). Las de los actos 2 y 3 (*Campaña*, *La Moncloa*) pueden añadirse aquí; falta una pantalla para elegir fase.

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

Votos para pasar del nivel L al siguiente: `xp_first + xp_step·(L−1) + xp_quad·(L−1)²`. `choices` = mejoras ofrecidas; `owned_weight` = cuánto más probable es que te ofrezca mejorar algo que ya tienes frente a algo nuevo (1 = igual); `max_weapons`/`max_passives` = huecos; `max_gems` = papeletas en el suelo; pasado el tope, los votos nuevos se suman a la papeleta más cercana; `gem_tiers` = sprite según valor; `fallback_rewards` = qué se ofrece cuando ya no queda nada por mejorar (`heal` o `votes`).

Objetos del mapa:

```json
"kill_drops": [{"pickup": "cafe", "chance": 0.012}, {"pickup": "folleto", "chance": 0.001}],
"elite": {"hp_mult": 5, "scale": 1.5, "drops": {"urna": 1}},
"chest": {
  "rolls": [{"count": 1, "weight": 75}, {"count": 3, "weight": 20}, {"count": 5, "weight": 5}],
  "fallback": ["tortilla", "sobre"]
}
```

- `kill_drops`: cada baja (no los rompibles) tira cada entrada con su probabilidad.
- `elite`: multiplicador de vida, escala (sprite y radio) y objetos que suelta un élite.
- `chest`: la urna da `count` mejoras, elegido por peso. Si hay una fusión disponible (arma al máximo + su pasiva), la da la primera; el resto sube armas y pasivas que ya llevas; si no queda nada que mejorar, aplica los objetos de `fallback`.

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

Los efectos con duración salen arriba a la derecha con los segundos que quedan. Un efecto nuevo se añade en `World.collect_pickup()` y en `GameData.PICKUP_EFFECTS`.

**Ganchos de la urna:** `World.chest_hooks` es una lista de `Callable(world)`. Cada una devuelve `{}` o una recompensa que ya ha aplicado (`{"type", "id", "name", "desc", "icon"}`). La primera que da algo va la primera en la urna y cuenta como una de sus mejoras (pensado para fusiones de armas).
