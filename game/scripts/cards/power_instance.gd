class_name PowerInstance
extends RefCounted
## Un poder activo: una carta de tipo "power" jugada, con sus triggers.

var card: CardInstance
var owner: Unit
## trigger index -> usos este turno
var uses_this_turn: Dictionary = {}
var total_triggers := 0


func _init(c: CardInstance, o: Unit) -> void:
	card = c
	owner = o


func triggers() -> Array:
	return card.triggers()


func reset_turn() -> void:
	uses_this_turn.clear()
