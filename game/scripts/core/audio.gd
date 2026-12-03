extends Node
## Autoload "Audio": música y efectos, orientados a datos (res://data/audio.json).
##   - Buses Musica, Efectos y Voz (colgando de Master); el volumen de cada uno
##     lo pone Settings (guardado en local).
##   - Música por pantalla (screen("menu")), por fase (stage_music) y la del jefe,
##     con fundido cruzado; los jingles (victoria/derrota) suenan una vez.
##   - Efectos con tope de copias a la vez, tiempo mínimo entre dos y variación
##     de tono, para que cientos de golpes por segundo no saturen. Los de un mismo
##     grupo (la interfaz) no se pisan salvo que llegue uno de más prioridad.
##   - En el navegador no suena nada hasta la primera pulsación del jugador
##     (política de autoplay); la música pedida antes arranca entonces.
##   - Los botones suenan solos al pulsarlos y al pasar por encima o moverse
##     con teclado/mando (se engancha a todo BaseButton que entra en el árbol).

const DATA := "res://data/audio.json"
const BUSES := ["Musica", "Efectos", "Voz"]
const SILENT_DB := -60.0

var cfg: Dictionary = {}
## Hasta la primera pulsación en web no se reproduce nada.
var unlocked := not OS.has_feature("web")
## Pista que debería sonar (aunque aún no haya arrancado por el autoplay).
var music_id := ""
## Veces que ha sonado cada efecto (para tests y depuración).
var played: Dictionary = {}

var _players: Array[AudioStreamPlayer] = []  # dos, para el fundido cruzado
var _cur := 0
var _pools: Dictionary = {}  # id de efecto -> Array[AudioStreamPlayer]
var _last: Dictionary = {}  # id de efecto -> ms de la última vez
var _groups: Dictionary = {}  # grupo -> {"t": ms, "prio": int, "player": AudioStreamPlayer}
var _streams: Dictionary = {}  # ruta -> AudioStream
var _nav_input := false  # la última entrada fue de teclado/mando (para el sonido de foco)
var _warned: Dictionary = {}


func _ready() -> void:
	if not _players.is_empty():
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	var f := FileAccess.open(DATA, FileAccess.READ)
	if f:
		var parsed = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			cfg = parsed
	if cfg.is_empty():
		push_error("Audio: no se pudo leer %s" % DATA)
	_ensure_buses()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Musica"
		p.volume_db = SILENT_DB
		add_child(p)
		_players.append(p)
	get_tree().node_added.connect(_on_node_added)


## Crea los buses que falten subiendo AudioServer.bus_count, NUNCA con add_bus():
## en web (modo «sample», Godot 4.7.2) add_bus() llama a GodotAudio.Bus.addAt(-1),
## que mete el bus nuevo delante de Master en el lado JS; los índices de JS y C++
## dejan de coincidir, los envíos forman un ciclo y Web Audio silencia TODO el
## audio. bus_count usa Bus.setCount, que los añade en orden al final.
func _ensure_buses() -> void:
	var missing: Array[String] = []
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			missing.append(b)
	if missing.is_empty():
		return
	var first := AudioServer.bus_count
	AudioServer.bus_count = first + missing.size()
	for i in missing.size():
		AudioServer.set_bus_name(first + i, missing[i])
		AudioServer.set_bus_send(first + i, "Master")


## Volumen lineal 0..1 de un bus (0 = silenciado).
func set_bus_volume(bus: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx == -1:
		return
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.001)))


func _input(event: InputEvent) -> void:
	var pressed := false
	if event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventJoypadButton:
		pressed = event.is_pressed()
		_nav_input = event is InputEventJoypadButton
	elif event is InputEventKey:
		pressed = event.is_pressed()
		_nav_input = true
	elif event is InputEventMouseMotion:
		_nav_input = false
	if pressed and not unlocked:
		unlocked = true
		if music_id != "":
			_start_music(music_id, true)


# ---------------------------------------------------------------- música

## Música de una pantalla ("menu", "select", "win", "lose"; ver audio.json).
func screen(id: String) -> void:
	music(str(cfg.get("screens", {}).get(id, "")))


## Música de una fase (o la de por defecto).
func stage_music(stage_id: String) -> void:
	var st: Dictionary = cfg.get("stages", {})
	music(str(st.get(stage_id, st.get("default", ""))))


func boss_music() -> void:
	music(str(cfg.get("boss", "")))


## Cambia de pista con fundido; "" la para. Si ya suena esa, no hace nada.
func music(id: String) -> void:
	if id == music_id:
		return
	music_id = id
	if not unlocked:
		return
	_start_music(id, false)


func _start_music(id: String, instant: bool) -> void:
	var fade := 0.0 if instant else float(cfg.get("fade", 0.7))
	var old := _players[_cur]
	if old.playing:
		_fade(old, SILENT_DB, fade, true)
	if id == "" or not cfg.get("music", {}).has(id):
		if id != "":
			_warn("música desconocida: " + id)
		return
	var m: Dictionary = cfg["music"][id]
	var stream := _stream(str(m["file"]))
	if stream == null:
		return
	_cur = 1 - _cur
	var p := _players[_cur]
	p.stop()
	if "loop" in stream:
		stream.set("loop", bool(m.get("loop", true)))
	p.stream = stream
	var target := float(m.get("volume_db", 0.0))
	p.volume_db = SILENT_DB if fade > 0.0 else target
	p.play()
	if fade > 0.0:
		_fade(p, target, fade * 0.6, false)


func _fade(p: AudioStreamPlayer, to_db: float, secs: float, stop_after: bool) -> void:
	if secs <= 0.0:
		p.volume_db = to_db
		if stop_after:
			p.stop()
		return
	var tw := create_tween()
	tw.tween_property(p, "volume_db", to_db, secs)
	if stop_after:
		tw.tween_callback(func():
			if p != _players[_cur] or p.volume_db <= SILENT_DB + 1.0:
				p.stop())


# ---------------------------------------------------------------- efectos

## Lanza un efecto de audio.json. Devuelve si ha sonado (false si lo frena el
## tope de copias, el tiempo mínimo, el grupo o el autoplay).
func sfx(id: String, pitch := 1.0) -> bool:
	var all: Dictionary = cfg.get("sfx", {})
	if not all.has(id):
		_warn("efecto desconocido: " + id)
		return false
	if not unlocked:
		return false
	var d: Dictionary = all[id]
	var now := Time.get_ticks_msec()
	var cd := int(float(d.get("cooldown", 0.05)) * 1000.0)
	if _last.has(id) and now - int(_last[id]) < cd:
		return false
	var group := str(d.get("group", ""))
	var prio := int(d.get("priority", 0))
	if group != "" and _groups.has(group):
		var g: Dictionary = _groups[group]
		if now - int(g["t"]) < cd:
			if prio <= int(g["prio"]):
				return false
			var gp: AudioStreamPlayer = g["player"]
			if is_instance_valid(gp):
				gp.stop()
	var p := _free_player(id, d)
	if p == null:
		return false
	var spread := float(d.get("pitch", 0.0))
	p.pitch_scale = maxf(0.05, pitch * (1.0 + randf_range(-spread, spread)))
	p.volume_db = float(d.get("volume_db", 0.0))
	p.play()
	_last[id] = now
	if group != "":
		_groups[group] = {"t": now, "prio": prio, "player": p}
	played[id] = int(played.get(id, 0)) + 1
	return true


func _free_player(id: String, d: Dictionary) -> AudioStreamPlayer:
	if not _pools.has(id):
		var stream := _stream(str(d["file"]))
		if stream == null:
			return null
		var pool: Array[AudioStreamPlayer] = []
		for i in maxi(1, int(d.get("voices", 1))):
			var p := AudioStreamPlayer.new()
			p.stream = stream
			p.bus = str(d.get("bus", "Efectos"))
			add_child(p)
			pool.append(p)
		_pools[id] = pool
	for p: AudioStreamPlayer in _pools[id]:
		if not p.playing:
			return p
	return null


func _stream(path: String) -> AudioStream:
	if not _streams.has(path):
		var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
		if s == null:
			_warn("no existe " + path)
		_streams[path] = s
	return _streams[path]


func _warn(msg: String) -> void:
	if not _warned.has(msg):
		_warned[msg] = true
		push_warning("Audio: " + msg)


# ---------------------------------------------------------------- botones

func _on_node_added(n: Node) -> void:
	if n is BaseButton and not n.has_meta("sin_sonido"):
		var b: BaseButton = n
		b.pressed.connect(func(): sfx("ui_pulsar"))
		b.mouse_entered.connect(func():
			if not b.disabled:
				sfx("ui_foco"))
		b.focus_entered.connect(func():
			if _nav_input:
				sfx("ui_foco"))
