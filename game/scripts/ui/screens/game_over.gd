extends Control
## Fin de partida: titular según el resultado, estadísticas (tiempo, nivel,
## bajas, votos), daño por arma, quién te tumbó y los logros conseguidos. Otra vez / cambiar / menú.

func _ready() -> void:
	UI.design_frame(self)
	add_child(UI.background("res://assets/backgrounds/menu.png", 0.86))
	var db: GameData = Database.data
	var r: Dictionary = Session.last_result
	if r.is_empty():
		r = {"character": str(db.character_list()[0]["id"]), "time": 0.0, "level": 1, "kills": 0, "votes": 0, "damage": {}, "killer": ""}
	var ch: Dictionary = db.characters.get(str(r.get("character", "")), db.character_list()[0])
	if not r.get("abandoned", false):
		Audio.screen("win" if r.get("victory", false) else "lose")
	else:
		Audio.screen("menu")
	var endless_win: bool = r.get("victory", false) and r.get("endless", false)
	var head := ("¡Mandato indefinido!" if endless_win else "¡Legislatura completa!") if r.get("victory", false) else ("Retirada a tiempo" if r.get("abandoned", false) else "Dimisión forzada")
	UI.header(self, head)
	var sub_text := "%s ha aguantado hasta el final." % ch["name"] if r.get("victory", false) else "%s deja la política... por ahora." % ch["name"]
	if endless_win:
		sub_text = "%s pasó de los %d minutos y siguió en el cargo hasta el %s." % [ch["name"],
			int(float(db.stages.get(str(r.get("stage", "")), {}).get("duration", 600)) / 60.0), "%02d:%02d" % [int(r.get("time", 0)) / 60, int(r.get("time", 0)) % 60]]
	var sub := UI.styled(sub_text, "DimLabel")
	sub.position = Vector2(UI.S4, 40)
	add_child(sub)
	# dos fichas: el candidato (números, comisiones, quién te tumbó) y el daño por arma
	var left := UI.card_bg(Vector2(UI.S4, 56), Vector2(340, 270))
	var right := UI.card_bg(Vector2(364, 56), Vector2(640 - 364 - UI.S4, 270))
	add_child(left)
	add_child(right)

	# ficha del candidato + números grandes
	var frame := UI.panel(Color(ch.get("color", "#444444")).darkened(0.3), UI.C_BORDER, 2)
	frame.position = Vector2(UI.S4 + UI.S2, 68)
	frame.add_child(UI.image(str(ch.get("portrait", "")), 2))
	add_child(frame)
	var stamp_txt := "REELEGIDO" if r.get("victory", false) else ("RETIRADO" if r.get("abandoned", false) else "CESADO")
	var stamp := UI.stamp(stamp_txt, UI.C_BUFF if r.get("victory", false) else (UI.C_GOLD if r.get("abandoned", false) else Color("e04050")), true)
	add_child(stamp)
	# centrado en el pie del retrato (102 px de ancho con el marco)
	stamp.position = Vector2(UI.S4 + UI.S2 + floorf((102 - stamp.get_combined_minimum_size().x) / 2.0), 138)
	var t := int(r.get("time", 0))
	var nums := [["Tiempo", "%02d:%02d" % [t / 60, t % 60]], ["Nivel", str(r.get("level", 1))],
		["Bajas", str(r.get("kills", 0))], ["Votos", str(r.get("votes", 0))]]
	for i in nums.size():
		var x := 136 + (i % 2) * 110
		var y := 68 + (i / 2) * 48
		var l := UI.styled(nums[i][0], "DimLabel")
		l.position = Vector2(x, y)
		add_child(l)
		var v := UI.label(nums[i][1], true, UI.C_GOLD)
		v.position = Vector2(x, y + 14)
		add_child(v)

	# comisiones de la partida y lo que hay en la cartera; mapa desbloqueado
	var cur: Dictionary = db.meta.get("currency", {})
	var ch_row := HBoxContainer.new()
	ch_row.position = Vector2(136, 168)
	ch_row.add_theme_constant_override("separation", UI.S1)
	ch_row.add_child(UI.image(str(cur.get("icon", "")), 1))
	var got := int(r.get("commissions", 0))
	ch_row.add_child(UI.label("+%d %s" % [got, str(cur.get("singular", "comisión")) if got == 1 else str(cur.get("name", "Comisiones")).to_lower()], false, UI.C_GOLD))
	ch_row.add_child(UI.label("· en la cartera: %d" % int(r.get("commissions_total", Meta.commissions)), false, UI.C_DIM))
	add_child(ch_row)
	var unlocked: Array = r.get("unlocked", [])
	if not unlocked.is_empty():
		var names: Array = unlocked.map(func(id): return str(db.stages.get(id, {}).get("name", id)))
		var ul := UI.shadow_label("¡Mapa desbloqueado: %s!" % ", ".join(names), false, UI.C_BUFF)
		ul.position = Vector2(136, 182)
		add_child(ul)
	var modes_open: Array = r.get("modes_unlocked", [])
	if not modes_open.is_empty():
		var mn: Array = modes_open.map(func(id): return str(db.mode(id).get("name", id)))
		var ml := UI.shadow_label("¡Modo desbloqueado: %s!" % ", ".join(mn), false, UI.C_GOLD)
		ml.position = Vector2(136, 182 + (12 if not unlocked.is_empty() else 0))
		add_child(ml)
	var st: Dictionary = db.stages.get(str(r.get("stage", "")), {})
	if not st.is_empty():
		var sl := UI.styled("%s · %s" % [st.get("subtitle", ""), st.get("name", "")], "DimLabel")
		sl.position = Vector2(372, UI.S3 + 4)
		sl.size = Vector2(640 - 372 - UI.S4, 12)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		add_child(sl)

	# daño por arma
	var dl := UI.styled("Daño por arma", "HeadingLabel")
	dl.position = Vector2(372, 68)
	add_child(dl)
	var col := VBoxContainer.new()
	col.position = Vector2(372, 86)
	col.add_theme_constant_override("separation", 2)
	add_child(col)
	var dmg: Dictionary = r.get("damage", {})
	var ids := dmg.keys()
	ids.sort_custom(func(a, b): return int(dmg[a]) > int(dmg[b]))
	if ids.is_empty():
		col.add_child(UI.styled("Nada que declarar.", "DimLabel"))
	for id in ids:
		var wd: Dictionary = db.weapons.get(id, {})
		var h := HBoxContainer.new()
		var f := Control.new()
		f.custom_minimum_size = Vector2(14, 12)
		f.add_child(UI.image(str(wd.get("icon", "")), 1, 14))
		h.add_child(f)
		var nm := UI.label(str(wd.get("name", id)), false, UI.C_TEXT)
		nm.custom_minimum_size.x = 150
		h.add_child(nm)
		h.add_child(UI.label(str(dmg[id]), false, UI.C_GOLD))
		col.add_child(h)

	# quién te tumbó
	var killer := str(r.get("killer", ""))
	if not r.get("victory", false) and not r.get("abandoned", false) and db.enemies.has(killer):
		var ed: Dictionary = db.enemies[killer]
		add_child(UI.rect(Vector2(UI.S4 + UI.S2, 196), Vector2(340 - 2 * UI.S2, 1), Color(UI.C_GOLD, 0.35)))
		var kl := UI.styled("Te tumbó", "HeadingLabel")
		kl.position = Vector2(UI.S4 + UI.S2, 200)
		add_child(kl)
		var kf := UI.panel(Color(UI.C_BG, 0.9), UI.C_BORDER, 2)
		kf.position = Vector2(UI.S4 + UI.S2, 216)
		kf.add_child(UI.image(str(ed.get("portrait", "")), 1))
		add_child(kf)
		var kn := UI.label(str(ed["name"]), false, UI.C_TEXT)
		kn.position = Vector2(80, 220)
		add_child(kn)
		var kd := UI.styled(str(ed.get("description", "")), "DimLabel", 240)
		kd.position = Vector2(80, 234)
		add_child(kd)

	# logros conseguidos en la partida (cada uno ya ha pagado su comisión)
	var achs: Array = r.get("achievements", [])
	if not achs.is_empty():
		add_child(UI.rect(Vector2(UI.S4 + UI.S2, 268), Vector2(340 - 2 * UI.S2, 1), Color(UI.C_GOLD, 0.35)))
		var al := UI.styled("Logros: %d (+%d %s)" % [achs.size(), achs.size() * db.achievement_reward(),
			str(cur.get("name", "Comisiones")).to_lower()], "HeadingLabel")
		al.position = Vector2(UI.S4 + UI.S2, 272)
		add_child(al)
		var names: Array = achs.map(func(id): return "«%s»" % str(db.achievement(str(id)).get("name", id)))
		var an := UI.fit_label(", ".join(names), 340 - 2 * UI.S2, 3, UI.C_GOLD)
		an.position = Vector2(UI.S4 + UI.S2, 288)
		add_child(an)

	var again := UI.button("Otra vez", func(): Session.goto(Session.SCENE_GAME), 120, "PrimaryButton")
	again.position = Vector2(640 - 120 - UI.S4, 334)
	add_child(again)
	var change := UI.button("Cambiar de candidato", func(): Session.goto(Session.SCENE_SELECT), 150)
	change.position = Vector2(640 - 120 - UI.S4 - 150 - UI.S2, 334)
	add_child(change)
	var menu := UI.button("Menú", func(): Session.goto(Session.SCENE_MENU), 80, "GhostButton")
	menu.position = Vector2(UI.S4, 334)
	add_child(menu)
	var shop := UI.button("Tienda", func(): Session.goto(Session.SCENE_SHOP), 80)
	shop.position = Vector2(UI.S4 + 88, 334)
	add_child(shop)
	again.grab_focus.call_deferred()
	# el sello cae un instante después
	UI.enter([null, null, null, null, stamp], 0.08, -4.0)
