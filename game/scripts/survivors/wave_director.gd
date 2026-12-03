class_name WaveDirector
extends RefCounted
## Oleadas y eventos de una fase (data/stages/<id>.json):
##   waves:  entre "from" y "to" (s), cada "interval" s aparecen "count" enemigos
##           elegidos por peso de "enemies" (si hay menos de "max_alive" vivos).
##   events: en "time" aparecen "count" de "enemy" de golpe, en corro ("ring")
##           alrededor del jugador o por un borde ("edge"); "announce" se muestra.
##           Con "elite": true salen como élites (ver progression.elite).
##   breakables: mantiene hasta "max" rompibles ("enemy") a entre "min_dist" y
##           "max_dist" px, uno cada "interval" s, por delante si te mueves.
## La vida de los enemigos crece con el tiempo: x(1 + hp_growth_per_minute * min).

const RING_RADIUS := 300.0

var w  # World
var waves: Array = []
var events: Array = []
var hp_growth := 0.0
var _acc := PackedFloat32Array()
var _next_event := 0
var breakables: Dictionary = {}
var _br_acc := 0.0


func _init(stage: Dictionary, world) -> void:
	w = world
	waves = stage.get("waves", [])
	events = stage.get("events", []).duplicate()
	events.sort_custom(func(a, b): return float(a["time"]) < float(b["time"]))
	hp_growth = float(stage.get("hp_growth_per_minute", 0.0))
	breakables = stage.get("breakables", {})
	_br_acc = float(breakables.get("interval", 0.0))  # el primero sale enseguida
	_acc.resize(waves.size())
	_acc.fill(0.0)


func skip_to(t: float) -> void:
	while _next_event < events.size() and float(events[_next_event]["time"]) < t:
		_next_event += 1


func hp_mult() -> float:
	return 1.0 + hp_growth * w.time / 60.0


func update(dt: float) -> void:
	var t: float = w.time
	while _next_event < events.size() and float(events[_next_event]["time"]) <= t:
		_event(events[_next_event])
		_next_event += 1
	for i in waves.size():
		var wv: Dictionary = waves[i]
		if t < float(wv.get("from", 0)) or t >= float(wv.get("to", 1e9)):
			continue
		_acc[i] += dt
		var iv := float(wv["interval"])
		while _acc[i] >= iv:
			_acc[i] -= iv
			var room := int(wv.get("max_alive", 100)) - (int(w.e_count) - int(w.breakables_alive))
			for k in mini(int(wv.get("count", 1)), room):
				w.spawn_enemy(_pick(wv.get("enemies", {})), w.spawn_point(), hp_mult())
	_update_breakables(dt)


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
