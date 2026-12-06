class_name Controls
extends RefCounted
## Acciones de entrada del juego, registradas al arrancar (Session._ready) para
## no depender del editor:
##   move_left/right/up/down: WASD, flechas, cruceta y stick izquierdo del mando
##   pause: Esc, P o Start
##   reroll: R o el botón Y (Xbox) / triángulo: re-roll en la subida de nivel
## Los menús usan las acciones ui_* de Godot (flechas, Intro/Espacio, mando).

const KEYS := {
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"move_up": [KEY_W, KEY_UP],
	"move_down": [KEY_S, KEY_DOWN],
	"pause": [KEY_ESCAPE, KEY_P],
	"reroll": [KEY_R],
}
const PAD_BUTTONS := {
	"move_left": [JOY_BUTTON_DPAD_LEFT],
	"move_right": [JOY_BUTTON_DPAD_RIGHT],
	"move_up": [JOY_BUTTON_DPAD_UP],
	"move_down": [JOY_BUTTON_DPAD_DOWN],
	"pause": [JOY_BUTTON_START],
	"reroll": [JOY_BUTTON_Y],
}
const PAD_AXES := {
	"move_left": [JOY_AXIS_LEFT_X, -1.0],
	"move_right": [JOY_AXIS_LEFT_X, 1.0],
	"move_up": [JOY_AXIS_LEFT_Y, -1.0],
	"move_down": [JOY_AXIS_LEFT_Y, 1.0],
}


static func register() -> void:
	for action in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.25)
		for k in KEYS[action]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(action, e)
		for b in PAD_BUTTONS.get(action, []):
			var e := InputEventJoypadButton.new()
			e.button_index = b
			InputMap.action_add_event(action, e)
		if PAD_AXES.has(action):
			var e := InputEventJoypadMotion.new()
			e.axis = PAD_AXES[action][0]
			e.axis_value = PAD_AXES[action][1]
			InputMap.action_add_event(action, e)
