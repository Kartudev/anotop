extends Control
## Pantalla de logros (menú → Logros): todos los de data/achievements.json
## (GameData.achievement_list), con filtro por categoría y lista con scroll en
## dos columnas. Cada ficha: icono, nombre, descripción y barra de progreso con
## su contador (Meta.ach_progress); las conseguidas, en dorado y con sello.
## Teclado/mando: izquierda/derecha cambian de categoría, arriba/abajo mueven la
## lista. Arriba, cuántos llevas y las comisiones que han dado.

const COL_W := 296
const ROW_H := 44
const LIST_Y := 64
const LIST_H := 262

var _filter := ""  # "" = todos, "_pending" = pendientes o id de categoría
var _tabs: Dictionary = {}
var _tab_list: Array[Button] = []
var _scroll: ListScroll
var _grid: GridContainer
var _count: Label


## Lista con scroll que se mueve con teclado y mando; arriba del todo, el foco
## vuelve a las pestañas.
class ListScroll extends ScrollContainer:
	var up_to: Control

	func _gui_input(event: InputEvent) -> void:
		var bar := get_v_scroll_bar()
		var dy := 0.0
		if event.is_action_pressed("ui_down", true):
			dy = 40
		elif event.is_action_pressed("ui_up", true):
			if scroll_vertical <= 0 and up_to != null:
				up_to.grab_focus()
				accept_event()
				return
			dy = -40
		elif event.is_action_pressed("ui_page_down", true):
			dy = size.y - 40
		elif event.is_action_pressed("ui_page_up", true):
			dy = -(size.y - 40)
		if dy != 0.0:
			scroll_vertical = int(clampf(scroll_vertical + dy, 0, bar.max_value))
			accept_event()


func _ready() -> void:
	UI.design_frame(self)
	Audio.screen("menu")
	add_child(UI.background("res://assets/backgrounds/menu.png", 0.82))
	UI.header(self, "Logros")
	var db: GameData = Database.data
	_count = UI.shadow_label("", false, UI.C_GOLD)
	_count.position = Vector2(640 - 316, UI.S3 + 2)
	_count.size = Vector2(300, 12)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_count)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", UI.S1)
	tabs.position = Vector2(UI.S4, 40)
	add_child(tabs)
	var filters: Array = [["", "Todos"]]
	for c in db.achievement_categories():
		filters.append([str(c["id"]), str(c["name"])])
	filters.append(["_pending", "Pendientes"])
	for f in filters:
		var key: String = f[0]
		var b := UI.button(str(f[1]), func(): _set_filter(key), 0, "GhostButton")
		tabs.add_child(b)
		_tabs[key] = b
		_tab_list.append(b)
	var bg := UI.card_bg(Vector2(UI.S4 - 4, LIST_Y - 4), Vector2(640 - 2 * UI.S4 + 8, LIST_H + 8), 0.9)
	add_child(bg)
	_scroll = ListScroll.new()
	_scroll.position = Vector2(UI.S4, LIST_Y)
	_scroll.size = Vector2(640 - 2 * UI.S4, LIST_H)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.focus_mode = Control.FOCUS_ALL
	_scroll.get_v_scroll_bar().custom_minimum_size.x = 4
	add_child(_scroll)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", UI.S1)
	_grid.add_theme_constant_override("v_separation", UI.S1)
	_scroll.add_child(_grid)
	var back := UI.button("Volver", func(): Session.goto(Session.SCENE_MENU), 80, "GhostButton")
	back.position = Vector2(UI.S4, 334)
	add_child(back)
	var hint := UI.label("Cada logro da %d %s, una sola vez. El de cada arma abre su limit break." % [db.achievement_reward(),
		"comisión" if db.achievement_reward() == 1 else "comisiones"], false, UI.C_DIM)
	hint.position = Vector2(UI.S4 + 88, 338)
	add_child(hint)
	# navegación: pestañas en fila; abajo, la lista; de la lista, abajo a «Volver»
	for i in _tab_list.size():
		var b := _tab_list[i]
		b.focus_neighbor_bottom = b.get_path_to(_scroll)
		if i > 0:
			b.focus_neighbor_left = b.get_path_to(_tab_list[i - 1])
		if i + 1 < _tab_list.size():
			b.focus_neighbor_right = b.get_path_to(_tab_list[i + 1])
	_scroll.up_to = _tab_list[0]
	_scroll.focus_neighbor_bottom = _scroll.get_path_to(back)
	back.focus_neighbor_top = back.get_path_to(_scroll)
	_set_filter("")
	UI.enter([tabs, bg, _scroll], 0.05)
	_tab_list[0].grab_focus.call_deferred()


func _set_filter(key: String) -> void:
	_filter = key
	for k in _tabs:
		(_tabs[k] as Button).theme_type_variation = "PrimaryButton" if k == key else "GhostButton"
		if k == key:
			_scroll.up_to = _tabs[k]
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	var db: GameData = Database.data
	var all: Array = db.achievement_list()
	var done := 0
	for a in all:
		if Meta.ach_is_done(str(a["id"])):
			done += 1
	_count.text = "%d/%d conseguidos · %d %s cobradas" % [done, all.size(), done * db.achievement_reward(),
		str(db.meta.get("currency", {}).get("name", "comisiones")).to_lower()]
	var list: Array = all.filter(func(a): return _matches(a))
	# pendientes: primero los que van más avanzados
	if key == "_pending":
		list.sort_custom(func(a, b): return _frac(a) > _frac(b))
	for a in list:
		_grid.add_child(_row(a))
	_scroll.scroll_vertical = 0


func _matches(a: Dictionary) -> bool:
	if _filter == "":
		return true
	if _filter == "_pending":
		return not Meta.ach_is_done(str(a["id"]))
	return str(a["cat"]) == _filter


func _frac(a: Dictionary) -> float:
	return float(Meta.ach_progress(a)) / maxf(1.0, float(a["goal"]))


func _row(a: Dictionary) -> Control:
	var done := Meta.ach_is_done(str(a["id"]))
	var p := Panel.new()
	p.custom_minimum_size = Vector2(COL_W, ROW_H)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_theme_stylebox_override("panel", UI.box(Color(UI.C_PANEL_L if done else UI.C_PANEL, 0.95), UI.C_GOLD if done else UI.C_BORDER, 1, 2))
	var ib := UI.panel(Color(UI.C_BG, 0.9), UI.C_BORDER, 2)
	ib.position = Vector2(4, 4)
	ib.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := UI.image(str(a.get("icon", "")), 1, 16)
	ic.custom_minimum_size = Vector2(16, 16)
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if not done:
		ic.modulate = Color(1, 1, 1, 0.55)
	ib.add_child(ic)
	p.add_child(ib)
	var goal := int(a["goal"])
	var cur := Meta.ach_progress(a)
	var cnt_txt := "HECHO" if done else _value(str(a["stat"]), cur) + "/" + _value(str(a["stat"]), goal)
	# el nombre usa todo el ancho que deja el contador (6 px por carácter)
	var nm := UI.fit_label(str(a["name"]), COL_W - 28 - 4 - 6 * cnt_txt.length() - UI.S2, 1, UI.C_GOLD if done else UI.C_TEXT)
	nm.tooltip_text = str(a["name"])
	nm.position = Vector2(28, 3)
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(nm)
	var desc := UI.fit_label(str(a["desc"]), COL_W - 32, 2, UI.C_DIM)
	desc.position = Vector2(28, 14)
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc.tooltip_text = str(a["desc"])
	p.add_child(desc)
	if done:
		var st := UI.label("HECHO", false, UI.C_GOLD)
		st.position = Vector2(COL_W - 90, 3)
		st.size = Vector2(86, 12)
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		st.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(st)
	else:
		var txt := _value(str(a["stat"]), cur) + "/" + _value(str(a["stat"]), goal)
		var cnt := UI.label(txt, false, UI.C_TEXT)
		cnt.position = Vector2(COL_W - 90, 3)
		cnt.size = Vector2(86, 12)
		cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cnt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(cnt)
	if goal > 1:
		var bar := UI.bar(goal, cur, UI.C_GOLD if done else UI.C_BLUE, COL_W - 32, 4)
		bar.position = Vector2(28, ROW_H - 7)
		p.add_child(bar)
	return p


## Contador legible: tiempos en mm:ss, números con puntos de millar.
func _value(stat: String, v: int) -> String:
	if stat.begins_with("max_survive") or stat == "max_endless":
		return "%d:%02d" % [v / 60, v % 60]
	return GameData._thousands(v)
