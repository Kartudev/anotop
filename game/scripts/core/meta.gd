extends Node
## Autoload "Meta": la meta-progresión del jugador, guardada en local
## (user://progreso.cfg; en el navegador va a IndexedDB, como las opciones):
##   - Comisiones: la moneda que sueltan los jefes. Se suman al acabar cada
##     partida (ganes, pierdas o abandones).
##   - Mejoras permanentes compradas en la tienda (id -> compras). Precio y
##     efecto en data/meta.json (GameData.meta_price / apply_meta).
##   - Mapas ganados (id de fase -> victorias): desbloquean el siguiente
##     (data/stages/<fase>.json, "unlock").
##   - Modos de partida (data/meta.json "modes"): limit break, huecos de arma
##     restringidos y modo ilimitado. Se abren ganando el mapa de su "unlock"
##     (se deduce de los mapas ganados, que se guardan) y lo último elegido
##     para cada uno se guarda también (sección "modos").
## Reembolsar devuelve todo lo gastado y deja las mejoras a cero.

signal changed

const PATH := "user://progreso.cfg"

var commissions := 0
## id de mejora -> compras
var levels: Dictionary = {}
## id de fase -> victorias
var won: Dictionary = {}
## Lo elegido para los modos: {"limit_break": bool, "slots": huecos quitados, "endless": bool}.
var modes: Dictionary = {}
## Totales para la tienda y el fin de partida.
var earned_total := 0
var runs := 0
## Ruta alternativa (los tests no tocan el archivo del jugador).
var path := PATH
## Atajo de desarrollo (--unlock / ?unlock): todos los mapas abiertos, sin guardarlo.
var dev_unlock_all := false
## Modos que abrió la última partida apuntada (record_run), para el fin de partida.
var last_modes_opened: Array = []


func _ready() -> void:
	load_file()


## Datos del juego: los del autoload Database o, fuera del árbol (tests), `db`.
var db: GameData


func _db() -> GameData:
	if db != null:
		return db
	var d := get_node_or_null("/root/Database") if is_inside_tree() else null
	if d != null and d.data != null:
		return d.data
	db = GameData.new().load_all()
	return db


func load_file() -> void:
	commissions = 0
	earned_total = 0
	runs = 0
	levels.clear()
	won.clear()
	modes.clear()
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	commissions = maxi(0, int(cfg.get_value("cartera", "comisiones", 0)))
	earned_total = maxi(0, int(cfg.get_value("cartera", "ganadas", 0)))
	runs = maxi(0, int(cfg.get_value("cartera", "partidas", 0)))
	var lv: Dictionary = cfg.get_value("mejoras", "compras", {})
	for k in lv:
		if int(lv[k]) > 0:
			levels[str(k)] = int(lv[k])
	var w: Dictionary = cfg.get_value("mapas", "ganados", {})
	for k in w:
		if int(w[k]) > 0:
			won[str(k)] = int(w[k])
	var md: Dictionary = cfg.get_value("modos", "elegidos", {})
	modes = {"limit_break": bool(md.get("limit_break", false)), "slots": maxi(0, int(md.get("slots", 0))),
		"endless": bool(md.get("endless", false))}


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("cartera", "comisiones", commissions)
	cfg.set_value("cartera", "ganadas", earned_total)
	cfg.set_value("cartera", "partidas", runs)
	cfg.set_value("mejoras", "compras", levels)
	cfg.set_value("mapas", "ganados", won)
	cfg.set_value("modos", "elegidos", modes)
	cfg.save(path)


func level(id: String) -> int:
	return int(levels.get(id, 0))


## Precio de la siguiente compra de la mejora `id` (-1 si ya está al máximo).
func price(id: String) -> int:
	var db := _db()
	if level(id) >= db.meta_max_level(id):
		return -1
	return db.meta_price(level(id))


func can_buy(id: String) -> bool:
	var p := price(id)
	return p > 0 and commissions >= p


## Compra una mejora: gasta su precio y la sube una vez. Devuelve si se ha comprado.
func buy(id: String) -> bool:
	if _db().meta_upgrade(id).is_empty() or not can_buy(id):
		return false
	commissions -= price(id)
	levels[id] = level(id) + 1
	save()
	changed.emit()
	return true


## Comisiones gastadas en total (lo que devolvería reembolsar).
func spent() -> int:
	var db := _db()
	var n := 0
	for id in levels:
		for l in int(levels[id]):
			n += db.meta_price(l)
	return n


## Devuelve todas las comisiones gastadas y deja las mejoras a cero.
func refund_all() -> int:
	var back := spent()
	commissions += back
	levels.clear()
	save()
	changed.emit()
	return back


## Suma comisiones (atajo de desarrollo o premio).
func add_commissions(n: int) -> void:
	commissions = maxi(0, commissions + n)
	earned_total += maxi(0, n)
	save()
	changed.emit()


func is_unlocked(stage_id: String) -> bool:
	return dev_unlock_all or _db().stage_unlocked(stage_id, won)


## ¿Está abierto el modo de partida `id` (limit_break, slots, endless)?
func mode_unlocked(id: String) -> bool:
	return (dev_unlock_all and not _db().mode(id).is_empty()) or _db().mode_unlocked(id, won)


## Elige un modo para las próximas partidas (y lo guarda). Los cerrados no se
## activan; "slots" se limita a los huecos que se pueden quitar.
func set_mode(id: String, value) -> void:
	if id == "slots":
		modes[id] = clampi(int(value), 0, _db().max_slots_removed()) if mode_unlocked(id) else 0
	else:
		modes[id] = bool(value) and mode_unlocked(id)
	save()
	changed.emit()


## Los modos para empezar una partida: lo elegido, solo si está abierto.
func run_modes() -> Dictionary:
	var db := _db()
	return {
		"limit_break": bool(modes.get("limit_break", false)) and mode_unlocked("limit_break"),
		"slots": clampi(int(modes.get("slots", 0)), 0, db.max_slots_removed()) if mode_unlocked("slots") else 0,
		"endless": bool(modes.get("endless", false)) and mode_unlocked("endless"),
	}


## Modos que abre ganar ahora la fase `stage_id` (los que aún no estaban abiertos).
func modes_opened_by(stage_id: String, before: Dictionary) -> Array:
	var out: Array = []
	for id in GameData.MODE_IDS:
		if not bool(before.get(id, false)) and _db().mode_unlocked(id, won) and str(_db().mode(id).get("unlock", "")) == stage_id:
			out.append(id)
	return out


func has_won(stage_id: String) -> bool:
	return int(won.get(stage_id, 0)) > 0


## Apunta una partida acabada (World.result()): suma sus comisiones y, si se ha
## ganado, la victoria en ese mapa. Devuelve las fases que acaba de desbloquear.
func record_run(result: Dictionary) -> Array:
	var db := _db()
	var before := {}
	for id in db.stages:
		before[id] = db.stage_unlocked(id, won)
	var modes_before := {}
	for id in GameData.MODE_IDS:
		modes_before[id] = db.mode_unlocked(id, won)
	var got := maxi(0, int(result.get("commissions", 0)))
	commissions += got
	earned_total += got
	runs += 1
	var st := str(result.get("stage", ""))
	if result.get("victory", false) and st != "":
		won[st] = int(won.get(st, 0)) + 1
	save()
	changed.emit()
	var opened: Array = []
	for s in db.stage_list():
		var id := str(s["id"])
		if not before[id] and db.stage_unlocked(id, won):
			opened.append(id)
	last_modes_opened = modes_opened_by(st, modes_before)
	return opened


## Borra todo el progreso (comisiones, mejoras y mapas).
func reset_all() -> void:
	commissions = 0
	earned_total = 0
	runs = 0
	levels.clear()
	won.clear()
	modes.clear()
	save()
	changed.emit()
