extends Control
## Selección de candidato (data/characters/*.json): lista a la izquierda (botones
## navegables con teclado/mando), ficha del elegido a la derecha con sus
## estadísticas, su rasgo, su rol y las armas que le pueden salir (propias y
## comunes, leídas de los datos; las comunes afines a su estilo, en verde). Señalar un arma (ratón, foco o dedo) la describe en un
## recuadro fijo; con el ratón sale además la ficha completa en un tooltip.
## Al elegir uno, su frase ("quote") sale en un bocadillo de cómic junto al retrato.

const LIST_X := 16
const LIST_W := 170
const ROW_H := 58
const DETAIL_X := 198

var selected_id := ""
var rows: Dictionary = {}  # id -> Button
var detail_root: Control
var start_btn: Button
var bubble: SpeechBubble
var _armed := false


func _ready() -> void:
	UI.design_frame(self)
	Audio.screen("select")
	add_child(UI.background("res://assets/backgrounds/menu.png", 0.78))
	UI.header(self, "Elige candidato", LIST_X)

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
	UI.enter(rows.values())

	detail_root = Control.new()
	detail_root.position = Vector2(DETAIL_X, 40)
	add_child(detail_root)

	bubble = SpeechBubble.new()
	add_child(bubble)

	var back := UI.button("Volver", func(): Session.goto(Session.SCENE_MAPS), 80, "GhostButton")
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
	var changed := id != selected_id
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
	var role := str(ch.get("role", ""))
	v.add_child(UI.styled(str(ch.get("title", "")) + ("  ·  " + role if role != "" else ""), "DimLabel"))
	v.add_child(UI.styled(str(ch.get("description", "")), "", text_w))
	var perk := UI.styled(str(ch.get("perk", "")), "", text_w)
	perk.add_theme_color_override("font_color", UI.C_BUFF)
	v.add_child(perk)
	# estadísticas: las básicas siempre y las demás si el candidato las cambia;
	# en verde o rojo lo que difiere del valor por defecto
	var grid := GridContainer.new()
	grid.columns = 6
	grid.position = Vector2(0, 128)
	grid.add_theme_constant_override("h_separation", UI.S3)
	grid.add_theme_constant_override("v_separation", 2)
	detail_root.add_child(grid)
	# con las mejoras permanentes de la tienda (en dorado lo que suben)
	var stats := db.base_stats(id)
	var own := stats.duplicate()
	db.apply_meta(stats, Meta.levels)
	var keys: Array = select_stats(db, id)
	for k in stats:
		if not k in keys and not is_equal_approx(float(stats[k]), float(own[k])):
			keys.append(k)  # lo que solo cambia por la tienda también se ve
	for k in keys:
		var sd: Dictionary = db.stats[k]
		var dv := float(sd.get("default", 0))
		var v2 := float(stats[k])
		var better := v2 < dv if k == "cooldown" else v2 > dv
		var color := UI.C_TEXT if is_equal_approx(v2, dv) else (UI.C_BUFF if better else Color("e07070"))
		var tip := str(sd["description"])
		if not is_equal_approx(v2, float(own[k])):
			color = UI.C_GOLD
			tip += "
Con mejoras permanentes: %s (sin ellas, %s)." % [db.format_stat(k, v2), db.format_stat(k, float(own[k]))]
		grid.add_child(UI.icon_value(str(sd["icon"]), str(sd["name"]), UI.C_DIM, tip, str(sd["name"])))
		grid.add_child(UI.label(db.format_stat(k, v2), false, color))
	# armas: propias y comunes (las que le pueden salir); señala una para verla
	_weapons_section(db, id, ch, W)
	# fase
	if changed:
		bubble.say(str(ch.get("quote", "")), Vector2(DETAIL_X + 100, 4), Vector2(DETAIL_X + 84, 50))
	var stage: Dictionary = db.stages.get(Session.stage_id, db.stage_list()[0])
	var sl := UI.styled("%s · %s: %s" % [stage.get("subtitle", ""), stage.get("name", ""), stage.get("description", "")], "DimLabel", W)
	sl.position = Vector2(0, 270)
	detail_root.add_child(sl)
	# modos de partida elegidos en «Elige mapa»
	var rm := Meta.run_modes()
	var on: Array = []
	if rm["limit_break"]:
		on.append(str(db.mode("limit_break").get("name", "Limit break")))
	if int(rm["slots"]) > 0:
		on.append("%d %s de arma (+%d %% votos)" % [db.weapon_slots(int(rm["slots"])), "hueco" if db.weapon_slots(int(rm["slots"])) == 1 else "huecos",
			int(round(float(db.mode("slots").get("xp_per_slot", 0.1)) * int(rm["slots"]) * 100.0))])
	if rm["endless"]:
		on.append(str(db.mode("endless").get("name", "Modo ilimitado")))
	if not on.is_empty():
		var ml := UI.label("Modos: " + " · ".join(on), false, InfoCards.C_LIMIT)
		ml.position = Vector2(0, 270 + sl.get_combined_minimum_size().y + 2)
		detail_root.add_child(ml)


## Estadísticas que se enseñan en la ficha: SELECT_STATS siempre y el resto de
## stats.json si el candidato tiene un valor distinto del de por defecto.
const SELECT_STATS := ["max_hp", "move_speed", "might", "cooldown", "area", "armor", "regen", "pickup", "luck"]


static func select_stats(db: GameData, id: String) -> Array:
	var out: Array = SELECT_STATS.filter(func(k): return db.stats.has(k))
	var base := db.base_stats(id)
	for k in db.stats:
		if not k in out and not is_equal_approx(float(base[k]), float(db.stats[k].get("default", 0))):
			out.append(k)
	return out


func _weapons_section(db: GameData, id: String, ch: Dictionary, W: int) -> void:
	var groups := InfoText.arsenal_groups(db, id)
	# las comunes que encajan con su estilo (afinidad > 1) van primero y en verde
	var aff: Dictionary = ch.get("affinity", {}).get("weapons", {})
	var commons: Array = groups["common"].duplicate()
	commons.sort_custom(func(a, b): return float(aff.get(a, 1.0)) > float(aff.get(b, 1.0)))
	groups["common"] = commons
	var start := str(ch["start_weapon"])
	var head := UI.styled("Armas", "HeadingLabel")
	head.position = Vector2(0, 190)
	detail_root.add_child(head)
	var hint := UI.label("(toca o pasa el ratón)", false, UI.C_DIM)
	hint.position = Vector2(44, 190)
	detail_root.add_child(hint)
	# una fila por grupo (etiqueta + iconos); el tamaño de los iconos se ajusta
	# al grupo más largo para que todo quepa en el hueco de la ficha
	const LABEL_W := 48
	const CHIPS_W := 182
	var biggest := maxi(1, maxi(groups["own"].size(), groups["common"].size()))
	var cw := clampi(int(CHIPS_W / biggest) - 2, 16, 28)
	var rows := VBoxContainer.new()
	rows.position = Vector2(0, 204)
	rows.add_theme_constant_override("separation", 2)
	detail_root.add_child(rows)
	var bx := LABEL_W + CHIPS_W + UI.S1 + 2
	var box := UI.panel(Color(UI.C_BG, 0.92), UI.C_BORDER, UI.S1 + 2)
	box.position = Vector2(bx, 190)
	box.custom_minimum_size = Vector2(W - bx, 78)
	box.size = box.custom_minimum_size
	box.clip_contents = true
	detail_root.add_child(box)
	var chips: Array[InfoChip] = []
	var show_weapon := func(wid: String, chip: InfoChip):
		for c in chips:
			c.selected = c == chip
		for c in box.get_children():
			c.queue_free()
		box.add_child(_weapon_blurb(db, wid, wid == start, W - bx - 12, float(aff.get(wid, 1.0)) > 1.0))
	var first: InfoChip
	var first_id := ""
	for g in [["Propias", groups["own"]], ["Comunes", groups["common"]]]:
		if g[1].is_empty():
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		var gl := UI.label(str(g[0]), false, UI.C_DIM)
		gl.custom_minimum_size = Vector2(LABEL_W, 0)
		gl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(gl)
		var flow := HFlowContainer.new()
		flow.custom_minimum_size.x = CHIPS_W
		flow.add_theme_constant_override("h_separation", 2)
		flow.add_theme_constant_override("v_separation", 2)
		row.add_child(flow)
		rows.add_child(row)
		for wid in g[1]:
			var wd: Dictionary = db.weapons[wid]
			var border := UI.C_GOLD if wid == start else (UI.C_BUFF if float(aff.get(wid, 1.0)) > 1.0 else UI.C_BORDER)
			var chip := InfoChip.new().setup(str(wd.get("icon", "")), "", border, 0, Vector2(cw, 24))
			var w_id: String = wid
			chip.tip = func(): return InfoCards.as_tooltip(InfoCards.weapon(db, w_id, 0, InfoCards.TIP_W))
			chip.inspect.connect(func(): show_weapon.call(w_id, chip))
			# con el mando, bajar desde la lista de candidatos no debe saltar aquí
			chip.focus_mode = Control.FOCUS_CLICK
			flow.add_child(chip)
			chips.append(chip)
			if wid == start or first == null:
				first = chip
				first_id = wid
	if first:
		show_weapon.call(first_id, first)


## Recuadro corto de un arma: nombre, tipo, si es la inicial y descripción.
func _weapon_blurb(db: GameData, wid: String, is_start: bool, w: int, synergy := false) -> Control:
	var d: Dictionary = db.weapons[wid]
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", UI.S1)
	top.add_child(UI.image(str(d.get("icon", "")), 1))
	top.add_child(UI.label(str(d["name"]), false, UI.C_GOLD))
	var tags: Array = [InfoText.mechanic_name(d)]
	if is_start:
		tags.push_front("Inicial")
	if InfoText.is_common(d):
		tags.append("Común")
	if synergy:
		tags.append("Le sale más")
	v.add_child(top)
	v.add_child(UI.label(" · ".join(tags), false, UI.C_DIM))
	v.add_child(UI.fit_label(str(d.get("description", "")), w, 3 if InfoText.weapon_fusion_lines(db, wid).is_empty() else 2, UI.C_TEXT))
	var fl := InfoText.weapon_fusion_lines(db, wid)
	if not fl.is_empty():
		var f := UI.label("Fusión: " + str(fl[0]).trim_prefix("Al máximo "), false, UI.C_DIM)
		f.custom_minimum_size.x = w
		f.clip_text = true
		f.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(f)
	return v


func _start() -> void:
	if selected_id == "":
		return
	Session.choose(selected_id)
	Session.goto(Session.SCENE_GAME)


## Bocadillo de cómic: papel con borde de tinta y un pico que apunta a quien habla.
## Aparece con un pequeño salto y suena al cambiar de frase.
class SpeechBubble:
	extends Control

	const PAD := Vector2(8, 5)
	const MAX_W := 300.0
	var text := ""
	var tail_to := Vector2.ZERO  # punta del pico, en coordenadas de la pantalla
	var _lines: PackedStringArray = []
	var _box := Vector2.ZERO

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		hide()

	func say(t: String, at: Vector2, tail: Vector2) -> void:
		text = t
		if t == "":
			hide()
			return
		_lines = _wrap(t)
		var w := 0.0
		for l in _lines:
			w = maxf(w, UI.font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FONT_SIZE).x)
		_box = Vector2(w, _lines.size() * 12) + PAD * 2
		position = at
		size = _box
		tail_to = tail
		pivot_offset = Vector2(0, _box.y)
		show()
		queue_redraw()
		if UI.anim_mode < 2:
			scale = Vector2(0.6, 0.6)
			var tw := create_tween()
			tw.tween_property(self, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		Audio.sfx("ui_bocadillo")

	func _wrap(t: String) -> PackedStringArray:
		var out: PackedStringArray = []
		var line := ""
		for word in t.split(" "):
			var cand := word if line == "" else line + " " + word
			if line != "" and UI.font.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FONT_SIZE).x > MAX_W - PAD.x * 2:
				out.append(line)
				line = word
			else:
				line = cand
		if line != "":
			out.append(line)
		return out

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, _box)
		# pico: sale del borde de abajo, cerca de la izquierda, hacia quien habla
		var tip := tail_to - position
		var base_a := Vector2(8, _box.y - 2)
		var base_b := Vector2(26, _box.y - 2)
		var mid := base_a.lerp(base_b, 0.5)
		draw_colored_polygon(PackedVector2Array([base_a + Vector2(-1, 0), base_b + Vector2(1, 0), tip]), UI.C_INK)
		draw_rect(r.grow(1), UI.C_INK)
		draw_rect(r, UI.C_PAPER)
		# relleno del pico (2 px dentro de la tinta) y unión con el papel
		draw_colored_polygon(PackedVector2Array([base_a + Vector2(1, 0), base_b + Vector2(-1, 0), tip + (mid - tip).normalized() * 3.0]), UI.C_PAPER)
		for i in _lines.size():
			draw_string(UI.font, PAD + Vector2(0, 10 + i * 12), _lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FONT_SIZE, UI.C_INK)
