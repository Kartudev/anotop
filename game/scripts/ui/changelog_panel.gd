class_name ChangelogPanel
extends PanelContainer
## Recuadro de notas de parche del menú principal, en papel: versión actual,
## notas de la última versión y, bajando, la hemeroteca con todas las
## anteriores. Se desplaza con la rueda, arrastrando el dedo y, con el foco
## (flecha derecha desde los botones, o un clic), con arriba/abajo, AvPág/RePág
## y la cruceta o el stick del mando. Debajo, fija, la nota de que todo es
## ficción. Lee data/changelog.json a través de `Changelog`.

const INK_DIM := Color("5e4e58")
const INK_RED := Color("8a2430")
const STEP := 24.0

var scroll: Scroll
var version_label: Label


## Contenedor con scroll que también se mueve con teclado y mando cuando tiene
## el foco. A izquierda (o derecha) suelta el foco a su vecino.
class Scroll extends ScrollContainer:
	func _gui_input(event: InputEvent) -> void:
		var bar := get_v_scroll_bar()
		var dy := 0.0
		if event.is_action_pressed("ui_down", true):
			dy = STEP
		elif event.is_action_pressed("ui_up", true):
			dy = -STEP
		elif event.is_action_pressed("ui_page_down", true):
			dy = size.y - STEP
		elif event.is_action_pressed("ui_page_up", true):
			dy = -(size.y - STEP)
		elif event.is_action_pressed("ui_end"):
			dy = bar.max_value
		elif event.is_action_pressed("ui_home"):
			dy = -bar.max_value
		if dy != 0.0:
			scroll_vertical = int(clampf(scroll_vertical + dy, 0, bar.max_value))
			accept_event()


func _init(width := 316.0, height := 150.0) -> void:
	theme_type_variation = "PaperPanel"
	custom_minimum_size = Vector2(width, height)
	var entries := Changelog.released()
	var inner := width - 16.0  # márgenes del papel (8 + 8)
	var text_w := inner - 10.0  # hueco para la barra de scroll

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)

	# cabecera: «NOTAS DE PARCHE» y la versión actual con su fecha
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	var kick := UI.label("NOTAS DE PARCHE", false, INK_RED)
	kick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(kick)
	var cur: Dictionary = entries[0] if not entries.is_empty() else {}
	version_label = UI.label("v%s" % cur.get("version", "?"), false, UI.C_INK)
	var when := Changelog.date_text(str(cur.get("date", "")))
	if when != "":
		top.add_child(UI.label(when + " ·", false, INK_DIM))
	top.add_child(version_label)
	v.add_child(_rule(inner))

	# notas: la última versión arriba y, bajando, la hemeroteca
	scroll = Scroll.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.focus_mode = Control.FOCUS_ALL
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_paper_scrollbar(scroll.get_v_scroll_bar())
	v.add_child(scroll)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 2)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.custom_minimum_size.x = text_w
	scroll.add_child(body)
	for i in entries.size():
		var e: Dictionary = entries[i]
		if i == 1:
			body.add_child(_spacer(4))
			body.add_child(UI.label("HEMEROTECA", false, INK_RED))
		elif i > 1:
			body.add_child(_spacer(2))
			body.add_child(_rule(text_w, Color(UI.C_INK, 0.18)))
		var head := "«%s»" % e.get("title", "")
		if i > 0:
			head = "v%s · %s · %s" % [e.get("version", ""), Changelog.date_text(str(e.get("date", ""))), head]
		body.add_child(_wrap(head, text_w, UI.C_INK if i == 0 else INK_RED))
		for n in e.get("notes", []):
			body.add_child(_wrap("· " + str(n), text_w, UI.C_INK if i == 0 else INK_DIM))

	# la nota de la redacción, fija abajo
	v.add_child(_rule(inner))
	v.add_child(_wrap("Todos los personajes son ficticios. Cualquier parecido con la realidad es pura casualidad (o no).", inner, INK_DIM))

	# filete dorado cuando tiene el foco de teclado o mando
	scroll.focus_entered.connect(queue_redraw)
	scroll.focus_exited.connect(queue_redraw)


func _draw() -> void:
	if scroll != null and scroll.has_focus():
		draw_rect(Rect2(Vector2.ZERO, size), UI.C_GOLD, false, 1.0)
		draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), UI.C_GOLD, false, 1.0)


func _wrap(text: String, w: float, color: Color) -> Label:
	var l := UI.label(text, false, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(w, 0)
	return l


func _rule(w: float, color := Color(UI.C_INK, 0.35)) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(w, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _spacer(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Barra de scroll en tinta sobre papel (la del tema es para fondo oscuro).
func _paper_scrollbar(bar: VScrollBar) -> void:
	bar.custom_minimum_size.x = 5
	bar.add_theme_stylebox_override("scroll", UI.box(UI.C_PAPER_D, Color(UI.C_INK, 0.4), 1, 0))
	var g := UI.box(Color(UI.C_INK, 0.55), UI.C_INK, 1, 0)
	bar.add_theme_stylebox_override("grabber", g)
	var gh := UI.box(INK_RED, UI.C_INK, 1, 0)
	bar.add_theme_stylebox_override("grabber_highlight", gh)
	bar.add_theme_stylebox_override("grabber_pressed", gh)
