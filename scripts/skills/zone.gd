class_name Zone
extends Node3D
## Zone au sol : dégâts périodiques, soin, aspiration, explosion finale, impact retardé ou piège.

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
var style := ""          # fire, arrows, shadow, holy, spin, meteor, void, wall
var shape := "circle"    # circle ou line (mur)
var length := 6.0        # longueur d'un mur
var width := 1.4
var facing := Vector3.FORWARD
var pull := 0.0          # force d'aspiration vers le centre (par seconde)
var end_blast := 0.0     # multiplicateur de l'explosion finale
var end_opts := {}
var strikes := 0         # rayons ciblés par tick (style holy)
var strike_mult := 0.0
var trap_radius := 0.0   # piège : rayon de l'explosion au déclenchement

var _t := 0.0
var _tick_acc := 0.0
var _disc: MeshInstance3D
var _triggered := false
var _emitters: Array = []
var _spin_flip := false
var _tornado: Node3D


func _ready() -> void:
	if delay > 0.0:
		Fx.telegraph(global_position, radius, color, delay)
		var orb := Fx.fire_orb(color, radius / 4.0 + 0.5)
		Fx.falling(global_position, orb, delay, func(): pass)
	else:
		_make_visual()


func _foes() -> Array:
	if shape == "line":
		var start := global_position - facing * length * 0.5
		return Combat.in_line(team, start, facing, length, width)
	return Combat.in_radius(team, global_position, radius)


func _make_visual() -> void:
	if shape == "line":
		_make_wall()
		return
	_disc = Fx.disc(radius, color, 0.35 if is_trap else 0.25)
	_disc.position = Vector3(0, 0.08, 0)
	if is_trap:
		_disc.scale = Vector3(0.6, 1, 0.6)
		_make_trap_jaws()
	add_child(_disc)
	if style == "spin":
		_make_tornado()
		return
	if is_trap:
		return
	var o := {"one_shot": false, "attach": true, "explosive": 0.0, "color": color, "box": Vector3(radius * 0.8, 0.1, radius * 0.8)}
	match style:
		"fire":
			o.merge({"amount": 60, "life": 0.7, "speed": 2.0, "speed_min": 0.6, "tex": "flame", "size": 1.1, "size_min": 0.5,
				"gravity": Vector3(0, 3, 0), "spread": 20.0})
		"arrows":
			o.merge({"amount": 12, "life": 0.5, "speed": 0.5, "tex": "smoke", "additive": false, "size": 0.8,
				"size_min": 0.4, "gravity": Vector3(0, 0.5, 0), "spread": 40.0, "color": Color(0.5, 0.45, 0.4)})
		"shadow", "void":
			o.merge({"amount": 50, "life": 1.0, "speed": 1.2, "speed_min": 0.3, "tex": "smoke", "additive": false,
				"size": 1.8, "size_min": 1.0, "gravity": Vector3(0, 0.8, 0), "spread": 30.0, "color": color.darkened(0.4)})
		"holy":
			o.merge({"amount": 50, "life": 1.2, "speed": 2.5, "speed_min": 1.0, "tex": "flare", "size": 0.45,
				"size_min": 0.2, "gravity": Vector3(0, 1.5, 0), "spread": 10.0})
		_:
			o.merge({"amount": 20, "life": 0.8, "speed": 1.5, "tex": "soft", "size": 0.5, "gravity": Vector3(0, 2, 0)})
	var e := Fx.particles(Vector3.ZERO, o)
	add_child(e)
	e.position = Vector3(0, 0.2, 0)
	_emitters.append(e)
	if style == "void":
		# Spirale aspirante + anneau de runes
		var sp := Fx.particles(Vector3.ZERO, {"one_shot": false, "attach": true, "explosive": 0.0, "amount": 50, "life": 0.9,
			"speed": 0.2, "tex": "spark", "color": color.lightened(0.3), "size": 0.18, "ring": radius, "gravity": Vector3.ZERO,
			"local": true})
		sp.radial_accel_min = -radius * 3.0
		sp.radial_accel_max = -radius * 2.0
		sp.tangential_accel_min = 6.0
		sp.tangential_accel_max = 9.0
		add_child(sp)
		sp.position.y = 0.4
		_emitters.append(sp)
	if style in ["fire", "holy", "void"]:
		var l := OmniLight3D.new()
		l.light_color = color
		l.light_energy = 2.0
		l.omni_range = radius * 2.5
		l.position = Vector3(0, 1.5, 0)
		add_child(l)


func _make_wall() -> void:
	rotation.y = atan2(facing.x, facing.z)
	var base := Fx.ground_quad(1.0, color, "soft")
	base.scale = Vector3(width * 0.8, 1, length * 0.55)
	base.position.y = 0.08
	add_child(base)
	var n := int(length / 1.2) + 1
	for i in n:
		var z := -length * 0.5 + length * float(i) / maxf(n - 1, 1)
		var root := Node3D.new()
		root.position = Vector3(0, 0, z)
		add_child(root)
		root.scale = Vector3(1, 0.1, 1)
		root.create_tween().tween_property(root, "scale", Vector3.ONE, 0.25).set_delay(i * 0.03).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var e := Fx.fire_emitter(root, color, 22, 1.0, 3.2, 0.35)
		_emitters.append(e)
		var core := Fx.fire_emitter(root, Color(1, 0.75, 0.3), 10, 0.5, 2.0, 0.2)
		_emitters.append(core)
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = 3.0
	l.omni_range = length
	l.position = Vector3(0, 1.5, 0)
	add_child(l)


func _make_trap_jaws() -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.45, 0.42, 0.4)
	m.metallic = 0.8
	m.roughness = 0.35
	for i in 10:
		var a := TAU * i / 10.0
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 0.08
		cm.height = 0.35
		cm.radial_segments = 4
		mi.mesh = cm
		mi.material_override = m
		mi.position = Vector3(cos(a) * 0.55, 0.15, sin(a) * 0.55)
		add_child(mi)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.5
	tm.outer_radius = 0.62
	ring.mesh = tm
	ring.material_override = m
	ring.position.y = 0.05
	add_child(ring)


func _make_tornado() -> void:
	_tornado = Node3D.new()
	add_child(_tornado)
	for i in 3:
		var p := Fx.particles(Vector3.ZERO, {"one_shot": false, "attach": true, "explosive": 0.0, "amount": 50, "life": 0.9,
			"speed": 0.5, "tex": "flame" if i < 2 else "smoke", "additive": i < 2, "color": color if i < 2 else Color(0.35, 0.3, 0.28),
			"size": 0.9 - i * 0.15, "size_min": 0.4, "ring": radius * (0.35 + i * 0.25), "gravity": Vector3(0, 6.0 + i * 2.0, 0), "local": true})
		p.tangential_accel_min = 25.0
		p.tangential_accel_max = 35.0
		p.radial_accel_min = -6.0
		p.radial_accel_max = -3.0
		_tornado.add_child(p)
		_emitters.append(p)


func _physics_process(delta: float) -> void:
	_t += delta
	if is_instance_valid(follow):
		global_position = Vector3(follow.global_position.x, 0, follow.global_position.z)
	if delay > 0.0:
		if _t >= delay and not _triggered:
			_triggered = true
			Fx.explosion(global_position, radius * 0.8, color, 1.6)
			Fx.ground_crack(global_position, radius * 1.1, color)
			Fx.hitstop(0.09)
			for a in Combat.in_radius(team, global_position, radius):
				Combat.hit(_src(), a, mult, opts)
				a.knockback(a.global_position - global_position, 10.0)
			queue_free()
		return
	if is_trap:
		var foes := Combat.in_radius(team, global_position, radius)
		if not foes.is_empty():
			var r := maxf(trap_radius, radius)
			Fx.sparks(global_position + Vector3(0, 0.4, 0), Color(0.9, 0.9, 0.9), 20, 8.0)
			Fx.explosion(global_position, r * 0.7, color, 1.0)
			Fx.spikes(global_position, Color(0.5, 0.48, 0.45), 9, r * 0.8, 1.2, 0.6)
			Fx.hitstop(0.07)
			var targets := Combat.in_radius(team, global_position, r) if trap_radius > 0.0 else [foes[0]]
			for a in targets:
				Combat.hit(_src(), a, mult, opts)
			queue_free()
			return
	else:
		if pull > 0.0:
			var center := global_position
			for a in _foes():
				var to: Vector3 = center - a.global_position
				to.y = 0
				if to.length() > 0.6 and not a.heavy:
					a.global_position += to.normalized() * minf(pull * delta, to.length() - 0.5)
		_tick_acc += delta
		if _tick_acc >= tick:
			_tick_acc -= tick
			_do_tick()
		if _disc:
			_disc.rotation.y += delta * (4.0 if style == "void" else 0.8)
		if _tornado:
			_tornado.rotation.y += delta * 8.0
	if _t >= duration:
		_end()


func _do_tick() -> void:
	if style == "spin":
		_spin_flip = not _spin_flip
		var a := _t * 9.0
		Fx.slash(global_position, Vector3(sin(a), 0, cos(a)), radius, 320.0, color, _spin_flip, 0.9)
		Fx.slash(global_position, Vector3(sin(a + PI), 0, cos(a + PI)), radius * 0.8, 200.0, color.lightened(0.2), not _spin_flip, 1.5)
	if style == "arrows":
		for i in 7:
			var ang := randf() * TAU
			var r := radius * sqrt(randf())
			_falling_arrow(global_position + Vector3(cos(ang) * r, 0, sin(ang) * r))
	if strikes > 0:
		var foes := _foes()
		foes.shuffle()
		for i in mini(strikes, foes.size()):
			var a: Actor = foes[i]
			Fx.pillar(a.global_position, color, 0.7, 10.0, 0.35)
			Combat.hit(_src(), a, strike_mult, opts)
	if mult > 0.0:
		for a in _foes():
			Combat.hit(_src(), a, mult, opts)
	elif opts.has("slow"):
		for a in _foes():
			a.apply_slow(float(opts["slow"]), float(opts.get("slow_time", 0.6)))
	if heal_tick > 0.0:
		for a in Combat.allies_of(team):
			if Combat.flat_dist(a.global_position, global_position) <= radius:
				a.heal(a.max_hp * heal_tick)


func _falling_arrow(p: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.06, 1.4, 0.06)
	mi.mesh = bm
	mi.material_override = Fx.mat(Color(1, 0.95, 0.75), true, 1.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var start := p + Vector3(0.6, 9.0, -0.4)
	mi.rotation.z = 0.07
	if Fx.world == null:
		mi.queue_free()
		return
	Fx.world.add_child(mi)
	mi.global_position = start
	var tw := mi.create_tween()
	tw.tween_property(mi, "global_position", p + Vector3(0, 0.5, 0), randf_range(0.14, 0.24)).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		Fx.sparks(p + Vector3(0, 0.3, 0), color, 4, 4.0))
	tw.tween_interval(0.4)
	tw.tween_callback(mi.queue_free)


func _end() -> void:
	if end_blast > 0.0:
		Fx.explosion(global_position, radius * 0.9, color, 1.4)
		Fx.ground_crack(global_position, radius, color)
		Fx.hitstop(0.08)
		var o := opts.duplicate()
		o.merge(end_opts, true)
		for a in Combat.in_radius(team, global_position, radius):
			Combat.hit(_src(), a, end_blast, o)
			if o.has("knockup"):
				a.knockup(1.4, float(o["knockup"]))
			else:
				a.knockback(a.global_position - global_position, 8.0)
	for e in _emitters:
		if is_instance_valid(e):
			var p: CPUParticles3D = e
			var gp := p.global_position
			p.get_parent().remove_child(p)
			if Fx.world:
				Fx.world.add_child(p)
				p.global_position = gp
				p.emitting = false
				p.get_tree().create_timer(1.0).timeout.connect(p.queue_free)
	queue_free()


func _src() -> Actor:
	return source if is_instance_valid(source) else null
