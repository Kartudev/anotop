extends Node
## Pantalla de juego: monta el mundo (simulación + dibujo + cámara) y la capa de
## UI (marcador, subida de nivel, pausa, joystick táctil) y gestiona la pausa,
## las subidas de nivel y el final de la partida.

var world: World
var view: WorldView
var cam: Camera2D
var hud: Hud
var level_panel: LevelUpPanel
var pause_panel: PausePanel
var _ending := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var db: GameData = Database.data
	if Session.character_id == "" or not db.characters.has(Session.character_id):
		Session.choose(str(db.character_list()[0]["id"]))
	if not db.stages.has(Session.stage_id):
		Session.choose(Session.character_id)
	world = World.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	world.setup(db, Session.character_id, Session.stage_id)
	world.god = Session.dev_god
	if Session.dev_start_time > 0.0:
		world.skip_to(Session.dev_start_time)
	if Session.dev_weapons != "":
		world.weapons.clear()
	for spec in Session.dev_weapons.split(",", false):
		var kv := spec.split(":")
		if db.weapons.has(kv[0]):
			for i in (int(kv[1]) if kv.size() > 1 else 1):
				world.add_weapon(kv[0])
	for spec in Session.dev_passives.split(",", false):
		var kv := spec.split(":")
		if db.passives.has(kv[0]):
			for i in (int(kv[1]) if kv.size() > 1 else 1):
				world.add_passive(kv[0])
	add_child(world)
	view = WorldView.new()
	world.add_child(view)
	view.setup(world)
	cam = Camera2D.new()
	world.add_child(cam)
	cam.make_current()

	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var joy := TouchJoystick.new()
	layer.add_child(joy)
	hud = Hud.new().setup(world)
	layer.add_child(hud)
	level_panel = LevelUpPanel.new()
	layer.add_child(level_panel)
	pause_panel = PausePanel.new().setup(world)
	layer.add_child(pause_panel)

	# los Control bajo un CanvasLayer no heredan el tema de la ventana
	for c: Control in [joy, hud, level_panel, pause_panel]:
		c.theme = UI.theme
	hud.pause_pressed.connect(_toggle_pause)
	pause_panel.resume.connect(_toggle_pause)
	pause_panel.quit.connect(func(): _finish(0.0))
	level_panel.chosen.connect(_on_chosen)
	world.leveled_up.connect(func(): _open_level_up.call_deferred())
	world.died.connect(func(): _finish(1.0))
	world.won.connect(func(): _finish(1.0))
	world.announced.connect(hud.announce)
	var st: Dictionary = world.stage
	hud.announce("%s · %s" % [st.get("subtitle", ""), st.get("name", "")])


func _process(_delta: float) -> void:
	cam.position = world.ppos.round()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not level_panel.visible and not _ending:
		_toggle_pause()
		get_viewport().set_input_as_handled()


func _toggle_pause() -> void:
	if level_panel.visible or _ending:
		return
	if pause_panel.visible:
		pause_panel.hide()
		hud.show()
		get_tree().paused = false
	else:
		get_tree().paused = true
		hud.hide()
		pause_panel.open()


func _open_level_up() -> void:
	if world.pending_levels <= 0 or level_panel.visible or world.over:
		return
	var choices := world.build_choices()
	if Session.dev_autopick:
		world.apply_choice(choices[0])
		_open_level_up.call_deferred()
		return
	pause_panel.hide()
	get_tree().paused = true
	level_panel.open(world.level - world.pending_levels + 1, choices)


func _on_chosen(choice: Dictionary) -> void:
	world.apply_choice(choice)
	if world.pending_levels > 0:
		level_panel.open(world.level - world.pending_levels + 1, world.build_choices())
	else:
		get_tree().paused = false


## Fin de la partida (muerte, victoria o abandono): guarda el resultado y pasa
## a la pantalla final tras una pausa breve para ver qué ha pasado.
func _finish(delay: float) -> void:
	if _ending:
		return
	_ending = true
	world.over = true
	Session.last_result = world.result()
	Session.last_result["abandoned"] = delay == 0.0 and not world.victory and world.hp > 0.0
	get_tree().paused = false
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	Session.goto(Session.SCENE_GAME_OVER)
