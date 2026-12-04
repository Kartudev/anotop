class_name InfoCards
extends RefCounted
## Fichas de detalle de armas y pasivas (para la pausa, la selección de
## candidato y la guía). Todo sale de los datos vía InfoText. Cada ficha se puede
## poner en un panel fijo o envolver como tooltip con `as_tooltip`.

const TIP_W := 196
## Color de las mejoras de limit break (más allá del nivel máximo).
const C_LIMIT := Color("ff8a50")


## Ficha de un arma. level 0 = sin nivel (selección de candidato, guía).
## pstats: estadísticas del jugador para dar valores efectivos (o {}).
## extra: [texto, color] a añadir bajo la cabecera (p. ej. «Daño hecho: 1234»).
## lb: mejoras de limit break del arma (id de opción -> veces), si las lleva.
## w: la partida en curso (para sumar sus bajas al logro del arma), si la hay.
static func weapon(db: GameData, id: String, level: int, width: int, pstats: Dictionary = {}, extra: Array = [], lb: Dictionary = {}, w: World = null) -> VBoxContainer:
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
	tags.append(InfoText.mechanic_name(d))
	tags.append("Común" if InfoText.is_common(d) else _owner_name(db, d))
	v.add_child(_header(str(d.get("icon", "")), str(d.get("name", id)), " · ".join(tags), width,
		Color("c890e0") if d.get("ultra", false) else UI.C_GOLD))
	if not extra.is_empty():
		v.add_child(UI.label(str(extra[0]), false, extra[1] if extra.size() > 1 else UI.C_DIM))
	v.add_child(UI.styled(str(d.get("description", "")), "", width))
	if not lb.is_empty():
		v.add_child(UI.label("Limit break: " + InfoText.limit_summary(db, lb), false, C_LIMIT))
	var stats := InfoText.weapon_stats(d, maxi(1, level), pstats, lb, db.limit_options())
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
	var ml := InfoText.mastery_line(db, id, w)
	if not ml.is_empty():
		_add_text(v, str(ml[0]), width, UI.C_BUFF if ml[1] else C_LIMIT)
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


## Ficha de una opción de subida de nivel o de urna (`c` = una de
## World.build_choices() u open_chest()): qué cambia exactamente con ella (stats
## antes » después), descripción, mecánica y qué te falta para sus fusiones.
## ctx = InfoText.build_context(world) (con "applied": true si ya se aplicó,
## como en la urna). Todo sale de los datos.
static func choice(db: GameData, c: Dictionary, ctx: Dictionary, width: int) -> VBoxContainer:
	var t := str(c.get("type", ""))
	var id := str(c.get("id", ""))
	var lv := int(c.get("level", 0))
	var pstats: Dictionary = ctx.get("stats", {})
	var v := _col()
	if t in ["weapon", "evolution", "ultra"] and db.weapons.has(id):
		var d: Dictionary = db.weapons[id]
		var mx := db.weapon_max_level(id)
		var fresh := bool(c.get("new", false)) or lv <= 1
		var tags: Array = []
		if t == "ultra":
			tags.append("Ultra fusión")
		elif t == "evolution":
			tags.append("Fusión")
		elif fresh:
			tags.append("Arma nueva · Nv 1/%d" % mx)
		else:
			tags.append("Nv %d » %d de %d" % [lv - 1, lv, mx])
		tags.append(InfoText.mechanic_name(d))
		tags.append("Común" if InfoText.is_common(d) else _owner_name(db, d))
		v.add_child(_header(str(d.get("icon", "")), str(d.get("name", id)), " · ".join(tags), width,
			Color("c890e0") if t == "ultra" else UI.C_GOLD))
		var def_a := {}
		var lv_a := lv - 1
		var change := ""
		if t == "weapon" and not fresh:
			def_a = d
			change = "Este nivel: %s" % str(d.get("levels", [])[lv - 2].get("desc", "mejora")) if lv - 2 < d.get("levels", []).size() else ""
		elif t == "evolution":
			var from := str(c.get("from", InfoText._fusion_source(db, id)))
			def_a = db.weapons.get(from, {})
			lv_a = db.weapon_max_level(from)
			change = "Sustituye a %s en su hueco." % InfoText._wname(db, from)
			var mate := str(def_a.get("evolution", {}).get("with", ""))
			if mate != "":
				change += " %s se queda." % InfoText._wname(db, mate)
		elif t == "ultra":
			change = "Va en un hueco extra: no te quita ningún arma."
		if change != "":
			_add_text(v, change, width, UI.C_BUFF)
		_diff_grid(v, InfoText.weapon_stat_diff(def_a, lv_a, d, maxi(1, lv), pstats), width)
		_add_text(v, str(d.get("description", "")), width, UI.C_TEXT)
		_joke(v, d, width)
		if t == "weapon" and lv < mx:
			_add_text(v, "Después, Nv %d: %s" % [lv + 1, str(d["levels"][lv - 1].get("desc", "mejora"))], width, UI.C_DIM)
		elif t == "weapon":
			_add_text(v, "Con esto llega al nivel máximo.", width, UI.C_DIM)
		_progress(v, InfoText.fusion_progress(db, "weapon", id, maxi(1, lv), ctx), width)
	elif t == "limit" and db.weapons.has(id):
		_limit_card(db, v, c, ctx, width)
	elif t == "passive" and db.passives.has(id):
		var p: Dictionary = db.passives[id]
		var mx := db.passive_max_level(id)
		var tag := "Mejora nueva · Nv 1/%d" % mx if lv <= 1 else "Mejora · Nv %d » %d de %d" % [lv - 1, lv, mx]
		v.add_child(_header(str(p.get("icon", "")), str(p.get("name", id)), tag, width, UI.C_GOLD))
		var g := _grid(3)
		# en la urna la mejora ya está aplicada: tus totales ya no son el «antes»
		for r in InfoText.passive_stat_diff(db, id, lv - 1, lv, {} if ctx.get("applied", false) else pstats, ctx.get("meta", {})):
			_cell(g, str(r[0]), UI.C_DIM, 72)
			_cell(g, ("%s » %s" % [r[1], r[2]]) if r[1] != "" else str(r[2]), UI.C_BUFF, 86)
			_cell(g, ("Tú: %s » %s" % [r[3], r[4]]) if r[3] != "" else "", UI.C_TEXT, width - 72 - 86 - 2 * UI.S2)
		v.add_child(g)
		_add_text(v, str(p.get("description", "")), width, UI.C_TEXT)
		_joke(v, p, width)
		if lv < mx:
			_add_text(v, "Después, Nv %d: %s" % [lv + 1, InfoText.passive_effect(db, id, 1)], width, UI.C_DIM)
		else:
			_add_text(v, "Con esto llega al nivel máximo.", width, UI.C_DIM)
		_progress(v, InfoText.fusion_progress(db, "passive", id, lv, ctx), width)
	else:
		# recompensas de consolación, objetos de la urna o tipos que aún no conozco
		v.add_child(_header(str(c.get("icon", "")), str(c.get("name", id)), "Recompensa", width, UI.C_GOLD))
		_add_text(v, str(c.get("desc", c.get("description", ""))), width, UI.C_TEXT)
	return v


## Ficha de una mejora de limit break: arma, opción y vez (n/máx), stats del
## arma antes » después (con tus estadísticas) y lo que lleva ya de limit break.
## En la urna la mejora ya está aplicada (ctx.applied): el «después» es lo actual.
static func _limit_card(db: GameData, v: VBoxContainer, c: Dictionary, ctx: Dictionary, width: int) -> void:
	var id := str(c.get("id", ""))
	var d: Dictionary = db.weapons[id]
	var oid := str(c.get("opt", ""))
	var opt: Dictionary = {}
	for o in db.limit_options():
		if str(o["id"]) == oid:
			opt = o
	var n := int(c.get("level", 1))
	var mx := int(opt.get("max", c.get("max", 1)))
	v.add_child(_header(str(d.get("icon", "")), "%s · %s" % [str(d.get("name", id)), str(opt.get("name", oid))],
		"Limit break · %s %d/%d" % [str(opt.get("name", oid)), n, mx], width, C_LIMIT))
	_add_text(v, "Más allá del nivel máximo: %s." % str(opt.get("desc", "mejora")), width, UI.C_BUFF)
	var lb_b: Dictionary = ctx.get("limit", {}).get(id, {}).duplicate()
	if not ctx.get("applied", false):
		lb_b[oid] = n
	var lb_a := lb_b.duplicate()
	lb_a[oid] = n - 1
	var lv: int = int(ctx.get("weapons", {}).get(id, db.weapon_max_level(id)))
	_diff_grid(v, InfoText.limit_stat_diff(db, d, lv, lb_a, lb_b, ctx.get("stats", {})), width)
	var sumtxt := InfoText.limit_summary(db, lb_b)
	if sumtxt != "":
		_add_text(v, "Limit break del arma: " + sumtxt, width, UI.C_DIM)
	_add_text(v, "Tope: %d veces por arma. Si se fusiona, lo ganado pasa a la fusión." % mx if n < mx else "Con esto llega al tope de %s." % str(opt.get("name", oid)).to_lower(), width, UI.C_DIM)


## Texto opcional de humor de un arma o pasiva, si los datos lo traen.
static func _joke(v: VBoxContainer, d: Dictionary, width: int) -> void:
	for k in ["joke", "flavor", "quote"]:
		if str(d.get(k, "")) != "":
			_add_text(v, "«%s»" % str(d[k]), width, UI.C_DIM)
			return


static func _add_text(v: VBoxContainer, text: String, width: int, color: Color) -> void:
	if text == "":
		return
	var l := UI.styled(text, "", width)
	l.add_theme_color_override("font_color", color)
	v.add_child(l)


static func _grid(cols: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", UI.S2)
	g.add_theme_constant_override("v_separation", 0)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g


static func _cell(g: GridContainer, text: String, color: Color, w: float) -> void:
	var l := UI.label(text, false, color)
	l.custom_minimum_size.x = w
	g.add_child(l)


## Rejilla de stats antes » después (lo que cambia, en verde). Sin «antes»
## (arma nueva) va en dos pares por fila, como la ficha normal.
static func _diff_grid(v: VBoxContainer, rows: Array, width: int) -> void:
	if rows.is_empty():
		return
	if rows.all(func(r): return r[1] == ""):
		var g := _grid(4)
		for r in rows:
			_cell(g, str(r[0]), UI.C_DIM, 56)
			_cell(g, str(r[2]), UI.C_TEXT, (width - 2 * 56 - 3 * UI.S2) / 2.0)
		v.add_child(g)
		return
	# lo que cambia, fila a fila; lo que se queda igual, en una línea aparte
	var g := _grid(3)
	var same: Array = []
	for r in rows:
		if r[1] == r[2]:
			same.append("%s %s" % [r[0], r[2]])
			continue
		_cell(g, str(r[0]), UI.C_DIM, 72)
		_cell(g, str(r[1]) if r[1] != "" else "-", UI.C_DIM, 56)
		_cell(g, "» " + str(r[2]) if r[2] != "" else "» -", UI.C_BUFF, width - 72 - 56 - 2 * UI.S2)
	if g.get_child_count() > 0:
		v.add_child(g)
	if not same.is_empty():
		_add_text(v, "Igual: " + " · ".join(same), width, UI.C_DIM)


## Fusiones (y ultra) de una opción, con lo que tienes y lo que te falta.
static func _progress(v: VBoxContainer, items: Array, width: int) -> void:
	if items.is_empty():
		return
	v.add_child(UI.label("Fusiones", false, UI.C_GOLD))
	for it in items:
		var nm := UI.styled("» %s%s" % ["Ultra: " if it["ultra"] else "", it["name"]], "", width)
		nm.add_theme_color_override("font_color", Color("c890e0") if it["ultra"] else UI.C_GOLD)
		v.add_child(nm)
		if it["ready"]:
			_add_text(v, "   ¡Lo tienes todo! Sale en la próxima subida o urna.", width, UI.C_BUFF)
			continue
		if it["ultra"]:
			_add_text(v, "   Llevas " + str(it["parts"][0][0]), width, UI.C_DEBUFF)
			continue
		var have: Array = []
		var miss: Array = []
		for p in it["parts"]:
			(have if p[1] else miss).append(str(p[0]))
		if not have.is_empty():
			_add_text(v, "   Tienes: " + ", ".join(have), width, UI.C_BUFF)
		if not miss.is_empty():
			_add_text(v, "   Te falta: " + ", ".join(miss), width, UI.C_DEBUFF)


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
	f.add_child(UI.image(icon, 2, 26))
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
