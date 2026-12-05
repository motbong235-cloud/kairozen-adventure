extends RefCounted
## Shared mobile UI style: purple / electric-blue fantasy theme + small widget factories.

const C_BG := Color("0c0a22")
const C_PANEL := Color("1a1442")
const C_PANEL2 := Color("241b5c")
const C_BORDER := Color("5b6dff")
const C_ACCENT := Color("8a5cff")
const C_BLUE := Color("4da6ff")
const C_TEXT := Color("f2f0ff")
const C_MUTED := Color("a9a4d6")
const C_GOOD := Color("5dffa8")
const C_BAD := Color("ff5f7a")
const C_GOLD := Color("ffd24d")


static func box(bg: Color, border: Color = Color(0, 0, 0, 0), radius: int = 18, bw: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	sb.anti_aliasing = true
	return sb


static func make_theme() -> Theme:
	var th := Theme.new()
	th.set_font_size("font_size", "Label", 26)
	th.set_color("font_color", "Label", C_TEXT)
	th.set_font_size("font_size", "Button", 28)
	th.set_color("font_color", "Button", C_TEXT)
	th.set_color("font_hover_color", "Button", Color.WHITE)
	th.set_color("font_pressed_color", "Button", Color.WHITE)
	th.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.35))
	th.set_stylebox("normal", "Button", box(C_PANEL2, C_BORDER, 18, 2))
	th.set_stylebox("hover", "Button", box(C_PANEL2.lightened(0.12), C_BLUE, 18, 2))
	th.set_stylebox("pressed", "Button", box(C_ACCENT, Color.WHITE, 18, 2))
	th.set_stylebox("disabled", "Button", box(C_PANEL.darkened(0.2), Color(1, 1, 1, 0.1), 18, 1))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_stylebox("panel", "PanelContainer", box(C_PANEL, C_BORDER.darkened(0.3), 22, 2))
	th.set_stylebox("panel", "Panel", box(C_PANEL, C_BORDER.darkened(0.3), 22, 2))
	th.set_stylebox("background", "ProgressBar", box(Color(0, 0, 0, 0.55), Color(1, 1, 1, 0.15), 10, 1))
	th.set_stylebox("fill", "ProgressBar", box(C_BLUE, Color(0, 0, 0, 0), 10, 0))
	th.set_font_size("font_size", "ProgressBar", 16)
	th.set_constant("separation", "VBoxContainer", 12)
	th.set_constant("separation", "HBoxContainer", 12)
	th.set_constant("h_separation", "GridContainer", 14)
	th.set_constant("v_separation", "GridContainer", 14)
	th.set_stylebox("normal", "TabContainer", StyleBoxEmpty.new())
	return th


static func gradient_bg(top: Color = Color("2a1a6e"), bottom: Color = Color("0a0820")) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, top)
	g.set_color(1, bottom)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0.5, 0.0)
	gt.fill_to = Vector2(0.5, 1.0)
	gt.width = 8
	gt.height = 256
	var tr := TextureRect.new()
	tr.texture = gt
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


static func label(text: String, size: int = 26, color: Color = C_TEXT, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func button(text: String, cb: Callable, size: int = 28, min_size: Vector2 = Vector2(260, 78)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(cb)
	return b


static func primary_button(text: String, cb: Callable, size: int = 30, min_size: Vector2 = Vector2(300, 86)) -> Button:
	var b := button(text, cb, size, min_size)
	b.add_theme_stylebox_override("normal", box(C_ACCENT, Color("c9b8ff"), 20, 2))
	b.add_theme_stylebox_override("hover", box(C_ACCENT.lightened(0.15), Color.WHITE, 20, 2))
	b.add_theme_stylebox_override("pressed", box(C_ACCENT.darkened(0.2), Color.WHITE, 20, 2))
	return b


static func panel(min_size: Vector2 = Vector2.ZERO) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = min_size
	return p


static func bar(color: Color, size: Vector2) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.custom_minimum_size = size
	pb.show_percentage = false
	pb.add_theme_stylebox_override("fill", box(color, Color(0, 0, 0, 0), 8, 0))
	return pb


static func margin(node: Control, m: int) -> MarginContainer:
	var mc := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		mc.add_theme_constant_override("margin_" + side, m)
	mc.add_child(node)
	return mc


static func rarity_color(r: int) -> Color:
	match r:
		2: return Color("5dffa8")
		3: return Color("4da6ff")
		4: return Color("d27bff")
		_: return Color("d0d0e0")


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()
