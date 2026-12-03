class_name FusionGuide
extends Overlay
## Guía de fusiones: todas las recetas (arma al máximo + compañera o pasiva →
## fusión) y las ultra fusiones, leídas de los datos. Filtro por candidato (y
## «Comunes» si hay fusiones de armas comunes). Marca las que el jugador ya ha
## conseguido alguna vez (Settings.discovered). Pasa el ratón por un icono para
## ver la ficha del arma; con el dedo, la receta ya trae todo el texto.

const LIST_W := 592
const ICON_BOX := Vector2(24, 24)

var _filter := ""  # "" = todas, id de personaje o "_common"
var _tabs: Dictionary = {}  # filtro -> Button
var _list: VBoxContainer
var _scroll: ScrollContainer
var _count: Label


func _ready() -> void:
	frame("Guía de fusiones")
	var db: GameData = Database.data
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", UI.S1)
	body.add_child(tabs)
	var filters: Array = [["", "Todas"]]
	for ch in db.character_list():
		filters.append([str(ch["id"]), str(ch.get("short_name", str(ch["name"]).split(" ")[0]))])
	for r in InfoText.fusion_recipes(db):
		if r["owner"] == "":
			filters.append(["_common", "Comunes"])
			break
	for f in filters:
		var key: String = f[0]
		var b := UI.button(str(f[1]), func(): _set_filter(key), 0, "GhostButton")
		tabs.add_child(b)
		_tabs[key] = b
	_count = UI.label("", false, UI.C_DIM)
	_count.position = Vector2(LIST_W - 200, 4)
	_count.size = Vector2(200, 12)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	body.add_child(_count)
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(0, 26)
	_scroll.size = Vector2(LIST_W, 250)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	body.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", UI.S1)
	_list.custom_minimum_size.x = LIST_W - 10
	_scroll.add_child(_list)


func _refresh() -> void:
	_set_filter(_filter)


func _first_focus() -> Control:
	return _tabs[_filter]


func _set_filter(key: String) -> void:
	_filter = key
	for k in _tabs:
		(_tabs[k] as Button).theme_type_variation = "PrimaryButton" if k == key else "GhostButton"
	for c in _list.get_children():
		c.queue_free()
	var db: GameData = Database.data
	var total := 0
	var got := 0
	var recipes := InfoText.fusion_recipes(db).filter(_matches)
	var ultras := InfoText.ultra_recipes(db).filter(_matches)
	if not recipes.is_empty():
		_list.add_child(_section("Fusiones", "Arma al nivel máximo + su compañera (a cualquier nivel) o su pasiva. Salen al subir de nivel y en las urnas."))
	for r in recipes:
		total += 1
		got += 1 if Settings.is_discovered(r["into"]) else 0
		_list.add_child(_recipe(db, r))
	if not ultras.is_empty():
		_list.add_child(_section("Ultra fusiones", "Con las armas específicas que pide al máximo cae una urna; la ultra va en un hueco extra. Las comunes no cuentan."))
	for u in ultras:
		total += 1
		got += 1 if Settings.is_discovered(u["id"]) else 0
		_list.add_child(_ultra(db, u))
	if total == 0:
		_list.add_child(UI.styled("No hay fusiones para este filtro.", "DimLabel"))
	_count.text = "Conseguidas: %d de %d" % [got, total]
	_scroll.scroll_vertical = 0


func _matches(r: Dictionary) -> bool:
	if _filter == "":
		return true
	if _filter == "_common":
		return r["owner"] == ""
	return r["owner"] == _filter


func _section(title: String, sub: String) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.add_child(UI.styled(title, "HeadingLabel"))
	v.add_child(UI.styled(sub, "DimLabel", LIST_W - 12))
	return v


func _recipe(db: GameData, r: Dictionary) -> Control:
	var known := Settings.is_discovered(r["into"])
	var row := _row_box(known, UI.C_GOLD)
	var icons := HBoxContainer.new()
	icons.add_theme_constant_override("separation", 2)
	icons.custom_minimum_size.x = 120
	icons.add_child(_weapon_icon(db, r["from"], UI.C_GOLD))
	icons.add_child(_op("+"))
	if r["with"] != "":
		icons.add_child(_weapon_icon(db, r["with"], UI.C_BORDER))
	if r["passive"] != "":
		if r["with"] != "":
			icons.add_child(_op("+"))
		icons.add_child(_passive_icon(db, r["passive"]))
	icons.add_child(_op("="))
	icons.add_child(_weapon_icon(db, r["into"], UI.C_GOLD, 2))
	row.get_child(0).add_child(icons)
	row.get_child(0).add_child(_text(db, r["into"], InfoText.recipe_requirement(db, r), known, "Fusión", UI.C_GOLD))
	return row


func _ultra(db: GameData, u: Dictionary) -> Control:
	var known := Settings.is_discovered(u["id"])
	var purple := Color("c890e0")
	var row := _row_box(known, purple)
	var icons := HBoxContainer.new()
	icons.add_theme_constant_override("separation", 0)
	icons.custom_minimum_size.x = 120
	var small := GridContainer.new()
	small.columns = 3
	small.add_theme_constant_override("h_separation", 1)
	small.add_theme_constant_override("v_separation", 1)
	for id in u["needs"]:
		small.add_child(_weapon_icon(db, id, UI.C_BORDER, 1, Vector2(16, 16)))
	icons.add_child(small)
	icons.add_child(_op("="))
	icons.add_child(_weapon_icon(db, u["id"], purple, 2))
	row.get_child(0).add_child(icons)
	row.get_child(0).add_child(_text(db, u["id"], InfoText.ultra_requirement(db, u), known, "Ultra fusión", purple))
	return row


## Fila: panel que se ajusta al texto y admite foco (para recorrer la lista con
## teclado o mando; la lista sigue al foco). Dentro, un HBox: iconos y texto.
func _row_box(known: bool, accent: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.focus_mode = Control.FOCUS_ALL
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.custom_minimum_size = Vector2(LIST_W - 12, 48)
	var sb := UI.box(Color(UI.C_PANEL, 0.95) if known else Color(UI.C_PANEL, 0.55), accent if known else UI.C_BORDER, 1, UI.S1)
	sb.border_width_left = 3
	sb.content_margin_left = UI.S2
	var sh := sb.duplicate()
	sh.bg_color = UI.C_PANEL_L
	sh.border_color = UI.C_GOLD
	p.add_theme_stylebox_override("panel", sb)
	p.focus_entered.connect(func(): p.add_theme_stylebox_override("panel", sh))
	p.focus_exited.connect(func(): p.add_theme_stylebox_override("panel", sb))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", UI.S3)
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_child(h)
	return p


func _text(db: GameData, id: String, req: String, known: bool, kind: String, accent: Color) -> Control:
	var d: Dictionary = db.weapons[id]
	var w := LIST_W - 12 - 120 - UI.S3 - UI.S2 - UI.S1 - 3
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", UI.S2)
	var nm := UI.label(str(d["name"]), false, accent)
	top.add_child(nm)
	var owner := "común" if InfoText.is_common(d) else str(db.characters.get(str(d.get("owner", "")), {}).get("name", ""))
	top.add_child(UI.label("%s · %s" % [kind, owner], false, UI.C_DIM))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	top.add_child(UI.label("Conseguida" if known else "Por descubrir", false, UI.C_BUFF if known else UI.C_DIM))
	top.custom_minimum_size.x = w
	v.add_child(top)
	v.add_child(UI.styled(req, "DimLabel", w))
	v.add_child(UI.styled("Mecánica: " + InfoText.mechanic_name(d), "DimLabel", w))
	var desc := str(d.get("description", ""))
	for p in ["Fusión: ", "ULTRA: "]:
		if desc.begins_with(p):
			desc = desc.trim_prefix(p)
			desc = desc.left(1).to_upper() + desc.substr(1)
	v.add_child(UI.styled(desc, "", w))
	for c in v.get_children():
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


func _op(t: String) -> Label:
	var l := UI.label(t, false, UI.C_DIM)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


func _weapon_icon(db: GameData, id: String, border: Color, scale := 1, min_size := ICON_BOX) -> Control:
	var d: Dictionary = db.weapons.get(id, {})
	var c := InfoChip.new().setup(str(d.get("icon", "")), "", border, 0, min_size if scale == 1 else Vector2(36, 36))
	c.focus_mode = Control.FOCUS_NONE
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.tip = func(): return InfoCards.as_tooltip(InfoCards.weapon(db, id, 0, InfoCards.TIP_W))
	return c


func _passive_icon(db: GameData, id: String) -> Control:
	var d: Dictionary = db.passives.get(id, {})
	var c := InfoChip.new().setup(str(d.get("icon", "")), "", UI.C_BLOCK, 0, ICON_BOX)
	c.focus_mode = Control.FOCUS_NONE
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.tip = func(): return InfoCards.as_tooltip(InfoCards.passive(db, id, 0, InfoCards.TIP_W))
	return c
