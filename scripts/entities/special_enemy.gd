class_name SpecialEnemy
extends Enemy
## Ennemis à comportement propre : brute (écrase le sol), braise-mort (explose), chaman (relève et soigne),
## spectre (se téléporte), chevalier du Voile (charge), archer et balise protectrice des boss.

const RAISE_CD := 8.0
const RAISE_MAX := 3
const BLINK_CD := 5.0
const CHARGE_CD := 6.0
const FUSE := 0.8

var _special_cd := 3.0
var _raised: Array = []
var _fusing := false


## Crée le bon type d'ennemi pour ce genre (ennemi de base si aucun comportement particulier).
static func make(p_kind: String) -> Enemy:
	return SpecialEnemy.new() if GameData.ENEMIES[p_kind].has("behavior") else Enemy.new()


func behavior() -> String:
	return kdef["behavior"]


func _ready() -> void:
	super._ready()
	_special_cd = randf_range(1.5, 4.0)
	match behavior():
		"ward":
			heavy = true
		"explode":
			var fire := Fx.fire_emitter(self, Color(1.0, 0.4, 0.1), 14, 0.5, 1.8, 0.25)
			fire.position = Vector3(0, 1.0, 0)
		"blink":
			var mist := Fx.particles(Vector3.ZERO, {"one_shot": false, "attach": true, "amount": 10, "life": 0.9, "speed": 0.5,
				"tex": "soft", "color": kdef["color"], "size": 0.6, "size_min": 0.3, "gravity": Vector3(0, 0.8, 0),
				"explosive": 0.0, "ring": 0.4})
			mist.position = Vector3(0, 0.4, 0)
			add_child(mist)


func _make_model() -> Node3D:
	if behavior() != "ward":
		return super._make_model()
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.9, 2.4, 0.9)
	mi.mesh = pm
	mi.material_override = Fx.mat(kdef["color"], true, 0.9)
	mi.position.y = 1.5
	root.add_child(mi)
	return root


func ai_move(delta: float) -> Vector3:
	if behavior() == "ward":
		return Vector3.ZERO
	_special_cd -= delta
	if action_lock > 0.0:
		return Vector3.ZERO
	var d := Combat.flat_dist(global_position, _target.global_position)
	match behavior():
		"shaman":
			if _special_cd <= 0.0:
				_special_cd = RAISE_CD
				_raise()
				return Vector3.ZERO
		"blink":
			if _special_cd <= 0.0 and d > 3.0:
				_special_cd = BLINK_CD
				_blink()
				return Vector3.ZERO
		"charge":
			if _special_cd <= 0.0 and d > 3.5 and d < 9.0:
				_special_cd = CHARGE_CD
				_charge()
				return Vector3.ZERO
	return super.ai_move(delta)


func _start_attack() -> void:
	match behavior():
		"slam":
			_attack_cd = interval
			var c := global_position + forward() * 1.8
			Fx.telegraph(Vector3(c.x, 0, c.z), 2.5, Color(1, 0.3, 0.1), 0.8)
			play_anim("2H_Melee_Attack_Chop", 0.1, 0.9, 1.2)
			_attack_serial += 1
			var serial := _attack_serial
			get_tree().create_timer(0.8, false).timeout.connect(func():
				if serial == _attack_serial and alive and can_act():
					_blast(c, 2.5, 1.0, {"slow": 0.3, "slow_time": 1.0}))
		"explode":
			_light_fuse()
		"archer":
			_attack_cd = interval * randf_range(0.9, 1.2)
			play_anim("2H_Ranged_Shoot", 0.1, 0.9, 0.8)
			hit_flash(Color(1.0, 0.25, 0.05), 0.45)
			_attack_serial += 1
			var serial := _attack_serial
			var tref: WeakRef = weakref(_target)
			get_tree().create_timer(0.55, false).timeout.connect(func():
				var t: Actor = tref.get_ref()
				if serial != _attack_serial or not alive or not can_act() or t == null:
					return
				Projectile.spawn(self, global_position, t.global_position - global_position, 1.0,
					{"speed": 18.0, "range": attack_range + 5.0, "color": kdef["color"], "size": 0.14}))
		_:
			super._start_attack()


## Explosion au sol commune aux attaques annoncées.
func _blast(center: Vector3, radius: float, mult: float, opts := {}) -> void:
	Fx.explosion(Vector3(center.x, 0, center.z), radius * 0.6, kdef.get("color", Color(1, 0.4, 0.15)), 0.9)
	for a in Combat.in_radius(team, center, radius):
		Combat.hit(self, a, mult, opts)
		a.knockback(a.global_position - center, 7.0)


func _light_fuse() -> void:
	if _fusing:
		return
	_fusing = true
	_attack_cd = 99.0
	play_anim("Cheer", 0.1, 1.4, FUSE + 0.5)
	Fx.telegraph(Vector3(global_position.x, 0, global_position.z), 2.8, Color(1, 0.35, 0.05), FUSE)
	hit_flash(Color(1, 0.5, 0.1), 0.9)
	var pos := global_position
	get_tree().create_timer(FUSE, false).timeout.connect(func():
		if not alive:
			return   # tué à temps : pas d'explosion
		_blast(pos, 2.8, 1.8, {"burn": 0.3})
		die(null))


func _raise() -> void:
	_raised = _raised.filter(func(e): return is_instance_valid(e) and e.alive)
	play_anim("Spellcast_Raise", 0.1, 1.0, 1.0)
	Fx.magic_circle(global_position, 2.2, kdef["color"], 0.9)
	for a in Combat.allies_of(team):
		if a != self and not a.is_boss and Combat.flat_dist(a.global_position, global_position) < 8.0:
			a.heal(a.max_hp * 0.15)
			Fx.ring(a.global_position, 1.0, kdef["color"], 0.4)
	if _raised.size() >= RAISE_MAX or not get_parent().has_method("spawn_enemy"):
		return
	var e: Enemy = get_parent().spawn_enemy("minion", global_position + Vector3(randf_range(-2, 2), 0.2, randf_range(1.0, 2.0)), false)
	e.level = level
	e.aggro = true
	e.xp_value = 1   # pas d'XP infinie en laissant vivre le chaman
	_raised.append(e)


func _blink() -> void:
	var t := _target
	Fx.smoke(global_position + Vector3(0, 0.8, 0), 5, 0.6, kdef["color"])
	var side := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	var dest := t.global_position + side * 2.0
	if Combat.has_los(t.global_position, dest):
		global_position = Vector3(dest.x, global_position.y, dest.z)
	Fx.flash(global_position + Vector3(0, 1.0, 0), kdef["color"], 1.8, 0.25)
	face_dir(t.global_position - global_position)
	_attack_cd = 0.25


func _charge() -> void:
	var dir := _target.global_position - global_position
	dir.y = 0
	dir = dir.normalized()
	StoryBoss.line_telegraph(global_position, dir, 8.0, 1.6, Color(1, 0.3, 0.1), 0.7)
	face_dir(dir)
	play_anim("Blocking", 0.1, 1.0, 1.2)
	_attack_serial += 1
	var serial := _attack_serial
	get_tree().create_timer(0.7, false).timeout.connect(func():
		if serial != _attack_serial or not alive or not can_act():
			return
		var from := global_position
		play_anim("1H_Melee_Attack_Stab", 0.05, 1.3, 0.5)
		start_dash(dir, 7.0, 0.28)
		for a in Combat.in_line(team, from, dir, 8.0, 1.6):
			Combat.hit(self, a, 1.4, {"stun": 0.4})
			a.knockback(dir, 9.0))


func on_damaged(amount: float, source: Actor) -> void:
	if behavior() == "ward" or _fusing:
		aggro = true
		return
	super.on_damaged(amount, source)
