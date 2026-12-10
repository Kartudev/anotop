extends SceneTree
## Tests headless:  godot --headless --path game --script res://tests/run_tests.gd
## Validan los datos, las armas, la subida de nivel, la muerte, una partida
## simulada de cada personaje, los objetos del mapa (efectos, rompibles, élites
## y urnas) y el rendimiento con cientos de enemigos.
## También los textos de la UI de información (InfoText: stats, siguiente nivel,
## fusiones, objeto del suelo), el archivo de opciones y el audio (datos,
## archivos, límites de efectos y contadores de sonido del mundo).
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
	test_unique_mechanics()
	test_new_mechanics()
	test_yacht_phases()
	test_borrowed_vote()
	test_enemy_facing()
	test_train_delays()
	test_bounce()
	test_chain()
	test_boomerang()
	test_mine_and_puddle_slow()
	test_nova_and_shield()
	test_evolutions()
	test_arsenals()
	test_common_pool()
	test_owner_choices()
	test_start_choices()
	test_rerolls()
	test_line_and_crash()
	test_trains()
	test_performance_trains()
	test_screen()
	test_ultra()
	test_choice_weights()
	test_level_up_choices()
	test_passive_applies()
	test_gems_and_merge()
	test_contact_damage_and_death()
	test_waves_and_events()
	test_scaling_curves()
	test_density_hordes_swarms()
	test_enemy_cap_and_recycling()
	test_gem_merge_nearest()
	test_gem_drops_after_cap()
	test_pickup_data()
	test_pickup_effects()
	test_nuke()
	test_freeze_and_shield()
	test_breakables()
	test_elites_and_chests()
	test_info_texts()
	test_info_fusions()
	test_ground_item_at()
	test_choice_info()
	test_info_after_merge()
	test_settings_file()
	test_pixel_scale()
	test_world_view_size()
	test_meta_data()
	test_meta_store()
	test_meta_applies_to_world()
	test_maps_data()
	test_map_hp_mult()
	test_boss_commission_and_spike()
	test_victory_sweeps_commissions()
	test_audio_data()
	test_world_sound_counters()
	test_character_stats_differ()
	test_affinity_validation()
	test_affinity_offers()
	test_chest_affinity_and_luck()
	test_trait_revival()
	test_trait_thorns()
	test_trait_fury()
	test_trait_duration()
	test_new_pickups()
	test_modes_data_and_unlock()
	test_limit_break()
	test_slots_and_xp()
	test_endless_scaling()
	test_performance_endless()
	test_changelog()
	test_contributors()
	test_cloud_codes()
	test_cloud_merge()
	test_cloud_merge_unknown_fields()
	test_cloud_merge_achievements()
	test_cloud_sanitize()
	test_cloud_merge_new_upgrades()
	test_cloud_google_link()
	test_cloud_identity()
	test_cloud_throttle()
	test_achievements_data()
	test_weapon_kill_count()
	test_achievement_reward_once()
	test_limit_break_needs_achievement()
	test_achievement_texts()
	for ch in db.character_list():
		test_simulated_run(str(ch["id"]))
	test_performance()
	test_performance_evolved()
	test_performance_new_mechanics()
	test_performance_cap()
	test_performance_synergies()


## Lo que necesita el árbol de escena en marcha (reproducir audio, montar el
## menú) va en los primeros fotogramas; luego se sale.
var _frame := 0
var _menu: Node
var _shop: Node
var _lvl: Node
var _lvl_world: World


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		test_audio_limits()
		_menu = load("res://scenes/menu.tscn").instantiate()
		get_root().add_child(_menu)
		return false
	if _frame < 4:  # que los contenedores se coloquen
		return false
	if _frame == 4:
		test_contribute_menu(_menu)
		test_changelog_menu(_menu)
		test_leaderboard_ui(_menu)
		_menu.queue_free()
		# tienda y subida de nivel con un progreso de prueba (no el del jugador)
		var meta: Node = get_root().get_node("Meta")
		meta.path = "user://progreso_ui_test.cfg"
		DirAccess.remove_absolute(meta.path)
		meta.achievements_on = false
		meta.load_file()
		meta.add_commissions(40)
		_shop = load("res://scenes/shop.tscn").instantiate()
		get_root().add_child(_shop)
		_lvl_world = new_world()
		_lvl = load("res://scripts/ui/level_up_panel.gd").new()
		_lvl.w = _lvl_world
		get_root().add_child(_lvl)
		return false
	if _frame < 7:
		return false
	test_shop_ui(_shop)
	test_level_panel_reroll(_lvl, _lvl_world)
	var m: Node = get_root().get_node("Meta")
	DirAccess.remove_absolute(m.path)
	m.path = m.PATH
	m.achievements_on = true
	m.load_file()
	print("
%d comprobaciones, %d fallos" % [checks, fails])
	quit(1 if fails > 0 else 0)
	return true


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
	# las de "add" suman una cantidad fija por compra (estadísticas que no son %)
	var st2 := db.base_stats("perro_farsez")
	var armor0 := float(st2["armor"])
	var regen0 := float(st2["regen"])
	var amount0 := float(st2["amount"])
	var rev0 := float(st2["revival"])
	var fury0 := float(st2["fury"])
	var dur0 := float(st2["duration"])
	db.apply_meta(st2, {"blindaje": 2, "dietas": 3, "cantidad": 1, "resurreccion": 1, "indignacion": 2, "duracion": 2})
	check(is_equal_approx(st2["armor"], armor0 + 2) and is_equal_approx(st2["regen"], regen0 + 0.3) and is_equal_approx(st2["amount"], amount0 + 1)
		and is_equal_approx(st2["revival"], rev0 + 1) and is_equal_approx(st2["fury"], fury0 + 0.1) and is_equal_approx(st2["duration"], dur0 * 1.1),
		"meta: blindaje +1, regeneración +0,1, proyectiles +1, resurrección +1 e indignación +5 % por compra; duración x1,05 (%s)" % str(st2))
	check(is_equal_approx(db.meta_factor("armor", {"blindaje": 2}), 1.0) and is_equal_approx(db.meta_factor("max_hp", {"vida": 2}), 1.1),
		"meta: las mejoras de suma no multiplican (meta_factor)")
	# compras por encima del tope (guardado viejo o de la nube manipulado) no cuentan
	var st3 := {"max_hp": 100.0, "armor": 0.0}
	db.apply_meta(st3, {"vida": 1000000, "blindaje": 50})
	check(is_equal_approx(st3["max_hp"], 100.0 * db.meta_mult(db.meta_max_level("vida"))) and is_equal_approx(st3["armor"], db.meta_max_level("blindaje")),
		"meta: las compras se cuentan hasta el tope (%s)" % str(st3))
	check(db.meta_spent({"vida": 1000000, "no_existe": 1.0e9, "dano": "x"}) == db.meta_spent({"vida": db.meta_max_level("vida"), "no_existe": db.meta_max_level("no_existe")}),
		"meta: lo gastado se cuenta hasta el tope, sin bucles enormes (%d)" % db.meta_spent({"vida": 1000000}))
	check(db.meta_effect_text(db.meta_upgrade("blindaje"), 2) == "+2" and db.meta_effect_text(db.meta_upgrade("vida"), 2) == "+10 %"
		and db.meta_effect_text(db.meta_upgrade("recuento"), 1) == "+1 re-roll" and db.meta_effect_text(db.meta_upgrade("recuento"), 3) == "+3 re-rolls",
		"meta: textos de efecto de la tienda")
	var bad := GameData.new()
	bad.stats = db.stats
	bad.progression = db.progression
	bad.weapons = {"x": {"id": "x", "name": "X", "description": "", "kind": "laser", "base": {}, "levels": [{"daño": 1}]}}
	bad.characters = {"c": {"id": "c", "name": "C", "portrait": "", "sprite": "", "start_weapon": "nope"}}
	bad.stages = db.stages
	bad.enemies = db.enemies
	bad._validate()
	check(bad.errors.size() >= 3, "la validación detecta kind, clave de nivel y arma inicial erróneos (%d)" % bad.errors.size())
	var bad2 := GameData.new()
	bad2.stats = db.stats
	bad2.progression = db.progression
	bad2.weapons = db.weapons
	bad2.characters = db.characters
	bad2.enemies = db.enemies
	var st: Dictionary = db.stage_list()[0].duplicate(true)
	st["scaling"] = {"hp": [[60, 2.0], [0, 1.0]], "densidad": 2}
	st["swarms"] = {"every": 30, "count": [[0, 5]], "enemies": {"nadie": 1}}
	st["hordes"] = {"every": 5, "duration": 10}
	bad2.stages = {str(st["id"]): st}
	bad2._validate()
	var stage_errs := Array(bad2.errors).filter(func(e): return str(e).begins_with("fase "))
	check(stage_errs.size() == 4, "la validación detecta curva desordenada, clave de scaling, enemigo de enjambre y horda imposible %s" % [stage_errs])


func test_xp_curve() -> void:
	var prev := 0
	for l in range(1, 40):
		var n := db.xp_for_level(l)
		check(n > prev, "la curva de nivel crece (nivel %d: %d)" % [l, n])
		prev = n


func test_weapon_levels() -> void:
	for id in db.weapons:
		if db.weapons[id].get("evolved", false) or db.weapons[id].get("ultra", false):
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
	elif kind == "barrier":
		pos = Vector2(8, 0)  # pegado al jugador: la barrera para su golpe y le devuelve
	var ring: bool = kind in ["random", "orbit", "line"]
	for k in 6:
		w.spawn_enemy("troll", pos.rotated(TAU * k / 6.0) if ring else pos)
	for i in 600:
		# el rastro solo se deja andando: va y viene por encima del enemigo
		var mv := Vector2(1.0 if (i / 20) % 2 == 0 else -1.0, 0) if kind == "trail" else Vector2.ZERO
		w.step(1.0 / 60.0, mv)
		if kind == "barrier" and w.weapons[0].charges == 0:
			w.weapons[0].charges = 1  # sin esperar a que se recargue
		if kind != "decoy":  # al señuelo tiene que poder ir andando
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


## REGLA PERMANENTE: no hay dos armas con la misma mecánica (comunes,
## específicas, fusiones y ultras). "Misma mecánica" = mismo kind y mismos
## interruptores de comportamiento (GameData.MECHANIC_FLAGS) activos a su nivel
## máximo; los números (daño, recarga, cantidad, velocidad, radio...), los estados
## secundarios (slow, muffle) y lo visual no cuentan. Si este test falla, el arma
## nueva es un re-skin de otra: dale un kind o un comportamiento distinto.
func test_unique_mechanics() -> void:
	var seen := {}
	var dups: Array = []
	for id in db.weapons:
		var sig := GameData.mechanic_signature(db.weapons[id])
		if seen.has(sig):
			dups.append("%s = %s (%s)" % [id, seen[sig], sig])
		seen[sig] = id
	check(dups.is_empty(), "ninguna arma repite la mecánica de otra %s" % [dups])
	check(seen.size() == db.weapons.size(), "%d armas, %d mecánicas" % [db.weapons.size(), seen.size()])
	# solo números distintos = misma mecánica
	var z: Dictionary = db.weapons["zasca"].duplicate(true)
	z["base"]["damage"] = 99
	z["base"]["amount"] = 5
	z["base"]["slow"] = 0.5
	z["sprite"] = ""
	check(GameData.mechanic_signature(z) == GameData.mechanic_signature(db.weapons["zasca"]),
		"cambiar solo números, estados o el dibujo no cambia la mecánica")
	# un interruptor que se gana al subir de nivel cuenta
	var z2: Dictionary = db.weapons["zasca"].duplicate(true)
	z2["levels"] = z2["levels"] + [{"homing": 90, "desc": "x"}]
	check(GameData.mechanic_signature(z2) == "facing+homing", "un interruptor ganado en un nivel cuenta (%s)" % GameData.mechanic_signature(z2))
	check(GameData.mechanic_signature({"kind": "cone", "base": {"angle": 360}}) == "cone+full", "angle 360 es el abanico en redondo")
	check(GameData.mechanic_signature({"kind": "orbit", "base": {"rings": 1}}) == "orbit", "rings 1 no es doble anillo")
	# la validación rechaza un re-skin
	# las de "add" suman una cantidad fija por compra (estadísticas que no son %)
	var st2 := db.base_stats("perro_farsez")
	var armor0 := float(st2["armor"])
	var regen0 := float(st2["regen"])
	var amount0 := float(st2["amount"])
	var rev0 := float(st2["revival"])
	var fury0 := float(st2["fury"])
	var dur0 := float(st2["duration"])
	db.apply_meta(st2, {"blindaje": 2, "dietas": 3, "cantidad": 1, "resurreccion": 1, "indignacion": 2, "duracion": 2})
	check(is_equal_approx(st2["armor"], armor0 + 2) and is_equal_approx(st2["regen"], regen0 + 0.3) and is_equal_approx(st2["amount"], amount0 + 1)
		and is_equal_approx(st2["revival"], rev0 + 1) and is_equal_approx(st2["fury"], fury0 + 0.1) and is_equal_approx(st2["duration"], dur0 * 1.1),
		"meta: blindaje +1, regeneración +0,1, proyectiles +1, resurrección +1 e indignación +5 % por compra; duración x1,05 (%s)" % str(st2))
	check(is_equal_approx(db.meta_factor("armor", {"blindaje": 2}), 1.0) and is_equal_approx(db.meta_factor("max_hp", {"vida": 2}), 1.1),
		"meta: las mejoras de suma no multiplican (meta_factor)")
	# compras por encima del tope (guardado viejo o de la nube manipulado) no cuentan
	var st3 := {"max_hp": 100.0, "armor": 0.0}
	db.apply_meta(st3, {"vida": 1000000, "blindaje": 50})
	check(is_equal_approx(st3["max_hp"], 100.0 * db.meta_mult(db.meta_max_level("vida"))) and is_equal_approx(st3["armor"], db.meta_max_level("blindaje")),
		"meta: las compras se cuentan hasta el tope (%s)" % str(st3))
	check(db.meta_spent({"vida": 1000000, "no_existe": 1.0e9, "dano": "x"}) == db.meta_spent({"vida": db.meta_max_level("vida"), "no_existe": db.meta_max_level("no_existe")}),
		"meta: lo gastado se cuenta hasta el tope, sin bucles enormes (%d)" % db.meta_spent({"vida": 1000000}))
	check(db.meta_effect_text(db.meta_upgrade("blindaje"), 2) == "+2" and db.meta_effect_text(db.meta_upgrade("vida"), 2) == "+10 %"
		and db.meta_effect_text(db.meta_upgrade("recuento"), 1) == "+1 re-roll" and db.meta_effect_text(db.meta_upgrade("recuento"), 3) == "+3 re-rolls",
		"meta: textos de efecto de la tienda")
	var bad := GameData.new()
	bad.stats = db.stats
	bad.passives = db.passives
	bad.characters = db.characters
	bad.progression = db.progression
	bad.enemies = db.enemies
	bad.stages = db.stages
	bad.weapons = db.weapons.duplicate(true)
	var copy: Dictionary = db.weapons["tasa_turistica"].duplicate(true)
	copy["id"] = "tasa_de_basuras"
	copy["name"] = "Tasa de basuras"
	copy["base"]["damage"] = 30
	copy.erase("evolution")
	bad.weapons["tasa_de_basuras"] = copy
	bad._validate()
	check(" ".join(bad.errors).contains("misma mecánica (nearest+bounces)"), "la validación detecta un re-skin (%s)" % [bad.errors])


## Un mundo de pruebas con enemigos que no se mueven nada.
func frozen_world(wid: String, points: Array, hp := 1000.0) -> World:
	var w := still_world(wid, points, hp)
	w.type_speed.fill(0.0)
	return w


func run(w: World, secs: float, move := Vector2.ZERO) -> void:
	for i in int(secs * 60.0):
		w.step(1.0 / 60.0, move)


func dmg_of(w: World, i: int) -> float:
	return 1000.0 - w.e_hp[i]


## El yate de un amigo (line + chase): entra recto 2 s, persigue al más cercano
## 2 s (x duración) y sale recto de la pantalla.
func test_yacht_phases() -> void:
	var w := frozen_world("yate_de_un_amigo", [Vector2(0, 90)])
	var wp: Weapon = w.weapons[0]
	w.step(1.0 / 60.0, Vector2.ZERO)
	wp._cd = 999.0
	check(w.shots.size() == 1, "yate: sale uno")
	var s: World.Shot = w.shots[0]
	check(s.chase and s.wake != null, "yate: persigue y deja estela")
	check(is_equal_approx(s.speed, 150.0), "yate: va más lento que la planeadora (150 px/s, antes 360)")
	var dir0 := s.vel.normalized()
	run(w, 1.85)
	check(World.chase_phase(s) == 1, "yate fase 1: a los 1,9 s aún entra")
	check(s.vel.normalized().dot(dir0) > 0.9999, "yate fase 1: en línea recta")
	check(s.pos.distance_to(w.ppos) < 330.0, "yate fase 1: al acabar ya está en pantalla (%.0f px)" % s.pos.distance_to(w.ppos))
	# el rival se pone a un lado: en la fase 2 el yate gira a por él
	w.e_pos[0] = s.pos + dir0.orthogonal() * 90.0
	w._rebuild_grid()
	run(w, 0.15)
	check(World.chase_phase(s) == 2, "yate fase 2: a los 2 s empieza a perseguir")
	run(w, 0.6)
	check(absf(rad_to_deg(s.vel.angle_to(dir0))) > 30.0, "yate fase 2: gira hacia el rival (%.0f°)" % rad_to_deg(s.vel.angle_to(dir0)))
	run(w, 1.15)
	check(World.chase_phase(s) == 2, "yate fase 2: a los 3,75 s sigue persiguiendo")
	run(w, 0.3)
	check(World.chase_phase(s) == 3, "yate fase 3: a los 4,05 s ya no persigue")
	var v3 := s.vel.normalized()
	w.e_pos[0] = s.pos - v3.orthogonal() * 60.0
	w._rebuild_grid()
	run(w, 1.0)
	check(s.vel.normalized().dot(v3) > 0.9999, "yate fase 3: sale en línea recta, sin perseguir")
	run(w, Weapon.LINE_REACH / 150.0)
	check(w.shots.is_empty(), "yate fase 3: sale de la pantalla y desaparece")
	check(dmg_of(w, 0) > 0.0, "yate: arrolla al que persigue")
	# la duración alarga la persecución
	var w2 := frozen_world("yate_de_un_amigo", [Vector2(0, 90)])
	w2.stats["duration"] = 1.5
	w2.step(1.0 / 60.0, Vector2.ZERO)
	var s2: World.Shot = w2.shots[0]
	check(is_equal_approx(w2.weapons[0].chase_time(w2), 3.0) and absf(s2.chase_left - 3.0) < 0.02,
		"yate: con duración x1,5 persigue 3 s (%.2f)" % s2.chase_left)
	run(w2, 4.8)
	check(World.chase_phase(s2) == 2, "yate: con más duración a los 4,8 s aún persigue")
	run(w2, 0.4)
	check(World.chase_phase(s2) == 3, "yate: y a los 5,2 s ya sale")


## Préstame tu voto (nearest + charm): el que recibe la papeleta se pasa a tu
## bando unos segundos, no te pega y embiste a los suyos.
func test_borrowed_vote() -> void:
	var w := frozen_world("prestame_tu_voto", [Vector2(45, 0), Vector2(150, 0)])
	var wp: Weapon = w.weapons[0]
	w.type_speed.fill(30.0)
	w.step(1.0 / 60.0, Vector2.ZERO)
	wp._cd = 999.0
	run(w, 0.4)
	check(w.is_charmed(0) and not w.is_charmed(1), "charm: el más cercano te presta el voto")
	var secs := wp.g("charm") * float(w.stats["duration"])
	check(absf(w.e_charm[0] - w.time - secs) < 0.5, "charm: durante %.1f s" % secs)
	var d0 := w.e_pos[0].distance_to(w.e_pos[1])
	var hp1 := w.e_hp[1]
	run(w, 2.0)
	check(w.e_pos[0].distance_to(w.e_pos[1]) < d0, "charm: el convencido va a por los suyos")
	check(w.e_hp[1] < hp1, "charm: y los embiste (%.0f de daño)" % (hp1 - w.e_hp[1]))
	check(float(w.damage_dealt.get("prestame_tu_voto", 0.0)) > wp.damage(w), "charm: la embestida cuenta como daño del arma")
	run(w, secs)
	check(not w.is_charmed(0), "charm: al rato se le pasa")
	# ya convencido no pega; sin convencer, sí
	var w2 := frozen_world("prestame_tu_voto", [Vector2(8, 0)])
	w2.weapons[0]._cd = 999.0
	w2.charm_enemy(0, w2.weapons[0], 5.0)
	w2.type_speed.fill(0.0)
	run(w2, 0.5)
	check(w2.snd_hurt == 0, "charm: el que te ha prestado el voto no te pega")
	w2.e_charm[0] = 0.0
	run(w2, 0.5)
	check(w2.snd_hurt > 0, "charm: cuando se le pasa, vuelve a pegarte")
	# los jefes no prestan el voto; al disparar se salta a los ya convencidos
	var boss := -1
	for t in w2.etypes.size():
		if w2.etypes[t]["boss"]:
			boss = w2.spawn_enemy(str(w2.etypes[t]["id"]), Vector2(30, 30))
			break
	check(boss >= 0 and not w2.charm_enemy(boss, w2.weapons[0], 5.0), "charm: los jefes no se dejan convencer")
	var w3 := frozen_world("prestame_tu_voto", [Vector2(40, 0), Vector2(80, 0)])
	w3.charm_enemy(0, w3.weapons[0], 9.0)
	w3.step(1.0 / 60.0, Vector2.ZERO)
	check(w3.shots.size() == 1 and w3.shots[0].vel.normalized().dot(Vector2.RIGHT) > 0.99, "charm: la papeleta va al siguiente sin convencer")


## Los enemigos miran hacia donde caminan (regresión: desde el arma de Frijol
## iban al revés). El sprite mira a la derecha y la vista lo voltea al ir a la
## izquierda. Todos los tipos (jefes incluidos) en los 3 mapas, y el convencido
## que va a por un rival alejándose del jugador.
func test_enemy_facing() -> void:
	for st in db.stage_list():
		var w := World.new()
		_worlds.append(w)
		w.setup(db, "perro_farsez", str(st["id"]), 1)
		quiet(w)
		w.god = true
		w.weapons.clear()
		var bad: Array[String] = []
		for t in w.etypes.size():
			if w.type_breakable[t] == 1:
				continue
			var tid := str(w.etypes[t]["id"])
			for side in [-1.0, 1.0]:
				w.e_count = 0
				w.type_speed[t] = 40.0
				var i := w.spawn_enemy(tid, w.ppos + Vector2(120.0 * side, 10.0))
				var x0 := w.e_pos[i].x
				run(w, 0.25)
				var walks_left := w.e_pos[i].x < x0
				if w.enemy_flipped(i) != walks_left:
					bad.append("%s %s" % [tid, "der" if side > 0 else "izq"])
		check(bad.is_empty(), "mirada: en %s cada enemigo mira hacia donde camina %s" % [st["id"], bad])
	# convencido: va a por el rival de su derecha aunque el jugador quede a su izquierda
	var wc := still_world("prestame_tu_voto", [Vector2(60, 0), Vector2(160, 0)])
	wc.weapons[0]._cd = 999.0
	wc.type_speed.fill(30.0)
	wc.charm_enemy(0, wc.weapons[0], 9.0)
	var x1 := wc.e_pos[0].x
	run(wc, 0.25)
	check(wc.e_pos[0].x > x1 and not wc.enemy_flipped(0), "mirada: el convencido mira al rival que embiste (a la derecha)")
	check(wc.enemy_flipped(1), "mirada: el rival sin convencer mira al jugador (a la izquierda)")


## Trenes: uno cada 3 s; en cada salida, UNA tirada: 10 % +5 s, 25 % +3 s,
## 65 % puntual (excluyentes). Con semilla fija la distribución sale así.
func test_train_delays() -> void:
	check(is_equal_approx(float(db.weapons["alta_velocidad"]["base"]["cooldown"]), 3.0), "trenes: recarga base 3 s")
	var wp := Weapon.new(db.weapons["alta_velocidad"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261204
	var n := 20000
	var c := {0: 0, 3: 0, 5: 0}
	for i in n:
		var d := int(wp.roll_delay(rng))
		if not c.has(d):
			check(false, "trenes: el retraso es 0, 3 o 5 s (%d)" % d)
		c[d] = int(c.get(d, 0)) + 1
	var f0 := float(c[0]) / n
	var f3 := float(c[3]) / n
	var f5 := float(c[5]) / n
	print("  retrasos (semilla fija, %d salidas): puntual %.3f · +3 s %.3f · +5 s %.3f" % [n, f0, f3, f5])
	check(absf(f0 - 0.65) < 0.015 and absf(f3 - 0.25) < 0.015 and absf(f5 - 0.10) < 0.01,
		"trenes: 65 %% puntual, 25 %% +3 s, 10 %% +5 s (%.3f / %.3f / %.3f)" % [f0, f3, f5])
	# misma semilla, misma secuencia
	var r1 := RandomNumberGenerator.new()
	var r2 := RandomNumberGenerator.new()
	r1.seed = 7
	r2.seed = 7
	var same := true
	for i in 50:
		same = same and wp.roll_delay(r1) == wp.roll_delay(r2)
	check(same, "trenes: con la misma semilla, los mismos retrasos")
	# en partida: el retraso se suma a la recarga y el aviso sale cuando tocaba el tren
	var found := false
	for sd in 60:
		var w := still_world("alta_velocidad", [Vector2(60, 0)])
		w.rng.seed = sd
		w.step(1.0 / 60.0, Vector2.ZERO)
		var t: Weapon = w.weapons[0]
		var cd := t.cooldown(w)
		if t._cd < cd + 1.0:
			check(t.late_msg == "", "trenes: puntual, sin aviso")
			continue
		found = true
		check(absf(t._cd - cd - 3.0) < 0.05 or absf(t._cd - cd - 5.0) < 0.05, "trenes: el retraso se suma a la recarga (%.2f)" % t._cd)
		run(w, cd - 0.1)
		check(w.notes.is_empty(), "trenes: antes de la hora no hay aviso")
		run(w, 0.2)
		check(w.notes.size() == 1 and str(w.notes[0]["text"]).contains("min"), "trenes: a la hora del tren sale el aviso «Retraso»")
		run(w, 2.5)
		check(w.notes.is_empty(), "trenes: el aviso se va solo")
		break
	check(found, "trenes: con alguna semilla sale un retraso")


## Cada mecánica nueva hace lo que dice (una comprobación por interruptor o kind).
func test_new_mechanics() -> void:
	# teledirigido: dispara a la derecha y alcanza a uno que está fuera de la línea
	var w := frozen_world("stop_desahucios", [Vector2(70, 45)])
	w.weapons[0]._cd = 99.0
	w.weapons[0].shoot(w, w.ppos, Vector2.RIGHT)
	run(w, 1.5)
	check(dmg_of(w, 0) > 0.0, "homing: la pancarta gira y alcanza al rival")
	var w0 := frozen_world("carta_a_la_ciudadania", [Vector2(70, 45)])
	w0.weapons[0]._cd = 99.0
	w0.weapons[0].shoot(w0, w0.ppos, Vector2.RIGHT)
	run(w0, 1.5)
	check(dmg_of(w0, 0) <= 0.0, "sin homing, el disparo recto no le da")
	# se divide al dar
	w = frozen_world("bulo", [Vector2(40, 0), Vector2(75, -18), Vector2(75, 18), Vector2(80, 0)])
	run(w, 1.2)
	var hit := 0
	for i in 4:
		if dmg_of(w, i) > 0.0:
			hit += 1
	check(hit >= 3, "fork: el bulo se reenvía y alcanza a varios (%d)" % hit)
	# se para y sale lanzado
	w = frozen_world("cinco_dias_de_reflexion", [Vector2(150, 0)])
	w.step(1.0 / 60.0, Vector2.ZERO)
	var stopped := false
	for i in 50:
		w.step(1.0 / 60.0, Vector2.ZERO)
		for sh in w.shots:
			if sh.vel.length() < 20.0:
				stopped = true
	run(w, 1.5)
	check(stopped and dmg_of(w, 0) > 0.0, "pause: las cartas se paran a reflexionar y luego llegan")
	# estalla al dar: salpica a los de al lado
	w = frozen_world("toma_de_posesion", [Vector2(60, 0), Vector2(60, 22), Vector2(60, -22)])
	w.weapons[0].s["amount"] = 1.0
	run(w, 0.6)
	check(dmg_of(w, 1) > 0.0 and dmg_of(w, 2) > 0.0, "explode: el cohete salpica a los de al lado")
	# crece al avanzar
	w = frozen_world("gorras_de_importacion", [])
	w.weapons[0].shoot(w, w.ppos, Vector2.RIGHT)
	var a0: float = w.shots[0].area
	run(w, 0.5)
	check(not w.shots.is_empty() and w.shots[0].area > a0 * 1.3, "grow: la gorra crece según avanza")
	# rebota en los bordes de la pantalla
	w = frozen_world("colchon_nuevo", [])
	w.weapons[0]._cd = 99.0
	w.weapons[0].shoot(w, w.ppos, Vector2.RIGHT)
	run(w, 3.0)
	check(not w.shots.is_empty() and absf(w.shots[0].pos.x) < World.SCREEN_HALF.x + 10.0, "walls: el colchón rebota y sigue en pantalla")
	# en espiral: cada ráfaga gira
	w = frozen_world("gaviotas", [])
	w.step(1.0 / 60.0, Vector2.ZERO)
	var d1: Vector2 = w.shots[0].vel.normalized()
	w.shots.clear()
	w.weapons[0]._cd = 0.0
	w.step(1.0 / 60.0, Vector2.ZERO)
	var d2: Vector2 = w.shots[0].vel.normalized()
	check(absf(rad_to_deg(d1.angle_to(d2)) - 25.0) < 1.0, "spiral: las gaviotas giran 25° por ráfaga")
	# órbita que se aleja y se acerca
	w = frozen_world("geometria_variable", [])
	w.weapons[0].active = 5.0
	var radii := []
	for t in [0.0, 0.7, 1.4]:
		w.time = t
		radii.append((w.weapons[0].orbit_points(w)[0] - w.ppos).length())
	check(absf(radii[0] - radii[1]) > 5.0 or absf(radii[1] - radii[2]) > 5.0, "expand: los apoyos se alejan y se acercan %s" % [radii])
	# crece con las bajas
	w = frozen_world("nomina_publica", [])
	var dmg0: float = w.weapons[0].damage(w)
	w.weapons[0].kills = 100
	check(w.weapons[0].damage(w) > dmg0 + 4.0, "kill_bonus: con cada baja cobras más")
	w.weapons[0].kills = 100000
	check(w.weapons[0].damage(w) <= (w.weapons[0].g("damage") + w.weapons[0].g("kill_cap")) * float(w.stats["might"]) + 0.01, "kill_bonus tiene tope")
	var wk := frozen_world("nomina_publica", [Vector2(30, 0)], 1.0)
	wk.weapons[0].active = 3.0
	run(wk, 1.0)
	check(wk.weapons[0].kills >= 1, "las bajas se apuntan al arma que las hace")
	# aura que cura
	w = frozen_world("apoyo_incondicional", [Vector2(20, 0), Vector2(-20, 0)])
	w.hp = 10.0
	w.stats["regen"] = 0.0
	run(w, 1.0)
	check(w.hp > 10.5, "leech: el apoyo incondicional te sostiene (%.1f)" % w.hp)
	# aura que no deja entrar
	w = frozen_world("zona_de_bajas_emisiones", [Vector2(30, 0)])
	run(w, 0.5)
	check(w.e_pos[0].length() > 45.0, "repel: el que entra en la ZBE sale despedido (%.0f px)" % w.e_pos[0].length())
	# a un lado y al otro
	w = frozen_world("banderazo", [Vector2(40, 0), Vector2(-40, 0)])
	w.step(1.0 / 60.0, Vector2.ZERO)
	var right_first := dmg_of(w, 0) > 0.0 and dmg_of(w, 1) <= 0.0
	run(w, 1.2)
	check(right_first and dmg_of(w, 1) > 0.0, "alternate: la bandera barre un lado y luego el otro")
	# rayos que caen al azar en la pantalla, lejos del alcance normal
	w = frozen_world("encuesta_de_cocina", [Vector2(260, 140)])
	w.step(1.0 / 60.0, Vector2.ZERO)
	check(dmg_of(w, 0) > 0.0, "storm: la encuesta llama a uno lejano de la pantalla")
	# en racimo
	w = frozen_world("covadonga", [Vector2(60, 0)])
	w.weapons[0].s["amount"] = 1.0
	run(w, 0.65)
	check(w.zones.size() >= 4, "cluster: la peña se parte en pedruscos (%d zonas)" % w.zones.size())
	# desvío: la vía cambia de dirección a mitad de camino y el tren la sigue
	w = frozen_world("caos_ferroviario", [])
	w.weapons[0].s["crash"] = 0.0
	w.weapons[0].s["amount"] = 1.0
	w.step(1.0 / 60.0, Vector2.ZERO)
	var tr0 = w.trains[0]
	var d_in: Vector2 = w.track_dir(tr0, 10.0)
	var d_out: Vector2 = w.track_dir(tr0, tr0.total - 10.0)
	check(tr0.path.size() == 3 and absf(d_in.angle_to(d_out)) > 0.5, "derail: la vía del tren tiene un desvío a mitad de camino")
	# minas que no se gastan
	w = frozen_world("macetones", [])
	run(w, 0.5)
	var mz = w.zones[0]
	w.spawn_enemy("tertuliano", mz.pos + Vector2(4, 0), 100.0)
	w.type_speed.fill(0.0)
	var booms := 0
	for i in 150:
		var was: bool = mz.done
		w.step(1.0 / 60.0, Vector2.ZERO)
		w.e_pos[0] = mz.pos + Vector2(4, 0)
		if w.fx.size() > 0 and w.fx[w.fx.size() - 1].t > w.fx[w.fx.size() - 1].t0 - 0.02:
			booms += 1
	check(booms >= 2 and w.zones.has(mz), "persist: el macetón golpea varias veces y ahí se queda (%d)" % booms)
	# anillo que brota entre los rivales
	w = frozen_world("marea_violeta", [Vector2(150, 60)])
	w.step(1.0 / 60.0, Vector2.ZERO)
	check(not w.zones.is_empty() and w.zones[0].pos.distance_to(w.ppos) > 100.0, "remote: la ola brota entre los rivales")
	run(w, 1.0, Vector2(1, 0))
	check(w.zones.is_empty() or w.zones[0].pos.distance_to(Vector2(150, 60)) < 5.0, "remote: y no te sigue")
	# damero: cada vez, la mitad de las casillas
	w = frozen_world("superilla_total", [Vector2(24, 24), Vector2(72, 24)])
	w.step(1.0 / 60.0, Vector2.ZERO)
	check((dmg_of(w, 0) > 0.0) != (dmg_of(w, 1) > 0.0), "grid: el damero golpea solo una de dos casillas vecinas")
	run(w, 0.5)
	check(dmg_of(w, 0) > 0.0 and dmg_of(w, 1) > 0.0, "grid: y la siguiente vez, la otra")
	# láser que barre, que apunta y que va y viene
	w = frozen_world("puertas_giratorias", [Vector2(50, 0), Vector2(0, 50), Vector2(-50, 0), Vector2(0, -50)])
	run(w, 2.0)
	hit = 0
	for i in 4:
		if dmg_of(w, i) > 0.0:
			hit += 1
	check(hit == 4, "beam: las puertas giratorias barren a todos los de alrededor (%d)" % hit)
	w = frozen_world("motosierra", [Vector2(-50, 0)])
	run(w, 0.6)
	check(dmg_of(w, 0) > 0.0, "beam + aim: la motosierra va a por el de detrás")
	w = frozen_world("ni_si_ni_no", [Vector2(70, 40), Vector2(70, -40), Vector2(-70, 0)])
	run(w, 2.0)
	check(dmg_of(w, 0) > 0.0 and dmg_of(w, 1) > 0.0 and dmg_of(w, 2) <= 0.0, "beam + swing: va y viene por delante y no toca detrás")
	# torreta
	w = frozen_world("manual_de_resistencia", [Vector2(110, 0)])
	run(w, 1.5)
	check(w.zones.size() >= 1 and w.zones[0].mode == World.Z_TURRET, "turret: monta la mesa de firmas")
	check(dmg_of(w, 0) > 0.0, "turret: la mesa dispara al que pasa")
	w = frozen_world("obra_social", [])
	w.hp = 10.0
	w.stats["regen"] = 0.0
	run(w, 1.0)
	check(w.hp > 11.0, "turret + heal: el local de obra social te cura cerca (%.1f)" % w.hp)
	# aliados que persiguen
	w = frozen_world("colmena_del_barrio", [Vector2(110, 0)])
	run(w, 2.0)
	check(dmg_of(w, 0) > 0.0, "pet: las abejas van a por el rival y le pican")
	check(w.weapons[0].live - w.weapons[0].hives == int(w.weapons[0].amount(w)), "pet: siempre hay tantas abejas como su cantidad")
	# pet + hive: el enjambre levanta un panal que pega, pica y revienta
	w = frozen_world("colmena_del_barrio", [Vector2(60, 0), Vector2(64, 6)])
	var hive_z = null
	for i in 240:
		w.step(1.0 / 60.0, Vector2.ZERO)
		for z in w.zones:
			if z.mode == World.Z_HIVE:
				hive_z = z
		if hive_z != null:
			break
	check(hive_z != null and w.weapons[0].hives == 1, "hive: el enjambre levanta un panal")
	if hive_z != null:
		var hp := w.weapons[0]
		check(hp.g("hive") > 0.0 and hive_z.radius >= hp.g("hive") * 0.99, "hive: el panal mide lo que dice \"hive\"")
		check(hive_z.pos.distance_to(Vector2(60, 0)) < 40.0, "hive: el panal se levanta sobre los rivales")
		run(w, 1.0)
		var stuck := 0
		for i in w.e_count:
			if w.e_slow_until[i] > w.time and w.e_slow[i] > 0.5:
				stuck += 1
		check(stuck >= 1, "hive: los de dentro se quedan pegados (%d)" % stuck)
		var before_burst := dmg_of(w, 0)
		run(w, 3.0)
		check(dmg_of(w, 0) - before_burst > hp.damage(w) * 2.0, "hive: al acabar, el panal revienta")
		check(w.weapons[0].hives <= 1, "hive: tope de panales")
	# agujero que atrae
	w = frozen_world("comision_de_investigacion", [Vector2(80, 0), Vector2(110, 10)])
	w.step(1.0 / 60.0, Vector2.ZERO)
	var c: Vector2 = w.zones[0].pos
	var far := 0 if w.e_pos[0].distance_to(c) > w.e_pos[1].distance_to(c) else 1
	var d0 := w.e_pos[far].distance_to(c)
	run(w, 1.0)
	check(w.e_pos[far].distance_to(c) < d0 - 10.0, "vortex: la comisión se los traga hacia el centro (%.0f -> %.0f)" % [d0, w.e_pos[far].distance_to(c)])
	w = frozen_world("bendicion_de_neyantahu", [Vector2(80, 0)])
	run(w, 2.0)
	var before := dmg_of(w, 0)
	run(w, 1.0)
	check(dmg_of(w, 0) - before > w.weapons[0].damage(w) * 3.0, "vortex + explode: al acabar la bendición, ¡pum!")
	# vortex + star: la estrella se traza, atrae a sus trazos y daña a lo largo de ellos
	w = frozen_world("bendicion_de_neyantahu", [Vector2(80, 0)])
	w.step(1.0 / 60.0, Vector2.ZERO)
	var sz = w.zones[0]
	check(sz.star and w.star_drawn(sz) <= 1, "star: la estrella empieza sin trazar")
	run(w, World.STAR_DRAW + 0.1)
	check(w.star_drawn(sz) == 6, "star: a los %.1f s están los seis trazos" % World.STAR_DRAW)
	var sp := w.star_points(sz)
	var on_line := INF
	for k in 6:
		var q := Geometry2D.get_closest_point_to_segment(w.e_pos[0], sp[World.STAR_SEG[k * 2]], sp[World.STAR_SEG[k * 2 + 1]])
		on_line = minf(on_line, w.e_pos[0].distance_to(q))
	check(on_line < 4.0, "star: el rival acaba pegado a un trazo (%.1f px)" % on_line)
	check(dmg_of(w, 0) > 0.0, "star: daña a lo largo de su forma")
	# line + wake: el yate deja una estela que frena y se desvanece
	w = frozen_world("yate_de_un_amigo", [Vector2(60, 0)])
	run(w, 3.6)
	check(not w.wakes.is_empty() and w.wakes[0].pts.size() > 20, "wake: el yate deja estela")
	check(w.e_slow_until[0] > w.time and w.e_slow[0] >= 0.4, "wake: el que pisa la estela va más lento")
	w.weapons[0]._cd = 999.0
	run(w, 10.0)
	check(w.wakes.is_empty(), "wake: la estela se desvanece al cabo de un rato")
	# marca y detona
	w = frozen_world("escrache", [Vector2(60, 0)])
	w.step(1.0 / 60.0, Vector2.ZERO)
	check(w.e_mark[0] > 0.0 and w.marks_active == 1, "mark: el escrache señala al rival")
	check(dmg_of(w, 0) <= 0.0, "mark: al principio no le hace nada")
	run(w, 1.6)
	check(dmg_of(w, 0) > 0.0 and w.marks_active == 0, "mark: a los pocos segundos estalla")
	w = frozen_world("escrache", [Vector2(60, 0), Vector2(70, 0)], 5.0)
	w.step(1.0 / 60.0, Vector2.ZERO)
	var marked := 0 if w.e_mark[0] > 0.0 else 1
	w.damage_enemy(marked, 999.0, "")
	w.step(1.0 / 60.0, Vector2.ZERO)
	check(w.kills >= 2, "mark: si el marcado cae antes, estalla ya y se lleva al de al lado (%d bajas)" % w.kills)
	w = frozen_world("reenviado_muchas_veces", [Vector2(60, 0), Vector2(85, 0), Vector2(110, 0), Vector2(135, 0), Vector2(160, 0)])
	w.weapons[0].s["amount"] = 1.0
	w.weapons[0].s["range"] = 70.0
	w.step(1.0 / 60.0, Vector2.ZERO)
	var spread := 0
	for i in 150:
		w.step(1.0 / 60.0, Vector2.ZERO)
	for i in 5:
		if dmg_of(w, i) > 0.0:
			spread += 1
	check(spread >= 4, "contagion: la marca se contagia por la fila (%d de 5)" % spread)
	# rastro al andar
	w = frozen_world("superilla", [])
	run(w, 1.0)
	check(w.zones.is_empty(), "trail: quieto no pinta")
	run(w, 1.0, Vector2(1, 0))
	check(w.zones.size() >= 3, "trail: andando deja lunares (%d)" % w.zones.size())
	# señuelo: los rivales van a por él
	w = still_world("cortina_de_humo", [])
	w.step(1.0 / 60.0, Vector2.ZERO)
	var lure: Vector2 = w.zones[0].pos
	w.spawn_enemy("troll", lure + (lure - w.ppos).normalized() * 40.0)
	var gap0 := w.e_pos[0].distance_to(lure)
	run(w, 0.5)
	check(w.e_pos[0].distance_to(lure) < gap0 - 10.0 and w.e_pos[0].distance_to(w.ppos) > 30.0, "decoy: el rival va a por la cortina y no a por ti")
	w = frozen_world("cierre_de_chiringuitos", [])
	w.step(1.0 / 60.0, Vector2.ZERO)
	w.spawn_enemy("tertuliano", w.zones[0].pos + Vector2(20, 0), 1000.0 / float(w.etypes[w.etype_idx["tertuliano"]]["hp"]))
	w.type_speed.fill(0.0)
	run(w, 3.2)
	check(dmg_of(w, 0) >= w.weapons[0].damage(w) * 4.0, "decoy + explode: al cerrar el chiringuito, estalla")
	# barrera
	w = new_world()
	quiet(w)
	w.weapons.clear()
	w.add_weapon("levantar_un_muro")
	w.spawn_enemy("cacique", Vector2(7, 0))
	w.step(1.0 / 60.0, Vector2.ZERO)
	var hp_full := float(w.stats["max_hp"])
	check(w.hp >= hp_full - 0.01 and w.weapons[0].charges == 0, "barrier: el muro para el primer golpe entero")
	check(w.e_pos[0].length() > 7.5 or w.e_kb[0].length() > 50.0, "barrier: y aparta al que pegaba")
	w.invuln = 0.0
	w.e_pos[0] = Vector2(7, 0)
	w.e_kb[0] = Vector2.ZERO
	w.step(1.0 / 60.0, Vector2.ZERO)
	check(w.hp < hp_full, "barrier: sin cargas, el golpe entra")
	w = new_world()
	quiet(w)
	w.weapons.clear()
	w.add_weapon("sentada")
	w.spawn_enemy("cacique", Vector2(7, 0))
	var chp := w.e_hp[0]
	w.step(1.0 / 60.0, Vector2.ZERO)
	check(w.e_hp[0] < chp and w.hp >= float(w.stats["max_hp"]) - 0.01, "barrier + reflect: la sentada para el golpe y se lo devuelve")


## La pelota rebota y toca a varios enemigos en fila.
func test_bounce() -> void:
	var w := still_world("tasa_turistica", [Vector2(40, 0), Vector2(90, 0), Vector2(140, 0), Vector2(190, 0)])
	var hp0 := w.e_hp.duplicate()
	for i in 120:
		w.step(1.0 / 60.0, Vector2.ZERO)
	var touched := 0
	for i in 4:
		if w.e_hp[i] < hp0[i]:
			touched += 1
	check(touched >= 3, "la tasa turística rebota entre varios enemigos (%d tocados)" % touched)


## El rayo salta a los enemigos cercanos entre sí y no a uno lejano; la fusión se ramifica.
func test_chain() -> void:
	var pts := [Vector2(50, 0), Vector2(100, 0), Vector2(150, 0), Vector2(200, 0), Vector2(100, 400)]
	var w := still_world("mayoria_absoluta", pts)
	var hp0 := w.e_hp.duplicate()
	w.step(1.0 / 60.0, Vector2.ZERO)
	var touched := []
	for i in pts.size():
		touched.append(w.e_hp[i] < hp0[i])
	check(touched[0] and touched[1] and touched[2] and touched[3], "la mayoría absoluta salta por la cadena de 4")
	check(not touched[4], "la mayoría absoluta no salta a uno lejano")
	check(not w.fx.is_empty(), "el rayo deja un efecto visual")
	# ramificado: un centro con 6 alrededor; con branch 2 la cadena llega a todos
	var ring := [Vector2(60, 0)]
	for k in 6:
		ring.append(Vector2(60, 0) + Vector2.RIGHT.rotated(TAU * k / 6.0) * 40.0)
	var w2 := still_world("ganamos_las_elecciones", ring)
	var h2 := w2.e_hp.duplicate()
	w2.step(1.0 / 60.0, Vector2.ZERO)
	var n := 0
	for i in ring.size():
		if w2.e_hp[i] < h2[i]:
			n += 1
	check(n == ring.size(), "ganamos las elecciones alcanza a los 7 (%d)" % n)


## El cambio de opinión vuelve al jugador (y con heal_on_return cura al volver).
func test_boomerang() -> void:
	var w := still_world("cambio_de_opinion", [Vector2(60, 0)])
	w.weapons[0].s["heal_on_return"] = 0.5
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
	check(far > 80.0, "el cambio de opinión sale lejos (%.0f px)" % far)
	check(gone or w.hp > 10.0, "el cambio de opinión vuelve y desaparece")
	check(w.hp > 10.0, "heal_on_return cura al volver (%.1f)" % w.hp)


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
	var p := still_world("maquina_del_fango", [Vector2(80, 0)])
	for i in 60:
		p.step(1.0 / 60.0, Vector2.ZERO)
	check(p.e_slow_until[0] > p.time and p.e_slow[0] > 0.2, "el fango ralentiza al que lo pisa")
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


## El muro golpea una vez a cada uno al crecer; «Resistir es vencer» protege.
func test_nova_and_shield() -> void:
	var w := still_world("si_se_puede", [Vector2(50, 0), Vector2(-70, 0)])
	var hp0 := w.e_hp.duplicate()
	for i in 60:
		w.step(1.0 / 60.0, Vector2.ZERO)
	check(w.e_hp[0] < hp0[0] and w.e_hp[1] < hp0[1], "el muro llega a los dos")
	check(absf((hp0[0] - w.e_hp[0]) - w.weapons[0].damage(w)) < 0.01, "el muro golpea una sola vez a cada uno")
	var f := still_world("resistir_es_vencer", [])
	f.god = false
	f.step(1.0 / 60.0, Vector2.ZERO)
	check(f.invuln > 0.5, "resistir es vencer te hace invulnerable")


## Arma al máximo + su compañera = se ofrece la fusión (la primera) y la cambia en el mismo hueco.
func test_evolutions() -> void:
	var targets := {}
	for id in db.weapons:
		var evo: Dictionary = db.weapons[id].get("evolution", {})
		if evo.is_empty():
			continue
		targets[str(evo.get("into", ""))] = true
	for id in db.weapons:
		if db.weapons[id].get("evolved", false):
			check(targets.has(id), "a la fusión %s se llega desde un arma" % id)
	var w := new_world("perro_farsez")
	quiet(w)
	var wp := w.get_weapon("carta_a_la_ciudadania")
	for i in 10:
		w.add_weapon("carta_a_la_ciudadania")
	check(w.evolution_choices().is_empty(), "sin la compañera no hay fusión")
	w.add_weapon("maquina_del_fango")
	var ch := w.build_choices()
	check(str(ch[0]["type"]) == "evolution" and str(ch[0]["id"]) == "cinco_dias_de_reflexion", "con arma al máximo y su compañera se ofrece la fusión la primera")
	check(ch.size() == int(db.progression["choices"]), "la fusión ocupa una de las %d opciones" % ch.size())
	for i in 20:
		for c in w.build_choices():
			check(not (c["type"] == "weapon" and db.weapons[c["id"]].get("evolved", false)), "las fusiones no salen como arma normal")
	var slot := w.weapons.find(wp)
	w.apply_choice(ch[0])
	check(w.get_weapon("carta_a_la_ciudadania") == null and w.weapons[slot].id == "cinco_dias_de_reflexion", "la fusión sustituye al arma en su hueco")
	check(w.get_weapon("maquina_del_fango") != null, "la compañera se queda")
	for i in 50:
		for c in w.build_choices():
			check(str(c["id"]) != "carta_a_la_ciudadania", "el arma ya fusionada no vuelve a salir")
	check(w.evolution_choices().is_empty(), "la fusión no se vuelve a ofrecer")
	# la compañera ya fusionada también vale
	var w2 := new_world("almendro_trunez_frijol")
	quiet(w2)
	w2.weapons.clear()
	w2.weapons.append(Weapon.new(db.weapons["caja_b"]))
	check(w2.has_line("sobres_en_b") and not w2.has_line("alijo"), "un arma ya fusionada cuenta como llevada")
	# las pasivas siguen valiendo como requisito si un arma las pide
	# las de "add" suman una cantidad fija por compra (estadísticas que no son %)
	var st2 := db.base_stats("perro_farsez")
	var armor0 := float(st2["armor"])
	var regen0 := float(st2["regen"])
	var amount0 := float(st2["amount"])
	var rev0 := float(st2["revival"])
	var fury0 := float(st2["fury"])
	var dur0 := float(st2["duration"])
	db.apply_meta(st2, {"blindaje": 2, "dietas": 3, "cantidad": 1, "resurreccion": 1, "indignacion": 2, "duracion": 2})
	check(is_equal_approx(st2["armor"], armor0 + 2) and is_equal_approx(st2["regen"], regen0 + 0.3) and is_equal_approx(st2["amount"], amount0 + 1)
		and is_equal_approx(st2["revival"], rev0 + 1) and is_equal_approx(st2["fury"], fury0 + 0.1) and is_equal_approx(st2["duration"], dur0 * 1.1),
		"meta: blindaje +1, regeneración +0,1, proyectiles +1, resurrección +1 e indignación +5 % por compra; duración x1,05 (%s)" % str(st2))
	check(is_equal_approx(db.meta_factor("armor", {"blindaje": 2}), 1.0) and is_equal_approx(db.meta_factor("max_hp", {"vida": 2}), 1.1),
		"meta: las mejoras de suma no multiplican (meta_factor)")
	# compras por encima del tope (guardado viejo o de la nube manipulado) no cuentan
	var st3 := {"max_hp": 100.0, "armor": 0.0}
	db.apply_meta(st3, {"vida": 1000000, "blindaje": 50})
	check(is_equal_approx(st3["max_hp"], 100.0 * db.meta_mult(db.meta_max_level("vida"))) and is_equal_approx(st3["armor"], db.meta_max_level("blindaje")),
		"meta: las compras se cuentan hasta el tope (%s)" % str(st3))
	check(db.meta_spent({"vida": 1000000, "no_existe": 1.0e9, "dano": "x"}) == db.meta_spent({"vida": db.meta_max_level("vida"), "no_existe": db.meta_max_level("no_existe")}),
		"meta: lo gastado se cuenta hasta el tope, sin bucles enormes (%d)" % db.meta_spent({"vida": 1000000}))
	check(db.meta_effect_text(db.meta_upgrade("blindaje"), 2) == "+2" and db.meta_effect_text(db.meta_upgrade("vida"), 2) == "+10 %"
		and db.meta_effect_text(db.meta_upgrade("recuento"), 1) == "+1 re-roll" and db.meta_effect_text(db.meta_upgrade("recuento"), 3) == "+3 re-rolls",
		"meta: textos de efecto de la tienda")
	var bad := GameData.new()
	bad.stats = db.stats
	bad.passives = db.passives
	bad.characters = db.characters
	bad.weapons = {
		"a": {"id": "a", "name": "A", "description": "", "kind": "nearest", "owner": "perro_farsez", "base": {}, "levels": [{}], "evolution": {"passive": "nada", "into": "b"}},
		"b": {"id": "b", "name": "B", "description": "", "kind": "nearest", "owner": "perro_farsez", "base": {}, "levels": []},
		"c": {"id": "c", "name": "C", "description": "", "kind": "nearest", "owner": "perro_farsez", "base": {}, "levels": [{}], "evolution": {"with": "d", "into": "e"}},
		"d": {"id": "d", "name": "D", "description": "", "kind": "nearest", "owner": "fumada_colgau", "base": {}, "levels": [{}]},
		"e": {"id": "e", "name": "E", "description": "", "kind": "nearest", "owner": "fumada_colgau", "evolved": true, "base": {}, "levels": []},
		"u1": {"id": "u1", "name": "U", "description": "", "kind": "screen", "ultra": true, "base": {}, "levels": []},
	}
	bad._validate()
	var txt := " ".join(bad.errors)
	check(txt.contains("pasiva desconocida") and txt.contains("evolved"), "la validación detecta pasiva y fusión mal marcadas")
	check(txt.contains("compañera de fusión 'd' es de otro personaje"), "la validación detecta una compañera de otro personaje")
	check(txt.contains("fusión 'e' es de otro personaje"), "la validación detecta una fusión de otro personaje")
	check(txt.contains("ultra fusión necesita 'owner'"), "la validación detecta una ultra sin personaje")


## Cada personaje: 7 armas específicas de tipos distintos, 3 fusiones entre sus
## armas y 1 ultra que pide armas específicas (las comunes no cuentan) y cabe en los huecos.
func test_arsenals() -> void:
	var maxw := int(db.progression["max_weapons"])
	for ch in db.character_list():
		var cid := str(ch["id"])
		var ars := db.own_weapons(cid)
		check(ars.size() >= 7, "%s tiene al menos 7 armas específicas (%d)" % [cid, ars.size()])
		check(ars.has(str(ch["start_weapon"])), "%s empieza con un arma específica suya" % cid)
		var shapes := {}
		var kinds := {}
		var fusions := 0
		for id in ars:
			var d: Dictionary = db.weapons[id]
			check(not GameData.is_common(d), "%s: %s no es común" % [cid, id])
			shapes[GameData.mechanic_signature(d)] = true
			kinds[str(d["kind"])] = true
			var evo: Dictionary = d.get("evolution", {})
			if not evo.is_empty():
				fusions += 1
				check(str(db.weapons[str(evo["with"])].get("owner", "")) == cid, "%s: la compañera de %s es suya" % [cid, id])
				check(str(db.weapons[str(evo["into"])].get("owner", "")) == cid, "%s: la fusión de %s es suya" % [cid, id])
		check(shapes.size() == ars.size(), "%s: sus %d armas tienen mecánicas distintas (%s)" % [cid, ars.size(), shapes.keys()])
		check(kinds.size() >= 6, "%s: sus armas usan al menos 6 tipos de disparo distintos (%d)" % [cid, kinds.size()])
		check(fusions == 3, "%s tiene 3 fusiones (%d)" % [cid, fusions])
		var w := new_world(cid)
		check(w.ultra_id() != "", "%s tiene ultra fusión" % cid)
		var need := db.ultra_requires(cid)
		check(need >= 3 and need <= maxw and need <= ars.size(), "%s: su ultra pide %d armas específicas y caben" % [cid, need])
		check(db.arsenal(cid) == ars + db.common_weapons(), "%s: su arsenal son sus armas + las comunes" % cid)


## Armas comunes: sin dueño, le salen a cualquiera, tienen sus propias fusiones
## (entre comunes) y no cuentan para la ultra.
func test_common_pool() -> void:
	var commons := db.common_weapons()
	check(commons.size() >= 6, "hay una pool de armas comunes (%d)" % commons.size())
	var common_fusions := 0
	for id in commons:
		var d: Dictionary = db.weapons[id]
		var evo: Dictionary = d.get("evolution", {})
		if not evo.is_empty():
			common_fusions += 1
			check(GameData.is_common(db.weapons[str(evo["with"])]), "la compañera de la común %s es común" % id)
			check(GameData.is_common(db.weapons[str(evo["into"])]), "la fusión de la común %s es común" % id)
		for ch in db.character_list():
			check(not db.own_weapons(str(ch["id"])).has(id), "la común %s no está en el arsenal de %s" % [id, ch["id"]])
	check(common_fusions >= 2, "las comunes tienen sus fusiones (%d)" % common_fusions)
	# a todos les sale alguna común, y una fusión común funciona con cualquiera
	for ch in db.character_list():
		var cid := str(ch["id"])
		var w := new_world(cid, 21)
		quiet(w)
		var seen := false
		for i in 300:
			for c in w.build_choices():
				if str(c["type"]) == "weapon" and commons.has(str(c["id"])):
					seen = true
		check(seen, "%s: le salen armas comunes" % cid)
		for i in 10:
			w.add_weapon("zasca")
		w.add_weapon("derogar")
		var evo := w.evolution_choices()
		check(evo.size() == 1 and str(evo[0]["id"]) == "zasca_en_toda_la_boca", "%s: la fusión común se ofrece" % cid)
		w.apply_choice(evo[0])
		check(w.get_weapon("zasca_en_toda_la_boca") != null, "%s: consigue la fusión común" % cid)
		# las comunes no acercan la ultra
		for id in commons:
			for k in 10:
				w.add_weapon(id)
		check(w.ultra_choices().is_empty(), "%s: con solo comunes al máximo no hay ultra" % cid)
	# lo nuevo común sale menos que lo nuevo específico (common_weight)
	var wc := new_world("perro_farsez", 5)
	quiet(wc)
	var own := 0
	var com := 0
	for i in 2000:
		for c in wc.build_choices():
			if str(c["type"]) == "weapon" and c["new"]:
				if commons.has(str(c["id"])):
					com += 1
				else:
					own += 1
	var per_own := float(own) / (db.own_weapons("perro_farsez").size() - 1)
	var per_com := float(com) / commons.size()
	check(per_com < per_own * 0.85, "cada común nueva sale menos que cada específica nueva (%.0f frente a %.0f)" % [per_com, per_own])
	# validación: 'requires' fuera de una ultra y una ultra que no cabe
	# las de "add" suman una cantidad fija por compra (estadísticas que no son %)
	var st2 := db.base_stats("perro_farsez")
	var armor0 := float(st2["armor"])
	var regen0 := float(st2["regen"])
	var amount0 := float(st2["amount"])
	var rev0 := float(st2["revival"])
	var fury0 := float(st2["fury"])
	var dur0 := float(st2["duration"])
	db.apply_meta(st2, {"blindaje": 2, "dietas": 3, "cantidad": 1, "resurreccion": 1, "indignacion": 2, "duracion": 2})
	check(is_equal_approx(st2["armor"], armor0 + 2) and is_equal_approx(st2["regen"], regen0 + 0.3) and is_equal_approx(st2["amount"], amount0 + 1)
		and is_equal_approx(st2["revival"], rev0 + 1) and is_equal_approx(st2["fury"], fury0 + 0.1) and is_equal_approx(st2["duration"], dur0 * 1.1),
		"meta: blindaje +1, regeneración +0,1, proyectiles +1, resurrección +1 e indignación +5 % por compra; duración x1,05 (%s)" % str(st2))
	check(is_equal_approx(db.meta_factor("armor", {"blindaje": 2}), 1.0) and is_equal_approx(db.meta_factor("max_hp", {"vida": 2}), 1.1),
		"meta: las mejoras de suma no multiplican (meta_factor)")
	# compras por encima del tope (guardado viejo o de la nube manipulado) no cuentan
	var st3 := {"max_hp": 100.0, "armor": 0.0}
	db.apply_meta(st3, {"vida": 1000000, "blindaje": 50})
	check(is_equal_approx(st3["max_hp"], 100.0 * db.meta_mult(db.meta_max_level("vida"))) and is_equal_approx(st3["armor"], db.meta_max_level("blindaje")),
		"meta: las compras se cuentan hasta el tope (%s)" % str(st3))
	check(db.meta_spent({"vida": 1000000, "no_existe": 1.0e9, "dano": "x"}) == db.meta_spent({"vida": db.meta_max_level("vida"), "no_existe": db.meta_max_level("no_existe")}),
		"meta: lo gastado se cuenta hasta el tope, sin bucles enormes (%d)" % db.meta_spent({"vida": 1000000}))
	check(db.meta_effect_text(db.meta_upgrade("blindaje"), 2) == "+2" and db.meta_effect_text(db.meta_upgrade("vida"), 2) == "+10 %"
		and db.meta_effect_text(db.meta_upgrade("recuento"), 1) == "+1 re-roll" and db.meta_effect_text(db.meta_upgrade("recuento"), 3) == "+3 re-rolls",
		"meta: textos de efecto de la tienda")
	var bad := GameData.new()
	bad.stats = db.stats
	bad.passives = db.passives
	bad.characters = db.characters
	bad.progression = db.progression
	bad.weapons = db.weapons.duplicate(true)
	bad.weapons["zasca"]["requires"] = 2
	bad.weapons["superilla_total"]["requires"] = 9
	bad.weapons["gorras_de_importacion"].erase("owner")
	bad._validate()
	var txt := " ".join(bad.errors)
	check(txt.contains("'requires' solo vale"), "la validación detecta 'requires' fuera de una ultra")
	check(txt.contains("su ultra pide 9"), "la validación detecta una ultra que pide más armas de las que caben")
	check(txt.contains("no es suya"), "la validación detecta un arma inicial común")


## A cada personaje solo le salen sus armas y las comunes (en subidas de nivel y urnas).
func test_owner_choices() -> void:
	for ch in db.character_list():
		var cid := str(ch["id"])
		var w := new_world(cid, 11)
		quiet(w)
		var ok := true
		var seen := {}
		var mine := func(id: String) -> bool:
			var o := str(db.weapons[id].get("owner", ""))
			return o == "" or o == cid
		for i in 400:
			for c in w.build_choices():
				if str(c["type"]) in ["weapon", "evolution", "ultra"]:
					seen[str(c["id"])] = true
					if not mine.call(str(c["id"])):
						ok = false
			if i % 3 == 0:
				var cs := w.build_choices()
				w.apply_choice(cs[w.rng.randi_range(0, cs.size() - 1)])
			w.pending_chests = 1
			if i % 10 == 0:
				for it in w.open_chest()["items"]:
					if str(it["type"]) in ["weapon", "evolution", "ultra"] and not mine.call(str(it["id"])):
						ok = false
		check(ok, "%s: solo le salen sus armas y las comunes" % cid)
		check(seen.size() >= 5, "%s: le salen varias armas (%d)" % [cid, seen.size()])
		for wp in w.weapons:
			check(mine.call(wp.id), "%s lleva solo armas suyas o comunes (%s)" % [cid, wp.id])


## Al empezar se elige el arma: 2 específicas del candidato + 1 común, distintas,
## al azar según la semilla; hasta elegir no lleva armas; luego, solo la elegida.
## ¿Es válida la opción `c` de subida de nivel en el mundo `w`? (las reglas de
## build_choices: huecos, máximos, limit break restringido, fusiones, dueño).
func _choice_valid(w: World, c: Dictionary) -> String:
	var id := str(c.get("id", ""))
	match str(c.get("type", "")):
		"weapon":
			var d: Dictionary = db.weapons.get(id, {})
			if d.is_empty() or d.get("evolved", false) or d.get("ultra", false) or not w.owns(d):
				return "arma que no toca %s" % id
			var wp := w.get_weapon(id)
			if wp:
				if wp.level >= wp.max_level() or int(c["level"]) != wp.level + 1:
					return "arma al máximo o nivel erróneo %s" % id
			elif w.has_line(id) or w.slots_used() >= w.weapon_slots():
				return "arma nueva sin hueco %s" % id
		"passive":
			var lv := int(w.passives.get(id, 0))
			if lv >= db.passive_max_level(id) or (lv == 0 and w.passives.size() >= int(db.progression.get("max_passives", 4))):
				return "pasiva al máximo o sin hueco %s" % id
		"limit":
			var wp := w.get_weapon(id)
			if not w.limit_break or wp == null or wp.level < wp.max_level() or not w.limit_allowed(id):
				return "limit break no permitido %s" % id
			if not w.limit_choices(wp).any(func(x): return str(x["opt"]) == str(c["opt"])):
				return "opción de limit break agotada %s/%s" % [id, c["opt"]]
		"evolution":
			if not w.evolution_choices().any(func(x): return str(x["id"]) == id):
				return "fusión no disponible %s" % id
		"ultra":
			if not w.ultra_choices().any(func(x): return str(x["id"]) == id):
				return "ultra no disponible %s" % id
		"heal", "votes":
			pass
		_:
			return "tipo desconocido %s" % c.get("type", "")
	return ""


func test_rerolls() -> void:
	var stage := str(db.stage_list()[0]["id"])
	var base := int(db.progression.get("rerolls", 3))
	check(base == 3, "re-roll: cada partida empieza con 3 (%d)" % base)
	# contador: 3 de base, +1 por compra de «Recuento de votos», con tope
	var w := new_world()
	check(w.rerolls == 3 and w.rerolls_used == 0, "re-roll: 3 al empezar sin compras (%d)" % w.rerolls)
	var w2 := World.new()
	_worlds.append(w2)
	w2.setup(db, "perro_farsez", stage, 1, {"recuento": 2})
	check(w2.rerolls == 5, "re-roll: con 2 compras, 5 (%d)" % w2.rerolls)
	var mx := db.meta_max_level("recuento")
	check(mx >= 3 and mx <= 8 and db.meta_rerolls({"recuento": 99}) == 3 + mx, "re-roll: la tienda da como mucho +%d" % mx)
	# compra en la tienda (Meta): precio 1, 2, 4... y la partida lo lee
	var path := "user://progreso_reroll_test.cfg"
	DirAccess.remove_absolute(path)
	var m: Node = load("res://scripts/core/meta.gd").new()
	m.db = db
	m.achievements_on = false
	m.path = path
	m.load_file()
	m.add_commissions(3)
	check(m.price("recuento") == 1 and m.buy("recuento") and m.price("recuento") == 2 and m.buy("recuento") and m.commissions == 0,
		"re-roll: «Recuento de votos» cuesta 1 y luego 2")
	var w3 := World.new()
	_worlds.append(w3)
	w3.setup(db, "perro_farsez", stage, 1, m.levels)
	check(w3.rerolls == 5, "re-roll: la partida empieza con 3 + 2 compradas (%d)" % w3.rerolls)
	m.free()
	DirAccess.remove_absolute(path)
	# gastar: cada re-roll resta uno, sortea de nuevo y a 0 ya no hace nada
	quiet(w)
	w.add_xp(w.xp_next)
	var first := w.build_choices()
	var keys0: Array = first.map(func(c): return World.choice_key(c))
	check(w.can_reroll(first), "re-roll: con re-rolls y opciones normales se puede")
	var again := w.reroll_choices(first)
	check(w.rerolls == 2 and w.rerolls_used == 1, "re-roll: gasta uno (%d quedan)" % w.rerolls)
	check(again.size() == first.size(), "re-roll: mismas opciones en número (%d)" % again.size())
	var fresh := again.filter(func(c): return not World.choice_key(c) in keys0).size()
	check(fresh >= mini(again.size(), 1), "re-roll: sale algo distinto (%d nuevas de %d)" % [fresh, again.size()])
	w.reroll_choices(again)
	var last := w.reroll_choices(again)
	check(w.rerolls == 0 and w.rerolls_used == 3, "re-roll: tres y se acaban")
	check(not w.can_reroll(last) and w.reroll_choices(last) == last and w.rerolls == 0, "re-roll: a 0 no sortea ni baja de 0")
	check(w.result()["rerolls_used"] == 3, "re-roll: el resultado cuenta los gastados")
	# solo consolación (nada que sortear): no se gasta
	var w4 := new_world()
	var cons: Array = [{"type": "heal", "id": "x", "amount": 30}]
	check(not w4.can_reroll(cons) and w4.reroll_choices(cons) == cons and w4.rerolls == 3, "re-roll: la consolación no se re-sortea")
	# arma inicial: también vuelve a sortear (2 propias + 1 común, otras si hay)
	var ws := World.new()
	_worlds.append(ws)
	ws.choose_start = true
	ws.setup(db, "perro_farsez", stage, 3)
	var ids0: Array = ws.start_options.map(func(c): return str(c["id"]))
	var opts: Array = ws.reroll_start()
	var ids1: Array = opts.map(func(c): return str(c["id"]))
	var own := db.own_weapons("perro_farsez")
	check(ws.rerolls == 2 and opts.size() == 3 and ids1.filter(func(i): return i in own).size() == 2
		and ids1.filter(func(i): return i in db.common_weapons()).size() == 1, "re-roll inicial: 2 propias y 1 común, gasta uno %s" % [ids1])
	check(ids1.filter(func(i): return not i in ids0).size() >= 1, "re-roll inicial: cambia alguna arma %s → %s" % [ids0, ids1])
	ws.pick_start(str(ids1[0]))
	check(ws.weapons.size() == 1 and ws.weapons[0].id == str(ids1[0]), "re-roll inicial: se juega con la nueva elegida")
	check(ws.reroll_start().is_empty() and ws.rerolls == 2, "re-roll inicial: ya elegida, no gasta")
	# opciones siempre válidas: huecos restringidos, limit break con logro,
	# armas al máximo y fusiones, con muchos re-rolls seguidos y subiendo niveles
	for cid in db.characters:
		for modes in [{"slots": db.max_slots_removed(), "limit_break": true}, {"slots": 2, "limit_break": true}, {}]:
			var v := World.new()
			_worlds.append(v)
			v.setup(db, cid, stage, 11, {"recuento": mx}, modes)
			quiet(v)
			if modes.has("limit_break"):
				v.restrict_limit([str(v.weapons[0].id)])
			v.rerolls = 1000
			var bad := ""
			for lvl in 120:
				v.add_xp(v.xp_next)
				var ch := v.build_choices()
				for r in 4:
					for c in ch:
						var why := _choice_valid(v, c)
						if why != "" and bad == "":
							bad = "%s nivel %d: %s" % [cid, v.level, why]
					var ks := {}
					for c in ch:
						ks[World.choice_key(c)] = true
					if ks.size() != ch.size() and bad == "":
						bad = "%s nivel %d: opciones repetidas" % [cid, v.level]
					if not v.can_reroll(ch):
						break
					ch = v.reroll_choices(ch)
				v.apply_choice(ch[0])
				while v.pending_levels > 0:
					v.apply_choice(v.build_choices()[0])
			check(bad == "", "re-roll: opciones siempre válidas (%s, modos %s) %s" % [cid, str(modes), bad])
			check(v.slots_used() <= v.weapon_slots(), "re-roll: no pasa de los huecos (%s, %d/%d)" % [cid, v.slots_used(), v.weapon_slots()])
			if modes.has("limit_break"):
				var lb_ok := v.weapons.all(func(x): return x.lb_total() == 0 or v.limit_allowed(x.id))
				check(lb_ok, "re-roll: el limit break solo sale en armas con su logro (%s)" % cid)


func test_start_choices() -> void:
	for ch in db.character_list():
		var cid := str(ch["id"])
		var own := db.own_weapons(cid)
		var common := db.common_weapons()
		var combos := {}
		for sd in 12:
			var w := World.new()
			_worlds.append(w)
			w.choose_start = true
			w.setup(db, cid, str(db.stage_list()[0]["id"]), 100 + sd)
			var opts: Array = w.start_options
			var ids: Array = opts.map(func(c): return str(c["id"]))
			check(opts.size() == 3, "%s: 3 armas iniciales (%d)" % [cid, opts.size()])
			check(ids.filter(func(i): return i in own).size() == 2, "%s: 2 armas iniciales específicas %s" % [cid, ids])
			check(ids.filter(func(i): return i in common).size() == 1, "%s: 1 arma inicial común %s" % [cid, ids])
			var uniq := {}
			for i in ids:
				uniq[i] = true
			check(uniq.size() == ids.size(), "%s: armas iniciales distintas %s" % [cid, ids])
			check(opts.all(func(c): return str(c["type"]) == "weapon" and int(c["level"]) == 1 and c.get("start", false)),
				"%s: las opciones iniciales son armas nuevas" % cid)
			check(w.weapons.is_empty(), "%s: sin arma hasta elegir" % cid)
			combos[",".join(ids)] = true
			var pick := str(ids[2])
			w.pick_start(pick)
			check(w.weapons.size() == 1 and w.weapons[0].id == pick, "%s: empieza con la elegida (%s)" % [cid, pick])
			check(w.start_options.is_empty(), "%s: ya no quedan opciones iniciales" % cid)
			w.pick_start(str(ids[0]))
			check(w.weapons.size() == 1, "%s: elegir dos veces no da otra arma" % cid)
		check(combos.size() > 1, "%s: las opciones iniciales cambian entre partidas (%d)" % [cid, combos.size()])
		# misma semilla, mismas opciones (las partidas se pueden repetir)
		var a := World.new()
		var b := World.new()
		_worlds.append(a)
		_worlds.append(b)
		for x: World in [a, b]:
			x.choose_start = true
			x.setup(db, cid, str(db.stage_list()[0]["id"]), 7)
		check(str(a.start_options) == str(b.start_options), "%s: misma semilla, mismas armas iniciales" % cid)
		# regla de los bots: una de las ofrecidas, la emblemática si sale
		var bot_id := a.auto_start_id()
		check(a.start_options.any(func(c): return str(c["id"]) == bot_id), "%s: el bot elige una ofrecida" % cid)
		# sin choose_start (tests antiguos): el arma fija de siempre
		var old := new_world(cid, 7)
		check(old.weapons.size() == 1 and old.weapons[0].id == str(ch["start_weapon"]) and old.start_options.is_empty(),
			"%s: sin elección, arma inicial fija" % cid)


## Los trenes cruzan la pantalla y arrollan; los de frente chocan y estallan.
func test_line_and_crash() -> void:
	var pts := []
	for k in 8:
		pts.append(Vector2(-120 + k * 30, 0))
	var w := still_world("alta_velocidad", pts)
	w.weapons[0].s["crash"] = 1.0
	var hit := 0
	for i in 240:
		w.step(1.0 / 60.0, Vector2.ZERO)
	for i in pts.size():
		if w.e_hp[i] < 999.0:
			hit += 1
	check(w.crashes > 0, "dos trenes de frente chocan (%d choques)" % w.crashes)
	check(hit >= 3, "los trenes arrollan a varios (%d)" % hit)
	check(int(w.damage_dealt["alta_velocidad"]) > 0, "el choque anota daño al arma")
	var w2 := still_world("alta_velocidad", [])
	w2.weapons[0].s["crash"] = 0.0
	for i in 400:
		w2.step(1.0 / 60.0, Vector2.ZERO)
	check(w2.crashes == 0, "sin crash no hay choques")
	# los trenes salen de fuera de la pantalla y se van
	var w3 := still_world("caos_ferroviario", [])
	w3.step(1.0 / 60.0, Vector2.ZERO)
	var outside := true
	for tr in w3.trains:
		var p0: Vector2 = w3.track_pos(tr, 0.0)
		if absf(p0.x - w3.ppos.x) < 330.0 and absf(p0.y - w3.ppos.y) < 190.0:
			outside = false
	check(not w3.trains.is_empty() and outside, "los trenes salen de fuera de la pantalla")
	for i in 900:
		w3.step(1.0 / 60.0, Vector2.ZERO)
	check(w3.weapons[0].live < 16, "los trenes no se acumulan (%d vivos)" % w3.weapons[0].live)
	check(w3.wrecks.size() <= World.MAX_WRECKS, "los vagones descarrilados respetan su tope")
	# caballería en muralla: todos en columna
	var w4 := still_world("santiago_y_cierra", [Vector2(0, -120), Vector2(0, 0), Vector2(0, 120)])
	for i in 180:
		w4.step(1.0 / 60.0, Vector2.ZERO)
	check(w4.e_hp[0] < 999.0 and w4.e_hp[1] < 999.0 and w4.e_hp[2] < 999.0, "la muralla de caballería barre de arriba abajo")
	# el avión suelta bombas a lo largo de su camino
	var w5 := still_world("falcon_presidencial", [Vector2(40, 0)])
	w5.step(1.0 / 60.0, Vector2.ZERO)
	check(w5.zones.size() >= 10, "el Falcon suelta una alfombra de bombas (%d)" % w5.zones.size())


## El golpe a toda la pantalla llega a lo que se ve y no a lo que queda fuera.
func test_screen() -> void:
	var w := still_world("la_foto_del_yate", [Vector2(200, 100), Vector2(-250, -150), Vector2(900, 0)])
	w.step(1.0 / 60.0, Vector2.ZERO)
	check(w.e_hp[0] < 1000.0 and w.e_hp[1] < 1000.0, "la foto daña a todos los de la pantalla")
	check(w.e_hp[2] >= 1000.0, "la foto no llega fuera de la pantalla")
	check(w.e_slow_until[0] > w.time and w.e_slow[0] > 0.8, "la foto los deja de piedra")
	check(w.flash_t > 0.0, "la foto destella")


## Con `requires` armas específicas al máximo se desbloquea la ultra (las comunes
## no cuentan): urna a los pies, primera en la subida de nivel, hueco extra; las
## fusiones cuentan como arma completa.
func test_ultra() -> void:
	for ch in db.character_list():
		var cid := str(ch["id"])
		var w := new_world(cid, 4)
		quiet(w)
		w.weapons.clear()
		var need := db.ultra_requires(cid)
		# primero un arma con fusión y su compañera (para probar que la fusión cuenta), luego el resto
		var first: String = w.own_weapons().filter(func(id): return db.weapons[id].has("evolution"))[0]
		var ars: Array = [first, str(db.weapons[first]["evolution"]["with"])]
		ars.append_array(w.own_weapons().filter(func(id): return not ars.has(id)))
		# todas las comunes al máximo no bastan
		for id in db.common_weapons().slice(0, 2):
			for i in 10:
				w.add_weapon(id)
		for k in need - 1:
			for i in 10:
				w.add_weapon(ars[k])
		check(w.ultra_choices().is_empty(), "%s: con %d de %d armas específicas no hay ultra" % [cid, need - 1, need])
		w.add_weapon(ars[need - 1])
		check(w.ultra_choices().is_empty(), "%s: con un arma específica sin subir no hay ultra" % cid)
		for i in 10:
			w.add_weapon(ars[need - 1])
		check(not w.ultra_choices().is_empty(), "%s: %d armas específicas al máximo = ultra" % [cid, need])
		# una fusión hecha sigue contando como arma completa
		w.evolve(str(ars[0]), str(db.weapons[ars[0]]["evolution"]["into"]))
		var u := w.ultra_choices()
		check(u.size() == 1 and str(u[0]["id"]) == w.ultra_id(), "%s: con una fusión hecha sigue la ultra disponible" % cid)
		check(w.slots_used() <= int(db.progression["max_weapons"]), "%s: cabe en los huecos con 2 comunes" % cid)
		var said := [""]
		w.announced.connect(func(t): said[0] = t)
		var urns := w.pickups_on_floor("urna")
		w.check_ultra()
		check(w.pickups_on_floor("urna") == urns + 1 and said[0] != "", "%s: al completar el arsenal cae una urna y se avisa" % cid)
		w.check_ultra()
		check(w.pickups_on_floor("urna") == urns + 1, "%s: la urna de la ultra cae una sola vez" % cid)
		var c := w.build_choices()
		check(str(c[0]["type"]) == "ultra", "%s: la ultra sale la primera al subir de nivel" % cid)
		var n0 := w.weapons.size()
		w.apply_choice(c[0])
		check(w.weapons.size() == n0 + 1 and w.get_weapon(w.ultra_id()) != null, "%s: la ultra va en un hueco extra" % cid)
		check(w.ultra_choices().is_empty(), "%s: la ultra no se vuelve a ofrecer" % cid)
		# hace daño de verdad (sola, contra enemigos duros)
		quiet(w)
		w.god = true
		w.weapons = w.weapons.filter(func(x): return x.id == w.ultra_id())
		for k in 12:
			w.spawn_enemy("cacique", Vector2.RIGHT.rotated(k * 0.5) * (40 + k * 10), 20.0)
		for i in 600:
			w.step(1.0 / 60.0, Vector2.ZERO)
		check(int(w.damage_dealt[w.ultra_id()]) > 200, "%s: la ultra pega fuerte (%d)" % [cid, int(w.damage_dealt[w.ultra_id()])])
	# la urna entrega la ultra la primera
	var wf := new_world("sanvago_abrahamscal")
	quiet(wf)
	for id in wf.own_weapons().slice(0, db.ultra_requires("sanvago_abrahamscal")):
		for i in 10:
			wf.add_weapon(id)
	var r := wf.open_chest()
	check(str(r["items"][0]["type"]) == "ultra" and wf.get_weapon("santiago_y_cierra") != null, "la urna entrega la ultra la primera")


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
	# con 1 arma propia y 15 cosas nuevas, al azar saldría ~6 %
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
	check(w.weapons.filter(func(x): return not x.def.get("ultra", false)).size() <= int(db.progression["max_weapons"]), "no se pasa del máximo de armas")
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


# ---------------------------------------------------------------------------
# Escalado: curvas, densidad, hordas, enjambres, tope y reciclado
# ---------------------------------------------------------------------------

func test_scaling_curves() -> void:
	var c := [[0, 1.0], [60, 2.0], [120, 4.0]]
	check(is_equal_approx(WaveDirector.eval_curve(c, -5.0), 1.0), "la curva antes del primer punto vale el primero")
	check(is_equal_approx(WaveDirector.eval_curve(c, 30.0), 1.5), "la curva interpola entre puntos")
	check(is_equal_approx(WaveDirector.eval_curve(c, 90.0), 3.0), "la curva interpola en el segundo tramo")
	check(is_equal_approx(WaveDirector.eval_curve(c, 999.0), 4.0), "la curva después del último punto vale el último")
	check(is_equal_approx(WaveDirector.eval_curve([], 10.0, 7.0), 7.0), "sin curva, el valor por defecto")
	var w := new_world()
	quiet(w)
	var d := w.director
	check(is_equal_approx(d.hp_mult(), 1.0) and is_equal_approx(d.damage_mult(), 1.0), "al empezar no hay escalado")
	var hp0 := d.hp_mult()
	w.time = 300.0
	var hp5 := d.hp_mult()
	check(hp5 > 2.0 and d.damage_mult() > 1.1 and d.speed_mult() > 1.0 and d.density() > 1.5,
		"a los 5 min hay más vida (x%.2f), daño (x%.2f), velocidad (x%.2f) y densidad (x%.2f)" % [hp5, d.damage_mult(), d.speed_mult(), d.density()])
	w.level = 21
	check(d.hp_mult() > hp5 * 1.3, "con nivel alto los enemigos salen con más vida (x%.2f)" % d.hp_mult())
	var i := w.spawn_enemy("tertuliano", Vector2(100, 0), d.hp_mult())
	check(w.e_hp[i] > float(db.enemies["tertuliano"]["hp"]) * hp5, "el enemigo nace con la vida escalada")
	# el daño de contacto y la velocidad se escalan en el momento
	var hurt := func(t: float) -> float:
		var v := new_world("sanvago_abrahamscal")
		quiet(v)
		v.weapons.clear()
		v.time = t
		v.spawn_enemy("cacique", Vector2(3, 0))
		var h := v.hp
		v.step(1.0 / 60.0, Vector2.ZERO)
		return h - v.hp
	check(hurt.call(540.0) > hurt.call(0.0), "los enemigos pegan más fuerte con el tiempo")
	check(hp0 < hp5, "la vida crece con el tiempo")


## Cuántos enemigos salen en `secs` segundos desde `t0` (sin armas, sin morir).
func spawned_between(t0: float, secs: float, no_hordes := true, no_swarms := true) -> int:
	var w := new_world("perro_farsez", 5)
	w.god = true
	w.weapons.clear()
	w.director.events = []
	w.director.breakables = {}
	if no_hordes:
		w.director.hordes = {}
		w.director._next_horde = INF
	if no_swarms:
		w.director.swarms = {}
		w.director._next_swarm = INF
	w.skip_to(t0)
	var uid0 := w._uid
	step_n(w, int(secs * 60))
	return w._uid - uid0


func test_density_hordes_swarms() -> void:
	var st: Dictionary = db.stage_list()[0]
	var early := spawned_between(5.0, 20.0)
	var mid := spawned_between(310.0, 20.0)
	check(mid > early * 3, "a mitad de partida salen muchos más enemigos (%d frente a %d en 20 s)" % [mid, early])
	# a mitad de partida se juntan varios cientos (sin armas que los maten)
	var w := new_world("perro_farsez", 6)
	w.god = true
	w.weapons.clear()
	w.skip_to(300.0)
	step_n(w, 60 * 30)
	check(w.e_count >= 300, "a los 5 min hay varios cientos de enemigos a la vez (%d)" % w.e_count)
	check(w.e_count <= w.max_enemies, "nunca se pasa del tope (%d de %d)" % [w.e_count, w.max_enemies])
	# horda: anuncio y más enemigos mientras dura
	var hd: Dictionary = st.get("hordes", {})
	check(not hd.is_empty(), "la fase tiene hordas")
	var h0 := float(hd["from"])
	var calm := spawned_between(h0 - 12.0, 10.0, true)
	var horde := spawned_between(h0, 10.0, false)
	check(horde > calm * 1.5, "durante una horda salen más enemigos (%d frente a %d)" % [horde, calm])
	var hw := new_world()
	hw.god = true
	hw.director.events = []
	var ann := []
	hw.announced.connect(func(t): ann.append(t))
	hw.skip_to(h0 - 0.5)
	step_n(hw, 60)
	check(hw.director.in_horde() and ann.size() == 1, "la horda empieza y se anuncia")
	step_n(hw, int(float(hd["duration"]) * 60))
	check(not hw.director.in_horde(), "la horda se acaba")
	# enjambre: un corro alrededor del jugador
	var sw: Dictionary = st.get("swarms", {})
	check(not sw.is_empty(), "la fase tiene enjambres")
	var ew := new_world()
	ew.god = true
	ew.weapons.clear()
	quiet(ew)
	ew.director.swarms = sw
	ew.director._next_swarm = float(sw["from"])
	ew.skip_to(float(sw["from"]) - 0.1)
	ew.director._next_swarm = float(sw["from"])
	var n0 := ew.e_count
	step_n(ew, 12)
	var ring := 0
	var quad := [0, 0, 0, 0]
	for i in ew.e_count:
		var dv := ew.e_pos[i] - ew.ppos
		if absf(dv.length() - float(sw["radius"])) < 30.0:
			ring += 1
			quad[(1 if dv.x > 0 else 0) + (2 if dv.y > 0 else 0)] += 1
	var want := int(WaveDirector.eval_curve(sw["count"], float(sw["from"])))
	check(ew.e_count - n0 >= want and ring >= want, "el enjambre sale en corro (%d en el anillo, %d esperados)" % [ring, want])
	check(quad.min() > 0, "el enjambre rodea al jugador por los cuatro lados %s" % [quad])


func test_enemy_cap_and_recycling() -> void:
	var w := new_world()
	quiet(w)
	w.weapons.clear()
	w.max_enemies = 60
	for i in 40:
		w.spawn_enemy("troll", Vector2.RIGHT.rotated(i * 0.3) * 120.0)
	for i in 20:
		w.spawn_enemy("troll", Vector2.RIGHT.rotated(i * 0.3) * 600.0)
	var b := w.spawn_enemy("baron_de_los_pactos", Vector2(650, 0))
	check(b == -1 or w.recycled == 1, "con el tope lleno, el jefe recicla a uno lejano")
	w._frame += 1
	var got := 0
	for i in 30:
		if w.spawn_enemy("tertuliano", Vector2(0, 400)) >= 0:
			got += 1
	check(w.e_count == 60, "con el tope lleno no hay más enemigos (%d)" % w.e_count)
	check(got + (1 if b >= 0 else 0) == 20, "solo se reciclan los lejanos (%d reciclados)" % w.recycled)
	var near := 0
	for i in w.e_count:
		if w.ppos.distance_to(w.e_pos[i]) < 200.0:
			near += 1
	check(near == 40, "los cercanos siguen en su sitio")
	# los jefes y los élites no se reciclan
	var v := new_world()
	quiet(v)
	v.max_enemies = 3
	v.spawn_enemy("baron_de_los_pactos", Vector2(600, 0))
	v.spawn_enemy("cacique", Vector2(0, 600), 1.0, true)
	v.spawn_enemy("saca_de_correos", Vector2(-600, 0))
	check(v.spawn_enemy("troll", Vector2(0, 400)) == -1, "jefes, élites y rompibles no se reciclan")
	# en móvil, el tope es el de max_enemies_mobile
	var m := World.new()
	_worlds.append(m)
	m.low_end = true
	m.setup(db, "perro_farsez", str(db.stage_list()[0]["id"]), 1)
	var sc: Dictionary = db.stage_list()[0].get("scaling", {})
	check(m.max_enemies == int(sc.get("max_enemies_mobile", sc.get("max_enemies", World.MAX_ENEMIES))) and m.max_enemies <= w.director.max_enemies(),
		"en móvil el tope de enemigos es menor (%d)" % m.max_enemies)


func test_gem_merge_nearest() -> void:
	var w := new_world()
	quiet(w)
	var maxg := int(db.progression["max_gems"])
	for i in maxg:
		w.drop_gem(Vector2(3000 + (i % 2) * 2000, 3000), 1, 0)
	w.drop_gem(Vector2(5010, 3000), 7, 0)
	var at := 0
	for i in w.g_count:
		if w.g_pos[i].x > 4000 and w.g_val[i] == 8:
			at += 1
	check(w.g_count == maxg and at == 1, "pasado el tope, la papeleta se suma a la más cercana")


## Regresión: con el suelo lleno de papeletas olvidadas lejos (tope alcanzado),
## cada baja junto al jugador seguía sumando sus votos a otra papeleta en vez de
## soltar una nueva: a partir de cierto minuto los enemigos "dejaban de soltar
## XP". Ahora la papeleta más lejana fuera de pantalla se recicla y aparece donde
## cae el enemigo, con sus votos y los nuevos (no se pierde ninguno).
func test_gem_drops_after_cap() -> void:
	var w := new_world()
	quiet(w)
	w.weapons.clear()
	var maxg := int(db.progression["max_gems"])
	for i in maxg:
		w.drop_gem(Vector2(3000 + (i % 20) * 30, 3000 + (i / 20) * 30), 1, 0)
	var xp_type := ""
	for id in db.enemies:
		if int(db.enemies[id]["xp"]) > 0 and not db.enemies[id].get("boss", false) and not db.enemies[id].get("breakable", false):
			xp_type = id
			break
	var ok := 0
	var kills := 60
	for k in kills:
		var at := Vector2(60, 0).rotated(k * 0.7) * (1.0 + (k % 3) * 0.5)
		w.damage_enemy(w.spawn_enemy(xp_type, at), 1e9, "")
		for g in w.g_count:
			if w.g_kind[g] == 0 and w.g_pos[g].distance_to(at) < 4.0:
				ok += 1
				break
		w.e_count = 0
	var total := 0
	var votes := 0
	for g in w.g_count:
		if w.g_kind[g] == 0:
			total += w.g_val[g]
			votes += 1
	check(ok == kills, "con el tope lleno de papeletas lejanas, cada baja suelta su papeleta (%d/%d)" % [ok, kills])
	check(votes == maxg and total == maxg + kills * int(db.enemies[xp_type]["xp"]),
		"reciclar papeletas lejanas no pierde ni crea votos")
	# todas en pantalla (cerca del jugador): se sigue fusionando con la más cercana
	var w2 := new_world()
	quiet(w2)
	for i in maxg:
		w2.drop_gem(Vector2((i % 20) * 8 - 80, (i / 20) * 8 - 60), 1, 0)
	w2.drop_gem(Vector2(-80, -60), 5, 0)
	check(w2.g_count == maxg, "si todas las papeletas están en pantalla, no se crea ninguna más")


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


## Trenes: las vías caen antes de que pase el tren, los vagones crecen con el
## nivel, cada coche arrolla, y al chocar los vagones descarrilan, saltan,
## rebotan y estallan.
func test_trains() -> void:
	var w := still_world("alta_velocidad", [])
	var wp = w.weapons[0]
	wp.s["crash"] = 0.0
	w.step(1.0 / 60.0, Vector2.ZERO)
	check(w.trains.size() == 1, "sale un tren (%d)" % w.trains.size())
	var tr = w.trains[0]
	check(tr.lay > 0.0 and tr.head == 0.0, "primero caen las vías: el tren espera")
	run(w, tr.lay0 * 0.5)
	check(tr.head == 0.0, "a medio tender las vías el tren no ha salido")
	run(w, tr.lay0 * 0.6)
	check(tr.head > 0.0, "con las vías puestas el tren arranca (%.0f px)" % tr.head)
	check(tr.cars == 2, "nivel 1: locomotora y un vagón (%d coches)" % tr.cars)
	var w2 := still_world("alta_velocidad", [])
	for i in 5:
		w2.weapons[0].level_up()
	w2.weapons[0].s["crash"] = 0.0
	w2.step(1.0 / 60.0, Vector2.ZERO)
	check(not w2.trains.is_empty() and w2.trains[0].cars == 5, "al máximo: locomotora y cuatro vagones (%d)" % (w2.trains[0].cars if not w2.trains.is_empty() else 0))
	# un rival parado en la vía recibe un golpe por coche
	var w3 := frozen_world("alta_velocidad", [], 100000.0)
	w3.weapons[0]._cd = 99.0
	var t3 = w3.spawn_train(w3.weapons[0], PackedVector2Array([w3.ppos + Vector2(-400, 60), w3.ppos + Vector2(400, 60)]), 3, 200.0, 10.0, 1.0, 0.0)
	w3.spawn_enemy("tertuliano", w3.ppos + Vector2(0, 60), 100.0)
	w3.etypes[w3.etype_idx["tertuliano"]]["kb_resist"] = 1.0
	w3.type_kb_keep.fill(0.0)
	w3._rebuild_grid()
	run(w3, 3.5)
	var hp0: float = w3.etypes[w3.etype_idx["tertuliano"]]["hp"] * 100.0
	var taken: float = hp0 - w3.e_hp[0]
	check(taken >= 29.0, "cada coche golpea al que está en la vía (%.0f de daño con 3 coches de 10)" % taken)
	check(t3.hits.size() == 3, "un golpe por coche, no más (%d)" % t3.hits.size())
	# choque: dos trenes por vías que se cruzan descarrilan
	var w4 := still_world("alta_velocidad", [Vector2(40, 30), Vector2(-40, -30)])
	w4.weapons[0]._cd = 99.0
	var p := w4.ppos
	w4.spawn_train(w4.weapons[0], PackedVector2Array([p + Vector2(-400, 0), p + Vector2(400, 0)]), 4, 200.0, 10.0, 1.0, 0.0)
	w4.spawn_train(w4.weapons[0], PackedVector2Array([p + Vector2(0, -400), p + Vector2(0, 400)]), 4, 200.0, 10.0, 1.0, 0.0)
	var max_z := 0.0
	var saw_wrecks := 0
	var bounced := false
	var last_vz := 0.0
	for i in 240:
		w4.step(1.0 / 60.0, Vector2.ZERO)
		saw_wrecks = maxi(saw_wrecks, w4.wrecks.size())
		for wr in w4.wrecks:
			max_z = maxf(max_z, wr.z)
		if not w4.wrecks.is_empty():
			var vz: float = w4.wrecks[0].vz
			if last_vz < -70.0 and vz > 0.0:
				bounced = true
			last_vz = vz
	check(w4.crashes >= 1, "dos trenes que se cruzan chocan (%d)" % w4.crashes)
	check(saw_wrecks >= 4, "al chocar los vagones salen despedidos (%d)" % saw_wrecks)
	check(max_z > 10.0, "los vagones saltan (%.0f px de alto)" % max_z)
	check(bounced, "los vagones rebotan al caer")
	check(w4.wrecks.is_empty(), "y al rato estallan todos (%d quedan)" % w4.wrecks.size())
	check(w4.trains.is_empty(), "las vías de los trenes descarrilados desaparecen")
	check(w4.e_hp[0] < 1000.0 and w4.e_hp[1] < 1000.0, "las explosiones dañan a los de alrededor")
	check(w4.weapons[0].live == 0, "el arma no deja trenes vivos colgando (%d)" % w4.weapons[0].live)


## Peor caso de trenes: los dos al máximo, chocando siempre, con el tope de 900 enemigos.
func test_performance_trains() -> void:
	var w := new_world("perro_farsez", 11)
	quiet(w)
	w.god = true
	w.weapons.clear()
	w.add_weapon("caos_ferroviario")
	w.add_weapon("alta_velocidad")
	for i in 5:
		w.weapons[1].level_up()
	for wp in w.weapons:
		wp.s["crash"] = 1.0
	for i in w.max_enemies:
		w.spawn_enemy(["troll", "tertuliano", "cacique"][i % 3], Vector2.RIGHT.rotated(i * 0.7) * (40.0 + i * 0.4), 400.0)
	for i in 240:
		w.step(1.0 / 60.0, Vector2(1, 0))
	var t0 := Time.get_ticks_usec()
	var n := 240
	var most := 0
	for i in n:
		w.step(1.0 / 60.0, Vector2(1, 0))
		most = maxi(most, w.wrecks.size())
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / n
	print("  rendimiento trenes: %.2f ms por tick con %d enemigos, %d trenes, hasta %d vagones descarrilados, %d choques" % [ms, w.e_count, w.trains.size(), most, w.crashes])
	check(w.crashes > 0, "en la prueba de rendimiento hay choques")
	check(ms < 8.0, "trenes chocando con 900 enemigos: menos de 8 ms por tick en escritorio (%.2f)" % ms)


## 500 enemigos amontonados alrededor del jugador con 4 armas: tiempo por tick.
func test_performance() -> void:
	var w := new_world("perro_farsez", 7)
	quiet(w)
	w.god = true
	for id in ["manual_de_resistencia", "alta_velocidad", "maquina_del_fango"]:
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
	# las de "add" suman una cantidad fija por compra (estadísticas que no son %)
	var st2 := db.base_stats("perro_farsez")
	var armor0 := float(st2["armor"])
	var regen0 := float(st2["regen"])
	var amount0 := float(st2["amount"])
	var rev0 := float(st2["revival"])
	var fury0 := float(st2["fury"])
	var dur0 := float(st2["duration"])
	db.apply_meta(st2, {"blindaje": 2, "dietas": 3, "cantidad": 1, "resurreccion": 1, "indignacion": 2, "duracion": 2})
	check(is_equal_approx(st2["armor"], armor0 + 2) and is_equal_approx(st2["regen"], regen0 + 0.3) and is_equal_approx(st2["amount"], amount0 + 1)
		and is_equal_approx(st2["revival"], rev0 + 1) and is_equal_approx(st2["fury"], fury0 + 0.1) and is_equal_approx(st2["duration"], dur0 * 1.1),
		"meta: blindaje +1, regeneración +0,1, proyectiles +1, resurrección +1 e indignación +5 % por compra; duración x1,05 (%s)" % str(st2))
	check(is_equal_approx(db.meta_factor("armor", {"blindaje": 2}), 1.0) and is_equal_approx(db.meta_factor("max_hp", {"vida": 2}), 1.1),
		"meta: las mejoras de suma no multiplican (meta_factor)")
	# compras por encima del tope (guardado viejo o de la nube manipulado) no cuentan
	var st3 := {"max_hp": 100.0, "armor": 0.0}
	db.apply_meta(st3, {"vida": 1000000, "blindaje": 50})
	check(is_equal_approx(st3["max_hp"], 100.0 * db.meta_mult(db.meta_max_level("vida"))) and is_equal_approx(st3["armor"], db.meta_max_level("blindaje")),
		"meta: las compras se cuentan hasta el tope (%s)" % str(st3))
	check(db.meta_spent({"vida": 1000000, "no_existe": 1.0e9, "dano": "x"}) == db.meta_spent({"vida": db.meta_max_level("vida"), "no_existe": db.meta_max_level("no_existe")}),
		"meta: lo gastado se cuenta hasta el tope, sin bucles enormes (%d)" % db.meta_spent({"vida": 1000000}))
	check(db.meta_effect_text(db.meta_upgrade("blindaje"), 2) == "+2" and db.meta_effect_text(db.meta_upgrade("vida"), 2) == "+10 %"
		and db.meta_effect_text(db.meta_upgrade("recuento"), 1) == "+1 re-roll" and db.meta_effect_text(db.meta_upgrade("recuento"), 3) == "+3 re-rolls",
		"meta: textos de efecto de la tienda")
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
	# proporción esperada: peso de las papeletas entre el total (los objetos pesan
	# más con la suerte y la afinidad del personaje: World._table_weight)
	var tw := 0.0
	var vw := 0.0
	for d in db.enemies["saca_de_correos"]["drop_table"]:
		tw += w2._table_weight(d)
		if d.has("votes"):
			vw += w2._table_weight(d)
	check(absf(votes / float(n) - vw / tw) < 0.04, "un %.0f %% son papeletas (%.2f)" % [100.0 * vw / tw, votes / float(n)])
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
	w.add_weapon("cambio_de_opinion")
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
		w2.add_weapon("carta_a_la_ciudadania")
		counts[int(w2.open_chest()["count"])] += 1
	check(counts[1] > 680 and counts[1] < 820 and counts[5] < 90, "la urna sigue los pesos 75/20/5 (%s)" % counts)
	# la urna entrega la fusión disponible (gancho puesto en World.setup)
	var wf := new_world("perro_farsez")
	quiet(wf)
	for i in 10:
		wf.add_weapon("carta_a_la_ciudadania")
	wf.add_weapon("maquina_del_fango")
	var rf := wf.open_chest()
	check(str(rf["items"][0]["type"]) == "evolution" and wf.get_weapon("cinco_dias_de_reflexion") != null
		and wf.get_weapon("carta_a_la_ciudadania") == null, "la urna entrega la fusión disponible la primera")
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

## El tope de la fase (900 en Las calles) lleno, con 4 armas (como test_performance): tiempo por tick.
func test_performance_cap() -> void:
	var w := new_world("perro_farsez", 8)
	quiet(w)
	w.god = true
	for id in ["manual_de_resistencia", "alta_velocidad", "maquina_del_fango"]:
		w.add_weapon(id)
	for i in w.max_enemies:
		w.spawn_enemy(["troll", "tertuliano", "cacique"][i % 3], Vector2.RIGHT.rotated(i * 0.7) * (40.0 + i * 0.4), 200.0)
	var t0 := Time.get_ticks_usec()
	var n := 120
	for i in n:
		w.step(1.0 / 60.0, Vector2(1, 0))
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / n
	print("  rendimiento tope: %.2f ms por tick con %d enemigos" % [ms, w.e_count])
	check(w.e_count >= w.max_enemies * 0.9, "el tope se mantiene lleno (%d)" % w.e_count)
	check(ms < 8.0, "un tick con el tope lleno tarda menos de 8 ms en escritorio (%.2f)" % ms)


## Peor caso: 14 fusiones y ultras de todos los personajes (y comunes) a la vez con 600 enemigos.
func test_performance_evolved() -> void:
	var w := new_world("perro_farsez", 9)
	quiet(w)
	w.god = true
	w.weapons.clear()
	for id in ["caos_ferroviario", "falcon_presidencial", "ganamos_las_elecciones", "caja_b", "la_foto_del_yate",
			"santiago_y_cierra", "sanfermines", "superilla_total", "moratoria_hotelera", "crucero_por_las_rias",
			"obra_social", "toma_de_posesion", "comision_de_investigacion", "marea_violeta"]:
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
	check(ms < 12.0, "un tick con 14 fusiones y 600 enemigos tarda menos de 12 ms en escritorio (%.2f)" % ms)


## Las mecánicas nuevas juntas (láseres, torretas, aliados, agujeros, marcas en
## cadena, rastro, señuelos, barrera...) al máximo con 900 enemigos.
func test_performance_new_mechanics() -> void:
	var w := new_world("fumada_colgau", 13)
	quiet(w)
	w.god = true
	w.weapons.clear()
	for id in ["puertas_giratorias", "motosierra", "ni_si_ni_no", "obra_social", "colmena_del_barrio",
			"comision_de_investigacion", "bendicion_de_neyantahu", "reenviado_muchas_veces", "superilla",
			"cortina_de_humo", "zona_de_bajas_emisiones", "consejo_de_administracion", "cinco_dias_de_reflexion",
			"bulo", "encuesta_de_cocina", "covadonga", "marea_violeta", "superilla_total", "sentada", "yate_de_un_amigo", "prestame_tu_voto"]:
		var wp := w.add_weapon(id)
		for k in 8:
			wp.level_up()
	for i in 900:
		w.spawn_enemy(["troll", "tertuliano", "cacique"][i % 3], Vector2.RIGHT.rotated(i * 0.7) * (40.0 + i * 0.35), 400.0)
	for i in 600:
		w.step(1.0 / 60.0, Vector2(1, 0).rotated(i * 0.01))
	var t0 := Time.get_ticks_usec()
	var n := 180
	for i in n:
		w.step(1.0 / 60.0, Vector2(1, 0).rotated(i * 0.01))
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / n
	print("  rendimiento mecánicas nuevas: %.2f ms por tick con %d enemigos, %d disparos, %d zonas, %d marcas" % [
		ms, w.e_count, w.shots.size(), w.zones.size(), w.marks_active])
	check(w.zones.size() <= World.MAX_ZONES, "las zonas respetan su tope con las mecánicas nuevas")
	check(w.marks_active <= 64, "las marcas en cadena tienen tope (%d)" % w.marks_active)
	check(ms < 12.0, "un tick con 19 armas nuevas al máximo y cientos de enemigos tarda menos de 12 ms (%.2f)" % ms)


# ---------------------------------------------------------------------------
# UI de información (InfoText) y opciones
# ---------------------------------------------------------------------------

func test_info_texts() -> void:
	for ch in db.character_list():
		var cid := str(ch["id"])
		var g := InfoText.arsenal_groups(db, cid)
		check((g["own"] + g["common"]).size() == db.arsenal(cid).size(), "info %s: propias + comunes = arsenal" % cid)
		for id in g["own"]:
			check(str(db.weapons[id].get("owner", "")) == cid, "info %s: %s es propia" % [cid, id])
		check(g["own"] == db.own_weapons(cid) and g["common"] == db.common_weapons(), "info %s: propias y comunes como el motor" % cid)
		check(str(ch["start_weapon"]) in g["own"] + g["common"], "info %s: el arma inicial sale en la lista" % cid)
	for id in db.weapons:
		var d: Dictionary = db.weapons[id]
		check(not InfoText.weapon_stats(d, 1).is_empty(), "info %s: tiene stats que enseñar" % id)
		if InfoText.is_fusion(d):
			check(InfoText.next_level_text(db, d, 1).contains("no sube"), "info %s: una fusión no sube de nivel" % id)
			continue
		var mx := db.weapon_max_level(id)
		if mx > 1:
			check(InfoText.next_level_text(db, d, 1).contains(str(d["levels"][0].get("desc", ""))), "info %s: siguiente nivel = desc del nivel 2" % id)
		check(InfoText.next_level_text(db, d, mx).begins_with("Nivel máximo"), "info %s: al máximo lo dice" % id)
	# los valores coinciden con los del motor (Weapon.recompute + estadísticas)
	var w := new_world()
	var wp := w.weapons[0]
	wp.level_up()
	wp.level_up()
	var vals := InfoText.weapon_values(wp.def, wp.level)
	for k in wp.s:
		check(is_equal_approx(float(vals.get(k, -1)), float(wp.s[k])), "info: %s igual que el motor" % k)
	w.stats["might"] = 2.0
	var eff := InfoText.weapon_stats(wp.def, wp.level, w.stats)
	check(eff[0][0] == "Daño" and eff[0][1] == str(int(round(wp.damage(w)))), "info: daño efectivo = Weapon.damage (%s)" % str(eff[0]))
	# tolera armas comunes marcadas de otras formas
	check(InfoText.is_common({"owner": ""}) and InfoText.is_common({"common": true, "owner": "x"}) and InfoText.is_common({"pool": "common"}), "info: comunes sin owner o marcadas")
	check(not InfoText.is_common({"owner": "perro_farsez"}), "info: con owner no es común")
	# pasivas
	for pid in db.passives:
		check(InfoText.passive_effect(db, pid, 1) != "", "info: la pasiva %s dice qué da" % pid)


func test_info_fusions() -> void:
	var recipes := InfoText.fusion_recipes(db)
	var n := 0
	for id in db.weapons:
		if not db.weapons[id].get("evolution", {}).is_empty():
			n += 1
	check(recipes.size() == n, "info: una receta por arma con fusión (%d/%d)" % [recipes.size(), n])
	for r in recipes:
		check(db.weapons[r["into"]].get("evolved", false), "info: %s es una fusión" % r["into"])
		var req := InfoText.recipe_requirement(db, r)
		check(req.contains(str(db.weapons[r["from"]]["name"])), "info: el requisito de %s nombra el arma base" % r["into"])
		if r["with"] != "":
			check(req.contains(str(db.weapons[r["with"]]["name"])), "info: el requisito de %s nombra la compañera" % r["into"])
		for id in [r["from"], r["with"], r["into"]]:
			if id != "":
				check(InfoText.weapon_fusion_lines(db, id).any(func(l): return str(l).contains(str(db.weapons[r["into"]]["name"])) or str(l).contains("Sale de")),
					"info: %s sabe que entra en %s" % [id, r["into"]])
		if r["passive"] != "":
			check(not InfoText.passive_fusion_lines(db, r["passive"]).is_empty(), "info: la pasiva %s sabe su fusión" % r["passive"])
	var ultras := InfoText.ultra_recipes(db)
	var nu := 0
	for id in db.weapons:
		if db.weapons[id].get("ultra", false):
			nu += 1
	check(ultras.size() == nu, "info: todas las ultras en la guía")
	for u in ultras:
		check(u["needs"] == db.own_weapons(u["owner"]), "info: la ultra %s cuenta solo las armas específicas" % u["id"])
		check(u["requires"] == db.ultra_requires(u["owner"]), "info: la ultra %s pide las mismas armas que el motor" % u["id"])
		check(InfoText.ultra_requirement(db, u).contains(str(u["requires"])), "info: el requisito de la ultra dice cuántas armas")
		for cid in db.common_weapons():
			check(not InfoText.weapon_fusion_lines(db, cid).any(func(l): return str(l).contains(str(db.weapons[u["id"]]["name"]))), "info: la común %s no cuenta para la ultra %s" % [cid, u["id"]])


func test_ground_item_at() -> void:
	var w := new_world()
	quiet(w)
	var p := w.ppos + Vector2(200, 0)
	w.drop_pickup("tortilla", p)
	var it := InfoText.ground_item_at(w, p + Vector2(3, 2), 7.0)
	check(str(it.get("name", "")) == str(db.pickups["tortilla"]["name"]), "suelo: la tortilla bajo el puntero")
	check(str(it.get("description", "")) != "", "suelo: con su efecto")
	check(InfoText.ground_item_at(w, p + Vector2(40, 0), 7.0).is_empty(), "suelo: lejos no hay nada")
	var br := ""
	for id in db.enemies:
		if db.enemies[id].get("breakable", false):
			br = id
	if br != "":
		var q := w.ppos + Vector2(-200, 50)
		w.spawn_enemy(br, q)
		var it2 := InfoText.ground_item_at(w, q + Vector2(4, 0), 7.0)
		check(str(it2.get("name", "")) == str(db.enemies[br]["name"]), "suelo: la saca rompible también tiene ficha")
	# las papeletas (votos) no tienen ficha
	w.drop_gem(w.ppos + Vector2(0, 150), 5, 0)
	check(InfoText.ground_item_at(w, w.ppos + Vector2(0, 150), 7.0).is_empty(), "suelo: las papeletas no sacan ficha")


# ---------------------------------------------------------------------------
# Meta-progresión: tienda, comisiones, subida tras jefe y mapas
# ---------------------------------------------------------------------------

func test_meta_data() -> void:
	var ups: Array = db.meta_upgrades()
	check(ups.size() >= 8 and ups.size() <= 24, "meta: entre 8 y 24 mejoras permanentes (%d)" % ups.size())
	for u in ups:
		check(db.stats.has(str(u.get("stat", ""))) or str(u.get("effect", "")) in GameData.META_EFFECTS,
			"meta: la mejora %s sube una estadística que existe (o es un efecto conocido)" % u["id"])
		check(db.meta_groups().any(func(g): return str(g["id"]) == str(u.get("group", ""))), "meta: la mejora %s está en un grupo de la tienda" % u["id"])
		check(db.meta_icon(u) != "" and ResourceLoader.exists(db.meta_icon(u)), "meta: la mejora %s tiene icono" % u["id"])
	# una mejora por cada estadística del personaje (salvo las que no tienen sentido)
	for k in db.stats:
		check(ups.any(func(u): return str(u.get("stat", "")) == k), "meta: la estadística %s tiene mejora en la tienda" % k)
	check(ups.filter(func(u): return str(u.get("effect", "")) == "rerolls").size() == 1, "meta: hay una mejora de re-rolls")
	var grouped := 0
	for g in db.meta_groups():
		grouped += db.meta_upgrades_in(str(g["id"])).size()
	check(grouped == ups.size(), "meta: los grupos de la tienda cubren todas las mejoras (%d de %d)" % [grouped, ups.size()])
	check(db.meta_price(0) == 1 and db.meta_price(1) == 2 and db.meta_price(2) == 4 and db.meta_price(3) == 8 and db.meta_price(6) == 64,
		"meta: el precio empieza en 1 y se duplica (1, 2, 4, 8... 64)")
	check(is_equal_approx(db.meta_mult(0), 1.0) and is_equal_approx(db.meta_mult(1), 1.05) and is_equal_approx(db.meta_mult(4), 1.2),
		"meta: +5 % por compra (x1,05 con una, x1,2 con cuatro)")
	var st := {"max_hp": 100.0, "cooldown": 1.0, "might": 1.0}
	db.apply_meta(st, {"vida": 2, "cadencia": 1})
	check(is_equal_approx(st["max_hp"], 110.0) and is_equal_approx(st["cooldown"], 1.0 / 1.05) and is_equal_approx(st["might"], 1.0),
		"meta: apply_meta multiplica la vida (x1,1) y divide la recarga (/1,05) (%s)" % str(st))
	# las de "add" suman una cantidad fija por compra (estadísticas que no son %)
	var st2 := db.base_stats("perro_farsez")
	var armor0 := float(st2["armor"])
	var regen0 := float(st2["regen"])
	var amount0 := float(st2["amount"])
	var rev0 := float(st2["revival"])
	var fury0 := float(st2["fury"])
	var dur0 := float(st2["duration"])
	db.apply_meta(st2, {"blindaje": 2, "dietas": 3, "cantidad": 1, "resurreccion": 1, "indignacion": 2, "duracion": 2})
	check(is_equal_approx(st2["armor"], armor0 + 2) and is_equal_approx(st2["regen"], regen0 + 0.3) and is_equal_approx(st2["amount"], amount0 + 1)
		and is_equal_approx(st2["revival"], rev0 + 1) and is_equal_approx(st2["fury"], fury0 + 0.1) and is_equal_approx(st2["duration"], dur0 * 1.1),
		"meta: blindaje +1, regeneración +0,1, proyectiles +1, resurrección +1 e indignación +5 % por compra; duración x1,05 (%s)" % str(st2))
	check(is_equal_approx(db.meta_factor("armor", {"blindaje": 2}), 1.0) and is_equal_approx(db.meta_factor("max_hp", {"vida": 2}), 1.1),
		"meta: las mejoras de suma no multiplican (meta_factor)")
	# compras por encima del tope (guardado viejo o de la nube manipulado) no cuentan
	var st3 := {"max_hp": 100.0, "armor": 0.0}
	db.apply_meta(st3, {"vida": 1000000, "blindaje": 50})
	check(is_equal_approx(st3["max_hp"], 100.0 * db.meta_mult(db.meta_max_level("vida"))) and is_equal_approx(st3["armor"], db.meta_max_level("blindaje")),
		"meta: las compras se cuentan hasta el tope (%s)" % str(st3))
	check(db.meta_spent({"vida": 1000000, "no_existe": 1.0e9, "dano": "x"}) == db.meta_spent({"vida": db.meta_max_level("vida"), "no_existe": db.meta_max_level("no_existe")}),
		"meta: lo gastado se cuenta hasta el tope, sin bucles enormes (%d)" % db.meta_spent({"vida": 1000000}))
	check(db.meta_effect_text(db.meta_upgrade("blindaje"), 2) == "+2" and db.meta_effect_text(db.meta_upgrade("vida"), 2) == "+10 %"
		and db.meta_effect_text(db.meta_upgrade("recuento"), 1) == "+1 re-roll" and db.meta_effect_text(db.meta_upgrade("recuento"), 3) == "+3 re-rolls",
		"meta: textos de efecto de la tienda")
	var bad := GameData.new()
	bad.stats = db.stats
	bad.stages = db.stages
	bad.pickups = db.pickups
	bad.meta = {"price_base": 0, "price_factor": 2, "bonus": 0.25,
		"upgrades": [{"id": "a", "stat": "nada", "name": "A", "description": ""}, {"id": "a", "stat": "might", "name": "A", "description": ""},
			{"id": "b", "effect": "magia", "name": "B", "description": ""}, {"id": "c", "stat": "armor", "add": -1, "name": "C", "description": ""}],
		"boss_spike": {"vida": 2}}
	bad._validate_meta()
	check(bad.errors.size() >= 6, "meta: la validación detecta precio, estadística, id repetido, efecto, suma negativa y clave de subida erróneos (%d)" % bad.errors.size())


func test_meta_store() -> void:
	var path := "user://progreso_test.cfg"
	DirAccess.remove_absolute(path)
	var m: Node = load("res://scripts/core/meta.gd").new()
	m.db = db
	m.achievements_on = false  # sin logros: comisiones exactas
	m.path = path
	m.load_file()
	check(m.commissions == 0 and m.levels.is_empty() and m.won.is_empty(), "tienda: sin archivo, todo a cero")
	check(not m.buy("vida"), "tienda: sin comisiones no se compra")
	m.add_commissions(1)
	check(m.price("vida") == 1 and m.buy("vida") and m.level("vida") == 1 and m.commissions == 0, "tienda: la primera compra cuesta 1")
	check(m.price("vida") == 2 and not m.buy("vida"), "tienda: la segunda cuesta 2 (no llega)")
	m.add_commissions(7)
	check(m.buy("vida") and m.price("vida") == 4 and m.buy("vida") and m.commissions == 1, "tienda: 2 y luego 4 (queda 1)")
	check(m.buy("dano") and m.commissions == 0 and m.spent() == 8, "tienda: lo gastado suma 1+2+4+1 = 8 (%d)" % m.spent())
	check(not m.buy("no_existe"), "tienda: una mejora desconocida no se compra")
	var n: Node = load("res://scripts/core/meta.gd").new()
	n.db = db
	n.achievements_on = false  # sin logros: comisiones exactas
	n.path = path
	n.load_file()
	check(n.level("vida") == 3 and n.level("dano") == 1 and n.commissions == 0 and n.earned_total == 8, "tienda: las compras se guardan y se leen")
	check(n.refund_all() == 8 and n.commissions == 8 and n.levels.is_empty(), "tienda: reembolsar devuelve las 8 y deja todo a cero")
	n.add_commissions(10000)
	var mx: int = db.meta_max_level("vida")
	for i in mx + 2:
		n.buy("vida")
	check(n.level("vida") == mx and n.price("vida") == -1 and not n.can_buy("vida"), "tienda: no pasa del máximo (%d)" % mx)
	# partidas: comisiones y mapas
	var first := str(db.stage_list()[0]["id"])
	var second := str(db.stage_list()[1]["id"])
	var third := str(db.stage_list()[2]["id"])
	var c0: int = n.commissions
	check(n.record_run({"stage": first, "victory": false, "commissions": 2}).is_empty() and n.commissions == c0 + 2,
		"partida perdida: se quedan las comisiones y no abre nada")
	check(not n.is_unlocked(second) and n.is_unlocked(first), "mapas: el 2 está cerrado hasta ganar el 1")
	var opened: Array = n.record_run({"stage": first, "victory": true, "commissions": 3})
	check(opened == [second] and n.is_unlocked(second) and not n.is_unlocked(third) and n.commissions == c0 + 5,
		"mapas: ganar el 1 abre el 2 (y solo el 2) y suma comisiones (%s)" % str(opened))
	check(n.record_run({"stage": first, "victory": true}).is_empty() and n.won[first] == 2, "mapas: volver a ganar no abre nada más")
	check(n.record_run({"stage": second, "victory": true}) == [third], "mapas: ganar el 2 abre el 3")
	var o: Node = load("res://scripts/core/meta.gd").new()
	o.db = db
	o.achievements_on = false  # sin logros: comisiones exactas
	o.path = path
	o.load_file()
	check(o.is_unlocked(third) and o.has_won(second) and o.commissions == n.commissions and o.runs == 4, "mapas: las victorias se guardan")
	o.dev_unlock_all = false
	o.reset_all()
	check(not o.is_unlocked(second) and o.commissions == 0, "progreso: borrar lo deja como nuevo")
	o.dev_unlock_all = true
	check(o.is_unlocked(third), "mapas: el atajo --unlock abre todos")
	o.free()
	n.free()
	m.free()
	DirAccess.remove_absolute(path)


func test_meta_applies_to_world() -> void:
	var plain := new_world("perro_farsez", 3)
	var w := World.new()
	_worlds.append(w)
	w.setup(db, "perro_farsez", str(db.stage_list()[0]["id"]), 3, {"vida": 1, "dano": 2, "cadencia": 1, "velocidad": 4, "suerte": 2, "regeneracion": 1})
	check(is_equal_approx(float(w.stats["max_hp"]), float(plain.stats["max_hp"]) * 1.05) and is_equal_approx(w.hp, float(w.stats["max_hp"])),
		"meta en partida: +5 % de vida máxima y empiezas con ella llena")
	check(is_equal_approx(float(w.stats["might"]), float(plain.stats["might"]) * 1.1), "meta en partida: +10 % de daño con dos compras")
	check(is_equal_approx(float(w.stats["cooldown"]), float(plain.stats["cooldown"]) / 1.05), "meta en partida: recarga /1,05")
	check(is_equal_approx(float(w.stats["move_speed"]), float(plain.stats["move_speed"]) * 1.2), "meta en partida: x1,2 de velocidad con cuatro compras")
	check(is_equal_approx(float(w.stats["luck"]), float(plain.stats["luck"]) * 1.1), "meta en partida: suerte x1,1 sobre la del candidato")
	var wp: Weapon = w.weapons[0]
	check(is_equal_approx(wp.damage(w), plain.weapons[0].damage(plain) * 1.1), "meta en partida: las armas pegan un 10 % más")
	# las pasivas se suman antes y la mejora multiplica el total
	w.add_passive("escolta")
	var hp_after := float(w.stats["max_hp"])
	check(hp_after >= float(plain.stats["max_hp"]) * 1.05, "meta en partida: se mantiene al coger pasivas")
	# recuperación: cura un 5 % más
	w.hp = 10.0
	w.heal(20.0)
	check(is_equal_approx(w.hp, 31.0), "meta en partida: recuperación x1,05 en las curas (%.1f)" % w.hp)


func test_maps_data() -> void:
	var list: Array = db.stage_list()
	check(list.size() >= 3, "mapas: hay al menos 3 (%d)" % list.size())
	check(str(list[0].get("unlock", "")) == "", "mapas: el primero está abierto desde el principio")
	for i in range(1, list.size()):
		var a: Dictionary = list[i - 1]
		var b: Dictionary = list[i]
		check(str(b.get("unlock", "")) == str(a["id"]), "mapas: %s se abre ganando %s" % [b["id"], a["id"]])
		check(is_equal_approx(float(b.get("enemy_hp_mult", 1)), 2.0 * float(a.get("enemy_hp_mult", 1))),
			"mapas: %s tiene el doble de vida de enemigos que %s" % [b["id"], a["id"]])
		check(int(b.get("boss_commissions", 0)) == 4 * int(a.get("boss_commissions", 0)),
			"mapas: los jefes de %s sueltan 4 veces más comisiones que los de %s" % [b["id"], a["id"]])
		check(str(b["ground"]) != str(a["ground"]), "mapas: %s tiene su propio suelo" % b["id"])
	check(int(list[0].get("boss_commissions", 0)) == 1, "mapas: en el primero cada jefe suelta 1 comisión")
	for s in list:
		var bosses := 0
		for ev in s.get("events", []):
			if db.enemies[str(ev["enemy"])].get("boss", false):
				bosses += int(ev.get("count", 1))
		check(bosses >= 2, "mapas: %s tiene jefes (%d)" % [s["id"], bosses])
	check(db.stage_unlocked(str(list[1]["id"]), {str(list[0]["id"]): 1}) and not db.stage_unlocked(str(list[1]["id"]), {}),
		"mapas: stage_unlocked mira las victorias del anterior")


func test_map_hp_mult() -> void:
	var list: Array = db.stage_list()
	var mults: Array = []
	for s in list:
		var w := World.new()
		_worlds.append(w)
		w.setup(db, "perro_farsez", str(s["id"]), 5)
		quiet(w)
		var i := w.spawn_enemy("troll", Vector2(100, 0), w.director.hp_mult())
		mults.append(w.e_hp[i])
	check(is_equal_approx(mults[1], mults[0] * 2.0) and is_equal_approx(mults[2], mults[0] * 4.0),
		"mapas: el mismo enemigo sale con x2 y x4 de vida en los mapas 2 y 3 (%s)" % str(mults))


func test_boss_commission_and_spike() -> void:
	var list: Array = db.stage_list()
	var spike: Dictionary = db.meta.get("boss_spike", {})
	check(float(spike.get("hp", 1)) >= 1.2 and float(spike.get("damage", 1)) > 1.0 and float(spike.get("density", 1)) > 1.0,
		"subida tras jefe: notable en vida, daño y densidad (%s)" % str(spike))
	var got: Array = []
	for s in list:
		var w := World.new()
		_worlds.append(w)
		w.setup(db, "perro_farsez", str(s["id"]), 9)
		quiet(w)
		w.god = true
		var hp0: float = w.director.hp_mult()
		var dm0: float = w.director.damage_mult()
		var de0: float = w.director.density()
		var announced: Array = []
		w.announced.connect(func(t): announced.append(t))
		var boss := ""
		for ev in s.get("events", []):
			if db.enemies[str(ev["enemy"])].get("boss", false):
				boss = str(ev["enemy"])
				break
		var i := w.spawn_enemy(boss, Vector2(200, 0))
		w.damage_enemy(i, 1e9, "")
		var k: int = w.ptype_kind["comision"]
		var floor_val := 0
		for g in w.g_count:
			if w.g_kind[g] == k:
				floor_val += w.g_val[g]
		check(w.boss_kills == 1 and floor_val == int(s.get("boss_commissions", 0)),
			"jefe en %s: suelta una saca con %d comisiones (%d)" % [s["id"], int(s.get("boss_commissions", 0)), floor_val])
		check(is_equal_approx(w.director.hp_mult(), hp0 * float(spike["hp"])) and is_equal_approx(w.director.damage_mult(), dm0 * float(spike["damage"]))
			and is_equal_approx(w.director.density(), de0 * float(spike["density"])),
			"jefe en %s: la vida, el daño y la densidad suben de golpe" % s["id"])
		check(not announced.is_empty(), "jefe en %s: se anuncia la subida" % s["id"])
		# recogerla: el jugador va hasta la saca
		for t in 360:
			var to := Vector2.ZERO
			for g in w.g_count:
				if w.g_kind[g] == k:
					to = (w.g_pos[g] - w.ppos).normalized()
			w.step(1.0 / 60.0, to)
		got.append(w.commissions)
		# un segundo jefe: la subida se acumula
		var j := w.spawn_enemy(boss, w.ppos + Vector2(200, 0))
		w.damage_enemy(j, 1e9, "")
		check(w.boss_kills == 2 and is_equal_approx(w.director.spike_mult("hp"), pow(float(spike["hp"]), 2)),
			"jefe en %s: con dos jefes la subida se acumula (hp^2)" % s["id"])
		check(w.result()["commissions"] == w.commissions and w.result()["boss_kills"] == 2, "jefe en %s: el resultado lleva comisiones y jefes" % s["id"])
	check(got == [1, 4, 16], "comisiones recogidas por jefe en los 3 mapas: 1, 4 y 16 (%s)" % str(got))


func test_victory_sweeps_commissions() -> void:
	var w := new_world("perro_farsez", 4)
	quiet(w)
	w.god = true
	w.drop_gem(w.ppos + Vector2(300, 0), 3, w.ptype_kind["comision"])
	w.skip_to(w.duration - 0.05)
	for t in 10:
		w.step(1.0 / 60.0, Vector2.ZERO)
	check(w.victory and w.commissions == 3, "victoria: las comisiones del suelo se recogen solas (%d)" % w.commissions)
	var d := new_world("perro_farsez", 4)
	quiet(d)
	d.drop_gem(d.ppos + Vector2(300, 0), 3, d.ptype_kind["comision"])
	d.stats["revival"] = 0.0  # Perro cae de pie una vez: aquí no
	d.hp = -1000.0
	d.step(1.0 / 60.0, Vector2.ZERO)
	check(d.over and not d.victory and d.commissions == 0, "derrota: las que no recogiste se pierden")


## Fichas con todo lo de las tres ramas: cada objeto del suelo (comisión y los
## de sinergias) tiene ficha, cada pasiva dice qué da, y el total que enseña
## la ficha cuenta las mejoras de la tienda (que multiplican después).
func test_info_after_merge() -> void:
	var w := new_world("almendro_trunez_frijol", 21)
	quiet(w)
	var n := 0
	for pid in db.pickups:
		var q := w.ppos + Vector2(-200 + 40 * n, 120)
		n += 1
		w.drop_gem(q, 1, w.ptype_kind[pid])
		var it := InfoText.ground_item_at(w, q, 5.0)
		check(str(it.get("name", "")) == str(db.pickups[pid]["name"]) and str(it.get("description", "")) != "", "ficha del suelo: %s" % pid)
	for pid in db.passives:
		var rows := InfoText.passive_stat_diff(db, pid, 0, 1, w.stats)
		check(not rows.is_empty() and rows.all(func(r): return str(r[2]) != "" and str(r[4]) != ""), "ficha de subida: la pasiva %s dice qué da" % pid)
	var m := World.new()
	_worlds.append(m)
	m.setup(db, "almendro_trunez_frijol", str(db.stage_list()[0]["id"]), 21, {"vida": 2})
	var hp_id := ""
	for pid in db.passives:
		if db.passives[pid].get("per_level", {}).has("max_hp"):
			hp_id = pid
			break
	if hp_id != "":
		var ctx := InfoText.build_context(m)
		var r: Array = InfoText.passive_stat_diff(db, hp_id, 0, 1, ctx["stats"], ctx["meta"])[0]
		var before := float(m.stats["max_hp"])
		m.add_passive(hp_id)
		check(r[4] == db.format_stat("max_hp", float(m.stats["max_hp"])), "ficha de subida: el total con tienda cuadra con la partida (%s y %s, antes %s)" % [r[4], db.format_stat("max_hp", float(m.stats["max_hp"])), db.format_stat("max_hp", before)])


## Ficha de las opciones de subida de nivel: qué cambia y qué falta para las fusiones.
func test_choice_info() -> void:
	# cada subida de nivel de cada arma enseña algo que cambia (antes » después)
	for id in db.weapons:
		var d: Dictionary = db.weapons[id]
		if InfoText.is_fusion(d):
			continue
		for lv in range(2, db.weapon_max_level(id) + 1):
			var diff := InfoText.weapon_stat_diff(d, lv - 1, d, lv)
			check(diff.any(func(r): return r[1] != r[2] and r[2] != ""), "opción %s Nv %d: se ve qué cambia" % [id, lv])
		var fresh := InfoText.weapon_stat_diff({}, 0, d, 1)
		check(not fresh.is_empty() and fresh.all(func(r): return r[1] == ""), "opción %s nueva: stats sin «antes»" % id)
	for pid in db.passives:
		var pd := InfoText.passive_stat_diff(db, pid, 1, 2, {})
		check(not pd.is_empty() and pd.all(func(r): return r[1] != r[2]), "opción pasiva %s: dice cuánto más da" % pid)
	# una receta con compañera: lo que tienes y lo que falta
	var rec: Dictionary = {}
	for r in InfoText.fusion_recipes(db):
		if r["with"] != "" and r["owner"] != "":
			rec = r
			break
	check(not rec.is_empty(), "opción: hay alguna fusión con compañera")
	if rec.is_empty():
		return
	var w := new_world(rec["owner"])
	quiet(w)
	w.weapons.clear()
	var mx := db.weapon_max_level(rec["from"])
	var wp := w.add_weapon(rec["from"])
	while wp.level < mx - 1:
		w.add_weapon(rec["from"])
	var ctx := InfoText.build_context(w)
	check(int(ctx["weapons"].get(rec["from"], 0)) == mx - 1, "opción: el contexto sabe tus armas y niveles")
	var prog := InfoText.fusion_progress(db, "weapon", rec["from"], mx, ctx)
	var it: Array = prog.filter(func(x): return x["into"] == rec["into"])
	check(it.size() == 1, "opción %s: sale su fusión %s" % [rec["from"], rec["into"]])
	if it.size() == 1:
		check(it[0]["parts"][0][1], "opción: con esta subida el arma base queda al máximo")
		check(not it[0]["parts"][1][1] and not it[0]["ready"], "opción: falta la compañera %s" % rec["with"])
	# a un nivel menos aún le falta subirla
	var prog2 := InfoText.fusion_progress(db, "weapon", rec["from"], mx - 1, ctx)
	check(prog2.any(func(x): return x["into"] == rec["into"] and not x["parts"][0][1] and str(x["parts"][0][0]).contains("Nv")), "opción: dice a qué nivel va el arma base")
	# la compañera nueva: la fusión ya tiene sus dos partes si la base está al máximo
	w.add_weapon(rec["from"])
	var prog3 := InfoText.fusion_progress(db, "weapon", rec["with"], 1, InfoText.build_context(w))
	var it3: Array = prog3.filter(func(x): return x["into"] == rec["into"])
	check(it3.size() == 1 and (it3[0]["ready"] or rec["passive"] != ""), "opción: con la compañera la fusión queda lista")
	# la ultra: cuenta las armas específicas al máximo
	var ul: Array = prog.filter(func(x): return x["ultra"])
	if rec["from"] in db.own_weapons(rec["owner"]):
		check(ul.size() == 1 and str(ul[0]["parts"][0][0]).contains("/%d" % db.ultra_requires(rec["owner"])), "opción: dice cuántas armas pide la ultra")
	# las comunes no cuentan para la ultra
	for cid in db.common_weapons():
		check(not InfoText.fusion_progress(db, "weapon", cid, 1, ctx).any(func(x): return x["ultra"]), "opción: la común %s no cuenta para la ultra" % cid)
	# la fusión que ya llevas no vuelve a salir
	var ctx2 := InfoText.build_context(w)
	ctx2["weapons"][rec["into"]] = 1
	check(not InfoText.fusion_progress(db, "weapon", rec["with"], 1, ctx2).any(func(x): return x["into"] == rec["into"]), "opción: una fusión hecha no sale")
	# pasivas que piden fusión
	for r in InfoText.fusion_recipes(db):
		if r["passive"] != "":
			var pp := InfoText.fusion_progress(db, "passive", r["passive"], 1, {"character": str(db.weapons[r["into"]].get("owner", ""))})
			check(pp.any(func(x): return x["into"] == r["into"] and not x["ready"]), "opción: la pasiva %s sabe que es para %s" % [r["passive"], r["into"]])
	# cada opción real de una partida tiene con qué hacer su ficha
	for c in w.build_choices():
		var t := str(c["type"])
		if t in ["weapon", "evolution", "ultra"]:
			check(db.weapons.has(str(c["id"])), "opción: el arma %s existe" % c["id"])
		elif t == "passive":
			check(db.passives.has(str(c["id"])), "opción: la pasiva %s existe" % c["id"])


func test_settings_file() -> void:
	var path := "user://ajustes_test.cfg"
	DirAccess.remove_absolute(path)
	var a: Node = load("res://scripts/core/settings.gd").new()
	a.path = path
	a.load_file()
	check(a.damage_numbers == a.NUMBERS_NORMAL and a.transitions == 0, "opciones: valores por defecto sin archivo")
	a.set_damage_numbers(a.NUMBERS_BIG)
	a.set_transitions(2)
	var fusion := ""
	for id in db.weapons:
		if db.weapons[id].get("evolved", false):
			fusion = id
			break
	check(a.discover_from([db.weapons[fusion], db.weapons[db.characters["perro_farsez"]["start_weapon"]]]), "opciones: apunta una fusión nueva")
	check(not a.discover_from([db.weapons[fusion]]), "opciones: la misma no cuenta dos veces")
	var b: Node = load("res://scripts/core/settings.gd").new()
	b.path = path
	b.load_file()
	check(b.damage_numbers == b.NUMBERS_BIG and b.transitions == 2, "opciones: se guardan y se leen")
	check(b.is_discovered(fusion) and b.discovered.size() == 1, "opciones: solo fusiones en la guía (%s)" % str(b.discovered))
	check(b.volumes["Musica"] == b.VOLUME_DEFAULT and b.volumes["Efectos"] == b.VOLUME_DEFAULT, "opciones: volumen por defecto")
	b.set_volume("Musica", 0)
	b.set_volume("Efectos", 99)
	b.set_volume("Nada", 1)
	var c: Node = load("res://scripts/core/settings.gd").new()
	c.path = path
	c.load_file()
	check(c.volumes["Musica"] == 0 and c.volumes["Efectos"] == c.VOLUMES.size() - 1 and not c.volumes.has("Nada"), "opciones: el volumen se guarda y se acota")
	c.free()
	a.free()
	b.free()
	DirAccess.remove_absolute(path)


## Todo lo que nombra data/audio.json existe; cada efecto que usa el código está
## definido; los créditos citan cada archivo.
func test_audio_data() -> void:
	var cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/audio.json"))
	check(cfg is Dictionary, "audio: audio.json se lee")
	if not cfg is Dictionary:
		return
	var credits := FileAccess.get_file_as_string("res://assets/audio/CREDITS.md")
	for kind in ["music", "sfx"]:
		for id in cfg[kind]:
			var f := str(cfg[kind][id]["file"])
			check(ResourceLoader.exists(f), "audio: existe %s" % f)
			check(credits.contains(f.get_file()), "audio: %s está en CREDITS.md" % f.get_file())
	for id in cfg["screens"].values() + cfg["stages"].values() + [cfg["boss"]]:
		check(cfg["music"].has(id), "audio: la pista %s existe" % id)
	for st in db.stages:
		check(cfg["stages"].has(st) or cfg["stages"].has("default"), "audio: la fase %s tiene música" % st)
	# los ids que usa el código (Audio.sfx("...")) están en audio.json
	var used := {}
	var re := RegEx.create_from_string("sfx[(]\"([a-z_]+)\"")
	for dir in ["res://scripts/ui/", "res://scripts/ui/screens/", "res://scripts/core/"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				for m in re.search_all(FileAccess.get_file_as_string(dir + f)):
					used[m.get_string(1)] = true
	check(used.size() >= 10, "audio: se encuentran los usos de sfx() (%d)" % used.size())
	for id in used:
		check(cfg["sfx"].has(id), "audio: el efecto %s está definido" % id)


## Tope de copias, tiempo mínimo, grupos con prioridad, autoplay y buses.
func test_audio_limits() -> void:
	var a: Node = load("res://scripts/core/audio.gd").new()
	get_root().add_child(a)
	a.unlocked = false
	check(not a.sfx("golpe"), "audio: nada suena antes de la primera pulsación")
	a.music("himno")
	check(a.music_id == "himno" and not a._players[0].playing and not a._players[1].playing, "audio: la música espera a la pulsación")
	a.unlocked = true
	check(a.sfx("golpe"), "audio: suena un golpe")
	check(not a.sfx("golpe"), "audio: el segundo golpe en el mismo instante se frena (cooldown)")
	check(not a.sfx("no_existe"), "audio: un efecto desconocido no suena")
	# grupo "ui": el de prioridad mayor entra, el de menor no
	check(a.sfx("ui_foco"), "audio: foco de botón")
	check(not a.sfx("ui_foco") and a._groups["ui"]["prio"] == 0, "audio: foco repetido frenado")
	check(a.sfx("ui_abrir"), "audio: abrir ventana pisa al foco (prioridad mayor)")
	check(not a.sfx("ui_pulsar"), "audio: pulsar no pisa a abrir (prioridad menor)")
	# tope de copias: con todas sonando no hay hueco
	a._last.erase("baja")
	a.sfx("baja")
	var pool: Array = a._pools["baja"]
	check(pool.size() == int(a.cfg["sfx"]["baja"]["voices"]), "audio: tantas copias como voices")
	for p in pool:
		p.play()
	a._last.erase("baja")
	var all_busy := true
	for p in pool:
		all_busy = all_busy and p.playing
	if all_busy:
		check(not a.sfx("baja"), "audio: sin copias libres no suena")
	for p in pool:
		p.stop()
	# buses: añadidos al final, detrás de Master, y enviando a Master
	check(AudioServer.get_bus_name(0) == "Master", "audio: Master sigue siendo el bus 0")
	for bus in a.BUSES:
		var bi := AudioServer.get_bus_index(bus)
		check(bi > 0 and AudioServer.get_bus_send(bi) == "Master", "audio: el bus %s existe y envía a Master" % bus)
	# en web (modo sample) add_bus() desordena los buses del lado JS y deja TODO el
	# audio en silencio (ver _ensure_buses): el autoload no debe usarlo
	var src := FileAccess.get_file_as_string("res://scripts/core/audio.gd")
	check(not src.contains("AudioServer.add_bus("), "audio: no usa AudioServer.add_bus() (silencia el audio en web)")
	a.set_bus_volume("Musica", 0.0)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Musica")), "audio: volumen 0 silencia el bus")
	a.set_bus_volume("Musica", 1.0)
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Musica")), "audio: volumen 1 lo activa")
	a.music("")
	check(a.music_id == "", "audio: music(\"\") para la música")
	a.queue_free()


## El mundo apunta golpes, bajas, votos, objetos, daño y jefes sin señales.
func test_world_sound_counters() -> void:
	var w := World.new()
	w.setup(db, "perro_farsez", str(db.stage_list()[0]["id"]), 7)
	var enemy := ""
	var boss := ""
	for id in db.enemies:
		var e: Dictionary = db.enemies[id]
		if e.get("boss", false):
			boss = id
		elif not e.get("breakable", false) and enemy == "":
			enemy = id
	var i := w.spawn_enemy(enemy, w.ppos + Vector2(200, 0))
	w.damage_enemy(i, 1.0, "")
	check(w.snd_hits == 1 and w.snd_kills == 0, "sonido: un golpe se apunta")
	w.damage_enemy(i, 1e9, "")
	check(w.snd_kills == 1, "sonido: una baja se apunta")
	w.add_xp(1)
	check(w.snd_votes == 1, "sonido: un voto se apunta")
	if boss != "":
		var b := w.spawn_enemy(boss, w.ppos + Vector2(-200, 0))
		check(w.snd_boss == 1 and w.bosses_alive == 1, "sonido: aparece un jefe")
		w.damage_enemy(b, 1e12, "")
		check(w.bosses_alive == 0, "sonido: el jefe cae")
	w.free()


# ---------------------------------------------------------------------------
# Sinergias por candidato: estadísticas, rasgos, afinidades y objetos nuevos
# ---------------------------------------------------------------------------

## Rasgo único de cada candidato (estadística que solo él trae de serie).
const TRAITS := {"perro_farsez": "revival", "almendro_trunez_frijol": "thorns",
	"sanvago_abrahamscal": "fury", "fumada_colgau": "duration"}


func test_character_stats_differ() -> void:
	for k in ["luck", "duration", "thorns", "fury", "revival"]:
		check(db.stats.has(k), "stats.json tiene '%s'" % k)
	var ids: Array = db.characters.keys()
	for id in ids:
		var c: Dictionary = db.characters[id]
		check(str(c.get("role", "")) != "", "%s tiene rol" % id)
		check(c.get("affinity", {}).has("weapons") and c.get("affinity", {}).has("passives"), "%s tiene afinidades" % id)
		var t := str(TRAITS.get(id, ""))
		var b := db.base_stats(id)
		check(t != "" and not is_equal_approx(float(b[t]), float(db.stats[t]["default"])), "%s trae su rasgo (%s)" % [id, t])
		for other in ids:
			if other != id:
				check(is_equal_approx(float(db.base_stats(other)[t]), float(db.stats[t]["default"])), "el rasgo %s de %s es solo suyo (%s no)" % [t, id, other])
	# dos candidatos cualesquiera se diferencian en al menos 4 estadísticas
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a := db.base_stats(ids[i])
			var b2 := db.base_stats(ids[j])
			var diff := 0
			for k in a:
				if not is_equal_approx(float(a[k]), float(b2[k])):
					diff += 1
			check(diff >= 4, "%s y %s se diferencian en %d estadísticas" % [ids[i], ids[j], diff])
	# extremos repartidos: el más duro, el más rápido y el que más pega son distintos
	var top := func(stat: String) -> String:
		var best := ""
		for id in ids:
			if best == "" or float(db.base_stats(id)[stat]) > float(db.base_stats(best)[stat]):
				best = id
		return best
	check(top.call("max_hp") == "almendro_trunez_frijol", "Almendro es el que más vida tiene")
	check(top.call("move_speed") == "sanvago_abrahamscal" and top.call("might") == "sanvago_abrahamscal", "Sanvago es el más rápido y el que más pega")
	check(top.call("area") == "fumada_colgau", "Fumada es la de más área")
	check(top.call("luck") == "perro_farsez", "Perro es el de más suerte")
	# la ficha de selección enseña su rasgo
	for id in ids:
		var shown: Array = load("res://scripts/ui/screens/character_select.gd").select_stats(db, id)
		check(TRAITS[id] in shown and "luck" in shown and "max_hp" in shown, "la selección enseña las estadísticas de %s" % id)


func test_affinity_validation() -> void:
	# las de "add" suman una cantidad fija por compra (estadísticas que no son %)
	var st2 := db.base_stats("perro_farsez")
	var armor0 := float(st2["armor"])
	var regen0 := float(st2["regen"])
	var amount0 := float(st2["amount"])
	var rev0 := float(st2["revival"])
	var fury0 := float(st2["fury"])
	var dur0 := float(st2["duration"])
	db.apply_meta(st2, {"blindaje": 2, "dietas": 3, "cantidad": 1, "resurreccion": 1, "indignacion": 2, "duracion": 2})
	check(is_equal_approx(st2["armor"], armor0 + 2) and is_equal_approx(st2["regen"], regen0 + 0.3) and is_equal_approx(st2["amount"], amount0 + 1)
		and is_equal_approx(st2["revival"], rev0 + 1) and is_equal_approx(st2["fury"], fury0 + 0.1) and is_equal_approx(st2["duration"], dur0 * 1.1),
		"meta: blindaje +1, regeneración +0,1, proyectiles +1, resurrección +1 e indignación +5 % por compra; duración x1,05 (%s)" % str(st2))
	check(is_equal_approx(db.meta_factor("armor", {"blindaje": 2}), 1.0) and is_equal_approx(db.meta_factor("max_hp", {"vida": 2}), 1.1),
		"meta: las mejoras de suma no multiplican (meta_factor)")
	# compras por encima del tope (guardado viejo o de la nube manipulado) no cuentan
	var st3 := {"max_hp": 100.0, "armor": 0.0}
	db.apply_meta(st3, {"vida": 1000000, "blindaje": 50})
	check(is_equal_approx(st3["max_hp"], 100.0 * db.meta_mult(db.meta_max_level("vida"))) and is_equal_approx(st3["armor"], db.meta_max_level("blindaje")),
		"meta: las compras se cuentan hasta el tope (%s)" % str(st3))
	check(db.meta_spent({"vida": 1000000, "no_existe": 1.0e9, "dano": "x"}) == db.meta_spent({"vida": db.meta_max_level("vida"), "no_existe": db.meta_max_level("no_existe")}),
		"meta: lo gastado se cuenta hasta el tope, sin bucles enormes (%d)" % db.meta_spent({"vida": 1000000}))
	check(db.meta_effect_text(db.meta_upgrade("blindaje"), 2) == "+2" and db.meta_effect_text(db.meta_upgrade("vida"), 2) == "+10 %"
		and db.meta_effect_text(db.meta_upgrade("recuento"), 1) == "+1 re-roll" and db.meta_effect_text(db.meta_upgrade("recuento"), 3) == "+3 re-rolls",
		"meta: textos de efecto de la tienda")
	var bad := GameData.new()
	bad.stats = db.stats
	bad.weapons = db.weapons
	bad.passives = db.passives
	bad.pickups = db.pickups
	bad.enemies = db.enemies
	bad.stages = db.stages
	bad.progression = db.progression
	bad.characters = db.characters.duplicate(true)
	bad.characters["perro_farsez"]["affinity"] = {"weapons": {"nope": 2, "motosierra": 2, "caos_ferroviario": 2},
		"passives": {"tila": 0}, "cosas": {}}
	bad.pickups = db.pickups.duplicate(true)
	bad.pickups["subidon"]["stat"] = "carisma"
	bad.pickups["traca"]["damage"] = 0
	bad.pickups["fondos_europeos"]["count"] = 0
	bad._validate()
	var txt := "\n".join(bad.errors)
	for frag in ["'nope' no existe", "'motosierra' es de otro personaje", "'caos_ferroviario' es una fusión", "'tila' debe ser > 0",
			"grupo desconocido 'cosas'", "necesita 'stat'", "'blast' necesita 'damage'", "'rain' necesita 'count'"]:
		check(frag in txt, "la validación detecta: %s" % frag)


## Cuenta cuántas veces sale cada mejora nueva en las subidas de nivel desde el principio.
func _offer_counts(char_id: String, rounds: int) -> Dictionary:
	var w := new_world(char_id, 21)
	quiet(w)
	var got := {}
	for i in rounds:
		for c in w.build_choices():
			if c["new"]:
				got[c["id"]] = int(got.get(c["id"], 0)) + 1
	return got


func test_affinity_offers() -> void:
	for id in db.characters:
		var aff: Dictionary = db.characters[id]["affinity"]
		var got := _offer_counts(id, 1500)
		var on_w := 0.0
		var on_n := 0
		var off_w := 0.0
		var off_n := 0
		for wid in db.common_weapons():
			if float(aff["weapons"].get(wid, 1.0)) > 1.0:
				on_w += int(got.get(wid, 0))
				on_n += 1
			else:
				off_w += int(got.get(wid, 0))
				off_n += 1
		check(on_n >= 2, "%s tiene al menos 2 comunes afines" % id)
		var r_on := on_w / maxf(1, on_n)
		var r_off := off_w / maxf(1, off_n)
		check(r_on > r_off * 2.0, "a %s le salen más sus comunes afines (%.0f frente a %.0f)" % [id, r_on, r_off])
		check(r_off > 0.0, "a %s le siguen saliendo las demás comunes (variedad)" % id)
		var p_on := 0.0
		var p_on_n := 0
		var p_off := 0.0
		var p_off_n := 0
		for pid in db.passives:
			var m := float(aff["passives"].get(pid, 1.0))
			if m > 1.0:
				p_on += int(got.get(pid, 0))
				p_on_n += 1
			elif is_equal_approx(m, 1.0):
				p_off += int(got.get(pid, 0))
				p_off_n += 1
		check(p_on / maxf(1, p_on_n) > 1.8 * p_off / maxf(1, p_off_n), "a %s le salen más sus pasivas afines" % id)
		check(p_off > 0.0, "a %s le siguen saliendo pasivas neutras" % id)
	# una común afín de un candidato no lo es de otro: la de Perro le sale menos a Almendro
	var perro := _offer_counts("perro_farsez", 1500)
	var almendro := _offer_counts("almendro_trunez_frijol", 1500)
	check(int(perro.get("zasca", 0)) > 2 * int(almendro.get("zasca", 0)), "el zasca le sale más a Perro que a Almendro (%d / %d)" % [perro.get("zasca", 0), almendro.get("zasca", 0)])
	check(int(almendro.get("escolta", 0)) > 2 * int(_offer_counts("sanvago_abrahamscal", 1500).get("escolta", 0)), "la escolta le sale más a Almendro que a Sanvago")


func test_chest_affinity_and_luck() -> void:
	var w := new_world("almendro_trunez_frijol", 5)
	quiet(w)
	var pool := [{"type": "passive", "id": "escolta"}, {"type": "passive", "id": "coche_oficial"}]
	var n := {"escolta": 0, "coche_oficial": 0}
	for i in 3000:
		n[w._weighted_pick(pool)["id"]] += 1
	check(n["escolta"] > 3 * n["coche_oficial"], "la urna también tira hacia lo afín (%d / %d)" % [n["escolta"], n["coche_oficial"]])
	# suerte: probabilidad de los objetos y urnas grandes
	var base := w.drop_chance("cafe", 0.01)
	w.bonus_stats["luck"] = 1.0
	w._recompute_stats()
	check(is_equal_approx(w.drop_chance("cafe", 0.01), base * 2.0), "el doble de suerte, el doble de café")
	check(w.drop_chance("urna", 1.0) == 1.0, "lo seguro sigue siendo seguro")
	check(is_equal_approx(w.drop_chance("coche_blindado", 0.01), 0.01 * 2.0 * 3.0), "la afinidad con un objeto multiplica su probabilidad")
	check(w._roll_weight({"count": 5, "weight": 5}) == 10.0 and w._roll_weight({"count": 1, "weight": 75}) == 75.0, "la suerte solo engorda las urnas de 3 y 5")


func test_trait_revival() -> void:
	var w := new_world("perro_farsez", 3)
	quiet(w)
	w.weapons.clear()
	var died := [false]
	w.died.connect(func(): died[0] = true)
	w.hp = 0.5
	w.spawn_enemy("cacique", w.ppos + Vector2(3, 0))
	step_n(w, 30)
	check(not w.over and w.revivals_used == 1 and w.hp > float(w.stats["max_hp"]) * 0.3, "Perro cae de pie: se levanta con media vida")
	check(w.e_pos[0].distance_to(w.ppos) > 20.0, "al levantarse aparta a los de encima")
	w.hp = 0.5
	w.shield_t = 0.0
	w.invuln = 0.0
	for i in 600:
		w.e_pos[0] = w.ppos + Vector2(3, 0)
		w.step(1.0 / 60.0, Vector2.ZERO)
		if w.over:
			break
	check(died[0] and w.over, "la segunda vez ya no")
	var s := new_world("sanvago_abrahamscal", 3)
	quiet(s)
	s.weapons.clear()
	s.hp = 0.5
	s.spawn_enemy("cacique", s.ppos + Vector2(3, 0))
	step_n(s, 30)
	check(s.over, "sin resurrección, Sanvago cae a la primera")


func test_trait_thorns() -> void:
	var w := new_world("almendro_trunez_frijol", 3)
	quiet(w)
	w.weapons.clear()
	w.god = true
	var i := w.spawn_enemy("cacique", w.ppos + Vector2(4, 0), 50.0)
	var j := w.spawn_enemy("troll", w.ppos + Vector2(-4, 0), 50.0)
	var hp0 := [w.e_hp[i], w.e_hp[j]]
	for k in 61:
		w.step(1.0 / 60.0, Vector2.ZERO)
	var per_hit := float(w.stats["thorns"]) * w.might_now()
	check(hp0[0] - w.e_hp[i] >= per_hit * 1.9 and hp0[1] - w.e_hp[j] >= per_hit * 1.9, "la querella de Almendro daña a todos los que le tocan (%.1f, %.1f)" % [hp0[0] - w.e_hp[i], hp0[1] - w.e_hp[j]])
	check(hp0[0] - w.e_hp[i] <= per_hit * 3.1, "cada medio segundo, no en cada tick")
	var p := new_world("perro_farsez", 3)
	quiet(p)
	p.weapons.clear()
	p.god = true
	var e := p.spawn_enemy("cacique", p.ppos + Vector2(4, 0), 50.0)
	var e0 := p.e_hp[e]
	step_n(p, 61)
	check(is_equal_approx(p.e_hp[e], e0), "sin querella, tocar a Perro no hace daño al rival")
	p.add_passive("querella")
	step_n(p, 61)
	check(p.e_hp[e] < e0, "la pasiva Querella se la da a cualquiera")


func test_trait_fury() -> void:
	var w := new_world("sanvago_abrahamscal", 3)
	quiet(w)
	var wp: Weapon = w.weapons[0]
	var d0 := wp.damage(w)
	for k in 10:
		var i := w.spawn_enemy("troll", w.ppos + Vector2(300, 0))
		w.damage_enemy(i, 9999.0, "")
	check(is_equal_approx(w.fury_now, 0.2), "10 bajas, +20 %% de indignación (%.2f)" % w.fury_now)
	check(is_equal_approx(wp.damage(w), d0 * 1.2), "la indignación sube el daño de las armas")
	for k in 40:
		var i := w.spawn_enemy("troll", w.ppos + Vector2(300, 0))
		w.damage_enemy(i, 9999.0, "")
	check(is_equal_approx(w.fury_now, float(w.stats["fury"])), "tiene tope (%.2f)" % w.fury_now)
	w.weapons.clear()
	step_n(w, 60 * 2)
	check(is_equal_approx(w.fury_now, float(w.stats["fury"])), "dura mientras no pasen 3 s sin bajas")
	step_n(w, 60 * 6)
	check(w.fury_now == 0.0, "y luego se apaga")
	var a := new_world("almendro_trunez_frijol", 3)
	quiet(a)
	var i2 := a.spawn_enemy("troll", a.ppos + Vector2(300, 0))
	a.damage_enemy(i2, 9999.0, "")
	check(a.fury_now == 0.0, "los demás no se indignan sin la pasiva")


func test_trait_duration() -> void:
	var f := new_world("fumada_colgau", 3)
	var p := new_world("perro_farsez", 3)
	var lives := []
	for w in [f, p]:
		quiet(w)
		w.weapons.clear()
		var wp: Weapon = w.add_weapon("macetones")
		var z = w.spawn_zone(wp, World.Z_MINE, w.ppos, 10.0, 10.0)
		lives.append(z.life)
		var s = w.spawn_zone(wp, World.Z_STRIKE, w.ppos, 10.0, 0.8)
		check(is_equal_approx(s.life, 0.8), "los golpes del cielo no se alargan")
	check(is_equal_approx(lives[0], 13.0) and is_equal_approx(lives[1], 10.0), "lo que deja Fumada en el suelo dura un 30 %% más (%.1f / %.1f)" % lives)
	f.weapons.clear()
	var orb: Weapon = Weapon.new(db.weapons["geometria_variable"])
	f.weapons.append(orb)
	orb._cd = 0.0
	orb.update(1.0 / 60.0, f)
	check(is_equal_approx(orb.active, orb.g("duration", 3.0) * 1.3), "y sus órbitas giran más rato (%.1f s)" % orb.active)


func test_new_pickups() -> void:
	var w := new_world("perro_farsez", 9)
	quiet(w)
	w.weapons.clear()
	var cd0 := float(w.stats["cooldown"])
	grab(w, "decretazo")
	check(is_equal_approx(float(w.stats["cooldown"]), cd0 * 0.5), "el decreto ley parte la recarga por la mitad")
	check(w.pickup_time_left("decretazo") > 9.0, "con su temporizador")
	grab(w, "decretazo")
	check(w.buffs.size() == 1, "coger otro renueva el tiempo, no se acumula")
	step_n(w, 60 * 11)
	check(is_equal_approx(float(w.stats["cooldown"]), cd0) and w.pickup_time_left("decretazo") == 0.0, "y se pasa")
	var m0 := w.might_now()
	grab(w, "subidon")
	check(is_equal_approx(w.might_now(), m0 * 1.5), "el subidón da +50 % de contundencia")
	var a0 := float(w.stats["armor"])
	grab(w, "coche_blindado")
	check(float(w.stats["armor"]) == a0 + 4.0, "el coche blindado da +4 de blindaje")
	check(w.buffs.size() == 2, "dos efectos distintos a la vez")
	var l0 := float(w.stats["luck"])
	grab(w, "decimo")
	step_n(w, 60 * 30)
	check(is_equal_approx(float(w.stats["luck"]), l0 + 0.1) and w.buffs.is_empty(), "el décimo da suerte para toda la partida")
	# traca: tumba a los de alrededor, no a los lejanos
	var near := w.spawn_enemy("tertuliano", w.ppos + Vector2(60, 0))
	var far := w.spawn_enemy("tertuliano", w.ppos + Vector2(250, 0))
	var k0 := w.kills
	grab(w, "traca")
	check(w.kills >= k0 + 1 and w.e_hp[w.e_count - 1] > 0.0, "la traca revienta lo cercano y no lo lejano")
	# fondos europeos: papeletas alrededor que se pueden recoger
	var g0 := 0
	for i in w.g_count:
		if w.g_kind[i] == 0:
			g0 += 1
	grab(w, "fondos_europeos")
	var g1 := 0
	for i in w.g_count:
		if w.g_kind[i] == 0:
			g1 += 1
	check(g1 - g0 >= 20, "los fondos europeos sueltan papeletas a tu alrededor (%d)" % (g1 - g0))
	# cordón sanitario: nadie se acerca y no hay daño de contacto
	var c := new_world("fumada_colgau", 9)
	quiet(c)
	c.weapons.clear()
	grab(c, "cordon_sanitario")
	for i in 12:
		c.spawn_enemy("troll", c.ppos + Vector2(4, 0).rotated(i * 0.5), 50.0)
	var hp0 := c.hp
	step_n(c, 60 * 3)
	var closest := INF
	for i in c.e_count:
		closest = minf(closest, c.e_pos[i].distance_to(c.ppos))
	check(closest >= 64.0 * float(c.stats["area"]) - 2.0, "el cordón sanitario no deja acercarse a nadie (%.0f px)" % closest)
	check(c.hp >= hp0, "y así nadie te pega")
	check(c.pickup_time_left("cordon_sanitario") > 0.0, "el cordón tiene temporizador")
	step_n(c, 60 * 6)
	check(c.repel_t == 0.0, "y se acaba")
	# todos los objetos nuevos tienen ficha en el suelo
	for id in ["decretazo", "subidon", "coche_blindado", "cordon_sanitario", "traca", "fondos_europeos", "decimo"]:
		var q := c.ppos + Vector2(300, 0)
		c.g_count = 0
		c.drop_pickup(id, q)
		var it := InfoText.ground_item_at(c, q, 7.0)
		check(str(it.get("name", "")) == str(db.pickups[id]["name"]) and str(it.get("description", "")) != "", "ficha en el suelo de %s" % id)


## Con 900 enemigos, querella y cordón sanitario a la vez: el tick sigue barato.
func test_performance_synergies() -> void:
	var w := new_world("almendro_trunez_frijol", 8)
	quiet(w)
	w.god = true
	for id in ["lista_mas_votada", "sobres_en_b", "alijo"]:
		w.add_weapon(id)
	for i in w.max_enemies:
		w.spawn_enemy(["troll", "tertuliano", "cacique"][i % 3], Vector2.RIGHT.rotated(i * 0.7) * (20.0 + i * 0.4), 200.0)
	w.drop_pickup("cordon_sanitario", w.ppos)
	var t0 := Time.get_ticks_usec()
	var n := 120
	for i in n:
		w.step(1.0 / 60.0, Vector2(1, 0))
		if i == 60:
			w.repel_t = 0.0  # la segunda mitad, con todos encima (querella a tope)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / n
	print("  rendimiento sinergias: %.2f ms por tick con %d enemigos" % [ms, w.e_count])
	check(ms < 8.0, "querella y cordón con el tope lleno: menos de 8 ms (%.2f)" % ms)



# ---------------------------------------------------------------------------
# Modos de partida (data/meta.json "modes"): limit break, huecos, ilimitado
# ---------------------------------------------------------------------------

func _mode_world(modes: Dictionary, char_id := "perro_farsez", seed_value := 21, stage := "") -> World:
	var w := World.new()
	_worlds.append(w)
	w.setup(db, char_id, stage if stage != "" else str(db.stage_list()[0]["id"]), seed_value, {}, modes)
	return w


func test_modes_data_and_unlock() -> void:
	var list: Array = db.stage_list()
	check(str(db.mode("limit_break").get("unlock", "")) == str(list[0]["id"]) and str(db.mode("slots").get("unlock", "")) == str(list[1]["id"])
		and str(db.mode("endless").get("unlock", "")) == str(list[2]["id"]), "modos: mapa 1 → limit break, 2 → huecos, 3 → ilimitado")
	check(db.max_slots_removed() == int(db.progression.get("max_weapons", 6)) - 1 and db.weapon_slots(99) == 1,
		"modos: se pueden quitar todos los huecos menos uno (el del arma inicial)")
	# las de "add" suman una cantidad fija por compra (estadísticas que no son %)
	var st2 := db.base_stats("perro_farsez")
	var armor0 := float(st2["armor"])
	var regen0 := float(st2["regen"])
	var amount0 := float(st2["amount"])
	var rev0 := float(st2["revival"])
	var fury0 := float(st2["fury"])
	var dur0 := float(st2["duration"])
	db.apply_meta(st2, {"blindaje": 2, "dietas": 3, "cantidad": 1, "resurreccion": 1, "indignacion": 2, "duracion": 2})
	check(is_equal_approx(st2["armor"], armor0 + 2) and is_equal_approx(st2["regen"], regen0 + 0.3) and is_equal_approx(st2["amount"], amount0 + 1)
		and is_equal_approx(st2["revival"], rev0 + 1) and is_equal_approx(st2["fury"], fury0 + 0.1) and is_equal_approx(st2["duration"], dur0 * 1.1),
		"meta: blindaje +1, regeneración +0,1, proyectiles +1, resurrección +1 e indignación +5 % por compra; duración x1,05 (%s)" % str(st2))
	check(is_equal_approx(db.meta_factor("armor", {"blindaje": 2}), 1.0) and is_equal_approx(db.meta_factor("max_hp", {"vida": 2}), 1.1),
		"meta: las mejoras de suma no multiplican (meta_factor)")
	# compras por encima del tope (guardado viejo o de la nube manipulado) no cuentan
	var st3 := {"max_hp": 100.0, "armor": 0.0}
	db.apply_meta(st3, {"vida": 1000000, "blindaje": 50})
	check(is_equal_approx(st3["max_hp"], 100.0 * db.meta_mult(db.meta_max_level("vida"))) and is_equal_approx(st3["armor"], db.meta_max_level("blindaje")),
		"meta: las compras se cuentan hasta el tope (%s)" % str(st3))
	check(db.meta_spent({"vida": 1000000, "no_existe": 1.0e9, "dano": "x"}) == db.meta_spent({"vida": db.meta_max_level("vida"), "no_existe": db.meta_max_level("no_existe")}),
		"meta: lo gastado se cuenta hasta el tope, sin bucles enormes (%d)" % db.meta_spent({"vida": 1000000}))
	check(db.meta_effect_text(db.meta_upgrade("blindaje"), 2) == "+2" and db.meta_effect_text(db.meta_upgrade("vida"), 2) == "+10 %"
		and db.meta_effect_text(db.meta_upgrade("recuento"), 1) == "+1 re-roll" and db.meta_effect_text(db.meta_upgrade("recuento"), 3) == "+3 re-rolls",
		"meta: textos de efecto de la tienda")
	var bad := GameData.new()
	bad.stats = db.stats
	bad.stages = db.stages
	bad.pickups = db.pickups
	bad.meta = db.meta.duplicate(true)
	bad.meta["modes"]["raro"] = {"unlock": "no_existe", "name": "X", "description": ""}
	bad.meta["modes"]["limit_break"]["options"].append({"id": "damage", "stat": "damage", "name": "D", "max": 0, "desc": ""})
	bad._validate_meta()
	check(bad.errors.size() >= 3, "modos: la validación detecta modo desconocido, unlock roto, id repetido y max 0 (%d)" % bad.errors.size())
	# desbloqueo, guardado y lo elegido
	var path := "user://progreso_modos_test.cfg"
	DirAccess.remove_absolute(path)
	var m: Node = load("res://scripts/core/meta.gd").new()
	m.db = db
	m.achievements_on = false  # sin logros: comisiones exactas
	m.path = path
	m.load_file()
	check(not m.mode_unlocked("limit_break") and not m.mode_unlocked("slots") and not m.mode_unlocked("endless"), "modos: al empezar, los tres cerrados")
	m.set_mode("limit_break", true)
	m.set_mode("slots", 3)
	check(m.run_modes() == {"limit_break": false, "slots": 0, "endless": false}, "modos: cerrados no se pueden activar (%s)" % str(m.run_modes()))
	m.record_run({"stage": str(list[0]["id"]), "victory": false})
	check(not m.mode_unlocked("limit_break"), "modos: perder en el mapa 1 no abre el limit break")
	m.record_run({"stage": str(list[0]["id"]), "victory": true})
	check(m.mode_unlocked("limit_break") and not m.mode_unlocked("slots") and m.last_modes_opened == ["limit_break"],
		"modos: ganar el mapa 1 abre el limit break (y solo ese) (%s)" % str(m.last_modes_opened))
	m.record_run({"stage": str(list[0]["id"]), "victory": true})
	check(m.last_modes_opened.is_empty(), "modos: volver a ganar el mapa 1 no avisa otra vez")
	m.set_mode("limit_break", true)
	m.record_run({"stage": str(list[1]["id"]), "victory": true})
	check(m.mode_unlocked("slots") and m.last_modes_opened == ["slots"], "modos: ganar el mapa 2 abre los huecos")
	m.set_mode("slots", 99)
	check(int(m.modes["slots"]) == db.max_slots_removed(), "modos: no se pueden quitar más huecos que el máximo (%d)" % int(m.modes["slots"]))
	m.set_mode("slots", 2)
	m.set_mode("endless", true)
	check(not m.run_modes()["endless"], "modos: el ilimitado sigue cerrado sin ganar el mapa 3")
	m.record_run({"stage": str(list[2]["id"]), "victory": true})
	check(m.mode_unlocked("endless") and m.last_modes_opened == ["endless"], "modos: ganar el mapa 3 abre el ilimitado")
	m.set_mode("endless", true)
	var n: Node = load("res://scripts/core/meta.gd").new()
	n.db = db
	n.achievements_on = false  # sin logros: comisiones exactas
	n.path = path
	n.load_file()
	check(n.mode_unlocked("limit_break") and n.mode_unlocked("slots") and n.mode_unlocked("endless"), "modos: los desbloqueos se guardan entre partidas")
	check(n.run_modes() == {"limit_break": true, "slots": 2, "endless": true}, "modos: lo elegido se guarda (%s)" % str(n.run_modes()))
	n.reset_all()
	check(not n.mode_unlocked("limit_break") and n.run_modes() == {"limit_break": false, "slots": 0, "endless": false}, "modos: borrar el progreso los cierra")
	n.dev_unlock_all = true
	check(n.mode_unlocked("endless"), "modos: el atajo --unlock también abre los modos")
	n.free()
	m.free()
	DirAccess.remove_absolute(path)


## Sube el arma inicial (o `id`) hasta su nivel máximo.
func _max_weapon(w: World, id := "") -> Weapon:
	var wp: Weapon = w.weapons[0] if id == "" else w.add_weapon(id)
	while wp.level < wp.max_level():
		wp.level_up()
	return wp


func test_limit_break() -> void:
	var plain := _mode_world({})
	var lb := _mode_world({"limit_break": true})
	var cfg := db.mode("limit_break")
	check(is_equal_approx(lb.director.hp_mult() / plain.director.hp_mult(), float(cfg["enemy_hp"])), "limit break: vida de los rivales x%s" % str(cfg["enemy_hp"]))
	check(is_equal_approx(lb.director.damage_mult() / plain.director.damage_mult(), float(cfg["enemy_damage"])), "limit break: daño de los rivales x%s" % str(cfg["enemy_damage"]))
	var wp: Weapon = lb.weapons[0]
	check(lb.limit_choices(wp).is_empty() and not lb.apply_limit(wp.id, "damage"), "limit break: nada antes del nivel máximo")
	_max_weapon(lb)
	_max_weapon(plain)
	check(plain.limit_choices(plain.weapons[0]).is_empty() and not plain.apply_limit(plain.weapons[0].id, "damage"), "limit break: sin el modo, el arma al máximo no sigue")
	var opts := lb.limit_choices(wp)
	check(opts.size() == db.limit_options_for(wp.def).size() and opts.size() >= 3, "limit break: al máximo ofrece sus opciones (%d)" % opts.size())
	check(opts.all(func(c): return c["type"] == "limit" and c["id"] == wp.id and int(c["level"]) == 1), "limit break: opciones de tipo limit, vez 1")
	var dmg0 := wp.damage(lb)
	var cd0 := wp.cooldown(lb)
	var ar0 := wp.area(lb)
	var am0 := wp.amount(lb)
	lb.apply_choice({"type": "limit", "id": wp.id, "opt": "damage"})
	check(is_equal_approx(wp.damage(lb), dmg0 * 1.1), "limit break: daño +10 % (%.2f → %.2f)" % [dmg0, wp.damage(lb)])
	lb.apply_limit(wp.id, "damage")
	check(is_equal_approx(wp.damage(lb), dmg0 * 1.2), "limit break: el daño suma en lineal (+20 % con dos)")
	lb.apply_limit(wp.id, "cooldown")
	check(is_equal_approx(wp.cooldown(lb), cd0 * 0.96), "limit break: recarga −4 %")
	lb.apply_limit(wp.id, "area")
	check(is_equal_approx(wp.area(lb), ar0 * 1.08), "limit break: área +8 %")
	lb.apply_limit(wp.id, "amount")
	check(wp.amount(lb) == am0 + 1, "limit break: +1 disparo")
	for i in 10:
		lb.apply_limit(wp.id, "amount")
	var amax := 0
	for o in db.limit_options():
		if o["id"] == "amount":
			amax = int(o["max"])
	check(wp.amount(lb) == am0 + amax and not lb.limit_choices(wp).any(func(c): return c["opt"] == "amount"),
		"limit break: los disparos tienen tope (+%d) y ya no se ofrecen" % amax)
	check(wp.lb_total() == 2 + 1 + 1 + amax, "limit break: lb_total cuenta todas las mejoras (%d)" % wp.lb_total())
	# opciones que no tienen sentido para el arma: un aura sin "amount" no ofrece disparos
	for id in db.weapons:
		var d: Dictionary = db.weapons[id]
		if not d.get("base", {}).has("amount"):
			check(not db.limit_options_for(d).any(func(o): return o["id"] == "amount"), "limit break: %s no tiene disparos, no los ofrece" % id)
			break
	# aparecen en las subidas de nivel y en las urnas
	var lw := _mode_world({"limit_break": true, "slots": db.max_slots_removed()}, "perro_farsez", 22)
	quiet(lw)
	_max_weapon(lw)
	for pid in db.passives:
		if lw.passives.size() < int(db.progression.get("max_passives", 4)):
			lw.add_passive(pid)
	for pid in lw.passives.keys():
		for i in 10:
			lw.add_passive(pid)
	var ch := lw.build_choices()
	check(not ch.is_empty() and ch.all(func(c): return c["type"] == "limit"), "limit break: con todo al máximo, la subida ofrece limit break (%s)" % str(ch.map(func(c): return c.get("opt", c["type"]))))
	lw.pending_chests = 1
	var res := lw.open_chest()
	check(not res["items"].is_empty() and res["items"].all(func(c): return c["type"] == "limit") and lw.weapons[0].lb_total() == res["items"].size(),
		"limit break: la urna también da mejoras de limit break (%d)" % res["items"].size())
	# fusión: lo ganado pasa al arma fusionada
	var fw := _mode_world({"limit_break": true}, "perro_farsez", 23)
	quiet(fw)
	var base_id := ""
	for id in db.own_weapons("perro_farsez"):
		if db.weapons[id].has("evolution") and db.weapons[id]["evolution"].has("with"):
			base_id = id
			break
	if base_id != "":
		var bw := _max_weapon(fw, base_id)
		fw.add_weapon(str(db.weapons[base_id]["evolution"]["with"]))
		fw.apply_limit(base_id, "damage")
		fw.apply_limit(base_id, "damage")
		var into := str(db.weapons[base_id]["evolution"]["into"])
		var ev := fw.evolve(base_id, into)
		check(ev != null and int(ev.lb.get("damage", 0)) == 2 and is_equal_approx(ev.g("damage"), float(db.weapons[into]["base"]["damage"]) * 1.2),
			"limit break: al fusionar, el +20 %% de daño pasa a la fusión")
		check(not fw.limit_choices(ev).is_empty(), "limit break: la fusión sigue mejorando")
		check(bw != null, "limit break: arma base de la fusión")
	# ficha de la subida: stats antes » después
	var ctx := InfoText.build_context(lb)
	var c: Dictionary = lb.limit_choices(wp)[0]
	var rows := InfoText.limit_stat_diff(db, wp.def, wp.level, {}, {str(c["opt"]): 1}, lb.stats)
	check(rows.any(func(r): return r[1] != r[2]), "limit break: la ficha enseña lo que cambia (%s)" % str(rows))
	# (las fichas de InfoCards necesitan el autoload UI: se ven en tests/tour_shots.gd y en el juego)
	check(ctx.has("limit") and ctx["limit"].get(wp.id, {}).get("damage", 0) == 2, "limit break: el contexto de la ficha lleva lo ganado")
	check(InfoText.limit_summary(db, wp.lb).begins_with("Daño +2"), "limit break: resumen «%s»" % InfoText.limit_summary(db, wp.lb))
	check(lb.result().has("limit") and lb.result()["limit_break"], "limit break: va en el resultado de la partida")


func test_slots_and_xp() -> void:
	var plain := _mode_world({})
	var sw := _mode_world({"slots": 2})
	var per := float(db.mode("slots").get("xp_per_slot", 0.1))
	check(sw.weapon_slots() == int(db.progression.get("max_weapons", 6)) - 2, "huecos: quitar 2 deja %d" % sw.weapon_slots())
	check(is_equal_approx(float(sw.stats["growth"]), float(plain.stats["growth"]) * (1.0 + 2 * per)), "huecos: +%d %% de votos con 2 quitados" % int(per * 200))
	plain.add_xp(3)
	sw.add_xp(3)
	check(is_equal_approx(sw.xp, plain.xp * (1.0 + 2 * per)), "huecos: los votos recogidos cuentan más (%.2f vs %.2f)" % [sw.xp, plain.xp])
	var all := _mode_world({"slots": 99})
	check(all.weapon_slots() == 1 and all.slots_removed == db.max_slots_removed() and all.weapons.size() == 1, "huecos: como poco queda el del arma inicial")
	quiet(all)
	var offered_new := false
	for i in 200:
		for c in all.build_choices():
			offered_new = offered_new or (c["type"] == "weapon" and c["new"])
			if i % 3 == 0:
				all.apply_choice(c)
				break
	check(not offered_new and all.slots_used() == 1, "huecos: con un hueco no se ofrecen armas nuevas (%d armas)" % all.slots_used())
	# con 4 huecos se llenan 4 armas y no más
	var four := _mode_world({"slots": 2}, "almendro_trunez_frijol", 24)
	quiet(four)
	for i in 400:
		var cs := four.build_choices()
		var pick: Dictionary = cs[0]
		for c in cs:
			if c["type"] == "weapon" and c["new"]:
				pick = c
		four.apply_choice(pick)
	check(four.slots_used() == 4, "huecos: con 2 quitados se llenan 4 armas, ni una más (%d)" % four.slots_used())
	# la gracia: con menos huecos se llega antes al limit break
	var t_full := _levels_to_limit({"limit_break": true}, 31)
	var t_few := _levels_to_limit({"limit_break": true, "slots": 4}, 31)
	check(t_few > 0 and (t_full < 0 or t_few < t_full), "huecos + limit break: con 2 huecos se llega antes al limit break (nivel %d frente a %d)" % [t_few, t_full])


## Nivel al que la primera mejora de limit break sale en la subida (bot que elige
## siempre la primera opción, sin votos: solo cuenta subidas). -1 si no llega.
func _levels_to_limit(modes: Dictionary, seed_value: int) -> int:
	var w := _mode_world(modes, "perro_farsez", seed_value)
	quiet(w)
	for lvl in range(2, 120):
		var cs := w.build_choices()
		if cs.any(func(c): return c["type"] == "limit"):
			return lvl
		w.apply_choice(cs[0])
	return -1


func test_endless_scaling() -> void:
	var st := str(db.stage_list()[0]["id"])
	var dur := float(db.stages[st].get("duration", 600))
	# sin el modo: a los 10 minutos se gana y se acaba
	var nw := _mode_world({})
	quiet(nw)
	nw.god = true
	nw.skip_to(dur - 0.01)
	nw.step(1.0 / 60.0, Vector2.ZERO)
	check(nw.over and nw.victory, "ilimitado: sin el modo, a los %d min se gana y se acaba" % int(dur / 60))
	var w := _mode_world({"endless": true})
	w.god = true
	w.skip_to(dur - 0.01)
	w.step(1.0 / 60.0, Vector2.ZERO)
	check(not w.over and w.victory and w.endless_on, "ilimitado: pasado el minuto %d se sigue jugando (y cuenta como ganado)" % int(dur / 60))
	check(w.result()["victory"] and w.result()["endless"], "ilimitado: el resultado cuenta como victoria del mapa")
	# curva de vida: se dobla cada 2 minutos desde el 10
	var g := float(db.mode("endless")["hp_growth_per_minute"])
	var h10: float = w.director.hp_mult()
	w.time = dur + 120.0
	var h12: float = w.director.hp_mult()
	w.time = dur + 600.0
	var h20: float = w.director.hp_mult()
	check(absf(h12 / h10 - g * g) < 0.01 and absf(h12 / h10 - 2.0) < 0.01, "ilimitado: la vida x2 a los 12 min (%.2f)" % (h12 / h10))
	check(absf(h20 / h10 - pow(g, 10)) < 0.5, "ilimitado: x%.0f a los 20 min" % (h20 / h10))
	# más agresiva que la curva normal: los 3 últimos minutos normales suben x%.2f
	var curve: Array = db.stages[st]["scaling"]["hp"]
	var last3 := WaveDirector.eval_curve(curve, dur) / WaveDirector.eval_curve(curve, dur - 180.0)
	check(pow(g, 3) > last3 * 1.5, "ilimitado: en 3 min sube x%.2f, más del doble de rápido que el final normal (x%.2f)" % [pow(g, 3), last3])
	var d10 := WaveDirector.eval_curve(db.stages[st]["scaling"]["damage"], dur)
	w.time = dur + 60.0
	check(w.director.damage_mult() > d10 and w.director.damage_mult() < d10 * 1.2, "ilimitado: el daño sube poco a poco (x%.2f)" % (w.director.damage_mult() / d10))
	# oleadas, hordas y jefes siguen pasado el final
	var e := _mode_world({"endless": true}, "perro_farsez", 25)
	e.god = true
	e.skip_to(dur + 30.0)
	var before := e.e_count
	for i in 60 * 5:
		e.step(1.0 / 60.0, Vector2.ZERO)
	check(e.e_count > before + 10, "ilimitado: las oleadas siguen saliendo pasado el final (%d → %d)" % [before, e.e_count])
	var cycle := float(db.mode("endless")["event_cycle"])
	var boss_at := -1.0
	for ev in db.stages[st]["events"]:
		if float(ev["time"]) >= dur - cycle and db.enemies.get(str(ev["enemy"]), {}).get("boss", false):
			boss_at = float(ev["time"]) + cycle
			break
	check(boss_at > dur, "ilimitado: hay un jefe en los últimos %d s que se repite" % int(cycle))
	var b := _mode_world({"endless": true}, "perro_farsez", 26)
	b.god = true
	b.skip_to(boss_at - 1.0)
	for i in 120:
		b.step(1.0 / 60.0, Vector2.ZERO)
	check(b.bosses_alive > 0, "ilimitado: el jefe vuelve a salir a los %d s" % int(boss_at))
	b.skip_to(boss_at + cycle - 1.0)
	var alive := b.bosses_alive
	for i in 120:
		b.step(1.0 / 60.0, Vector2.ZERO)
	check(b.bosses_alive > alive, "ilimitado: y otra vez %d s después" % int(cycle))


func test_performance_endless() -> void:
	var st := str(db.stage_list()[0]["id"])
	var w := _mode_world({"endless": true, "limit_break": true}, "perro_farsez", 27)
	w.god = true
	w.skip_to(float(db.stages[st].get("duration", 600)) + 600.0)
	for id in ["manual_de_resistencia", "alta_velocidad", "maquina_del_fango"]:
		w.add_weapon(id)
	for i in 60 * 20:
		w.step(1.0 / 60.0, bot_move(w, i))
	var t0 := Time.get_ticks_usec()
	var n := 240
	for i in n:
		w.step(1.0 / 60.0, bot_move(w, i))
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / n
	print("  rendimiento ilimitado (min 20): %.2f ms por tick con %d enemigos (tope %d)" % [ms, w.e_count, w.max_enemies])
	check(w.e_count <= w.max_enemies, "ilimitado: el tope de enemigos se respeta (%d)" % w.e_count)
	check(w.e_count >= w.max_enemies * 0.5, "ilimitado: a los 20 min hay muchos rivales (%d)" % w.e_count)
	check(ms < 8.0, "ilimitado: un tick a los 20 min tarda menos de 8 ms en escritorio (%.2f)" % ms)


## Escalado de la ventana (PixelScale): entero si enseña poco más que la base,
## fraccional si no; el lienzo lógico nunca baja de 640x360 (salvo redondeo).
func test_pixel_scale() -> void:
	var PS: GDScript = load("res://scripts/core/pixel_scale.gd")
	var r: Dictionary = PS.compute(Vector2i(1920, 1080))
	check(r["integer"] and r["factor"] == 3.0 and r["size"] == Vector2i(640, 360), "escala: 1080p es x3 exacto")
	r = PS.compute(Vector2i(1366, 768))
	check(r["integer"] and r["factor"] == 2.0 and r["size"] == Vector2i(683, 384), "escala: 1366x768 es x2 y ve un poco más")
	r = PS.compute(Vector2i(1920, 969))
	check(not r["integer"] and r["size"].y == 360 and r["size"].x >= 712, "escala: 1080p con barras del navegador, fraccional")
	r = PS.compute(Vector2i(2560, 1080))
	check(r["integer"] and r["factor"] == 3.0 and r["size"].x == 853, "escala: 21:9 ve más a los lados")
	r = PS.compute(Vector2i(1024, 768))
	check(r["size"].x == 640 and r["size"].y == 480, "escala: 4:3 ve más arriba y abajo")
	r = PS.compute(Vector2i(1170, 2532))
	check(r["size"].x == 640 and r["size"].y > 1300, "escala: móvil en vertical")
	r = PS.compute(Vector2i(2532, 1170))
	check(r["integer"] and r["factor"] == 3.0 and r["size"] == Vector2i(844, 390), "escala: móvil en horizontal, x3")
	for win in [Vector2i(800, 600), Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(3440, 1440), Vector2i(1179, 2556)]:
		r = PS.compute(win)
		var s: Vector2i = r["size"]
		check(s.x >= 639 and s.y >= 359, "escala: %s no recorta la base (%s)" % [win, s])
		check(absf(s.x * r["factor"] - win.x) < r["factor"] + 1.0 and absf(s.y * r["factor"] - win.y) < r["factor"] + 1.0,
			"escala: %s llena la ventana" % win)


## Con un lienzo mayor, los enemigos siguen apareciendo fuera de la pantalla.
func test_world_view_size() -> void:
	var w := new_world()
	check(w.view_extra == 0.0 and w.screen_half == World.SCREEN_HALF, "vista: la base no cambia nada")
	w.set_view(Vector2(853, 360))
	var half := Vector2(853, 360) * 0.5
	var ok := true
	for i in 200:
		var p := w.spawn_point() - w.ppos
		if absf(p.x) < half.x and absf(p.y) < half.y:
			ok = false
	check(ok, "vista: en 21:9 aparecen fuera del lienzo")
	check(w.screen_half.x > World.SCREEN_HALF.x and w.screen_half.y == World.SCREEN_HALF.y, "vista: media pantalla de 21:9")
	w.set_view(Vector2(640, 360))
	check(w.view_extra == 0.0, "vista: volver a 16:9")
	w.free()


## data/changelog.json: se lee, el formato es correcto, las versiones van de la
## más reciente a la más antigua y la versión del juego sale de ahí.
func test_changelog() -> void:
	var entries := Changelog.load_entries()
	check(not entries.is_empty(), "changelog: se lee y tiene entradas")
	var errs := Changelog.validate(entries)
	check(errs.is_empty(), "changelog: formato y orden correctos %s" % str(errs))
	var rel := Changelog.released(entries)
	for i in range(1, rel.size()):
		check(Changelog.compare(str(rel[i - 1]["version"]), str(rel[i]["version"])) > 0,
			"changelog: %s va encima de %s" % [rel[i - 1]["version"], rel[i]["version"]])
	var cur := Changelog.current_version(entries)
	check(cur != "" and cur == str(rel[0]["version"]), "changelog: versión actual = primera publicada (%s)" % cur)
	# el historial empieza en el cambio a survivors (v0.4.0) y no se salta ninguna publicada
	var versions := rel.map(func(e): return str(e["version"]))
	for v in ["0.4.0", "0.4.1", "0.5.0", "0.6.0", "0.7.0", "0.8.0", "0.8.1", "0.9.0", "0.10.0", "0.10.1", "0.10.2"]:
		check(v in versions, "changelog: está la v%s" % v)
	# si algún día project.godot lleva versión, tiene que ser la misma
	var proj := str(ProjectSettings.get_setting("application/config/version", ""))
	check(proj == "" or proj == cur, "changelog: coincide con application/config/version (%s)" % proj)
	# el validador detecta los errores típicos
	var bad := [
		{"version": "0.9.0", "date": "2026-12-03", "title": "a", "notes": ["x"]},
		{"version": "0.10.0", "date": "2026-12-04", "title": "b", "notes": ["y"]},
	]
	check(not Changelog.validate(bad).is_empty(), "changelog: detecta versiones desordenadas")
	check(not Changelog.validate([{"version": "1.0", "date": "2026-12-04", "title": "a", "notes": ["x"]}]).is_empty(), "changelog: detecta versión mal escrita")
	check(not Changelog.validate([{"version": "1.0.0", "date": "", "title": "a", "notes": ["x"]}]).is_empty(), "changelog: detecta publicada sin fecha")
	check(not Changelog.validate([{"version": "1.0.0", "date": "2026-12-04", "title": "a", "notes": []}]).is_empty(), "changelog: detecta entrada sin notas")
	var with_pending := [
		{"version": "1.1.0", "pending": true, "date": "", "title": "a", "notes": ["x"]},
		{"version": "1.0.0", "date": "2026-12-04", "title": "b", "notes": ["y"]},
	]
	check(Changelog.validate(with_pending).is_empty(), "changelog: la pendiente sin fecha va arriba")
	check(Changelog.current_version(with_pending) == "1.0.0", "changelog: la pendiente no cuenta como actual")
	check(not Changelog.validate([with_pending[1], with_pending[0]]).is_empty(), "changelog: detecta pendiente debajo de una publicada")
	check(Changelog.date_text("2026-12-04") == "4 dic 2026", "changelog: fecha legible")


## El recuadro del menú: enseña la versión actual, no tapa los botones, cabe en
## pantalla y se desplaza con teclado o mando hasta el final y de vuelta.
## Tienda: una ficha por mejora, agrupadas, con scroll; arrastrar la lista
## sobre una ficha no compra y pulsarla sí.
func test_shop_ui(shop: Node) -> void:
	var meta: Node = get_root().get_node("Meta")
	var cards: Array = shop.get("cards")
	check(cards.size() == db.meta_upgrades().size(), "tienda: una ficha por mejora (%d)" % cards.size())
	var sc: ScrollContainer = shop.get("scroll")
	check(sc.get_v_scroll_bar().max_value > sc.size.y, "tienda: la lista tiene scroll (%d > %d)" % [sc.get_v_scroll_bar().max_value, sc.size.y])
	check(sc.follow_focus, "tienda: el foco (teclado/mando) lleva el scroll")
	var frame := Rect2((shop as Control).get_global_rect().position, Vector2(640, 360))
	check(frame.encloses(sc.get_global_rect()), "tienda: la lista cabe en el diseño de 640x360")
	var last: Button = cards[cards.size() - 1]
	check(last.focus_neighbor_bottom != NodePath() and cards[0].focus_neighbor_bottom != NodePath(), "tienda: abajo pasa de fila y de grupo")
	var ids: Array = shop.get("card_ids")
	var i := ids.find("recuento")
	var b: Button = cards[i]
	var c0: int = meta.commissions
	b.button_down.emit()
	sc.scroll_vertical += 40
	b.pressed.emit()
	check(meta.commissions == c0 and meta.level("recuento") == 0, "tienda: arrastrar la lista sobre una ficha no compra")
	b.button_down.emit()
	b.pressed.emit()
	check(meta.level("recuento") == 1 and meta.commissions == c0 - 1, "tienda: pulsar la ficha compra (Recuento de votos, 1)")


## Subida de nivel: botón «Re-roll» con los que quedan; a 0, apagado.
func test_level_panel_reroll(panel: Node, w: World) -> void:
	quiet(w)
	w.add_xp(w.xp_next)
	var got := [0]
	panel.reroll_requested.connect(func(): got[0] += 1)
	panel.open(2, w.build_choices())
	var btn: Button = panel.get("_reroll")
	check(btn.visible and not btn.disabled and btn.text.contains("(3)") and btn.text.contains("R"), "subida: botón «%s» con 3 re-rolls y su atajo" % btn.text)
	panel.set("_ready_t", 0.0)
	btn.pressed.emit()
	check(got[0] == 1, "subida: pulsar «Re-roll» lo pide")
	panel.set("_ready_t", 0.0)
	var ev := InputEventAction.new()
	ev.action = "reroll"
	ev.pressed = true
	panel._unhandled_input(ev)
	check(got[0] == 2, "subida: la acción «reroll» (R / Y) también")
	w.rerolls = 0
	panel.reroll(w.build_choices())
	check(btn.disabled and btn.focus_mode == Control.FOCUS_NONE, "subida: sin re-rolls el botón se apaga («%s»)" % btn.text)
	panel.set("_ready_t", 0.0)
	btn.pressed.emit()
	check(got[0] == 2, "subida: apagado no pide nada")
	var r := (btn as Control).get_global_rect()
	for c in panel.get("_buttons"):
		check(not r.intersects((c as Control).get_global_rect()), "subida: «Re-roll» no tapa las opciones")
	panel.hide()


func test_changelog_menu(menu: Node) -> void:
	# sin nombrar ChangelogPanel: usa el autoload UI, que aún no existe al compilar los tests
	var panel: Control = null
	var buttons: Array = []
	for c in menu.find_children("*", "", true, false):
		if c.get_script() != null and c.get_script().resource_path.ends_with("changelog_panel.gd"):
			panel = c
		elif c is Button and c.is_visible_in_tree():  # no los de la guía y opciones (cerradas)
			buttons.append(c)
	check(panel != null and not buttons.is_empty(), "menú: tiene botones y el recuadro de notas de parche")
	if panel == null or buttons.is_empty():
		return
	check(panel.get("version_label").text == "v" + Changelog.current_version(), "menú: enseña la versión del juego (%s)" % panel.get("version_label").text)
	var r := panel.get_global_rect()
	# el diseño de 640x360 va centrado en el lienzo (pantalla completa): se mide desde él
	var frame := Rect2((menu as Control).get_global_rect().position, Vector2(640, 360))
	check(frame.encloses(r), "menú: el recuadro cabe en el diseño de 640x360 (%s en %s)" % [r, frame])
	for b in buttons:
		check(not r.intersects(b.get_global_rect()), "menú: no tapa el botón «%s»" % b.text)
	var sc: ScrollContainer = panel.get("scroll")
	var bar := sc.get_v_scroll_bar()
	check(bar.max_value > sc.size.y + 20, "menú: hay historial para bajar (%d > %d)" % [bar.max_value, sc.size.y])
	check(buttons[0].find_valid_focus_neighbor(SIDE_RIGHT) == sc, "menú: derecha desde los botones va a las notas")
	check(sc.find_valid_focus_neighbor(SIDE_LEFT) == buttons[0], "menú: izquierda vuelve a los botones")
	sc.grab_focus()
	get_root().push_input(_action("ui_down"))
	check(sc.scroll_vertical > 0, "menú: abajo desplaza las notas (%d)" % sc.scroll_vertical)
	# el historial crece con cada versión: pulsaciones de sobra
	for i in 200:
		get_root().push_input(_action("ui_page_down"))
	check(sc.scroll_vertical >= int(bar.max_value - sc.size.y) - 1, "menú: se llega al final del historial (%d)" % sc.scroll_vertical)
	for i in 200:
		get_root().push_input(_action("ui_page_up"))
	check(sc.scroll_vertical == 0, "menú: y se vuelve arriba")
	# rueda del ratón sobre el recuadro (en coordenadas de la ventana)
	var at := get_root().get_final_transform() * sc.get_global_rect().get_center()
	for pressed in [true, false]:
		var w := InputEventMouseButton.new()
		w.button_index = MOUSE_BUTTON_WHEEL_DOWN
		w.pressed = pressed
		w.factor = 1.0
		w.position = at
		w.global_position = at
		get_root().push_input(w)
	check(sc.scroll_vertical > 0, "menú: la rueda desplaza las notas (%d)" % sc.scroll_vertical)
	menu.queue_free()


## data/contributors.json: se parsea, valida y da la lista para la pantalla
## Contribuir (sin bots ni nombres raros, de más a menos aportaciones).
func test_contributors() -> void:
	var data := Contributors.load_file()
	check(not data.is_empty(), "contribuidores: contributors.json se lee y es JSON")
	check(Contributors.validate(data).is_empty(), "contribuidores: formato correcto %s" % str(Contributors.validate(data)))
	var people := Contributors.list(data)
	check(not people.is_empty(), "contribuidores: hay al menos uno")
	check(people.any(func(c): return c["login"] == Contributors.OWNER), "contribuidores: está el autor (@%s)" % Contributors.OWNER)
	check(str(data.get("updated", "")).length() == 10, "contribuidores: lleva fecha de actualización")
	var messy := {"contributors": [
		{"login": "ana", "contributions": 3},
		{"login": "dependabot[bot]", "contributions": 50},
		{"login": "<script>", "contributions": 9},
		{"login": "Bea-2", "contributions": 7.0},
		{"login": "ANA", "contributions": 1},
		"x",
	]}
	var l := Contributors.list(messy)
	check(l.map(func(c): return c["login"]) == ["Bea-2", "ana"], "contribuidores: descarta bots, nombres raros y repetidos y ordena (%s)" % str(l))
	check(l[0]["contributions"] is int, "contribuidores: aportaciones como entero")
	check(not Contributors.validate(messy).is_empty(), "contribuidores: el validador detecta entradas raras")
	check(Contributors.list({}).size() == 1, "contribuidores: archivo vacío → al menos el autor")
	check(Contributors.profile_url("Kartudev") == Contributors.PROFILE_URL, "contribuidores: enlace al perfil")


## La pantalla Contribuir: botón en el menú, enlaces al autor, al repositorio y
## a CONTRIBUTING, lista con scroll y foco entre los enlaces y la lista.
func test_contribute_menu(menu: Node) -> void:
	var btn: Button = null
	var panel: Control = null
	for c in menu.find_children("*", "", true, false):
		if c is Button and c.text == "Contribuir" and c.is_visible_in_tree():
			btn = c
		elif c.get_script() != null and c.get_script().resource_path.ends_with("contribute_panel.gd"):
			panel = c
	check(btn != null and panel != null, "contribuir: botón en el menú y ventana")
	if btn == null or panel == null:
		return
	btn.pressed.emit()
	check(panel.visible, "contribuir: el botón abre la ventana")
	var tips: Array = panel.get("links").map(func(b): return b.tooltip_text)
	for url in [Contributors.PROFILE_URL, Contributors.REPO_URL, Contributors.CONTRIBUTING_URL]:
		check(url in tips, "contribuir: enlace a %s" % url)
	for url in tips:
		check(str(url).begins_with("https://github.com/Kartudev"), "contribuir: los enlaces van a GitHub (%s)" % url)
	var sc: ScrollContainer = panel.get("scroll")
	var frame := Rect2((menu as Control).get_global_rect().position, Vector2(640, 360))
	check(frame.encloses(sc.get_global_rect()), "contribuir: la lista cabe en pantalla (%s)" % sc.get_global_rect())
	for b in panel.get("links"):
		check(frame.encloses(b.get_global_rect()), "contribuir: «%s» cabe en pantalla" % b.text)
		check(b.find_valid_focus_neighbor(SIDE_RIGHT) == sc, "contribuir: derecha desde «%s» va a la lista" % b.text)
	check(sc.find_valid_focus_neighbor(SIDE_LEFT) == panel.get("links")[0], "contribuir: izquierda vuelve a los enlaces")
	var labels := sc.find_children("*", "Label", true, false).map(func(l): return l.text)
	check(("@" + Contributors.OWNER) in labels, "contribuir: la lista enseña al autor")
	panel.call("close")
	check(not panel.visible, "contribuir: se cierra")


func _action(name: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = name
	e.pressed = true
	return e



# ---------------------------------------------------------------------------
# Logros (data/achievements.json, Meta): conteo por arma, premio único y
# limit break restringido por el logro de cada arma
# ---------------------------------------------------------------------------

func _ach_meta(path: String) -> Node:
	DirAccess.remove_absolute(path)
	var m: Node = load("res://scripts/core/meta.gd").new()
	m.db = db
	m.path = path
	m.load_file()
	return m


func test_achievements_data() -> void:
	var list: Array = db.achievement_list()
	check(list.size() >= 120, "logros: hay muchos (%d)" % list.size())
	check(db.errors.is_empty(), "logros: los datos validan sin errores (%s)" % str(db.errors))
	var ids := {}
	for a in list:
		ids[str(a["id"])] = true
	check(ids.size() == list.size(), "logros: ids únicos")
	for wid in db.weapons:
		var a := db.achievement(GameData.weapon_achievement_id(wid))
		check(not a.is_empty() and str(a["stat"]) == "kills_w:" + wid and int(a["goal"]) >= 100,
			"logros: %s tiene su logro de bajas (meta %s)" % [wid, str(a.get("goal", "-"))])
	var cats := {}
	for a in list:
		cats[str(a["cat"])] = int(cats.get(str(a["cat"]), 0)) + 1
	for c in db.achievement_categories():
		check(int(cats.get(str(c["id"]), 0)) > 0, "logros: la categoría %s tiene logros" % c["id"])
	# uno por candidato y mapa: ganar cada mapa con cada candidato
	for ch in db.character_list():
		for st in db.stage_list():
			check(list.any(func(a): return str(a["stat"]) == "win:%s:%s" % [st["id"], ch["id"]]),
				"logros: ganar %s con %s" % [st["id"], ch["id"]])
	# la validación pilla contadores, categorías y metas erróneos
	var bad := GameData.new().load_all()
	bad.achievements = db.achievements.duplicate(true)
	bad.achievements["list"].append({"id": "x1", "cat": "no_existe", "stat": "raro", "goal": 0, "name": "X", "desc": ""})
	bad.achievements["list"].append({"id": "x2", "cat": "trayectoria", "stat": "pick:no_existe", "goal": 1, "name": "X", "desc": ""})
	bad.achievements["weapon_kills"]["goals"]["no_existe"] = 5
	bad._ach_list = bad._build_achievements()
	bad.errors.clear()
	bad._validate_achievements()
	check(bad.errors.size() >= 5, "logros: la validación detecta categoría, contador, meta, objeto y arma desconocidos (%d)" % bad.errors.size())
	check(GameData._thousands(1234567) == "1.234.567" and GameData._thousands(950) == "950", "logros: miles con punto")


func test_weapon_kill_count() -> void:
	var w := new_world("perro_farsez", 41)
	quiet(w)
	var wid: String = w.weapons[0].id
	for k in 3:
		var i := w.spawn_enemy("troll", w.ppos + Vector2(300, 0))
		w.damage_enemy(i, 999999.0, wid)
		w._compact_enemies()
	var j := w.spawn_enemy("troll", w.ppos + Vector2(300, 0))
	w.damage_enemy(j, 999999.0, "")  # sin arma (la moción): no cuenta para ninguna
	w._compact_enemies()
	check(int(w.kills_by.get(wid, 0)) == 3 and w.kills == 4, "logros: las bajas se cuentan por arma (%s, total %d)" % [str(w.kills_by), w.kills])
	var brk := ""
	for eid in db.enemies:
		if db.enemies[eid].get("breakable", false):
			brk = eid
	if brk != "":
		var b := w.spawn_enemy(brk, w.ppos + Vector2(200, 0))
		w.damage_enemy(b, 999999.0, wid)
		w._compact_enemies()
		check(int(w.kills_by.get(wid, 0)) == 3, "logros: romper una saca no cuenta como baja del arma")
	var r := w.result()
	check(r["kills_by"] == {wid: 3} and r.has("fusions") and r.has("ultras"), "logros: el resultado lleva las bajas por arma (%s)" % str(r["kills_by"]))
	# una fusión cuenta aparte y suma en fusions
	var base_id := ""
	for id in db.own_weapons("perro_farsez"):
		if db.weapons[id].has("evolution"):
			base_id = id
			break
	if base_id != "":
		var into := str(db.weapons[base_id]["evolution"]["into"])
		_max_weapon(w, base_id)
		w.evolve(base_id, into)
		var i := w.spawn_enemy("troll", w.ppos + Vector2(300, 0))
		w.damage_enemy(i, 999999.0, into)
		w._compact_enemies()
		check(int(w.kills_by.get(into, 0)) == 1 and w.result()["fusions"] == 1, "logros: la fusión lleva sus propias bajas y cuenta como fusión")


func test_achievement_reward_once() -> void:
	var path := "user://progreso_logros_test.cfg"
	var m := _ach_meta(path)
	var first := str(db.stage_list()[0]["id"])
	var wid := str(db.character_list()[0]["start_weapon"])
	var goal := db.weapon_kill_goal(wid)
	var aid := GameData.weapon_achievement_id(wid)
	var got: Array = []
	m.achieved.connect(func(a): got.append(a["id"]))
	check(not m.weapon_mastered(wid) and m.mastered_weapons().is_empty(), "logros: al empezar, ninguna arma dominada")
	# a media partida: bajas de sobra para el logro del arma
	m.begin_run()
	var mid := {"character": "perro_farsez", "stage": first, "kills": goal, "kills_by": {wid: goal - 1}, "time": 60.0, "level": 5}
	m.check_run(mid)
	var c0: int = m.commissions
	check(not m.ach_is_done(aid), "logros: con una baja menos no se consigue (%d/%d)" % [m.stat("kills_w:" + wid), goal])
	mid["kills_by"] = {wid: goal}
	var new_ones: Array = m.check_run(mid)
	check(m.ach_is_done(aid) and new_ones.any(func(a): return a["id"] == aid) and aid in got, "logros: se consigue en vivo al llegar a %d bajas" % goal)
	check(m.weapon_mastered(wid) and wid in m.mastered_weapons(), "logros: el arma queda dominada")
	var paid: int = m.commissions - c0
	check(paid == new_ones.size() * db.achievement_reward() and paid >= 1, "logros: cada logro paga %d comisión (pagadas %d por %d logros)" % [db.achievement_reward(), paid, new_ones.size()])
	# seguir comprobando y apuntar la partida no vuelve a pagar
	var c1: int = m.commissions
	m.check_run(mid)
	check(m.commissions == c1, "logros: comprobar otra vez no paga de nuevo")
	var res := mid.duplicate()
	res["victory"] = false
	res["commissions"] = 0
	m.record_run(res)
	check(m.stat("kills_w:" + wid) == goal and m.stat("runs") == 1, "logros: al acabar se guardan los contadores (%d bajas)" % m.stat("kills_w:" + wid))
	check(got.count(aid) == 1 and m.run_achieved.count(aid) == 1, "logros: el del arma se apunta una sola vez")
	check(m.ach_is_done("partidas_1"), "logros: «Primer mitin» al acabar la primera partida")
	# más partidas con la misma arma: ya no paga ese logro
	m.begin_run()
	m.record_run({"character": "perro_farsez", "stage": first, "kills": 10, "kills_by": {wid: 10}, "time": 30.0, "victory": false})
	check(m.stat("kills_w:" + wid) == goal + 10 and got.count(aid) == 1, "logros: las bajas siguen sumando, pero el premio fue único")
	# máximos: se guarda el mejor, no la suma
	m.record_run({"character": "perro_farsez", "stage": first, "kills": 5, "time": 200.0, "level": 3})
	m.record_run({"character": "perro_farsez", "stage": first, "kills": 5, "time": 100.0, "level": 9})
	check(m.stat("max_survive:perro_farsez") == 200 and m.stat("max_level") == 9, "logros: los max_* guardan el mejor de una partida")
	check(m.ach_is_done("cand_max_survive_perro_farsez_120") and not m.ach_is_done("cand_max_survive_perro_farsez_300"), "logros: sobrevivir 2 min con un candidato (y aún no 5)")
	# victoria con modos: mapa, limit break, huecos y sin curas
	m.record_run({"character": "fumada_colgau", "stage": first, "victory": true, "kills": 1, "time": 600.0, "limit_break": true,
		"slots_removed": db.max_slots_removed(), "pickups": {"sobre": 2}, "weapons": [["x", 1]]})
	for id in ["mapa_win_" + first, "mapa_win_lb_" + first, "mapa_win_slots_" + first, "mapa_win_slots_max_" + first,
			"cand_win_%s_fumada_colgau" % first, "sin_curas", "sin_urnas", "austeridad"]:
		check(m.ach_is_done(id), "logros: la victoria da «%s»" % db.achievement(id).get("name", id))
	check(not m.ach_is_done("cand_win_%s_perro_farsez" % first), "logros: ganar con Fumada no cuenta para Perro")
	# ilimitado y tienda
	m.record_run({"character": "perro_farsez", "stage": first, "victory": true, "endless": true, "time": 1250.0, "pickups": {"cafe": 1}})
	check(m.ach_is_done("ilimitado_15") and m.ach_is_done("ilimitado_20") and not m.ach_is_done("ilimitado_25"), "logros: el ilimitado cuenta los minutos")
	m.add_commissions(200)
	m.buy("vida")
	m.buy("vida")
	m.buy("vida")
	m.buy("vida")
	check(m.stat("spent") == 15 and m.ach_is_done("gastadas_10"), "logros: gastar en la tienda cuenta (%d)" % m.stat("spent"))
	# se guardan compactos y se leen igual
	var n := _ach_meta_reload(path)
	check(n.ach_is_done(aid) and n.weapon_mastered(wid) and n.stat("kills_w:" + wid) == goal + 10 and n.ach_done.size() == m.ach_done.size()
		and n.commissions == m.commissions, "logros: progreso y conseguidos se guardan y se leen")
	var cfg := ConfigFile.new()
	cfg.load(path)
	var saved: Dictionary = cfg.get_value("logros", "progreso", {})
	check(saved.values().all(func(v): return v is int), "logros: en el guardado solo hay contadores (%d claves)" % saved.size())
	var cn: int = n.commissions
	n.record_run({"character": "perro_farsez", "stage": first, "kills": 0, "time": 1.0})
	check(n.ach_done.has(aid) and n.commissions >= cn, "logros: tras recargar no se vuelve a pagar")
	# borrar el progreso borra los logros
	n.reset_all()
	check(n.ach_done.is_empty() and n.ach_stats.is_empty() and n.mastered_weapons().is_empty(), "logros: borrar el progreso los borra")
	n.free()
	m.free()
	DirAccess.remove_absolute(path)


func _ach_meta_reload(path: String) -> Node:
	var n: Node = load("res://scripts/core/meta.gd").new()
	n.db = db
	n.path = path
	n.load_file()
	return n


func test_limit_break_needs_achievement() -> void:
	var lw := _mode_world({"limit_break": true}, "perro_farsez", 51)
	quiet(lw)
	var wp := _max_weapon(lw)
	lw.restrict_limit([])
	check(lw.limit_choices(wp).is_empty() and not lw.apply_limit(wp.id, "damage") and wp.lb_total() == 0,
		"limit break: sin el logro del arma, no pasa del máximo")
	check(lw.limit_locked() == [wp.id], "limit break: el arma sale como bloqueada por su logro (%s)" % str(lw.limit_locked()))
	check(not lw.build_choices().any(func(c): return c["type"] == "limit"), "limit break: la subida no ofrece mejoras de un arma sin logro")
	lw.pending_chests = 1
	var res := lw.open_chest()
	check(not res["items"].any(func(c): return c["type"] == "limit"), "limit break: la urna tampoco")
	# con el logro conseguido (p. ej., en vivo), sí
	lw.lb_mastered[wp.id] = true
	check(not lw.limit_choices(wp).is_empty() and lw.apply_limit(wp.id, "damage") and lw.limit_locked().is_empty(),
		"limit break: con el logro del arma, sigue mejorando")
	# otra arma sin logro sigue cerrada
	var other := ""
	for id in db.common_weapons():
		other = id
		break
	if other != "":
		var ow := _max_weapon(lw, other)
		check(lw.limit_choices(ow).is_empty() and lw.limit_locked() == [other], "limit break: cada arma necesita su propio logro")
	# de Meta: las armas dominadas abren su limit break en la partida siguiente
	var path := "user://progreso_lb_logro_test.cfg"
	var m := _ach_meta(path)
	m.record_run({"character": "perro_farsez", "stage": str(db.stage_list()[0]["id"]), "kills": 1,
		"kills_by": {wp.id: db.weapon_kill_goal(wp.id)}, "time": 10.0})
	var w2 := _mode_world({"limit_break": true}, "perro_farsez", 52)
	quiet(w2)
	w2.restrict_limit(m.mastered_weapons())
	var wp2 := _max_weapon(w2)
	check(not w2.limit_choices(wp2).is_empty(), "limit break: con el logro guardado, el arma inicial pasa del máximo")
	# sin restricción (bots y tests de balance) todas siguen
	var free := _mode_world({"limit_break": true}, "perro_farsez", 53)
	quiet(free)
	check(not free.limit_choices(_max_weapon(free)).is_empty(), "limit break: sin restringir (bots), todas pueden")
	m.free()
	DirAccess.remove_absolute(path)


func test_achievement_texts() -> void:
	var lw := _mode_world({"limit_break": true}, "perro_farsez", 54)
	quiet(lw)
	var wp := _max_weapon(lw)
	lw.restrict_limit([])
	var note := InfoText.limit_locked_note(lw)
	check(note.contains(str(wp.def["name"])) and note.contains(GameData._thousands(db.weapon_kill_goal(wp.id))),
		"logros: la subida de nivel avisa de qué arma espera su logro (%s)" % note)
	lw.lb_mastered[wp.id] = true
	check(InfoText.limit_locked_note(lw) == "", "logros: sin armas bloqueadas, no hay aviso")


# ---------------------------------------------------------------------------
# Guardado en la nube (CloudMerge / CloudSave): fusión sin red
# ---------------------------------------------------------------------------

func _cloud_spent(levels: Dictionary) -> int:
	return db.meta_spent(levels)


## Un "dispositivo": su Meta con su archivo y su base de sincronización.
## Sin `achievements` los logros no pagan (cuentas exactas de la cartera).
func _cloud_device(name: String, achievements := false) -> Dictionary:
	var path := "user://progreso_nube_%s_test.cfg" % name
	DirAccess.remove_absolute(path)
	var m: Node = load("res://scripts/core/meta.gd").new()
	m.db = db
	m.path = path
	m.achievements_on = achievements
	m.load_file()
	return {"meta": m, "id": name, "base": CloudMerge.empty_blob()}


## Lo mismo que CloudSave._sync_cycle, sin red: fusiona con `server` (el blob de
## la nube o null), escribe en local y devuelve lo que queda en la nube.
func _cloud_sync(dev: Dictionary, server: Variant) -> Dictionary:
	var m: Node = dev["meta"]
	var local := {"progreso": CloudMerge.read_cfg(m.path, [])}
	var r := db.achievement_reward()
	var folded := CloudMerge.fold_local(local, dev["base"], dev["id"], _cloud_spent, r)
	var merged := CloudMerge.merge(folded, server if server != null else dev["base"], _cloud_spent, r)
	# por el JSON, como en la red
	merged = CloudMerge.from_json(CloudMerge.to_json(merged)) as Dictionary
	CloudMerge.write_cfg(m.path, merged["files"].get("progreso", {}), true)
	m.load_file()
	dev["base"] = merged
	return merged


func _cloud_free(devs: Array) -> void:
	for d in devs:
		DirAccess.remove_absolute(d["meta"].path)
		d["meta"].free()


func test_cloud_codes() -> void:
	check(CloudSave_normalize("perro-7k2f-9qxm-4htr") == "PERRO-7K2F-9QXM-4HTR", "nube: código en minúsculas")
	check(CloudSave_normalize(" Perro 7K2F 9QXM 4HTR ") == "PERRO-7K2F-9QXM-4HTR", "nube: código con espacios")
	check(CloudSave_normalize("PERRO7K2F9QXM4HTR") == "PERRO-7K2F-9QXM-4HTR", "nube: código sin guiones")
	check(CloudSave_normalize("PERRO-7K2F-9QXM") == "", "nube: código corto no vale")
	check(CloudSave_normalize("PERRO-7K2F-9QXM-4HT0") == "", "nube: el 0 no está en el alfabeto")
	check(CloudSave_normalize("GATO-7K2F-9QXM-4HTR") == "", "nube: prefijo desconocido")
	# el autoload no hace nada fuera de la web (headless)
	var cs: Node = get_root().get_node_or_null("CloudSave")
	check(cs != null and not cs.enabled and cs.status == 0, "nube: desactivada en headless sin errores")
	if cs:
		cs.sync_now()
		check(cs.status == 0, "nube: sync_now no hace nada desactivada")
	# lectura y escritura de ConfigFile con tipos que el JSON cambia
	var path := "user://nube_cfg_test.cfg"
	CloudMerge.write_cfg(path, {"a": {"n": 3, "l": PackedStringArray(["x", "y"]), "d": {"k": 2}}}, true)
	var back: Variant = CloudMerge.from_json(CloudMerge.to_json(CloudMerge.read_cfg(path, [])))
	check(back == {"a": {"n": 3, "l": ["x", "y"], "d": {"k": 2}}} and typeof(back["a"]["n"]) == TYPE_INT,
		"nube: ConfigFile -> JSON -> diccionario con enteros (%s)" % str(back))
	DirAccess.remove_absolute(path)


func CloudSave_normalize(s: String) -> String:
	return load("res://scripts/core/cloud_save.gd").normalize_code(s)


func test_cloud_merge() -> void:
	var a := _cloud_device("a")
	var b := _cloud_device("b")
	var ma: Node = a["meta"]
	var mb: Node = b["meta"]
	var first := str(db.stage_list()[0]["id"])
	var second := str(db.stage_list()[1]["id"])
	# A juega, gana 10 y compra; crea el código (sube)
	ma.add_commissions(10)
	ma.buy("vida")  # 1
	var server := _cloud_sync(a, null)
	check(ma.commissions == 9 and ma.level("vida") == 1, "nube: subir no cambia lo local (%d)" % ma.commissions)
	# B (nuevo) usa el código: lo recibe todo
	server = _cloud_sync(b, server)
	check(mb.commissions == 9 and mb.level("vida") == 1 and mb.earned_total == 10, "nube: el otro dispositivo lo recibe (%d)" % mb.commissions)
	# idempotente: otra vuelta no cambia nada
	var again := _cloud_sync(b, server)
	check(CloudMerge.to_json(again) == CloudMerge.to_json(server) and mb.commissions == 9, "nube: sincronizar dos veces no cambia nada")

	# comisiones gastadas en los dos dispositivos sin conexión
	ma.buy("vida")  # 2 -> A: 7
	mb.buy("dano")  # 1 -> B: 8
	server = _cloud_sync(a, server)
	server = _cloud_sync(b, server)
	_cloud_sync(a, server)
	var expect := 10 - _cloud_spent({"vida": 2, "dano": 1})  # 10 - 4 = 6
	check(ma.commissions == expect and mb.commissions == expect, "nube: gastado en dos dispositivos se descuenta una vez de cada compra (A %d, B %d, esperado %d)" % [ma.commissions, mb.commissions, expect])
	check(ma.level("vida") == 2 and ma.level("dano") == 1 and mb.level("vida") == 2 and mb.level("dano") == 1, "nube: las mejoras se juntan (máximo)")

	# ganadas en los dos a la vez: se suman (no máximo)
	ma.record_run({"stage": first, "victory": true, "commissions": 5})
	mb.record_run({"stage": first, "victory": false, "commissions": 3})
	server = _cloud_sync(a, server)
	server = _cloud_sync(b, server)
	_cloud_sync(a, server)
	check(ma.commissions == expect + 8 and mb.commissions == expect + 8, "nube: comisiones ganadas en dos sitios se suman (%d, %d)" % [ma.commissions, mb.commissions])
	check(ma.earned_total == 18 and mb.earned_total == 18 and ma.runs == 2 and mb.runs == 2, "nube: ganadas (%d) y partidas (%d) se suman" % [mb.earned_total, mb.runs])
	check(mb.has_won(first) and mb.is_unlocked(second), "nube: la victoria abre el mapa en el otro dispositivo")

	# la misma mejora comprada en los dos: queda una compra y se paga una vez
	var before: int = ma.commissions
	var p: int = ma.price("cadencia")
	ma.buy("cadencia")
	mb.buy("cadencia")
	server = _cloud_sync(a, server)
	server = _cloud_sync(b, server)
	_cloud_sync(a, server)
	check(ma.level("cadencia") == 1 and ma.commissions == before - p and mb.commissions == before - p,
		"nube: la misma compra en los dos se cobra una vez (%d, esperado %d)" % [ma.commissions, before - p])

	# gastarlo todo en los dos sin conexión: nunca sale dinero de la nada
	var earned: int = ma.earned_total
	ma.add_commissions(0)
	while ma.can_buy("vida"):
		ma.buy("vida")
	for id in ["area", "dano", "velocidad", "suerte", "iman", "recuperacion"]:
		while mb.can_buy(id):
			mb.buy(id)
	server = _cloud_sync(a, server)
	server = _cloud_sync(b, server)
	_cloud_sync(a, server)
	var lv: Dictionary = ma.levels
	var bal: int = earned - _cloud_spent(lv)
	check(ma.commissions == maxi(0, bal) and mb.commissions == ma.commissions, "nube: gastar dos veces lo mismo deja el saldo en %d (deuda %d), no lo duplica" % [ma.commissions, mini(0, bal)])
	# la deuda se paga con lo próximo que se gane
	var debt := -mini(0, bal)
	ma.record_run({"stage": first, "victory": false, "commissions": debt + 2})
	server = _cloud_sync(a, server)
	server = _cloud_sync(b, server)
	check(mb.commissions == maxi(0, bal) + debt + 2 - debt if bal < 0 else mb.commissions == bal + debt + 2, "nube: lo ganado paga la deuda primero (%d)" % mb.commissions)

	# reembolsar en un dispositivo vale en el otro (la época manda)
	ma.refund_all()
	var total: int = ma.commissions
	server = _cloud_sync(a, server)
	server = _cloud_sync(b, server)
	check(mb.levels.is_empty() and mb.commissions == total and ma.commissions == total, "nube: el reembolso llega al otro dispositivo sin duplicar (%d / %d)" % [mb.commissions, total])

	# las preferencias (modos elegidos) son de cada dispositivo
	ma.modes = {"limit_break": true, "slots": 2, "endless": false}
	ma.save()
	mb.modes = {"limit_break": false, "slots": 0, "endless": false}
	mb.save()
	server = _cloud_sync(a, server)
	server = _cloud_sync(b, server)
	check(not bool(mb.modes.get("limit_break")) and int(mb.modes.get("slots")) == 0, "nube: los modos elegidos se quedan en cada dispositivo")
	_cloud_free([a, b])

	# un dispositivo con progreso propio se vincula a otro código: se suman
	var c := _cloud_device("c")
	var d := _cloud_device("d")
	c["meta"].add_commissions(4)
	d["meta"].add_commissions(6)
	d["meta"].buy("vida")
	var srv := _cloud_sync(c, null)
	srv = _cloud_sync(d, srv)
	_cloud_sync(c, srv)
	check(c["meta"].commissions == 9 and d["meta"].commissions == 9 and c["meta"].level("vida") == 1, "nube: vincular con progreso propio suma las dos carteras (%d)" % c["meta"].commissions)
	_cloud_free([c, d])


## Campos que este cliente no conoce (los logros que vengan, por ejemplo): se
## fusionan con la regla genérica y no se pierden aunque Meta no los guarde.
func test_cloud_merge_unknown_fields() -> void:
	var la := {"v": 1, "files": {"progreso": {"logros": {"bajas_arma": {"lanza": 500, "fuego": 10}, "conseguidos": {"x": true, "z": false}, "lema": "", "nuevo_contador": 7}},
		"ajustes": {"guia": {"conseguidas": ["f1", "f2"]}}}, "ledger": {}, "epochs": {}}
	var lb := {"v": 1, "files": {"progreso": {"logros": {"bajas_arma": {"lanza": 300, "hacha": 20}, "conseguidos": {"y": true, "z": true}, "lema": "hola"}, "otra_seccion": {"k": 1}},
		"ajustes": {"guia": {"conseguidas": ["f2", "f3"]}}}, "ledger": {}, "epochs": {}}
	var m := CloudMerge.merge(la, lb, _cloud_spent)
	var lg: Dictionary = m["files"]["progreso"]["logros"]
	check(lg["bajas_arma"] == {"lanza": 500, "fuego": 10, "hacha": 20}, "nube: contadores de logros desconocidos con máximo (%s)" % str(lg["bajas_arma"]))
	check(lg["conseguidos"] == {"x": true, "y": true, "z": true}, "nube: logros conseguidos con OR")
	check(lg["lema"] == "hola" and lg["nuevo_contador"] == 7, "nube: texto vacío toma el otro; clave solo en un lado se queda")
	check(m["files"]["progreso"]["otra_seccion"] == {"k": 1}, "nube: una sección desconocida se conserva")
	check(m["files"]["ajustes"]["guia"]["conseguidas"] == ["f1", "f2", "f3"], "nube: fusiones descubiertas con unión")
	var m2 := CloudMerge.merge(lb, la, _cloud_spent)
	check(m2["files"]["progreso"]["logros"]["bajas_arma"] == lg["bajas_arma"] and m2["files"]["progreso"]["logros"]["conseguidos"] == lg["conseguidos"],
		"nube: la fusión genérica no depende del orden")
	# un cliente viejo (su Meta no guarda la sección) no la borra de la nube
	var e := _cloud_device("e")
	var srv := _cloud_sync(e, m)
	e["meta"].add_commissions(1)  # Meta.save rehace el archivo sin "logros"
	srv = _cloud_sync(e, srv)
	check(srv["files"]["progreso"].has("logros") and srv["files"]["progreso"]["logros"]["bajas_arma"]["lanza"] == 500,
		"nube: lo que el cliente no conoce sobrevive a sus guardados")
	_cloud_free([e])


## Logros en dos dispositivos: contadores con máximo, conseguidos con unión y
## el premio de cada logro cobrado una sola vez aunque salga en los dos.
func test_cloud_merge_achievements() -> void:
	var r := db.achievement_reward()
	var a := _cloud_device("la", true)
	var b := _cloud_device("lb", true)
	var ma: Node = a["meta"]
	var mb: Node = b["meta"]
	var first := str(db.stage_list()[0]["id"])
	var ch := str(db.character_list()[0]["id"])
	var server := _cloud_sync(a, null)
	server = _cloud_sync(b, server)
	# los dos juegan sin conexión: los dos consiguen «primera partida» (y algún otro)
	ma.record_run({"stage": first, "character": ch, "victory": false, "commissions": 2, "kills": 50, "time": 100.0})
	mb.record_run({"stage": first, "character": ch, "victory": false, "commissions": 3, "kills": 70, "time": 80.0})
	var both := {}
	for id in ma.ach_done:
		if mb.ach_done.has(id):
			both[id] = true
	check(both.has("partidas_1") and ma.commissions == 2 + r * ma.ach_done.size(), "nube/logros: los dos consiguen la primera partida y la cobran (%d)" % ma.commissions)
	var union: Dictionary = ma.ach_done.duplicate()
	union.merge(mb.ach_done)
	server = _cloud_sync(a, server)
	server = _cloud_sync(b, server)
	_cloud_sync(a, server)
	var expect: int = 5 + r * union.size()
	check(ma.commissions == expect and mb.commissions == expect,
		"nube/logros: un logro de los dos se cobra una vez (A %d, B %d, esperado %d; sin arreglo serían %d)" % [ma.commissions, mb.commissions, expect, 5 + r * (ma.ach_done.size() + mb.ach_done.size())])
	check(ma.earned_total == expect and mb.earned_total == expect, "nube/logros: «ganadas» cuenta cada premio una vez (%d)" % mb.earned_total)
	check(ma.ach_done.size() == union.size() and mb.ach_done.size() == union.size(), "nube/logros: los conseguidos se juntan (unión)")
	check(mb.stat("kills") == 70 and ma.stat("kills") == 70 and ma.stat("max_survive:" + ch) == 100,
		"nube/logros: contadores con máximo (bajas %d, aguante %d)" % [ma.stat("kills"), ma.stat("max_survive:" + ch)])
	# un logro solo en un dispositivo llega al otro con su comisión, una vez
	var before: int = mb.commissions
	var n0: int = ma.ach_done.size()
	ma.record_run({"stage": first, "character": ch, "victory": true, "commissions": 0, "kills": 1, "time": 600.0})
	var new_a: int = ma.ach_done.size() - n0
	server = _cloud_sync(a, server)
	server = _cloud_sync(b, server)
	check(new_a > 0 and mb.commissions == before + r * new_a and mb.ach_done.size() == ma.ach_done.size(),
		"nube/logros: lo conseguido en A llega a B con su premio (%d nuevos, B %d)" % [new_a, mb.commissions])
	# idempotente y sin volver a pagar al recargar o al comprobar otra vez
	var again := _cloud_sync(b, server)
	check(CloudMerge.to_json(again) == CloudMerge.to_json(server), "nube/logros: sincronizar otra vez no cambia nada")
	var c0: int = mb.commissions
	mb.buy("no_existe")
	mb.check_run({})
	check(mb.commissions == c0, "nube/logros: los logros recibidos no se vuelven a pagar")
	# gastar tras recibir logros: la cuenta sigue cuadrando en los dos
	mb.buy("vida")
	server = _cloud_sync(b, server)
	_cloud_sync(a, server)
	check(ma.commissions == mb.commissions and ma.level("vida") == 1, "nube/logros: comprar tras fusionar cuadra en los dos (%d)" % ma.commissions)
	_cloud_free([a, b])


## Un guardado malicioso en el servidor (tipos raros, números enormes o
## infinitos, claves inesperadas o con caracteres de control, anidamiento) no
## rompe la fusión ni lo que Meta lee; uno normal pasa por sanitize sin cambios.
func test_cloud_sanitize() -> void:
	var a := _cloud_device("sa", true)
	var ma: Node = a["meta"]
	ma.add_commissions(5)
	ma.buy("vida")
	var good := _cloud_sync(a, null)
	check(CloudMerge.to_json(CloudMerge.sanitize(good)) == CloudMerge.to_json(good), "nube/saneado: un guardado normal no cambia")

	var deep_list: Variant = [1]
	for i in 10:
		deep_list = [deep_list]
	var evil: Variant = CloudMerge.from_json(JSON.stringify({
		"v": 1,
		"files": {
			"progreso": {
				"cartera": {"comisiones": "muchas", "ganadas": [1, 2], "partidas": {"x": 1}},
				"mejoras": {"compras": {"vida": "9", "dano": 1.0e300}},
				"mapas": {"ganados": 7},
				"modos": {"elegidos": ["limit_break"]},
				"logros": {"progreso": {"kills": {"a": 1}}, "hechos": [1, {"x": 2}, "primer_mitin"]},
				"x]
[y": {"k": 1},
				"raro": {"k
=Object(Node)": 1, "lista": deep_list, "texto": "x".repeat(5000)},
			},
			"ajustes": {"guia": {"conseguidas": "todas"}, "video": {"pantalla": true}},
			"otro": {"s": {"k": 1}},
		},
		"ledger": {
			"progreso/cartera/comisiones": {"mal": [1.0e300, -5], "roto": "x", "corto": [1], "bien": [3, 1]},
			"progreso/otra/cosa": {"d": [1, 1]},
		},
		"epochs": {"progreso/mejoras/compras": -3},
		"__proto__": {"x": 1},
	}).replace("1e+300", "1e999"))
	var clean := CloudMerge.sanitize(evil)
	var prog: Dictionary = clean["files"].get("progreso", {})
	check(not prog.get("cartera", {}).has("comisiones") and not prog.get("cartera", {}).has("ganadas")
		and not prog.get("cartera", {}).has("partidas"), "nube/saneado: la cartera con tipos raros se descarta")
	check(not prog.get("mejoras", {}).has("compras") or typeof(prog["mejoras"]["compras"]) == TYPE_DICTIONARY, "nube/saneado: mejoras siempre diccionario")
	check(not prog.get("mapas", {}).has("ganados") and not prog.get("modos", {}).has("elegidos"), "nube/saneado: mapas y modos de tipo erróneo se descartan")
	check(not prog.has("x]
[y") and not clean["files"].has("otro") and not clean["files"].get("ajustes", {}).has("video"), "nube/saneado: secciones y archivos inesperados fuera")
	check(not prog.get("raro", {}).has("k
=Object(Node)"), "nube/saneado: claves con caracteres de control fuera")
	check(_nesting(prog.get("raro", {}).get("lista", [])) <= CloudMerge.MAX_DEPTH, "nube/saneado: anidamiento acotado (%d)" % _nesting(prog.get("raro", {}).get("lista", [])))
	check(str(prog.get("raro", {}).get("texto", "")).length() <= CloudMerge.MAX_STR, "nube/saneado: textos acotados")
	check(not clean["files"].get("ajustes", {}).get("guia", {}).has("conseguidas"), "nube/saneado: la guía debe ser una lista de textos")
	var led: Dictionary = clean["ledger"].get("progreso/cartera/comisiones", {})
	check(led.size() == 2 and led.has("mal") and led["bien"] == [3, 1] and led["mal"] == [CloudMerge.MAX_NUM, 0], "nube/saneado: ledger solo con entradas [n, n] válidas y acotadas (%s)" % [led])
	check(not clean["ledger"].has("progreso/otra/cosa") and not clean["epochs"].has("progreso/mejoras/compras") and not clean.has("__proto__"), "nube/saneado: ledger, épocas y claves de arriba desconocidas fuera")
	check(typeof(CloudMerge.sanitize("hola")) == TYPE_DICTIONARY and CloudMerge.sanitize(null)["files"].is_empty(), "nube/saneado: algo que no es un diccionario da un guardado vacío")
	# números enormes acotados, nunca negativos por desbordamiento
	var big := CloudMerge.sanitize({"files": {"progreso": {"cartera": {"comisiones": 1.0e30}}}, "ledger": {"progreso/cartera/comisiones": {"d": [1.0e30, 0]}}})
	check(int(big["files"]["progreso"]["cartera"]["comisiones"]) == CloudMerge.MAX_NUM and big["ledger"]["progreso/cartera/comisiones"]["d"][0] == CloudMerge.MAX_NUM, "nube/saneado: números enormes acotados")
	# fusionar lo malicioso con lo bueno no rompe nada y Meta lee valores sanos
	var merged := _cloud_sync(a, clean)
	ma.load_file()
	check(ma.commissions >= 0 and ma.commissions <= 4 * CloudMerge.MAX_NUM and ma.level("vida") >= 1, "nube/saneado: tras fusionar, Meta carga valores sanos (%d)" % ma.commissions)
	check(typeof(merged["files"]["progreso"]["mejoras"]["compras"]) == TYPE_DICTIONARY, "nube/saneado: la fusión conserva las mejoras")
	# compras disparatadas pero numéricas (pasan el saneado): Meta y lo gastado
	# se quedan en el tope de cada mejora, sin bucles enormes
	var huge := CloudMerge.sanitize({"files": {"progreso": {"mejoras": {"compras": {"blindaje": 999999999, "recuento": 500000}}}}})
	check(int(huge["files"]["progreso"]["mejoras"]["compras"]["blindaje"]) == 999999999, "nube/saneado: un número de compras válido pasa (el tope lo pone Meta)")
	_cloud_sync(a, huge)
	check(ma.level("blindaje") == db.meta_max_level("blindaje") and ma.level("recuento") == db.meta_max_level("recuento")
		and ma.spent() == db.meta_spent({"vida": ma.level("vida"), "blindaje": db.meta_max_level("blindaje"), "recuento": db.meta_max_level("recuento")}),
		"nube/saneado: las compras de más se quedan en el tope (%d, %d)" % [ma.level("blindaje"), ma.level("recuento")])
	_cloud_free([a])


## Las mejoras nuevas de la tienda (0.13: una por estadística y re-rolls) se
## fusionan como las de siempre: máximo por id, y la cartera no se duplica.
func test_cloud_merge_new_upgrades() -> void:
	var a := _cloud_device("nu_a")
	var b := _cloud_device("nu_b")
	var ma: Node = a["meta"]
	var mb: Node = b["meta"]
	ma.add_commissions(10)
	var server := _cloud_sync(a, null)
	server = _cloud_sync(b, server)
	check(mb.commissions == 10, "nube/mejoras nuevas: el segundo dispositivo ve las 10 (%d)" % mb.commissions)
	check(ma.buy("blindaje") and ma.buy("recuento") and ma.buy("recuento"), "nube/mejoras nuevas: A compra blindaje y 2 re-rolls (1+1+2)")
	check(mb.buy("dietas") and mb.buy("cantidad"), "nube/mejoras nuevas: B compra regeneración y proyectil (1+1)")
	server = _cloud_sync(a, server)
	server = _cloud_sync(b, server)
	server = _cloud_sync(a, server)
	for m: Node in [ma, mb]:
		check(m.level("blindaje") == 1 and m.level("recuento") == 2 and m.level("dietas") == 1 and m.level("cantidad") == 1,
			"nube/mejoras nuevas: las cuatro compras en los dos (%s)" % str(m.levels))
		check(m.commissions == 10 - 4 - 2, "nube/mejoras nuevas: la cartera descuenta lo de los dos, sin duplicar (%d)" % m.commissions)
	var w := World.new()
	_worlds.append(w)
	w.setup(db, "perro_farsez", str(db.stage_list()[0]["id"]), 1, mb.levels)
	check(w.rerolls == 5 and is_equal_approx(float(w.stats["armor"]), float(db.base_stats("perro_farsez")["armor"]) + 1.0),
		"nube/mejoras nuevas: la partida del otro dispositivo las aplica (%d re-rolls)" % w.rerolls)
	_cloud_free([a, b])


func _nesting(v: Variant) -> int:
	if typeof(v) == TYPE_ARRAY:
		var m := 0
		for x in v:
			m = maxi(m, _nesting(x))
		return m + 1
	return 0


## Entrar con Google teniendo código: se funden el código, la cuenta (con lo de
## otro dispositivo) y lo de aquí sin duplicar comisiones ni perder nada.
func test_cloud_google_link() -> void:
	var a := _cloud_device("g_a", true)
	var b := _cloud_device("g_b", true)
	var phone := _cloud_device("g_c", true)
	var ma: Node = a["meta"]
	var mb: Node = b["meta"]
	var mc: Node = phone["meta"]
	var reward := db.achievement_reward()
	# A y B comparten código; C ya usaba la cuenta de Google
	ma.add_commissions(10)
	ma.buy("vida")
	var code_save := _cloud_sync(a, null)
	code_save = _cloud_sync(b, code_save)
	mb.add_commissions(4)
	code_save = _cloud_sync(b, code_save)  # A aún no lo ha visto
	mc.add_commissions(7)
	var account := _cloud_sync(phone, null)
	# A entra con Google: primero su código (CloudSave._merge_code) y luego la cuenta
	_cloud_sync(a, code_save)
	account = _cloud_sync(a, account)
	var total := 10 + 4 + 7 - _cloud_spent({"vida": 1})
	check(ma.commissions == total and ma.level("vida") == 1, "nube/google: código + cuenta + local sin duplicar (%d, esperado %d)" % [ma.commissions, total])
	# repetir la entrada (reintento) no cambia nada
	_cloud_sync(a, code_save)
	var again := _cloud_sync(a, account)
	check(ma.commissions == total and CloudMerge.to_json(again) == CloudMerge.to_json(account), "nube/google: entrar dos veces no cambia nada (%d)" % ma.commissions)
	# B entra después con la misma cuenta y el mismo código: tampoco se duplica
	_cloud_sync(b, code_save)
	account = _cloud_sync(b, account)
	_cloud_sync(phone, account)
	check(mb.commissions == total and mc.commissions == total, "nube/google: el segundo dispositivo tampoco duplica (B %d, C %d)" % [mb.commissions, mc.commissions])
	# un logro conseguido en dos sitios antes de entrar se cobra una vez
	var d := _cloud_device("g_d", true)
	var e := _cloud_device("g_e", true)
	for dev in [d, e]:
		dev["meta"].record_run({"stage": str(db.stage_list()[0]["id"]), "character": "perro_farsez", "kills": 5000, "time": 120.0})
	var one: int = d["meta"].commissions
	check(one > 0 and one == reward * d["meta"].ach_done.size(), "nube/google: hay logros que cobrar (%d)" % one)
	var shared := _cloud_sync(d, null)
	_cloud_sync(e, shared)
	check(e["meta"].commissions == one, "nube/google: los logros repetidos se cobran una vez (%d, esperado %d)" % [e["meta"].commissions, one])
	_cloud_free([a, b, phone, d, e])


## Qué identidad usa CloudSave: rutas, cabeceras y estado guardado.
func test_cloud_identity() -> void:
	var cs: Node = load("res://scripts/core/cloud_save.gd").new()
	cs.path = "user://nube_identidad_test.cfg"
	DirAccess.remove_absolute(cs.path)
	cs.load_state()
	check(not cs.is_linked() and cs._id_headers().is_empty(), "nube/identidad: sin nada, sin identidad")
	cs.code = "PERRO-7K2F-9QXM-4HTR"
	check(cs.is_linked() and cs._save_route() == "/api/save/PERRO-7K2F-9QXM-4HTR", "nube/identidad: ruta del código")
	check(cs._id_headers() == PackedStringArray(["X-Anotop-Code: PERRO-7K2F-9QXM-4HTR"]), "nube/identidad: cabecera del código")
	cs.google = true
	cs.code_merged = true
	check(cs.is_linked() and cs._save_route() == "/api/save/me" and cs._id_headers().is_empty(), "nube/identidad: con Google, solo la cookie")
	cs.save_state()
	cs.google = false
	cs.code_merged = false
	cs.load_state()
	check(cs.google and cs.code_merged and cs.code == "PERRO-7K2F-9QXM-4HTR", "nube/identidad: el modo Google se recuerda")
	cs._leave_google()
	check(not cs.google and cs.code == "PERRO-7K2F-9QXM-4HTR", "nube/identidad: al cerrar sesión queda el código")
	DirAccess.remove_absolute(cs.path)
	cs.free()


## El cliente no pasa de la regla WAF: 10 peticiones cada 10 s.
func test_cloud_throttle() -> void:
	var cs: GDScript = load("res://scripts/core/cloud_save.gd")
	var sent: Array = []
	var log: Array = []
	var now := 0
	for i in 40:
		now += cs.throttle_wait(sent, now)
		check(cs.throttle_wait(sent, now) == 0, "nube/límite: tras esperar se puede (%d)" % i)
		sent.append(now)
		log.append(now)
	var worst := 0
	for t in log:
		worst = maxi(worst, log.filter(func(x): return x >= t and x < t + 10000).size())
	check(worst <= 8, "nube/límite: como mucho %d peticiones en 10 s" % worst)


## Pantalla de clasificación: pestañas, filas, posición propia y datos raros.
func test_leaderboard_ui(menu: Node) -> void:
	check(menu.find_children("*", "Button", true, false).any(func(b): return b.text == "Clasificación"), "clasificación: botón en el menú")
	var s: Control = load("res://scenes/leaderboard.tscn").instantiate()
	get_root().add_child(s)
	check(s._tabs.size() == db.character_list().size() + 1 and s._tabs.has("global"), "clasificación: Global y una pestaña por candidato")
	for c in db.character_list():
		check(s.TAB_NAMES.has(str(c["id"])), "clasificación: nombre corto de %s" % c["id"])
	check("web" in s._msg.text, "clasificación: fuera de la web lo dice (%s)" % s._msg.text)
	var row := {"nickname": "Ana", "time": 600, "kills": 1234, "character": "perro_farsez", "stage": "la_moncloa", "limit_break": true, "slots": 2}
	var vals: Array = s._values("1º", row)
	check(vals[2] == "10:00" and vals[3] == "1234" and vals[4] == "Farsez" and vals[6] == "Limit · -2 huecos", "clasificación: fila (%s)" % str(vals))
	s._clear()
	var many: Array = []
	for i in 130:
		many.append(row)
	many.append("basura")
	var me := row.duplicate()
	me["rank"] = 142
	s._fill({"rows": many, "me": me})
	check(s._rows.get_child_count() == 100, "clasificación: como mucho 100 filas (%d)" % s._rows.get_child_count())
	check(s._mine.get_child_count() == 1 and s._mine.get_child(0).get_child(0).text == "142º", "clasificación: tu puesto aunque quede fuera")
	s._clear()
	s._fill({"rows": [], "me": null})
	check(s._rows.get_child_count() == 1 and s._mine.get_child_count() == 1, "clasificación: tabla vacía y sin marca propia")
	s.free()
