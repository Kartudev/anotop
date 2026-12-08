extends Node
## Autoload "Session": qué se ha elegido para la próxima partida, el resultado
## de la última y la navegación entre pantallas.

const SCENE_MENU := "res://scenes/menu.tscn"
const SCENE_SELECT := "res://scenes/character_select.tscn"
const SCENE_GAME := "res://scenes/game.tscn"
const SCENE_GAME_OVER := "res://scenes/game_over.tscn"
const SCENE_MAPS := "res://scenes/map_select.tscn"
const SCENE_SHOP := "res://scenes/shop.tscn"
const SCENE_ACHIEVEMENTS := "res://scenes/achievements.tscn"
const SCENE_LEADERBOARD := "res://scenes/leaderboard.tscn"

var character_id := ""
var stage_id := ""
## Resultado de la última partida (lo rellena la pantalla de juego).
var last_result: Dictionary = {}
## Atajos de desarrollo: elige solo las mejoras (--autopick) y no muere (--god).
var dev_autopick := false
var dev_god := false
var dev_start_time := 0.0
## Medidor de rendimiento en partida (--perf o F3): FPS, enemigos, coste del tick.
var dev_perf := false
## Fuerza el modo móvil (tope de enemigos de scaling.max_enemies_mobile): --lowend.
var dev_low_end := false
## Armas y pasivas iniciales de prueba ("id:nivel,id..."; --weapons, --passives).
var dev_weapons := ""
var dev_passives := ""
## Objetos del mapa que se sueltan alrededor del jugador al empezar ("id,id..."; --drop).
var dev_drops := ""
## Subidas de nivel pendientes al empezar (--levels=N), para probar la elección.
var dev_levels := 0


func _ready() -> void:
	Controls.register()


## Elige candidato y, si se da, mapa. Sin mapa se queda el elegido (si existe)
## o el primero.
func choose(char_id: String, stage := "") -> void:
	character_id = char_id
	var db: GameData = get_node("/root/Database").data
	if stage == "":
		stage = stage_id
	if not db.stages.has(stage):
		var list: Array = db.stage_list()
		stage = str(list[0]["id"]) if not list.is_empty() else ""
	stage_id = stage


func goto(path: String) -> void:
	get_tree().paused = false
	get_node("/root/UI").transition_to(path)
