class_name Ev
extends RefCounted
## Payloads tipados de los eventos de combate. Uso: Ev.Damage.new(...).
## Cada clase documenta sus campos; las condiciones de los triggers leen cualquiera
## de ellos con "event.<campo>".

const T := CombatEvent.Type


## combat_start
class CombatStart extends CombatEvent:
	func _init() -> void:
		super(T.COMBAT_START)


## combat_end
class CombatEnd extends CombatEvent:
	var victory: bool

	func _init(v: bool) -> void:
		super(T.COMBAT_END)
		victory = v


## player_turn_start / player_turn_end / enemy_turn_start / enemy_turn_end
class Turn extends CombatEvent:
	var unit: Unit
	## "player" o "enemy"
	var side: String

	func _init(t: CombatEvent.Type, u: Unit) -> void:
		super(t)
		unit = u
		side = "player" if u.is_player else "enemy"


## card_drawn / card_discarded / card_exhausted / card_played / card_added / card_upgraded
class Card extends CombatEvent:
	var card: CardInstance
	var card_id: String
	var card_type: String
	var cost: int
	## Montón de destino: "hand", "draw", "discard", "exhaust", "" (jugada/poder)
	var pile: String
	## Montón de origen.
	var from_pile: String
	## Motivo: "draw", "played", "end_of_turn", "effect", "ethereal"...
	var reason: String
	## Objetivo elegido (solo card_played).
	var target: Unit

	func _init(t: CombatEvent.Type, c: CardInstance, to_pile := "", from := "", why := "", tgt: Unit = null) -> void:
		super(t)
		card = c
		card_id = c.id()
		card_type = c.type()
		cost = c.cost()
		pile = to_pile
		from_pile = from
		reason = why
		target = tgt


## deck_shuffled
class Shuffle extends CombatEvent:
	## Cartas que pasan del descarte al mazo.
	var amount: int

	func _init(n: int) -> void:
		super(T.DECK_SHUFFLED)
		amount = n


## damage: un golpe concreto (se emite aunque lo absorba entero el Bloqueo).
class Damage extends CombatEvent:
	var source: Unit
	var target: Unit
	## Daño tras modificadores, antes de Bloqueo.
	var amount: int
	## Parte absorbida por Bloqueo.
	var blocked: int
	## Vida realmente perdida.
	var hp_lost: int
	var fully_blocked: bool
	var lethal: bool
	var card: CardInstance
	var card_id: String

	func _init(src: Unit, tgt: Unit, amt: int, blk: int, lost: int, c: CardInstance) -> void:
		super(T.DAMAGE)
		source = src
		target = tgt
		amount = amt
		blocked = blk
		hp_lost = lost
		fully_blocked = amt > 0 and lost == 0
		lethal = tgt.hp <= 0
		card = c
		card_id = c.id() if c else ""


## hp_lost / healed
class Hp extends CombatEvent:
	var unit: Unit
	var source: Unit
	var amount: int

	func _init(t: CombatEvent.Type, u: Unit, amt: int, src: Unit = null) -> void:
		super(t)
		unit = u
		amount = amt
		source = src


## block_gained / block_lost
class Block extends CombatEvent:
	var unit: Unit
	var amount: int
	## Bloqueo total tras el cambio.
	var total: int
	## block_lost: "absorbed" o "turn_start".
	var reason: String

	func _init(t: CombatEvent.Type, u: Unit, amt: int, why := "") -> void:
		super(t)
		unit = u
		amount = amt
		total = u.block
		reason = why


## energy_gained / energy_spent
class Energy extends CombatEvent:
	var amount: int
	var total: int
	## "turn_start", "card_cost", "effect"
	var reason: String

	func _init(t: CombatEvent.Type, amt: int, tot: int, why := "") -> void:
		super(t)
		amount = amt
		total = tot
		reason = why


## status_applied / status_changed / status_removed
class Status extends CombatEvent:
	var unit: Unit
	var source: Unit
	## id del estado ("vulnerable", "strength"...)
	var status: String
	var stacks_before: int
	var stacks: int
	var delta: int

	func _init(t: CombatEvent.Type, u: Unit, id: String, before: int, after: int, src: Unit) -> void:
		super(t)
		unit = u
		status = id
		stacks_before = before
		stacks = after
		delta = after - before
		source = src


## unit_died / enemy_spawned
class UnitEv extends CombatEvent:
	var unit: Unit
	var source: Unit

	func _init(t: CombatEvent.Type, u: Unit, src: Unit = null) -> void:
		super(t)
		unit = u
		source = src


## intent_set
class Intent extends CombatEvent:
	var unit: Unit
	var intent: Dictionary
	## "attack", "block", "buff", "debuff", "summon", "unknown"
	var intent_kind: String
	var intent_name: String
	## Daño total previsto (0 si no ataca).
	var amount: int

	func _init(u: Unit, it: Dictionary, dmg: int) -> void:
		super(T.INTENT_SET)
		unit = u
		intent = it
		intent_kind = str(it.get("intent", "unknown"))
		intent_name = str(it.get("name", ""))
		amount = dmg


## power_added / power_triggered
class Power extends CombatEvent:
	var unit: Unit
	var power: PowerInstance
	var card_id: String
	## Solo power_triggered: el evento que lo disparó.
	var cause: CombatEvent

	func _init(t: CombatEvent.Type, p: PowerInstance, why: CombatEvent = null) -> void:
		super(t)
		power = p
		unit = p.owner
		card_id = p.card.id()
		cause = why
