extends SceneTree
## Capturas de la UI de información (no es un test: necesita ventana).
##   godot --path game --script res://tests/ui_shots.gd -- --out=<carpeta>
## Guarda menú, guía, opciones, selección, pausa con detalle y suelo con ficha.

var out := "user://shots"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _shot(name: String, frames := 20) -> void:
	for i in frames:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))


func _run() -> void:
	var settings := root.get_node("Settings")
	settings.path = "user://ajustes_shots.cfg"
	settings.load_file()
	change_scene_to_file("res://scenes/menu.tscn")
	await _shot("1_menu")
	var menu := current_scene
	# (sin tipos de la UI: este script se compila antes que los autoloads)
	var guide = _find(menu, "FusionGuide")
	var opts = _find(menu, "OptionsPanel")
	settings.discovered = {"caos_ferroviario": true, "falcon_presidencial": true}
	guide.open()
	await _shot("2_guia_todas")
	guide._set_filter("perro_farsez")
	await _shot("3_guia_perro")
	guide._scroll.scroll_vertical = 400
	await _shot("3b_guia_perro_abajo")
	if guide._tabs.has("_common"):
		guide._set_filter("_common")
		await _shot("3c_guia_comunes")
	guide.close()
	opts.open()
	settings.damage_numbers = 3
	opts._refresh()
	await _shot("4_opciones_grandes")
	settings.damage_numbers = 2
	opts.close()
	change_scene_to_file("res://scenes/character_select.tscn")
	await _shot("5_seleccion")
	var sess := root.get_node("Session")
	sess.choose("perro_farsez")
	sess.dev_god = true
	sess.dev_weapons = "carta_a_la_ciudadania:6,alta_velocidad:3,caos_ferroviario,levantar_un_muro:2"
	sess.dev_passives = "megafono:2,tila:1"
	change_scene_to_file("res://scenes/game.tscn")
	await _shot("6_partida", 120)
	var game := current_scene
	game.world.drop_pickup("tortilla", game.world.ppos + Vector2(110, 40))
	Input.warp_mouse(Vector2(0, 0))
	await _shot("6b_partida", 5)
	var insp = _find(game, "GroundInspector")
	# hover simulado: el puntero sobre la tortilla
	var ev := InputEventMouseMotion.new()
	var wd = game.world
	ev.position = game.world.get_viewport().get_canvas_transform() * wd.g_pos[wd.g_count - 1]
	insp._input(ev)
	await _shot("7_suelo_tortilla", 3)
	game._toggle_pause()
	await _shot("8_pausa")
	game.pause_panel._rows[2].inspect.emit()
	await _shot("9_pausa_fusion", 5)
	game.pause_panel._rows[game.pause_panel._rows.size() - 1].inspect.emit()
	await _shot("10_pausa_pasiva", 5)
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
