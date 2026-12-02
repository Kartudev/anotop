extends Control
## Pantalla de combate. Solo pinta: el estado vive en Combat y los efectos
## visuales (números flotantes, log) salen del bus de eventos.

const T := CombatEvent.Type
const INTENT_ICONS := {
	"attack": "res://assets/icons/intent_attack.png",
	"block": "res://assets/icons/intent_block.png",
	"buff": "res://assets/icons/intent_buff.png",
	"debuff": "res://assets/icons/intent_debuff.png",
	"summon": "res://assets/icons/intent_summon.png",
	"stunned": "res://assets/icons/intent_stunned.png",
	"unknown": "res://assets/icons/intent_unknown.png",
}
const HAND_Y := 238
const HAND_X0 := 60
const HAND_W := 520
const TRAY_Y := 230

var combat: Combat
var level: Dictionary
var views: Dictionary = {}  # Unit -> Dictionary de nodos
var selected: CardInstance = null
var log_lines: Array[String] = []

var layer_units: Control
var enemy_row: HBoxContainer
var hand_root: Control
var fx_layer: Control
var top_label: Label
var energy_label: Label
var draw_label: Label
var discard_label: Label
var exhaust_label: Label
var log_old: Label
var log_label: Label
var hint_label: Label
var level_label: Label
var turn_label: Label
var pile_btns: Dictionary = {}
var hurt_flash: ColorRect
var anim_btn: Button
# línea de tiempo de animaciones: los eventos del combate (síncronos) se encolan
# como "cues" y se reproducen en orden; el refresco de la UI va al final de la cola.
var _now := 0.0
var _cue_end := 0.0
var _pending := 0
var _refresh_gen := 0
var _skipping := false
var hand_views: Dictionary = {}  # CardInstance -> CardView
var _hand_ready_at := 0.0
var _prev_intent: Dictionary = {}  # Unit -> clave de intención (para animar el cambio)
var _prev_status: Dictionary = {}  # Unit -> Array de estados mostrados
var _popup: Control
var end_btn: Button
var overlay: Control


func _ready() -> void:
	if not Run.active:
		Run.goto(Run.SCENE_MENU)
		return
	level = Run.current_level()
	add_child(UI.background(str(level.get("background", "")), 0.0))
	_build_static()
	combat = Combat.new(Database.data)
	combat.bus.event_emitted.connect(_on_event)
	combat.changed.connect(_queue_refresh)
	combat.message.connect(_log)
	combat.setup(Run.character, Run.build_deck(), level.get("enemies", []), Run.hp, Run.max_hp)
	_build_unit_views()
	_refresh()
	combat.start()
	_queue_refresh()
	_intro_anim()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	if combat:
		combat.dispose()


func _process(delta: float) -> void:
	_now += delta
	if _skipping and _pending == 0 and _now >= _cue_end:
		_skipping = false
		Engine.time_scale = 1.0


## Encola una animación: empieza cuando acaben las anteriores y dura `dur`.
func _cue(dur: float, fn: Callable) -> void:
	var start := maxf(_now, _cue_end)
	_cue_end = start + UI.dur(dur)
	var delay := start - _now
	if UI.anim_mode == 2 and _pending == 0:
		fn.call()
		return
	_pending += 1
	var tw := create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_callback(func():
		_pending -= 1
		fn.call())


func _busy() -> bool:
	return _pending > 0 or _now < _hand_ready_at


## Salta lo que queda de animación (Espacio o clic en el fondo): acelera x12 hasta vaciar la cola.
func _skip_anims() -> void:
	if _pending > 0 or _now < _cue_end:
		_skipping = true
		Engine.time_scale = 12.0


func _queue_refresh() -> void:
	_refresh_gen += 1
	var gen := _refresh_gen
	_cue(0.0, func(): if gen == _refresh_gen: _refresh())


func _intro_anim() -> void:
	var i := 0
	for u in views:
		var v: Dictionary = views[u]
		_enter(v, -1.0 if u.is_player else 1.0, 0.1 * i)
		i += 1


## Entrada de una unidad: desliza desde su lado y aparece.
func _enter(v: Dictionary, side: float, delay := 0.0) -> void:
	var spr: Control = v.sprite
	var base: Vector2 = spr.position
	var root: Control = v.root
	root.modulate.a = 0.0
	spr.position = base + Vector2(28 * side, 0)
	var tw := create_tween()
	tw.tween_interval(UI.dur(delay))
	tw.tween_property(root, "modulate:a", 1.0, UI.dur(0.2))
	tw.parallel().tween_property(spr, "position", base, UI.dur(0.25)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
		_select(null)
	elif ev.is_action_pressed("ui_cancel"):
		if overlay:
			_close_overlay()
		else:
			_select(null)
	elif ev is InputEventKey and ev.pressed and ev.keycode == KEY_SPACE:
		_skip_anims()
	elif ev is InputEventKey and ev.pressed and ev.keycode == KEY_E and not overlay:
		_end_turn()


# ---------------------------------------------------------------------------
# Construcción
# ---------------------------------------------------------------------------

func _build_static() -> void:
	# barra superior: personaje a la izquierda, nivel en dim, turno a la derecha
	var top := Panel.new()
	top.size = Vector2(640, 16)
	top.add_theme_stylebox_override("panel", UI.box(Color(UI.C_BG, 0.9), UI.C_BORDER, 0, 0))
	add_child(top)
	top_label = UI.label("", false, UI.C_GOLD)
	top_label.position = Vector2(UI.S2, 2)
	add_child(top_label)
	level_label = UI.label("", false, UI.C_DIM)
	level_label.position = Vector2(170, 2)
	add_child(level_label)
	turn_label = UI.label("", false, UI.C_TEXT)
	turn_label.position = Vector2(540, 2)
	turn_label.size = Vector2(640 - 540 - UI.S2, 12)
	turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(turn_label)

	layer_units = Control.new()
	layer_units.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer_units.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer_units)
	# los rivales se alinean a la derecha (el jugador a la izquierda): composición asimétrica
	enemy_row = HBoxContainer.new()
	enemy_row.add_theme_constant_override("separation", UI.S2)
	enemy_row.alignment = BoxContainer.ALIGNMENT_END
	enemy_row.position = Vector2(236, 22)
	enemy_row.size = Vector2(640 - 236 - UI.S3, 170)
	enemy_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer_units.add_child(enemy_row)

	# registro de lo que ha pasado: dos líneas alineadas a la izquierda, la vieja atenuada
	anim_btn = UI.button(UI.ANIM_NAMES[UI.anim_mode], func(): anim_btn.text = UI.cycle_anim_mode(), 92, "GhostButton")
	anim_btn.position = Vector2(444, -2)
	anim_btn.size = Vector2(92, 16)
	anim_btn.custom_minimum_size = Vector2(0, 16)
	anim_btn.focus_mode = Control.FOCUS_NONE
	anim_btn.flat = true
	anim_btn.tooltip_text = "Velocidad de animaciones (Espacio: saltar la animación en curso)"
	add_child(anim_btn)
	var logp := Panel.new()
	logp.position = Vector2(0, 202)
	logp.size = Vector2(430, 26)
	logp.add_theme_stylebox_override("panel", UI.box(Color(UI.C_BG, 0.78), Color(0, 0, 0, 0), 0, 0))
	logp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(logp)
	log_old = UI.label("", false, UI.C_DIM)
	log_old.position = Vector2(UI.S2, 203)
	log_old.size = Vector2(414, 12)
	log_old.clip_text = true
	add_child(log_old)
	log_label = UI.label("", false, UI.C_TEXT)
	log_label.position = Vector2(UI.S2, 214)
	log_label.size = Vector2(414, 12)
	log_label.clip_text = true
	add_child(log_label)
	hint_label = UI.shadow_label("", false, UI.C_GOLD)
	hint_label.position = Vector2(440, 190)
	hint_label.size = Vector2(640 - 440 - UI.S2, 12)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(hint_label)

	# bandeja inferior: mano en el centro, energía y mazo a la izquierda, descarte a la derecha
	var tray := Panel.new()
	tray.position = Vector2(0, TRAY_Y)
	tray.size = Vector2(640, 360 - TRAY_Y)
	tray.add_theme_stylebox_override("panel", UI.box(Color("120d18"), UI.C_PANEL_L, 0, 0))
	tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tray)
	add_child(UI.rect(Vector2(0, TRAY_Y), Vector2(640, 2), UI.C_PANEL_L))

	# energía: chapa dorada con el valor grande y rótulo debajo
	var orb := Panel.new()
	orb.position = Vector2(UI.S2, 240)
	orb.size = Vector2(48, 36)
	orb.add_theme_stylebox_override("panel", UI.box(Color("5a3c08"), UI.C_GOLD, 2, 0))
	orb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	orb.tooltip_text = "·"
	add_child(orb)
	energy_label = UI.label("", true, UI.C_GOLD)
	energy_label.position = Vector2(UI.S2, 246)
	energy_label.size = Vector2(48, 24)
	energy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	energy_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(energy_label)
	var el := UI.label("Energía", false, UI.C_DIM)
	el.position = Vector2(UI.S2, 278)
	add_child(el)
	pile_btns["draw"] = _pile_button("res://assets/icons/draw_pile.png", Vector2(UI.S2, 296), "Mazo de robo", "draw")
	pile_btns["discard"] = _pile_button("res://assets/icons/discard_pile.png", Vector2(584, 296), "Descarte", "discard")
	pile_btns["exhaust"] = _pile_button("res://assets/icons/exhaust_pile.png", Vector2(584, 320), "Agotadas", "exhaust")

	end_btn = UI.button("Fin de turno (E)", _end_turn, 124, "PrimaryButton")
	end_btn.focus_mode = Control.FOCUS_NONE
	end_btn.tooltip_text = "Termina tu turno (tecla E)"
	end_btn.position = Vector2(640 - 124 - UI.S2, 204)
	add_child(end_btn)
	# la línea de registro cede el hueco al botón
	logp.size.x = 640 - 124 - 2 * UI.S2 - 4
	log_old.size.x = logp.size.x - 2 * UI.S2
	log_label.size.x = log_old.size.x

	hand_root = Control.new()
	hand_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hand_root)

	fx_layer = Control.new()
	fx_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fx_layer)
	hurt_flash = UI.rect(Vector2.ZERO, Vector2(640, 360), Color(UI.C_RED, 0.0))
	add_child(hurt_flash)


## Contador de pila: botón con icono y número; al pulsarlo se abre su contenido.
func _pile_button(icon: String, pos: Vector2, title: String, which: String) -> Button:
	var b := UI.button("0", func(): _show_pile(which), 48, "GhostButton")
	b.icon = UI.tex(icon)
	b.expand_icon = false
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("icon_max_width", 9)
	b.position = pos
	b.size = Vector2(48, 20)
	b.tooltip_text = "%s: pulsa para ver las cartas" % title
	b.focus_mode = Control.FOCUS_NONE
	add_child(b)
	return b


func _build_unit_views() -> void:
	var pv := _make_unit_view(combat.player)
	pv.root.position = Vector2(40, 22)
	layer_units.add_child(pv.root)
	for e in combat.enemies:
		_add_enemy_view(e)


func _add_enemy_view(e: Unit) -> void:
	var v := _make_unit_view(e)
	enemy_row.add_child(v.root)


func _make_unit_view(u: Unit) -> Dictionary:
	const W := 100
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 2)
	root.custom_minimum_size = Vector2(W, 0)
	root.mouse_filter = Control.MOUSE_FILTER_STOP if not u.is_player else Control.MOUSE_FILTER_IGNORE
	# intención (solo enemigos): reserva siempre 20 px para que nada se desplace
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.custom_minimum_size = Vector2(0, 20)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	var frame := Panel.new()
	frame.custom_minimum_size = Vector2(W, 96)
	frame.add_theme_stylebox_override("panel", UI.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 1, 0))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame)
	var shadow := ColorRect.new()
	shadow.color = Color(0, 0, 0, 0.4)
	shadow.position = Vector2(16, 88)
	shadow.size = Vector2(68, 6)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(shadow)
	var spr := UI.image(u.sprite_path, 2)
	spr.position = Vector2(2, 0)
	if not u.is_player:
		spr.flip_h = true
	frame.add_child(spr)
	# bloqueo: chapa azul sobre la esquina del sprite, aparece solo si hay
	var block_box := UI.icon_value("res://assets/icons/block.png", "0", Color.WHITE,
		"Absorbe daño. Desaparece al empezar el siguiente turno de su dueño.", "Bloqueo", Color("2a4a96"))
	block_box.position = Vector2(0, 76)
	frame.add_child(block_box)
	# nombre sobre una banda oscura para que se lea sobre cualquier fondo
	var name_band := UI.panel(Color(UI.C_BG, 0.82), Color(0, 0, 0, 0), 2)
	name_band.custom_minimum_size = Vector2(W, 0)
	var name := UI.fit_label(u.display_name, W - 4, 2, UI.C_GOLD if not u.is_player else UI.C_TEXT)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_band.add_child(name)
	root.add_child(name_band)
	# vida: barra con el número dentro
	var hb := UI.bar(u.max_hp, u.hp, UI.C_RED, W, 11)
	hb.tooltip_text = ""
	var hp_label := UI.shadow_label("", false, Color.WHITE)
	hp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(hp_label)
	root.add_child(hb)
	var statuses := HFlowContainer.new()
	statuses.add_theme_constant_override("h_separation", 3)
	statuses.add_theme_constant_override("v_separation", 2)
	statuses.custom_minimum_size = Vector2(W, 13)
	statuses.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(statuses)
	var v := {"root": root, "top": top, "frame": frame, "sprite": spr, "hp_bar": hb, "hp_label": hp_label,
		"block_box": block_box, "statuses": statuses, "unit": u}
	views[u] = v
	if not u.is_player:
		root.gui_input.connect(func(ev): _on_enemy_input(u, ev))
		root.mouse_entered.connect(func(): _hover_enemy(u, true))
		root.mouse_exited.connect(func(): _hover_enemy(u, false))
	return v


# ---------------------------------------------------------------------------
# Refresco
# ---------------------------------------------------------------------------

func _refresh() -> void:
	if combat == null:
		return
	var act := Run.current_act()
	top_label.text = str(combat.player.display_name)
	level_label.text = "%s: %s · %s (%d/%d)" % [act.get("subtitle", ""), act.get("name", ""), level.get("name", ""),
		Run.level_index + 1, act.get("levels", []).size()]
	turn_label.text = "Turno %d" % combat.turn
	energy_label.text = "%d/%d" % [combat.energy, combat.energy_per_turn]
	pile_btns.draw.text = str(combat.draw_pile.size())
	pile_btns.discard.text = str(combat.discard_pile.size())
	pile_btns.exhaust.text = str(combat.exhaust_pile.size())
	end_btn.disabled = combat.over or not combat.player_turn
	for u in views:
		_refresh_unit(u)
	if selected != null and not combat.hand.has(selected):
		selected = null
	_rebuild_hand()
	hint_label.text = "Elige objetivo · clic derecho: cancelar" if selected else ""


func _refresh_unit(u: Unit) -> void:
	var v: Dictionary = views[u]
	var root: Control = v.root
	if not u.alive:
		root.modulate = Color(1, 1, 1, 0.0)
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	_set_hp(v, u.hp, u.max_hp)
	var bb := v.block_box as TipBox
	var had_block := (v.block_box as Control).visible
	bb.value_label.text = str(u.block)
	(v.block_box as Control).visible = u.block > 0
	if u.block > 0 and not had_block:
		_pop(bb)
	# estados: los chips nuevos entran con un "pop"
	var prev: Array = _prev_status.get(u, [])
	var now_keys: Array = []
	for c in v.statuses.get_children():
		c.queue_free()
	for s in u.statuses:
		var sd: Dictionary = Database.data.statuses.get(s, {})
		var buff := str(sd.get("kind", "buff")) == "buff"
		var stack: int = u.statuses[s]
		var chip := UI.icon_value(str(sd.get("icon", "")), str(stack), UI.C_INK,
			str(sd.get("description", "")).replace(" X ", " %d " % absi(stack)), "%s %d" % [sd.get("name", s), stack],
			UI.C_BUFF if buff else UI.C_DEBUFF)
		v.statuses.add_child(chip)
		var key := "%s:%d" % [s, stack]
		now_keys.append(key)
		if not prev.has(key):
			_pop.call_deferred(chip)
	var pcount := {}
	for p in u.powers:
		pcount[p.card.id()] = pcount.get(p.card.id(), 0) + 1
	for pid in pcount:
		var d: CardDef = Database.data.card(pid)
		var nm: String = str(d.data.get("name", pid)) if d else str(pid)
		var chip := UI.icon_value("res://assets/icons/power.png", str(pcount[pid]), UI.C_INK,
			str(d.data.get("description", "")) if d else "", "Poder: %s x%d" % [nm, pcount[pid]], UI.C_GOLD)
		v.statuses.add_child(chip)
		var key2 := "p:%s:%d" % [pid, pcount[pid]]
		now_keys.append(key2)
		if not prev.has(key2):
			_pop.call_deferred(chip)
	_prev_status[u] = now_keys
	# intención del enemigo
	var top: HBoxContainer = v.top
	for c in top.get_children():
		c.queue_free()
	if not u.is_player and not combat.over:
		var info := IntentInfo.describe(combat, u)
		var hostile := str(info.kind) == "attack"
		var chip := UI.icon_value(INTENT_ICONS.get(str(info.kind), INTENT_ICONS.unknown), str(info.text), Color.WHITE,
			"\n".join(info.lines), "%s: %s" % [info.subtitle, info.title],
			Color("8a2430") if hostile else Color("3e3450"), 2)
		(chip as TipBox).tip_extra = info.statuses
		top.add_child(chip)
		# iconos secundarios (p. ej. ataque + debilitar)
		for k in info.extra_icons:
			var mini := UI.image(INTENT_ICONS.get(k, INTENT_ICONS.unknown), 1)
			mini.modulate = Color(1, 1, 1, 0.9)
			top.add_child(mini)
		var ikey := "%s:%s:%s" % [info.kind, info.title, info.text]
		if _prev_intent.get(u, ikey) != ikey:
			_pop.call_deferred(chip)
		_prev_intent[u] = ikey
	var targetable: bool = selected != null and not u.is_player
	var sb := UI.box(Color(1, 1, 1, 0.10) if targetable else Color(0, 0, 0, 0), UI.C_GOLD if targetable else Color(0, 0, 0, 0), 2 if targetable else 1, 0)
	(v.frame as Panel).add_theme_stylebox_override("panel", sb)
	root.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if targetable else Control.CURSOR_ARROW


func _set_hp(v: Dictionary, hp: int, max_hp: int) -> void:
	var bar: ProgressBar = v.hp_bar
	bar.max_value = max_hp
	if absf(bar.value - hp) > 0.5:
		var tw := create_tween()
		tw.tween_property(bar, "value", float(hp), UI.dur(0.25))
	v.hp_label.text = "%d/%d" % [hp, max_hp]


## Rebote breve de un control (escala desde su centro).
func _pop(c: Control) -> void:
	if not is_instance_valid(c):
		return
	c.pivot_offset = c.size / 2.0
	c.scale = Vector2(1.5, 1.5)
	create_tween().tween_property(c, "scale", Vector2.ONE, UI.dur(0.18)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## La mano se reutiliza: las cartas que siguen se deslizan a su hueco, las nuevas
## salen del mazo de robo (con escalonado) y las que se van ya tienen su animación
## de salida (ver _card_leaves).
func _rebuild_hand() -> void:
	var n := combat.hand.size()
	for c in hand_views.keys():
		if not combat.hand.has(c):
			var gone: CardView = hand_views[c]
			hand_views.erase(c)
			gone.queue_free()
	if n == 0:
		return
	var w := CardView.SIZE.x
	var step := w + 6.0
	if n > 1 and n * step - 6 > HAND_W:
		step = (HAND_W - w) / float(n - 1)
	var total := (n - 1) * step + w
	var x0 := HAND_X0 + (HAND_W - total) / 2.0
	var fresh := 0
	for i in n:
		var c: CardInstance = combat.hand[i]
		var target := Vector2(round(x0 + i * step), HAND_Y)
		var cv: CardView = hand_views.get(c)
		if cv == null:
			cv = CardView.new().setup(c)
			cv.clicked.connect(_on_card_clicked)
			hand_root.add_child(cv)
			hand_views[c] = cv
			var from: Vector2 = pile_btns.draw.position + Vector2(0, -20)
			cv.position = from
			cv.modulate.a = 0.0
			var tw := create_tween()
			tw.tween_interval(UI.dur(0.07 * fresh))
			tw.tween_property(cv, "position", target, UI.dur(0.22)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(cv, "modulate:a", 1.0, UI.dur(0.12))
			fresh += 1
		else:
			if cv.position != target:
				var tw2 := create_tween()
				tw2.tween_property(cv, "position", target, UI.dur(0.15)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		cv.set_playable(combat.is_affordable(c))
		cv.set_selected(c == selected)
	if fresh > 0:
		_hand_ready_at = _now + UI.dur(0.07 * fresh + 0.22)


## Copia fantasma de una carta que sale de la mano: vuela a `to` y se desvanece.
func _card_leaves(c: CardInstance, to: Vector2, shrink: bool, fade_color := Color(1, 1, 1)) -> void:
	var cv: CardView = hand_views.get(c)
	if cv == null or not is_instance_valid(cv):
		return
	var ghost := CardView.new().setup(c)
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.tooltip_text = ""
	ghost.hover_lift = false
	ghost.position = cv.position
	ghost.z_index = 40
	fx_layer.add_child(ghost)
	ghost.pivot_offset = CardView.SIZE / 2.0
	cv.visible = false
	var d := 0.28
	var tw := create_tween().set_parallel(true)
	tw.tween_property(ghost, "position", to - CardView.SIZE / 2.0, UI.dur(d)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(ghost, "scale", Vector2(0.3, 0.3) if shrink else Vector2(1.15, 1.15), UI.dur(d))
	tw.tween_property(ghost, "modulate", Color(fade_color, 0.0), UI.dur(d)).set_delay(UI.dur(d * 0.4))
	tw.chain().tween_callback(ghost.queue_free)


# ---------------------------------------------------------------------------
# Interacción
# ---------------------------------------------------------------------------

func _on_card_clicked(cv: CardView) -> void:
	var c := cv.card
	if combat.over or not combat.player_turn or _busy():
		return
	if not combat.is_affordable(c):
		_log("No te llega la energía para «%s»." % c.display_name())
		return
	if selected == c:
		_select(null)
		return
	if c.needs_target() and combat.alive_enemies().size() > 1:
		_select(c)
		return
	_select(null)
	combat.play_card(c, null)


func _select(c: CardInstance) -> void:
	selected = c
	if _pending == 0:
		_refresh()


func _on_enemy_input(u: Unit, ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		if selected != null and u.alive and not _busy():
			var c := selected
			selected = null
			combat.play_card(c, u)
		elif selected == null and u.alive and not u.is_player:
			_toggle_intent_popup(u)


func _hover_enemy(u: Unit, on: bool) -> void:
	if not views.has(u) or not u.alive:
		return
	var spr: TextureRect = views[u].sprite
	spr.modulate = Color(1.25, 1.2, 1.1) if on and selected != null else Color(1, 1, 1)


func _end_turn() -> void:
	if combat.over or not combat.player_turn or _pending > 0:
		return
	_select(null)
	end_btn.disabled = true
	_pop(end_btn)
	combat.end_turn()


# ---------------------------------------------------------------------------
# Eventos -> feedback visual
# ---------------------------------------------------------------------------

func _on_event(e: CombatEvent) -> void:
	match e.type:
		T.CARD_PLAYED:
			var ce := e as Ev.Card
			var dest := Vector2(320, 150)
			if ce.card.needs_target() and ce.target != null and views.has(ce.target):
				dest = _unit_center(ce.target)
			elif ce.card.needs_target() and not combat.alive_enemies().is_empty():
				dest = _unit_center(combat.alive_enemies()[0])
			elif views.has(combat.player):
				dest = _unit_center(combat.player)
			var c := ce.card
			_cue(0.2, func(): _card_leaves(c, dest, false))
		T.CARD_DISCARDED:
			var ce := e as Ev.Card
			var c := ce.card
			_cue(0.03, func(): _card_leaves(c, pile_btns.discard.position + Vector2(24, 10), true))
		T.CARD_EXHAUSTED:
			var ce := e as Ev.Card
			var c := ce.card
			if ce.reason == "played":
				# la carta jugada ya se animó: tras llegar, la pila de agotadas "late"
				_cue(0.0, func(): _pop(pile_btns.exhaust))
			else:
				_cue(0.03, func(): _card_leaves(c, pile_btns.exhaust.position + Vector2(24, 10), true, UI.C_RED))
		T.DECK_SHUFFLED:
			_cue(0.25, func():
				_log("Barajas el descarte.")
				_pop(pile_btns.draw)
				_pop(pile_btns.discard))
		T.DAMAGE:
			var d := e as Ev.Damage
			if d.source and d.source != d.target and views.has(d.source):
				_cue(0.1, func(): _lunge(d.source, d.target))
			_cue(0.3, func(): _hit(d))
		T.HP_LOST:
			var h := e as Ev.Hp
			if h.source == null or h.source == h.unit:
				_cue(0.2, func():
					_float(h.unit, "-%d" % h.amount, UI.C_RED)
					_flash(h.unit)
					_bar_by(h.unit, -h.amount)
					if h.unit.is_player:
						_hurt())
		T.HEALED:
			var h := e as Ev.Hp
			_cue(0.2, func():
				_float(h.unit, "+%d" % h.amount, UI.C_GREEN)
				_tint(h.unit, Color(0.6, 1.6, 0.7))
				_bar_by(h.unit, h.amount))
		T.BLOCK_GAINED:
			var b := e as Ev.Block
			_cue(0.18, func():
				_float(b.unit, "+%d bloqueo" % b.amount, UI.C_BLOCK)
				_tint(b.unit, Color(0.7, 0.85, 1.6)))
		T.STATUS_CHANGED:
			var st := e as Ev.Status
			_cue(0.18, func():
				var nm := Database.data.status_name(st.status)
				_float(st.unit, "%s %s%d" % [nm, "+" if st.delta > 0 else "", st.delta], UI.C_GOLD if st.delta > 0 else UI.C_DIM)
				var sd: Dictionary = Database.data.statuses.get(st.status, {})
				var buff := str(sd.get("kind", "buff")) == "buff"
				if st.delta > 0:
					_tint(st.unit, Color(0.7, 1.4, 0.8) if buff else Color(1.5, 0.7, 1.5)))
		T.POWER_TRIGGERED:
			var p := e as Ev.Power
			_cue(0.2, func():
				_float(p.unit, "¡%s!" % p.power.card.display_name(), UI.C_GOLD)
				_tint(p.unit, Color(1.6, 1.4, 0.7))
				_log("Se activa «%s»." % p.power.card.display_name()))
		T.POWER_ADDED:
			var p := e as Ev.Power
			_cue(0.0, func(): _log("Poder activo: «%s»." % p.power.card.display_name()))
		T.ENEMY_SPAWNED:
			var ue := e as Ev.UnitEv
			if not views.has(ue.unit) and combat.turn > 0:
				_cue(0.3, func():
					_add_enemy_view(ue.unit)
					_refresh_unit(ue.unit)
					_enter(views[ue.unit], 1.0)
					_log("¡Aparece %s!" % ue.unit.display_name))
		T.UNIT_DIED:
			var ue := e as Ev.UnitEv
			_cue(0.45, func():
				_log("%s queda fuera de juego." % ue.unit.display_name)
				_die(ue.unit))
		T.ENEMY_TURN_START:
			_cue(0.5, func(): _banner("Turno rival", UI.C_RED))
		T.PLAYER_TURN_START:
			if combat.turn > 0:
				_cue(0.5, func(): _banner("Tu turno", UI.C_GOLD))
		T.ENERGY_GAINED, T.ENERGY_SPENT:
			_cue(0.0, func(): _pop(energy_label))
		T.COMBAT_END:
			var ce := e as Ev.CombatEnd
			_cue(0.3, func(): _show_end(ce.victory))


func _unit_center(u: Unit) -> Vector2:
	if not views.has(u):
		return Vector2(320, 120)
	var spr: Control = views[u].sprite
	return spr.global_position + Vector2(48, 40)


## Golpe recibido: números flotantes, destello, sacudida, barra de vida y, si
## había Bloqueo, aviso de «Bloqueado» o de «Bloqueo roto».
func _hit(d: Ev.Damage) -> void:
	var tgt := d.target
	if d.hp_lost > 0:
		_float(tgt, "-%d" % d.hp_lost, UI.C_RED, d.hp_lost >= 10)
		_flash(tgt)
		_bar_by(tgt, -d.hp_lost)
		if d.blocked > 0:
			_float(tgt, "¡Bloqueo roto!", UI.C_BLOCK)
	elif d.blocked > 0:
		_float(tgt, "Bloqueado", UI.C_BLOCK)
		_tint(tgt, Color(0.7, 0.85, 1.6))
		if views.has(tgt):
			_pop(views[tgt].block_box)
	if tgt.is_player:
		if d.hp_lost > 0:
			_hurt()
		_log("%s te hace %d de daño (%d bloqueado)." % [d.source.display_name if d.source else "Algo", d.hp_lost, d.blocked])


## Mueve la barra de vida mostrada sin esperar al refresco final.
func _bar_by(u: Unit, delta: int) -> void:
	if not views.has(u):
		return
	var v: Dictionary = views[u]
	var bar: ProgressBar = v.hp_bar
	var target := clampf(bar.value + delta, 0.0, bar.max_value)
	create_tween().tween_property(bar, "value", target, UI.dur(0.22))
	v.hp_label.text = "%d/%d" % [int(target), int(bar.max_value)]


func _die(u: Unit) -> void:
	if not views.has(u):
		return
	var v: Dictionary = views[u]
	var spr: Control = v.sprite
	var tw := create_tween().set_parallel(true)
	spr.modulate = Color(2, 2, 2)
	tw.tween_property(spr, "modulate", Color(1, 1, 1, 0), UI.dur(0.4))
	tw.tween_property(spr, "position:y", spr.position.y + 10, UI.dur(0.4))
	tw.tween_property(v.root, "modulate:a", 0.0, UI.dur(0.4)).set_delay(UI.dur(0.1))
	v.root.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _float(u: Unit, text: String, color: Color, big := false) -> void:
	var l := UI.shadow_label(text, big, color)
	var p := _unit_center(u)
	# apila los textos si salen varios a la vez
	var busy := 0
	for c in fx_layer.get_children():
		if c.has_meta("u") and c.get_meta("u") == u.get_instance_id():
			busy += 1
	l.set_meta("u", u.get_instance_id())
	l.size = Vector2(120, 24 if big else 12)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = (p - Vector2(60, 24) + Vector2(0, busy * 12)).round()
	l.pivot_offset = Vector2(60, 6)
	l.scale = Vector2(1.6, 1.6)
	fx_layer.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, UI.dur(0.12))
	tw.tween_interval(UI.dur(0.35))
	tw.tween_property(l, "position:y", l.position.y - 20, UI.dur(0.5))
	tw.parallel().tween_property(l, "modulate:a", 0.0, UI.dur(0.5))
	tw.tween_callback(l.queue_free)


func _flash(u: Unit) -> void:
	if not views.has(u):
		return
	var spr: TextureRect = views[u].sprite
	var base := spr.position
	# parpadeo rojo + dos sacudidas
	var tw := create_tween()
	for i in 2:
		tw.tween_property(spr, "modulate", Color(2, 0.5, 0.5), UI.dur(0.05))
		tw.tween_property(spr, "modulate", Color(1, 1, 1), UI.dur(0.07))
	var tw2 := create_tween()
	for dx in [4, -4, 3, -3, 0]:
		tw2.tween_property(spr, "position", base + Vector2(dx, 0), UI.dur(0.04))


## Cartel de turno: franja que entra, se queda un momento y sale.
func _banner(text: String, color: Color) -> void:
	var strip := UI.rect(Vector2(0, 142), Vector2(640, 30), Color(UI.C_BG, 0.85))
	var l := UI.shadow_label(text, true, color)
	l.size = Vector2(640, 24)
	l.position = Vector2(0, 3)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	strip.add_child(l)
	strip.modulate.a = 0.0
	strip.scale = Vector2(1.0, 0.2)
	strip.pivot_offset = Vector2(320, 15)
	fx_layer.add_child(strip)
	var tw := create_tween()
	tw.tween_property(strip, "modulate:a", 1.0, UI.dur(0.08))
	tw.parallel().tween_property(strip, "scale:y", 1.0, UI.dur(0.1))
	tw.tween_interval(UI.dur(0.25))
	tw.tween_property(strip, "modulate:a", 0.0, UI.dur(0.15))
	tw.tween_callback(strip.queue_free)


func _log(text: String) -> void:
	if log_lines.size() > 0 and log_lines[-1] == text:
		return
	log_lines.append(text)
	while log_lines.size() > 2:
		log_lines.pop_front()
	if log_label:
		log_old.text = log_lines[0] if log_lines.size() > 1 else ""
		log_label.text = log_lines[-1]


## Daño al jugador: viñeta roja y sacudida breve de la escena.
func _hurt() -> void:
	hurt_flash.color = Color(UI.C_RED, 0.32)
	create_tween().tween_property(hurt_flash, "color:a", 0.0, UI.dur(0.3))
	var base := Vector2.ZERO
	var tw2 := create_tween()
	for dx in [3, -3, 2, -2, 0]:
		tw2.tween_property(layer_units, "position", base + Vector2(dx, 0), UI.dur(0.04))


## El atacante da un paso hacia su objetivo y vuelve.
func _lunge(src: Unit, dst: Unit) -> void:
	if not views.has(src) or not views.has(dst):
		return
	var spr: TextureRect = views[src].sprite
	var dir := 1.0 if _unit_center(dst).x > _unit_center(src).x else -1.0
	var base := spr.position
	var tw := create_tween()
	tw.tween_property(spr, "position", base + Vector2(14 * dir, 0), UI.dur(0.07)).set_ease(Tween.EASE_OUT)
	tw.tween_property(spr, "position", base, UI.dur(0.14))


func _tint(u: Unit, c: Color) -> void:
	if not views.has(u):
		return
	var spr: TextureRect = views[u].sprite
	spr.modulate = c
	create_tween().tween_property(spr, "modulate", Color(1, 1, 1), UI.dur(0.3))


## Detalle de la intención fijado en pantalla (para táctil, donde no hay hover).
func _toggle_intent_popup(u: Unit) -> void:
	var same: bool = _popup != null and _popup.has_meta("u") and _popup.get_meta("u") == u.get_instance_id()
	if _popup:
		_popup.queue_free()
		_popup = null
	if same or combat.over:
		return
	var info := IntentInfo.describe(combat, u)
	var tip := UI.tooltip_panel("%s: %s" % [info.subtitle, info.title], "\n".join(info.lines), info.statuses)
	tip.set_meta("u", u.get_instance_id())
	tip.position = (_unit_center(u) + Vector2(-90, 56)).clamp(Vector2(4, 24), Vector2(640 - 190, 200))
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.add_child(tip)
	_popup = tip
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_callback(func():
		if is_instance_valid(tip):
			tip.queue_free()
			if _popup == tip:
				_popup = null)


func _show_end(victory: bool) -> void:
	if overlay:
		return
	Run.hp = maxi(1, combat.player.hp) if victory else 0
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(UI.C_BG, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)
	var accent: Color = UI.C_GOLD if victory else UI.C_RED
	var p := UI.panel(UI.C_PANEL, accent, UI.S4)
	p.position = Vector2(150, 110)
	p.custom_minimum_size = Vector2(340, 0)
	overlay.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", UI.S2)
	p.add_child(v)
	var t := UI.styled("¡Victoria!" if victory else "Derrota", "TitleLabel")
	t.add_theme_color_override("font_color", accent)
	v.add_child(t)
	var msg := "Rival fuera de juego. Sigues en la carrera." if victory else "Te filtran un audio y se acabó la carrera."
	v.add_child(UI.styled(msg, "", 330))
	var b := UI.button("Continuar", func(): _continue(victory), 120, "PrimaryButton")
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(b)
	add_child(overlay)
	b.grab_focus()


## Visor de pilas: rejilla de cartas con scroll. El mazo de robo se enseña por
## orden alfabético (no revela el orden real de robo).
func _show_pile(which: String) -> void:
	if overlay:
		return
	var cards: Array = []
	var title := ""
	match which:
		"draw":
			cards = combat.draw_pile.duplicate()
			title = "Mazo de robo"
			cards.sort_custom(func(a: CardInstance, b: CardInstance): return a.display_name() < b.display_name())
		"discard":
			cards = combat.discard_pile.duplicate()
			title = "Descarte"
		_:
			cards = combat.exhaust_pile.duplicate()
			title = "Agotadas"
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(UI.C_BG, 0.88)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(ev): if ev is InputEventMouseButton and ev.pressed: _close_overlay())
	overlay.add_child(dim)
	var head := UI.styled("%s (%d)" % [title, cards.size()], "TitleLabel")
	head.position = Vector2(UI.S4, UI.S2)
	overlay.add_child(head)
	var close := UI.button("Cerrar (Esc)", _close_overlay, 90, "GhostButton")
	close.position = Vector2(640 - 90 - UI.S4, UI.S2)
	overlay.add_child(close)
	if cards.is_empty():
		var e := UI.styled("No hay cartas aquí.", "DimLabel")
		e.position = Vector2(UI.S4, 48)
		overlay.add_child(e)
	else:
		var sc := ScrollContainer.new()
		sc.position = Vector2(UI.S4, 40)
		sc.size = Vector2(640 - 2 * UI.S4, 360 - 40 - UI.S2)
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		overlay.add_child(sc)
		var grid := GridContainer.new()
		grid.columns = 6
		grid.add_theme_constant_override("h_separation", UI.S2)
		grid.add_theme_constant_override("v_separation", UI.S2)
		sc.add_child(grid)
		for c in cards:
			var cv := CardView.new().setup(c)
			cv.hover_lift = false
			grid.add_child(cv)
	add_child(overlay)


func _close_overlay() -> void:
	if overlay and not combat.over:
		overlay.queue_free()
		overlay = null


func _continue(victory: bool) -> void:
	if not victory:
		Run.victory = false
		Run.goto(Run.SCENE_END)
		return
	var res := Run.advance()
	if res == "victory":
		Run.goto(Run.SCENE_END)
	else:
		Run.goto(Run.SCENE_REWARD)
