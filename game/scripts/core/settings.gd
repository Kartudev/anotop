extends Node
## Autoload "Settings": opciones del jugador y lo que ya ha descubierto, guardado
## en local (user://ajustes.cfg; en el navegador va a IndexedDB).
##   - Números de daño: apagados, discretos, normales o grandes.
##   - Transiciones entre pantallas: normales, rápidas o sin animar (UI.anim_mode).
##   - Fusiones y ultra fusiones conseguidas alguna vez (la guía las marca).

signal changed

const PATH := "user://ajustes.cfg"
const DAMAGE_NUMBERS := ["Apagados", "Discretos", "Normales", "Grandes"]
const NUMBERS_OFF := 0
const NUMBERS_SUBTLE := 1
const NUMBERS_NORMAL := 2
const NUMBERS_BIG := 3
const TRANSITIONS := ["Normales", "Rápidas", "Sin animar"]

var damage_numbers := NUMBERS_NORMAL
var transitions := 0
## id de fusión o ultra -> true
var discovered: Dictionary = {}
## Ruta alternativa (los tests no tocan el archivo del jugador).
var path := PATH


func _ready() -> void:
	load_file()


func load_file() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		_apply()
		return
	damage_numbers = clampi(int(cfg.get_value("opciones", "numeros_de_dano", NUMBERS_NORMAL)), 0, DAMAGE_NUMBERS.size() - 1)
	transitions = clampi(int(cfg.get_value("opciones", "transiciones", 0)), 0, TRANSITIONS.size() - 1)
	discovered.clear()
	for id in cfg.get_value("guia", "conseguidas", PackedStringArray()):
		discovered[str(id)] = true
	_apply()


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("opciones", "numeros_de_dano", damage_numbers)
	cfg.set_value("opciones", "transiciones", transitions)
	cfg.set_value("guia", "conseguidas", PackedStringArray(discovered.keys()))
	cfg.save(path)


func set_damage_numbers(mode: int) -> void:
	damage_numbers = clampi(mode, 0, DAMAGE_NUMBERS.size() - 1)
	save()
	changed.emit()


func set_transitions(mode: int) -> void:
	transitions = clampi(mode, 0, TRANSITIONS.size() - 1)
	_apply()
	save()
	changed.emit()


## Apunta las fusiones y ultras que lleve el jugador. Devuelve si hay alguna nueva.
func discover_from(weapon_defs: Array) -> bool:
	var any := false
	for d in weapon_defs:
		if (d.get("evolved", false) or d.get("ultra", false)) and not discovered.has(str(d["id"])):
			discovered[str(d["id"])] = true
			any = true
	if any:
		save()
	return any


func is_discovered(id: String) -> bool:
	return discovered.has(id)


func _apply() -> void:
	if not is_inside_tree():
		return
	var ui := get_node_or_null("/root/UI")
	if ui:
		ui.anim_mode = transitions
