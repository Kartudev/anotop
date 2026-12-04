class_name InfoText
extends RefCounted
## Textos de información sacados de los datos (sin escribir nada a mano): stats
## de un arma a un nivel, qué da el siguiente nivel, en qué fusiones participa
## cada arma o pasiva, la lista de recetas de fusión y el objeto del suelo bajo
## un punto. No depende del autoload UI, así que los tests lo usan tal cual.
##
## Tolera cambios en los datos: un arma sin "owner" (o con "common": true o
## "pool": "common") es común a todos; las claves de estadística que no conoce
## simplemente no se enseñan.

## Nombre corto de cada tipo de disparo (README: Tipos de arma).
const KIND_NAMES := {
	"nearest": "Al más cercano", "facing": "Hacia donde miras", "random": "En direcciones al azar",
	"orbit": "Órbita", "aura": "Aura", "chain": "Rayo encadenado", "cone": "Golpe en abanico",
	"puddle": "Charcos", "mine": "Minas", "strike": "Golpes desde el cielo", "nova": "Anillos",
	"line": "Cruza la pantalla", "screen": "Toda la pantalla", "beam": "Láser", "turret": "Torretas",
	"pet": "Aliados que persiguen", "vortex": "Agujero que atrae", "mark": "Marca y detona",
	"trail": "Rastro al andar", "decoy": "Señuelo", "barrier": "Barrera que para golpes",
}

## Nombre de cada interruptor de comportamiento (GameData.MECHANIC_FLAGS): junto
## con el kind forman la mecánica del arma, que no se repite entre armas.
const FLAG_NAMES := {
	"bounces": "rebota", "returns": "bumerán", "heal_on_return": "cura al volver", "split": "se multiplica al matar",
	"homing": "teledirigido", "fork": "se divide al dar", "pause": "se para y sale lanzado",
	"explode": "estalla", "grow": "crece al avanzar", "walls": "rebota en los bordes", "back": "también hacia atrás",
	"spiral": "en espiral", "permanent": "sin descanso", "rings": "doble anillo", "expand": "se aleja y vuelve",
	"leech": "te cura", "repel": "no deja entrar", "branch": "se ramifica", "storm": "cae al azar en pantalla",
	"full": "en redondo", "alternate": "a un lado y al otro", "child": "suelta minas", "persist": "no se gasta",
	"cluster": "en racimo", "shield": "te protege", "remote": "brota entre los rivales", "crash": "chocan de frente",
	"aim": "apunta", "wall": "en muralla", "bombs": "bombardea", "derail": "cambia de vía", "cars": "con vagones que descarrilan", "grid": "en damero",
	"swing": "va y viene", "heal": "te cura cerca", "contagion": "en cadena", "reflect": "devuelve el golpe",
	"kill_bonus": "crece con las bajas", "wake": "deja estela que frena", "star": "en estrella", "hive": "levantan panales",
	"charm": "se pasa a tu bando", "chase": "persigue un rato",
}


## La mecánica en palabras: "Al más cercano · teledirigido" (sale de los datos).
static func mechanic_name(d: Dictionary) -> String:
	var sig := GameData.mechanic_signature(d).split("+")
	var out: Array = [str(KIND_NAMES.get(sig[0], sig[0]))]
	for i in range(1, sig.size()):
		out.append(str(FLAG_NAMES.get(sig[i], sig[i])))
	return " · ".join(out)


## Stats que se enseñan, en orden: [clave, nombre, formato]. Formatos: "int",
## "s" (segundos), "x" (multiplicador), "px", "pct" (0..1 en %).
const WEAPON_STATS := [
	["damage", "Daño", "int"],
	["cooldown", "Recarga", "s"],
	["amount", "Cantidad", "int"],
	["pierce", "Atraviesa", "int"],
	["area", "Tamaño", "x"],
	["radius", "Radio", "px"],
	["duration", "Duración", "s"],
	["bounces", "Rebotes", "int"],
	["jumps", "Saltos", "int"],
	["rings", "Anillos", "int"],
	["bombs", "Bombas", "int"],
	["cars", "Vagones", "int"],
	["split", "Se divide en", "int"],
	["fork", "Se divide en", "int"],
	["explode", "Explosión", "px"],
	["range", "Alcance", "px"],
	["kill_bonus", "Daño por baja", "dec"],
	["heal", "Cura", "dec"],
	["leech", "Cura por golpe", "dec"],
	["slow", "Ralentiza", "pct"],
]


## Stats secundarias: no salen en las fichas, pero sí en el «antes » después»
## de una subida de nivel cuando son lo que cambia. Una clave que no esté en
## ninguna de las dos listas sale con su nombre tal cual.
const EXTRA_STATS := {
	"speed": ["Velocidad", "int"], "angle": ["Ángulo", "deg"], "knockback": ["Empuje", "int"],
	"max_active": ["A la vez", "int"], "rate": ["Ritmo", "s"], "swing": ["Barrido", "deg"],
	"muffle": ["Amortigua", "pct"], "reflect": ["Devuelve", "dec"], "homing": ["Persecución", "int"],
	"crash": ["Choques", "pct"], "crash_radius": ["Radio choque", "px"], "tick": ["Cada", "s"],
	"hit_interval": ["Entre golpes", "s"], "delay": ["Retardo", "s"], "falloff": ["Caída", "dec"],
	"kill_cap": ["Tope de bajas", "int"], "spread": ["Dispersión", "deg"], "width": ["Ancho", "px"],
	"jump_range": ["Salto", "px"], "pull": ["Atracción", "int"], "rot_speed": ["Giro", "dec"],
	"slow_time": ["Ralentiza", "s"], "ring_delay": ["Entre anillos", "s"], "lay": ["Aviso de vía", "s"], "crash_damage": ["Daño choque", "x"],
	"charm": ["Voto prestado", "s"], "ram": ["Embestida", "x"], "chase": ["Persigue", "s"], "enter": ["Entra recto", "s"],
	"late_chance": ["Prob. de retraso", "pct"], "late": ["Retraso", "s"], "late_big_chance": ["Prob. de incidencia", "pct"], "late_big": ["Incidencia", "s"],
}


static func is_common(d: Dictionary) -> bool:
	return str(d.get("owner", "")) == "" or bool(d.get("common", false)) or str(d.get("pool", "")) == "common"


static func is_fusion(d: Dictionary) -> bool:
	return bool(d.get("evolved", false)) or bool(d.get("ultra", false))


## Armas que puede llevar un personaje, separadas: {"own": [...], "common": [...]}
## (ids, en el orden de los datos). Sale de GameData.arsenal(), así que respeta
## lo que el motor ofrezca.
static func arsenal_groups(db: GameData, character_id: String) -> Dictionary:
	var own: Array = []
	var common: Array = []
	for id in db.arsenal(character_id):
		if is_common(db.weapons[id]):
			common.append(id)
		else:
			own.append(id)
	return {"own": own, "common": common}


## Stats calculadas como Weapon.recompute() (base + niveles hasta `level`).
## Con `lb` (limit break: id de opción -> veces) y sus opciones `opts`, también
## lo que suma el limit break (Weapon.apply_limit).
static func weapon_values(def: Dictionary, level: int, lb: Dictionary = {}, opts: Array = []) -> Dictionary:
	var s := {}
	var base: Dictionary = def.get("base", {})
	for k in base:
		s[k] = float(base[k])
	var lv: Array = def.get("levels", [])
	for i in range(mini(level - 1, lv.size())):
		for k in lv[i]:
			if k != "desc":
				s[k] = float(s.get(k, 0.0)) + float(lv[i][k])
	return Weapon.apply_limit(s, lb, opts)


## Lista de [nombre, valor] de las stats de un arma a un nivel. Con `pstats`
## (las estadísticas del jugador) da los valores efectivos: daño × contundencia,
## recarga × recarga, cantidad + cantidad extra, tamaño y radio × área.
static func weapon_stats(def: Dictionary, level: int, pstats: Dictionary = {}, lb: Dictionary = {}, opts: Array = []) -> Array:
	var s := weapon_values(def, level, lb, opts)
	if not pstats.is_empty():
		if s.has("damage"):
			s["damage"] = float(s["damage"]) * float(pstats.get("might", 1.0))
		if s.has("cooldown"):
			s["cooldown"] = maxf(0.05, float(s["cooldown"]) * float(pstats.get("cooldown", 1.0)))
		if s.has("amount"):
			s["amount"] = maxf(1.0, float(s["amount"]) + float(pstats.get("amount", 0.0)))
		if s.has("area"):
			s["area"] = float(s["area"]) * float(pstats.get("area", 1.0))
		if s.has("radius"):
			s["radius"] = float(s["radius"]) * float(pstats.get("area", 1.0))
	var out: Array = []
	for row in WEAPON_STATS:
		if not s.has(row[0]):
			continue
		var v := float(s[row[0]])
		if row[0] in ["pierce", "bounces", "jumps", "split", "bombs", "cars", "rings", "slow", "fork", "explode", "kill_bonus",
				"heal", "leech"] and v <= 0.0:
			continue
		if row[0] == "area" and is_equal_approx(v, 1.0) and pstats.is_empty():
			continue
		out.append([row[1], format_value(v, row[2])])
	return out


static func format_value(v: float, fmt: String) -> String:
	match fmt:
		"int":
			return str(int(round(v)))
		"s":
			return "%s s" % _dec(v)
		"x":
			return "x%s" % _dec(v)
		"px":
			return "%d px" % int(round(v))
		"pct":
			return "%d %%" % int(round(v * 100.0))
		"deg":
			return "%dº" % int(round(v))
	return _dec(v)


static func _dec(v: float) -> String:
	return ("%.2f" % v).rstrip("0").rstrip(".").replace(".", ",")


## Lo que da el siguiente nivel ("+1 saco") o por qué no sube más.
static func next_level_text(db: GameData, def: Dictionary, level: int) -> String:
	if def.get("ultra", false):
		return "Ultra fusión: no sube de nivel."
	if def.get("evolved", false):
		return "Fusión: no sube de nivel."
	var lv: Array = def.get("levels", [])
	if level - 1 < lv.size():
		return "Nivel %d: %s" % [level + 1, str(lv[level - 1].get("desc", "mejora"))]
	var evo: Dictionary = def.get("evolution", {})
	if not evo.is_empty() and db.weapons.has(str(evo.get("into", ""))):
		return "Nivel máximo: ya puede fusionarse."
	return "Nivel máximo."


## Recetas de fusión: [{into, from, with, passive, owner}], en el orden de las
## fusiones resultantes. `with` y `passive` pueden ir vacíos (uno de los dos o ambos).
static func fusion_recipes(db: GameData) -> Array:
	var out: Array = []
	for id in db.weapons:
		var evo: Dictionary = db.weapons[id].get("evolution", {})
		var into := str(evo.get("into", ""))
		if evo.is_empty() or not db.weapons.has(into):
			continue
		out.append({"into": into, "from": str(id), "with": str(evo.get("with", "")),
			"passive": str(evo.get("passive", "")), "owner": str(db.weapons[into].get("owner", ""))})
	out.sort_custom(func(a, b):
		var oa := int(db.weapons[a["into"]].get("order", 999))
		var ob := int(db.weapons[b["into"]].get("order", 999))
		return oa < ob if oa != ob else str(a["into"]) < str(b["into"]))
	return out


## Ultra fusiones: [{id, owner, needs: [armas específicas del personaje], requires: N}].
## La ultra pide N de esas armas al máximo (las fusionadas cuentan; las comunes no).
static func ultra_recipes(db: GameData) -> Array:
	var out: Array = []
	for d in db._ordered(db.weapons):
		if d.get("ultra", false):
			var owner := str(d.get("owner", ""))
			var needs: Array = _own_weapons(db, owner) if owner != "" else []
			var req := int(d.get("requires", needs.size()))
			if db.has_method("ultra_requires") and owner != "":
				req = int(db.ultra_requires(owner))
			out.append({"id": str(d["id"]), "owner": owner, "needs": needs, "requires": req})
	return out


## Armas específicas de un personaje (sin comunes, fusiones ni ultras).
static func _own_weapons(db: GameData, character_id: String) -> Array:
	if db.has_method("own_weapons"):
		return db.own_weapons(character_id)
	return db.arsenal(character_id).filter(func(id): return not is_common(db.weapons[id]))


## Texto de requisito de una receta: "Alta velocidad al máximo + Cambio de opinión".
static func recipe_requirement(db: GameData, r: Dictionary) -> String:
	var parts: Array = ["%s al máximo" % _wname(db, r["from"])]
	if r["with"] != "":
		parts.append("%s (cualquier nivel)" % _wname(db, r["with"]))
	if r["passive"] != "":
		parts.append("%s (pasiva)" % str(db.passives.get(r["passive"], {}).get("name", r["passive"])))
	return " + ".join(parts)


static func ultra_requirement(db: GameData, u: Dictionary) -> String:
	var n: int = u["needs"].size()
	var req: int = int(u.get("requires", n))
	var who := str(db.characters.get(u["owner"], {}).get("name", u["owner"]))
	if n == 0:
		return "Todas las armas de %s al máximo." % who
	if req >= n:
		return "Las %d armas específicas de %s al nivel máximo (las fusionadas cuentan; las comunes no)." % [n, who]
	return "%d de las %d armas específicas de %s al nivel máximo (las fusionadas cuentan; las comunes no)." % [req, n, who]


## En qué fusiones entra el arma `id`: líneas de texto cortas.
static func weapon_fusion_lines(db: GameData, id: String) -> Array:
	var out: Array = []
	for r in fusion_recipes(db):
		if r["from"] == id:
			var mate := _wname(db, r["with"]) if r["with"] != "" else str(db.passives.get(r["passive"], {}).get("name", ""))
			out.append("Al máximo + %s = %s" % [mate, _wname(db, r["into"])])
		elif r["with"] == id:
			out.append("Compañera de %s = %s" % [_wname(db, r["from"]), _wname(db, r["into"])])
		elif r["into"] == id:
			out.append("Sale de %s" % recipe_requirement(db, r))
	for u in ultra_recipes(db):
		if u["id"] == id:
			out.append(ultra_requirement(db, u))
		elif id in u["needs"] or _fusion_source(db, id) in u["needs"]:
			out.append("Cuenta para la ultra %s" % _wname(db, u["id"]))
	return out


## En qué fusiones hace falta la pasiva `id`.
static func passive_fusion_lines(db: GameData, id: String) -> Array:
	var out: Array = []
	for r in fusion_recipes(db):
		if r["passive"] == id:
			out.append("%s al máximo + esta = %s" % [_wname(db, r["from"]), _wname(db, r["into"])])
	return out


## Lo que da una pasiva en total a un nivel ("+30 % Área") y por nivel.
static func passive_effect(db: GameData, id: String, level: int) -> String:
	var p: Dictionary = db.passives.get(id, {})
	var parts: Array = []
	var per: Dictionary = p.get("per_level", {})
	for k in per:
		var nm := str(db.stats.get(k, {}).get("name", k))
		parts.append("%s %s" % [db.format_stat(k, float(per[k]) * level, true), nm])
	return ", ".join(parts)


static func _fusion_source(db: GameData, into: String) -> String:
	for id in db.weapons:
		if str(db.weapons[id].get("evolution", {}).get("into", "")) == into:
			return str(id)
	return ""


static func _wname(db: GameData, id: String) -> String:
	return str(db.weapons.get(id, {}).get("name", id))


# --- Opciones de subida de nivel: qué cambia y qué falta para las fusiones ---

## Lo que lleva el jugador, para explicar una opción: {"character", "weapons":
## {id: nivel} (fusiones incluidas), "passives": {id: nivel}, "stats"}.
static func build_context(w: World) -> Dictionary:
	var owned := {}
	var limit := {}
	for wp in w.weapons:
		owned[wp.id] = wp.level
		if not wp.lb.is_empty():
			limit[wp.id] = wp.lb.duplicate()
	return {"character": str(w.character.get("id", "")), "weapons": owned, "limit": limit,
		"passives": w.passives.duplicate(), "stats": w.stats.duplicate(), "meta": w.meta_levels.duplicate()}


## Stats antes y después: [[nombre, antes, después]] (textos). `def_a` a nivel
## `lv_a` → `def_b` a nivel `lv_b`; con def_a vacío (arma nueva) «antes» va "".
## Mismas filas y formato que weapon_stats; una stat que aparece o desaparece
## sale con "" en el otro lado.
static func weapon_stat_diff(def_a: Dictionary, lv_a: int, def_b: Dictionary, lv_b: int, pstats: Dictionary = {}) -> Array:
	var a := {}
	if not def_a.is_empty():
		for r in weapon_stats(def_a, maxi(1, lv_a), pstats):
			a[r[0]] = r[1]
	var b := {}
	for r in weapon_stats(def_b, maxi(1, lv_b), pstats):
		b[r[0]] = r[1]
	var out: Array = []
	for row in WEAPON_STATS:
		var nm: String = row[1]
		if (a.has(nm) or b.has(nm)) and not out.any(func(x): return x[0] == nm):
			out.append([nm, str(a.get(nm, "")), str(b.get(nm, ""))])
	# lo que cambia y no sale en la ficha (velocidad, ángulo, empuje...)
	if not def_a.is_empty():
		var va := weapon_values(def_a, maxi(1, lv_a))
		var vb := weapon_values(def_b, maxi(1, lv_b))
		var shown := WEAPON_STATS.map(func(r): return r[0])
		for k in vb:
			if k in shown or is_equal_approx(float(va.get(k, 0.0)), float(vb[k])):
				continue
			# interruptores que se encienden (0 → 1): ya salen en la mecánica
			if is_zero_approx(float(va.get(k, 0.0))) and is_equal_approx(float(vb[k]), 1.0) and GameData.MECHANIC_FLAGS.values().any(func(l): return k in l):
				continue
			var ex: Array = EXTRA_STATS.get(k, [str(k).capitalize(), "dec"])
			out.append([ex[0], format_value(float(va[k]), ex[1]) if va.has(k) else "", format_value(float(vb[k]), ex[1])])
	return out


## Limit break: stats del arma (al nivel `level`) antes y después de una mejora
## más: [[nombre, antes, después]], como weapon_stat_diff. `lb_a` y `lb_b` son
## las mejoras de limit break (id de opción -> veces) antes y después.
static func limit_stat_diff(db: GameData, def: Dictionary, level: int, lb_a: Dictionary, lb_b: Dictionary, pstats: Dictionary = {}) -> Array:
	var opts := db.limit_options()
	var a := {}
	for r in weapon_stats(def, level, pstats, lb_a, opts):
		a[r[0]] = r[1]
	var out: Array = []
	for r in weapon_stats(def, level, pstats, lb_b, opts):
		out.append([r[0], str(a.get(r[0], "")), r[1]])
	return out


## Resumen del limit break de un arma: "Daño +3 · Área +1" ("" sin mejoras).
static func limit_summary(db: GameData, lb: Dictionary) -> String:
	var parts: Array = []
	for o in db.limit_options():
		var n := int(lb.get(str(o["id"]), 0))
		if n > 0:
			parts.append("%s +%d" % [str(o["name"]), n])
	return " · ".join(parts)


## Qué hace una pasiva al pasar del nivel `lv_a` al `lv_b`: por cada stat
## [nombre, lo que da antes, lo que da después, tu total antes, tu total después].
## Los totales salen de `pstats` (stats actuales del jugador) o van "" sin ellas;
## `meta` (compras de la tienda) multiplica lo que suma la pasiva, como en World.
static func passive_stat_diff(db: GameData, id: String, lv_a: int, lv_b: int, pstats: Dictionary = {}, meta: Dictionary = {}) -> Array:
	var out: Array = []
	var per: Dictionary = db.passives.get(id, {}).get("per_level", {})
	for k in per:
		var nm := str(db.stats.get(k, {}).get("name", k))
		var step := float(per[k])
		var ta := ""
		var tb := ""
		if pstats.has(k):
			var now := float(pstats[k])
			var after := now + step * (lv_b - lv_a) * db.meta_factor(k, meta)
			if k == "cooldown":
				after = maxf(0.2, after)
			ta = db.format_stat(k, now)
			tb = db.format_stat(k, after)
		out.append([nm, db.format_stat(k, step * lv_a, true) if lv_a > 0 else "", db.format_stat(k, step * lv_b, true), ta, tb])
	return out


## La fusión `into` es del personaje (o común): la puede conseguir.
static func _fusion_for(db: GameData, into: String, character_id: String) -> bool:
	var o := str(db.weapons.get(into, {}).get("owner", ""))
	return character_id == "" or o == "" or o == character_id or is_common(db.weapons.get(into, {}))


## Llevas el arma `id` o ya la has fusionado (como World.has_line).
static func _has_line(db: GameData, owned: Dictionary, id: String) -> bool:
	if owned.has(id):
		return true
	var into := str(db.weapons.get(id, {}).get("evolution", {}).get("into", ""))
	return into != "" and owned.has(into)


## Fusiones y ultra en las que entra una opción (`kind` "weapon" o "passive",
## al nivel `level` tras elegirla), con lo que tienes y lo que te falta.
## ctx = build_context(). Devuelve [{"into": id, "name", "ultra": bool,
## "parts": [[texto, lo tienes]], "ready": todo cumplido}]. Solo las fusiones
## que puede conseguir el personaje.
static func fusion_progress(db: GameData, kind: String, id: String, level: int, ctx: Dictionary) -> Array:
	var cid := str(ctx.get("character", ""))
	var owned: Dictionary = ctx.get("weapons", {}).duplicate()
	var pas: Dictionary = ctx.get("passives", {}).duplicate()
	# cuenta la opción como ya elegida
	if kind == "passive":
		pas[id] = maxi(level, int(pas.get(id, 0)))
	else:
		owned[id] = maxi(level, int(owned.get(id, 0)))
	var out: Array = []
	for r in fusion_recipes(db):
		var mine: bool = (kind == "weapon" and (r["from"] == id or r["with"] == id)) or (kind == "passive" and r["passive"] == id)
		if not mine or not _fusion_for(db, r["into"], cid) or owned.has(r["into"]):
			continue
		var parts: Array = []
		var from_lv := int(owned.get(r["from"], 0))
		var from_max := db.weapon_max_level(r["from"])
		var t := "%s al máximo" % _wname(db, r["from"])
		if from_lv > 0 and from_lv < from_max:
			t += " (Nv %d/%d)" % [from_lv, from_max]
		parts.append([t, from_lv >= from_max])
		if r["with"] != "":
			parts.append([_wname(db, r["with"]), _has_line(db, owned, r["with"])])
		if r["passive"] != "":
			parts.append(["%s (mejora)" % str(db.passives.get(r["passive"], {}).get("name", r["passive"])), int(pas.get(r["passive"], 0)) > 0])
		out.append({"into": r["into"], "name": _wname(db, r["into"]), "ultra": false, "parts": parts,
			"ready": parts.all(func(p): return p[1])})
	if kind == "weapon":
		for u in ultra_recipes(db):
			if owned.has(u["id"]) or (cid != "" and u["owner"] != cid):
				continue
			if not (id in u["needs"] or _fusion_source(db, id) in u["needs"]):
				continue
			var done := 0
			for n in u["needs"]:
				var lv := int(owned.get(n, 0))
				if (lv > 0 and lv >= db.weapon_max_level(n)) or (lv == 0 and _has_line(db, owned, n)):
					done += 1
			var req := int(u["requires"])
			out.append({"into": u["id"], "name": _wname(db, u["id"]), "ultra": true,
				"parts": [["%d/%d armas específicas al máximo" % [mini(done, req), req], done >= req]], "ready": done >= req})
	return out


## Qué hay en el suelo cerca de `p` (coordenadas del mundo): un objeto del mapa
## o un rompible. Devuelve {"name", "description", "pos"} o {} si no hay nada.
## `r` es la distancia máxima (px) además del tamaño del objeto.
static func ground_item_at(w: World, p: Vector2, r: float) -> Dictionary:
	var best := r * r
	var out := {}
	for i in w.g_count:
		var k := int(w.g_kind[i])
		if k == 0:
			continue
		var d := w.g_pos[i].distance_squared_to(p)
		if d <= best:
			best = d
			var pd: Dictionary = w.ptypes[k - 1]
			out = {"name": str(pd.get("name", "")), "description": str(pd.get("description", "")), "pos": w.g_pos[i]}
	if out.is_empty():
		for i in w.e_count:
			if w.type_breakable[w.e_type[i]] == 0:
				continue
			var rr := r + w.e_rad[i]
			var d := w.e_pos[i].distance_squared_to(p)
			if d <= rr * rr and d <= best + w.e_rad[i] * w.e_rad[i]:
				best = d
				var ed: Dictionary = w.etypes[w.e_type[i]]["def"]
				out = {"name": str(ed.get("name", "")), "description": str(ed.get("description", "")), "pos": w.e_pos[i]}
	return out


# --- Logros de arma y limit break ---

## El autoload Meta, si está (en los tests sin árbol, null).
static func _meta() -> Node:
	var ml := Engine.get_main_loop()
	return ml.root.get_node_or_null("Meta") if ml is SceneTree else null


## Bajas con el arma `id` para su logro: lo guardado más lo de la partida `w`.
static func mastery_kills(id: String, w: World = null) -> int:
	var m := _meta()
	var n := int(m.ach_stats.get("kills_w:" + id, 0)) if m != null else 0
	if w != null:
		n += int(w.kills_by.get(id, 0))
	return n


## Línea del logro especial del arma para su ficha: [texto, ¿conseguido?]
## (vacío sin el autoload Meta).
static func mastery_line(db: GameData, id: String, w: World = null) -> Array:
	var m := _meta()
	var a := db.achievement(GameData.weapon_achievement_id(id))
	if m == null or a.is_empty():
		return []
	if m.ach_is_done(str(a["id"])):
		return ["Logro «%s» conseguido: pasa del máximo con el limit break." % a["name"], true]
	return ["Logro «%s»: %s/%s bajas. Con él, pasa del máximo con el limit break." % [a["name"],
		GameData._thousands(mini(mastery_kills(id, w), int(a["goal"]))), GameData._thousands(int(a["goal"]))], false]


## Aviso de armas al máximo que no siguen con el limit break por falta de su
## logro (subida de nivel y urnas). "" si no hay ninguna.
static func limit_locked_note(w: World) -> String:
	if w == null:
		return ""
	var ids: Array = w.limit_locked()
	if ids.is_empty():
		return ""
	var parts: Array = []
	for id in ids.slice(0, 2):
		var a := w.db.achievement(GameData.weapon_achievement_id(id))
		parts.append("%s %s/%s bajas" % [_wname(w.db, id), GameData._thousands(mini(mastery_kills(id, w), int(a.get("goal", 0)))),
			GameData._thousands(int(a.get("goal", 0)))])
	var more := ids.size() - parts.size()
	return "Limit break en espera hasta su logro: " + ", ".join(parts) + (" y %d más" % more if more > 0 else "")
