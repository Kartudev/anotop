extends Control
## Elegir mapa (data/stages/*.json, en orden): una ficha por mapa con su suelo y
## decorado, la vida de los enemigos (enemy_hp_mult), las comisiones que suelta
## cada jefe (boss_commissions) y si está ganado o bloqueado (con lo que pide:
## "unlock" = ganar el mapa anterior). Los bloqueados se ven con candado y no
## se pueden elegir. Luego, elegir candidato.

const CARD_W := 196
const CARD_H := 236
const TOP := 44

var selected := ""
var cards: Dictionary = {}  # id -> Button
var go_btn: Button


func _ready() -> void:
	UI.design_frame(self)
	Audio.screen("select")
	add_child(UI.background("res://assets/backgrounds/menu.png", 0.8))
	UI.header(self, "Elige mapa")
	add_child(_wallet())
	var db: GameData = Database.data
	var list: Array = db.stage_list()
	var gap := (640 - UI.S4 * 2 - CARD_W * list.size()) / maxi(1, list.size() - 1) if list.size() > 1 else 0
	var prev: Button
	for i in list.size():
		var b := _card(db, list[i])
		b.position = Vector2(UI.S4 + i * (CARD_W + gap), TOP)
		add_child(b)
		if prev:
			prev.focus_neighbor_right = b.get_path()
			b.focus_neighbor_left = prev.get_path()
		prev = b
	var tip := UI.styled("Ganar un mapa abre el siguiente. Los jefes sueltan comisiones para la tienda.", "DimLabel")
	tip.position = Vector2(0, TOP + CARD_H + UI.S3)
	tip.size = Vector2(640, 12)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(tip)
	UI.enter(cards.values())
	var back := UI.button("Volver", func(): Session.goto(Session.SCENE_MENU), 80, "GhostButton")
	back.position = Vector2(UI.S4, 334)
	add_child(back)
	var shop := UI.button("Tienda", func(): Session.goto(Session.SCENE_SHOP), 80)
	shop.position = Vector2(UI.S4 + 88, 334)
	add_child(shop)
	go_btn = UI.button("Elegir candidato", _go, 150, "PrimaryButton")
	go_btn.position = Vector2(640 - 150 - UI.S4, 334)
	add_child(go_btn)
	var first := Session.stage_id if cards.has(Session.stage_id) and Meta.is_unlocked(Session.stage_id) else ""
	if first == "":
		# el último mapa abierto: lo normal es querer jugar el más difícil desbloqueado
		for s in list:
			if Meta.is_unlocked(str(s["id"])):
				first = str(s["id"])
	_select(first)
	if first != "":
		(cards[first] as Button).grab_focus.call_deferred()


## Comisiones en la cartera (arriba a la derecha).
func _wallet() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", UI.S1)
	h.alignment = BoxContainer.ALIGNMENT_END
	h.position = Vector2(640 - 216, UI.S3)
	h.size = Vector2(200, 16)
	h.add_child(UI.image(str(Database.data.meta.get("currency", {}).get("icon", "")), 1))
	h.add_child(UI.shadow_label("%d %s" % [Meta.commissions, str(Database.data.meta.get("currency", {}).get("name", "Comisiones")).to_lower()], false, UI.C_GOLD))
	return h


func _card(db: GameData, st: Dictionary) -> Button:
	var id := str(st["id"])
	var open := Meta.is_unlocked(id)
	var b := Button.new()
	b.custom_minimum_size = Vector2(CARD_W, CARD_H)
	b.size = b.custom_minimum_size
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.clip_contents = true
	# vista del suelo con algo de decorado
	var view := Control.new()
	view.position = Vector2(4, 4)
	view.size = Vector2(CARD_W - 8, 84)
	view.clip_contents = true
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(view)
	var ground := TextureRect.new()
	ground.texture = UI.tex(str(st.get("ground", "")))
	ground.stretch_mode = TextureRect.STRETCH_TILE
	ground.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ground.size = view.size
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(ground)
	var props: Array = st.get("props", [])
	var rnd := RandomNumberGenerator.new()
	rnd.seed = hash(id)
	for k in mini(5, props.size()):
		var img := UI.image(str(props[(k * 2) % props.size()]["sprite"]), 1)
		img.position = Vector2(8 + k * 36 + rnd.randi_range(0, 8), 84 - img.size.y - rnd.randi_range(4, 30))
		view.add_child(img)
	if not open:
		view.modulate = Color(0.35, 0.32, 0.4)
		# candado y sello de «cerrado» sobre la vista
		var lock := HBoxContainer.new()
		lock.alignment = BoxContainer.ALIGNMENT_CENTER
		lock.add_theme_constant_override("separation", UI.S2)
		lock.size = Vector2(view.size.x, 24)
		lock.position = Vector2(4, 32)
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lock.add_child(UI.image("res://assets/ui/candado.png", 2))
		var stc := CenterContainer.new()
		stc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stc.add_child(UI.stamp("CERRADO", Color("e04050")))
		lock.add_child(stc)
		b.add_child(lock)
	var y := 94
	var sub := UI.label(str(st.get("subtitle", "")), false, UI.C_DIM)
	sub.position = Vector2(8, y)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(sub)
	if Meta.has_won(id):
		var ok := UI.label("Ganado x%d" % int(Meta.won[id]), false, UI.C_BUFF)
		ok.position = Vector2(CARD_W - 8 - 100, y)
		ok.size = Vector2(100, 12)
		ok.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		ok.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ok)
	var nm := UI.label(str(st.get("name", id)), true, UI.C_GOLD if open else UI.C_DIM)
	nm.position = Vector2(8, y + 12)
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(nm)
	var desc := UI.fit_label(str(st.get("description", "")), CARD_W - 16, 4, UI.C_TEXT if open else UI.C_DIM)
	desc.position = Vector2(8, y + 38)
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(desc)
	var facts := VBoxContainer.new()
	facts.position = Vector2(8, y + 90)
	facts.add_theme_constant_override("separation", 2)
	facts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(facts)
	var hpm := float(st.get("enemy_hp_mult", 1.0))
	facts.add_child(_fact("Vida de los enemigos: x%s" % _num(hpm), UI.C_TEXT if hpm <= 1.0 else Color("e07070")))
	var bc := int(st.get("boss_commissions", 0))
	var cur: Dictionary = db.meta.get("currency", {})
	facts.add_child(_fact("Cada jefe suelta %d %s" % [bc, str(cur.get("singular", "comisión")) if bc == 1 else str(cur.get("name", "Comisiones")).to_lower()], UI.C_GOLD))
	if not open:
		var need: Dictionary = db.stages.get(str(st.get("unlock", "")), {})
		facts.add_child(_fact("Gana en %s para abrirlo" % str(need.get("name", "el mapa anterior")), UI.C_RED.lightened(0.3)))
	else:
		facts.add_child(_fact("Ganas si aguantas %d min" % int(float(st.get("duration", 600)) / 60.0), UI.C_DIM))
	b.button_down.connect(func(): b.set_meta("armed", selected == id))
	b.pressed.connect(func():
		if not open:
			Audio.sfx("ui_cerrar")
			return
		if b.get_meta("armed", false):
			_go()
		else:
			_select(id))
	b.focus_entered.connect(func():
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and open:
			_select(id))
	cards[id] = b
	return b


func _fact(text: String, color: Color) -> Label:
	var l := UI.label(text, false, color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, round(v)) else ("%.1f" % v).replace(".", ",")


func _select(id: String) -> void:
	selected = id
	go_btn.disabled = id == ""
	for k in cards:
		var on: bool = k == id
		var sb := UI.box(UI.C_PANEL_L if on else Color(UI.C_BG, 0.92), UI.C_GOLD if on else UI.C_BORDER, 2 if on else 1, 0)
		var b: Button = cards[k]
		for st in ["normal", "focus", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, sb if st != "hover" or on else UI.box(UI.C_PANEL, UI.C_DIM, 1, 0))


func _go() -> void:
	if selected == "" or not Meta.is_unlocked(selected):
		return
	Session.stage_id = selected
	Session.goto(Session.SCENE_SELECT)
