class_name GroundInspector
extends Control
## Ficha de lo que hay en el suelo (objetos del mapa y sacas rompibles):
##   - ratón: al pasar el puntero por encima (si se ha movido hace poco, para no
##     sacar fichas con el ratón olvidado en medio de la pantalla);
##   - táctil: manteniendo el dedo quieto encima un momento. No se come ningún
##     evento: el joystick flotante sigue funcionando igual (con el dedo quieto
##     el jugador simplemente no se mueve).
## No bloquea el ratón ni el juego; se oculta en pausa.

const HOLD_TIME := 0.35  # s con el dedo quieto para enseñar la ficha
const HOLD_SLOP := 6.0  # px que puede moverse el dedo sin cancelar
const TOUCH_R := 14.0  # px alrededor del dedo (el dedo tapa el objeto)
const MOUSE_R := 7.0
const MOUSE_IDLE := 3.0  # s sin mover el ratón: deja de inspeccionar
const LINGER := 1.2  # s que sigue la ficha al levantar el dedo
const TIP_W := 150

var w: World
var _panel: PanelContainer
var _title: Label
var _body: Label
var _shown := ""
var _mouse := Vector2.ZERO
var _mouse_t := INF
var _finger := -1
var _touch := Vector2.ZERO
var _hold := 0.0
var _touch_item: Dictionary = {}
var _linger := 0.0


func setup(world: World) -> GroundInspector:
	w = world
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UI.box(Color(UI.C_BG, 0.95), UI.C_GOLD, 1, 4))
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	_panel.add_child(v)
	_title = UI.styled("", "HeadingLabel")
	v.add_child(_title)
	_body = UI.styled("", "", TIP_W)
	v.add_child(_body)
	_panel.hide()
	add_child(_panel)
	return self


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		_mouse = event.position
		_mouse_t = 0.0
	elif event is InputEventScreenTouch:
		_mouse_t = INF  # con el dedo, nada de hover
		if event.pressed and _finger < 0:
			_finger = event.index
			_touch = event.position
			_hold = 0.0
		elif not event.pressed and event.index == _finger:
			_finger = -1
			if not _touch_item.is_empty():
				_linger = LINGER
	elif event is InputEventScreenDrag and event.index == _finger:
		if event.position.distance_to(_touch) > HOLD_SLOP:
			_touch = event.position
			_hold = 0.0
			_touch_item = {}


func _process(delta: float) -> void:
	if w == null or get_tree().paused:
		_hide()
		return
	_mouse_t += delta
	var item := {}
	if _finger >= 0:
		_hold += delta
		if _hold >= HOLD_TIME:
			var found := InfoText.ground_item_at(w, _to_world(_touch), TOUCH_R)
			if not found.is_empty():
				_touch_item = found
			item = _touch_item
	elif _linger > 0.0:
		_linger -= delta
		item = _touch_item
		if _linger <= 0.0:
			_touch_item = {}
	elif _mouse_t < MOUSE_IDLE:
		item = InfoText.ground_item_at(w, _to_world(_mouse), MOUSE_R)
	if item.is_empty():
		_hide()
	else:
		_show(item)


## Lo que se ve en la pantalla de 640x360 -> coordenadas del mundo (cámara).
func _to_world(p: Vector2) -> Vector2:
	return w.get_viewport().get_canvas_transform().affine_inverse() * p


func _show(item: Dictionary) -> void:
	var key := str(item["name"])
	if key != _shown:
		_shown = key
		_title.text = key
		_body.text = str(item["description"])
		_panel.reset_size()
	var sp: Vector2 = w.get_viewport().get_canvas_transform() * Vector2(item["pos"])
	var sz := _panel.get_combined_minimum_size()
	# encima del objeto; si no cabe, debajo (y siempre dentro de la pantalla)
	var pos := sp + Vector2(-sz.x * 0.5, -sz.y - 14)
	if pos.y < 26:
		pos.y = sp.y + 14
	pos.x = clampf(pos.x, 4, 640 - sz.x - 4)
	pos.y = clampf(pos.y, 4, 360 - sz.y - 4)
	_panel.position = pos.floor()
	_panel.show()


func _hide() -> void:
	if _panel.visible:
		_panel.hide()
	_shown = ""
