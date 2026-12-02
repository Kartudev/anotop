extends Control
## Pantalla entre combates: acto actual, niveles y siguiente rival.


func _ready() -> void:
	if not Run.active:
		Run.goto(Run.SCENE_MENU)
		return
	var act := Run.current_act()
	var lv := Run.current_level()
	add_child(UI.background(str(lv.get("background", "")), 0.55))

	var head := UI.shadow_label("%s: %s" % [act.get("subtitle", ""), act.get("name", "")], true, UI.C_GOLD)
	head.position = Vector2(0, 14)
	head.size = Vector2(640, 24)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(head)
	var desc := UI.shadow_label(str(act.get("description", "")), false, UI.C_TEXT)
	desc.position = Vector2(0, 42)
	desc.size = Vector2(640, 12)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(desc)

	# camino de niveles
	var levels: Array = act.get("levels", [])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	for i in levels.size():
		var l: Dictionary = levels[i]
		var done := i < Run.level_index
		var cur := i == Run.level_index
		var p := UI.panel(UI.C_PANEL_L if cur else UI.C_PANEL, UI.C_GOLD if cur else UI.C_BORDER, 4)
		p.custom_minimum_size = Vector2(170, 0)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		p.add_child(v)
		var tag := "JEFE" if str(l.get("kind", "")) == "boss" else "Nivel %d" % (i + 1)
		v.add_child(UI.label(tag, false, UI.C_RED if tag == "JEFE" else UI.C_DIM))
		v.add_child(UI.label(str(l.get("name", "")), false, UI.C_GOLD if cur else UI.C_TEXT))
		var st := "Superado" if done else ("Siguiente" if cur else "Bloqueado")
		v.add_child(UI.label(st, false, UI.C_GREEN if done else (UI.C_TEXT if cur else UI.C_DIM)))
		if not cur and not done:
			p.modulate = Color(1, 1, 1, 0.6)
		row.add_child(p)
	row.position = Vector2(320 - (levels.size() * 180 - 10) / 2.0, 70)

	# rival y estado del jugador
	var info := UI.panel(UI.C_PANEL, UI.C_BORDER, 6)
	info.position = Vector2(120, 150)
	info.custom_minimum_size = Vector2(400, 0)
	add_child(info)
	var v2 := VBoxContainer.new()
	v2.add_theme_constant_override("separation", 4)
	info.add_child(v2)
	var intro := UI.label(str(lv.get("intro", "")), false, UI.C_TEXT)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size = Vector2(388, 0)
	v2.add_child(intro)
	var foes := HBoxContainer.new()
	foes.add_theme_constant_override("separation", 10)
	foes.alignment = BoxContainer.ALIGNMENT_CENTER
	for eid in lv.get("enemies", []):
		var e: Dictionary = Database.data.enemies.get(eid, {})
		var fv := VBoxContainer.new()
		var img := UI.image(str(e.get("sprite", "")), 1)
		img.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		fv.add_child(img)
		var nl := UI.label(str(e.get("name", eid)), false, UI.C_GOLD)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fv.add_child(nl)
		foes.add_child(fv)
	v2.add_child(foes)
	var me := HBoxContainer.new()
	me.add_theme_constant_override("separation", 10)
	me.alignment = BoxContainer.ALIGNMENT_CENTER
	me.add_child(UI.label(str(Run.character.get("name", "")), false, UI.C_TEXT))
	me.add_child(UI.icon_value("res://assets/icons/heart.png", "%d/%d" % [Run.hp, Run.max_hp], UI.C_TEXT, "Vida"))
	me.add_child(UI.icon_value("res://assets/icons/draw_pile.png", "%d cartas" % Run.deck.size(), UI.C_TEXT, "Cartas en el mazo"))
	v2.add_child(me)

	var go := UI.button("¡Al combate!", func(): Run.goto(Run.SCENE_COMBAT), 140)
	go.position = Vector2(250, 320)
	add_child(go)
	var menu := UI.button("Menú", func(): Run.goto(Run.SCENE_MENU), 60)
	menu.position = Vector2(10, 336)
	add_child(menu)
