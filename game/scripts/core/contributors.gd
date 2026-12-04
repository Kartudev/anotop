class_name Contributors
## Lista de contribuidores (res://data/contributors.json) para la pantalla
## Contribuir. La genera el CI en cada release (tools/update_contributors.py);
## el juego nunca llama a la API de GitHub (la CSP solo deja connect-src 'self').
## Sin dependencias de la UI, para poder probarlo en los tests.
##
## Formato: {"updated": "2026-12-04", "contributors": [{"login": "Kartudev",
##   "contributions": 102}, ...]}, de más a menos aportaciones.

const PATH := "res://data/contributors.json"
const OWNER := "Kartudev"
const PROFILE_URL := "https://github.com/Kartudev"
const REPO_URL := "https://github.com/Kartudev/anotop"
const CONTRIBUTING_URL := "https://github.com/Kartudev/anotop/blob/main/CONTRIBUTING.md"
## Nombres de usuario de GitHub: letras, números y guiones (máx. 39).
const LOGIN_RE := "^[A-Za-z0-9](?:[A-Za-z0-9-]{0,38})$"


## El archivo tal cual (diccionario vacío si falta o no es JSON).
static func load_file(path := PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


## Contribuidores válidos, de más a menos aportaciones (los raros se descartan,
## los bots también). Nunca vacío: si el archivo está mal, al menos el autor.
static func list(data: Dictionary = load_file()) -> Array:
	var re := RegEx.create_from_string(LOGIN_RE)
	var out := []
	var seen := {}
	var raw: Variant = data.get("contributors", [])
	if raw is Array:
		for c in raw:
			if not c is Dictionary:
				continue
			var login := str(c.get("login", ""))
			var n: Variant = c.get("contributions", 0)
			if re.search(login) == null or login.to_lower() in seen or not (n is float or n is int):
				continue
			seen[login.to_lower()] = true
			out.append({"login": login, "contributions": maxi(0, int(n))})
	if out.is_empty():
		out.append({"login": OWNER, "contributions": 0})
	out.sort_custom(func(a, b): return a["contributions"] > b["contributions"] if a["contributions"] != b["contributions"] else a["login"].nocasecmp_to(b["login"]) < 0)
	return out


static func profile_url(login: String) -> String:
	return "https://github.com/" + login


## Errores de formato (vacío si todo está bien).
static func validate(data: Dictionary) -> Array:
	var errs := []
	var raw: Variant = data.get("contributors")
	if not raw is Array or raw.is_empty():
		return ["contributors: falta la lista 'contributors' (al menos un elemento)"]
	var re := RegEx.create_from_string(LOGIN_RE)
	for i in raw.size():
		var c: Variant = raw[i]
		if not c is Dictionary:
			errs.append("contributors[%d]: no es un objeto" % i)
			continue
		if re.search(str(c.get("login", ""))) == null:
			errs.append("contributors[%d]: 'login' no es un usuario de GitHub" % i)
		var n: Variant = c.get("contributions")
		if not (n is float or n is int) or n < 0:
			errs.append("contributors[%d]: 'contributions' debe ser un número ≥ 0" % i)
	return errs
