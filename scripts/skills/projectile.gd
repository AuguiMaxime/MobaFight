class_name Projectile
extends Node3D
## Projectile : orbe enflammée ou carreau lumineux, traînée de particules, impact ou explosion.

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
var burn_zone := 0.0

var _travelled := 0.0
var _hit: Array = []
var _trail: CPUParticles3D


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
	p.burn_zone = float(def.get("burn_zone", 0.0))
	p.color = def.get("color", Color(1, 0.6, 0.2))
	p.size = float(def.get("size", 0.22))
	p.opts = extra_opts.duplicate()
	p.opts["power"] = p_source.get_power()
	p.opts["crit"] = p_source.crit
	p.opts["fx_color"] = p.color
	for k in ["stun", "slow", "slow_time", "drain", "burn", "root"]:
		if def.has(k):
			p.opts[k] = def[k]
	if Fx.world == null:
		return null
	p.position = origin + Vector3(0, 1.1, 0)
	Fx.world.add_child(p)
	return p


func _ready() -> void:
	var bolt := size <= 0.18
	if bolt:
		# Carreau : trait lumineux allongé
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.07, 0.07, 1.1)
		mi.mesh = bm
		mi.material_override = Fx.mat(color.lightened(0.5), true, 1.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var glow := MeshInstance3D.new()
		glow.mesh = Fx.quad()
		glow.material_override = Fx.mat(color, true, 1.0, "soft", true, BaseMaterial3D.BILLBOARD_ENABLED)
		glow.scale = Vector3.ONE * 0.9
		add_child(glow)
		_trail = Fx.particles(Vector3.ZERO, {"one_shot": false, "attach": true, "amount": 16, "life": 0.25, "speed": 0.2,
			"tex": "spark", "color": color, "size": 0.25, "size_min": 0.1, "gravity": Vector3.ZERO, "explosive": 0.0})
	else:
		var core := MeshInstance3D.new()
		core.mesh = Fx.quad()
		core.material_override = Fx.mat(Color(1, 0.95, 0.85), true, 1.0, "soft", true, BaseMaterial3D.BILLBOARD_ENABLED)
		core.scale = Vector3.ONE * size * 3.0
		add_child(core)
		var glow := MeshInstance3D.new()
		glow.mesh = Fx.quad()
		glow.material_override = Fx.mat(color, true, 1.0, "soft", true, BaseMaterial3D.BILLBOARD_ENABLED)
		glow.scale = Vector3.ONE * size * 7.0
		add_child(glow)
		_trail = Fx.particles(Vector3.ZERO, {"one_shot": false, "attach": true, "amount": 40, "life": 0.4, "speed": 0.6,
			"tex": "flame", "color": color, "size": size * 3.5, "size_min": size * 1.5, "gravity": Vector3(0, 1.5, 0),
			"explosive": 0.0, "radius": size * 0.6})
		if source is Player:
			var l := OmniLight3D.new()
			l.light_color = color
			l.light_energy = 2.0
			l.omni_range = 5.0
			add_child(l)
	add_child(_trail)
	look_at(global_position + direction, Vector3.UP)


func _physics_process(delta: float) -> void:
	var step := direction * speed * delta
	var from := global_position
	var to := from + step
	var q := PhysicsRayQueryParameters3D.create(from, to, Combat.WORLD_LAYER)
	var hitw := get_world_3d().direct_space_state.intersect_ray(q)
	if not hitw.is_empty():
		global_position = hitw["position"]
		_finish(true)
		return
	global_position = to
	_travelled += step.length()
	for a in Combat.foes_of(team):
		if _hit.has(a):
			continue
		if Combat.flat_dist(a.global_position, global_position) <= hit_radius + a.body_radius:
			_hit.append(a)
			if explode_radius > 0.0:
				_finish(true)
				return
			Combat.hit(source if is_instance_valid(source) else null, a, mult, opts)
			if is_instance_valid(source) and source is Player:
				Fx.hitstop(0.022)
				if is_instance_valid(a) and a.alive:
					a.knockback(a.global_position - source.global_position, 2.5)
			if not pierce:
				_finish(false)
				return
	if _travelled >= max_range:
		_finish(false)


func _finish(impact: bool) -> void:
	if explode_radius > 0.0:
		Fx.explosion(global_position, explode_radius, color, 0.9)
		for a in Combat.in_radius(team, global_position, explode_radius):
			Combat.hit(source if is_instance_valid(source) else null, a, mult, opts)
		Fx.ground_crack(global_position, explode_radius, color, 1.0)
		if burn_zone > 0.0:
			var z := Zone.new()
			z.team = team
			z.source = source if is_instance_valid(source) else null
			z.radius = explode_radius * 0.75
			z.mult = mult * 0.12
			z.tick = 0.5
			z.duration = burn_zone
			z.color = color
			z.opts = {"fx_color": color}
			z.style = "fire"
			Fx.world.add_child(z)
			z.global_position = Vector3(global_position.x, 0, global_position.z)
	elif impact:
		Fx.sparks(global_position, color, 8, 5.0)
	# La traînée finit de s'éteindre toute seule.
	if _trail and is_instance_valid(_trail):
		var gp := _trail.global_position
		remove_child(_trail)
		Fx.world.add_child(_trail)
		_trail.global_position = gp
		_trail.emitting = false
		_trail.get_tree().create_timer(0.6).timeout.connect(_trail.queue_free)
	queue_free()
