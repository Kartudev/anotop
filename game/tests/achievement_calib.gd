extends SceneTree
## Calibración de los logros por arma (no es un test, no falla):
##   godot --headless --path game --script res://tests/achievement_calib.gd [-- --seeds=2 --secs=600 --meta=1 --shard=0/4]
## Para cada arma base (ni fusión ni ultra) juega partidas con el bot de los
## tests empezando con esa arma (con su candidato; las comunes, con los cuatro)
## y eligiendo siempre primero la mejora de esa arma (o su fusión), como haría
## alguien que la «usa». Saca una línea CSV por partida y arma con bajas:
##   CALIB;<arma objetivo>;<candidato>;<semilla>;<segundos jugados>;<id>;<bajas>;<segundos con el arma>
## Las fusiones y ultras salen de las mismas partidas (cuando se consiguen).
## tools/achievement_calib.py junta los CSV y propone el N de cada logro.

const Tests := preload("res://tests/run_tests.gd")


func _initialize() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	var secs := int(args.get("secs", 600))
	var seeds := int(args.get("seeds", 2))
	var seed0 := int(args.get("seed0", 300))
	var shard := str(args.get("shard", "0/1")).split("/")
	var sh_i := int(shard[0])
	var sh_n := int(shard[1])
	var db := GameData.new().load_all()
	var stage := str(args.get("stage", db.stage_list()[0]["id"]))
	var meta := {}
	for u in db.meta_upgrades():
		meta[str(u["id"])] = int(args.get("meta", 1))
	var bot = Tests.new()
	var ids: Array = []
	for id in db.weapons:
		var d: Dictionary = db.weapons[id]
		if not d.get("evolved", false) and not d.get("ultra", false):
			ids.append(id)
	ids.sort()
	var k := 0
	for id in ids:
		k += 1
		if (k - 1) % sh_n != sh_i:
			continue
		var d: Dictionary = db.weapons[id]
		var chars: Array = [str(d.get("owner", ""))]
		if chars[0] == "":
			chars = db.character_list().map(func(c): return str(c["id"]))
		for ch in chars:
			for s in seeds:
				var w := World.new()
				w.setup(db, ch, stage, seed0 + s, meta, {})
				if w.get_weapon(id) == null:
					w.add_weapon(id)
				var held := {}
				for i in 60 * secs:
					w.step(1.0 / 60.0, bot.bot_move(w, i))
					if i % 60 == 0:
						for wp in w.weapons:
							held[wp.id] = int(held.get(wp.id, 0)) + 1
					while w.pending_levels > 0:
						w.apply_choice(_pick(w, w.build_choices(), id))
					while w.pending_chests > 0:
						w.open_chest()
					if w.over:
						break
				for wid in w.kills_by:
					print("CALIB;%s;%s;%d;%d;%s;%d;%d" % [id, ch, seed0 + s, int(w.time), wid, int(w.kills_by[wid]), int(held.get(wid, 0))])
				print("RUN;%s;%s;%d;%d;%s;%d" % [id, ch, seed0 + s, int(w.time), "victoria" if w.victory else ("derrota" if w.over else "vivo"), w.kills])
				w.free()
	bot.free()
	quit(0)


## La mejora del arma objetivo (o la fusión/ultra) primero; si no, la primera.
func _pick(w: World, choices: Array, target: String) -> Dictionary:
	for c in choices:
		if c["type"] in ["evolution", "ultra"]:
			return c
	for c in choices:
		if str(c.get("id", "")) == target:
			return c
	return choices[0]
