class_name CombatEventBus
extends RefCounted
## Bus de eventos de combate. Todo lo que ocurre en un combate pasa por aquí.
##
## - `event_emitted(e)` recibe todos los eventos (UI, log, estadísticas...).
## - `subscribe(tipo, callable)` para escuchar un tipo concreto.
## Los poderes de las cartas NO se suscriben aquí: Combat los evalúa tras cada
## emisión para poder controlar el orden y la recursión.

signal event_emitted(e: CombatEvent)

var _subs: Dictionary = {}  # Type -> Array[Callable]
## Historial del combate (útil para tests y estadísticas).
var history: Array[CombatEvent] = []
var keep_history := true


func subscribe(t: CombatEvent.Type, cb: Callable) -> void:
	if not _subs.has(t):
		_subs[t] = []
	_subs[t].append(cb)


func unsubscribe(t: CombatEvent.Type, cb: Callable) -> void:
	if _subs.has(t):
		_subs[t].erase(cb)


func emit(e: CombatEvent) -> void:
	if keep_history:
		history.append(e)
	event_emitted.emit(e)
	for cb in _subs.get(e.type, []):
		if cb.is_valid():
			cb.call(e)


func count(t: CombatEvent.Type) -> int:
	var n := 0
	for e in history:
		if e.type == t:
			n += 1
	return n
