extends "res://scripts/ui/screen_base.gd"
## Skills: shows the active character's two skills and lets the player upgrade them with coins.

const MAX_SKILL := 5


func _ready() -> void:
	title_key = "menu_skills"
	back_to = "menu"
	super._ready()
	Game.profile_changed.connect(_rebuild)


func _build() -> void:
	var cid: String = Game.current_char()
	var v := content_box()
	v.add_theme_constant_override("separation", 14)
	v.add_child(UI.label("%s   Lv.%d" % [Loc.t(DB.characters[cid]["name_key"]), Game.char_level(cid)], 32, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	for sid in DB.characters[cid]["skills"]:
		v.add_child(_card(sid, cid))


func _card(sid: String, cid: String) -> Control:
	var s: Dictionary = DB.skills[sid]
	var lvl: int = Game.skill_level(sid)
	var locked: bool = Game.char_level(cid) < int(s["unlock"])
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UI.box(UI.C_PANEL, DB.color(str(s["color"])), 20, 3))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	pc.add_child(h)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(tv)
	tv.add_child(UI.label("%s   Lv.%d / %d" % [Loc.t(str(s["name_key"])), lvl, MAX_SKILL], 30, UI.C_TEXT))
	var d := UI.label(Loc.t(str(s["desc_key"])), 21, UI.C_MUTED)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(500, 0)
	tv.add_child(d)
	tv.add_child(UI.label("MP %d   %s %.0fs   %s ×%.1f" % [s["mp"], Loc.t("cooldown"), float(s["cooldown"]), Loc.t("power"), float(s["power"]) * (1.0 + 0.15 * float(lvl - 1))], 21, UI.C_BLUE))
	if locked:
		h.add_child(UI.label("🔒 " + Loc.t("unlock_at") + " %d" % int(s["unlock"]), 24, UI.C_MUTED))
	elif lvl >= MAX_SKILL:
		h.add_child(UI.label("MAX", 28, UI.C_GOOD))
	else:
		var cost: int = int(s["upgrade_cost"]) * lvl
		var b := UI.primary_button("%s  🪙 %d" % [Loc.t("upgrade"), cost], func(): _upgrade(sid, cost), 24, Vector2(260, 72))
		b.disabled = int(Game.profile["coins"]) < cost
		h.add_child(b)
	return pc


func _upgrade(sid: String, cost: int) -> void:
	if int(Game.profile["coins"]) < cost or Game.skill_level(sid) >= MAX_SKILL:
		return
	Game.profile["coins"] = int(Game.profile["coins"]) - cost
	Game.profile["skills"][sid] = Game.skill_level(sid) + 1
	Game.save()
	Game.profile_changed.emit()
