class_name CloudMerge
extends RefCounted
## Fusión del guardado en la nube (sin red, sin nodos: todo estático y testeable).
##
## Un guardado ("blob") es:
##   {"v": 1,
##    "files":  {"progreso": {sección: {clave: valor}}, "ajustes": {"guia": {...}}},
##    "ledger": {"progreso/cartera/comisiones": {"<dispositivo>": [suma, resta]}},
##    "epochs": {"progreso/mejoras/compras": n}}
## "files" es el contenido de los ConfigFile locales tal cual (progreso.cfg entero
## y la sección "guia" de ajustes.cfg), así que una clave nueva de otro sistema
## (los logros, por ejemplo) viaja y se fusiona sin tocar este script.
##
## Reglas (SCHEMA, por "archivo/sección/clave"; "archivo/sección/*" vale para
## toda la sección; lo que no aparece usa la regla genérica "deep"):
##   deep     números: máximo; booleanos: OR; diccionarios: clave a clave, con
##            estas mismas reglas; listas: unión (sin repetidos); texto u otros
##            tipos: el local, o el remoto si no hay local. Sirve para
##            desbloqueos (OR), victorias y contadores de logros (máximo).
##   counter  contador que se suma entre dispositivos (partidas, ganadas): cada
##            dispositivo lleva su parte en el ledger ([suma, resta], solo crecen)
##            y el valor es Σsuma − Σresta. Se fusiona con el máximo por
##            dispositivo, así que repetir una sincronización no duplica nada.
##   balance  la cartera (comisiones). En el ledger va la cantidad
##            comisiones + gastado(mejoras), que no cambia al comprar ni al
##            reembolsar (solo al ganar o perder comisiones). El saldo es
##            Σledger − gastado(mejoras fusionadas): lo gastado en dos
##            dispositivos cuenta de las mejoras que quedan, así que no se
##            duplica ni se pierde. Si sale negativo (gastar lo mismo offline en
##            dos sitios) se muestra 0 y lo próximo que se gane paga la deuda.
##   levels   mejoras compradas (id -> compras): máximo por id. Reembolsar en un
##            dispositivo sube su "época"; la época mayor gana entera (si no, el
##            máximo desharía el reembolso).
##   local    preferencias (modos elegidos): las de este dispositivo; las
##            remotas solo si aquí no hay nada.
##
## Logros (sección "logros" de progreso.cfg, Meta): "progreso" son contadores
## (regla deep: máximo por contador) y "hechos" la lista de logros conseguidos
## (deep: unión). Cada logro paga `reward` comisiones una vez (y suma a
## "ganadas"); para no cobrarlo dos veces si se consigue en dos dispositivos,
## esos premios no van al ledger: la cantidad del ledger les resta
## reward × |hechos| y el valor fusionado se la vuelve a sumar con los hechos
## fusionados (REWARDS). Los parámetros `reward` son GameData.achievement_reward().

const FORMAT := 1
const LEVELS := "progreso/mejoras/compras"
const BALANCE := "progreso/cartera/comisiones"
const SCHEMA := {
	"progreso/cartera/comisiones": "balance",
	"progreso/cartera/ganadas": "counter",
	"progreso/cartera/partidas": "counter",
	"progreso/mejoras/compras": "levels",
	"progreso/modos/elegidos": "local",
	"progreso/logros/progreso": "deep",
	"progreso/logros/hechos": "deep",
}
## Campos del ledger que incluyen los premios de logros -> lista de conseguidos.
const REWARDS := {
	"progreso/cartera/comisiones": "progreso/logros/hechos",
	"progreso/cartera/ganadas": "progreso/logros/hechos",
}
## Archivos que se sincronizan -> secciones ([] = todas).
const FILES := {"progreso": [], "ajustes": ["guia"]}

## Saneado de lo que llega del servidor (sanitize): un guardado lo puede haber
## escrito cualquiera que tenga el código, así que no se fía de nada.
## Números: finitos y en [-MAX_NUM, MAX_NUM]; textos: MAX_STR; listas y
## diccionarios: MAX_ITEMS; nombres de sección/clave: KEY_RE; anidamiento:
## MAX_DEPTH bajo la clave.
const MAX_NUM := 1000000000
const MAX_STR := 256
const MAX_ITEMS := 1024
const MAX_DEPTH := 3
const MAX_DEVICES := 64
const KEY_RE := "^[A-Za-z0-9_.-]{1,64}$"
## Tipo obligatorio de las claves conocidas (lo que Meta y Settings leen con
## tipo fijo). "num" número, "dict" diccionario, "dict_num" diccionario de
## números, "list_str" lista de textos. Si no cuadra, la clave se descarta.
const TYPES := {
	"progreso/cartera/comisiones": "num",
	"progreso/cartera/ganadas": "num",
	"progreso/cartera/partidas": "num",
	"progreso/mejoras/compras": "dict_num",
	"progreso/mapas/ganados": "dict_num",
	"progreso/modos/elegidos": "dict",
	"progreso/logros/progreso": "dict_num",
	"progreso/logros/hechos": "list_str",
	"ajustes/guia/conseguidas": "list_str",
}


## Regla de una clave.
static func rule(file: String, section: String, key: String) -> String:
	var p := "%s/%s/%s" % [file, section, key]
	if SCHEMA.has(p):
		return SCHEMA[p]
	return SCHEMA.get("%s/%s/*" % [file, section], "deep")


# --- ConfigFile <-> diccionarios ------------------------------------------------

## Lee las secciones sincronizadas de un ConfigFile ({} si no existe).
static func read_cfg(path: String, sections: Array) -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return {}
	var out := {}
	for s in cfg.get_sections():
		if not sections.is_empty() and not sections.has(s):
			continue
		var sec := {}
		for k in cfg.get_section_keys(s):
			sec[k] = plain(cfg.get_value(s, k))
		out[s] = sec
	return out


## Escribe esas secciones en el ConfigFile. Con `replace` (archivo entero
## sincronizado) se rehace el archivo; si no, se conservan las demás secciones.
static func write_cfg(path: String, data: Dictionary, replace: bool) -> int:
	var cfg := ConfigFile.new()
	if not replace:
		cfg.load(path)
	for s in data:
		if cfg.has_section(s):
			cfg.erase_section(s)
		for k in data[s]:
			cfg.set_value(s, k, data[s][k])
	return cfg.save(path)


## Valor apto para JSON y comparable: listas empaquetadas -> Array, claves y
## StringName -> String, flotantes enteros -> int (JSON los devuelve como float).
static func plain(v: Variant) -> Variant:
	match typeof(v):
		TYPE_DICTIONARY:
			var d := {}
			for k in v:
				d[str(k)] = plain(v[k])
			return d
		TYPE_ARRAY, TYPE_PACKED_STRING_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY:
			var a := []
			for x in v:
				a.append(plain(x))
			return a
		TYPE_STRING_NAME:
			return str(v)
		TYPE_FLOAT:
			if is_finite(v) and v == floorf(v) and absf(v) < 9.0e15:
				return int(v)
			return v
	return v


static func to_json(v: Variant) -> String:
	return JSON.stringify(plain(v), "", true)


static func from_json(text: String) -> Variant:
	if text.strip_edges() == "":
		return null
	var v: Variant = JSON.parse_string(text)
	return plain(v) if v != null else null


# --- Saneado de lo remoto --------------------------------------------------------

static var _key_re: RegEx


static func _valid_key(k: Variant) -> bool:
	if typeof(k) != TYPE_STRING:
		return false
	if _key_re == null:
		_key_re = RegEx.create_from_string(KEY_RE)
	return _key_re.search(k) != null


## Número seguro (int si es entero) o null si no es un número finito.
static func _clean_num(v: Variant) -> Variant:
	if typeof(v) == TYPE_INT:
		return clampi(v, -MAX_NUM, MAX_NUM)
	if typeof(v) == TYPE_FLOAT:
		if not is_finite(v):
			return null
		var f := clampf(v, -MAX_NUM, MAX_NUM)
		return int(f) if f == floorf(f) else f
	return null


## Valor de una clave: solo tipos de JSON, acotados. null = se descarta.
static func _clean_value(v: Variant, depth: int) -> Variant:
	match typeof(v):
		TYPE_BOOL:
			return v
		TYPE_INT, TYPE_FLOAT:
			return _clean_num(v)
		TYPE_STRING:
			return v.substr(0, MAX_STR)
		TYPE_ARRAY:
			if depth >= MAX_DEPTH:
				return null
			var a := []
			for x in v:
				if a.size() >= MAX_ITEMS:
					break
				var c: Variant = _clean_value(x, depth + 1)
				if c != null and not a.has(c):
					a.append(c)
			return a
		TYPE_DICTIONARY:
			if depth >= MAX_DEPTH:
				return null
			var d := {}
			for k in v:
				if d.size() >= MAX_ITEMS:
					break
				if not _valid_key(k):
					continue
				var c: Variant = _clean_value(v[k], depth + 1)
				if c != null:
					d[k] = c
			return d
	return null


static func _has_type(v: Variant, t: String) -> bool:
	match t:
		"num":
			return _is_num(v)
		"dict":
			return typeof(v) == TYPE_DICTIONARY
		"dict_num":
			if typeof(v) != TYPE_DICTIONARY:
				return false
			for k in v:
				if not _is_num(v[k]):
					return false
			return true
		"list_str":
			if typeof(v) != TYPE_ARRAY:
				return false
			for x in v:
				if typeof(x) != TYPE_STRING:
					return false
			return true
	return true


## Blob que viene del servidor -> blob con la forma esperada y valores acotados
## (lo que no encaja se descarta; nunca falla). Un guardado malicioso (tipos
## raros, números enormes o infinitos, claves inesperadas, anidamiento) no
## puede romper la fusión ni lo que Meta/Settings leen después.
static func sanitize(blob: Variant) -> Dictionary:
	var out := empty_blob()
	if typeof(blob) != TYPE_DICTIONARY:
		return out
	var files: Variant = blob.get("files")
	if typeof(files) == TYPE_DICTIONARY:
		for f in FILES:
			var secs: Variant = files.get(f)
			if typeof(secs) != TYPE_DICTIONARY:
				continue
			var allowed: Array = FILES[f]
			var fo := {}
			for s in secs:
				if not _valid_key(s) or (not allowed.is_empty() and not allowed.has(s)):
					continue
				if typeof(secs[s]) != TYPE_DICTIONARY:
					continue
				var so := {}
				for k in secs[s]:
					if so.size() >= MAX_ITEMS:
						break
					if not _valid_key(k):
						continue
					var c: Variant = _clean_value(secs[s][k], 0)
					if c == null:
						continue
					var t: String = TYPES.get("%s/%s/%s" % [f, s, k], "")
					if t != "" and not _has_type(c, t):
						continue
					so[k] = c
				fo[s] = so
			out["files"][f] = fo
	var ledger: Variant = blob.get("ledger")
	if typeof(ledger) == TYPE_DICTIONARY:
		for path in SCHEMA:
			if not SCHEMA[path] in ["counter", "balance"]:
				continue
			var entry: Variant = ledger.get(path)
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var eo := {}
			for dev in entry:
				if eo.size() >= MAX_DEVICES:
					break
				var pn: Variant = entry[dev]
				if not _valid_key(dev) or typeof(pn) != TYPE_ARRAY or pn.size() != 2:
					continue
				var p: Variant = _clean_num(pn[0])
				var n: Variant = _clean_num(pn[1])
				if p == null or n == null:
					continue
				eo[dev] = [maxi(0, int(p)), maxi(0, int(n))]
			out["ledger"][path] = eo
	var epochs: Variant = blob.get("epochs")
	if typeof(epochs) == TYPE_DICTIONARY:
		var e: Variant = _clean_num(epochs.get(LEVELS))
		if e != null and int(e) > 0:
			out["epochs"][LEVELS] = int(e)
	return out


# --- Ledger ---------------------------------------------------------------------

## Valor de un contador del ledger: Σsuma − Σresta.
static func ledger_value(entry: Dictionary) -> int:
	var n := 0
	for dev in entry:
		var pn: Array = entry[dev]
		n += int(pn[0]) - int(pn[1])
	return n


## Suma `delta` a la parte de `device` en el contador.
static func ledger_add(entry: Dictionary, device: String, delta: int) -> void:
	if delta == 0:
		return
	var pn: Array = entry.get(device, [0, 0]).duplicate()
	if delta > 0:
		pn[0] = int(pn[0]) + delta
	else:
		pn[1] = int(pn[1]) - delta
	entry[device] = pn


## Máximo por dispositivo y componente (cada dispositivo solo crece lo suyo).
static func ledger_merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := {}
	for k in a:
		out[k] = a[k].duplicate()
	for dev in b:
		var pb: Array = b[dev]
		if not out.has(dev):
			out[dev] = [int(pb[0]), int(pb[1])]
		else:
			out[dev] = [maxi(int(out[dev][0]), int(pb[0])), maxi(int(out[dev][1]), int(pb[1]))]
	return out


# --- Fusión genérica ------------------------------------------------------------

static func _is_num(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


static func _empty(v: Variant) -> bool:
	if v == null:
		return true
	match typeof(v):
		TYPE_STRING, TYPE_DICTIONARY, TYPE_ARRAY:
			return v.is_empty()
	return false


## Regla "deep" (ver arriba). `a` es lo local, `b` lo remoto.
static func deep(a: Variant, b: Variant) -> Variant:
	if a == null:
		return b
	if b == null:
		return a
	if typeof(a) == TYPE_DICTIONARY and typeof(b) == TYPE_DICTIONARY:
		var out := {}
		for k in a:
			out[k] = deep(a[k], b.get(k)) if b.has(k) else a[k]
		for k in b:
			if not a.has(k):
				out[k] = b[k]
		return out
	if typeof(a) == TYPE_BOOL and typeof(b) == TYPE_BOOL:
		return a or b
	if _is_num(a) and _is_num(b):
		return a if a >= b else b
	if typeof(a) == TYPE_ARRAY and typeof(b) == TYPE_ARRAY:
		var out: Array = a.duplicate()
		for x in b:
			if not out.has(x):
				out.append(x)
		return out
	return b if _empty(a) else a


static func _levels(files: Dictionary) -> Dictionary:
	var v: Variant = _path_get(files, LEVELS)
	return v if typeof(v) == TYPE_DICTIONARY else {}


static func _path_get(files: Dictionary, path: String) -> Variant:
	var p := path.split("/")
	var sec: Variant = files.get(p[0], {}).get(p[1], {})
	return sec.get(p[2]) if typeof(sec) == TYPE_DICTIONARY else null


static func _path_set(files: Dictionary, path: String, v: Variant) -> void:
	var p := path.split("/")
	if not files.has(p[0]):
		files[p[0]] = {}
	if not files[p[0]].has(p[1]):
		files[p[0]][p[1]] = {}
	files[p[0]][p[1]][p[2]] = v


## Cantidad que lleva el ledger para un campo contador/cartera (sin los
## premios de logros, que salen de la lista de conseguidos).
static func quantity(files: Dictionary, path: String, spent: Callable, reward := 0) -> int:
	var v := int(_num(_path_get(files, path)))
	if SCHEMA.get(path) == "balance":
		v += int(spent.call(_levels(files)))
	return v - rewards(files, path, reward)


## Comisiones de premio de logros incluidas en el campo `path`.
static func rewards(files: Dictionary, path: String, reward: int) -> int:
	if not REWARDS.has(path) or reward == 0:
		return 0
	var done: Variant = _path_get(files, REWARDS[path])
	return reward * (done.size() if typeof(done) == TYPE_ARRAY or typeof(done) == TYPE_DICTIONARY else 0)


static func _num(v: Variant) -> Variant:
	return v if _is_num(v) else 0


## ¿Se ha reembolsado aquí desde la última sincronización? (alguna mejora
## tiene menos compras que en la base)
static func refunded(local_lv: Dictionary, base_lv: Dictionary) -> bool:
	for id in base_lv:
		if int(_num(local_lv.get(id, 0))) < int(_num(base_lv[id])):
			return true
	return false


## Guardado vacío.
static func empty_blob() -> Dictionary:
	return {"v": FORMAT, "files": {}, "ledger": {}, "epochs": {}}


## Mete en el ledger lo que ha cambiado aquí desde la última sincronización.
##   local:   archivos de ahora (read_cfg)
##   base:    blob de la última sincronización (lo que se escribió en local);
##            empty_blob() si este dispositivo nunca ha sincronizado
##   device:  id de este dispositivo
##   spent:   Callable(levels: Dictionary) -> int, comisiones gastadas
## Devuelve un blob con files = local y el ledger/épocas al día.
static func fold_local(local: Dictionary, base: Dictionary, device: String, spent: Callable, reward := 0) -> Dictionary:
	var base_files: Dictionary = base.get("files", {})
	var ledger: Dictionary = {}
	for k in base.get("ledger", {}):
		ledger[k] = base["ledger"][k].duplicate(true)
	var epochs: Dictionary = base.get("epochs", {}).duplicate()
	for path in SCHEMA:
		var r: String = SCHEMA[path]
		if r != "counter" and r != "balance":
			continue
		var delta := quantity(local, path, spent, reward) - quantity(base_files, path, spent, reward)
		var entry: Dictionary = ledger.get(path, {})
		ledger_add(entry, device, delta)
		ledger[path] = entry
	if refunded(_levels(local), _levels(base_files)):
		epochs[LEVELS] = int(epochs.get(LEVELS, 0)) + 1
	return {"v": FORMAT, "files": local.duplicate(true), "ledger": ledger, "epochs": epochs}


## Fusiona dos blobs ya al día (fold_local en el local). `a` es el local: manda
## en las reglas "local" y en los empates de texto. Conmutativa en todo lo demás.
static func merge(a: Dictionary, b: Dictionary, spent: Callable, reward := 0) -> Dictionary:
	var fa: Dictionary = a.get("files", {})
	var fb: Dictionary = b.get("files", {})
	var la: Dictionary = a.get("ledger", {})
	var lb: Dictionary = b.get("ledger", {})
	var ledger := {}
	for k in la:
		ledger[k] = ledger_merge(la[k], lb.get(k, {}))
	for k in lb:
		if not la.has(k):
			ledger[k] = ledger_merge({}, lb[k])
	var ea: Dictionary = a.get("epochs", {})
	var eb: Dictionary = b.get("epochs", {})
	var epochs := {}
	for k in ea:
		epochs[k] = maxi(int(ea[k]), int(eb.get(k, 0)))
	for k in eb:
		if not ea.has(k):
			epochs[k] = int(eb[k])

	var files := {}
	var names: Array = fa.keys()
	for f in fb:
		if not names.has(f):
			names.append(f)
	for f in names:
		var sa: Dictionary = fa.get(f, {})
		var sb: Dictionary = fb.get(f, {})
		var out := {}
		var secs: Array = sa.keys()
		for s in sb:
			if not secs.has(s):
				secs.append(s)
		for s in secs:
			var ka: Variant = sa.get(s, {})
			var kb: Variant = sb.get(s, {})
			if typeof(ka) != TYPE_DICTIONARY:
				ka = {}
			if typeof(kb) != TYPE_DICTIONARY:
				kb = {}
			var sec := {}
			var keys: Array = ka.keys()
			for k in kb:
				if not keys.has(k):
					keys.append(k)
			for k in keys:
				var va: Variant = ka.get(k)
				var vb: Variant = kb.get(k)
				match rule(f, s, k):
					"local":
						sec[k] = vb if va == null else va
					"levels":
						var ea_l := int(ea.get(LEVELS, 0))
						var eb_l := int(eb.get(LEVELS, 0))
						var da: Dictionary = va if typeof(va) == TYPE_DICTIONARY else {}
						var db: Dictionary = vb if typeof(vb) == TYPE_DICTIONARY else {}
						if ea_l > eb_l:
							sec[k] = da.duplicate()
						elif eb_l > ea_l:
							sec[k] = db.duplicate()
						else:
							sec[k] = deep(da, db)
					"counter", "balance":
						sec[k] = 0  # se calcula abajo, con el ledger
					_:
						sec[k] = deep(va, vb)
			out[s] = sec
		files[f] = out
	# contadores y cartera desde el ledger
	for path in SCHEMA:
		var r: String = SCHEMA[path]
		if r == "counter":
			if _path_get(fa, path) != null or _path_get(fb, path) != null or ledger.has(path):
				_path_set(files, path, ledger_value(ledger.get(path, {})) + rewards(files, path, reward))
		elif r == "balance":
			if _path_get(fa, path) != null or _path_get(fb, path) != null or ledger.has(path):
				var q := ledger_value(ledger.get(path, {})) + rewards(files, path, reward)
				_path_set(files, path, maxi(0, q - int(spent.call(_levels(files)))))
	return {"v": FORMAT, "files": files, "ledger": ledger, "epochs": epochs}
