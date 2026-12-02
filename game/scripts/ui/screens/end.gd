extends Control
## Fin de la partida (victoria final o derrota).


func _ready() -> void:
	var win := Run.victory
	var bg := "res://assets/backgrounds/act3_despacho.png" if win else "res://assets/backgrounds/menu.png"
	add_child(UI.background(bg, 0.6))
	var t := UI.shadow_label("¡Has llegado a La Moncloa!" if win else "Fin de la carrera política", true, UI.C_GOLD if win else UI.C_RED)
	t.position = Vector2(0, 90)
	t.size = Vector2(640, 24)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(t)
	var msg := "Cuatro años por delante. Y ya se habla de adelantar elecciones." if win \
		else "Te filtran un audio. Mañana serás tertuliano."
	var m := UI.shadow_label(msg, false, UI.C_TEXT)
	m.position = Vector2(0, 130)
	m.size = Vector2(640, 12)
	m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(m)
	var s := UI.shadow_label("%s · combates ganados: %d · cartas en el mazo: %d" % [
		Run.character.get("name", ""), Run.combats_won, Run.deck.size()], false, UI.C_DIM)
	s.position = Vector2(0, 150)
	s.size = Vector2(640, 12)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(s)
	Run.active = false
	var b := UI.button("Volver al menú", func(): Run.goto(Run.SCENE_MENU), 140)
	b.position = Vector2(250, 200)
	add_child(b)
