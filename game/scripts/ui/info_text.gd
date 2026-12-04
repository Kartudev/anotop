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
	"kill_bonus": "crece con las bajas",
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
static func weapon_values(def: Dictionary, level: int) -> Dictionary:
	var s := {}
	var base: Dictionary = def.get("base", {})
	for k in base:
		s[k] = float(base[k])
	var lv: Array = def.get("levels", [])
	for i in range(mini(level - 1, lv.size())):
		for k in lv[i]:
			if k != "desc":
				s[k] = float(s.get(k, 0.0)) + float(lv[i][k])
	return s


## Lista de [nombre, valor] de las stats de un arma a un nivel. Con `pstats`
## (las estadísticas del jugador) da los valores efectivos: daño × contundencia,
## recarga × recarga, cantidad + cantidad extra, tamaño y radio × área.
static func weapon_stats(def: Dictionary, level: int, pstats: Dictionary = {}) -> Array:
	var s := weapon_values(def, level)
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
