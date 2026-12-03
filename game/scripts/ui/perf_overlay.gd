class_name PerfOverlay
extends Label
## Medidor de rendimiento de la partida (F3, o --perf / ?perf en local): FPS,
## enemigos activos y pintados, papeletas, reciclados y coste medio y máximo
## del tick de simulación y del dibujo. Con el medidor visible, además escribe
## una línea por segundo en la consola ("[perf] ..."), útil en el navegador.

var w: World
var view: WorldView
var _t := 0.0
var _frames := 0
var _step_sum := 0
var _step_max := 0
var _draw_sum := 0
var _n := 0


func setup(world: World, world_view: WorldView, on: bool) -> PerfOverlay:
	w = world
	view = world_view
	visible = on
	position = Vector2(4, 300)
	add_theme_color_override("font_color", Color(0.7, 1.0, 0.7))
	add_theme_color_override("font_shadow_color", Color.BLACK)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	return self


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		visible = not visible


func _process(delta: float) -> void:
	if not visible or get_tree().paused:
		return
	_t += delta
	_frames += 1
	_step_sum += w.step_us
	_step_max = maxi(_step_max, w.step_us)
	_draw_sum += view.draw_us
	_n += 1
	if _t < 1.0:
		return
	var line := "%d FPS · %d enemigos (%d pintados) · %d papeletas · %d reciclados · tick %.2f ms (máx %.1f) · dibujo %.2f ms · %s" % [
		roundi(_frames / _t), w.e_count, view.drawn_enemies, w.g_count, w.recycled,
		_step_sum / 1000.0 / _n, _step_max / 1000.0, _draw_sum / 1000.0 / _n, _clock()]
	text = line
	print("[perf] " + line)
	_t = 0.0
	_frames = 0
	_step_sum = 0
	_step_max = 0
	_draw_sum = 0
	_n = 0


func _clock() -> String:
	return "%02d:%02d" % [int(w.time) / 60, int(w.time) % 60]
