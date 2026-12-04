class_name ContributePanel
extends Overlay
## Contribuir (menú principal): el autor en GitHub, el repositorio, cómo
## contribuir en cuatro pasos y, en papel, la lista de contribuidores con scroll
## (rueda, arrastre táctil y, con el foco, teclado o mando). Los enlaces se
## abren con OS.shell_open (en el navegador, una pestaña nueva: es navegación,
## no una petición, así que la CSP `connect-src 'self'` no la frena). La lista
## sale de data/contributors.json (la regenera el CI): nada de red en el juego.

const INK_DIM := Color("5e4e58")
const INK_RED := Color("8a2430")
const LEFT_W := 300.0
const PAPER_W := 260.0

const STEPS := [
	["Denuncia el bulo.", "¿Algo falla? Abre un issue con qué pasó y cómo repetirlo. Con pruebas, no como en las tertulias."],
	["Presenta tu moción.", "Ideas de armas, rivales o mapas, en un issue. Cada arma, una mecánica que no tenga ninguna otra."],
	["Lleva tu enmienda al pleno.", "Haz un fork, prepara tu PR y firma el acuerdo de contribución. Los tests, en verde."],
	["Respeta el reglamento.", "Política muy ficticia: sin nombres reales y sin meterse con religiones ni colectivos."],
]

## Contenedor con scroll del papel (el mismo que las notas de parche).
var scroll: ChangelogPanel.Scroll
## Botones de la columna izquierda (para el foco y los tests).
var links: Array[Button] = []
var _paper: PanelContainer


func _ready() -> void:
	frame("Contribuir")
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", UI.S4)
	h.size = body.size
	body.add_child(h)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", UI.S1)
	left.custom_minimum_size = Vector2(LEFT_W, 0)
	h.add_child(left)
	left.add_child(UI.styled("Código abierto", "HeadingLabel"))
	left.add_child(UI.styled("Anotop se hace a la vista de todos, como debería hacerse todo. El código y el arte están en GitHub.", "DimLabel", int(LEFT_W)))
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", UI.S1)
	who.add_child(_link("@" + Contributors.OWNER, Contributors.PROFILE_URL, 120, "PrimaryButton"))
	who.add_child(_link("Repositorio Kartudev/anotop", Contributors.REPO_URL, 176))
	left.add_child(who)
	left.add_child(_gap(UI.S1))
	left.add_child(UI.styled("Cómo contribuir", "HeadingLabel"))
	for i in STEPS.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", UI.S1)
		var n := UI.label("%d." % (i + 1), false, UI.C_GOLD)
		n.custom_minimum_size.x = 10
		n.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(n)
		var t := UI.label("", false, UI.C_TEXT)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size.x = LEFT_W - 14
		t.text = "%s %s" % [STEPS[i][0], STEPS[i][1]]
		row.add_child(t)
		left.add_child(row)
	left.add_child(_link("Normas completas (CONTRIBUTING) →", Contributors.CONTRIBUTING_URL, 220, "GhostButton"))

	_paper = _contributors_box()
	_paper.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_child(_paper)

	var tip := UI.label("Los enlaces se abren en una pestaña nueva.", false, UI.C_DIM)
	tip.position = Vector2(UI.S4 + UI.S2 + 76, 336)
	add_child(tip)

	# foco: derecha desde los enlaces va a la lista; izquierda vuelve
	for b in links:
		b.focus_neighbor_right = b.get_path_to(scroll)
	scroll.focus_neighbor_left = scroll.get_path_to(links[0])


func _first_focus() -> Control:
	return links[0]


func _link(text: String, url: String, w: int, variation := "") -> Button:
	var b := UI.button(text, func(): OS.shell_open(url), w, variation)
	b.tooltip_text = url
	links.append(b)
	return b


## Papel con la lista de contribuidores (más aportaciones arriba).
func _contributors_box() -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "PaperPanel"
	p.custom_minimum_size = Vector2(PAPER_W, 0)
	var inner := PAPER_W - 16.0
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	var people := Contributors.list()
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var kick := UI.label("CONTRIBUIDORES", false, INK_RED)
	kick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(kick)
	top.add_child(UI.label(str(people.size()), false, UI.C_INK))
	v.add_child(top)
	v.add_child(_rule(inner))

	scroll = ChangelogPanel.Scroll.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.focus_mode = Control.FOCUS_ALL
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_paper_scrollbar(scroll.get_v_scroll_bar())
	v.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.custom_minimum_size.x = inner - 10.0
	scroll.add_child(list)
	for i in people.size():
		var c: Dictionary = people[i]
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var login_l := UI.label("@" + str(c["login"]), false, UI.C_INK)
		login_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		login_l.clip_text = true
		row.add_child(login_l)
		var n: int = c["contributions"]
		row.add_child(UI.label("%d %s" % [n, "aportación" if n == 1 else "aportaciones"], false, INK_DIM))
		list.add_child(row)
		if i < people.size() - 1:
			list.add_child(_rule(inner - 10.0, Color(UI.C_INK, 0.15)))

	v.add_child(_rule(inner))
	var foot := UI.label("¿Echas de menos tu nombre? Se actualiza con cada versión del juego.", false, INK_DIM)
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.custom_minimum_size = Vector2(inner, 0)
	v.add_child(foot)
	scroll.focus_entered.connect(p.queue_redraw)
	scroll.focus_exited.connect(p.queue_redraw)
	p.draw.connect(func():
		if scroll.has_focus():
			p.draw_rect(Rect2(Vector2.ZERO, p.size), UI.C_GOLD, false, 1.0)
			p.draw_rect(Rect2(Vector2.ONE, p.size - Vector2(2, 2)), UI.C_GOLD, false, 1.0))
	return p


func _rule(w: float, color := Color(UI.C_INK, 0.35)) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(w, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _gap(hgt: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, hgt)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _paper_scrollbar(bar: VScrollBar) -> void:
	bar.custom_minimum_size.x = 5
	bar.add_theme_stylebox_override("scroll", UI.box(UI.C_PAPER_D, Color(UI.C_INK, 0.4), 1, 0))
	bar.add_theme_stylebox_override("grabber", UI.box(Color(UI.C_INK, 0.55), UI.C_INK, 1, 0))
	var gh := UI.box(INK_RED, UI.C_INK, 1, 0)
	bar.add_theme_stylebox_override("grabber_highlight", gh)
	bar.add_theme_stylebox_override("grabber_pressed", gh)
