class_name CardData
extends Resource
## Definicion de una carta (solo datos). Las cartas viven en res://data/cards/.

enum Type { ATTACK, SKILL }

@export var id: StringName
@export var display_name: String = ""
@export var cost: int = 1
@export var type: Type = Type.ATTACK
## Dano por golpe (0 = no ataca) y numero de golpes.
@export var damage: int = 0
@export var hits: int = 1
@export var block: int = 0
@export var draw: int = 0
@export var energy_gain: int = 0
## Turnos de "Vulnerable" que aplica al enemigo (recibe +50% de dano).
@export var apply_vulnerable: int = 0
## Si es true, el enemigo pierde su proxima accion.
@export var stun_enemy: bool = false
## Si es true, la carta se agota (no vuelve al descarte durante el combate).
@export var exhaust: bool = false
@export_multiline var description: String = ""
