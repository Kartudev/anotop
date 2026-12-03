class_name Overlay
extends Control
## Ventana a pantalla completa sobre lo que haya (menú principal o pausa):
## fondo oscurecido, título, botón de cerrar y Esc / Start / atrás para salir.
## Funciona con el juego en pausa. Las subclases rellenan `body`.

signal closed

var body: Control
var _close_btn: Button
var _return_focus: Control


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()


## Monta el marco. `title`: texto grande arriba a la izquierda.
func frame(title: String) -> void:
	add_child(UI.rect(Vector2.ZERO, Vector2(640, 360), UI.C_BG))
	# filete dorado bajo el título, como las cabeceras de prensa
	var t := UI.styled(title, "TitleLabel")
	t.position = Vector2(UI.S4 + UI.S2, UI.S3)
	add_child(t)
	add_child(UI.rect(Vector2(UI.S4 + UI.S2, 40), Vector2(640 - 2 * (UI.S4 + UI.S2), 1), Color(UI.C_GOLD, 0.6)))
	body = Control.new()
	body.position = Vector2(UI.S4 + UI.S2, 48)
	body.size = Vector2(640 - 2 * (UI.S4 + UI.S2), 276)
	add_child(body)
	_close_btn = UI.button("Volver", close, 100, "PrimaryButton")
	_close_btn.position = Vector2(640 - 100 - UI.S4 - UI.S2, 332)
	add_child(_close_btn)
	var hint := UI.label("Esc: volver", false, UI.C_DIM)
	hint.position = Vector2(UI.S4 + UI.S2, 336)
	add_child(hint)


func open() -> void:
	_return_focus = get_viewport().gui_get_focus_owner()
	Audio.sfx("ui_abrir")
	show()
	_refresh()
	_first_focus().grab_focus.call_deferred()


func close() -> void:
	if not visible:
		return
	hide()
	Audio.sfx("ui_cerrar")
	closed.emit()
	if is_instance_valid(_return_focus) and _return_focus.is_visible_in_tree():
		_return_focus.grab_focus.call_deferred()


## Para las subclases: reconstruir el contenido al abrir.
func _refresh() -> void:
	pass


## Para las subclases: qué recibe el foco al abrir.
func _first_focus() -> Control:
	return _close_btn


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
