extends Control
## Menú principal. Composición asimétrica: título y botones a la izquierda,
## el aviso de "ficción" como nota de prensa sobre papel a la derecha.


func _ready() -> void:
	add_child(UI.background("res://assets/backgrounds/menu.png", 0.0))
	var logo := UI.image("res://assets/ui/title.png", 2)
	logo.position = Vector2(UI.S4 + UI.S2, UI.S3)
	add_child(logo)

	# franja inferior con filete rojo-gualda (guiño al logo)
	add_child(UI.rect(Vector2(0, 164), Vector2(640, 196), Color(UI.C_BG, 0.96)))
	add_child(UI.rect(Vector2(0, 164), Vector2(640, 2), Color("c8283a")))
	add_child(UI.rect(Vector2(0, 166), Vector2(640, 3), UI.C_GOLD))
	add_child(UI.rect(Vector2(0, 169), Vector2(640, 2), Color("c8283a")))

	var sub := UI.label("Un roguelike de cartas sobre una política muy, muy ficticia", false, UI.C_DIM)
	sub.position = Vector2(UI.S4 + UI.S2, 180)
	add_child(sub)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UI.S2)
	col.position = Vector2(UI.S4 + UI.S2, 204)
	col.custom_minimum_size = Vector2(180, 0)
	add_child(col)
	var first: Button
	if Run.active:
		first = UI.button("Continuar campaña", func(): Run.goto(Run.SCENE_MAP), 180, "PrimaryButton")
		col.add_child(first)
		col.add_child(UI.button("Nueva partida", func(): Run.goto(Run.SCENE_SELECT), 180))
	else:
		first = UI.button("Nueva partida", func(): Run.goto(Run.SCENE_SELECT), 180, "PrimaryButton")
		col.add_child(first)
	if OS.get_name() != "Web":
		col.add_child(UI.button("Salir", func(): get_tree().quit(), 180, "GhostButton"))
	first.grab_focus()

	# nota de prensa
	var note := PanelContainer.new()
	note.theme_type_variation = "PaperPanel"
	note.position = Vector2(300, 204)
	note.custom_minimum_size = Vector2(316, 0)
	add_child(note)
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", UI.S1)
	note.add_child(nv)
	var kick := UI.label("NOTA DE LA REDACCIÓN", false, Color("8a2430"))
	nv.add_child(kick)
	var body := UI.label("Todos los personajes son ficticios. Cualquier parecido con la realidad es pura casualidad (o no).", false, UI.C_INK)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(300, 0)
	nv.add_child(body)

	var help := UI.label("Clic: jugar carta · Clic derecho: cancelar · E: fin de turno", false, UI.C_DIM)
	help.position = Vector2(UI.S4 + UI.S2, 340)
	add_child(help)
	var db: GameData = Database.data
	if not db.errors.is_empty():
		var err := UI.label("Errores de datos: %d (ver consola)" % db.errors.size(), false, UI.C_RED)
		err.position = Vector2(UI.S2, UI.S1)
		add_child(err)
