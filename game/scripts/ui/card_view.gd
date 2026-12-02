class_name CardView
extends Control
## Una carta dibujada en pixel art (100x132). Emite `clicked` al pulsarla.

signal clicked(view: CardView)

const SIZE := Vector2(100, 120)
const TYPE_ICONS := {
	"attack": "res://assets/icons/intent_attack.png",
	"skill": "res://assets/icons/block.png",
	"power": "res://assets/icons/power.png",
}

var card: CardInstance
var playable := true
var selected := false
var hover_lift := true
var _frame: Panel
var _hovered := false


func setup(c: CardInstance) -> CardView:
	card = c
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = UI.card_tooltip(c)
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


func _update_look() -> void:
	if _frame == null:
		return
	var lift := (_hovered and hover_lift) or selected
	_frame.position.y = -10 if lift else 0
	modulate = Color(1, 1, 1) if playable else Color(0.6, 0.6, 0.65)
	var sb := _frame.get_theme_stylebox("panel") as StyleBoxFlat
	if sb:
		sb.border_color = UI.C_GOLD if (selected or (_hovered and playable)) else UI.C_BORDER


func _build() -> void:
	for ch in get_children():
		ch.queue_free()
	var base: Color = UI.TYPE_COLORS.get(card.type(), UI.C_PANEL)
	_frame = Panel.new()
	_frame.size = SIZE
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UI.box(base, UI.C_BORDER, 1, 0)
	_frame.add_theme_stylebox_override("panel", sb)
	add_child(_frame)
	# borde interior claro
	var inner := Panel.new()
	inner.position = Vector2(2, 2)
	inner.size = SIZE - Vector2(4, 4)
	inner.add_theme_stylebox_override("panel", UI.box(Color(0, 0, 0, 0), base.lightened(0.35), 1, 0))
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(inner)
	# nombre
	var name_bg := Panel.new()
	name_bg.position = Vector2(4, 4)
	name_bg.size = Vector2(92, 15)
	name_bg.add_theme_stylebox_override("panel", UI.box(base.darkened(0.45), UI.C_BORDER, 1, 0))
	name_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(name_bg)
	var nm := UI.label(card.display_name(), false, UI.C_GOLD if card.upgraded else UI.C_TEXT)
	nm.clip_text = true
	# si el nombre no cabe, se alinea a la izquierda para que se lea el principio
	var fits := UI.font.get_string_size(nm.text, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FONT_SIZE).x <= 78
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if fits else HORIZONTAL_ALIGNMENT_LEFT
	nm.position = Vector2(17, 5)
	nm.size = Vector2(78, 12)
	_frame.add_child(nm)
	# coste
	var cost_bg := Panel.new()
	cost_bg.position = Vector2(1, 1)
	cost_bg.size = Vector2(15, 15)
	cost_bg.add_theme_stylebox_override("panel", UI.box(UI.C_GOLD, UI.C_BORDER, 1, 0))
	cost_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(cost_bg)
	var cost := UI.label(str(card.cost()), false, UI.C_BORDER)
	cost.position = Vector2(1, 3)
	cost.size = Vector2(15, 12)
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_frame.add_child(cost)
	# "arte": recuadro con el icono del tipo
	var art := Panel.new()
	art.position = Vector2(8, 22)
	art.size = Vector2(84, 24)
	art.add_theme_stylebox_override("panel", UI.box(base.darkened(0.25), UI.C_BORDER, 1, 0))
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(art)
	var ic := UI.image(str(card.data().get("art", TYPE_ICONS.get(card.type(), ""))), 2)
	ic.position = Vector2(round(42 - ic.size.x / 2 + 1), 3)
	art.add_child(ic)
	# tipo y rareza
	var tl := UI.label(UI.type_name(card.type()), false,
		UI.RARITY_COLORS.get(card.rarity(), UI.C_DIM))
	tl.clip_text = true
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.position = Vector2(4, 47)
	tl.size = Vector2(92, 12)
	_frame.add_child(tl)
	# descripción
	var desc := UI.label(card.description())
	# autowrap y clip ANTES de fijar el tamaño (si no, el tamaño se ajusta al texto sin cortar)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.clip_text = true
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	desc.position = Vector2(5, 60)
	desc.custom_minimum_size = Vector2(90, 56)
	desc.size = Vector2(90, 56)
	_frame.add_child(desc)
	_update_look()
