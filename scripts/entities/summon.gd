class_name Summon
extends Actor
## Invocation alliée : loup, diablotin, golem.

var owner_actor: Actor
var kind := ""
var def: Dictionary
var lifetime := -1.0
var attack_range := 1.8
var interval := 1.0
var ranged := false
var _attack_cd := 0.0
var _target: Actor
var _command_mult := 0.0
var _command_opts := {}
var _bob := 0.0
var _is_companion := false


static func create(p_owner: Actor, p_kind: String, duration: float, pos: Vector3, bonus := 1.0) -> Summon:
	if Fx.world == null or not is_instance_valid(p_owner):
		return null
	var s := Summon.new()
	s.owner_actor = p_owner
	s.kind = p_kind
	s.def = GameData.SUMMONS[p_kind]
	var dur_mult := 1.0
	var hp_mult := 1.0
	if p_owner is Player:
		dur_mult = p_owner.summon_duration_mult()
		if dur_mult > 1.0:
			hp_mult = 1.2
		bonus *= p_owner.pet_mult() if p_kind == "wolf" and duration < 0.0 else 1.0
	s.lifetime = duration * dur_mult if duration > 0.0 else -1.0
	s._is_companion = duration < 0.0
	s.max_hp = p_owner.max_hp * float(s.def["hp"]) * hp_mult * bonus
	s.hp = s.max_hp
	s.power = p_owner.get_power() * float(s.def["dmg"]) * bonus
	s.armor = p_owner.armor
	s.crit = p_owner.crit
	s.move_speed = s.def["speed"]
	s.attack_range = s.def["range"]
	s.interval = s.def["interval"]
	s.ranged = s.def.get("ranged", false)
	s.display_name = s.def["name"]
	s.position = pos + Vector3(0, 0.2, 0)
	Fx.world.add_child(s)
	return s


func _ready() -> void:
	team = Combat.TEAM_PLAYER
	add_to_group("player_team")
	collision_layer = 8
	collision_mask = 1 | 4
	var sc: float = def.get("scale", 1.0)
	setup_body(0.4 * sc, 1.2 * sc)
	var m: Node3D
	if def["model"] == "":
		m = ModelUtil.make_wolf(def.get("tint", Color(0.5, 0.5, 0.55)))
		set_model(m, sc)
	else:
		m = ModelUtil.instance(GameData.SKELETON_DIR + def["model"])
		if m:
			ModelUtil.tint(m, def.get("tint", Color(1, 1, 1)))
			if def.has("weapon"):
				ModelUtil.attach(m, ModelUtil.RIGHT_HAND, GameData.SKELETON_DIR + def["weapon"])
		anim_set = "boss" if def.has("weapon") else "blade"
		set_model(m, sc)
	add_hp_bar(0.8 * sc, 1.9 * sc, Color(0.3, 0.9, 0.3))
	if def.has("fx"):
		var c: Color = def["fx"]
		var aura := Fx.particles(Vector3.ZERO, {"one_shot": false, "attach": true, "amount": 14, "life": 0.7,
			"speed": 1.0, "tex": "flame" if kind != "wolf" else "soft", "color": c, "size": 0.45 * sc, "size_min": 0.15,
			"gravity": Vector3(0, 2.0, 0), "explosive": 0.0, "radius": 0.4 * sc, "spread": 20.0})
		add_child(aura)
		aura.position = Vector3(0, 0.6 * sc, 0)
	if kind == "golem":
		heavy = true
		var l := OmniLight3D.new()
		l.light_color = Color(1, 0.45, 0.1)
		l.light_energy = 1.5
		l.omni_range = 5.0
		l.position = Vector3(0, 2, 0)
		add_child(l)


func command_attack(target: Actor, mult: float, opts: Dictionary) -> void:
	if target == null:
		return
	_target = target
	_command_mult = mult
	_command_opts = opts
	var to := target.global_position - global_position
	var dist := maxf(0.5, to.length() - target.body_radius - 0.5)
	face_dir(to)
	var tref: WeakRef = weakref(target)
	start_dash(to, dist, 0.25, false, func():
		var t: Actor = tref.get_ref()
		if t and t.alive and alive:
			Combat.hit(self, t, _command_mult, _command_opts)
			Fx.burst(t.global_position + Vector3(0, 1, 0), 0.8, Color(1, 1, 1), 0.2))


func _physics_process(delta: float) -> void:
	tick_status(delta)
	if not alive:
		apply_movement(Vector3.ZERO, delta)
		return
	if lifetime > 0.0:
		lifetime -= delta
		if lifetime <= 0.0:
			Fx.ring(global_position, 1.2, Color(0.6, 0.6, 0.6), 0.3)
			die(null)
			return
	if not is_instance_valid(owner_actor) or not owner_actor.alive:
		die(null)
		return
	_attack_cd = maxf(0.0, _attack_cd - delta)
	var desired := Vector3.ZERO
	if _target == null or not is_instance_valid(_target) or not _target.alive:
		_target = Combat.nearest(team, global_position, 9.0, true)
	var owner_dist := Combat.flat_dist(global_position, owner_actor.global_position)
	if owner_dist > 14.0:
		_target = null
	if _target and can_act():
		var to := _target.global_position - global_position
		to.y = 0
		var d := to.length() - _target.body_radius
		face_dir(to)
		if d > attack_range * 0.9 and can_move():
			desired = to.normalized() * move_speed * speed_mult()
		elif _attack_cd <= 0.0:
			_attack_cd = interval
			_attack(_target)
	elif owner_dist > 3.0 and can_move():
		var to := owner_actor.global_position - global_position
		to.y = 0
		face_dir(to)
		desired = to.normalized() * move_speed * minf(1.0, owner_dist / 4.0) * 1.2
	apply_movement(desired, delta)
	var moving := Vector2(velocity.x, velocity.z).length() > 0.5
	if anim:
		update_locomotion_anim(moving)
	elif model:
		# Petit rebond pour le loup en blocs.
		_bob += delta * (14.0 if moving else 2.0)
		model.position.y = absf(sin(_bob)) * (0.12 if moving else 0.02)


const STRIKE := 0.2    # délai entre l'élan et l'impact


func _attack(target: Actor) -> void:
	if anim_set == "":
		if model:
			var tw := create_tween()
			tw.tween_property(model, "position:z", 0.4, 0.1)
			tw.tween_property(model, "position:z", 0.0, 0.15)
		_strike(target)
		return
	var c := "swing%d" % randi_range(1, 2) if anim_set == "boss" else "atk1"
	play_action(c, 0.4, float(clip_meta(c, "strike", STRIKE)) / STRIKE, 0.06, def.get("fx", Color(1, 0.8, 0.5)))
	var tref: WeakRef = weakref(target)
	get_tree().create_timer(STRIKE, false).timeout.connect(func():
		var t: Actor = tref.get_ref()
		if alive and can_act() and t and t.alive:
			_strike(t))


func _strike(target: Actor) -> void:
	if ranged:
		var to := target.global_position - global_position
		Projectile.spawn(self, global_position, to, 1.0, {"speed": 16.0, "range": attack_range + 3.0,
			"color": Color(1, 0.4, 0.1), "size": 0.18})
	else:
		Combat.hit(self, target, 1.0, {"fx_color": def.get("fx", Color(1, 0.8, 0.5))})
		Fx.slash(global_position, forward(), attack_range, 100.0, def.get("fx", Color(1, 0.8, 0.5)), randf() < 0.5, 0.7)


func die(killer: Actor) -> void:
	if not alive:
		return
	super.die(killer)
	if _is_companion and is_instance_valid(owner_actor) and owner_actor is Player:
		owner_actor.pet_respawn = 15.0
		Events.notify("Le loup reviendra dans 15 s", Color(0.8, 0.8, 0.8))
	var tw := create_tween()
	tw.tween_interval(1.2)
	tw.tween_callback(queue_free)
