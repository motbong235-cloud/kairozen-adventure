extends CanvasLayer
## Gameplay HUD: floating virtual joystick, action buttons, bars, boss bar, banners, pause / victory / defeat panels.

signal quit_requested
signal retry_requested
signal next_requested
signal revive_requested

const UI := preload("res://scripts/ui/ui.gd")
const TouchBtn := preload("res://scripts/ui/touch_button.gd")
const Inv := preload("res://scripts/inventory/inventory.gd")
const Progression := preload("res://scripts/progression/progression.gd")

var player: Node
var cam: Node
var root: Control
var modal_open: bool = false

# joystick
var _joy_idx: int = -1
var _joy_center: Vector2 = Vector2.ZERO
var _joy_pos: Vector2 = Vector2.ZERO
var _joy_view: Control
const JOY_RADIUS := 95.0
# camera drag
var _cam_idx: int = -1
var _cam_last: Vector2 = Vector2.ZERO

var _buttons: Dictionary = {}
var _hp_bar: ProgressBar
var _mp_bar: ProgressBar
var _exp_bar: ProgressBar
var _hp_text: Label
var _name_label: Label
var _coins: Label
var _diamonds: Label
var _objective: Label
var _banner: Label
var _boss_box: Control
var _boss_bar: ProgressBar
var _boss_name: Label
var _vignette: ColorRect
var _panel: Control
var _skill_ids: Array = []


func setup(p: Node, camera: Node) -> void:
	player = p
	cam = camera
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_vignette = ColorRect.new()
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.color = Color(1, 0.1, 0.2, 0.0)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_vignette)
	_build_status()
	_build_buttons()
	_build_misc()
	player.stats_changed.connect(_refresh)
	player.skill_cooldown.connect(func(_i, _s): pass)
	Game.profile_changed.connect(_refresh_currency)
	get_viewport().size_changed.connect(_layout)
	_layout()
	_refresh()
	_refresh_currency()


# ------------------------------------------------------------------ building
func _build_status() -> void:
	var pnl := PanelContainer.new()
	pnl.position = Vector2(20, 14)
	pnl.add_theme_stylebox_override("panel", UI.box(Color(0.05, 0.04, 0.16, 0.72), UI.C_BORDER.darkened(0.2), 18, 2))
	root.add_child(pnl)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	pnl.add_child(v)
	_name_label = UI.label("", 22, UI.C_GOLD)
	v.add_child(_name_label)
	_hp_bar = UI.bar(Color("ff5f7a"), Vector2(300, 22))
	_mp_bar = UI.bar(Color("4da6ff"), Vector2(300, 16))
	_exp_bar = UI.bar(Color("ffd24d"), Vector2(300, 8))
	v.add_child(_hp_bar)
	_hp_text = UI.label("", 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_hp_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hp_bar.add_child(_hp_text)
	v.add_child(_mp_bar)
	v.add_child(_exp_bar)


func _build_buttons() -> void:
	var defs := {
		"attack": ["sword", Color("5b6dff"), 80.0],
		"heavy": ["heavy", Color("ff7a5e"), 52.0],
		"skill0": ["wave", Color("8a5cff"), 54.0],
		"skill1": ["star", Color("4da6ff"), 54.0],
		"dodge": ["dash", Color("5dffa8"), 48.0],
		"hp": ["hp", Color("ff5f7a"), 40.0],
		"mp": ["mp", Color("4da6ff"), 40.0],
		"pause": ["pause", Color("a9a4d6"), 36.0],
	}
	for k in defs.keys():
		var b: Control = TouchBtn.new()
		b.setup(defs[k][0], defs[k][1], defs[k][2])
		root.add_child(b)
		_buttons[k] = b
	_skill_ids = DB.characters[player.char_id]["skills"]
	_buttons["skill0"].icon = _icon_for(_skill_ids[0])
	_buttons["skill1"].icon = _icon_for(_skill_ids[1])
	_buttons["attack"].pressed.connect(func(): player.request_attack())
	_buttons["heavy"].pressed.connect(func(): player.request_heavy())
	_buttons["skill0"].pressed.connect(func(): player.request_skill(0))
	_buttons["skill1"].pressed.connect(func(): player.request_skill(1))
	_buttons["dodge"].pressed.connect(func(): player.request_dodge())
	_buttons["hp"].pressed.connect(func(): player.use_potion("hp"))
	_buttons["mp"].pressed.connect(func(): player.use_potion("mp"))
	_buttons["pause"].pressed.connect(show_pause)
	_joy_view = Control.new()
	_joy_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_joy_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_view.draw.connect(_draw_joystick)
	root.add_child(_joy_view)


func _icon_for(skill_id: String) -> String:
	match str(DB.skills[skill_id]["kind"]):
		"cone": return "wave"
		"nova": return "shield"
		"bolt": return "bolt"
		_: return "star"


func _build_misc() -> void:
	_coins = UI.label("", 24, UI.C_GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_diamonds = UI.label("", 24, Color("7fe0ff"), HORIZONTAL_ALIGNMENT_RIGHT)
	root.add_child(_coins)
	root.add_child(_diamonds)
	_objective = UI.label("", 24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_objective.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_objective.add_theme_constant_override("outline_size", 6)
	root.add_child(_objective)
	_banner = UI.label("", 56, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_banner.add_theme_color_override("font_outline_color", Color("2a1a6e"))
	_banner.add_theme_constant_override("outline_size", 12)
	_banner.modulate.a = 0.0
	root.add_child(_banner)
	_boss_box = Control.new()
	_boss_box.visible = false
	root.add_child(_boss_box)
	_boss_name = UI.label("", 28, Color("ff8a8a"), HORIZONTAL_ALIGNMENT_CENTER)
	_boss_box.add_child(_boss_name)
	_boss_bar = UI.bar(Color("ff4a5a"), Vector2(640, 26))
	_boss_bar.position = Vector2(0, 38)
	_boss_box.add_child(_boss_bar)


func _layout() -> void:
	var s: Vector2 = get_viewport().get_visible_rect().size
	var a := Vector2(s.x - 170.0, s.y - 160.0)
	_buttons["attack"].position = a - _buttons["attack"].size * 0.5
	var place := func(key: String, off: Vector2) -> void:
		var b: Control = _buttons[key]
		b.position = a + off - b.size * 0.5
	place.call("heavy", Vector2(-150, 55))
	place.call("skill0", Vector2(-140, -70))
	place.call("skill1", Vector2(-50, -150))
	place.call("dodge", Vector2(-250, -30))
	place.call("hp", Vector2(80, -145))
	place.call("mp", Vector2(120, -75))
	_buttons["pause"].position = Vector2(s.x - 90.0, 18.0)
	_coins.position = Vector2(s.x - 330.0, 90.0)
	_coins.size = Vector2(300, 30)
	_diamonds.position = Vector2(s.x - 330.0, 122.0)
	_diamonds.size = Vector2(300, 30)
	_objective.position = Vector2(s.x * 0.5 - 300.0, 14.0)
	_objective.size = Vector2(600, 34)
	_banner.position = Vector2(s.x * 0.5 - 500.0, s.y * 0.28)
	_banner.size = Vector2(1000, 80)
	_boss_box.position = Vector2(s.x * 0.5 - 320.0, 56.0)
	_boss_name.size = Vector2(640, 34)
	_boss_bar.size = Vector2(640, 26)
	if _panel != null and is_instance_valid(_panel):
		_panel.size = s


# ------------------------------------------------------------------ updates
func _refresh() -> void:
	if player == null:
		return
	_hp_bar.max_value = player.max_hp
	_hp_bar.value = player.hp
	_mp_bar.max_value = player.max_mp
	_mp_bar.value = player.mp
	_hp_text.text = "%d / %d" % [player.hp, player.max_hp]
	var lvl: int = Game.char_level(player.char_id)
	_exp_bar.max_value = Progression.exp_for_next(lvl)
	_exp_bar.value = Game.char_exp(player.char_id)
	_name_label.text = "%s   Lv.%d" % [Loc.t(DB.characters[player.char_id]["name_key"]), lvl]
	_buttons["hp"].count = Inv.count("hp_potion") + Inv.count("hp_potion_l")
	_buttons["mp"].count = Inv.count("mp_potion")


func _refresh_currency() -> void:
	_coins.text = "🪙 %d" % int(Game.profile["coins"])
	_diamonds.text = "💎 %d" % int(Game.profile["diamonds"])


func _process(_delta: float) -> void:
	if player == null:
		return
	for i in 2:
		var sid: String = _skill_ids[i]
		var sk: Dictionary = DB.skills[sid]
		var b: Control = _buttons["skill%d" % i]
		var cd: float = player.skill_ready(i)
		var total: float = float(sk["cooldown"])
		var new_cd: float = clampf(cd / total, 0.0, 1.0)
		var locked: bool = Game.char_level(player.char_id) < int(sk["unlock"])
		if absf(new_cd - b.cooldown) > 0.004 or locked != b.locked:
			b.cooldown = 1.0 if locked else new_cd
			b.locked = locked
			b.queue_redraw()
	var low: float = 1.0 - float(player.hp) / float(maxi(1, player.max_hp))
	_vignette.color.a = lerpf(_vignette.color.a, clampf((low - 0.65) * 1.4, 0.0, 0.35), 0.1)


func set_objective(text: String) -> void:
	_objective.text = text


func show_banner(text: String, color: Color = Color.WHITE, duration: float = 1.8) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	_banner.modulate.a = 0.0
	_banner.scale = Vector2(0.8, 0.8)
	_banner.pivot_offset = Vector2(500, 40)
	var tw := create_tween()
	tw.tween_property(_banner, "modulate:a", 1.0, 0.25)
	tw.parallel().tween_property(_banner, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)
	tw.tween_interval(duration)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.4)


func show_boss(name_text: String, maxv: int) -> void:
	_boss_name.text = name_text
	_boss_bar.max_value = maxv
	_boss_bar.value = maxv
	_boss_box.visible = true


func update_boss(cur: int) -> void:
	_boss_bar.value = cur


func hide_boss() -> void:
	_boss_box.visible = false


# ------------------------------------------------------------------ touch input
func _input(event: InputEvent) -> void:
	if modal_open:
		return
	if event is InputEventScreenTouch:
		var pos: Vector2 = event.position
		if event.pressed:
			var hit_btn: bool = false
			for k in _buttons.keys():
				var b: Control = _buttons[k]
				if b.hit(pos):
					b.press(event.index)
					hit_btn = true
					break
			if hit_btn:
				return
			var s: Vector2 = get_viewport().get_visible_rect().size
			if pos.x < s.x * 0.42 and pos.y > s.y * 0.25 and _joy_idx == -1:
				_joy_idx = event.index
				_joy_center = pos
				_joy_pos = pos
				_joy_view.queue_redraw()
			elif _cam_idx == -1 and pos.x >= s.x * 0.42:
				_cam_idx = event.index
				_cam_last = pos
		else:
			for k in _buttons.keys():
				var b2: Control = _buttons[k]
				if b2.finger == event.index:
					b2.release()
			if event.index == _joy_idx:
				_joy_idx = -1
				player.move_input = Vector2.ZERO
				_joy_view.queue_redraw()
			if event.index == _cam_idx:
				_cam_idx = -1
	elif event is InputEventScreenDrag:
		if event.index == _joy_idx:
			_joy_pos = event.position
			var d: Vector2 = _joy_pos - _joy_center
			if d.length() > JOY_RADIUS:
				_joy_center += d.normalized() * (d.length() - JOY_RADIUS)   # floating base follows the thumb
				d = _joy_pos - _joy_center
			var v: Vector2 = d / JOY_RADIUS
			player.move_input = v if v.length() > 0.12 else Vector2.ZERO
			_joy_view.queue_redraw()
		elif event.index == _cam_idx:
			if cam != null:
				cam.rotate_view(event.position - _cam_last)
			_cam_last = event.position


func _draw_joystick() -> void:
	if _joy_idx == -1:
		# faint hint ring
		var s: Vector2 = get_viewport().get_visible_rect().size
		_joy_view.draw_arc(Vector2(190, s.y - 170), JOY_RADIUS, 0.0, TAU, 40, Color(1, 1, 1, 0.18), 4.0, true)
		return
	_joy_view.draw_circle(_joy_center, JOY_RADIUS, Color(0.2, 0.2, 0.5, 0.35))
	_joy_view.draw_arc(_joy_center, JOY_RADIUS, 0.0, TAU, 40, Color(0.5, 0.6, 1.0, 0.7), 4.0, true)
	var d: Vector2 = (_joy_pos - _joy_center).limit_length(JOY_RADIUS)
	_joy_view.draw_circle(_joy_center + d, 38.0, Color(0.6, 0.55, 1.0, 0.9))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		if modal_open and _panel != null and _panel.has_meta("pause"):
			_close_panel()
		elif not modal_open:
			show_pause()


# ------------------------------------------------------------------ panels
func _open_panel(title: String, color: Color, pausing: bool = true) -> VBoxContainer:
	_close_panel(false)
	modal_open = true
	player.move_input = Vector2.ZERO
	_joy_idx = -1
	_joy_view.queue_redraw()
	for k in _buttons.keys():
		_buttons[k].release()
	if pausing:
		get_tree().paused = true
	_panel = Control.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.size = get_viewport().get_visible_rect().size
	root.add_child(_panel)
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.01, 0.08, 0.72)
	_panel.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(center)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UI.box(UI.C_PANEL, color, 28, 3))
	center.add_child(pc)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(520, 0)
	v.add_theme_constant_override("separation", 14)
	pc.add_child(UI.margin(v, 26))
	v.add_child(UI.label(title, 48, color, HORIZONTAL_ALIGNMENT_CENTER))
	return v


func _close_panel(resume: bool = true) -> void:
	if _panel != null and is_instance_valid(_panel):
		_panel.queue_free()
	_panel = null
	modal_open = false
	if resume:
		get_tree().paused = false


func show_pause() -> void:
	if modal_open:
		return
	var v := _open_panel(Loc.t("pause"), UI.C_BLUE)
	_panel.set_meta("pause", true)
	v.add_child(UI.primary_button(Loc.t("resume"), func(): _close_panel(), 30, Vector2(0, 80)))
	v.add_child(UI.button(Loc.t("retry"), func(): retry_requested.emit(), 28, Vector2(0, 74)))
	v.add_child(UI.button(Loc.t("quit_level"), func(): quit_requested.emit(), 28, Vector2(0, 74)))
	var sound := HBoxContainer.new()
	v.add_child(sound)


func show_victory(summary: Dictionary) -> void:
	var v := _open_panel(Loc.t("victory"), UI.C_GOLD)
	v.add_child(UI.label(Loc.t("rewards"), 28, UI.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label("🪙 +%d    💎 +%d    ✨ EXP +%d" % [summary["coins"], summary["diamonds"], summary["exp"]], 30, UI.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	for id in summary["items"].keys():
		v.add_child(UI.label("🎁 %s × %d" % [Loc.t(DB.items[id]["name_key"]), summary["items"][id]], 26, UI.rarity_color(int(DB.items[id]["rarity"])), HORIZONTAL_ALIGNMENT_CENTER))
	if int(summary["levels_gained"]) > 0:
		v.add_child(UI.label(Loc.t("level_up") + "  Lv.%d" % int(summary["new_level"]), 32, UI.C_GOOD, HORIZONTAL_ALIGNMENT_CENTER))
	if summary["has_next"]:
		v.add_child(UI.primary_button(Loc.t("next_level"), func(): next_requested.emit(), 30, Vector2(0, 84)))
	v.add_child(UI.button(Loc.t("replay"), func(): retry_requested.emit(), 28, Vector2(0, 74)))
	v.add_child(UI.button(Loc.t("to_levels"), func(): quit_requested.emit(), 28, Vector2(0, 74)))


func show_defeat(can_revive: bool) -> void:
	var v := _open_panel(Loc.t("defeat"), UI.C_BAD)
	v.add_child(UI.label(Loc.t("defeat_hint"), 24, UI.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	if can_revive:
		v.add_child(UI.primary_button(Loc.t("revive"), func():
			_close_panel()
			revive_requested.emit(), 30, Vector2(0, 84)))
	v.add_child(UI.button(Loc.t("retry"), func(): retry_requested.emit(), 28, Vector2(0, 74)))
	v.add_child(UI.button(Loc.t("to_levels"), func(): quit_requested.emit(), 28, Vector2(0, 74)))
