extends Control
## Boot splash: shows the logo for a moment then opens the main menu.

const UI := preload("res://scripts/ui/ui.gd")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(UI.gradient_bg(Color("3b1d9e"), Color("07051a")))
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var v := VBoxContainer.new()
	center.add_child(v)
	v.add_child(UI.label("KAIROZEN", 96, UI.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label("ADVENTURE", 40, UI.C_BLUE, HORIZONTAL_ALIGNMENT_CENTER))
	modulate.a = 0.0
	var t := create_tween()
	t.tween_property(self, "modulate:a", 1.0, 0.5)
	t.tween_interval(0.7)
	await t.finished
	Game.goto("menu")
