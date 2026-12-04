extends Control
## Menú principal. Composición asimétrica: título y botones a la izquierda,
## el aviso de "ficción" como nota de prensa sobre papel a la derecha. Abre la
## guía de fusiones y las opciones como ventanas encima.

var _shop: Button


## Rótulo de la tienda con las comisiones de la cartera (cambia con los atajos).
func _shop_text() -> void:
	var cur: Dictionary = Database.data.meta.get("currency", {})
	_shop.text = "Tienda de favores (%d %s)" % [Meta.commissions, str(cur.get("name", "Comisiones")).to_lower()]


func _ready() -> void:
	UI.design_frame(self)
	Audio.screen("menu")
	add_child(UI.background("res://assets/backgrounds/menu.png", 0.0))
	var logo := UI.image("res://assets/ui/title.png", 2)
	logo.position = Vector2(UI.S4 + UI.S2, UI.S3)
	add_child(logo)

	# franja inferior con filete rojo-gualda (guiño al logo)
	add_child(UI.bleed(UI.rect(Vector2(0, 164), Vector2(640, 196), Color(UI.C_BG, 0.96)), "x_down"))
	add_child(UI.bleed(UI.rect(Vector2(0, 164), Vector2(640, 2), Color("c8283a")), "x"))
	add_child(UI.bleed(UI.rect(Vector2(0, 166), Vector2(640, 3), UI.C_GOLD), "x"))
	add_child(UI.bleed(UI.rect(Vector2(0, 169), Vector2(640, 2), Color("c8283a")), "x"))

	var sub := UI.label("Un survivors sobre una política muy, muy ficticia", false, UI.C_DIM)
	sub.position = Vector2(UI.S4 + UI.S2, 180)
	add_child(sub)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UI.S1 + 2)
	col.position = Vector2(UI.S4 + UI.S2, 198)
	col.custom_minimum_size = Vector2(180, 0)
	add_child(col)
	var first := UI.button("Jugar", func(): Session.goto(Session.SCENE_MAPS), 180, "PrimaryButton")
	col.add_child(first)
	_shop = UI.button("", func(): Session.goto(Session.SCENE_SHOP), 180)
	_shop_text()
	# método (no lambda): al cerrarse el menú la conexión se suelta sola
	Meta.changed.connect(_shop_text)
	col.add_child(_shop)
	var guide := FusionGuide.new()
	var options := OptionsPanel.new()
	col.add_child(UI.button("Guía de fusiones", func(): guide.open(), 180))
	col.add_child(UI.button("Opciones", func(): options.open(), 180))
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

	UI.enter(col.get_children() + [note], 0.05)
	var help := UI.label("Moverse: WASD, flechas, mando o arrastrar el dedo · Las armas disparan solas · Esc: pausa", false, UI.C_DIM)
	help.position = Vector2(UI.S4 + UI.S2, 340)
	add_child(help)
	var db: GameData = Database.data
	if not db.errors.is_empty():
		var err := UI.label("Errores de datos: %d (ver consola)" % db.errors.size(), false, UI.C_RED)
		err.position = Vector2(UI.S2, UI.S1)
		add_child(err)
	# ventanas encima de todo
	add_child(guide)
	add_child(options)
