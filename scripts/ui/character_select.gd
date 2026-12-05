extends "res://scripts/ui/screen_base.gd"
## Character select: rotating 3D preview (SubViewport) + stats / abilities.

const Rig := preload("res://scripts/player/character_rig.gd")

var _sel: String = "male"
var _rig: Node3D
var _drag: bool = false
var _spin: float = 0.0
var _info: VBoxContainer


func _ready() -> void:
	title_key = "menu_character"
	back_to = "menu"
	_sel = Game.current_char()
	super._ready()


func _build() -> void:
	var cols := HBoxContainer.new()
	cols.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cols.add_theme_constant_override("separation", 24)
	body.add_child(cols)
	# preview
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(380, 300)
	svc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	svc.size_flags_stretch_ratio = 1.1
	svc.gui_input.connect(_on_preview_input)
	cols.add_child(svc)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	svc.add_child(vp)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.1, 3.6)
	cam.rotation_degrees = Vector3(-6, 0, 0)
	cam.fov = 40
	vp.add_child(cam)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -30, 0)
	light.light_energy = 1.3
	vp.add_child(light)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-2, 2, -2)
	rim.light_color = Color("8a5cff")
	rim.light_energy = 3.0
	rim.omni_range = 8.0
	vp.add_child(rim)
	_rig = Rig.new()
	vp.add_child(_rig)
	_rig.build(_sel, "")
	# right: selection + info
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 14)
	cols.add_child(right)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 12)
	right.add_child(tabs)
	for id in ["male", "female"]:
		var b: Button = UI.primary_button(Loc.t(DB.characters[id]["name_key"]), func(): _select(id), 28, Vector2(0, 76)) if id == _sel else UI.button(Loc.t(DB.characters[id]["name_key"]), func(): _select(id), 28, Vector2(0, 76))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
	_info = VBoxContainer.new()
	_info.add_theme_constant_override("separation", 8)
	_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_info)
	_fill_info()
	right.add_child(UI.primary_button(Loc.t("confirm"), _confirm, 32, Vector2(0, 80)))


func _fill_info() -> void:
	UI.clear(_info)
	var c: Dictionary = DB.characters[_sel]
	var st: Dictionary = Game.get_stats(_sel)
	_info.add_child(UI.label("%s   Lv.%d" % [Loc.t(c["name_key"]), Game.char_level(_sel)], 34, UI.C_GOLD))
	var d := UI.label(Loc.t(c["desc_key"]), 22, UI.C_MUTED)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(380, 0)
	_info.add_child(d)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 30)
	_info.add_child(g)
	for row in [["stat_hp", st["hp"]], ["stat_mp", st["mp"]], ["stat_atk", st["atk"]], ["stat_def", st["def"]], ["stat_speed", c["base"]["speed"]], ["stat_crit", "%d%%" % int(float(c["crit"]) * 100.0)]]:
		g.add_child(UI.label(Loc.t(row[0]), 24, UI.C_MUTED))
		g.add_child(UI.label(str(row[1]), 24, UI.C_TEXT))
	_info.add_child(UI.label(Loc.t("abilities"), 26, UI.C_BLUE))
	for sid in c["skills"]:
		var s: Dictionary = DB.skills[sid]
		var l := UI.label("• %s — %s" % [Loc.t(s["name_key"]), Loc.t(s["desc_key"])], 21, UI.C_TEXT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(380, 0)
		_info.add_child(l)


func _select(id: String) -> void:
	if id == _sel:
		return
	_sel = id
	_rebuild()


func _confirm() -> void:
	Game.profile["character"] = _sel
	Game.profile["char_chosen"] = true
	Game.save()
	Game.goto("worlds")


func _on_preview_input(ev: InputEvent) -> void:
	if ev is InputEventScreenDrag or (ev is InputEventMouseMotion and ev.button_mask != 0):
		_spin += ev.relative.x * 0.012
	elif ev is InputEventScreenTouch or ev is InputEventMouseButton:
		_drag = ev.pressed


func _process(delta: float) -> void:
	if _rig == null:
		return
	if not _drag:
		_spin += delta * 0.9
	_rig.rotation.y = _spin
