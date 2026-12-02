class_name IntentInfo
extends RefCounted
## Describe lo que hará un enemigo este turno (solo lectura: lee el intent
## actual y `Combat.intent_preview`, no cambia el combate). Lo usa el chip de
## intención y su tooltip.

const KIND_LABEL := {
	"attack": "Ataque", "block": "Defensa", "buff": "Potenciación", "debuff": "Debilitar",
	"summon": "Invocación", "stunned": "Aturdido", "unknown": "Desconocida",
}


## Devuelve {kind, title, subtitle, text (número del chip), lines: Array[String],
## statuses: Array[[nombre, descripción]], extra_icons: Array[String] (tipos secundarios)}.
static func describe(combat: Combat, u: Unit) -> Dictionary:
	var pv := combat.intent_preview(u)
	var kind := str(pv.kind)
	var out := {"kind": kind, "title": str(pv.name), "subtitle": KIND_LABEL.get(kind, "Desconocida"),
		"text": "", "lines": [], "statuses": [], "extra_icons": []}
	if kind == "stunned":
		out.title = "Aturdido"
		out.lines.append("Pierde este turno: no hará nada.")
		return out
	var dmg := int(pv.damage)
	var times := int(pv.times)
	if dmg > 0 or kind == "attack":
		out.text = str(dmg) + ("x%d" % times if times > 1 else "")
		if times > 1:
			out.lines.append("Te hará %d de daño %d veces (%d en total)." % [dmg, times, dmg * times])
		else:
			out.lines.append("Te hará %d de daño." % dmg)
	var ctx := combat._ctx(u, null, combat.player, null, null)
	var sdb: Dictionary = Database.data.statuses
	var secondary := {}
	for fx in u.current_intent.get("effects", []):
		if not (fx is Dictionary):
			continue
		var act := str(fx.get("action", ""))
		var amt := int(combat.value(fx.get("amount", 0), ctx)) if fx.has("amount") else 0
		var on_player := str(fx.get("target", "self")) in ["player", "all", "chosen_enemy"]
		match act:
			"block":
				out.lines.append("Gana %d de Bloqueo." % amt)
				secondary["block"] = true
			"heal":
				out.lines.append("Recupera %d de vida." % amt)
			"apply_status":
				var sid := str(fx.get("status", ""))
				var sd: Dictionary = sdb.get(sid, {})
				var nm := str(sd.get("name", sid))
				out.lines.append(("Te aplica %d de %s." if on_player else "Gana %d de %s.") % [amt, nm])
				out.statuses.append([nm, str(sd.get("description", "")).replace(" X ", " %d " % amt)])
				secondary["debuff" if on_player else "buff"] = true
			"summon":
				out.lines.append("Invoca a un aliado.")
				secondary["summon"] = true
			"add_card":
				out.lines.append("Añade una carta a tu mazo.")
			"lose_energy":
				out.lines.append("Te quita %d de energía." % amt)
			"discard":
				out.lines.append("Te hace descartar %d carta(s)." % amt)
	if out.lines.is_empty():
		out.lines.append("Sus planes no están claros.")
	for k in secondary:
		if k != kind:
			out.extra_icons.append(k)
	return out
