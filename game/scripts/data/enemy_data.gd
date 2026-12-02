class_name EnemyData
extends Resource
## Definicion de un enemigo. El patron de intenciones se repite en bucle.

@export var id: StringName
@export var display_name: String = ""
@export var subtitle: String = ""
@export var max_hp: int = 40
@export var color: Color = Color.DARK_RED
@export var intents: Array[IntentData] = []
