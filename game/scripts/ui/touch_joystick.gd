class_name TouchJoystick
extends Control
## Joystick virtual flotante para pantallas táctiles: aparece donde pones el
## dedo (en cualquier sitio salvo la esquina del botón de pausa) y deja la
## dirección en TouchJoystick.vector, que World suma al teclado/mando.
## Con ratón no hace nada (solo escucha eventos táctiles).

const RADIUS := 28.0
const DEAD := 4.0

static var vector := Vector2.ZERO

var _finger := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vector = Vector2.ZERO


func _exit_tree() -> void:
	vector = Vector2.ZERO


func _input(event: InputEvent) -> void:
	if get_tree().paused:
		_release()
		return
	if event is InputEventScreenTouch:
		var pos := _to_local(event.position)
		if event.pressed and _finger < 0:
			if pos.x > 640 - 48 and pos.y < 40:
				return  # zona del botón de pausa
			_finger = event.index
			_origin = pos
			_knob = pos
			vector = Vector2.ZERO
			queue_redraw()
		elif not event.pressed and event.index == _finger:
			_release()
	elif event is InputEventScreenDrag and event.index == _finger:
		var d := _to_local(event.position) - _origin
		if d.length() > RADIUS:
			d = d.normalized() * RADIUS
		_knob = _origin + d
		vector = Vector2.ZERO if d.length() < DEAD else d / RADIUS
		queue_redraw()


func _release() -> void:
	if _finger >= 0:
		_finger = -1
		vector = Vector2.ZERO
		queue_redraw()


## Viewport.push_input ya pasa los eventos al lienzo de 640x360 (stretch "viewport").
func _to_local(p: Vector2) -> Vector2:
	return p


func _draw() -> void:
	if _finger < 0:
		return
	# (colores del tema UI escritos a mano: World depende de esta clase y
	# no debe arrastrar el autoload UI a los tests headless)
	draw_circle(_origin, RADIUS, Color(0.1, 0.08, 0.13, 0.35))
	draw_arc(_origin, RADIUS, 0, TAU, 32, Color(0.94, 0.91, 0.85, 0.5), 1.0)
	draw_circle(_knob, 9, Color(0.95, 0.76, 0.19, 0.8))
