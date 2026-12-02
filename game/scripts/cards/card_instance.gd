class_name CardInstance
extends RefCounted
## Una copia concreta de una carta en un mazo/mano (puede estar mejorada).

static var _next_uid := 1

var def: CardDef
var upgraded := false
var uid: int
var _d: Dictionary


func _init(d: CardDef, up := false) -> void:
	def = d
	uid = _next_uid
	_next_uid += 1
	set_upgraded(up)


func set_upgraded(up: bool) -> void:
	upgraded = up and def.can_upgrade()
	_d = def.resolved(upgraded)


func data() -> Dictionary:
	return _d


func id() -> String:
	return def.id


func display_name() -> String:
	return str(_d.get("name", def.id))


func type() -> String:
	return str(_d.get("type", "skill"))


func cost() -> int:
	return int(_d.get("cost", 0))


func rarity() -> String:
	return str(_d.get("rarity", "common"))


func description() -> String:
	return str(_d.get("description", ""))


func flavor() -> String:
	return str(_d.get("flavor", ""))


func effects() -> Array:
	return _d.get("effects", [])


func triggers() -> Array:
	return _d.get("triggers", [])


func exhausts() -> bool:
	return bool(_d.get("exhaust", false))


func ethereal() -> bool:
	return bool(_d.get("ethereal", false))


func unplayable() -> bool:
	return bool(_d.get("unplayable", false))


## true si alguna acción de la carta usa "chosen_enemy" (hay que elegir objetivo).
func needs_target() -> bool:
	for fx in effects():
		if fx is Dictionary and str(fx.get("target", "")) == "chosen_enemy":
			return true
	return false


func can_upgrade() -> bool:
	return not upgraded and def.can_upgrade()
