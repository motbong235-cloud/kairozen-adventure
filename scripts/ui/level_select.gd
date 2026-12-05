extends "res://scripts/ui/screen_base.gd"
## Level select for the chosen world.


func _ready() -> void:
	title_key = "levels"
	back_to = "worlds"
	super._ready()


func _build() -> void:
	var world: Dictionary = {}
	for w in DB.worlds:
		if int(w["id"]) == Game.selected_world:
			world = w
	if world.is_empty():
		return
	var v := content_box()
	v.add_theme_constant_override("separation", 16)
	v.add_child(UI.label(Loc.t(str(world["name_key"])), 34, UI.C_BLUE, HORIZONTAL_ALIGNMENT_CENTER))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	v.add_child(row)
	for lv in world["levels"]:
		row.add_child(_tile(lv))


func _tile(lv: Dictionary) -> Control:
	var id: int = int(lv["id"])
	var open: bool = Game.is_level_unlocked(id) and bool(lv["playable"])
	var cleared: bool = Game.profile["completed"].has(str(id))
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(220, 380)
	pc.add_theme_stylebox_override("panel", UI.box(UI.C_PANEL, UI.C_GOOD if cleared else (UI.C_BORDER if open else UI.C_PANEL2), 22, 3))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pc.add_child(v)
	v.add_child(UI.label(str(lv["index"]), 70, UI.C_TEXT if open else UI.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var nm := UI.label(Loc.t(str(lv["name_key"])), 22, UI.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size = Vector2(190, 60)
	v.add_child(nm)
	if lv.get("boss") != null:
		v.add_child(UI.label("👹 " + Loc.t("boss"), 22, UI.C_BAD, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label("%s %d" % [Loc.t("recommended"), int(lv["recommended"])], 20, UI.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	if cleared:
		v.add_child(UI.label("★ " + Loc.t("cleared"), 22, UI.C_GOOD, HORIZONTAL_ALIGNMENT_CENTER))
	if open:
		v.add_child(UI.primary_button(Loc.t("play"), func(): Game.start_level(id), 26, Vector2(0, 70)))
	else:
		v.add_child(UI.label("🔒", 40, UI.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	return pc
