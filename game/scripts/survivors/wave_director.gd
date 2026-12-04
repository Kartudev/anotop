class_name WaveDirector
extends RefCounted
## Oleadas, eventos, hordas, enjambres y escalado de una fase (data/stages/<id>.json):
##   waves:  entre "from" y "to" (s), cada "interval" s aparecen "count" enemigos
##           elegidos por peso de "enemies" (si hay menos de "max_alive" vivos).
##           "count" y "max_alive" se multiplican por la curva scaling.density.
##   events: en "time" aparecen "count" de "enemy" de golpe, en corro ("ring")
##           alrededor del jugador o por un borde ("edge"); "announce" se muestra.
##           Con "elite": true salen como élites (ver progression.elite).
##   hordes: picos periódicos: cada "every" s (desde "from") durante "duration"
##           s las oleadas salen "rate" veces más rápido y caben "alive_mult"
##           veces más enemigos. Se anuncian con "announce" (lista, en rueda).
##   swarms: enjambres periódicos: cada "every" s (desde "from") un corro de
##           "count" (curva por tiempo) enemigos a "radius" px que se cierra.
##   breakables: mantiene hasta "max" rompibles ("enemy") a entre "min_dist" y
##           "max_dist" px, uno cada "interval" s, por delante si te mueves.
##   scaling: curvas por tiempo [[s, valor], ...] (interpolación lineal):
##           hp, damage, speed (multiplicadores) y density (más enemigos);
##           hp_per_level suma vida por cada nivel del jugador por encima del 1;
##           max_enemies = tope de enemigos activos (los lejanos se reciclan);
##           max_enemies_mobile = el tope en móviles (World.low_end).
## Sin "scaling.hp", la vida crece como antes: x(1 + hp_growth_per_minute * min).
##   enemy_hp_mult: multiplica la vida de todo lo que sale en la fase (mapa 2: x2,
##           mapa 3: x4; los rompibles no).
##   boss_spike (de la fase o de data/meta.json): por cada jefe tumbado, la vida,
##           el daño, la densidad y la velocidad de lo que sale después se
##           multiplican por "hp", "damage", "density" y "speed" (se acumulan:
##           con 2 jefes, hp^2). Se anuncia con "announce" (lista, en rueda).
## Modos de partida (data/meta.json "modes", World.limit_break / endless):
##   limit_break: vida y daño de los rivales × enemy_hp / enemy_damage.
##   endless (modo ilimitado): pasado `duration`, las oleadas que llegaban al
##           final siguen, los eventos de los últimos "event_cycle" s (jefes y
##           élites incluidos) se repiten en bucle cada "event_cycle" s, y la
##           vida y el daño de lo que sale se multiplican por
##           hp_growth_per_minute^(minutos pasados de `duration`) y
##           damage_growth_per_minute^(...) (x1,4142/min = la vida se dobla cada 2 min).

const RING_RADIUS := 300.0

var w  # World
var waves: Array = []
var events: Array = []
var hp_growth := 0.0
var scaling: Dictionary = {}
var hordes: Dictionary = {}
var swarms: Dictionary = {}
var _acc := PackedFloat32Array()
var _carry := PackedFloat32Array()  # parte fraccionaria de count × densidad
var _next_event := 0
var breakables: Dictionary = {}
var _br_acc := 0.0
var _next_horde := INF
var _horde_left := 0.0
var _horde_n := 0
var _next_swarm := INF
var _swarm_n := 0
var enemy_hp_mult := 1.0
var spike: Dictionary = {}
## Modo ilimitado: eventos que se repiten pasado `duration` (los de los últimos
## event_cycle s), el siguiente de la lista y dónde empieza la vuelta actual.
var endless_cfg: Dictionary = {}
var _loop: Array = []
var _loop_i := 0
var _loop_base := 0.0
var _cycle := 300.0
var _stage_end := 600.0


func _init(stage: Dictionary, world) -> void:
	w = world
	waves = stage.get("waves", [])
	events = stage.get("events", []).duplicate()
	events.sort_custom(func(a, b): return float(a["time"]) < float(b["time"]))
	hp_growth = float(stage.get("hp_growth_per_minute", 0.0))
	scaling = stage.get("scaling", {})
	hordes = stage.get("hordes", {})
	swarms = stage.get("swarms", {})
	if not hordes.is_empty():
		_next_horde = float(hordes.get("from", 60))
	if not swarms.is_empty():
		_next_swarm = float(swarms.get("from", 60))
	enemy_hp_mult = float(stage.get("enemy_hp_mult", 1.0))
	spike = world.db.boss_spike(str(stage.get("id", ""))) if world.db else {}
	breakables = stage.get("breakables", {})
	_br_acc = float(breakables.get("interval", 0.0))  # el primero sale enseguida
	_acc.resize(waves.size())
	_acc.fill(0.0)
	_carry.resize(waves.size())
	_carry.fill(0.0)
	_stage_end = float(stage.get("duration", 600))
	if world.endless and world.db:
		endless_cfg = world.db.mode("endless")
		_cycle = maxf(10.0, float(endless_cfg.get("event_cycle", 300)))
		for ev in events:
			if float(ev["time"]) >= _stage_end - _cycle and float(ev["time"]) < _stage_end:
				_loop.append(ev)
		_loop_base = _stage_end


func skip_to(t: float) -> void:
	while _next_event < events.size() and float(events[_next_event]["time"]) < t:
		_next_event += 1
	if not hordes.is_empty():
		var every := maxf(1.0, float(hordes.get("every", 60)))
		while _next_horde < t:
			_next_horde += every
			_horde_n += 1
	if not swarms.is_empty():
		var every := maxf(1.0, float(swarms.get("every", 40)))
		while _next_swarm < t:
			_next_swarm += every
			_swarm_n += 1
	_run_loop(t, false)


## Modo ilimitado: lanza (o salta, con `fire` false) los eventos repetidos que
## ya tocan en el segundo `t`. La vuelta k lanza el evento de `time` en
## duration + k·cycle + (time − (duration − cycle)).
func _run_loop(t: float, fire := true) -> void:
	if _loop.is_empty() or t < _stage_end:
		return
	while true:
		var ev: Dictionary = _loop[_loop_i]
		var at := _loop_base + float(ev["time"]) - (_stage_end - _cycle)
		if at > t:
			return
		if fire:
			_event(ev)
		_loop_i += 1
		if _loop_i >= _loop.size():
			_loop_i = 0
			_loop_base += _cycle


## Modo ilimitado: multiplicador de `key` ("hp" o "damage") por los minutos
## pasados de `duration` (1 antes de llegar o sin el modo).
func endless_mult(key: String) -> float:
	if endless_cfg.is_empty() or w.time <= _stage_end:
		return 1.0
	return pow(float(endless_cfg.get(key + "_growth_per_minute", 1.0)), (w.time - _stage_end) / 60.0)


## Valor de la curva `curve` ([[t, v], ...], ordenada por t) en el segundo `t`:
## interpolación lineal; antes del primer punto o después del último, el extremo.
static func eval_curve(curve: Array, t: float, default := 1.0) -> float:
	if curve.is_empty():
		return default
	if t <= float(curve[0][0]):
		return float(curve[0][1])
	for k in range(1, curve.size()):
		var t1 := float(curve[k][0])
		if t <= t1:
			var t0 := float(curve[k - 1][0])
			var v0 := float(curve[k - 1][1])
			return v0 + (float(curve[k][1]) - v0) * (t - t0) / maxf(0.0001, t1 - t0)
	return float(curve[curve.size() - 1][1])


func curve(id: String, default := 1.0) -> float:
	return eval_curve(scaling.get(id, []), w.time, default)


## Multiplicador de vida de los enemigos que salen ahora (tiempo, nivel del
## jugador, mapa y jefes tumbados).
func hp_mult() -> float:
	var m: float = curve("hp") if scaling.has("hp") else 1.0 + hp_growth * w.time / 60.0
	m *= 1.0 + float(scaling.get("hp_per_level", 0.0)) * maxi(0, int(w.level) - 1)
	return m * enemy_hp_mult * spike_mult("hp") * float(w.mode_hp) * endless_mult("hp")


func damage_mult() -> float:
	return curve("damage") * spike_mult("damage") * float(w.mode_damage) * endless_mult("damage")


func speed_mult() -> float:
	return curve("speed") * spike_mult("speed")


func density() -> float:
	return curve("density") * spike_mult("density")


## Lo que multiplica la subida tras los jefes tumbados a `key` (hp, damage...).
func spike_mult(key: String) -> float:
	if int(w.boss_kills) <= 0:
		return 1.0
	return pow(float(spike.get(key, 1.0)), int(w.boss_kills))


## Lo llama World al caer un jefe (ya contado en w.boss_kills): avisa de la subida.
func on_boss_killed() -> void:
	var ann: Array = spike.get("announce", [])
	if not ann.is_empty():
		w.announced.emit(str(ann[(int(w.boss_kills) - 1) % ann.size()]))


func in_horde() -> bool:
	return _horde_left > 0.0


## Tope de enemigos activos (scaling.max_enemies; por defecto World.MAX_ENEMIES).
## En móviles (World.low_end), scaling.max_enemies_mobile si lo hay.
func max_enemies() -> int:
	var n := int(scaling.get("max_enemies", World.MAX_ENEMIES))
	if w.low_end and scaling.has("max_enemies_mobile"):
		n = mini(n, int(scaling["max_enemies_mobile"]))
	return n


func update(dt: float) -> void:
	var t: float = w.time
	while _next_event < events.size() and float(events[_next_event]["time"]) <= t:
		_event(events[_next_event])
		_next_event += 1
	_run_loop(t)
	_update_hordes(dt)
	if t >= _next_swarm:
		_swarm()
		_next_swarm += maxf(1.0, float(swarms.get("every", 40)))
	var dens := density()
	var rate := float(hordes.get("rate", 1.0)) if in_horde() else 1.0
	var alive_mult := dens * (float(hordes.get("alive_mult", 1.0)) if in_horde() else 1.0)
	var alive: int = int(w.e_count) - int(w.breakables_alive)
	for i in waves.size():
		var wv: Dictionary = waves[i]
		# en el modo ilimitado, las oleadas que llegan al final de la fase no acaban
		var to := float(wv.get("to", 1e9))
		if not endless_cfg.is_empty() and to >= _stage_end:
			to = 1e9
		if t < float(wv.get("from", 0)) or t >= to:
			continue
		_acc[i] += dt * rate
		var iv := float(wv["interval"])
		while _acc[i] >= iv:
			_acc[i] -= iv
			var room := int(float(wv.get("max_alive", 100)) * alive_mult) - alive
			var want := float(wv.get("count", 1)) * dens + _carry[i]
			var n := int(want)
			_carry[i] = want - n
			for k in mini(n, room):
				if w.spawn_enemy(_pick(wv.get("enemies", {})), w.spawn_point(), hp_mult()) >= 0:
					alive += 1
	_update_breakables(dt)


func _update_hordes(dt: float) -> void:
	if hordes.is_empty():
		return
	_horde_left = maxf(0.0, _horde_left - dt)
	if w.time >= _next_horde:
		_horde_left = float(hordes.get("duration", 8))
		_next_horde += maxf(1.0, float(hordes.get("every", 60)))
		var ann: Array = hordes.get("announce", [])
		if not ann.is_empty():
			w.announced.emit(str(ann[_horde_n % ann.size()]))
		_horde_n += 1


## Corro de enemigos alrededor del jugador, fuera de la pantalla, que se cierra.
func _swarm() -> void:
	var n := int(round(eval_curve(swarms.get("count", []), w.time, 12.0)))
	var r: float = float(swarms.get("radius", 360)) + w.view_extra  # fuera del lienzo real
	var a0: float = w.rng.randf() * TAU
	var weights: Dictionary = swarms.get("enemies", {"troll": 1})
	var hm := hp_mult()
	for k in n:
		var a := a0 + TAU * k / maxf(1.0, n)
		w.spawn_enemy(_pick(weights), w.ppos + Vector2.RIGHT.rotated(a) * (r + w.rng.randf_range(-12.0, 12.0)), hm)
	var ann: Array = swarms.get("announce", [])
	if not ann.is_empty():
		w.announced.emit(str(ann[_swarm_n % ann.size()]))
	_swarm_n += 1


func _update_breakables(dt: float) -> void:
	if breakables.is_empty():
		return
	_br_acc += dt
	var iv := float(breakables.get("interval", 4.0))
	if _br_acc < iv:
		return
	_br_acc = 0.0
	if int(w.breakables_alive) < int(breakables.get("max", 4)):
		var bias: Vector2 = w.facing if w.moving else Vector2.ZERO
		w.spawn_enemy(str(breakables["enemy"]), w.spawn_point(float(breakables.get("min_dist", 340)),
			float(breakables.get("max_dist", 460)), bias))


func _pick(weights: Dictionary) -> String:
	var total := 0.0
	for k in weights:
		total += float(weights[k])
	var r: float = w.rng.randf() * total
	for k in weights:
		r -= float(weights[k])
		if r <= 0.0:
			return k
	return weights.keys()[0]


func _event(ev: Dictionary) -> void:
	var n := int(ev.get("count", 1))
	var id := str(ev["enemy"])
	var elite := bool(ev.get("elite", false))
	if str(ev.get("pattern", "ring")) == "ring":
		var a0: float = w.rng.randf() * TAU
		for k in n:
			w.spawn_enemy(id, w.ppos + Vector2.RIGHT.rotated(a0 + TAU * k / n) * RING_RADIUS, hp_mult(), elite)
	else:
		var base: Vector2 = w.spawn_point()
		for k in n:
			w.spawn_enemy(id, base + Vector2(k * 30, k * 10), hp_mult(), elite)
	if ev.has("announce"):
		w.announced.emit(str(ev["announce"]))
