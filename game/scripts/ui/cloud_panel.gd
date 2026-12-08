class_name CloudPanel
extends Overlay
## Guardado en la nube (CloudSave): entrar con Google (si el servidor lo
## ofrece) o usar un código: verlo y copiarlo, crear uno, meter el de otro
## dispositivo (con confirmación: se fusiona con lo de aquí), sincronizar a
## mano, desvincular o cerrar sesión y borrar lo de la nube. Teclado, ratón y táctil; en el navegador «Pegar» abre
## el cuadro de texto del sistema, que deja pegar también en el móvil.

var _status: Label
var _msg: Label
var _code_row: Control
var _code_lbl: Label
var _create_btn: Button
var _sync_btn: Button
var _unlink_btn: Button
var _delete_btn: Button
var _google_row: Control
var _google_btn: Button
var _google_lbl: Label
var _code_head: Label
var _link_box: Control
var _copy_btn: Button
var _input: LineEdit
var _paste_btn: Button
var _link_btn: Button
## Fila de confirmación (vincular o desvincular): texto, sí, no.
var _confirm: Control
var _confirm_lbl: Label
var _confirm_yes: Button
var _confirm_no: Button
var _pending := ""  # "link" | "unlink" | "logout" | "delete" | "google"
## Callback JS de «Copiar» si el portapapeles falla (hay que guardarlo vivo).
var _clip_fail: JavaScriptObject


func _ready() -> void:
	frame("Guardado en la nube")
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", UI.S1)
	v.custom_minimum_size = Vector2(body.size.x, 0)
	body.add_child(v)
	v.add_child(UI.styled("Opcional: lleva tu progreso a otro dispositivo con un código (sin datos personales; no lo compartas) o con tu cuenta de Google.", "DimLabel", int(body.size.x)))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", UI.S3)
	v.add_child(top)
	_status = UI.label("", false, UI.C_DIM)
	_status.custom_minimum_size = Vector2(380, 0)
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status.clip_text = true
	top.add_child(_status)
	# Aviso de privacidad: página estática del sitio (web/privacidad.html).
	if CloudSave.origin != "":
		var priv := UI.button("Qué se guarda (privacidad)", func(): OS.shell_open(CloudSave.origin + "/privacidad"), 0, "GhostButton")
		top.add_child(priv)

	# --- cuenta de Google (oculta si el servidor no la ofrece)
	var grow := HBoxContainer.new()
	grow.add_theme_constant_override("separation", UI.S2)
	_google_btn = UI.button("Entrar con Google", func(): _ask("google"), 0, "PrimaryButton")
	grow.add_child(_google_btn)
	_google_lbl = UI.label("", false, UI.C_DIM)
	_google_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grow.add_child(_google_lbl)
	_google_row = grow
	v.add_child(grow)

	# --- tu código
	_code_head = UI.styled("Tu código", "HeadingLabel")
	v.add_child(_code_head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UI.S2)
	v.add_child(row)
	_code_lbl = UI.shadow_label("", true, UI.C_GOLD)
	_code_lbl.custom_minimum_size = Vector2(300, 0)
	row.add_child(_code_lbl)
	_copy_btn = UI.button("Copiar", _copy, 70)
	_copy_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_copy_btn)
	_code_row = row
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", UI.S1)
	v.add_child(acts)
	_create_btn = UI.button("Crear código con mi progreso", _create, 0, "PrimaryButton")
	acts.add_child(_create_btn)
	_sync_btn = UI.button("Sincronizar ahora", func(): CloudSave.sync_now(), 0)
	acts.add_child(_sync_btn)
	_unlink_btn = UI.button("Desvincular", func(): _ask("logout" if CloudSave.google else "unlink"), 0, "GhostButton")
	acts.add_child(_unlink_btn)
	_delete_btn = UI.button("Borrar mis datos", func(): _ask("delete"), 0, "GhostButton")
	acts.add_child(_delete_btn)

	# --- continuar en otro dispositivo
	var link_box := VBoxContainer.new()
	link_box.add_theme_constant_override("separation", UI.S1)
	v.add_child(link_box)
	_link_box = link_box
	link_box.add_child(UI.styled("Continuar con un código de otro dispositivo", "HeadingLabel"))
	var irow := HBoxContainer.new()
	irow.add_theme_constant_override("separation", UI.S1)
	link_box.add_child(irow)
	_input = LineEdit.new()
	_input.placeholder_text = "PALABRA-XXXX-XXXX-XXXX"
	_input.custom_minimum_size = Vector2(250, 20)
	_input.max_length = 40
	_input.add_theme_stylebox_override("normal", UI.box(UI.C_BG, UI.C_PANEL_L, 1, 4))
	_input.add_theme_stylebox_override("focus", UI.box(Color(0, 0, 0, 0), UI.C_GOLD, 1, 4))
	_input.add_theme_color_override("font_color", UI.C_TEXT)
	_input.add_theme_color_override("font_placeholder_color", Color(UI.C_DIM, 0.6))
	_input.add_theme_color_override("caret_color", UI.C_GOLD)
	_input.text_submitted.connect(func(_t): _ask("link"))
	irow.add_child(_input)
	_paste_btn = UI.button("Pegar", _paste, 60)
	irow.add_child(_paste_btn)
	_link_btn = UI.button("Usar este código", func(): _ask("link"), 0, "PrimaryButton")
	irow.add_child(_link_btn)

	# --- confirmación
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", UI.S1)
	_confirm_lbl = UI.styled("", "Label", int(body.size.x))
	c.add_child(_confirm_lbl)
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", UI.S1)
	_confirm_yes = UI.button("", _confirmed, 0, "PrimaryButton")
	_confirm_no = UI.button("Cancelar", func(): _ask(""), 0, "GhostButton")
	crow.add_child(_confirm_yes)
	crow.add_child(_confirm_no)
	c.add_child(crow)
	_confirm = c
	v.add_child(c)
	_msg = UI.label("", false, UI.C_DIM)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.custom_minimum_size = Vector2(body.size.x, 0)
	v.add_child(_msg)
	CloudSave.status_changed.connect(_refresh)
	CloudSave.account_changed.connect(_refresh)


## Al abrir se pregunta (una vez) si hay Google y se cuenta cómo fue la vuelta.
func open() -> void:
	_pending = ""
	_msg.text = ""
	super()
	match CloudSave.login_result:
		"ok":
			_say("Sesión iniciada. Tu progreso se junta con el de la cuenta.", UI.C_GREEN)
		"cancel":
			_say("No has entrado con Google. Todo sigue como estaba.", UI.C_DIM)
		"full":
			_say("Hoy no se pueden crear más cuentas; prueba mañana.", UI.C_RED)
		"error":
			_say("No se pudo entrar con Google. Prueba otra vez.", UI.C_RED)
	CloudSave.login_result = ""
	if CloudSave.enabled and not CloudSave.google_available:
		CloudSave.fetch_account()


func _first_focus() -> Control:
	if not CloudSave.enabled:
		return super()
	if CloudSave.google:
		return _sync_btn
	return _copy_btn if CloudSave.is_linked() else _create_btn


func _refresh() -> void:
	var on: bool = CloudSave.enabled
	var linked: bool = CloudSave.is_linked()
	var google: bool = CloudSave.google
	var has_code: bool = CloudSave.code != "" and not google
	_status.text = "Estado: " + (CloudSave.status_text() if on else "solo disponible en la versión web")
	var st: int = CloudSave.status
	_status.add_theme_color_override("font_color", UI.C_GREEN if st == CloudSave.Status.OK
		else UI.C_RED if st == CloudSave.Status.ERROR
		else UI.C_GOLD if st == CloudSave.Status.OFFLINE else UI.C_DIM)
	_google_row.visible = google or CloudSave.can_google()
	_google_btn.visible = not google
	_google_lbl.text = "Sesión de Google iniciada (dura 60 días)." if google else "Solo mayores de 14 años."
	_google_lbl.add_theme_color_override("font_color", UI.C_GREEN if google else UI.C_DIM)
	_code_head.visible = not google
	_code_row.visible = not google
	_link_box.visible = not google and _pending == ""
	_code_lbl.text = CloudSave.code if has_code else "(sin código)"
	_code_lbl.add_theme_color_override("font_color", UI.C_GOLD if has_code else UI.C_DIM)
	_copy_btn.visible = has_code
	_create_btn.visible = not linked
	_sync_btn.visible = linked
	_unlink_btn.visible = linked
	_unlink_btn.text = "Cerrar sesión" if google else "Desvincular"
	_delete_btn.visible = linked
	var busy: bool = st == CloudSave.Status.SYNCING
	for b in [_google_btn, _create_btn, _sync_btn, _unlink_btn, _delete_btn, _paste_btn, _link_btn, _confirm_yes]:
		b.disabled = not on or busy
	_input.editable = on
	_confirm.visible = _pending != ""


## Pide confirmación antes de vincular o desvincular ("" la quita).
func _ask(what: String) -> void:
	_pending = what
	_msg.text = ""
	if what == "link":
		var c := CloudSave.normalize_code(_input.text)
		if c == "":
			_pending = ""
			_say("Ese código no vale: tiene la forma PALABRA-XXXX-XXXX-XXXX.", UI.C_RED)
			_refresh()
			return
		_input.text = c
		if c == CloudSave.code:
			_pending = ""
			_say("Ya estás usando ese código.", UI.C_DIM)
			_refresh()
			return
		var extra := " Dejarás de sincronizar con %s." % CloudSave.code if CloudSave.is_linked() else ""
		_confirm_lbl.text = "Tu progreso de aquí se fusionará con el de %s: no se pierde nada (los desbloqueos, las mejoras y las comisiones se juntan).%s ¿Seguir?" % [c, extra]
		_confirm_yes.text = "Sí, fusionar"
	elif what == "unlink":
		_confirm_lbl.text = "El progreso se queda en este dispositivo y el código sigue valiendo en los demás. Apúntalo si quieres volver. ¿Desvincular?"
		_confirm_yes.text = "Sí, desvincular"
	elif what == "logout":
		var back := " Seguirás sincronizando con tu código %s." % CloudSave.code if CloudSave.code != "" else ""
		_confirm_lbl.text = "El progreso se queda en este dispositivo y en tu cuenta.%s ¿Cerrar sesión?" % back
		_confirm_yes.text = "Sí, cerrar"
	elif what == "delete":
		var what_txt := "tu cuenta" if CloudSave.google else "tu código"
		if CloudSave.google and CloudSave.code != "":
			what_txt = "tu cuenta y tu código %s" % CloudSave.code
		_confirm_lbl.text = "Se borrará de la nube %s, con su guardado, apodo y marcas. No se puede deshacer. Lo de este dispositivo no se toca. ¿Borrar?" % what_txt
		_confirm_yes.text = "Sí, borrar"
	elif what == "google":
		_confirm_lbl.text = "Irás a Google y volverás al juego. Tu progreso se juntará con el de la cuenta. No guardamos tu correo ni tu nombre. Solo mayores de 14 años."
		_confirm_yes.text = "Sí, ir a Google"
	_refresh()
	if what != "":
		_confirm_no.grab_focus.call_deferred()


func _confirmed() -> void:
	var what := _pending
	_pending = ""
	_refresh()
	if what == "google":
		CloudSave.login_google()
	elif what == "logout" or what == "delete":
		_say("Un momento…", UI.C_DIM)
		var r: Dictionary
		if what == "logout":
			r = await CloudSave.logout()
		else:
			r = await CloudSave.delete_account()
		_say(str(r["message"]), UI.C_GREEN if r["ok"] else UI.C_RED)
		_close_btn.grab_focus.call_deferred()
	elif what == "unlink":
		CloudSave.unlink()
		_say("Desvinculado. Tu progreso sigue aquí.", UI.C_DIM)
		_create_btn.grab_focus.call_deferred()
	elif what == "link":
		_say("Conectando…", UI.C_DIM)
		var r: Dictionary = await CloudSave.link_code(_input.text)
		_say(str(r["message"]), UI.C_GREEN if r["ok"] else UI.C_RED)
		if r["ok"]:
			_input.text = ""
			Audio.sfx("voto")
			_copy_btn.grab_focus.call_deferred()
	_refresh()


func _create() -> void:
	_say("Creando código…", UI.C_DIM)
	var r: Dictionary = await CloudSave.create_code()
	_say("Apunta o copia tu código para usarlo en otro dispositivo." if r["ok"] else str(r["message"]), UI.C_GREEN if r["ok"] else UI.C_RED)
	_refresh()
	if r["ok"]:
		_copy_btn.grab_focus.call_deferred()


## En el navegador, Godot solo deja escribir en el portapapeles dentro del evento
## de entrada; se usa el del navegador (vale tras un clic o una tecla) y, si
## lo rechaza, el cuadro del sistema con el código seleccionado para copiarlo.
func _copy() -> void:
	if OS.has_feature("web"):
		# Sin JavaScriptBridge.eval (la CSP del sitio no permite 'unsafe-eval'):
		# se llama a la API del navegador con el código como argumento.
		var win: JavaScriptObject = JavaScriptBridge.get_interface("window")
		var clip: Variant = win.navigator.clipboard if win else null
		if clip:
			_clip_fail = JavaScriptBridge.create_callback(func(_args): win.prompt("Copia tu código", CloudSave.code))
			clip.writeText(CloudSave.code).catch(_clip_fail)
		elif win:
			win.prompt("Copia tu código", CloudSave.code)
	else:
		DisplayServer.clipboard_set(CloudSave.code)
	_say("Copiado: %s" % CloudSave.code, UI.C_GREEN)


## En el navegador, el cuadro del sistema (deja pegar en el móvil); fuera, el portapapeles.
func _paste() -> void:
	var t := ""
	if OS.has_feature("web"):
		var win: JavaScriptObject = JavaScriptBridge.get_interface("window")
		var r: Variant = win.prompt("Pega o escribe el código de tu otro dispositivo", "") if win else null
		t = str(r) if typeof(r) == TYPE_STRING else ""
	else:
		t = DisplayServer.clipboard_get()
	t = t.strip_edges()
	if t != "":
		_input.text = t
		_ask("link")


func _say(text: String, color: Color) -> void:
	_msg.text = text
	_msg.add_theme_color_override("font_color", color)
