extends CharacterBody3D
## Data-driven enemy: patrol -> detect -> chase (NavigationAgent3D) -> telegraphed attack -> recover.
## Kinds: melee (sprite, wolf with lunge), ranged (archer). Boss extends this script.

signal died(enemy: Node)
signal hp_changed(current: int, maximum: int)

const Models := preload("res://scripts/enemies/enemy_models.gd")
const Projectile := preload("res://scripts/combat/projectile.gd")

var enemy_id: String = "forest_sprite"
var data: Dictionary = {}
var max_hp: int = 40
var hp: int = 40
var atk: float = 8.0
var defense: float = 1.0
var speed: float = 3.0
var detect: float = 15.0
var attack_range: float = 1.8
var attack_cd: float = 1.6
var hit_radius: float = 1.0
var dead: bool = false
var is_boss: bool = false
var model_height: float = 1.8

var state: String = "patrol"
var player: Node3D
var model: Node3D
var agent: NavigationAgent3D
var home: Vector3 = Vector3.ZERO

var _cd: float = 0.0
var _windup: float = 0.0
var _windup_total: float = 0.5
var _recover: float = 0.0
var _stun: float = 0.0
var _patrol_target: Vector3 = Vector3.ZERO
var _patrol_wait: float = 0.0
var _path_timer: float = 0.0
var _lunge_t: float = 0.0
var _lunge_dir: Vector3 = Vector3.ZERO
var _knock: Vector3 = Vector3.ZERO
var _anim: float = 0.0
var _bar_fg: MeshInstance3D
var _bar_root: Node3D
var _flash_mats: Array = []
var _lunged_hit: bool = false


## Call BEFORE add_child.
func setup(id: String, power: float = 1.0) -> void:
	enemy_id = id
	data = DB.enemies[id]
	max_hp = int(float(data["hp"]) * power)
	hp = max_hp
	atk = float(data["atk"]) * (1.0 + (power - 1.0) * 0.6)
	defense = float(data["def"])
	speed = float(data["speed"])
	detect = float(data["detect"])
	attack_range = float(data["range"])
	attack_cd = float(data["cooldown"])
	hit_radius = float(data["scale"])


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	home = global_position
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45 * hit_radius
	cap.height = maxf(1.2, 1.5 * hit_radius)
	cs.shape = cap
	cs.position = Vector3(0, cap.height * 0.5, 0)
	add_child(cs)
	model = Models.build(enemy_id, data)
	model.scale = Vector3.ONE * hit_radius
	add_child(model)
	model_height = float(model.get_meta("height", 1.8)) * hit_radius
	agent = NavigationAgent3D.new()
	agent.path_desired_distance = 0.7
	agent.target_desired_distance = 0.9
	agent.radius = 0.5 * hit_radius
	agent.avoidance_enabled = false
	add_child(agent)
	if not is_boss:
		_build_bar()
	_collect_materials(model)
	_pick_patrol()


func _collect_materials(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D and c.material_override is StandardMaterial3D:
			_flash_mats.append([c.material_override, c.material_override.albedo_color])
		_collect_materials(c)


func _build_bar() -> void:
	_bar_root = Node3D.new()
	_bar_root.position = Vector3(0, model_height + 0.35, 0)
	add_child(_bar_root)
	var bg := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.1, 0.12)
	bg.mesh = qm
	bg.material_override = _bar_mat(Color(0, 0, 0, 0.7))
	_bar_root.add_child(bg)
	_bar_fg = MeshInstance3D.new()
	var qf := QuadMesh.new()
	qf.size = Vector2(1.06, 0.08)
	_bar_fg.mesh = qf
	_bar_fg.material_override = _bar_mat(Color("ff5f7a"))
	_bar_fg.position.z = 0.002
	_bar_root.add_child(_bar_fg)
	_bar_root.visible = false


func _bar_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.no_depth_test = true
	return m


func _update_bar() -> void:
	if _bar_root == null:
		return
	_bar_root.visible = hp < max_hp and not dead
	var r: float = clampf(float(hp) / float(max_hp), 0.0, 1.0)
	_bar_fg.scale.x = maxf(r, 0.001)
	_bar_fg.position.x = -(1.0 - r) * 0.53


# ----------------------------------------------------------------- damage
func take_damage(amount: int, from_pos: Vector3, knock: float = 0.0, crit: bool = false) -> void:
	if dead:
		return
	hp -= amount
	var away: Vector3 = global_position - from_pos
	away.y = 0.0
	if away.length() > 0.01:
		_knock = away.normalized() * knock * (0.15 if is_boss else 1.0)
	if not is_boss:
		_stun = 0.35
		if state == "windup":
			state = "chase"
			_clear_telegraph()
	_flash(0.12)
	var fx := Game.fx()
	if fx != null:
		fx.damage_number(global_position + Vector3(0, model_height + 0.4, 0), amount, crit)
		fx.burst(global_position + Vector3(0, model_height * 0.5, 0), Color("ffe9a8"), 6, 3.0, 0.07)
	_update_bar()
	hp_changed.emit(maxi(hp, 0), max_hp)
	if hp <= 0:
		_die()


func _flash(t: float) -> void:
	for pair in _flash_mats:
		pair[0].albedo_color = Color(1, 0.55, 0.55)
	get_tree().create_timer(t).timeout.connect(func():
		if not is_instance_valid(self):
			return
		for pair in _flash_mats:
			pair[0].albedo_color = pair[1])


func _die() -> void:
	dead = true
	remove_from_group("enemies")
	collision_layer = 0
	if _bar_root != null:
		_bar_root.visible = false
	_clear_telegraph()
	died.emit(self)
	var tw := create_tween()
	tw.tween_property(model, "scale", Vector3.ONE * 0.01, 0.55).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(model, "position:y", -0.6, 0.55)
	tw.tween_callback(queue_free)


func _clear_telegraph() -> void:
	if model != null and is_instance_valid(model):
		model.scale = Vector3.ONE * hit_radius


# ----------------------------------------------------------------- AI
func _pick_patrol() -> void:
	var a: float = randf() * TAU
	_patrol_target = home + Vector3(cos(a), 0, sin(a)) * randf_range(2.0, 6.0)
	_patrol_wait = randf_range(1.0, 3.0)


func _flat_dist(to: Vector3) -> float:
	return Vector2(to.x - global_position.x, to.z - global_position.z).length()


func _steer(to: Vector3, spd: float) -> Vector3:
	var dir: Vector3 = Vector3.ZERO
	if _path_timer <= 0.0:
		agent.target_position = to
		_path_timer = 0.3
	var nxt: Vector3 = agent.get_next_path_position()
	dir = nxt - global_position
	dir.y = 0.0
	if dir.length() < 0.25:
		dir = to - global_position
		dir.y = 0.0
	return dir.normalized() * spd


func _separation() -> Vector3:
	var push := Vector3.ZERO
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == self or not is_instance_valid(e):
			continue
		var d: Vector3 = global_position - e.global_position
		d.y = 0.0
		var l: float = d.length()
		var min_d: float = 1.2 * (hit_radius + e.hit_radius) * 0.6
		if l > 0.01 and l < min_d:
			push += d.normalized() * (min_d - l) * 3.0
	return push


func _face(dir: Vector3, delta: float, rate: float = 10.0) -> void:
	if dir.length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(delta * rate, 0.0, 1.0))


func _physics_process(delta: float) -> void:
	if dead:
		return
	_cd = maxf(0.0, _cd - delta)
	_path_timer -= delta
	_stun = maxf(0.0, _stun - delta)
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
	var want: Vector3 = Vector3.ZERO
	var pdist: float = 9999.0
	var pdead: bool = true
	if player != null:
		pdist = _flat_dist(player.global_position)
		pdead = player.dead

	if _stun > 0.0:
		want = Vector3.ZERO
	else:
		match state:
			"patrol":
				want = _tick_patrol(delta, pdist, pdead)
			"chase":
				want = _tick_chase(delta, pdist, pdead)
			"windup":
				want = _tick_windup(delta)
			"attack":
				want = _tick_attack(delta)
			"recover":
				_recover -= delta
				if _recover <= 0.0:
					state = "chase"
			_:
				want = _tick_special(delta, pdist)

	_knock = _knock.lerp(Vector3.ZERO, clampf(delta * 7.0, 0.0, 1.0))
	want += _separation() + _knock
	velocity.x = lerpf(velocity.x, want.x, clampf(delta * 12.0, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, want.z, clampf(delta * 12.0, 0.0, 1.0))
	velocity.y = -1.0 if is_on_floor() else velocity.y - 24.0 * delta
	move_and_slide()
	_animate(delta)


func _tick_patrol(delta: float, pdist: float, pdead: bool) -> Vector3:
	if not pdead and pdist < detect:
		state = "chase"
		return Vector3.ZERO
	if _patrol_wait > 0.0:
		_patrol_wait -= delta
		return Vector3.ZERO
	if _flat_dist(_patrol_target) < 0.8:
		_pick_patrol()
		return Vector3.ZERO
	var v: Vector3 = _steer(_patrol_target, speed * 0.45)
	_face(v, delta)
	return v


func _tick_chase(delta: float, pdist: float, pdead: bool) -> Vector3:
	if pdead or pdist > detect * 2.2:
		state = "patrol"
		return Vector3.ZERO
	var to: Vector3 = player.global_position - global_position
	to.y = 0.0
	_face(to, delta)
	if _cd <= 0.0 and pdist <= attack_range:
		_begin_attack(pdist)
		return Vector3.ZERO
	if str(data["kind"]) == "ranged":
		if pdist < attack_range * 0.45:
			return -to.normalized() * speed
		if pdist <= attack_range:
			if _cd <= 0.0:
				_begin_attack(pdist)
			return Vector3.ZERO
	return _steer(player.global_position, speed)


func _begin_attack(_pdist: float) -> void:
	state = "windup"
	_windup_total = 0.55 if str(data["kind"]) != "boss" else 0.8
	if data.get("lunge", false):
		_windup_total = 0.4
	_windup = _windup_total
	_lunged_hit = false
	_show_windup(true)


func _show_windup(on: bool) -> void:
	if on:
		var tw := create_tween()
		tw.tween_property(model, "scale", Vector3.ONE * hit_radius * 1.18, _windup_total * 0.9)


func _tick_windup(delta: float) -> Vector3:
	_windup -= delta
	if player != null and not player.dead:
		var to: Vector3 = player.global_position - global_position
		to.y = 0.0
		_face(to, delta, 14.0)
	if _windup <= 0.0:
		model.scale = Vector3.ONE * hit_radius
		_execute_attack()
	return Vector3.ZERO


func _execute_attack() -> void:
	var kind: String = str(data["kind"])
	if kind == "ranged":
		_shoot()
		_end_attack()
	elif data.get("lunge", false):
		state = "attack"
		_lunge_t = 0.28
		_lunge_dir = -global_transform.basis.z
		_lunged_hit = false
	else:
		_melee_strike()
		_end_attack()


func _melee_strike() -> void:
	if player == null or player.dead:
		return
	if _flat_dist(player.global_position) <= attack_range + 0.9 * hit_radius:
		player.take_damage(int(atk * randf_range(0.9, 1.1)), global_position)
	var fx := Game.fx()
	if fx != null:
		fx.burst(global_position + (-global_transform.basis.z) * 1.0 + Vector3(0, 0.6, 0), Color(data["accent"]), 8, 3.0, 0.08)


func _shoot() -> void:
	if player == null:
		return
	var from: Vector3 = global_position + Vector3(0, 1.2, 0)
	var dir: Vector3 = (player.global_position + Vector3(0, 1.1, 0)) - from
	var p := Projectile.new()
	p.setup(from, dir, float(data.get("projectile_speed", 12.0)), int(atk * randf_range(0.9, 1.1)), Color(data["accent"]), false)
	get_parent().add_child(p)


func _tick_attack(delta: float) -> Vector3:
	_lunge_t -= delta
	if not _lunged_hit and player != null and not player.dead and _flat_dist(player.global_position) < 1.5 * hit_radius:
		_lunged_hit = true
		player.take_damage(int(atk * randf_range(0.9, 1.1)), global_position)
	if _lunge_t <= 0.0:
		_end_attack()
	return _lunge_dir * 12.0


func _end_attack() -> void:
	state = "recover"
	_recover = 0.45
	_cd = attack_cd * randf_range(0.9, 1.2)


## Boss subclasses override this for custom states.
func _tick_special(_delta: float, _pdist: float) -> Vector3:
	state = "chase"
	return Vector3.ZERO


func _animate(delta: float) -> void:
	_anim += delta * (4.0 + velocity.length() * 1.6)
	var body: Node3D = model.get_meta("body", null)
	var moving: float = clampf(Vector2(velocity.x, velocity.z).length() / maxf(speed, 0.1), 0.0, 1.5)
	if body != null:
		body.position.y = absf(sin(_anim)) * 0.12 * moving + sin(_anim * 0.5) * 0.02
		if enemy_id == "forest_sprite":
			body.scale = Vector3(1.0, 1.0 + sin(_anim * 1.2) * 0.06, 1.0)
	var legs: Array = model.get_meta("legs", [])
	for i in legs.size():
		var s: float = 1.0 if i % 2 == 0 else -1.0
		legs[i].rotation.x = sin(_anim * 1.5) * 0.7 * moving * s
