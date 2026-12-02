class_name Unit
extends RefCounted
## Una unidad del combate: el jugador o un enemigo.

var id: String
var display_name: String
var is_player := false
var max_hp: int
var hp: int
var block: int = 0
## id de estado -> stacks
var statuses: Dictionary = {}
## Poderes activos (cartas de tipo poder jugadas).
var powers: Array[PowerInstance] = []
var alive := true

# Solo enemigos
var enemy_def: Dictionary = {}
var intent_index := 0
var current_intent: Dictionary = {}
var sprite_path: String = ""
## Índice único en el combate (para la UI).
var uid: int = 0


func status(s: String) -> int:
	return int(statuses.get(s, 0))


func side() -> String:
	return "player" if is_player else "enemy"


## Stats legibles por las condiciones/valores ("hp", "status.vulnerable"...).
func stat(name: String) -> Variant:
	match name:
		"hp":
			return hp
		"max_hp":
			return max_hp
		"missing_hp":
			return max_hp - hp
		"hp_pct":
			return int(round(100.0 * hp / maxf(1, max_hp)))
		"block":
			return block
		"alive":
			return alive
		"id":
			return id
		"side":
			return side()
		"powers":
			return powers.size()
	if name.begins_with("status."):
		return status(name.substr(7))
	return null


func power_stacks(card_id: String) -> int:
	var n := 0
	for p in powers:
		if p.card.id() == card_id:
			n += 1
	return n
