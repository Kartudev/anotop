class_name Weapon
extends RefCounted
## Un arma del jugador: definición (data/weapons/<id>.json), nivel y temporizadores.
## Cada "kind" dispara de una forma; las estadísticas del jugador se aplican aquí:
##   daño x might · recarga x cooldown · tamaño/radio x area · cantidad + amount.

## Ángulo (grados) dentro del cual las armas "facing" corrigen la puntería.
const AIM_CONE := 75.0

var id := ""
var def: Dictionary
var kind := ""
var level := 1
## Estadísticas del nivel actual (base + niveles), sin modificadores del jugador.
var s: Dictionary = {}
var _cd := 0.0
# orbit: ángulo y tiempo activo restante (si <= 0, está recargando)
var angle := 0.0
var active := 0.0
## uid de enemigo -> instante a partir del cual puede recibir otro golpe (orbit)
var _next_hit: Dictionary = {}
## aura: destello breve al hacer daño (solo visual)
var pulse := 0.0


func _init(d: Dictionary) -> void:
	def = d
	id = str(d["id"])
	kind = str(d["kind"])
	recompute()


func max_level() -> int:
	return def.get("levels", []).size() + 1


func recompute() -> void:
	s = {}
	var base: Dictionary = def.get("base", {})
	for k in base:
		s[k] = float(base[k])
	var lv: Array = def.get("levels", [])
	for i in range(mini(level - 1, lv.size())):
		for k in lv[i]:
			if k != "desc":
				s[k] = float(s.get(k, 0.0)) + float(lv[i][k])


func level_up() -> void:
	level = mini(level + 1, max_level())
	recompute()


func damage(w) -> float:
	return float(s.get("damage", 1.0)) * float(w.stats["might"])


func cooldown(w) -> float:
	return maxf(0.05, float(s.get("cooldown", 1.0)) * float(w.stats["cooldown"]))


func area(w) -> float:
	return float(s.get("area", 1.0)) * float(w.stats["area"])


func amount(w) -> int:
	return maxi(1, int(s.get("amount", 1)) + int(w.stats["amount"]))


## Radio de la órbita o del aura (px).
func radius(w) -> float:
	return float(s.get("radius", 30.0)) * float(w.stats["area"])


func update(dt: float, w) -> void:
	match kind:
		"nearest", "facing", "random":
			_cd -= dt
			if _cd <= 0.0:
				_cd = cooldown(w)
				_fire(w)
		"orbit":
			_orbit(dt, w)
		"aura":
			_aura(dt, w)


func _fire(w) -> void:
	var n := amount(w)
	var spread := deg_to_rad(float(s.get("spread", 10.0)))
	var dirs: Array[Vector2] = []
	match kind:
		"nearest":
			var targets: PackedInt32Array = w.nearest_enemies(w.ppos, n, 360.0)
			if targets.is_empty():
				_cd = 0.15  # nadie a tiro: vuelve a mirar enseguida
				return
			for i in n:
				var t: int = targets[i % targets.size()]
				var d: Vector2 = (w.e_pos[t] - w.ppos).normalized()
				if i >= targets.size():
					d = d.rotated(spread * (float(i / targets.size()) * (1 if i % 2 == 0 else -1)))
				dirs.append(d)
		"facing":
			# hacia donde miras, con un poco de puntería: si hay un enemigo a
			# menos de AIM_CONE grados de esa dirección, apunta a él
			var aim: Vector2 = w.facing
			var near: PackedInt32Array = w.nearest_enemies(w.ppos, 1, float(s.get("speed", 200.0)) * float(s.get("duration", 1.0)))
			if not near.is_empty():
				var to: Vector2 = (w.e_pos[near[0]] - w.ppos).normalized()
				if absf(aim.angle_to(to)) < deg_to_rad(AIM_CONE):
					aim = to
			for i in n:
				var off := (float(i) - float(n - 1) * 0.5) * spread
				dirs.append(aim.rotated(off))
		"random":
			for i in n:
				dirs.append(Vector2.RIGHT.rotated(w.rng.randf() * TAU))
	for d in dirs:
		w.spawn_shot(self, w.ppos, d * float(s.get("speed", 150.0)), damage(w),
			int(s.get("pierce", 1)), float(s.get("duration", 1.5)), area(w), float(s.get("knockback", 0)))


func _orbit(dt: float, w) -> void:
	if active > 0.0:
		active -= dt
		angle = fmod(angle + deg_to_rad(float(s.get("rot_speed", 180.0))) * dt, TAU)
		var r := radius(w)
		var hit_r := 9.0 * area(w)
		var n := amount(w)
		var now: float = w.time
		var dmg := damage(w)
		var kb := float(s.get("knockback", 0))
		var interval := float(s.get("hit_interval", 0.5))
		for i in n:
			var p: Vector2 = w.ppos + Vector2.RIGHT.rotated(angle + TAU * i / n) * r
			for e in w.enemies_in_circle(p, hit_r):
				var uid: int = w.e_uid[e]
				if float(_next_hit.get(uid, -1.0)) <= now:
					_next_hit[uid] = now + interval
					w.damage_enemy(e, dmg, id, (w.e_pos[e] - w.ppos).normalized() * kb)
		if active <= 0.0:
			_cd = cooldown(w)
			_next_hit.clear()
	else:
		_cd -= dt
		if _cd <= 0.0:
			active = float(s.get("duration", 3.0))


## Posiciones actuales de los objetos en órbita (para dibujar).
func orbit_points(w) -> PackedVector2Array:
	var out := PackedVector2Array()
	if active <= 0.0:
		return out
	var n := amount(w)
	var r := radius(w)
	for i in n:
		out.append(w.ppos + Vector2.RIGHT.rotated(angle + TAU * i / n) * r)
	return out


func _aura(dt: float, w) -> void:
	pulse = maxf(0.0, pulse - dt)
	_cd -= dt
	if _cd > 0.0:
		return
	_cd = cooldown(w)
	var dmg := damage(w)
	var kb := float(s.get("knockback", 0))
	var hit := false
	for e in w.enemies_in_circle(w.ppos, radius(w)):
		w.damage_enemy(e, dmg, id, (w.e_pos[e] - w.ppos).normalized() * kb)
		hit = true
	if hit:
		pulse = 0.15
