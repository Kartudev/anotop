extends Control
## Pantalla de combate (UI construida por codigo, sin arte final).

const PLAYER_PATH := "res://data/player.tres"
const ENEMY_PATHS: Array[String] = [
	"res://data/enemies/tertuliano.tres",
	"res://data/enemies/baron_de_los_pactos.tres",
]
const COLOR_ATTACK := Color(0.62, 0.2, 0.2)
const COLOR_SKILL := Color(0.2, 0.4, 0.62)
const COLOR_BG := Color(0.1, 0.1, 0.14)

var combat: Combat
var player_data: PlayerData
var enemy_index := 0
var log_lines: Array[String] = []

var enemy_name_label: Label
var enemy_sub_label: Label
var enemy_art: Panel
var enemy_initial: Label
var enemy_hp_bar: ProgressBar
var enemy_hp_label: Label
var enemy_status_label: Label
var intent_label: Label
var piles_label: Label
var log_label: Label
var player_hp_bar: ProgressBar
var player_hp_label: Label
var block_label: Label
var energy_label: Label
var end_turn_button: Button
var hand_box: HBoxContainer
var overlay: PanelContainer
var overlay_title: Label
var overlay_button: Button


func _ready() -> void:
	player_data = load(PLAYER_PATH)
	_build_ui()
	_new_fight(-1)


func _new_fight(keep_hp: int) -> void:
	log_lines.clear()
	overlay.hide()
	combat = Combat.new()
	combat.changed.connect(_refresh)
	combat.message.connect(_on_message)
	combat.finished.connect(_on_finished)
	var enemy: EnemyData = load(ENEMY_PATHS[enemy_index % ENEMY_PATHS.size()])
	combat.start(player_data, enemy, keep_hp)
	_setup_enemy_art(enemy)
	_refresh()


func _on_message(text: String) -> void:
	log_lines.append(text)
	if log_lines.size() > 3:
		log_lines.pop_front()
	log_label.text = "\n".join(log_lines)


func _on_finished(victory: bool) -> void:
	overlay.show()
	if victory:
		overlay_title.text = "¡Victoria!\n%s se queda sin escaño." % combat.enemy_data.display_name
		overlay_button.text = "Siguiente rival"
	else:
		overlay_title.text = "Derrota.\nTe filtran un audio y se acabó la carrera."
		overlay_button.text = "Volver a empezar"


func _on_overlay_pressed() -> void:
	if combat.victory:
		enemy_index += 1
		_new_fight(combat.hp)
	else:
		enemy_index = 0
		_new_fight(-1)


func _setup_enemy_art(e: EnemyData) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = e.color
	sb.set_corner_radius_all(24)
	sb.set_border_width_all(4)
	sb.border_color = e.color.lightened(0.4)
	enemy_art.add_theme_stylebox_override("panel", sb)
	enemy_initial.text = e.display_name.substr(e.display_name.find(" ") + 1, 1).to_upper()
	enemy_name_label.text = e.display_name
	enemy_sub_label.text = e.subtitle
	enemy_hp_bar.max_value = e.max_hp


func _refresh() -> void:
	var c := combat
	enemy_hp_bar.value = c.enemy_hp
	enemy_hp_label.text = "PV %d / %d" % [c.enemy_hp, c.enemy_data.max_hp]
	var status: Array[String] = []
	if c.enemy_block > 0:
		status.append("Bloque %d" % c.enemy_block)
	if c.enemy_vulnerable > 0:
		status.append("Vulnerable %d" % c.enemy_vulnerable)
	if c.enemy_strength > 0:
		status.append("Fuerza %d" % c.enemy_strength)
	enemy_status_label.text = "  ".join(status)
	intent_label.text = "Intención: " + c.intent_text()
	piles_label.text = "Mazo %d  |  Descarte %d  |  Agotadas %d  |  Turno %d  |  Rival %d/%d" % [
		c.draw_pile.size(), c.discard_pile.size(), c.exhaust_pile.size(), c.turn,
		(enemy_index % ENEMY_PATHS.size()) + 1, ENEMY_PATHS.size()]
	player_hp_bar.max_value = c.player_data.max_hp
	player_hp_bar.value = c.hp
	player_hp_label.text = "PV %d / %d" % [c.hp, c.player_data.max_hp]
	block_label.text = "Bloque: %d" % c.block
	energy_label.text = "Energía: %d / %d" % [c.energy, c.player_data.energy_per_turn]
	end_turn_button.disabled = c.over or not c.player_turn
	_rebuild_hand()


func _rebuild_hand() -> void:
	for ch in hand_box.get_children():
		ch.queue_free()
		hand_box.remove_child(ch)
	for i in combat.hand.size():
		hand_box.add_child(_make_card_button(i, combat.hand[i]))


func _make_card_button(index: int, card: CardData) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(150, 210)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.text = "%s\n[Coste %d]\n\n%s" % [card.display_name, card.cost, card.description]
	b.add_theme_font_size_override("font_size", 14)
	var base := COLOR_ATTACK if card.type == CardData.Type.ATTACK else COLOR_SKILL
	b.add_theme_stylebox_override("normal", _card_style(base))
	b.add_theme_stylebox_override("hover", _card_style(base.lightened(0.2)))
	b.add_theme_stylebox_override("pressed", _card_style(base.darkened(0.2)))
	b.add_theme_stylebox_override("disabled", _card_style(base.darkened(0.55)))
	b.add_theme_stylebox_override("focus", _card_style(base.lightened(0.2)))
	b.disabled = not combat.can_play(index)
	b.pressed.connect(func(): combat.play_card(index))
	return b


func _card_style(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(3)
	sb.border_color = color.lightened(0.45)
	sb.set_content_margin_all(8)
	return sb


func _label(text := "", size := 18) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	return l


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = COLOR_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)

	# Barra superior
	var top := HBoxContainer.new()
	root.add_child(top)
	top.add_child(_label("ANOTOP", 22))
	piles_label = _label("", 14)
	piles_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	piles_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(piles_label)

	# Zona enemigo
	var enemy_zone := VBoxContainer.new()
	enemy_zone.size_flags_vertical = Control.SIZE_EXPAND_FILL
	enemy_zone.alignment = BoxContainer.ALIGNMENT_CENTER
	enemy_zone.add_theme_constant_override("separation", 4)
	root.add_child(enemy_zone)
	intent_label = _label("", 20)
	intent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intent_label.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	enemy_zone.add_child(intent_label)
	enemy_art = Panel.new()
	enemy_art.custom_minimum_size = Vector2(150, 110)
	enemy_art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	enemy_zone.add_child(enemy_art)
	enemy_initial = _label("", 56)
	enemy_initial.set_anchors_preset(Control.PRESET_FULL_RECT)
	enemy_initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	enemy_initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	enemy_art.add_child(enemy_initial)
	enemy_name_label = _label("", 22)
	enemy_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	enemy_zone.add_child(enemy_name_label)
	enemy_sub_label = _label("", 14)
	enemy_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	enemy_sub_label.modulate = Color(1, 1, 1, 0.65)
	enemy_zone.add_child(enemy_sub_label)
	enemy_hp_bar = ProgressBar.new()
	enemy_hp_bar.custom_minimum_size = Vector2(260, 18)
	enemy_hp_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	enemy_hp_bar.show_percentage = false
	enemy_zone.add_child(enemy_hp_bar)
	enemy_hp_label = _label("", 14)
	enemy_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	enemy_zone.add_child(enemy_hp_label)
	enemy_status_label = _label("", 14)
	enemy_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	enemy_zone.add_child(enemy_status_label)

	# Registro
	log_label = _label("", 14)
	log_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	log_label.custom_minimum_size = Vector2(0, 60)
	log_label.modulate = Color(1, 1, 1, 0.8)
	root.add_child(log_label)

	# Estado del jugador
	var status := HBoxContainer.new()
	status.add_theme_constant_override("separation", 20)
	status.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(status)
	player_hp_bar = ProgressBar.new()
	player_hp_bar.custom_minimum_size = Vector2(200, 18)
	player_hp_bar.show_percentage = false
	player_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status.add_child(player_hp_bar)
	player_hp_label = _label("", 18)
	status.add_child(player_hp_label)
	block_label = _label("", 18)
	status.add_child(block_label)
	energy_label = _label("", 18)
	status.add_child(energy_label)
	end_turn_button = Button.new()
	end_turn_button.text = "Fin de turno"
	end_turn_button.custom_minimum_size = Vector2(150, 44)
	end_turn_button.pressed.connect(func(): combat.end_turn())
	status.add_child(end_turn_button)

	# Mano
	hand_box = HBoxContainer.new()
	hand_box.alignment = BoxContainer.ALIGNMENT_CENTER
	hand_box.add_theme_constant_override("separation", 8)
	hand_box.custom_minimum_size = Vector2(0, 220)
	root.add_child(hand_box)

	# Pantalla de fin de combate
	overlay = PanelContainer.new()
	overlay.set_anchors_preset(Control.PRESET_CENTER)
	overlay.grow_horizontal = Control.GROW_DIRECTION_BOTH
	overlay.grow_vertical = Control.GROW_DIRECTION_BOTH
	overlay.hide()
	add_child(overlay)
	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", 16)
	overlay.add_child(ov)
	overlay_title = _label("", 28)
	overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov.add_child(overlay_title)
	overlay_button = Button.new()
	overlay_button.custom_minimum_size = Vector2(220, 52)
	overlay_button.pressed.connect(_on_overlay_pressed)
	ov.add_child(overlay_button)
