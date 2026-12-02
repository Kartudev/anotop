class_name TipBox
extends PanelContainer
## Icono + valor con tooltip rico (título + descripción con ajuste de línea).
## Se usa para estados, bloqueo, intenciones y contadores de pilas.

var tip_title := ""
var tip_body := ""
var chip := Color(0, 0, 0, 0)
var row := HBoxContainer.new()
var value_label: Label
## Si se asigna, el tooltip es la carta entera (a doble tamaño) con sus palabras clave.
var card: CardInstance
var tip_extra: Array = []


func _init() -> void:
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 2)
	add_child(row)
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())


func add_part(n: Node) -> void:
	row.add_child(n)
	if n is Label:
		value_label = n


func set_tip(title: String, body: String) -> void:
	tip_title = title
	tip_body = body
	mouse_filter = Control.MOUSE_FILTER_PASS


func _make_custom_tooltip(_for_text: String) -> Object:
	if card != null:
		var holder := Control.new()
		holder.custom_minimum_size = CardView.SIZE * 2
		var cv := CardView.new().setup(card)
		cv.tooltip_text = ""
		cv.hover_lift = false
		cv.scale = Vector2(2, 2)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(cv)
		return holder
	return UI.tooltip_panel(tip_title, tip_body, tip_extra)
