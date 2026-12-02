extends Control
## Fin de la partida (victoria final o derrota), como portada de periódico.


func _ready() -> void:
	var win := Run.victory
	var bg := "res://assets/backgrounds/act3_despacho.png" if win else "res://assets/backgrounds/menu.png"
	add_child(UI.background(bg, 0.7))
	var p := PanelContainer.new()
	p.theme_type_variation = "PaperPanel"
	p.position = Vector2(48, 60)
	p.custom_minimum_size = Vector2(544, 0)
	add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", UI.S2)
	p.add_child(v)
	var accent := Color("8a2430")
	v.add_child(UI.label("EDICIÓN ESPECIAL" if win else "ÚLTIMA HORA", false, accent))
	var headline := UI.label("¡Has llegado a La Moncloa!" if win else "Fin de la carrera política", true, UI.C_INK)
	headline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	headline.custom_minimum_size = Vector2(520, 0)
	v.add_child(headline)
	v.add_child(UI.rect(Vector2.ZERO, Vector2(520, 2), UI.C_INK))
	(v.get_child(v.get_child_count() - 1) as Control).custom_minimum_size = Vector2(520, 2)
	var msg := "Cuatro años por delante. Y ya se habla de adelantar elecciones." if win \
		else "Te filtran un audio. Mañana serás tertuliano."
	var m := UI.label(msg, false, UI.C_INK)
	m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.custom_minimum_size = Vector2(520, 0)
	v.add_child(m)
	var s := UI.label("%s · combates ganados: %d · cartas en el mazo: %d" % [
		Run.character.get("name", ""), Run.combats_won, Run.deck.size()], false, Color("5a4a60"))
	v.add_child(s)
	Run.active = false
	var b := UI.button("Volver al menú", func(): Run.goto(Run.SCENE_MENU), 150, "PrimaryButton")
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(b)
	b.grab_focus()
