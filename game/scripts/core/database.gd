extends Node
## Autoload "Database": datos del juego cargados al arrancar (ver GameData).

var data: GameData


func _ready() -> void:
	data = GameData.new().load_all()
	print("[Database] %d cartas, %d personajes, %d enemigos, %d actos (%d avisos, %d errores)" % [
		data.cards.size(), data.characters.size(), data.enemies.size(), data.acts.size(),
		data.warnings.size(), data.errors.size()])
