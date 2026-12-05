extends Node3D
## Procedural, modular anime-style hero model with procedural animation.
## Replace the primitive meshes with imported glTF models later: keep the same pivot node names.
## States: idle, run, attack, dodge, hit, dead.  Model faces -Z.

var state: String = "idle"
var speed_ratio: float = 0.0       # 0..1 movement amount
var attack_t: float = 0.0          # 0..1 progress of the current attack
var attack_kind: int = 0           # 0,1,2 light combo, 3 heavy, 4 cast
var _phase: float = 0.0
var _hit_flash: float = 0.0
var _mats: Array[StandardMaterial3D] = []
var _base_colors: Array[Color] = []

var hips: Node3D
var torso: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var weapon: Node3D
var hair_back: Node3D
var cape: Node3D
var blade_mat: StandardMaterial3D


func build(char_id: String, weapon_color: String = "") -> void:
	for c in get_children():
		c.queue_free()
	_mats.clear()
	_base_colors.clear()
	var st: Dictionary = DB.characters[char_id]["style"]
	var primary := Color(st["primary"])
	var accent := Color(st["accent"])
	var hair_c := Color(st["hair"])
	var skin_c := Color(st["skin"])
	var blade_c := Color(weapon_color if weapon_color != "" else st["blade"])
	var female: bool = st["hair_style"] == "ponytail"

	hips = Node3D.new()
	hips.position = Vector3(0, 0.92, 0)
	add_child(hips)

	# legs
	leg_l = _limb(hips, Vector3(-0.12, 0, 0), 0.075, 0.85, primary.darkened(0.35))
	leg_r = _limb(hips, Vector3(0.12, 0, 0), 0.075, 0.85, primary.darkened(0.35))
	_part(leg_l, _sphere(0.1), Vector3(0, -0.82, 0.03), Color("2a2448"))  # boots
	_part(leg_r, _sphere(0.1), Vector3(0, -0.82, 0.03), Color("2a2448"))

	# torso
	torso = Node3D.new()
	hips.add_child(torso)
	var chest := _part(torso, _capsule(0.2, 0.62), Vector3(0, 0.36, 0), primary)
	chest.scale = Vector3(1.0, 1.0, 0.8 if not female else 0.72)
	_part(torso, _box(Vector3(0.46, 0.08, 0.3)), Vector3(0, 0.02, 0), accent, 0.6)  # belt
	if female:
		var skirt := CylinderMesh.new()
		skirt.top_radius = 0.17
		skirt.bottom_radius = 0.34
		skirt.height = 0.4
		skirt.radial_segments = 14
		_part(torso, skirt, Vector3(0, -0.12, 0), primary.lightened(0.1))
		cape = Node3D.new()
		torso.add_child(cape)
		cape.position = Vector3(0, 0.6, 0.15)
		var cm := _part(cape, _box(Vector3(0.38, 0.7, 0.03)), Vector3(0, -0.34, 0.03), accent, 0.5)
		cm.rotation_degrees.x = -8
	else:
		cape = Node3D.new()
		torso.add_child(cape)
		cape.position = Vector3(0, 0.66, 0.16)
		var cm2 := _part(cape, _box(Vector3(0.5, 0.85, 0.035)), Vector3(0, -0.42, 0.02), accent.darkened(0.2), 0.3)
		cm2.rotation_degrees.x = -6
		_part(torso, _sphere(0.12), Vector3(-0.27, 0.62, 0), accent)  # pauldrons
		_part(torso, _sphere(0.12), Vector3(0.27, 0.62, 0), accent)

	# head
	head = Node3D.new()
	head.position = Vector3(0, 0.98, 0)
	torso.add_child(head)
	_part(head, _sphere(0.19), Vector3(0, 0, 0), skin_c)
	var hair := _part(head, _sphere(0.205), Vector3(0, 0.035, 0.03), hair_c)
	hair.scale = Vector3(1.0, 0.9, 1.0)
	_part(head, _box(Vector3(0.4, 0.09, 0.14)), Vector3(0, 0.14, -0.13), hair_c)  # fringe
	hair_back = Node3D.new()
	head.add_child(hair_back)
	if female:
		hair_back.position = Vector3(0, 0.05, 0.18)
		var pt := _part(hair_back, _capsule(0.07, 0.55), Vector3(0, -0.22, 0.06), hair_c)
		pt.rotation_degrees.x = 18
	else:
		var sp := _part(head, _box(Vector3(0.08, 0.14, 0.08)), Vector3(0, 0.22, -0.02), hair_c)
		sp.rotation_degrees.x = -20
	# eyes
	for sx in [-1.0, 1.0]:
		var eye := _part(head, _sphere(0.032), Vector3(0.075 * sx, 0.0, -0.168), Color("1b1030"))
		eye.scale = Vector3(1.0, 1.7, 0.5)
		var glint := _part(head, _sphere(0.012), Vector3(0.082 * sx, 0.025, -0.188), Color.WHITE, 2.0)
		glint.scale = Vector3(1, 1, 0.5)

	# arms
	arm_l = _limb(torso, Vector3(-0.3, 0.72, 0), 0.06, 0.56, skin_c.darkened(0.1))
	arm_r = _limb(torso, Vector3(0.3, 0.72, 0), 0.06, 0.56, skin_c.darkened(0.1))
	_part(arm_l, _sphere(0.075), Vector3(0, -0.55, 0), Color("2a2448"))
	_part(arm_r, _sphere(0.075), Vector3(0, -0.55, 0), Color("2a2448"))

	# weapon (right hand)
	weapon = Node3D.new()
	weapon.position = Vector3(0, -0.55, -0.05)
	arm_r.add_child(weapon)
	weapon.rotation_degrees.x = -90
	_part(weapon, _box(Vector3(0.05, 0.05, 0.22)), Vector3(0, 0, 0.0), Color("3a2a1a"))
	_part(weapon, _box(Vector3(0.22, 0.04, 0.05)), Vector3(0, 0, -0.12), Color("d9c27a"), 0.4)
	var blade := _part(weapon, _box(Vector3(0.07, 0.015, 0.95)), Vector3(0, 0, -0.62), Color("e8f0ff"))
	blade_mat = blade.material_override as StandardMaterial3D
	blade_mat.emission_enabled = true
	blade_mat.emission = blade_c
	blade_mat.emission_energy_multiplier = 1.6 if female else 0.9


func set_weapon_color(hex: String) -> void:
	if blade_mat != null:
		blade_mat.emission = Color(hex)


# ------------------------------------------------------------------ mesh helpers
func _sphere(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 16
	m.rings = 8
	return m


func _capsule(r: float, h: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 14
	m.rings = 4
	return m


func _box(sz: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = sz
	return m


func _part(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color, emit: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.65
	mat.rim_enabled = true
	mat.rim = 0.4
	mat.rim_tint = 0.5
	if emit > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emit
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	_mats.append(mat)
	_base_colors.append(color)
	return mi


## A limb hangs below its pivot (pivot = shoulder / hip).
func _limb(parent: Node3D, pivot_pos: Vector3, radius: float, length: float, color: Color) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pivot_pos
	parent.add_child(pivot)
	_part(pivot, _capsule(radius, length), Vector3(0, -length * 0.5, 0), color)
	return pivot


# ------------------------------------------------------------------ animation
func play_attack(kind: int) -> void:
	state = "attack"
	attack_kind = kind
	attack_t = 0.0


func flash_hit() -> void:
	_hit_flash = 0.18


func set_dead() -> void:
	state = "dead"


func revive() -> void:
	state = "idle"
	rotation = Vector3.ZERO
	hips.position.y = 0.92


func _process(delta: float) -> void:
	if hips == null:
		return
	_phase += delta * (6.0 + speed_ratio * 8.0)
	# hit flash tint
	if _hit_flash > 0.0:
		_hit_flash -= delta
		for i in _mats.size():
			_mats[i].albedo_color = _base_colors[i].lerp(Color(1, 0.3, 0.3), 0.7)
	elif _hit_flash <= 0.0 and _hit_flash > -1.0:
		_hit_flash = -2.0
		for i in _mats.size():
			_mats[i].albedo_color = _base_colors[i]

	var sw: float = sin(_phase) * speed_ratio
	match state:
		"dead":
			hips.position.y = lerpf(hips.position.y, 0.2, delta * 6.0)
			rotation.x = lerp_angle(rotation.x, -PI * 0.5, delta * 6.0)
			return
		"dodge":
			torso.rotation.x = lerpf(torso.rotation.x, -0.5, delta * 14.0)
			leg_l.rotation.x = -0.9
			leg_r.rotation.x = 0.9
			arm_l.rotation.x = 0.8
			arm_r.rotation.x = 0.8
			hips.position.y = lerpf(hips.position.y, 0.75, delta * 14.0)
			return
		"attack":
			_pose_attack(delta)
		_:
			var idle_bob: float = sin(_phase * 0.35) * 0.012
			hips.position.y = lerpf(hips.position.y, 0.92 + idle_bob + absf(sin(_phase)) * 0.05 * speed_ratio, delta * 12.0)
			torso.rotation.x = lerpf(torso.rotation.x, -0.12 * speed_ratio, delta * 8.0)
			torso.rotation.y = lerpf(torso.rotation.y, 0.0, delta * 10.0)
			leg_l.rotation.x = lerpf(leg_l.rotation.x, sw * 0.9, delta * 20.0)
			leg_r.rotation.x = lerpf(leg_r.rotation.x, -sw * 0.9, delta * 20.0)
			arm_l.rotation.x = lerpf(arm_l.rotation.x, -sw * 0.7, delta * 20.0)
			arm_r.rotation.x = lerpf(arm_r.rotation.x, 0.25 + sw * 0.5, delta * 20.0)
			arm_r.rotation.z = lerpf(arm_r.rotation.z, 0.12, delta * 10.0)
			arm_l.rotation.z = lerpf(arm_l.rotation.z, -0.12, delta * 10.0)
	if cape != null:
		cape.rotation.x = lerpf(cape.rotation.x, 0.15 + speed_ratio * 0.5 + sin(_phase * 0.7) * 0.05, delta * 6.0)
	if hair_back != null:
		hair_back.rotation.x = lerpf(hair_back.rotation.x, speed_ratio * 0.5 + sin(_phase * 0.6) * 0.06, delta * 6.0)


func _pose_attack(delta: float) -> void:
	var t: float = clampf(attack_t, 0.0, 1.0)
	match attack_kind:
		0:  # right-to-left slash
			arm_r.rotation.x = lerpf(-2.4, 0.4, smoothstep(0.0, 0.6, t))
			arm_r.rotation.z = lerpf(0.9, -0.5, smoothstep(0.0, 0.6, t))
			torso.rotation.y = lerpf(0.7, -0.6, smoothstep(0.0, 0.6, t))
		1:  # left-to-right slash
			arm_r.rotation.x = lerpf(-1.6, 0.2, smoothstep(0.0, 0.6, t))
			arm_r.rotation.z = lerpf(-0.9, 0.9, smoothstep(0.0, 0.6, t))
			torso.rotation.y = lerpf(-0.7, 0.6, smoothstep(0.0, 0.6, t))
		2:  # overhead
			arm_r.rotation.x = lerpf(-3.0, 0.6, smoothstep(0.1, 0.6, t))
			arm_r.rotation.z = 0.0
			torso.rotation.x = lerpf(0.2, -0.5, smoothstep(0.1, 0.6, t))
		3:  # heavy: big wind-up and slam
			arm_r.rotation.x = lerpf(-3.2, 0.9, smoothstep(0.35, 0.65, t))
			arm_l.rotation.x = arm_r.rotation.x * 0.6
			torso.rotation.x = lerpf(0.3, -0.6, smoothstep(0.35, 0.65, t))
		_:  # cast: arm thrust forward
			arm_r.rotation.x = lerpf(-0.4, -1.6, smoothstep(0.0, 0.4, t))
			arm_l.rotation.x = lerpf(0.0, -1.2, smoothstep(0.0, 0.4, t))
			torso.rotation.y = 0.0
	leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.4, delta * 10.0)
	leg_r.rotation.x = lerpf(leg_r.rotation.x, -0.5, delta * 10.0)
	hips.position.y = lerpf(hips.position.y, 0.88, delta * 10.0)
