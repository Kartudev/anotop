class_name Weapon
extends RefCounted
## Un arma del jugador: definición (data/weapons/<id>.json), nivel y temporizadores.
## Cada "kind" dispara de una forma; las estadísticas del jugador se aplican aquí:
##   daño x might (y la indignación: World.might_now) · recarga x cooldown ·
##   tamaño/radio x area · cantidad + amount · lo que queda en el suelo, las
##   órbitas y los láseres x duration.
## Los proyectiles (nearest, facing, random) admiten comportamientos extra por
## claves de datos: bounces (rebota), returns (bumerán), split (se multiplica al
## matar), back (también dispara hacia atrás). Ver data/README.md.
## "line" cruza la pantalla en línea recta (trenes, caballería, el avión que
## bombardea); "screen" golpea a todo lo que hay en pantalla. "beam" es un láser
## (que barre, apunta o va y viene), "turret" planta torretas, "pet" suelta
## aliados que persiguen (con "hive", además levantan panales), "vortex" un agujero que atrae, "mark" marca y detona,
## "trail" deja rastro al andar, "decoy" un señuelo que atrae a los rivales y
## "barrier" cargas que paran golpes. Regla: no hay dos armas con la misma
## mecánica (GameData.mechanic_signature).

## Ángulo (grados) dentro del cual las armas "facing"/"cone" corrigen la puntería.
const AIM_CONE := 75.0
## Tope de enemigos que toca un rayo encadenado (por disparo).
const MAX_CHAIN := 24
## Distancia (px) desde el punto de paso a la que aparece un cuerpo "line": fuera de la pantalla.
const LINE_REACH := 460.0
## Lado de las casillas del damero de "screen" + "grid" (px).
const GRID_CELL := 48.0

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
## bajas hechas por esta arma (kill_bonus: más daño por cada una)
var kills := 0
## barrier: cargas listas y tiempo hasta la siguiente
var charges := -1
var _recharge := 0.0
## beam: direcciones de los haces activos (para dibujar) y su estado
var beam_dirs: Array[Vector2] = []
var _beam_ang: Array[float] = []
var _beam_hit := 0.0
var _beam_aim := 0.0
var _phase := 0.0
## random + spiral: giro acumulado · cone + alternate: lado del próximo golpe
var _spin := 0.0
var _side := 1.0
## trail: dónde se dejó la última mancha
var _last_drop := Vector2.INF
## screen + grid: qué casillas del tablero tocan esta vez (0/1)
var parity := 0
## Panales vivos (pet + hive): cuentan en `live` pero no son abejas.
var hives := 0
## Trenes: aviso del retraso del siguiente y cuándo darlo (cuando tocaba que pasara).
var late_msg := ""
var late_at := 0.0
## Limit break (modo de partida): mejoras más allá del nivel máximo, id de
## opción -> veces (daño, cadencia, área, disparos), y las opciones de
## data/meta.json (modes.limit_break.options) con las que se calculan.
var lb: Dictionary = {}
var lb_opts: Array = []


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
	apply_limit(s, lb, lb_opts)


## Suma a los valores `st` de un arma lo del limit break: por cada opción con
## n mejoras, "per" multiplica la estadística (y las de "also") por 1 + per·n
## y "add" le suma add·n (solo si el arma la tiene).
static func apply_limit(st: Dictionary, counts: Dictionary, opts: Array) -> Dictionary:
	if counts.is_empty():
		return st
	for o in opts:
		var n := int(counts.get(str(o["id"]), 0))
		if n <= 0:
			continue
		var k := str(o.get("stat", o["id"]))
		if o.has("add"):
			if st.has(k):
				st[k] = float(st[k]) + float(o["add"]) * n
			continue
		var m := maxf(0.05, 1.0 + float(o.get("per", 0.0)) * n)
		if st.has(k) or k == "area":
			st[k] = float(st.get(k, 1.0)) * m
		for a in o.get("also", []):
			if st.has(str(a)):
				st[str(a)] = float(st[str(a)]) * m
	return st


## Mejoras de limit break que lleva el arma (todas las opciones).
func lb_total() -> int:
	var n := 0
	for k in lb:
		n += int(lb[k])
	return n


## Sube una opción del limit break (sin pasar de su "max").
func limit_up(opt: Dictionary) -> void:
	var oid := str(opt["id"])
	lb[oid] = mini(int(lb.get(oid, 0)) + 1, int(opt.get("max", 1)))
	recompute()


func level_up() -> void:
	level = mini(level + 1, max_level())
	recompute()


func g(key: String, default := 0.0) -> float:
	return float(s.get(key, default))


## Daño con la contundencia del jugador. Con "kill_bonus", cada baja de esta arma
## suma ese daño (hasta "kill_cap").
func damage(w) -> float:
	var bonus := minf(float(kills) * g("kill_bonus"), g("kill_cap", 999999.0))
	return (g("damage", 1.0) + bonus) * w.might_now()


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
			if late_msg != "" and w.time >= late_at:
				w.add_note(late_msg, w.ppos + Vector2(0, -34))
				late_msg = ""
			_tick(dt, w, _line)
		"screen":
			pulse = maxf(0.0, pulse - dt)
			_tick(dt, w, _screen)
		"beam":
			_beam(dt, w)
		"turret":
			_tick(dt, w, _turret)
		"pet":
			_pet(w)
			if g("hive") > 0.0:
				_tick(dt, w, _hive)
		"vortex":
			_tick(dt, w, _vortex)
		"mark":
			_tick(dt, w, _mark)
		"trail":
			_trail(w)
		"decoy":
			_tick(dt, w, _decoy)
		"barrier":
			_barrier(dt, w)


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
			if g("charm") > 0.0 and w.charm_until > w.time:
				# voto prestado: no se lo vuelve a pedir a los que ya están de tu lado
				var free := PackedInt32Array()
				for t in w.nearest_enemies(w.ppos, n + 12, 360.0):
					if not w.is_charmed(t) and free.size() < n:
						free.append(t)
				targets = free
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
			if g("spiral") > 0.0:
				# en espiral: repartidos por igual y girando un poco en cada disparo
				for i in n:
					dirs.append(Vector2.RIGHT.rotated(_spin + TAU * i / n))
				_spin = fmod(_spin + deg_to_rad(g("spiral")), TAU)
			else:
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
			active = g("duration", 3.0) * float(w.stats["duration"])


## Posiciones actuales de los objetos en órbita. Con "rings" 2, la mitad gira
## al revés en un anillo exterior.
func orbit_points(w, force := false) -> PackedVector2Array:
	var out := PackedVector2Array()
	if active <= 0.0 and g("permanent") <= 0.0 and not force:
		return out
	var n := amount(w)
	var r := radius(w)
	if g("expand") > 0.0:
		# se alejan y se acercan: el radio respira entre 0,45 y 1,2 veces
		r *= 0.45 + 0.75 * (0.5 + 0.5 * sin(w.time * g("expand")))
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
	if g("repel") > 0.0 and (w._frame & 1) == 0:
		# nadie entra: los que cruzan el borde salen despedidos hacia fuera
		for e in w.enemies_in_circle(w.ppos, radius(w) * 0.85):
			if w.type_breakable[w.e_type[e]] == 0:
				var out: Vector2 = w.e_pos[e] - w.ppos
				w.e_kb[e] = (out.normalized() if out.length_squared() > 0.01 else Vector2.RIGHT) * g("repel")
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
	var n_hit := 0
	for e in w.enemies_in_circle(w.ppos, radius(w)):
		n_hit += 1
		w.damage_enemy(e, dmg, id, (w.e_pos[e] - w.ppos).normalized() * kb)
		if slow > 0.0:
			w.slow_enemy(e, slow, hold)
		if mute > 0.0:
			w.mute_enemy(e, mute, hold)
		hit = true
	if hit:
		pulse = 0.15
	if g("leech") > 0.0 and n_hit > 0:
		# cada rival tocado te devuelve vida (como mucho 5 por pulso)
		w.heal(g("leech") * mini(n_hit, 5))


## Rayo encadenado: salta del más cercano al más cercano no tocado. Con
## "branch" 2, cada eslabón se divide en dos (árbol).
func _chain(w) -> void:
	if g("storm") > 0.0:
		# tormenta: los rayos caen sobre rivales al azar de toda la pantalla y saltan desde ahí
		var on: PackedInt32Array = w.enemies_on_screen()
		if on.is_empty():
			_cd = 0.15
			return
		for k in amount(w):
			var e0: int = on[w.rng.randi_range(0, on.size() - 1)]
			if w.e_hp[e0] > 0.0:
				_chain_from(w, e0, w.e_pos[e0] - Vector2(0, 140))
		return
	var near: PackedInt32Array = w.nearest_enemies(w.ppos, MAX_CHAIN, g("range", 140.0) * float(w.stats["area"]))
	if near.is_empty():
		_cd = 0.15
		return
	# "amount" descargas a la vez, cada una hacia alguien a quien no ha llegado otra
	var n := amount(w)
	var hit := {}
	for e in near:
		if n <= 0:
			break
		if hit.has(w.e_uid[e]) or w.e_hp[e] <= 0.0:
			continue
		_chain_from(w, e, w.ppos, hit)
		n -= 1


## Cadena que empieza en el enemigo `e0` (el rayo sale de `origin`).
func _chain_from(w, e0: int, origin: Vector2, hit := {}) -> void:
	var max_hits := mini(MAX_CHAIN, 1 + int(g("jumps", 3)))
	var branch := maxi(1, int(g("branch", 1)))
	var jump_r := g("jump_range", 70.0) * float(w.stats["area"])
	var falloff := clampf(g("falloff"), 0.0, 0.9)
	var dmg := damage(w)
	var kb := g("knockback")
	var segs := PackedVector2Array()
	# cola: [índice, profundidad]
	var queue: Array = [[e0, 0]]
	hit[w.e_uid[e0]] = true
	segs.append(origin)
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
	if str(def.get("fx", "")) == "confeti":
		var ends := PackedVector2Array()
		for i in range(1, segs.size(), 2):
			ends.append(segs[i])
		w.add_fx(World.FX_CONFETTI, ends, 0.4)


## Cono instantáneo hacia donde miras (o círculo completo si angle >= 360).
func _cone(w) -> void:
	var reach := g("range", 70.0) * area(w)
	var half := deg_to_rad(g("angle", 60.0)) * 0.5
	var full := g("angle", 60.0) >= 360.0
	var aims: Array[Vector2] = [_aim(w, reach)]
	if full:
		aims = [Vector2.RIGHT.rotated(w.time * 6.0)]
	elif g("alternate") > 0.0:
		# tajos en horizontal, un lado y luego el otro (con 2 o más, a los dos lados)
		aims = [Vector2(_side, 0)]
		if amount(w) >= 2:
			aims.append(Vector2(-_side, 0))
		_side = -_side
	var dmg := damage(w)
	var kb := g("knockback")
	for e in w.enemies_in_circle(w.ppos, reach):
		var to: Vector2 = w.e_pos[e] - w.ppos
		for aim in aims:
			if full or to.length_squared() < 1.0 or absf(aim.angle_to(to)) <= half:
				w.damage_enemy(e, dmg, id, to.normalized() * kb)
				break
	for aim in aims:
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
		if g("persist") > 0.0:
			# no se gasta: tras cada golpe se rearma en "tick" s
			z.persist = true
			z.tick = g("tick", 0.8)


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
		z.child = int(g("cluster"))  # al caer se parte en trozos más pequeños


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
	var remote := g("remote") > 0.0
	# "remote": el anillo brota entre los rivales y se queda allí, no te sigue
	var at: Vector2 = _target_spot(w, 220.0) if remote else w.ppos
	var z = w.spawn_zone(self, World.Z_NOVA, at, r, r / maxf(1.0, g("speed", 180.0)))
	z.r_now = 4.0
	z.fixed = remote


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
	if g("cars") > 0.0:
		_trains(w)
		return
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


## Trenes ("line" con "cars"): locomotora + "cars" vagones que circulan por unas
## vías que primero caen del cielo a lo largo de la trayectoria ("lay" s) y se
## recogen tras su paso. Cada coche golpea una vez a cada rival que pilla. Si
## dos trenes se tocan (de frente por la misma vía, con probabilidad "crash", o
## al cruzarse) descarrilan: los vagones salen despedidos, rebotan y estallan
## ("crash_radius", daño x "crash_damage"). Con "derail" la vía cambia de
## dirección a mitad de camino (un desvío). Ver World._update_trains.
func _trains(w) -> void:
	var n := amount(w)
	var sp := g("speed", 200.0)
	var cars := 1 + int(g("cars"))
	var sc := area(w)
	var dmg := damage(w)
	var lay := g("lay", 0.9)
	# el siguiente puede llegar tarde (se suma a la recarga y se avisa con humor)
	var late := roll_delay(w.rng)
	if late > 0.0:
		# el aviso sale cuando tocaba que pasara (no ahora)
		late_at = w.time + _cd
		late_msg = ("Incidencia en la vía: +%d min" if late >= g("late_big", 5.0) else "¡Retraso! +%d min") % int(late)
		_cd += late
	for i in n:
		var through := _line_point(w)
		var dir := Vector2.RIGHT.rotated(PI * 0.25 * w.rng.randi_range(0, 7))
		var a := through - dir * LINE_REACH
		var b := through + dir * LINE_REACH
		if g("crash") > 0.0 and w.rng.randf() < g("crash"):
			# dos de frente por la misma vía: se encuentran en `through`
			w.spawn_train(self, PackedVector2Array([a, b]), cars, sp, dmg, sc, lay)
			w.spawn_train(self, PackedVector2Array([b, a]), cars, sp, dmg, sc, lay)
		elif g("derail") > 0.0:
			var turn: Vector2 = through + dir * w.rng.randf_range(50.0, 110.0)
			var out: Vector2 = dir.rotated(PI * 0.25 * (1.0 if w.rng.randf() < 0.5 else -1.0))
			w.spawn_train(self, PackedVector2Array([a, turn, turn + out * LINE_REACH]), cars, sp, dmg, sc, lay)
		else:
			w.spawn_train(self, PackedVector2Array([a, b]), cars, sp, dmg, sc, lay)


## Segundos que persigue el yate (line + "chase"): "chase" x la duración del jugador.
func chase_time(w) -> float:
	return g("chase") * float(w.stats["duration"]) if kind == "line" else 0.0


## Retraso de los trenes ("late_chance" p / "late" s y "late_big_chance" pb /
## "late_big" s): UNA sola tirada por salida, así que se excluyen: r < pb → +late_big;
## r < pb + p → +late; si no, puntual (con 0,1 y 0,25: 10 % +5 s, 25 % +3 s, 65 % nada).
func roll_delay(rng: RandomNumberGenerator) -> float:
	var pb := g("late_big_chance")
	var p := g("late_chance")
	if pb + p <= 0.0:
		return 0.0
	var r := rng.randf()
	if r < pb:
		return g("late_big", 5.0)
	if r < pb + p:
		return g("late", 3.0)
	return 0.0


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
## Con "chase" c (el yate): entra recto "enter" s, persigue al más cercano c s
## (x duración) y sale recto (World._chase).
func _line_body(w, through: Vector2, dir: Vector2, sp: float):
	var start := through - dir * LINE_REACH
	var life := LINE_REACH * 2.0 / maxf(1.0, sp)
	var chase := chase_time(w)
	if chase > 0.0:
		life = g("enter", 2.0) + chase + LINE_REACH / maxf(1.0, sp)
	var s = w.spawn_shot(self, start, dir * sp, damage(w), 9999, life, area(w), g("knockback"))
	if chase > 0.0:
		s.chase = true
		s.enter = g("enter", 2.0)
		s.chase_left = chase
	if g("wake") > 0.0:
		# estela de agua: frena (slow) a los que la pisan y se desvanece a los "wake" s
		s.wake = w.spawn_wake(self, start, dir, g("wake"), 11.0 * area(w), g("slow", 0.4))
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
	var grid := g("grid") > 0.0
	parity = 1 - parity
	for e in w.enemies_on_screen():
		if grid:
			# tablero de casillas de GRID_CELL px: cada vez, la mitad (como un damero que se alterna)
			var c: Vector2 = (w.e_pos[e] / GRID_CELL).floor()
			if (int(c.x) + int(c.y)) & 1 != parity:
				continue
		w.damage_enemy(e, dmg, id, (w.e_pos[e] - w.ppos).normalized() * kb)
		if slow > 0.0:
			w.slow_enemy(e, slow, hold)
		if mute > 0.0:
			w.mute_enemy(e, mute, hold)
	pulse = 0.35
	if str(def.get("style", "")) == "flash":
		w.flash_t = maxf(w.flash_t, 0.12)


# ---------------------------------------------------------------------------
# Mecánicas nuevas: láser, torretas, aliados, agujero, marcas, rastro, señuelo
# y barrera. Todo lo que queda en el suelo son zonas de World (spawn_zone).
# ---------------------------------------------------------------------------

## Láser: `amount` haces de `range` px y `width` px de grosor, activos
## `duration` s y luego descansan `cooldown` s. Golpean cada `hit_interval` s.
##   por defecto  barren girando a `rot_speed` grados/s (repartidos en círculo).
##   aim 1        cada haz sigue a uno de los rivales más cercanos.
##   swing g      van y vienen delante de ti, abriéndose g grados (un péndulo).
func _beam(dt: float, w) -> void:
	if active <= 0.0:
		beam_dirs.clear()
		_cd -= dt
		if _cd <= 0.0:
			active = g("duration", 2.0) * float(w.stats["duration"])
			_beam_hit = 0.0
			_beam_aim = 0.0
		return
	active -= dt
	var n := amount(w)
	var reach := g("range", 130.0) * area(w)
	while _beam_ang.size() < n:
		_beam_ang.append(w.facing.angle() + TAU * _beam_ang.size() / n)
	_phase += deg_to_rad(g("rot_speed", 120.0)) * dt
	if g("aim") > 0.0:
		_beam_aim -= dt
		if _beam_aim <= 0.0:
			_beam_aim = 0.15
			var t := _nearest_n(w, w.ppos, reach + 30.0, n)
			for i in n:
				var to: Vector2 = (w.e_pos[t[i % t.size()]] - w.ppos) if not t.is_empty() else w.facing
				_beam_ang[i] = lerp_angle(_beam_ang[i], to.angle(), 0.6)
	elif g("swing") > 0.0:
		var half := deg_to_rad(g("swing")) * 0.5
		var spread := deg_to_rad(g("spread", 30.0))
		for i in n:
			var off := (float(i) - float(n - 1) * 0.5) * spread
			_beam_ang[i] = w.facing.angle() + off + sin(_phase) * half
	else:
		for i in n:
			_beam_ang[i] = _phase + TAU * i / n
	beam_dirs.clear()
	for i in n:
		beam_dirs.append(Vector2.RIGHT.rotated(_beam_ang[i]))
	# cada tick (un haz rápido no se salta a nadie), pero cada enemigo recibe como
	# mucho un golpe cada `hit_interval` s
	var width := g("width", 5.0) * area(w)
	var step := maxf(8.0, width * 1.6)
	var interval := g("hit_interval", 0.15)
	var now: float = w.time
	var dmg := -1.0
	var kb := g("knockback")
	for d in beam_dirs:
		var k := 0.5
		while k * step < reach:
			for e in w.enemies_in_circle(w.ppos + d * (k * step), width):
				var uid: int = w.e_uid[e]
				if float(_next_hit.get(uid, -1.0)) > now:
					continue
				_next_hit[uid] = now + interval
				if dmg < 0.0:
					dmg = damage(w)
				w.damage_enemy(e, dmg, id, d * kb)
			k += 1.0
	if _next_hit.size() > 512:
		_next_hit.clear()
	if active <= 0.0:
		_cd = cooldown(w)
		beam_dirs.clear()


## Hasta `n` enemigos (no rompibles) cerca de `p`, del más cercano al más lejano,
## mirando solo las casillas de alrededor (barato aunque haya cientos).
func _nearest_n(w, p: Vector2, reach: float, n: int) -> PackedInt32Array:
	var best := PackedInt32Array()
	var best_d := PackedFloat32Array()
	for e in w.enemies_in_circle(p, reach):
		if w.type_breakable[w.e_type[e]] == 1:
			continue
		var d: float = p.distance_squared_to(w.e_pos[e])
		var k := best_d.size()
		while k > 0 and best_d[k - 1] > d:
			k -= 1
		if k < n:
			best_d.insert(k, d)
			best.insert(k, e)
			if best.size() > n:
				best.resize(n)
				best_d.resize(n)
	return best


## Torretas: planta `amount` a tu lado; duran `duration` s y disparan cada `rate` s
## al rival más cercano a `range` px (los disparos admiten rebotes, explosión...).
## "heal" h: mientras estés a menos de `radius` px de una, te cura h vida/s.
func _turret(w) -> void:
	for i in amount(w):
		if live >= _cap():
			return
		var z = w.spawn_zone(self, World.Z_TURRET, w.ppos + Vector2.RIGHT.rotated(w.rng.randf() * TAU) * 14.0,
			radius(w), g("duration", 6.0))
		z.tick = g("rate", 0.8)
		z.t = 0.2 + 0.15 * i


## Aliados: mantiene `amount` vivos que persiguen al rival más cercano (a `range`
## px de ti como mucho) a `speed` px/s y muerden cada `hit_interval` s.
func _pet(w) -> void:
	var n := amount(w)
	for i in maxi(0, n - (live - hives)):
		var z = w.spawn_zone(self, World.Z_PET, w.ppos + Vector2.RIGHT.rotated(w.rng.randf() * TAU) * 10.0,
			radius(w), 1.0e9)
		z.seed = w.rng.randf() * TAU


## Agujero: `amount` remolinos sobre los rivales que atraen a `pull` px/s a todo lo
## que hay en `radius` y dañan cada `tick` s durante `duration` s. "explode" r:
## al acabar estalla en r px (daño x `burst`, 4 por defecto).
func _vortex(w) -> void:
	for i in amount(w):
		if live >= _cap():
			return
		var z = w.spawn_zone(self, World.Z_VORTEX, _target_spot(w, 220.0), radius(w), g("duration", 3.0))
		z.tick = g("tick", 0.4)
		z.pull = g("pull", 60.0)
		z.explode = g("explode") * float(w.stats["area"])
		z.burst = g("burst", 4.0)
		if g("star") > 0.0:
			# estrella: se traza trazo a trazo, gira, atrae a sus trazos y daña a lo largo de ellos
			z.star = true
			z.seed = w.rng.randf() * TAU


## Panales (pet + "hive" r): cada `cooldown` s el enjambre levanta un panal donde
## está una abeja que persigue a alguien (o sobre un rival cercano). Crece celda
## a celda durante `lay` s hasta r px; lo que queda dentro va pegado (slow) y
## recibe daño cada `tick` s durante `duration` s. Al acabar revienta (daño x
## `burst`). Como mucho `max_active` panales a la vez.
func _hive(w) -> void:
	if hives >= _cap():
		return
	var spots: Array[Vector2] = []
	for z in w.zones:
		if z.weapon == self and z.mode == World.Z_PET and z.target >= 0:
			spots.append(z.pos)
	var at: Vector2 = spots[w.rng.randi_range(0, spots.size() - 1)] if not spots.is_empty() else _target_spot(w, 200.0)
	var r := g("hive") * float(w.stats["area"])
	var lay := g("lay", 0.6)
	hives += 1
	var z = w.spawn_zone(self, World.Z_HIVE, at, r, lay + g("duration", 3.0))
	z.lay = lay
	z.t = lay * 0.5  # empieza a picar con medio panal hecho
	z.tick = g("tick", 0.5)
	z.slow = g("slow")
	z.burst = g("burst", 3.0)
	z.explode = r * 1.15
	z.seed = w.rng.randf() * TAU


## Marcas: marca a `amount` rivales al azar a `range` px; a los `delay` s (o al
## caer antes) estallan en `radius` px. "contagion": la explosión marca a los de
## alrededor (reacción en cadena, como mucho `max_active` marcas a la vez).
func _mark(w) -> void:
	var cand: PackedInt32Array = w.enemies_in_circle(w.ppos, g("range", 200.0) * float(w.stats["area"]))
	if cand.is_empty():
		_cd = 0.2
		return
	var n := amount(w)
	var tries := 0
	while n > 0 and tries < n * 6:
		tries += 1
		var e: int = cand[w.rng.randi_range(0, cand.size() - 1)]
		if w.type_breakable[w.e_type[e]] == 0 and w.mark_enemy(e, self, g("delay", 1.5)):
			n -= 1


## Rastro: mientras andas, deja una mancha cada `gap` px que daña cada `tick` s
## durante `duration` s (y ralentiza con `slow`). Quieto no hace nada.
func _trail(w) -> void:
	if not w.moving:
		return
	var gap := g("gap", 14.0) * area(w)
	if _last_drop != Vector2.INF and w.ppos.distance_squared_to(_last_drop) < gap * gap:
		return
	_last_drop = w.ppos
	if live >= _cap():
		return
	var z = w.spawn_zone(self, World.Z_TRAIL, w.ppos, radius(w), g("duration", 2.5))
	z.tick = g("tick", 0.4)
	z.slow = g("slow")


## Señuelo: `amount` señuelos cerca de ti durante `duration` s. Los rivales a menos
## de `range` px van a por él y no a por ti; el que lo toca (`radius` px) recibe
## daño cada `tick` s. "explode" r: al acabar estalla en r px (daño x `burst`).
func _decoy(w) -> void:
	for i in amount(w):
		if live >= _cap():
			return
		var p: Vector2 = w.ppos + Vector2.RIGHT.rotated(w.rng.randf() * TAU) * w.rng.randf_range(50.0, 80.0)
		var z = w.spawn_zone(self, World.Z_DECOY, p, radius(w), g("duration", 4.0))
		z.tick = g("tick", 0.5)
		z.trigger = g("range", 120.0) * area(w)
		z.explode = g("explode") * float(w.stats["area"])
		z.burst = g("burst", 4.0)


## Barrera: hasta `amount` cargas; cada una para un golpe entero. Se recupera una
## cada `cooldown` s. Al parar un golpe, empuja a todos a `radius` px con daño;
## con "reflect" m, en vez de eso devuelve daño x m a los que te están tocando.
func _barrier(dt: float, w) -> void:
	pulse = maxf(0.0, pulse - dt)
	var cap := amount(w)
	if charges < 0:
		charges = cap  # empieza con todas
	if charges >= cap:
		charges = cap
		_recharge = cooldown(w)
		return
	_recharge -= dt
	if _recharge <= 0.0:
		charges += 1
		_recharge = cooldown(w)


## Lo llama World al recibir un golpe de `attacker` (índice de enemigo). Devuelve
## true si una carga lo para.
func block(w, attacker := -1) -> bool:
	if charges <= 0:
		return false
	charges -= 1
	pulse = 0.3
	w.add_debris(self, w.ppos, 22.0)
	var dmg := damage(w)
	if g("reflect") > 0.0:
		# se lo devuelve al que pegaba y a los que están pegados a ti
		var back: Array = [attacker] if attacker >= 0 else []
		for e in w.enemies_in_circle(w.ppos, w.player_radius + 14.0):
			if e != attacker:
				back.append(e)
		for e in back:
			w.damage_enemy(e, dmg * g("reflect"), id, (w.e_pos[e] - w.ppos).normalized() * g("knockback"))
	else:
		w.blast(w.ppos, radius(w), dmg, id, g("knockback"))
	return true
