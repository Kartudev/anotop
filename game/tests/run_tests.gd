extends SceneTree
## Tests headless:  godot --headless --path game --script res://tests/run_tests.gd
## Validan los datos, las armas, la subida de nivel, la muerte, una partida
## simulada de cada personaje y el rendimiento con cientos de enemigos.
## Sale con código 1 si algo falla.

var fails := 0
var checks := 0
var db: GameData


func _initialize() -> void:
	db = GameData.new().load_all()
	test_data()
	test_xp_curve()
	test_weapon_levels()
	for kind in GameData.WEAPON_KINDS:
		test_weapon_kind_kills(kind)
	test_level_up_choices()
	test_passive_applies()
	test_gems_and_merge()
	test_contact_damage_and_death()
	test_waves_and_events()
	for ch in db.character_list():
		test_simulated_run(str(ch["id"]))
	test_performance()
	print("\n%d comprobaciones, %d fallos" % [checks, fails])
	quit(1 if fails > 0 else 0)


func check(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FALLO: " + what)


var _worlds: Array[World] = []


func new_world(char_id := "perro_farsez", seed_value := 1) -> World:
	var w := World.new()
	_worlds.append(w)
	w.setup(db, char_id, str(db.stage_list()[0]["id"]), seed_value)
	return w


## Mantiene al mundo sin oleadas (para pruebas controladas).
func quiet(w: World) -> void:
	w.director.waves = []
	w.director.events = []


func test_data() -> void:
	for e in db.errors:
		print("  error de datos: " + e)
	for e in db.warnings:
		print("  aviso de datos: " + e)
	check(db.errors.is_empty(), "los datos no tienen errores")
	check(db.characters.size() == 4, "hay 4 personajes")
	check(db.weapons.size() >= 5, "hay al menos 5 armas")
	check(db.passives.size() >= 6, "hay al menos 6 pasivas")
	check(db.enemies.size() >= 3, "hay al menos 3 enemigos")
	var starts := {}
	for ch in db.character_list():
		starts[str(ch["start_weapon"])] = true
	check(starts.size() == 4, "cada personaje empieza con un arma distinta")
	var kinds := {}
	for w in db.weapons.values():
		kinds[str(w["kind"])] = true
	check(kinds.size() == GameData.WEAPON_KINDS.size(), "hay un arma de cada tipo de disparo")
	# un dato roto se detecta
	var bad := GameData.new()
	bad.stats = db.stats
	bad.progression = db.progression
	bad.weapons = {"x": {"id": "x", "name": "X", "description": "", "kind": "laser", "base": {}, "levels": [{"daño": 1}]}}
	bad.characters = {"c": {"id": "c", "name": "C", "portrait": "", "sprite": "", "start_weapon": "nope"}}
	bad.stages = db.stages
	bad.enemies = db.enemies
	bad._validate()
	check(bad.errors.size() >= 3, "la validación detecta kind, clave de nivel y arma inicial erróneos (%d)" % bad.errors.size())


func test_xp_curve() -> void:
	var prev := 0
	for l in range(1, 40):
		var n := db.xp_for_level(l)
		check(n > prev, "la curva de nivel crece (nivel %d: %d)" % [l, n])
		prev = n


func test_weapon_levels() -> void:
	for id in db.weapons:
		var wp := Weapon.new(db.weapons[id])
		var before := wp.s.duplicate()
		for i in wp.max_level() + 2:
			wp.level_up()
		check(wp.level == wp.max_level(), "%s: el nivel se queda en el máximo" % id)
		check(wp.s != before, "%s: subir de nivel cambia sus valores" % id)


## Un enemigo al lado del jugador muere por cada tipo de arma en pocos segundos.
func test_weapon_kind_kills(kind: String) -> void:
	var wid := ""
	for id in db.weapons:
		if str(db.weapons[id]["kind"]) == kind:
			wid = id
	var w := new_world()
	quiet(w)
	w.god = true
	w.weapons.clear()
	w.add_weapon(wid)
	var r: float = w.weapons[0].radius(w) if kind in ["orbit", "aura"] else 40.0
	var pos := Vector2(r, 0) if kind != "random" else Vector2(30, 0)
	for k in 6:
		w.spawn_enemy("troll", pos.rotated(TAU * k / 6.0) if kind in ["random", "orbit"] else pos)
	for i in 600:
		w.step(1.0 / 60.0, Vector2.ZERO)
		w.e_pos[0] = pos if w.e_count > 0 else Vector2.ZERO
		if w.kills > 0:
			break
	check(w.kills > 0, "arma %s (%s) mata a un enemigo cercano" % [wid, kind])
	check(int(w.damage_dealt.get(wid, 0)) > 0, "arma %s anota su daño" % wid)


func test_level_up_choices() -> void:
	var w := new_world()
	quiet(w)
	var got := [0]
	w.leveled_up.connect(func(): got[0] += 1)
	w.add_xp(w.xp_next)
	check(w.level == 2 and got[0] == 1 and w.pending_levels == 1, "subir de nivel avisa y deja una elección pendiente")
	var ch := w.build_choices()
	check(ch.size() == int(db.progression["choices"]), "se ofrecen %d mejoras" % int(db.progression["choices"]))
	var seen := {}
	for c in ch:
		seen["%s:%s" % [c["type"], c["id"]]] = true
		check(c.has("name") and c.has("desc") and c.has("icon"), "la mejora tiene nombre, texto e icono")
	check(seen.size() == ch.size(), "las mejoras ofrecidas no se repiten")
	w.apply_choice(ch[0])
	check(w.pending_levels == 0, "elegir consume la elección pendiente")
	# muchos niveles de golpe
	w.add_xp(500)
	check(w.pending_levels >= 3, "varios niveles de golpe quedan pendientes (%d)" % w.pending_levels)
	# con todo al máximo salen recompensas de consolación y nunca más armas de las permitidas
	for i in 200:
		var cs := w.build_choices()
		w.apply_choice(cs[0])
	check(w.weapons.size() <= int(db.progression["max_weapons"]), "no se pasa del máximo de armas")
	check(w.passives.size() <= int(db.progression["max_passives"]), "no se pasa del máximo de pasivas")
	var last := w.build_choices()
	check(not last.is_empty() and str(last[0]["type"]) in ["heal", "votes"], "con todo al máximo se ofrece consolación")


func test_passive_applies() -> void:
	var w := new_world()
	var hp0 := float(w.stats["max_hp"])
	var might0 := float(w.stats["might"])
	w.add_passive("cafe_para_todos")
	w.add_passive("argumentario")
	check(float(w.stats["max_hp"]) == hp0 + 20.0, "Café para todos suma 20 de vida máxima")
	check(is_equal_approx(float(w.stats["might"]), might0 + 0.1), "Argumentario suma 10 % de contundencia")
	check(w.hp == float(w.stats["max_hp"]), "la vida nueva también cura")


func test_gems_and_merge() -> void:
	var w := new_world()
	quiet(w)
	w.drop_gem(Vector2(10, 0), 3, 0)
	for i in 30:
		w.step(1.0 / 60.0, Vector2.ZERO)
	check(w.votes == 3 and w.g_count == 0, "las papeletas cercanas se recogen solas")
	var maxg := int(db.progression["max_gems"])
	for i in maxg + 50:
		w.drop_gem(Vector2(2000 + i, 2000), 1, 0)
	var total := 0
	for i in w.g_count:
		total += w.g_val[i]
	check(w.g_count == maxg and total == maxg + 50, "pasado el tope las papeletas se fusionan sin perder votos")


func test_contact_damage_and_death() -> void:
	var w := new_world("sanvago_abrahamscal")
	quiet(w)
	w.weapons.clear()
	var died := [false]
	w.died.connect(func(): died[0] = true)
	var hp0 := w.hp
	w.spawn_enemy("cacique", Vector2(3, 0))
	w.step(1.0 / 60.0, Vector2.ZERO)
	check(w.hp < hp0, "un enemigo encima hace daño")
	var after_hit := w.hp
	w.step(1.0 / 60.0, Vector2.ZERO)
	check(w.hp >= after_hit - 0.01, "hay invulnerabilidad tras un golpe")
	for i in 60 * 60:
		w.e_pos[0] = w.ppos
		w.step(1.0 / 60.0, Vector2.ZERO)
		if w.over:
			break
	check(died[0] and w.over and not w.victory, "el jugador acaba muriendo")
	check(w.killer == "cacique", "se sabe quién le tumbó")
	var r := w.result()
	check(r.has("time") and r.has("kills") and r.has("damage"), "el resultado tiene estadísticas")


func test_waves_and_events() -> void:
	var w := new_world()
	w.god = true
	w.weapons.clear()
	var ann := []
	w.announced.connect(func(t): ann.append(t))
	for i in 60 * 100:
		w.step(1.0 / 60.0, Vector2.ZERO)
	check(w.e_count > 20, "las oleadas generan enemigos (%d)" % w.e_count)
	check(ann.size() >= 1, "los eventos se anuncian")
	var near := 0
	for i in w.e_count:
		if w.e_pos[i].distance_to(w.ppos) < World.DESPAWN_DIST:
			near += 1
	check(near == w.e_count, "ningún enemigo se queda más lejos del límite")
	var w2 := new_world()
	w2.skip_to(300.0)
	check(w2.director._next_event > 0, "saltar en el tiempo no lanza los eventos pasados")
	check(w2.director.hp_mult() > 1.5, "la vida de los enemigos crece con el tiempo")


## Partida simulada de 3 minutos con un "bot" sencillo (huye si le rodean,
## recoge papeletas cercanas, se acerca al enemigo más próximo para apuntarle o
## lo rodea) que elige siempre la primera mejora. Un jugador de verdad lo hace
## mejor: esto mide que la base no está rota, no el equilibrio fino.
func bot_move(w: World, i: int) -> Vector2:
	var away := Vector2.ZERO
	for e in w.enemies_in_circle(w.ppos, 24.0):
		var d := w.ppos - w.e_pos[e]
		away += d / maxf(1.0, d.length_squared())
	if away.length() > 0.0001:
		return away.normalized()
	var best := -1
	var bd := 200.0 * 200.0
	for g in w.g_count:
		var d2 := w.ppos.distance_squared_to(w.g_pos[g])
		if d2 < bd:
			bd = d2
			best = g
	if best >= 0:
		return (w.g_pos[best] - w.ppos).normalized()
	var near := w.nearest_enemies(w.ppos, 1, 400.0)
	if near.is_empty():
		return Vector2.ZERO
	var to := w.e_pos[near[0]] - w.ppos
	if to.length() > 90.0:
		return to.normalized()
	return (to.normalized() * 0.4 + to.normalized().orthogonal() * (1.0 if (i / 300) % 2 == 0 else -1.0)).normalized()


func test_simulated_run(char_id: String) -> void:
	var w := new_world(char_id, 42)
	var t0 := Time.get_ticks_msec()
	for i in 60 * 180:
		w.step(1.0 / 60.0, bot_move(w, i))
		while w.pending_levels > 0:
			w.apply_choice(w.build_choices()[0])
		if w.over:
			break
	print("  %s: %.0f s, nivel %d, %d bajas, %d votos (%d papeletas en el suelo), vida %.0f, %d enemigos vivos (%d ms)" % [
		char_id, w.time, w.level, w.kills, w.votes, w.g_count, w.hp, w.e_count, Time.get_ticks_msec() - t0])
	check(w.kills > 60, "%s mata enemigos en una partida simulada" % char_id)
	check(w.level >= 5, "%s sube varios niveles" % char_id)
	check(w.time >= 120.0, "%s aguanta al menos 2 minutos" % char_id)


## 500 enemigos amontonados alrededor del jugador con 4 armas: tiempo por tick.
func test_performance() -> void:
	var w := new_world("perro_farsez", 7)
	quiet(w)
	w.god = true
	for id in ["hemeroteca", "zasca", "cortina_de_humo"]:
		w.add_weapon(id)
	for i in 500:
		w.spawn_enemy(["troll", "tertuliano", "cacique"][i % 3], Vector2.RIGHT.rotated(i * 0.7) * (60.0 + i * 0.6), 100.0)
	var t0 := Time.get_ticks_usec()
	var n := 120
	for i in n:
		w.step(1.0 / 60.0, Vector2(1, 0))
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / n
	print("  rendimiento: %.2f ms por tick con %d enemigos y %d disparos" % [ms, w.e_count, w.shots.size()])
	check(w.e_count >= 450, "los enemigos siguen ahí (%d)" % w.e_count)
	check(ms < 8.0, "un tick con 500 enemigos tarda menos de 8 ms en escritorio (%.2f)" % ms)
