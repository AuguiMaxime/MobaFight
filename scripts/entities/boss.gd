class_name Boss
extends Enemy
## Roi squelette : coups télégraphiés, invocation à 66 %, tourbillon enragé à 33 %.

var _slam_cd := 6.0
var _spin_cd := 4.0
var _summoned := false
var _enraged := false
var _announced := false
var _swing_n := 0


func _ready() -> void:
	super._ready()
	health_changed.connect(func(cur: float, mx: float): Events.boss_health.emit(cur, mx, display_name))


func ai_move(delta: float) -> Vector3:
	if not _announced:
		_announced = true
		Events.boss_health.emit(hp, max_hp, display_name)
		Events.notify("%s se réveille !" % display_name, Color(1, 0.4, 0.3))
	_slam_cd -= delta
	if _enraged:
		_spin_cd -= delta
	if action_lock > 0.0:
		return Vector3.ZERO
	var ratio := hp / max_hp
	if not _summoned and ratio < 0.66:
		_summoned = true
		_summon_minions()
		return Vector3.ZERO
	if not _enraged and ratio < 0.33:
		_enraged = true
		move_speed *= 1.35
		interval *= 0.8
		Events.notify("%s entre en rage !" % display_name, Color(1, 0.3, 0.2))
		if not play_action("roar", 1.2, 1.0, 0.1):
			play_anim("Taunt", 0.1, 1.0, 1.2)
		Fx.explosion(global_position, 3.0, Color(1, 0.25, 0.05), 1.5)
		var fire := Fx.particles(Vector3.ZERO, {"one_shot": false, "attach": true, "amount": 40, "life": 0.8,
			"speed": 1.5, "tex": "flame", "color": Color(1.0, 0.3, 0.05), "size": 1.2, "size_min": 0.5,
			"gravity": Vector3(0, 3, 0), "explosive": 0.0, "ring": 1.4, "spread": 15.0})
		add_child(fire)
		return Vector3.ZERO
	var to := _target.global_position - global_position
	to.y = 0
	var d := to.length() - _target.body_radius
	face_dir(to)
	if _enraged and _spin_cd <= 0.0 and d < 6.0:
		_spin_cd = 10.0
		_spin()
		return Vector3.ZERO
	if _slam_cd <= 0.0 and d < 5.5:
		_slam_cd = 9.0
		_slam()
		return Vector3.ZERO
	if d > attack_range * 0.8:
		return to.normalized() * move_speed * speed_mult()
	if _attack_cd <= 0.0:
		_swing()
	return Vector3.ZERO


func _swing() -> void:
	_attack_cd = interval
	var center := global_position + forward() * 2.2
	var r := 2.6
	Fx.telegraph(Vector3(center.x, 0, center.z), r, Color(1, 0.2, 0.1), 0.7)
	_swing_n += 1
	if not play_action("swing%d" % (_swing_n % 2 + 1), 1.0, 1.0, 0.12, Color(1.0, 0.4, 0.2)):
		play_anim("2H_Melee_Attack_Chop", 0.1, 1.0, 1.0)
	_delayed_hit(0.7, center, r, 1.0, {})


func _slam() -> void:
	var r := 6.0
	Fx.telegraph(Vector3(global_position.x, 0, global_position.z), r, Color(1, 0.1, 0.1), 1.2)
	if not play_action("slam", 1.5, 1.0, 0.12, Color(1.0, 0.3, 0.1)):
		play_anim("2H_Melee_Attack_Slice", 0.1, 0.8, 1.5)
	_delayed_hit(1.2, global_position, r, 1.8, {"stun": 0.6})


func _spin() -> void:
	if not play_action("spin", 3.0, 1.0, 0.1, Color(1.0, 0.3, 0.1)):
		play_anim("2H_Melee_Attack_Spinning", 0.1, 1.0, 3.0)
	var z := Zone.new()
	z.team = team
	z.source = self
	z.radius = 3.6
	z.mult = 0.45
	z.tick = 0.4
	z.duration = 3.0
	z.color = Color(1, 0.2, 0.1)
	z.follow = self
	z.position = Vector3(global_position.x, 0, global_position.z)
	Fx.world.add_child(z)
	# Il avance vers la cible pendant le tourbillon.
	if _target:
		start_dash(_target.global_position - global_position, 4.0, 3.0)


func _summon_minions() -> void:
	if not play_action("summon", 1.5, 1.0, 0.1):
		play_anim("Taunt", 0.1, 1.0, 1.5)
	Events.notify("%s appelle ses serviteurs !" % display_name, Color(1, 0.5, 0.2))
	var dungeon := get_parent()
	for i in 4:
		var off := Vector3(cos(TAU * i / 4.0), 0, sin(TAU * i / 4.0)) * 3.5
		if dungeon and dungeon.has_method("spawn_enemy"):
			var e: Enemy = dungeon.spawn_enemy("minion", global_position + off, false)
			if e:
				e.aggro = true
				Fx.ring(e.global_position, 1.2, Color(0.4, 1.0, 0.5), 0.5)


func _delayed_hit(delay: float, center: Vector3, radius: float, mult: float, opts: Dictionary) -> void:
	var t := get_tree().create_timer(delay, false)
	t.timeout.connect(func():
		if not alive or not can_act():
			return
		Fx.explosion(Vector3(center.x, 0, center.z), radius * 0.6, Color(1, 0.35, 0.1), 0.8 + mult * 0.3)
		for a in Combat.in_radius(team, center, radius):
			Combat.hit(self, a, mult, opts)
			a.knockback(a.global_position - center, 8.0))


func die(killer: Actor) -> void:
	if not alive:
		return
	super.die(killer)
	Events.boss_health.emit(0.0, max_hp, display_name)
	Events.boss_defeated.emit()
