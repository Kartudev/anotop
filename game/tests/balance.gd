extends SceneTree
## Informe de equilibrio (no es un test, no falla):
##   godot --headless --path game --script res://tests/balance.gd [-- --secs=600 --seeds=2 --seed0=100 --char=perro_farsez]
##     --stage=<fase>            juega ese mapa (por defecto el primero)
##     --meta=<compras>          con todas las mejoras permanentes compradas n veces
##     --meta=vida:2,dano:1...   o con esas compras concretas
##     --modos=limit_break,slots:3,endless   con esos modos de partida (ilimitado:
##                               sube --secs para pasar de los 10 min)
## Juega partidas enteras con el bot de los tests (elige siempre la primera
## mejora) y saca, minuto a minuto, enemigos vivos, nivel, vida, bajas y coste
## del tick. Sirve para ajustar las curvas de data/stages/<fase>.json.

const Tests := preload("res://tests/run_tests.gd")


func _initialize() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	var secs := int(args.get("secs", 600))
	var seeds := int(args.get("seeds", 1))
	var seed0 := int(args.get("seed0", 100))
	var db := GameData.new().load_all()
	var stage := str(args.get("stage", db.stage_list()[0]["id"]))
	var meta := {}
	var spec := str(args.get("meta", ""))
	if spec.is_valid_int():
		for u in db.meta_upgrades():
			meta[str(u["id"])] = int(spec)
	else:
		for part in spec.split(",", false):
			var kv := part.split(":")
			meta[kv[0]] = int(kv[1]) if kv.size() > 1 else 1
	var modes := {}
	for part in str(args.get("modos", "")).split(",", false):
		var kv := part.split(":")
		modes[kv[0]] = int(kv[1]) if kv.size() > 1 else true
	print("Mapa %s · mejoras permanentes %s · modos %s" % [stage, str(meta), str(modes)])
	var bot = Tests.new()
	var survived := 0
	var endless_t: Array = []
	var runs := 0
	for ch in db.character_list():
		if args.has("char") and str(ch["id"]) != str(args["char"]):
			continue
		for s in seeds:
			var w := World.new()
			# como en el juego: elige arma inicial (regla simple: la emblemática si sale)
			w.choose_start = true
			w.setup(db, str(ch["id"]), stage, seed0 + s, meta, modes)
			w.pick_start(w.auto_start_id())
			print("%s (semilla %d)" % [ch["id"], seed0 + s])
			print("   min  vivos  máx  nivel  vida  bajas  papeletas  recicl.  ms/tick  ms máx")
			var peak := 0
			var acc_us := 0
			var worst_us := 0
			var ticks := 0
			var ultra_at := -1
			var lb_at := -1
			for i in 60 * secs:
				var t0 := Time.get_ticks_usec()
				w.step(1.0 / 60.0, bot.bot_move(w, i))
				var us := Time.get_ticks_usec() - t0
				acc_us += us
				worst_us = maxi(worst_us, us)
				ticks += 1
				peak = maxi(peak, w.e_count)
				while w.pending_levels > 0:
					w.apply_choice(w.build_choices()[0])
				while w.pending_chests > 0:
					w.open_chest()
				if ultra_at < 0 and w.get_weapon(w.ultra_id()) != null:
					ultra_at = int(w.time)
				if lb_at < 0 and w.weapons.any(func(x): return x.lb_total() > 0):
					lb_at = int(w.time)
				if (i + 1) % 3600 == 0 or w.over:
					print("  %4.1f  %5d  %4d  %5d  %4.0f  %5d  %9d  %7d  %7.2f  %6.1f" % [w.time / 60.0, w.e_count, peak,
						w.level, w.hp, w.kills, w.g_count, w.recycled, acc_us / 1000.0 / ticks, worst_us / 1000.0])
					peak = 0
					acc_us = 0
					worst_us = 0
					ticks = 0
				if w.over:
					break
			runs += 1
			if w.victory or not w.over:
				survived += 1
			if w.endless:
				endless_t.append(int(w.time))
			var how := "GANA" if w.victory else ("MUERE" if w.over else "SIGUE VIVO")
			if w.endless and w.victory:
				how = "PASA EL FINAL Y CAE" if w.over else "SIGUE VIVO (ilimitado)"
			print("  => %s a los %d s (le tumba: %s); ultra: %s; jefes %d, comisiones %d" % [how, int(w.time), w.killer,
				("a los %d s" % ultra_at) if ultra_at >= 0 else "no", w.boss_kills, w.commissions])
			if w.limit_break:
				print("     limit break: %s (primero a los %s)" % [str(w.result()["limit"]), ("%d s" % lb_at) if lb_at >= 0 else "nunca"])
			var names: Array = []
			for wp in w.weapons:
				names.append("%s%s:%d" % ["*" if GameData.is_common(wp.def) else "", wp.id, wp.level])
			print("     armas (* = común): " + ", ".join(names))
			w.free()
	print("\nSobreviven %d de %d" % [survived, runs])
	if not endless_t.is_empty():
		print("Ilimitado: aguantan hasta %s s" % str(endless_t))
	bot.free()
	quit(0)
