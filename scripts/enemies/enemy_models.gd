extends RefCounted
## Procedural enemy / boss models. Each builder returns a Node3D facing -Z and stores animation handles in meta:
##   "legs": Array[Node3D]   swinging legs (optional)
##   "arms": Array[Node3D]   boss arms (optional)
##   "body": Node3D          bobbing body root
##   "height": float         top of the model (for health bars / numbers)


static func _mat(color: Color, emit: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.7
	m.rim_enabled = true
	m.rim = 0.35
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emit
	return m


static func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color, emit: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = _mat(color, emit)
	parent.add_child(mi)
	return mi


static func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 14
	s.rings = 7
	return s


static func _capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 12
	c.rings = 3
	return c


static func _cone(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 8
	c.rings = 1
	return c


static func _cyl(rt: float, rb: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = rt
	c.bottom_radius = rb
	c.height = h
	c.radial_segments = 10
	c.rings = 1
	return c


static func build(enemy_id: String, data: Dictionary) -> Node3D:
	var root := Node3D.new()
	var col := Color(data["color"])
	var acc := Color(data["accent"])
	match enemy_id:
		"thorn_wolf":
			_wolf(root, col, acc)
		"moss_archer":
			_archer(root, col, acc)
		"elder_treant":
			_treant(root, col, acc)
		_:
			_sprite(root, col, acc)
	return root


static func _sprite(root: Node3D, col: Color, acc: Color) -> void:
	var body := Node3D.new()
	root.add_child(body)
	root.set_meta("body", body)
	var b := _mesh(body, _sphere(0.5), Vector3(0, 0.55, 0), col, 0.5)
	b.scale = Vector3(1.0, 0.9, 1.0)
	_mesh(body, _cone(0.42, 0.55), Vector3(0, 1.2, 0), acc, 0.4)           # leaf hat
	for sx in [-1.0, 1.0]:
		_mesh(body, _sphere(0.09), Vector3(0.18 * sx, 0.7, -0.44), Color("102030"))
		_mesh(body, _sphere(0.2), Vector3(0.28 * sx, 0.1, -0.08), acc.darkened(0.2))   # feet
	var light := OmniLight3D.new()
	light.light_color = col
	light.omni_range = 3.5
	light.light_energy = 0.7
	light.position = Vector3(0, 0.8, 0)
	body.add_child(light)
	root.set_meta("height", 1.7)


static func _wolf(root: Node3D, col: Color, acc: Color) -> void:
	var body := Node3D.new()
	root.add_child(body)
	root.set_meta("body", body)
	var torso := _mesh(body, _capsule(0.32, 1.3), Vector3(0, 0.85, 0), col)
	torso.rotation_degrees.x = 90
	_mesh(body, _sphere(0.3), Vector3(0, 1.0, -0.8), col.lightened(0.1))           # head
	var snout := _mesh(body, _cone(0.14, 0.4), Vector3(0, 0.92, -1.12), col.darkened(0.2))
	snout.rotation_degrees.x = -90
	for sx in [-1.0, 1.0]:
		var ear := _mesh(body, _cone(0.08, 0.3), Vector3(0.16 * sx, 1.35, -0.75), col.darkened(0.3))
		ear.rotation_degrees.z = -12.0 * sx
		_mesh(body, _sphere(0.05), Vector3(0.12 * sx, 1.07, -1.0), acc, 3.0)  # eyes
	for i in 4:
		var sp := _mesh(body, _cone(0.07, 0.4), Vector3(0, 1.22, -0.45 + 0.28 * i), acc, 1.2)
		sp.rotation_degrees.x = -10
	var tail := _mesh(body, _capsule(0.07, 0.6), Vector3(0, 1.0, 0.85), col.darkened(0.2))
	tail.rotation_degrees.x = 60
	var legs: Array = []
	for lz in [-0.5, 0.55]:
		for lx in [-0.2, 0.2]:
			var pivot := Node3D.new()
			pivot.position = Vector3(lx, 0.6, lz)
			body.add_child(pivot)
			_mesh(pivot, _capsule(0.07, 0.6), Vector3(0, -0.3, 0), col.darkened(0.25))
			legs.append(pivot)
	root.set_meta("legs", legs)
	root.set_meta("height", 1.6)


static func _archer(root: Node3D, col: Color, acc: Color) -> void:
	var body := Node3D.new()
	root.add_child(body)
	root.set_meta("body", body)
	_mesh(body, _capsule(0.28, 1.2), Vector3(0, 0.85, 0), col)
	_mesh(body, _sphere(0.22), Vector3(0, 1.62, 0), Color("e6d3b0"))
	var hood := _mesh(body, _cone(0.34, 0.6), Vector3(0, 1.85, 0.02), col.darkened(0.3))
	hood.rotation_degrees.x = 6
	for sx in [-1.0, 1.0]:
		_mesh(body, _sphere(0.04), Vector3(0.09 * sx, 1.64, -0.2), acc, 3.0)
	var bow := _mesh(body, _cyl(0.025, 0.025, 1.3), Vector3(0.45, 1.0, -0.25), Color("5b3d22"))
	bow.rotation_degrees.z = 8
	_mesh(body, _cyl(0.008, 0.008, 1.2), Vector3(0.45, 1.0, -0.12), acc, 1.5)
	var legs: Array = []
	for lx in [-0.12, 0.12]:
		var pivot := Node3D.new()
		pivot.position = Vector3(lx, 0.45, 0)
		body.add_child(pivot)
		_mesh(pivot, _capsule(0.08, 0.5), Vector3(0, -0.22, 0), col.darkened(0.4))
		legs.append(pivot)
	root.set_meta("legs", legs)
	root.set_meta("height", 2.2)


static func _treant(root: Node3D, col: Color, acc: Color) -> void:
	var body := Node3D.new()
	root.add_child(body)
	root.set_meta("body", body)
	_mesh(body, _capsule(0.62, 2.6), Vector3(0, 1.7, 0), col)                      # trunk
	_mesh(body, _sphere(0.2), Vector3(0, 1.9, -0.55), acc, 3.0)                    # heart crystal
	_mesh(body, _sphere(0.55), Vector3(0, 3.3, 0), col.lightened(0.05))            # head
	for sx in [-1.0, 1.0]:
		_mesh(body, _sphere(0.09), Vector3(0.2 * sx, 3.38, -0.5), acc, 4.0)
	for i in 5:   # canopy
		var a: float = float(i) / 5.0 * TAU
		_mesh(body, _sphere(0.7), Vector3(cos(a) * 0.7, 4.0 + 0.1 * (i % 2), sin(a) * 0.7), Color("2f7a3a"))
	_mesh(body, _sphere(0.85), Vector3(0, 4.35, 0), Color("3a9447"))
	var arms: Array = []
	for sx in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(0.85 * sx, 2.7, 0)
		body.add_child(pivot)
		_mesh(pivot, _capsule(0.26, 2.1), Vector3(0, -0.9, 0), col.darkened(0.1))
		_mesh(pivot, _sphere(0.42), Vector3(0, -2.0, 0), col.darkened(0.25))
		arms.append(pivot)
	root.set_meta("arms", arms)
	for i in 6:   # roots
		var a2: float = float(i) / 6.0 * TAU
		var r := _mesh(body, _cone(0.2, 1.3), Vector3(cos(a2) * 0.8, 0.2, sin(a2) * 0.8), col.darkened(0.3))
		r.rotation_degrees = Vector3(sin(a2) * 70.0, 0, -cos(a2) * 70.0)
	var light := OmniLight3D.new()
	light.light_color = acc
	light.omni_range = 7.0
	light.light_energy = 0.9
	light.position = Vector3(0, 2.0, -0.8)
	body.add_child(light)
	root.set_meta("height", 5.4)
