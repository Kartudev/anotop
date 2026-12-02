extends Control
## Pantalla entre combates: acto actual, recorrido de niveles y siguiente rival.

const MARGIN := 16


func _ready() -> void:
	if not Run.active:
		Run.goto(Run.SCENE_MENU)
		return
	var act := Run.current_act()
	var lv := Run.current_level()
	add_child(UI.background(str(lv.get("background", "")), 0.72))

	# cabecera alineada a la izquierda
	var kick := UI.label(str(act.get("subtitle", "")).to_upper(), false, UI.C_DIM)
	kick.position = Vector2(MARGIN, 10)
	add_child(kick)
	var head := UI.styled(str(act.get("name", "")), "TitleLabel")
	head.position = Vector2(MARGIN, 22)
	add_child(head)
	var desc := UI.styled(str(act.get("description", "")), "", 600)
	desc.position = Vector2(MARGIN, 50)
	add_child(desc)

	_route(act.get("levels", []))
	_next_rival(lv)

	var go := UI.button("¡Al combate!", func(): Run.goto(Run.SCENE_COMBAT), 150, "PrimaryButton")
	go.position = Vector2(640 - 150 - MARGIN, 330)
	add_child(go)
	var menu := UI.button("Menú", func(): Run.goto(Run.SCENE_MENU), 70, "GhostButton")
	menu.position = Vector2(MARGIN, 330)
	add_child(menu)
	go.grab_focus()


## Recorrido: una carretera con paradas numeradas. Hecho = verde, actual = dorado.
func _route(levels: Array) -> void:
	var n := levels.size()
	var y := 92
	var span := 640 - 2 * MARGIN - 190
	add_child(UI.rect(Vector2(MARGIN + 10, y + 9), Vector2(span + 190 - 20, 2), UI.C_PANEL_L))
	for i in n:
		var l: Dictionary = levels[i]
		var done := i < Run.level_index
		var cur := i == Run.level_index
		var boss := str(l.get("kind", "")) == "boss"
		var x := MARGIN + i * (span / maxi(1, n - 1)) if n > 1 else MARGIN
		# parada
		var col := UI.C_GREEN if done else (UI.C_GOLD if cur else Color("4a4058"))
		var dot := Panel.new()
		dot.position = Vector2(x, y)
		dot.size = Vector2(20, 20)
		dot.add_theme_stylebox_override("panel", UI.box(col, UI.C_BORDER, 2, 0))
		add_child(dot)
		if cur:
			# la parada actual late suavemente
			var pt := create_tween().set_loops()
			pt.tween_property(dot, "modulate", Color(1.35, 1.3, 1.0), UI.dur(0.6))
			pt.tween_property(dot, "modulate", Color.WHITE, UI.dur(0.6))
		var mark := UI.label("✓" if done else ("!" if boss else str(i + 1)), false, UI.C_INK if (done or cur) else UI.C_DIM)
		if done:
			mark.text = "ok"
		mark.position = Vector2(x, y + 4)
		mark.size = Vector2(20, 12)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(mark)
		# rótulo bajo la parada, a la izquierda de su marcador
		var tag := "JEFE" if boss else "Nivel %d" % (i + 1)
		var state := "Superado" if done else ("Siguiente" if cur else "Bloqueado")
		var box := UI.panel(Color(UI.C_BG, 0.9), UI.C_GOLD if cur else UI.C_BORDER, 4)
		box.position = Vector2(x, y + 26)
		box.custom_minimum_size = Vector2(176, 0)
		add_child(box)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 1)
		box.add_child(v)
		var hr := HBoxContainer.new()
		v.add_child(hr)
		var t := UI.label(tag, false, UI.C_RED if boss else UI.C_DIM)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hr.add_child(t)
		hr.add_child(UI.label(state, false, UI.C_GREEN if done else (UI.C_GOLD if cur else UI.C_DIM)))
		v.add_child(UI.fit_label(str(l.get("name", "")), 164, 2, UI.C_TEXT if (cur or done) else UI.C_DIM))


func _next_rival(lv: Dictionary) -> void:
	var info := PanelContainer.new()
	info.theme_type_variation = "PaperPanel"
	info.position = Vector2(MARGIN, 168)
	info.custom_minimum_size = Vector2(640 - 2 * MARGIN, 0)
	add_child(info)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", UI.S3)
	info.add_child(h)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", UI.S1)
	v.custom_minimum_size = Vector2(300, 0)
	h.add_child(v)
	var kick := UI.label("PRÓXIMO RIVAL", false, Color("8a2430"))
	v.add_child(kick)
	var intro := UI.label(str(lv.get("intro", "")), false, UI.C_INK)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size = Vector2(300, 0)
	v.add_child(intro)
	# estado del jugador
	var me := HBoxContainer.new()
	me.add_theme_constant_override("separation", UI.S3)
	v.add_child(me)
	me.add_child(UI.label(str(Run.character.get("name", "")), false, Color("8a2430")))
	var hp_tip := UI.icon_value("res://assets/icons/heart.png", "%d/%d" % [Run.hp, Run.max_hp], UI.C_INK, "Tu vida actual y máxima.", "Vida")
	me.add_child(hp_tip)
	me.add_child(UI.icon_value("res://assets/icons/draw_pile.png", "%d cartas" % Run.deck.size(), UI.C_INK, "Cartas en tu mazo.", "Mazo"))
	# rivales
	var foes := HBoxContainer.new()
	foes.add_theme_constant_override("separation", UI.S3)
	foes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foes.alignment = BoxContainer.ALIGNMENT_END
	h.add_child(foes)
	for eid in lv.get("enemies", []):
		var e: Dictionary = Database.data.enemies.get(eid, {})
		var fv := VBoxContainer.new()
		fv.add_theme_constant_override("separation", 1)
		var fr := UI.panel(UI.C_PAPER_D, UI.C_INK, 0)
		fr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var img := UI.image(str(e.get("sprite", "")), 1)
		img.flip_h = true
		fr.add_child(img)
		fv.add_child(fr)
		var nl := UI.fit_label(str(e.get("name", eid)), 80, 2, UI.C_INK)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fv.add_child(nl)
		foes.add_child(fv)
