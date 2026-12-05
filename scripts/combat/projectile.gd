extends Node3D
## Simple projectile (player magic bolt or enemy arrow). Hit detection by distance, no physics bodies needed.

var velocity: Vector3 = Vector3.ZERO
var life: float = 2.0
var damage: int = 10
var splash: float = 0.0
var from_player: bool = true
var color: Color = Color("c58bff")
var crit: bool = false
var _mesh: MeshInstance3D


func setup(pos: Vector3, dir: Vector3, speed: float, dmg: int, col: Color, player_owned: bool, splash_radius: float = 0.0, is_crit: bool = false) -> void:
	global_position = pos
	velocity = dir.normalized() * speed
	damage = dmg
	color = col
	from_player = player_owned
	splash = splash_radius
	crit = is_crit
	life = 2.2


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.22 if from_player else 0.14
	sm.height = sm.radius * 2.0
	sm.radial_segments = 10
	sm.rings = 5
	_mesh.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	_mesh.material_override = mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	if from_player:
		var l := OmniLight3D.new()
		l.light_color = color
		l.omni_range = 4.0
		l.light_energy = 1.2
		l.shadow_enabled = false
		add_child(l)


func _physics_process(delta: float) -> void:
	global_position += velocity * delta
	life -= delta
	if life <= 0.0 or global_position.y < 0.0:
		_explode()
		return
	if from_player:
		for e in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(e) and not e.dead and e.global_position.distance_to(global_position + Vector3(0, -1.0, 0)) < 1.0 * e.hit_radius + 0.6:
				_explode()
				return
	else:
		for p in get_tree().get_nodes_in_group("player"):
			if is_instance_valid(p) and not p.dead and p.global_position.distance_to(global_position + Vector3(0, -1.0, 0)) < 1.1:
				p.take_damage(damage, global_position)
				_explode(true)
				return


func _explode(hit_player: bool = false) -> void:
	set_physics_process(false)
	var fx := Game.fx()
	if fx != null:
		fx.burst(global_position, color, 10, 3.5, 0.1)
	if from_player:
		var radius: float = maxf(splash, 1.0)
		for e in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(e) and not e.dead and e.global_position.distance_to(Vector3(global_position.x, e.global_position.y, global_position.z)) < radius + 0.6 * e.hit_radius:
				e.take_damage(damage, global_position, 3.0, crit)
		if fx != null:
			fx.ring(global_position, radius, color, 0.3)
	queue_free()
	if hit_player:
		return
