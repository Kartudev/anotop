extends Control
## Tienda de mejoras permanentes (data/meta.json, autoload Meta). Una ficha por
## mejora (rejilla de 3 columnas, navegable con teclado/mando): icono de su
## estadística, nombre, efecto actual, compras (puntos) y precio. Pulsar la
## ficha compra (si llega la cartera). Abajo, reembolsar todo (pide confirmar
## con una segunda pulsación) y volver.

const COLS := 3
const CARD_W := 196
const CARD_H := 78
const TOP := 52

var cards: Array[Button] = []
var _wallet_l: Label
var _refund: Button
var _refund_armed := false
var _msg: Label
var _msg_t := 0.0


func _ready() -> void:
	Audio.screen("menu")
	add_child(UI.background("res://assets/backgrounds/menu.png", 0.82))
	var title := UI.styled("Tienda de favores", "TitleLabel")
	title.position = Vector2(UI.S4, UI.S2)
	add_child(title)
	var sub := UI.styled("Mejoras para siempre. Se pagan con las comisiones que sueltan los jefes.", "DimLabel")
	sub.position = Vector2(UI.S4, 34)
	add_child(sub)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", UI.S1)
	h.alignment = BoxContainer.ALIGNMENT_END
	h.position = Vector2(640 - 216, UI.S3)
	h.size = Vector2(200, 16)
	h.add_child(UI.image(str(Database.data.meta.get("currency", {}).get("icon", "")), 1))
	_wallet_l = UI.shadow_label("", true, UI.C_GOLD)
	h.add_child(_wallet_l)
	add_child(h)
	var db: GameData = Database.data
	var ups: Array = db.meta_upgrades()
	for i in ups.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(CARD_W, CARD_H)
		b.size = b.custom_minimum_size
		b.position = Vector2(UI.S4 + (i % COLS) * (CARD_W + 8), TOP + (i / COLS) * (CARD_H + 6))
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var id := str(ups[i]["id"])
		b.pressed.connect(func(): _buy(id))
		add_child(b)
		cards.append(b)
	for i in cards.size():
		var b := cards[i]
		if i % COLS > 0:
			b.focus_neighbor_left = cards[i - 1].get_path()
		if i % COLS < COLS - 1 and i + 1 < cards.size():
			b.focus_neighbor_right = cards[i + 1].get_path()
		if i >= COLS:
			b.focus_neighbor_top = cards[i - COLS].get_path()
		if i + COLS < cards.size():
			b.focus_neighbor_bottom = cards[i + COLS].get_path()
	var back := UI.button("Volver", func(): Session.goto(Session.SCENE_MENU), 80, "GhostButton")
	back.position = Vector2(UI.S4, 334)
	add_child(back)
	var play := UI.button("Jugar", func(): Session.goto(Session.SCENE_MAPS), 100, "PrimaryButton")
	play.position = Vector2(640 - 100 - UI.S4, 334)
	add_child(play)
	_refund = UI.button("", _on_refund, 190)
	_refund.position = Vector2(640 - 100 - UI.S4 - 190 - UI.S2, 334)
	add_child(_refund)
	_msg = UI.shadow_label("", false, UI.C_GOLD)
	_msg.position = Vector2(0, 318)
	_msg.size = Vector2(640, 12)
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_msg)
	_refresh()
	if not cards.is_empty():
		cards[0].grab_focus.call_deferred()


func _process(delta: float) -> void:
	if _msg_t > 0.0:
		_msg_t -= delta
		_msg.modulate.a = clampf(_msg_t, 0.0, 1.0)


func _say(text: String, color := UI.C_GOLD) -> void:
	_msg.text = text
	_msg.add_theme_color_override("font_color", color)
	_msg_t = 2.5


func _buy(id: String) -> void:
	var db: GameData = Database.data
	var u := db.meta_upgrade(id)
	if Meta.price(id) < 0:
		_say("%s ya está al máximo." % u["name"], UI.C_DIM)
		Audio.sfx("ui_cerrar")
	elif Meta.buy(id):
		_say("%s: ahora %s" % [u["name"], _effect(u, Meta.level(id))])
		Audio.sfx("nivel")
	else:
		_say("Te faltan %d comisiones." % (Meta.price(id) - Meta.commissions), UI.C_RED.lightened(0.3))
		Audio.sfx("ui_cerrar")
	_refund_armed = false
	_refresh()


func _on_refund() -> void:
	if Meta.spent() <= 0:
		_say("No hay nada que reembolsar.", UI.C_DIM)
		return
	if not _refund_armed:
		_refund_armed = true
		_refresh()
		return
	var back := Meta.refund_all()
	_refund_armed = false
	_say("Reembolsadas %d comisiones. Las mejoras vuelven a cero." % back)
	Audio.sfx("urna")
	_refresh()


## "+50 %" (o "-33 % de recarga" en las invertidas): lo que da con `lv` compras.
func _effect(u: Dictionary, lv: int) -> String:
	var m := Database.data.meta_mult(lv)
	if u.get("invert", false):
		return "x%s más rápido" % ("%.2f" % m).rstrip("0").rstrip(".").replace(".", ",")
	return "+%d %%" % int(round((m - 1.0) * 100.0))


func _refresh() -> void:
	var db: GameData = Database.data
	_wallet_l.text = str(Meta.commissions)
	var spent := Meta.spent()
	_refund.text = ("¿Seguro? Pulsa otra vez" if _refund_armed else "Reembolsar todo (%d)" % spent)
	_refund.disabled = spent <= 0
	var ups: Array = db.meta_upgrades()
	for i in cards.size():
		var u: Dictionary = ups[i]
		var b := cards[i]
		for c in b.get_children():
			c.queue_free()
		var id := str(u["id"])
		var lv := Meta.level(id)
		var mx := db.meta_max_level(id)
		var price := Meta.price(id)
		var sd: Dictionary = db.stats.get(str(u["stat"]), {})
		var icon_bg := UI.panel(Color(UI.C_BG, 0.9), UI.C_BORDER, 3)
		icon_bg.position = Vector2(6, 6)
		icon_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_bg.add_child(UI.image(str(sd.get("icon", "")), 2))
		b.add_child(icon_bg)
		var nm := UI.fit_label(str(u["name"]), CARD_W - 40, 1, UI.C_GOLD if lv > 0 else UI.C_TEXT)
		nm.position = Vector2(34, 6)
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(nm)
		var st := UI.label("%s: %s" % [sd.get("name", u["stat"]), _effect(u, lv) if lv > 0 else "sin mejorar"], false, UI.C_BUFF if lv > 0 else UI.C_DIM)
		st.position = Vector2(34, 18)
		st.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(st)
		var desc := UI.fit_label(str(u["description"]), CARD_W - 12, 2, UI.C_DIM)
		desc.position = Vector2(6, 34)
		desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(desc)
		# compras: un punto por compra posible
		for k in mx:
			var dot := UI.rect(Vector2(6 + k * 8, CARD_H - 12), Vector2(6, 6), UI.C_GOLD if k < lv else Color(UI.C_BORDER, 0.9))
			b.add_child(dot)
		var pl := UI.label("MÁX" if price < 0 else "%d" % price, false,
			UI.C_DIM if price < 0 else (UI.C_GOLD if Meta.commissions >= price else Color("e07070")))
		pl.position = Vector2(CARD_W - 60, CARD_H - 15)
		pl.size = Vector2(40, 12)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pl)
		if price >= 0:
			var ic := UI.image(str(db.meta.get("currency", {}).get("icon", "")), 1)
			ic.position = Vector2(CARD_W - 16, CARD_H - 16)
			b.add_child(ic)
