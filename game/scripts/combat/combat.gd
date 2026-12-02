class_name Combat
extends RefCounted
## Nucleo de combate por turnos (sin UI). Emite senales; la UI solo pinta.

signal changed
signal message(text: String)
signal finished(victory: bool)

const VULNERABLE_MULT := 1.5

var player_data: PlayerData
var enemy_data: EnemyData
var rng := RandomNumberGenerator.new()

var hp: int
var block: int
var energy: int
var draw_pile: Array[CardData] = []
var hand: Array[CardData] = []
var discard_pile: Array[CardData] = []
var exhaust_pile: Array[CardData] = []

var enemy_hp: int
var enemy_block: int = 0
var enemy_strength: int = 0
var enemy_vulnerable: int = 0
var enemy_stunned: bool = false
var intent_index: int = 0

var turn: int = 0
var over: bool = false
var victory: bool = false
var player_turn: bool = false


func start(p: PlayerData, e: EnemyData, current_hp: int = -1) -> void:
	player_data = p
	enemy_data = e
	rng.randomize()
	hp = p.max_hp if current_hp < 0 else current_hp
	enemy_hp = e.max_hp
	draw_pile.assign(p.starting_deck)
	_shuffle(draw_pile)
	message.emit("%s aparece en escena." % e.display_name)
	_start_player_turn()


func current_intent() -> IntentData:
	if enemy_data.intents.is_empty():
		return null
	return enemy_data.intents[intent_index % enemy_data.intents.size()]


func intent_text() -> String:
	var it := current_intent()
	if it == null:
		return ""
	if enemy_stunned:
		return "Aturdido: pierde el turno"
	match it.kind:
		IntentData.Kind.ATTACK:
			var s := "Ataca: %d" % (it.value + enemy_strength)
			if it.hits > 1:
				s += " x%d" % it.hits
			return "%s (%s)" % [s, it.label]
		IntentData.Kind.BLOCK:
			return "Se protege: %d (%s)" % [it.value, it.label]
		_:
			return "Se crece: +%d fuerza (%s)" % [it.value, it.label]


func can_play(index: int) -> bool:
	return not over and player_turn and index >= 0 and index < hand.size() and hand[index].cost <= energy


func play_card(index: int) -> bool:
	if not can_play(index):
		return false
	var c := hand[index]
	hand.remove_at(index)
	energy -= c.cost
	message.emit("Juegas «%s»." % c.display_name)
	if c.damage > 0:
		for i in c.hits:
			_damage_enemy(c.damage)
	if c.apply_vulnerable > 0:
		enemy_vulnerable += c.apply_vulnerable
	if c.stun_enemy:
		enemy_stunned = true
		message.emit("%s se queda sin argumentos este turno." % enemy_data.display_name)
	block += c.block
	energy += c.energy_gain
	if c.draw > 0:
		draw_cards(c.draw)
	if c.exhaust:
		exhaust_pile.append(c)
	else:
		discard_pile.append(c)
	if enemy_hp <= 0:
		_end(true)
	changed.emit()
	return true


func end_turn() -> void:
	if over or not player_turn:
		return
	player_turn = false
	discard_pile.append_array(hand)
	hand.clear()
	_enemy_turn()
	if not over:
		_start_player_turn()
	changed.emit()


func draw_cards(n: int) -> void:
	for i in n:
		if draw_pile.is_empty():
			if discard_pile.is_empty():
				return
			draw_pile.assign(discard_pile)
			discard_pile.clear()
			_shuffle(draw_pile)
			message.emit("Se baraja el descarte.")
		hand.append(draw_pile.pop_back())


func _start_player_turn() -> void:
	turn += 1
	block = 0
	energy = player_data.energy_per_turn
	player_turn = true
	draw_cards(player_data.hand_size)
	changed.emit()


func _enemy_turn() -> void:
	enemy_block = 0
	if enemy_stunned:
		enemy_stunned = false
		message.emit("%s no puede actuar." % enemy_data.display_name)
	else:
		var it := current_intent()
		if it != null:
			match it.kind:
				IntentData.Kind.ATTACK:
					for i in it.hits:
						_damage_player(it.value + enemy_strength)
				IntentData.Kind.BLOCK:
					enemy_block += it.value
					message.emit("%s usa «%s» (+%d bloque)." % [enemy_data.display_name, it.label, it.value])
				IntentData.Kind.BUFF:
					enemy_strength += it.value
					message.emit("%s usa «%s» (+%d fuerza)." % [enemy_data.display_name, it.label, it.value])
		intent_index += 1
	if enemy_vulnerable > 0:
		enemy_vulnerable -= 1
	if hp <= 0:
		_end(false)


func _damage_enemy(amount: int) -> void:
	var dmg := amount
	if enemy_vulnerable > 0:
		dmg = int(floor(dmg * VULNERABLE_MULT))
	var absorbed := mini(enemy_block, dmg)
	enemy_block -= absorbed
	enemy_hp = maxi(0, enemy_hp - (dmg - absorbed))


func _damage_player(amount: int) -> void:
	var absorbed := mini(block, amount)
	block -= absorbed
	var through := amount - absorbed
	hp = maxi(0, hp - through)
	message.emit("%s te golpea: %d de daño (%d absorbido)." % [enemy_data.display_name, through, absorbed])


func _end(win: bool) -> void:
	over = true
	victory = win
	player_turn = false
	finished.emit(win)


func _shuffle(arr: Array[CardData]) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t := arr[i]
		arr[i] = arr[j]
		arr[j] = t
