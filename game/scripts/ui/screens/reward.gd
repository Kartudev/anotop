extends Control
## Recompensa tras ganar: elige 1 de 3 cartas o sáltala.


func _ready() -> void:
	var lv := Run.current_level()
	add_child(UI.background(str(lv.get("background", "res://assets/backgrounds/menu.png")), 0.65))
	var t := UI.shadow_label("¡Victoria! Elige una carta para tu mazo", true, UI.C_GOLD)
	t.position = Vector2(0, 30)
	t.size = Vector2(640, 24)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(t)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	add_child(row)
	var offers := Run.card_rewards(3)
	for d in offers:
		var cv := CardView.new().setup(CardInstance.new(d))
		cv.clicked.connect(func(_v): _pick(d.id))
		row.add_child(cv)
	row.position = Vector2(320 - (offers.size() * 124 - 24) / 2.0, 110)
	var skip := UI.button("Saltar", _skip, 100)
	skip.position = Vector2(270, 290)
	add_child(skip)


func _pick(id: String) -> void:
	Run.add_card(id)
	Run.goto(Run.SCENE_MAP)


func _skip() -> void:
	Run.goto(Run.SCENE_MAP)
