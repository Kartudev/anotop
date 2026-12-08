extends Node
## Autoload "CloudSave": guardado en la nube con un código de sincronización
## (sin datos personales) o con una cuenta de Google (opcional), y la
## clasificación global. API del Worker en /api (mismo origen que el juego).
## Reglas de fusión en CloudMerge (cloud_merge.gd).
##
## Con Google, la sesión va en una cookie HttpOnly que el navegador manda sola:
## aquí solo se recuerda que se está en ese modo (`google`). Al entrar se funde
## el progreso de aquí y el del código (si lo había) con el de la cuenta.
##
## El guardado local (progreso.cfg y la guía de ajustes.cfg) sigue siendo la
## copia de trabajo y el respaldo sin conexión; la nube es una copia más que se
## fusiona con él:
##   - al abrir el juego, si hay código vinculado: descarga, fusiona y sube;
##   - tras cada cambio del progreso (fin de partida, compra, logro...: la señal
##     Meta.changed), con un retardo de DEBOUNCE s para agrupar cambios;
##   - si falla la red, lo reintenta cada RETRY s mientras quede algo por subir.
## Solo funciona en el export Web (o con --nube=<origen>, para probar contra
## `wrangler dev`); en el editor y en headless no hace nada.
## Lo propio (código, id de este dispositivo, última versión sincronizada) va en
## user://nube.cfg.

signal status_changed
## Cambió lo que se sabe de la cuenta (Google disponible, apodo, modo).
signal account_changed

enum Status { OFF, SYNCING, OK, OFFLINE, ERROR }

const PATH := "user://nube.cfg"
const DEBOUNCE := 4.0
const RETRY := 60.0
const TIMEOUT := 15.0
## Fotogramas mínimos antes de dar una petición por vencida.
const TIMEOUT_FRAMES := 30
## La regla WAF del sitio admite 10 peticiones a /api/ cada 10 s por IP: el
## juego se queda por debajo (BURST cada WINDOW_MS) y las demás esperan.
const BURST := 7
const WINDOW_MS := 10500
## Vida de una clasificación ya descargada.
const BOARD_TTL_MS := 60000
const EXPIRED := "La sesión de Google ha caducado: vuelve a entrar"
const PREFIXES := [
	"VOTO", "URNA", "MITIN", "ESCANO", "PACTO", "CARGO", "BANCADA", "DEBATE",
	"PERRO", "CHARCO", "MOCION", "CENSO", "LISTA", "SOBRE", "PAPELETA", "CAMPANA",
	"BANDERA", "TERTULIA", "PORTAVOZ", "ESCOLTA", "COCHE", "YATE", "TRENES", "FAVOR",
	"COMISION", "DIETA", "AFORADO", "SENADO", "CONGRESO", "ALCALDE", "MINISTRO", "DECRETO",
]
const ALPHABET := "23456789ABCDEFGHJKMNPQRSTVWXYZ"

## Ruta alternativa (los tests no tocan el archivo del jugador).
var path := PATH
## ¿Hay nube? (export Web o --nube=<origen>)
var enabled := false
## Origen de la API ("https://jugar.anotop.app"); las rutas son /api/...
var origin := ""
var code := ""
## Modo cuenta de Google (el código, si lo había, se conserva pero no se usa).
var google := false
## En modo Google: ¿ya se han pasado el progreso y las marcas del código?
var code_merged := false
## ¿Ofrece el servidor entrar con Google? (se sabe tras fetch_account)
var google_available := false
## ¿Sigue abierta la sesión de Google? (última respuesta de fetch_account)
var _session_open := false
## Apodo de la clasificación ("" = no se sabe o no hay).
var nickname := ""
## Resultado de volver de Google ("ok", "error", "cancel", "full"), sin leer aún.
var login_result := ""
## Versión del guardado en el servidor la última vez que se sincronizó.
var version := 0
var device := ""
## Último blob fusionado y escrito en local (empty_blob si nunca).
var base_blob: Dictionary = CloudMerge.empty_blob()
var status := Status.OFF
var last_error := ""
## Hora (unix) de la última sincronización buena en esta sesión.
var last_ok := 0.0

var _busy := false
var _again := false
var _dirty := false
var _applying := false
var _debounce: Timer
var _retry: Timer
var _sent: Array = []
var _boards: Dictionary = {}
var _run_token := ""
var _run_seq := 0


func _ready() -> void:
	# también con el juego en pausa (fin de partida, menú de pausa): si no, las
	# peticiones (nodos hijos) se quedan congeladas
	process_mode = Node.PROCESS_MODE_ALWAYS
	_debounce = _timer(DEBOUNCE, sync_now)
	_retry = _timer(RETRY, func():
		if _dirty or status == Status.OFFLINE:
			sync_now())
	origin = _detect_origin()
	enabled = origin != ""
	load_state()
	if not enabled:
		return
	var meta := get_node_or_null("/root/Meta")
	if meta:
		meta.changed.connect(_on_local_change)
	var back := _take_login_result()
	if back != "":
		_finish_login.call_deferred(back)
	elif is_linked():
		_set_status(Status.SYNCING)
		sync_now.call_deferred()


## Al volver de Google la URL trae ?login=...; se lee una vez y se limpia.
func _take_login_result() -> String:
	if not OS.has_feature("web"):
		return ""
	var loc: JavaScriptObject = JavaScriptBridge.get_interface("location")
	var q := str(loc.search) if loc else ""
	if not q.begins_with("?login="):
		return ""
	var history: JavaScriptObject = JavaScriptBridge.get_interface("history")
	if history:
		history.replaceState(null, "", str(loc.pathname))
	var r := q.trim_prefix("?login=")
	return r if r in ["ok", "error", "cancel", "full"] else ""


func _timer(wait: float, cb: Callable) -> Timer:
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = wait
	t.process_mode = Node.PROCESS_MODE_ALWAYS
	t.timeout.connect(cb)
	add_child(t)
	return t


func _detect_origin() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--nube="):
			return a.trim_prefix("--nube=").trim_suffix("/")
	if OS.has_feature("web"):
		# sin JavaScriptBridge.eval: la CSP del sitio no permite 'unsafe-eval'
		var loc: JavaScriptObject = JavaScriptBridge.get_interface("location")
		return str(loc.origin) if loc else ""
	return ""


## ¿Hay identidad en la nube (cuenta o código)?
func is_linked() -> bool:
	return google or code != ""


## Ruta del guardado de la identidad en uso.
func _save_route() -> String:
	return "/api/save/me" if google else "/api/save/" + code.uri_encode()


## Cabeceras que identifican (con Google basta la cookie del navegador).
func _id_headers() -> PackedStringArray:
	if google or code == "":
		return PackedStringArray()
	return PackedStringArray(["X-Anotop-Code: " + code])


# --- Cuenta de Google -------------------------------------------------------------

## Entrar solo se puede en el navegador (redirección y cookie).
func can_google() -> bool:
	return enabled and google_available and OS.has_feature("web")


## Se va a Google; la vuelta recarga el juego (ver _take_login_result).
func login_google() -> void:
	var loc: JavaScriptObject = JavaScriptBridge.get_interface("location") if OS.has_feature("web") else null
	if loc:
		loc.assign(origin + "/api/auth/google/start")


func _finish_login(result: String) -> void:
	if result == "ok" and await fetch_account() and _session_open:
		google = true
		code_merged = false
		_reset_remote()
		save_state()
		sync_now()
	else:
		if result == "ok":
			result = "error"
		if is_linked():
			sync_now()
	login_result = result
	account_changed.emit()


## Pregunta si hay Google, si la sesión sigue abierta y el apodo.
func fetch_account() -> bool:
	if not enabled:
		return false
	var res := await _request(HTTPClient.METHOD_GET, "/api/account", null, _id_headers())
	if int(res["code"]) != 200 or typeof(res["body"]) != TYPE_DICTIONARY:
		return false
	google_available = res["body"].get("google_enabled") == true
	_session_open = res["body"].get("google") == true
	_set_nick(res["body"].get("nickname"))
	account_changed.emit()
	return true


func _set_nick(v: Variant) -> void:
	nickname = str(v).substr(0, 16) if typeof(v) == TYPE_STRING else ""


## Olvida lo sabido del guardado remoto (se cambia de identidad).
func _reset_remote() -> void:
	version = 0
	last_ok = 0.0
	_dirty = false
	for t: Timer in [_debounce, _retry]:
		if t:  # sin _ready (tests) no hay
			t.stop()
	_boards.clear()
	_run_token = ""


func _leave_google() -> void:
	google = false
	code_merged = false
	nickname = ""
	_reset_remote()
	save_state()
	account_changed.emit()


## Cierra la sesión (el progreso de aquí se queda). Si había código, se sigue
## con él. Devuelve {ok, message}.
func logout() -> Dictionary:
	var res := await _request(HTTPClient.METHOD_POST, "/api/auth/logout", {})
	if int(res["code"]) != 200:
		return {"ok": false, "message": "No se pudo cerrar la sesión (¿sin conexión?)"}
	_leave_google()
	if code != "":
		sync_now()
	else:
		_set_status(Status.OFF)
	return {"ok": true, "message": "Sesión cerrada. Tu progreso sigue aquí."}


## Borra de la nube la cuenta y el código de este dispositivo, con su guardado y
## sus marcas. El progreso local no se toca. Devuelve {ok, message}.
func delete_account() -> Dictionary:
	var fail := {"ok": false, "message": "No se pudo borrar (¿sin conexión?)"}
	if not is_linked() or _busy:
		return fail
	if google:
		if not await fetch_account():
			return fail
		if not _session_open:
			_session_lost()
			return {"ok": false, "message": EXPIRED}
	var headers := PackedStringArray()
	if code != "":
		headers.append("X-Anotop-Code: " + code)
	var res := await _request(HTTPClient.METHOD_DELETE, "/api/account", {}, headers)
	# 401: el servidor ya no conoce esa identidad
	if int(res["code"]) != 200 and int(res["code"]) != 401:
		return fail
	code = ""
	_leave_google()
	_set_status(Status.OFF)
	return {"ok": true, "message": "Borrado de la nube. Tu progreso sigue en este dispositivo."}


func _session_lost() -> void:
	_leave_google()
	_set_status(Status.ERROR, EXPIRED)


## Primera sincronización tras entrar con Google teniendo código: se funde lo
## del código con lo de aquí y sus marcas pasan a la cuenta.
func _merge_code() -> bool:
	var headers := PackedStringArray(["X-Anotop-Code: " + code])
	var got := await _request(HTTPClient.METHOD_GET, "/api/save/" + code.uri_encode())
	if int(got["code"]) == 404:
		code = ""
		save_state()
		return true
	if not _handle_fail(got):
		return false
	_apply(CloudMerge.merge(local_blob(), CloudMerge.sanitize(got["body"].get("data")), spent, reward()))
	var res := await _request(HTTPClient.METHOD_POST, "/api/account/link", {}, headers)
	if int(res["code"]) == 401:
		_session_lost()
		return false
	if not _handle_fail(res):
		return false
	_set_nick(res["body"].get("nickname"))
	code_merged = true
	save_state()
	account_changed.emit()
	return true


# --- Clasificación ----------------------------------------------------------------

## Tabla `who` ("global" o id de candidato) en `mode` ("normal" o "endless").
## Devuelve la respuesta del servidor o {} si no se pudo.
func fetch_board(who: String, mode: String) -> Dictionary:
	if not enabled:
		return {}
	var key := who + ":" + mode
	if _boards.has(key) and Time.get_ticks_msec() - int(_boards[key][0]) < BOARD_TTL_MS:
		return _boards[key][1]
	var res := await _request(HTTPClient.METHOD_GET, "/api/leaderboard?who=%s&mode=%s" % [who.uri_encode(), mode], null, _id_headers())
	if int(res["code"]) != 200 or typeof(res["body"]) != TYPE_DICTIONARY:
		return {}
	var body: Dictionary = res["body"]
	if google and body.get("identified") != true:
		_session_lost()
	elif is_linked():
		_set_nick(body.get("nickname"))
	_boards[key] = [Time.get_ticks_msec(), body]
	return body


## Pone o cambia el apodo. Devuelve {ok, message}.
func set_nickname(text: String) -> Dictionary:
	if not is_linked():
		return {"ok": false, "message": "Primero crea un código o entra con Google"}
	var res := await _request(HTTPClient.METHOD_PUT, "/api/account/nickname", {"nickname": text}, _id_headers())
	var body: Variant = res["body"]
	if int(res["code"]) == 200 and typeof(body) == TYPE_DICTIONARY:
		_set_nick(body.get("nickname"))
		_boards.clear()
		account_changed.emit()
		return {"ok": true, "message": "Apodo guardado"}
	var why := "No se pudo guardar el apodo (¿sin conexión?)"
	if int(res["code"]) in [400, 403, 409, 429] and typeof(body) == TYPE_DICTIONARY:
		why = str(body.get("message", why)).substr(0, 80)
	return {"ok": false, "message": why}


## Pide el token de una partida que empieza (sin identidad, no hace nada; sin
## apodo, el servidor no lo da y no se publica).
func start_run(character: String, stage: String, endless: bool, limit_break: bool, slots: int) -> void:
	_run_token = ""
	_run_seq += 1
	var seq := _run_seq
	if not enabled or not is_linked():
		return
	var res := await _request(HTTPClient.METHOD_POST, "/api/run/start",
		{"character": character, "stage": stage, "endless": endless, "limit_break": limit_break, "slots": slots}, _id_headers())
	if seq == _run_seq and int(res["code"]) == 201 and typeof(res["body"]) == TYPE_DICTIONARY:
		_run_token = str(res["body"].get("token", ""))


## Sube la marca de la partida (una vez; reintenta si no hay red).
func finish_run(time: float, kills: int) -> void:
	var body := {"token": _run_token, "time": time, "kills": kills}
	var headers := _id_headers()
	_run_token = ""
	if body["token"] == "" or time < 1.0:
		return
	for attempt in 3:
		var res := await _request(HTTPClient.METHOD_POST, "/api/run/finish", body, headers)
		var c := int(res["code"])
		if c != 0 and c != 429 and c < 500:
			if c == 200:
				_boards.clear()
			print("[clasificación] marca enviada: %d" % c)
			return
		await get_tree().create_timer(20.0, true, false, true).timeout


# --- Estado propio (nube.cfg) -----------------------------------------------------

func load_state() -> void:
	var cfg := ConfigFile.new()
	cfg.load(path)
	device = str(cfg.get_value("nube", "dispositivo", ""))
	if device == "":
		device = Crypto.new().generate_random_bytes(8).hex_encode()
	code = str(cfg.get_value("nube", "codigo", ""))
	google = bool(cfg.get_value("nube", "google", false))
	code_merged = bool(cfg.get_value("nube", "codigo_fusionado", false))
	version = int(cfg.get_value("nube", "version", 0))
	var b: Variant = CloudMerge.from_json(str(cfg.get_value("nube", "base", "")))
	base_blob = b if typeof(b) == TYPE_DICTIONARY else CloudMerge.empty_blob()
	# Si se cortó a medias una escritura (_apply), se termina o se descarta:
	# vale la fusión pendiente si los archivos ya la tienen.
	var p: Variant = CloudMerge.from_json(str(cfg.get_value("nube", "pendiente", "")))
	if typeof(p) == TYPE_DICTIONARY:
		if _same_quantities(capture(), p.get("files", {})):
			base_blob = p
		save_state()
	if not cfg.has_section_key("nube", "dispositivo"):
		save_state()


func save_state(pending: Variant = null) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("nube", "dispositivo", device)
	cfg.set_value("nube", "codigo", code)
	cfg.set_value("nube", "google", google)
	cfg.set_value("nube", "codigo_fusionado", code_merged)
	cfg.set_value("nube", "version", version)
	cfg.set_value("nube", "base", CloudMerge.to_json(base_blob))
	if pending != null:
		cfg.set_value("nube", "pendiente", CloudMerge.to_json(pending))
	cfg.save(path)


func _same_quantities(a: Dictionary, b: Dictionary) -> bool:
	for p in CloudMerge.SCHEMA:
		if CloudMerge.SCHEMA[p] in ["counter", "balance"]:
			if CloudMerge.quantity(a, p, spent, reward()) != CloudMerge.quantity(b, p, spent, reward()):
				return false
	return true


# --- Archivos locales -------------------------------------------------------------

func _file_path(file: String) -> String:
	var n := get_node_or_null("/root/Meta" if file == "progreso" else "/root/Settings")
	if n:
		return n.path
	return "user://progreso.cfg" if file == "progreso" else "user://ajustes.cfg"


## Lo sincronizado tal como está ahora en local.
func capture() -> Dictionary:
	var out := {}
	for f in CloudMerge.FILES:
		var d := CloudMerge.read_cfg(_file_path(f), CloudMerge.FILES[f])
		if not d.is_empty():
			out[f] = d
	return out


func _db() -> GameData:
	var meta := get_node_or_null("/root/Meta")
	return meta._db() if meta else GameData.new().load_all()


## Comisiones que paga cada logro (no se cobran dos veces al fusionar).
func reward() -> int:
	return _db().achievement_reward()


## Comisiones gastadas en unas mejoras (mismo cálculo que Meta.spent()).
## Cada mejora cuenta hasta su tope (GameData.meta_level): un guardado remoto
## con compras disparatadas no hace bucles enormes ni desborda el precio.
func spent(levels: Dictionary) -> int:
	return _db().meta_spent(levels)


## Escribe la fusión en local (y recarga Meta y Settings si ha cambiado algo).
func _apply(merged: Dictionary) -> void:
	save_state(merged)
	var now := capture()
	var files: Dictionary = merged.get("files", {})
	for f in files:
		if CloudMerge.to_json(files[f]) == CloudMerge.to_json(now.get(f, {})):
			continue
		CloudMerge.write_cfg(_file_path(f), files[f], CloudMerge.FILES[f].is_empty())
		var n := get_node_or_null("/root/Meta" if f == "progreso" else "/root/Settings")
		if n:
			_applying = true
			n.load_file()
			n.changed.emit()
			_applying = false
	base_blob = merged
	save_state()


## Blob local al día: lo de ahora más el ledger de la base.
func local_blob() -> Dictionary:
	return CloudMerge.fold_local(capture(), base_blob, device, spent, reward())


# --- Sincronización ---------------------------------------------------------------

func _on_local_change() -> void:
	if _applying or not is_linked():
		return
	_dirty = true
	_debounce.start()


## Sincroniza ya (descarga si hace falta, fusiona, escribe en local y sube).
func sync_now() -> void:
	if not enabled or not is_linked():
		return
	if _busy:
		_again = true
		return
	_busy = true
	_debounce.stop()
	_set_status(Status.SYNCING)
	if not google or code == "" or code_merged or await _merge_code():
		if is_linked():
			await _sync_cycle(null, 0)
	_busy = false
	if _again:
		_again = false
		sync_now()


## Una vuelta: con `remote` (y su versión) fusiona contra eso; sin él, descarga
## primero si es la primera vez en esta sesión y si no fusiona contra la base.
func _sync_cycle(remote: Variant, ver: int) -> bool:
	if remote == null and last_ok == 0.0:
		var got := await _request(HTTPClient.METHOD_GET, _save_route())
		if not _handle_fail(got):
			return false
		remote = CloudMerge.sanitize(got["body"].get("data"))
		ver = _int(got["body"].get("version"))
	elif remote == null:
		ver = version
	for attempt in 4:
		var merged := CloudMerge.merge(local_blob(), remote if remote != null else base_blob, spent, reward())
		_apply(merged)
		if remote != null and CloudMerge.to_json(merged) == CloudMerge.to_json(remote):
			version = ver
			save_state()
			_ok()
			return true
		var put := await _request(HTTPClient.METHOD_PUT, _save_route(), {"version": ver, "data": merged})
		if int(put["code"]) == 409 and typeof(put["body"]) == TYPE_DICTIONARY:
			remote = CloudMerge.sanitize(put["body"].get("data"))
			ver = _int(put["body"].get("version"))
			continue
		if not _handle_fail(put):
			_dirty = true
			return false
		version = _int(put["body"].get("version"), ver + 1)
		save_state()
		_ok()
		return true
	_set_status(Status.OFFLINE, "Conflicto repetido")
	_dirty = true
	_retry.start()
	return false


## true si la respuesta es buena; si no, deja el estado de error y false.
func _handle_fail(res: Dictionary) -> bool:
	var c := int(res["code"])
	if c >= 200 and c < 300 and typeof(res["body"]) == TYPE_DICTIONARY:
		return true
	if c == 401 and google:
		_session_lost()
	elif c == 404 or c == 400:
		_set_status(Status.ERROR, "El código no existe en la nube")
	elif c == 429:
		_set_status(Status.OFFLINE, "Demasiadas peticiones; se reintentará")
		_retry.start()
	else:
		_set_status(Status.OFFLINE, "Sin conexión" if c == 0 else "Error del servidor (%d)" % c)
		_retry.start()
	return false


func _ok() -> void:
	_dirty = false
	last_ok = Time.get_unix_time_from_system()
	_set_status(Status.OK)


func _set_status(s: Status, err := "") -> void:
	status = s
	last_error = err
	status_changed.emit()


## Texto corto del estado para la interfaz.
func status_text() -> String:
	match status:
		Status.SYNCING:
			return "Sincronizando…"
		Status.OK:
			return "Guardado en la nube"
		Status.OFFLINE:
			return "Sin conexión: guardado solo aquí"
		Status.ERROR:
			return last_error
	return "Sin vincular: guardado solo aquí"


# --- Acciones de la interfaz ------------------------------------------------------

## Crea un código nuevo con el progreso de aquí. Devuelve {ok, message}.
func create_code() -> Dictionary:
	if not enabled:
		return {"ok": false, "message": "La nube solo funciona en el navegador"}
	if _busy or google:
		return {"ok": false, "message": "Espera, se está sincronizando"}
	_busy = true
	_set_status(Status.SYNCING)
	var blob := CloudMerge.merge(local_blob(), base_blob, spent, reward())
	var res := await _request(HTTPClient.METHOD_POST, "/api/save/new", {"data": blob})
	_busy = false
	var new_code := ""
	if int(res["code"]) == 201 and typeof(res["body"]) == TYPE_DICTIONARY:
		new_code = normalize_code(str(res["body"].get("code", "")))
	if new_code == "":
		if is_linked():
			_handle_fail(res)
		else:
			_set_status(Status.OFF)
		var why := "No se pudo crear el código (¿sin conexión?)"
		if int(res["code"]) == 429 or int(res["code"]) == 503:
			why = "La nube está saturada ahora mismo; prueba más tarde"
		return {"ok": false, "message": why}
	code = new_code
	nickname = ""
	_boards.clear()
	version = _int(res["body"].get("version"), 1)
	_apply(blob)
	_ok()
	return {"ok": true, "message": "Código creado"}


## Vincula este dispositivo a un código existente: descarga lo de la nube, lo
## fusiona con el progreso de aquí y sube el resultado. Devuelve {ok, message}.
func link_code(input: String) -> Dictionary:
	if not enabled:
		return {"ok": false, "message": "La nube solo funciona en el navegador"}
	var c := normalize_code(input)
	if google:
		return {"ok": false, "message": "Cierra antes la sesión de Google"}
	if c == "":
		return {"ok": false, "message": "Ese código no tiene el formato PALABRA-XXXX-XXXX-XXXX"}
	if _busy:
		return {"ok": false, "message": "Espera, se está sincronizando"}
	_busy = true
	_set_status(Status.SYNCING)
	var got := await _request(HTTPClient.METHOD_GET, "/api/save/" + c.uri_encode())
	if int(got["code"]) == 404:
		_busy = false
		_set_status(Status.ERROR if is_linked() else Status.OFF, "El código no existe en la nube")
		if is_linked():
			sync_now()
		return {"ok": false, "message": "Ese código no existe en la nube"}
	if int(got["code"]) != 200 or typeof(got["body"]) != TYPE_DICTIONARY:
		_busy = false
		_set_status(Status.OFFLINE if is_linked() else Status.OFF)
		return {"ok": false, "message": "No se pudo conectar con la nube"}
	code = c
	nickname = ""
	_boards.clear()
	version = _int(got["body"].get("version"))
	save_state()
	var ok: bool = await _sync_cycle(CloudMerge.sanitize(got["body"].get("data")), version)
	_busy = false
	return {"ok": ok, "message": "Progreso fusionado" if ok else status_text()}


## Deja de sincronizar (el progreso de aquí se queda como está).
func unlink() -> void:
	nickname = ""
	_boards.clear()
	_run_token = ""
	code = ""
	version = 0
	last_ok = 0.0
	_dirty = false
	_debounce.stop()
	_retry.stop()
	save_state()
	_set_status(Status.OFF)


## Forma canónica de un código (PALABRA-XXXX-XXXX-XXXX) o "" si no vale. Admite
## minúsculas, espacios y sin guiones. Igual que normalizeCode del Worker.
static func normalize_code(input: String) -> String:
	var s := ""
	for ch in input.to_upper():
		if (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9"):
			s += ch
	for p in PREFIXES:
		if not s.begins_with(p):
			continue
		var rest := s.substr(p.length())
		if rest.length() != 12:
			continue
		var ok := true
		for ch in rest:
			if not ALPHABET.contains(ch):
				ok = false
				break
		if ok:
			return "%s-%s-%s-%s" % [p, rest.substr(0, 4), rest.substr(4, 4), rest.substr(8, 4)]
	return ""


# --- Red --------------------------------------------------------------------------

## Entero de una respuesta del servidor (o `default` si no es un número finito).
static func _int(v: Variant, default := 0) -> int:
	if (typeof(v) == TYPE_INT) or (typeof(v) == TYPE_FLOAT and is_finite(v)):
		return int(clampf(float(v), 0.0, 2000000000.0))
	return default


## Petición JSON a la API. Devuelve {code (0 = sin red), body}.
func _request(method: int, route: String, body: Variant = null, extra := PackedStringArray()) -> Dictionary:
	await _throttle()
	var req := HTTPRequest.new()
	# en la web el navegador ya descomprime; si no, Godot lo intentaría otra vez
	req.accept_gzip = false
	add_child(req)
	var headers := PackedStringArray(["Accept: application/json"])
	headers.append_array(extra)
	var data := ""
	if body != null:
		headers.append("Content-Type: application/json")
		data = CloudMerge.to_json(body)
	var res: Array = []
	req.request_completed.connect(func(result: int, status_code: int, h: PackedStringArray, b: PackedByteArray):
		res.assign([result, status_code, h, b]))
	if req.request(origin + route, headers, method, data) != OK:
		req.queue_free()
		return {"code": 0, "body": null}
	# El límite se mide en tiempo real: HTTPRequest.timeout descuenta el delta de
	# cada fotograma y uno muy largo (el arranque) daba la petición por vencida.
	var started := Time.get_ticks_msec()
	var frames := 0
	while res.is_empty() and (frames < TIMEOUT_FRAMES or Time.get_ticks_msec() - started < TIMEOUT * 1000.0):
		await get_tree().process_frame
		frames += 1
	req.queue_free()
	if res.is_empty() or int(res[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"code": 0, "body": null}
	var text: String = (res[3] as PackedByteArray).get_string_from_utf8()
	return {"code": int(res[1]), "body": CloudMerge.from_json(text) if text != "" else null}


## Espera hasta que haya hueco bajo la regla WAF (ver BURST).
func _throttle() -> void:
	while true:
		var now := Time.get_ticks_msec()
		var wait := throttle_wait(_sent, now)
		if wait <= 0:
			_sent.append(now)
			return
		await get_tree().create_timer(wait / 1000.0, true, false, true).timeout


## Quita de `sent` (ms de cada petición) lo que ya salió de la ventana y
## devuelve cuántos ms hay que esperar para mandar otra (0 = ya).
static func throttle_wait(sent: Array, now: int) -> int:
	while not sent.is_empty() and now - int(sent[0]) >= WINDOW_MS:
		sent.pop_front()
	return 0 if sent.size() < BURST else WINDOW_MS - (now - int(sent[0]))
