class_name Skills
extends RefCounted
## Exécute un sort décrit dans GameData.SKILLS, avec ses effets visuels.


static func execute(caster: Actor, skill_id: String, dir: Vector3, point: Vector3, bonus := 1.0, extra := {}) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	var def: Dictionary = GameData.skill(skill_id)
	if def.is_empty():
		return
	var mult: float = float(def.get("dmg", 1.0)) * bonus
	var color: Color = def.get("color", Color(1.0, 0.85, 0.6))
	var origin := caster.global_position
	var opts := {"fx_color": color}
	for k in ["stun", "slow", "slow_time", "root", "drain", "knock"]:
		if def.has(k):
			opts[k] = def[k]
	for k in extra:
		opts[k] = extra[k]
	match String(def["type"]):
		"melee_arc":
			var length: float = def.get("range", 2.5)
			var angle: float = def.get("angle", 100.0)
			var flip: bool = extra.get("flip", false)
			Fx.slash(origin, dir, length * 1.05, angle, color, flip)
			if def.has("cd"):
				# Sort de mêlée : onde au sol + éclats
				Fx.shockwave(origin + dir * length * 0.5, length * 0.7, color, 0.35)
				Fx.sparks(origin + dir * length * 0.6 + Vector3(0, 0.3, 0), color, 16, 9.0)
				Fx.shake(0.2)
			if not opts.has("knock"):
				opts["knock"] = 7.0 if def.has("cd") else 3.0
			var hits := Combat.in_cone(caster.team, origin, dir, length, angle)
			for a in hits:
				Combat.hit(caster, a, mult, opts)
			if not hits.is_empty() and (def.has("cd") or extra.get("finisher", false)):
				Fx.hitstop(0.07)
		"projectile":
			var count: int = int(def.get("count", 1))
			var spread: float = float(def.get("spread", 0.0))
			Fx.flash(origin + dir * 0.9 + Vector3(0, 1.2, 0), color, 1.2, 0.12)
			for i in count:
				var d := dir
				if count > 1:
					var t := float(i) / float(count - 1) - 0.5
					d = dir.rotated(Vector3.UP, deg_to_rad(spread * t))
				Projectile.spawn(caster, origin + d * 0.6, d, mult, def, opts)
		"area":
			var z := Zone.new()
			z.team = caster.team
			z.source = caster
			z.radius = def.get("radius", 3.0)
			z.mult = mult
			z.tick = def.get("tick", 0.5)
			z.duration = def.get("duration", 0.0)
			z.delay = def.get("delay", 0.0)
			z.heal_tick = def.get("heal_tick", 0.0)
			z.color = color
			z.opts = opts
			z.style = def.get("style", "")
			var pos := point if def.get("aim", "area") == "area" else origin
			_add_world(z, Vector3(pos.x, 0, pos.z))
			Fx.magic_circle(origin, 1.6, color, 0.5)
		"self_area":
			if def.has("duration"):
				var z := Zone.new()
				z.team = caster.team
				z.source = caster
				z.radius = def.get("radius", 3.0)
				z.mult = mult
				z.tick = def.get("tick", 0.3)
				z.duration = def["duration"]
				z.color = color
				z.follow = caster
				z.opts = opts
				z.style = def.get("style", "spin")
				_add_world(z, Vector3(origin.x, 0, origin.z))
			else:
				var r: float = def.get("radius", 4.0)
				Fx.explosion(origin, r * 0.6, color, 1.0)
				Fx.particles(origin + Vector3(0, 0.4, 0), {"amount": 40, "life": 0.5, "speed": r * 3.0, "speed_min": r * 2.0,
					"tex": "soft", "color": color, "size": 0.6, "size_min": 0.3, "gravity": Vector3.ZERO, "dir": Vector3(1, 0, 0),
					"spread": 180.0, "damping": 4.0})
				for a in Combat.in_radius(caster.team, origin, r):
					Combat.hit(caster, a, mult, opts)
		"dash_strike":
			var dist: float = def.get("range", 8.0)
			var target := Combat.nearest(caster.team, origin + dir * dist * 0.5, dist * 0.6)
			if target:
				dist = clampf(Combat.flat_dist(origin, target.global_position) - target.body_radius - 0.6, 0.5, dist)
			var rad: float = def.get("radius", 2.2)
			var trail := Fx.particles(Vector3.ZERO, {"one_shot": false, "attach": true, "amount": 30, "life": 0.35,
				"speed": 0.5, "tex": "flame", "color": color, "size": 0.9, "size_min": 0.4, "gravity": Vector3(0, 2, 0),
				"explosive": 0.0, "radius": 0.4})
			caster.add_child(trail)
			trail.position = Vector3(0, 0.8, 0)
			var cref: WeakRef = weakref(caster)
			var tref: WeakRef = weakref(trail)
			caster.start_dash(dir, dist, 0.22, true, func():
				var tr: CPUParticles3D = tref.get_ref()
				if tr:
					tr.emitting = false
					tr.get_tree().create_timer(0.5).timeout.connect(tr.queue_free)
				var c: Actor = cref.get_ref()
				if c == null:
					return
				Fx.explosion(c.global_position, rad * 0.7, color, 0.9)
				var o2 := opts.duplicate()
				o2["knock"] = 9.0
				for a in Combat.in_radius(c.team, c.global_position, rad):
					Combat.hit(c, a, mult, o2)
				Fx.hitstop(0.08))
		"leap_back":
			Fx.smoke(origin, 5, 0.6, Color(0.5, 0.45, 0.4))
			caster.start_dash(-dir, def.get("range", 6.0), 0.3, true)
		"buff":
			caster.add_buff(def.get("stat", "power"), def.get("mult", 1.3), def.get("duration", 5.0))
			Fx.shockwave(origin, 4.0, color, 0.5)
			Fx.flash(origin + Vector3(0, 1.2, 0), color, 4.0, 0.3)
			Fx.embers(origin + Vector3(0, 1, 0), color, 30, 1.0)
			_aura(caster, color, float(def.get("duration", 5.0)))
			Fx.text(origin, def["name"], color)
			Fx.shake(0.15)
		"heal":
			var total: float = def.get("heal", 0.3)
			var duration: float = def.get("duration", 5.0)
			for a in Combat.allies_of(caster.team):
				if Combat.flat_dist(a.global_position, origin) <= 8.0:
					a.heal(a.max_hp * total * 0.3)
					_heal_over_time(a, a.max_hp * total * 0.7, duration)
					Fx.particles(a.global_position + Vector3(0, 0.5, 0), {"amount": 24, "life": 1.0, "speed": 2.5,
						"speed_min": 1.0, "tex": "flare", "color": Color(1, 0.95, 0.5), "size": 0.4, "size_min": 0.15,
						"gravity": Vector3(0, 2, 0), "radius": 0.6, "spread": 30.0})
			Fx.magic_circle(origin, 8.0, color, 1.0)
		"summon":
			var count: int = int(def.get("count", 1))
			for i in count:
				var off := Vector3(cos(TAU * i / count), 0, sin(TAU * i / count)) * 1.8
				Fx.magic_circle(origin + off, 1.4, color, 0.8)
				Fx.flash(origin + off + Vector3(0, 1, 0), color, 3.0, 0.3)
				Summon.create(caster, def["summon"], float(def.get("duration", 12.0)), origin + off, bonus)
			Fx.smoke(origin, 6, 1.2, Color(0.3, 0.15, 0.25))
			Fx.shake(0.15)
		"trap":
			var z := Zone.new()
			z.team = caster.team
			z.source = caster
			z.radius = def.get("radius", 1.5)
			z.mult = mult
			z.duration = def.get("duration", 20.0)
			z.color = color
			z.is_trap = true
			z.opts = opts
			_add_world(z, Vector3(point.x, 0, point.z))
		"pet_command":
			var target := Combat.nearest(caster.team, origin + dir * 5.0, def.get("range", 12.0))
			for s in caster.get_tree().get_nodes_in_group("player_pets"):
				if s is Summon and s.owner_actor == caster and s.alive:
					s.command_attack(target, mult, opts)


static func _aura(a: Actor, color: Color, duration: float) -> void:
	var p := Fx.particles(Vector3.ZERO, {"one_shot": false, "attach": true, "amount": 20, "life": 0.8, "speed": 1.5,
		"speed_min": 0.5, "tex": "flame", "color": color, "size": 0.5, "size_min": 0.2, "gravity": Vector3(0, 3, 0),
		"explosive": 0.0, "ring": 0.7, "spread": 15.0})
	a.add_child(p)
	p.position = Vector3(0, 0.2, 0)
	var pref: WeakRef = weakref(p)
	a.get_tree().create_timer(duration, false).timeout.connect(func():
		var pp: CPUParticles3D = pref.get_ref()
		if pp:
			pp.emitting = false
			pp.get_tree().create_timer(1.0).timeout.connect(pp.queue_free))


static func _add_world(n: Node3D, pos: Vector3) -> void:
	if Fx.world == null:
		n.queue_free()
		return
	n.position = pos
	Fx.world.add_child(n)


static func _heal_over_time(a: Actor, total: float, duration: float) -> void:
	var steps := int(duration)
	var ref: WeakRef = weakref(a)
	for i in steps:
		var t := a.get_tree().create_timer(float(i + 1), false)
		t.timeout.connect(func():
			var actor: Actor = ref.get_ref()
			if actor and actor.alive:
				actor.heal(total / steps))


## Point d'origine + cible automatique pour un sort (tap = auto-visée).
static func auto_aim(caster: Actor, def: Dictionary) -> Dictionary:
	var rng: float = float(def.get("range", 6.0))
	var target := Combat.nearest(caster.team, caster.global_position, maxf(rng, 4.0) * 1.2, true)
	var dir := caster.forward()
	var point := caster.global_position + dir * minf(rng, 5.0)
	if target:
		dir = target.global_position - caster.global_position
		dir.y = 0
		if dir.length() > 0.01:
			dir = dir.normalized()
		point = target.global_position
		if Combat.flat_dist(point, caster.global_position) > rng:
			point = caster.global_position + dir * rng
	return {"dir": dir, "point": point, "target": target}
