extends Node
## Autoload "Run": estado de la partida en curso (personaje, mazo, vida, progreso).

const SCENE_MENU := "res://scenes/menu.tscn"
const SCENE_SELECT := "res://scenes/character_select.tscn"
const SCENE_MAP := "res://scenes/run_map.tscn"
const SCENE_COMBAT := "res://scenes/combat.tscn"
const SCENE_REWARD := "res://scenes/reward.tscn"
const SCENE_END := "res://scenes/end.tscn"

var active := false
var character: Dictionary = {}
## Mazo del run: [{"id": String, "upgraded": bool}]
var deck: Array[Dictionary] = []
var hp := 0
var max_hp := 0
var act_index := 0
var level_index := 0
var victory := false
var combats_won := 0
var rng := RandomNumberGenerator.new()


## Si se asigna (tests), se usa en lugar del autoload Database.
var data_override: GameData


func db() -> GameData:
	if data_override:
		return data_override
	return get_node("/root/Database").data


func start(character_id: String) -> void:
	character = db().characters[character_id]
	deck.clear()
	for cid in character.get("starting_deck", []):
		deck.append({"id": str(cid), "upgraded": false})
	max_hp = int(character.get("max_hp", 60))
	hp = max_hp
	act_index = 0
	level_index = 0
	victory = false
	combats_won = 0
	rng.randomize()
	active = true


func current_act() -> Dictionary:
	return db().acts[act_index] if act_index < db().acts.size() else {}


func current_level() -> Dictionary:
	var lv: Array = current_act().get("levels", [])
	return lv[level_index] if level_index < lv.size() else {}


func build_deck() -> Array[CardInstance]:
	var out: Array[CardInstance] = []
	for e in deck:
		var c := db().make_card(e["id"], e["upgraded"])
		if c:
			out.append(c)
	return out


## Tras ganar un combate. Devuelve "level", "act" o "victory".
func advance() -> String:
	combats_won += 1
	level_index += 1
	if level_index < current_act().get("levels", []).size():
		return "level"
	var heal_pct := int(current_act().get("heal_on_complete_pct", 0))
	hp = mini(max_hp, hp + int(max_hp * heal_pct / 100.0))
	act_index += 1
	level_index = 0
	if act_index >= db().acts.size():
		victory = true
		active = false
		return "victory"
	return "act"


func add_card(id: String) -> void:
	deck.append({"id": id, "upgraded": false})


func card_rewards(n := 3) -> Array[CardDef]:
	var pool := db().reward_pool(str(character.get("id", "")))
	var out: Array[CardDef] = []
	while not pool.is_empty() and out.size() < n:
		var i := rng.randi_range(0, pool.size() - 1)
		out.append(pool[i])
		pool.remove_at(i)
	return out


func goto(scene: String) -> void:
	get_node("/root/UI").transition_to(scene)
