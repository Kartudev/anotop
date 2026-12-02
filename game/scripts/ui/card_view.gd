class_name CardView
extends Control
## Una carta dibujada en pixel art (96x118): cabecera de color por tipo con el
## nombre (hasta 2 líneas), cuerpo de papel con texto oscuro y coste en una
## chapa que sobresale de la esquina. Emite `clicked` al pulsarla.

signal clicked(view: CardView)

const SIZE := Vector2(96, 118)
const TYPE_ICONS := {
	"attack": "res://assets/icons/intent_attack.png",
	"skill": "res://assets/icons/block.png",
	"power": "res://assets/icons/power.png",
}
const NAME_W := 76

var card: CardInstance
var playable := true
var selected := false
var hover_lift := true
var _frame: Panel
var _body: Panel
var _cost_bg: Panel
var _cost_lbl: Label
var _shadow: Panel
var _hovered := false
var _lift_tw: Tween
var _base: Color


func setup(c: CardInstance) -> CardView:
	card = c
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "·"
	_build()
	mouse_entered.connect(func(): _hovered = true; _update_look())
	mouse_exited.connect(func(): _hovered = false; _update_look())
	return self


func set_playable(p: bool) -> void:
	playable = p
	_update_look()


func set_selected(s: bool) -> void:
	selected = s
	_update_look()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(self)
		accept_event()


func _make_custom_tooltip(_for_text: String) -> Object:
	var c := card
	var body := c.description()
	if c.flavor() != "":
		body += "\n«%s»" % c.flavor()
	var title := "%s  (%d)" % [c.display_name(), c.cost()]
	var sub := "%s · %s" % [UI.type_name(c.type()), UI.rarity_name(c.rarity())]
	var tip := UI.tooltip_panel(title, sub + "\n" + body, UI.keywords_in(c.description()), 190)
	return tip


func _update_look() -> void:
	if _frame == null:
		return
	var lift := (_hovered and hover_lift and playable) or selected
	var hot := selected or (_hovered and playable)
	var ty := -8.0 if lift else 0.0
	if _lift_tw:
		_lift_tw.kill()
	_lift_tw = create_tween()
	_lift_tw.tween_property(_frame, "position:y", ty, UI.dur(0.08))
	z_index = 20 if (_hovered or selected) else 0
	modulate = Color(1, 1, 1) if playable else Color(0.72, 0.7, 0.78)
	var sb := _frame.get_theme_stylebox("panel") as StyleBoxFlat
	if sb:
		sb.border_color = UI.C_GOLD if hot else UI.C_INK
		sb.set_border_width_all(2 if hot else 1)
	# coste en rojo cuando no te llega la energía
	var cb := _cost_bg.get_theme_stylebox("panel") as StyleBoxFlat
	cb.bg_color = UI.C_GOLD if playable else UI.C_RED
	_cost_lbl.add_theme_color_override("font_color", UI.C_INK if playable else Color.WHITE)


func _build() -> void:
	for ch in get_children():
		ch.queue_free()
	_base = UI.TYPE_COLORS.get(card.type(), UI.C_PANEL)
	var head_col := _base.lightened(0.08)
	# sombra dura (sin degradado): se queda en su sitio cuando la carta se eleva
	_shadow = Panel.new()
	_shadow.size = SIZE
	_shadow.position = Vector2(2, 2)
	_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shadow.add_theme_stylebox_override("panel", UI.box(Color(0, 0, 0, 0.45), Color(0, 0, 0, 0), 0, 0))
	add_child(_shadow)
	# marco de papel
	_frame = Panel.new()
	_frame.size = SIZE
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_theme_stylebox_override("panel", UI.box(UI.C_PAPER, UI.C_INK, 1, 0))
	add_child(_frame)
	# cabecera de color por tipo: nombre
	var head := Panel.new()
	head.position = Vector2(1, 1)
	head.size = Vector2(SIZE.x - 2, 26)
	head.add_theme_stylebox_override("panel", UI.box(head_col, Color(0, 0, 0, 0), 0, 0))
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(head)
	var nm := UI.fit_label(card.display_name(), NAME_W, 2, UI.C_GOLD if card.upgraded else Color.WHITE)
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nm.position = Vector2(17, 2)
	nm.size = Vector2(NAME_W, 24)
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(nm)
	# fila de tipo: icono + tipo a la izquierda, rareza a la derecha (cuadrito de color)
	var ti := UI.image(TYPE_ICONS.get(card.type(), ""), 1)
	ti.position = Vector2(5, 30)
	_frame.add_child(ti)
	var tl := UI.label(UI.type_name(card.type()), false, _base.lerp(UI.C_INK, 0.25))
	tl.position = Vector2(16, 29)
	tl.size = Vector2(60, 12)
	tl.clip_text = true
	_frame.add_child(tl)
	var rc: Color = UI.RARITY_COLORS.get(card.rarity(), UI.C_DIM)
	var pip := Panel.new()
	pip.position = Vector2(SIZE.x - 13, 32)
	pip.size = Vector2(7, 7)
	pip.add_theme_stylebox_override("panel", UI.box(rc, UI.C_INK, 1, 0))
	pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(pip)
	# filete
	_frame.add_child(UI.rect(Vector2(5, 42), Vector2(SIZE.x - 10, 1), UI.C_PAPER_D))
	# descripción (texto oscuro sobre papel; números y palabras clave en color)
	var desc := RichTextLabel.new()
	desc.bbcode_enabled = true
	desc.scroll_active = false
	desc.fit_content = false
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc.add_theme_font_override("normal_font", UI.font)
	desc.add_theme_font_size_override("normal_font_size", UI.FONT_SIZE)
	desc.add_theme_color_override("default_color", UI.C_INK)
	desc.add_theme_constant_override("line_separation", 0)
	desc.position = Vector2(5, 46)
	desc.size = Vector2(SIZE.x - 10, SIZE.y - 50)
	desc.text = UI.rich_desc(card.description(), _base.darkened(0.1))
	_frame.add_child(desc)
	# chapa de coste: sobresale de la esquina superior izquierda
	_cost_bg = Panel.new()
	_cost_bg.position = Vector2(-3, -3)
	_cost_bg.size = Vector2(17, 17)
	_cost_bg.add_theme_stylebox_override("panel", UI.box(UI.C_GOLD, UI.C_INK, 1, 0))
	_cost_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_cost_bg)
	_cost_lbl = UI.label(str(card.cost()), false, UI.C_INK)
	_cost_lbl.position = Vector2(0, 2)
	_cost_lbl.size = Vector2(17, 12)
	_cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cost_bg.add_child(_cost_lbl)
	_update_look()
