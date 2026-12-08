extends Node
## Pantalla de juego: monta el mundo (simulación + dibujo + cámara) y la capa de
## UI (marcador, subida de nivel, escrutinio de urnas, pausa con opciones y guía,
## joystick táctil, ficha de lo que hay en el suelo) y
## gestiona la pausa, las ventanas que paran el juego (urnas antes que niveles)
## y el final de la partida. También pone el sonido: la música de la fase (o la
## del jefe mientras haya uno vivo) y los efectos que apunta el mundo.

var world: World
var view: WorldView
var cam: Camera2D
var hud: Hud
var level_panel: LevelUpPanel
var pause_panel: PausePanel
var chest_panel: ChestPanel
var _ending := false
var _vote_chain := 0  # papeletas seguidas: cada una suena un poco más aguda
var _vote_t := 0.0
var _ach_t := 0.0  # cada segundo se miran los logros en vivo


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var db: GameData = Database.data
	if Session.character_id == "" or not db.characters.has(Session.character_id):
		Session.choose(str(db.character_list()[0]["id"]))
	if not db.stages.has(Session.stage_id):
		Session.choose(Session.character_id)
	world = World.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	world.low_end = world.low_end or Session.dev_low_end
	# se empieza eligiendo arma (salvo con armas de desarrollo: ya vienen dadas)
	world.choose_start = Session.dev_weapons == ""
	world.setup(db, Session.character_id, Session.stage_id, -1, Meta.levels, Meta.run_modes())
	world.god = Session.dev_god
	# logros: el limit break solo para las armas con su logro especial
	Meta.begin_run()
	world.restrict_limit(Meta.mastered_weapons())
	Meta.achieved.connect(_on_achieved)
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
	var drops := Session.dev_drops.split(",", false)
	for i in drops.size():
		world.drop_pickup(drops[i], world.ppos + Vector2.RIGHT.rotated(TAU * i / drops.size()) * 90.0)
	add_child(world)
	_start_ranked()
	view = WorldView.new()
	world.add_child(view)
	view.setup(world)
	cam = Camera2D.new()
	world.add_child(cam)
	cam.make_current()
	# el lienzo puede ser mayor que 640x360 (PixelScale): aparición y reciclado
	# de enemigos se alejan lo justo para seguir fuera de la pantalla
	get_viewport().size_changed.connect(_fit_view)
	_fit_view()

	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var joy := TouchJoystick.new()
	layer.add_child(joy)
	hud = Hud.new().setup(world)
	layer.add_child(hud)
	level_panel = LevelUpPanel.new()
	level_panel.w = world
	layer.add_child(level_panel)
	chest_panel = ChestPanel.new()
	chest_panel.w = world
	layer.add_child(chest_panel)
	pause_panel = PausePanel.new().setup(world)
	layer.add_child(pause_panel)
	var perf := PerfOverlay.new().setup(world, view, Session.dev_perf)
	layer.add_child(perf)
	var inspector := GroundInspector.new().setup(world)
	layer.add_child(inspector)
	layer.move_child(inspector, hud.get_index() + 1)

	# los Control bajo un CanvasLayer no heredan el tema de la ventana
	for c: Control in [joy, hud, level_panel, chest_panel, pause_panel, perf, inspector]:
		c.theme = UI.theme
	hud.pause_pressed.connect(_toggle_pause)
	pause_panel.resume.connect(_toggle_pause)
	pause_panel.quit.connect(func(): _finish(0.0))
	level_panel.chosen.connect(_on_chosen)
	level_panel.reroll_requested.connect(_on_reroll)
	world.leveled_up.connect(func(): _next_modal.call_deferred())
	world.chest_opened.connect(func(): _next_modal.call_deferred())
	chest_panel.closed.connect(_next_modal)
	world.died.connect(func():
		Audio.music("")
		Audio.sfx("derrota")
		_finish(1.0))
	world.won.connect(func():
		Audio.music("")
		_finish(1.0))
	world.announced.connect(hud.announce)
	# trazas en la consola (también en el navegador) para seguir la meta-progresión
	world.announced.connect(func(t): print("[anuncio] %s (jefes tumbados: %d)" % [t, world.boss_kills]))
	world.picked.connect(func(id):
		if str(world.ptypes[int(world.ptype_kind[id]) - 1]["effect"]) == "commission":
			print("[meta] comisión cobrada: %d en la partida" % world.commissions))
	world.announced.connect(func(_t): Audio.sfx("anuncio"))
	Audio.stage_music(str(world.stage.get("id", "")))
	# el aviso del mapa sale al empezar a jugar (tras elegir arma, si toca)
	if world.start_options.is_empty():
		_intro()
	else:
		_open_start.call_deferred()
	for i in Session.dev_levels:
		world.add_xp(world.xp_next)


## Partida para la clasificación (si hay identidad y apodo). Con atajos de
## desarrollo no cuenta.
func _start_ranked() -> void:
	var dev := Session.dev_god or Session.dev_autopick or Session.dev_start_time > 0.0 or Session.dev_levels > 0 \
		or Session.dev_weapons != "" or Session.dev_passives != "" or Session.dev_drops != "" or Meta.dev_unlock_all
	if not dev:
		CloudSave.start_run(Session.character_id, Session.stage_id, world.endless, world.limit_break, world.slots_removed)


## Aviso de inicio: mapa y modos activos.
func _intro() -> void:
	var st: Dictionary = world.stage
	hud.announce("%s · %s" % [st.get("subtitle", ""), st.get("name", "")])
	var on := mode_names(world)
	if not on.is_empty():
		hud.announce(" · ".join(on))


## Al empezar: elegir el arma inicial (el juego espera en pausa).
func _open_start() -> void:
	if world.start_options.is_empty():
		return
	if Session.dev_autopick:
		world.pick_start(world.auto_start_id())
		_intro()
		_next_modal()
		return
	get_tree().paused = true
	level_panel.open_start(world.start_options)


## Nombres cortos de los modos de partida activos en `w` (para avisos y fichas).
static func mode_names(w: World) -> Array:
	var out: Array = []
	if w.limit_break:
		out.append(str(w.db.mode("limit_break").get("name", "Limit break")))
	if w.slots_removed > 0:
		out.append("%d %s de arma (+%d %% votos)" % [w.weapon_slots(), "hueco" if w.weapon_slots() == 1 else "huecos", int(round((w.xp_mode_mult() - 1.0) * 100.0))])
	if w.endless:
		out.append(str(w.db.mode("endless").get("name", "Modo ilimitado")))
	return out


func _fit_view() -> void:
	world.set_view(get_viewport().get_visible_rect().size)


func _process(delta: float) -> void:
	cam.position = world.ppos.round()
	_world_sounds(delta)
	_ach_t -= delta
	if _ach_t <= 0.0 and not _ending and not get_tree().paused:
		_ach_t = 1.0
		Meta.check_run(world.result())


## Logro conseguido en partida (el aviso lo pone UI): si es el de un arma, su
## limit break se abre ya.
func _on_achieved(def: Dictionary) -> void:
	if def.has("weapon"):
		world.lb_mastered[str(def["weapon"])] = true


## Gasta los contadores de sonido del mundo: como mucho un efecto de cada tipo
## por fotograma (Audio pone además el tope de copias y el tiempo mínimo).
func _world_sounds(delta: float) -> void:
	var w := world
	if w.snd_hits > 0:
		Audio.sfx("golpe")
	if w.snd_kills > 0:
		Audio.sfx("baja")
	_vote_t -= delta
	if _vote_t <= 0.0:
		_vote_chain = 0
	if w.snd_votes > 0:
		if Audio.sfx("voto", 1.0 + 0.04 * mini(_vote_chain, 14)):
			_vote_chain += 1
		_vote_t = 0.6
	if w.snd_pickups > 0:
		Audio.sfx("objeto")
	if w.snd_hurt > 0:
		Audio.sfx("dano")
	if w.snd_boss > 0:
		Audio.sfx("jefe")
	w.snd_hits = 0
	w.snd_kills = 0
	w.snd_votes = 0
	w.snd_pickups = 0
	w.snd_hurt = 0
	w.snd_boss = 0
	if not _ending and not w.over:
		if w.bosses_alive > 0:
			Audio.boss_music()
		else:
			Audio.stage_music(str(w.stage.get("id", "")))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not _modal_open() and not _ending:
		_toggle_pause()
		get_viewport().set_input_as_handled()


func _modal_open() -> bool:
	return level_panel.visible or chest_panel.visible


func _toggle_pause() -> void:
	if _modal_open() or _ending:
		return
	if pause_panel.visible:
		if pause_panel.has_overlay():
			return
		pause_panel.hide()
		hud.show()
		get_tree().paused = false
	else:
		get_tree().paused = true
		hud.hide()
		pause_panel.open()


## Abre lo siguiente que esté pendiente (urnas y luego subidas de nivel) o
## reanuda el juego si no queda nada.
func _next_modal() -> void:
	Settings.discover_from(world.weapons.map(func(x): return x.def))
	if _modal_open() or world.over or _ending:
		return
	if not world.start_options.is_empty():
		_open_start()
	elif world.pending_chests > 0:
		_open_chest()
	elif world.pending_levels > 0:
		_open_level_up()
	elif not pause_panel.visible:
		get_tree().paused = false


func _open_chest() -> void:
	var res := world.open_chest()
	Audio.sfx("urna")
	if Session.dev_autopick:
		_next_modal.call_deferred()
		return
	pause_panel.hide()
	get_tree().paused = true
	chest_panel.open(res)


func _open_level_up() -> void:
	var choices := world.build_choices()
	Audio.sfx("nivel")
	if Session.dev_autopick:
		world.apply_choice(choices[0])
		_next_modal.call_deferred()
		return
	pause_panel.hide()
	get_tree().paused = true
	level_panel.open(world.level - world.pending_levels + 1, choices)


func _on_chosen(choice: Dictionary) -> void:
	Audio.sfx("ui_elegir")
	if not world.start_options.is_empty():
		world.pick_start(str(choice["id"]))
		_intro()
		_next_modal()
		return
	world.apply_choice(choice)
	if world.pending_levels > 0:
		level_panel.open(world.level - world.pending_levels + 1, world.build_choices())
	else:
		_next_modal()


## «Re-roll» en la subida de nivel o en el arma inicial: gasta uno y sortea otra vez.
func _on_reroll() -> void:
	if not world.start_options.is_empty():
		if world.rerolls <= 0:
			return
		level_panel.reroll(world.reroll_start())
	else:
		if not world.can_reroll(level_panel.current_choices()):
			return
		level_panel.reroll(world.reroll_choices(level_panel.current_choices()))
	Audio.sfx("reroll")


## Fin de la partida (muerte, victoria o abandono): guarda el resultado y pasa
## a la pantalla final tras una pausa breve para ver qué ha pasado.
func _finish(delay: float) -> void:
	if _ending:
		return
	_ending = true
	world.over = true
	Settings.discover_from(world.weapons.map(func(x): return x.def))
	Session.last_result = world.result()
	Session.last_result["abandoned"] = delay == 0.0 and not world.victory and world.hp > 0.0
	# comisiones y victoria a la meta-progresión (también si pierdes o abandonas)
	Session.last_result["unlocked"] = Meta.record_run(Session.last_result)
	Session.last_result["modes_unlocked"] = Meta.last_modes_opened.duplicate()
	Session.last_result["achievements"] = Meta.run_achieved.duplicate()
	Session.last_result["commissions_total"] = Meta.commissions
	CloudSave.finish_run(world.time, world.kills)
	print("[meta] fin de partida en %s: victoria=%s, +%d comisiones (cartera %d), desbloqueados %s" % [world.stage["id"],
		world.victory, world.commissions, Meta.commissions, str(Session.last_result["unlocked"])])
	get_tree().paused = false
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	Session.goto(Session.SCENE_GAME_OVER)
