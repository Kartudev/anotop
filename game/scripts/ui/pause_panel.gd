class_name PausePanel
extends Control
## Pausa: tu build a la izquierda (armas y pasivas con nivel y daño hecho) y, a
## la derecha, la ficha de lo que señales: stats actuales, qué da el siguiente
## nivel y en qué fusiones entra. Se señala pasando el ratón, con el foco del
## teclado o mando, o tocando con el dedo (la ficha está fija: en táctil no hay
## tooltips). Debajo, tus estadísticas. Botones: continuar, opciones, guía de
## fusiones y abandonar.

signal resume
signal quit

const LIST_X := 24
const LIST_W := 272
const DETAIL_X := 312
const DETAIL_W := 304
const ROW_H := 20

var w: World
var options: OptionsPanel
var guide: FusionGuide
var _content: Control
var _detail: ScrollContainer
var _first: Button
var _rows: Array[InfoChip] = []


func setup(world: World) -> PausePanel:
	w = world
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UI.rect(Vector2.ZERO, Vector2(640, 360), Color(UI.C_BG, 0.93)))
	var t := UI.styled("Pausa", "TitleLabel")
	t.position = Vector2(LIST_X, UI.S3)
	add_child(t)
	_content = Control.new()
	add_child(_content)
	_first = UI.button("Continuar", func(): resume.emit(), 120, "PrimaryButton")
	_first.position = Vector2(640 - 120 - LIST_X, 332)
	add_child(_first)
	var q := UI.button("Abandonar", func(): quit.emit(), 90, "GhostButton")
	q.position = Vector2(LIST_X, 332)
	add_child(q)
	var g := UI.button("Guía de fusiones", func(): guide.open(), 0, "")
	g.position = Vector2(DETAIL_X, 332)
	add_child(g)
	var o := UI.button("Opciones", func(): options.open(), 0, "")
	o.position = Vector2(DETAIL_X - 84, 332)
	add_child(o)
	options = OptionsPanel.new()
	add_child(options)
	guide = FusionGuide.new()
	add_child(guide)
	hide()
	return self


## Hay una ventana encima (opciones o guía): Esc la cierra a ella, no la pausa.
func has_overlay() -> bool:
	return options.visible or guide.visible


func open() -> void:
	for c in _content.get_children():
		c.queue_free()
	_rows.clear()
	var db := w.db
	var t := int(w.time)
	var sub := UI.label("%s · Nv %d · %02d:%02d · %d bajas" % [w.character.get("name", ""), w.level, t / 60, t % 60, w.kills], false, UI.C_DIM)
	sub.position = Vector2(LIST_X + 92, 22)
	_content.add_child(sub)
	_content.add_child(UI.rect(Vector2(LIST_X, 40), Vector2(640 - 2 * LIST_X, 1), Color(UI.C_GOLD, 0.6)))

	var col := VBoxContainer.new()
	col.position = Vector2(LIST_X, 48)
	col.add_theme_constant_override("separation", 2)
	_content.add_child(col)
	col.add_child(_heading("Armas", "%d/%d" % [w.slots_used(), w.weapon_slots()]))
	for wp in w.weapons:
		var lv := "Nv %d/%d" % [wp.level, wp.max_level()] if not InfoText.is_fusion(wp.def) else ("Ultra" if wp.def.get("ultra", false) else "Fusión")
		if wp.lb_total() > 0:
			lv += " +%d" % wp.lb_total()
		var border := UI.C_GOLD if wp.level >= wp.max_level() else UI.C_BORDER
		if wp.def.get("ultra", false):
			border = Color("c890e0")
		var dmg := int(w.damage_dealt.get(wp.id, 0))
		var row := _row(str(wp.def.get("icon", "")), str(wp.def["name"]), lv, border)
		var wid := wp.id
		var level := wp.level
		var lb := wp.lb.duplicate()
		row.inspect.connect(func(): _show(row, InfoCards.weapon(db, wid, level, DETAIL_W - 16, w.stats, ["Daño hecho: %d" % dmg, UI.C_DIM], lb)))
		col.add_child(row)
	col.add_child(_heading("Mejoras", "%d/%d" % [w.passives.size(), int(db.progression.get("max_passives", 4))]))
	if w.passives.is_empty():
		col.add_child(UI.styled("Ninguna todavía", "DimLabel"))
	for pid in w.passives:
		var d: Dictionary = db.passives[pid]
		var plv := int(w.passives[pid])
		var row := _row(str(d["icon"]), str(d["name"]), "Nv %d/%d" % [plv, int(d["max_level"])], UI.C_GOLD if plv >= int(d["max_level"]) else UI.C_BORDER)
		var id: String = pid
		row.inspect.connect(func(): _show(row, InfoCards.passive(db, id, plv, DETAIL_W - 16)))
		col.add_child(row)

	# ficha fija a la derecha
	var frame := UI.panel(Color(UI.C_PANEL, 0.9), UI.C_BORDER, UI.S2)
	frame.position = Vector2(DETAIL_X, 48)
	frame.size = Vector2(DETAIL_W, 196)
	frame.custom_minimum_size = frame.size
	_content.add_child(frame)
	_detail = ScrollContainer.new()
	_detail.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	frame.add_child(_detail)

	# estadísticas
	var sl := UI.styled("Estadísticas", "HeadingLabel")
	sl.position = Vector2(DETAIL_X, 248)
	_content.add_child(sl)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.position = Vector2(DETAIL_X, 262)
	grid.add_theme_constant_override("h_separation", UI.S2)
	grid.add_theme_constant_override("v_separation", 0)
	_content.add_child(grid)
	# las básicas siempre; las de los rasgos (suerte, querella...) si no están en su valor por defecto
	const ALWAYS := ["max_hp", "move_speed", "might", "cooldown", "area", "armor", "regen", "pickup"]
	for k in db.stats:
		if not k in ALWAYS and is_equal_approx(float(w.stats[k]), float(db.stats[k].get("default", 0))):
			continue
		var sd: Dictionary = db.stats[k]
		var iv := UI.icon_value(str(sd["icon"]), str(sd["name"]), UI.C_DIM, str(sd["description"]), str(sd["name"]))
		iv.custom_minimum_size.x = 106
		grid.add_child(iv)
		var v := UI.label(db.format_stat(k, float(w.stats[k])), false, UI.C_TEXT)
		v.custom_minimum_size.x = 38
		grid.add_child(v)

	if not _rows.is_empty():
		_rows[0].inspect.emit()
	show()
	_first.grab_focus.call_deferred()


func _heading(text: String, right: String) -> Control:
	var h := HBoxContainer.new()
	h.custom_minimum_size = Vector2(LIST_W, 12)
	var l := UI.styled(text, "HeadingLabel")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(UI.label(right, false, UI.C_DIM))
	return h


func _row(icon: String, name: String, right: String, border: Color) -> InfoChip:
	var row := InfoChip.new().setup(icon, "", border, 1, Vector2(LIST_W, ROW_H))
	var ic: Control = row.get_child(0)
	ic.position.x = 4
	var nm := UI.label(name, false, UI.C_TEXT)
	nm.position = Vector2(24, 4)
	nm.size = Vector2(LIST_W - 24 - 56, 12)
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(nm)
	var r := UI.label(right, false, UI.C_GOLD if right in ["Fusión", "Ultra"] else UI.C_DIM)
	r.position = Vector2(LIST_W - 56, 4)
	r.size = Vector2(50, 12)
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(r)
	row.tooltip_text = ""  # el detalle va en la ficha fija
	_rows.append(row)
	return row


func _show(row: InfoChip, card: Control) -> void:
	for r in _rows:
		r.selected = r == row
	for c in _detail.get_children():
		c.queue_free()
	_detail.add_child(card)
	_detail.scroll_vertical = 0
