class_name WorldView
extends Node2D
## Dibuja el mundo con llamadas draw_* (sin un nodo por entidad): suelo en
## mosaico infinito, decorado por trozos deterministas, papeletas, auras,
## enemigos, jugador, disparos y números de daño. También los objetos del mapa,
## los efectos (congelación, aforamiento, destello de la moción) y una flecha en
## el borde hacia los objetos con "pointer" (las urnas) que quedan fuera.

const CHUNK := 256.0
const VIEW_HALF := Vector2(336, 196)  # media pantalla (640x360) + margen


## Media pantalla del lienzo real + margen (crece con World.set_view).
func _view_half() -> Vector2:
	return w.screen_half + (VIEW_HALF - World.SCREEN_HALF)

var w: World
var _ground: Texture2D
var _props: Array = []  # [{tex, weight}]
var _prop_total := 0.0
var _chunks: Dictionary = {}  # Vector2i -> Array[[Texture2D, Vector2]]
var _etex: Array[Texture2D] = []
var _escale := PackedFloat32Array()  # escala del sprite por tipo de enemigo
var _elite_scale := 1.5
var _gem_tiers: Array = []  # [[min, tex]]
var _ptex: Array[Texture2D] = []  # textura por kind - 1 (data/pickups)
var _pointer: PackedByteArray = []  # por kind - 1: 1 si lleva flecha fuera de pantalla
var _player_tex: Texture2D
var _shot_tex: Dictionary = {}
var _zone_tex: Dictionary = {}
const SLEEPER_GAP := 12.0  # px entre traviesas
const C_RAIL := Color("c8c8d4")
const C_RAIL_DARK := Color("4a4a5a")
const C_SLEEPER := Color("8a5a3a")
const C_SLEEPER_DARK := Color("2a1e22")
var _sleeper: Texture2D = preload("res://assets/sprites/weapons/traviesa.png")
var _boom: Texture2D = preload("res://assets/sprites/weapons/tren_boom.png")
var _car_tex: Dictionary = {}
var _colors: Dictionary = {}  # id de arma -> [Color, Color] ("colors" en sus datos)
var _font: Font
var _font_x2: Font
## Lo que tardó el último _draw (µs, sin la GPU) y cuántos enemigos se pintaron.
var draw_us := 0
var drawn_enemies := 0


func setup(world: World) -> void:
	w = world
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ground = load(str(w.stage["ground"]))
	for p in w.stage.get("props", []):
		var t: Texture2D = load(str(p["sprite"]))
		_props.append([t, float(p.get("weight", 1))])
		_prop_total += float(p.get("weight", 1))
	for t in w.etypes:
		_etex.append(load(str(t["def"]["sprite"])))
		_escale.append(float(t["scale"]))
	_elite_scale = float(w.db.progression.get("elite", {}).get("scale", 1.5))
	for g in w.db.progression.get("gem_tiers", []):
		_gem_tiers.append([int(g["min"]), load(str(g["sprite"]))])
	_gem_tiers.sort_custom(func(a, b): return a[0] > b[0])
	for p in w.ptypes:
		_ptex.append(load(str(p["sprite"])))
		_pointer.append(1 if p.get("pointer", false) else 0)
	_player_tex = load(str(w.character["sprite"]))
	_font = UI.font
	_font_x2 = UI.font_x2


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if w == null:
		return
	var t0 := Time.get_ticks_usec()
	var vh := _view_half()
	var view := Rect2(w.ppos - vh, vh * 2.0)
	_draw_ground(view)
	_draw_props(view)
	_draw_wakes(view)
	_draw_zones(view)
	_draw_tracks(view)
	_draw_gems(view)
	_draw_auras()
	_draw_enemies(view)
	_draw_player()
	_draw_shots()
	_draw_trains(view)
	_draw_fx()
	_draw_numbers()
	_draw_notes()
	_draw_pointers()
	if w.flash_t > 0.0:
		draw_rect(view.grow(8), Color(1, 1, 1, clampf(w.flash_t * 2.5, 0.0, 0.75)))
	draw_us = Time.get_ticks_usec() - t0


func _draw_ground(view: Rect2) -> void:
	var ts := _ground.get_size()
	var start := (view.position / ts).floor() * ts
	var size := ((view.end - start) / ts).ceil() * ts
	draw_texture_rect(_ground, Rect2(start, size), true)


func _draw_props(view: Rect2) -> void:
	if _props.is_empty():
		return
	var c0 := Vector2i((view.position / CHUNK).floor())
	var c1 := Vector2i((view.end / CHUNK).floor())
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			for it in _chunk(Vector2i(cx, cy)):
				draw_texture(it[0], it[1])


## Decorado de un trozo: siempre el mismo para las mismas coordenadas.
func _chunk(c: Vector2i) -> Array:
	if _chunks.has(c):
		return _chunks[c]
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(c.x, c.y, 7919))
	var out := []
	var n := int(float(w.stage.get("props_per_chunk", 1.0)) + r.randf())
	for k in n:
		var pick := r.randf() * _prop_total
		var tex: Texture2D = _props[0][0]
		for p in _props:
			pick -= p[1]
			if pick <= 0.0:
				tex = p[0]
				break
		var pos := Vector2(c) * CHUNK + Vector2(r.randf_range(8, CHUNK - 40), r.randf_range(8, CHUNK - 40))
		out.append([tex, pos.floor()])
	if _chunks.size() > 400:
		_chunks.clear()
	_chunks[c] = out
	return out


func _draw_gems(view: Rect2) -> void:
	for i in w.g_count:
		var p := w.g_pos[i]
		if not view.has_point(p):
			continue
		var k := w.g_kind[i]
		if k == 0:
			var tex: Texture2D = _gem_tiers[_gem_tiers.size() - 1][1]
			for g in _gem_tiers:
				if w.g_val[i] >= g[0]:
					tex = g[1]
					break
			draw_texture(tex, (p - tex.get_size() * 0.5).floor())
		else:
			# objetos: sombra y un leve vaivén para que se distingan de las papeletas
			var tex := _ptex[k - 1]
			var sz := tex.get_size()
			var bob := roundf(sin(w.time * 4.0 + i) * 1.5)
			draw_rect(Rect2((p + Vector2(-sz.x * 0.35, sz.y * 0.5)).floor(), Vector2(sz.x * 0.7, 2)), Color(0, 0, 0, 0.3))
			draw_texture(tex, (p - sz * 0.5 + Vector2(0, bob - 2)).floor())


func _draw_auras() -> void:
	for wp in w.weapons:
		if wp.kind == "aura":
			var r := wp.radius(w)
			if str(wp.def.get("fx", "")) == "zbe":
				_draw_zbe(r)
			# "colors" del arma: relleno y brillo (por defecto, lila)
			var ac := _colors_of(wp, Color(0.75, 0.7, 0.85), Color(0.9, 0.85, 1.0))
			draw_circle(w.ppos, r, Color(ac[0], 0.12 + wp.pulse * 1.2))
			draw_arc(w.ppos, r, 0.0, TAU, 48, Color(ac[1], 0.45), 1.0)
			# motas girando
			for k in 6:
				var a := w.time * 0.8 + TAU * k / 6.0
				var q := w.ppos + Vector2.RIGHT.rotated(a) * r * (0.55 + 0.25 * sin(w.time * 2.0 + k))
				draw_rect(Rect2(q.floor(), Vector2(2, 2)), Color(ac[1], 0.5))
		elif wp.kind == "cone" and wp.g("angle") >= 360.0:
			# ventilador permanente: aspas de papel girando
			var reach := wp.g("range", 70.0) * wp.area(w)
			for k in 3:
				var a := w.time * 6.0 + TAU * k / 3.0
				draw_line(w.ppos, w.ppos + Vector2.RIGHT.rotated(a) * reach, Color(UI.C_PAPER, 0.35), 3.0)
		elif wp.kind == "screen":
			_draw_screen_weapon(wp)
		elif wp.kind == "beam":
			_draw_beam(wp)
		elif wp.kind == "barrier":
			_draw_barrier(wp)
		elif wp.kind == "orbit":
			var tex: Texture2D = _shot(wp)
			if tex:
				var sc := wp.area(w) * _scale_of(wp)
				var points := wp.orbit_points(w)
				if wp.def.has("trail"):
					var tc := Color(str(wp.def["trail"]))
					var wide := PackedVector2Array()
					var thin := PackedVector2Array()
					for q in points:
						var rel: Vector2 = q - w.ppos
						_add_arc(wide, w.ppos, rel.length(), rel.angle() - 0.9, rel.angle(), 6)
						_add_arc(thin, w.ppos, rel.length(), rel.angle() - 0.45, rel.angle(), 4)
					if not wide.is_empty():
						draw_multiline(wide, Color(tc, 0.25), 3.0 * sc)
						draw_multiline(thin, Color(tc, 0.55), 2.0)
				for q in points:
					draw_set_transform(q, 0.0, Vector2(sc, sc))
					draw_texture(tex, -tex.get_size() * 0.5)
				draw_set_transform(Vector2.ZERO)


## Láser: haz grueso del color del arma con el centro blanco.
func _draw_beam(wp: Weapon) -> void:
	if wp.beam_dirs.is_empty():
		return
	var bc := _colors_of(wp, Color(0.6, 0.85, 1.0), Color.WHITE)
	var reach := wp.g("range", 130.0) * wp.area(w)
	var width := wp.g("width", 5.0) * wp.area(w)
	var flick := 0.8 + 0.2 * sin(w.time * 40.0)
	for d in wp.beam_dirs:
		var a := w.ppos + d * 6.0
		var b := w.ppos + d * reach
		draw_line(a, b, Color(bc[0], 0.35 * flick), width * 2.0)
		draw_line(a, b, Color(bc[0], 0.9), maxf(2.0, width))
		draw_line(a, b, Color(bc[1], 0.95), maxf(1.0, width * 0.35))
		draw_circle(b, width * 0.8, Color(bc[1], 0.6 * flick))


## Barrera: un bloque por carga girando a tu alrededor (destello al parar un golpe).
func _draw_barrier(wp: Weapon) -> void:
	var tex := _shot(wp)
	var bc := _colors_of(wp, Color(0.8, 0.5, 0.3), Color(1, 0.9, 0.7))
	var n := maxi(0, wp.charges)
	for k in n:
		var q := w.ppos + Vector2.RIGHT.rotated(w.time * 1.2 + TAU * k / maxf(1.0, n)) * 15.0
		if tex:
			var bs := 0.8 * _scale_of(wp)
			draw_set_transform(q, 0.0, Vector2(bs, bs))
			draw_texture(tex, -tex.get_size() * 0.5)
			draw_set_transform(Vector2.ZERO)
		else:
			# brazos entrelazados: eslabones del color del arma
			draw_arc(q, 5.5, 0.0, TAU, 14, bc[0], 3.0)
			draw_arc(q, 5.5, -2.4, -0.7, 6, bc[1], 1.0)
	if n > 0:
		draw_arc(w.ppos, 15.0, 0.0, TAU, 32, Color(bc[1], 0.25), 1.0)
	if wp.pulse > 0.0:
		draw_arc(w.ppos, wp.radius(w) * (1.2 - wp.pulse), 0.0, TAU, 32, Color(bc[1], wp.pulse * 3.0), 2.0)


## Ultra que golpea toda la pantalla: "superilla" pinta el suelo de un damero de
## lunares que se encienden por turnos (urbanismo táctico); "flash" deja el
## marco de una foto.
func _draw_screen_weapon(wp: Weapon) -> void:
	var half := w.screen_half - (World.SCREEN_HALF - Vector2(320, 180))  # medio lienzo
	match str(wp.def.get("style", "")):
		"superilla":
			var cols := [Color("f2c230"), Color("4a8ae0"), Color("50c050"), Color("e05a8a")]
			var step := Weapon.GRID_CELL
			var c0 := ((w.ppos - half) / step).floor()
			var a := 0.1 + wp.pulse * 0.6
			for y in range(0, 9):
				for x in range(0, 15):
					var cx := int(c0.x) + x
					var cy := int(c0.y) + y
					var lit := ((cx + cy) & 1) == wp.parity
					var q := Vector2(cx, cy) * step
					var col: Color = cols[(cx * 3 + cy) & 3]
					if lit:
						# casilla que acaba de pegar: pintada y con lunar
						draw_rect(Rect2(q + Vector2(3, 3), Vector2(step - 6, step - 6)), Color(col, a * 0.5))
						draw_circle(q + Vector2(step, step) * 0.5, 7.0, Color(col, 0.3 + a))
					else:
						draw_circle(q + Vector2(step, step) * 0.5, 4.0, Color(col, 0.14))
			# bloques de hormigón pintados en las esquinas de la superilla
			for k in 4:
				var c: Vector2 = w.ppos + Vector2(1 if k & 1 else -1, 1 if k & 2 else -1) * (half - Vector2(30, 24))
				draw_rect(Rect2((c - Vector2(8, 5)).floor(), Vector2(16, 10)), Color(0.8, 0.8, 0.78, 0.8))
				draw_rect(Rect2((c - Vector2(8, 5)).floor(), Vector2(16, 3)), Color(cols[k], 0.9))
		"flash":
			if wp.pulse > 0.0:
				# marco de foto que se cierra sobre la pantalla
				var m := 6.0 + 30.0 * wp.pulse
				var r := Rect2(w.ppos - half + Vector2(m, m), half * 2.0 - Vector2(m, m) * 2.0)
				draw_rect(r, Color(1, 1, 1, wp.pulse * 2.0), false, 3.0)


func _colors_of(wp: Weapon, a: Color, b: Color) -> Array:
	if not _colors.has(wp.id):
		var c: Array = wp.def.get("colors", [])
		_colors[wp.id] = [Color(str(c[0])), Color(str(c[1]))] if c.size() >= 2 else [a, b]
	return _colors[wp.id]


const SPARK_DIRS: Array[Vector2] = [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]
const C_TAR := Color(0.05, 0.04, 0.07, 0.38)
const C_TAR_HI := Color(0.35, 0.35, 0.45, 0.7)


func _draw_zones(view: Rect2) -> void:
	var grow := view.grow(64)
	var rings: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
	for z in w.zones:
		if not grow.has_point(z.pos):
			continue
		match z.mode:
			World.Z_PUDDLE:
				var fade := clampf(z.life / 0.4, 0.0, 1.0) * clampf((z.life0 - z.life) / 0.2, 0.0, 1.0)
				var r := z.radius * (0.6 + 0.4 * fade)
				var pc := _colors_of(z.weapon, C_TAR, C_TAR_HI)
				var tar: Color = pc[0]
				var hi: Color = pc[1]
				draw_circle(z.pos, r, Color(tar, tar.a * fade))
				draw_circle(z.pos + Vector2(r * 0.4, r * 0.2), r * 0.45, Color(tar, tar.a * fade))
				draw_arc(z.pos, r, 0.0, TAU, 24, Color(hi, 0.5 * fade), 1.0)
				# brillos y burbujas
				for k in 3:
					var q: Vector2 = z.pos + Vector2(cos(k * 2.1 + z.life0), sin(k * 1.7)) * r * 0.5
					var bub := 1.0 + float((int(w.time * 4.0) + k) % 3 == 0)
					draw_rect(Rect2(q.floor(), Vector2(bub, bub)), Color(hi, hi.a * fade))
			World.Z_MINE:
				if z.done:
					continue
				var tex := _shot(z.weapon)
				var sc := clampf(z.radius / 28.0, 0.6, 1.6) * _scale_of(z.weapon)
				var armed := z.t <= 0.0
				if armed:
					# armada: aro que late (se pintan juntos al final, por intensidad)
					var beat := fmod(w.time * 1.6 + z.pos.x * 0.01, 1.0)
					_add_arc(rings[int(beat * 3.0)], z.pos, 5.0 + 9.0 * beat, 0.0, TAU, 12)
				var mod := Color.WHITE if armed else Color(1, 1, 1, 0.6)
				if tex:
					draw_set_transform(z.pos, 0.0, Vector2(sc, sc))
					draw_texture(tex, -tex.get_size() * 0.5, mod)
					draw_set_transform(Vector2.ZERO)
			World.Z_STRIKE:
				if z.done:
					continue
				# sombra que crece y el saco que cae
				var k := 1.0 - clampf(z.t / maxf(0.01, z.weapon.g("delay", 0.6)), 0.0, 1.0)
				draw_circle(z.pos, z.radius * (0.4 + 0.6 * k), Color(0, 0, 0, 0.15 + 0.25 * k))
				draw_arc(z.pos, z.radius, 0.0, TAU, 24, Color(UI.C_GOLD, 0.35), 1.0)
				var tex := _ztex(z.weapon)
				if tex:
					var p: Vector2 = z.pos - Vector2(0, 120.0 * (1.0 - k))
					draw_texture(tex, (p - tex.get_size() * 0.5).floor())
			World.Z_TRAIL:
				# lunares pintados en el asfalto (colores del arma, alternando)
				var fade := clampf(z.life / 0.5, 0.0, 1.0)
				var pc := _colors_of(z.weapon, Color("f2c23060"), Color("4a8ae0"))
				var col: Color = pc[0] if (int(z.pos.x + z.pos.y) & 16) == 0 else pc[1]
				draw_circle(z.pos, z.radius * 0.85, Color(col, col.a * fade if col.a < 1.0 else 0.55 * fade))
				draw_arc(z.pos, z.radius * 0.85, 0.0, TAU, 16, Color(1, 1, 1, 0.25 * fade), 1.0)
			World.Z_TURRET:
				var tex := _ztex(z.weapon)
				var fade := clampf(z.life / 0.4, 0.0, 1.0)
				if z.weapon.g("heal") > 0.0:
					draw_arc(z.pos, z.radius, 0.0, TAU, 32, Color(0.5, 1, 0.5, 0.35 * fade), 1.0)
				if tex:
					var sc := _scale_of(z.weapon)
					draw_set_transform(z.pos, 0.0, Vector2(sc, sc))
					draw_texture(tex, -tex.get_size() * 0.5, Color(1, 1, 1, fade))
					draw_set_transform(Vector2.ZERO)
				_draw_turret_fx(z, fade)
			World.Z_PET:
				var tex := _shot(z.weapon)
				if tex:
					var bob := sin(w.time * 12.0 + z.seed * 5.0) * 1.5
					var sx := -1.0 if z.vel.x < -0.05 else 1.0
					draw_set_transform(z.pos + Vector2(0, bob), 0.0, Vector2(sx, 1.0))
					draw_texture(tex, -tex.get_size() * 0.5)
					draw_set_transform(Vector2.ZERO)
			World.Z_VORTEX when z.star:
				_draw_star(z)
			World.Z_HIVE:
				_draw_hive(z)
			World.Z_VORTEX:
				# remolino: espirales que giran hacia dentro
				var vc := _colors_of(z.weapon, Color(0.25, 0.2, 0.4), Color(0.8, 0.7, 1.0))
				var fade := clampf(z.life / 0.4, 0.0, 1.0) * clampf((z.life0 - z.life) / 0.3, 0.0, 1.0)
				draw_circle(z.pos, z.radius * 0.95, Color(0, 0, 0, 0.18 * fade))
				for k in 4:
					var a0 := -w.time * 4.0 + TAU * k / 4.0
					var pts := PackedVector2Array()
					for j in 9:
						var f := j / 8.0
						pts.append(z.pos + Vector2.RIGHT.rotated(a0 + f * 2.4) * z.radius * (1.0 - f * 0.85))
					draw_polyline(pts, Color(vc[k & 1], 0.7 * fade), 2.0)
				draw_circle(z.pos, 5.0, Color(vc[0], fade))
				if str(z.weapon.def.get("fx", "")) == "papeles":
					for k in 14:
						var f := fmod(w.time * 0.7 + k * 0.071, 1.0)
						var q: Vector2 = z.pos + Vector2.RIGHT.rotated(-w.time * 3.0 + k * 2.4) * z.radius * (1.0 - f)
						draw_set_transform(q, w.time * 5.0 + k, Vector2.ONE)
						draw_rect(Rect2(-3, -4, 6, 8), Color(0.97, 0.95, 0.88, fade))
						draw_line(Vector2(-2, -1), Vector2(2, -1), Color(0.3, 0.3, 0.4, fade), 1.0)
						draw_set_transform(Vector2.ZERO)
				var tex := _shot(z.weapon)
				if tex:
					draw_texture(tex, (z.pos - tex.get_size() * 0.5).floor(), Color(1, 1, 1, fade))
			World.Z_DECOY:
				# el señuelo, con un aro discontinuo hasta donde atrae
				var fade := clampf(z.life / 0.4, 0.0, 1.0)
				var segs := 20
				for k in segs:
					if k % 2 == 0:
						var a0 := TAU * k / segs + w.time * 0.5
						draw_arc(z.pos, z.trigger, a0, a0 + TAU / segs, 3, Color(UI.C_GOLD, 0.25 * fade), 1.0)
				var tex := _shot(z.weapon)
				if tex:
					var sc := (1.0 + 0.08 * sin(w.time * 8.0)) * _scale_of(z.weapon)
					draw_set_transform(z.pos, 0.0, Vector2(sc, sc))
					draw_texture(tex, -tex.get_size() * 0.5, Color(1, 1, 1, fade))
					draw_set_transform(Vector2.ZERO)
				if str(z.weapon.def.get("fx", "")) == "humo":
					# bocanadas que suben, crecen y se deshacen
					for k in 9:
						var f := fmod(w.time * 0.45 + k / 9.0, 1.0)
						var q: Vector2 = z.pos + Vector2(sin(k * 2.4 + w.time) * (8.0 + 22.0 * f), 6.0 - 26.0 * f + cos(k * 1.9) * 8.0)
						var g := 0.55 + 0.2 * float(k % 3) * 0.5
						draw_circle(q, 9.0 + 17.0 * f, Color(g + 0.1, g + 0.1, g + 0.15, 0.7 * (1.0 - f) * fade))
			World.Z_NOVA:
				# cinta a rayas (roja y blanca salvo que el arma diga "colors")
				var r := z.r_now
				var segs := 28
				var nc := _colors_of(z.weapon, UI.C_RED, Color("f0f0e8"))
				for k in segs:
					var a0 := TAU * k / segs + w.time
					var col: Color = nc[0] if k % 2 == 0 else nc[1]
					draw_arc(z.pos, r, a0, a0 + TAU / segs, 3, col, 2.0)
	for k in 3:
		if not rings[k].is_empty():
			draw_multiline(rings[k], Color(1, 0.85, 0.3, 0.6 - 0.2 * k), 1.0)


func _scale_of(wp: Weapon) -> float:
	return float(wp.def.get("draw_scale", 1.0))


## Zona de bajas emisiones: señales girando en el borde y humo que sale despedido.
func _draw_zbe(r: float) -> void:
	for k in 8:
		var q := w.ppos + Vector2.RIGHT.rotated(w.time * 0.6 + TAU * k / 8.0) * r
		draw_circle(q, 6.0, Color("c8283a"))
		draw_circle(q, 4.0, Color("f0f0e8"))
		draw_line(q + Vector2(-3, 3), q + Vector2(3, -3), Color("c8283a"), 1.5)
	for k in 14:
		var f := fmod(w.time * 0.9 + k * 0.37, 1.0)
		var q := w.ppos + Vector2.RIGHT.rotated(k * 2.4) * r * (1.0 + 0.35 * f)
		draw_circle(q, 2.0 + 3.0 * f, Color(0.45, 0.45, 0.5, 0.5 * (1.0 - f)))
	var wave := fmod(w.time * 1.3, 1.0)
	draw_arc(w.ppos, r * wave, 0.0, TAU, 48, Color(0.6, 1.0, 0.6, 0.45 * (1.0 - wave)), 2.0)


## Mesas de firmas (hojas girando) y locales de obra social (latido y corazones).
func _draw_turret_fx(z: World.Zone, fade: float) -> void:
	match str(z.weapon.def.get("fx", "")):
		"firmas":
			for k in 5:
				var q: Vector2 = z.pos + Vector2.RIGHT.rotated(w.time * 2.5 + TAU * k / 5.0) * Vector2(17, 10).length() * 0.9
				draw_set_transform(q, w.time * 4.0 + k, Vector2.ONE)
				draw_rect(Rect2(-2, -3, 5, 6), Color(0.97, 0.95, 0.88, 0.9 * fade))
				draw_set_transform(Vector2.ZERO)
		"refugio":
			var beat := fmod(w.time * 0.9, 1.0)
			draw_arc(z.pos, z.radius * beat, 0.0, TAU, 40, Color(0.55, 1.0, 0.55, 0.7 * (1.0 - beat) * fade), 2.0)
			for k in 4:
				var f := fmod(w.time * 0.7 + k * 0.25, 1.0)
				var q: Vector2 = z.pos + Vector2(sin(k * 2.7) * 20.0, -6.0 - 26.0 * f)
				var col := Color(1.0, 0.4, 0.55, (1.0 - f) * fade)
				draw_circle(q + Vector2(-2, 0), 2.2, col)
				draw_circle(q + Vector2(2, 0), 2.2, col)
				draw_colored_polygon(PackedVector2Array([q + Vector2(-4, 0.5), q + Vector2(4, 0.5), q + Vector2(0, 5)]), col)


## Explosión propia: onda y trozos que salen despedidos y caen.
func _draw_debris(f: World.Fx, a: float) -> void:
	var o := f.pts[0]
	var r := f.pts[1].x
	var style := int(f.pts[1].y)
	var p := 1.0 - a
	var cols: Array = [
		[Color("7fd06a"), Color("c8f0b0"), Color("f2c230")],
		[Color("8a5a30"), Color("3aa050"), Color("c08050")],
		[Color("b0583a"), Color("e0c090"), Color("808088")],
		[Color("3aa050"), Color("f0f0e8"), Color("e05a8a")]][style]
	draw_arc(o, r * (0.35 + 0.75 * p), 0.0, TAU, 28, Color(cols[1], a), 3.0)
	draw_circle(o, r * 0.7 * a, Color(cols[0], 0.45 * a))
	var size := Vector2(6, 3) if style == 0 or style == 3 else Vector2(4, 4)
	for k in 14:
		var dir := Vector2.RIGHT.rotated(k * 0.449 + o.x)
		var q := o + dir * r * p * (0.6 + 0.5 * float(k % 3) * 0.5) + Vector2(0, -22.0 * sin(p * PI))
		draw_set_transform(q, p * 9.0 + k, Vector2.ONE)
		draw_rect(Rect2(-size * 0.5, size), Color(cols[k % 3], minf(1.0, a * 2.0)))
		draw_set_transform(Vector2.ZERO)


## Confeti y destello donde cae cada descarga (mayoría absoluta).
func _draw_confetti(f: World.Fx, a: float) -> void:
	var p := 1.0 - a
	var cols := [Color("f2c230"), Color("4a8ae0"), Color("e05a8a"), Color("f0f0e8")]
	for i in f.pts.size():
		var o := f.pts[i]
		draw_circle(o, 5.0 * a, Color(1, 1, 0.8, 0.45 * a))
		for k in 5:
			var q := o + Vector2.RIGHT.rotated(k * 1.256 + i) * 16.0 * p + Vector2(0, 18.0 * p * p - 6.0 * p)
			draw_rect(Rect2(q.floor(), Vector2(3, 3)), Color(cols[(i + k) % 4], minf(1.0, a * 2.0)))

## Añade a `out` los segmentos de un arco (para pintar muchos con un solo draw_multiline).
func _add_arc(out: PackedVector2Array, c: Vector2, r: float, a0: float, a1: float, n: int) -> void:
	var prev := c + Vector2.from_angle(a0) * r
	for k in range(1, n + 1):
		var q := c + Vector2.from_angle(a0 + (a1 - a0) * k / n) * r
		out.append(prev)
		out.append(q)
		prev = q


func _draw_fx() -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for k in w.spark_t.size():
		var t := w.spark_t[k]
		if t <= 0.0:
			continue
		var q := w.spark_pos[k]
		var len := 3.0 + 6.0 * (1.0 - t / 0.18)
		var col := Color(w.spark_col[k], t / 0.18)
		for d in SPARK_DIRS:
			pts.append(q + d * len * 0.3)
			pts.append(q + d * len * 0.8)
			cols.append(col)
	if not pts.is_empty():
		draw_multiline_colors(pts, cols, 1.5)
	for f in w.fx:
		var a := clampf(f.t / f.t0, 0.0, 1.0)
		match f.kind:
			World.FX_CHAIN:
				# rayo en zigzag entre cada par de puntos
				for i in range(0, f.pts.size() - 1, 2):
					var p0 := f.pts[i]
					var p1 := f.pts[i + 1]
					var d := p1 - p0
					var n := Vector2(-d.y, d.x).normalized()
					var prev := p0
					for k in range(1, 5):
						var q := p0 + d * (k / 4.0)
						if k < 4:
							q += n * (3.0 if (k + i) % 2 == 0 else -3.0)
						draw_line(prev, q, Color(1, 0.95, 0.4, a), 2.0)
						draw_line(prev, q, Color(1, 1, 1, a), 1.0)
						prev = q
					draw_rect(Rect2((p1 - Vector2(2, 2)).floor(), Vector2(4, 4)), Color(1, 1, 0.6, a))
			World.FX_CONE:
				# pts: [origen, dirección, (alcance, medio ángulo)]
				var o := f.pts[0]
				var dir := f.pts[1]
				var reach := f.pts[2].x
				# más de media vuelta pliega el polígono (falla la triangulación)
				var half := minf(f.pts[2].y, PI * 0.97)
				if reach >= 1.0 and not dir.is_zero_approx():
					var poly := PackedVector2Array([o])
					for k in 9:
						poly.append(o + dir.rotated(-half + 2.0 * half * k / 8.0) * reach * (1.15 - 0.15 * a))
					draw_colored_polygon(poly, Color(UI.C_PAPER, 0.28 * a))
				for k in 7:
					var q := o + dir.rotated(-half + 2.0 * half * fmod(k * 0.37 + f.t0, 1.0)) * reach * (1.0 - a * 0.6 + 0.1 * k / 7.0)
					draw_rect(Rect2(q.floor(), Vector2(3, 2)), Color(UI.C_PAPER, a))
			World.FX_BOOM:
				var r := f.pts[1].x * (1.2 - 0.4 * a)
				draw_circle(f.pts[0], r, Color(1, 0.85, 0.4, 0.35 * a))
				draw_arc(f.pts[0], r, 0.0, TAU, 24, Color(1, 1, 0.8, a), 2.0)
			World.FX_DEBRIS:
				_draw_debris(f, a)
			World.FX_CONFETTI:
				_draw_confetti(f, a)
			World.FX_STAR:
				_draw_star_burst(f, a)
			World.FX_HIVE:
				_draw_hive_burst(f, a)
			World.FX_EXPLO:
				# bola de fuego (4 fotogramas) a la escala del radio, con onda y chispas
				var r := f.pts[1].x
				var frame := clampi(int((1.0 - a) * 4.0), 0, 3)
				var sc := r / 18.0
				draw_arc(f.pts[0], r * (1.25 - 0.5 * a), 0.0, TAU, 24, Color(1, 0.9, 0.6, 0.6 * a), 2.0)
				draw_set_transform(f.pts[0], f.pts[1].y * TAU, Vector2(sc, sc))
				draw_texture_rect_region(_boom, Rect2(-16, -16, 32, 32), Rect2(frame * 32, 0, 32, 32))
				draw_set_transform(Vector2.ZERO)
				for k in 8:
					var ang := f.pts[1].y * 40.0 + k * 0.785
					var q: Vector2 = f.pts[0] + Vector2.RIGHT.rotated(ang) * r * (1.6 - a)
					draw_rect(Rect2(q.floor(), Vector2(2, 2)), Color(1, 0.95, 0.5, a))


# ---------------------------------------------------------------------------
# Estela de agua (yate), estrella (Bendición) y panal (colmena)
# ---------------------------------------------------------------------------

const C_WATER := Color(0.28, 0.6, 0.86)
const C_WATER_HI := Color(0.62, 0.9, 1.0)
const C_FOAM := Color(0.96, 0.99, 1.0)


## Estela de las lanchas: una lengua de agua que se abre en V detrás de la lancha,
## con bordes de espuma que ondulan, ondas que se alejan del centro, espuma
## revuelta junto a la popa y salpicaduras en la proa. Cada trozo se desvanece
## al cumplir su vida (fundido).
func _draw_wakes(view: Rect2) -> void:
	var grow := view.grow(40)
	for wk in w.wakes:
		var n := wk.pts.size()
		if n < 2:
			continue
		var left := PackedVector2Array()
		var right := PackedVector2Array()
		var inner_l := PackedVector2Array()
		var inner_r := PackedVector2Array()
		var cols := PackedColorArray()
		var cols_in := PackedColorArray()
		var foam_cols := PackedColorArray()
		var ripples := PackedVector2Array()
		var ripple_cols := PackedColorArray()
		var dots: Array = []
		var shift := int(w.time * 12.0) % 3
		var nrm := Vector2.ZERO
		var dir := wk.dir
		for k in n:
			var p := wk.pts[k]
			# dirección local (el yate gira al perseguir)
			var dv := wk.pts[mini(k + 1, n - 1)] - wk.pts[maxi(k - 1, 0)]
			if dv.length_squared() > 0.01:
				dir = dv.normalized()
			nrm = Vector2(-dir.y, dir.x)
			var age := w.time - wk.born[k]
			var f := clampf(age / wk.life, 0.0, 1.0)
			var alpha := (1.0 - f) * (1.0 - f * 0.4) * clampf(age / 0.08, 0.3, 1.0)
			var h := wk.width * (0.35 + 0.8 * f)
			var wob := sin(w.time * 9.0 + float(k) * 0.8) * 1.2
			left.append(p + nrm * (h + wob))
			right.append(p - nrm * (h - wob))
			inner_l.append(p + nrm * h * 0.45)
			inner_r.append(p - nrm * h * 0.45)
			cols.append(Color(C_WATER, 0.42 * alpha))
			cols_in.append(Color(C_WATER_HI, 0.3 * alpha))
			foam_cols.append(Color(C_FOAM, 0.85 * alpha))
			if not grow.has_point(p):
				continue
			# ondas en V que se alejan del centro según envejecen
			if (k + shift) % 3 == 0 and f > 0.05:
				for side in [-1.0, 1.0]:
					var o: Vector2 = nrm * side
					ripples.append(p + o * h * 0.55)
					ripples.append(p + o * h * 0.95 - dir * 5.0)
					ripple_cols.append(Color(C_FOAM, 0.55 * alpha))
			# espuma revuelta detrás de la lancha
			if age < 0.6 and k % 2 == 0:
				var j := sin(w.time * 31.0 + float(k) * 2.3)
				dots.append([p + nrm * j * h * 0.6, Color(C_FOAM, 0.9 * (1.0 - age / 0.6))])
		_strip(left, right, cols)
		_strip(inner_l, inner_r, cols_in)
		draw_polyline_colors(left, foam_cols, 2.0)
		draw_polyline_colors(right, foam_cols, 2.0)
		if not ripples.is_empty():
			draw_multiline_colors(ripples, ripple_cols, 1.0)
		for d in dots:
			draw_rect(Rect2((d[0] as Vector2).floor(), Vector2(2, 2)), d[1])
		if wk.open:
			# salpicaduras en la proa
			var head := wk.pts[n - 1]
			for j in 7:
				var spread := (2.0 + j * 1.6) * sin(w.time * 47.0 + j * 2.1)
				var q := head - dir * (j * 2.5) + nrm * spread
				draw_rect(Rect2(q.floor(), Vector2(2, 2) if j % 3 else Vector2(1, 1)), Color(C_FOAM, 0.95 - j * 0.1))


var _strip_idx := PackedInt32Array()


## Tira de triángulos entre dos bordes de `n` puntos (sin triangular un polígono
## en cada fotograma, que es caro): puntos [izquierda..., derecha...].
func _strip(l: PackedVector2Array, r: PackedVector2Array, cols: PackedColorArray) -> void:
	var n := l.size()
	if _strip_idx.size() != (n - 1) * 6:
		_strip_idx.resize((n - 1) * 6)
		for k in n - 1:
			var o := k * 6
			_strip_idx[o] = k
			_strip_idx[o + 1] = k + 1
			_strip_idx[o + 2] = n + k
			_strip_idx[o + 3] = n + k
			_strip_idx[o + 4] = k + 1
			_strip_idx[o + 5] = n + k + 1
	var pts := l + r
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _strip_idx, pts, cols + cols)


## Vértices de la estrella de seis puntas (0-2 y 3-5, los dos triángulos).
func _star_pts(c: Vector2, r: float, ang: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in 3:
		out.append(c + Vector2.RIGHT.rotated(ang - PI * 0.5 + TAU * k / 3.0) * r)
	for k in 3:
		out.append(c + Vector2.RIGHT.rotated(ang + PI * 0.5 + TAU * k / 3.0) * r)
	return out


## Bendición de Neyantahu: disco blanco con dos franjas azules (bandera) y una
## estrella azul de trazo blanco que se dibuja trazo a trazo con un destello en
## la punta del lápiz; después gira y late, con chispas en las puntas.
func _draw_star(z: World.Zone) -> void:
	var sc := _colors_of(z.weapon, Color("1a4fc8"), Color.WHITE)
	var blue: Color = sc[0]
	var white: Color = sc[1]
	var age: float = z.life0 - z.life
	var fade := clampf(z.life / 0.3, 0.0, 1.0) * clampf(age / 0.15, 0.0, 1.0)
	var r := w.star_radius(z)
	var pts := w.star_points(z)
	# fondo: la bandera en redondo
	var rd := r * 1.12
	draw_circle(z.pos, rd, Color(white, 0.16 * fade))
	for sy in [-1.0, 1.0]:
		var y0: float = sy * rd * 0.66
		var hh := maxf(2.0, rd * 0.13)
		var xh := sqrt(maxf(0.0, rd * rd - y0 * y0)) * 0.96
		draw_rect(Rect2((z.pos + Vector2(-xh, y0 - hh * 0.5)).floor(), Vector2(xh * 2.0, hh).floor()), Color(blue, 0.32 * fade))
	draw_arc(z.pos, rd, 0.0, TAU, 40, Color(blue, 0.35 * fade), 1.0)
	# trazos: los completos y el que se está dibujando
	var prog := clampf(age / World.STAR_DRAW, 0.0, 1.0) * 6.0
	var full := int(prog)
	var seg := PackedVector2Array()
	for k in mini(full, 6):
		seg.append(pts[World.STAR_SEG[k * 2]].floor())
		seg.append(pts[World.STAR_SEG[k * 2 + 1]].floor())
	var tip := Vector2.INF
	if full < 6:
		var a := pts[World.STAR_SEG[full * 2]]
		var b := pts[World.STAR_SEG[full * 2 + 1]]
		tip = a.lerp(b, prog - float(full))
		seg.append(a.floor())
		seg.append(tip.floor())
	if seg.is_empty():
		return
	var pulse := 0.5 + 0.5 * sin(age * 7.0)
	var wcols := PackedColorArray()
	var bcols := PackedColorArray()
	var hcols := PackedColorArray()
	for k in seg.size() / 2:
		wcols.append(Color(white, 0.95 * fade))
		bcols.append(Color(blue, fade))
		hcols.append(Color(Color("9ac0ff"), (0.35 + 0.5 * pulse) * fade))
	draw_multiline_colors(seg, wcols, 6.0 + pulse)
	draw_multiline_colors(seg, bcols, 4.0)
	draw_multiline_colors(seg, hcols, 1.0)
	if tip != Vector2.INF:
		# la punta del lápiz: destello en cruz
		var fl := 3.0 + 2.0 * float(int(w.time * 30.0) % 2)
		draw_line(tip - Vector2(fl, 0), tip + Vector2(fl, 0), Color(white, fade), 1.0)
		draw_line(tip - Vector2(0, fl), tip + Vector2(0, fl), Color(white, fade), 1.0)
		draw_rect(Rect2((tip - Vector2(1, 1)).floor(), Vector2(3, 3)), Color(white, fade))
	else:
		# chispas que titilan en las seis puntas
		for k in 6:
			var tw := sin(w.time * 11.0 + k * 1.9)
			if tw > 0.2:
				var q := pts[k].floor()
				var l := 1.0 + 3.0 * tw
				draw_line(q - Vector2(l, 0), q + Vector2(l, 0), Color(white, fade), 1.0)
				draw_line(q - Vector2(0, l), q + Vector2(0, l), Color(white, fade), 1.0)


## Final de la Bendición: la estrella se ensancha y se desvanece con rayos.
func _draw_star_burst(f: World.Fx, a: float) -> void:
	var c: Vector2 = f.pts[0]
	var r: float = f.pts[1].x
	var ang: float = f.pts[2].x if f.pts.size() > 2 else 0.0
	var p := 1.0 - a
	draw_circle(c, r * (0.5 + p * 0.7), Color(1, 1, 1, 0.35 * a))
	var pts := _star_pts(c, r * (0.7 + p * 0.8), ang + p * 1.2)
	var seg := PackedVector2Array()
	for k in 6:
		seg.append(pts[World.STAR_SEG[k * 2]])
		seg.append(pts[World.STAR_SEG[k * 2 + 1]])
	draw_multiline(seg, Color(1, 1, 1, a), 5.0)
	draw_multiline(seg, Color(Color("1a4fc8"), a), 3.0)
	for k in 12:
		var d := Vector2.RIGHT.rotated(ang + TAU * k / 12.0)
		draw_line(c + d * r * (0.3 + p), c + d * r * (0.55 + p * 1.3), Color(1, 1, 1, a * 0.8), 1.0)


var _hive_cache: Dictionary = {}  # radio (px) -> [[desplazamiento, orden 0..1]]


## Celdas del panal dentro de `r` px, ordenadas del centro hacia fuera (en espiral).
## Columnas cada 9 px y filas cada 9, las impares bajadas 5 (encaja la celda de 12x10).
func _hive_cells(r: float) -> Array:
	var key := int(r)
	if _hive_cache.has(key):
		return _hive_cache[key]
	var cells: Array = []
	var n := int(r / 9.0) + 1
	for col in range(-n, n + 1):
		for row in range(-n - 1, n + 2):
			var off := Vector2(col * 9, row * 9 + (5 if absi(col) % 2 == 1 else 0))
			if off.length() <= maxf(4.0, r - 4.0):
				cells.append([off, off.length() + fposmod(off.angle(), TAU) * 0.4])
	cells.sort_custom(func(x, y): return x[1] < y[1])
	var out: Array = []
	for i in cells.size():
		out.append([cells[i][0], float(i) / float(maxi(1, cells.size() - 1))])
	_hive_cache[key] = out
	return out


## La colmena del barrio: charco de miel, celdas que brotan una a una del centro
## hacia fuera con un rebote, brillos que recorren el panal y un enjambre de
## abejas que revolotea por encima.
func _draw_hive(z: World.Zone) -> void:
	var cell := _ztex(z.weapon)
	var bee := _shot(z.weapon)
	var age: float = z.life0 - z.life
	var cells := _hive_cells(z.radius)
	draw_circle(z.pos, z.r_now * 1.08, Color(1.0, 0.72, 0.15, 0.22))
	if cell:
		var half := (cell.get_size() * 0.5).floor()
		for i in cells.size():
			var off: Vector2 = cells[i][0]
			var rank: float = cells[i][1]
			var k := (age - z.lay * 0.9 * rank) / 0.16
			if k <= 0.0:
				continue
			var glint := pow(maxf(0.0, sin(w.time * 3.0 - rank * 6.0 + z.seed)), 12.0)
			var mod := Color(1.0 + 0.5 * glint, 1.0 + 0.4 * glint, 1.0 + 0.2 * glint)
			var p := (z.pos + off).floor()
			if k < 1.0:
				# brota con un rebote (sale de la nada, se pasa y se asienta)
				var u := k - 1.0
				var s := 1.0 + 2.7 * u * u * u + 1.7 * u * u
				draw_set_transform(p, 0.0, Vector2(s, s))
				draw_texture(cell, -half, mod)
				draw_set_transform(Vector2.ZERO)
			else:
				draw_texture(cell, p - half, mod)
	if bee and age > z.lay * 0.4:
		var nb := 3 + cells.size() / 10
		var appear := clampf((age - z.lay * 0.4) / 0.4, 0.0, 1.0)
		for b in nb:
			var ph: float = z.seed + b * 2.39
			var fx := 2.1 + 0.37 * b
			var fy := 3.3 + 0.21 * b
			var q: Vector2 = z.pos + Vector2(cos(w.time * fx + ph) * z.radius * 0.85,
				sin(w.time * fy + ph * 1.3) * z.radius * 0.6 - 8.0) * appear
			q.y += sin(w.time * 24.0 + b) * 1.5
			var sx := -1.0 if -sin(w.time * fx + ph) < 0.0 else 1.0
			draw_set_transform(q.floor(), 0.0, Vector2(sx, 1.0))
			draw_texture(bee, -(bee.get_size() * 0.5).floor())
			draw_set_transform(Vector2.ZERO)


## El panal revienta: las celdas estallan del centro hacia fuera en salpicaduras
## de miel con gotas y el enjambre sale disparado.
func _draw_hive_burst(f: World.Fx, a: float) -> void:
	var c: Vector2 = f.pts[0]
	var r: float = f.pts[2].x if f.pts.size() > 2 else f.pts[1].x
	var seed: float = f.pts[2].y if f.pts.size() > 2 else 0.0
	var p := 1.0 - a
	var cells := _hive_cells(r)
	var cell := _hive_cell_tex()
	var honey := Color(1.0, 0.78, 0.2)
	draw_arc(c, r * (1.0 + p * 0.6), 0.0, TAU, 32, Color(1.0, 0.9, 0.4, 0.7 * a), 2.0)
	for i in cells.size():
		var off: Vector2 = cells[i][0]
		var bt: float = cells[i][1] * 0.45
		var q := (c + off).floor()
		if p < bt:
			if cell:
				draw_texture(cell, q - (cell.get_size() * 0.5).floor())
			continue
		var t := clampf((p - bt) / 0.5, 0.0, 1.0)
		draw_circle(q, 2.0 + 6.0 * t, Color(honey, 0.75 * (1.0 - t)))
		var dir := off.normalized() if off.length() > 0.5 else Vector2.UP
		for d in 2:
			var dd := dir.rotated((d - 0.5) * 0.9)
			var g := q + dd * (4.0 + 12.0 * t) + Vector2(0, 14.0 * t * t)
			draw_rect(Rect2(g.floor(), Vector2(2, 2)), Color(honey.darkened(0.15), 1.0 - t))
	var bee := _bee_tex()
	if bee:
		for b in 8:
			var d := Vector2.RIGHT.rotated(seed + TAU * b / 8.0)
			var q := c + d * r * (0.3 + p * 1.8) + Vector2(0, sin(p * 20.0 + b) * 3.0)
			draw_set_transform(q.floor(), 0.0, Vector2(-1.0 if d.x < 0.0 else 1.0, 1.0))
			draw_texture(bee, -(bee.get_size() * 0.5).floor(), Color(1, 1, 1, a))
			draw_set_transform(Vector2.ZERO)


var _cell_tex: Texture2D
var _bee: Texture2D


func _hive_cell_tex() -> Texture2D:
	if _cell_tex == null:
		_cell_tex = load("res://assets/sprites/weapons/panal_celda.png")
	return _cell_tex


func _bee_tex() -> Texture2D:
	if _bee == null:
		_bee = load("res://assets/sprites/weapons/abeja.png")
	return _bee


func _draw_enemies(view: Rect2) -> void:
	var grow := view.grow(32)
	var anim := int(w.time * 6.0)
	var frozen := w.freeze_t > 0.0
	var marks := w.marks_active > 0
	var charms := w.charm_until > w.time
	var n := 0
	for i in w.e_count:
		var p := w.e_pos[i]
		if not grow.has_point(p):
			continue
		n += 1
		var t := w.e_type[i]
		var tex := _etex[t]
		var sc := _escale[t]
		var elite := w.e_elite[i] == 1
		if elite:
			sc *= _elite_scale
			# aro dorado bajo los pies
			var pulse := 0.5 + 0.3 * sin(w.time * 6.0)
			draw_arc(p + Vector2(0, 4), w.e_rad[i] + 2.0, 0.0, TAU, 20, Color(UI.C_GOLD, pulse), 2.0)
		var fw := tex.get_width() * 0.5
		var fh := float(tex.get_height())
		var frame := (anim + w.e_uid[i]) & 1
		var sz := Vector2(fw, fh) * sc
		var dst := Rect2((p - Vector2(sz.x * 0.5, sz.y - 6.0 * sc)).floor(), sz)
		var charmed := charms and w.e_charm[i] > w.time
		if w.enemy_flipped(i):
			# Ancho negativo = volteo en el sitio: Godot dibuja en la misma x.
			dst.size.x = -sz.x
		var mod := Color.WHITE
		if w.e_flash[i] > 0.0:
			mod = Color(4, 4, 4)
		elif frozen and w.type_breakable[t] == 0:
			mod = Color(0.6, 0.8, 1.4)
			frame = 0
		elif charmed:
			mod = Color(0.75, 1.0, 1.5)  # de tu lado: azulado
		elif elite:
			mod = Color(1.25, 1.1, 0.7)
		draw_texture_rect_region(tex, dst, Rect2(frame * fw, 0, fw, fh), mod)
		if charmed:
			# papeleta prestada sobre la cabeza (parpadea el último segundo)
			if w.e_charm[i] - w.time > 1.0 or int(w.time * 10.0) % 2 == 0:
				var top := (p - Vector2(0, fh * sc - 2.0)).floor()
				draw_rect(Rect2(top + Vector2(-3, -5), Vector2(7, 5)), UI.C_BORDER)
				draw_rect(Rect2(top + Vector2(-2, -4), Vector2(5, 3)), Color("f4f0e0"))
				draw_rect(Rect2(top + Vector2(0, -3), Vector2(1, 1)), Color("24448a"))
		if marks and w.e_mark[i] > 0.0:
			# marcado: diana roja que parpadea más deprisa al acercarse el estallido
			var blink := w.e_mark[i] > 0.5 or int(w.time * 16.0) % 2 == 0
			if blink:
				var c := (p - Vector2(0, fh * sc * 0.5)).floor()
				draw_arc(c, 6.0, 0.0, TAU, 12, Color(1, 0.2, 0.2, 0.9), 1.0)
				draw_line(c - Vector2(8, 0), c - Vector2(3, 0), Color(1, 0.2, 0.2, 0.9), 1.0)
				draw_line(c + Vector2(3, 0), c + Vector2(8, 0), Color(1, 0.2, 0.2, 0.9), 1.0)
				draw_line(c - Vector2(0, 8), c - Vector2(0, 3), Color(1, 0.2, 0.2, 0.9), 1.0)
				draw_line(c + Vector2(0, 3), c + Vector2(0, 8), Color(1, 0.2, 0.2, 0.9), 1.0)
	drawn_enemies = n


func _draw_player() -> void:
	var p := w.ppos
	draw_rect(Rect2(p + Vector2(-5, 4), Vector2(10, 3)), Color(0, 0, 0, 0.3))
	var fw := _player_tex.get_width() * 0.5
	var fh := float(_player_tex.get_height())
	var frame := (int(w.time * 8.0) & 1) if w.moving else 0
	var dst := Rect2((p - Vector2(fw * 0.5, fh - 6.0)).floor(), Vector2(fw, fh))
	if w.facing.x < -0.01:
		# Ancho negativo = volteo en el sitio (no desplazar la x: Godot ya la mantiene).
		dst.size.x = -fw
	var mod := Color.WHITE
	if w.hurt_flash > 0.0:
		mod = Color(1.0, 0.4, 0.4)
	elif w.shield_t > 0.0:
		# aforado: brillo dorado (parpadea en los últimos 2 s)
		if w.shield_t > 2.0 or int(w.time * 8.0) % 2 == 0:
			mod = Color(1.5, 1.3, 0.6)
	elif w.invuln > 0.0 and int(w.time * 20.0) % 2 == 0:
		mod = Color(1, 1, 1, 0.5)
	elif w.fury_now > 0.0:
		# indignación: se pone rojo según lo acumulado
		var f := clampf(w.fury_now / maxf(0.01, float(w.stats["fury"])), 0.0, 1.0)
		mod = Color(1.0 + 0.4 * f, 1.0 - 0.35 * f, 1.0 - 0.35 * f)
	if w.repel_t > 0.0:
		# cordón sanitario: cinta a rayas rojas y blancas girando (parpadea al final)
		if w.repel_t > 1.5 or int(w.time * 8.0) % 2 == 0:
			var rr := w.repel_r * float(w.stats["area"])
			var segs := 24
			var rot := w.time * 0.8
			for k in segs:
				var a0 := rot + TAU * k / segs
				draw_arc(p, rr, a0, a0 + TAU / segs, 3, Color("d03040") if k % 2 == 0 else Color("f0f0e8"), 2.0)
	draw_texture_rect_region(_player_tex, dst, Rect2(frame * fw, 0, fw, fh), mod)
	# barra de vida bajo los pies
	var ratio := clampf(w.hp / float(w.stats["max_hp"]), 0.0, 1.0)
	var bar := Rect2((p + Vector2(-8, 8)).floor(), Vector2(16, 2))
	draw_rect(bar.grow(1), UI.C_BORDER)
	draw_rect(bar, Color("3a1a20"))
	draw_rect(Rect2(bar.position, Vector2(16.0 * ratio, 2)), UI.C_RED)


func _shot(wp: Weapon) -> Texture2D:
	if not _shot_tex.has(wp.id):
		var path := str(wp.def.get("sprite", ""))
		_shot_tex[wp.id] = load(path) if path != "" else null
	return _shot_tex[wp.id]


## Lo que cae en los golpes del cielo: "zone_sprite" si lo hay (las bombas del avión), si no "sprite".
func _ztex(wp: Weapon) -> Texture2D:
	if not _zone_tex.has(wp.id):
		var path := str(wp.def.get("zone_sprite", ""))
		_zone_tex[wp.id] = load(path) if path != "" else _shot(wp)
	return _zone_tex[wp.id]


func _draw_shots() -> void:
	var vh := _view_half()
	var view := Rect2(w.ppos - vh, vh * 2.0).grow(48)
	_draw_shot_trails(view)
	for s in w.shots:
		if not view.has_point(s.pos):
			continue
		var tex := _shot(s.weapon)
		if tex == null:
			draw_circle(s.pos, s.radius, UI.C_GOLD)
			continue
		var big := _scale_of(s.weapon)
		var spin := s.weapon.kind == "random" or s.returns or s.walls or s.weapon.g("bounces") > 0.0
		var rot := s.vel.angle() if not spin else w.time * 12.0
		if s.weapon.kind == "line" and s.vel.x < -0.01:
			# los que van hacia la izquierda, en espejo (no boca abajo)
			draw_set_transform(s.pos, rot - PI, Vector2(-s.area, s.area))
			draw_texture(tex, -tex.get_size() * 0.5)
			draw_set_transform(Vector2.ZERO)
			continue
		draw_set_transform(s.pos, rot, Vector2(s.area, s.area) * big)
		draw_texture(tex, -tex.get_size() * 0.5)
		draw_set_transform(Vector2.ZERO)
	draw_set_transform(Vector2.ZERO)


## Estelas de los disparos ("trail"): todas seguidas y antes que los sprites, para
## que las líneas no partan el lote de texturas disparo a disparo.
func _draw_shot_trails(view: Rect2) -> void:
	var lines := {}
	for s in w.shots:
		if not s.weapon.def.has("trail") or s.vel.length_squared() <= 100.0 or not view.has_point(s.pos):
			continue
		if not lines.has(s.weapon):
			lines[s.weapon] = [PackedVector2Array(), PackedVector2Array(), s.area]
		var back := s.vel.normalized() * 18.0 * s.area
		lines[s.weapon][0].append_array(PackedVector2Array([s.pos - back, s.pos]))
		lines[s.weapon][1].append_array(PackedVector2Array([s.pos - back * 0.55, s.pos]))
	for wp in lines:
		var tc := Color(str(wp.def["trail"]))
		var area: float = lines[wp][2]
		draw_multiline(lines[wp][0], Color(tc, 0.28), 5.0 * area)
		draw_multiline(lines[wp][1], Color(tc, 0.7), 2.0 * area)


## Locomotora ("sprite") o vagón ("car_sprite") de un arma de trenes.
func _car(wp: Weapon, loco: bool) -> Texture2D:
	var key := wp.id + ("#l" if loco else "#v")
	if not _car_tex.has(key):
		var path := str(wp.def.get("sprite" if loco else "car_sprite", wp.def.get("sprite", "")))
		_car_tex[key] = load(path) if path != "" else null
	return _car_tex[key]


## Vías de los trenes: las traviesas caen del cielo en orden de paso (con su
## sombra) y se asientan; los raíles unen las ya asentadas. Tras pasar el último
## vagón se desvanecen; si el tren descarrila, toda la vía se desvanece.
func _draw_tracks(view: Rect2) -> void:
	var grow := view.grow(24)
	for tr in w.trains:
		var n := int(tr.total / SLEEPER_GAP)
		var tail := w.car_dist(tr, tr.cars - 1) - tr.car_len * 0.5
		var crash_a := clampf(tr.fade / 0.6, 0.0, 1.0) if tr.crashed else 1.0
		var half := 6.0 * tr.scale  # media separación entre raíles
		var slen := 9.0 * tr.scale  # media traviesa
		# las asentadas y los raíles van en pocas llamadas (draw_multiline_colors);
		# solo las que aún caen se dibujan una a una con su textura
		var sl := PackedVector2Array()
		var sl_dark := PackedColorArray()
		var sl_wood := PackedColorArray()
		var rails := PackedVector2Array()
		var rail_dark := PackedColorArray()
		var rail_hi := PackedColorArray()
		var prev_ok := false
		var prev := Vector2.ZERO
		for s in n:
			var d := (float(s) + 0.5) * SLEEPER_GAP
			var p := w.track_pos(tr, d)
			if not grow.has_point(p):
				prev_ok = false
				continue
			# cae 0,25 s antes de asentarse; se asientan de principio a fin durante `lay0`
			var land := tr.lay0 * 0.85 * d / tr.total
			var fall := clampf((tr.age - land + 0.25) / 0.25, 0.0, 1.0)
			if fall <= 0.0:
				prev_ok = false
				continue
			var alpha := crash_a
			if not tr.crashed and tr.lay <= 0.0 and d < tail - 8.0:
				alpha *= clampf(1.0 - (tail - 8.0 - d) / 48.0, 0.0, 1.0)
			if alpha <= 0.01:
				prev_ok = false
				continue
			var dir := w.track_dir(tr, d)
			var nrm := Vector2(-dir.y, dir.x)
			var since := tr.age - land
			var settled := fall >= 1.0
			if settled and since >= 0.15:
				sl.append(p + nrm * slen)
				sl.append(p - nrm * slen)
				sl_dark.append(Color(C_SLEEPER_DARK, alpha))
				sl_wood.append(Color(C_SLEEPER, alpha))
			else:
				var h := (1.0 - fall) * (1.0 - fall) * 80.0
				if settled:
					h = sin(since / 0.15 * PI) * 3.0  # botecito al asentarse
				# sombra que crece al acercarse al suelo
				draw_rect(Rect2((p - Vector2(3, 2) * fall).floor(), Vector2(6, 4) * fall), Color(0, 0, 0, 0.25 * alpha))
				draw_set_transform(p - Vector2(0, h), dir.angle(), Vector2(1.0, tr.scale * 0.9))
				draw_texture(_sleeper, -_sleeper.get_size() * 0.5, Color(1, 1, 1, alpha))
				draw_set_transform(Vector2.ZERO)
			if settled and prev_ok:
				for side in [-1.0, 1.0]:
					var o: Vector2 = nrm * half * side
					rails.append(prev + o)
					rails.append(p + o)
					rail_dark.append(Color(C_RAIL_DARK, alpha))
					rail_hi.append(Color(C_RAIL, alpha))
			prev_ok = settled
			prev = p
		if not sl.is_empty():
			draw_multiline_colors(sl, sl_dark, 4.0)
			draw_multiline_colors(sl, sl_wood, 2.0)
		if not rails.is_empty():
			draw_multiline_colors(rails, rail_dark, 3.0)
			draw_multiline_colors(rails, rail_hi, 1.0)


## Trenes en marcha (coche a coche por la vía) y vagones descarrilados (con su
## altura, giro, sombra y chispas al arrastrarse; parpadean antes de estallar).
func _draw_trains(view: Rect2) -> void:
	var grow := view.grow(48)
	for tr in w.trains:
		if tr.crashed or tr.lay > 0.0:
			continue
		for k in tr.cars:
			var d := w.car_dist(tr, k)
			if d < -tr.car_len or d > tr.total + tr.car_len:
				continue
			var p := w.track_pos(tr, d)
			if not grow.has_point(p):
				continue
			var tex := _car(tr.weapon, k == 0)
			if tex == null:
				continue
			var rot := w.track_dir(tr, d).angle()
			# vaivén mínimo de cada coche
			p += Vector2(0, sin(w.time * 18.0 + k * 1.3) * 0.5)
			_draw_car(tex, p, rot, tr.scale, Color.WHITE)
	for wr in w.wrecks:
		if not grow.has_point(wr.pos):
			continue
		var tex := _car(wr.weapon, wr.loco)
		if tex == null:
			continue
		draw_rect(Rect2((wr.pos - Vector2(12, 3) * wr.scale).floor(), Vector2(24, 6) * wr.scale), Color(0, 0, 0, 0.3))
		var mod := Color.WHITE
		if wr.fuse < 0.4 and int(w.time * 20.0) % 2 == 0:
			mod = Color(2.5, 1.2, 0.8)
		_draw_car(tex, wr.pos - Vector2(0, wr.z), wr.rot, wr.scale, mod)
		if wr.z <= 0.0 and wr.vel.length_squared() > 3600.0:
			# chispas al arrastrarse
			var back := -wr.vel.normalized()
			for k in 3:
				var q := wr.pos + back * (6.0 + k * 4.0) + Vector2(sin(w.time * 50.0 + k) * 4.0, cos(w.time * 37.0 + k) * 3.0)
				draw_rect(Rect2(q.floor(), Vector2(2, 1)), Color(1, 0.9, 0.4))


## Un coche girado `rot`; los que van hacia la izquierda, en espejo (no boca abajo).
func _draw_car(tex: Texture2D, p: Vector2, rot: float, sc: float, mod: Color) -> void:
	if cos(rot) < -0.01:
		draw_set_transform(p, rot - PI, Vector2(-sc, sc))
	else:
		draw_set_transform(p, rot, Vector2(sc, sc))
	draw_texture(tex, -tex.get_size() * 0.5, mod)
	draw_set_transform(Vector2.ZERO)


## Números de daño según Opciones (Settings.damage_numbers): apagados,
## discretos (más transparentes y breves), normales o grandes (fuente x2).
func _draw_numbers() -> void:
	var mode: int = Settings.damage_numbers
	if mode == Settings.NUMBERS_OFF:
		return
	var font := _font_x2 if mode == Settings.NUMBERS_BIG else _font
	var size := UI.FONT_SIZE_X2 if mode == Settings.NUMBERS_BIG else UI.FONT_SIZE
	var sh := Vector2(2, 2) if mode == Settings.NUMBERS_BIG else Vector2(1, 1)
	var alpha := 0.55 if mode == Settings.NUMBERS_SUBTLE else 1.0
	var fade := 0.45 if mode == Settings.NUMBERS_SUBTLE else 0.3
	for i in World.MAX_NUMBERS:
		if w.n_t[i] <= 0.0:
			continue
		var a := clampf(w.n_t[i] / fade, 0.0, 1.0) * alpha
		if a <= 0.01:
			continue
		var txt := str(w.n_val[i])
		var p := w.n_pos[i].floor()
		if mode == Settings.NUMBERS_BIG:
			p -= Vector2(floorf(txt.length() * 5.0), 6)
		draw_string(font, p + sh, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(UI.C_BORDER, a))
		draw_string(font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(1, 1, 1, a))


## Avisos breves (World.add_note): letrero de papel que sube un poco y se apaga.
func _draw_notes() -> void:
	for nt in w.notes:
		var t: float = nt["t"]
		var t0: float = nt["t0"]
		var a := clampf(t / 0.4, 0.0, 1.0) * clampf((t0 - t) / 0.12, 0.0, 1.0)
		var txt: String = nt["text"]
		var tw := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FONT_SIZE).x
		var p: Vector2 = (nt["pos"] as Vector2) - Vector2(0, (t0 - t) * 6.0)
		var box := Rect2((p - Vector2(tw * 0.5 + 4.0, 9.0)).floor(), Vector2(tw + 8.0, 12.0))
		draw_rect(box.grow(1), Color(UI.C_BORDER, a))
		draw_rect(box, Color(Color("f4d03f"), a))
		draw_string(_font, box.position + Vector2(4, 9), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FONT_SIZE, Color(UI.C_BORDER, a))


## Flecha en el borde de la pantalla hacia los objetos con "pointer" que no se ven.
func _draw_pointers() -> void:
	var half := w.screen_half - (World.SCREEN_HALF - Vector2(320, 180))  # medio lienzo
	var inner := Rect2(w.ppos - half + Vector2(14, 14), half * 2.0 - Vector2(28, 28))
	for i in w.g_count:
		var k := w.g_kind[i]
		if k == 0 or _pointer[k - 1] == 0:
			continue
		var p := w.g_pos[i]
		var d := p - w.ppos
		if absf(d.x) < half.x - 4.0 and absf(d.y) < half.y - 4.0:
			continue
		var s := minf((inner.size.x * 0.5) / maxf(0.001, absf(d.x)), (inner.size.y * 0.5) / maxf(0.001, absf(d.y)))
		var q := (w.ppos + d * s).floor()
		var dir := d.normalized()
		var tip := q + dir * 9.0
		var side := dir.orthogonal() * 4.0
		draw_colored_polygon(PackedVector2Array([tip, q + dir * 4.0 + side, q + dir * 4.0 - side]), UI.C_GOLD)
		var tex := _ptex[k - 1]
		draw_set_transform(q, 0.0, Vector2(0.75, 0.75))
		draw_texture(tex, -tex.get_size() * 0.5)
		draw_set_transform(Vector2.ZERO)
