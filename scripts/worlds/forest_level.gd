extends Node3D
## Mystic Forest level: builds the arena procedurally, runs waves + boss, handles rewards / defeat / respawn.

const PlayerScript := preload("res://scripts/player/player.gd")
const CamScript := preload("res://scripts/player/camera_rig.gd")
const FxScript := preload("res://scripts/combat/fx.gd")
const EnemyScript := preload("res://scripts/enemies/enemy.gd")
const BossScript := preload("res://scripts/enemies/boss.gd")
const HudScript := preload("res://scripts/ui/hud.gd")
const Inv := preload("res://scripts/inventory/inventory.gd")

const ARENA := 34.0

var level_id: int = 1
var level: Dictionary = {}
var player: CharacterBody3D
var cam_rig: Node3D
var hud: CanvasLayer
var fx: Node3D
var boss: Node

var _wave: int = -1
var _alive: int = 0
var _kills: int = 0
var _coins: int = 0
var _exp: int = 0
var _diamonds: int = 0
var _state: String = "intro"   # intro | waves | boss | done
var _revived: bool = false
var _wave_timer: float = 1.5
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	level_id = int(Game.run.get("level_id", 1))
	level = DB.get_level(level_id)
	if level.is_empty() or not bool(level.get("playable", false)):
		Game.goto("levels")
		return
	_build_environment()
	_build_ground()
	_build_forest()
	_build_navigation()
	fx = Node3D.new()
	fx.set_script(FxScript)
	add_child(fx)
	player = CharacterBody3D.new()
	player.set_script(PlayerScript)
	add_child(player)
	player.global_position = Vector3(0, 0.1, 0)
	player.setup(Game.current_char())
	cam_rig = Node3D.new()
	cam_rig.set_script(CamScript)
	add_child(cam_rig)
	cam_rig.target = player
	cam_rig.global_position = player.global_position + Vector3(0, 1.4, 0)
	player.camera_rig = cam_rig
	hud = CanvasLayer.new()
	hud.set_script(HudScript)
	add_child(hud)
	hud.setup(player, cam_rig)
	hud.retry_requested.connect(func(): Game.start_level(level_id))
	hud.quit_requested.connect(_quit)
	hud.next_requested.connect(func(): Game.start_level(level_id + 1))
	hud.revive_requested.connect(_on_revive)
	player.died.connect(_on_player_died)
	hud.set_objective(Loc.t(str(level["objective_key"])))
	hud.show_banner(Loc.t(str(level["name_key"])), Color("b9a8ff"), 2.2)


func _quit() -> void:
	Game.selected_world = int(DB.get_world_of_level(level_id).get("id", 1))
	Game.goto("levels")


# ------------------------------------------------------------ environment
func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("2b2370")
	sky_mat.sky_horizon_color = Color("7a6cd8")
	sky_mat.ground_horizon_color = Color("4b4a9a")
	sky_mat.ground_bottom_color = Color("15123a")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color("6a5fc0")
	env.fog_density = 0.012
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.1
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_color = Color("fff1d6")
	sun.light_energy = 1.15
	sun.shadow_enabled = Game.shadows_on()
	sun.directional_shadow_max_distance = 45.0
	sun.add_to_group("sun")
	add_child(sun)


func _mat(c: Color, rough: float = 0.9, emit: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m


func _build_ground() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(ARENA * 2.0 + 20.0, ARENA * 2.0 + 20.0)
	mi.mesh = plane
	mi.material_override = _mat(Color("2f6b4a"))
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(ARENA * 2.0 + 20.0, 2.0, ARENA * 2.0 + 20.0)
	cs.shape = box
	cs.position = Vector3(0, -1.0, 0)
	body.add_child(cs)
	# invisible boundary walls
	for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var w := CollisionShape3D.new()
		var wb := BoxShape3D.new()
		wb.size = Vector3(2, 8, ARENA * 2.0) if d.x != 0.0 else Vector3(ARENA * 2.0, 8, 2)
		w.shape = wb
		w.position = d * (ARENA + 1.0) + Vector3(0, 4, 0)
		body.add_child(w)
	# glowing path ring in the arena centre
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 13.6
	tor.outer_radius = 14.0
	tor.rings = 48
	tor.ring_segments = 6
	ring.mesh = tor
	ring.material_override = _mat(Color("8a5cff"), 0.5, 1.6)
	ring.position.y = 0.05
	ring.scale.y = 0.15
	add_child(ring)


func _build_forest() -> void:
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.28
	trunk_mesh.bottom_radius = 0.42
	trunk_mesh.height = 3.0
	trunk_mesh.radial_segments = 6
	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 1.8
	crown_mesh.height = 3.2
	crown_mesh.radial_segments = 8
	crown_mesh.rings = 4
	var trees: Array[Transform3D] = []
	var crowns: Array[Transform3D] = []
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var tries := 0
	while trees.size() < 70 and tries < 400:
		tries += 1
		var p := Vector3(_rng.randf_range(-ARENA, ARENA), 0, _rng.randf_range(-ARENA, ARENA))
		if p.length() < 17.0:
			continue
		var s: float = _rng.randf_range(0.9, 1.7)
		var yaw: float = _rng.randf() * TAU
		trees.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s)), p + Vector3(0, 1.5 * s, 0)))
		crowns.append(Transform3D(Basis().scaled(Vector3(s, s * 1.1, s)), p + Vector3(0, 3.7 * s, 0)))
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.45 * s
		cyl.height = 3.0
		cs.shape = cyl
		cs.position = p + Vector3(0, 1.5, 0)
		body.add_child(cs)
	_multi(trunk_mesh, _mat(Color("5b3b2a")), trees)
	_multi(crown_mesh, _mat(Color("3fa56a"), 0.8), crowns)
	# glowing mushrooms
	var cap := SphereMesh.new()
	cap.radius = 0.35
	cap.height = 0.35
	cap.radial_segments = 8
	cap.rings = 3
	var caps: Array[Transform3D] = []
	for i in 40:
		var a: float = _rng.randf() * TAU
		var r: float = _rng.randf_range(4.0, ARENA - 2.0)
		var sc: float = _rng.randf_range(0.5, 1.2)
		caps.append(Transform3D(Basis().scaled(Vector3(sc, sc, sc)), Vector3(cos(a) * r, 0.15 * sc, sin(a) * r)))
	_multi(cap, _mat(Color("7fb8ff"), 0.5, 2.2), caps)
	# fireflies
	var ff := CPUParticles3D.new()
	ff.amount = 60
	ff.lifetime = 6.0
	ff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ff.emission_box_extents = Vector3(ARENA, 2.5, ARENA)
	ff.position.y = 2.5
	ff.gravity = Vector3.ZERO
	ff.initial_velocity_min = 0.1
	ff.initial_velocity_max = 0.5
	ff.direction = Vector3.UP
	ff.spread = 180.0
	var qm := QuadMesh.new()
	qm.size = Vector2(0.14, 0.14)
	var qmat := _mat(Color("ffe98a"), 0.5, 3.0)
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = qmat
	ff.mesh = qm
	add_child(ff)


func _multi(mesh: Mesh, mat: Material, xforms: Array[Transform3D]) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)


func _build_navigation() -> void:
	var region := NavigationRegion3D.new()
	var nm := NavigationMesh.new()
	var h: float = ARENA - 1.0
	nm.vertices = PackedVector3Array([Vector3(-h, 0, -h), Vector3(h, 0, -h), Vector3(h, 0, h), Vector3(-h, 0, h)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	region.navigation_mesh = nm
	add_child(region)


# ------------------------------------------------------------ waves
func _process(delta: float) -> void:
	if player == null or _state == "done" or player.dead:
		return
	if _state == "intro" or (_state == "waves" and _alive <= 0):
		_wave_timer -= delta
		if _wave_timer <= 0.0:
			_next_wave()


func _next_wave() -> void:
	_wave += 1
	var waves: Array = level["waves"]
	if _wave < waves.size():
		_state = "waves"
		hud.show_banner("%s %d / %d" % [Loc.t("wave"), _wave + 1, waves.size()], Color("8fb8ff"), 1.2)
		for group in waves[_wave]:
			for i in int(group["count"]):
				_spawn_enemy(str(group["enemy"]))
		_wave_timer = 2.0
	elif level.get("boss") != null and boss == null:
		_spawn_boss()
	elif level.get("boss") == null:
		_finish()


func _spot() -> Vector3:
	for i in 12:
		var a: float = _rng.randf() * TAU
		var r: float = _rng.randf_range(11.0, 20.0)
		var p: Vector3 = player.global_position + Vector3(cos(a) * r, 0, sin(a) * r)
		if absf(p.x) < ARENA - 3.0 and absf(p.z) < ARENA - 3.0:
			return p
	return Vector3(_rng.randf_range(-10, 10), 0, _rng.randf_range(-10, 10)) + Vector3(0, 0, 14)


func _spawn_enemy(id: String, at: Variant = null) -> void:
	var e := CharacterBody3D.new()
	e.set_script(EnemyScript)
	var power: float = 1.0 + float(level_id - 1) * 0.12
	e.setup(id, power)
	e.position = (at as Vector3) if at != null else _spot()
	e.player = player
	_alive += 1
	e.died.connect(_on_enemy_died)
	add_child(e)


func _spawn_boss() -> void:
	_state = "boss"
	var b := CharacterBody3D.new()
	b.set_script(BossScript)
	var bid: String = str(level["boss"])
	b.setup(bid, float(level.get("boss_scale", 1.0)))
	b.position = Vector3(0, 0, -16)
	b.player = player
	boss = b
	_alive += 1
	b.died.connect(_on_boss_died)
	b.spawn_requested.connect(func(id: String, pos: Vector3): _spawn_enemy(id, pos))
	add_child(b)
	hud.show_boss(Loc.t(str(DB.enemies[bid]["name_key"])), b.max_hp)
	b.hp_changed.connect(func(cur: int, _m: int): hud.update_boss(cur))
	hud.show_banner(Loc.t("boss_incoming"), Color("ff7a8a"), 2.0)
	cam_rig.shake(0.35)


func _on_enemy_died(e: Node) -> void:
	_alive -= 1
	_kills += 1
	var xp: int = int(e.data.get("exp", 5))
	var co: int = int(e.data.get("coins", 3))
	_exp += xp
	_coins += co
	player.gain_exp(xp)
	fx.burst(e.global_position + Vector3(0, 0.8, 0), Color("ffd24d"), 10, 3.0, 0.09)
	if _state == "waves" and _alive <= 0:
		_wave_timer = 1.6


func _on_boss_died(e: Node) -> void:
	_alive -= 1
	_exp += int(e.data.get("exp", 0))
	_coins += int(e.data.get("coins", 0))
	_diamonds += int(e.data.get("diamonds", 0))
	player.gain_exp(int(e.data.get("exp", 0)))
	hud.hide_boss()
	hud.show_banner(Loc.t("boss_defeated"), Color("ffd24d"), 2.0)
	fx.ring(e.global_position, 7.0, Color("ffd24d"), 1.0)
	fx.burst(e.global_position + Vector3(0, 2, 0), Color("ffd24d"), 40, 7.0, 0.15)
	# kill leftover minions
	for m in get_tree().get_nodes_in_group("enemies"):
		if m != e and m.has_method("take_damage"):
			m.take_damage(99999, e.global_position, 0.0, false)
	_state = "done"
	get_tree().create_timer(2.4).timeout.connect(_victory)


func _finish() -> void:
	_state = "done"
	hud.show_banner(Loc.t("cleared"), Color("ffd24d"), 1.6)
	get_tree().create_timer(1.8).timeout.connect(_victory)


# ------------------------------------------------------------ results
func _victory() -> void:
	if player.dead:
		return
	var r: Dictionary = level["rewards"]
	var coins: int = _coins + int(r.get("coins", 0))
	var diamonds: int = _diamonds + int(r.get("diamonds", 0))
	var xp_bonus: int = int(r.get("exp", 0))
	var lvl_before: int = Game.char_level(player.char_id)
	var gained: int = Game.add_exp(player.char_id, xp_bonus)
	Game.add_currency(coins, diamonds)
	var items: Dictionary = r.get("items", {})
	for id in items.keys():
		Inv.add(str(id), int(items[id]))
	Game.complete_level(level_id)
	player.refresh_stats(false)
	var nxt: Dictionary = DB.get_level(level_id + 1)
	hud.show_victory({
		"coins": coins, "diamonds": diamonds, "exp": _exp + xp_bonus, "items": items,
		"levels_gained": gained, "new_level": lvl_before + gained,
		"has_next": not nxt.is_empty() and bool(nxt.get("playable", false)),
	})


func _on_player_died() -> void:
	get_tree().create_timer(1.6).timeout.connect(func():
		if player.dead and _state != "done":
			hud.show_defeat(not _revived))


func _on_revive() -> void:
	_revived = true
	player.revive(0.6)
	for m in get_tree().get_nodes_in_group("enemies"):
		if m.global_position.distance_to(player.global_position) < 6.0 and m.has_method("take_damage") and not m.is_boss:
			m.global_position += (m.global_position - player.global_position).normalized() * 6.0
