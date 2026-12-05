extends Control
## Base class for menu screens: gradient background, header (back + title + currency) and auto rebuild on language change.

const UI := preload("res://scripts/ui/ui.gd")

var title_key: String = ""
var back_to: String = "menu"
var show_back: bool = true
var root_box: VBoxContainer
var body: Control
var _coins_label: Label
var _diamonds_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Loc.language_changed.connect(_rebuild)
	Game.profile_changed.connect(_refresh_currency)
	_rebuild()


func _rebuild() -> void:
	UI.clear(self)
	add_child(UI.gradient_bg())
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	add_child(margin)
	root_box = VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 16)
	margin.add_child(root_box)
	root_box.add_child(_make_header())
	body = Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_box.add_child(body)
	_build()
	_refresh_currency()


func _make_header() -> Control:
	var h := HBoxContainer.new()
	h.custom_minimum_size = Vector2(0, 80)
	if show_back:
		h.add_child(UI.button("‹  " + Loc.t("back"), func(): Game.goto(back_to), 26, Vector2(190, 70)))
	var t := UI.label(Loc.t(title_key) if title_key != "" else "", 40, UI.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(t)
	var cur := HBoxContainer.new()
	_coins_label = UI.label("", 26, UI.C_GOLD)
	_diamonds_label = UI.label("", 26, Color("7fe0ff"))
	cur.add_child(_coins_label)
	cur.add_child(_diamonds_label)
	h.add_child(cur)
	return h


func _refresh_currency() -> void:
	if _coins_label != null and is_instance_valid(_coins_label):
		_coins_label.text = "🪙 %d" % int(Game.profile["coins"])
	if _diamonds_label != null and is_instance_valid(_diamonds_label):
		_diamonds_label.text = "💎 %d" % int(Game.profile["diamonds"])


## Override in subclasses: fill `body`.
func _build() -> void:
	pass


## Full-rect container inside `body` for convenience.
func content_box(vertical: bool = true) -> BoxContainer:
	var b: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.add_child(b)
	return b
