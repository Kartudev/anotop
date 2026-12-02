extends Control
## Selección de personaje (candidatos de data/characters/*.json): lista a la
## izquierda, ficha del elegido a la derecha con su mazo inicial en cartas reales.

const LIST_X := 16
const LIST_W := 170
const ROW_H := 58
const DETAIL_X := 198

var selected_id := ""
var rows: Dictionary = {}  # id -> Panel
var detail_root: Control
var start_btn: Button


func _ready() -> void:
	add_child(UI.background("res://assets/backgrounds/menu.png", 0.78))
	var title := UI.styled("Elige candidato", "TitleLabel")
	title.position = Vector2(LIST_X, UI.S2)
	add_child(title)

	var chars: Array = Database.data.character_list()
	for i in chars.size():
		var r := _row(chars[i])
		r.position = Vector2(LIST_X, 40 + i * (ROW_H + UI.S1))
		add_child(r)

	detail_root = Control.new()
	detail_root.position = Vector2(DETAIL_X, 40)
	add_child(detail_root)

	var back := UI.button("Volver", func(): Run.goto(Run.SCENE_MENU), 80, "GhostButton")
	back.position = Vector2(LIST_X, 334)
	add_child(back)
	start_btn = UI.button("Empezar campaña", _start, 150, "PrimaryButton")
	start_btn.position = Vector2(640 - 150 - LIST_X, 334)
	start_btn.disabled = true
	add_child(start_btn)
	if not chars.is_empty():
		_select(str(chars[0]["id"]))


func _row(ch: Dictionary) -> Control:
	var id := str(ch["id"])
	var p := Panel.new()
	p.custom_minimum_size = Vector2(LIST_W, ROW_H)
	p.size = Vector2(LIST_W, ROW_H)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var thumb := UI.panel(Color(ch.get("color", "#444444")).darkened(0.35), UI.C_BORDER, 0)
	thumb.position = Vector2(4, 4)
	thumb.size = Vector2(50, 50)
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var img := UI.image(str(ch.get("portrait", "")), 1)
	thumb.add_child(img)
	p.add_child(thumb)
	var nm := UI.fit_label(str(ch.get("name", "")), LIST_W - 64, 2, UI.C_TEXT)
	nm.position = Vector2(60, 8)
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(nm)
	var tl := UI.label(str(ch.get("title", "")), false, UI.C_DIM)
	tl.position = Vector2(60, 34)
	tl.size = Vector2(LIST_W - 64, 12)
	tl.clip_text = true
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(tl)
	p.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_select(id))
	p.mouse_entered.connect(func(): _style_row(id, true))
	p.mouse_exited.connect(func(): _style_row(id, false))
	rows[id] = p
	return p


func _style_row(id: String, hover: bool) -> void:
	var on := id == selected_id
	var sb := UI.box(UI.C_PANEL_L if on else (Color("33293f") if hover else Color(UI.C_BG, 0.9)), UI.C_GOLD if on else UI.C_BORDER, 1, 0)
	if on:
		sb.border_width_left = 4
	(rows[id] as Panel).add_theme_stylebox_override("panel", sb)


func _select(id: String) -> void:
	selected_id = id
	start_btn.disabled = false
	for k in rows:
		_style_row(k, false)
		(rows[k] as Control).position.x = LIST_X + (8 if k == id else 0)
	for c in detail_root.get_children():
		c.queue_free()
	var ch: Dictionary = Database.data.characters[id]
	var col := Color(ch.get("color", "#444444"))
	var W := 640 - DETAIL_X - LIST_X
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
	v.add_child(UI.styled(str(ch.get("name", "")), "HeadingLabel", W - 96 - 8 * 2 - 2 * 2 - UI.S3 - 4))
	v.add_child(UI.styled(str(ch.get("title", "")), "DimLabel"))
	v.add_child(UI.styled(str(ch.get("description", "")), "", W - 96 - 8 * 2 - 2 * 2 - UI.S3 - 4))
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", UI.S3)
	stats.add_child(_stat("res://assets/icons/heart.png", "%d Vida" % int(ch.get("max_hp", 0)), "Vida máxima: se conserva entre combates."))
	stats.add_child(_stat("res://assets/icons/energy.png", "%d Energía" % int(ch.get("energy", 3)), "Energía que recuperas cada turno."))
	stats.add_child(_stat("res://assets/icons/draw_pile.png", "%d Cartas" % int(ch.get("hand_size", 5)), "Cartas que robas cada turno."))
	v.add_child(stats)
	var st: Dictionary = ch.get("starting_statuses", {})
	if not st.is_empty():
		var parts := PackedStringArray()
		for s in st:
			parts.append("%s %d" % [Database.data.status_name(s), int(st[s])])
		v.add_child(UI.styled("Empieza cada combate con: " + ", ".join(parts), "", W - 96 - 8 * 2 - 2 * 2 - UI.S3 - 4))
		(v.get_child(v.get_child_count() - 1) as Label).add_theme_color_override("font_color", UI.C_BUFF)
	# mazo inicial: una carta real por cada distinta, con su multiplicador
	var counts := {}
	var order: Array = []
	for cid in ch.get("starting_deck", []):
		if not counts.has(cid):
			order.append(cid)
		counts[cid] = counts.get(cid, 0) + 1
	var dl := UI.styled("Mazo inicial (%d cartas) · pasa el ratón para ver la carta" % ch.get("starting_deck", []).size(), "HeadingLabel")
	dl.position = Vector2(0, 132)
	detail_root.add_child(dl)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.position = Vector2(0, 150)
	grid.add_theme_constant_override("h_separation", UI.S2)
	grid.add_theme_constant_override("v_separation", UI.S1)
	detail_root.add_child(grid)
	for cid in order:
		var d: CardDef = Database.data.card(cid)
		if d == null:
			continue
		grid.add_child(_deck_row(CardInstance.new(d), counts[cid], (W - UI.S2) / 2))


## Una línea del mazo: "4x [coste] Nombre" con la carta completa como tooltip.
func _deck_row(c: CardInstance, n: int, w: float) -> Control:
	var type_col: Color = UI.TYPE_COLORS.get(c.type(), UI.C_PANEL)
	var row := TipBox.new()
	row.card = c
	row.tooltip_text = "·"
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.custom_minimum_size = Vector2(w, 20)
	row.add_theme_stylebox_override("panel", UI.box(Color(UI.C_BG, 0.92), type_col.lightened(0.15), 1, 2))
	var cnt := UI.label("%dx" % n, false, UI.C_GOLD)
	cnt.custom_minimum_size.x = 20
	row.add_part(cnt)
	var cost := UI.label(str(c.cost()), false, UI.C_INK)
	var cb := UI.panel(UI.C_GOLD, UI.C_INK, 0)
	cb.custom_minimum_size = Vector2(13, 13)
	cb.add_theme_stylebox_override("panel", UI.box(UI.C_GOLD, UI.C_INK, 1, 0))
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost.custom_minimum_size = Vector2(11, 11)
	cb.add_child(cost)
	row.row.add_child(cb)
	var nm := UI.label(c.display_name(), false, UI.C_TEXT)
	nm.clip_text = true
	nm.custom_minimum_size.x = w - 56
	row.row.add_child(nm)
	return row


func _stat(icon: String, text: String, tip: String) -> Control:
	return UI.icon_value(icon, text, UI.C_TEXT, tip, "", Color(0, 0, 0, 0))


func _start() -> void:
	if selected_id == "":
		return
	Run.start(selected_id)
	Run.goto(Run.SCENE_MAP)
