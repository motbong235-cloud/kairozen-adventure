extends "res://scripts/enemies/enemy.gd"
## Elder Treant boss. Patterns: Slam (point-blank AoE), Root Burst (telegraphed circles on the player),
## Charge (dash to a marked spot, then stunned), Summon (sprites at 66% / 33% HP). Enrages below 30% HP.

signal spawn_requested(enemy_id: String, pos: Vector3)
signal phase_changed(phase: int)

var phase: int = 1
var _sp: String = ""
var _sp_t: float = 0.0
var _sp_target: Vector3 = Vector3.ZERO
var _sp_dir: Vector3 = Vector3.ZERO
var _arms_up: float = 0.0
var _summoned: Array = [false, false]
var _charge_hit: bool = false
var _charge_done: bool = false
var _enraged: bool = false


func setup(id: String, power: float = 1.0) -> void:
	super.setup(id, power)
	is_boss = true


func _begin_attack(pdist: float) -> void:
	_check_phase()
	var pick: String
	if not _summoned[0] and float(hp) / float(max_hp) < 0.66:
		_summoned[0] = true
		pick = "summon"
	elif not _summoned[1] and float(hp) / float(max_hp) < 0.33:
		_summoned[1] = true
		pick = "summon"
	elif pdist < attack_range + 1.6:
		pick = "slam" if randf() < 0.65 else "roots"
	else:
		pick = "roots" if randf() < 0.5 else "charge"
	_start_special(pick)


func _check_phase() -> void:
	var r: float = float(hp) / float(max_hp)
	var ph: int = 1 if r > 0.66 else (2 if r > 0.3 else 3)
	if ph != phase:
		phase = ph
		phase_changed.emit(phase)
	if r <= 0.3 and not _enraged:
		_enraged = true
		speed *= 1.25
		attack_cd *= 0.7
		atk *= 1.2
		var fx := Game.fx()
		if fx != null:
			fx.ring(global_position, 9.0, Color("ff4a4a"), 0.7)
			fx.screen_shake(0.3)
		for pair in _flash_mats:
			pair[0].emission_enabled = true
			pair[0].emission = Color("ff3a2a")
			pair[0].emission_energy_multiplier = 0.4


func _start_special(kind: String) -> void:
	state = "special"
	_sp = kind
	_sp_t = 0.0
	_charge_hit = false
	_charge_done = false
	var fx := Game.fx()
	match kind:
		"slam":
			_arms_up = 1.0
			if fx != null:
				fx.telegraph(global_position, 5.0, 1.0, Color("ff4a4a"), _do_slam)
		"roots":
			_arms_up = 0.6
			var base: Vector3 = player.global_position if player != null else global_position
			var n: int = 3 + phase
			for i in n:
				var off := Vector3.ZERO if i == 0 else Vector3(randf_range(-4.5, 4.5), 0, randf_range(-4.5, 4.5))
				var pos: Vector3 = base + off
				get_tree().create_timer(0.3 * i).timeout.connect(func():
					if not is_instance_valid(self) or dead:
						return
					var f := Game.fx()
					if f != null:
						f.telegraph(pos, 2.3, 0.9, Color("ff4a4a"), func(): _do_root(pos)))
		"charge":
			_sp_target = player.global_position if player != null else global_position
			var d: Vector3 = _sp_target - global_position
			d.y = 0.0
			_sp_dir = d.normalized()
			if fx != null:
				fx.telegraph(_sp_target, 2.6, 0.9, Color("ffb04a"), Callable())
		"summon":
			_arms_up = 1.0
			if fx != null:
				fx.ring(global_position, 6.0, Color("8aff6a"), 0.8)
			for i in 2:
				var a: float = randf() * TAU
				spawn_requested.emit("forest_sprite", global_position + Vector3(cos(a), 0, sin(a)) * 5.0)


func _do_slam() -> void:
	if dead:
		return
	if player != null and not player.dead and _flat_dist(player.global_position) <= 5.0:
		player.take_damage(int(atk * 1.4), global_position)
	var fx := Game.fx()
	if fx != null:
		fx.ring(global_position, 5.0, Color("ffb04a"), 0.5)
		fx.burst(global_position + Vector3(0, 0.3, 0), Color("c8a070"), 22, 6.0, 0.14)
		fx.screen_shake(0.28)


func _do_root(pos: Vector3) -> void:
	if dead:
		return
	if player != null and not player.dead and Vector2(player.global_position.x - pos.x, player.global_position.z - pos.z).length() <= 2.3:
		player.take_damage(int(atk * 1.1), pos)
	var fx := Game.fx()
	if fx != null:
		fx.ring(pos, 2.3, Color("8aff6a"), 0.4)
		fx.burst(pos + Vector3(0, 0.4, 0), Color("6dbb4a"), 14, 5.0, 0.1)
		fx.screen_shake(0.1)


func _tick_special(delta: float, _pdist: float) -> Vector3:
	_sp_t += delta
	match _sp:
		"slam":
			if _sp_t > 1.0:
				_arms_up = 0.0
			if _sp_t > 1.8:
				_finish_special()
		"roots":
			if _sp_t > 1.7:
				_arms_up = 0.0
				_finish_special()
		"summon":
			if _sp_t > 1.4:
				_arms_up = 0.0
				_finish_special()
		"charge":
			var to: Vector3 = _sp_target - global_position
			to.y = 0.0
			if _sp_t < 0.9:
				_face(to, delta, 12.0)
			elif _sp_t < 1.8 and to.length() > 1.2:
				if not _charge_hit and player != null and not player.dead and _flat_dist(player.global_position) < 2.8:
					_charge_hit = true
					player.take_damage(int(atk * 1.3), global_position)
				return _sp_dir * 15.0
			else:
				if not _charge_done:
					_charge_done = true
					var fx := Game.fx()
					if fx != null:
						fx.screen_shake(0.2)
						fx.burst(global_position, Color("c8a070"), 16, 5.0, 0.12)
				if _sp_t > 2.7:   # stands exhausted for ~1s: the player's window to punish
					_finish_special()
	return Vector3.ZERO


func _finish_special() -> void:
	_sp = ""
	state = "recover"
	_recover = 0.6
	_cd = attack_cd * randf_range(0.9, 1.15)
	_arms_up = 0.0


func _tick_attack(_delta: float) -> Vector3:
	state = "chase"
	return Vector3.ZERO


func _animate(delta: float) -> void:
	super._animate(delta)
	var arms: Array = model.get_meta("arms", [])
	for i in arms.size():
		var target_rot: float = -2.6 * _arms_up if _arms_up > 0.0 else 0.15 * sin(_anim * 0.6 + float(i) * 3.0)
		arms[i].rotation.x = lerpf(arms[i].rotation.x, target_rot, clampf(delta * 7.0, 0.0, 1.0))
