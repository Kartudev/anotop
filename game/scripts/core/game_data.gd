class_name GameData
extends RefCounted
## Carga y valida todos los datos del juego (JSON, ver data/README.md):
##   res://data/stats.json          estadísticas del jugador (nombre, icono, valor por defecto)
##   res://data/progression.json    curva de nivel, huecos de armas/pasivas, papeletas
##   res://data/characters/*.json   personajes jugables
##   res://data/weapons/*.json      armas (tipo de disparo + niveles)
##   res://data/passives/*.json     mejoras pasivas
##   res://data/enemies/*.json      enemigos
##   res://data/stages/*.json       fases: suelo, decorado, rompibles, oleadas y eventos
##   res://data/pickups/*.json      objetos del mapa (café, folleto, moción, urna...)
##   res://data/meta.json           meta-progresión: comisiones, mejoras permanentes, subida tras jefe
##   res://data/achievements.json   logros (contadores y metas; uno por arma, candidato y mapa)
## Los archivos que empiezan por "_" se ignoran (plantillas, borradores).

const DATA := "res://data"
const WEAPON_KINDS := ["nearest", "facing", "random", "orbit", "aura", "chain", "cone", "puddle", "mine",
	"strike", "nova", "line", "screen", "beam", "turret", "pet", "vortex", "mark", "trail", "decoy", "barrier"]
## Claves de nivel de arma que se suman a "base" (desc es solo texto). Ver data/README.md.
const WEAPON_KEYS := ["fan", "damage", "cooldown", "amount", "speed", "pierce", "duration", "area", "knockback",
	"spread", "radius", "rot_speed", "hit_interval",
	"bounces", "bounce_range", "returns", "heal_on_return", "split", "back", "max_active",
	"permanent", "rings", "slow", "muffle", "range", "jumps", "jump_range", "falloff", "branch", "angle",
	"tick", "trigger", "child", "delay", "ring_delay", "shield", "burst",
	"aim", "wall", "wall_gap", "crash", "crash_radius", "crash_damage", "bombs", "slow_time",
	"homing", "fork", "pause", "explode", "grow", "walls", "spiral", "kill_bonus", "kill_cap",
	"leech", "repel", "alternate", "storm", "cluster", "derail", "persist", "remote", "grid",
	"expand", "swing", "width", "rate", "heal", "contagion", "pull", "reflect", "gap", "cars", "lay", "wake", "star", "hive",
	"charm", "ram", "chase", "enter", "late_chance", "late", "late_big_chance", "late_big"]

## REGLA: no hay dos armas con la misma mecánica. La mecánica de un arma es su
## "kind" más los interruptores de comportamiento de MECHANIC_FLAGS que lleva
## activos (distintos de 0) a su nivel máximo. Los números (daño, recarga,
## cantidad, velocidad, radio, área, atraviesa, duración...), los estados
## secundarios (slow, muffle) y lo visual (sprite, colors, style) NO cuentan:
## dos armas que solo se diferencian en eso son la misma mecánica (un re-skin).
## Ver mechanic_signature() y la validación.
const PROJECTILE_FLAGS := ["bounces", "returns", "heal_on_return", "split", "homing", "fork", "pause",
	"explode", "grow", "walls"]
const MECHANIC_FLAGS := {
	"nearest": PROJECTILE_FLAGS + ["charm"],
	"facing": PROJECTILE_FLAGS + ["back"],
	"random": PROJECTILE_FLAGS + ["spiral"],
	"orbit": ["permanent", "rings", "expand"],
	"aura": ["leech", "repel"],
	"chain": ["branch", "storm"],
	"cone": ["full", "alternate"],
	"puddle": [],
	"mine": ["child", "persist"],
	"strike": ["cluster"],
	"nova": ["shield", "remote"],
	"line": ["cars", "crash", "aim", "wall", "bombs", "derail", "wake", "chase"],
	"screen": ["grid"],
	"beam": ["aim", "swing"],
	"turret": PROJECTILE_FLAGS + ["heal"],
	"pet": ["hive"],
	"vortex": ["explode", "star"],
	"mark": ["contagion"],
	"trail": [],
	"decoy": ["explode"],
	"barrier": ["reflect"],
}
## Interruptores que valen para cualquier kind.
const ANY_FLAGS := ["kill_bonus"]

## Efectos de los objetos del mapa (data/pickups). Ver data/README.md.
const PICKUP_EFFECTS := ["heal", "votes", "level", "magnet", "nuke", "freeze", "invuln", "chest",
	"buff", "stat", "blast", "repel", "rain", "commission"]
## Grupos de "affinity" de un personaje (sinergias: pesos de aparición).
const AFFINITY_GROUPS := ["weapons", "passives", "pickups"]
## Efectos de la tienda que no son una estadística (meta.upgrades[].effect).
const META_EFFECTS := ["rerolls"]
## Claves de la subida de dificultad tras cada jefe (meta.boss_spike o la de la fase).
const SPIKE_KEYS := ["hp", "damage", "density", "speed"]

var stats: Dictionary = {}
var progression: Dictionary = {}
var characters: Dictionary = {}
var weapons: Dictionary = {}
var passives: Dictionary = {}
var enemies: Dictionary = {}
var stages: Dictionary = {}
var pickups: Dictionary = {}
var meta: Dictionary = {}
var achievements: Dictionary = {}
var _ach_list: Array = []
var errors: PackedStringArray = []
var warnings: PackedStringArray = []


func load_all() -> GameData:
	errors.clear()
	warnings.clear()
	stats = _read_json(DATA + "/stats.json")
	stats.erase("_doc")
	progression = _read_json(DATA + "/progression.json")
	characters = _read_dir_by_id(DATA + "/characters")
	weapons = _read_dir_by_id(DATA + "/weapons")
	passives = _read_dir_by_id(DATA + "/passives")
	enemies = _read_dir_by_id(DATA + "/enemies")
	stages = _read_dir_by_id(DATA + "/stages")
	pickups = _read_dir_by_id(DATA + "/pickups")
	meta = _read_json(DATA + "/meta.json")
	meta.erase("_doc")
	achievements = _read_json(DATA + "/achievements.json")
	achievements.erase("_doc")
	_ach_list = _build_achievements()
	_validate()
	for w in warnings:
		push_warning("[GameData] " + w)
	for e in errors:
		push_error("[GameData] " + e)
	return self


func character_list() -> Array:
	return _ordered(characters)


func stage_list() -> Array:
	return _ordered(stages)


func pickup_list() -> Array:
	return _ordered(pickups)


## Arma común (de todos): sin "owner". Las fusiones de dos comunes también lo son.
static func is_common(w: Dictionary) -> bool:
	return str(w.get("owner", "")) == ""


## Mecánica de un arma: "kind" + interruptores activos a su nivel máximo, p. ej.
## "nearest+bounces" o "line+aim+wall". Es lo que no puede repetirse entre armas.
## "rings" cuenta desde 2 y "angle" >= 360 cuenta como "full" (círculo completo).
static func mechanic_signature(w: Dictionary) -> String:
	var kind := str(w.get("kind", ""))
	var v := {}
	var base: Dictionary = w.get("base", {})
	for k in base:
		v[k] = float(base[k])
	for lv in w.get("levels", []):
		for k in lv:
			if k != "desc":
				v[k] = float(v.get(k, 0.0)) + float(lv[k])
	var flags: Array = []
	for f in MECHANIC_FLAGS.get(kind, []) + ANY_FLAGS:
		var on := false
		match f:
			"full":
				on = float(v.get("angle", 0.0)) >= 360.0
			"rings":
				on = float(v.get("rings", 0.0)) >= 2.0
			"branch":
				on = float(v.get("branch", 0.0)) >= 2.0
			_:
				on = absf(float(v.get(f, 0.0))) > 0.0001
		if on:
			flags.append(f)
	flags.sort()
	return "+".join([kind] + flags)


## Armas ESPECÍFICAS de un personaje ("owner" = su id), sin fusiones ni ultra,
## en orden ("order"). Son las que cuentan para su ultra fusión.
func own_weapons(character_id: String) -> Array:
	var out: Array = []
	for w in _ordered(weapons):
		if w.get("evolved", false) or w.get("ultra", false):
			continue
		if str(w.get("owner", "")) == character_id:
			out.append(str(w["id"]))
	return out


## Armas comunes (sin "owner", sin fusiones ni ultra), en orden: le pueden salir
## a cualquier personaje.
func common_weapons() -> Array:
	var out: Array = []
	for w in _ordered(weapons):
		if is_common(w) and not w.get("evolved", false) and not w.get("ultra", false):
			out.append(str(w["id"]))
	return out


## Arsenal de un personaje: todo lo que le puede salir al subir de nivel, sus
## armas específicas y después las comunes (sin fusiones ni ultra). Para
## separarlas, is_common() o own_weapons() / common_weapons().
func arsenal(character_id: String) -> Array:
	return own_weapons(character_id) + common_weapons()


## Fusiones (armas "evolved") que puede conseguir un personaje: las suyas y las comunes.
func fusions_for(character_id: String) -> Array:
	var out: Array = []
	for w in _ordered(weapons):
		if w.get("evolved", false) and (is_common(w) or str(w.get("owner", "")) == character_id):
			out.append(str(w["id"]))
	return out


## Cuántas armas específicas al nivel máximo (o ya fusionadas) pide la ultra del
## personaje: su "requires", o todo su arsenal si no lo lleva.
func ultra_requires(character_id: String) -> int:
	for w in weapons.values():
		if w.get("ultra", false) and str(w.get("owner", "")) == character_id:
			return int(w.get("requires", own_weapons(character_id).size()))
	return 0


## Estadísticas iniciales de un personaje: valores por defecto + los suyos.
func base_stats(character_id: String) -> Dictionary:
	var out := {}
	for k in stats:
		out[k] = float(stats[k].get("default", 0))
	var own: Dictionary = characters.get(character_id, {}).get("stats", {})
	for k in own:
		out[k] = float(own[k])
	return out


# ---------------------------------------------------------------------------
# Meta-progresión (data/meta.json): tienda de mejoras permanentes, mapas y
# subida de dificultad tras cada jefe. El estado del jugador (comisiones,
# compras, mapas ganados) lo guarda el autoload Meta.
# ---------------------------------------------------------------------------

## Mejoras permanentes de la tienda, en orden.
func meta_upgrades() -> Array:
	return meta.get("upgrades", [])


func meta_upgrade(id: String) -> Dictionary:
	for u in meta_upgrades():
		if str(u["id"]) == id:
			return u
	return {}


## Compras como mucho de una mejora permanente (la suya o meta.max_level).
func meta_max_level(id: String) -> int:
	return int(meta_upgrade(id).get("max_level", meta.get("max_level", 8)))


## Compras que cuentan de la mejora `id` con `levels` (id -> compras): entre 0 y
## su máximo. Un guardado viejo o manipulado (p. ej. de la nube) no puede pasar
## del tope; una mejora que esta versión no conoce cuenta con meta.max_level.
func meta_level(id: String, levels: Dictionary) -> int:
	var v: Variant = levels.get(id, 0)
	if not (v is int or v is float):
		return 0
	return clampi(int(v), 0, meta_max_level(id))


## Precio de la siguiente compra de una mejora que ya tiene `level` compras:
## price_base * price_factor^level (1, 2, 4, 8...).
func meta_price(level: int) -> int:
	return int(meta.get("price_base", 1)) * int(pow(float(meta.get("price_factor", 2)), level))


## Comisiones gastadas en `levels` (id -> compras), cada mejora hasta su tope:
## lo que devolvería reembolsarlo todo (Meta.spent, CloudSave.spent).
func meta_spent(levels: Dictionary) -> int:
	var n := 0
	for id in levels:
		for l in meta_level(str(id), levels):
			n += meta_price(l)
	return n


## Multiplicador de una mejora con `level` compras: 1 + bonus * level (+5 % por compra).
func meta_mult(level: int) -> float:
	return 1.0 + float(meta.get("bonus", 0.05)) * maxi(0, level)


## Lo que suma una mejora "add" con `level` compras (0 si es de porcentaje).
func meta_add(u: Dictionary, level: int) -> float:
	return float(u.get("add", 0.0)) * maxi(0, level)


## Factor total de la tienda sobre la estadística `stat` (1 sin compras; <1 en la
## recarga). Las mejoras "add" no multiplican: no cuentan aquí (ver meta_bonus).
func meta_factor(stat: String, levels: Dictionary) -> float:
	var f := 1.0
	for u in meta_upgrades():
		var lv := meta_level(str(u["id"]), levels)
		if lv > 0 and str(u.get("stat", "")) == stat and not u.has("add"):
			f = f / meta_mult(lv) if u.get("invert", false) else f * meta_mult(lv)
	return f


## Aplica a `stats` las mejoras permanentes compradas (`levels`: id -> compras).
## Multiplica la estadística (o la divide si "invert", p. ej. la recarga); las
## de "add" le suman una cantidad fija por compra (blindaje +1, regeneración
## +0,1...). Las de "effect" (re-rolls) no tocan estadísticas.
func apply_meta(stats_in: Dictionary, levels: Dictionary) -> Dictionary:
	for u in meta_upgrades():
		var lv := meta_level(str(u["id"]), levels)
		var k := str(u.get("stat", ""))
		if lv <= 0 or not stats_in.has(k):
			continue
		if u.has("add"):
			stats_in[k] = float(stats_in[k]) + meta_add(u, lv)
			continue
		var m := meta_mult(lv)
		stats_in[k] = float(stats_in[k]) / m if u.get("invert", false) else float(stats_in[k]) * m
	return stats_in


## Re-rolls con los que empieza una partida: progression.rerolls más lo que
## den las mejoras de "effect": "rerolls" compradas.
func meta_rerolls(levels: Dictionary) -> int:
	var n := int(progression.get("rerolls", 3))
	for u in meta_upgrades():
		if str(u.get("effect", "")) == "rerolls":
			n += int(meta_add(u, meta_level(str(u["id"]), levels)))
	return maxi(0, n)


## Grupos de la tienda (meta.groups), en orden: [{id, name, description}].
func meta_groups() -> Array:
	return meta.get("groups", [])


## Mejoras del grupo `group_id`, en el orden de meta.upgrades.
func meta_upgrades_in(group_id: String) -> Array:
	return meta_upgrades().filter(func(u): return str(u.get("group", "")) == group_id)


## Icono de una mejora: el suyo ("icon") o el de su estadística.
func meta_icon(u: Dictionary) -> String:
	if u.has("icon"):
		return str(u["icon"])
	return str(stats.get(str(u.get("stat", "")), {}).get("icon", ""))


## Texto de lo que da una mejora con `lv` compras: "+20 %", "x1,25 más
## rápido" (invert), "+2" (add, con el formato de su estadística) o "+2 re-rolls".
func meta_effect_text(u: Dictionary, lv: int) -> String:
	if str(u.get("effect", "")) == "rerolls":
		var n := int(meta_add(u, lv))
		return "+%d %s" % [n, "re-roll" if n == 1 else "re-rolls"]
	if u.has("add"):
		return format_stat(str(u["stat"]), meta_add(u, lv), true)
	var m := meta_mult(lv)
	if u.get("invert", false):
		return "x%s más rápido" % ("%.2f" % m).rstrip("0").rstrip(".").replace(".", ",")
	return "+%d %%" % int(round((m - 1.0) * 100.0))


## ¿Se puede jugar la fase? Sí si no pide nada ("unlock" vacío) o si ya se ha
## ganado la fase que pide (`won`: id de fase -> victorias).
func stage_unlocked(stage_id: String, won: Dictionary) -> bool:
	var need := str(stages.get(stage_id, {}).get("unlock", ""))
	return need == "" or int(won.get(need, 0)) > 0


## Modos de partida (meta.modes): limit_break, slots, endless. Cada uno se abre
## ganando la fase de su "unlock" y se elige antes de jugar (Meta.run_modes).
const MODE_IDS := ["limit_break", "slots", "endless"]


func mode(id: String) -> Dictionary:
	return meta.get("modes", {}).get(id, {})


## ¿Está abierto el modo `id` con estas victorias (`won`: id de fase -> victorias)?
func mode_unlocked(id: String, won: Dictionary) -> bool:
	var m := mode(id)
	if m.is_empty():
		return false
	var need := str(m.get("unlock", ""))
	return need == "" or int(won.get(need, 0)) > 0


## Opciones de mejora del limit break (daño, cadencia, área, disparos).
func limit_options() -> Array:
	return mode("limit_break").get("options", [])


## Las opciones del limit break que tienen sentido para el arma `def`: la
## estadística (o una de "also") está en sus valores base; el daño, si pega.
func limit_options_for(def: Dictionary) -> Array:
	var base: Dictionary = def.get("base", {})
	var out: Array = []
	for o in limit_options():
		var k := str(o.get("stat", o.get("id", "")))
		var ok := base.has(k)
		for a in o.get("also", []):
			ok = ok or base.has(str(a))
		if k == "damage":
			ok = float(base.get("damage", 0.0)) > 0.0
		if ok:
			out.append(o)
	return out


## Huecos de arma de la partida quitando `removed` (modo slots), nunca menos de
## min_slots (el del arma inicial).
func weapon_slots(removed: int) -> int:
	var mx := int(progression.get("max_weapons", 4))
	return clampi(mx - maxi(0, removed), mini(mx, maxi(1, int(mode("slots").get("min_slots", 1)))), mx)


## Cuántos huecos de arma se pueden quitar como mucho.
func max_slots_removed() -> int:
	return int(progression.get("max_weapons", 4)) - weapon_slots(999)


## Subida de dificultad por cada jefe tumbado: la de la fase o meta.boss_spike.
func boss_spike(stage_id: String) -> Dictionary:
	return stages.get(stage_id, {}).get("boss_spike", meta.get("boss_spike", {}))


## Votos necesarios para pasar del nivel `level` al siguiente.
func xp_for_level(level: int) -> int:
	var l := float(level - 1)
	return int(round(float(progression.get("xp_first", 5)) + float(progression.get("xp_step", 7)) * l
		+ float(progression.get("xp_quad", 0.0)) * l * l))


func weapon_max_level(id: String) -> int:
	return weapons.get(id, {}).get("levels", []).size() + 1


func passive_max_level(id: String) -> int:
	return int(passives.get(id, {}).get("max_level", 1))


## Texto corto de un valor de estadística ("+10 %", "+20", "0,25").
func format_stat(stat: String, v: float, signed := false) -> String:
	var fmt := str(stats.get(stat, {}).get("format", "dec"))
	var s := ""
	match fmt:
		"pct":
			s = "%d %%" % int(round(v * 100.0))
		"int":
			s = str(int(round(v)))
		_:
			s = ("%.2f" % v).rstrip("0").rstrip(".").replace(".", ",")
	if signed and v > 0:
		s = "+" + s
	return s


func _ordered(d: Dictionary) -> Array:
	var arr: Array = d.values()
	arr.sort_custom(func(a, b):
		var oa := int(a.get("order", 999))
		var ob := int(b.get("order", 999))
		return oa < ob if oa != ob else str(a["id"]) < str(b["id"]))
	return arr


func _sorted_keys(d: Dictionary) -> Array:
	var keys: Array = d.keys()
	keys.sort()
	return keys


# ---------------------------------------------------------------------------
# Validación: los errores impiden jugar con ese dato; los avisos no.
# ---------------------------------------------------------------------------

func _validate() -> void:
	for k in ["xp_first", "xp_step", "choices", "max_weapons", "max_passives", "gem_tiers"]:
		if not progression.has(k):
			errors.append("progression.json: falta '%s'" % k)
	for t in progression.get("gem_tiers", []):
		_check_res("progression.json gem_tiers", str(t.get("sprite", "")))
	for id in characters:
		var c: Dictionary = characters[id]
		if weapons.get(str(c.get("start_weapon", "")), {}).get("evolved", false):
			errors.append("personaje %s: no puede empezar con un arma fusionada" % id)
		var where := "personaje %s" % id
		_need(c, ["name", "portrait", "sprite", "start_weapon"], where)
		if not weapons.has(str(c.get("start_weapon", ""))):
			errors.append("%s: arma inicial desconocida '%s'" % [where, c.get("start_weapon", "")])
		elif str(weapons[str(c["start_weapon"])].get("owner", "")) != id:
			errors.append("%s: el arma inicial '%s' no es suya (debe llevar \"owner\": \"%s\")" % [where, c["start_weapon"], id])
		var need := ultra_requires(id)
		if need > int(progression.get("max_weapons", 4)) or need > own_weapons(id).size():
			errors.append("%s: su ultra pide %d armas específicas al máximo, pero tiene %d y caben %d (progression.max_weapons)" % [
				where, need, own_weapons(id).size(), int(progression.get("max_weapons", 4))])
		for s in c.get("stats", {}):
			if not stats.has(s):
				errors.append("%s: estadística desconocida '%s'" % [where, s])
		_validate_affinity(id, c)
		_check_res(where, str(c.get("portrait", "")))
		_check_res(where, str(c.get("sprite", "")))
	for id in weapons:
		var w: Dictionary = weapons[id]
		var where := "arma %s" % id
		_need(w, ["name", "description", "kind", "base", "levels"], where)
		if not str(w.get("kind", "")) in WEAPON_KINDS:
			errors.append("%s: kind '%s' no es uno de %s" % [where, w.get("kind", ""), WEAPON_KINDS])
		for k in w.get("base", {}):
			if not k in WEAPON_KEYS:
				warnings.append("%s: clave de base desconocida '%s'" % [where, k])
		for lv in w.get("levels", []):
			for k in lv:
				if k != "desc" and not k in WEAPON_KEYS:
					errors.append("%s: clave de nivel desconocida '%s'" % [where, k])
		_check_res(where, str(w.get("sprite", "")))
		_check_res(where, str(w.get("icon", "")))
		if w.has("car_sprite"):
			_check_res(where, str(w["car_sprite"]))
		if float(w.get("base", {}).get("cars", 0)) > 0.0 and str(w.get("kind", "")) != "line":
			errors.append("%s: 'cars' (trenes con vagones) solo vale para kind 'line'" % where)
		var owner := str(w.get("owner", ""))
		if owner != "" and not characters.has(owner):
			errors.append("%s: owner '%s' no es un personaje" % [where, owner])
		if w.get("evolved", false) or w.get("ultra", false):
			if not w.get("levels", []).is_empty():
				errors.append("%s: una fusión o ultra no tiene niveles ('levels' vacío)" % where)
		if w.get("ultra", false):
			if owner == "":
				errors.append("%s: una ultra fusión necesita 'owner'" % where)
			if w.get("evolved", false) or w.has("evolution"):
				errors.append("%s: una ultra fusión no es fusión ni se fusiona" % where)
			if w.has("requires") and int(w["requires"]) < 1:
				errors.append("%s: 'requires' debe ser 1 o más" % where)
		elif w.has("requires"):
			errors.append("%s: 'requires' solo vale en una ultra fusión" % where)
		var evo: Dictionary = w.get("evolution", {})
		if not evo.is_empty():
			var into := str(evo.get("into", ""))
			if not evo.has("passive") and not evo.has("with"):
				errors.append("%s: la fusión necesita 'with' (arma) o 'passive'" % where)
			if evo.has("passive") and not passives.has(str(evo["passive"])):
				errors.append("%s: fusión con pasiva desconocida '%s'" % [where, evo["passive"]])
			if evo.has("with"):
				var mate := str(evo["with"])
				if not weapons.has(mate) or mate == id:
					errors.append("%s: fusión con arma desconocida '%s'" % [where, mate])
				elif weapons[mate].get("evolved", false) or weapons[mate].get("ultra", false):
					errors.append("%s: la compañera de fusión '%s' no puede ser una fusión" % [where, mate])
				elif str(weapons[mate].get("owner", "")) != owner:
					errors.append("%s: la compañera de fusión '%s' es de otro personaje (o común/específica mezcladas)" % [where, mate])
			if not weapons.has(into):
				errors.append("%s: fusión en arma desconocida '%s'" % [where, into])
			elif not weapons[into].get("evolved", false):
				errors.append("%s: la fusión '%s' debe llevar \"evolved\": true" % [where, into])
			elif str(weapons[into].get("owner", "")) != owner:
				errors.append("%s: la fusión '%s' es de otro personaje (o común/específica mezcladas)" % [where, into])
	# una mecánica, un arma (ver MECHANIC_FLAGS)
	var sigs := {}
	for id in _sorted_keys(weapons):
		var sig := mechanic_signature(weapons[id])
		if sigs.has(sig):
			errors.append("arma %s: misma mecánica (%s) que '%s'. Cada arma debe hacer algo distinto: cambia su kind o sus interruptores de comportamiento, no solo los números" % [id, sig, sigs[sig]])
		else:
			sigs[sig] = id
	var targets := {}
	for id in weapons:
		var into := str(weapons[id].get("evolution", {}).get("into", ""))
		if into != "":
			if targets.has(into):
				errors.append("arma %s: la fusión '%s' ya sale de '%s'" % [id, into, targets[into]])
			targets[into] = id
	for id in weapons:
		if weapons[id].get("evolved", false) and not targets.has(id):
			warnings.append("arma %s: es una fusión pero ningún arma lleva a ella" % id)
	var ultras := {}
	for id in weapons:
		if weapons[id].get("ultra", false):
			var o := str(weapons[id].get("owner", ""))
			if ultras.has(o):
				errors.append("arma %s: el personaje '%s' ya tiene la ultra '%s'" % [id, o, ultras[o]])
			ultras[o] = id
	for id in passives:
		var p: Dictionary = passives[id]
		var where := "pasiva %s" % id
		_need(p, ["name", "description", "icon", "max_level", "per_level"], where)
		for s in p.get("per_level", {}):
			if not stats.has(s):
				errors.append("%s: estadística desconocida '%s'" % [where, s])
		_check_res(where, str(p.get("icon", "")))
	for id in enemies:
		var e: Dictionary = enemies[id]
		var where := "enemigo %s" % id
		_need(e, ["name", "sprite", "hp", "speed", "damage", "radius", "xp"], where)
		_check_res(where, str(e.get("sprite", "")))
	for id in stages:
		var s: Dictionary = stages[id]
		var where := "fase %s" % id
		_need(s, ["name", "duration", "ground", "waves"], where)
		_check_res(where, str(s.get("ground", "")))
		for p in s.get("props", []):
			_check_res(where, str(p.get("sprite", "")))
		for wv in s.get("waves", []):
			if float(wv.get("interval", 0)) <= 0:
				errors.append("%s: oleada con interval <= 0" % where)
			for eid in wv.get("enemies", {}):
				if not enemies.has(eid):
					errors.append("%s: oleada con enemigo desconocido '%s'" % [where, eid])
		for ev in s.get("events", []):
			if not enemies.has(str(ev.get("enemy", ""))):
				errors.append("%s: evento con enemigo desconocido '%s'" % [where, ev.get("enemy", "")])
			if not str(ev.get("pattern", "ring")) in ["ring", "edge"]:
				errors.append("%s: patrón de evento desconocido '%s'" % [where, ev.get("pattern", "")])
		_validate_scaling(s, where)
	if stages.is_empty():
		errors.append("no hay ninguna fase en data/stages/")
	_validate_pickups()
	_validate_meta()
	_validate_achievements()


## Objetos del mapa y todo lo que los suelta (bajas, enemigos, élites, urnas, rompibles).
## Escalado de una fase: curvas [[s, valor], ...] ordenadas, hordas y enjambres.
func _validate_scaling(s: Dictionary, where: String) -> void:
	var sc: Dictionary = s.get("scaling", {})
	for k in sc:
		if k in ["hp", "damage", "speed", "density"]:
			_check_curve(sc[k], "%s: scaling.%s" % [where, k])
		elif k in ["hp_per_level", "max_enemies", "max_enemies_mobile"]:
			if float(sc[k]) < 0.0:
				errors.append("%s: scaling.%s negativo" % [where, k])
		else:
			errors.append("%s: clave de scaling desconocida '%s'" % [where, k])
	if sc.has("max_enemies") and int(sc["max_enemies"]) < 50:
		errors.append("%s: scaling.max_enemies demasiado bajo (mínimo 50)" % where)
	var h: Dictionary = s.get("hordes", {})
	if not h.is_empty():
		if float(h.get("every", 0)) <= float(h.get("duration", 0)):
			errors.append("%s: hordes.every debe ser mayor que hordes.duration" % where)
		if float(h.get("rate", 1)) <= 0.0 or float(h.get("alive_mult", 1)) <= 0.0:
			errors.append("%s: hordes.rate y hordes.alive_mult deben ser positivos" % where)
	var sw: Dictionary = s.get("swarms", {})
	if not sw.is_empty():
		if float(sw.get("every", 0)) <= 0.0:
			errors.append("%s: swarms.every debe ser positivo" % where)
		_check_curve(sw.get("count", []), "%s: swarms.count" % where)
		for eid in sw.get("enemies", {}):
			if not enemies.has(eid):
				errors.append("%s: enjambre con enemigo desconocido '%s'" % [where, eid])


func _check_curve(c, where: String) -> void:
	if not c is Array or c.is_empty():
		errors.append("%s: la curva debe ser una lista de [segundo, valor]" % where)
		return
	var last := -INF
	for p in c:
		if not p is Array or p.size() != 2:
			errors.append("%s: cada punto es [segundo, valor]" % where)
			return
		if float(p[0]) < last:
			errors.append("%s: los segundos deben ir en orden" % where)
			return
		if float(p[1]) < 0.0:
			errors.append("%s: valor negativo" % where)
			return
		last = float(p[0])


## "affinity": {"weapons"|"passives"|"pickups": {id: multiplicador > 0}}. Las
## armas nombradas deben poder salirle (comunes o suyas, no fusiones ni ultras).
func _validate_affinity(id: String, c: Dictionary) -> void:
	var where := "personaje %s affinity" % id
	var aff = c.get("affinity", {})
	if not aff is Dictionary:
		errors.append("%s: debe ser un objeto" % where)
		return
	for g in aff:
		if not g in AFFINITY_GROUPS:
			errors.append("%s: grupo desconocido '%s' (vale %s)" % [where, g, AFFINITY_GROUPS])
			continue
		var src: Dictionary = {"weapons": weapons, "passives": passives, "pickups": pickups}[g]
		for k in aff[g]:
			if not src.has(k):
				errors.append("%s.%s: '%s' no existe" % [where, g, k])
			elif float(aff[g][k]) <= 0.0:
				errors.append("%s.%s: el multiplicador de '%s' debe ser > 0" % [where, g, k])
			elif g == "weapons":
				var w: Dictionary = weapons[k]
				if w.get("evolved", false) or w.get("ultra", false):
					errors.append("%s.weapons: '%s' es una fusión o ultra (nunca sale como arma nueva)" % [where, k])
				elif str(w.get("owner", "")) not in ["", id]:
					errors.append("%s.weapons: '%s' es de otro personaje" % [where, k])


func _validate_pickups() -> void:
	for id in pickups:
		var p: Dictionary = pickups[id]
		var where := "objeto %s" % id
		_need(p, ["name", "description", "sprite", "effect"], where)
		_check_res(where, str(p.get("sprite", "")))
		var eff := str(p.get("effect", ""))
		if not eff in PICKUP_EFFECTS:
			errors.append("%s: effect '%s' no es uno de %s" % [where, eff, PICKUP_EFFECTS])
		if eff in ["heal", "level"] and float(p.get("amount", 0)) <= 0:
			errors.append("%s: '%s' necesita 'amount' > 0" % [where, eff])
		if eff in ["freeze", "invuln"] and float(p.get("duration", 0)) <= 0:
			errors.append("%s: '%s' necesita 'duration' > 0" % [where, eff])
		if eff == "votes" and float(p.get("amount", 0)) <= 0 and float(p.get("pct_next", 0)) <= 0:
			errors.append("%s: 'votes' necesita 'amount' o 'pct_next'" % where)
		if eff in ["buff", "repel"] and float(p.get("duration", 0)) <= 0:
			errors.append("%s: '%s' necesita 'duration' > 0" % [where, eff])
		if eff in ["buff", "stat"]:
			if not stats.has(str(p.get("stat", ""))):
				errors.append("%s: '%s' necesita 'stat' (una de stats.json)" % [where, eff])
			if not p.has("mult") and not p.has("add"):
				errors.append("%s: '%s' necesita 'mult' o 'add'" % [where, eff])
			if eff == "stat" and p.has("mult"):
				errors.append("%s: 'stat' solo admite 'add'" % where)
		if eff in ["blast", "repel", "rain"] and float(p.get("radius", 0)) <= 0:
			errors.append("%s: '%s' necesita 'radius' > 0" % [where, eff])
		if eff == "blast" and float(p.get("damage", 0)) <= 0:
			errors.append("%s: 'blast' necesita 'damage' > 0" % where)
		if eff == "rain" and (int(p.get("count", 0)) <= 0 or int(p.get("value", 0)) <= 0):
			errors.append("%s: 'rain' necesita 'count' y 'value' > 0" % where)
	for d in progression.get("kill_drops", []):
		_check_pickup("progression.json kill_drops", str(d.get("pickup", "")))
	for id in progression.get("elite", {}).get("drops", {}):
		_check_pickup("progression.json elite.drops", id)
	var chest: Dictionary = progression.get("chest", {})
	for r in chest.get("rolls", []):
		if int(r.get("count", 0)) <= 0 or float(r.get("weight", 0)) <= 0:
			errors.append("progression.json chest.rolls: cada tirada necesita 'count' y 'weight' > 0")
	for id in chest.get("fallback", []):
		_check_pickup("progression.json chest.fallback", str(id))
	for id in enemies:
		var e: Dictionary = enemies[id]
		var where := "enemigo %s" % id
		for pid in e.get("drops", {}):
			_check_pickup(where + " drops", pid)
		for d in e.get("drop_table", []):
			if d.has("pickup"):
				_check_pickup(where + " drop_table", str(d["pickup"]))
			elif not d.has("votes"):
				errors.append("%s drop_table: cada entrada lleva 'pickup' o 'votes'" % where)
	for id in stages:
		var br: Dictionary = stages[id].get("breakables", {})
		if br.is_empty():
			continue
		var eid := str(br.get("enemy", ""))
		if not enemies.has(eid):
			errors.append("fase %s: rompible desconocido '%s'" % [id, eid])
		elif not enemies[eid].get("breakable", false):
			errors.append("fase %s: '%s' no tiene \"breakable\": true" % [id, eid])
		if float(br.get("interval", 0)) <= 0:
			errors.append("fase %s: breakables.interval debe ser > 0" % id)


## Meta-progresión: mejoras (estadística conocida, ids únicos), precios, subida
## tras jefe y los campos de mapa de cada fase (unlock, enemy_hp_mult, boss_commissions).
func _validate_meta() -> void:
	if meta.is_empty():
		errors.append("meta.json: falta o está vacío")
		return
	if int(meta.get("price_base", 0)) < 1 or int(meta.get("price_factor", 0)) < 1:
		errors.append("meta.json: price_base y price_factor deben ser 1 o más")
	if float(meta.get("bonus", 0)) <= 0.0:
		errors.append("meta.json: bonus debe ser positivo")
	_check_res("meta.json currency", str(meta.get("currency", {}).get("icon", "")))
	var seen := {}
	for u in meta_upgrades():
		var where := "meta.json mejora %s" % u.get("id", "?")
		_need(u, ["id", "name", "description"], where)
		if seen.has(str(u.get("id", ""))):
			errors.append("%s: id repetido" % where)
		seen[str(u.get("id", ""))] = true
		if u.has("effect"):
			if not str(u["effect"]) in META_EFFECTS:
				errors.append("%s: effect desconocido '%s' (%s)" % [where, u["effect"], ", ".join(META_EFFECTS)])
			if u.has("stat"):
				errors.append("%s: lleva 'effect' y 'stat' a la vez" % where)
			if float(u.get("add", 0)) <= 0.0:
				errors.append("%s: un 'effect' necesita 'add' positivo" % where)
		elif not stats.has(str(u.get("stat", ""))):
			errors.append("%s: estadística desconocida '%s'" % [where, u.get("stat", "")])
		if u.has("add") and float(u["add"]) <= 0.0:
			errors.append("%s: 'add' debe ser positivo" % where)
		if u.has("add") and u.get("invert", false):
			errors.append("%s: 'add' e 'invert' no van juntos" % where)
		var groups := meta_groups()
		if not groups.is_empty() and not groups.any(func(g): return str(g.get("id", "")) == str(u.get("group", ""))):
			errors.append("%s: grupo desconocido '%s'" % [where, u.get("group", "")])
		if meta_icon(u) != "":
			_check_res(where + " icon", meta_icon(u))
		if meta_max_level(str(u.get("id", ""))) < 1:
			errors.append("%s: max_level debe ser 1 o más" % where)
	_check_spike(meta.get("boss_spike", {}), "meta.json boss_spike")
	for mid in meta.get("modes", {}):
		var where := "meta.json modo %s" % mid
		var m: Dictionary = meta["modes"][mid]
		if not mid in MODE_IDS:
			errors.append("%s: modo desconocido (%s)" % [where, ", ".join(MODE_IDS)])
		_need(m, ["unlock", "name", "description"], where)
		if str(m.get("unlock", "")) != "" and not stages.has(str(m.get("unlock", ""))):
			errors.append("%s: unlock '%s' no es una fase" % [where, m.get("unlock", "")])
	var lb := mode("limit_break")
	if not lb.is_empty():
		if float(lb.get("enemy_hp", 1)) <= 0.0 or float(lb.get("enemy_damage", 1)) <= 0.0:
			errors.append("meta.json limit_break: enemy_hp y enemy_damage deben ser positivos")
		var ids := {}
		for o in limit_options():
			var where := "meta.json limit_break opción %s" % o.get("id", "?")
			_need(o, ["id", "stat", "name", "max", "desc"], where)
			if ids.has(str(o.get("id", ""))):
				errors.append("%s: id repetido" % where)
			ids[str(o.get("id", ""))] = true
			if not (o.has("per") or o.has("add")) or int(o.get("max", 0)) < 1:
				errors.append("%s: necesita per o add y max >= 1" % where)
			if o.has("per") and 1.0 + float(o["per"]) * int(o.get("max", 1)) <= 0.0:
				errors.append("%s: per × max deja el multiplicador en 0 o menos" % where)
	var sl := mode("slots")
	if not sl.is_empty() and float(sl.get("xp_per_slot", 0)) < 0.0:
		errors.append("meta.json slots: xp_per_slot negativo")
	var en := mode("endless")
	if not en.is_empty() and (float(en.get("hp_growth_per_minute", 1)) < 1.0 or float(en.get("event_cycle", 300)) <= 0.0):
		errors.append("meta.json endless: hp_growth_per_minute debe ser >= 1 y event_cycle > 0")
	var has_commission := false
	for p in pickups.values():
		if str(p.get("effect", "")) == "commission":
			has_commission = true
	for id in stages:
		var s: Dictionary = stages[id]
		var where := "fase %s" % id
		var need := str(s.get("unlock", ""))
		if need != "" and (not stages.has(need) or need == id):
			errors.append("%s: unlock '%s' no es otra fase" % [where, need])
		if float(s.get("enemy_hp_mult", 1)) <= 0.0:
			errors.append("%s: enemy_hp_mult debe ser positivo" % where)
		if int(s.get("boss_commissions", 0)) < 0:
			errors.append("%s: boss_commissions negativo" % where)
		if int(s.get("boss_commissions", 0)) > 0 and not has_commission:
			errors.append("%s: suelta comisiones pero no hay objeto con effect 'commission'" % where)
		if s.has("boss_spike"):
			_check_spike(s["boss_spike"], where + " boss_spike")
	# al menos una fase jugable desde el principio y sin ciclos de desbloqueo
	var free := false
	for id in stages:
		if str(stages[id].get("unlock", "")) == "":
			free = true
		var cur := str(id)
		for i in stages.size() + 1:
			cur = str(stages.get(cur, {}).get("unlock", ""))
			if cur == "":
				break
			if cur == id:
				errors.append("fase %s: el desbloqueo hace un ciclo" % id)
				break
	if not stages.is_empty() and not free:
		errors.append("ninguna fase se puede jugar desde el principio (todas llevan 'unlock')")


func _check_spike(sp, where: String) -> void:
	if not sp is Dictionary:
		errors.append("%s: debe ser un objeto" % where)
		return
	for k in sp:
		if k == "announce":
			continue
		if not k in SPIKE_KEYS:
			errors.append("%s: clave desconocida '%s'" % [where, k])
		elif float(sp[k]) <= 0.0:
			errors.append("%s: '%s' debe ser positivo" % [where, k])


func _check_pickup(where: String, id: String) -> void:
	if not pickups.has(id):
		errors.append("%s: objeto desconocido '%s'" % [where, id])


func _need(d: Dictionary, keys: Array, where: String) -> void:
	for k in keys:
		if not d.has(k):
			errors.append("%s: falta '%s'" % [where, k])


func _check_res(where: String, path: String) -> void:
	if path != "" and not ResourceLoader.exists(path):
		errors.append("%s: recurso no encontrado %s" % [where, path])


func _read_dir_by_id(dir: String) -> Dictionary:
	var out := {}
	for p in _list_json(dir):
		var d = _read_json(p)
		if not (d is Dictionary) or d.is_empty():
			continue
		var id := str(d.get("id", ""))
		if id == "":
			errors.append("%s: falta 'id'" % p)
		elif id != p.get_file().get_basename():
			errors.append("%s: el id '%s' no coincide con el nombre del archivo" % [p, id])
		elif out.has(id):
			errors.append("%s: id duplicado '%s'" % [p, id])
		else:
			out[id] = d
	return out


func _list_json(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		# En exports, algunos archivos pueden listarse con sufijo .remap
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


# ---------------------------------------------------------------------------
# Logros (data/achievements.json)
# ---------------------------------------------------------------------------

## Todos los logros, en orden de pantalla: {"id", "cat", "name", "desc", "stat",
## "goal", "icon", y "weapon" (id) en los de arma}. Los de arma, candidato y
## mapa se generan aquí desde las plantillas.
func achievement_list() -> Array:
	return _ach_list


func achievement(id: String) -> Dictionary:
	for a in _ach_list:
		if str(a["id"]) == id:
			return a
	return {}


## Categorías de logros: [{"id", "name", "icon"}].
func achievement_categories() -> Array:
	return achievements.get("categories", [])


## Comisiones que da cada logro (una sola vez).
func achievement_reward() -> int:
	return int(achievements.get("reward", 1))


## Id del logro especial (bajas) del arma `weapon_id`.
static func weapon_achievement_id(weapon_id: String) -> String:
	return "arma_" + weapon_id


## Bajas que pide el logro del arma `id`: la de "goals" o la de "default" por tipo.
func weapon_kill_goal(id: String) -> int:
	var wk: Dictionary = achievements.get("weapon_kills", {})
	if wk.get("goals", {}).has(id):
		return int(wk["goals"][id])
	var d: Dictionary = weapons.get(id, {})
	var kind := "ultra" if d.get("ultra", false) else ("evolved" if d.get("evolved", false) else "base")
	return int(wk.get("default", {}).get(kind, 1000))


func _build_achievements() -> Array:
	var out: Array = []
	if achievements.is_empty():
		return out
	var cat_icon := {}
	for c in achievements.get("categories", []):
		cat_icon[str(c.get("id", ""))] = str(c.get("icon", ""))
	# uno por arma: bases, luego fusiones y ultras (por personaje, como la guía)
	var wk: Dictionary = achievements.get("weapon_kills", {})
	var ids: Array = _sorted_keys(weapons)
	var rank := func(id): return (2 if weapons[id].get("ultra", false) else (1 if weapons[id].get("evolved", false) else 0))
	ids.sort_custom(func(a, b): return rank.call(a) < rank.call(b) or (rank.call(a) == rank.call(b) and str(a) < str(b)))
	for id in ids:
		var d: Dictionary = weapons[id]
		var kind := "ultra" if d.get("ultra", false) else ("evolved" if d.get("evolved", false) else "base")
		var n := weapon_kill_goal(id)
		var f := {"arma": str(d.get("name", id)), "n": _thousands(n)}
		out.append({"id": weapon_achievement_id(id), "cat": str(wk.get("cat", "armas")), "weapon": id,
			"name": str(wk.get("name", {}).get(kind, "{arma}")).format(f),
			"desc": str(wk.get("desc", "")).format(f), "stat": "kills_w:" + id, "goal": n,
			"icon": str(d.get("icon", ""))})
	for ch in character_list():
		var cid := str(ch["id"])
		var full := str(ch.get("name", cid))
		for t in achievements.get("per_character", []):
			var stage_ids: Array = [""]
			if t.get("per_stage", false):
				stage_ids = stage_list().map(func(st): return str(st["id"]))
			for sid in stage_ids:
				var f := {"cand": full, "corto": full.split(" ")[0], "char": cid, "stage": sid,
					"mapa": str(stages.get(sid, {}).get("name", sid))}
				var stat := str(t.get("stat", "")).format(f)
				var gid := ("_%d" % int(t.get("goal", 1))) if int(t.get("goal", 1)) > 1 else ""
				out.append({"id": "cand_" + stat.replace(":", "_") + gid, "cat": str(t.get("cat", "candidatos")), "character": cid,
					"name": str(t.get("names", {}).get(sid, t.get("name", ""))).format(f), "desc": str(t.get("desc", "")).format(f),
					"stat": stat, "goal": int(t.get("goal", 1)), "icon": str(t.get("icon", _cand_icon(cid, ch)))})
	for st in stage_list():
		var sid := str(st["id"])
		for t in achievements.get("per_stage", []):
			var f := {"stage": sid, "mapa": str(st.get("name", sid))}
			var stat := str(t.get("stat", "")).format(f)
			var gid := ("_%d" % int(t.get("goal", 1))) if int(t.get("goal", 1)) > 1 else ""
			out.append({"id": "mapa_" + stat.replace(":", "_") + gid, "cat": str(t.get("cat", "mapas")), "stage": sid,
				"name": str(t.get("names", {}).get(sid, t.get("name", ""))).format(f), "desc": str(t.get("desc", "")).format(f),
				"stat": stat, "goal": int(t.get("goal", 1)), "icon": str(t.get("icon", cat_icon.get(str(t.get("cat", "mapas")), "")))})
	for a in achievements.get("list", []):
		var e: Dictionary = a.duplicate()
		e["goal"] = int(e.get("goal", 1))
		if not e.has("icon"):
			e["icon"] = cat_icon.get(str(e.get("cat", "")), "")
		out.append(e)
	return out


## 12345 -> "12.345"
## Icono de los logros de un candidato: su busto (assets/icons/cand_<id>.png,
## de tools/art/survivors.py); si no está, su sprite de campo.
static func _cand_icon(cid: String, ch: Dictionary) -> String:
	var p := "res://assets/icons/cand_%s.png" % cid
	return p if ResourceLoader.exists(p) else str(ch.get("sprite", ""))


static func _thousands(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


## Prefijos de contador válidos (ver Meta.run_stats).
const ACH_STATS := ["runs", "wins", "losses", "abandons", "kills", "max_kills_run", "bosses", "fusions", "ultras",
	"max_lb", "max_level", "revivals", "earned", "spent", "win_no_heal", "win_no_urna", "win_few_weapons",
	"max_endless", "masteries", "achievements"]
const ACH_STAT_PREFIXES := ["kills_w:", "kills:", "runs:", "max_survive:", "win:", "win_lb:", "win_slots:", "win_slots_max:", "pick:"]


func _validate_achievements() -> void:
	if achievements.is_empty():
		errors.append("achievements.json: falta o está vacío")
		return
	var cats := {}
	for c in achievement_categories():
		cats[str(c.get("id", ""))] = true
		_check_res("achievements.json categoría %s" % c.get("id", "?"), str(c.get("icon", "")))
	for id in achievements.get("weapon_kills", {}).get("goals", {}):
		if not weapons.has(id):
			errors.append("achievements.json weapon_kills.goals: arma desconocida '%s'" % id)
	var seen := {}
	for a in _ach_list:
		var where := "logro %s" % a.get("id", "?")
		_need(a, ["id", "cat", "name", "desc", "stat", "goal"], where)
		if seen.has(str(a.get("id", ""))):
			errors.append("%s: id repetido" % where)
		seen[str(a.get("id", ""))] = true
		if not cats.has(str(a.get("cat", ""))):
			errors.append("%s: categoría desconocida '%s'" % [where, a.get("cat", "")])
		if int(a.get("goal", 0)) < 1:
			errors.append("%s: goal debe ser 1 o más" % where)
		var st := str(a.get("stat", ""))
		var ok := st in ACH_STATS
		for p in ACH_STAT_PREFIXES:
			if st.begins_with(p) and st.length() > p.length():
				ok = true
		if not ok:
			errors.append("%s: contador desconocido '%s'" % [where, st])
		if st.begins_with("pick:") and not pickups.has(st.trim_prefix("pick:")):
			errors.append("%s: objeto desconocido '%s'" % [where, st])
		if str(a.get("icon", "")) != "":
			_check_res(where, str(a["icon"]))
