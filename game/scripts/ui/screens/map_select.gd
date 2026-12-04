extends Control
## Elegir mapa (data/stages/*.json, en orden): una ficha por mapa con su suelo y
## decorado, la vida de los enemigos (enemy_hp_mult), las comisiones que suelta
## cada jefe (boss_commissions) y si está ganado o bloqueado (con lo que pide:
## "unlock" = ganar el mapa anterior). Los bloqueados se ven con candado y no
## se pueden elegir. Debajo, los modos de partida (data/meta.json "modes"):
## limit break, huecos de arma restringidos y modo ilimitado, uno bajo cada
## mapa que los abre; cerrados (candado y «Gana X») hasta ganar ese mapa. Lo
## elegido se guarda (Meta.set_mode). Luego, elegir candidato.

const CARD_W := 196
const CARD_H := 222
const TOP := 40
const MODE_Y := TOP + CARD_H + 6
const MODE_H := 54

var selected := ""
var cards: Dictionary = {}  # id -> Button
var go_btn: Button
var mode_btns: Dictionary = {}  # id de modo -> ModeButton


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
	# modos de partida, cada uno bajo el mapa que lo abre
	var mprev: Button
	for mid in GameData.MODE_IDS:
		var md: Dictionary = db.mode(mid)
		if md.is_empty():
			continue
		var mb := ModeButton.new()
		mb.setup(self, mid)
		var col := 0
		for i in list.size():
			if str(list[i]["id"]) == str(md.get("unlock", "")):
				col = i
		mb.position = Vector2(UI.S4 + col * (CARD_W + gap), MODE_Y)
		add_child(mb)
		mode_btns[mid] = mb
		if cards.has(str(md.get("unlock", ""))):
			var c: Button = cards[str(md.get("unlock", ""))]
			c.focus_neighbor_bottom = mb.get_path()
			mb.focus_neighbor_top = c.get_path()
		if mprev:
			mprev.focus_neighbor_right = mb.get_path()
			mb.focus_neighbor_left = mprev.get_path()
		mprev = mb
	_refresh_modes()
	UI.enter(cards.values() + mode_btns.values())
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
	var desc := UI.fit_label(str(st.get("description", "")), CARD_W - 16, 3, UI.C_TEXT if open else UI.C_DIM)
	desc.position = Vector2(8, y + 38)
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(desc)
	var facts := VBoxContainer.new()
	facts.position = Vector2(8, y + 80)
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


static func _num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, round(v)) else ("%.1f" % v).replace(".", ",")


## Pinta los modos según lo elegido (Meta.modes) y lo abierto.
func _refresh_modes() -> void:
	for mid in mode_btns:
		(mode_btns[mid] as ModeButton).refresh()


## Pulsar un modo: el limit break y el ilimitado se encienden o apagan; los
## huecos suben uno (y vuelven a 0 al pasar del máximo). `dir` -1 = quita uno.
func toggle_mode(mid: String, dir := 1) -> void:
	if not Meta.mode_unlocked(mid):
		Audio.sfx("ui_cerrar")
		return
	Audio.sfx("ui_elegir")
	if mid == "slots":
		var mx: int = Database.data.max_slots_removed()
		Meta.set_mode(mid, posmod(int(Meta.modes.get("slots", 0)) + dir, mx + 1))
	else:
		Meta.set_mode(mid, not bool(Meta.modes.get(mid, false)))
	_refresh_modes()


## Texto de estado de un modo: [título, línea de detalle, ¿activo?].
static func mode_state(db: GameData, mid: String) -> Array:
	var md: Dictionary = db.mode(mid)
	var nm := str(md.get("name", mid))
	if not Meta.mode_unlocked(mid):
		var need: Dictionary = db.stages.get(str(md.get("unlock", "")), {})
		return [nm, "Gana %s para abrirlo" % str(need.get("name", "el mapa")), false]
	match mid:
		"limit_break":
			var on := bool(Meta.modes.get(mid, false))
			return [nm, "Rivales x%s · armas sin tope" % _num(float(md.get("enemy_hp", 1.5))) if on else "Apagado · pulsa para activarlo", on]
		"slots":
			var n := int(Meta.modes.get("slots", 0))
			var slots: int = db.weapon_slots(n)
			if n <= 0:
				return [nm, "%d huecos (todos) · pulsa para quitar" % slots, false]
			return [nm, "%d %s · +%d %% votos" % [slots, "hueco" if slots == 1 else "huecos",
				int(round(float(md.get("xp_per_slot", 0.1)) * n * 100.0))], true]
		"endless":
			var on := bool(Meta.modes.get(mid, false))
			return [nm, "Sin límite de tiempo" if on else "Apagado · pulsa para activarlo", on]
	return [nm, "", false]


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


## Ficha de un modo de partida: nombre, estado y, si está cerrado, candado con
## lo que pide. Clic o aceptar: cambia el modo; en los huecos, clic derecho o
## izquierda/derecha suben y bajan. Tooltip con la descripción entera.
class ModeButton:
	extends Button

	var screen
	var mid := ""
	var _name: Label
	var _line: Label
	var _state: Label
	var _lock: TextureRect

	func setup(s, id: String) -> void:
		screen = s
		mid = id
		custom_minimum_size = Vector2(CARD_W, MODE_H)
		size = custom_minimum_size
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = "·"
		_lock = UI.image("res://assets/ui/candado.png", 1)
		_lock.position = Vector2(8, 8)
		add_child(_lock)
		_name = UI.label("", false, UI.C_GOLD)
		_name.position = Vector2(8, 6)
		_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_name)
		_state = UI.label("", false, UI.C_BUFF)
		_state.position = Vector2(CARD_W - 8 - 60, 6)
		_state.size = Vector2(60, 12)
		_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_state.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_state)
		_line = UI.fit_label("", CARD_W - 16, 2, UI.C_DIM)
		_line.position = Vector2(8, 22)
		_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_line)
		pressed.connect(func(): screen.toggle_mode(mid))
		gui_input.connect(_on_input)

	func _on_input(e: InputEvent) -> void:
		if mid != "slots" or not Meta.mode_unlocked(mid):
			return
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
			screen.toggle_mode(mid, -1)
			accept_event()
		elif e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right"):
			screen.toggle_mode(mid, -1 if e.is_action_pressed("ui_left") else 1)
			accept_event()

	func refresh() -> void:
		var st: Array = screen.mode_state(Database.data, mid)
		var open := Meta.mode_unlocked(mid)
		var on: bool = st[2]
		_lock.visible = not open
		_name.position.x = 26 if not open else 8
		_name.text = str(st[0])
		_name.add_theme_color_override("font_color", UI.C_GOLD if open else UI.C_DIM)
		_line.text = str(st[1])
		_line.add_theme_color_override("font_color", (UI.C_TEXT if on else UI.C_DIM) if open else UI.C_RED.lightened(0.3))
		_state.text = "" if not open else ("SÍ" if on else "NO") if mid != "slots" else ("-%d" % int(Meta.modes.get("slots", 0)) if on else "NO")
		_state.add_theme_color_override("font_color", UI.C_BUFF if on else UI.C_DIM)
		var sb := UI.box(Color("2a3a22") if on else Color(UI.C_BG, 0.92), UI.C_BUFF if on else UI.C_BORDER, 2 if on else 1, 0)
		for k in ["normal", "pressed"]:
			add_theme_stylebox_override(k, sb)
		var hov := UI.box(Color("34482a") if on else UI.C_PANEL, UI.C_GOLD, 2 if on else 1, 0)
		for k in ["hover", "focus"]:
			add_theme_stylebox_override(k, hov)

	func _make_custom_tooltip(_t: String) -> Object:
		var md: Dictionary = Database.data.mode(mid)
		var extra: Array = []
		if mid == "limit_break":
			for o in Database.data.limit_options():
				extra.append([str(o["name"]), "%s, hasta %d veces por arma" % [str(o.get("desc", "")), int(o.get("max", 1))]])
		elif mid == "slots":
			extra.append(["Izquierda/derecha o clic derecho", "quitar o devolver huecos"])
			extra.append(["Ojo", "la ultra fusión pide 4 armas propias al máximo"])
		if not Meta.mode_unlocked(mid):
			var need: Dictionary = Database.data.stages.get(str(md.get("unlock", "")), {})
			extra.append(["Cerrado", "gana %s para abrirlo" % str(need.get("name", "el mapa"))])
		return UI.tooltip_panel(str(md.get("name", mid)), str(md.get("description", "")), extra, 200)
