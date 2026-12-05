extends "res://scripts/ui/screen_base.gd"
## Main menu.

var _spark_t: float = 0.0


func _ready() -> void:
	show_back = false
	super._ready()


func _build() -> void:
	var cols := HBoxContainer.new()
	cols.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cols.add_theme_constant_override("separation", 40)
	body.add_child(cols)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	cols.add_child(left)
	left.add_child(UI.label("KAIROZEN", 88, UI.C_TEXT))
	left.add_child(UI.label("ADVENTURE", 44, UI.C_BLUE))
	left.add_child(UI.label(Loc.t("tagline"), 26, UI.C_MUTED))
	var cid: String = Game.current_char()
	var info := UI.label("%s  •  Lv.%d" % [Loc.t(DB.characters[cid]["name_key"]), Game.char_level(cid)], 30, UI.C_GOLD)
	left.add_child(info)

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(420, 0)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	cols.add_child(right)
	right.add_child(UI.primary_button("▶  " + Loc.t("play"), _on_play, 34, Vector2(420, 96)))
	var grid := GridContainer.new()
	grid.columns = 2
	right.add_child(grid)
	var mk := func(key: String, scene: String) -> void:
		var b := UI.button(Loc.t(key), func(): Game.goto(scene), 24, Vector2(203, 70))
		grid.add_child(b)
	mk.call("menu_character", "char")
	mk.call("menu_inventory", "inventory")
	mk.call("menu_skills", "skills")
	mk.call("menu_shop", "shop")
	mk.call("menu_settings", "settings")
	grid.add_child(UI.button(Loc.t("quit"), func(): get_tree().quit(), 24, Vector2(203, 70)))


func _on_play() -> void:
	if not bool(Game.profile["char_chosen"]):
		Game.goto("char")
	else:
		Game.goto("worlds")
