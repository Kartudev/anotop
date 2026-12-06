extends Control
## Tienda de mejoras permanentes (data/meta.json, autoload Meta). Las mejoras
## van por grupos (meta.groups: Aguante, Ofensiva, Campaña), cada uno con su
## título y una rejilla de 3 columnas, todo dentro de una lista con scroll
## (rueda, arrastrar con el dedo o moviendo el foco con teclado/mando, que la
## lleva sola). Cada ficha: icono, nombre, efecto actual, compras (puntos) y
## precio. Pulsar la ficha compra (si llega la cartera). Abajo, reembolsar
## todo (pide confirmar con una segunda pulsación) y volver.

const COLS := 3
const CARD_W := 192
const CARD_H := 78
const TOP := 52
const LIST_H := 262

var cards: Array[Button] = []
## Ids de mejora en el orden de `cards`.
var card_ids: Array = []
var scroll: ScrollContainer
var _wallet_l: Label
var _refund: Button
var _refund_armed := false
var _msg: Label
var _msg_t := 0.0
var _down_scroll := 0  # scroll al apretar una ficha (arrastrar no compra)
var _down_pos := Vector2.ZERO  # puntero al apretar una ficha


func _ready() -> void:
	UI.design_frame(self)
	Audio.screen("menu")
	add_child(UI.background("res://assets/backgrounds/menu.png", 0.82))
	UI.header(self, "Tienda de favores")
	var sub := UI.styled("Mejoras para siempre. Se pagan con las comisiones que sueltan los jefes y los logros.", "DimLabel")
	sub.position = Vector2(UI.S4, 38)
	add_child(sub)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", UI.S1)
	h.alignment = BoxContainer.ALIGNMENT_END
	h.position = Vector2(640 - 216, UI.S3)
	h.size = Vector2(200, 16)
	h.add_child(UI.image(str(Database.data.meta.get("currency", {}).get("icon", "")), 1))
	_wallet_l = UI.shadow_label("", true, UI.C_GOLD)
	h.add_child(_wallet_l)
	add_child(h)
	var db: GameData = Database.data
	scroll = ScrollContainer.new()
	scroll.position = Vector2(UI.S4, TOP)
	scroll.size = Vector2(640 - 2 * UI.S4, LIST_H)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.get_v_scroll_bar().custom_minimum_size.x = 4
	add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", UI.S1)
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(list)
	var groups: Array = db.meta_groups()
	if groups.is_empty():
		groups = [{"id": "", "name": ""}]
	var sections: Array = []
	for g in groups:
		var ups: Array = db.meta_upgrades_in(str(g.get("id", ""))) if str(g.get("id", "")) != "" else db.meta_upgrades()
		if ups.is_empty():
			continue
		if str(g.get("name", "")) != "":
			list.add_child(_group_title(g))
		var grid := GridContainer.new()
		grid.columns = COLS
		grid.add_theme_constant_override("h_separation", UI.S2)
		grid.add_theme_constant_override("v_separation", 6)
		grid.mouse_filter = Control.MOUSE_FILTER_PASS
		list.add_child(grid)
		sections.append(grid)
		for u in ups:
			var b := Button.new()
			b.custom_minimum_size = Vector2(CARD_W, CARD_H)
			b.focus_mode = Control.FOCUS_ALL
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			# PASS: arrastrar con el dedo sobre una ficha también mueve la lista
			b.mouse_filter = Control.MOUSE_FILTER_PASS
			var id := str(u["id"])
			b.button_down.connect(func():
				_down_scroll = scroll.scroll_vertical
				_down_pos = get_global_mouse_position())
			b.pressed.connect(func():
				if _was_drag():
					return  # era un arrastre de la lista, no una compra
				_buy(id))
			grid.add_child(b)
			cards.append(b)
			card_ids.append(id)
	var back := UI.button("Volver", func(): Session.goto(Session.SCENE_MENU), 80, "GhostButton")
	back.position = Vector2(UI.S4, 334)
	add_child(back)
	var play := UI.button("Jugar", func(): Session.goto(Session.SCENE_MAPS), 100, "PrimaryButton")
	play.position = Vector2(640 - 100 - UI.S4, 334)
	add_child(play)
	_refund = UI.button("", _on_refund, 190)
	_refund.position = Vector2(640 - 100 - UI.S4 - 190 - UI.S2, 334)
	add_child(_refund)
	_msg = UI.shadow_label("", false, UI.C_GOLD)
	_msg.position = Vector2(0, 318)
	_msg.size = Vector2(640, 12)
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_msg)
	_link_focus(sections, back)
	_refresh()
	UI.enter(cards, 0.015)
	if not cards.is_empty():
		cards[0].grab_focus.call_deferred()


## ¿La pulsación que acaba fue un arrastre? (la lista se ha movido o el
## puntero se ha ido más de 8 px desde donde se apretó; con teclado o mando, no)
func _was_drag() -> bool:
	return absi(scroll.scroll_vertical - _down_scroll) > 4 or get_global_mouse_position().distance_to(_down_pos) > 8.0


## Título de un grupo: nombre en dorado y su descripción al lado, con filete.
func _group_title(g: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UI.S2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.custom_minimum_size = Vector2(COLS * CARD_W + (COLS - 1) * UI.S2, 14)
	var nm := UI.shadow_label(str(g.get("name", "")).to_upper(), false, UI.C_GOLD)
	row.add_child(nm)
	var d := UI.label(str(g.get("description", "")), false, UI.C_DIM)
	d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d.clip_text = true
	row.add_child(d)
	return row


## Teclado/mando: arriba/abajo pasan de un grupo al siguiente por la misma
## columna (o la última ficha de la fila, si es más corta); abajo del todo, los
## botones de abajo.
func _link_focus(sections: Array, below: Control) -> void:
	var rows: Array = []  # filas de fichas de todos los grupos, en orden
	for grid in sections:
		var kids: Array = grid.get_children()
		for r in range(0, kids.size(), COLS):
			rows.append(kids.slice(r, mini(r + COLS, kids.size())))
	for ri in rows.size():
		var row: Array = rows[ri]
		for ci in row.size():
			var b: Button = row[ci]
			if ci > 0:
				b.focus_neighbor_left = row[ci - 1].get_path()
			if ci < row.size() - 1:
				b.focus_neighbor_right = row[ci + 1].get_path()
			if ri > 0:
				var up: Array = rows[ri - 1]
				b.focus_neighbor_top = up[mini(ci, up.size() - 1)].get_path()
			if ri < rows.size() - 1:
				var dn: Array = rows[ri + 1]
				b.focus_neighbor_bottom = dn[mini(ci, dn.size() - 1)].get_path()
			else:
				b.focus_neighbor_bottom = below.get_path()


func _process(delta: float) -> void:
	if _msg_t > 0.0:
		_msg_t -= delta
		_msg.modulate.a = clampf(_msg_t, 0.0, 1.0)


func _say(text: String, color := UI.C_GOLD) -> void:
	_msg.text = text
	_msg.add_theme_color_override("font_color", color)
	_msg_t = 2.5


func _buy(id: String) -> void:
	var db: GameData = Database.data
	var u := db.meta_upgrade(id)
	if Meta.price(id) < 0:
		_say("%s ya está al máximo." % u["name"], UI.C_DIM)
		Audio.sfx("ui_cerrar")
	elif Meta.buy(id):
		_say("%s: ahora %s" % [u["name"], _effect(u, Meta.level(id))])
		Audio.sfx("nivel")
	else:
		_say("Te faltan %d comisiones." % (Meta.price(id) - Meta.commissions), UI.C_RED.lightened(0.3))
		Audio.sfx("ui_cerrar")
	_refund_armed = false
	_refresh()


func _on_refund() -> void:
	if Meta.spent() <= 0:
		_say("No hay nada que reembolsar.", UI.C_DIM)
		return
	if not _refund_armed:
		_refund_armed = true
		_refresh()
		return
	var back := Meta.refund_all()
	_refund_armed = false
	_say("Reembolsadas %d comisiones. Las mejoras vuelven a cero." % back)
	Audio.sfx("urna")
	_refresh()


## Lo que da con `lv` compras: "+50 %", "x1,25 más rápido", "+2", "+3 re-rolls".
func _effect(u: Dictionary, lv: int) -> String:
	return Database.data.meta_effect_text(u, lv)


func _refresh() -> void:
	var db: GameData = Database.data
	_wallet_l.text = str(Meta.commissions)
	var spent := Meta.spent()
	_refund.text = ("¿Seguro? Pulsa otra vez" if _refund_armed else "Reembolsar todo (%d)" % spent)
	_refund.disabled = spent <= 0
	for i in cards.size():
		var u: Dictionary = db.meta_upgrade(str(card_ids[i]))
		var b := cards[i]
		for c in b.get_children():
			c.queue_free()
		var id := str(u["id"])
		var lv := Meta.level(id)
		var mx := db.meta_max_level(id)
		var price := Meta.price(id)
		var sd: Dictionary = db.stats.get(str(u.get("stat", "")), {})
		var icon_bg := UI.panel(Color(UI.C_BG, 0.9), UI.C_BORDER, 3)
		icon_bg.position = Vector2(6, 6)
		icon_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_bg.add_child(UI.image(db.meta_icon(u), 2))
		b.add_child(icon_bg)
		var nm := UI.fit_label(str(u["name"]), CARD_W - 40, 1, UI.C_GOLD if lv > 0 else UI.C_TEXT)
		nm.position = Vector2(34, 6)
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(nm)
		var what := "Re-rolls" if str(u.get("effect", "")) == "rerolls" else str(sd.get("name", u.get("stat", "")))
		var st := UI.label("%s: %s" % [what, _effect(u, lv) if lv > 0 else "sin mejorar"], false, UI.C_BUFF if lv > 0 else UI.C_DIM)
		st.position = Vector2(34, 18)
		st.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(st)
		var desc := UI.fit_label(str(u["description"]), CARD_W - 12, 2, UI.C_DIM)
		desc.position = Vector2(6, 34)
		desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(desc)
		# compras: un punto por compra posible
		for k in mx:
			var dot := UI.rect(Vector2(6 + k * 8, CARD_H - 12), Vector2(6, 6), UI.C_GOLD if k < lv else Color(UI.C_BORDER, 0.9))
			b.add_child(dot)
		var pl := UI.label("MÁX" if price < 0 else "%d" % price, false,
			UI.C_DIM if price < 0 else (UI.C_GOLD if Meta.commissions >= price else Color("e07070")))
		pl.position = Vector2(CARD_W - 60, CARD_H - 15)
		pl.size = Vector2(40, 12)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pl)
		if price >= 0:
			var ic := UI.image(str(db.meta.get("currency", {}).get("icon", "")), 1)
			ic.position = Vector2(CARD_W - 16, CARD_H - 16)
			b.add_child(ic)
