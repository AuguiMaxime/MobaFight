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
	for k in ["stun", "slow", "slow_time", "root", "drain", "knock", "burn"]:
		if def.has(k):
			opts[k] = def[k]
	for k in extra:
		opts[k] = extra[k]
	match String(def["type"]):
		"melee_arc":
			var length: float = def.get("range", 2.5)
			var angle: float = def.get("angle", 100.0)
			var flip: bool = extra.get("flip", false)
			if extra.get("overhead", false):
				var g := origin + dir * length * 0.6
				Fx.shockwave(g, length * 0.75, color, 0.3)
				Fx.ground_crack(g, length * 0.6, color, 0.7)
				Fx.sparks(g + Vector3(0, 0.2, 0), color, 14, 8.0)
				Fx.smoke(g, 4, 0.6, Color(0.45, 0.4, 0.35))
			else:
				Fx.slash(origin, dir, length * 1.05, angle, color, flip)
			if def.has("cd"):
				# Sort de mêlée : onde au sol + éclats
				Fx.shockwave(origin + dir * length * 0.5, length * 0.7, color, 0.35)
				Fx.sparks(origin + dir * length * 0.6 + Vector3(0, 0.3, 0), color, 16, 9.0)
				Fx.shake(0.2)
			if not opts.has("knock"):
				opts["knock"] = 8.0 if def.has("cd") else 4.5
			var hits := Combat.in_cone(caster.team, origin, dir, length, angle)
			for a in hits:
				Combat.hit(caster, a, mult, opts)
			if not hits.is_empty() and caster is Player:
				# Hit-stop à chaque coup qui touche : plus long sur les finisseurs et les sorts.
				var big: bool = def.has("cd") or bool(extra.get("finisher", false))
				Fx.hitstop((0.085 if big else 0.045) + 0.008 * mini(hits.size() - 1, 4))
				Fx.shake(0.16 if big else 0.07)
				Fx.sparks(hits[0].global_position + Vector3(0, 1.0, 0), color, 8 if big else 5, 7.0)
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
			z.strikes = int(def.get("strikes", 0))
			z.strike_mult = float(def.get("strike_dmg", 0.0)) * bonus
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
				z.pull = def.get("pull", 0.0)
				z.end_blast = def.get("end_blast", 0.0) * bonus
				if def.has("knockup"):
					z.end_opts = {"knockup": def["knockup"]}
				_add_world(z, Vector3(origin.x, 0, origin.z))
			elif def.get("style", "") == "ice":
				_frost_nova(caster, def, mult, opts, color)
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
			if def.has("radius"):
				var r: float = def["radius"]
				for i in 3:
					var tm := caster.get_tree().create_timer(0.12 * i, false)
					tm.timeout.connect(func(): Fx.shockwave(origin, r * (0.6 + 0.25 * i), color, 0.45))
				Fx.pillar(origin, color, 1.0, 6.0, 0.4)
				Fx.explosion(origin, 2.2, color, 0.8)
				Fx.ground_crack(origin, r * 0.9, color, 1.2)
				for a in Combat.in_radius(caster.team, origin, r):
					Combat.hit(caster, a, mult, opts)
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
			Fx.pillar(origin, color, 1.3, 12.0, 0.6)
			if def.has("radius"):
				Fx.shockwave(origin, def["radius"], color, 0.5)
				for a in Combat.in_radius(caster.team, origin, def["radius"]):
					Combat.hit(caster, a, mult, opts)
		"summon":
			var count: int = int(def.get("count", 1))
			for i in count:
				var off := Vector3(cos(TAU * i / count), 0, sin(TAU * i / count)) * 1.8
				Fx.magic_circle(origin + off, 1.4, color, 0.8)
				Fx.flash(origin + off + Vector3(0, 1, 0), color, 3.0, 0.3)
				Fx.pillar(origin + off, color, 0.6, 5.0, 0.45)
				Fx.ground_crack(origin + off, 1.4, color, 1.0)
				Summon.create(caster, def["summon"], float(def.get("duration", 12.0)), origin + off, bonus)
			Fx.smoke(origin, 6, 1.2, Color(0.3, 0.15, 0.25))
			Fx.shake(0.15)
			if def.has("howl"):
				for i in 3:
					var tm := caster.get_tree().create_timer(0.15 * i, false)
					tm.timeout.connect(func(): Fx.shockwave(origin, 5.0 + i * 2.0, color, 0.5))
				caster.add_buff("power", float(def["howl"]), float(def.get("duration", 10.0)))
				_aura(caster, color, float(def.get("duration", 10.0)))
		"trap":
			var z := Zone.new()
			z.team = caster.team
			z.source = caster
			z.radius = def.get("radius", 1.5)
			z.mult = mult
			z.duration = def.get("duration", 20.0)
			z.color = color
			z.is_trap = true
			z.trap_radius = def.get("explode", 0.0)
			z.opts = opts
			var tp := Vector3(point.x, 0, point.z)
			var dummy := Node3D.new()
			var mi := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.25
			tm.outer_radius = 0.35
			mi.mesh = tm
			mi.material_override = Fx.mat(Color(0.7, 0.68, 0.65))
			dummy.add_child(mi)
			Fx.lob(dummy, origin + Vector3(0, 1.2, 0), tp, 2.0, 0.3, func():
				Fx.sparks(tp + Vector3(0, 0.2, 0), Color(0.9, 0.9, 0.9), 8, 4.0)
				_add_world(z, tp))
		"leap":
			_leap(caster, def, dir, point, mult, opts, color)
		"fissure":
			_fissure(caster, def, dir, mult, opts, color)
		"chain":
			_chain(caster, def, dir, mult, opts, color)
		"sky_strike":
			_sky_strike(caster, def, point, mult, opts, color, bonus)
		"wall":
			var z := Zone.new()
			z.team = caster.team
			z.source = caster
			z.shape = "line"
			z.length = def.get("length", 7.0)
			z.width = def.get("width", 1.4)
			z.facing = Vector3(-dir.z, 0, dir.x)
			z.mult = mult
			z.tick = def.get("tick", 0.4)
			z.duration = def.get("duration", 4.0)
			z.color = color
			z.opts = opts
			z.style = "wall"
			_add_world(z, Vector3(point.x, 0, point.z))
			Fx.magic_circle(origin, 1.6, color, 0.5)
			Fx.shake(0.12)
		"beam":
			_beam(caster, def, dir, mult, opts, color)
		"cluster":
			_cluster(caster, def, point, mult, opts, color)
		"vault":
			_vault(caster, def, dir, mult, opts, color)
		"spirit_rush":
			_spirit_rush(caster, def, dir, mult, opts, color)
		"tether":
			var target := Combat.nearest(caster.team, origin + dir * 4.0, float(def.get("range", 10.0)))
			if target == null:
				target = Combat.nearest(caster.team, origin, float(def.get("range", 10.0)))
			if target == null:
				Fx.text(origin, "Aucune cible", Color(0.8, 0.8, 0.8))
				return
			var t := Tether.new()
			t.source = caster
			t.target = target
			t.mult = mult
			t.duration = def.get("duration", 2.5)
			t.max_range = float(def.get("range", 10.0)) * 1.3
			t.color = color
			t.opts = opts
			_add_world(t, Vector3.ZERO)
		"rift":
			var z := Zone.new()
			z.team = caster.team
			z.source = caster
			z.radius = def.get("radius", 4.0)
			z.mult = mult * 0.15
			z.tick = 0.3
			z.duration = def.get("duration", 1.6)
			z.color = color
			z.opts = opts
			z.style = "void"
			z.pull = def.get("pull", 4.0)
			z.end_blast = mult
			z.end_opts = {"stun": def.get("stun", 1.0)}
			_add_world(z, Vector3(point.x, 0, point.z))
			Fx.magic_circle(Vector3(point.x, 0, point.z), z.radius * 1.2, color, z.duration)
		"pet_command":
			var target := Combat.nearest(caster.team, origin + dir * 5.0, def.get("range", 12.0))
			for s in caster.get_tree().get_nodes_in_group("player_pets"):
				if s is Summon and s.owner_actor == caster and s.alive:
					s.command_attack(target, mult, opts)


# ------------------------------------------------------------------ Sorts avancés
## Saut en cloche jusqu'au point visé, impact au sol.
static func _leap(caster: Actor, def: Dictionary, dir: Vector3, point: Vector3, mult: float, opts: Dictionary, color: Color) -> void:
	var origin := caster.global_position
	var to := Vector3(point.x, origin.y, point.z) - origin
	var dist := clampf(to.length(), 0.5, float(def.get("range", 8.0)))
	if to.length() > 0.1:
		dir = to.normalized()
	var dur := 0.42
	Fx.smoke(origin, 6, 0.8, Color(0.4, 0.35, 0.3))
	Fx.shockwave(origin, 2.0, color, 0.3)
	var trail := Fx.particles(Vector3.ZERO, {"one_shot": false, "attach": true, "amount": 30, "life": 0.3, "speed": 0.4,
		"tex": "flame", "color": color, "size": 0.8, "size_min": 0.3, "gravity": Vector3.ZERO, "explosive": 0.0, "radius": 0.4})
	if caster.model:
		caster.model.add_child(trail)
		trail.position = Vector3(0, 1.0, 0)
	caster.jump_arc(3.2, dur)
	var rad: float = def.get("radius", 3.0)
	var cref: WeakRef = weakref(caster)
	var tref: WeakRef = weakref(trail)
	caster.start_dash(dir, dist, dur, true, func():
		var tr: CPUParticles3D = tref.get_ref()
		if tr:
			tr.emitting = false
			tr.get_tree().create_timer(0.4).timeout.connect(tr.queue_free)
		var c: Actor = cref.get_ref()
		if c == null:
			return
		var p := c.global_position
		Fx.explosion(p, rad * 0.75, color, 1.3)
		Fx.ground_crack(p, rad * 1.2, color.lightened(0.1), 1.4)
		Fx.spikes(p, Color(0.32, 0.28, 0.25), 8, rad, 1.3, 0.35)
		Fx.particles(p + Vector3(0, 0.3, 0), {"amount": 24, "life": 0.7, "speed": 8.0, "speed_min": 4.0, "tex": "smoke",
			"additive": false, "color": Color(0.45, 0.4, 0.35), "size": 1.2, "size_min": 0.5, "dir": Vector3.UP, "spread": 80.0,
			"gravity": Vector3(0, -4, 0), "damping": 3.0})
		if Fx.camera:
			Fx.camera.punch_zoom(0.9, 0.2)
		Fx.hitstop(0.1)
		var o := opts.duplicate()
		o.erase("stun")
		for a in Combat.in_radius(c.team, p, rad):
			Combat.hit(c, a, mult, o)
			a.knockup(1.2, float(def.get("stun", 0.8))))


## Fissure : pics de roche qui jaillissent en ligne les uns après les autres.
static func _fissure(caster: Actor, def: Dictionary, dir: Vector3, mult: float, opts: Dictionary, color: Color) -> void:
	var origin := caster.global_position
	var length: float = def.get("range", 9.0)
	var n := int(def.get("count", 8))
	var width: float = def.get("width", 2.4)
	var already: Array = []
	var cref: WeakRef = weakref(caster)
	var team := caster.team
	Fx.slash(origin, dir, 2.5, 90.0, color)
	Fx.shockwave(origin + dir, 2.0, color, 0.3)
	for i in n:
		var p := origin + dir * (1.4 + length * float(i) / n)
		var last := i == n - 1
		var tm := caster.get_tree().create_timer(0.055 * i, false)
		tm.timeout.connect(func():
			var c: Actor = cref.get_ref()
			Fx.spikes(p, Color(0.3, 0.24, 0.2), 7 if not last else 12, width * 0.5, 2.2 if not last else 3.2, 0.6, false)
			Fx.ground_crack(p, width * 0.8, color, 1.0)
			Fx.flash(p + Vector3(0, 0.5, 0), color, 2.2, 0.2)
			Fx.particles(p + Vector3(0, 0.2, 0), {"amount": 10, "life": 0.5, "speed": 6.0, "speed_min": 3.0, "tex": "flame",
				"color": color, "size": 0.6, "dir": Vector3.UP, "spread": 30.0, "gravity": Vector3(0, -6, 0), "radius": 0.5})
			Fx.shake(0.08)
			if last:
				Fx.explosion(p, width * 0.6, color, 0.8)
			for a in Combat.in_radius(team, p, width * 0.55):
				if already.has(a):
					continue
				already.append(a)
				Combat.hit(c, a, mult, opts)
				a.knockup(1.5, float(def.get("stun", 1.0))))


## Projectile rebondissant entre plusieurs ennemis (bouclier, éclair).
static func _chain(caster: Actor, def: Dictionary, dir: Vector3, mult: float, opts: Dictionary, color: Color) -> void:
	var origin := caster.global_position
	var first := Combat.nearest(caster.team, origin + dir * 4.0, float(def.get("range", 10.0)))
	if first == null:
		first = Combat.nearest(caster.team, origin, float(def.get("range", 10.0)))
	var start := origin + Vector3(0, 1.2, 0) + dir * 0.6
	if first == null:
		# Rien à toucher : le sort part tout droit et revient.
		if def.get("style", "") == "lightning":
			Fx.lightning(start, start + dir * 8.0, color)
		else:
			_shield_fly(start, start + dir * 8.0, color, 0.25, Callable())
		return
	var bounces := int(def.get("bounces", 4))
	var hops: Array = [first]
	var cur := first
	for i in bounces - 1:
		var best: Actor = null
		var bd := float(def.get("bounce_range", 6.0))
		for a in Combat.foes_of(caster.team):
			if hops.has(a):
				continue
			var dd := Combat.flat_dist(a.global_position, cur.global_position)
			if dd < bd:
				bd = dd
				best = a
		if best == null:
			break
		hops.append(best)
		cur = best
	var cref: WeakRef = weakref(caster)
	var prev := start
	var step := 0.16 if def.get("style", "") != "lightning" else 0.07
	for i in hops.size():
		var target: Actor = hops[i]
		var from := prev
		var to := target.global_position + Vector3(0, 1.0, 0)
		prev = to
		var m := mult * pow(float(def.get("falloff", 0.85)), i)
		var tref: WeakRef = weakref(target)
		var cb := func():
			var c: Actor = cref.get_ref()
			var t: Actor = tref.get_ref()
			if t == null or not t.alive:
				return
			Combat.hit(c, t, m, opts)
			if def.has("explode"):
				Fx.explosion(t.global_position, float(def["explode"]), color, 0.5)
				for a in Combat.in_radius(c.team if c else Combat.TEAM_PLAYER, t.global_position, float(def["explode"])):
					if a != t:
						Combat.hit(c, a, m * 0.5, opts)
		var tm := caster.get_tree().create_timer(step * i, false)
		if def.get("style", "") == "lightning":
			tm.timeout.connect(func():
				Fx.lightning(from, to, color, 0.25, 0.1)
				cb.call())
		else:
			tm.timeout.connect(func(): _shield_fly(from, to, color, step, cb))


static func _shield_fly(from: Vector3, to: Vector3, color: Color, duration: float, on_hit: Callable) -> void:
	var n := Node3D.new()
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.65
	cm.bottom_radius = 0.65
	cm.height = 0.12
	disc.mesh = cm
	var sm := StandardMaterial3D.new()
	sm.albedo_color = color
	sm.metallic = 0.8
	sm.roughness = 0.25
	sm.emission_enabled = true
	sm.emission = color
	sm.emission_energy_multiplier = 1.2
	disc.material_override = sm
	n.add_child(disc)
	var glow := MeshInstance3D.new()
	glow.mesh = Fx.quad()
	glow.material_override = Fx.mat(color, true, 1.0, "flare", true, BaseMaterial3D.BILLBOARD_ENABLED)
	glow.scale = Vector3.ONE * 2.8
	n.add_child(glow)
	var trail := Fx.particles(Vector3.ZERO, {"one_shot": false, "attach": true, "amount": 24, "life": 0.25, "speed": 0.2,
		"tex": "flare", "color": color, "size": 0.5, "size_min": 0.2, "gravity": Vector3.ZERO, "explosive": 0.0})
	n.add_child(trail)
	if Fx.world == null:
		n.queue_free()
		return
	Fx.world.add_child(n)
	n.global_position = from
	var tw := n.create_tween()
	tw.set_parallel(true)
	tw.tween_property(n, "global_position", to, duration)
	tw.tween_property(disc, "rotation:y", 18.0, duration)
	tw.chain().tween_callback(func():
		Fx.flash(to, color, 2.0, 0.15)
		Fx.sparks(to, color, 10, 7.0)
		if on_hit.is_valid():
			on_hit.call()
		n.queue_free())


## Frappes venues du ciel (marteau, météores, golem) avec télégraphe au sol.
static func _sky_strike(caster: Actor, def: Dictionary, point: Vector3, mult: float, opts: Dictionary, color: Color, bonus: float) -> void:
	var count := int(def.get("count", 1))
	var spread: float = def.get("spread", 0.0)
	var delay: float = def.get("delay", 0.6)
	var interval: float = def.get("interval", 0.2)
	var rad: float = def.get("radius", 2.5)
	var style: String = def.get("style", "meteor")
	var cref: WeakRef = weakref(caster)
	var team := caster.team
	var center := Vector3(point.x, 0, point.z)
	for i in count:
		var p := center
		var r := rad
		var m := mult
		if count > 1:
			if i == count - 1:
				r = rad * 1.5
				m = mult * 2.0
			else:
				var a := randf() * TAU
				p = center + Vector3(cos(a), 0, sin(a)) * spread * sqrt(randf())
		var tm := caster.get_tree().create_timer(interval * i, false)
		tm.timeout.connect(func():
			Fx.telegraph(p, r, color, delay)
			var obj: Node3D
			match style:
				"hammer":
					obj = _hammer_model(color)
				_:
					obj = Fx.fire_orb(color, r / 3.0 + 0.4)
			var from_off := Vector3(3, 18, -3) if style != "hammer" else Vector3(0, 14, 0)
			var on_land := func():
				var c: Actor = cref.get_ref()
				Fx.explosion(p, r * 0.8, color, 1.2 if i == count - 1 else 0.8)
				Fx.ground_crack(p, r * 1.1, color)
				if style == "hammer":
					Fx.pillar(p, color, r * 0.5, 10.0, 0.4)
				Fx.hitstop(0.07 if i == count - 1 else 0.03)
				for a in Combat.in_radius(team, p, r):
					Combat.hit(c, a, m, opts)
					if def.has("stun"):
						a.knockup(1.0, float(def["stun"]))
				if def.has("burn_zone"):
					var z := Zone.new()
					z.team = team
					z.source = c
					z.radius = r * 0.8
					z.mult = m * 0.12
					z.tick = 0.5
					z.duration = float(def["burn_zone"])
					z.color = color
					z.opts = {"fx_color": color}
					z.style = "fire"
					_add_world(z, p)
				if def.has("summon") and c != null and c.alive:
					Summon.create(c, def["summon"], float(def.get("duration", 15.0)), p, bonus)
					Fx.pillar(p, color, 1.5, 12.0, 0.7)
			Fx.falling(p, obj, delay, on_land, from_off))


static func _hammer_model(color: Color) -> Node3D:
	var n := Node3D.new()
	var gold := StandardMaterial3D.new()
	gold.albedo_color = color
	gold.metallic = 0.9
	gold.roughness = 0.25
	gold.emission_enabled = true
	gold.emission = color
	gold.emission_energy_multiplier = 0.9
	var head := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(2.4, 1.3, 1.3)
	head.mesh = hb
	head.material_override = gold
	n.add_child(head)
	var handle := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.16
	cm.bottom_radius = 0.16
	cm.height = 3.5
	handle.mesh = cm
	handle.material_override = gold
	handle.position.y = 2.3
	n.add_child(handle)
	var glow := MeshInstance3D.new()
	glow.mesh = Fx.quad()
	glow.material_override = Fx.mat(color, true, 1.0, "flare", true, BaseMaterial3D.BILLBOARD_ENABLED)
	glow.scale = Vector3.ONE * 5.0
	n.add_child(glow)
	return n


## Rayon chargé : rassemble l'énergie puis tire un trait qui traverse tout.
static func _beam(caster: Actor, def: Dictionary, dir: Vector3, mult: float, opts: Dictionary, color: Color) -> void:
	var charge: float = def.get("charge", 0.25)
	var origin := caster.global_position
	var muzzle := origin + Vector3(0, 1.15, 0) + dir * 0.8
	Fx.particles(muzzle, {"amount": 24, "life": charge, "speed": 0.1, "tex": "spark", "color": color, "size": 0.2,
		"gravity": Vector3.ZERO, "ring": 1.6, "explosive": 0.6})
	Fx.flash(muzzle, color, 1.5, charge)
	var cref: WeakRef = weakref(caster)
	var length: float = def.get("range", 18.0)
	var width: float = def.get("width", 1.4)
	var tm := caster.get_tree().create_timer(charge, false)
	tm.timeout.connect(func():
		var c: Actor = cref.get_ref()
		if c == null or not c.alive:
			return
		var o := c.global_position
		var m := o + Vector3(0, 1.15, 0) + dir * 0.8
		Fx.beam(m, m + dir * length, color, width * 0.55, 0.4)
		Fx.flash(m, Color(1, 1, 1), 3.0, 0.15)
		Fx.shockwave(o + dir, 2.5, color, 0.3)
		for i in 6:
			Fx.sparks(m + dir * length * (i + 0.5) / 6.0, color, 4, 4.0)
		Fx.shake(0.25)
		if Fx.camera:
			Fx.camera.punch_zoom(0.95, 0.12)
		c.knockback(-dir, 6.0)
		var hits := Combat.in_line(c.team, o, dir, length, width)
		for a in hits:
			Combat.hit(c, a, mult, opts)
		if not hits.is_empty():
			Fx.hitstop(0.08))


## Bombe lancée en cloche qui se fragmente en sous-munitions.
static func _cluster(caster: Actor, def: Dictionary, point: Vector3, mult: float, opts: Dictionary, color: Color) -> void:
	var origin := caster.global_position
	var target := Vector3(point.x, 0, point.z)
	var cref: WeakRef = weakref(caster)
	var team := caster.team
	var rad: float = def.get("radius", 2.6)
	var subs := int(def.get("count", 6))
	Fx.lob(_bomb(color, 0.35), origin + Vector3(0, 1.3, 0), target, 3.5, 0.45, func():
		var c: Actor = cref.get_ref()
		Fx.explosion(target, rad * 0.8, color, 1.1)
		Fx.hitstop(0.05)
		for a in Combat.in_radius(team, target, rad):
			Combat.hit(c, a, mult, opts)
		for i in subs:
			var ang := TAU * i / subs + randf_range(-0.3, 0.3)
			var p2 := target + Vector3(cos(ang), 0, sin(ang)) * randf_range(2.2, 3.6)
			Fx.lob(_bomb(color, 0.18), target + Vector3(0, 0.5, 0), p2, 2.0, 0.35 + randf() * 0.15, func():
				var c2: Actor = cref.get_ref()
				Fx.explosion(p2, 1.2, color, 0.5)
				for a in Combat.in_radius(team, p2, 1.5):
					Combat.hit(c2, a, mult * 0.45, opts)))


static func _bomb(color: Color, size: float) -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = size
	sm.height = size * 2.0
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.15, 0.13, 0.12)
	m.metallic = 0.6
	mi.material_override = m
	n.add_child(mi)
	var fuse := Fx.particles(Vector3.ZERO, {"one_shot": false, "attach": true, "amount": 12, "life": 0.3, "speed": 1.5,
		"tex": "spark", "color": color, "size": 0.15, "gravity": Vector3.ZERO, "explosive": 0.0})
	fuse.position.y = size
	n.add_child(fuse)
	return n


## Bond arrière + rafale de carreaux à l'atterrissage + chausse-trapes au départ.
static func _vault(caster: Actor, def: Dictionary, dir: Vector3, mult: float, opts: Dictionary, color: Color) -> void:
	var origin := caster.global_position
	Fx.smoke(origin, 6, 0.8, Color(0.5, 0.45, 0.4))
	var z := Zone.new()
	z.team = caster.team
	z.source = caster
	z.radius = 2.2
	z.mult = 0.0
	z.tick = 0.3
	z.duration = 3.0
	z.color = Color(0.7, 0.7, 0.65)
	z.opts = {"slow": 0.5, "slow_time": 0.6, "fx_color": color}
	z.style = "arrows_ground"
	_add_world(z, Vector3(origin.x, 0, origin.z))
	Fx.spikes(origin, Color(0.55, 0.52, 0.5), 10, 1.8, 0.4, 2.6)
	caster.jump_arc(1.6, 0.32)
	var cref: WeakRef = weakref(caster)
	caster.start_dash(-dir, float(def.get("range", 6.0)), 0.32, true, func():
		var c: Actor = cref.get_ref()
		if c == null:
			return
		c.face_dir(dir)
		var bolt := GameData.skill("bolt_shot").duplicate()
		bolt["color"] = color
		for i in int(def.get("shots", 3)):
			var d := dir.rotated(Vector3.UP, deg_to_rad((i - 1) * 9.0))
			Projectile.spawn(c, c.global_position + d * 0.6, d, mult, bolt, opts)
		Fx.flash(c.global_position + Vector3(0, 1.2, 0) + dir, color, 2.0, 0.15)
		Fx.shake(0.12))


## Loup spectral qui charge en ligne droite et renverse tout sur son passage.
static func _spirit_rush(caster: Actor, def: Dictionary, dir: Vector3, mult: float, opts: Dictionary, color: Color) -> void:
	var origin := caster.global_position
	var length: float = def.get("range", 12.0)
	var width: float = def.get("width", 2.2)
	var wolf := ModelUtil.make_wolf(color)
	wolf.scale = Vector3.ONE * 1.8
	var trail := Fx.particles(Vector3.ZERO, {"one_shot": false, "attach": true, "amount": 40, "life": 0.45, "speed": 0.5,
		"tex": "soft", "color": color, "size": 1.0, "size_min": 0.4, "gravity": Vector3(0, 1, 0), "explosive": 0.0, "radius": 0.5})
	trail.position.y = 0.6
	wolf.add_child(trail)
	if Fx.world == null:
		wolf.queue_free()
		return
	Fx.world.add_child(wolf)
	wolf.global_position = origin + dir * 0.5
	wolf.rotation.y = atan2(dir.x, dir.z)
	Fx.flash(origin + Vector3(0, 1, 0), color, 3.0, 0.25)
	Fx.shockwave(origin, 2.5, color, 0.35)
	var already: Array = []
	var cref: WeakRef = weakref(caster)
	var team := caster.team
	var tw := wolf.create_tween()
	tw.tween_method(func(t: float):
		if not is_instance_valid(wolf):
			return
		var p := origin + dir * (0.5 + length * t)
		wolf.global_position = p + Vector3(0, absf(sin(t * 18.0)) * 0.35, 0)
		for a in Combat.in_radius(team, p, width * 0.5):
			if already.has(a):
				continue
			already.append(a)
			var c: Actor = cref.get_ref()
			Combat.hit(c, a, mult, opts)
			a.knockup(1.3, float(def.get("stun", 1.0)))
			Fx.flash(a.global_position + Vector3(0, 1, 0), color, 2.0, 0.15), 0.0, 1.0, 0.5)
	tw.tween_callback(func():
		Fx.burst(wolf.global_position + Vector3(0, 0.8, 0), 1.2, color)
		Fx.smoke(wolf.global_position, 5, 0.8, color.darkened(0.5))
		wolf.queue_free())
	# Le compagnon suit l'ordre.
	var target := Combat.nearest(caster.team, origin + dir * 6.0, length)
	for s in caster.get_tree().get_nodes_in_group("player_pets"):
		if s is Summon and s.owner_actor == caster and s.alive and target:
			s.command_attack(target, mult * 0.5, opts)


## Nova de givre : anneau de glace, cristaux, gel.
static func _frost_nova(caster: Actor, def: Dictionary, mult: float, opts: Dictionary, color: Color) -> void:
	var origin := caster.global_position
	var r: float = def.get("radius", 5.0)
	Fx.flash(origin + Vector3(0, 1, 0), Color(0.85, 0.95, 1.0), r * 1.2, 0.3)
	Fx.shockwave(origin, r, color, 0.5)
	Fx.shockwave(origin, r * 0.6, Color(1, 1, 1), 0.35)
	for i in 10:
		var a := TAU * i / 10.0
		var p := origin + Vector3(cos(a), 0, sin(a)) * r * 0.7
		var tm := caster.get_tree().create_timer(0.03 * (i % 3), false)
		tm.timeout.connect(func(): Fx.spikes(p, Color(0.6, 0.85, 1.0), 3, 0.5, 1.4, 1.0, true))
	Fx.particles(origin + Vector3(0, 0.6, 0), {"amount": 50, "life": 0.7, "speed": r * 2.8, "speed_min": r * 1.5,
		"tex": "spark", "color": color, "size": 0.25, "gravity": Vector3(0, -2, 0), "dir": Vector3(1, 0, 0), "spread": 180.0,
		"damping": 3.0})
	Fx.light_flash(origin, color, 5.0, r * 2.5, 0.5)
	Fx.shake(0.2)
	for a in Combat.in_radius(caster.team, origin, r):
		Combat.hit(caster, a, mult, opts)
		if def.has("freeze"):
			a.apply_stun(float(def["freeze"]))
			a.hit_flash(Color(0.6, 0.9, 1.0), 0.9)
			Fx.spikes(a.global_position, Color(0.7, 0.9, 1.0), 4, 0.4, 1.8, float(def["freeze"]), true)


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
