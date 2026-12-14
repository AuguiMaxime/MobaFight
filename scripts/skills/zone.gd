class_name Zone
extends Node3D
## Zone au sol : dégâts périodiques, soin, impact retardé (météore) ou piège.

var team := Combat.TEAM_PLAYER
var source: Actor
var radius := 3.0
var mult := 0.3
var tick := 0.5
var duration := 3.0
var delay := 0.0
var heal_tick := 0.0     # fraction des PV max des alliés par tick
var opts := {}
var color := Color(1, 0.4, 0.1)
var follow: Node3D
var is_trap := false
var style := ""          # fire, arrows, shadow, holy, spin, meteor

var _t := 0.0
var _tick_acc := 0.0
var _disc: MeshInstance3D
var _triggered := false
var _emitter: CPUParticles3D
var _spin_flip := false


func _ready() -> void:
	if delay > 0.0:
		Fx.telegraph(global_position, radius, color, delay)
		if style == "meteor" or style == "":
			_spawn_meteor()
	else:
		_make_visual()


func _make_visual() -> void:
	_disc = Fx.disc(radius, color, 0.35 if is_trap else 0.25)
	_disc.position = Vector3(0, 0.08, 0)
	if is_trap:
		_disc.scale = Vector3(0.6, 1, 0.6)
	add_child(_disc)
	if style == "spin":
		return
	var o := {"one_shot": false, "attach": true, "explosive": 0.0, "color": color, "box": Vector3(radius * 0.8, 0.1, radius * 0.8)}
	match style:
		"fire":
			o.merge({"amount": 60, "life": 0.7, "speed": 2.0, "speed_min": 0.6, "tex": "flame", "size": 1.1, "size_min": 0.5,
				"gravity": Vector3(0, 3, 0), "spread": 20.0})
		"arrows":
			o.merge({"amount": 40, "life": 0.35, "speed": 26.0, "speed_min": 20.0, "tex": "spark", "size": 0.35,
				"size_min": 0.2, "gravity": Vector3.ZERO, "dir": Vector3(0.1, -1, 0.05), "spread": 4.0})
		"shadow":
			o.merge({"amount": 40, "life": 1.0, "speed": 1.2, "speed_min": 0.3, "tex": "smoke", "additive": false,
				"size": 1.8, "size_min": 1.0, "gravity": Vector3(0, 0.8, 0), "spread": 30.0})
		"holy":
			o.merge({"amount": 40, "life": 1.0, "speed": 2.5, "speed_min": 1.0, "tex": "flare", "size": 0.45,
				"size_min": 0.2, "gravity": Vector3(0, 1.5, 0), "spread": 10.0})
		_:
			o.merge({"amount": 20, "life": 0.8, "speed": 1.5, "tex": "soft", "size": 0.5, "gravity": Vector3(0, 2, 0)})
	if is_trap:
		return
	_emitter = Fx.particles(Vector3.ZERO, o)
	add_child(_emitter)
	_emitter.position = Vector3(0, 8.0 if style == "arrows" else 0.2, 0)
	if style == "fire" or style == "holy":
		var l := OmniLight3D.new()
		l.light_color = color
		l.light_energy = 2.0
		l.omni_range = radius * 2.5
		l.position = Vector3(0, 1.5, 0)
		add_child(l)


func _spawn_meteor() -> void:
	var m := Node3D.new()
	add_child(m)
	m.position = Vector3(5, 18, -5)
	var core := MeshInstance3D.new()
	core.mesh = Fx.quad()
	core.material_override = Fx.mat(color, true, 1.0, "soft", true, BaseMaterial3D.BILLBOARD_ENABLED)
	core.scale = Vector3.ONE * 3.0
	m.add_child(core)
	Fx.fire_emitter(m, color, 50, 1.6, 2.0, 0.6)
	var tw := m.create_tween()
	tw.tween_property(m, "position", Vector3(0, 0.5, 0), delay).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func _physics_process(delta: float) -> void:
	_t += delta
	if is_instance_valid(follow):
		global_position = Vector3(follow.global_position.x, 0, follow.global_position.z)
	if delay > 0.0:
		if _t >= delay and not _triggered:
			_triggered = true
			Fx.explosion(global_position, radius * 0.8, color, 1.6)
			Fx.hitstop(0.09)
			for a in Combat.in_radius(team, global_position, radius):
				Combat.hit(_src(), a, mult, opts)
				a.knockback(a.global_position - global_position, 10.0)
			queue_free()
		return
	if is_trap:
		var foes := Combat.in_radius(team, global_position, radius)
		if not foes.is_empty():
			Fx.sparks(global_position + Vector3(0, 0.4, 0), Color(0.9, 0.9, 0.9), 14, 6.0)
			Fx.flash(global_position + Vector3(0, 0.6, 0), color, 2.0, 0.15)
			Combat.hit(_src(), foes[0], mult, opts)
			queue_free()
			return
	else:
		_tick_acc += delta
		if _tick_acc >= tick:
			_tick_acc -= tick
			if style == "spin":
				_spin_flip = not _spin_flip
				Fx.slash(global_position, Vector3(sin(_t * 9.0), 0, cos(_t * 9.0)), radius, 300.0, color, _spin_flip)
			for a in Combat.in_radius(team, global_position, radius):
				Combat.hit(_src(), a, mult, opts)
			if heal_tick > 0.0:
				for a in Combat.allies_of(team):
					if Combat.flat_dist(a.global_position, global_position) <= radius:
						a.heal(a.max_hp * heal_tick)
		if _disc:
			_disc.rotation.y += delta * 0.8
	if _t >= duration:
		if _emitter:
			_emitter.emitting = false
		queue_free()


func _src() -> Actor:
	return source if is_instance_valid(source) else null
