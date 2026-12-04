extends Node
## Autoload "Meta": la meta-progresión del jugador, guardada en local
## (user://progreso.cfg; en el navegador va a IndexedDB, como las opciones):
##   - Comisiones: la moneda que sueltan los jefes. Se suman al acabar cada
##     partida (ganes, pierdas o abandones).
##   - Mejoras permanentes compradas en la tienda (id -> compras). Precio y
##     efecto en data/meta.json (GameData.meta_price / apply_meta).
##   - Mapas ganados (id de fase -> victorias): desbloquean el siguiente
##     (data/stages/<fase>.json, "unlock").
## Reembolsar devuelve todo lo gastado y deja las mejoras a cero.

signal changed

const PATH := "user://progreso.cfg"

var commissions := 0
## id de mejora -> compras
var levels: Dictionary = {}
## id de fase -> victorias
var won: Dictionary = {}
## Totales para la tienda y el fin de partida.
var earned_total := 0
var runs := 0
## Ruta alternativa (los tests no tocan el archivo del jugador).
var path := PATH
## Atajo de desarrollo (--unlock / ?unlock): todos los mapas abiertos, sin guardarlo.
var dev_unlock_all := false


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


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("cartera", "comisiones", commissions)
	cfg.set_value("cartera", "ganadas", earned_total)
	cfg.set_value("cartera", "partidas", runs)
	cfg.set_value("mejoras", "compras", levels)
	cfg.set_value("mapas", "ganados", won)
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


func has_won(stage_id: String) -> bool:
	return int(won.get(stage_id, 0)) > 0


## Apunta una partida acabada (World.result()): suma sus comisiones y, si se ha
## ganado, la victoria en ese mapa. Devuelve las fases que acaba de desbloquear.
func record_run(result: Dictionary) -> Array:
	var db := _db()
	var before := {}
	for id in db.stages:
		before[id] = db.stage_unlocked(id, won)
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
	return opened


## Borra todo el progreso (comisiones, mejoras y mapas).
func reset_all() -> void:
	commissions = 0
	earned_total = 0
	runs = 0
	levels.clear()
	won.clear()
	save()
	changed.emit()
