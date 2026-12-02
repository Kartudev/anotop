class_name PlayerData
extends Resource
## Parametros del jugador y mazo inicial.

@export var display_name: String = "Candidato"
@export var max_hp: int = 60
@export var energy_per_turn: int = 3
@export var hand_size: int = 5
@export var starting_deck: Array[CardData] = []
