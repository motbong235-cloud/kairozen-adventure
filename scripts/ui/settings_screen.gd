extends "res://scripts/ui/screen_base.gd"
## Settings: language, audio toggles, graphics quality, shadows, vibration, reset save.

var _confirm_reset: bool = false


func _ready() -> void:
	title_key = "menu_settings"
	back_to = "menu"
	super._ready()


func _build() -> void:
	var s: Dictionary = Game.profile["settings"]
	var sc := ScrollContainer.new()
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 12)
	sc.add_child(v)
	v.add_child(_choice_row("language", ["km", "en"], ["ខ្មែរ", "English"], str(s["lang"]), "lang"))
	v.add_child(_choice_row("graphics", ["low", "medium", "high"], [Loc.t("low"), Loc.t("medium"), Loc.t("high")], str(s["graphics"]), "graphics"))
	v.add_child(_toggle_row("shadows", "shadows"))
	v.add_child(_toggle_row("vibration", "vibration"))
	v.add_child(_toggle_row("music", "music"))
	v.add_child(_toggle_row("sfx", "sfx"))
	var note := UI.label(Loc.t("audio_note"), 18, UI.C_MUTED)
	v.add_child(note)
	var reset: Button
	if _confirm_reset:
		reset = UI.button(Loc.t("reset_confirm"), func():
			Save.delete_save()
			Game.profile = Save.default_profile()
			Game.apply_graphics()
			_confirm_reset = false
			Game.goto("boot"), 24, Vector2(0, 70))
	else:
		reset = UI.button(Loc.t("reset_save"), func():
			_confirm_reset = true
			_rebuild(), 24, Vector2(0, 70))
	v.add_child(reset)


func _choice_row(title: String, values: Array, labels: Array, current: String, key: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var l := UI.label(Loc.t(title), 28, UI.C_TEXT)
	l.custom_minimum_size = Vector2(260, 0)
	h.add_child(l)
	for i in values.size():
		var val: String = values[i]
		var b: Button = UI.primary_button(str(labels[i]), func(): _set(key, val), 24, Vector2(170, 64)) if val == current else UI.button(str(labels[i]), func(): _set(key, val), 24, Vector2(170, 64))
		h.add_child(b)
	return h


func _toggle_row(title: String, key: String) -> Control:
	var h := HBoxContainer.new()
	var l := UI.label(Loc.t(title), 28, UI.C_TEXT)
	l.custom_minimum_size = Vector2(260, 0)
	h.add_child(l)
	var on: bool = bool(Game.profile["settings"].get(key, true))
	var b: Button = UI.primary_button(Loc.t("on"), func(): _set(key, false), 24, Vector2(170, 64)) if on else UI.button(Loc.t("off"), func(): _set(key, true), 24, Vector2(170, 64))
	h.add_child(b)
	return h


func _set(key: String, value: Variant) -> void:
	Game.set_setting(key, value)
	_rebuild()
