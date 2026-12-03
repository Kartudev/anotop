extends SceneTree
## Tests headless:  godot --headless --path game --script res://tests/run_tests.gd
## Validan los datos, las armas, la subida de nivel, la muerte, una partida
## simulada de cada personaje, los objetos del mapa (efectos, rompibles, élites
## y urnas) y el rendimiento con cientos de enemigos.
## Sale con código 1 si algo falla.

var fails := 0
var checks := 0
var db: GameData


func _initialize() -> void:
	db = GameData.new().load_all()
	test_data()
	test_xp_curve()
	test_weapon_levels()
	for wid in db.weapons:
		test_weapon_kills(wid)
	test_bounce()
	test_chain()
	test_boomerang()
	test_mine_and_puddle_slow()
	test_nova_and_shield()
	test_evolutions()
	test_choice_weights()
	test_level_up_choices()
	test_passive_applies()
	test_gems_and_merge()
	test_contact_damage_and_death()
	test_waves_and_events()
	test_pickup_data()
	test_pickup_effects()
	test_nuke()
	test_freeze_and_shield()
	test_breakables()
	test_elites_and_chests()
	for ch in db.character_list():
		test_simulated_run(str(ch["id"]))
	test_performance()
	test_performance_evolved()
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


## Mantiene al mundo sin oleadas, eventos ni rompibles (para pruebas controladas).
func quiet(w: World) -> void:
	w.director.waves = []
	w.director.events = []
	w.director.breakables = {}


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
		if db.weapons[id].get("evolved", false):
			check(Weapon.new(db.weapons[id]).max_level() == 1, "%s: la fusión no tiene niveles" % id)
			continue
		var wp := Weapon.new(db.weapons[id])
		var before := wp.s.duplicate()
		for i in wp.max_level() + 2:
			wp.level_up()
		check(wp.level == wp.max_level(), "%s: el nivel se queda en el máximo" % id)
		check(wp.s != before, "%s: subir de nivel cambia sus valores" % id)


## Un enemigo cerca del jugador muere por cada arma (también las fusiones) en pocos segundos.
func test_weapon_kills(wid: String) -> void:
	var kind := str(db.weapons[wid]["kind"])
	var w := new_world()
	quiet(w)
	w.god = true
	w.weapons.clear()
	w.add_weapon(wid)
	var r: float = w.weapons[0].radius(w) if kind in ["orbit", "aura"] else 40.0
	var pos := Vector2(r, 0)
	if kind == "random":
		pos = Vector2(30, 0)
	elif kind == "mine":
		pos = Vector2(6, 0)  # justo encima de donde caen los sobres
	elif kind == "nova":
		pos = Vector2(minf(60.0, w.weapons[0].radius(w) - 5.0), 0)
	var ring: bool = kind in ["random", "orbit"]
	for k in 6:
		w.spawn_enemy("troll", pos.rotated(TAU * k / 6.0) if ring else pos)
	for i in 600:
		w.step(1.0 / 60.0, Vector2.ZERO)
		w.e_pos[0] = pos if w.e_count > 0 else Vector2.ZERO
		if w.kills > 0:
			break
	check(w.kills > 0, "arma %s (%s) mata a un enemigo cercano" % [wid, kind])
	check(int(w.damage_dealt.get(wid, 0)) > 0, "arma %s anota su daño" % wid)


## Mundo de pruebas con una sola arma y enemigos quietos (velocidad 0) en `points`.
func still_world(wid: String, points: Array, hp := 1000.0) -> World:
	var w := new_world()
	quiet(w)
	w.god = true
	w.weapons.clear()
	w.add_weapon(wid)
	for p in points:
		w.spawn_enemy("tertuliano", p, hp / float(w.etypes[w.etype_idx["tertuliano"]]["hp"]))
	for t in w.etypes:
		t["speed"] = 0.0
	w._rebuild_grid()
	return w


func hit_count(w: World) -> int:
	var n := 0
	for i in w.e_count:
		if w.e_hp[i] < float(w.etypes[w.e_type[i]]["hp"]) * 1.0 - 0.01 and w.e_hp[i] < 999.0:
			n += 1
	return n


## La pelota rebota y toca a varios enemigos en fila.
func test_bounce() -> void:
	var w := still_world("pasar_la_pelota", [Vector2(40, 0), Vector2(90, 0), Vector2(140, 0), Vector2(190, 0)])
	var hp0 := w.e_hp.duplicate()
	for i in 120:
		w.step(1.0 / 60.0, Vector2.ZERO)
	var touched := 0
	for i in 4:
		if w.e_hp[i] < hp0[i]:
			touched += 1
	check(touched >= 3, "pasar la pelota rebota entre varios enemigos (%d tocados)" % touched)


## El rayo salta a los enemigos cercanos entre sí y no a uno lejano; Red clientelar se ramifica.
func test_chain() -> void:
	var pts := [Vector2(50, 0), Vector2(100, 0), Vector2(150, 0), Vector2(200, 0), Vector2(100, 400)]
	var w := still_world("enchufe", pts)
	var hp0 := w.e_hp.duplicate()
	w.step(1.0 / 60.0, Vector2.ZERO)
	var touched := []
	for i in pts.size():
		touched.append(w.e_hp[i] < hp0[i])
	check(touched[0] and touched[1] and touched[2] and touched[3], "el enchufe salta por la cadena de 4")
	check(not touched[4], "el enchufe no salta a uno lejano")
	check(not w.fx.is_empty(), "el rayo deja un efecto visual")
	# ramificado: un centro con 6 alrededor; con branch 2 la cadena llega a todos
	var ring := [Vector2(60, 0)]
	for k in 6:
		ring.append(Vector2(60, 0) + Vector2.RIGHT.rotated(TAU * k / 6.0) * 40.0)
	var w2 := still_world("red_clientelar", ring)
	var h2 := w2.e_hp.duplicate()
	w2.step(1.0 / 60.0, Vector2.ZERO)
	var n := 0
	for i in ring.size():
		if w2.e_hp[i] < h2[i]:
			n += 1
	check(n == ring.size(), "la red clientelar alcanza a los 7 (%d)" % n)


## La puerta giratoria vuelve al jugador (y la del consejo cura al volver).
func test_boomerang() -> void:
	var w := still_world("consejo_de_administracion", [Vector2(60, 0)])
	w.hp = 10.0
	var far := 0.0
	var gone := false
	for i in 300:
		w.step(1.0 / 60.0, Vector2.ZERO)
		for s in w.shots:
			far = maxf(far, s.pos.length())
		if i > 30 and w.shots.is_empty():
			gone = true
			break
	check(far > 80.0, "la puerta sale lejos (%.0f px)" % far)
	check(gone or w.hp > 10.0, "la puerta vuelve y desaparece")
	check(w.hp > 10.0, "el consejo de administración cura al volver (%.1f)" % w.hp)


## Los sobres estallan al pisarlos; el chapapote ralentiza.
func test_mine_and_puddle_slow() -> void:
	var w := still_world("sobres_en_b", [])
	for i in 30:
		w.step(1.0 / 60.0, Vector2.ZERO)
	check(w.zones.size() >= 1, "se deja un sobre en el suelo")
	var mine_pos: Vector2 = w.zones[0].pos
	w.spawn_enemy("troll", mine_pos + Vector2(3, 0), 50.0)
	w._rebuild_grid()
	var hp0 := w.e_hp[0]
	for i in 40:
		w.step(1.0 / 60.0, Vector2.ZERO)
		w.e_pos[0] = mine_pos + Vector2(3, 0)
	check(w.e_hp[0] < hp0, "el sobre estalla al pisarlo")
	var p := still_world("hilillos_de_plastilina", [Vector2(80, 0)])
	for i in 60:
		p.step(1.0 / 60.0, Vector2.ZERO)
	check(p.e_slow_until[0] > p.time and p.e_slow[0] > 0.2, "el chapapote ralentiza al que lo pisa")
	# un enemigo ralentizado avanza menos
	var a := new_world()
	quiet(a)
	a.spawn_enemy("troll", Vector2(200, 0))
	a.spawn_enemy("troll", Vector2(0, 200))
	a.slow_enemy(0, 0.5, 10.0)
	for i in 30:
		a.step(1.0 / 60.0, Vector2.ZERO)
	check(a.e_pos[0].length() > a.e_pos[1].length() + 10.0, "ralentizado va más despacio")
	# amordazado: hace menos daño de contacto
	var m := new_world()
	quiet(m)
	m.spawn_enemy("cacique", Vector2(7, 0))
	m.mute_enemy(0, 0.5, 10.0)
	var hp1 := m.hp
	m.step(1.0 / 60.0, Vector2.ZERO)
	var full := float(m.etypes[m.etype_idx["cacique"]]["damage"])
	check(hp1 - m.hp < full - 0.01 and hp1 - m.hp > 0.0, "amordazado muerde menos (%.1f de %.1f)" % [hp1 - m.hp, full])


## El cordón golpea una vez a cada uno al crecer; el frente común protege.
func test_nova_and_shield() -> void:
	var w := still_world("cordon_sanitario", [Vector2(50, 0), Vector2(-70, 0)])
	var hp0 := w.e_hp.duplicate()
	for i in 60:
		w.step(1.0 / 60.0, Vector2.ZERO)
	check(w.e_hp[0] < hp0[0] and w.e_hp[1] < hp0[1], "el cordón llega a los dos")
	check(absf((hp0[0] - w.e_hp[0]) - w.weapons[0].damage(w)) < 0.01, "el cordón golpea una sola vez a cada uno")
	var f := still_world("frente_comun", [])
	f.god = false
	f.step(1.0 / 60.0, Vector2.ZERO)
	check(f.invuln > 0.5, "el frente común te hace invulnerable")


## Arma al máximo + su pasiva = se ofrece la fusión (la primera) y la cambia en el mismo hueco.
func test_evolutions() -> void:
	var targets := {}
	for id in db.weapons:
		var evo: Dictionary = db.weapons[id].get("evolution", {})
		if db.weapons[id].get("evolved", false):
			continue
		check(not evo.is_empty(), "%s tiene fusión" % id)
		targets[str(evo.get("into", ""))] = true
	for id in db.weapons:
		if db.weapons[id].get("evolved", false):
			check(targets.has(id), "a la fusión %s se llega desde un arma" % id)
	var w := new_world("perro_farsez")
	quiet(w)
	w.add_weapon("hemeroteca")
	var wp := w.get_weapon("rueda_de_prensa")
	for i in 10:
		w.add_weapon("rueda_de_prensa")
	check(w.evolution_choices().is_empty(), "sin la pasiva no hay fusión")
	w.add_passive("megafono")
	var ch := w.build_choices()
	check(str(ch[0]["type"]) == "evolution" and str(ch[0]["id"]) == "comparecencia_en_plasma", "con arma al máximo y pasiva se ofrece la fusión la primera")
	check(ch.size() == int(db.progression["choices"]), "la fusión ocupa una de las %d opciones" % ch.size())
	for i in 20:
		for c in w.build_choices():
			check(not (c["type"] == "weapon" and db.weapons[c["id"]].get("evolved", false)), "las fusiones no salen como arma normal")
	var slot := w.weapons.find(wp)
	w.apply_choice(ch[0])
	check(w.get_weapon("rueda_de_prensa") == null and w.weapons[slot].id == "comparecencia_en_plasma", "la fusión sustituye al arma en su hueco")
	check(w.evolution_choices().is_empty(), "la fusión no se vuelve a ofrecer")
	# la validación detecta fusiones mal hechas
	var bad := GameData.new()
	bad.stats = db.stats
	bad.passives = db.passives
	bad.weapons = {
		"a": {"id": "a", "name": "A", "description": "", "kind": "nearest", "base": {}, "levels": [{}], "evolution": {"passive": "nada", "into": "b"}},
		"b": {"id": "b", "name": "B", "description": "", "kind": "nearest", "base": {}, "levels": []},
	}
	bad._validate()
	var txt := " ".join(bad.errors)
	check(txt.contains("pasiva desconocida") and txt.contains("evolved"), "la validación detecta pasiva y fusión mal marcadas")


## Lo que ya tienes sale más en las mejoras (owned_weight).
func test_choice_weights() -> void:
	var w := new_world("perro_farsez", 3)
	quiet(w)
	var owned := 0
	var total := 0
	for i in 300:
		for c in w.build_choices():
			total += 1
			if not c["new"]:
				owned += 1
	# con 1 arma propia y 18 cosas nuevas, al azar saldría ~5 %
	check(float(owned) / total > 0.08, "la mejora de lo que ya tienes sale más (%.0f %%)" % (100.0 * owned / total))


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
	print("  %s: %.0f s, nivel %d, %d bajas, %d votos (%d papeletas en el suelo), vida %.0f, %d enemigos vivos, objetos %s (%d ms)" % [
		char_id, w.time, w.level, w.kills, w.votes, w.g_count, w.hp, w.e_count, w.pickups_taken, Time.get_ticks_msec() - t0])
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



# ---------------------------------------------------------------------------
# Objetos del mapa
# ---------------------------------------------------------------------------

func step_n(w: World, n: int, move := Vector2.ZERO) -> void:
	for i in n:
		w.step(1.0 / 60.0, move)


func test_pickup_data() -> void:
	var effects := {}
	for p in db.pickups.values():
		effects[str(p["effect"])] = true
	for eff in GameData.PICKUP_EFFECTS:
		check(effects.has(eff), "hay un objeto con efecto '%s'" % eff)
	check(not db.progression.has("heal_pickup"), "el café ya no va en progression.heal_pickup")
	var bad := GameData.new()
	bad.stats = db.stats
	bad.characters = db.characters
	bad.weapons = db.weapons
	bad.passives = db.passives
	bad.stages = db.stages
	bad.progression = db.progression.duplicate(true)
	bad.progression["kill_drops"] = [{"pickup": "nope", "chance": 1}]
	bad.enemies = db.enemies.duplicate(true)
	bad.enemies["troll"]["drop_table"] = [{"weight": 1}]
	bad.pickups = {"x": {"id": "x", "name": "X", "description": "", "sprite": "", "effect": "teleport"},
		"y": {"id": "y", "name": "Y", "description": "", "sprite": "", "effect": "freeze"}}
	bad._validate()
	check(bad.errors.size() >= 4, "la validación detecta efecto, duración, objeto y tirada erróneos (%d)" % bad.errors.size())


## Suelta un objeto encima del jugador y deja que lo recoja.
func grab(w: World, id: String) -> void:
	check(w.drop_pickup(id, w.ppos + Vector2(2, 0)), "se puede soltar %s" % id)
	step_n(w, 3)


func test_pickup_effects() -> void:
	var w := new_world()
	quiet(w)
	w.weapons.clear()
	w.hp = 10.0
	grab(w, "cafe")
	check(absf(w.hp - 35.0) < 0.5, "el café cura 25 (%.1f)" % w.hp)
	grab(w, "tortilla")
	check(absf(w.hp - 85.0) < 0.5, "la tortilla cura 50 (%.1f)" % w.hp)
	var v0 := w.votes
	var need := w.xp_next
	grab(w, "sobre")
	check(w.votes - v0 == int(ceil(0.25 * need)), "el sobre da un 25 %% del siguiente nivel (%d)" % (w.votes - v0))
	var lv := w.level
	grab(w, "puerta_giratoria")
	check(w.level == lv + 1 and w.pending_levels >= 1, "la puerta giratoria sube un nivel")
	# folleto: las papeletas lejanas acaban llegando
	for i in 20:
		w.drop_gem(Vector2(600, 0).rotated(i * 0.3), 1, 0)
	v0 = w.votes
	grab(w, "folleto")
	step_n(w, 60 * 3)
	check(w.votes - v0 == 20, "el folleto atrae todas las papeletas (%d de 20)" % (w.votes - v0))
	check(int(w.pickups_taken.get("folleto", 0)) == 1, "se cuentan los objetos recogidos")
	# tope en el suelo
	var w2 := new_world()
	quiet(w2)
	for i in 4:
		w2.drop_pickup("folleto", Vector2(900, 900))
	check(w2.pickups_on_floor("folleto") == 2, "no hay más de 2 folletos en el suelo")
	for i in 3:
		w2.drop_pickup("cafe", Vector2(900, 900))
	check(w2.pickups_on_floor("cafe") == 3, "el café no tiene tope")


func test_nuke() -> void:
	var w := new_world()
	quiet(w)
	w.god = true
	w.weapons.clear()
	for i in 10:
		w.spawn_enemy("tertuliano", Vector2(60 + i * 10, 40))
	w.spawn_enemy("troll", Vector2(600, 0))  # fuera de pantalla
	var b := w.spawn_enemy("baron_de_los_pactos", Vector2(-120, 0))
	var bmax := w.e_maxhp[b]
	var anns := []
	w.announced.connect(func(t): anns.append(t))
	grab(w, "mocion")
	check(w.kills == 10, "la moción tumba a los 10 de la pantalla (%d)" % w.kills)
	var boss_ok := false
	var far_ok := false
	for i in w.e_count:
		var id: String = w.etypes[w.e_type[i]]["id"]
		if id == "baron_de_los_pactos":
			boss_ok = is_equal_approx(w.e_hp[i], bmax * 0.8)
		if id == "troll":
			far_ok = w.e_hp[i] > 0.0
	check(boss_ok, "el jefe solo pierde un 20 % de vida")
	check(far_ok, "lo de fuera de pantalla no se toca")
	check(not anns.is_empty() and "Moción" in str(anns[0]), "la moción se anuncia")
	check(not w.damage_dealt.has(""), "la moción no se apunta como daño de un arma")


func test_freeze_and_shield() -> void:
	var w := new_world("sanvago_abrahamscal")
	quiet(w)
	w.weapons.clear()
	var e := w.spawn_enemy("cacique", Vector2(100, 0))
	grab(w, "reflexion")
	var p0 := w.e_pos[0]
	step_n(w, 60)
	check(w.e_pos[0] == p0, "con la jornada de reflexión los enemigos no se mueven")
	w.e_pos[0] = w.ppos + Vector2(3, 0)
	var hp0 := w.hp
	step_n(w, 30)
	check(w.hp == hp0, "congelados no hacen daño")
	step_n(w, 60 * 8)
	check(w.freeze_t == 0.0 and w.e_pos[0] != w.ppos + Vector2(3, 0), "la congelación se acaba y vuelven a moverse")
	var w2 := new_world("sanvago_abrahamscal")
	quiet(w2)
	w2.weapons.clear()
	grab(w2, "aforamiento")
	w2.spawn_enemy("cacique", w2.ppos + Vector2(3, 0))
	hp0 = w2.hp
	step_n(w2, 60 * 5)
	check(w2.hp == hp0, "aforado no recibe daño")
	step_n(w2, 60 * 6)
	check(w2.hp < hp0, "al acabar el aforamiento vuelve a recibir daño")


func test_breakables() -> void:
	var w := new_world("perro_farsez", 3)
	w.director.waves = []
	w.director.events = []
	w.weapons.clear()
	step_n(w, 60 * 30)
	var br: Dictionary = w.stage["breakables"]
	check(w.breakables_alive == int(br["max"]), "el director mantiene %d sacas (%d)" % [int(br["max"]), w.breakables_alive])
	check(w.kills == 0, "las sacas no cuentan como bajas")
	var hp0 := w.hp
	var i0 := 0
	var p0 := w.e_pos[i0]
	w.ppos = p0 + Vector2(4, 0)
	step_n(w, 60)
	check(w.e_pos[i0] == p0 and w.hp == hp0, "la saca ni se mueve ni hace daño")
	check(w.nearest_enemies(w.ppos, 1, 1000.0).is_empty(), "las armas no apuntan a las sacas")
	# una saca no cuenta para el max_alive de las oleadas
	w.director.waves = [{"from": 0, "to": 9999, "interval": 0.1, "count": 1, "max_alive": 1, "enemies": {"troll": 1}}]
	step_n(w, 30)
	check(w.e_count - w.breakables_alive == 1, "las sacas no ocupan sitio en max_alive")
	# romperlas siempre suelta algo, con las proporciones de drop_table
	var w2 := new_world("perro_farsez", 11)
	quiet(w2)
	w2.director.breakables = {}
	var votes := 0
	var items := 0
	var n := 2000
	var lost := 0
	for k in n:
		var g0 := w2.g_count
		var i := w2.spawn_enemy("saca_de_correos", Vector2(2000, 2000))
		w2.damage_enemy(i, 5.0, "")
		w2._compact_enemies()
		if w2.g_count > g0:
			if w2.g_kind[w2.g_count - 1] == 0:
				votes += 1
			else:
				items += 1
		else:
			lost += 1
		# vaciar el suelo para que los topes no influyan
		w2.g_count = 0
	check(w2.breakables_alive == 0 and w2.kills == 0, "romper sacas no suma bajas")
	check(lost == 0 and votes + items == n, "cada saca suelta algo (%d de %d)" % [votes + items, n])
	check(absf(votes / float(n) - 0.35) < 0.04, "un 35 %% son papeletas (%.2f)" % (votes / float(n)))
	# lejos del jugador desaparecen sin soltar nada
	var w3 := new_world()
	quiet(w3)
	w3.director.breakables = {}
	w3.spawn_enemy("saca_de_correos", Vector2(900, 0))
	step_n(w3, 2)
	check(w3.breakables_alive == 0 and w3.g_count == 0, "una saca lejana desaparece sin soltar nada")


func test_elites_and_chests() -> void:
	var w := new_world("perro_farsez", 5)
	quiet(w)
	w.director.breakables = {}
	var e := w.spawn_enemy("cacique", Vector2(50, 0), 1.0, true)
	var el: Dictionary = db.progression["elite"]
	check(is_equal_approx(w.e_hp[e], float(db.enemies["cacique"]["hp"]) * float(el["hp_mult"])), "el élite tiene más vida")
	check(w.e_rad[e] > float(db.enemies["cacique"]["radius"]), "el élite es más grande")
	w.damage_enemy(e, 99999.0, "")
	check(w.pickups_on_floor("urna") == 1, "el élite suelta una urna")
	var b := w.spawn_enemy("baron_de_los_pactos", Vector2(-50, 0))
	w.damage_enemy(b, 99999.0, "")
	check(w.pickups_on_floor("urna") == 2, "el jefe suelta una urna")
	w._compact_enemies()
	var got := [0]
	w.chest_opened.connect(func(): got[0] += 1)
	w.ppos = Vector2(50, 0)
	step_n(w, 120, Vector2(-1, 0))
	check(got[0] == 2 and w.pending_chests == 2, "coger urnas las deja pendientes y avisa (%d)" % got[0])
	w.add_weapon("zasca")
	w.add_passive("argumentario")
	var levels0 := _levels(w)
	var res := w.open_chest()
	check(int(res["count"]) in [1, 3, 5], "la urna da 1, 3 o 5 mejoras")
	check(res["items"].size() == int(res["count"]), "la urna da tantas mejoras como dice el recuento")
	check(_levels(w) == levels0 + int(res["count"]), "las mejoras se aplican (%d -> %d)" % [levels0, _levels(w)])
	for it in res["items"]:
		check(str(it["type"]) in ["weapon", "passive"] and it.has("name") and it.has("icon"), "la mejora de la urna tiene tipo, nombre e icono")
	check(w.pending_chests == 1, "abrir consume una urna pendiente")
	# las proporciones de 1/3/5
	var counts := {1: 0, 3: 0, 5: 0}
	var w2 := new_world("perro_farsez", 9)
	for i in 1000:
		w2.pending_chests = 1
		w2.weapons.clear()
		w2.passives.clear()
		w2.add_weapon("rueda_de_prensa")
		counts[int(w2.open_chest()["count"])] += 1
	check(counts[1] > 680 and counts[1] < 820 and counts[5] < 90, "la urna sigue los pesos 75/20/5 (%s)" % counts)
	# la urna entrega la fusión disponible (gancho puesto en World.setup)
	var wf := new_world("perro_farsez")
	quiet(wf)
	for i in 10:
		wf.add_weapon("rueda_de_prensa")
	wf.add_passive("megafono")
	var rf := wf.open_chest()
	check(str(rf["items"][0]["type"]) == "evolution" and wf.get_weapon("comparecencia_en_plasma") != null
		and wf.get_weapon("rueda_de_prensa") == null, "la urna entrega la fusión disponible la primera")
	check(rf["items"].size() == int(rf["count"]), "la fusión cuenta como una de las mejoras de la urna")
	# los ganchos van primero
	var w3 := new_world()
	w3.chest_hooks.append(func(_w): return {"type": "fusion", "id": "x", "name": "Fusión", "desc": "", "icon": ""})
	var r3 := w3.open_chest()
	check(str(r3["items"][0]["type"]) == "fusion", "un chest_hook va el primero en la urna")
	# todo al máximo: consolación
	var w4 := new_world()
	w4.weapons.clear()
	w4.passives.clear()
	w4.hp = 10.0
	var v0 := w4.votes
	var r4 := w4.open_chest()
	check(r4["items"].size() == db.progression["chest"]["fallback"].size() and w4.hp > 10.0 and w4.votes > v0,
		"sin nada que mejorar la urna da tortilla y sobre")


func _levels(w: World) -> int:
	var n := 0
	for wp in w.weapons:
		n += wp.level
	for pid in w.passives:
		n += int(w.passives[pid])
	return n

## Peor caso: 8 fusiones a la vez (más de las 4 que caben) con 600 enemigos.
func test_performance_evolved() -> void:
	var w := new_world("perro_farsez", 9)
	quiet(w)
	w.god = true
	w.weapons.clear()
	for id in ["granja_de_bots", "red_clientelar", "marea_negra", "caja_b", "financiacion_autonomica",
			"frente_comun", "filtracion_del_sumario", "comision_de_investigacion"]:
		w.add_weapon(id)
	for i in 600:
		w.spawn_enemy(["troll", "tertuliano", "cacique"][i % 3], Vector2.RIGHT.rotated(i * 0.7) * (50.0 + i * 0.5), 400.0)
	# 10 s para que se acumulen charcos, sobres y bots
	for i in 600:
		w.step(1.0 / 60.0, Vector2(1, 0))
	var t0 := Time.get_ticks_usec()
	var n := 180
	for i in n:
		w.step(1.0 / 60.0, Vector2(1, 0))
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / n
	print("  rendimiento fusiones: %.2f ms por tick con %d enemigos, %d disparos, %d zonas" % [ms, w.e_count, w.shots.size(), w.zones.size()])
	check(w.zones.size() <= World.MAX_ZONES, "las zonas respetan su tope")
	check(ms < 12.0, "un tick con 8 fusiones y 600 enemigos tarda menos de 12 ms en escritorio (%.2f)" % ms)
