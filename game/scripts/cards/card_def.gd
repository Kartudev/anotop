class_name CardDef
extends RefCounted
## Definición de una carta, leída de un archivo JSON de res://cards/.
## Formato documentado en game/cards/README.md.

var id: String
var path: String
## Diccionario tal cual viene del archivo (sin mejorar).
var data: Dictionary
## Avisos de validación (no bloquean la carga).
var warnings: PackedStringArray = []


static func from_dict(d: Dictionary, src_path := "") -> CardDef:
	var c := CardDef.new()
	c.data = d
	c.path = src_path
	c.id = str(d.get("id", src_path.get_file().get_basename()))
	return c


## Datos efectivos: si upgraded, aplica los campos de "upgrade" encima.
func resolved(upgraded: bool) -> Dictionary:
	var out := data.duplicate(true)
	if upgraded and data.has("upgrade") and data["upgrade"] is Dictionary:
		for k in data["upgrade"]:
			out[k] = data["upgrade"][k].duplicate(true) if data["upgrade"][k] is Array or data["upgrade"][k] is Dictionary else data["upgrade"][k]
		out["name"] = str(data.get("name", id)) + "+"
	out.erase("upgrade")
	return out


func can_upgrade() -> bool:
	return data.has("upgrade") and data["upgrade"] is Dictionary


## Valida contra el vocabulario (data/card_vocabulary.json).
func validate(vocab: Dictionary, known_cards: Dictionary, known_statuses: Dictionary, known_enemies: Dictionary) -> void:
	warnings.clear()
	for req in ["id", "name", "type", "cost", "effects"]:
		if not data.has(req):
			warnings.append("falta el campo '%s'" % req)
	if path != "" and id != path.get_file().get_basename():
		warnings.append("el id '%s' no coincide con el nombre de archivo" % id)
	if not vocab.get("types", {}).has(str(data.get("type", ""))):
		warnings.append("tipo desconocido '%s'" % data.get("type", ""))
	if data.has("rarity") and not vocab.get("rarities", {}).has(str(data["rarity"])):
		warnings.append("rareza desconocida '%s'" % data["rarity"])
	_validate_effects(data.get("effects", []), vocab, known_cards, known_statuses, known_enemies, "effects")
	var trig = data.get("triggers", [])
	if trig is Array:
		if not trig.is_empty() and str(data.get("type", "")) != "power":
			warnings.append("solo las cartas de tipo 'power' usan triggers")
		for i in trig.size():
			var t = trig[i]
			if not (t is Dictionary):
				warnings.append("triggers[%d] no es un objeto" % i)
				continue
			if not vocab.get("events", {}).has(str(t.get("event", ""))):
				warnings.append("triggers[%d]: evento desconocido '%s'" % [i, t.get("event", "")])
			for cnd in t.get("conditions", []):
				if not (cnd is Dictionary):
					warnings.append("triggers[%d]: condición inválida" % i)
				elif cnd.has("op") and not vocab.get("condition_ops", {}).has(str(cnd["op"])):
					warnings.append("triggers[%d]: operador desconocido '%s'" % [i, cnd["op"]])
			_validate_effects(t.get("effects", []), vocab, known_cards, known_statuses, known_enemies, "triggers[%d].effects" % i)
	if data.has("upgrade") and data["upgrade"] is Dictionary:
		var up: Dictionary = data["upgrade"]
		if up.has("effects"):
			_validate_effects(up["effects"], vocab, known_cards, known_statuses, known_enemies, "upgrade.effects")


func _validate_effects(effects, vocab: Dictionary, known_cards: Dictionary, known_statuses: Dictionary, known_enemies: Dictionary, where: String) -> void:
	if not (effects is Array):
		warnings.append("%s debe ser una lista" % where)
		return
	var actions: Dictionary = vocab.get("actions", {})
	var targets: Dictionary = vocab.get("targets", {})
	for i in effects.size():
		var fx = effects[i]
		if not (fx is Dictionary):
			warnings.append("%s[%d] no es un objeto" % [where, i])
			continue
		var a := str(fx.get("action", ""))
		if not actions.has(a):
			warnings.append("%s[%d]: acción desconocida '%s'" % [where, i, a])
			continue
		if fx.has("target") and not targets.has(str(fx["target"])):
			warnings.append("%s[%d]: objetivo desconocido '%s'" % [where, i, fx["target"]])
		if fx.has("status") and not known_statuses.has(str(fx["status"])):
			warnings.append("%s[%d]: estado desconocido '%s'" % [where, i, fx["status"]])
		if a == "add_card" and not known_cards.has(str(fx.get("card", ""))):
			warnings.append("%s[%d]: carta desconocida '%s'" % [where, i, fx.get("card", "")])
		if a == "summon" and not known_enemies.has(str(fx.get("enemy", ""))):
			warnings.append("%s[%d]: enemigo desconocido '%s'" % [where, i, fx.get("enemy", "")])
