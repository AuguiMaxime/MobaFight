class_name Skills
extends RefCounted
## Exécute un sort décrit dans GameData.SKILLS.


static func execute(caster: Actor, skill_id: String, dir: Vector3, point: Vector3, bonus := 1.0) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	var def: Dictionary = GameData.skill(skill_id)
	if def.is_empty():
		return
	var mult: float = float(def.get("dmg", 1.0)) * bonus
	var color: Color = def.get("color", Color(1, 1, 1))
	var origin := caster.global_position
	var opts := {}
	for k in ["stun", "slow", "slow_time", "root", "drain"]:
		if def.has(k):
			opts[k] = def[k]
	match String(def["type"]):
		"melee_arc":
			var length: float = def.get("range", 2.5)
			var angle: float = def.get("angle", 100.0)
			Fx.cone_flash(origin, dir, length, angle, color if def.has("color") else Color(1, 1, 1))
			for a in Combat.in_cone(caster.team, origin, dir, length, angle):
				Combat.hit(caster, a, mult, opts)
		"projectile":
			var count: int = int(def.get("count", 1))
			var spread: float = float(def.get("spread", 0.0))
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
			var pos := point if def.get("aim", "area") == "area" else origin
			_add_world(z, Vector3(pos.x, 0, pos.z))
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
				_add_world(z, Vector3(origin.x, 0, origin.z))
			else:
				Fx.ring(origin, def.get("radius", 4.0), color, 0.4)
				for a in Combat.in_radius(caster.team, origin, def.get("radius", 4.0)):
					Combat.hit(caster, a, mult, opts)
		"dash_strike":
			var dist: float = def.get("range", 8.0)
			var target := Combat.nearest(caster.team, origin + dir * dist * 0.5, dist * 0.6)
			if target:
				dist = clampf(Combat.flat_dist(origin, target.global_position) - target.body_radius - 0.6, 0.5, dist)
			var rad: float = def.get("radius", 2.2)
			var cref: WeakRef = weakref(caster)
			caster.start_dash(dir, dist, 0.25, true, func():
				var c: Actor = cref.get_ref()
				if c == null:
					return
				Fx.ring(c.global_position, rad, color, 0.3)
				for a in Combat.in_radius(c.team, c.global_position, rad):
					Combat.hit(c, a, mult, opts))
		"leap_back":
			caster.start_dash(-dir, def.get("range", 6.0), 0.3, true)
		"buff":
			caster.add_buff(def.get("stat", "power"), def.get("mult", 1.3), def.get("duration", 5.0))
			Fx.ring(origin, 2.5, color, 0.5)
			Fx.text(origin, def["name"], color)
		"heal":
			var total: float = def.get("heal", 0.3)
			var duration: float = def.get("duration", 5.0)
			for a in Combat.allies_of(caster.team):
				if Combat.flat_dist(a.global_position, origin) <= 8.0:
					a.heal(a.max_hp * total * 0.3)
					_heal_over_time(a, a.max_hp * total * 0.7, duration)
			Fx.ring(origin, 8.0, color, 0.6)
		"summon":
			var count: int = int(def.get("count", 1))
			for i in count:
				var off := Vector3(cos(TAU * i / count), 0, sin(TAU * i / count)) * 1.5
				Summon.create(caster, def["summon"], float(def.get("duration", 12.0)), origin + off, bonus)
			Fx.ring(origin, 3.0, color, 0.5)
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
