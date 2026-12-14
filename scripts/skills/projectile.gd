class_name Projectile
extends Node3D
## Projectile simple : avance, touche le premier ennemi (ou traverse), explose éventuellement.

var team := Combat.TEAM_PLAYER
var source: Actor
var direction := Vector3.FORWARD
var speed := 20.0
var max_range := 14.0
var mult := 1.0
var opts := {}
var explode_radius := 0.0
var pierce := false
var color := Color(1, 0.6, 0.2)
var size := 0.22
var hit_radius := 0.5

var _travelled := 0.0
var _hit: Array = []


static func spawn(p_source: Actor, origin: Vector3, dir: Vector3, p_mult: float, def: Dictionary, extra_opts := {}) -> Projectile:
	var p := Projectile.new()
	p.source = p_source
	p.team = p_source.team
	p.direction = Vector3(dir.x, 0, dir.z).normalized()
	p.speed = float(def.get("speed", 20.0))
	p.max_range = float(def.get("range", 14.0))
	p.mult = p_mult
	p.explode_radius = float(def.get("explode", 0.0))
	p.pierce = bool(def.get("pierce", false))
	p.color = def.get("color", Color(1, 0.6, 0.2))
	p.size = float(def.get("size", 0.22))
	p.opts = extra_opts.duplicate()
	p.opts["power"] = p_source.get_power()
	p.opts["crit"] = p_source.crit
	for k in ["stun", "slow", "slow_time", "drain", "burn", "root"]:
		if def.has(k):
			p.opts[k] = def[k]
	if Fx.world == null:
		return null
	p.position = origin + Vector3(0, 1.1, 0)
	Fx.world.add_child(p)
	return p


func _ready() -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = size
	sm.height = size * 2.0
	sm.radial_segments = 10
	sm.rings = 5
	mi.mesh = sm
	mi.material_override = Fx.mat(color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3(1, 1, 1.8)
	add_child(mi)
	look_at(global_position + direction, Vector3.UP)
	var trail := MeshInstance3D.new()
	var tm := SphereMesh.new()
	tm.radius = size * 0.7
	tm.height = size * 1.4
	tm.radial_segments = 8
	tm.rings = 4
	trail.mesh = tm
	trail.material_override = Fx.mat(color.lightened(0.3), true, 0.45)
	trail.position = Vector3(0, 0, size * 2.2)
	trail.scale = Vector3(1, 1, 2.5)
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trail)


func _physics_process(delta: float) -> void:
	var step := direction * speed * delta
	var from := global_position
	var to := from + step
	# Murs
	var q := PhysicsRayQueryParameters3D.create(from, to, Combat.WORLD_LAYER)
	var hitw := get_world_3d().direct_space_state.intersect_ray(q)
	if not hitw.is_empty():
		global_position = hitw["position"]
		_finish()
		return
	global_position = to
	_travelled += step.length()
	for a in Combat.foes_of(team):
		if _hit.has(a):
			continue
		if Combat.flat_dist(a.global_position, global_position) <= hit_radius + a.body_radius:
			_hit.append(a)
			if explode_radius > 0.0:
				_finish()
				return
			Combat.hit(source if is_instance_valid(source) else null, a, mult, opts)
			Fx.burst(global_position, 0.5, color, 0.2)
			if not pierce:
				queue_free()
				return
	if _travelled >= max_range:
		_finish()


func _finish() -> void:
	if explode_radius > 0.0:
		Fx.burst(global_position, explode_radius, color, 0.35)
		Fx.ring(Vector3(global_position.x, 0, global_position.z), explode_radius, color)
		for a in Combat.in_radius(team, global_position, explode_radius):
			Combat.hit(source if is_instance_valid(source) else null, a, mult, opts)
	queue_free()
