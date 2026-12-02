class_name CombatEvent
extends RefCounted
## Evento de combate (payload base). Cada tipo concreto vive en Ev (combat_events.gd).
##
## El nombre del tipo en minúsculas (p. ej. "damage", "card_played") es el que usan
## los triggers de las cartas de poder. Si añades un tipo aquí, añádelo también a
## data/card_vocabulary.json (el test lo comprueba).

enum Type {
	COMBAT_START,
	COMBAT_END,
	PLAYER_TURN_START,
	PLAYER_TURN_END,
	ENEMY_TURN_START,
	ENEMY_TURN_END,
	CARD_DRAWN,
	CARD_DISCARDED,
	CARD_EXHAUSTED,
	CARD_PLAYED,
	CARD_ADDED,
	CARD_UPGRADED,
	DECK_SHUFFLED,
	DAMAGE,
	HP_LOST,
	HEALED,
	BLOCK_GAINED,
	BLOCK_LOST,
	ENERGY_GAINED,
	ENERGY_SPENT,
	STATUS_APPLIED,
	STATUS_CHANGED,
	STATUS_REMOVED,
	UNIT_DIED,
	ENEMY_SPAWNED,
	INTENT_SET,
	POWER_ADDED,
	POWER_TRIGGERED,
}

var type: Type
## Turno del combate en que ocurrió.
var turn: int = 0


func _init(t: Type) -> void:
	type = t


## Nombre en snake_case ("damage", "card_played"...).
func name() -> String:
	return type_name(type)


static func type_name(t: Type) -> String:
	return String(Type.keys()[t]).to_lower()


static func type_from_name(n: String) -> int:
	var idx := Type.keys().find(n.to_upper())
	return idx


static func all_names() -> PackedStringArray:
	var out := PackedStringArray()
	for k in Type.keys():
		out.append(String(k).to_lower())
	return out


## Valor de un campo para condiciones ("hp_lost", "card_type"...). null si no existe.
func field(f: String) -> Variant:
	if f in self:
		return get(f)
	return null


func describe() -> String:
	return name()
