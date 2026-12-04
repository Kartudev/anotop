class_name Hud
extends Control
## Marcador de la partida: barra de votos (experiencia) y nivel arriba, reloj
## en el centro, bajas y votos a la derecha, armas y pasivas con su nivel a la
## izquierda, efectos activos de objetos (jornada de reflexión, aforamiento,
## decreto, subidón, coche blindado, cordón sanitario) a la derecha, comisiones
## de la partida (si el mapa las da) bajo las bajas, avisos de eventos y botón
## de pausa (para táctil).

signal pause_pressed

var w: World
var _xp_fill: ColorRect
var _lvl: Label
var _clock: Label
var _kills: Label
var _build: HBoxContainer
var _passive_row: HBoxContainer
var _announce: Label
var _announce_t := 0.0
var _hint: Label
var _build_sig := ""
var _last := {}
var _effects: Array = []  # [[efecto, HBoxContainer, Label]]
var _comm: Label
var _comm_row: HBoxContainer
var _comm_n := -1
var _comm_t := 0.0


func setup(world: World) -> Hud:
	w = world
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# barra de votos
	add_child(UI.rect(Vector2(0, 0), Vector2(640, 8), UI.C_BORDER))
	add_child(UI.rect(Vector2(1, 1), Vector2(638, 6), Color("2a2236")))
	_xp_fill = UI.rect(Vector2(1, 1), Vector2(0, 6), Color("4a8ae0"))
	add_child(_xp_fill)
	_lvl = UI.shadow_label("Nv 1", false, UI.C_GOLD)
	_lvl.position = Vector2(UI.S2, 10)
	add_child(_lvl)
	_clock = UI.shadow_label("00:00", true, UI.C_TEXT)
	_clock.position = Vector2(0, 10)
	_clock.size = Vector2(640, 24)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_clock)
	_kills = UI.shadow_label("", false, UI.C_TEXT)
	_kills.position = Vector2(400, 12)
	_kills.size = Vector2(200, 12)
	_kills.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_kills)
	# comisiones recogidas en la partida (se guardan al acabar)
	_comm_row = HBoxContainer.new()
	_comm_row.position = Vector2(370, 24)
	_comm_row.size = Vector2(200, 12)
	_comm_row.alignment = BoxContainer.ALIGNMENT_END
	_comm_row.add_theme_constant_override("separation", 3)
	_comm = UI.shadow_label("", false, UI.C_GOLD)
	_comm_row.add_child(_comm)
	for p in w.ptypes:
		if str(p["effect"]) == "commission":
			_comm_row.add_child(UI.image(str(p["sprite"]), 1))
			_comm_row.tooltip_text = "%s
%s" % [p["name"], p["description"]]
	_comm_row.visible = w.boss_commissions > 0
	add_child(_comm_row)
	var pause := UI.button("II", func(): pause_pressed.emit(), 24, "GhostButton")
	pause.position = Vector2(640 - 28, 10)
	pause.focus_mode = Control.FOCUS_NONE
	pause.tooltip_text = "Pausa (Esc / P / Start)"
	add_child(pause)
	_build = HBoxContainer.new()
	_build.position = Vector2(UI.S2, 24)
	_build.add_theme_constant_override("separation", 2)
	add_child(_build)
	_passive_row = HBoxContainer.new()
	_passive_row.position = Vector2(UI.S2, 44)
	_passive_row.add_theme_constant_override("separation", 2)
	add_child(_passive_row)
	# efectos con duración: un icono y los segundos que quedan, solo mientras duran
	var fx := VBoxContainer.new()
	fx.position = Vector2(640 - 64, 26)
	fx.add_theme_constant_override("separation", 2)
	add_child(fx)
	# (uno por efecto en reflexión y aforamiento; uno por objeto en los "buff" y el cordón)
	var seen := {}
	for p in w.ptypes:
		var eff := str(p["effect"])
		if not eff in ["freeze", "invuln", "buff", "repel"] or (eff in ["freeze", "invuln"] and seen.has(eff)):
			continue
		seen[eff] = true
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(56, 0)
		row.alignment = BoxContainer.ALIGNMENT_END
		row.add_theme_constant_override("separation", 3)
		var l := UI.shadow_label("", false, UI.C_GOLD if eff == "invuln" else (UI.C_BLOCK if eff == "freeze" else UI.C_BUFF))
		row.add_child(l)
		row.add_child(UI.image(str(p["sprite"]), 1))
		row.tooltip_text = "%s
%s" % [p["name"], p["description"]]
		row.visible = false
		fx.add_child(row)
		_effects.append([str(p["id"]), row, l])
	_announce = UI.shadow_label("", true, UI.C_GOLD)
	_announce.position = Vector2(0, 72)
	_announce.size = Vector2(640, 24)
	_announce.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_announce.modulate.a = 0.0
	add_child(_announce)
	_hint = UI.shadow_label("Muévete con WASD, flechas, mando o arrastrando el dedo. Tus armas disparan solas. Esc: pausa.", false, UI.C_DIM)
	_hint.position = Vector2(0, 336)
	_hint.size = Vector2(640, 12)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_hint)
	return self


func announce(text: String) -> void:
	_announce.text = text
	_announce_t = 3.0


func _process(delta: float) -> void:
	if w == null:
		return
	_xp_fill.size.x = 638.0 * clampf(w.xp / float(maxi(1, w.xp_next)), 0.0, 1.0)
	_set_text(_lvl, "Nv %d" % w.level)
	var t := int(w.time)
	_set_text(_clock, "%02d:%02d" % [t / 60, t % 60])
	_set_text(_kills, "Bajas %d · Votos %d" % [w.kills, w.votes])
	if _announce_t > 0.0:
		_announce_t -= delta
		_announce.modulate.a = clampf(_announce_t, 0.0, 1.0)
	_hint.modulate.a = clampf(8.0 - w.time, 0.0, 1.0)
	if w.commissions != _comm_n:
		if _comm_n >= 0:
			_comm_t = 1.2
		_comm_n = w.commissions
		_comm.text = "Comisiones %d" % w.commissions
	if _comm_t > 0.0:
		_comm_t -= delta
		# parpadeo al cobrar una comisión
		_comm.modulate = Color(1.6, 1.6, 1.6) if _comm_t > 0.0 and int(_comm_t * 8.0) % 2 == 0 else Color.WHITE
	for e in _effects:
		var t_left: float = w.pickup_time_left(e[0])
		e[1].visible = t_left > 0.0
		if t_left > 0.0:
			_set_text(e[2], "%d s" % int(ceil(t_left)))
	var sig := str(w.weapons.map(func(x): return "%s%d" % [x.id, x.level])) + str(w.passives)
	if sig != _build_sig:
		_build_sig = sig
		_rebuild_build()


func _set_text(l: Label, text: String) -> void:
	if l.text != text:
		l.text = text


func _rebuild_build() -> void:
	for c in _build.get_children() + _passive_row.get_children():
		c.queue_free()
	for wp in w.weapons:
		_build.add_child(_slot(str(wp.def.get("icon", "")), wp.level, wp.max_level(), str(wp.def["name"]), str(wp.def["description"])))
	for pid in w.passives:
		var d: Dictionary = w.db.passives[pid]
		_passive_row.add_child(_slot(str(d["icon"]), int(w.passives[pid]), int(d["max_level"]), str(d["name"]), str(d["description"])))


func _slot(icon: String, lv: int, max_lv: int, title: String, body: String) -> Control:
	var p := TipBox.new()
	p.add_theme_stylebox_override("panel", UI.box(Color(UI.C_BG, 0.85), UI.C_GOLD if lv >= max_lv else UI.C_BORDER, 1, 1))
	p.add_part(UI.image(icon, 1))
	var l := UI.label(str(lv) if lv < max_lv else "M", false, UI.C_GOLD if lv >= max_lv else UI.C_TEXT)
	p.add_part(l)
	p.set_tip(title, "%s\nNivel %d de %d." % [body, lv, max_lv])
	p.tooltip_text = "·"
	return p
