extends Node
## Autoload "UI": tema pixel (fuente bitmap propia, cajas sin redondeo) y
## utilidades para construir pantallas por código.
##
## Resolución base 640x360. El lienzo lógico puede ser mayor (aspect "expand",
## ver scripts/core/pixel_scale.gd): las pantallas y ventanas se diseñan a
## 640x360 y se centran con design_frame(); los fondos y velos se estiran a todo
## el lienzo con bleed().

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
## Tamaño de diseño de pantallas y ventanas (el lienzo nunca es menor, salvo
## ventanas del navegador de menos de 640x360).
const DESIGN := Vector2(640, 360)


var font: Font
var font_x2: Font
var theme: Theme
var _tex_cache: Dictionary = {}
## Animaciones: 0 = normales, 1 = rápidas (x2), 2 = sin animar. Se conserva entre pantallas.
var anim_mode := 0
const ANIM_NAMES := ["Anim: normal", "Anim: rápida", "Anim: off"]
var _fade: ColorRect
## Aviso de logros conseguidos (scripts/ui/achievement_toast.gd).
var toast: AchievementToast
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
	# el fundido sigue aunque el juego se pause a mitad (si no, se queda en negro)
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_fade, "color:a", 1.0, dur(0.14))
	await tw.finished
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	var tw2 := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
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
	# avisos de logros (Meta.achieved), por encima del juego y de los menús
	var tl := CanvasLayer.new()
	tl.layer = 95
	add_child(tl)
	toast = AchievementToast.new()
	toast.theme = theme
	tl.add_child(toast)
	_hook_achievements.call_deferred()
	_dev_args.call_deferred()


## Meta se carga después que UI: la conexión va diferida.
func _hook_achievements() -> void:
	var meta := get_node_or_null("/root/Meta")
	if meta != null and not meta.achieved.is_connected(toast.push):
		meta.achieved.connect(toast.push)


## Atajos de desarrollo (argumentos tras "--"):
##   --start=<personaje>   empieza partida directamente (--stage=<fase> opcional)
##   --time=<s>            empieza en ese segundo de la fase (oleadas más duras)
##   --autopick            elige sola el arma inicial (la emblemática si sale) y la
##                         primera mejora al subir de nivel
##   --god                 el jugador no recibe daño
##   --weapons=<id[:nivel],...>  empieza con esas armas (sin elegir arma inicial)
##   --passives=<id[:nivel],...> empieza con esas pasivas
##   --drop=<id,...>       suelta esos objetos del mapa alrededor del jugador
##   --levels=<n>          empieza con n subidas de nivel pendientes
##   --scene=<ruta.tscn>   abre esa escena
##   --shot=<archivo.png>  guarda una captura tras --frames=N (60) y sale
##   --perf                medidor de rendimiento (también con F3 en partida)
##   --lowend              como en móvil (tope de enemigos scaling.max_enemies_mobile)
##   --unlock              todos los mapas abiertos (no se guarda)
##   --comisiones=<n>      suma n comisiones a la cartera (sí se guarda)
## En el export Web van en la URL (?start=perro_farsez&time=300&god&autopick&perf),
## pero solo si la página se sirve desde localhost o 127.0.0.1.
func _dev_args() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	args.merge(_web_dev_args())
	if args.is_empty():
		return
	var session := get_node("/root/Session")
	session.dev_perf = args.has("perf")
	session.dev_low_end = args.has("lowend")
	session.dev_autopick = args.has("autopick")
	session.dev_god = args.has("god")
	session.dev_start_time = float(args.get("time", 0))
	session.dev_weapons = str(args.get("weapons", ""))
	session.dev_passives = str(args.get("passives", ""))
	session.dev_drops = str(args.get("drop", ""))
	session.dev_levels = int(args.get("levels", 0))
	var meta := get_node("/root/Meta")
	meta.dev_unlock_all = args.has("unlock")
	# modos de partida para esta sesión, sin guardarlos: ?modos=limit_break,slots:3,endless
	if args.has("modos"):
		for part in str(args["modos"]).split(",", false):
			var kv := part.split(":")
			meta.modes[kv[0]] = int(kv[1]) if kv.size() > 1 else true
	if args.has("comisiones"):
		meta.add_commissions(int(args["comisiones"]))
	if args.has("start"):
		session.choose(args["start"], str(args.get("stage", "")))
		get_tree().change_scene_to_file(session.SCENE_GAME)
	elif args.has("scene"):
		get_tree().change_scene_to_file(args["scene"])
	if args.has("shot"):
		for i in int(args.get("frames", 60)):
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png(args["shot"])
		get_tree().quit()


## Parámetros de desarrollo en la URL del export Web, solo en local.
func _web_dev_args() -> Dictionary:
	var args := {}
	if not OS.has_feature("web"):
		return args
	var loc: JavaScriptObject = JavaScriptBridge.get_interface("location")  # sin eval (CSP)
	var host := str(loc.hostname) if loc else ""
	if host != "localhost" and host != "127.0.0.1":
		return args
	var q := str(loc.search).trim_prefix("?")
	for part in q.split("&", false):
		var kv := part.split("=", true, 1)
		args[kv[0].uri_decode()] = kv[1].uri_decode() if kv.size() > 1 else ""
	return args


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


## Marco 9-slice de assets/ui/<name>.png (tools/art/ui.py) con los márgenes de
## contenido de `like` (así nada cambia de tamaño). Sin la textura, `like`.
func frame(name: String, like: StyleBox) -> StyleBox:
	var t := tex("res://assets/ui/%s.png" % name)
	if t == null:
		return like
	var sb := StyleBoxTexture.new()
	sb.texture = t
	sb.set_texture_margin_all(3)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		sb.set_content_margin(side, like.get_content_margin(side))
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
	# marcos 9-slice de assets/ui (tools/art/ui.py): canto de 2 px abajo, luz y sombra
	t.set_stylebox("normal", "Button", frame("btn", bn))
	t.set_stylebox("hover", "Button", frame("btn_hover", bn))
	t.set_stylebox("pressed", "Button", frame("btn_pressed", bn))
	t.set_stylebox("disabled", "Button", frame("btn_disabled", bn))
	# el foco va encima del estado (normal/hover/pulsado): solo un filete dorado
	var bf := box(Color(0, 0, 0, 0), C_GOLD, 1, 4)
	bf.draw_center = false
	t.set_stylebox("focus", "Button", bf)
	# Botón principal (acción recomendada de la pantalla): tinta sobre dorado
	t.set_type_variation("PrimaryButton", "Button")
	t.set_color("font_color", "PrimaryButton", C_INK)
	t.set_color("font_hover_color", "PrimaryButton", Color.BLACK)
	t.set_color("font_pressed_color", "PrimaryButton", Color.BLACK)
	t.set_color("font_focus_color", "PrimaryButton", C_INK)
	t.set_color("font_disabled_color", "PrimaryButton", Color("8a7a50"))
	t.set_stylebox("normal", "PrimaryButton", frame("btn_primary", bn))
	t.set_stylebox("hover", "PrimaryButton", frame("btn_primary_hover", bn))
	t.set_stylebox("pressed", "PrimaryButton", frame("btn_primary_pressed", bn))
	var pd := bn.duplicate()
	pd.bg_color = Color("4a4030")
	pd.border_color = Color("120d18")
	t.set_stylebox("disabled", "PrimaryButton", pd)
	var pf := box(Color(0, 0, 0, 0), Color.WHITE, 1, 4)
	pf.draw_center = false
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
	t.set_stylebox("panel", "PanelContainer", frame("panel", box(C_PANEL, C_BORDER, 1, 8)))
	t.set_stylebox("panel", "Panel", frame("panel", box(C_PANEL, C_BORDER, 1, 0)))
	t.set_type_variation("PaperPanel", "PanelContainer")
	t.set_stylebox("panel", "PaperPanel", frame("paper", box(C_PAPER, C_INK, 1, 8)))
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
	# --- Scroll: barra fina que se ve sobre fondo oscuro
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	var sg := box(C_PANEL, C_BORDER, 1, 0)
	t.set_stylebox("scroll", "VScrollBar", sg)
	t.set_stylebox("grabber", "VScrollBar", box(C_DIM, C_BORDER, 1, 0))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(C_GOLD, C_BORDER, 1, 0))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(C_GOLD, C_BORDER, 1, 0))
	t.set_constant("separation", "VBoxContainer", 4)
	t.set_constant("separation", "HBoxContainer", 4)
	# --- Tooltips estándar (los ricos usan TipBox)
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


## `max_px` > 0: baja la escala entera hasta que el lado mayor quepa en ese
## tamaño (iconos más grandes que los demás no se salen de su marco); si ni a x1
## cabe, se encoge conservando la proporción.
func image(path: String, scale := 1, max_px := 0) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex(path)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	if r.texture and max_px > 0:
		var big := maxf(r.texture.get_width(), r.texture.get_height())
		while scale > 1 and big * scale > max_px:
			scale -= 1
		if big > max_px:
			r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			r.custom_minimum_size = Vector2(max_px, max_px)
			r.size = r.custom_minimum_size
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			return r
	if r.texture:
		r.custom_minimum_size = r.texture.get_size() * scale
		r.size = r.custom_minimum_size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Fondo 320x180 a pantalla completa: x2 en 16:9; en otras proporciones, el
## mayor múltiplo entero que cabe, centrado, sin recortar nada: lo que sobra
## arriba y abajo se rellena con el color de la primera y la última fila, y lo
## de los lados, estirando la primera y la última columna.
## Pensado como hijo directo de un design_frame().
func background(path: String, dim := 0.0) -> Control:
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.clip_contents = true
	# Más alto que 16:9 (4:3, móvil en vertical) solo se cubre el ancho: arriba y
	# abajo se rellenan con el color de la primera y la última fila de la imagen.
	var top := ColorRect.new()
	var bottom := ColorRect.new()
	for c: ColorRect in [top, bottom]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(c)
	# Más ancho (21:9) se cubre el alto y los lados se rellenan estirando la
	# primera y la última columna (el cielo y el suelo siguen sin cortes): así
	# no se recorta arriba ni abajo, donde están el logo y las banderas.
	var left := TextureRect.new()
	var right := TextureRect.new()
	var r := image(path, 2)
	var img: Image = r.texture.get_image() if r.texture else null
	for side: TextureRect in [left, right]:
		side.mouse_filter = Control.MOUSE_FILTER_IGNORE
		side.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		side.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		side.stretch_mode = TextureRect.STRETCH_SCALE
		if img:
			var at := AtlasTexture.new()
			at.atlas = r.texture
			at.region = Rect2(0 if side == left else img.get_width() - 1, 0, 1, img.get_height())
			side.texture = at
		holder.add_child(side)
	holder.add_child(r)
	if img:
		top.color = img.get_pixel(img.get_width() / 2, 0)
		bottom.color = img.get_pixel(img.get_width() / 2, img.get_height() - 1)
	# múltiplo entero de la imagen (nítido), centrado; lo que sobra se recorta
	holder.resized.connect(func():
		if r.texture == null:
			return
		var ts := r.texture.get_size()
		var hs := holder.size
		# la mayor escala entera que cabe entera (mínimo x2): nunca se recorta el
		# logo ni las banderas; lo que sobra se rellena (franjas y columnas)
		var k := maxf(2.0, floorf(minf(hs.x / ts.x, hs.y / ts.y) + 0.01))
		r.custom_minimum_size = ts * k
		r.size = ts * k
		r.position = ((hs - r.size) * 0.5).floor()
		top.size = Vector2(hs.x, maxf(0.0, r.position.y))
		bottom.position = Vector2(0, r.position.y + r.size.y)
		bottom.size = Vector2(hs.x, maxf(0.0, hs.y - bottom.position.y))
		left.position = Vector2(0, r.position.y)
		left.size = Vector2(maxf(0.0, r.position.x), r.size.y)
		right.position = Vector2(r.position.x + r.size.x, r.position.y)
		right.size = Vector2(maxf(0.0, hs.x - right.position.x), r.size.y))
	if dim > 0:
		var c := ColorRect.new()
		c.color = Color(C_BG, dim)
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(c)
	return bleed(holder)


## Centra `c` (pantalla o ventana diseñada a 640x360) en el lienzo, que con
## aspect "expand" puede ser más ancho (21:9) o más alto (4:3, móvil en
## vertical). Sus hijos marcados con bleed() se estiran a todo el lienzo y se
## recolocan al cambiar el tamaño de la ventana.
func design_frame(c: Control) -> void:
	c.anchor_left = 0.5
	c.anchor_right = 0.5
	c.anchor_top = 0.5
	c.anchor_bottom = 0.5
	c.offset_left = -DESIGN.x * 0.5
	c.offset_right = DESIGN.x * 0.5
	c.offset_top = -DESIGN.y * 0.5
	c.offset_bottom = DESIGN.y * 0.5
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH
	c.grow_vertical = Control.GROW_DIRECTION_BOTH
	if not c.item_rect_changed.is_connected(_fit_bleeds):
		c.item_rect_changed.connect(_fit_bleeds.bind(c))


## Marca `n` (hijo directo de un design_frame) para que se estire fuera del
## diseño. `mode`: "full" cubre todo el lienzo (fondos, velos de ventanas); "x",
## todo el ancho conservando y y alto (filetes); "x_down", todo el ancho y hasta
## el borde de abajo (franjas inferiores). Fuera del diseño no hay nada
## interactivo: solo se estira lo decorativo y lo que bloquea clics.
func bleed(n: Control, mode := "full") -> Control:
	n.set_meta("bleed", mode)
	n.tree_entered.connect(func(): _fit_bleed.call_deferred(n))
	return n


func _fit_bleeds(c: Control) -> void:
	for n in c.get_children():
		if n is Control and n.has_meta("bleed"):
			_fit_bleed(n)


func _fit_bleed(n: Control) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree():
		return
	var p := n.get_parent_control()
	var vp := n.get_viewport_rect().size
	var o := p.get_global_rect().position if p else Vector2.ZERO
	var mode: String = n.get_meta("bleed")
	if mode == "x" or mode == "x_down":
		n.position.x = -o.x
		n.size.x = vp.x
		if mode == "x_down":
			n.size.y = vp.y - o.y - n.position.y
	else:
		n.set_anchors_preset(Control.PRESET_TOP_LEFT)
		n.position = -o
		n.size = vp


func panel(bg := C_PANEL, border := C_BORDER, margin := 8) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := box(bg, border, 1, margin)
	# la ficha estándar lleva el marco con luz y sombra del tema
	p.add_theme_stylebox_override("panel", frame("panel", sb) if bg == C_PANEL and border == C_BORDER else sb)
	return p


## Fondo de ficha (sin contenedor) en un rectángulo fijo, con el marco del tema.
func card_bg(pos: Vector2, sz: Vector2, alpha := 0.94) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = sz
	p.self_modulate = Color(1, 1, 1, alpha)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Cabecera de pantalla: título grande en (x, S2) y filete dorado con sombra
## debajo (y = 34), igual en todas las pantallas.
func header(parent: Node, text: String, x := S4) -> Label:
	var t := styled(text, "TitleLabel")
	t.position = Vector2(x, S2)
	parent.add_child(t)
	parent.add_child(rect(Vector2(x, 34), Vector2(640 - x - S4, 1), Color(C_GOLD, 0.7)))
	parent.add_child(rect(Vector2(x + 1, 35), Vector2(640 - x - S4, 1), Color(C_BORDER, 0.8)))
	return t


## Sello de goma (fin de partida, mapas cerrados): texto en mayúsculas con
## doble filete del color dado.
func stamp(text: String, color: Color, big := false) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := box(Color(C_BG, 0.75), color, 2, 3)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(label(text, big, color))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Entrada escalonada de una pantalla: cada nodo aparece con un fundido corto y,
## si no está dentro de un contenedor, sube `rise` px hasta su sitio. Respeta
## el modo de animación (sin animar = nada).
func enter(nodes: Array, step := 0.04, rise := 6.0) -> void:
	if anim_mode == 2:
		return
	for i in nodes.size():
		var n: CanvasItem = nodes[i]
		if n == null:
			continue
		n.modulate.a = 0.0
		var tw := n.create_tween()
		if i > 0:
			tw.tween_interval(dur(step * i))
		tw.tween_property(n, "modulate:a", 1.0, dur(0.16))
		if n is Control and not (n.get_parent() is Container):
			var c := n as Control
			var y := c.position.y
			c.position.y = y + rise
			tw.parallel().tween_property(c, "position:y", y, dur(0.16)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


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
