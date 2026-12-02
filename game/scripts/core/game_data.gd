class_name GameData
extends RefCounted
## Carga todos los datos del juego desde JSON:
##   res://cards/*.json            una carta por archivo (detección automática)
##   res://data/characters/*.json  personajes jugables
##   res://data/enemies/*.json     enemigos
##   res://data/acts/*.json        actos y niveles (ordenados por "order")
##   res://data/statuses.json      estados (buffs/debuffs)
##   res://data/card_vocabulary.json  vocabulario del formato de cartas
## Los archivos que empiezan por "_" se ignoran (plantillas, borradores).

const CARDS_DIR := "res://cards"
const CHARACTERS_DIR := "res://data/characters"
const ENEMIES_DIR := "res://data/enemies"
const ACTS_DIR := "res://data/acts"
const STATUSES_PATH := "res://data/statuses.json"
const VOCAB_PATH := "res://data/card_vocabulary.json"

var cards: Dictionary = {}  # id -> CardDef
var characters: Dictionary = {}  # id -> Dictionary
var enemies: Dictionary = {}  # id -> Dictionary
var acts: Array[Dictionary] = []
var statuses: Dictionary = {}
var vocab: Dictionary = {}
var errors: PackedStringArray = []
var warnings: PackedStringArray = []
var loaded := false


func load_all() -> GameData:
	errors.clear()
	warnings.clear()
	vocab = _read_json(VOCAB_PATH)
	statuses = _read_json(STATUSES_PATH)
	for d in _read_dir(CHARACTERS_DIR):
		characters[str(d["id"])] = d
	for d in _read_dir(ENEMIES_DIR):
		enemies[str(d["id"])] = d
	var act_list := _read_dir(ACTS_DIR)
	act_list.sort_custom(func(a, b): return int(a.get("order", 0)) < int(b.get("order", 0)))
	acts.assign(act_list)
	for path in _list_json(CARDS_DIR):
		var d = _read_json(path)
		if d is Dictionary and not d.is_empty():
			var c := CardDef.from_dict(d, path)
			if cards.has(c.id):
				errors.append("%s: id de carta duplicado '%s'" % [path, c.id])
			cards[c.id] = c
	for c in cards.values():
		c.validate(vocab, cards, statuses, enemies)
		for w in c.warnings:
			warnings.append("%s: %s" % [c.path.get_file(), w])
	_check_references()
	for w in warnings:
		push_warning("[GameData] " + w)
	for e in errors:
		push_error("[GameData] " + e)
	loaded = true
	return self


func card(id: String) -> CardDef:
	return cards.get(id)


func make_card(id: String, upgraded := false) -> CardInstance:
	var d: CardDef = cards.get(id)
	if d == null:
		push_error("Carta desconocida: " + id)
		return null
	return CardInstance.new(d, upgraded)


func status_name(id: String) -> String:
	return str(statuses.get(id, {}).get("name", id))


func character_list() -> Array:
	var ids := characters.keys()
	ids.sort()
	# orden fijo si existe "order", si no alfabético
	var arr := []
	for i in ids:
		arr.append(characters[i])
	arr.sort_custom(func(a, b): return int(a.get("order", 99)) < int(b.get("order", 99)))
	return arr


## Cartas que pueden salir como recompensa para un personaje.
func reward_pool(character_id: String) -> Array[CardDef]:
	var out: Array[CardDef] = []
	for c: CardDef in cards.values():
		var r := str(c.data.get("rarity", "common"))
		var ch := str(c.data.get("character", "any"))
		if r in ["basic", "special"]:
			continue
		if ch != "any" and ch != character_id:
			continue
		out.append(c)
	return out


func _check_references() -> void:
	for ch in characters.values():
		for cid in ch.get("starting_deck", []):
			if not cards.has(str(cid)):
				errors.append("personaje %s: carta inicial desconocida '%s'" % [ch["id"], cid])
	for a in acts:
		for lv in a.get("levels", []):
			for eid in lv.get("enemies", []):
				if not enemies.has(str(eid)):
					errors.append("acto %s, nivel %s: enemigo desconocido '%s'" % [a["id"], lv.get("id", "?"), eid])
			if not ResourceLoader.exists(str(lv.get("background", ""))):
				warnings.append("acto %s, nivel %s: fondo no encontrado %s" % [a["id"], lv.get("id", "?"), lv.get("background", "")])


func _read_dir(dir: String) -> Array:
	var out := []
	for p in _list_json(dir):
		var d = _read_json(p)
		if d is Dictionary and not d.is_empty():
			out.append(d)
	return out


func _list_json(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	var files := DirAccess.get_files_at(dir)
	for f in files:
		# En exports, algunos archivos pueden listarse con sufijo .remap/.import
		var name := f.trim_suffix(".remap")
		if name.get_extension() == "json" and not name.begins_with("_"):
			out.append(dir.path_join(name))
	out.sort()
	return out


func _read_json(path: String) -> Variant:
	var txt := FileAccess.get_file_as_string(path)
	if txt == "":
		errors.append("%s: no se pudo leer (%s)" % [path, error_string(FileAccess.get_open_error())])
		return {}
	var j := JSON.new()
	if j.parse(txt) != OK:
		errors.append("%s:%d: JSON inválido: %s" % [path, j.get_error_line(), j.get_error_message()])
		return {}
	return j.data
