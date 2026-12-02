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


func _ready() -> void:
	font = load(FONT_PATH)
	font_x2 = load(FONT_X2_PATH)
	theme = _make_theme()
	get_tree().root.theme = theme
	_dev_args.call_deferred()


## Atajos de desarrollo (argumentos tras "--"):
##   --start=<personaje>  empieza un run y va directo al combate
##   --act=<n> --level=<n> nivel inicial (0-based) con --start
##   --scene=<ruta.tscn>  abre esa escena
##   --shot=<archivo.png> guarda una captura tras --frames=N (60) y sale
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
		get_tree().change_scene_to_file(args.get("scene", run.SCENE_COMBAT))
	elif args.has("scene"):
		get_tree().change_scene_to_file(args["scene"])
	if args.has("shot"):
		for i in int(args.get("frames", 60)):
			await get_tree().process_frame
		if args.has("click_card"):
			var s := get_tree().current_scene
			if s and "combat" in s and s.combat:
				for i in int(args["click_card"]):
					if s.combat.hand.is_empty():
						break
					s.combat.play_card(s.combat.hand[0], s.combat.alive_enemies()[0] if not s.combat.alive_enemies().is_empty() else null)
				for i in 30:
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
	t.set_color("font_color", "Button", C_TEXT)
	t.set_color("font_hover_color", "Button", C_GOLD)
	t.set_color("font_pressed_color", "Button", C_GOLD)
	t.set_color("font_focus_color", "Button", C_TEXT)
	t.set_color("font_disabled_color", "Button", C_DIM.darkened(0.3))
	var bn := box(C_PANEL_L, C_BORDER, 1, 4)
	bn.content_margin_left = 8
	bn.content_margin_right = 8
	bn.border_width_bottom = 2
	t.set_stylebox("normal", "Button", bn)
	var bh := bn.duplicate()
	bh.bg_color = C_PANEL_L.lightened(0.15)
	bh.border_color = C_GOLD
	t.set_stylebox("hover", "Button", bh)
	var bp := bn.duplicate()
	bp.bg_color = C_PANEL
	bp.border_width_bottom = 1
	bp.border_width_top = 2
	t.set_stylebox("pressed", "Button", bp)
	var bd := bn.duplicate()
	bd.bg_color = C_PANEL.darkened(0.3)
	t.set_stylebox("disabled", "Button", bd)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("panel", "PanelContainer", box(C_PANEL, C_BORDER, 1, 6))
	t.set_stylebox("panel", "Panel", box(C_PANEL, C_BORDER, 1, 0))
	t.set_stylebox("panel", "TooltipPanel", box(C_BG, C_GOLD, 1, 4))
	t.set_color("font_color", "TooltipLabel", C_TEXT)
	t.set_font("font", "TooltipLabel", font)
	t.set_font_size("font_size", "TooltipLabel", FONT_SIZE)
	var pb_bg := box(Color("140e18"), C_BORDER, 1, 0)
	var pb_fill := box(C_RED, Color(0, 0, 0, 0), 0, 0)
	t.set_stylebox("background", "ProgressBar", pb_bg)
	t.set_stylebox("fill", "ProgressBar", pb_fill)
	t.set_font_size("font_size", "ProgressBar", FONT_SIZE)
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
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


func button(text: String, cb: Callable, min_w := 0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 18)
	b.pressed.connect(cb)
	b.focus_mode = Control.FOCUS_NONE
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


func panel(bg := C_PANEL, border := C_BORDER, margin := 6) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, border, 1, margin))
	return p


func bar(max_v: int, v: int, fill := C_RED, w := 60) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(w, 7)
	b.max_value = max_v
	b.value = v
	b.show_percentage = false
	b.add_theme_stylebox_override("fill", box(fill, Color(0, 0, 0, 0), 0, 0))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func icon_value(icon_path: String, text: String, color := C_TEXT, tip := "") -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 2)
	h.add_child(image(icon_path))
	var l := label(text, false, color)
	h.add_child(l)
	h.tooltip_text = tip
	h.mouse_filter = Control.MOUSE_FILTER_PASS if tip != "" else Control.MOUSE_FILTER_IGNORE
	return h


func type_name(t: String) -> String:
	return str(get_node("/root/Database").data.vocab.get("types", {}).get(t, t))


func rarity_name(r: String) -> String:
	return str(get_node("/root/Database").data.vocab.get("rarities", {}).get(r, r))


func card_tooltip(c: CardInstance) -> String:
	var s := "%s (%s, %s)\n%s" % [c.display_name(), type_name(c.type()), rarity_name(c.rarity()), c.description()]
	if c.flavor() != "":
		s += "\n«%s»" % c.flavor()
	return s
