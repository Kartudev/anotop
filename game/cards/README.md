# Cartas de Anotop: formato de archivo

Cada carta es **un archivo JSON** en esta carpeta (`game/cards/<id>.json`). El juego los detecta solos al arrancar (`GameData`, en `scripts/core/game_data.gd`): no hay que registrarlos en ningún sitio. Los archivos que empiezan por `_` se ignoran (sirven de borradores o plantillas).

La forma más fácil de crearlas es el **creador de cartas** (`tools/card-maker/`, ver su README): genera exactamente este formato, con vista previa y validación. Este documento sirve para escribirlas a mano o para entender lo que genera.

El vocabulario completo (acciones, objetivos, eventos, operadores) está en [`../data/card_vocabulary.json`](../data/card_vocabulary.json). Es el contrato: el juego valida cada carta contra él al cargarla (los avisos salen en la consola) y `tests/run_tests.gd` falla si una carta tiene avisos.

## Ejemplo: carta simple

```json
{
  "format": 1,
  "id": "bulo_viral",
  "name": "Bulo viral",
  "type": "attack",
  "cost": 1,
  "rarity": "common",
  "character": "any",
  "description": "Haces 4 de daño. Aplica 2 de Vulnerable.",
  "flavor": "Se desmiente en tres días. Tarde.",
  "exhaust": false,
  "effects": [
    { "action": "damage", "target": "chosen_enemy", "amount": 4 },
    { "action": "apply_status", "target": "chosen_enemy", "status": "vulnerable", "amount": 2 }
  ],
  "upgrade": {
    "description": "Haces 6 de daño. Aplica 3 de Vulnerable.",
    "effects": [
      { "action": "damage", "target": "chosen_enemy", "amount": 6 },
      { "action": "apply_status", "target": "chosen_enemy", "status": "vulnerable", "amount": 3 }
    ]
  }
}
```

## Ejemplo: carta de PODER

Un poder, al jugarse, queda activo el resto del combate (no va al descarte). Sus `triggers` escuchan eventos del combate; si se cumplen **todas** sus condiciones, ejecutan sus efectos.

```json
{
  "format": 1,
  "id": "victimismo",
  "name": "Victimismo",
  "type": "power",
  "cost": 1,
  "rarity": "uncommon",
  "character": "any",
  "description": "Al perder vida por daño, haces 4 de daño a un enemigo al azar.",
  "effects": [],
  "triggers": [
    {
      "event": "damage",
      "conditions": [
        { "left": "event.target", "op": "==", "right": "owner" },
        { "left": "event.hp_lost", "op": ">", "right": 0 }
      ],
      "effects": [
        { "action": "damage", "target": "random_enemy", "amount": 4, "modifiers": false }
      ]
    }
  ]
}
```

Otro ejemplo en la carpeta: `hemeroteca.json` (al jugar un Ataque, ganas Bloqueo, con `limit_per_turn`).

## Campos

| Campo | Obligatorio | Descripción |
|---|---|---|
| `format` | sí | Versión del formato. Ahora `1`. |
| `id` | sí | Identificador único, `a-z0-9_`. **Igual que el nombre del archivo** sin `.json`. |
| `name` | sí | Nombre visible. |
| `type` | sí | `attack`, `skill` o `power`. |
| `cost` | sí | Energía que cuesta. |
| `rarity` | no | `basic`, `common` (por defecto), `uncommon`, `rare`, `special`. Las `basic` y `special` no salen como recompensa. |
| `character` | no | `any` (por defecto) o el id de un personaje (`perro_farsez`...). Limita en qué recompensas sale. |
| `description` | sí | Texto de la carta. Caben ~4 líneas de ~15 caracteres. El juego **no** lo genera: escríbelo tú (o usa «Autogenerar» en el creador). |
| `flavor` | no | Frase de ambiente; sale en el tooltip. |
| `art` | no | Ruta `res://` a un PNG para el recuadro de arte (por defecto, el icono del tipo). |
| `exhaust` | no | `true`: al jugarla va a Agotadas en vez de al descarte. |
| `ethereal` | no | `true`: si sigue en la mano al acabar el turno, se agota. |
| `unplayable` | no | `true`: no se puede jugar (maldiciones, estados...). |
| `effects` | sí | Lista de efectos al jugarla (puede estar vacía). |
| `triggers` | no | Solo `power`. Lista de triggers (ver abajo). |
| `upgrade` | no | Campos que cambian en la versión mejorada (`+`). Sustituyen al original: `cost`, `description`, `effects`, `triggers`... Si no hay `upgrade`, la carta no se puede mejorar. |

## Efectos

Cada efecto es `{ "action": ..., parámetros }`. Se ejecutan en orden.

| `action` | Parámetros | Qué hace |
|---|---|---|
| `damage` | `target`, `amount`, `times`=1, `modifiers`=true | Daño. El Bloqueo lo absorbe. Con `modifiers` aplica Fuerza, Débil y Vulnerable y activa Querella. |
| `block` | `target`=self, `amount`, `modifiers`=true | Gana Bloqueo (con `modifiers` suma Cintura). |
| `heal` | `target`=self, `amount` | Cura sin pasar del máximo. |
| `lose_hp` | `target`=self, `amount` | Pierde vida ignorando el Bloqueo. |
| `draw` | `amount` | El jugador roba cartas. |
| `discard` | `amount` | Descarta cartas al azar de la mano. |
| `exhaust` | `amount` | Agota cartas al azar de la mano. |
| `gain_energy` / `lose_energy` | `amount` | Energía este turno. |
| `apply_status` | `target`, `status`, `amount` | Suma stacks de un estado (negativo para restar). |
| `remove_status` | `target`, `status`, `amount`=todo | Quita un estado. |
| `add_card` | `card`, `pile` (`hand`/`draw`/`discard`), `amount`=1, `upgraded`=false | Crea copias de una carta. |
| `upgrade` | `amount` (≤0 = todas) | Mejora cartas de la mano durante el combate. |
| `summon` | `enemy`, `amount`=1 | Invoca enemigos (máx. 5 vivos). Pensado para enemigos. |

### Objetivos (`target`)

| Valor | Significado |
|---|---|
| `chosen_enemy` | El enemigo que elige el jugador al jugar la carta. Si una carta lo usa, pide objetivo. En triggers o intenciones, uno al azar. |
| `random_enemy` | Un rival vivo al azar del portador (para un enemigo, el rival es el jugador). |
| `all_enemies` | Todos los rivales del portador. |
| `player` | El jugador. |
| `self` | El portador: quien juega la carta, el dueño del poder o el enemigo que actúa. |
| `event_source` / `event_target` | En un trigger: el origen / el objetivo del evento (o su `unit`). |
| `all` | Todas las unidades vivas. |

### Valores (`amount`, `times`)

- Un número: `6`.
- Una referencia: `"event.hp_lost"`, `"owner.block"`, `"combat.hand"`, `"power.stacks"`... (ver tabla).
- Un objeto: `{ "ref": "event.amount", "mult": 2, "add": 1, "min": 0, "max": 10 }` → `ref × mult + add`, redondeado hacia abajo y limitado.

| Referencia | Valor |
|---|---|
| `event.<campo>` | Campo del evento que disparó el trigger (ver eventos). |
| `event.<unidad>.<stat>` | Stat de una unidad del evento, p. ej. `event.target.hp`. |
| `owner.<stat>` / `player.<stat>` | `hp`, `max_hp`, `missing_hp`, `hp_pct`, `block`, `status.<id>` |
| `combat.<x>` | `turn`, `energy`, `hand`, `draw_pile`, `discard_pile`, `exhaust_pile`, `enemies_alive`, `cards_played_this_turn` |
| `power.stacks` | Cuántas copias de este poder tiene el portador. |
| `card.<x>` | `cost`, `upgraded`, `type`, `id` de la carta que se juega. |

## Triggers (cartas de poder)

```json
{ "event": "card_played", "conditions": [ ... ], "limit_per_turn": 3, "effects": [ ... ] }
```

- `event`: nombre del evento (tabla de abajo).
- `conditions`: todas deben cumplirse. Cada una es `{ "left": X, "op": OP, "right": Y }` o `{ "chance": 0.25 }` (probabilidad).
  - `op`: `==`, `!=`, `>`, `>=`, `<`, `<=`.
  - `left`/`right`: un número, un texto (`"attack"`) o una referencia con punto (`"event.card_type"`).
  - Si un lado es una **unidad** (`event.target`, `event.source`, `event.unit`), el otro puede ser `"player"`, `"enemy"`, `"owner"` (el portador del poder), `"opponent"` (un rival del portador), `"any"` o el id de un enemigo.
- `limit_per_turn`: máximo de activaciones por turno (0 o ausente = sin límite).
- `effects`: igual que los efectos de carta. Dentro de un trigger `self` es el portador y no hay «enemigo elegido».

Las cadenas de triggers se cortan a 8 niveles de profundidad para evitar bucles infinitos.

## Eventos

Todos pasan por el bus de eventos (`scripts/combat/combat_event_bus.gd`); los payloads tipados están en `scripts/combat/combat_events.gd`.

| Evento | Cuándo | Campos |
|---|---|---|
| `combat_start` / `combat_end` | Empieza / acaba el combate | `victory` |
| `player_turn_start` / `player_turn_end` | Turno del jugador | `unit`, `side`, `turn` |
| `enemy_turn_start` / `enemy_turn_end` | Turno de cada enemigo | `unit`, `side`, `turn` |
| `card_drawn` | Robas una carta | `card_id`, `card_type`, `cost`, `pile`, `from_pile`, `reason` |
| `card_discarded` | Descartas (efecto o fin de turno; `reason`) | ídem |
| `card_exhausted` | Se agota una carta | ídem |
| `card_played` | Juegas una carta (antes de sus efectos) | `card_id`, `card_type`, `cost`, `target` |
| `card_added` | Se crea una carta en un montón | `card_id`, `card_type`, `pile`, `reason` |
| `card_upgraded` | Se mejora una carta | `card_id`, `card_type`, `pile` |
| `deck_shuffled` | El descarte se baraja en el mazo | `amount` |
| `damage` | Cada golpe (aunque lo absorba el Bloqueo) | `source`, `target`, `amount`, `blocked`, `hp_lost`, `fully_blocked`, `lethal`, `card_id` |
| `hp_lost` | Se pierde vida (por daño o directa) | `unit`, `source`, `amount` |
| `healed` | Curación | `unit`, `source`, `amount` |
| `block_gained` / `block_lost` | Bloqueo ganado / absorbido o caducado | `unit`, `amount`, `total`, `reason` |
| `energy_gained` / `energy_spent` | Energía | `amount`, `total`, `reason` |
| `status_applied` | Un estado pasa de 0 a algo | `unit`, `source`, `status`, `stacks_before`, `stacks`, `delta` |
| `status_changed` | Cualquier cambio de stacks (incluye aplicar y quitar) | ídem |
| `status_removed` | Un estado llega a 0 | ídem |
| `unit_died` | Muere una unidad | `unit`, `source` |
| `enemy_spawned` | Aparece o se invoca un enemigo | `unit`, `source` |
| `intent_set` | Un enemigo anuncia su intención | `unit`, `intent_kind`, `intent_name`, `amount` |
| `power_added` / `power_triggered` | Se activa / dispara un poder | `unit`, `card_id` |

## Estados (`status`)

Definidos en [`../data/statuses.json`](../data/statuses.json): `strength` (Fuerza), `dexterity` (Cintura), `vulnerable`, `weak` (Débil), `stunned` (Aturdido, solo enemigos), `thorns` (Querella), `regen` (Baño de masas). Para añadir uno nuevo: entrada en `statuses.json` + icono en `assets/icons/`; si necesita lógica propia (no solo decaer), hay que tocarla en `combat.gd`.

## Comprobar

```powershell
godot --headless --path game --script res://tests/run_tests.gd
```

Carga todas las cartas, las valida contra el vocabulario y juega combates automáticos. Si añades una acción o un evento en el código, añádelo también a `card_vocabulary.json` (el test lo exige) y regenera el vocabulario del creador con `python tools/card-maker/build_vocab.py`.
