class_name World
extends Node2D
## Simulación de una partida survivors (sin UI). Pensada para cientos de enemigos
## en navegador: los enemigos, papeletas y números de daño son arrays empaquetados
## (sin un nodo por entidad), las colisiones son círculos sobre una rejilla de
## celdas centrada en el jugador y todo se dibuja en WorldView con draw_* .
##
## Uso: setup(datos, personaje, fase, semilla) y luego step(dt, dirección) cada
## tick físico (lo hace _physics_process; los tests llaman a step directamente).

signal leveled_up
signal died
signal won
signal announced(text: String)
## Se ha cogido una urna: queda una en pending_chests hasta que se llame a open_chest().
signal chest_opened
## Se ha recogido un objeto del mapa (id de data/pickups).
signal picked(id: String)

const CELL := 32.0
const GRID_W := 40  # 1280 px de ancho
const GRID_H := 30  # 960 px de alto
## Tope por defecto de enemigos activos (la fase puede cambiarlo: scaling.max_enemies).
const MAX_ENEMIES := 600
const DESPAWN_DIST := 700.0
## Con el tope lleno, un enemigo nuevo reutiliza el hueco de uno que esté a más
## de esta distancia (fuera de pantalla y por detrás del anillo de aparición).
const RECYCLE_DIST := 470.0
const SPAWN_MIN := 380.0
const SPAWN_MAX := 440.0
const MAX_NUMBERS := 48
## Vecinos que mira cada enemigo para no amontonarse (la mitad de ellos por tick).
const SEPARATION_CHECKS := 4
## Margen horizontal (px hasta el objetivo) para darse la vuelta: evita que
## parpadee el que está justo encima o debajo del jugador.
const FACE_DEADZONE := 2.0
const GEM_SPEED := 240.0
## Pasado el tope de papeletas, las que estén a más de esto del jugador (fuera de
## la pantalla de 640x360) se reciclan donde cae el enemigo.
const GEM_RECYCLE_DIST := 400.0
## Indignación (estadística "fury"): contundencia que suma cada baja, segundos que
## se mantiene sin tumbar a nadie y lo que se apaga por segundo pasado ese rato.
const FURY_PER_KILL := 0.02
const FURY_HOLD := 3.0
const FURY_DECAY := 0.1
## Querella (estadística "thorns"): cada cuánto devuelve el daño a los que te tocan.
const THORNS_TICK := 0.5
## Media pantalla (640x360) + margen: lo que alcanza la moción de censura.
const SCREEN_HALF := Vector2(330, 190)
## Lo mismo, pero del lienzo real (más grande en 21:9, 4:3 o móvil en vertical:
## ver PixelScale). Lo fija set_view(); por defecto, la pantalla base.
var screen_half := SCREEN_HALF
## Lo que pasa la media diagonal del lienzo real de la base (0 en 640x360): se
## suma a las distancias de aparición y reciclado para que sigan fuera de la
## pantalla.
var view_extra := 0.0
## Zonas en el suelo (charcos, minas, golpes del cielo, anillos), en total.
const MAX_ZONES := 96
const MAX_WRECKS := 48
## Separación entre coches de un tren (en largos de coche) y largo de un coche a escala 1.
const CAR_STEP := 1.06
const CAR_LEN := 36.0
## Tipos de zona y de efecto visual breve.
enum { Z_PUDDLE, Z_MINE, Z_STRIKE, Z_NOVA, Z_TRAIL, Z_TURRET, Z_PET, Z_VORTEX, Z_DECOY, Z_HIVE }
enum { FX_CHAIN, FX_CONE, FX_BOOM, FX_EXPLO, FX_STAR, FX_HIVE, FX_DEBRIS, FX_CONFETTI }
## Chispas de impacto de los disparos ("spark" en el arma): anillo aparte de `fx`
## para que no echen fuera a rayos y explosiones. Solo visual.
const MAX_SPARKS := 48
## Estilos de FX_DEBRIS ("fx" del arma).
const DEBRIS := ["billetes", "tierra", "cascotes", "pancartas"]
## Estelas de agua de las lanchas ("line" + "wake"): tope, un punto cada WAKE_GAP px
## y cada cuánto frenan a los que las pisan.
const MAX_WAKES := 12
const WAKE_GAP := 12.0
const WAKE_TICK := 0.15
## Estrella ("vortex" + "star"): lo que tarda en trazarse (6 trazos) y su giro (rad/s).
const STAR_DRAW := 0.7
const STAR_SPIN := 0.9
const STAR_WIDTH := 7.0
## Voto prestado: cada cuánto embiste el convencido al que toca, cuánto más
## rápido va, a qué distancia de ti busca a quién embestir y entre cuántos.
const CHARM_TICK := 0.5
const CHARM_SPEED := 1.4
const CHARM_SEEK := 170.0
const CHARM_THREATS := 8
## Rivales que puede embestir a la vez un convencido.
const CHARM_HITS := 3
## Yate (line + "chase"): lo que gira persiguiendo (rad/s) y cada cuánto vuelve a
## arrollar al mismo rival mientras persigue.
const CHASE_TURN := 3.2
const CHASE_REHIT := 0.6
## Avisos que flotan en el mapa (p. ej., «Retraso» de los trenes): tope.
const MAX_NOTES := 6

var db: GameData
var rng := RandomNumberGenerator.new()
var character: Dictionary = {}
var stage: Dictionary = {}
var duration := 600.0
var time := 0.0
var over := false
var victory := false
var god := false
var director: WaveDirector

# --- Jugador
var ppos := Vector2.ZERO
var facing := Vector2.RIGHT
var moving := false
var stats: Dictionary = {}
var hp := 100.0
var invuln := 0.0
var hurt_flash := 0.0
var player_radius := 6.0
var level := 1
var xp := 0.0
var xp_next := 5
var pending_levels := 0
## Arma inicial a elegir: con true (antes de setup), la partida no empieza con
## el arma fija del personaje ("start_weapon") sino que deja en start_options
## las opciones de start_choices() hasta que se llame a pick_start().
var choose_start := false
var start_options: Array = []
## Re-rolls que quedan en la partida (progression.rerolls + tienda, ver
## GameData.meta_rerolls) y gastados. Vuelven a sortear las opciones de la
## subida de nivel (reroll_choices) o del arma inicial (reroll_start).
var rerolls := 0
var rerolls_used := 0
var weapons: Array[Weapon] = []
var passives: Dictionary = {}  # id -> nivel
var kills := 0
var votes := 0
var damage_dealt: Dictionary = {}  # id de arma -> daño total
## Bajas por arma (id -> bajas; sin rompibles) para los logros de cada arma.
var kills_by: Dictionary = {}
## Fusiones y ultra fusiones conseguidas en la partida (logros).
var fusions_made := 0
var ultras_made := 0
## Limit break solo para las armas cuyo logro especial ya tiene el jugador:
## con `lb_restricted`, solo las de `lb_mastered` (id -> true) pasan del máximo.
## Sin restricción (tests, bots) todas pueden. Ver Meta.mastered_weapons().
var lb_restricted := false
var lb_mastered: Dictionary = {}
var killer := ""
var crashes := 0  # choques de trenes (estadística y tests)
# --- Efectos de objetos del mapa
var freeze_t := 0.0  # jornada de reflexión: enemigos quietos y sin daño
var shield_t := 0.0  # aforamiento: el jugador no recibe daño
var flash_t := 0.0  # destello de pantalla (moción), solo visual
var pending_chests := 0
## Efectos temporales de objetos sobre una estadística ("effect": "buff"):
## [{"id", "stat", "mult", "add", "t"}]. Coger otro igual renueva el tiempo.
var buffs: Array = []
## Estadísticas ganadas para toda la partida ("effect": "stat"): id -> suma.
var bonus_stats: Dictionary = {}
## Cordón sanitario ("effect": "repel"): segundos que quedan y radio (px).
var repel_t := 0.0
var repel_r := 0.0
## Indignación acumulada ahora (fracción de contundencia extra) y tiempo sin bajas.
var fury_now := 0.0
var _fury_hold := 0.0
## Resurrecciones gastadas (estadística "revival").
var revivals_used := 0
var _thorn_t := 0.0
var _thorns := PackedInt32Array()
var pickups_taken: Dictionary = {}  # id -> veces recogido
## Ganchos de la urna (p. ej., fusiones de armas): cada Callable recibe el
## mundo y devuelve {} o una recompensa ya aplicada ({"type", "id", "name",
## "desc", "icon"}). La primera que devuelva algo va la primera en la urna.
var chest_hooks: Array[Callable] = []
## Ya se ha avisado (y soltado la urna) de que la ultra fusión está lista.
var ultra_announced := false
## Contadores para el sonido: la simulación solo suma (barato, sin señales por
## golpe) y la pantalla de juego los gasta y los pone a 0 cada fotograma.
var snd_hits := 0
var snd_kills := 0
var snd_votes := 0
var snd_pickups := 0
var snd_hurt := 0
var snd_boss := 0
## Jefes vivos ahora mismo (para la música del jefe).
var bosses_alive := 0
## Meta-progresión: compras de la tienda (id de mejora -> compras; ver
## GameData.apply_meta), comisiones recogidas en esta partida, jefes tumbados
## (cada uno sube la dificultad, ver WaveDirector) y comisiones que suelta cada jefe.
var meta_levels: Dictionary = {}
var commissions := 0
var boss_kills := 0
var boss_commissions := 0
## Modos de partida (data/meta.json "modes"; se eligen antes de jugar, Meta.run_modes):
## limit_break = rivales más duros y armas al máximo que siguen mejorando;
## slots_removed = huecos de arma quitados (+xp_per_slot de votos cada uno);
## endless = sin límite de tiempo (pasado `duration` la vida de los rivales se
## dispara y los jefes vuelven). endless_on: ya se ha pasado `duration`.
var limit_break := false
var slots_removed := 0
var endless := false
var endless_on := false
var mode_hp := 1.0
var mode_damage := 1.0
var _pair := 0

# --- Enemigos (estructura de arrays; índices compactos 0..e_count-1)
var etypes: Array[Dictionary] = []
var etype_idx: Dictionary = {}
var e_count := 0
var e_pos := PackedVector2Array()
var e_kb := PackedVector2Array()
var e_hp := PackedFloat32Array()
var e_rad := PackedFloat32Array()
var e_flash := PackedFloat32Array()
var e_type := PackedInt32Array()
var e_uid := PackedInt32Array()
var e_elite := PackedByteArray()
var e_maxhp := PackedFloat32Array()
var type_breakable := PackedByteArray()  # por tipo: 1 si es rompible
# por tipo, copiados de etypes para no leer diccionarios en los bucles calientes
var type_speed := PackedFloat32Array()
var type_damage := PackedFloat32Array()
var type_kb_keep := PackedFloat32Array()  # 1 - knockback_resist
var type_recyclable := PackedByteArray()  # 1 = se puede reciclar (ni jefe ni rompible)
var breakables_alive := 0
## Móvil o equipo modesto: el director usa scaling.max_enemies_mobile.
var low_end := OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
## Tope de enemigos activos (del director) y cuántos se han reciclado.
var max_enemies := MAX_ENEMIES
var recycled := 0
var _recycle := PackedInt32Array()
var _recycle_frame := -1
var _elite_cfg: Dictionary = {}
## Multiplicadores del escalado (WaveDirector), se actualizan cada tick.
var dmg_mult := 1.0
var speed_mult := 1.0
## Ralentizado (0..1) y amordazado (fracción de daño de contacto que se quita),
## cada uno con el instante en que se le pasa.
var e_slow := PackedFloat32Array()
var e_slow_until := PackedFloat32Array()
var e_mute := PackedFloat32Array()
var e_mute_until := PackedFloat32Array()
## Marcas (kind "mark"): segundos hasta detonar (0 = sin marca) y qué arma la puso
## (índice en `weapons`). marks_active = cuántas hay (si 0, no se miran).
var e_mark := PackedFloat32Array()
var e_markw := PackedInt32Array()
var marks_active := 0
var _detonate: Array = []  # [posición, índice de arma] por estallar
## Votos prestados (nearest + "charm"): hasta cuándo va el enemigo de tu lado
## (0 = no) y qué arma lo convenció (índice en `weapons`). Mientras, no te pega:
## embiste a los suyos (ver _update_charmed). charm_until = el último que acaba
## (si ya pasó, no se mira nada).
var e_charm := PackedFloat32Array()
var e_charmw := PackedInt32Array()
## Hacia dónde camina cada enemigo: 1 = a la izquierda (la vista voltea el
## sprite, que mira a la derecha). Sale de hacia dónde quiere ir (jugador,
## señuelo o rival si está convencido), no del empujón de los golpes.
var e_face := PackedByteArray()
var charm_until := 0.0
var _charmed := PackedInt32Array()
var _threats := PackedInt32Array()
var _threats_frame := -1
var _charm_t := 0.0
## Señuelos (kind "decoy") de este tick: posición y radio² de atracción.
var _lures := PackedVector2Array()
var _lure_r2 := PackedFloat32Array()
var _uid := 0
## Lo que tardó el último tick (µs), para el medidor de rendimiento.
var step_us := 0
var _dead_any := false
var _frame := 0

# --- Rejilla (listas enlazadas en arrays, se rehace cada tick)
var _cell_head := PackedInt32Array()
var _cell_next := PackedInt32Array()
var _grid_origin := Vector2.ZERO

# --- Disparos (pocos: objetos reutilizados)
var shots: Array[Shot] = []
var _shot_pool: Array[Shot] = []

# --- Zonas (objetos reutilizados) y efectos visuales breves
var zones: Array[Zone] = []
var trains: Array[Train] = []
var wrecks: Array[Wreck] = []
var wakes: Array[Wake] = []
var _wake_t := 0.0
var _zone_pool: Array[Zone] = []
var fx: Array[Fx] = []
var spark_pos := PackedVector2Array()
var spark_t := PackedFloat32Array()
var spark_col := PackedColorArray()
var _spark_i := 0

# --- Papeletas y objetos del suelo. kind 0 = votos; kind k >= 1 = ptypes[k - 1]
var ptypes: Array[Dictionary] = []
var ptype_kind: Dictionary = {}  # id de objeto -> kind
var g_count := 0
var g_pos := PackedVector2Array()
var g_val := PackedInt32Array()
var g_kind := PackedByteArray()
var g_mag := PackedByteArray()

# --- Avisos breves en el mapa: [{"pos", "text", "t", "t0"}] (como mucho MAX_NOTES)
var notes: Array = []

# --- Números de daño (anillo de MAX_NUMBERS)
var n_pos := PackedVector2Array()
var n_val := PackedInt32Array()
var n_t := PackedFloat32Array()
var _n_next := 0


class Shot:
	var weapon: Weapon
	var pos: Vector2
	var vel: Vector2
	var damage: float
	var pierce: int
	var life: float
	var area: float
	var radius: float
	var kb: float
	var hits := PackedInt32Array()
	var bounces := 0
	var bounce_r := 90.0
	var returns := false
	var split := 0
	var age := 0.0
	var life0 := 1.0
	var speed := 0.0
	var dir0 := Vector2.RIGHT
	## Trenes de frente: el otro de la pareja y el número de pareja (0 = sin pareja).
	var partner: Shot
	var pair := 0
	## Comportamientos extra (ver data/README.md): teledirigido, se divide al
	## golpear, se para y sale, estalla, crece, rebota en los bordes, descarrila.
	var homing := 0.0  # rad/s de giro
	var fork := 0
	var pause := 0.0
	var paused := false
	var explode := 0.0  # radio de la explosión al golpear (px)
	var grow := 0.0
	var walls := false
	var derail := false
	var turned := false
	var area0 := 1.0
	var dmg0 := 1.0
	var target := -1
	var target_uid := -1
	var retarget := 0.0
	var wake: Wake  # la estela que va dejando (lancha con "wake")
	var charm := 0.0  # voto prestado: segundos que convence al que toca
	## Yate (line + "chase"): entra recto `enter` s, persigue `chase_left` s y sale recto.
	var chase := false
	var enter := 0.0
	var chase_left := 0.0
	var rehit := 0.0


## Algo que está en el suelo un rato: charco, mina, golpe del cielo o anillo.
class Zone:
	var weapon: Weapon
	var mode := 0
	var pos := Vector2.ZERO
	var radius := 10.0
	var r_now := 0.0
	var damage := 0.0
	var kb := 0.0
	var life := 1.0
	var life0 := 1.0
	var t := 0.0  # charco: hasta el siguiente daño · mina: armado · golpe: caída
	var tick := 0.4
	var slow := 0.0
	var trigger := 10.0
	var child := 0
	var done := false  # golpe/mina: ya ha estallado (queda el destello)
	var hits := {}
	var fixed := false  # anillo que no sigue al jugador (nova + remote)
	var persist := false  # mina que se rearma en vez de gastarse
	var pull := 0.0  # agujero: px/s de atracción
	var explode := 0.0  # agujero/señuelo: radio del estallido final (0 = no)
	var burst := 4.0  # multiplicador del daño del estallido final
	var target := -1  # aliado: a quién persigue
	var target_uid := -1
	var seed := 0.0
	var vel := Vector2.ZERO
	var star := false  # agujero en forma de estrella (vortex + star)
	var lay := 0.6  # panal: lo que tarda en construirse


## Estela de agua de una lancha: puntos cada WAKE_GAP px con la hora a la que se
## dejaron; cada uno dura `life` s. Frena a lo que la pisa. `open` mientras la
## lancha sigue dejándola.
class Wake:
	var weapon: Weapon
	var pts := PackedVector2Array()
	var born := PackedFloat32Array()
	var dir := Vector2.RIGHT
	var life := 2.5
	var width := 11.0
	var slow := 0.4
	var open := true


## Un tren: locomotora y vagones por una vía (polilínea `path`). Primero caen las
## vías (`lay` s); luego avanza `head` (px desde el inicio de la vía hasta el
## morro de la locomotora). El coche k va `k * CAR_STEP` largos por detrás.
class Train:
	var weapon: Weapon
	var path := PackedVector2Array()
	var cum := PackedFloat32Array()  # distancia acumulada hasta cada vértice
	var total := 0.0
	var head := 0.0
	var speed := 200.0
	var cars := 2
	var car_len := 36.0
	var damage := 10.0
	var scale := 1.0
	var kb := 60.0
	var lay := 0.9  # lo que falta para salir (las vías aún caen)
	var lay0 := 0.9
	var age := 0.0
	var hits := {}  # uid * 16 + coche -> true
	var crashed := false
	var fade := 0.0  # tras descarrilar, lo que les queda a las vías


## Un coche descarrilado: sale despedido, gira, rebota (altura `z`) y estalla.
class Wreck:
	var weapon: Weapon
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var z := 0.0
	var vz := 0.0
	var rot := 0.0
	var spin := 0.0
	var fuse := 1.0
	var loco := false
	var damage := 5.0
	var boom := 30.0
	var radius := 12.0
	var scale := 1.0
	var kb := 60.0
	var hits := {}


class Fx:
	var kind := 0
	var pts := PackedVector2Array()
	var t := 0.0
	var t0 := 0.1


## `meta`: compras de la tienda de mejoras permanentes (id -> compras), del autoload Meta.
func setup(data: GameData, character_id: String, stage_id: String, seed_value := -1, meta := {}, modes := {}) -> void:
	db = data
	meta_levels = meta.duplicate()
	rerolls = db.meta_rerolls(meta_levels)
	limit_break = bool(modes.get("limit_break", false))
	if limit_break:
		var lb := db.mode("limit_break")
		mode_hp = float(lb.get("enemy_hp", 1.0))
		mode_damage = float(lb.get("enemy_damage", 1.0))
	slots_removed = clampi(int(modes.get("slots", 0)), 0, db.max_slots_removed())
	endless = bool(modes.get("endless", false))
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	character = db.characters[character_id]
	stage = db.stages[stage_id]
	duration = float(stage.get("duration", 600))
	boss_commissions = int(stage.get("boss_commissions", 0))
	player_radius = float(db.progression.get("player_radius", 6))
	for id in db.enemies:
		var d: Dictionary = db.enemies[id]
		etype_idx[id] = etypes.size()
		etypes.append({
			"id": id, "def": d, "name": str(d.get("name", id)),
			"hp": float(d["hp"]), "speed": float(d["speed"]), "damage": float(d["damage"]),
			"radius": float(d["radius"]), "xp": int(d["xp"]), "scale": float(d.get("scale", 1)),
			"kb_resist": clampf(float(d.get("knockback_resist", 0)), 0.0, 1.0),
			"breakable": bool(d.get("breakable", false)), "boss": bool(d.get("boss", false)),
			"drops": d.get("drops", {}), "drop_table": d.get("drop_table", []),
		})
		type_breakable.append(1 if d.get("breakable", false) else 0)
		type_speed.append(float(d["speed"]))
		type_damage.append(float(d["damage"]))
		type_kb_keep.append(1.0 - clampf(float(d.get("knockback_resist", 0)), 0.0, 1.0))
		type_recyclable.append(0 if d.get("breakable", false) or d.get("boss", false) else 1)
	_elite_cfg = db.progression.get("elite", {})
	for p in db.pickup_list():
		ptypes.append(p)
		ptype_kind[str(p["id"])] = ptypes.size()
	_cell_head.resize(GRID_W * GRID_H)
	_cell_head.fill(-1)
	n_pos.resize(MAX_NUMBERS)
	n_val.resize(MAX_NUMBERS)
	n_t.resize(MAX_NUMBERS)
	n_t.fill(0.0)
	_recompute_stats()
	hp = float(stats["max_hp"])
	xp_next = db.xp_for_level(1)
	if choose_start:
		start_options = start_choices()
	else:
		add_weapon(str(character["start_weapon"]))
	director = WaveDirector.new(stage, self)
	max_enemies = director.max_enemies()
	# la urna entrega primero la ultra fusión y, si no, una fusión disponible
	chest_hooks.append(func(w):
		var ult: Array = w.ultra_choices()
		if not ult.is_empty():
			w.apply_ultra(str(ult[0]["id"]))
			return ult[0]
		var evo: Array = w.evolution_choices()
		if evo.is_empty():
			return {}
		w.evolve(str(evo[0]["from"]), str(evo[0]["id"]))
		return evo[0])


## Salta al segundo `t` (atajo de desarrollo): no lanza los eventos ya pasados.
func skip_to(t: float) -> void:
	time = t
	director.skip_to(t)


func step(dt: float, move: Vector2) -> void:
	if over:
		return
	time += dt
	_frame += 1
	freeze_t = maxf(0.0, freeze_t - dt)
	shield_t = maxf(0.0, shield_t - dt)
	flash_t = maxf(0.0, flash_t - dt)
	repel_t = maxf(0.0, repel_t - dt)
	_update_buffs(dt)
	_update_player(dt, move)
	dmg_mult = director.damage_mult()
	speed_mult = director.speed_mult()
	director.update(dt)
	for w in weapons:
		w.update(dt, self)
	_update_shots(dt)
	_update_wakes(dt)
	_update_trains(dt)
	_update_wrecks(dt)
	_update_zones(dt)
	_update_fx(dt)
	_update_enemies(dt)
	_detonate_marks()
	_compact_enemies()
	# La rejilla se rehace al final: así las consultas entre ticks (y las del
	# siguiente) ven índices válidos; las posiciones van, como mucho, un tick tarde.
	_rebuild_grid()
	_update_gems(dt)
	for i in MAX_NUMBERS:
		if n_t[i] > 0.0:
			n_t[i] -= dt
			n_pos[i].y -= 18.0 * dt
	if not notes.is_empty():
		for nt in notes:
			nt["t"] -= dt
		notes = notes.filter(func(nt): return nt["t"] > 0.0)
	if hp <= 0.0 and not god and revivals_used < int(stats.get("revival", 0)):
		revive()
	if hp <= 0.0 and not god:
		hp = 0.0
		over = true
		died.emit()
	elif time >= duration and endless:
		# modo ilimitado: el mapa cuenta como ganado, pero se sigue jugando
		if not endless_on:
			endless_on = true
			victory = true
			_sweep_commissions()
			announced.emit(str(db.mode("endless").get("announce", "¡Sin límite de tiempo!")))
	elif time >= duration:
		over = true
		victory = true
		_sweep_commissions()
		won.emit()


func _physics_process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	step(delta, input_vector())
	step_us = Time.get_ticks_usec() - t0


func input_vector() -> Vector2:
	var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if TouchJoystick.vector.length() > 0.05:
		v = TouchJoystick.vector
	return v.limit_length(1.0)


# ---------------------------------------------------------------------------
# Jugador, estadísticas y mejoras
# ---------------------------------------------------------------------------

func _update_player(dt: float, move: Vector2) -> void:
	move = move.limit_length(1.0)
	moving = move.length() > 0.1
	if moving:
		facing = move.normalized()
	ppos += move * float(stats["move_speed"]) * dt
	if float(stats["regen"]) > 0.0:
		heal(float(stats["regen"]) * dt)
	invuln = maxf(0.0, invuln - dt)
	hurt_flash = maxf(0.0, hurt_flash - dt)


func _recompute_stats() -> void:
	stats = db.base_stats(str(character["id"]))
	for pid in passives:
		var per: Dictionary = db.passives[pid].get("per_level", {})
		for k in per:
			stats[k] = float(stats.get(k, 0.0)) + float(per[k]) * int(passives[pid])
	for k in bonus_stats:
		stats[k] = float(stats.get(k, 0.0)) + float(bonus_stats[k])
	# mejoras permanentes de la tienda (+5 % por compra) sobre lo del candidato,
	# su rasgo, sus pasivas y lo ganado en la partida; los buffs temporales, después
	db.apply_meta(stats, meta_levels)
	# huecos de arma quitados: +xp_per_slot de votos por cada uno
	stats["growth"] = float(stats.get("growth", 1.0)) * xp_mode_mult()
	for b in buffs:
		var k := str(b["stat"])
		stats[k] = float(stats.get(k, 0.0)) * float(b["mult"]) + float(b["add"])
	stats["cooldown"] = maxf(0.2, float(stats["cooldown"])) if buffs.is_empty() else maxf(0.1, float(stats["cooldown"]))
	stats["max_hp"] = maxf(1.0, float(stats["max_hp"]))
	stats["luck"] = maxf(0.1, float(stats.get("luck", 1.0)))
	stats["duration"] = maxf(0.1, float(stats.get("duration", 1.0)))


## Contundencia con la que pegan ahora las armas: la de las estadísticas más la
## indignación acumulada (estadística "fury").
func might_now() -> float:
	return float(stats["might"]) * (1.0 + fury_now)


## Temporizadores de los objetos con efecto "buff" y de la indignación.
func _update_buffs(dt: float) -> void:
	if not buffs.is_empty():
		var gone := false
		for b in buffs:
			b["t"] = float(b["t"]) - dt
			gone = gone or float(b["t"]) <= 0.0
		if gone:
			buffs = buffs.filter(func(b): return float(b["t"]) > 0.0)
			_recompute_stats()
			hp = minf(hp, float(stats["max_hp"]))
	if fury_now > 0.0:
		_fury_hold -= dt
		if _fury_hold <= 0.0:
			fury_now = maxf(0.0, fury_now - FURY_DECAY * dt)


## Segundos que le quedan al efecto de un objeto del mapa (0 = no está activo).
func pickup_time_left(id: String) -> float:
	var p: Dictionary = ptypes[int(ptype_kind[id]) - 1] if ptype_kind.has(id) else {}
	match str(p.get("effect", "")):
		"freeze":
			return freeze_t
		"invuln":
			return shield_t
		"repel":
			return repel_t
		"buff":
			for b in buffs:
				if str(b["id"]) == id:
					return float(b["t"])
	return 0.0


## Resurrección (estadística "revival"): te levantas con media vida, un rato
## intocable y apartando de golpe a los que tienes encima.
func revive() -> void:
	revivals_used += 1
	hp = float(stats["max_hp"]) * 0.5
	shield_t = maxf(shield_t, 2.0)
	flash_t = 0.3
	for e in enemies_in_circle(ppos, 90.0):
		if type_breakable[e_type[e]] == 0:
			var away := e_pos[e] - ppos
			var dir := away.normalized() if away.length_squared() > 0.01 else Vector2.RIGHT
			e_pos[e] = ppos + dir * maxf(away.length(), 90.0)
			e_kb[e] += dir * 200.0 * type_kb_keep[e_type[e]]
	announced.emit("¡Cae de pie! Se levanta con media vida")


## Cura `amount` (por la recuperación del jugador) sin pasar de la vida máxima.
func heal(amount: float) -> void:
	hp = minf(float(stats["max_hp"]), hp + amount * float(stats.get("recovery", 1.0)))


func get_weapon(id: String) -> Weapon:
	for w in weapons:
		if w.id == id:
			return w
	return null


func add_weapon(id: String) -> Weapon:
	var w := get_weapon(id)
	if w:
		w.level_up()
		return w
	w = Weapon.new(db.weapons[id])
	weapons.append(w)
	damage_dealt[id] = 0.0
	return w


func add_passive(id: String) -> void:
	var before := float(stats["max_hp"])
	passives[id] = mini(int(passives.get(id, 0)) + 1, db.passive_max_level(id))
	_recompute_stats()
	hp = minf(float(stats["max_hp"]), hp + maxf(0.0, float(stats["max_hp"]) - before))


func add_xp(amount: int) -> void:
	votes += amount
	snd_votes += 1
	xp += amount * float(stats["growth"])
	var gained := 0
	while xp >= xp_next:
		xp -= xp_next
		level += 1
		xp_next = db.xp_for_level(level)
		gained += 1
	if gained > 0:
		pending_levels += gained
		leveled_up.emit()


## Hasta `progression.choices` mejoras distintas al azar: armas nuevas (si queda
## hueco), subir de nivel armas/pasivas que ya tienes o pasivas nuevas. Si no
## queda nada, recompensas de consolación (progression.fallback_rewards).
## Pesos: owned_weight, weapon_weight, common_weight y la afinidad del personaje
## (character.affinity.weapons/passives: sinergias con su estilo de juego).
##
## `avoid` (re-roll): claves (choice_key) de lo ofrecido antes; se sortean
## detrás de todo lo demás, así que solo repiten si no hay bastante nuevo. Las
## fusiones y la ultra no se esquivan: si están disponibles salen siempre.
func build_choices(avoid: Array = []) -> Array:
	var pool: Array = []
	var maxw := weapon_slots()
	var maxp := int(db.progression.get("max_passives", 4))
	var owned_w := float(db.progression.get("owned_weight", 1.0))
	var weap_w := float(db.progression.get("weapon_weight", 1.0))
	var common_w := float(db.progression.get("common_weight", 1.0))
	for id in db.weapons:
		var d: Dictionary = db.weapons[id]
		if d.get("evolved", false) or d.get("ultra", false) or not owns(d):
			continue
		var w := get_weapon(id)
		if w:
			if w.level < w.max_level():
				pool.append({"type": "weapon", "id": id, "level": w.level + 1, "new": false, "name": str(d["name"]),
					"desc": str(d["levels"][w.level - 1].get("desc", "Mejora")), "icon": str(d.get("icon", "")),
					"w": owned_w * weap_w * affinity("weapons", id)})
		elif not has_line(id) and slots_used() < maxw:
			pool.append({"type": "weapon", "id": id, "level": 1, "new": true, "name": str(d["name"]),
				"desc": str(d["description"]), "icon": str(d.get("icon", "")),
				"w": weap_w * (common_w if GameData.is_common(d) else 1.0) * affinity("weapons", id)})
	for id in db.passives:
		var d: Dictionary = db.passives[id]
		var lv := int(passives.get(id, 0))
		if (lv > 0 and lv < db.passive_max_level(id)) or (lv == 0 and passives.size() < maxp):
			pool.append({"type": "passive", "id": id, "level": lv + 1, "new": lv == 0, "name": str(d["name"]),
				"desc": str(d["description"]), "icon": str(d.get("icon", "")),
				"w": (owned_w if lv > 0 else 1.0) * affinity("passives", id)})
	# limit break: las armas al máximo pesan como una mejora más, repartida entre sus opciones
	for wp in weapons:
		var lcs := limit_choices(wp)
		for c in lcs:
			c["w"] = owned_w * weap_w * affinity("weapons", wp.id) / lcs.size()
			pool.append(c)
	# sorteo con pesos (lo que ya tienes sale más): clave u^(1/peso), de mayor a menor
	for c in pool:
		c["k"] = pow(rng.randf(), 1.0 / maxf(0.01, float(c["w"])))
		if not avoid.is_empty() and choice_key(c) in avoid:
			c["k"] = float(c["k"]) - 2.0  # re-roll: lo de antes, al final
	pool.sort_custom(func(a, b): return a["k"] > b["k"])
	for c in pool:
		c.erase("k")
		c.erase("w")
	var n := int(db.progression.get("choices", 3))
	# la ultra fusión y las fusiones disponibles van siempre primero
	var out: Array = ultra_choices()
	out.append_array(evolution_choices())
	out = out.slice(0, n)
	out.append_array(pool.slice(0, maxi(0, n - out.size())))
	if out.is_empty():
		for f in db.progression.get("fallback_rewards", []):
			var c: Dictionary = f.duplicate()
			c["desc"] = str(f.get("description", ""))
			c["level"] = 0
			c["new"] = false
			out.append(c)
	return out


## Clave de una opción para comparar sorteos: tipo, id y opción de limit break.
static func choice_key(c: Dictionary) -> String:
	return "%s:%s:%s" % [c.get("type", ""), c.get("id", ""), c.get("opt", "")]


## ¿Hay algo que volver a sortear? Hace falta que queden re-rolls y que las
## opciones no sean solo fusiones, la ultra o recompensas de consolación (esas
## salen igual en cualquier sorteo).
func can_reroll(choices: Array) -> bool:
	if rerolls <= 0:
		return false
	return choices.any(func(c): return str(c.get("type", "")) in ["weapon", "passive", "limit"])


## Re-roll de la subida de nivel: gasta uno y devuelve otras opciones (mismas
## reglas que build_choices; lo ofrecido en `current` sale solo si no hay
## bastante más). Sin re-rolls (o sin nada que sortear) devuelve `current`.
func reroll_choices(current: Array) -> Array:
	if not can_reroll(current):
		return current
	rerolls -= 1
	rerolls_used += 1
	return build_choices(current.map(func(c): return choice_key(c)))


## Re-roll del arma inicial: gasta uno y vuelve a sortear start_options
## (2 propias + 1 común), con otras armas mientras las haya.
func reroll_start() -> Array:
	if start_options.is_empty() or rerolls <= 0:
		return start_options
	rerolls -= 1
	rerolls_used += 1
	start_options = start_choices(start_options.map(func(c): return str(c["id"])))
	return start_options


## Opciones de arma inicial, al azar en cada partida (con la semilla del mundo):
## progression.start_choices.own armas específicas del personaje (2) y .common
## comunes (1), en ese orden. Mismo formato que build_choices ("type": "weapon",
## nivel 1, nueva) más "start": true.
##
## `avoid` (re-roll): ids ofrecidos antes; solo vuelven si no quedan otras.
func start_choices(avoid: Array = []) -> Array:
	var cfg: Dictionary = db.progression.get("start_choices", {})
	var own: Array = own_weapons()
	var common: Array = db.common_weapons()
	var picks: Array = _pick_avoiding(own, int(cfg.get("own", 2)), avoid) + _pick_avoiding(common, int(cfg.get("common", 1)), avoid)
	var out: Array = []
	for id in picks:
		var d: Dictionary = db.weapons[id]
		out.append({"type": "weapon", "id": id, "level": 1, "new": true, "start": true, "name": str(d["name"]),
			"desc": str(d["description"]), "icon": str(d.get("icon", ""))})
	return out


## `n` elementos distintos al azar de `pool` (con rng).
func _pick_some(pool: Array, n: int) -> Array:
	var rest := pool.duplicate()
	var out: Array = []
	while out.size() < n and not rest.is_empty():
		out.append(rest.pop_at(rng.randi_range(0, rest.size() - 1)))
	return out


## Como _pick_some, pero lo de `avoid` solo si no queda bastante de lo demás.
func _pick_avoiding(pool: Array, n: int, avoid: Array) -> Array:
	if avoid.is_empty():
		return _pick_some(pool, n)
	var fresh := pool.filter(func(x): return not x in avoid)
	var out := _pick_some(fresh, n)
	if out.size() < n:
		out.append_array(_pick_some(pool.filter(func(x): return x in avoid), n - out.size()))
	return out


## Empieza con el arma inicial `id` (una de start_options; si no lo es, la
## primera). Sin opciones pendientes no hace nada.
func pick_start(id: String) -> void:
	if start_options.is_empty():
		return
	var ok := start_options.any(func(c): return str(c["id"]) == id)
	add_weapon(id if ok else str(start_options[0]["id"]))
	start_options.clear()


## Regla simple de bots y autoelección: el arma emblemática del personaje
## ("start_weapon") si sale; si no, la primera específica ofrecida.
func auto_start_id() -> String:
	var fav := str(character.get("start_weapon", ""))
	for c in start_options:
		if str(c["id"]) == fav:
			return fav
	return str(start_options[0]["id"]) if not start_options.is_empty() else ""


## Huecos de arma de esta partida (progression.max_weapons menos los quitados
## en el modo de huecos restringidos; como poco el del arma inicial).
func weapon_slots() -> int:
	return db.weapon_slots(slots_removed)


## Multiplicador de votos por los huecos quitados: 1 + xp_per_slot × quitados.
func xp_mode_mult() -> float:
	return 1.0 + float(db.mode("slots").get("xp_per_slot", 0.0)) * slots_removed if slots_removed > 0 else 1.0


## Mejoras de limit break que se pueden ofrecer para el arma `wp`: con el modo
## activo y el arma al nivel máximo (las fusiones y la ultra lo están siempre),
## una por opción que aún no ha llegado a su "max".
func limit_choices(wp: Weapon) -> Array:
	var out: Array = []
	if not limit_break or wp.level < wp.max_level() or not limit_allowed(wp.id):
		return out
	for o in db.limit_options_for(wp.def):
		var n := int(wp.lb.get(str(o["id"]), 0))
		if n >= int(o.get("max", 1)):
			continue
		out.append({"type": "limit", "id": wp.id, "opt": str(o["id"]), "level": n + 1, "max": int(o.get("max", 1)),
			"new": false, "name": "%s · %s" % [str(wp.def["name"]), str(o["name"])],
			"desc": "%s (%d/%d)" % [str(o.get("desc", "")), n + 1, int(o.get("max", 1))], "icon": str(wp.def.get("icon", ""))})
	return out


## ¿Puede el arma `id` pasar del máximo con el limit break? Solo si el jugador
## tiene su logro especial (o no hay restricción: tests y bots).
func limit_allowed(id: String) -> bool:
	return not lb_restricted or lb_mastered.has(id)


## Armas al máximo que no siguen mejorando con el limit break porque falta su
## logro especial (para avisarlo en la subida de nivel y las urnas).
func limit_locked() -> Array:
	var out: Array = []
	if not limit_break:
		return out
	for wp in weapons:
		if wp.level >= wp.max_level() and not limit_allowed(wp.id):
			out.append(wp.id)
	return out


## Activa la restricción del limit break con las armas dominadas (ids).
func restrict_limit(mastered: Array) -> void:
	lb_restricted = true
	lb_mastered.clear()
	for id in mastered:
		lb_mastered[str(id)] = true


## Aplica una mejora de limit break (`opt_id`) al arma `id`.
func apply_limit(id: String, opt_id: String) -> bool:
	var wp := get_weapon(id)
	if wp == null or not limit_break or wp.level < wp.max_level() or not limit_allowed(id):
		return false
	for o in db.limit_options():
		if str(o["id"]) == opt_id:
			wp.lb_opts = db.limit_options()
			wp.limit_up(o)
			return true
	return false


## Huecos de arma ocupados (la ultra va aparte y no cuenta).
func slots_used() -> int:
	var n := 0
	for w in weapons:
		if not w.def.get("ultra", false):
			n += 1
	return n


## El arma (o fusión) es del personaje que juegas: "owner" vacío = de todos.
func owns(d: Dictionary) -> bool:
	var o := str(d.get("owner", ""))
	return o == "" or o == str(character["id"])


## Llevas el arma `id` o ya la has fusionado.
func has_line(id: String) -> bool:
	if get_weapon(id):
		return true
	var into := str(db.weapons.get(id, {}).get("evolution", {}).get("into", ""))
	return into != "" and get_weapon(into) != null


## Fusiones disponibles: arma al nivel máximo + su compañera ("with", otra arma
## del mismo personaje que lleves, o ya fusionada) y/o su pasiva ("passive").
func evolution_choices() -> Array:
	var out: Array = []
	for w in weapons:
		var evo: Dictionary = w.def.get("evolution", {})
		if evo.is_empty() or w.level < w.max_level():
			continue
		var into := str(evo.get("into", ""))
		if evo.has("passive") and int(passives.get(str(evo["passive"]), 0)) <= 0:
			continue
		if evo.has("with") and not has_line(str(evo["with"])):
			continue
		if not db.weapons.has(into) or get_weapon(into):
			continue
		var d: Dictionary = db.weapons[into]
		out.append({"type": "evolution", "id": into, "from": w.id, "level": 1, "new": true, "name": str(d["name"]),
			"desc": str(d["description"]), "icon": str(d.get("icon", ""))})
	return out


## La ultra fusión del personaje (arma con "ultra": true y su "owner"), o "".
func ultra_id() -> String:
	for id in db.weapons:
		var d: Dictionary = db.weapons[id]
		if d.get("ultra", false) and str(d.get("owner", "")) == str(character["id"]):
			return id
	return ""


## Armas específicas del personaje (sin comunes, fusiones ni ultra).
func own_weapons() -> Array:
	return db.own_weapons(str(character["id"]))


## Armas específicas completas: al nivel máximo o ya fusionadas.
func arsenal_complete() -> int:
	var n := 0
	for id in own_weapons():
		var w := get_weapon(id)
		if (w and w.level >= w.max_level()) or (w == null and has_line(id)):
			n += 1
	return n


## La ultra fusión, si ya toca: `requires` armas específicas del personaje al
## nivel máximo (o ya fusionadas; las comunes no cuentan) y aún no la tienes.
func ultra_choices() -> Array:
	var uid := ultra_id()
	if uid == "" or get_weapon(uid):
		return []
	var need := db.ultra_requires(str(character["id"]))
	if need <= 0 or arsenal_complete() < need:
		return []
	var d: Dictionary = db.weapons[uid]
	return [{"type": "ultra", "id": uid, "from": "", "level": 1, "new": true, "name": str(d["name"]),
		"desc": str(d["description"]), "icon": str(d.get("icon", ""))}]


## Añade la ultra fusión en un hueco extra (no ocupa el de ningún arma).
func apply_ultra(id: String) -> Weapon:
	if get_weapon(id):
		return get_weapon(id)
	var nw := Weapon.new(db.weapons[id])
	weapons.append(nw)
	damage_dealt[id] = float(damage_dealt.get(id, 0.0))
	ultras_made += 1
	ultra_announced = true
	announced.emit("¡ULTRA FUSIÓN! %s" % str(nw.def["name"]))
	return nw


## Al completar las armas que pide la ultra: aviso y una urna a tus pies (la ultra sale la primera
## en esa urna o en la siguiente subida de nivel, lo que llegue antes).
func check_ultra() -> void:
	if ultra_announced or ultra_choices().is_empty():
		return
	ultra_announced = true
	announced.emit("¡Arsenal completo! Ultra fusión en la urna")
	drop_pickup("urna", ppos + facing * 28.0)


## Cambia el arma `from_id` por su fusión `into` en el mismo hueco.
func evolve(from_id: String, into: String) -> Weapon:
	for i in weapons.size():
		if weapons[i].id == from_id:
			var nw := Weapon.new(db.weapons[into])
			# lo ganado con el limit break pasa a la fusión
			if not weapons[i].lb.is_empty():
				nw.lb = weapons[i].lb.duplicate()
				nw.lb_opts = db.limit_options()
				nw.recompute()
			weapons[i] = nw
			fusions_made += 1
			damage_dealt[into] = float(damage_dealt.get(into, 0.0))
			# lo que siga en pantalla del arma vieja deja de contar para sus topes
			return nw
	return null


func apply_choice(c: Dictionary) -> void:
	match str(c.get("type", "")):
		"weapon":
			add_weapon(str(c["id"]))
		"passive":
			add_passive(str(c["id"]))
		"evolution":
			evolve(str(c["from"]), str(c["id"]))
		"ultra":
			apply_ultra(str(c["id"]))
		"limit":
			apply_limit(str(c["id"]), str(c["opt"]))
		"heal":
			heal(float(c.get("amount", 0)))
		"votes":
			add_xp(int(c.get("amount", 0)))
	pending_levels = maxi(0, pending_levels - 1)
	check_ultra()


# ---------------------------------------------------------------------------
# Enemigos
# ---------------------------------------------------------------------------

## `elite`: más vida, más grande y suelta lo de progression.elite.drops.
## Con `max_enemies` vivos, reutiliza el hueco de un enemigo lejano (ver
## _recycle_slot); si no hay ninguno, no sale (devuelve -1).
func spawn_enemy(type_id: String, pos: Vector2, hp_mult := 1.0, elite := false) -> int:
	if not etype_idx.has(type_id):
		return -1
	var t: int = etype_idx[type_id]
	var i := e_count
	if e_count >= max_enemies:
		i = _recycle_slot()
		if i < 0:
			return -1
		recycled += 1
	elif i >= e_pos.size():
		var cap := maxi(64, e_pos.size() * 2)
		# (los Packed*Array se copian al meterlos en un Array: se redimensionan uno a uno)
		e_pos.resize(cap)
		e_kb.resize(cap)
		e_hp.resize(cap)
		e_rad.resize(cap)
		e_flash.resize(cap)
		e_type.resize(cap)
		e_uid.resize(cap)
		e_elite.resize(cap)
		e_maxhp.resize(cap)
		e_slow.resize(cap)
		e_slow_until.resize(cap)
		e_mute.resize(cap)
		e_mute_until.resize(cap)
		e_mark.resize(cap)
		e_markw.resize(cap)
		e_charm.resize(cap)
		e_charmw.resize(cap)
		e_face.resize(cap)
	var el := _elite_cfg
	if type_breakable[t] == 1:
		hp_mult = 1.0
		elite = false
		breakables_alive += 1
	if elite:
		hp_mult *= float(el.get("hp_mult", 5.0))
	if etypes[t]["boss"]:
		bosses_alive += 1
		snd_boss += 1
	e_pos[i] = pos
	e_kb[i] = Vector2.ZERO
	e_hp[i] = float(etypes[t]["hp"]) * hp_mult
	e_rad[i] = float(etypes[t]["radius"]) * (float(el.get("scale", 1.5)) if elite else 1.0)
	e_maxhp[i] = e_hp[i]
	e_elite[i] = 1 if elite else 0
	e_flash[i] = 0.0
	e_type[i] = t
	e_slow[i] = 0.0
	e_slow_until[i] = 0.0
	e_mute[i] = 0.0
	e_mute_until[i] = 0.0
	if i < e_count and e_mark[i] > 0.0:
		# hueco reciclado: la marca se pierde
		marks_active -= 1
		if e_markw[i] >= 0 and e_markw[i] < weapons.size():
			weapons[e_markw[i]].live = maxi(0, weapons[e_markw[i]].live - 1)
	e_mark[i] = 0.0
	e_markw[i] = -1
	e_charm[i] = 0.0
	e_charmw[i] = -1
	e_face[i] = 1 if pos.x > ppos.x else 0  # nace mirando al jugador
	_uid += 1
	e_uid[i] = _uid
	if i == e_count:
		e_count += 1
	return i


## Hueco de un enemigo normal (ni jefe, ni élite, ni rompible) a más de
## RECYCLE_DIST del jugador: desaparece sin soltar nada. La lista se hace una
## vez por tick (un recorrido) y se va gastando.
func _recycle_slot() -> int:
	if _recycle_frame != _frame:
		_recycle_frame = _frame
		_recycle.clear()
		var lim := (RECYCLE_DIST + view_extra) * (RECYCLE_DIST + view_extra)
		for i in e_count:
			if e_hp[i] > 0.0 and e_elite[i] == 0 and type_recyclable[e_type[i]] == 1 					and ppos.distance_squared_to(e_pos[i]) > lim:
				_recycle.append(i)
	while not _recycle.is_empty():
		var i := _recycle[_recycle.size() - 1]
		_recycle.resize(_recycle.size() - 1)
		if i < e_count and e_hp[i] > 0.0 and ppos.distance_squared_to(e_pos[i]) > (RECYCLE_DIST + view_extra) * (RECYCLE_DIST + view_extra):
			return i
	return -1


## Tamaño del lienzo lógico que ve el jugador (la cámara lo centra en él).
func set_view(view_size: Vector2) -> void:
	var half := view_size * 0.5
	screen_half = half + (SCREEN_HALF - Vector2(320, 180))
	view_extra = maxf(0.0, half.length() - Vector2(320, 180).length())


## Punto aleatorio en el anillo de aparición (fuera de la pantalla). Los radios
## son los de la pantalla base: se les suma view_extra.
func spawn_point(min_r := SPAWN_MIN, max_r := SPAWN_MAX, dir_bias := Vector2.ZERO) -> Vector2:
	min_r += view_extra
	max_r += view_extra
	var a := rng.randf() * TAU
	if dir_bias != Vector2.ZERO:
		a = dir_bias.angle() + rng.randf_range(-PI * 0.5, PI * 0.5)
	return ppos + Vector2.RIGHT.rotated(a) * rng.randf_range(min_r, max_r)


## `weapon_id` vacío: el daño no se apunta a ningún arma (p. ej., la moción).
func damage_enemy(i: int, amount: float, weapon_id: String, kb := Vector2.ZERO) -> void:
	if i < 0 or i >= e_count or e_hp[i] <= 0.0:
		return
	e_hp[i] -= amount
	e_flash[i] = 0.1
	snd_hits += 1
	e_kb[i] += kb * type_kb_keep[e_type[i]]
	if weapon_id != "":
		damage_dealt[weapon_id] = float(damage_dealt.get(weapon_id, 0.0)) + amount
	_add_number(e_pos[i] + Vector2(rng.randf_range(-4, 4), -10), amount)
	if e_hp[i] <= 0.0:
		_dead_any = true
		if weapon_id != "":
			var wp := get_weapon(weapon_id)
			if wp != null:
				wp.kills += 1
			if type_breakable[e_type[i]] == 0:
				kills_by[weapon_id] = int(kills_by.get(weapon_id, 0)) + 1
		_on_death(i)


## Lo que suelta un enemigo al caer: sus votos, las bajas al azar de
## progression.kill_drops, sus "drops", los de élite y, si es rompible, una
## tirada de su "drop_table". Los rompibles no cuentan como bajas.
func _on_death(i: int) -> void:
	var t: Dictionary = etypes[e_type[i]]
	var p := e_pos[i]
	if e_mark[i] > 0.0:
		# marcado que cae antes de tiempo: estalla ya
		e_mark[i] = 0.0
		marks_active -= 1
		_detonate.append([p, e_markw[i]])
	if int(t["xp"]) > 0:
		drop_gem(p, int(t["xp"]), 0)
	if t["breakable"]:
		breakables_alive -= 1
		_drop_from_table(p, t["drop_table"])
	else:
		kills += 1
		snd_kills += 1
		if t["boss"]:
			bosses_alive -= 1
			_boss_down(p)
		var fury_cap := float(stats["fury"])
		if fury_cap > 0.0:
			fury_now = minf(fury_cap, fury_now + FURY_PER_KILL)
			_fury_hold = FURY_HOLD
		for d in db.progression.get("kill_drops", []):
			if rng.randf() < drop_chance(str(d["pickup"]), float(d.get("chance", 0.0))):
				drop_pickup(str(d["pickup"]), p + Vector2(6, 0))
	var n := 0
	for id in t["drops"]:
		if rng.randf() < drop_chance(id, float(t["drops"][id])):
			n += 1
			drop_pickup(id, p + Vector2(-6 * n, 4))
	if e_elite[i] == 1:
		var el: Dictionary = db.progression.get("elite", {}).get("drops", {})
		for id in el:
			if rng.randf() < drop_chance(id, float(el[id])):
				n += 1
				drop_pickup(id, p + Vector2(-6 * n, 4))


## Probabilidad de que caiga el objeto `id`: la de los datos x suerte x la
## afinidad del personaje con ese objeto ("affinity.pickups"). Nunca pasa de 1.
func drop_chance(id: String, base: float) -> float:
	if base >= 1.0:
		return base
	return minf(1.0, base * float(stats["luck"]) * affinity("pickups", id))


## Multiplicador de afinidad del personaje con un arma, pasiva u objeto
## ("affinity": {"weapons"|"passives"|"pickups": {id: x}}; 1 si no lo nombra).
func affinity(group: String, id: String) -> float:
	return float(character.get("affinity", {}).get(group, {}).get(id, 1.0))


## Un jefe ha caído: suelta sus comisiones (stage.boss_commissions, en una sola
## saca) y sube la dificultad de golpe (WaveDirector.boss_spike).
func _boss_down(p: Vector2) -> void:
	boss_kills += 1
	if boss_commissions > 0:
		var k: int = ptype_kind.get(_commission_id(), -1)
		if k > 0:
			drop_gem(p + Vector2(0, -8), boss_commissions, k)
	director.on_boss_killed()


## Id del objeto del mapa que da comisiones (effect "commission").
func _commission_id() -> String:
	for pt in ptypes:
		if str(pt["effect"]) == "commission":
			return str(pt["id"])
	return ""


## Al ganar, las comisiones que queden en el suelo se recogen solas.
func _sweep_commissions() -> void:
	var k: int = ptype_kind.get(_commission_id(), -1)
	var i := 0
	while i < g_count:
		if g_kind[i] == k:
			collect_pickup(str(ptypes[k - 1]["id"]), g_val[i])
			g_count -= 1
			g_pos[i] = g_pos[g_count]
			g_val[i] = g_val[g_count]
			g_kind[i] = g_kind[g_count]
			g_mag[i] = g_mag[g_count]
			continue
		i += 1


## Una tirada por peso: [{"pickup": id, "weight": w} | {"votes": n, "weight": w}].
## Los objetos pesan más con la suerte y la afinidad del personaje.
func _drop_from_table(p: Vector2, table: Array) -> void:
	var total := 0.0
	for d in table:
		total += _table_weight(d)
	var r := rng.randf() * total
	for d in table:
		r -= _table_weight(d)
		if r <= 0.0:
			if d.has("pickup"):
				drop_pickup(str(d["pickup"]), p)
			else:
				drop_gem(p, int(d.get("votes", 1)), 0)
			return


func _table_weight(d: Dictionary) -> float:
	var wt := float(d.get("weight", 1))
	if d.has("pickup"):
		wt *= float(stats["luck"]) * affinity("pickups", str(d["pickup"]))
	return wt


## Ralentiza al enemigo `i` (0..1) durante `secs` s (se queda el más fuerte).
func slow_enemy(i: int, amount: float, secs: float) -> void:
	if e_slow_until[i] <= time or amount >= e_slow[i]:
		e_slow[i] = clampf(amount, 0.0, 0.95)
	e_slow_until[i] = maxf(e_slow_until[i], time + secs)


## Quita la fracción `amount` del daño de contacto del enemigo `i` durante `secs` s.
func mute_enemy(i: int, amount: float, secs: float) -> void:
	e_mute[i] = maxf(clampf(amount, 0.0, 0.95), e_mute[i] if e_mute_until[i] > time else 0.0)
	e_mute_until[i] = maxf(e_mute_until[i], time + secs)


## Marca al enemigo `i` con el arma `wp`: estalla a los `secs` s (o al caer).
## Devuelve false si ya estaba marcado o si se ha llegado al tope del arma.
func mark_enemy(i: int, wp: Weapon, secs: float) -> bool:
	if i < 0 or i >= e_count or e_hp[i] <= 0.0 or e_mark[i] > 0.0:
		return false
	if wp.live >= int(wp.g("max_active", 24)):
		return false
	e_mark[i] = maxf(0.05, secs)
	e_markw[i] = weapons.find(wp)
	marks_active += 1
	wp.live += 1
	return true


## Hace estallar las marcas que han vencido o cuyo enemigo ha caído. Con
## "contagion" la explosión marca a los de alrededor (reacción en cadena; el tope
## del arma la frena). Como mucho 64 estallidos por tick: el resto, al siguiente.
## Convence a un enemigo durante `secs` s (los jefes y los rompibles, no). Uno
## ya convencido renueva el tiempo si es mayor. Devuelve si lo ha convencido.
func charm_enemy(i: int, wp: Weapon, secs: float) -> bool:
	if i < 0 or i >= e_count or e_hp[i] <= 0.0:
		return false
	var t := e_type[i]
	if type_breakable[t] == 1 or etypes[t]["boss"]:
		return false
	e_charm[i] = maxf(e_charm[i], time + secs)
	e_charmw[i] = weapons.find(wp)
	charm_until = maxf(charm_until, e_charm[i])
	return true


func is_charmed(i: int) -> bool:
	return charm_until > time and e_charm[i] > time


## A quién embiste un convencido: hace de escolta, así que va a por el más
## cercano a él de los CHARM_THREATS rivales que más se te acercan (a CHARM_SEEK
## px de ti o menos). La lista se hace una vez por tick. -1 si no hay nadie.
func _charm_target(i: int) -> int:
	if _threats_frame != _frame:
		_threats_frame = _frame
		_threats.clear()
		for e in nearest_enemies(ppos, CHARM_THREATS * 2, CHARM_SEEK):
			if e_charm[e] <= time and _threats.size() < CHARM_THREATS:
				_threats.append(e)
	var p := e_pos[i]
	var best := -1
	var best_d := INF
	for e in _threats:
		var dd := p.distance_squared_to(e_pos[e])
		if dd < best_d:
			best_d = dd
			best = e
	return best


## Cada CHARM_TICK s, cada convencido embiste a los rivales que toca (como mucho
## CHARM_HITS; daño del arma que lo convenció x "ram").
func _update_charmed(dt: float) -> void:
	_charm_t -= dt
	if _charm_t > 0.0:
		return
	_charm_t = CHARM_TICK
	for i in _charmed:
		var wi := e_charmw[i]
		if wi < 0 or wi >= weapons.size() or e_hp[i] <= 0.0:
			continue
		var wp := weapons[wi]
		# embiste a los que toca (como mucho CHARM_HITS) y los aparta
		var p := e_pos[i]
		var n := 0
		for e in enemies_in_circle(p, e_rad[i] + 5.0):
			if e == i or e_charm[e] > time or type_breakable[e_type[e]] == 1:
				continue
			damage_enemy(e, wp.damage(self) * wp.g("ram", 1.0), wp.id, (e_pos[e] - p).normalized() * 60.0)
			n += 1
			if n >= CHARM_HITS:
				break


func _detonate_marks() -> void:
	var n := 0
	while not _detonate.is_empty() and n < 64:
		var d: Array = _detonate.pop_front()
		n += 1
		var wi: int = d[1]
		if wi < 0 or wi >= weapons.size():
			continue
		var wp := weapons[wi]
		wp.live = maxi(0, wp.live - 1)
		var pos: Vector2 = d[0]
		var r := wp.radius(self)
		blast(pos, r, wp.damage(self), wp.id, wp.g("knockback"))
		if wp.g("contagion") > 0.0:
			for e in enemies_in_circle(pos, r * 1.2):
				if e_hp[e] > 0.0 and type_breakable[e_type[e]] == 0:
					mark_enemy(e, wp, wp.g("delay", 1.5) * 0.5)


func _update_enemies(dt: float) -> void:
	var contact := 0.0
	var contact_type := -1
	var contact_i := -1
	var parity := _frame & 1
	var despawn2 := (DESPAWN_DIST + view_extra) * (DESPAWN_DIST + view_extra)
	var frozen := freeze_t > 0.0
	var kb_decay := 500.0 * dt
	var gx0 := _grid_origin.x
	var gy0 := _grid_origin.y
	var inv := 1.0 / CELL
	var lures := _lures.size()
	var marks := marks_active > 0
	var charms := charm_until > time
	_charmed.clear()
	# querella: cada THORNS_TICK s, daño a todos los que te tocan (se aplica al final)
	var thorn_now := false
	if float(stats["thorns"]) > 0.0:
		_thorn_t -= dt
		if _thorn_t <= 0.0:
			_thorn_t = THORNS_TICK
			thorn_now = true
	# cordón sanitario: nadie entra en repel_px
	var repel_px := repel_r * float(stats["area"]) if repel_t > 0.0 else 0.0
	for i in e_count:
		if e_hp[i] <= 0.0:
			continue
		if marks and e_mark[i] > 0.0:
			e_mark[i] -= dt
			if e_mark[i] <= 0.0:
				e_mark[i] = 0.0
				marks_active -= 1
				_detonate.append([e_pos[i], e_markw[i]])
		if frozen or type_breakable[e_type[i]] == 1:
			e_flash[i] = maxf(0.0, e_flash[i] - dt)
			if not frozen and ppos.distance_squared_to(e_pos[i]) > despawn2:
				# rompible lejano: desaparece sin soltar nada (el director pone otro)
				e_hp[i] = 0.0
				_dead_any = true
				breakables_alive -= 1
			continue
		var et := e_type[i]
		var p := e_pos[i]
		var to := ppos - p
		var d2 := to.length_squared()
		if d2 > despawn2:
			# demasiado lejos: reaparece por delante del jugador
			e_pos[i] = spawn_point(SPAWN_MIN, SPAWN_MAX, facing if moving else Vector2.ZERO)
			continue
		var d := sqrt(d2)
		var v := e_kb[i]
		if v != Vector2.ZERO:
			e_kb[i] = v.move_toward(Vector2.ZERO, kb_decay)
		# señuelo cerca: va a por él en vez de a por el jugador
		var go := to
		var gd := d
		var charmed := charms and e_charm[i] > time
		if charmed:
			# voto prestado: va a por el rival más cercano (o se aleja de ti)
			_charmed.append(i)
			var t := _charm_target(i)
			if t >= 0:
				go = e_pos[t] - p
				gd = go.length() / CHARM_SPEED
			elif d < 40.0:
				gd = 0.0  # nadie a quien embestir: se queda a tu lado
		for k in (0 if charmed else lures):
			var lt := _lures[k] - p
			var ld2 := lt.length_squared()
			if ld2 < _lure_r2[k]:
				go = lt
				gd = sqrt(ld2)
				break
		if gd > 0.5:
			# mira hacia donde va (con margen: justo encima/debajo no tiembla)
			if go.x < -FACE_DEADZONE:
				e_face[i] = 1
			elif go.x > FACE_DEADZONE:
				e_face[i] = 0
			var sp := type_speed[et] * speed_mult
			if e_slow_until[i] > time:
				sp *= 1.0 - e_slow[i]
			v += go * (sp / gd)
		p += v * dt
		# separación suave (mitad de los enemigos por tick, como mucho SEPARATION_CHECKS vecinos)
		if (i & 1) == parity:
			var cx := int(floor((p.x - gx0) * inv))
			var cy := int(floor((p.y - gy0) * inv))
			if cx >= 0 and cy >= 0 and cx < GRID_W and cy < GRID_H:
				var j := _cell_head[cy * GRID_W + cx]
				var checks := 0
				var ri := e_rad[i]
				while j >= 0 and checks < SEPARATION_CHECKS:
					if j != i:
						var dv := p - e_pos[j]
						var rr := ri + e_rad[j]
						var dd := dv.length_squared()
						if dd < rr * rr and dd > 0.0001:
							var dl := sqrt(dd)
							p += dv * (minf(rr - dl, 2.0) * 0.5 / dl)
					checks += 1
					j = _cell_next[j]
		if e_flash[i] > 0.0:
			e_flash[i] = maxf(0.0, e_flash[i] - dt)
		if repel_px > 0.0:
			var rd := p - ppos
			var rl := rd.length()
			if rl < repel_px:
				var out := rd / rl if rl > 0.01 else Vector2.RIGHT
				p = ppos + out * repel_px
				e_kb[i] += out * 60.0 * type_kb_keep[et]
		# no se meten dentro del jugador: se quedan pegados a su borde (y le pegan).
		# En un tick nadie se mueve más de ~24 px: los lejanos se saltan esto.
		var r := e_rad[i] + player_radius
		if d < r + 24.0:
			var pd := p - ppos
			var pl := pd.length()
			if pl < r:
				p = ppos + (pd / pl if pl > 0.01 else Vector2.RIGHT) * r
			if pl < r + 1.0 and not charmed:
				if thorn_now and type_breakable[et] == 0:
					_thorns.append(i)
				var hurt := type_damage[et] * dmg_mult
				if e_mute_until[i] > time:
					hurt *= 1.0 - e_mute[i]
				if hurt > contact:
					contact = hurt
					contact_type = et
					contact_i = i
		e_pos[i] = p
	if not _charmed.is_empty():
		_update_charmed(dt)
	if _thorns.size() > 0:
		var td := float(stats["thorns"]) * might_now()
		for e in _thorns:
			damage_enemy(e, td, "", (e_pos[e] - ppos).normalized() * 30.0)
		_thorns.clear()
	if contact > 0.0 and invuln <= 0.0 and shield_t <= 0.0 and _barrier_blocks(contact_i):
		invuln = float(db.progression.get("invulnerability", 0.4))
		contact = 0.0
	if contact > 0.0 and invuln <= 0.0 and shield_t <= 0.0:
		var dmg := maxf(1.0, contact - float(stats["armor"]))
		if not god:
			hp -= dmg
		snd_hurt += 1
		invuln = float(db.progression.get("invulnerability", 0.4))
		hurt_flash = 0.2
		killer = str(etypes[contact_type]["id"])


## Una barrera (kind "barrier") con cargas para el golpe.
func _barrier_blocks(attacker: int) -> bool:
	for wp in weapons:
		if wp.kind == "barrier" and wp.block(self, attacker):
			return true
	return false


## Si el sprite del enemigo i se dibuja volteado (lo usa WorldView): el sprite
## mira a la derecha (tools/art/survivors.py) y se voltea cuando camina hacia
## la izquierda. Los rompibles no se voltean nunca.
func enemy_flipped(i: int) -> bool:
	return e_face[i] == 1 and type_breakable[e_type[i]] == 0


func _compact_enemies() -> void:
	if not _dead_any:
		return
	_dead_any = false
	var j := 0
	for i in e_count:
		if e_hp[i] > 0.0:
			if i != j:
				e_pos[j] = e_pos[i]
				e_kb[j] = e_kb[i]
				e_hp[j] = e_hp[i]
				e_rad[j] = e_rad[i]
				e_flash[j] = e_flash[i]
				e_type[j] = e_type[i]
				e_uid[j] = e_uid[i]
				e_elite[j] = e_elite[i]
				e_maxhp[j] = e_maxhp[i]
				e_slow[j] = e_slow[i]
				e_slow_until[j] = e_slow_until[i]
				e_mute[j] = e_mute[i]
				e_mute_until[j] = e_mute_until[i]
				e_mark[j] = e_mark[i]
				e_markw[j] = e_markw[i]
				e_charm[j] = e_charm[i]
				e_charmw[j] = e_charmw[i]
				e_face[j] = e_face[i]
			j += 1
	e_count = j


# ---------------------------------------------------------------------------
# Rejilla espacial y consultas
# ---------------------------------------------------------------------------

func _rebuild_grid() -> void:
	_grid_origin = ppos - Vector2(GRID_W, GRID_H) * CELL * 0.5
	_cell_head.fill(-1)
	if _cell_next.size() < e_pos.size():
		_cell_next.resize(e_pos.size())
	var gx0 := _grid_origin.x
	var gy0 := _grid_origin.y
	var inv := 1.0 / CELL
	for i in e_count:
		_cell_next[i] = -1
		if e_hp[i] <= 0.0:
			continue
		var p := e_pos[i]
		var cx := int(floor((p.x - gx0) * inv))
		var cy := int(floor((p.y - gy0) * inv))
		if cx >= 0 and cy >= 0 and cx < GRID_W and cy < GRID_H:
			var c := cy * GRID_W + cx
			_cell_next[i] = _cell_head[c]
			_cell_head[c] = i


func _cell_of(p: Vector2) -> int:
	var x := int(floor((p.x - _grid_origin.x) / CELL))
	var y := int(floor((p.y - _grid_origin.y) / CELL))
	if x < 0 or y < 0 or x >= GRID_W or y >= GRID_H:
		return -1
	return y * GRID_W + x


## Índices de enemigos vivos cuyo círculo toca el círculo (p, r).
func enemies_in_circle(p: Vector2, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var reach := r + 16.0  # radio máximo de enemigo razonable
	var x0 := maxi(0, int(floor((p.x - reach - _grid_origin.x) / CELL)))
	var x1 := mini(GRID_W - 1, int(floor((p.x + reach - _grid_origin.x) / CELL)))
	var y0 := maxi(0, int(floor((p.y - reach - _grid_origin.y) / CELL)))
	var y1 := mini(GRID_H - 1, int(floor((p.y + reach - _grid_origin.y) / CELL)))
	for cy in range(y0, y1 + 1):
		for cx in range(x0, x1 + 1):
			var j := _cell_head[cy * GRID_W + cx]
			while j >= 0:
				if e_hp[j] > 0.0:
					var rr := r + e_rad[j]
					if p.distance_squared_to(e_pos[j]) <= rr * rr:
						out.append(j)
				j = _cell_next[j]
	return out


## Los `n` enemigos vivos (sin contar rompibles) más cercanos a `p` dentro de `max_dist` (del más cercano al más lejano).
func nearest_enemies(p: Vector2, n: int, max_dist: float) -> PackedInt32Array:
	var best_i := PackedInt32Array()
	var best_d := PackedFloat32Array()
	var lim := max_dist * max_dist
	for i in e_count:
		if e_hp[i] <= 0.0 or type_breakable[e_type[i]] == 1:  # las armas no apuntan a los rompibles
			continue
		var d := p.distance_squared_to(e_pos[i])
		if d > lim:
			continue
		var k := best_d.size()
		while k > 0 and best_d[k - 1] > d:
			k -= 1
		if k < n:
			best_d.insert(k, d)
			best_i.insert(k, i)
			if best_d.size() > n:
				best_d.resize(n)
				best_i.resize(n)
	return best_i


# ---------------------------------------------------------------------------
# Disparos
# ---------------------------------------------------------------------------

func spawn_shot(w: Weapon, pos: Vector2, vel: Vector2, damage: float, pierce: int, life: float, area: float, kb: float) -> Shot:
	var s: Shot = _shot_pool.pop_back() if not _shot_pool.is_empty() else Shot.new()
	s.weapon = w
	s.pos = pos
	s.vel = vel
	s.damage = damage
	s.pierce = maxi(1, pierce)
	s.life = life
	s.area = area
	s.radius = 4.0 * area
	s.kb = kb
	s.hits.clear()
	s.bounces = int(w.g("bounces"))
	s.bounce_r = w.g("bounce_range", 90.0) * float(stats["area"])
	s.returns = w.g("returns") > 0.0
	s.split = int(w.g("split"))
	s.age = 0.0
	s.life0 = maxf(0.1, life)
	s.speed = vel.length()
	s.dir0 = vel.normalized() if s.speed > 0.0 else Vector2.RIGHT
	s.partner = null
	s.pair = 0
	s.homing = deg_to_rad(w.g("homing"))
	s.fork = int(w.g("fork"))
	s.pause = w.g("pause")
	s.paused = false
	s.explode = w.g("explode") * float(stats["area"]) if w.kind != "vortex" and w.kind != "decoy" else 0.0
	s.grow = w.g("grow")
	s.walls = w.g("walls") > 0.0
	s.derail = w.kind == "line" and w.g("derail") > 0.0
	s.turned = false
	s.area0 = area
	s.dmg0 = damage
	s.target = -1
	s.target_uid = -1
	s.retarget = 0.0
	s.wake = null
	s.charm = w.g("charm") * float(stats["duration"]) if w.kind == "nearest" else 0.0
	s.chase = false
	s.enter = 0.0
	s.chase_left = 0.0
	s.rehit = 0.0
	w.live += 1
	shots.append(s)
	return s


## Fase de un yate (line + "chase"): 1 entra recto, 2 persigue, 3 sale recto.
static func chase_phase(s: Shot) -> int:
	if s.age < s.enter:
		return 1
	return 2 if s.chase_left > 0.0 else 3


## Yate: tras `enter` s en línea recta, persigue al rival más cercano mientras
## le quede `chase_left` (y vuelve a arrollar al mismo cada CHASE_REHIT s); al
## acabar, sigue recto hasta salir de la pantalla.
func _chase(s: Shot, dt: float) -> void:
	if s.age < s.enter or s.chase_left <= 0.0:
		return
	s.chase_left -= dt
	s.retarget -= dt
	if s.retarget <= 0.0:
		s.retarget = 0.2
		s.target = nearest_in(s.pos, 260.0)
		s.target_uid = e_uid[s.target] if s.target >= 0 else -1
	var t := s.target
	if t >= 0 and t < e_count and e_uid[t] == s.target_uid and e_hp[t] > 0.0:
		var na := rotate_toward(s.vel.angle(), (e_pos[t] - s.pos).angle(), CHASE_TURN * dt)
		s.vel = Vector2.RIGHT.rotated(na) * s.speed
	s.rehit -= dt
	if s.rehit <= 0.0:
		s.rehit = CHASE_REHIT
		s.hits.clear()
	if s.chase_left <= 0.0:
		# fase 3: recto hasta salir (lo justo para dejar atrás la pantalla)
		s.life = Weapon.LINE_REACH / maxf(1.0, s.speed)
		s.hits.clear()


## El enemigo vivo (no rompible) más cercano a `p` a `r` px o menos que no esté en
## `skip` (uids), mirando solo las casillas de alrededor. -1 si no hay.
func nearest_in(p: Vector2, r: float, skip := PackedInt32Array()) -> int:
	var best := -1
	var best_d := INF
	for e in enemies_in_circle(p, r):
		if type_breakable[e_type[e]] == 1 or (not skip.is_empty() and skip.has(e_uid[e])):
			continue
		var d := p.distance_squared_to(e_pos[e])
		if d < best_d:
			best_d = d
			best = e
	return best


## Empareja dos disparos que van de frente: al encontrarse, estallan (ver Weapon._line).
func pair_shots(a: Shot, b: Shot) -> void:
	_pair += 1
	a.pair = _pair
	b.pair = _pair
	a.partner = b
	b.partner = a


## Daño en círculo con destello de explosión (FX_BOOM, o la bola de fuego FX_EXPLO).
func blast(pos: Vector2, radius: float, dmg: float, weapon_id: String, kb: float, fx_kind := FX_BOOM) -> void:
	for e in enemies_in_circle(pos, radius):
		damage_enemy(e, dmg, weapon_id, (e_pos[e] - pos).normalized() * kb)
	add_fx(fx_kind, PackedVector2Array([pos, Vector2(radius, absf(fmod(pos.x * 0.137 + pos.y * 0.071, 1.0)))]), 0.35 if fx_kind == FX_BOOM else 0.5)


## Enemigos vivos en pantalla (sin rompibles).
func enemies_on_screen() -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in e_count:
		if e_hp[i] <= 0.0 or type_breakable[e_type[i]] == 1:
			continue
		var d := (e_pos[i] - ppos).abs()
		if d.x <= screen_half.x and d.y <= screen_half.y:
			out.append(i)
	return out


func _update_shots(dt: float) -> void:
	var i := 0
	while i < shots.size():
		var s := shots[i]
		s.age += dt
		var gone := false
		if s.returns:
			# bumerán: frena, vuelve hacia el jugador y desaparece al llegar
			var half := s.life0 * 0.5
			if s.age < half:
				s.vel = s.dir0 * s.speed * (1.0 - s.age / half)
			else:
				if s.age - dt < half:
					s.hits.clear()  # a la vuelta golpea otra vez
				var back := ppos - s.pos
				var bl := back.length()
				s.vel = back / maxf(bl, 0.001) * s.speed * minf(1.5, 0.3 + (s.age - half) / half)
				if bl < 8.0 + s.radius:
					gone = true
					var heal := s.weapon.g("heal_on_return")
					if heal > 0.0:
						heal(heal)
			s.life = 1.0 if s.age < s.life0 * 3.0 else 0.0
		if s.pause > 0.0 and not s.paused and s.age >= 0.3:
			# se para a "reflexionar" y luego sale lanzado hacia el más cercano
			if s.age < 0.3 + s.pause:
				s.vel = s.vel.move_toward(Vector2.ZERO, s.speed * dt * 6.0)
				s.life = maxf(s.life, 0.6)
			else:
				s.paused = true
				var t := nearest_in(s.pos, 260.0, s.hits)
				var dir := (e_pos[t] - s.pos).normalized() if t >= 0 else s.dir0
				s.vel = dir * s.speed * 1.8
				s.life = maxf(s.life, 1.4)
		elif s.homing > 0.0:
			# teledirigido: gira hacia el rival más cercano que aún no ha tocado
			s.retarget -= dt
			if s.retarget <= 0.0:
				s.retarget = 0.15
				s.target = nearest_in(s.pos, 170.0, s.hits)
				s.target_uid = e_uid[s.target] if s.target >= 0 else -1
			var t := s.target
			if t >= 0 and t < e_count and e_uid[t] == s.target_uid and e_hp[t] > 0.0:
				var na := rotate_toward(s.vel.angle(), (e_pos[t] - s.pos).angle(), s.homing * dt)
				s.vel = Vector2.RIGHT.rotated(na) * s.speed
		if s.chase:
			_chase(s, dt)
		if s.grow > 0.0:
			# crece (y pega más) según avanza
			var k := 1.0 + s.grow * clampf(s.age / s.life0, 0.0, 1.0)
			s.area = s.area0 * k
			s.radius = 4.0 * s.area
			s.damage = s.dmg0 * k
		if s.derail and not s.turned and s.age > s.life0 * 0.6:
			# descarrila: a mitad de camino cambia de vía
			s.turned = true
			s.vel = s.vel.rotated(PI * 0.25 * (1.0 if rng.randf() < 0.5 else -1.0))
		s.pos += s.vel * dt
		if s.wake != null:
			var wk := s.wake
			if wk.pts.is_empty() or wk.pts[wk.pts.size() - 1].distance_squared_to(s.pos) >= WAKE_GAP * WAKE_GAP:
				wk.pts.append(s.pos)
				wk.born.append(time)
		if s.walls:
			# rebota en los bordes de la pantalla
			var rel := s.pos - ppos
			if absf(rel.x) > screen_half.x - 8.0 and signf(rel.x) == signf(s.vel.x):
				s.vel.x = -s.vel.x
				s.hits.clear()
			if absf(rel.y) > screen_half.y - 8.0 and signf(rel.y) == signf(s.vel.y):
				s.vel.y = -s.vel.y
				s.hits.clear()
		s.life -= dt
		if s.pair > 0 and s.life > 0.0:
			var o := s.partner
			var rr := s.radius + o.radius + 6.0
			if o.pair == s.pair and o.life > 0.0 and s.pos.distance_squared_to(o.pos) < rr * rr:
				# choque de frente: los dos estallan
				var wp := s.weapon
				blast((s.pos + o.pos) * 0.5, wp.g("crash_radius", 60.0) * float(stats["area"]),
					s.damage * wp.g("crash_damage", 3.0), wp.id, wp.g("knockback") * 2.0)
				crashes += 1
				o.life = 0.0
				o.pair = 0
				s.life = 0.0
		if s.life > 0.0 and not gone:
			for e in enemies_in_circle(s.pos, s.radius):
				if s.hits.has(e_uid[e]):
					continue
				s.hits.append(e_uid[e])
				var hit_at := e_pos[e]
				damage_enemy(e, s.damage, s.weapon.id, s.vel.normalized() * s.kb)
				if s.weapon.def.has("spark"):
					add_spark(hit_at, Color(str(s.weapon.def["spark"])))
				if s.charm > 0.0 and e_hp[e] > 0.0:
					charm_enemy(e, s.weapon, s.charm)
				if s.explode > 0.0:
					blast(hit_at, s.explode, s.damage * 0.6, s.weapon.id, s.kb)
				if s.fork > 0:
					_fork(s, hit_at)
				if s.split > 0 and e_hp[e] <= 0.0 and s.weapon.live < int(s.weapon.g("max_active", 40)):
					s.weapon.shoot(self, e_pos[e], Vector2.RIGHT.rotated(rng.randf() * TAU))
				if s.returns:
					continue
				if s.bounces > 0:
					# rebota hacia el enemigo más cercano que aún no ha tocado
					var best := -1
					var best_d := INF
					for c in enemies_in_circle(e_pos[e], s.bounce_r):
						if s.hits.has(e_uid[c]):
							continue
						var dd := e_pos[e].distance_squared_to(e_pos[c])
						if dd < best_d:
							best_d = dd
							best = c
					if best >= 0:
						s.bounces -= 1
						s.vel = (e_pos[best] - s.pos).normalized() * s.speed
						if s.age < s.life0 * 2.0:
							s.life = maxf(s.life, 0.6)
						if s.hits.size() > 64:
							s.hits = s.hits.slice(s.hits.size() - 32)
						break
				s.pierce -= 1
				if s.pierce <= 0:
					break
		if gone or s.life <= 0.0 or s.pierce <= 0:
			s.weapon.live -= 1
			if s.wake != null:
				s.wake.open = false
				s.wake = null
			shots[i] = shots[shots.size() - 1]
			shots.pop_back()
			_shot_pool.append(s)
		else:
			i += 1


# ---------------------------------------------------------------------------
# Trenes (Weapon._trains): vías que caen, convoy, choques y vagones descarrilados
# ---------------------------------------------------------------------------

func spawn_train(w: Weapon, path: PackedVector2Array, cars: int, speed: float, damage: float, scale: float, lay: float) -> Train:
	var tr := Train.new()
	tr.weapon = w
	tr.path = path
	tr.cum.resize(path.size())
	tr.cum[0] = 0.0
	for k in range(1, path.size()):
		tr.cum[k] = tr.cum[k - 1] + path[k - 1].distance_to(path[k])
	tr.total = tr.cum[path.size() - 1]
	tr.cars = maxi(1, cars)
	tr.speed = speed
	tr.damage = damage
	tr.scale = scale
	tr.car_len = CAR_LEN * scale
	tr.kb = w.g("knockback")
	tr.lay = lay
	tr.lay0 = maxf(0.05, lay)
	w.live += 1
	trains.append(tr)
	return tr


## Punto de la vía a `d` px del inicio (fuera de la vía sigue en línea recta).
func track_pos(tr: Train, d: float) -> Vector2:
	var n := tr.path.size()
	for k in range(1, n):
		if d <= tr.cum[k] or k == n - 1:
			var seg := tr.path[k] - tr.path[k - 1]
			var len := maxf(0.001, tr.cum[k] - tr.cum[k - 1])
			return tr.path[k - 1] + seg * ((d - tr.cum[k - 1]) / len)
	return tr.path[0]


## Dirección de la vía a `d` px del inicio.
func track_dir(tr: Train, d: float) -> Vector2:
	var n := tr.path.size()
	for k in range(1, n):
		if d <= tr.cum[k] or k == n - 1:
			return (tr.path[k] - tr.path[k - 1]).normalized()
	return Vector2.RIGHT


## Distancia (desde el inicio de la vía) del centro del coche k.
func car_dist(tr: Train, k: int) -> float:
	return tr.head - float(k) * tr.car_len * CAR_STEP - tr.car_len * 0.5


func _update_trains(dt: float) -> void:
	var i := 0
	while i < trains.size():
		var tr := trains[i]
		tr.age += dt
		var done := false
		if tr.crashed:
			tr.fade -= dt
			done = tr.fade <= 0.0
		elif tr.lay > 0.0:
			tr.lay -= dt
		else:
			tr.head += tr.speed * dt
			var r := tr.car_len * 0.5
			for k in tr.cars:
				var d := car_dist(tr, k)
				if d < -r or d > tr.total + r:
					continue
				var c := track_pos(tr, d)
				var fwd := track_dir(tr, d)
				var nrm := Vector2(-fwd.y, fwd.x)
				for e in enemies_in_circle(c, r):
					var key := e_uid[e] * 16 + k
					if tr.hits.has(key):
						continue
					tr.hits[key] = true
					# arrollado: sale despedido hacia un lado de la vía (y algo hacia delante)
					var side := 1.0 if (e_pos[e] - c).dot(nrm) >= 0.0 else -1.0
					damage_enemy(e, tr.damage, tr.weapon.id, (nrm * side + fwd * 0.5).normalized() * tr.kb)
			done = car_dist(tr, tr.cars - 1) > tr.total + tr.car_len
		if done:
			tr.weapon.live -= 1
			trains[i] = trains[trains.size() - 1]
			trains.pop_back()
		else:
			i += 1
	_train_collisions()


## Dos trenes que se tocan (la locomotora de uno contra cualquier coche del otro) descarrilan.
func _train_collisions() -> void:
	for a in trains:
		if a.crashed or a.lay > 0.0 or a.head <= 0.0 or a.head > a.total:
			continue
		var front := track_pos(a, a.head)
		for b in trains:
			if b == a or b.crashed or b.lay > 0.0:
				continue
			var rr := (a.car_len + b.car_len) * 0.32
			for k in b.cars:
				var d := car_dist(b, k)
				if d < 0.0 or d > b.total:
					continue
				var c := track_pos(b, d)
				if front.distance_squared_to(c) < rr * rr:
					_crash_trains(a, b, (front + c) * 0.5)
					break
			if a.crashed:
				break


func _crash_trains(a: Train, b: Train, at: Vector2) -> void:
	var wp := a.weapon
	var area_k := float(stats["area"])
	blast(at, wp.g("crash_radius", 60.0) * area_k, a.damage * wp.g("crash_damage", 3.0), wp.id,
		wp.g("knockback") * 2.0, FX_EXPLO)
	crashes += 1
	_derail(a, at)
	_derail(b, at)


## Los coches que están en la vía salen despedidos como Wreck; las vías se desvanecen.
func _derail(tr: Train, at: Vector2) -> void:
	tr.crashed = true
	tr.fade = 0.6
	var wp := tr.weapon
	var boom := wp.g("crash_radius", 60.0) * float(stats["area"]) * 0.7
	for k in tr.cars:
		var d := car_dist(tr, k)
		if d < -tr.car_len or d > tr.total + tr.car_len:
			continue  # aún en el túnel (fuera de pantalla) o ya se fue
		if wrecks.size() >= MAX_WRECKS:
			break
		var wr := Wreck.new()
		wr.weapon = wp
		wr.pos = track_pos(tr, d)
		var fwd := track_dir(tr, d)
		var nrm := Vector2(-fwd.y, fwd.x)
		var away := (wr.pos - at)
		away = away / maxf(1.0, away.length())
		# siguen por inercia, se abren hacia los lados y saltan
		wr.vel = fwd * tr.speed * rng.randf_range(0.3, 0.7) + nrm * rng.randf_range(-140.0, 140.0) + away * 90.0
		wr.vz = rng.randf_range(150.0, 260.0)
		wr.rot = fwd.angle()
		wr.spin = rng.randf_range(-7.0, 7.0)
		wr.fuse = 0.7 + 0.16 * float(k) + rng.randf_range(0.0, 0.25)
		wr.loco = k == 0
		wr.damage = tr.damage * 0.5
		wr.boom = boom
		wr.radius = tr.car_len * 0.4
		wr.scale = tr.scale
		wr.kb = tr.kb
		wr.hits[0] = true  # evita un diccionario vacío compartido
		wrecks.append(wr)


func _update_wrecks(dt: float) -> void:
	var i := 0
	while i < wrecks.size():
		var wr := wrecks[i]
		# salto con gravedad y rebote amortiguado
		wr.vz -= 900.0 * dt
		wr.z += wr.vz * dt
		if wr.z <= 0.0:
			wr.z = 0.0
			wr.vz = -wr.vz * 0.45 if wr.vz < -70.0 else 0.0
			wr.vel *= exp(-3.5 * dt)  # rozamiento al arrastrarse
			wr.spin *= exp(-3.0 * dt)
		else:
			wr.vel *= exp(-0.6 * dt)
		wr.pos += wr.vel * dt
		wr.rot += wr.spin * dt
		if wr.vel.length_squared() > 3600.0:
			# atropella al pasar (una vez a cada uno)
			for e in enemies_in_circle(wr.pos, wr.radius):
				if wr.hits.has(e_uid[e] + 1):
					continue
				wr.hits[e_uid[e] + 1] = true
				damage_enemy(e, wr.damage, wr.weapon.id, wr.vel.normalized() * wr.kb)
		wr.fuse -= dt
		if wr.fuse <= 0.0:
			blast(wr.pos, wr.boom, wr.damage * 2.0 * wr.weapon.g("crash_damage", 3.0) * 0.6, wr.weapon.id, wr.kb, FX_EXPLO)
			wrecks[i] = wrecks[wrecks.size() - 1]
			wrecks.pop_back()
		else:
			i += 1


## Se divide al golpear: `fork` trozos en abanico desde `at`, más pequeños y
## flojos, que ya no se dividen.
func _fork(s: Shot, at: Vector2) -> void:
	var n := s.fork
	s.fork = 0
	var base := s.vel.normalized() if s.vel.length_squared() > 0.01 else s.dir0
	for k in n:
		var a := (float(k) - float(n - 1) * 0.5) * 0.55
		var c := spawn_shot(s.weapon, at, base.rotated(a) * maxf(s.speed, 120.0), s.damage * 0.6, 1,
			s.life0 * 0.6, s.area0 * 0.75, s.kb)
		c.fork = 0
		c.hits = s.hits.duplicate()


# ---------------------------------------------------------------------------
# Zonas en el suelo y efectos visuales
# ---------------------------------------------------------------------------

## Crea una zona del arma `w` (si se pasa de MAX_ZONES, reutiliza la más vieja).
func spawn_zone(w: Weapon, mode: int, pos: Vector2, radius: float, life: float) -> Zone:
	var z: Zone
	if zones.size() >= MAX_ZONES:
		z = zones[0]
		z.weapon.live -= 1
		if z.mode == Z_HIVE:
			z.weapon.hives -= 1
		zones.remove_at(0)
	else:
		z = _zone_pool.pop_back() if not _zone_pool.is_empty() else Zone.new()
	z.weapon = w
	z.mode = mode
	z.pos = pos
	z.radius = radius
	z.r_now = radius
	z.damage = w.damage(self)
	z.kb = w.g("knockback")
	# estadística "duration": lo que se queda en el suelo dura más (no los
	# golpes del cielo ni los anillos, que son instantes; ni los aliados, fijos)
	if mode != Z_STRIKE and mode != Z_NOVA and mode != Z_PET:
		life *= float(stats["duration"])
	z.life = life
	z.life0 = maxf(0.01, life)
	z.t = 0.0
	z.tick = 0.4
	z.slow = 0.0
	z.trigger = 10.0
	z.child = 0
	z.done = false
	z.hits.clear()
	z.fixed = false
	z.persist = false
	z.pull = 0.0
	z.explode = 0.0
	z.burst = 4.0
	z.target = -1
	z.target_uid = -1
	z.seed = 0.0
	z.vel = Vector2.ZERO
	z.star = false
	z.lay = 0.6
	w.live += 1
	zones.append(z)
	return z


func _explode(z: Zone) -> void:
	z.done = true
	for e in enemies_in_circle(z.pos, z.radius):
		damage_enemy(e, z.damage, z.weapon.id, (e_pos[e] - z.pos).normalized() * z.kb)
	if not add_debris(z.weapon, z.pos, z.radius):
		add_fx(FX_BOOM, PackedVector2Array([z.pos, Vector2(z.radius, 0)]), 0.25)


func _update_zones(dt: float) -> void:
	var i := 0
	var born: Array[Zone] = []
	_lures.clear()
	_lure_r2.clear()
	while i < zones.size():
		var z := zones[i]
		z.life -= dt
		match z.mode:
			Z_PUDDLE, Z_TRAIL:
				z.t -= dt
				if z.t <= 0.0:
					z.t = z.tick
					for e in enemies_in_circle(z.pos, z.radius):
						damage_enemy(e, z.damage, z.weapon.id)
						if z.slow > 0.0:
							slow_enemy(e, z.slow, z.tick + 0.15)
			Z_MINE:
				if z.done:
					pass
				elif z.t > 0.0:
					z.t -= dt
				elif ((_frame + i) & 1) == 0 and not enemies_in_circle(z.pos, z.trigger).is_empty():
					_explode(z)
					if z.persist:
						# macetón: sigue ahí y se rearma
						z.done = false
						z.t = z.tick
					else:
						z.life = 0.25
						for k in z.child:
							born.append(z)
			Z_STRIKE:
				if not z.done:
					z.t -= dt
					if z.t <= 0.0:
						_explode(z)
						for k in z.child:
							born.append(z)
			Z_NOVA:
				# el anillo sigue al jugador (salvo "remote") y crece; golpea una vez a cada uno
				if not z.fixed:
					z.pos = ppos
				var grow := z.radius / z.life0
				z.r_now = minf(z.radius, z.r_now + grow * dt)
				for e in enemies_in_circle(z.pos, z.r_now):
					var uid := e_uid[e]
					if z.hits.has(uid):
						continue
					var dv := e_pos[e] - z.pos
					if dv.length() < z.r_now - 14.0:
						continue
					z.hits[uid] = true
					damage_enemy(e, z.damage, z.weapon.id, dv.normalized() * z.kb)
			Z_TURRET:
				_update_turret(z, dt)
			Z_PET:
				_update_pet(z, dt)
			Z_VORTEX when z.star:
				_update_star(z, dt)
			Z_VORTEX:
				# atrae a todo lo de dentro hacia el centro y daña cada "tick" s
				var pull := z.pull * dt
				z.t -= dt
				var tick := z.t <= 0.0
				if tick:
					z.t = z.tick
				for e in enemies_in_circle(z.pos, z.radius):
					if type_breakable[e_type[e]] == 1:
						continue
					var dv := z.pos - e_pos[e]
					var dl := dv.length()
					if dl > 3.0:
						e_pos[e] += dv * (minf(dl - 2.0, pull) / dl)
					if tick:
						damage_enemy(e, z.damage, z.weapon.id)
			Z_HIVE:
				# el panal crece celda a celda; lo de dentro se queda pegado y le pican
				z.r_now = z.radius * clampf((z.life0 - z.life) / maxf(0.05, z.lay), 0.15, 1.0)
				z.t -= dt
				if z.t <= 0.0:
					z.t = z.tick
					for e in enemies_in_circle(z.pos, z.r_now):
						damage_enemy(e, z.damage, z.weapon.id)
						if z.slow > 0.0:
							slow_enemy(e, z.slow, z.tick + 0.2)
			Z_DECOY:
				_lures.append(z.pos)
				_lure_r2.append(z.trigger * z.trigger)
				z.t -= dt
				if z.t <= 0.0:
					z.t = z.tick
					for e in enemies_in_circle(z.pos, z.radius):
						damage_enemy(e, z.damage, z.weapon.id, (e_pos[e] - z.pos).normalized() * z.kb)
		if z.life <= 0.0:
			if z.explode > 0.0 and z.mode == Z_VORTEX and z.star:
				# la estrella estalla en sus seis puntas y en el centro
				var pts := star_points(z)
				for p in pts:
					blast(p, z.explode * 0.45, z.damage * z.burst * 0.5, z.weapon.id, z.kb + 60.0, FX_BOOM)
				blast(z.pos, z.explode, z.damage * z.burst, z.weapon.id, z.kb + 80.0, FX_STAR)
				fx[fx.size() - 1].pts.append(Vector2(star_angle(z), 0.0))
			elif z.explode > 0.0 and z.mode == Z_HIVE:
				# el panal revienta celda a celda (FX_HIVE: miel y abejas)
				blast(z.pos, z.explode, z.damage * z.burst, z.weapon.id, z.kb + 60.0, FX_HIVE)
				fx[fx.size() - 1].pts.append(Vector2(z.radius, z.seed))
			elif z.explode > 0.0 and (z.mode == Z_VORTEX or z.mode == Z_DECOY):
				blast(z.pos, z.explode, z.damage * z.burst, z.weapon.id, z.kb + 80.0)
			z.weapon.live -= 1
			if z.mode == Z_HIVE:
				z.weapon.hives -= 1
			zones.remove_at(i)
			_zone_pool.append(z)
		else:
			i += 1
	# minas hijas (Caja B): sobres pequeños alrededor de la explosión, sin más hijas.
	# Golpes en racimo (strike + cluster): trozos que caen alrededor del primero.
	for k in born.size():
		var src := born[k]
		if src.mode == Z_STRIKE:
			var q := src.pos + Vector2.RIGHT.rotated(rng.randf() * TAU) * src.radius * rng.randf_range(0.9, 1.8)
			var st := spawn_zone(src.weapon, Z_STRIKE, q, src.radius * 0.6, 0.3 + 0.1 * k + 0.25)
			st.t = 0.3 + 0.1 * k
			st.damage = src.damage * 0.5
			continue
		var c := spawn_zone(src.weapon, Z_MINE, src.pos + Vector2.RIGHT.rotated(rng.randf() * TAU) * src.radius * 0.8,
			src.radius * 0.6, 6.0)
		c.damage = src.damage * 0.5
		c.trigger = src.trigger
		c.t = 0.3


## Estrella de seis puntas (vortex + star): dos triángulos que se trazan trazo a
## trazo en STAR_DRAW s (triángulo A y luego B), giran y laten. Atrae a los de
## dentro hacia el trazo más cercano y daña cada "tick" s a los que están encima.
func _update_star(z: Zone, dt: float) -> void:
	var pts := star_points(z)
	var drawn := star_drawn(z)
	var pull := z.pull * dt
	z.t -= dt
	var tick := z.t <= 0.0
	if tick:
		z.t = z.tick
	var w2 := STAR_WIDTH * float(stats["area"])
	var reach := z.radius * 1.15 + w2
	for e in enemies_in_circle(z.pos, reach):
		if type_breakable[e_type[e]] == 1:
			continue
		var p := e_pos[e]
		var best := INF
		var bq := p
		for k in drawn:
			var q := Geometry2D.get_closest_point_to_segment(p, pts[STAR_SEG[k * 2]], pts[STAR_SEG[k * 2 + 1]])
			var d := p.distance_squared_to(q)
			if d < best:
				best = d
				bq = q
		if best == INF:
			continue
		var dl := sqrt(best)
		if dl > 2.0:
			p += (bq - p) * (minf(dl - 1.0, pull) / dl)
			e_pos[e] = p
		if tick and dl <= w2 + e_rad[e]:
			damage_enemy(e, z.damage, z.weapon.id)


## Pares de vértices de cada trazo de la estrella, en el orden en que se dibujan.
const STAR_SEG := [0, 1, 1, 2, 2, 0, 3, 4, 4, 5, 5, 3]


func star_angle(z: Zone) -> float:
	return z.seed + (z.life0 - z.life) * STAR_SPIN


## Radio de la estrella ahora: crece al trazarse y luego late.
func star_radius(z: Zone) -> float:
	var age := z.life0 - z.life
	return z.radius * (1.0 + 0.06 * sin(age * 7.0)) * (0.85 + 0.15 * clampf(age / STAR_DRAW, 0.0, 1.0))


## Trazos ya dibujados (0..6).
func star_drawn(z: Zone) -> int:
	return clampi(int(ceil((z.life0 - z.life) / STAR_DRAW * 6.0)), 0, 6)


## Vértices: 0-2 el triángulo que apunta arriba, 3-5 el que apunta abajo.
func star_points(z: Zone) -> PackedVector2Array:
	var a := star_angle(z) - PI * 0.5
	var r := star_radius(z)
	var out := PackedVector2Array()
	for k in 3:
		out.append(z.pos + Vector2.RIGHT.rotated(a + TAU * k / 3.0) * r)
	for k in 3:
		out.append(z.pos + Vector2.RIGHT.rotated(a + PI + TAU * k / 3.0) * r)
	return out


# ---------------------------------------------------------------------------
# Estelas de agua (Weapon._line_body con "wake")
# ---------------------------------------------------------------------------

func spawn_wake(w: Weapon, start: Vector2, dir: Vector2, life: float, width: float, slow: float) -> Wake:
	if wakes.size() >= MAX_WAKES:
		wakes.remove_at(0)
	var wk := Wake.new()
	wk.weapon = w
	wk.dir = dir
	wk.life = life * float(stats["duration"])
	wk.width = width
	wk.slow = slow
	wk.pts.append(start)
	wk.born.append(time)
	wakes.append(wk)
	return wk


## Quita los trozos viejos y, cada WAKE_TICK s, frena a los que pisan la estela
## (solo los trozos cerca de la pantalla).
func _update_wakes(dt: float) -> void:
	_wake_t -= dt
	var tick := _wake_t <= 0.0
	if tick:
		_wake_t = WAKE_TICK
	var near := Rect2(ppos - screen_half - Vector2(80, 80), (screen_half + Vector2(80, 80)) * 2.0)
	var i := 0
	while i < wakes.size():
		var wk := wakes[i]
		var old := 0
		while old < wk.born.size() and time - wk.born[old] > wk.life:
			old += 1
		if old > 0:
			wk.pts = wk.pts.slice(old)
			wk.born = wk.born.slice(old)
		if wk.pts.is_empty() and not wk.open:
			wakes.remove_at(i)
			continue
		if tick:
			for k in wk.pts.size():
				var p := wk.pts[k]
				if not near.has_point(p):
					continue
				# se abre con los años: lo viejo es más ancho
				var r := wk.width * (0.7 + 0.6 * clampf((time - wk.born[k]) / wk.life, 0.0, 1.0))
				for e in enemies_in_circle(p, r):
					slow_enemy(e, wk.slow, WAKE_TICK + 0.25)
		i += 1


## Torreta: dispara cada "rate" s al rival más cercano a "range" px; con "heal",
## te cura mientras estés a su lado.
func _update_turret(z: Zone, dt: float) -> void:
	var wp := z.weapon
	var heal_ps := wp.g("heal")
	if heal_ps > 0.0 and ppos.distance_squared_to(z.pos) < z.radius * z.radius:
		heal(heal_ps * dt)
	z.t -= dt
	if z.t > 0.0:
		return
	z.t = z.tick
	var t := nearest_in(z.pos, wp.g("range", 160.0) * float(stats["area"]))
	if t >= 0:
		z.vel = (e_pos[t] - z.pos).normalized()
		# "fan": ejemplares extra abiertos en abanico
		var fan := maxi(1, int(wp.g("fan", 1)))
		for k in fan:
			# el primero va recto al objetivo; los demás, alternando a cada lado
			wp.shoot(self, z.pos, z.vel.rotated(float((k + 1) / 2) * (1.0 if k % 2 == 1 else -1.0) * 0.22))
	else:
		z.t = 0.2


## Aliado: persigue al rival más cercano (sin alejarse más de "range" px de ti),
## muerde a lo que toca cada "hit_interval" s y vuelve contigo si no hay nadie.
func _update_pet(z: Zone, dt: float) -> void:
	var wp := z.weapon
	if not weapons.has(wp):
		z.life = 0.0  # el arma ya no está (fusionada o quitada)
		return
	var reach := wp.g("range", 150.0) * float(stats["area"])
	z.t -= dt
	if z.t <= 0.0:
		z.t = 0.25
		var t := nearest_in(z.pos, 90.0)
		if t < 0:
			t = nearest_in(ppos, reach)
		z.target = t
		z.target_uid = e_uid[t] if t >= 0 else -1
	var goal := ppos + Vector2.RIGHT.rotated(time * 1.6 + z.seed) * 18.0
	var t := z.target
	if t >= 0 and t < e_count and e_uid[t] == z.target_uid and e_hp[t] > 0.0 \
			and ppos.distance_squared_to(e_pos[t]) < reach * reach * 1.7:
		goal = e_pos[t]
	var old := z.pos
	z.pos = z.pos.move_toward(goal, wp.g("speed", 120.0) * dt)
	if ppos.distance_squared_to(z.pos) > reach * reach * 2.6:
		z.pos = ppos  # se ha quedado muy atrás: vuelve contigo
	if z.pos != old:
		z.vel = (z.pos - old).normalized()
	var interval := wp.g("hit_interval", 0.5)
	var dmg := -1.0
	for e in enemies_in_circle(z.pos, z.radius):
		var uid := e_uid[e]
		if float(z.hits.get(uid, -1.0)) > time:
			continue
		if dmg < 0.0:
			dmg = wp.damage(self)
		z.hits[uid] = time + interval
		damage_enemy(e, dmg, wp.id, (e_pos[e] - z.pos).normalized() * z.kb)
	if z.hits.size() > 96:
		z.hits.clear()


## Efecto visual breve (no afecta a la simulación).
## Explosión propia del arma (billetes, tierra...). false si el arma no tiene.
func add_debris(wp: Weapon, pos: Vector2, radius: float) -> bool:
	var style := DEBRIS.find(str(wp.def.get("fx", "")))
	if style < 0:
		return false
	add_fx(FX_DEBRIS, PackedVector2Array([pos, Vector2(radius, style)]), 0.45)
	return true


func add_spark(pos: Vector2, col: Color) -> void:
	if spark_pos.size() < MAX_SPARKS:
		spark_pos.append(pos)
		spark_t.append(0.18)
		spark_col.append(col)
		return
	_spark_i = (_spark_i + 1) % MAX_SPARKS
	spark_pos[_spark_i] = pos
	spark_t[_spark_i] = 0.18
	spark_col[_spark_i] = col


func add_fx(kind: int, pts: PackedVector2Array, secs: float) -> void:
	if fx.size() >= 64:
		fx.remove_at(0)
	var f := Fx.new()
	f.kind = kind
	f.pts = pts
	f.t = secs
	f.t0 = secs
	fx.append(f)


func _update_fx(dt: float) -> void:
	for k in spark_t.size():
		spark_t[k] -= dt
	var i := 0
	while i < fx.size():
		fx[i].t -= dt
		if fx[i].t <= 0.0:
			fx.remove_at(i)
		else:
			i += 1


# ---------------------------------------------------------------------------
# Papeletas (votos = experiencia) y objetos del mapa (data/pickups)
# ---------------------------------------------------------------------------

## Suelta el objeto `id` si no se pasa de su "limit" en el suelo. Devuelve si lo ha soltado.
func drop_pickup(id: String, pos: Vector2) -> bool:
	if not ptype_kind.has(id):
		return false
	var k: int = ptype_kind[id]
	var lim := int(ptypes[k - 1].get("limit", 0))
	if lim > 0:
		var n := 0
		for i in g_count:
			if g_kind[i] == k:
				n += 1
		if n >= lim:
			return false
	drop_gem(pos, 0, k)
	return true


## Cantidad de objetos `id` en el suelo.
func pickups_on_floor(id: String) -> int:
	var k: int = ptype_kind.get(id, -1)
	var n := 0
	for i in g_count:
		if g_kind[i] == k:
			n += 1
	return n


## Aplica el efecto de un objeto del mapa (ver data/README.md, «Objetos del mapa»).
## `value`: lo que lleva ese objeto en concreto (las comisiones de un jefe).
func collect_pickup(id: String, value := 0) -> void:
	var p: Dictionary = ptypes[int(ptype_kind[id]) - 1]
	pickups_taken[id] = int(pickups_taken.get(id, 0)) + 1
	snd_pickups += 1
	match str(p["effect"]):
		"heal":
			heal(float(p.get("amount", 0)))
		"commission":
			commissions += value if value > 0 else int(p.get("amount", 1))
		"votes":
			add_xp(int(p.get("amount", 0)) + int(ceil(float(p.get("pct_next", 0.0)) * xp_next)))
		"level":
			for n in int(p.get("amount", 1)):
				add_xp(maxi(1, int(ceil((xp_next - xp) / maxf(0.01, float(stats["growth"]))))))
		"magnet":
			for i in g_count:
				if g_kind[i] == 0:
					g_mag[i] = 2
		"nuke":
			nuke(float(p.get("boss_pct", 0.2)))
		"freeze":
			freeze_t = maxf(freeze_t, float(p.get("duration", 8)))
		"invuln":
			shield_t = maxf(shield_t, float(p.get("duration", 10)))
		"chest":
			pending_chests += 1
			chest_opened.emit()
		"buff":
			var found := false
			for b in buffs:
				if str(b["id"]) == id:
					b["t"] = float(p.get("duration", 10))
					found = true
			if not found:
				buffs.append({"id": id, "stat": str(p["stat"]), "mult": float(p.get("mult", 1.0)),
					"add": float(p.get("add", 0.0)), "t": float(p.get("duration", 10))})
				_recompute_stats()
		"stat":
			var k := str(p["stat"])
			var before := float(stats["max_hp"])
			bonus_stats[k] = float(bonus_stats.get(k, 0.0)) + float(p.get("add", 0.0))
			_recompute_stats()
			hp = minf(float(stats["max_hp"]), hp + maxf(0.0, float(stats["max_hp"]) - before))
		"blast":
			var r := float(p.get("radius", 120)) * float(stats["area"])
			var dmg := float(p.get("damage", 100)) * might_now()
			for e in enemies_in_circle(ppos, r):
				if type_breakable[e_type[e]] == 0:
					damage_enemy(e, dmg, "", (e_pos[e] - ppos).normalized() * 220.0)
			add_fx(FX_BOOM, PackedVector2Array([ppos, Vector2(r, 0)]), 0.4)
			flash_t = maxf(flash_t, 0.15)
		"repel":
			repel_t = maxf(repel_t, float(p.get("duration", 8)))
			repel_r = float(p.get("radius", 64))
		"rain":
			var n := int(p.get("count", 20))
			var rad := float(p.get("radius", 150))
			for k in n:
				var a := TAU * k / maxf(1.0, n) + rng.randf_range(-0.2, 0.2)
				drop_gem(ppos + Vector2.RIGHT.rotated(a) * rng.randf_range(rad * 0.35, rad), int(p.get("value", 1)), 0)
	if p.has("announce"):
		announced.emit(str(p["announce"]))
	picked.emit(id)


## Moción de censura: tumba a los enemigos en pantalla (sus votos caen al suelo);
## los jefes solo pierden `boss_pct` de su vida máxima. Los rompibles no se tocan.
func nuke(boss_pct: float) -> void:
	flash_t = 0.3
	for i in e_count:
		if e_hp[i] <= 0.0 or type_breakable[e_type[i]] == 1:
			continue
		var d := (e_pos[i] - ppos).abs()
		if d.x > screen_half.x or d.y > screen_half.y:
			continue
		if etypes[e_type[i]]["boss"]:
			damage_enemy(i, e_maxhp[i] * boss_pct, "")
		else:
			e_hp[i] = 0.0
			_dead_any = true
			_on_death(i)


## Abre una urna pendiente: primero los chest_hooks, luego mejoras al azar de
## armas y pasivas que ya tienes (1, 3 o 5 según progression.chest.rolls). Si
## no queda nada que mejorar, aplica los objetos de chest.fallback.
## Devuelve {"count": n, "items": [{type, id, name, desc, icon, level}]}.
func open_chest() -> Dictionary:
	pending_chests = maxi(0, pending_chests - 1)
	var cfg: Dictionary = db.progression.get("chest", {})
	var n := 1
	var rolls: Array = cfg.get("rolls", [])
	var total := 0.0
	for r in rolls:
		total += _roll_weight(r)
	var pick := rng.randf() * total
	for r in rolls:
		pick -= _roll_weight(r)
		if pick <= 0.0:
			n = int(r.get("count", 1))
			break
	var items: Array = []
	for hook in chest_hooks:
		var got = hook.call(self)
		if got is Dictionary and not got.is_empty():
			items.append(got)
			break
	while items.size() < n:
		var pool := _owned_upgrades()
		if pool.is_empty():
			break
		var c: Dictionary = _weighted_pick(pool)
		if c["type"] == "weapon":
			add_weapon(str(c["id"]))
		elif c["type"] == "limit":
			apply_limit(str(c["id"]), str(c["opt"]))
		else:
			add_passive(str(c["id"]))
		c.erase("pw")
		items.append(c)
	if items.is_empty():
		for id in cfg.get("fallback", []):
			if ptype_kind.has(id):
				var p: Dictionary = ptypes[int(ptype_kind[id]) - 1]
				collect_pickup(id)
				items.append({"type": "pickup", "id": id, "name": str(p["name"]), "desc": str(p["description"]),
					"icon": str(p["sprite"]), "level": 0})
	check_ultra()
	return {"count": n, "items": items}


## Con suerte, las urnas de 3 y 5 mejoras salen más (su peso x suerte).
func _roll_weight(r: Dictionary) -> float:
	return float(r.get("weight", 1)) * (float(stats["luck"]) if int(r.get("count", 1)) > 1 else 1.0)


## Una mejora de la lista, con más peso lo que encaja con el personaje (afinidad).
func _weighted_pick(pool: Array) -> Dictionary:
	var total := 0.0
	for c in pool:
		total += affinity("passives" if c["type"] == "passive" else "weapons", str(c["id"])) * float(c.get("pw", 1.0))
	var r := rng.randf() * total
	for c in pool:
		r -= affinity("passives" if c["type"] == "passive" else "weapons", str(c["id"])) * float(c.get("pw", 1.0))
		if r <= 0.0:
			return c
	return pool[pool.size() - 1]


## Mejoras posibles de armas y pasivas que ya llevas (sin las que están al máximo).
func _owned_upgrades() -> Array:
	var out: Array = []
	for wp in weapons:
		if wp.level < wp.max_level():
			out.append({"type": "weapon", "id": wp.id, "level": wp.level + 1, "name": str(wp.def["name"]),
				"desc": str(wp.def["levels"][wp.level - 1].get("desc", "Mejora")), "icon": str(wp.def.get("icon", ""))})
	for pid in passives:
		var lv := int(passives[pid])
		if lv < db.passive_max_level(pid):
			var d: Dictionary = db.passives[pid]
			out.append({"type": "passive", "id": pid, "level": lv + 1, "name": str(d["name"]),
				"desc": str(d["description"]), "icon": str(d.get("icon", ""))})
	# limit break: cada arma al máximo cuenta como una mejora, repartida entre sus opciones
	for wp in weapons:
		var lcs := limit_choices(wp)
		for c in lcs:
			c["pw"] = 1.0 / lcs.size()
			out.append(c)
	return out


func drop_gem(pos: Vector2, value: int, kind: int) -> void:
	if kind == 0 and g_count >= int(db.progression.get("max_gems", 300)):
		# demasiadas en el suelo. Si hay papeletas olvidadas fuera de pantalla, la
		# más lejana se recicla: aparece aquí con sus votos y los nuevos (si no, el
		# suelo lleno de papeletas lejanas hacía que las bajas no soltaran nada).
		var far := -1
		var far_d := (GEM_RECYCLE_DIST + view_extra) * (GEM_RECYCLE_DIST + view_extra)
		for j in g_count:
			if g_kind[j] == 0 and g_mag[j] == 0:
				var d := ppos.distance_squared_to(g_pos[j])
				if d > far_d:
					far_d = d
					far = j
		if far >= 0:
			g_pos[far] = pos
			g_val[far] += value
			return
		# todas en pantalla: se suma a la papeleta más cercana
		var k := -1
		var best := INF
		for j in g_count:
			if g_kind[j] == 0:
				var d := pos.distance_squared_to(g_pos[j])
				if d < best:
					best = d
					k = j
					if d < 256.0:
						break
		if k >= 0:
			g_val[k] += value
			return
	if g_count >= g_pos.size():
		var cap := maxi(64, g_pos.size() * 2)
		g_pos.resize(cap)
		g_val.resize(cap)
		g_kind.resize(cap)
		g_mag.resize(cap)
	g_pos[g_count] = pos
	g_val[g_count] = value
	g_kind[g_count] = kind
	g_mag[g_count] = 0
	g_count += 1


func _update_gems(dt: float) -> void:
	var pr := float(stats["pickup"])
	var pr2 := pr * pr
	var i := 0
	while i < g_count:
		var to := ppos - g_pos[i]
		var d2 := to.length_squared()
		if g_mag[i] == 0 and d2 < pr2:
			g_mag[i] = 1
		if g_mag[i] >= 1:  # 1 = atraída; 2 = atraída por el folleto (más rápida)
			var d := sqrt(d2)
			if d < 8.0:
				var kind := g_kind[i]
				var val := g_val[i]
				g_count -= 1
				g_pos[i] = g_pos[g_count]
				g_val[i] = g_val[g_count]
				g_kind[i] = g_kind[g_count]
				g_mag[i] = g_mag[g_count]
				# después de quitarla: el efecto puede soltar o mover papeletas
				if kind == 0:
					add_xp(val)
				else:
					collect_pickup(str(ptypes[kind - 1]["id"]), val)
				continue
			g_pos[i] += to / d * minf(d, GEM_SPEED * (3.0 if g_mag[i] == 2 else 1.0) * dt)
		i += 1


## Aviso breve que flota en el mapa (solo visual), p. ej. «Retraso» de los trenes.
func add_note(text: String, pos: Vector2, secs := 1.8) -> void:
	if notes.size() >= MAX_NOTES:
		notes.pop_front()
	notes.append({"pos": pos, "text": text, "t": secs, "t0": secs})


func _add_number(p: Vector2, v: float) -> void:
	n_pos[_n_next] = p
	n_val[_n_next] = maxi(1, int(round(v)))
	n_t[_n_next] = 0.6
	_n_next = (_n_next + 1) % MAX_NUMBERS


## Resumen para la pantalla final.
func result() -> Dictionary:
	var dmg := {}
	for id in damage_dealt:
		dmg[id] = int(damage_dealt[id])
	return {
		"character": str(character["id"]), "stage": str(stage["id"]), "victory": victory,
		"time": time, "level": level, "kills": kills, "votes": votes, "damage": dmg,
		"weapons": weapons.map(func(w): return [w.id, w.level]),
		"passives": passives.duplicate(), "killer": killer, "pickups": pickups_taken.duplicate(),
		"commissions": commissions, "boss_kills": boss_kills,
		"endless": endless, "limit_break": limit_break, "slots_removed": slots_removed,
		"limit": weapons.filter(func(w): return w.lb_total() > 0).map(func(w): return [w.id, w.lb_total()]),
		"kills_by": kills_by.duplicate(), "fusions": fusions_made, "ultras": ultras_made,
		"revivals": revivals_used, "rerolls_used": rerolls_used,
	}
