class_name LevelUpPanel
extends Control
## Elección de mejora al subir de nivel (el juego queda en pausa mientras).
## También la del arma inicial al empezar la partida (open_start).
## A la izquierda las opciones; a la derecha, la ficha de la que señales
## (InfoCards.choice: qué cambia, stats antes » después, mecánica y qué te falta
## para sus fusiones). Se señala igual que en la pausa: pasando el ratón, con el
## foco de teclado o mando, o tocando.
## Ratón: clic elige · Teclado/mando: arriba/abajo y aceptar, o 1/2/3 ·
## Táctil: el primer toque solo enseña la ficha; tocar otra vez la misma, elige.
## Debajo, el botón «Re-roll» (R o el botón Y del mando; un toque basta) vuelve a
## sortear las opciones mientras queden re-rolls en la partida (World.rerolls).

signal chosen(choice: Dictionary)
## Han pulsado «Re-roll» (y quedan): la pantalla de juego sortea y llama a reroll().
signal reroll_requested

const OPT_X := 20
const OPT_W := 316
const DETAIL_X := 348
const DETAIL_W := 272
const TOP := 92
const REROLL_Y := 290

## Mundo de la partida (para la ficha: lo que llevas). Sin él la ficha sale
## igual, pero sin progreso de fusiones ni valores efectivos.
var w: World
var _box: VBoxContainer
var _title: Label
var _sub: Label
var _detail: ScrollContainer
var _choices: Array = []
var _buttons: Array[Button] = []
var _ready_t := 0.0
var _shown := -1  # opción cuya ficha se ve
var _armed := -1  # opción tocada una vez con el dedo (el siguiente toque la elige)
var _touch := false  # la última pulsación fue con el dedo
var _ctx := {}
var _start := false  # eligiendo el arma inicial
var _lb_note: Label  # limit break en espera por falta del logro del arma
var _reroll: Button


func _ready() -> void:
	UI.design_frame(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UI.bleed(UI.rect(Vector2.ZERO, UI.DESIGN, Color(UI.C_BG, 0.72))))
	_title = UI.styled("¡Subes de nivel!", "TitleLabel")
	_title.position = Vector2(0, 40)
	_title.size = Vector2(640, 24)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_title)
	_sub = UI.styled("", "DimLabel")
	_sub.position = Vector2(0, 70)
	_sub.size = Vector2(640, 12)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_sub)
	_box = VBoxContainer.new()
	_box.position = Vector2(OPT_X, TOP)
	_box.custom_minimum_size = Vector2(OPT_W, 0)
	_box.add_theme_constant_override("separation", UI.S2)
	add_child(_box)
	# ficha fija a la derecha (en táctil no hay tooltips)
	var frame := UI.panel(Color(UI.C_PANEL, 0.95), UI.C_BORDER, UI.S2)
	frame.position = Vector2(DETAIL_X, TOP)
	frame.size = Vector2(DETAIL_W, 360 - TOP - UI.S3)
	frame.custom_minimum_size = frame.size
	add_child(frame)
	_detail = ScrollContainer.new()
	_detail.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# barra que se vea: la ficha de una fusión puede no caber (rueda o arrastrar)
	_detail.get_v_scroll_bar().custom_minimum_size.x = 4
	frame.add_child(_detail)
	_reroll = UI.button("", _on_reroll, 0)
	_reroll.position = Vector2(OPT_X, REROLL_Y)
	_reroll.custom_minimum_size = Vector2(OPT_W, 20)
	_reroll.size = _reroll.custom_minimum_size
	_reroll.mouse_entered.connect(func(): if not _touch and visible and not _reroll.disabled: _reroll.grab_focus())
	add_child(_reroll)
	_lb_note = UI.fit_label("", OPT_W, 3, InfoCards.C_LIMIT)
	_lb_note.position = Vector2(OPT_X, REROLL_Y + 24)
	add_child(_lb_note)
	hide()


func open(level: int, choices: Array) -> void:
	_start = false
	_title.text = "¡Nivel %d!" % level
	_fill(choices)


## Elección del arma inicial: 2 específicas del candidato y 1 común.
func open_start(choices: Array) -> void:
	_start = true
	_title.text = "Elige tu arma inicial"
	_fill(choices)


## Opciones que se ven ahora.
func current_choices() -> Array:
	return _choices


## Nuevas opciones tras un re-roll (mismo título y modo). El foco se queda en
## «Re-roll» si estaba ahí y aún quedan, para poder encadenar.
func reroll(choices: Array) -> void:
	var keep := _reroll.has_focus()
	_fill(choices)
	_ready_t = 0.2
	if keep and not _reroll.disabled:
		_reroll.grab_focus.call_deferred()


func _fill(choices: Array) -> void:
	_choices = choices
	_ctx = InfoText.build_context(w) if w else {}
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_buttons.clear()
	_shown = -1
	_armed = -1
	for i in choices.size():
		var b := _option(i, choices[i])
		_box.add_child(b)
		_buttons.append(b)
	_hint()
	_lb_note.text = InfoText.limit_locked_note(w)
	_refresh_reroll()
	if not _buttons.is_empty():
		var last := _buttons[_buttons.size() - 1]
		last.focus_neighbor_bottom = _reroll.get_path() if not _reroll.disabled else NodePath()
		_reroll.focus_neighbor_top = last.get_path()
		_reroll.focus_neighbor_bottom = _reroll.get_path()
	show()
	# medio segundo sin aceptar: evita elegir sin querer mientras te movías
	_ready_t = 0.35
	if not _buttons.is_empty():
		_inspect(0)
		_buttons[0].grab_focus.call_deferred()


## Enseña la ficha de la opción `i` (y la marca).
func _inspect(i: int) -> void:
	if i < 0 or i >= _choices.size():
		return
	if i != _armed:
		_armed = -1
	_hint()
	if i == _shown:
		return
	_shown = i
	for c in _detail.get_children():
		_detail.remove_child(c)
		c.queue_free()
	var db: GameData = w.db if w else Database.data
	_detail.add_child(InfoCards.choice(db, _choices[i], _ctx, DETAIL_W - 2 * UI.S2 - 8))
	_detail.scroll_vertical = 0


## Re-rolls que quedan en el botón; apagado sin re-rolls o sin nada que sortear.
func _refresh_reroll() -> void:
	var left := w.rerolls if w else 0
	var ok := w != null and (left > 0 if _start else w.can_reroll(_choices))
	_reroll.text = "Re-roll (%d) · R / Y" % left if left > 0 else "Sin re-rolls"
	_reroll.tooltip_text = "Vuelve a sortear las opciones (gasta 1). Cada partida empieza con %d; la tienda de favores da más («Recuento de votos»)." % int(w.db.progression.get("rerolls", 3)) if w else ""
	_reroll.disabled = not ok
	_reroll.focus_mode = Control.FOCUS_ALL if ok else Control.FOCUS_NONE
	_reroll.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if ok else Control.CURSOR_ARROW


func _on_reroll() -> void:
	if not visible or _ready_t > 0.0 or _reroll.disabled:
		return
	_armed = -1
	reroll_requested.emit()


func _hint() -> void:
	if _armed >= 0:
		_sub.text = "Toca otra vez «%s» para elegirla" % str(_choices[_armed].get("name", ""))
		_sub.add_theme_color_override("font_color", UI.C_GOLD)
	else:
		var what := "Dos propias y una común" if _start else "Elige una mejora"
		_sub.text = "Toca una para ver qué hace; otra vez para elegirla" if _touch else what + " · pasa por encima para ver qué hace"
		_sub.remove_theme_color_override("font_color")


func _process(delta: float) -> void:
	if _ready_t > 0.0:
		_ready_t -= delta


func _option(i: int, c: Dictionary) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(OPT_W, 58)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(func(): _press(i))
	# con el ratón, señalar = enfocar: la opción marcada y la ficha siempre coinciden
	b.mouse_entered.connect(func(): if not _touch and visible: b.grab_focus())
	b.focus_entered.connect(func(): _inspect(i))
	var ultra := str(c.get("type", "")) == "ultra"
	var evo := ultra or str(c.get("type", "")) == "evolution"
	var limit := str(c.get("type", "")) == "limit"
	if limit:
		# limit break: carta oscura con borde naranja
		var lbx := UI.box(Color("3a2018"), InfoCards.C_LIMIT, 2, 4)
		b.add_theme_stylebox_override("normal", lbx)
		var lbh := UI.box(Color("5a3020"), Color("ffc090"), 2, 4)
		b.add_theme_stylebox_override("hover", lbh)
		b.add_theme_stylebox_override("focus", lbh)
	elif ultra:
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
	var frame := UI.panel(UI.C_BG, InfoCards.C_LIMIT if limit else (UI.C_GOLD if evo else UI.C_BORDER), 4)
	frame.custom_minimum_size = Vector2(40, 40)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var img := UI.image(str(c.get("icon", "")), 3, 32)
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
	if limit:
		tag = "Límite"
	elif ultra:
		tag = "¡ULTRA FUSIÓN!"
	elif evo:
		tag = "¡Fusión!"
	elif c.get("start", false):
		tag = "Común" if InfoText.is_common((w.db if w else Database.data).weapons.get(str(c.get("id", "")), {})) else "Propia"
	elif c.get("new", false):
		tag = "¡Nuevo!" if c.get("type") == "passive" else "¡Arma nueva!"
	elif int(c.get("level", 0)) > 0:
		tag = "Nv %d" % int(c["level"])
	if tag != "":
		top.add_child(UI.label(tag, false, UI.C_BUFF))
	v.add_child(top)
	# dos líneas como mucho (el texto entero está en la ficha)
	var d := UI.fit_label(str(c.get("desc", "")), OPT_W - 72, 2)
	d.clip_text = true
	d.custom_minimum_size.y = 24
	v.add_child(d)
	return b


## Distingue el dedo del ratón: Godot convierte los toques en clics de ratón
## con el dispositivo DEVICE_ID_EMULATION.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		_touch = true
	elif event is InputEventMouseButton or (event is InputEventMouseMotion and event.relative.length() > 0.5):
		var was := _touch
		_touch = event.device == InputEvent.DEVICE_ID_EMULATION
		if was != _touch:
			_hint()


## Pulsar una opción: con ratón, teclado o mando la elige; con el dedo, el
## primer toque solo enseña su ficha y el segundo (sobre la misma) la elige.
func _press(i: int) -> void:
	if _touch and _armed != i:
		_armed = i
		_inspect(i)
		_hint()
		return
	_pick(i)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("reroll") and not event.is_echo():
		_on_reroll()
		get_viewport().set_input_as_handled()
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
