class_name AchievementToast
extends Control
## Aviso de logro conseguido (Meta.achieved): una ficha pequeña que entra por la
## derecha bajo el marcador (no tapa el centro de la pantalla), dura unos
## segundos y se va. Si llegan varios, salen en cola, uno detrás de otro. Sigue
## funcionando en los menús; con el juego en pausa (urnas, subidas de nivel)
## espera escondido hasta que se vuelve a jugar.
## La monta el autoload UI en su capa superior.

const W := 196
const H := 30
const Y := 44
const SHOW := 3.2

var _queue: Array = []
var _card: Control
var _t := 0.0


func _ready() -> void:
	UI.design_frame(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func push(def: Dictionary) -> void:
	_queue.append(def)
	if _card == null:
		_next()


func _next() -> void:
	if _queue.is_empty():
		return
	var def: Dictionary = _queue.pop_front()
	_card = _build(def)
	add_child(_card)
	_t = SHOW
	var x := 640.0 - W - UI.S2
	_card.position = Vector2(640, Y)
	var tw := create_tween()
	tw.tween_property(_card, "position:x", x, UI.dur(0.25)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Audio.sfx("nivel")


func _process(delta: float) -> void:
	if _card == null:
		return
	# con una ventana de partida abierta (pausa, subida de nivel, urna) el aviso
	# espera escondido: taparía la ficha de la ventana. Sale al volver al juego.
	_card.visible = not get_tree().paused
	if not _card.visible:
		return
	_t -= delta
	if _t <= 0.0:
		var c := _card
		_card = null
		var tw := create_tween()
		tw.tween_property(c, "modulate:a", 0.0, UI.dur(0.3))
		tw.tween_callback(c.queue_free)
		tw.tween_callback(_next)


func _build(def: Dictionary) -> Control:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size = Vector2(W, H)
	p.add_theme_stylebox_override("panel", UI.box(Color(UI.C_BG, 0.92), UI.C_GOLD, 1, 2))
	var ic := UI.image(str(def.get("icon", "")), 1, 16)
	ic.position = Vector2(4, 7)
	ic.custom_minimum_size = Vector2(16, 16)
	ic.size = Vector2(16, 16)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(ic)
	var top := UI.label("¡Logro! +%d %s" % [Database.data.achievement_reward(), "comisión" if Database.data.achievement_reward() == 1 else "comisiones"], false, UI.C_GOLD)
	top.position = Vector2(24, 2)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(top)
	var nm := UI.fit_label(str(def.get("name", "")), W - 28, 1, UI.C_TEXT)
	nm.position = Vector2(24, 15)
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(nm)
	return p
