class_name OptionsPanel
extends Overlay
## Opciones: números de daño (apagados / discretos / normales / grandes, con
## muestra en vivo), velocidad de las transiciones entre pantallas y volumen de
## la música y los efectos. Se guardan al momento en local (Settings).

## Buses con control de volumen (el de Voz se añadirá cuando haya voces).
const SOUND_ROWS := [["Música", "Musica"], ["Efectos", "Efectos"]]

var _groups: Dictionary = {}  # clave -> Array[Button]
var _preview: Control
## Panel del guardado en la nube (lo pone el menú; sin él no sale el botón).
var cloud: CloudPanel


func _ready() -> void:
	frame("Opciones")
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", UI.S2)
	body.add_child(v)
	v.add_child(_section("Números de daño", "Lo que restan tus golpes, encima de cada rival."))
	v.add_child(_choice("numbers", Settings.DAMAGE_NUMBERS, func(i): Settings.set_damage_numbers(i)))
	_preview = NumberPreview.new()
	_preview.custom_minimum_size = Vector2(300, 40)
	v.add_child(_preview)
	v.add_child(UI.rect(Vector2.ZERO, Vector2(1, UI.S1), Color(0, 0, 0, 0)))
	v.add_child(_section("Transiciones", "El fundido al cambiar de pantalla."))
	v.add_child(_choice("transitions", Settings.TRANSITIONS, func(i): Settings.set_transitions(i)))
	v.add_child(UI.rect(Vector2.ZERO, Vector2(1, UI.S1), Color(0, 0, 0, 0)))
	v.add_child(UI.styled("Sonido", "HeadingLabel"))
	for row in SOUND_ROWS:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", UI.S1)
		var l := UI.label(str(row[0]), false, UI.C_DIM)
		l.custom_minimum_size = Vector2(56, 0)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(l)
		var bus: String = row[1]
		h.add_child(_choice("vol_" + bus, Settings.VOLUMES, func(i):
			Settings.set_volume(bus, i)
			if bus == "Efectos":
				Audio.sfx("voto"), 56))
		v.add_child(h)
	var note := UI.label("Se guardan en este dispositivo y se aplican al momento.", false, UI.C_DIM)
	note.position = Vector2(0, 266)
	body.add_child(note)
	if cloud != null:
		var cb := UI.button("Guardado en la nube…", func(): cloud.open(), 150, "GhostButton")
		# en la línea de «Se guardan en este dispositivo», que es de lo que trata
		cb.position = Vector2(body.size.x - 150, 261)
		body.add_child(cb)


func _refresh() -> void:
	_mark("numbers", Settings.damage_numbers)
	_mark("transitions", Settings.transitions)
	for row in SOUND_ROWS:
		_mark("vol_" + str(row[1]), int(Settings.volumes[row[1]]))
	_preview.queue_redraw()


func _first_focus() -> Control:
	return _groups["numbers"][Settings.damage_numbers]


func _section(title: String, sub: String) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.add_child(UI.styled(title, "HeadingLabel"))
	v.add_child(UI.styled(sub, "DimLabel"))
	return v


## Botones excluyentes: el elegido va en dorado.
func _choice(key: String, names: Array, cb: Callable, w := 92) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", UI.S1)
	var btns: Array[Button] = []
	for i in names.size():
		var b := UI.button(str(names[i]), func():
			cb.call(i)
			_mark(key, i)
			_preview.queue_redraw(), w, "GhostButton")
		h.add_child(b)
		btns.append(b)
	_groups[key] = btns
	return h


func _mark(key: String, idx: int) -> void:
	var btns: Array = _groups[key]
	for i in btns.size():
		var b: Button = btns[i]
		b.theme_type_variation = "PrimaryButton" if i == idx else "GhostButton"


## Muestra de cómo se verán los números (mismo dibujo que WorldView).
class NumberPreview:
	extends Control

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("2e3a2a"))
		draw_rect(Rect2(Vector2.ZERO, size), UI.C_BORDER, false)
		var mode: int = Settings.damage_numbers
		if mode == Settings.NUMBERS_OFF:
			draw_string(UI.font, Vector2(UI.S2, 26), "Sin números: solo verás el destello del golpe.", HORIZONTAL_ALIGNMENT_LEFT, -1, UI.FONT_SIZE, UI.C_DIM)
			return
		var big := mode == Settings.NUMBERS_BIG
		var font: Font = UI.font_x2 if big else UI.font
		var fs: int = UI.FONT_SIZE_X2 if big else UI.FONT_SIZE
		var a := 0.55 if mode == Settings.NUMBERS_SUBTLE else 1.0
		var sh := Vector2(2, 2) if big else Vector2(1, 1)
		var y := 30.0 if big else 26.0
		var x := 12.0
		for txt in ["12", "37", "8", "145"]:
			draw_string(font, Vector2(x, y) + sh, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UI.C_BORDER, a))
			draw_string(font, Vector2(x, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, a))
			x += 70.0
			y += -6.0 if int(x) % 140 == 0 else 6.0
