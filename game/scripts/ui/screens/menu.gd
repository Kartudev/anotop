extends Control
## Menú principal.


func _ready() -> void:
	add_child(UI.background("res://assets/backgrounds/menu.png", 0.15))
	var logo := UI.image("res://assets/ui/title.png", 2)
	logo.position = Vector2(320 - logo.size.x / 2, 18)
	add_child(logo)
	var sub := UI.shadow_label("Un roguelike de cartas sobre una política muy, muy ficticia", false, UI.C_TEXT)
	sub.position = Vector2(0, 132)
	sub.size = Vector2(640, 12)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(sub)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.position = Vector2(250, 190)
	col.size = Vector2(140, 0)
	add_child(col)
	if Run.active:
		col.add_child(UI.button("Continuar campaña", func(): Run.goto(Run.SCENE_MAP), 140))
	col.add_child(UI.button("Nueva partida", func(): Run.goto(Run.SCENE_SELECT), 140))
	if OS.get_name() != "Web":
		col.add_child(UI.button("Salir", func(): get_tree().quit(), 140))

	var foot := UI.shadow_label("Todos los personajes son ficticios. Cualquier parecido es pura casualidad (o no).", false, UI.C_DIM)
	foot.position = Vector2(0, 344)
	foot.size = Vector2(640, 12)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(foot)
	var db: GameData = Database.data
	if not db.errors.is_empty():
		var err := UI.label("Errores de datos: %d (ver consola)" % db.errors.size(), false, UI.C_RED)
		err.position = Vector2(6, 4)
		add_child(err)
