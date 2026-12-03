class_name Weapon
extends RefCounted
## Un arma del jugador: definición (data/weapons/<id>.json), nivel y temporizadores.
## Cada "kind" dispara de una forma; las estadísticas del jugador se aplican aquí:
##   daño x might · recarga x cooldown · tamaño/radio x area · cantidad + amount.
## Los proyectiles (nearest, facing, random) admiten comportamientos extra por
## claves de datos: bounces (rebota), returns (bumerán), split (se multiplica al
## matar), back (también dispara hacia atrás). Ver data/README.md.
## "line" cruza la pantalla en línea recta (trenes, caballería, el avión que
## bombardea); "screen" golpea a todo lo que hay en pantalla.

## Ángulo (grados) dentro del cual las armas "facing"/"cone" corrigen la puntería.
const AIM_CONE := 75.0
## Tope de enemigos que toca un rayo encadenado (por disparo).
const MAX_CHAIN := 24
## Distancia (px) desde el punto de paso a la que aparece un cuerpo "line": fuera de la pantalla.
const LINE_REACH := 460.0

var id := ""
var def: Dictionary
var kind := ""
var level := 1
var evolved := false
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
## proyectiles y zonas vivos de esta arma (para los topes)
var live := 0
## nova: retrasos de los anillos que quedan por lanzar en esta descarga
var _pending: Array[float] = []


func _init(d: Dictionary) -> void:
	def = d
	id = str(d["id"])
	kind = str(d["kind"])
	evolved = bool(d.get("evolved", false))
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


func g(key: String, default := 0.0) -> float:
	return float(s.get(key, default))


func damage(w) -> float:
	return g("damage", 1.0) * float(w.stats["might"])


func cooldown(w) -> float:
	return maxf(0.05, g("cooldown", 1.0) * float(w.stats["cooldown"]))


func area(w) -> float:
	return g("area", 1.0) * float(w.stats["area"])


func amount(w) -> int:
	return maxi(1, int(g("amount", 1)) + int(w.stats["amount"]))


## Radio de la órbita, el aura, el charco, la explosión o el anillo (px).
func radius(w) -> float:
	return g("radius", 30.0) * float(w.stats["area"])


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
		"chain":
			_tick(dt, w, _chain)
		"cone":
			_tick(dt, w, _cone)
		"puddle":
			_tick(dt, w, _puddle)
		"mine":
			_tick(dt, w, _mine)
		"strike":
			_tick(dt, w, _strike)
		"nova":
			_nova(dt, w)
		"line":
			_tick(dt, w, _line)
		"screen":
			pulse = maxf(0.0, pulse - dt)
			_tick(dt, w, _screen)


func _tick(dt: float, w, f: Callable) -> void:
	_cd -= dt
	if _cd <= 0.0:
		_cd = cooldown(w)
		f.call(w)


## Dirección de "hacia donde miras", corregida hacia un enemigo cercano si lo hay.
func _aim(w, reach: float) -> Vector2:
	var aim: Vector2 = w.facing
	var near: PackedInt32Array = w.nearest_enemies(w.ppos, 1, reach)
	if not near.is_empty():
		var to: Vector2 = (w.e_pos[near[0]] - w.ppos).normalized()
		if absf(aim.angle_to(to)) < deg_to_rad(AIM_CONE):
			aim = to
	return aim


func _fire(w) -> void:
	var n := amount(w)
	var spread := deg_to_rad(g("spread", 10.0))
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
			var aim := _aim(w, g("speed", 200.0) * g("duration", 1.0))
			for i in n:
				var off := (float(i) - float(n - 1) * 0.5) * spread
				dirs.append(aim.rotated(off))
				if g("back") > 0.0:
					dirs.append(-aim.rotated(off))
		"random":
			for i in n:
				dirs.append(Vector2.RIGHT.rotated(w.rng.randf() * TAU))
	for d in dirs:
		shoot(w, w.ppos, d)


## Lanza un proyectil de esta arma desde `pos` en la dirección `d`.
func shoot(w, pos: Vector2, d: Vector2) -> void:
	w.spawn_shot(self, pos, d * g("speed", 150.0), damage(w), int(g("pierce", 1)),
		g("duration", 1.5), area(w), g("knockback"))


func _orbit(dt: float, w) -> void:
	var permanent := g("permanent") > 0.0
	if active > 0.0 or permanent:
		if not permanent:
			active -= dt
		angle = fmod(angle + deg_to_rad(g("rot_speed", 180.0)) * dt, TAU)
		var hit_r := 9.0 * area(w)
		var now: float = w.time
		var dmg := damage(w)
		var kb := g("knockback")
		var interval := g("hit_interval", 0.5)
		for p in orbit_points(w, true):
			for e in w.enemies_in_circle(p, hit_r):
				var uid: int = w.e_uid[e]
				if float(_next_hit.get(uid, -1.0)) <= now:
					_next_hit[uid] = now + interval
					w.damage_enemy(e, dmg, id, (w.e_pos[e] - w.ppos).normalized() * kb)
		if permanent:
			if _next_hit.size() > 512:
				_next_hit.clear()
		elif active <= 0.0:
			_cd = cooldown(w)
			_next_hit.clear()
	else:
		_cd -= dt
		if _cd <= 0.0:
			active = g("duration", 3.0)


## Posiciones actuales de los objetos en órbita. Con "rings" 2, la mitad gira
## al revés en un anillo exterior.
func orbit_points(w, force := false) -> PackedVector2Array:
	var out := PackedVector2Array()
	if active <= 0.0 and g("permanent") <= 0.0 and not force:
		return out
	var n := amount(w)
	var r := radius(w)
	var rings := 2 if g("rings") >= 2.0 and n >= 2 else 1
	var inner := n if rings == 1 else int(ceil(n / 2.0))
	for i in inner:
		out.append(w.ppos + Vector2.RIGHT.rotated(angle + TAU * i / inner) * r)
	var outer := n - inner
	for i in outer:
		out.append(w.ppos + Vector2.RIGHT.rotated(-angle * 1.3 + TAU * i / outer) * r * 1.5)
	return out


func _aura(dt: float, w) -> void:
	pulse = maxf(0.0, pulse - dt)
	_cd -= dt
	if _cd > 0.0:
		return
	_cd = cooldown(w)
	var dmg := damage(w)
	var kb := g("knockback")
	var slow := g("slow")
	var mute := g("muffle")
	var hold := _cd + 0.1
	var hit := false
	for e in w.enemies_in_circle(w.ppos, radius(w)):
		w.damage_enemy(e, dmg, id, (w.e_pos[e] - w.ppos).normalized() * kb)
		if slow > 0.0:
			w.slow_enemy(e, slow, hold)
		if mute > 0.0:
			w.mute_enemy(e, mute, hold)
		hit = true
	if hit:
		pulse = 0.15


## Rayo encadenado: salta del más cercano al más cercano no tocado. Con
## "branch" 2, cada eslabón se divide en dos (árbol).
func _chain(w) -> void:
	var first: PackedInt32Array = w.nearest_enemies(w.ppos, 1, g("range", 140.0) * float(w.stats["area"]))
	if first.is_empty():
		_cd = 0.15
		return
	var max_hits := mini(MAX_CHAIN, 1 + int(g("jumps", 3)))
	var branch := maxi(1, int(g("branch", 1)))
	var jump_r := g("jump_range", 70.0) * float(w.stats["area"])
	var falloff := clampf(g("falloff"), 0.0, 0.9)
	var dmg := damage(w)
	var kb := g("knockback")
	var hit := {}
	var segs := PackedVector2Array()
	# cola: [índice, profundidad]
	var queue: Array = [[first[0], 0]]
	var e0: int = first[0]
	hit[w.e_uid[e0]] = true
	segs.append(w.ppos)
	segs.append(w.e_pos[e0])
	var count := 1
	var head := 0
	while head < queue.size():
		var e: int = queue[head][0]
		var depth: int = queue[head][1]
		head += 1
		var from: Vector2 = w.e_pos[e]
		w.damage_enemy(e, dmg * pow(1.0 - falloff, depth), id, (from - w.ppos).normalized() * kb)
		for b in branch:
			if count >= max_hits:
				break
			var best := -1
			var best_d := INF
			for c in w.enemies_in_circle(from, jump_r):
				if hit.has(w.e_uid[c]):
					continue
				var dd: float = from.distance_squared_to(w.e_pos[c])
				if dd < best_d:
					best_d = dd
					best = c
			if best < 0:
				break
			hit[w.e_uid[best]] = true
			segs.append(from)
			segs.append(w.e_pos[best])
			queue.append([best, depth + 1])
			count += 1
	w.add_fx(World.FX_CHAIN, segs, 0.14)


## Cono instantáneo hacia donde miras (o círculo completo si angle >= 360).
func _cone(w) -> void:
	var reach := g("range", 70.0) * area(w)
	var half := deg_to_rad(g("angle", 60.0)) * 0.5
	var full := g("angle", 60.0) >= 360.0
	var aim := _aim(w, reach)
	if full:
		aim = Vector2.RIGHT.rotated(w.time * 6.0)
	var dmg := damage(w)
	var kb := g("knockback")
	for e in w.enemies_in_circle(w.ppos, reach):
		var to: Vector2 = w.e_pos[e] - w.ppos
		if full or to.length_squared() < 1.0 or absf(aim.angle_to(to)) <= half:
			w.damage_enemy(e, dmg, id, to.normalized() * kb)
	var pts := PackedVector2Array([w.ppos, aim, Vector2(reach, half if not full else PI)])
	w.add_fx(World.FX_CONE, pts, 0.18)


## Un sitio cerca de un enemigo al azar a `reach` px o menos (o junto al jugador).
func _target_spot(w, reach: float) -> Vector2:
	var cand: PackedInt32Array = w.enemies_in_circle(w.ppos, reach)
	if cand.is_empty():
		return w.ppos + Vector2.RIGHT.rotated(w.rng.randf() * TAU) * w.rng.randf_range(20.0, 60.0)
	return w.e_pos[cand[w.rng.randi_range(0, cand.size() - 1)]]


func _cap() -> int:
	return int(g("max_active", 8))


## Charcos que dañan cada "tick" s y ralentizan ("slow" 0..1) durante "duration" s.
func _puddle(w) -> void:
	for i in amount(w):
		if live >= _cap():
			return
		var z = w.spawn_zone(self, World.Z_PUDDLE, _target_spot(w, 200.0), radius(w), g("duration", 3.0))
		z.tick = g("tick", 0.4)
		z.slow = g("slow")


## Minas que se dejan donde estás y estallan cuando las pisa un enemigo.
func _mine(w) -> void:
	for i in amount(w):
		if live >= _cap():
			return
		var off := Vector2.ZERO if i == 0 else Vector2.RIGHT.rotated(w.rng.randf() * TAU) * 10.0
		var z = w.spawn_zone(self, World.Z_MINE, w.ppos + off - w.facing * 6.0, radius(w), g("duration", 10.0))
		z.trigger = g("trigger", 10.0)
		z.child = int(g("child"))
		z.t = 0.4  # se arma en 0,4 s


## Golpes desde el cielo: sombra de aviso y, tras "delay" s, daño en área.
func _strike(w) -> void:
	var n := amount(w)
	var cand: PackedInt32Array = w.enemies_in_circle(w.ppos, 260.0)
	for i in n:
		var p: Vector2
		if cand.is_empty():
			p = w.ppos + Vector2.RIGHT.rotated(w.rng.randf() * TAU) * w.rng.randf_range(30.0, 160.0)
		else:
			p = w.e_pos[cand[w.rng.randi_range(0, cand.size() - 1)]]
		var z = w.spawn_zone(self, World.Z_STRIKE, p, radius(w), g("delay", 0.6) + 0.25)
		z.t = g("delay", 0.6)


## Anillos que crecen desde el jugador; "amount" anillos separados "ring_delay" s.
func _nova(dt: float, w) -> void:
	var i := 0
	while i < _pending.size():
		_pending[i] -= dt
		if _pending[i] <= 0.0:
			_ring(w)
			_pending.remove_at(i)
		else:
			i += 1
	_cd -= dt
	if _cd > 0.0:
		return
	_cd = cooldown(w)
	_ring(w)
	for k in range(1, amount(w)):
		_pending.append(g("ring_delay", 0.3) * k)
	if g("shield") > 0.0:
		w.invuln = maxf(w.invuln, g("shield") + g("ring_delay", 0.3) * (amount(w) - 1))


func _ring(w) -> void:
	var r := radius(w)
	var z = w.spawn_zone(self, World.Z_NOVA, w.ppos, r, r / maxf(1.0, g("speed", 180.0)))
	z.r_now = 4.0


## Cuerpos que cruzan la pantalla en línea recta y lo atraviesan todo (trenes,
## caballos, el avión). Pasan por un punto cerca de un enemigo (o de ti) a
## menos de "spread" px. Opciones:
##   aim 1      salen de detrás de ti hacia donde miras.
##   wall 1     los "amount" cuerpos van en columna (separados "wall_gap" px),
##              de un lado a otro de la pantalla.
##   crash p    probabilidad de que una pareja salga por la misma vía en
##              sentido contrario: al encontrarse estallan ("crash_radius" px,
##              daño x "crash_damage").
##   bombs n    van soltando n golpes del cielo a lo largo del camino
##              ("radius" px, "delay" s tras pasar).
func _line(w) -> void:
	var n := amount(w)
	var sp := g("speed", 260.0)
	if g("wall") > 0.0:
		var dir := Vector2.RIGHT if w.rng.randf() < 0.5 else Vector2.LEFT
		if g("aim") > 0.0 and absf(w.facing.x) > 0.1:
			dir = Vector2(signf(w.facing.x), 0)
		var gap := g("wall_gap", 40.0)
		var mid: Vector2 = w.ppos + Vector2(0, w.rng.randf_range(-20.0, 20.0))
		for i in n:
			var off := (float(i) - float(n - 1) * 0.5) * gap
			_line_body(w, mid + Vector2(0, off), dir, sp)
		return
	for i in n:
		var through := _line_point(w)
		var dir: Vector2
		if g("aim") > 0.0:
			dir = _aim(w, LINE_REACH)
		else:
			# vías rectas: horizontal, vertical o en diagonal
			dir = Vector2.RIGHT.rotated(PI * 0.25 * w.rng.randi_range(0, 7))
		if g("crash") > 0.0 and w.rng.randf() < g("crash"):
			# dos por la misma vía de frente: se encuentran justo en `through`
			var a = _line_body(w, through, dir, sp)
			var b = _line_body(w, through, -dir, sp)
			w.pair_shots(a, b)
		else:
			_line_body(w, through, dir, sp)


## Punto por el que pasa un cuerpo "line": junto a un enemigo cercano o junto a ti.
func _line_point(w) -> Vector2:
	var spread := g("spread", 90.0)
	if g("aim") > 0.0:
		var side := Vector2(-w.facing.y, w.facing.x)
		return w.ppos + side * w.rng.randf_range(-spread, spread) * 0.3
	var cand: PackedInt32Array = w.enemies_in_circle(w.ppos, 220.0)
	if not cand.is_empty():
		return w.e_pos[cand[w.rng.randi_range(0, cand.size() - 1)]]
	return w.ppos + Vector2(w.rng.randf_range(-spread, spread), w.rng.randf_range(-spread, spread))


## Un cuerpo que pasa por `through` en la dirección `dir` (sale de fuera de la pantalla).
func _line_body(w, through: Vector2, dir: Vector2, sp: float):
	var start := through - dir * LINE_REACH
	var life := LINE_REACH * 2.0 / maxf(1.0, sp)
	var s = w.spawn_shot(self, start, dir * sp, damage(w), 9999, life, area(w), g("knockback"))
	var bombs := int(g("bombs"))
	if bombs > 0:
		# golpes a lo largo del tramo visible, en orden de paso
		var span := 320.0
		for k in bombs:
			var f := (float(k) + 0.5) / float(bombs)
			var p := through + dir * (f * 2.0 - 1.0) * span
			var t := (LINE_REACH - span + f * span * 2.0) / maxf(1.0, sp) + g("delay", 0.3)
			var z = w.spawn_zone(self, World.Z_STRIKE, p + Vector2(w.rng.randf_range(-8, 8), w.rng.randf_range(-8, 8)),
				radius(w), t + 0.25)
			z.t = t
	return s


## Golpe a todos los enemigos en pantalla (no a los rompibles): daño, y
## "slow" durante "slow_time" s. Con "style" "flash" la pantalla destella.
func _screen(w) -> void:
	var slow := g("slow")
	var hold := g("slow_time", 1.0)
	var mute := g("muffle")
	var dmg := damage(w)
	var kb := g("knockback")
	for e in w.enemies_on_screen():
		w.damage_enemy(e, dmg, id, (w.e_pos[e] - w.ppos).normalized() * kb)
		if slow > 0.0:
			w.slow_enemy(e, slow, hold)
		if mute > 0.0:
			w.mute_enemy(e, mute, hold)
	pulse = 0.35
	if str(def.get("style", "")) == "flash":
		w.flash_t = maxf(w.flash_t, 0.12)
