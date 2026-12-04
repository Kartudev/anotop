class_name ChestPanel
extends Control
## «Escrutinio»: se abre al coger una urna (el juego queda en pausa). Hace un
## recuento rápido y va enseñando, una a una, las mejoras que ha dado la urna
## (World.open_chest). Aceptar o clic: salta el recuento o cierra. Con el
## ratón encima de una mejora sale su ficha (InfoCards.choice) como tooltip.

signal closed

const REVEAL := 0.35  # s entre mejora y mejora

## Mundo de la partida (para las fichas de las mejoras).
var w: World
var _title: Label
var _count: Label
var _box: VBoxContainer
var _ok: Button
var _lb_note: Label  # limit break en espera por falta del logro del arma
var _rows: Array[Control] = []
var _shown := 0
var _t := 0.0
var _total := 0


func _ready() -> void:
	UI.design_frame(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UI.bleed(UI.rect(Vector2.ZERO, UI.DESIGN, Color(UI.C_BG, 0.78))))
	var urn := UI.image("res://assets/sprites/pickups/urna_dorada.png", 3)
	urn.position = Vector2(320 - urn.size.x * 0.5, 14)
	add_child(urn)
	_title = UI.styled("Escrutinio", "TitleLabel")
	_title.position = Vector2(0, 68)
	_title.size = Vector2(640, 24)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_title)
	_count = UI.styled("", "DimLabel")
	_count.position = Vector2(0, 94)
	_count.size = Vector2(640, 12)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_count)
	_box = VBoxContainer.new()
	_box.position = Vector2(170, 112)
	_box.custom_minimum_size = Vector2(300, 0)
	_box.add_theme_constant_override("separation", UI.S1)
	add_child(_box)
	_ok = UI.button("Continuar", _accept, 140, "PrimaryButton")
	_ok.position = Vector2(250, 326)
	add_child(_ok)
	_lb_note = UI.fit_label("", 600, 1, InfoCards.C_LIMIT)
	_lb_note.position = Vector2(20, 312)
	_lb_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_lb_note)
	hide()


## `result` = World.open_chest(): {"count": n, "items": [...]}.
func open(result: Dictionary) -> void:
	for c in _box.get_children():
		c.queue_free()
	_rows.clear()
	var items: Array = result.get("items", [])
	for it in items:
		var r := _row(it)
		r.modulate.a = 0.0
		_box.add_child(r)
		_rows.append(r)
	_total = items.size()
	_shown = 0
	_t = REVEAL
	_title.text = "Escrutinio"
	_count.text = "Recontando votos…"
	_ok.modulate.a = 0.0
	_lb_note.text = InfoText.limit_locked_note(w)
	show()
	_ok.grab_focus.call_deferred()


func _process(delta: float) -> void:
	if not visible or _shown >= _total:
		return
	_t -= delta
	if _t <= 0.0:
		_reveal_next()


func _reveal_next() -> void:
	if _shown < _total:
		_rows[_shown].modulate.a = 1.0
		_shown += 1
		_t = REVEAL
	if _shown >= _total:
		_done()


func _done() -> void:
	for r in _rows:
		r.modulate.a = 1.0
	_shown = _total
	_title.text = "¡Escrutinio: %d %s!" % [_total, "mejora" if _total == 1 else "mejoras"]
	_count.text = "Recuento al 100 %"
	_ok.modulate.a = 1.0


func _accept() -> void:
	if not visible:
		return
	if _shown < _total:
		_done()
		return
	hide()
	closed.emit()


func _row(c: Dictionary) -> Control:
	var ultra := str(c.get("type", "")) == "ultra"
	var p := TipBox.new()
	var border := UI.C_GOLD if c.get("type") != "pickup" else UI.C_BORDER
	if c.get("type") == "limit":
		border = InfoCards.C_LIMIT
	p.add_theme_stylebox_override("panel", UI.box(Color("4a1a5a") if ultra else Color(UI.C_PANEL, 0.95), border, 1, 4))
	p.custom_minimum_size = Vector2(300, 0)
	# ficha al pasar el ratón (el clic sigue llegando al panel: cierra)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.tooltip_text = "·"
	p.tip = func():
		var db: GameData = w.db if w else Database.data
		var ctx := InfoText.build_context(w) if w else {}
		ctx["applied"] = true
		var cc := c.duplicate()
		cc["new"] = int(c.get("level", 0)) <= 1
		return InfoCards.as_tooltip(InfoCards.choice(db, cc, ctx, InfoCards.TIP_W + 40))
	var h := p.row
	h.add_theme_constant_override("separation", UI.S2)
	var f := Control.new()
	f.custom_minimum_size = Vector2(22, 22)
	var img := UI.image(str(c.get("icon", "")), 2, 22)
	img.position = (Vector2(22, 22) - img.size) * 0.5
	f.add_child(img)
	h.add_child(f)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	var top := HBoxContainer.new()
	top.add_child(UI.label(str(c.get("name", "")), false, UI.C_GOLD))
	if ultra:
		top.add_child(UI.label("¡ULTRA FUSIÓN!", false, UI.C_BUFF))
	elif str(c.get("type", "")) == "evolution":
		top.add_child(UI.label("¡Fusión!", false, UI.C_BUFF))
	elif str(c.get("type", "")) == "limit":
		top.add_child(UI.label("Límite %d/%d" % [int(c.get("level", 1)), int(c.get("max", 1))], false, InfoCards.C_LIMIT))
	elif int(c.get("level", 0)) > 0:
		top.add_child(UI.label("Nv %d" % int(c["level"]), false, UI.C_BUFF))
	v.add_child(top)
	var d := UI.label(str(c.get("desc", "")), false, UI.C_TEXT)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size.x = 260
	v.add_child(d)
	return p


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_accept"):
		_accept()
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	# clic o toque en cualquier parte del panel
	if event is InputEventMouseButton and event.pressed:
		_accept()
		accept_event()
