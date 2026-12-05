extends Control
## Multi-touch friendly round on-screen button with vector icon + cooldown sweep.
## The HUD feeds it touch events (so several fingers can work at once).

signal pressed

var icon: String = "sword"
var tint: Color = Color("5b6dff")
var cooldown: float = 0.0       # 0..1 remaining fraction
var count: int = -1             # shows a small number badge when >= 0
var locked: bool = false
var down: bool = false
var finger: int = -1


func setup(p_icon: String, p_tint: Color, radius: float) -> void:
	icon = p_icon
	tint = p_tint
	custom_minimum_size = Vector2(radius * 2.0, radius * 2.0)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func hit(pos: Vector2) -> bool:
	var c: Vector2 = get_global_rect().get_center()
	return pos.distance_to(c) <= size.x * 0.5 + 6.0


func press(idx: int) -> void:
	finger = idx
	down = true
	queue_redraw()
	pressed.emit()


func release() -> void:
	finger = -1
	down = false
	queue_redraw()


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = size.x * 0.5
	var bg: Color = tint.darkened(0.55)
	bg.a = 0.82
	if down:
		bg = tint
		bg.a = 0.95
	draw_circle(c, r, bg)
	draw_arc(c, r - 2.0, 0.0, TAU, 40, tint.lightened(0.25), 3.0, true)
	var ic: Color = Color(1, 1, 1, 0.35 if locked else 1.0)
	_draw_icon(c, r * 0.5, ic)
	if cooldown > 0.0:
		var pts := PackedVector2Array([c])
		var a0: float = -PI * 0.5
		var a1: float = a0 + TAU * cooldown
		var steps: int = 24
		for i in steps + 1:
			var a: float = a0 + (a1 - a0) * float(i) / float(steps)
			pts.append(c + Vector2(cos(a), sin(a)) * (r - 2.0))
		draw_colored_polygon(pts, Color(0, 0, 0, 0.6))
	if count >= 0:
		draw_circle(c + Vector2(r * 0.7, r * 0.7), r * 0.32, Color("0c0a22"))
		draw_string(ThemeDB.fallback_font, c + Vector2(r * 0.7 - r * 0.32, r * 0.7 + r * 0.12), str(count), HORIZONTAL_ALIGNMENT_CENTER, r * 0.64, int(r * 0.42), Color.WHITE)


func _draw_icon(c: Vector2, s: float, col: Color) -> void:
	match icon:
		"sword":
			draw_line(c + Vector2(-s, s), c + Vector2(s, -s), col, s * 0.28, true)
			draw_line(c + Vector2(-s * 0.55, s * 0.05), c + Vector2(-s * 0.05, s * 0.55), col, s * 0.22, true)
			draw_line(c + Vector2(-s, s), c + Vector2(-s * 0.7, s * 0.7), col.darkened(0.3), s * 0.34, true)
		"heavy":
			draw_line(c + Vector2(-s, s), c + Vector2(s, -s), col, s * 0.42, true)
			draw_line(c + Vector2(-s * 0.55, s * 0.05), c + Vector2(-s * 0.05, s * 0.55), col, s * 0.3, true)
			draw_arc(c, s * 1.15, deg_to_rad(200), deg_to_rad(340), 12, col, s * 0.14, true)
		"wave":
			for i in 3:
				draw_arc(c + Vector2(0, s * 0.6), s * (0.5 + 0.4 * i), deg_to_rad(215), deg_to_rad(325), 10, col, s * 0.2, true)
		"shield":
			var pts := PackedVector2Array([c + Vector2(-s * 0.8, -s * 0.8), c + Vector2(s * 0.8, -s * 0.8), c + Vector2(s * 0.8, 0), c + Vector2(0, s), c + Vector2(-s * 0.8, 0)])
			draw_colored_polygon(pts, col)
		"bolt":
			draw_circle(c, s * 0.55, col)
			draw_arc(c, s * 0.95, 0.0, TAU, 20, col, s * 0.16, true)
		"star":
			var pts2 := PackedVector2Array()
			for i in 10:
				var rr: float = s if i % 2 == 0 else s * 0.45
				var a: float = -PI * 0.5 + float(i) * PI / 5.0
				pts2.append(c + Vector2(cos(a), sin(a)) * rr)
			draw_colored_polygon(pts2, col)
		"dash":
			for k in 2:
				var o: float = (float(k) - 0.5) * s
				draw_polyline(PackedVector2Array([c + Vector2(o - s * 0.35, -s * 0.7), c + Vector2(o + s * 0.35, 0), c + Vector2(o - s * 0.35, s * 0.7)]), col, s * 0.26, true)
		"hp":
			_flask(c, s, Color("ff5f7a"), col)
		"mp":
			_flask(c, s, Color("4da6ff"), col)
		"pause":
			draw_rect(Rect2(c + Vector2(-s * 0.55, -s * 0.7), Vector2(s * 0.38, s * 1.4)), col)
			draw_rect(Rect2(c + Vector2(s * 0.17, -s * 0.7), Vector2(s * 0.38, s * 1.4)), col)


func _flask(c: Vector2, s: float, liquid: Color, outline: Color) -> void:
	var body := PackedVector2Array([c + Vector2(-s * 0.3, -s * 0.2), c + Vector2(s * 0.3, -s * 0.2), c + Vector2(s * 0.75, s * 0.75), c + Vector2(-s * 0.75, s * 0.75)])
	draw_colored_polygon(body, liquid)
	draw_rect(Rect2(c + Vector2(-s * 0.2, -s * 0.8), Vector2(s * 0.4, s * 0.6)), outline)
	draw_polyline(PackedVector2Array([c + Vector2(-s * 0.3, -s * 0.2), c + Vector2(-s * 0.75, s * 0.75), c + Vector2(s * 0.75, s * 0.75), c + Vector2(s * 0.3, -s * 0.2)]), outline, s * 0.12, true)
