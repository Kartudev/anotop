class_name InfoChip
extends Button
## Icono (y texto opcional) que se puede inspeccionar con cualquier entrada:
##   - ratón: al pasar por encima emite `inspect` y enseña un tooltip rico;
##   - teclado / mando: al recibir el foco emite `inspect`;
##   - táctil: al tocarlo emite `inspect` (los tooltips no salen con el dedo,
##     así que quien lo use debe enseñar el detalle en un panel fijo).
## `tip` construye el tooltip (Callable que devuelve un Control) y es opcional.

signal inspect

var tip: Callable
var selected := false:
	set(v):
		selected = v
		_restyle()
var _border := UI.C_BORDER


## icon: ruta; text: etiqueta a la derecha ("" = solo icono, centrado en la caja);
## border: color del marco; icon_scale 0 = el mayor entero que quepa en min_size.
func setup(icon: String, text := "", border := UI.C_BORDER, icon_scale := 1, min_size := Vector2.ZERO) -> InfoChip:
	_border = border
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = min_size
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", UI.S1)
	h.position = Vector2(2, 2)
	add_child(h)
	if icon_scale <= 0:
		var t := UI.tex(icon)
		icon_scale = 1
		if t and min_size != Vector2.ZERO:
			var fit := (min_size - Vector2(4, 4)) / t.get_size()
			icon_scale = maxi(1, int(floorf(minf(fit.x, fit.y))))
	var img := UI.image(icon, icon_scale)
	img.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(img)
	if text != "":
		var l := UI.label(text, false, UI.C_TEXT)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(l)
	# (fuera del árbol los contenedores aún no saben su tamaño: se calcula a mano)
	var need := img.custom_minimum_size + Vector2(4, 4)
	custom_minimum_size = Vector2(maxf(min_size.x, need.x), maxf(min_size.y, need.y))
	if text == "":
		h.position = ((custom_minimum_size - img.custom_minimum_size) * 0.5).floor()
	_restyle()
	mouse_entered.connect(func(): inspect.emit())
	focus_entered.connect(func(): inspect.emit())
	pressed.connect(func(): inspect.emit())
	tooltip_text = "·"
	return self


func _restyle() -> void:
	var n := UI.box(UI.C_PANEL_L if selected else Color(UI.C_BG, 0.85), Color.WHITE if selected else _border, 1, 0)
	add_theme_stylebox_override("normal", n)
	var hv := UI.box(UI.C_PANEL_L, UI.C_GOLD, 1, 0)
	add_theme_stylebox_override("hover", hv)
	add_theme_stylebox_override("pressed", hv)
	add_theme_stylebox_override("focus", UI.box(Color(0, 0, 0, 0), UI.C_GOLD, 1, 0))


func _make_custom_tooltip(_for_text: String) -> Object:
	if tip.is_valid():
		return tip.call()
	return null
