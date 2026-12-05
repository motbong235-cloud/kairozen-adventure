extends Node3D
## Lightweight combat effects: pooled damage numbers, ground telegraphs, slash arcs, rings, particle bursts.
## Everything is procedural (no external assets) and cheap enough for mid-range phones.

const POOL_SIZE := 18

var _labels: Array[Label3D] = []
var _next: int = 0


func _ready() -> void:
	add_to_group("fx")
	for i in POOL_SIZE:
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.fixed_size = false
		l.pixel_size = 0.012
		l.font_size = 64
		l.outline_size = 14
		l.outline_modulate = Color(0.05, 0.02, 0.15, 1)
		l.visible = false
		add_child(l)
		_labels.append(l)


func glow_material(color: Color, alpha: float = 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func damage_number(pos: Vector3, amount: int, crit: bool = false, on_player: bool = false) -> void:
	var l: Label3D = _labels[_next]
	_next = (_next + 1) % POOL_SIZE
	l.text = str(amount) + ("!" if crit else "")
	l.modulate = Color("ff6b7f") if on_player else (Color("ffd24d") if crit else Color.WHITE)
	l.font_size = 88 if crit else 64
	l.global_position = pos + Vector3(randf_range(-0.3, 0.3), 0.0, randf_range(-0.3, 0.3))
	l.visible = true
	var tw := create_tween()
	tw.tween_property(l, "global_position:y", pos.y + 1.4, 0.6).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.6).set_delay(0.25)
	tw.tween_callback(func(): l.visible = false)


## Ground warning circle; calls `on_done` when the timer ends. Returns the node so it can be cancelled.
func telegraph(pos: Vector3, radius: float, duration: float, color: Color, on_done: Callable) -> Node3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.04
	cm.radial_segments = 28
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = glow_material(color, 0.35)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = Vector3(pos.x, 0.06, pos.z)
	var inner := MeshInstance3D.new()
	var im := CylinderMesh.new()
	im.top_radius = radius
	im.bottom_radius = radius
	im.height = 0.05
	im.radial_segments = 28
	im.rings = 1
	inner.mesh = im
	inner.material_override = glow_material(color, 0.75)
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(inner)
	inner.scale = Vector3(0.05, 1.0, 0.05)
	var tw := create_tween()
	tw.tween_property(inner, "scale", Vector3(1, 1, 1), duration)
	tw.tween_callback(func():
		if on_done.is_valid():
			on_done.call()
		mi.queue_free())
	return mi


func ring(pos: Vector3, radius: float, color: Color, duration: float = 0.45) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.0
	tm.rings = 24
	tm.ring_segments = 6
	mi.mesh = tm
	mi.material_override = glow_material(color, 0.9)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = Vector3(pos.x, 0.15, pos.z)
	mi.scale = Vector3(0.2, 0.2, 0.2)
	var tw := create_tween()
	tw.tween_property(mi, "scale", Vector3(radius, 0.3, radius), duration).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mi.material_override, "albedo_color:a", 0.0, duration)
	tw.tween_callback(mi.queue_free)


## Crescent slash in front of the attacker (yaw = rotation.y of the attacker).
func slash_arc(pos: Vector3, yaw: float, radius: float, color: Color, tilt: float = 0.0) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.88
	tm.outer_radius = 1.0
	tm.rings = 20
	tm.ring_segments = 4
	mi.mesh = tm
	mi.material_override = glow_material(color, 0.85)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = pos + Vector3(0, 1.0, 0)
	mi.rotation = Vector3(deg_to_rad(90.0 + tilt), yaw, 0)
	mi.scale = Vector3(radius * 0.5, radius * 0.5, 0.05)
	var tw := create_tween()
	tw.tween_property(mi, "scale", Vector3(radius, radius, 0.12), 0.18).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mi.material_override, "albedo_color:a", 0.0, 0.22)
	tw.tween_callback(mi.queue_free)


func burst(pos: Vector3, color: Color, amount: int = 14, speed: float = 4.0, size: float = 0.12) -> void:
	var p := CPUParticles3D.new()
	var sm := SphereMesh.new()
	sm.radius = size
	sm.height = size * 2.0
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = glow_material(color, 1.0)
	p.mesh = sm
	p.amount = amount
	p.lifetime = 0.55
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -6, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


func screen_shake(amount: float = 0.2) -> void:
	get_tree().call_group("camera_rig", "shake", amount)
