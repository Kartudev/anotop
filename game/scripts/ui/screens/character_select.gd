extends Control
## Selección de personaje (4 candidatos definidos en data/characters/*.json).

var selected_id := ""
var cards_box: Dictionary = {}  # id -> PanelContainer
var detail: VBoxContainer
var start_btn: Button


func _ready() -> void:
	add_child(UI.background("res://assets/backgrounds/menu.png", 0.6))
	var title := UI.shadow_label("Elige candidato", true, UI.C_GOLD)
	title.position = Vector2(0, 8)
	title.size = Vector2(640, 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.position = Vector2(14, 40)
	add_child(row)
	var chars: Array = Database.data.character_list()
	for ch in chars:
		row.add_child(_character_card(ch))

	var dp := UI.panel(UI.C_PANEL, UI.C_BORDER, 6)
	dp.position = Vector2(14, 236)
	dp.custom_minimum_size = Vector2(612, 94)
	dp.size = Vector2(612, 94)
	add_child(dp)
	detail = VBoxContainer.new()
	detail.add_theme_constant_override("separation", 2)
	dp.add_child(detail)

	var back := UI.button("Volver", func(): Run.goto(Run.SCENE_MENU), 80)
	back.position = Vector2(14, 336)
	add_child(back)
	start_btn = UI.button("Empezar campaña", _start, 140)
	start_btn.position = Vector2(486, 336)
	start_btn.disabled = true
	add_child(start_btn)
	if not chars.is_empty():
		_select(str(chars[0]["id"]))


func _character_card(ch: Dictionary) -> Control:
	var p := UI.panel(UI.C_PANEL, UI.C_BORDER, 4)
	p.custom_minimum_size = Vector2(147, 190)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	var frame := UI.panel(Color(ch.get("color", "#444444")).darkened(0.3), UI.C_BORDER, 2)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(UI.image(str(ch.get("portrait", "")), 2))
	v.add_child(frame)
	var nm := UI.label(str(ch.get("name", "")), false, UI.C_GOLD)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size = Vector2(139, 0)
	v.add_child(nm)
	var tl := UI.label(str(ch.get("title", "")), false, UI.C_DIM)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tl)
	var stats := HBoxContainer.new()
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("separation", 8)
	stats.add_child(UI.icon_value("res://assets/icons/heart.png", str(int(ch.get("max_hp", 0))), UI.C_TEXT, "Vida máxima"))
	stats.add_child(UI.icon_value("res://assets/icons/energy.png", str(int(ch.get("energy", 3))), UI.C_TEXT, "Energía por turno"))
	stats.add_child(UI.icon_value("res://assets/icons/draw_pile.png", str(int(ch.get("hand_size", 5))), UI.C_TEXT, "Cartas robadas por turno"))
	v.add_child(stats)
	p.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_select(str(ch["id"])))
	cards_box[str(ch["id"])] = p
	return p


func _select(id: String) -> void:
	selected_id = id
	start_btn.disabled = false
	for k in cards_box:
		var sb := UI.box(UI.C_PANEL_L if k == id else UI.C_PANEL, UI.C_GOLD if k == id else UI.C_BORDER, 1, 4)
		cards_box[k].add_theme_stylebox_override("panel", sb)
	for c in detail.get_children():
		c.queue_free()
	var ch: Dictionary = Database.data.characters[id]
	detail.add_child(UI.label("%s — %s" % [ch.get("name", ""), ch.get("description", "")], false, UI.C_TEXT))
	var st: Dictionary = ch.get("starting_statuses", {})
	if not st.is_empty():
		var parts := PackedStringArray()
		for s in st:
			parts.append("%s %d" % [Database.data.status_name(s), int(st[s])])
		detail.add_child(UI.label("Empieza cada combate con: " + ", ".join(parts), false, UI.C_GREEN))
	# mazo inicial agrupado
	var counts := {}
	var order: Array = []
	for cid in ch.get("starting_deck", []):
		if not counts.has(cid):
			order.append(cid)
		counts[cid] = counts.get(cid, 0) + 1
	var parts2 := PackedStringArray()
	for cid in order:
		var d: CardDef = Database.data.card(cid)
		parts2.append("%dx %s" % [counts[cid], d.data.get("name", cid) if d else cid])
	var deck := UI.label("Mazo inicial (%d): %s" % [ch.get("starting_deck", []).size(), ", ".join(parts2)], false, UI.C_DIM)
	deck.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	deck.custom_minimum_size = Vector2(600, 0)
	detail.add_child(deck)


func _start() -> void:
	if selected_id == "":
		return
	Run.start(selected_id)
	Run.goto(Run.SCENE_MAP)
