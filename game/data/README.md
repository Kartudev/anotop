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
| `stages/` | Fases (mapas): suelo, decorado, oleadas y eventos. |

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

- `kind`: `nearest`, `facing`, `random` (proyectiles), `orbit` (giran alrededor) o `aura` (daño en círculo). Ver la tabla en `game/README.md`.
- `base`: valores del nivel 1. Cada entrada de `levels` es el paso al nivel siguiente y **suma** sus valores a los acumulados (`desc` es el texto que se ve al elegirla). Nivel máximo = `levels` + 1.
- Claves: `damage`, `cooldown` (s), `amount`, `speed` (px/s), `pierce` (enemigos que atraviesa), `duration` (vida del proyectil; en `orbit`, tiempo activo), `area` (escala), `knockback` (empuje), `spread` (grados entre proyectiles), `radius` (px, `orbit`/`aura`), `rot_speed` (grados/s, `orbit`), `hit_interval` (s entre golpes al mismo enemigo, `orbit`).
- `sprite` es la imagen del proyectil (vacío en `aura`); `icon` la de la interfaz.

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

`damage` es por golpe (tras cada golpe el jugador es invulnerable `progression.invulnerability` s). `xp` = votos que suelta (la papeleta cambia de color a partir de 5 y 25). `scale` agranda el sprite (los jefes usan 2); `radius` es el círculo de colisión en px. `knockback_resist` de 0 a 1. `portrait` sale en «Te tumbó».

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
  "hp_growth_per_minute": 0.15,
  "waves": [
    {"from": 0, "to": 60, "interval": 1.2, "count": 2, "max_alive": 20, "enemies": {"troll": 3, "tertuliano": 1}}
  ],
  "events": [
    {"time": 240, "enemy": "baron_de_los_pactos", "count": 1, "pattern": "edge", "announce": "¡Aparece el Barón de los Pactos!"}
  ]
}
```

- Sobrevivir `duration` segundos = victoria.
- `ground` es un mosaico que encaja consigo mismo (64x64). `props` se reparten al azar (por peso) en trozos de 256 px, siempre igual para el mismo trozo.
- `waves`: mientras `from <= t < to`, cada `interval` s aparecen `count` enemigos elegidos por peso de `enemies`, si hay menos de `max_alive` vivos en total. Pueden solaparse.
- `events`: en `time` aparecen `count` enemigos de golpe, en corro alrededor del jugador (`ring`) o en grupo por un borde (`edge`); `announce` se muestra en pantalla.
- La vida de todos los enemigos se multiplica por `1 + hp_growth_per_minute × minutos`.
- Ahora solo se juega la primera fase (por `order`). Las de los actos 2 y 3 (*Campaña*, *La Moncloa*) pueden añadirse aquí; falta una pantalla para elegir fase.

## Progresión (`progression.json`)

Votos para pasar del nivel L al siguiente: `xp_first + xp_step·(L−1) + xp_quad·(L−1)²`. `choices` = mejoras ofrecidas; `max_weapons`/`max_passives` = huecos; `max_gems` = papeletas en el suelo antes de fusionarse; `gem_tiers` = sprite según valor; `heal_pickup` = café que cura (probabilidad por baja); `fallback_rewards` = qué se ofrece cuando ya no queda nada por mejorar (`heal` o `votes`).
