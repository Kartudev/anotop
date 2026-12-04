class_name TipBox
extends PanelContainer
## Icono + valor con tooltip rico (título + descripción con ajuste de línea).
## Se usa para estadísticas, armas y mejoras.

var tip_title := ""
var tip_body := ""
var chip := Color(0, 0, 0, 0)
var row := HBoxContainer.new()
var value_label: Label
var tip_extra: Array = []
## Si es válido, construye el tooltip entero (p. ej. una ficha de InfoCards).
var tip: Callable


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
	if tip.is_valid():
		return tip.call()
	return UI.tooltip_panel(tip_title, tip_body, tip_extra)
