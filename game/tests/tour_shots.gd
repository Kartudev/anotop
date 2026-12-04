extends SceneTree
## Recorrido de capturas de TODO el juego (no es un test: necesita ventana).
##   godot --path game --script res://tests/tour_shots.gd -- --out=<carpeta>
## Menú, mapas, tienda, selección (4 candidatos), partida en los 3 mapas con
## los 4 candidatos, partida cargada (minuto 7), subida de nivel, urna, pausa,
## guía, opciones y fin de partida (victoria y derrota). No toca los archivos
## del jugador (opciones y progreso van a archivos aparte).

var out := "user://tour"
var only_menus := false  # --corto: un solo candidato y una sola partida
const CHARS := ["perro_farsez", "almendro_trunez_frijol", "sanvago_abrahamscal", "fumada_colgau"]
const MAPS := ["las_calles", "campana", "la_moncloa"]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a == "--corto":
			only_menus = true
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _shot(name: String, frames := 20) -> void:
	for i in frames:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot ", name)


func _run() -> void:
	var settings := root.get_node("Settings")
	settings.path = "user://ajustes_tour.cfg"
	settings.load_file()
	var meta := root.get_node("Meta")
	meta.path = "user://progreso_tour.cfg"
	meta.load_file()
	meta.commissions = 0
	meta.levels.clear()
	meta.won.clear()
	meta.dev_unlock_all = false
	meta.add_commissions(37)
	meta.levels["vida"] = 2
	meta.levels["dano"] = 1
	var sess := root.get_node("Session")
	# sin animaciones de entrada: capturas iguales en cualquier máquina
	root.get_node("UI").anim_mode = 2

	change_scene_to_file("res://scenes/menu.tscn")
	await _shot("01_menu", 40)
	var menu := current_scene
	var guide = _find(menu, "FusionGuide")
	var opts = _find(menu, "OptionsPanel")
	settings.discovered = {"caos_ferroviario": true, "falcon_presidencial": true}
	guide.open()
	await _shot("02_guia")
	guide.close()
	opts.open()
	await _shot("03_opciones")
	opts.close()
	var cloud = _find(menu, "CloudPanel")
	if cloud:
		cloud.open()
		await _shot("03b_nube")
		cloud.close()

	change_scene_to_file("res://scenes/achievements.tscn")
	await _shot("13_logros", 30)
	var ach := current_scene
	for k in ach._tabs.keys():
		if k == "":
			continue
		ach._set_filter(k)
		await _shot("13_logros_%s" % (k if k != "_pending" else "pendientes"), 5)

	change_scene_to_file("res://scenes/shop.tscn")
	await _shot("04_tienda", 30)
	change_scene_to_file("res://scenes/map_select.tscn")
	await _shot("05_mapas_bloqueados", 30)
	meta.dev_unlock_all = true
	change_scene_to_file("res://scenes/map_select.tscn")
	await _shot("05b_mapas_abiertos", 30)

	for i in CHARS.size():
		if only_menus:
			break
		sess.choose(CHARS[i], "las_calles")
		change_scene_to_file("res://scenes/character_select.tscn")
		await process_frame
		await process_frame
		var cs := current_scene
		if cs.has_method("_select"):
			cs._select(CHARS[i])
		await _shot("06_seleccion_%d_%s" % [i, CHARS[i]], 30)

	# partida en cada mapa, con cada candidato
	sess.dev_god = true
	for m in (1 if only_menus else MAPS.size()):
		for i in CHARS.size():
			if m > 0 and i != m and not (m == 2 and i == 3):
				continue
			if only_menus and i > 0:
				continue
			sess.choose(CHARS[i], MAPS[m])
			change_scene_to_file("res://scenes/game.tscn")
			await _shot("07_partida_%s_%s" % [MAPS[m], CHARS[i]], 150)
			# la primera enseña la elección del arma inicial; las demás la eligen solas
			sess.dev_autopick = true

	# partida cargada: minuto 7, armas al máximo
	sess.choose("sanvago_abrahamscal", "las_calles")
	sess.dev_start_time = 420.0
	change_scene_to_file("res://scenes/game.tscn")
	await _shot("08_partida_minuto7", 300)
	sess.dev_start_time = 0.0
	sess.dev_autopick = false
	var game := current_scene
	game.world.drop_pickup("tortilla", game.world.ppos + Vector2(60, 30))
	game.world.drop_pickup("comision", game.world.ppos + Vector2(-60, 30))
	await _shot("08b_objetos", 10)
	game._toggle_pause()
	await _shot("09_pausa", 10)
	game._toggle_pause()
	game.world.add_xp(game.world.xp_next)
	await _shot("10_nivel", 20)
	var lp = game.level_panel
	if lp._choices.size() > 1:
		lp._inspect(1)
		await _shot("10b_nivel_ficha", 5)
	lp.hide()
	game.world.pending_levels = 0
	game.world.pending_chests = 1
	game._next_modal()
	game.chest_panel._done()
	await _shot("11_urna", 10)

	# fin de partida: derrota con asesino y victoria con mapa desbloqueado
	sess.last_result = {"character": "perro_farsez", "stage": "las_calles", "time": 233.0, "level": 14,
		"kills": 1532, "votes": 871, "damage": {"carta_a_la_ciudadania": 15234, "alta_velocidad": 8790, "levantar_un_muro": 1200},
		"killer": "troll", "commissions": 1, "commissions_total": 38, "unlocked": []}
	change_scene_to_file("res://scenes/game_over.tscn")
	await _shot("12_fin_derrota", 90)
	sess.last_result = {"character": "fumada_colgau", "stage": "las_calles", "time": 600.0, "level": 41,
		"kills": 9876, "votes": 5400, "damage": {}, "killer": "", "victory": true,
		"commissions": 3, "commissions_total": 40, "unlocked": ["campana"]}
	change_scene_to_file("res://scenes/game_over.tscn")
	await _shot("12b_fin_victoria", 90)
	quit()


func _find(n: Node, cls: String) -> Node:
	for c in n.get_children():
		var sc = c.get_script()
		if sc and sc.get_global_name() == cls:
			return c
		var r := _find(c, cls)
		if r:
			return r
	return null
