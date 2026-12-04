class_name Changelog
## Notas de parche (res://data/changelog.json). Es la única fuente de verdad de
## la versión del juego: la versión actual es la primera entrada publicada (sin
## "pending"). Sin dependencias de la UI, para poder probarlo en los tests.
##
## Formato: {"entries": [{"version": "0.10.2", "date": "2026-12-04",
##   "title": "...", "notes": ["...", ...]}, ...]}, de la más reciente a la más
## antigua. Una entrada con "pending": true (arriba del todo) es la próxima
## versión en preparación: no se enseña en el menú ni cuenta como actual.

const PATH := "res://data/changelog.json"
const MONTHS := ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"]


## Entradas del archivo tal cual (vacío si falta o no se puede leer).
static func load_entries(path := PATH) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary and parsed.get("entries") is Array:
		return parsed["entries"]
	return []


## Solo las versiones publicadas, de la más reciente a la más antigua.
static func released(entries: Array = load_entries()) -> Array:
	return entries.filter(func(e): return e is Dictionary and not e.get("pending", false))


## Versión actual del juego ("0.10.2"), o "" si el archivo está mal.
static func current_version(entries: Array = load_entries()) -> String:
	var r := released(entries)
	return str(r[0].get("version", "")) if not r.is_empty() else ""


## "0.10.2" → [0, 10, 2]; [] si no es X.Y.Z.
static func parse_version(v: String) -> Array:
	var parts := v.split(".")
	if parts.size() != 3:
		return []
	var out := []
	for p in parts:
		if not p.is_valid_int() or int(p) < 0:
			return []
		out.append(int(p))
	return out


## <0 si a es anterior a b, 0 si son iguales, >0 si es posterior.
static func compare(a: String, b: String) -> int:
	var pa := parse_version(a)
	var pb := parse_version(b)
	for i in 3:
		if pa[i] != pb[i]:
			return pa[i] - pb[i]
	return 0


## "2026-12-04" → "4 dic 2026" ("" si no es una fecha).
static func date_text(iso: String) -> String:
	var p := iso.split("-")
	if p.size() != 3 or not p[1].is_valid_int() or int(p[1]) < 1 or int(p[1]) > 12:
		return ""
	return "%d %s %s" % [int(p[2]), MONTHS[int(p[1]) - 1], p[0]]


## Errores de formato y orden (vacío si todo está bien).
static func validate(entries: Array) -> Array:
	var errs := []
	if entries.is_empty():
		errs.append("changelog: no hay entradas")
	var prev := ""
	var prev_date := ""
	var seen_released := false
	for i in entries.size():
		var e: Variant = entries[i]
		if not e is Dictionary:
			errs.append("changelog[%d]: no es un objeto" % i)
			continue
		var v := str(e.get("version", ""))
		var where := "changelog %s" % (v if v != "" else "[%d]" % i)
		if parse_version(v).is_empty():
			errs.append("%s: la versión debe ser X.Y.Z" % where)
			continue
		var pending: bool = e.get("pending", false)
		if pending and seen_released:
			errs.append("%s: las entradas pendientes van arriba del todo" % where)
		if not pending:
			seen_released = true
			var d := str(e.get("date", ""))
			if date_text(d) == "" or d.length() != 10:
				errs.append("%s: fecha AAAA-MM-DD obligatoria" % where)
			elif prev_date != "" and d > prev_date:
				errs.append("%s: fecha posterior a la de la entrada de arriba" % where)
			else:
				prev_date = d
		if str(e.get("title", "")).strip_edges() == "":
			errs.append("%s: falta 'title'" % where)
		var notes: Variant = e.get("notes")
		if not notes is Array or notes.is_empty():
			errs.append("%s: 'notes' debe ser una lista con al menos una nota" % where)
		else:
			for n in notes:
				if not n is String or n.strip_edges() == "":
					errs.append("%s: hay una nota vacía o que no es texto" % where)
		if prev != "" and compare(v, prev) >= 0:
			errs.append("%s: debe ir debajo de %s (más reciente arriba, sin repetir)" % [where, prev])
		prev = v
	if not seen_released and not entries.is_empty():
		errs.append("changelog: no hay ninguna versión publicada")
	return errs
