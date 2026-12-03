extends Control
## Selección de candidato (data/characters/*.json): lista a la izquierda (botones
## navegables con teclado/mando), ficha del elegido a la derecha con sus
## estadísticas, su rasgo y su arma inicial.

const LIST_X := 16
const LIST_W := 170
const ROW_H := 58
const DETAIL_X := 198

var selected_id := ""
var rows: Dictionary = {}  # id -> Button
var detail_root: Control
var start_btn: Button
var _armed := false


func _ready() -> void:
	add_child(UI.background("res://assets/backgrounds/menu.png", 0.78))
	var title := UI.styled("Elige candidato", "TitleLabel")
	title.position = Vector2(LIST_X, UI.S2)
	add_child(title)

	var chars: Array = Database.data.character_list()
	var prev: Button
	for i in chars.size():
		var r := _row(chars[i])
		r.position = Vector2(LIST_X, 40 + i * (ROW_H + UI.S1))
		add_child(r)
		if prev:
			prev.focus_neighbor_bottom = r.get_path()
			r.focus_neighbor_top = prev.get_path()
		prev = r

	detail_root = Control.new()
	detail_root.position = Vector2(DETAIL_X, 40)
	add_child(detail_root)

	var back := UI.button("Volver", func(): Session.goto(Session.SCENE_MENU), 80, "GhostButton")
	back.position = Vector2(LIST_X, 334)
	add_child(back)
	start_btn = UI.button("¡A la calle!", _start, 150, "PrimaryButton")
	start_btn.position = Vector2(640 - 150 - LIST_X, 334)
	start_btn.disabled = true
	add_child(start_btn)
	if not chars.is_empty():
		var first := str(chars[0]["id"])
		if Session.character_id != "" and rows.has(Session.character_id):
			first = Session.character_id
		_select(first)
		(rows[first] as Button).grab_focus.call_deferred()


func _row(ch: Dictionary) -> Button:
	var id := str(ch["id"])
	var b := Button.new()
	b.custom_minimum_size = Vector2(LIST_W, ROW_H)
	b.size = Vector2(LIST_W, ROW_H)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var thumb := UI.panel(Color(ch.get("color", "#444444")).darkened(0.35), UI.C_BORDER, 0)
	thumb.position = Vector2(4, 4)
	thumb.size = Vector2(50, 50)
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.add_child(UI.image(str(ch.get("portrait", "")), 1))
	b.add_child(thumb)
	var nm := UI.fit_label(str(ch.get("name", "")), LIST_W - 64, 2, UI.C_TEXT)
	nm.position = Vector2(60, 8)
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(nm)
	var tl := UI.label(str(ch.get("title", "")), false, UI.C_DIM)
	tl.position = Vector2(60, 34)
	tl.size = Vector2(LIST_W - 64, 12)
	tl.clip_text = true
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(tl)
	# segundo clic (o aceptar) sobre el ya elegido = empezar. El foco llega antes
	# que "pressed", así que se mira si ya estaba elegido al bajar el botón.
	b.button_down.connect(func(): _armed = selected_id == id)
	b.pressed.connect(func():
		if _armed:
			_start()
		else:
			_select(id))
	# con teclado/mando, mover el foco ya elige; con el ratón el foco llega
	# antes que button_down y se perdería la diferencia entre 1.º y 2.º clic
	b.focus_entered.connect(func():
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_select(id))
	rows[id] = b
	return b


func _select(id: String) -> void:
	selected_id = id
	start_btn.disabled = false
	for k in rows:
		var on: bool = k == id
		var b: Button = rows[k]
		b.position.x = LIST_X + (8 if on else 0)
		var sb := UI.box(UI.C_PANEL_L if on else Color(UI.C_BG, 0.9), UI.C_GOLD if on else UI.C_BORDER, 1, 0)
		if on:
			sb.border_width_left = 4
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("focus", sb)
	for c in detail_root.get_children():
		c.queue_free()
	var db: GameData = Database.data
	var ch: Dictionary = db.characters[id]
	var col := Color(ch.get("color", "#444444"))
	var W := 640 - DETAIL_X - LIST_X
	var text_w := W - 96 - 8 * 2 - 2 * 2 - UI.S3 - 4
	# ficha: retrato grande + datos
	var card := UI.panel(Color(UI.C_BG, 0.92), UI.C_BORDER, UI.S2)
	card.custom_minimum_size = Vector2(W, 0)
	detail_root.add_child(card)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", UI.S3)
	card.add_child(h)
	var frame := UI.panel(col.darkened(0.3), col.lightened(0.2), 2)
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	frame.add_child(UI.image(str(ch.get("portrait", "")), 2))
	h.add_child(frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", UI.S1)
	h.add_child(v)
	v.add_child(UI.styled(str(ch.get("name", "")), "HeadingLabel", text_w))
	v.add_child(UI.styled(str(ch.get("title", "")), "DimLabel"))
	v.add_child(UI.styled(str(ch.get("description", "")), "", text_w))
	var perk := UI.styled(str(ch.get("perk", "")), "", text_w)
	perk.add_theme_color_override("font_color", UI.C_BUFF)
	v.add_child(perk)
	# estadísticas (las que difieren del valor por defecto, en verde o rojo)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.position = Vector2(0, 128)
	grid.add_theme_constant_override("h_separation", UI.S3)
	grid.add_theme_constant_override("v_separation", 2)
	detail_root.add_child(grid)
	var stats := db.base_stats(id)
	for k in ["max_hp", "move_speed", "might", "area", "armor", "regen", "pickup", "cooldown"]:
		var sd: Dictionary = db.stats[k]
		var dv := float(sd.get("default", 0))
		var v2 := float(stats[k])
		var better := v2 < dv if k == "cooldown" else v2 > dv
		var color := UI.C_TEXT if is_equal_approx(v2, dv) else (UI.C_BUFF if better else Color("e07070"))
		grid.add_child(UI.icon_value(str(sd["icon"]), str(sd["name"]), UI.C_DIM, str(sd["description"]), str(sd["name"])))
		grid.add_child(UI.label(db.format_stat(k, v2), false, color))
	# arma inicial
	var wd: Dictionary = db.weapons[str(ch["start_weapon"])]
	var wl := UI.styled("Arma inicial", "HeadingLabel")
	wl.position = Vector2(0, 196)
	detail_root.add_child(wl)
	# sus armas específicas: solo le salen a él (aparte, las comunes; pasa el ratón para verlas)
	var ars := HBoxContainer.new()
	ars.add_theme_constant_override("separation", 2)
	ars.add_child(UI.styled("Arsenal", "DimLabel"))
	for aid in db.own_weapons(id):
		var ad: Dictionary = db.weapons[aid]
		var chip := TipBox.new()
		chip.add_theme_stylebox_override("panel", UI.box(Color(UI.C_BG, 0.85), UI.C_BORDER, 1, 1))
		chip.add_part(UI.image(str(ad.get("icon", "")), 1))
		chip.set_tip(str(ad["name"]), str(ad["description"]))
		chip.tooltip_text = "·"
		ars.add_child(chip)
	ars.position = Vector2(W - 150, 192)
	detail_root.add_child(ars)
	var wbox := UI.panel(Color(UI.C_BG, 0.92), UI.C_BORDER, UI.S2)
	wbox.position = Vector2(0, 212)
	wbox.custom_minimum_size = Vector2(W, 0)
	detail_root.add_child(wbox)
	var wh := HBoxContainer.new()
	wh.add_theme_constant_override("separation", UI.S3)
	wbox.add_child(wh)
	var wi := UI.panel(UI.C_PANEL, UI.C_BORDER, 4)
	wi.custom_minimum_size = Vector2(36, 36)
	var img := UI.image(str(wd.get("icon", "")), 3)
	img.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	img.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wi.add_child(img)
	wh.add_child(wi)
	var wv := VBoxContainer.new()
	wv.add_child(UI.label(str(wd["name"]), false, UI.C_GOLD))
	wv.add_child(UI.styled(str(wd["description"]), "", W - 80))
	wh.add_child(wv)
	# fase
	var stage: Dictionary = db.stage_list()[0]
	var sl := UI.styled("%s · %s: %s" % [stage.get("subtitle", ""), stage.get("name", ""), stage.get("description", "")], "DimLabel", W)
	sl.position = Vector2(0, 270)
	detail_root.add_child(sl)


func _start() -> void:
	if selected_id == "":
		return
	Session.choose(selected_id)
	Session.goto(Session.SCENE_GAME)
