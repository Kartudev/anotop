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
const HAND_X0 := 64
const HAND_W := 500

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
var log_label: Label
var hint_label: Label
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
	combat.changed.connect(_refresh)
	combat.message.connect(_log)
	combat.setup(Run.character, Run.build_deck(), level.get("enemies", []), Run.hp, Run.max_hp)
	_build_unit_views()
	combat.start()
	_refresh()


func _exit_tree() -> void:
	if combat:
		combat.dispose()


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
		_select(null)
	elif ev.is_action_pressed("ui_cancel"):
		_select(null)
	elif ev is InputEventKey and ev.pressed and ev.keycode == KEY_E:
		_end_turn()


# ---------------------------------------------------------------------------
# Construcción
# ---------------------------------------------------------------------------

func _build_static() -> void:
	# barra superior
	var top := Panel.new()
	top.position = Vector2(0, 0)
	top.size = Vector2(640, 16)
	top.add_theme_stylebox_override("panel", UI.box(Color(UI.C_BG, 0.85), UI.C_BORDER, 1, 0))
	add_child(top)
	top_label = UI.label("", false, UI.C_TEXT)
	top_label.position = Vector2(6, 2)
	top_label.size = Vector2(628, 12)
	add_child(top_label)

	layer_units = Control.new()
	layer_units.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer_units.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer_units)
	enemy_row = HBoxContainer.new()
	enemy_row.add_theme_constant_override("separation", 6)
	enemy_row.alignment = BoxContainer.ALIGNMENT_CENTER
	enemy_row.position = Vector2(270, 36)
	enemy_row.size = Vector2(364, 180)
	enemy_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer_units.add_child(enemy_row)

	# log
	var logp := Panel.new()
	logp.position = Vector2(120, 196)
	logp.size = Vector2(400, 28)
	logp.add_theme_stylebox_override("panel", UI.box(Color(UI.C_BG, 0.7), Color(0, 0, 0, 0), 0, 0))
	logp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(logp)
	log_label = UI.label("", false, UI.C_TEXT)
	log_label.position = Vector2(124, 198)
	log_label.size = Vector2(392, 24)
	log_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	log_label.clip_text = true
	add_child(log_label)

	# energía
	var orb := Panel.new()
	orb.position = Vector2(10, 246)
	orb.size = Vector2(44, 30)
	orb.add_theme_stylebox_override("panel", UI.box(Color("6a4a10"), UI.C_GOLD, 1, 0))
	add_child(orb)
	var eicon := UI.image("res://assets/icons/energy.png", 1)
	eicon.position = Vector2(14, 250)
	add_child(eicon)
	energy_label = UI.label("", true, UI.C_GOLD)
	energy_label.position = Vector2(10, 252)
	energy_label.size = Vector2(44, 24)
	energy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(energy_label)
	var el := UI.label("Energía", false, UI.C_DIM)
	el.position = Vector2(10, 278)
	add_child(el)
	draw_label = _pile_label("res://assets/icons/draw_pile.png", Vector2(10, 300), "Mazo de robo")
	discard_label = _pile_label("res://assets/icons/discard_pile.png", Vector2(586, 300), "Descarte")
	exhaust_label = _pile_label("res://assets/icons/exhaust_pile.png", Vector2(586, 318), "Agotadas")

	end_btn = UI.button("Fin de turno", _end_turn, 66)
	end_btn.position = Vector2(568, 250)
	end_btn.tooltip_text = "Termina tu turno (tecla E)"
	add_child(end_btn)

	hand_root = Control.new()
	hand_root.position = Vector2(0, 0)
	hand_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hand_root)
	hint_label = UI.shadow_label("", false, UI.C_GOLD)
	hint_label.position = Vector2(0, 226 - 12)
	hint_label.size = Vector2(640, 12)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(hint_label)

	fx_layer = Control.new()
	fx_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fx_layer)


func _pile_label(icon: String, pos: Vector2, tip: String) -> Label:
	var h := UI.icon_value(icon, "0", UI.C_TEXT, tip)
	h.position = pos
	add_child(h)
	return h.get_child(1)


func _build_unit_views() -> void:
	var pv := _make_unit_view(combat.player)
	pv.root.position = Vector2(60, 40)
	layer_units.add_child(pv.root)
	for e in combat.enemies:
		_add_enemy_view(e)


func _add_enemy_view(e: Unit) -> void:
	var v := _make_unit_view(e)
	enemy_row.add_child(v.root)


func _make_unit_view(u: Unit) -> Dictionary:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 1)
	root.custom_minimum_size = Vector2(100, 0)
	root.mouse_filter = Control.MOUSE_FILTER_STOP if not u.is_player else Control.MOUSE_FILTER_IGNORE
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.custom_minimum_size = Vector2(0, 12)
	top.add_theme_constant_override("separation", 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	var frame := Panel.new()
	frame.custom_minimum_size = Vector2(100, 100)
	frame.add_theme_stylebox_override("panel", UI.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 1, 0))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame)
	var shadow := ColorRect.new()
	shadow.color = Color(0, 0, 0, 0.35)
	shadow.position = Vector2(14, 92)
	shadow.size = Vector2(72, 6)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(shadow)
	var spr := UI.image(u.sprite_path, 2)
	spr.position = Vector2(2, 2)
	if not u.is_player:
		spr.flip_h = true
	frame.add_child(spr)
	var name := UI.shadow_label(u.display_name, false, UI.C_GOLD if not u.is_player else UI.C_TEXT)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.clip_text = true
	name.custom_minimum_size = Vector2(100, 12)
	root.add_child(name)
	var hp_row := HBoxContainer.new()
	hp_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hp_row.add_theme_constant_override("separation", 3)
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hp_row)
	var block_box := UI.icon_value("res://assets/icons/block.png", "0", Color("a8c8ff"), "Bloqueo: absorbe daño hasta tu próximo turno")
	hp_row.add_child(block_box)
	var hb := UI.bar(u.max_hp, u.hp, UI.C_RED, 70)
	hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_row.add_child(hb)
	var hp_label := UI.shadow_label("", false, UI.C_TEXT)
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(hp_label)
	var statuses := HFlowContainer.new()
	statuses.add_theme_constant_override("h_separation", 4)
	statuses.custom_minimum_size = Vector2(100, 0)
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
	top_label.text = "%s  ·  %s: %s  ·  %s (%d/%d)  ·  Turno %d" % [
		combat.player.display_name, act.get("subtitle", ""), act.get("name", ""), level.get("name", ""),
		Run.level_index + 1, act.get("levels", []).size(), combat.turn]
	energy_label.text = "%d/%d" % [combat.energy, combat.energy_per_turn]
	draw_label.text = str(combat.draw_pile.size())
	discard_label.text = str(combat.discard_pile.size())
	exhaust_label.text = str(combat.exhaust_pile.size())
	end_btn.disabled = combat.over or not combat.player_turn
	for u in views:
		_refresh_unit(u)
	if selected != null and not combat.hand.has(selected):
		selected = null
	_rebuild_hand()
	hint_label.text = "Elige un objetivo (clic derecho: cancelar)" if selected else ""


func _refresh_unit(u: Unit) -> void:
	var v: Dictionary = views[u]
	var root: Control = v.root
	if not u.alive:
		root.modulate = Color(1, 1, 1, 0.0)
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	v.hp_bar.max_value = u.max_hp
	v.hp_bar.value = u.hp
	v.hp_label.text = "%d/%d" % [u.hp, u.max_hp]
	v.block_box.get_child(1).text = str(u.block)
	v.block_box.visible = u.block > 0
	for c in v.statuses.get_children():
		c.queue_free()
	for s in u.statuses:
		var sd: Dictionary = Database.data.statuses.get(s, {})
		var col := UI.C_GREEN if str(sd.get("kind", "buff")) == "buff" else Color("e070e0")
		v.statuses.add_child(UI.icon_value(str(sd.get("icon", "")), str(u.statuses[s]), col,
			"%s %d: %s" % [sd.get("name", s), u.statuses[s], sd.get("description", "")]))
	var pcount := {}
	for p in u.powers:
		pcount[p.card.id()] = pcount.get(p.card.id(), 0) + 1
	for pid in pcount:
		var d: CardDef = Database.data.card(pid)
		var nm: String = str(d.data.get("name", pid)) if d else str(pid)
		v.statuses.add_child(UI.icon_value("res://assets/icons/power.png", str(pcount[pid]), UI.C_GOLD,
			"Poder «%s» x%d: %s" % [nm, pcount[pid], d.data.get("description", "") if d else ""]))
	var top: HBoxContainer = v.top
	for c in top.get_children():
		c.queue_free()
	if not u.is_player and not combat.over:
		var pv := combat.intent_preview(u)
		var txt := ""
		if int(pv.damage) > 0 or str(pv.kind) == "attack":
			txt = str(pv.damage) + ("x%d" % pv.times if int(pv.times) > 1 else "")
		top.add_child(UI.icon_value(INTENT_ICONS.get(str(pv.kind), INTENT_ICONS.unknown), txt, UI.C_TEXT,
			"Intención: %s" % pv.name))
	var targetable: bool = selected != null and not u.is_player
	var sb := UI.box(Color(1, 1, 1, 0.08) if targetable else Color(0, 0, 0, 0), UI.C_GOLD if targetable else Color(0, 0, 0, 0), 1, 0)
	(v.frame as Panel).add_theme_stylebox_override("panel", sb)


func _rebuild_hand() -> void:
	for c in hand_root.get_children():
		c.queue_free()
	var n := combat.hand.size()
	if n == 0:
		return
	var w := CardView.SIZE.x
	var step := w + 4.0
	if n > 1 and n * step - 4 > HAND_W:
		step = (HAND_W - w) / float(n - 1)
	var total := (n - 1) * step + w
	var x0 := HAND_X0 + (HAND_W - total) / 2.0
	for i in n:
		var c: CardInstance = combat.hand[i]
		var cv := CardView.new().setup(c)
		cv.position = Vector2(round(x0 + i * step), HAND_Y)
		cv.set_playable(combat.is_affordable(c))
		cv.set_selected(c == selected)
		cv.clicked.connect(_on_card_clicked)
		hand_root.add_child(cv)


# ---------------------------------------------------------------------------
# Interacción
# ---------------------------------------------------------------------------

func _on_card_clicked(cv: CardView) -> void:
	var c := cv.card
	if combat.over or not combat.player_turn:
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
	_refresh()


func _on_enemy_input(u: Unit, ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		if selected != null and u.alive:
			var c := selected
			selected = null
			combat.play_card(c, u)


func _hover_enemy(u: Unit, on: bool) -> void:
	if not views.has(u) or not u.alive:
		return
	var spr: TextureRect = views[u].sprite
	spr.modulate = Color(1.25, 1.2, 1.1) if on and selected != null else Color(1, 1, 1)


func _end_turn() -> void:
	if combat.over or not combat.player_turn:
		return
	_select(null)
	combat.end_turn()


# ---------------------------------------------------------------------------
# Eventos -> feedback visual
# ---------------------------------------------------------------------------

func _on_event(e: CombatEvent) -> void:
	match e.type:
		T.DAMAGE:
			var d := e as Ev.Damage
			if d.hp_lost > 0:
				_float(d.target, "-%d" % d.hp_lost, UI.C_RED)
				_flash(d.target)
			elif d.blocked > 0:
				_float(d.target, "Bloqueado", Color("a8c8ff"))
			if d.source and d.source.is_player != d.target.is_player and not d.target.is_player:
				pass
			if d.target.is_player:
				_log("%s te hace %d de daño (%d bloqueado)." % [d.source.display_name if d.source else "Algo", d.hp_lost, d.blocked])
		T.HP_LOST:
			var h := e as Ev.Hp
			if h.source == null or h.source == h.unit:
				_float(h.unit, "-%d" % h.amount, UI.C_RED)
		T.HEALED:
			var h := e as Ev.Hp
			_float(h.unit, "+%d" % h.amount, UI.C_GREEN)
		T.BLOCK_GAINED:
			var b := e as Ev.Block
			_float(b.unit, "+%d bloqueo" % b.amount, Color("a8c8ff"))
		T.STATUS_CHANGED:
			var s := e as Ev.Status
			var nm := Database.data.status_name(s.status)
			_float(s.unit, "%s %s%d" % [nm, "+" if s.delta > 0 else "", s.delta], UI.C_GOLD if s.delta > 0 else UI.C_DIM)
		T.POWER_TRIGGERED:
			var p := e as Ev.Power
			_float(p.unit, "¡%s!" % p.power.card.display_name(), UI.C_GOLD)
			_log("Se activa «%s»." % p.power.card.display_name())
		T.POWER_ADDED:
			var p := e as Ev.Power
			_log("Poder activo: «%s»." % p.power.card.display_name())
		T.ENEMY_SPAWNED:
			var ue := e as Ev.UnitEv
			if not views.has(ue.unit) and combat.turn > 0:
				_add_enemy_view(ue.unit)
				_log("¡Aparece %s!" % ue.unit.display_name)
		T.UNIT_DIED:
			var ue := e as Ev.UnitEv
			_log("%s queda fuera de juego." % ue.unit.display_name)
			if views.has(ue.unit):
				var r: Control = views[ue.unit].root
				var tw := create_tween()
				tw.tween_property(r, "modulate:a", 0.0, 0.4)
		T.DECK_SHUFFLED:
			_log("Barajas el descarte.")
		T.PLAYER_TURN_START:
			_banner("Tu turno")
		T.COMBAT_END:
			var ce := e as Ev.CombatEnd
			call_deferred("_show_end", ce.victory)


func _unit_center(u: Unit) -> Vector2:
	if not views.has(u):
		return Vector2(320, 120)
	var spr: Control = views[u].sprite
	return spr.global_position + Vector2(50, 30)


func _float(u: Unit, text: String, color: Color) -> void:
	var l := UI.shadow_label(text, false, color)
	var p := _unit_center(u)
	# apila los textos si salen varios a la vez
	var busy := 0
	for c in fx_layer.get_children():
		if c.has_meta("u") and c.get_meta("u") == u.get_instance_id():
			busy += 1
	l.set_meta("u", u.get_instance_id())
	l.size = Vector2(120, 12)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = (p - Vector2(60, 0) + Vector2(0, busy * 12)).round()
	fx_layer.add_child(l)
	var tw := create_tween()
	tw.tween_interval(0.15 * busy)
	tw.tween_property(l, "position:y", l.position.y - 24, 0.8)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.8).set_delay(0.3)
	tw.tween_callback(l.queue_free)


func _flash(u: Unit) -> void:
	if not views.has(u):
		return
	var spr: TextureRect = views[u].sprite
	var base := spr.position
	var tw := create_tween()
	spr.modulate = Color(2, 0.6, 0.6)
	tw.tween_property(spr, "modulate", Color(1, 1, 1), 0.25)
	var tw2 := create_tween()
	tw2.tween_property(spr, "position", base + Vector2(3, 0), 0.04)
	tw2.tween_property(spr, "position", base - Vector2(3, 0), 0.04)
	tw2.tween_property(spr, "position", base, 0.04)


func _banner(text: String) -> void:
	var l := UI.shadow_label(text, true, UI.C_GOLD)
	l.size = Vector2(640, 24)
	l.position = Vector2(0, 150)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fx_layer.add_child(l)
	var tw := create_tween()
	tw.tween_interval(0.5)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)


func _log(text: String) -> void:
	log_lines.append(text)
	while log_lines.size() > 2:
		log_lines.pop_front()
	if log_label:
		log_label.text = "\n".join(log_lines)


func _show_end(victory: bool) -> void:
	if overlay:
		return
	Run.hp = maxi(1, combat.player.hp) if victory else 0
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(UI.C_BG, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)
	var p := UI.panel(UI.C_PANEL, UI.C_GOLD, 10)
	p.position = Vector2(180, 120)
	p.custom_minimum_size = Vector2(280, 0)
	overlay.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	var t := UI.label("¡Victoria!" if victory else "Derrota", true, UI.C_GOLD if victory else UI.C_RED)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var msg := "Rival fuera de juego. Sigues en la carrera." if victory else "Te filtran un audio y se acabó la carrera."
	var m := UI.label(msg)
	m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(m)
	var b := UI.button("Continuar", func(): _continue(victory), 120)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(b)
	add_child(overlay)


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
