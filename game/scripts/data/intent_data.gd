class_name IntentData
extends Resource
## Una accion del patron de un enemigo (lo que se muestra como "intencion").

enum Kind { ATTACK, BLOCK, BUFF }

@export var label: String = ""
@export var kind: Kind = Kind.ATTACK
@export var value: int = 0
@export var hits: int = 1
