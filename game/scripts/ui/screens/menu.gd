extends Control
## Menú principal. Composición asimétrica: título y botones a la izquierda,
## a la derecha, en papel, las notas de parche y el aviso de "ficción". Abre la
## guía de fusiones, las opciones y Contribuir como ventanas encima.

var _shop: Button
var _cloud: Button


func _cloud_text() -> void:
	var st: int = CloudSave.status
	_cloud.text = "Nube: " + ("guardado" if st == CloudSave.Status.OK else "sincronizando…" if st == CloudSave.Status.SYNCING
		else "sin conexión" if st == CloudSave.Status.OFFLINE else "error" if st == CloudSave.Status.ERROR else "sin vincular")
	_cloud.add_theme_color_override("font_color", UI.C_GREEN if st == CloudSave.Status.OK else UI.C_GOLD if st == CloudSave.Status.OFFLINE
		else UI.C_RED if st == CloudSave.Status.ERROR else UI.C_DIM)
	_cloud.tooltip_text = CloudSave.status_text()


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
	col.add_child(UI.button("Clasificación", func(): Session.goto(Session.SCENE_LEADERBOARD), 180))
	var guide := FusionGuide.new()
	var options := OptionsPanel.new()
	var cloud := CloudPanel.new()
	var contribute := ContributePanel.new()
	options.cloud = cloud
	# logros y guía comparten fila (no caben más botones sobre la ayuda)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UI.S1)
	row.add_child(UI.button("Logros", func(): Session.goto(Session.SCENE_ACHIEVEMENTS), 64))
	row.add_child(UI.button("Guía de fusiones", func(): guide.open(), 112))
	col.add_child(row)
	# opciones y contribuir, también en una fila
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", UI.S1)
	var desktop := OS.get_name() != "Web"
	row2.add_child(UI.button("Opciones", func(): options.open(), 66 if desktop else 88))
	row2.add_child(UI.button("Contribuir", func(): contribute.open(), 66 if desktop else 88))
	# «Salir» (solo escritorio) comparte fila: no cabe otra sobre la ayuda
	if desktop:
		row2.add_child(UI.button("Salir", func(): get_tree().quit(), 40, "GhostButton"))
	col.add_child(row2)
	first.grab_focus()

	# notas de parche (con la nota de la redacción debajo): flecha derecha
	# desde cualquier botón para leerlas con teclado o mando
	var note := ChangelogPanel.new(316, 150)
	note.position = Vector2(300, 180)
	add_child(note)
	for b in col.get_children():
		if b is HBoxContainer:
			var r: Control = b.get_child(-1)
			r.focus_neighbor_right = r.get_path_to(note.scroll)
		else:
			b.focus_neighbor_right = b.get_path_to(note.scroll)
	note.scroll.focus_neighbor_left = note.scroll.get_path_to(first)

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
	add_child(cloud)
	add_child(contribute)
	# indicador discreto del guardado en la nube (arriba a la derecha; abre el panel)
	if CloudSave.enabled:
		_cloud = UI.button("", func(): cloud.open(), 0, "GhostButton")
		_cloud.position = Vector2(640 - UI.S4 - UI.S2 - 180, UI.S2)
		_cloud.custom_minimum_size = Vector2(180, 18)
		_cloud.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_cloud_text()
		CloudSave.status_changed.connect(_cloud_text)
		add_child(_cloud)
		move_child(_cloud, guide.get_index())  # debajo de las ventanas
		# al volver de Google, se enseña el resultado en el panel de la nube
		var show_login := func():
			if CloudSave.login_result != "":
				cloud.open()
		CloudSave.account_changed.connect(show_login)
		tree_exiting.connect(func(): CloudSave.account_changed.disconnect(show_login))
		show_login.call_deferred()
