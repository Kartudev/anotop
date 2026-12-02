extends Control
## Recompensa tras ganar: elige 1 de 3 cartas (se muestran al doble de tamaño
## para que se lean enteras) o sáltala.

const MARGIN := 20


func _ready() -> void:
	var lv := Run.current_level()
	add_child(UI.background(str(lv.get("background", "res://assets/backgrounds/menu.png")), 0.78))
	var t := UI.styled("¡Victoria!", "TitleLabel")
	t.position = Vector2(MARGIN, 12)
	add_child(t)
	var sub := UI.styled("Elige una carta para tu mazo. Se queda hasta el final de la campaña.", "DimLabel")
	sub.position = Vector2(MARGIN, 42)
	add_child(sub)
	var offers := Run.card_rewards(3)
	var gap := 12
	var cw := int(CardView.SIZE.x) * 2
	for i in offers.size():
		var d: CardDef = offers[i]
		var cv := CardView.new().setup(CardInstance.new(d))
		cv.scale = Vector2(2, 2)
		cv.position = Vector2(MARGIN + i * (cw + gap), 70)
		cv.clicked.connect(func(_v): _pick(d.id))
		add_child(cv)
	var skip := UI.button("Saltar recompensa", _skip, 130, "GhostButton")
	skip.position = Vector2(MARGIN, 328)
	add_child(skip)


func _pick(id: String) -> void:
	Run.add_card(id)
	Run.goto(Run.SCENE_MAP)


func _skip() -> void:
	Run.goto(Run.SCENE_MAP)
