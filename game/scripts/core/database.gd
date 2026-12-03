extends Node
## Autoload "Database": datos del juego cargados al arrancar (ver GameData).

var data: GameData


func _ready() -> void:
	data = GameData.new().load_all()
	print("[Database] %d personajes, %d armas, %d pasivas, %d enemigos, %d fases (%d avisos, %d errores)" % [
		data.characters.size(), data.weapons.size(), data.passives.size(), data.enemies.size(),
		data.stages.size(), data.warnings.size(), data.errors.size()])
