extends Node
## Escalado de la ventana: el juego llena todo el lienzo (sin bandas negras) y el
## pixel art sigue nítido.
##
## project.godot usa stretch "viewport" + aspect "expand": el lienzo lógico mide
## como mínimo 640x360 y crece por el lado que sobre (21:9 ve más mundo a los
## lados; 4:3 y el móvil en vertical, más arriba y abajo). Este autoload elige
## cada vez que cambia la ventana cuántos píxeles físicos mide un píxel del
## juego:
##  - Entero (2, 3, 4...) si con él la pantalla enseña como mucho un
##    INT_MAX_EXTRA más que la base en su lado corto: todos los píxeles miden lo
##    mismo, sin "baile" al mover la cámara.
##  - Si no, fraccional (filtro Nearest, así que sigue sin desenfocarse): con un
##    entero la vista lógica crecería demasiado (p. ej. 1900x1000 a x2 enseñaría
##    950x500, casi el doble de mundo que a 1920x1080) y los textos se verían
##    diminutos. Los píxeles miden n o n+1 físicos, poco visible a partir de x3.
## El navegador da el lienzo en píxeles físicos (allow_hidpi), así que en móviles
## con devicePixelRatio 2-3 casi siempre cae en entero.

const BASE := Vector2i(640, 360)
## Cuánto más que la base puede enseñar el lado corto con escala entera.
const INT_MAX_EXTRA := 1.2

## Factor y tamaño lógico aplicados la última vez (para tests y depuración).
var factor := 1.0
var integer := false


func _ready() -> void:
	var root := get_tree().root
	root.size_changed.connect(_fit)
	_fit()


## Escala para una ventana de `win` píxeles físicos: {factor, integer, size}.
## `size` es el lienzo lógico (>= BASE en los dos ejes).
static func compute(win: Vector2i) -> Dictionary:
	var w := maxf(1.0, win.x)
	var h := maxf(1.0, win.y)
	var s := minf(w / BASE.x, h / BASE.y)
	var si := floorf(s)
	var use_int := si >= 1.0 and s / si <= INT_MAX_EXTRA
	var f := si if use_int else s
	# Un poco menos que la base por redondeos no importa (la UI tiene margen);
	# con ventanas menores que 640x360 (f < 1) se reduce, como antes.
	# Entero: hacia abajo (si no, Godot bajaría al entero anterior).
	var size := Vector2i(int(w / f), int(h / f)) if use_int else Vector2i(roundi(w / f), roundi(h / f))
	return {"factor": f, "integer": use_int, "size": size}


func _fit() -> void:
	var root := get_tree().root
	if root.content_scale_mode != Window.CONTENT_SCALE_MODE_VIEWPORT:
		return
	var r := compute(root.size)
	factor = r["factor"]
	integer = r["integer"]
	# Con aspect "expand", content_scale_size = ventana / factor hace que Godot
	# use justo ese factor (el mínimo de los dos ejes). En modo entero, Godot
	# redondea hacia abajo y centra: sobran menos de `factor` píxeles físicos.
	root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER if integer else Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	root.content_scale_size = r["size"]
