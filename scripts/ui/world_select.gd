extends "res://scripts/ui/screen_base.gd"
## World select: 5 worlds; only Mystic Forest is playable in this slice.


func _ready() -> void:
	title_key = "worlds"
	back_to = "menu"
	super._ready()


func _build() -> void:
	var sc := ScrollContainer.new()
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	sc.add_child(row)
	for w in DB.worlds:
		row.add_child(_card(w))


func _card(w: Dictionary) -> Control:
	var playable: bool = bool(w["playable"])
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(330, 470)
	var col := Color(DB.color(str(w.get("color", "#5b6dff"))))
	pc.add_theme_stylebox_override("panel", UI.box(UI.C_PANEL, col if playable else UI.C_PANEL2, 26, 3))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	pc.add_child(v)
	var banner := ColorRect.new()
	banner.color = col.darkened(0.2) if playable else Color(0.2, 0.2, 0.3)
	banner.custom_minimum_size = Vector2(0, 170)
	v.add_child(banner)
	var n := UI.label(str(w["id"]), 90, Color(1, 1, 1, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
	n.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	banner.add_child(n)
	v.add_child(UI.label(Loc.t(str(w["name_key"])), 30, UI.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	var done := 0
	for lv in w["levels"]:
		if Game.profile["completed"].has(str(int(lv["id"]))):
			done += 1
	v.add_child(UI.label("%d / %d ★" % [done, w["levels"].size()], 24, UI.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	if playable:
		v.add_child(UI.primary_button(Loc.t("enter"), func():
			Game.selected_world = int(w["id"])
			Game.goto("levels"), 28, Vector2(0, 76)))
	else:
		v.add_child(UI.label("🔒 " + Loc.t("coming_soon"), 26, UI.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	return pc
