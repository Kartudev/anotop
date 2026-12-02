class_name Combat
extends RefCounted
## Núcleo del combate (sin UI). Todo cambio de estado pasa por `_emit()`, que
## publica el evento en `bus` y después evalúa los triggers de los poderes.
##
## Uso:
##   var c := Combat.new(game_data)
##   c.bus.event_emitted.connect(...)   # antes de start() para no perder nada
##   c.setup(character_dict, deck, ["tertuliano"], hp, max_hp)
##   c.start()
##   c.play_card(c.hand[0], c.enemies[0]); c.end_turn()

signal changed
signal message(text: String)

const T := CombatEvent.Type
const MAX_ENEMIES := 5
const MAX_HAND := 10
const MAX_TRIGGER_DEPTH := 8
const VULNERABLE_MULT := 1.5
const WEAK_MULT := 0.75

var db: GameData
var bus := CombatEventBus.new()
var rng := RandomNumberGenerator.new()

var character: Dictionary
var player: Unit
var enemies: Array[Unit] = []
var draw_pile: Array[CardInstance] = []
var hand: Array[CardInstance] = []
var discard_pile: Array[CardInstance] = []
var exhaust_pile: Array[CardInstance] = []

var energy := 0
var energy_per_turn := 3
var hand_size := 5
var turn := 0
var over := false
var victory := false
var player_turn := false
var cards_played_this_turn := 0

var _depth := 0
var _uid := 0


func _init(data: GameData, seed_value := -1) -> void:
	db = data
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()


# ---------------------------------------------------------------------------
# Preparación
# ---------------------------------------------------------------------------

func setup(ch: Dictionary, deck: Array[CardInstance], enemy_ids: Array, current_hp := -1, max_hp := -1) -> void:
	character = ch
	player = Unit.new()
	player.is_player = true
	player.id = str(ch.get("id", "player"))
	player.display_name = str(ch.get("name", "Jugador"))
	player.max_hp = max_hp if max_hp > 0 else int(ch.get("max_hp", 60))
	player.hp = current_hp if current_hp > 0 else player.max_hp
	player.sprite_path = str(ch.get("portrait", ""))
	energy_per_turn = int(ch.get("energy", 3))
	hand_size = int(ch.get("hand_size", 5))
	draw_pile.assign(deck)
	_shuffle(draw_pile)
	for eid in enemy_ids:
		_spawn_enemy(str(eid))


func start() -> void:
	_emit(Ev.CombatStart.new())
	var st: Dictionary = character.get("starting_statuses", {})
	for s in st:
		change_status(player, str(s), int(st[s]), player)
	for e in enemies:
		_emit(Ev.UnitEv.new(T.ENEMY_SPAWNED, e))
	_choose_intents()
	_start_player_turn()
	changed.emit()


# ---------------------------------------------------------------------------
# Acciones del jugador
# ---------------------------------------------------------------------------

func can_play(c: CardInstance, target: Unit = null) -> bool:
	if over or not player_turn or c == null or not hand.has(c):
		return false
	if c.unplayable() or c.cost() > energy:
		return false
	if c.needs_target():
		return target != null and target.alive and not target.is_player
	return true


## Coste/energía permiten jugarla (sin mirar el objetivo). Para la UI.
func is_affordable(c: CardInstance) -> bool:
	return not over and player_turn and hand.has(c) and not c.unplayable() and c.cost() <= energy


func play_card(c: CardInstance, target: Unit = null) -> bool:
	if c != null and c.needs_target() and target == null and alive_enemies().size() == 1:
		target = alive_enemies()[0]
	if not can_play(c, target):
		return false
	hand.erase(c)
	if c.cost() > 0:
		spend_energy(c.cost(), "card_cost")
	cards_played_this_turn += 1
	message.emit("Juegas «%s»." % c.display_name())
	_emit(Ev.Card.new(T.CARD_PLAYED, c, "", "hand", "played", target))
	if c.type() == "power":
		var p := PowerInstance.new(c, player)
		player.powers.append(p)
		_emit(Ev.Power.new(T.POWER_ADDED, p))
	var ctx := _ctx(player, c, target, null, null)
	run_effects(c.effects(), ctx)
	if c.type() != "power":
		if c.exhausts():
			exhaust_pile.append(c)
			_emit(Ev.Card.new(T.CARD_EXHAUSTED, c, "exhaust", "hand", "played"))
		else:
			discard_pile.append(c)
	changed.emit()
	return true


func end_turn() -> void:
	if over or not player_turn:
		return
	player_turn = false
	_emit(Ev.Turn.new(T.PLAYER_TURN_END, player))
	if over:
		changed.emit()
		return
	for c: CardInstance in hand.duplicate():
		if c.ethereal():
			exhaust_card(c, "ethereal")
		else:
			discard_card(c, "end_of_turn")
	_decay_statuses(player)
	_enemy_phase()
	if not over:
		_choose_intents()
		_start_player_turn()
	changed.emit()


# ---------------------------------------------------------------------------
# Turnos
# ---------------------------------------------------------------------------

func _start_player_turn() -> void:
	if over:
		return
	turn += 1
	player_turn = true
	cards_played_this_turn = 0
	for p in player.powers:
		p.reset_turn()
	_reset_block(player)
	energy = 0
	gain_energy(energy_per_turn, "turn_start")
	_emit(Ev.Turn.new(T.PLAYER_TURN_START, player))
	draw_cards(hand_size)


func _enemy_phase() -> void:
	for e: Unit in enemies.duplicate():
		if over:
			return
		if not e.alive:
			continue
		for p in e.powers:
			p.reset_turn()
		_reset_block(e)
		_emit(Ev.Turn.new(T.ENEMY_TURN_START, e))
		if over or not e.alive:
			continue
		if e.status("stunned") > 0:
			message.emit("%s está aturdido y pierde el turno." % e.display_name)
			change_status(e, "stunned", -e.status("stunned"), null)
		else:
			var it := e.current_intent
			if not it.is_empty():
				message.emit("%s: «%s»." % [e.display_name, it.get("name", "")])
				run_effects(it.get("effects", []), _ctx(e, null, player, null, null))
		if over:
			return
		if e.alive:
			_emit(Ev.Turn.new(T.ENEMY_TURN_END, e))
			_decay_statuses(e)


func _reset_block(u: Unit) -> void:
	if u.block > 0:
		var b := u.block
		u.block = 0
		_emit(Ev.Block.new(T.BLOCK_LOST, u, b, "turn_start"))


func _decay_statuses(u: Unit) -> void:
	for id in u.statuses.keys():
		if not u.alive or over:
			return
		var def: Dictionary = db.statuses.get(id, {})
		if id == "regen":
			heal(u, u.status("regen"), u)
		if str(def.get("decay", "none")) == "turn_end":
			change_status(u, id, -1, null)


func _choose_intents() -> void:
	for e in enemies:
		if e.alive:
			_choose_intent(e)


func _choose_intent(e: Unit) -> void:
	var intents: Array = e.enemy_def.get("intents", [])
	if intents.is_empty():
		e.current_intent = {}
		return
	var idx := 0
	if str(e.enemy_def.get("pattern", "cycle")) == "random" and intents.size() > 1:
		idx = rng.randi_range(0, intents.size() - 1)
		if idx == e.intent_index:
			idx = (idx + 1) % intents.size()
		e.intent_index = idx
	else:
		idx = e.intent_index % intents.size()
		e.intent_index += 1
	e.current_intent = intents[idx]
	var pv := intent_preview(e)
	_emit(Ev.Intent.new(e, e.current_intent, int(pv.damage) * int(pv.times)))


## Lo que mostrará la UI sobre la intención: {kind, name, damage, times}.
func intent_preview(e: Unit) -> Dictionary:
	var it := e.current_intent
	var out := {"kind": str(it.get("intent", "unknown")), "name": str(it.get("name", "")), "damage": 0, "times": 0}
	if e.status("stunned") > 0:
		out.kind = "stunned"
		return out
	for fx in it.get("effects", []):
		if fx is Dictionary and str(fx.get("action", "")) == "damage":
			var ctx := _ctx(e, null, player, null, null)
			var amt := value(fx.get("amount", 0), ctx)
			if bool(fx.get("modifiers", true)):
				amt = calc_damage(e, player, amt)
			out.damage = amt
			out.times += maxi(1, value(fx.get("times", 1), ctx))
	return out


# ---------------------------------------------------------------------------
# Primitivas (todas emiten eventos)
# ---------------------------------------------------------------------------

func calc_damage(src: Unit, tgt: Unit, base: int) -> int:
	var d := float(base)
	if src != null:
		d += src.status("strength")
		if src.status("weak") > 0:
			d *= WEAK_MULT
	if tgt != null and tgt.status("vulnerable") > 0:
		d *= VULNERABLE_MULT
	return maxi(0, int(floor(d)))


func deal_damage(src: Unit, tgt: Unit, base: int, modifiers := true, card: CardInstance = null) -> void:
	if tgt == null or not tgt.alive or over:
		return
	var dmg := calc_damage(src, tgt, base) if modifiers else maxi(0, base)
	var blocked := mini(tgt.block, dmg)
	tgt.block -= blocked
	var lost := mini(tgt.hp, dmg - blocked)
	tgt.hp -= lost
	if blocked > 0:
		_emit(Ev.Block.new(T.BLOCK_LOST, tgt, blocked, "absorbed"))
	_emit(Ev.Damage.new(src, tgt, dmg, blocked, lost, card))
	if lost > 0:
		_emit(Ev.Hp.new(T.HP_LOST, tgt, lost, src))
	if modifiers and src != null and src != tgt and src.alive and tgt.status("thorns") > 0 and not over:
		deal_damage(tgt, src, tgt.status("thorns"), false)
	_check_death(tgt, src)


func lose_hp(u: Unit, amount: int, src: Unit = null) -> void:
	if not u.alive or amount <= 0 or over:
		return
	var lost := mini(u.hp, amount)
	u.hp -= lost
	_emit(Ev.Hp.new(T.HP_LOST, u, lost, src))
	_check_death(u, src)


func heal(u: Unit, amount: int, src: Unit = null) -> void:
	if not u.alive or amount <= 0:
		return
	var h := mini(amount, u.max_hp - u.hp)
	if h <= 0:
		return
	u.hp += h
	_emit(Ev.Hp.new(T.HEALED, u, h, src))


func gain_block(u: Unit, amount: int) -> void:
	if not u.alive or amount <= 0:
		return
	u.block += amount
	_emit(Ev.Block.new(T.BLOCK_GAINED, u, amount))


func gain_energy(n: int, why := "effect") -> void:
	if n <= 0:
		return
	energy += n
	_emit(Ev.Energy.new(T.ENERGY_GAINED, n, energy, why))


func spend_energy(n: int, why := "effect") -> void:
	n = mini(n, energy)
	if n <= 0:
		return
	energy -= n
	_emit(Ev.Energy.new(T.ENERGY_SPENT, n, energy, why))


func change_status(u: Unit, id: String, delta: int, src: Unit) -> void:
	if delta == 0 or u == null or not u.alive:
		return
	var before := u.status(id)
	var after := before + delta
	if not bool(db.statuses.get(id, {}).get("can_be_negative", false)):
		after = maxi(0, after)
	if after == before:
		return
	if after == 0:
		u.statuses.erase(id)
	else:
		u.statuses[id] = after
	if before == 0:
		_emit(Ev.Status.new(T.STATUS_APPLIED, u, id, before, after, src))
	_emit(Ev.Status.new(T.STATUS_CHANGED, u, id, before, after, src))
	if after == 0:
		_emit(Ev.Status.new(T.STATUS_REMOVED, u, id, before, after, src))


func draw_cards(n: int) -> void:
	for i in n:
		if over or hand.size() >= MAX_HAND:
			return
		if draw_pile.is_empty():
			if discard_pile.is_empty():
				return
			shuffle_discard_into_draw()
		var c: CardInstance = draw_pile.pop_back()
		hand.append(c)
		_emit(Ev.Card.new(T.CARD_DRAWN, c, "hand", "draw", "draw"))


func shuffle_discard_into_draw() -> void:
	var n := discard_pile.size()
	draw_pile.append_array(discard_pile)
	discard_pile.clear()
	_shuffle(draw_pile)
	_emit(Ev.Shuffle.new(n))


func discard_card(c: CardInstance, why := "effect") -> void:
	if not hand.has(c):
		return
	hand.erase(c)
	discard_pile.append(c)
	_emit(Ev.Card.new(T.CARD_DISCARDED, c, "discard", "hand", why))


func exhaust_card(c: CardInstance, why := "effect") -> void:
	var from := ""
	for pair in [["hand", hand], ["draw", draw_pile], ["discard", discard_pile]]:
		if (pair[1] as Array).has(c):
			(pair[1] as Array).erase(c)
			from = pair[0]
			break
	if from == "":
		return
	exhaust_pile.append(c)
	_emit(Ev.Card.new(T.CARD_EXHAUSTED, c, "exhaust", from, why))


func add_card(c: CardInstance, pile: String, why := "effect") -> void:
	if c == null:
		return
	var dest := pile
	match pile:
		"hand":
			if hand.size() >= MAX_HAND:
				dest = "discard"
				discard_pile.append(c)
			else:
				hand.append(c)
		"draw":
			draw_pile.insert(rng.randi_range(0, draw_pile.size()), c)
		_:
			dest = "discard"
			discard_pile.append(c)
	_emit(Ev.Card.new(T.CARD_ADDED, c, dest, "", why))


func upgrade_card(c: CardInstance, pile := "hand") -> void:
	if not c.can_upgrade():
		return
	c.set_upgraded(true)
	_emit(Ev.Card.new(T.CARD_UPGRADED, c, pile, pile, "effect"))


func spawn_enemy(id: String, src: Unit = null) -> Unit:
	if alive_enemies().size() >= MAX_ENEMIES:
		return null
	var u := _spawn_enemy(id)
	if u == null:
		return null
	_emit(Ev.UnitEv.new(T.ENEMY_SPAWNED, u, src))
	_choose_intent(u)
	return u


func _spawn_enemy(id: String) -> Unit:
	var d: Dictionary = db.enemies.get(id, {})
	if d.is_empty():
		push_error("Enemigo desconocido: " + id)
		return null
	var u := Unit.new()
	u.id = id
	u.display_name = str(d.get("name", id))
	u.max_hp = int(d.get("max_hp", 30))
	u.hp = u.max_hp
	u.enemy_def = d
	u.sprite_path = str(d.get("sprite", ""))
	_uid += 1
	u.uid = _uid
	var st: Dictionary = d.get("starting_statuses", {})
	for s in st:
		u.statuses[str(s)] = int(st[s])
	enemies.append(u)
	return u


func _check_death(u: Unit, src: Unit) -> void:
	if u.alive and u.hp <= 0:
		u.alive = false
		u.hp = 0
		u.block = 0
		_emit(Ev.UnitEv.new(T.UNIT_DIED, u, src))
		if u.is_player:
			_finish(false)
		elif alive_enemies().is_empty():
			_finish(true)


func _finish(win: bool) -> void:
	if over:
		return
	over = true
	victory = win
	player_turn = false
	_emit(Ev.CombatEnd.new(win))


# ---------------------------------------------------------------------------
# Efectos, objetivos, valores y condiciones (vocabulario de cartas)
# ---------------------------------------------------------------------------

func _ctx(owner: Unit, card: CardInstance, chosen: Unit, event: CombatEvent, power: PowerInstance) -> Dictionary:
	return {"owner": owner, "card": card, "chosen": chosen, "event": event, "power": power}


func run_effects(effects: Array, ctx: Dictionary) -> void:
	for fx in effects:
		if over:
			return
		if not (fx is Dictionary):
			continue
		var m := "_fx_" + str(fx.get("action", ""))
		if has_method(m):
			call(m, fx, ctx)
		else:
			push_warning("Acción de efecto desconocida: %s" % fx.get("action", ""))


## Nombres de acción implementados (para comprobar el vocabulario).
func implemented_actions() -> PackedStringArray:
	var out := PackedStringArray()
	for m in get_method_list():
		var n: String = m["name"]
		if n.begins_with("_fx_"):
			out.append(n.substr(4))
	return out


func alive_enemies() -> Array[Unit]:
	var out: Array[Unit] = []
	for e in enemies:
		if e.alive:
			out.append(e)
	return out


func opponents_of(u: Unit) -> Array[Unit]:
	if u == null or u.is_player:
		return alive_enemies()
	var out: Array[Unit] = []
	if player.alive:
		out.append(player)
	return out


func all_units() -> Array[Unit]:
	var out: Array[Unit] = []
	if player.alive:
		out.append(player)
	out.append_array(alive_enemies())
	return out


func targets(fx: Dictionary, ctx: Dictionary, default := "chosen_enemy") -> Array[Unit]:
	var t := str(fx.get("target", default))
	var owner: Unit = ctx.get("owner")
	var out: Array[Unit] = []
	match t:
		"self":
			if owner and owner.alive:
				out.append(owner)
		"player":
			if player.alive:
				out.append(player)
		"chosen_enemy":
			var c: Unit = ctx.get("chosen")
			if c != null and c.alive and owner != null and c.is_player != owner.is_player:
				out.append(c)
			else:
				out.append_array(_pick_random(opponents_of(owner)))
		"random_enemy":
			out.append_array(_pick_random(opponents_of(owner)))
		"all_enemies":
			out.append_array(opponents_of(owner))
		"all":
			out.append_array(all_units())
		"event_source", "event_target":
			var e: CombatEvent = ctx.get("event")
			if e != null:
				var u = e.field("source" if t == "event_source" else "target")
				if u == null and t == "event_target":
					u = e.field("unit")
				if u is Unit and u.alive:
					out.append(u)
	return out


func _pick_random(arr: Array[Unit]) -> Array[Unit]:
	var out: Array[Unit] = []
	if not arr.is_empty():
		out.append(arr[rng.randi_range(0, arr.size() - 1)])
	return out


## Resuelve un valor: número, referencia ("event.hp_lost") o
## {"ref": "...", "mult": 1, "add": 0, "min": x, "max": y}.
func value(v: Variant, ctx: Dictionary) -> int:
	if v is int or v is float:
		return int(v)
	if v is bool:
		return 1 if v else 0
	if v is String:
		var r = ref(v, ctx)
		if r is int or r is float:
			return int(r)
		if r is bool:
			return 1 if r else 0
		if r is String and r.is_valid_float():
			return int(r.to_float())
		return 0
	if v is Dictionary:
		var base := float(value(v.get("ref", v.get("value", 0)), ctx))
		base = base * float(v.get("mult", 1)) + float(v.get("add", 0))
		var out := int(floor(base))
		if v.has("min"):
			out = maxi(out, int(v["min"]))
		if v.has("max"):
			out = mini(out, int(v["max"]))
		return out
	return 0


## Lee una referencia con puntos. Devuelve null si no existe.
func ref(path: String, ctx: Dictionary) -> Variant:
	var parts := path.split(".")
	if parts.size() < 2:
		return path
	var head := parts[0]
	var rest := ".".join(parts.slice(1))
	match head:
		"event":
			var e: CombatEvent = ctx.get("event")
			if e == null:
				return null
			var f = e.field(parts[1])
			if parts.size() > 2:
				if f is Unit:
					return f.stat(".".join(parts.slice(2)))
				return null
			return f
		"owner", "self":
			var o: Unit = ctx.get("owner")
			return o.stat(rest) if o else null
		"player":
			return player.stat(rest)
		"combat":
			match rest:
				"turn":
					return turn
				"energy":
					return energy
				"hand":
					return hand.size()
				"draw_pile":
					return draw_pile.size()
				"discard_pile":
					return discard_pile.size()
				"exhaust_pile":
					return exhaust_pile.size()
				"enemies_alive":
					return alive_enemies().size()
				"cards_played_this_turn":
					return cards_played_this_turn
			return null
		"power":
			var p: PowerInstance = ctx.get("power")
			if p and rest == "stacks":
				return p.owner.power_stacks(p.card.id())
			return null
		"card":
			var c: CardInstance = ctx.get("card")
			if c == null:
				return null
			match rest:
				"cost":
					return c.cost()
				"upgraded":
					return c.upgraded
				"type":
					return c.type()
				"id":
					return c.id()
			return null
	return path


func check_conditions(conds: Variant, ctx: Dictionary) -> bool:
	if not (conds is Array):
		return true
	for c in conds:
		if not (c is Dictionary):
			continue
		if c.has("chance"):
			if rng.randf() >= float(c["chance"]):
				return false
			continue
		var l = _operand(c.get("left"), ctx)
		var r = _operand(c.get("right"), ctx)
		if not _compare(l, str(c.get("op", "==")), r, ctx):
			return false
	return true


func _operand(x: Variant, ctx: Dictionary) -> Variant:
	if x is String and x.contains("."):
		return ref(x, ctx)
	return x


func _compare(l: Variant, op: String, r: Variant, ctx: Dictionary) -> bool:
	if l is Unit or r is Unit:
		var u: Unit = l if l is Unit else r
		var other = r if l is Unit else l
		var eq := false
		var owner: Unit = ctx.get("owner")
		if other is Unit:
			eq = other == u
		else:
			match str(other):
				"player":
					eq = u.is_player
				"enemy":
					eq = not u.is_player
				"owner", "self":
					eq = u == owner
				"opponent":
					eq = owner != null and u.is_player != owner.is_player
				"any":
					eq = true
				_:
					eq = u.id == str(other)
		return eq if op == "==" else (not eq if op == "!=" else false)
	if l == null or r == null:
		var both_null: bool = (l == null) and (r == null)
		return both_null if op == "==" else (not both_null if op == "!=" else false)
	if l is bool or r is bool:
		var lb := _truthy(l)
		var rb := _truthy(r)
		return (lb == rb) if op == "==" else ((lb != rb) if op == "!=" else false)
	var ln = _num(l)
	var rn = _num(r)
	if ln != null and rn != null:
		match op:
			"==":
				return is_equal_approx(ln, rn)
			"!=":
				return not is_equal_approx(ln, rn)
			">":
				return ln > rn
			">=":
				return ln >= rn
			"<":
				return ln < rn
			"<=":
				return ln <= rn
		return false
	match op:
		"==":
			return str(l) == str(r)
		"!=":
			return str(l) != str(r)
	return false


func _truthy(v: Variant) -> bool:
	if v is bool:
		return v
	if v is String:
		return v.to_lower() in ["true", "1", "si", "sí", "yes"]
	if v is int or v is float:
		return v != 0
	return v != null


func _num(v: Variant) -> Variant:
	if v is int or v is float:
		return float(v)
	if v is String and v.is_valid_float():
		return v.to_float()
	return null


# --- Acciones (una función _fx_<acción> por cada acción del vocabulario) ---

func _fx_damage(fx: Dictionary, ctx: Dictionary) -> void:
	var times := maxi(1, value(fx.get("times", 1), ctx))
	var mods := bool(fx.get("modifiers", true))
	for i in times:
		for t in targets(fx, ctx, "chosen_enemy"):
			if over:
				return
			deal_damage(ctx.get("owner"), t, value(fx.get("amount", 0), ctx), mods, ctx.get("card"))


func _fx_block(fx: Dictionary, ctx: Dictionary) -> void:
	for t in targets(fx, ctx, "self"):
		var amt := value(fx.get("amount", 0), ctx)
		if bool(fx.get("modifiers", true)):
			amt += t.status("dexterity")
		gain_block(t, amt)


func _fx_heal(fx: Dictionary, ctx: Dictionary) -> void:
	for t in targets(fx, ctx, "self"):
		heal(t, value(fx.get("amount", 0), ctx), ctx.get("owner"))


func _fx_lose_hp(fx: Dictionary, ctx: Dictionary) -> void:
	for t in targets(fx, ctx, "self"):
		lose_hp(t, value(fx.get("amount", 0), ctx), ctx.get("owner"))


func _fx_draw(fx: Dictionary, ctx: Dictionary) -> void:
	draw_cards(value(fx.get("amount", 1), ctx))


func _fx_discard(fx: Dictionary, ctx: Dictionary) -> void:
	for i in value(fx.get("amount", 1), ctx):
		if hand.is_empty():
			return
		discard_card(hand[rng.randi_range(0, hand.size() - 1)], "effect")


func _fx_exhaust(fx: Dictionary, ctx: Dictionary) -> void:
	for i in value(fx.get("amount", 1), ctx):
		if hand.is_empty():
			return
		exhaust_card(hand[rng.randi_range(0, hand.size() - 1)], "effect")


func _fx_gain_energy(fx: Dictionary, ctx: Dictionary) -> void:
	gain_energy(value(fx.get("amount", 1), ctx), "effect")


func _fx_lose_energy(fx: Dictionary, ctx: Dictionary) -> void:
	spend_energy(value(fx.get("amount", 1), ctx), "effect")


func _fx_apply_status(fx: Dictionary, ctx: Dictionary) -> void:
	for t in targets(fx, ctx, "chosen_enemy"):
		change_status(t, str(fx.get("status", "")), value(fx.get("amount", 1), ctx), ctx.get("owner"))


func _fx_remove_status(fx: Dictionary, ctx: Dictionary) -> void:
	var id := str(fx.get("status", ""))
	for t in targets(fx, ctx, "self"):
		var n := value(fx.get("amount", 0), ctx)
		var cur := t.status(id)
		if n <= 0 or n > absi(cur):
			change_status(t, id, -cur, ctx.get("owner"))
		else:
			change_status(t, id, -n if cur > 0 else n, ctx.get("owner"))


func _fx_add_card(fx: Dictionary, ctx: Dictionary) -> void:
	for i in maxi(1, value(fx.get("amount", 1), ctx)):
		add_card(db.make_card(str(fx.get("card", "")), bool(fx.get("upgraded", false))), str(fx.get("pile", "hand")))


func _fx_upgrade(fx: Dictionary, ctx: Dictionary) -> void:
	var n := value(fx.get("amount", 1), ctx)
	var cands: Array[CardInstance] = []
	for c in hand:
		if c.can_upgrade():
			cands.append(c)
	_shuffle(cands)
	if n > 0 and cands.size() > n:
		cands.resize(n)
	for c in cands:
		upgrade_card(c, "hand")


func _fx_summon(fx: Dictionary, ctx: Dictionary) -> void:
	for i in maxi(1, value(fx.get("amount", 1), ctx)):
		spawn_enemy(str(fx.get("enemy", "")), ctx.get("owner"))


# ---------------------------------------------------------------------------
# Emisión + triggers de poderes
# ---------------------------------------------------------------------------

func _emit(e: CombatEvent) -> void:
	e.turn = turn
	bus.emit(e)
	_process_triggers(e)


func _process_triggers(e: CombatEvent) -> void:
	if _depth >= MAX_TRIGGER_DEPTH:
		push_warning("Cadena de triggers demasiado profunda; se corta en '%s'." % e.name())
		return
	_depth += 1
	var ename := e.name()
	var units: Array[Unit] = [player]
	units.append_array(enemies)
	for u in units:
		if u == null or not u.alive or u.hp <= 0:
			continue
		for p: PowerInstance in u.powers.duplicate():
			var trig := p.triggers()
			for i in trig.size():
				if over and e.type != T.COMBAT_END:
					break
				var t = trig[i]
				if not (t is Dictionary) or str(t.get("event", "")) != ename:
					continue
				var lim := int(t.get("limit_per_turn", 0))
				var used := int(p.uses_this_turn.get(i, 0))
				if lim > 0 and used >= lim:
					continue
				var ctx := _ctx(u, p.card, null, e, p)
				if not check_conditions(t.get("conditions", []), ctx):
					continue
				p.uses_this_turn[i] = used + 1
				p.total_triggers += 1
				_emit(Ev.Power.new(T.POWER_TRIGGERED, p, e))
				run_effects(t.get("effects", []), ctx)
	_depth -= 1


## Rompe referencias circulares (unidad <-> poder) al salir del combate.
func dispose() -> void:
	for u in [player] + Array(enemies):
		if u:
			u.powers.clear()
	bus.history.clear()


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
