class_name LevelUpPanel
extends Control
## Elección de mejora al subir de nivel (el juego queda en pausa mientras).
## Ratón/táctil: clic en una opción · Teclado/mando: arriba/abajo y aceptar, o 1/2/3.

signal chosen(choice: Dictionary)

var _box: VBoxContainer
var _title: Label
var _choices: Array = []
var _buttons: Array[Button] = []
var _ready_t := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UI.rect(Vector2.ZERO, Vector2(640, 360), Color(UI.C_BG, 0.72)))
	_title = UI.styled("¡Subes de nivel!", "TitleLabel")
	_title.position = Vector2(0, 40)
	_title.size = Vector2(640, 24)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_title)
	var sub := UI.styled("Elige una mejora", "DimLabel")
	sub.position = Vector2(0, 70)
	sub.size = Vector2(640, 12)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(sub)
	_box = VBoxContainer.new()
	_box.position = Vector2(150, 92)
	_box.custom_minimum_size = Vector2(340, 0)
	_box.add_theme_constant_override("separation", UI.S2)
	add_child(_box)
	hide()


func open(level: int, choices: Array) -> void:
	_choices = choices
	_title.text = "¡Nivel %d!" % level
	for c in _box.get_children():
		c.queue_free()
	_buttons.clear()
	for i in choices.size():
		var b := _option(i, choices[i])
		_box.add_child(b)
		_buttons.append(b)
	show()
	# medio segundo sin aceptar: evita elegir sin querer mientras te movías
	_ready_t = 0.35
	if not _buttons.is_empty():
		_buttons[0].grab_focus.call_deferred()


func _process(delta: float) -> void:
	if _ready_t > 0.0:
		_ready_t -= delta


func _option(i: int, c: Dictionary) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(340, 58)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(func(): _pick(i))
	var ultra := str(c.get("type", "")) == "ultra"
	var evo := ultra or str(c.get("type", "")) == "evolution"
	if ultra:
		# carta ultra: púrpura con borde de oro
		var u := UI.box(Color("4a1a5a"), UI.C_GOLD, 3, 4)
		b.add_theme_stylebox_override("normal", u)
		var uh := UI.box(Color("6a2a80"), Color("fff0a0"), 3, 4)
		b.add_theme_stylebox_override("hover", uh)
		b.add_theme_stylebox_override("focus", uh)
	elif evo:
		# carta dorada: fondo y borde de oro
		var gold := UI.box(Color("4a3a14"), UI.C_GOLD, 2, 4)
		b.add_theme_stylebox_override("normal", gold)
		var goldh := UI.box(Color("6a5418"), Color("fff0a0"), 2, 4)
		b.add_theme_stylebox_override("hover", goldh)
		b.add_theme_stylebox_override("focus", goldh)
	var h := HBoxContainer.new()
	h.position = Vector2(UI.S2, UI.S2)
	h.add_theme_constant_override("separation", UI.S3)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var frame := UI.panel(UI.C_BG, UI.C_GOLD if evo else UI.C_BORDER, 4)
	frame.custom_minimum_size = Vector2(40, 40)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var img := UI.image(str(c.get("icon", "")), 3)
	img.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	img.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.add_child(img)
	h.add_child(frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nm := UI.label("%d. %s" % [i + 1, c.get("name", "")], false, UI.C_GOLD)
	top.add_child(nm)
	var tag := ""
	if ultra:
		tag = "¡ULTRA FUSIÓN!"
	elif evo:
		tag = "¡Fusión!"
	elif c.get("new", false):
		tag = "¡Nuevo!" if c.get("type") == "passive" else "¡Arma nueva!"
	elif int(c.get("level", 0)) > 0:
		tag = "Nv %d" % int(c["level"])
	if tag != "":
		top.add_child(UI.label(tag, false, UI.C_BUFF))
	v.add_child(top)
	var d := UI.label(str(c.get("desc", "")), false, UI.C_TEXT)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size.x = 268
	v.add_child(d)
	return b


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode - KEY_1
		if k >= 0 and k < _buttons.size():
			_pick(k)
			get_viewport().set_input_as_handled()


func _pick(i: int) -> void:
	if not visible or _ready_t > 0.0 or i >= _choices.size():
		return
	hide()
	chosen.emit(_choices[i])
