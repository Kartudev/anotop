extends SceneTree
## Tests headless del sistema de datos, eventos, cartas y poderes.
## Ejecutar desde la raíz del repo:
##   godot --headless --path game --script res://tests/run_tests.gd
## Sale con código 1 si algo falla.

var failures := 0
var checks := 0


func _init() -> void:
	var db := GameData.new().load_all()
	_test_data(db)
	_test_vocabulary(db)
	_test_basic_combat(db)
	_test_power_victimismo(db)
	_test_power_hemeroteca(db)
	_test_events_coverage(db)
	_test_full_auto_combats(db)
	_test_run_progression(db)
	print("\n%d comprobaciones, %d fallos" % [checks, failures])
	quit(1 if failures > 0 else 0)


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		printerr("FALLO: " + what)


func _combat(db: GameData, char_id: String, deck_ids: Array, enemies: Array, seed_value := 1) -> Combat:
	var deck: Array[CardInstance] = []
	for id in deck_ids:
		deck.append(db.make_card(id))
	var c := Combat.new(db, seed_value)
	c.setup(db.characters[char_id], deck, enemies)
	return c


func _test_data(db: GameData) -> void:
	ok(db.errors.is_empty(), "sin errores de carga: %s" % [db.errors])
	ok(db.warnings.is_empty(), "sin avisos de validación: %s" % [db.warnings])
	ok(db.cards.size() >= 12, "al menos 12 cartas (hay %d)" % db.cards.size())
	ok(db.characters.size() == 4, "4 personajes")
	ok(db.acts.size() == 3, "3 actos")
	ok(str(db.acts[0].get("name")) == "Las calles", "acto 1 = Las calles")
	for a in db.acts:
		for lv in a["levels"]:
			ok(ResourceLoader.exists(lv["background"]), "fondo existe: %s" % lv["background"])
	for ch in db.characters.values():
		ok(ResourceLoader.exists(ch["portrait"]), "retrato existe: %s" % ch["portrait"])
	for e in db.enemies.values():
		ok(ResourceLoader.exists(e["sprite"]), "sprite existe: %s" % e["sprite"])
	var power_count := 0
	for c in db.cards.values():
		if c.data.get("type") == "power":
			power_count += 1
	ok(power_count >= 1, "hay al menos una carta de poder")


func _test_vocabulary(db: GameData) -> void:
	var c := Combat.new(db)
	var impl := c.implemented_actions()
	for a in db.vocab["actions"]:
		ok(impl.has(a), "acción del vocabulario implementada: " + a)
	for a in impl:
		ok(db.vocab["actions"].has(a), "acción implementada documentada en el vocabulario: " + a)
	var names := CombatEvent.all_names()
	for n in names:
		ok(db.vocab["events"].has(n), "evento documentado en el vocabulario: " + n)
	for n in db.vocab["events"]:
		ok(names.has(n), "evento del vocabulario existe en CombatEvent.Type: " + n)


func _test_basic_combat(db: GameData) -> void:
	var c := _combat(db, "perro_farsez", ["rueda_de_prensa", "rueda_de_prensa", "bulo_viral", "cordon_sanitario", "puerta_giratoria"], ["tertuliano"])
	c.start()
	ok(c.hand.size() == 5, "roba 5 cartas")
	ok(c.energy == 3, "empieza con 3 de energía")
	var e := c.enemies[0]
	var bulo := _find(c.hand, "bulo_viral")
	ok(c.play_card(bulo, e), "juega Bulo viral")
	ok(e.status("vulnerable") == 2, "aplica Vulnerable 2")
	ok(e.hp == 38 - 4, "Bulo hace 4 de daño (hp=%d)" % e.hp)
	var rueda := _find(c.hand, "rueda_de_prensa")
	c.play_card(rueda, e)
	ok(e.hp == 34 - 9, "Rueda con Vulnerable hace 9 (hp=%d)" % e.hp)
	var cord := _find(c.hand, "cordon_sanitario")
	c.play_card(cord)
	ok(c.player.block == 7, "Cordón da 7 de bloqueo")
	var pg := _find(c.hand, "puerta_giratoria")
	c.play_card(pg)
	ok(c.exhaust_pile.size() == 1, "Puerta giratoria se agota")
	ok(c.energy == 2, "energía 3-1-1-1+2 = 2 (es %d)" % c.energy)
	c.end_turn()
	# El tertuliano ataca 7: lo absorbe el bloqueo
	ok(c.player.hp == 70, "bloqueo absorbe el ataque (hp=%d)" % c.player.hp)
	ok(c.bus.count(CombatEvent.Type.BLOCK_LOST) >= 1, "evento block_lost")
	ok(c.turn == 2, "turno 2")
	ok(e.status("vulnerable") == 1, "Vulnerable decae al final del turno enemigo")


func _test_power_victimismo(db: GameData) -> void:
	var c := _combat(db, "perro_farsez", ["victimismo", "victimismo", "victimismo", "victimismo", "victimismo"], ["troll", "troll"], 7)
	c.start()
	var v := _find(c.hand, "victimismo")
	ok(c.play_card(v), "juega Victimismo (poder, sin objetivo)")
	ok(c.player.powers.size() == 1, "el poder queda activo")
	ok(not c.discard_pile.has(v), "un poder no va al descarte")
	var before := 0
	for e in c.enemies:
		before += e.hp
	# el jugador recibe daño directo de un troll -> el poder dispara 4 de daño
	c.deal_damage(c.enemies[0], c.player, 5, false)
	var after := 0
	for e in c.enemies:
		after += e.hp
	ok(before - after == 4, "Victimismo hace 4 de daño a un enemigo aleatorio (%d -> %d)" % [before, after])
	ok(c.bus.count(CombatEvent.Type.POWER_TRIGGERED) == 1, "power_triggered emitido una vez")
	# daño totalmente bloqueado: no dispara (condición hp_lost > 0)
	c.gain_block(c.player, 50)
	c.deal_damage(c.enemies[0], c.player, 5, false)
	ok(c.bus.count(CombatEvent.Type.POWER_TRIGGERED) == 1, "daño bloqueado no dispara Victimismo")
	# daño a un enemigo no dispara (condición event.target == owner)
	c.deal_damage(c.player, c.enemies[1], 1, false)
	ok(c.bus.count(CombatEvent.Type.POWER_TRIGGERED) == 1, "daño a enemigos no dispara Victimismo")


func _test_power_hemeroteca(db: GameData) -> void:
	var c := _combat(db, "almendro_trunez_frijol", ["hemeroteca", "rueda_de_prensa", "rueda_de_prensa", "rueda_de_prensa", "rueda_de_prensa", "rueda_de_prensa"], ["inquilino"], 3)
	c.energy_per_turn = 10
	c.start()
	var h := _find(c.hand, "hemeroteca")
	if h == null:
		c.add_card(db.make_card("hemeroteca"), "hand")
		h = _find(c.hand, "hemeroteca")
	c.play_card(h)
	var plays := 0
	while _find(c.hand, "rueda_de_prensa") != null and plays < 4:
		c.play_card(_find(c.hand, "rueda_de_prensa"), c.enemies[0])
		plays += 1
	ok(c.player.block == mini(plays, 3) * 2, "Hemeroteca: +2 bloqueo por ataque, máx 3 por turno (block=%d, ataques=%d)" % [c.player.block, plays])


func _test_events_coverage(db: GameData) -> void:
	# Fuerza varios eventos con efectos directos y comprueba payloads tipados.
	var c := _combat(db, "fumada_colgau", ["pasar_la_pelota", "rueda_de_prensa", "rueda_de_prensa", "rueda_de_prensa", "rueda_de_prensa", "rueda_de_prensa", "cordon_sanitario"], ["cacique"], 11)
	var seen := {}
	c.bus.event_emitted.connect(func(e): seen[e.name()] = e)
	c.start()
	var ctx := {"owner": c.player, "card": null, "chosen": c.enemies[0], "event": null, "power": null}
	c.run_effects([
		{"action": "heal", "target": "self", "amount": 5},
		{"action": "lose_hp", "target": "self", "amount": 3},
		{"action": "heal", "target": "self", "amount": 2},
		{"action": "discard", "amount": 1},
		{"action": "exhaust", "amount": 1},
		{"action": "add_card", "card": "rueda_de_prensa", "pile": "hand"},
		{"action": "upgrade", "amount": 1},
		{"action": "apply_status", "target": "chosen_enemy", "status": "weak", "amount": 1},
		{"action": "remove_status", "target": "chosen_enemy", "status": "weak"},
		{"action": "lose_energy", "amount": 1},
		{"action": "summon", "enemy": "troll"},
	], ctx)
	c.end_turn()
	for n in ["combat_start", "player_turn_start", "player_turn_end", "enemy_turn_start", "enemy_turn_end",
			"card_drawn", "card_discarded", "card_exhausted", "card_added", "card_upgraded", "hp_lost", "healed",
			"energy_gained", "energy_spent", "status_applied", "status_changed", "status_removed",
			"enemy_spawned", "intent_set"]:
		ok(seen.has(n), "se emite el evento " + n)
	var hp_ev = seen.get("hp_lost")
	ok(hp_ev is Ev.Hp, "hp_lost tiene payload tipado Ev.Hp")
	ok(c.enemies.size() >= 2, "se invocó un enemigo")
	# barajar: vaciar mazo y robar
	c.draw_pile.clear()
	c.discard_pile.append(db.make_card("rueda_de_prensa"))
	c.draw_cards(1)
	ok(seen.has("deck_shuffled"), "se emite deck_shuffled")
	# daño + muerte + fin de combate
	for e in c.enemies:
		c.deal_damage(c.player, e, 999, false)
	ok(seen.has("damage") and seen["damage"] is Ev.Damage, "damage con payload Ev.Damage")
	ok(seen.has("unit_died"), "se emite unit_died")
	ok(seen.has("combat_end") and seen["combat_end"].victory, "combat_end con victoria")
	ok(c.over and c.victory, "combate terminado en victoria")


func _test_full_auto_combats(db: GameData) -> void:
	# Cada personaje juega el primer nivel de cada acto con una IA tonta.
	for ch_id in db.characters:
		for a in db.acts:
			var lv: Dictionary = a["levels"][0]
			var deck_ids: Array = db.characters[ch_id]["starting_deck"]
			var c := _combat(db, ch_id, deck_ids, lv["enemies"], 5)
			c.start()
			var guard := 0
			while not c.over and guard < 60:
				var played := true
				while played and not c.over:
					played = false
					for card in c.hand.duplicate():
						var tgt: Unit = null
						if not c.alive_enemies().is_empty():
							tgt = c.alive_enemies()[0]
						if c.can_play(card, tgt if card.needs_target() else null):
							c.play_card(card, tgt)
							played = true
							break
				c.end_turn()
				guard += 1
			ok(c.over, "%s vs %s termina (turnos=%d)" % [ch_id, lv["id"], c.turn])


func _test_run_progression(db: GameData) -> void:
	var run: Node = load("res://scripts/core/run_state.gd").new()
	run.data_override = db
	run.start("sanvago_abrahamscal")
	ok(run.current_act().get("id") == "act1" and run.level_index == 0, "el run empieza en el Acto 1, nivel 1")
	ok(run.build_deck().size() == 10, "mazo inicial de Sanvago: 10 cartas")
	var steps: Array[String] = []
	for i in 20:
		var r: String = run.advance()
		steps.append(r)
		if r == "victory":
			break
	ok(steps == ["level", "level", "act", "level", "level", "act", "level", "level", "victory"], "progresión 3 actos x 3 niveles: %s" % [steps])
	ok(run.card_rewards(3).size() == 3, "3 cartas de recompensa")
	run.free()


func _find(arr: Array[CardInstance], id: String) -> CardInstance:
	for c in arr:
		if c.id() == id:
			return c
	return null
