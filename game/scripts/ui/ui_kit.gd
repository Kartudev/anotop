extends Node
## Autoload "UI": tema pixel (fuente bitmap propia, cajas sin redondeo) y
## utilidades para construir pantallas por código.
##
## Resolución base 640x360 escalada con enteros (ver project.godot).

const FONT_PATH := "res://assets/fonts/anotop_pixel.fnt"
const FONT_X2_PATH := "res://assets/fonts/anotop_pixel_x2.fnt"
const FONT_SIZE := 11
const FONT_SIZE_X2 := 22

const C_BG := Color("1a1420")
const C_PANEL := Color("2a2236")
const C_PANEL_L := Color("3e3450")
const C_BORDER := Color("0e0a12")
const C_TEXT := Color("f0e8d8")
const C_DIM := Color("a89cb0")
const C_GOLD := Color("f2c230")
const C_RED := Color("c8283a")
const C_BLUE := Color("2a5ac0")
const C_GREEN := Color("40a040")
const C_PURPLE := Color("8a3aa0")
## Papel y tinta: las cartas y los carteles usan papel claro con texto oscuro.
const C_PAPER := Color("e9dfc8")
const C_PAPER_D := Color("cfc2a4")
const C_INK := Color("231a2a")
const C_BUFF := Color("78d878")
const C_DEBUFF := Color("e68ae6")
const C_BLOCK := Color("a8c8ff")
## Rejilla de espaciado (px del viewport 640x360): todo margen es múltiplo de 4.
const S1 := 4
const S2 := 8
const S3 := 12
const S4 := 16

const TYPE_COLORS := {
	"attack": Color("8a2430"),
	"skill": Color("24447a"),
	"power": Color("6a3a10"),
}
const RARITY_COLORS := {
	"basic": Color("a89cb0"),
	"common": Color("f0e8d8"),
	"uncommon": Color("60b0f0"),
	"rare": Color("f2c230"),
	"special": Color("e070b0"),
}

var font: Font
var font_x2: Font
var theme: Theme
var _tex_cache: Dictionary = {}
## Animaciones: 0 = normales, 1 = rápidas (x2), 2 = sin animar. Se conserva entre pantallas.
var anim_mode := 0
const ANIM_NAMES := ["Anim: normal", "Anim: rápida", "Anim: off"]
var _fade: ColorRect
var _in_transition := false


## Duración efectiva según el modo de animación.
func dur(seconds: float) -> float:
	return [seconds, seconds * 0.5, 0.0][anim_mode]


func cycle_anim_mode() -> String:
	anim_mode = (anim_mode + 1) % 3
	return ANIM_NAMES[anim_mode]


## Cambio de pantalla con fundido corto (negro). Bloquea el ratón mientras dura.
func transition_to(path: String) -> void:
	if _in_transition:
		return
	if anim_mode == 2:
		get_tree().change_scene_to_file(path)
		return
	_in_transition = true
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, dur(0.14))
	await tw.finished
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	var tw2 := create_tween()
	tw2.tween_property(_fade, "color:a", 0.0, dur(0.2))
	await tw2.finished
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_in_transition = false


func _ready() -> void:
	font = load(FONT_PATH)
	font_x2 = load(FONT_X2_PATH)
	theme = _make_theme()
	get_tree().root.theme = theme
	var cl := CanvasLayer.new()
	cl.layer = 100
	add_child(cl)
	_fade = ColorRect.new()
	_fade.color = Color(C_BG, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(_fade)
	_dev_args.call_deferred()


## Atajos de desarrollo (argumentos tras "--"):
##   --start=<personaje>  empieza un run y va directo al combate
##   --act=<n> --level=<n> nivel inicial (0-based) con --start
##   --scene=<ruta.tscn>  abre esa escena
##   --shot=<archivo.png> guarda una captura tras --frames=N (60) y sale
##   --give=<id,id> añade cartas al mazo con --start; --draw=N roba N cartas más;
##   --stat=<estado:n,...> pone esos estados al jugador y a los enemigos (pruebas de UI)
func _dev_args() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	if args.is_empty():
		return
	var run := get_node("/root/Run")
	if args.has("start"):
		run.start(args["start"])
		run.act_index = int(args.get("act", 0))
		run.level_index = int(args.get("level", 0))
		for cid in str(args.get("give", "")).split(",", false):
			run.add_card(cid)
		get_tree().change_scene_to_file(args.get("scene", run.SCENE_COMBAT))
	elif args.has("scene"):
		get_tree().change_scene_to_file(args["scene"])
	if args.has("shot"):
		for i in int(args.get("frames", 60)):
			await get_tree().process_frame
		var sc := get_tree().current_scene
		if sc and "combat" in sc and sc.combat:
			if args.has("draw"):
				sc.combat.draw_cards(int(args["draw"]))
			for kv in str(args.get("stat", "")).split(",", false):
				var p := kv.split(":")
				for u in [sc.combat.player] + sc.combat.enemies:
					u.statuses[p[0]] = int(p[1])
			sc.combat.changed.emit()
			for i in 5:
				await get_tree().process_frame
		if args.has("click_card"):
			var s := get_tree().current_scene
			if s and "combat" in s and s.combat:
				for i in int(args["click_card"]):
					if s.combat.hand.is_empty():
						break
					s.combat.play_card(s.combat.hand[0], s.combat.alive_enemies()[0] if not s.combat.alive_enemies().is_empty() else null)
				for i in int(args.get("after", 30)):
					await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png(args["shot"])
		get_tree().quit()


func tex(path: String) -> Texture2D:
	if path == "":
		return null
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[path]


func box(bg: Color, border: Color = C_BORDER, bw := 1, margin := 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_content_margin_all(margin)
	sb.anti_aliasing = false
	return sb


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font
	t.default_font_size = FONT_SIZE
	t.set_color("font_color", "Label", C_TEXT)
	t.set_constant("line_spacing", "Label", 0)
	# --- Botones: normal / hover / pulsado / deshabilitado / foco de teclado
	t.set_color("font_color", "Button", C_TEXT)
	t.set_color("font_hover_color", "Button", C_GOLD)
	t.set_color("font_pressed_color", "Button", C_GOLD)
	t.set_color("font_focus_color", "Button", C_GOLD)
	t.set_color("font_disabled_color", "Button", Color("6e6478"))
	var bn := box(C_PANEL_L, C_BORDER, 1, 4)
	bn.content_margin_left = 10
	bn.content_margin_right = 10
	bn.border_width_bottom = 2
	bn.border_color = C_BORDER
	t.set_stylebox("normal", "Button", bn)
	var bh := bn.duplicate()
	bh.bg_color = Color("54486a")
	bh.border_color = C_GOLD
	t.set_stylebox("hover", "Button", bh)
	var bp := bn.duplicate()
	bp.bg_color = C_PANEL
	bp.border_width_bottom = 1
	bp.border_width_top = 2
	bp.border_color = C_GOLD
	t.set_stylebox("pressed", "Button", bp)
	var bd := bn.duplicate()
	bd.bg_color = Color("221a2c")
	bd.border_color = Color("120d18")
	t.set_stylebox("disabled", "Button", bd)
	var bf := bn.duplicate()
	bf.border_color = C_GOLD
	t.set_stylebox("focus", "Button", bf)
	# Botón principal (acción recomendada de la pantalla): tinta sobre dorado
	t.set_type_variation("PrimaryButton", "Button")
	t.set_color("font_color", "PrimaryButton", C_INK)
	t.set_color("font_hover_color", "PrimaryButton", Color.BLACK)
	t.set_color("font_pressed_color", "PrimaryButton", Color.BLACK)
	t.set_color("font_focus_color", "PrimaryButton", C_INK)
	t.set_color("font_disabled_color", "PrimaryButton", Color("8a7a50"))
	var pn := bn.duplicate()
	pn.bg_color = C_GOLD
	pn.border_color = Color("7a5a10")
	t.set_stylebox("normal", "PrimaryButton", pn)
	var ph := pn.duplicate()
	ph.bg_color = Color("ffe070")
	ph.border_color = Color.WHITE
	t.set_stylebox("hover", "PrimaryButton", ph)
	var pp := bp.duplicate()
	pp.bg_color = Color("c89a20")
	pp.border_color = Color("7a5a10")
	t.set_stylebox("pressed", "PrimaryButton", pp)
	var pd := bd.duplicate()
	pd.bg_color = Color("4a4030")
	t.set_stylebox("disabled", "PrimaryButton", pd)
	var pf := pn.duplicate()
	pf.border_color = Color.WHITE
	t.set_stylebox("focus", "PrimaryButton", pf)
	# Botón secundario: sin relleno, solo texto subrayado al pasar el ratón
	t.set_type_variation("GhostButton", "Button")
	t.set_color("font_color", "GhostButton", C_DIM)
	var gn := box(Color(C_BG, 0.55), C_PANEL_L, 1, 4)
	gn.content_margin_left = 8
	gn.content_margin_right = 8
	t.set_stylebox("normal", "GhostButton", gn)
	var gh := gn.duplicate()
	gh.bg_color = C_PANEL_L
	gh.border_color = C_DIM
	t.set_stylebox("hover", "GhostButton", gh)
	t.set_stylebox("pressed", "GhostButton", gh)
	t.set_stylebox("focus", "GhostButton", gh)
	t.set_stylebox("disabled", "GhostButton", gn)
	# --- Paneles
	t.set_stylebox("panel", "PanelContainer", box(C_PANEL, C_BORDER, 1, 8))
	t.set_stylebox("panel", "Panel", box(C_PANEL, C_BORDER, 1, 0))
	t.set_type_variation("PaperPanel", "PanelContainer")
	t.set_stylebox("panel", "PaperPanel", box(C_PAPER, C_INK, 1, 8))
	# --- Etiquetas con jerarquía: Title (x2, dorado), Heading (dorado), Dim (secundario)
	t.set_type_variation("TitleLabel", "Label")
	t.set_font("font", "TitleLabel", font_x2)
	t.set_font_size("font_size", "TitleLabel", FONT_SIZE_X2)
	t.set_color("font_color", "TitleLabel", C_GOLD)
	t.set_color("font_shadow_color", "TitleLabel", C_BORDER)
	t.set_constant("shadow_offset_x", "TitleLabel", 2)
	t.set_constant("shadow_offset_y", "TitleLabel", 2)
	t.set_type_variation("HeadingLabel", "Label")
	t.set_color("font_color", "HeadingLabel", C_GOLD)
	t.set_type_variation("DimLabel", "Label")
	t.set_color("font_color", "DimLabel", C_DIM)
	# --- Barra de vida
	t.set_stylebox("background", "ProgressBar", box(Color("140e18"), C_BORDER, 1, 0))
	t.set_stylebox("fill", "ProgressBar", box(C_RED, Color(0, 0, 0, 0), 0, 0))
	t.set_font_size("font_size", "ProgressBar", FONT_SIZE)
	# --- Scroll (visor de pilas): barra fina que se ve sobre fondo oscuro
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	var sg := box(C_PANEL, C_BORDER, 1, 0)
	t.set_stylebox("scroll", "VScrollBar", sg)
	t.set_stylebox("grabber", "VScrollBar", box(C_DIM, C_BORDER, 1, 0))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(C_GOLD, C_BORDER, 1, 0))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(C_GOLD, C_BORDER, 1, 0))
	t.set_constant("separation", "VBoxContainer", 4)
	t.set_constant("separation", "HBoxContainer", 4)
	# --- Tooltips estándar (los ricos usan TipBox / CardView)
	t.set_stylebox("panel", "TooltipPanel", box(C_BG, C_GOLD, 1, 6))
	t.set_color("font_color", "TooltipLabel", C_TEXT)
	t.set_font("font", "TooltipLabel", font)
	t.set_font_size("font_size", "TooltipLabel", FONT_SIZE)
	return t


# ---------------------------------------------------------------------------
# Constructores
# ---------------------------------------------------------------------------

func label(text := "", big := false, color := C_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	if big:
		l.add_theme_font_override("font", font_x2)
		l.add_theme_font_size_override("font_size", FONT_SIZE_X2)
	l.add_theme_color_override("font_color", color)
	return l


func shadow_label(text := "", big := false, color := C_TEXT) -> Label:
	var l := label(text, big, color)
	l.add_theme_color_override("font_shadow_color", C_BORDER)
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.add_theme_constant_override("shadow_outline_size", 0)
	return l


## Etiqueta con variación del tema: "TitleLabel", "HeadingLabel", "DimLabel".
func styled(text: String, variation: String, wrap_w := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	if wrap_w > 0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = wrap_w
	return l


## Etiqueta que ocupa un rectángulo fijo; cualquier texto se ve entero (varias
## líneas) o termina en "…" en vez de cortarse a medias.
func fit_label(text: String, w: float, lines := 2, color := C_TEXT) -> Label:
	var l := label(text, false, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.max_lines_visible = lines
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.custom_minimum_size = Vector2(w, 0)
	l.size = Vector2(w, 11 * lines)
	return l


## variation: "" | "PrimaryButton" | "GhostButton"
func button(text: String, cb: Callable, min_w := 0, variation := "") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 20)
	b.pressed.connect(cb)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if variation != "":
		b.theme_type_variation = variation
	return b


func image(path: String, scale := 1) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex(path)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	if r.texture:
		r.custom_minimum_size = r.texture.get_size() * scale
		r.size = r.custom_minimum_size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Fondo 320x180 escalado x2 a pantalla completa.
func background(path: String, dim := 0.0) -> Control:
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := image(path, 2)
	holder.add_child(r)
	if dim > 0:
		var c := ColorRect.new()
		c.color = Color(C_BG, dim)
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(c)
	return holder


func panel(bg := C_PANEL, border := C_BORDER, margin := 8) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, border, 1, margin))
	return p


func rect(pos: Vector2, sz: Vector2, color: Color) -> ColorRect:
	var c := ColorRect.new()
	c.position = pos
	c.size = sz
	c.color = color
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func bar(max_v: int, v: int, fill := C_RED, w := 60, h := 7) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(w, h)
	b.max_value = max_v
	b.value = v
	b.show_percentage = false
	b.add_theme_stylebox_override("fill", box(fill, Color(0, 0, 0, 0), 0, 0))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


## Icono + valor con tooltip rico (título + descripción). `chip` pinta una
## pastilla de color detrás (para estados: verde = bueno, morado = malo).
func icon_value(icon_path: String, text: String, color := C_TEXT, tip := "", title := "", chip := Color(0, 0, 0, 0), icon_scale := 1) -> TipBox:
	var h := TipBox.new()
	h.tip_title = title
	h.tip_body = tip
	if chip.a > 0:
		var sb := box(chip, C_BORDER, 1, 1)
		sb.content_margin_left = 2
		sb.content_margin_right = 3
		h.add_theme_stylebox_override("panel", sb)
		h.chip = chip
	h.add_part(image(icon_path, icon_scale))
	h.add_part(label(text, false, color))
	if tip != "" or title != "":
		h.tooltip_text = "·"
		h.mouse_filter = Control.MOUSE_FILTER_PASS
	else:
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h


## Panel de tooltip: título dorado, texto con ajuste de línea y, opcionalmente,
## las palabras clave que aparecen en el texto explicadas debajo.
func tooltip_panel(title: String, body: String, extra: Array = [], width := 176) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(C_BG, C_GOLD, 1, 6))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	p.add_child(v)
	if title != "":
		v.add_child(styled(title, "HeadingLabel", width))
	if body != "":
		v.add_child(styled(body, "", width))
	for k in extra:
		var l := label("%s: %s" % [k[0], k[1]], false, C_DIM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = width
		v.add_child(l)
	return p


## Palabras clave que se resaltan en las descripciones y tienen tooltip.
func keywords() -> Dictionary:
	var kw := {
		"Bloqueo": ["Bloqueo", "Absorbe el daño recibido. Desaparece al empezar tu siguiente turno.", C_BLOCK],
		"Agotar": ["Agotar", "La carta se retira del combate al jugarla: no vuelve a robarse hasta el siguiente.", C_GOLD],
		"Etérea": ["Etérea", "Si sigue en la mano al acabar el turno, se agota.", C_GOLD],
	}
	var st: Dictionary = get_node("/root/Database").data.statuses
	for sid in st:
		var sd: Dictionary = st[sid]
		var n := str(sd.get("name", sid))
		kw[n] = [n, str(sd.get("description", "")), C_BUFF if str(sd.get("kind", "buff")) == "buff" else C_DEBUFF]
	return kw


## Descripción en BBCode: números en el color de la carta y palabras clave resaltadas.
## `on_paper`: oscurece los colores para que se lean sobre papel claro.
func rich_desc(text: String, num_color: Color, on_paper := true) -> String:
	var out := text
	var re := RegEx.new()
	re.compile("\\d+%?")
	var matches := re.search_all(out)
	for i in range(matches.size() - 1, -1, -1):
		var m := matches[i]
		out = out.substr(0, m.get_start()) + "[color=#%s]%s[/color]" % [num_color.to_html(false), m.get_string()] + out.substr(m.get_end())
	var kws := keywords()
	for k in kws:
		var col: Color = kws[k][2]
		if on_paper:
			col = col.darkened(0.55)
		out = out.replace(k, "[color=#%s]%s[/color]" % [col.to_html(false), k])
	return out


## Lista [nombre, descripción, color] de las palabras clave que aparecen en un texto.
func keywords_in(text: String) -> Array:
	var res: Array = []
	var kws := keywords()
	for k in kws:
		if text.contains(k):
			res.append(kws[k])
	return res


func type_name(t: String) -> String:
	return str(get_node("/root/Database").data.vocab.get("types", {}).get(t, t))


func rarity_name(r: String) -> String:
	return str(get_node("/root/Database").data.vocab.get("rarities", {}).get(r, r))


func card_tooltip(c: CardInstance) -> String:
	var s := "%s (%s, %s)\n%s" % [c.display_name(), type_name(c.type()), rarity_name(c.rarity()), c.description()]
	if c.flavor() != "":
		s += "\n«%s»" % c.flavor()
	return s
