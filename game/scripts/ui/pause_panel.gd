class_name PausePanel
extends Control
## Pausa: tu build (armas y pasivas con nivel), tus estadísticas y botones de
## continuar o abandonar.

signal resume
signal quit

var w: World
var _content: Control
var _first: Button


func setup(world: World) -> PausePanel:
	w = world
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UI.rect(Vector2.ZERO, Vector2(640, 360), Color(UI.C_BG, 0.8)))
	var t := UI.styled("Pausa", "TitleLabel")
	t.position = Vector2(UI.S4 + UI.S2, UI.S4)
	add_child(t)
	_content = Control.new()
	add_child(_content)
	_first = UI.button("Continuar", func(): resume.emit(), 140, "PrimaryButton")
	_first.position = Vector2(640 - 140 - UI.S4 - UI.S2, 320)
	add_child(_first)
	var q := UI.button("Abandonar", func(): quit.emit(), 100, "GhostButton")
	q.position = Vector2(UI.S4 + UI.S2, 320)
	add_child(q)
	hide()
	return self


func open() -> void:
	for c in _content.get_children():
		c.queue_free()
	var col := VBoxContainer.new()
	col.position = Vector2(UI.S4 + UI.S2, 56)
	col.add_theme_constant_override("separation", UI.S1)
	_content.add_child(col)
	col.add_child(UI.styled("Armas", "HeadingLabel"))
	for wp in w.weapons:
		col.add_child(_line(str(wp.def.get("icon", "")), "%s  Nv %d/%d" % [wp.def["name"], wp.level, wp.max_level()],
			"%d de daño" % int(w.damage_dealt.get(wp.id, 0))))
	col.add_child(UI.styled("Mejoras", "HeadingLabel"))
	if w.passives.is_empty():
		col.add_child(UI.styled("Ninguna todavía", "DimLabel"))
	for pid in w.passives:
		var d: Dictionary = w.db.passives[pid]
		col.add_child(_line(str(d["icon"]), "%s  Nv %d/%d" % [d["name"], w.passives[pid], d["max_level"]], ""))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.position = Vector2(360, 56)
	grid.add_theme_constant_override("h_separation", UI.S3)
	grid.add_theme_constant_override("v_separation", 2)
	_content.add_child(grid)
	for k in w.db.stats:
		var sd: Dictionary = w.db.stats[k]
		grid.add_child(UI.icon_value(str(sd["icon"]), str(sd["name"]), UI.C_DIM, str(sd["description"]), str(sd["name"])))
		var v := UI.label(w.db.format_stat(k, float(w.stats[k])), false, UI.C_TEXT)
		grid.add_child(v)
	show()
	_first.grab_focus.call_deferred()


func _line(icon: String, text: String, right: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", UI.S2)
	var f := Control.new()
	f.custom_minimum_size = Vector2(14, 12)
	var img := UI.image(icon, 1)
	f.add_child(img)
	h.add_child(f)
	h.add_child(UI.label(text, false, UI.C_TEXT))
	if right != "":
		h.add_child(UI.label(right, false, UI.C_DIM))
	return h
