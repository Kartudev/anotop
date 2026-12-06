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
##   - Logros (data/achievements.json): contadores compactos (sección "logros",
##     clave "progreso": contador -> número; los "max_*" guardan el mejor de una
##     partida, el resto suman) y los ids conseguidos ("hechos"). Cada logro da
##     sus comisiones una sola vez. En partida se comprueban en vivo
##     (check_run) sin guardar los contadores; al acabar, record_run los suma.
##     El logro de cada arma abre su limit break (mastered_weapons).
## Reembolsar devuelve todo lo gastado y deja las mejoras a cero.

signal changed
## Se ha conseguido un logro (su definición de GameData.achievement_list()).
signal achieved(def: Dictionary)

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
## Logros: contador -> valor (lo guardado) y id -> true (conseguidos).
var ach_stats: Dictionary = {}
var ach_done: Dictionary = {}
## Logros conseguidos en la partida en curso (o la última), en orden.
var run_achieved: Array = []
## Contadores proyectados con la partida en curso (vacío fuera de partida).
var _live: Dictionary = {}
## Tests antiguos de la tienda: sin logros, para contar comisiones exactas.
var achievements_on := true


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
	ach_stats.clear()
	ach_done.clear()
	_live.clear()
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
	var st: Dictionary = cfg.get_value("logros", "progreso", {})
	for k in st:
		if int(st[k]) > 0:
			ach_stats[str(k)] = int(st[k])
	for id in cfg.get_value("logros", "hechos", PackedStringArray()):
		ach_done[str(id)] = true


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("cartera", "comisiones", commissions)
	cfg.set_value("cartera", "ganadas", earned_total)
	cfg.set_value("cartera", "partidas", runs)
	cfg.set_value("mejoras", "compras", levels)
	cfg.set_value("mapas", "ganados", won)
	cfg.set_value("modos", "elegidos", modes)
	cfg.set_value("logros", "progreso", ach_stats)
	cfg.set_value("logros", "hechos", PackedStringArray(ach_done.keys()))
	cfg.save(path)


## Compras de la mejora `id` (sin pasar de su máximo, ver GameData.meta_level).
func level(id: String) -> int:
	return _db().meta_level(id, levels)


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
	var p := price(id)
	commissions -= p
	levels[id] = level(id) + 1
	ach_stats["spent"] = int(ach_stats.get("spent", 0)) + p
	_award(ach_stats)
	save()
	changed.emit()
	return true


## Comisiones gastadas en total (lo que devolvería reembolsar).
func spent() -> int:
	return _db().meta_spent(levels)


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
	ach_stats = merge_stats(ach_stats, run_stats(result))
	_live.clear()
	_award(ach_stats)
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
	ach_stats.clear()
	ach_done.clear()
	_live.clear()
	run_achieved.clear()
	save()
	changed.emit()


# ---------------------------------------------------------------------------
# Logros
# ---------------------------------------------------------------------------

## Contadores que suma una partida (World.result(), más "abandoned"): ver
## GameData.ACH_STATS y data/README.md, «Logros».
func run_stats(result: Dictionary) -> Dictionary:
	var db := _db()
	var ch := str(result.get("character", ""))
	var st := str(result.get("stage", ""))
	var k := int(result.get("kills", 0))
	var t := int(result.get("time", 0.0))
	var out := {"runs": 1, "kills": k, "max_kills_run": k, "bosses": int(result.get("boss_kills", 0)),
		"fusions": int(result.get("fusions", 0)), "ultras": int(result.get("ultras", 0)),
		"max_level": int(result.get("level", 0)), "earned": int(result.get("commissions", 0)),
		"revivals": int(result.get("revivals", 0))}
	if ch != "":
		out["runs:" + ch] = 1
		out["kills:" + ch] = k
		out["max_survive:" + ch] = t
	var by: Dictionary = result.get("kills_by", {})
	for id in by:
		out["kills_w:" + str(id)] = int(by[id])
	var pk: Dictionary = result.get("pickups", {})
	for id in pk:
		out["pick:" + str(id)] = int(pk[id])
	var lb := 0
	for e in result.get("limit", []):
		lb += int(e[1])
	out["max_lb"] = lb
	if result.get("endless", false):
		out["max_endless"] = t
	if result.get("victory", false):
		out["wins"] = 1
		if st != "":
			out["win:" + st] = 1
			if ch != "":
				out["win:%s:%s" % [st, ch]] = 1
			if result.get("limit_break", false):
				out["win_lb:" + st] = 1
			var removed := int(result.get("slots_removed", 0))
			if removed > 0:
				out["win_slots:" + st] = 1
				if removed >= db.max_slots_removed():
					out["win_slots_max:" + st] = 1
		if int(pk.get("cafe", 0)) == 0 and int(pk.get("tortilla", 0)) == 0:
			out["win_no_heal"] = 1
		if int(pk.get("urna", 0)) == 0:
			out["win_no_urna"] = 1
		if result.has("weapons") and result["weapons"].size() <= 2:
			out["win_few_weapons"] = 1
	elif result.get("abandoned", false):
		out["abandons"] = 1
	else:
		out["losses"] = 1
	for key in out.keys():
		if int(out[key]) <= 0:
			out.erase(key)
	return out


## Suma los contadores de `b` a los de `a` (los "max_*" se quedan con el mayor).
static func merge_stats(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate()
	for k in b:
		if str(k).begins_with("max_"):
			out[k] = maxi(int(out.get(k, 0)), int(b[k]))
		else:
			out[k] = int(out.get(k, 0)) + int(b[k])
	return out


## Valor actual de un contador (con la partida en curso, si la hay).
func stat(key: String) -> int:
	if key == "achievements":
		return ach_done.size()
	if key == "masteries":
		return mastered_weapons().size()
	return int((_live if not _live.is_empty() else ach_stats).get(key, 0))


## Progreso de un logro, sin pasar de su meta.
func ach_progress(def: Dictionary) -> int:
	return mini(stat(str(def.get("stat", ""))), int(def.get("goal", 1)))


func ach_is_done(id: String) -> bool:
	return ach_done.has(id)


## Logro del arma `weapon_id` (bajas): conseguido.
func weapon_mastered(weapon_id: String) -> bool:
	return ach_done.has(GameData.weapon_achievement_id(weapon_id))


## Armas cuyo logro especial ya tiene el jugador (las que pasan del máximo con
## el limit break).
func mastered_weapons() -> Array:
	var out: Array = []
	for id in _db().weapons:
		if weapon_mastered(id):
			out.append(id)
	return out


## Al empezar una partida.
func begin_run() -> void:
	run_achieved.clear()
	_live.clear()


## Comprueba los logros en mitad de la partida (`result` = World.result()):
## los conseguidos se apuntan y pagan ya (y se guardan), pero los contadores no
## se guardan hasta record_run. Devuelve los nuevos.
func check_run(result: Dictionary) -> Array:
	if not achievements_on:
		return []
	_live = merge_stats(ach_stats, run_stats(result))
	# a media partida no ha caído ni abandonado: no contar derrotas aún
	_live["losses"] = int(ach_stats.get("losses", 0))
	_live["abandons"] = int(ach_stats.get("abandons", 0))
	return _award(_live)


## Marca y paga los logros que `stats_now` ya cumple. Los de «N logros» y
## «N armas» se miran otra vez tras cada tanda (uno puede abrir otro).
func _award(stats_now: Dictionary) -> Array:
	var got: Array = []
	if not achievements_on:
		return got
	var db := _db()
	var reward := db.achievement_reward()
	var again := true
	while again:
		again = false
		for a in db.achievement_list():
			var id := str(a["id"])
			if ach_done.has(id):
				continue
			var key := str(a["stat"])
			var v := ach_done.size() if key == "achievements" else (mastered_weapons().size() if key == "masteries" else int(stats_now.get(key, 0)))
			if v >= int(a["goal"]):
				ach_done[id] = true
				commissions += reward
				earned_total += reward
				run_achieved.append(id)
				got.append(a)
				again = true
	if not got.is_empty():
		save()
		for a in got:
			achieved.emit(a)
		changed.emit()
	return got
