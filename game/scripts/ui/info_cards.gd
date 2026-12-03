class_name InfoCards
extends RefCounted
## Fichas de detalle de armas y pasivas (para la pausa, la selección de
## candidato y la guía). Todo sale de los datos vía InfoText. Cada ficha se puede
## poner en un panel fijo o envolver como tooltip con `as_tooltip`.

const TIP_W := 196


## Ficha de un arma. level 0 = sin nivel (selección de candidato, guía).
## pstats: estadísticas del jugador para dar valores efectivos (o {}).
## extra: [texto, color] a añadir bajo la cabecera (p. ej. «Daño hecho: 1234»).
static func weapon(db: GameData, id: String, level: int, width: int, pstats: Dictionary = {}, extra: Array = []) -> VBoxContainer:
	var d: Dictionary = db.weapons.get(id, {})
	var v := _col()
	var tags: Array = []
	if d.get("ultra", false):
		tags.append("Ultra fusión")
	elif d.get("evolved", false):
		tags.append("Fusión")
	if level > 0 and not InfoText.is_fusion(d):
		tags.append("Nv %d/%d" % [level, db.weapon_max_level(id)])
	elif level == 0 and not InfoText.is_fusion(d):
		tags.append("%d niveles" % db.weapon_max_level(id))
	tags.append(str(InfoText.KIND_NAMES.get(str(d.get("kind", "")), d.get("kind", ""))))
	tags.append("Común" if InfoText.is_common(d) else _owner_name(db, d))
	v.add_child(_header(str(d.get("icon", "")), str(d.get("name", id)), " · ".join(tags), width,
		Color("c890e0") if d.get("ultra", false) else UI.C_GOLD))
	if not extra.is_empty():
		v.add_child(UI.label(str(extra[0]), false, extra[1] if extra.size() > 1 else UI.C_DIM))
	v.add_child(UI.styled(str(d.get("description", "")), "", width))
	var stats := InfoText.weapon_stats(d, maxi(1, level), pstats)
	if not stats.is_empty():
		var g := GridContainer.new()
		g.columns = 4
		g.add_theme_constant_override("h_separation", UI.S2)
		g.add_theme_constant_override("v_separation", 0)
		for s in stats:
			var k := UI.label(str(s[0]), false, UI.C_DIM)
			k.custom_minimum_size.x = 56
			g.add_child(k)
			var val := UI.label(str(s[1]), false, UI.C_TEXT)
			val.custom_minimum_size.x = (width - 2 * 56 - 3 * UI.S2) / 2.0
			g.add_child(val)
		v.add_child(g)
	if level > 0:
		var nx := UI.styled(InfoText.next_level_text(db, d, level), "", width)
		nx.add_theme_color_override("font_color", UI.C_BUFF)
		v.add_child(nx)
	_fusion_lines(v, InfoText.weapon_fusion_lines(db, id), width)
	return v


## Ficha de una pasiva al nivel `level` (0 = sin nivel).
static func passive(db: GameData, id: String, level: int, width: int) -> VBoxContainer:
	var p: Dictionary = db.passives.get(id, {})
	var v := _col()
	var mx := int(p.get("max_level", 1))
	var tag := "Mejora · Nv %d/%d" % [level, mx] if level > 0 else "Mejora · %d niveles" % mx
	v.add_child(_header(str(p.get("icon", "")), str(p.get("name", id)), tag, width, UI.C_GOLD))
	v.add_child(UI.styled(str(p.get("description", "")), "", width))
	if level > 0:
		v.add_child(UI.label("Ahora: " + InfoText.passive_effect(db, id, level), false, UI.C_TEXT))
		var nx := UI.styled("Nivel %d: %s" % [level + 1, InfoText.passive_effect(db, id, 1)] if level < mx else "Nivel máximo.", "", width)
		nx.add_theme_color_override("font_color", UI.C_BUFF)
		v.add_child(nx)
	_fusion_lines(v, InfoText.passive_fusion_lines(db, id), width)
	return v


## Envuelve una ficha en el marco de los tooltips del juego.
static func as_tooltip(card: Control) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box(UI.C_BG, UI.C_GOLD, 1, 6))
	p.add_child(card)
	return p


static func _col() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


static func _header(icon: String, title: String, sub: String, width: int, color: Color) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", UI.S2)
	var f := UI.panel(UI.C_PANEL, UI.C_BORDER, 2)
	f.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	f.add_child(UI.image(icon, 2))
	h.add_child(f)
	var t := VBoxContainer.new()
	t.add_theme_constant_override("separation", 1)
	var nm := UI.styled(title, "HeadingLabel", width - 44)
	nm.add_theme_color_override("font_color", color)
	t.add_child(nm)
	t.add_child(UI.styled(sub, "DimLabel", width - 44))
	h.add_child(t)
	return h


static func _fusion_lines(v: VBoxContainer, lines: Array, width: int) -> void:
	if lines.is_empty():
		return
	v.add_child(UI.label("Fusiones", false, UI.C_GOLD))
	for line in lines:
		v.add_child(UI.styled("· " + str(line), "DimLabel", width))


static func _owner_name(db: GameData, d: Dictionary) -> String:
	return "De " + str(db.characters.get(str(d.get("owner", "")), {}).get("name", d.get("owner", "")))
