class_name StoryBoss
extends Boss
## Boss de la campagne, décrits par des données (GameData.ENEMIES) :
##  patterns : [{id, cd, phase, ...réglages}]  attaques annoncées, disponibles à partir d'une phase
##  phases   : fractions de PV où le boss change de phase (accélère, parle, déclenche on_phase)
##  barks    : une réplique par changement de phase
##  caster   : reste à distance et tire au lieu de frapper

const GAP_MIN := 1.1           # pause entre deux attaques spéciales : laisse une fenêtre pour frapper
const GAP_MAX := 1.9
const CASTER_DIST := 6.5

var phase := 0
var wards: Array = []
var _cds := {}
var _gap := 1.5
var _started := false
var _shield: MeshInstance3D     # bulle visible tant que les balises protègent le boss


func _ready() -> void:
	super._ready()
	for p in kdef["patterns"]:
		_cds[p["id"]] = float(p["cd"]) * randf_range(0.3, 0.6)
	if kdef.has("flames"):
		var c: Color = kdef["flames"]
		var fire := Fx.particles(Vector3.ZERO, {"one_shot": false, "attach": true, "amount": 40, "life": 0.9, "speed": 1.6,
			"tex": "flame", "color": c, "size": 0.7 * model_scale, "size_min": 0.3 * model_scale, "gravity": Vector3(0, 3, 0),
			"explosive": 0.0, "ring": 0.45 * model_scale, "spread": 15.0})
		fire.position = Vector3(0, 0.6 * model_scale, 0)
		add_child(fire)
		var l := OmniLight3D.new()
		l.light_color = c
		l.light_energy = 2.5
		l.omni_range = 10.0
		l.position = Vector3(0, 1.5 * model_scale, 0)
		add_child(l)


func col() -> Color:
	return kdef.get("color", Color(1, 0.3, 0.15))


# ------------------------------------------------------------------ Balises protectrices
func _warded() -> bool:
	for w in wards:
		if is_instance_valid(w) and w.alive:
			return true
	return false


## Protégé : la visée automatique ignore le boss et va vers les balises.
func _update_shield() -> void:
	var on := _warded()
	targetable = not on
	if on and _shield == null:
		_shield = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.1 * model_scale
		sm.height = 2.4 * model_scale
		_shield.mesh = sm
		_shield.material_override = Fx.mat(Color(0.5, 0.85, 1.0), true, 0.22)
		_shield.position.y = 0.95 * model_scale
		add_child(_shield)
	elif not on and _shield != null:
		_shield.queue_free()
		_shield = null
		Fx.explosion(global_position, 2.5, Color(0.5, 0.85, 1.0), 1.0)
		Events.notify("%s n'est plus protégé !" % display_name, Color(0.6, 0.85, 1.0))


func take_damage(amount: float, source: Actor, is_crit := false) -> float:
	return 0.0 if alive and _warded() else super.take_damage(amount, source, is_crit)


func die(killer: Actor) -> void:
	if not alive:
		return
	# Les serviteurs tombent avec leur maître.
	for a in Combat.allies_of(team):
		if a != self and a is Enemy and a.has_meta("boss_add"):
			a.die(null)
	super.die(killer)


# ------------------------------------------------------------------ Décisions
func _physics_process(delta: float) -> void:
	if _started and alive:
		_update_shield()
	super._physics_process(delta)


func ai_move(delta: float) -> Vector3:
	if not _started:
		_started = true
		Events.boss_health.emit(hp, max_hp, display_name)
	_gap -= delta
	for id in _cds:
		_cds[id] -= delta
	if action_lock > 0.0:
		return Vector3.ZERO
	var phases: Array = kdef.get("phases", [])
	if phase < phases.size() and hp / max_hp < float(phases[phase]):
		_enter_phase()
		return Vector3.ZERO
	var to := _target.global_position - global_position
	to.y = 0
	var d := to.length() - _target.body_radius
	face_dir(to)
	if _gap <= 0.0:
		var p := _pick(d)
		if not p.is_empty():
			_cds[p["id"]] = float(p["cd"]) * (0.8 if phase >= 2 else 1.0)
			_gap = randf_range(GAP_MIN, GAP_MAX)
			call("_do_" + String(p["id"]), p)
			return Vector3.ZERO
	if kdef.get("caster", false):
		if _attack_cd <= 0.0:
			_bolt()
			return Vector3.ZERO
		if d > CASTER_DIST + 2.0:
			return to.normalized() * move_speed * speed_mult()
		if d < CASTER_DIST - 2.5:
			return -to.normalized() * move_speed * 0.7 * speed_mult()
		return Vector3.ZERO
	if d > attack_range * 0.8:
		return to.normalized() * move_speed * speed_mult()
	if _attack_cd <= 0.0:
		_strike()
	return Vector3.ZERO


func _pick(d: float) -> Dictionary:
	var ready: Array = []
	for p in kdef["patterns"]:
		if int(p.get("phase", 0)) <= phase and _cds[p["id"]] <= 0.0 and d <= float(p.get("max", 30.0)) and d >= float(p.get("min", 0.0)):
			ready.append(p)
	return ready[randi() % ready.size()] if not ready.is_empty() else {}


func _enter_phase() -> void:
	phase += 1
	move_speed *= 1.12
	interval *= 0.9
	var barks: Array = kdef.get("barks", [])
	if phase <= barks.size():
		Events.notify("%s : « %s »" % [display_name, barks[phase - 1]], col().lightened(0.3))
	play_anim("Taunt" if anim and anim.has_animation("Taunt") else "Cheer", 0.1, 1.0, 1.3)
	Fx.explosion(global_position, 3.0, col(), 1.5)
	Fx.shake(0.4)
	# Repousse le joueur pour marquer la phase.
	for a in Combat.in_radius(team, global_position, 5.0):
		a.knockback(a.global_position - global_position, 12.0)
	var on_phase: Dictionary = kdef.get("on_phase", {})
	if on_phase.has(phase):
		var p: Dictionary = on_phase[phase]
		_later(0.9, func(): call("_do_" + String(p["id"]), p))


## Exécute cb plus tard, seulement si le boss est encore en vie.
func _later(delay: float, cb: Callable) -> void:
	get_tree().create_timer(delay, false).timeout.connect(func():
		if alive:
			cb.call())


func _aim() -> Vector3:
	if _target == null or not is_instance_valid(_target):
		return forward()
	var to := _target.global_position - global_position
	to.y = 0
	return to.normalized() if to.length() > 0.1 else forward()


func _target_pos() -> Vector3:
	var p := _target.global_position if _target != null and is_instance_valid(_target) else global_position
	return Vector3(p.x, 0, p.z)


## Cercle annoncé puis explosion.
func _circle(center: Vector3, radius: float, delay: float, mult: float, opts := {}, quiet := false) -> void:
	center.y = 0
	Fx.telegraph(center, radius, col(), delay)
	_later(delay, func():
		if quiet:
			Fx.burst(center + Vector3(0, 0.2, 0), radius * 0.8, col())
		else:
			Fx.explosion(center, radius * 0.6, col(), 0.7 + mult * 0.3)
		for a in Combat.in_radius(team, center, radius):
			Combat.hit(self, a, mult, opts)
			a.knockback(a.global_position - center, 7.0))


## Bande au sol qui se remplit : annonce une charge ou un rayon.
static func line_telegraph(from: Vector3, dir: Vector3, length: float, width: float, color: Color, duration: float) -> void:
	if Fx.world == null or not is_instance_valid(Fx.world):
		return
	var root := Node3D.new()
	Fx.world.add_child(root)
	root.global_position = Vector3(from.x, 0.08, from.z)
	root.rotation.y = atan2(dir.x, dir.z)
	for layer in [[1.0, 0.25], [0.02, 0.5]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(width, 0.01, length)
		mi.mesh = bm
		mi.material_override = Fx.mat(color, true, layer[1]).duplicate()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(0, 0, length * 0.5)
		root.add_child(mi)
		if layer[0] < 1.0:
			mi.scale.z = layer[0]
			mi.position.z = 0.0
			var tw := mi.create_tween().set_parallel(true)
			tw.tween_property(mi, "scale:z", 1.0, duration)
			tw.tween_property(mi, "position:z", length * 0.5, duration)
	root.create_tween().tween_callback(root.queue_free).set_delay(duration)


# ------------------------------------------------------------------ Attaques de base
func _strike() -> void:
	_attack_cd = interval
	var r := 1.3 * model_scale
	play_anim("2H_Melee_Attack_Chop", 0.1, 1.0, 1.0)
	_circle(global_position + forward() * r * 0.9, r, 0.65, 1.0)


func _bolt() -> void:
	_attack_cd = interval
	play_anim("Spellcast_Shoot", 0.1, 1.0, 0.6)
	_later(0.4, func():
		Projectile.spawn(self, global_position, _aim(), 0.8, {"speed": 13.0, "range": 18.0, "color": col(), "size": 0.32}))


# ------------------------------------------------------------------ Attaques spéciales
## Écrase le sol autour de lui.
func _do_slam(p: Dictionary) -> void:
	play_anim("2H_Melee_Attack_Slice", 0.1, 0.8, 1.4)
	_circle(global_position, float(p.get("radius", 5.5)), 1.1, 1.7, {"stun": 0.5})


## Charge en ligne, une ou plusieurs fois.
func _do_charge(p: Dictionary) -> void:
	var times := int(p.get("times", 1))
	var length := float(p.get("length", 10.0))
	var width := 1.1 * model_scale
	var step := 1.0
	action_lock = step * times + 0.3
	for i in times:
		_later(i * step, func():
			var dir := _aim()
			face_dir(dir)
			line_telegraph(global_position, dir, length, width, col(), 0.6)
			_later(0.6, func():
				var from := global_position
				current_anim = ""
				play_anim("1H_Melee_Attack_Stab", 0.05, 1.3)
				start_dash(dir, length - 1.0, 0.28)
				Fx.smoke(from, 5, 0.8)
				for a in Combat.in_line(team, from, dir, length, width):
					Combat.hit(self, a, 1.4, {"stun": 0.35})
					a.knockback(dir, 10.0)))


## Éventail de projectiles vers le joueur, en salves.
func _do_fan(p: Dictionary) -> void:
	var n := int(p.get("n", 5))
	var volleys := int(p.get("volleys", 2))
	action_lock = 0.5 + volleys * 0.45
	play_anim("Spellcast_Shoot", 0.1, 0.9)
	hit_flash(col(), 0.6)
	for v in volleys:
		_later(0.5 + v * 0.45, func():
			var base := _aim()
			face_dir(base)
			for i in n:
				var a := deg_to_rad((i - (n - 1) * 0.5) * 14.0 + (7.0 if v % 2 == 1 else 0.0))
				Projectile.spawn(self, global_position, base.rotated(Vector3.UP, a), 0.7,
					{"speed": 12.0, "range": 16.0, "color": col(), "size": 0.26}))


## Anneaux de projectiles dans toutes les directions.
func _do_nova(p: Dictionary) -> void:
	var n := int(p.get("n", 14))
	var rings := int(p.get("rings", 2))
	action_lock = 0.8 + rings * 0.5
	play_anim("Spellcast_Raise", 0.1, 0.9)
	Fx.magic_circle(global_position, 3.0, col(), 0.8)
	for v in rings:
		_later(0.8 + v * 0.5, func():
			for i in n:
				var a := TAU * (i + (0.5 if v % 2 == 1 else 0.0)) / n
				Projectile.spawn(self, global_position, Vector3(cos(a), 0, sin(a)), 0.7,
					{"speed": 9.0, "range": 16.0, "color": col(), "size": 0.26}))


## Impacts qui tombent du ciel, dont certains suivent le joueur.
func _do_rain(p: Dictionary) -> void:
	var n := int(p.get("n", 8))
	play_anim("Spellcast_Raise", 0.1, 1.0, 1.0)
	for i in n:
		_later(i * 0.22, func():
			var c := _target_pos()
			if i % 2 == 1:
				c += Vector3(randf_range(-4.5, 4.5), 0, randf_range(-4.5, 4.5))
			Fx.falling(c, Fx.fire_orb(col(), 0.6), 0.95, func(): pass)
			_circle(c, 2.0, 0.95, 1.1))


## Flaques brûlantes ou toxiques qui restent au sol.
func _do_pools(p: Dictionary) -> void:
	var n := int(p.get("n", 3))
	play_anim("Throw", 0.1, 1.0, 0.8)
	for i in n:
		var c := _target_pos()
		if i > 0:
			c += Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
		Fx.telegraph(c, 2.4, col(), 0.9)
		_later(0.9, func():
			var z := Zone.new()
			z.team = team
			z.source = self
			z.radius = 2.4
			z.mult = 0.35
			z.tick = 0.5
			z.duration = 7.0
			z.color = col()
			z.style = "shadow" if p.get("dark", false) else "fire"
			z.opts = {"slow": 0.35, "slow_time": 0.7}
			z.position = c
			Fx.world.add_child(z))


## Lignes de pics qui partent du boss.
func _do_spikes(p: Dictionary) -> void:
	var lines := int(p.get("lines", 3))
	play_anim("2H_Melee_Attack_Chop", 0.1, 0.8, 1.4)
	var base := _aim()
	var full: bool = p.get("cross", false)
	for l in lines:
		var a := TAU * l / lines if full else deg_to_rad((l - (lines - 1) * 0.5) * 26.0)
		var dir := base.rotated(Vector3.UP, a)
		var from := global_position
		line_telegraph(from, dir, 11.0, 1.8, col(), 0.8)
		_later(0.8, func():
			for i in 6:
				Fx.spikes(from + dir * (1.5 + i * 1.7), kdef.get("spike", Color(0.5, 0.47, 0.45)), 4, 0.9, 1.8, 0.4)
			Fx.shake(0.25)
			for t in Combat.in_line(team, from, dir, 11.0, 1.8):
				Combat.hit(self, t, 1.4, {"slow": 0.4, "slow_time": 1.5}))


## Disparaît, réapparaît dans le dos du joueur et frappe.
func _do_blink(p: Dictionary) -> void:
	var times := int(p.get("times", 1))
	action_lock = times * 0.9 + 0.3
	for i in times:
		_later(i * 0.9, func():
			Fx.smoke(global_position + Vector3(0, 1, 0), 8, 1.0, col().darkened(0.4))
			var t := _target_pos()
			var back := -_target.forward() if _target != null and is_instance_valid(_target) else Vector3.BACK
			var dest := t + back * 2.2
			if Combat.has_los(t, dest):
				global_position = Vector3(dest.x, global_position.y, dest.z)
			face_dir(t - global_position)
			Fx.flash(global_position + Vector3(0, 1.2, 0), col(), 2.5, 0.25)
			current_anim = ""
			play_anim("1H_Melee_Attack_Slice_Horizontal", 0.05, 0.9)
			_circle(t, 2.3, 0.5, 1.2, {}, true))


## Tout brûle sauf le cercle autour du boss : il faut venir au contact.
func _do_donut(p: Dictionary) -> void:
	var safe := float(p.get("safe", 3.6))
	var outer := 13.0
	action_lock = 1.9
	play_anim("Spellcast_Raise", 0.1, 0.7)
	var c := Vector3(global_position.x, 0, global_position.z)
	Fx.telegraph(c, outer, col(), 1.5)
	Fx.telegraph(c, safe, Color(0.4, 0.8, 1.0), 1.5)
	Events.notify("Au contact ! L'extérieur va s'embraser.", Color(0.6, 0.85, 1.0))
	_later(1.5, func():
		Fx.shockwave(c, outer, col(), 0.5)
		for i in 14:
			var a := TAU * i / 14.0
			Fx.explosion(c + Vector3(cos(a), 0, sin(a)) * lerpf(safe + 2.0, outer - 2.0, randf()), 1.4, col(), 0.4)
		Fx.shake(0.5)
		for a in Combat.in_radius(team, c, outer):
			if Combat.flat_dist(a.global_position, c) > safe + a.body_radius:
				Combat.hit(self, a, 2.0, {}))


## Vortex qui aspire le joueur puis explose.
func _do_vortex(p: Dictionary) -> void:
	play_anim("Spellcast_Raise", 0.1, 0.9, 0.9)
	var z := Zone.new()
	z.team = team
	z.source = self
	z.radius = 5.0
	z.mult = 0.0
	z.pull = float(p.get("pull", 3.2))
	z.duration = 2.4
	z.end_blast = 1.8
	z.color = col()
	z.style = "void"
	z.position = _target_pos()
	Fx.world.add_child(z)


## Rayons en croix, tournés d'un cran à chaque salve.
func _do_beams(p: Dictionary) -> void:
	var arms := int(p.get("arms", 4))
	var volleys := int(p.get("volleys", 3))
	action_lock = 0.9 * volleys + 0.2
	play_anim("Spellcast_Raise", 0.1, 0.8)
	var from := global_position
	var start := randf() * TAU
	for v in volleys:
		_later(v * 0.9, func():
			for i in arms:
				var dir := Vector3.FORWARD.rotated(Vector3.UP, start + TAU * i / arms + v * PI / arms * 0.9)
				line_telegraph(from, dir, 14.0, 1.7, col(), 0.75)
				_later(0.75, func():
					Fx.beam(from + Vector3(0, 0.8, 0), from + dir * 14.0 + Vector3(0, 0.8, 0), col(), 1.2, 0.3)
					for a in Combat.in_line(team, from, dir, 14.0, 1.7):
						Combat.hit(self, a, 1.3, {"burn": 0.2})))


func _spawn_add(p_kind: String, pos: Vector3) -> Enemy:
	var e := SpecialEnemy.make(p_kind)
	e.setup(p_kind, level, 0, false)
	e.xp_value = 1
	e.position = Vector3(pos.x, 0.5, pos.z)
	e.set_meta("boss_add", true)
	get_parent().add_child(e)
	e.aggro = true
	Fx.ring(e.global_position, 1.2, col(), 0.5)
	return e


## Appelle des serviteurs (limités pour ne pas noyer le combat).
func _do_summon(p: Dictionary) -> void:
	play_anim("Spellcast_Raise", 0.1, 1.0, 1.2)
	var present := 0
	for a in Combat.allies_of(team):
		if a.has_meta("boss_add"):
			present += 1
	var kinds: Array = p["kinds"]
	for i in mini(kinds.size(), 6 - present):
		var a := TAU * i / kinds.size()
		_spawn_add(kinds[i], global_position + Vector3(cos(a), 0, sin(a)) * 3.5)


## Balises : le boss est invulnérable tant qu'elles tiennent.
func _do_wards(p: Dictionary) -> void:
	play_anim("Spellcast_Raise", 0.1, 1.0, 1.2)
	Events.notify("Détruisez les balises qui protègent %s !" % display_name, Color(0.6, 0.85, 1.0))
	var n := int(p.get("n", 3))
	var c := home if home != Vector3.INF else global_position
	wards = []
	for i in n:
		var a := TAU * i / n + 0.5
		wards.append(_spawn_add("ward", c + Vector3(cos(a), 0, sin(a)) * 5.5))


## Tourbillon qui poursuit le joueur.
func _do_whirl(_p: Dictionary) -> void:
	_spin()
