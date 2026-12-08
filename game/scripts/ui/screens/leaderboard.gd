extends Control
## Clasificación (menú → Clasificación): pestaña «Global» y una por candidato,
## en «Legislatura» (10 min) o «Ilimitado». Top 100 con tiempo, bajas, mapa y
## modos, tu posición aunque quede fuera y el apodo con el que publicas. Se ve
## sin identidad; para salir hace falta nube (código o Google) y apodo.
## Reglas del orden en docs/clasificacion.md (las aplica el servidor).

const LIST_Y := 96
const LIST_H := 208
const ROW_H := 13
## Columnas: [título, x, ancho, alineada a la derecha]
const COLS := [
	["Puesto", 0, 52, true], ["Apodo", 62, 120, false], ["Tiempo", 186, 48, true], ["Bajas", 238, 44, true],
	["Candidato", 288, 100, false], ["Mapa", 392, 90, false], ["Modos", 486, 112, false],
]
const TAB_NAMES := {
	"almendro_trunez_frijol": "Frijol", "fumada_colgau": "Colgau",
	"perro_farsez": "Farsez", "sanvago_abrahamscal": "Abrahamscal",
}

var _who := "global"
var _mode := "normal"
var _tabs: Dictionary = {}
var _modes: Dictionary = {}
var _rows: VBoxContainer
var _scroll: ScrollContainer
var _mine: Control
var _msg: Label
var _nick_lbl: Label
var _nick_btn: Button
var _nick_input: LineEdit
var _cloud: CloudPanel
## Petición en curso: las respuestas de pestañas anteriores se ignoran.
var _seq := 0


func _ready() -> void:
	UI.design_frame(self)
	Audio.screen("menu")
	add_child(UI.background("res://assets/backgrounds/menu.png", 0.82))
	UI.header(self, "Clasificación")
	var db: GameData = Database.data

	var tabs := _row_box(Vector2(UI.S4, 40))
	var list: Array = [["global", "Global"]]
	for c in db.character_list():
		var id := str(c["id"])
		list.append([id, TAB_NAMES.get(id, str(c["name"]))])
	for t in list:
		var key: String = t[0]
		var b := UI.button(str(t[1]), func(): _select(key, _mode), 0, "GhostButton")
		tabs.add_child(b)
		_tabs[key] = b

	var modes := _row_box(Vector2(UI.S4, 64))
	for m in [["normal", "Legislatura"], ["endless", "Ilimitado"]]:
		var key: String = m[0]
		var b := UI.button(str(m[1]), func(): _select(_who, key), 0, "GhostButton")
		modes.add_child(b)
		_modes[key] = b

	# apodo (a la derecha)
	var nick := _row_box(Vector2(230, 64))
	nick.size = Vector2(640 - 230 - UI.S4, 20)
	nick.alignment = BoxContainer.ALIGNMENT_END
	_nick_lbl = UI.label("", false, UI.C_DIM)
	_nick_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nick.add_child(_nick_lbl)
	_nick_input = LineEdit.new()
	_nick_input.placeholder_text = "Tu apodo"
	_nick_input.max_length = 16
	_nick_input.custom_minimum_size = Vector2(140, 20)
	_nick_input.add_theme_stylebox_override("normal", UI.box(UI.C_BG, UI.C_PANEL_L, 1, 4))
	_nick_input.add_theme_stylebox_override("focus", UI.box(Color(0, 0, 0, 0), UI.C_GOLD, 1, 4))
	_nick_input.add_theme_color_override("font_color", UI.C_TEXT)
	_nick_input.text_submitted.connect(_save_nick)
	_nick_input.hide()
	nick.add_child(_nick_input)
	_nick_btn = UI.button("", _on_nick_button)
	_nick_btn.hide()
	nick.add_child(_nick_btn)

	add_child(UI.card_bg(Vector2(UI.S4 - 4, LIST_Y - 12), Vector2(640 - 2 * UI.S4 + 8, LIST_H + 34), 0.92))
	var head := _row([], UI.C_GOLD, true)
	head.position = Vector2(UI.S4, LIST_Y - 10)
	add_child(head)
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(UI.S4, LIST_Y + 4)
	_scroll.size = Vector2(640 - 2 * UI.S4, LIST_H - 4)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.focus_mode = Control.FOCUS_ALL
	_scroll.get_v_scroll_bar().custom_minimum_size.x = 4
	_scroll.gui_input.connect(_scroll_keys)
	add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 0)
	_scroll.add_child(_rows)
	add_child(UI.rect(Vector2(UI.S4, LIST_Y + LIST_H + 2), Vector2(640 - 2 * UI.S4, 1), Color(UI.C_GOLD, 0.4)))
	_mine = Control.new()
	_mine.position = Vector2(UI.S4, LIST_Y + LIST_H + 6)
	add_child(_mine)

	var back := UI.button("Volver", func(): Session.goto(Session.SCENE_MENU), 80, "GhostButton")
	back.position = Vector2(UI.S4, 334)
	add_child(back)
	_msg = UI.fit_label("", 640 - UI.S4 * 2 - 90, 1, UI.C_DIM)
	_msg.position = Vector2(UI.S4 + 88, 338)
	add_child(_msg)
	_cloud = CloudPanel.new()
	_cloud.closed.connect(func(): _select(_who, _mode))
	add_child(_cloud)
	_select("global", "normal")
	(_tabs["global"] as Button).grab_focus.call_deferred()


func _row_box(pos: Vector2) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", UI.S1)
	h.position = pos
	add_child(h)
	return h


func _scroll_keys(event: InputEvent) -> void:
	var step := 0
	if event.is_action_pressed("ui_down", true):
		step = ROW_H * 3
	elif event.is_action_pressed("ui_up", true) and _scroll.scroll_vertical > 0:
		step = -ROW_H * 3
	if step != 0:
		_scroll.scroll_vertical += step
		_scroll.accept_event()


## Una fila (o la cabecera, si `titles`) con las columnas de COLS.
func _row(values: Array, color: Color, titles := false) -> Control:
	var r := Control.new()
	r.custom_minimum_size = Vector2(640 - 2 * UI.S4 - 8, ROW_H)
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	for i in COLS.size():
		var c: Array = COLS[i]
		var l := UI.label(str(c[0]) if titles else str(values[i]), false, color)
		l.position = Vector2(c[1], 0)
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.size = Vector2(c[2], ROW_H)
		if c[3]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		r.add_child(l)
	return r


## Valores de una fila del servidor (nada de lo que llega se da por bueno).
func _values(rank: String, e: Dictionary) -> Array:
	var db: GameData = Database.data
	var t := maxi(0, int(e.get("time", 0)))
	var ch := str(e.get("character", ""))
	var stage: Dictionary = db.stages.get(str(e.get("stage", "")), {})
	var modes: Array = []
	if e.get("limit_break") == true:
		modes.append("Limit")
	var slots := int(e.get("slots", 0))
	if slots > 0:
		modes.append("-%d huecos" % slots if slots > 1 else "-1 hueco")
	return [rank, str(e.get("nickname", "")).substr(0, 16), "%02d:%02d" % [t / 60, t % 60], str(int(e.get("kills", 0))),
		TAB_NAMES.get(ch, ch), str(stage.get("name", "")), " · ".join(modes)]


func _select(who: String, mode: String) -> void:
	_who = who
	_mode = mode
	for k in _tabs:
		(_tabs[k] as Button).theme_type_variation = "PrimaryButton" if k == who else "GhostButton"
	for k in _modes:
		(_modes[k] as Button).theme_type_variation = "PrimaryButton" if k == mode else "GhostButton"
	_seq += 1
	var seq := _seq
	_clear()
	_nick_state()
	if not CloudSave.enabled:
		_note("La clasificación solo está en la versión web.")
		return
	_note("Contando papeletas…")
	var data: Dictionary = await CloudSave.fetch_board(who, mode)
	if seq != _seq or not is_inside_tree():
		return
	_clear()
	_nick_state()
	if data.is_empty():
		_note("No se pudo cargar. Prueba en un momento.", UI.C_RED)
		return
	_fill(data)


func _clear() -> void:
	for c in _rows.get_children() + _mine.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	_scroll.scroll_vertical = 0


func _note(text: String, color := UI.C_DIM) -> void:
	_msg.text = text
	_msg.add_theme_color_override("font_color", color)


func _fill(data: Dictionary) -> void:
	var rows: Variant = data.get("rows")
	var me: Variant = data.get("me")
	var my_nick := str(me.get("nickname", "")) if typeof(me) == TYPE_DICTIONARY else CloudSave.nickname
	var n := 0
	if typeof(rows) == TYPE_ARRAY:
		for e in rows:
			if typeof(e) != TYPE_DICTIONARY or n >= 100:
				continue
			n += 1
			var own := my_nick != "" and str(e.get("nickname", "")) == my_nick
			_rows.add_child(_row(_values("%dº" % n, e), UI.C_GOLD if own else UI.C_TEXT))
	if n == 0:
		_rows.add_child(UI.styled("Todavía no hay marcas aquí. La primera puede ser la tuya.", "DimLabel"))
	if typeof(me) == TYPE_DICTIONARY:
		var rank := int(me.get("rank", 0))
		_mine.add_child(_row(_values("10000+" if rank > 10000 else "%dº" % rank, me), UI.C_GOLD))
	else:
		var why := "Sin marca tuya en esta tabla todavía."
		if not CloudSave.is_linked():
			why = "Para aparecer, activa el guardado en la nube (código o Google) y elige un apodo."
		elif CloudSave.nickname == "":
			why = "Elige un apodo: sin apodo tus partidas no se publican."
		_mine.add_child(UI.label(why, false, UI.C_DIM))
	_note("Orden: tiempo, mapa más difícil y bajas. Se actualiza cada par de minutos.")


## Texto y botón del apodo según haya identidad y apodo.
func _nick_state() -> void:
	_nick_input.hide()
	_nick_lbl.show()
	_nick_btn.visible = CloudSave.enabled
	if not CloudSave.is_linked():
		_nick_lbl.text = ""
		_nick_btn.text = "Activar la nube"
	elif CloudSave.nickname == "":
		_nick_lbl.text = "Sin apodo"
		_nick_btn.text = "Elegir apodo"
	else:
		_nick_lbl.text = "Publicas como %s" % CloudSave.nickname
		_nick_btn.text = "Cambiar"


## En el navegador el apodo se escribe en el cuadro del sistema (sirve en el
## móvil); fuera, en el campo.
func _on_nick_button() -> void:
	if not CloudSave.is_linked():
		_cloud.open()
		return
	if OS.has_feature("web"):
		var win: JavaScriptObject = JavaScriptBridge.get_interface("window")
		var r: Variant = win.prompt("Tu apodo público (3 a 16 letras o números). No pongas tu nombre real.", CloudSave.nickname) if win else null
		if typeof(r) == TYPE_STRING and str(r).strip_edges() != "":
			_save_nick(str(r))
		return
	if _nick_input.visible:
		_save_nick(_nick_input.text)
		return
	_nick_lbl.hide()
	_nick_input.text = CloudSave.nickname
	_nick_input.show()
	_nick_input.grab_focus.call_deferred()
	_nick_btn.text = "Guardar"


func _save_nick(text: String) -> void:
	_note("Guardando…")
	var r: Dictionary = await CloudSave.set_nickname(text.strip_edges())
	if not is_inside_tree():
		return
	if r["ok"]:
		await _select(_who, _mode)
	_note(str(r["message"]), UI.C_GREEN if r["ok"] else UI.C_RED)
