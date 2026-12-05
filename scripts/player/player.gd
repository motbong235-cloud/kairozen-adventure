extends CharacterBody3D
## Playable hero: third-person movement, light combo, heavy attack, 2 magic skills, dodge, potions.
## Input is provided by the HUD (virtual joystick / buttons) or the keyboard (desktop testing).

signal stats_changed
signal died
signal skill_cooldown(index: int, seconds: float)
signal level_up(new_level: int)

const Progression := preload("res://scripts/progression/progression.gd")
const Inv := preload("res://scripts/inventory/inventory.gd")
const Rig := preload("res://scripts/player/character_rig.gd")
const Projectile := preload("res://scripts/combat/projectile.gd")

var char_id: String = "male"
var stats: Dictionary = {}
var max_hp: int = 100
var max_mp: int = 50
var hp: int = 100
var mp: int = 50
var dead: bool = false
var hit_radius: float = 1.0

var move_input: Vector2 = Vector2.ZERO   # set by the HUD joystick
var camera_rig: Node3D
var rig: Node3D
var target: Node3D
var marker: MeshInstance3D

var state: String = "free"       # free | attack | dodge
var _attack: Dictionary = {}
var _attack_elapsed: float = 0.0
var _hit_done: bool = false
var _queued: bool = false
var _combo: int = 0
var _combo_reset: float = 0.0
var _dodge_t: float = 0.0
var _dodge_cd: float = 0.0
var _dodge_dir: Vector3 = Vector3.ZERO
var _invuln: float = 0.0
var _def_buff_t: float = 0.0
var _def_buff: float = 0.0
var _skill_cd: Array[float] = [0.0, 0.0]
var _target_timer: float = 0.0
var _regen_acc: float = 0.0
var _knock: Vector3 = Vector3.ZERO

const LIGHT := [
	{"mult": 1.0, "dur": 0.42, "hit": 0.36, "range": 2.7, "angle": 120.0, "knock": 2.5, "kind": 0},
	{"mult": 1.1, "dur": 0.42, "hit": 0.36, "range": 2.7, "angle": 120.0, "knock": 2.5, "kind": 1},
	{"mult": 1.6, "dur": 0.58, "hit": 0.45, "range": 3.0, "angle": 140.0, "knock": 5.0, "kind": 2},
]
const HEAVY := {"mult": 2.6, "dur": 0.95, "hit": 0.6, "range": 3.4, "angle": 160.0, "knock": 8.0, "kind": 3}


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1 | 4
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.7
	cs.shape = cap
	cs.position = Vector3(0, 0.85, 0)
	add_child(cs)
	rig = Rig.new()
	add_child(rig)
	_build_marker()


func setup(c: String) -> void:
	char_id = c
	var wid: String = Inv.equipped(c, "weapon")
	var wcol: String = DB.items[wid]["color"] if wid != "" and DB.items.has(wid) else ""
	rig.build(c, wcol)
	refresh_stats(true)


func refresh_stats(full: bool = false) -> void:
	stats = Game.get_stats(char_id)
	max_hp = int(stats["hp"])
	max_mp = int(stats["mp"])
	if full:
		hp = max_hp
		mp = max_mp
	hp = mini(hp, max_hp)
	mp = mini(mp, max_mp)
	stats_changed.emit()


func _build_marker() -> void:
	marker = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.55
	tm.outer_radius = 0.65
	tm.rings = 20
	tm.ring_segments = 4
	marker.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("ff5f7a")
	m.emission_enabled = true
	m.emission = Color("ff5f7a")
	marker.material_override = m
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.top_level = true
	marker.visible = false
	add_child(marker)


# ----------------------------------------------------------------- input API
func request_attack() -> void:
	if dead:
		return
	if state == "free":
		_start_attack(LIGHT[_combo % 3])
	elif state == "attack" and _attack_elapsed > _attack["dur"] * 0.35:
		_queued = true


func request_heavy() -> void:
	if dead or state != "free":
		return
	_start_attack(HEAVY)


func request_dodge() -> void:
	if dead or _dodge_cd > 0.0 or state == "dodge":
		return
	var d: Vector3 = _input_dir()
	if d.length() < 0.1:
		d = -global_transform.basis.z
	_dodge_dir = d.normalized()
	state = "dodge"
	_dodge_t = 0.34
	_dodge_cd = 0.9
	_invuln = maxf(_invuln, 0.36)
	rig.state = "dodge"
	rotation.y = atan2(-_dodge_dir.x, -_dodge_dir.z)
	var fx := Game.fx()
	if fx != null:
		fx.burst(global_position + Vector3(0, 0.2, 0), Color("8fb0ff"), 8, 2.0, 0.08)


func request_skill(index: int) -> void:
	if dead or state != "free" or index < 0 or index > 1:
		return
	var sid: String = DB.characters[char_id]["skills"][index]
	var sk: Dictionary = DB.skills[sid]
	if Game.char_level(char_id) < int(sk["unlock"]):
		return
	if _skill_cd[index] > 0.0 or mp < int(sk["mp"]):
		return
	mp -= int(sk["mp"])
	_skill_cd[index] = float(sk["cooldown"])
	skill_cooldown.emit(index, float(sk["cooldown"]))
	stats_changed.emit()
	_start_attack({"skill": sid, "mult": float(sk["power"]) * (1.0 + 0.15 * float(Game.skill_level(sid) - 1)), "dur": 0.55, "hit": 0.3, "kind": 4})


func use_potion(kind: String) -> bool:
	if dead:
		return false
	var ids: Array = ["hp_potion", "hp_potion_l"] if kind == "hp" else ["mp_potion"]
	for id in ids:
		if Inv.count(id) > 0:
			if kind == "hp" and hp >= max_hp:
				return false
			if kind == "mp" and mp >= max_mp:
				return false
			Inv.remove(id, 1)
			var it: Dictionary = DB.items[id]
			hp = mini(max_hp, hp + int(it.get("heal_hp", 0)))
			mp = mini(max_mp, mp + int(it.get("heal_mp", 0)))
			var fx := Game.fx()
			if fx != null:
				fx.burst(global_position + Vector3(0, 1, 0), Color("5dffa8") if kind == "hp" else Color("4da6ff"), 12, 2.5, 0.08)
			Game.save()
			stats_changed.emit()
			return true
	return false


func skill_ready(index: int) -> float:
	return _skill_cd[index]


# ----------------------------------------------------------------- helpers
func _input_dir() -> Vector3:
	var v: Vector2 = move_input
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if v.length() > 1.0:
		v = v.normalized()
	var yaw: float = camera_rig.yaw if camera_rig != null else 0.0
	return Vector3(v.x, 0, v.y).rotated(Vector3.UP, yaw)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_J: request_attack()
			KEY_K: request_heavy()
			KEY_1: request_skill(0)
			KEY_2: request_skill(1)
			KEY_SPACE: request_dodge()
			KEY_R: use_potion("hp")
			KEY_T: use_potion("mp")


func _face_target() -> void:
	if target != null and is_instance_valid(target) and not target.dead:
		var d: Vector3 = target.global_position - global_position
		if d.length() < 9.0:
			rotation.y = atan2(-d.x, -d.z)


func _start_attack(a: Dictionary) -> void:
	state = "attack"
	_attack = a
	_attack_elapsed = 0.0
	_hit_done = false
	_queued = false
	_combo_reset = 1.2
	var dir: Vector3 = _input_dir()
	if target != null and is_instance_valid(target) and not target.dead:
		_face_target()
	elif dir.length() > 0.2:
		rotation.y = atan2(-dir.x, -dir.z)
	rig.play_attack(int(a["kind"]))
	rig.state = "attack"


func _apply_attack() -> void:
	_hit_done = true
	var fx := Game.fx()
	var fwd: Vector3 = -global_transform.basis.z
	if _attack.has("skill"):
		_apply_skill(str(_attack["skill"]), fx, fwd)
		return
	var hits: int = _hit_cone(float(_attack["mult"]), float(_attack["range"]), float(_attack["angle"]), float(_attack["knock"]))
	var col: Color = Color(DB.characters[char_id]["style"]["blade"])
	if fx != null:
		fx.slash_arc(global_position + fwd * 0.8, rotation.y, 1.9 if _attack["kind"] == 3 else 1.5, col, float(_attack["kind"] * 25 - 20))
		if hits > 0:
			fx.screen_shake(0.06 if _attack["kind"] != 3 else 0.16)
	if _attack["kind"] == 2 or _attack["kind"] == 3:
		_combo = 0
	else:
		_combo += 1


func _hit_cone(mult: float, rng: float, angle_deg: float, knock: float) -> int:
	var fwd: Vector3 = -global_transform.basis.z
	var n := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead:
			continue
		var to: Vector3 = e.global_position - global_position
		to.y = 0.0
		var dist: float = to.length() - 0.4 * e.hit_radius
		if dist > rng + 0.5 * e.hit_radius:
			continue
		if dist > 0.8 and rad_to_deg(fwd.angle_to(to)) > angle_deg * 0.5:
			continue
		var r: Dictionary = Progression.damage(float(stats["atk"]), mult, float(e.defense), float(stats["crit"]))
		e.take_damage(int(r["amount"]), global_position, knock, bool(r["crit"]))
		n += 1
	return n


func _apply_skill(sid: String, fx: Node, fwd: Vector3) -> void:
	var sk: Dictionary = DB.skills[sid]
	var col: Color = Color(sk["color"])
	var mult: float = float(_attack["mult"])
	match str(sk["kind"]):
		"cone":
			_hit_cone(mult, float(sk["range"]), float(sk["angle"]), 7.0)
			if fx != null:
				fx.slash_arc(global_position + fwd * 1.2, rotation.y, float(sk["range"]) * 0.75, col, 0.0)
				fx.slash_arc(global_position + fwd * 1.8, rotation.y, float(sk["range"]) * 0.95, col, 30.0)
				fx.screen_shake(0.12)
		"nova":
			_hit_radius(global_position, float(sk["range"]), mult, 9.0)
			_def_buff = float(sk.get("buff_def", 0.0))
			_def_buff_t = float(sk.get("buff_time", 5.0))
			hp = mini(max_hp, hp + int(max_hp * 0.12))
			stats_changed.emit()
			if fx != null:
				fx.ring(global_position, float(sk["range"]), col, 0.5)
				fx.burst(global_position + Vector3(0, 0.5, 0), col, 24, 5.0, 0.12)
				fx.screen_shake(0.15)
		"bolt":
			var dir: Vector3 = fwd
			if target != null and is_instance_valid(target) and not target.dead:
				dir = (target.global_position + Vector3(0, 1.0, 0) - (global_position + Vector3(0, 1.3, 0))).normalized()
			var p := Projectile.new()
			var r: Dictionary = Progression.damage(float(stats["atk"]), mult, 0.0, float(stats["crit"]))
			p.setup(global_position + Vector3(0, 1.3, 0) + fwd * 0.6, dir, 22.0, int(r["amount"]), col, true, float(sk.get("splash", 1.5)), bool(r["crit"]))
			get_parent().add_child(p)
		"starfall":
			var center: Vector3 = global_position + fwd * 6.0
			if target != null and is_instance_valid(target) and not target.dead:
				center = target.global_position
			_starfall(center, sk, mult, col)


func _hit_radius(center: Vector3, radius: float, mult: float, knock: float, flat_atk: float = -1.0) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead:
			continue
		var d: float = Vector2(e.global_position.x - center.x, e.global_position.z - center.z).length()
		if d <= radius + 0.5 * e.hit_radius:
			var atk: float = float(stats["atk"]) if flat_atk < 0.0 else flat_atk
			var r: Dictionary = Progression.damage(atk, mult, float(e.defense), float(stats["crit"]))
			e.take_damage(int(r["amount"]), center, knock, bool(r["crit"]))


func _starfall(center: Vector3, sk: Dictionary, mult: float, col: Color) -> void:
	var fx := Game.fx()
	var splash: float = float(sk.get("splash", 2.5))
	for i in int(sk.get("strikes", 5)):
		var off := Vector3(randf_range(-3.0, 3.0), 0, randf_range(-3.0, 3.0))
		if i == 0:
			off = Vector3.ZERO
		var pos: Vector3 = center + off
		get_tree().create_timer(0.18 * i).timeout.connect(func():
			if fx == null or not is_instance_valid(fx):
				return
			fx.telegraph(pos, splash, 0.35, col, func():
				if not is_instance_valid(self):
					return
				_hit_radius(pos, splash, mult, 5.0)
				fx.ring(pos, splash, col, 0.35)
				fx.burst(pos + Vector3(0, 0.5, 0), col, 14, 5.0, 0.1)
				fx.screen_shake(0.08)))


# ----------------------------------------------------------------- damage
func effective_def() -> float:
	return float(stats["def"]) * (1.0 + (_def_buff if _def_buff_t > 0.0 else 0.0))


func take_damage(amount: int, from_pos: Vector3) -> void:
	if dead or _invuln > 0.0:
		return
	var dmg: int = maxi(1, int(round(float(amount) - effective_def() * 0.5)))
	hp -= dmg
	_invuln = 0.35
	var away: Vector3 = global_position - from_pos
	away.y = 0.0
	if away.length() > 0.01:
		_knock = away.normalized() * 5.0
	rig.flash_hit()
	var fx := Game.fx()
	if fx != null:
		fx.damage_number(global_position + Vector3(0, 2.0, 0), dmg, false, true)
		fx.screen_shake(0.14)
	Game.vibrate(35)
	if hp <= 0:
		hp = 0
		_die()
	stats_changed.emit()


func _die() -> void:
	dead = true
	state = "free"
	rig.set_dead()
	died.emit()


func revive(fraction: float = 0.6) -> void:
	dead = false
	hp = maxi(1, int(max_hp * fraction))
	mp = maxi(mp, int(max_mp * 0.5))
	_invuln = 2.5
	state = "free"
	rig.revive()
	stats_changed.emit()


func gain_exp(amount: int) -> void:
	var gained: int = Game.add_exp(char_id, amount)
	if gained > 0:
		refresh_stats(false)
		hp = max_hp
		mp = max_mp
		stats_changed.emit()
		level_up.emit(Game.char_level(char_id))
		var fx := Game.fx()
		if fx != null:
			fx.ring(global_position, 4.0, Color("ffd24d"), 0.7)
			fx.burst(global_position + Vector3(0, 1, 0), Color("ffd24d"), 30, 6.0, 0.1)


# ----------------------------------------------------------------- loop
func _update_target(delta: float) -> void:
	_target_timer -= delta
	if _target_timer > 0.0:
		return
	_target_timer = 0.15
	var best: Node3D = null
	var best_d: float = 14.0
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.dead:
			continue
		var d: float = e.global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = e
	target = best
	marker.visible = target != null and not dead


func _physics_process(delta: float) -> void:
	if dead:
		velocity = Vector3(0, velocity.y - 24.0 * delta, 0)
		move_and_slide()
		marker.visible = false
		return
	# timers
	_invuln = maxf(0.0, _invuln - delta)
	_dodge_cd = maxf(0.0, _dodge_cd - delta)
	_def_buff_t = maxf(0.0, _def_buff_t - delta)
	for i in 2:
		_skill_cd[i] = maxf(0.0, _skill_cd[i] - delta)
	if state == "free" and _combo_reset > 0.0:
		_combo_reset -= delta
		if _combo_reset <= 0.0:
			_combo = 0
	# passive regen
	_regen_acc += delta
	if _regen_acc >= 1.0:
		_regen_acc = 0.0
		if mp < max_mp:
			mp = mini(max_mp, mp + 2 + int(max_mp * 0.01))
			stats_changed.emit()
	_update_target(delta)
	if target != null and is_instance_valid(target):
		marker.global_position = Vector3(target.global_position.x, 0.12, target.global_position.z)
		marker.scale = Vector3.ONE * (1.0 + 0.5 * (target.hit_radius - 1.0))

	var move_dir: Vector3 = _input_dir()
	var want: Vector3 = Vector3.ZERO
	match state:
		"free":
			var spd: float = float(stats["speed"])
			want = move_dir * spd
			if move_dir.length() > 0.1:
				var ty: float = atan2(-move_dir.x, -move_dir.z)
				rotation.y = lerp_angle(rotation.y, ty, clampf(delta * 14.0, 0.0, 1.0))
			rig.state = "run" if move_dir.length() > 0.1 else "idle"
			rig.speed_ratio = lerpf(rig.speed_ratio, clampf(move_dir.length(), 0.0, 1.0), delta * 12.0)
		"attack":
			_attack_elapsed += delta
			var dur: float = float(_attack["dur"])
			rig.attack_t = _attack_elapsed / dur
			rig.speed_ratio = 0.0
			var fwd: Vector3 = -global_transform.basis.z
			if _attack_elapsed < dur * 0.4 and not _attack.has("skill"):
				want = fwd * 3.0
			if not _hit_done and _attack_elapsed >= float(_attack["hit"]):
				_apply_attack()
			if _attack_elapsed >= dur:
				if _queued and not _attack.has("skill") and _attack["kind"] != 3:
					_start_attack(LIGHT[_combo % 3])
				else:
					state = "free"
					rig.state = "idle"
		"dodge":
			_dodge_t -= delta
			want = _dodge_dir * 14.0
			if _dodge_t <= 0.0:
				state = "free"
				rig.state = "idle"
	_knock = _knock.lerp(Vector3.ZERO, clampf(delta * 8.0, 0.0, 1.0))
	velocity.x = lerpf(velocity.x, want.x + _knock.x, clampf(delta * 18.0, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, want.z + _knock.z, clampf(delta * 18.0, 0.0, 1.0))
	if is_on_floor():
		velocity.y = -1.0
	else:
		velocity.y -= 24.0 * delta
	move_and_slide()
	# keep inside the arena
	var flat := Vector2(global_position.x, global_position.z)
	var lim: float = 58.0
	if flat.length() > lim:
		flat = flat.normalized() * lim
		global_position.x = flat.x
		global_position.z = flat.y
