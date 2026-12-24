class_name Enemy
extends Actor
## Ennemi squelette avec une IA simple : repère, poursuit, attaque.

var kind := ""
var kdef: Dictionary
var level := 1
var xp_value := 10
var attack_range := 1.8
var interval := 1.5
var ranged := false
var aggro := false
var dummy := false
var _attack_cd := 0.0
var _target: Actor
var _think := 0.0
var _attack_serial := 0
var _poise := 0.0               # élites : encaissent un peu avant de tituber
var home := Vector3.INF         # monde ouvert : camp d'origine
var leash := 0.0                # distance max au camp avant de rentrer
var _returning := false


func setup(p_kind: String, p_level: int, difficulty: int, elite := false) -> void:
	kind = p_kind
	kdef = GameData.ENEMIES[p_kind]
	level = p_level
	is_elite = elite
	is_boss = kdef.get("boss", false)
	var diff: Dictionary = GameData.DIFFICULTIES[clampi(difficulty, 0, GameData.DIFFICULTIES.size() - 1)]
	var hp_scale := (1.0 + 0.18 * (level - 1)) * float(diff["hp"])
	var dmg_scale := (1.0 + 0.12 * (level - 1)) * float(diff["dmg"])
	max_hp = float(kdef["hp"]) * hp_scale * (3.0 if elite else 1.0)
	hp = max_hp
	power = float(kdef["dmg"]) * dmg_scale * (1.5 if elite else 1.0)
	armor = 5.0 + level * 1.5
	crit = 5.0
	move_speed = float(kdef["speed"]) * (1.15 if elite else 1.0)
	attack_range = kdef["range"]
	interval = kdef["interval"]
	ranged = kdef.get("ranged", false)
	xp_value = int(kdef["xp"] * (1.0 + 0.1 * (level - 1)) * (3.0 if elite else 1.0))
	display_name = ("Élite " if elite else "") + String(kdef["name"])


func _ready() -> void:
	team = Combat.TEAM_ENEMY
	add_to_group("enemy_team")
	collision_layer = 4
	collision_mask = 1 | 2 | 4 | 8
	var sc: float = kdef.get("scale", 1.0) * (1.25 if is_elite else 1.0)
	setup_body(0.45 * sc, 1.8 * sc)
	idle_anim = "Idle"
	run_anim = "Running_A" if move_speed > 4.0 else "Walking_D_Skeletons"
	var m := ModelUtil.instance(GameData.SKELETON_DIR + kdef["model"])
	if m:
		if kdef.has("tint"):
			ModelUtil.tint(m, kdef["tint"])
		if kdef.has("weapon"):
			ModelUtil.attach(m, ModelUtil.RIGHT_HAND, GameData.SKELETON_DIR + kdef["weapon"])
		if kdef.has("offhand"):
			ModelUtil.attach(m, ModelUtil.LEFT_HAND, GameData.SKELETON_DIR + kdef["offhand"])
	anim_set = _pick_anim_set()
	set_model(m, sc)
	if anim_set != "":
		run_anim = clip("run" if move_speed > 4.0 else "walk", run_anim)
	if is_elite:
		var aura := Fx.disc(0.9 * sc, Color(1.0, 0.45, 0.1), 0.45)
		aura.position = Vector3(0, 0.06, 0)
		add_child(aura)
		var fire := Fx.particles(Vector3.ZERO, {"one_shot": false, "attach": true, "amount": 18, "life": 0.7,
			"speed": 1.2, "tex": "flame", "color": Color(1.0, 0.45, 0.1), "size": 0.6, "size_min": 0.25,
			"gravity": Vector3(0, 2.5, 0), "explosive": 0.0, "ring": 0.6 * sc, "spread": 15.0})
		add_child(fire)
	if is_boss:
		heavy = true
	if not is_boss:
		add_hp_bar(1.0 * sc, 2.3 * sc, Color(1.0, 0.6, 0.1) if is_elite else Color(0.9, 0.15, 0.15))
	if dummy:
		targetable = true
		run_anim = idle_anim


## Famille d'animations : « anims » dans GameData.ENEMIES, sinon déduite de l'arme.
func _pick_anim_set() -> String:
	if kdef.has("anims"):
		return kdef["anims"]
	var w: String = kdef.get("weapon", "")
	if is_boss:
		return "boss_witch" if w.contains("Staff") else ("boss_swift" if w.contains("Blade") else "boss")
	if w.contains("Staff") or (w == "" and ranged):
		return "staff"
	if w.contains("Axe"):
		return "axe"
	return "rogue" if String(kdef.get("model", "")).contains("Rogue") else "blade"


func _physics_process(delta: float) -> void:
	tick_status(delta)
	if not alive:
		apply_movement(Vector3.ZERO, delta)
		return
	if dummy:
		if hp < max_hp * 0.2:
			heal(max_hp)
		apply_movement(Vector3.ZERO, delta)
		update_locomotion_anim(false)
		return
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_think -= delta
	if _think <= 0.0 and not _returning:
		_think = 0.25
		_acquire_target()
	var desired := Vector3.ZERO
	if home != Vector3.INF and leash > 0.0:
		var hd := Combat.flat_dist(global_position, home)
		if not _returning and hd > leash:
			# Trop loin du camp : abandonne et rentre en se soignant (façon MMO).
			_returning = true
			aggro = false
			_target = null
		if _returning:
			if hd < 2.5:
				_returning = false
				heal(max_hp)
			else:
				var to_home := home - global_position
				to_home.y = 0
				face_dir(to_home)
				apply_movement(to_home.normalized() * move_speed * 1.3 if can_move() else Vector3.ZERO, delta)
				update_locomotion_anim(true)
				return
	if _target and is_instance_valid(_target) and _target.alive and can_act():
		desired = ai_move(delta)
	apply_movement(desired if can_move() else Vector3.ZERO, delta)
	update_locomotion_anim(Vector2(velocity.x, velocity.z).length() > 0.4)


func _acquire_target() -> void:
	var rng := 22.0 if aggro else 11.0
	var t := Combat.nearest(team, global_position, rng, not aggro)
	if t == null and aggro:
		t = Combat.nearest(team, global_position, rng, false)
	if t and Region.is_safe(t.global_position):
		t = null   # les avant-postes sont des zones sûres
		aggro = false
	if t and not aggro:
		aggro = true
		# Alerte les alliés proches.
		for e in Combat.allies_of(team):
			if e is Enemy and Combat.flat_dist(e.global_position, global_position) < 9.0:
				e.aggro = true
	_target = t


## Renvoie la vitesse désirée ; déclenche les attaques.
func ai_move(_delta: float) -> Vector3:
	var to := _target.global_position - global_position
	to.y = 0
	var d := to.length() - _target.body_radius
	if action_lock <= 0.0:
		face_dir(to)
	if action_lock > 0.0:
		return Vector3.ZERO
	if ranged:
		if d > attack_range * 0.85 or not Combat.has_los(global_position, _target.global_position):
			return to.normalized() * move_speed * speed_mult()
		if d < 3.5:
			return -to.normalized() * move_speed * 0.6 * speed_mult()
		if _attack_cd <= 0.0:
			_start_attack()
		return Vector3.ZERO
	if d > attack_range * 0.85:
		return to.normalized() * move_speed * speed_mult()
	if _attack_cd <= 0.0:
		_start_attack()
	return Vector3.ZERO


func _start_attack() -> void:
	_attack_cd = interval * randf_range(0.9, 1.2)
	var tref: WeakRef = weakref(_target)
	_attack_serial += 1
	var serial := _attack_serial
	var windup := 0.5 if ranged else 0.48
	var atk := "atk1" if randf() < 0.6 else "atk2"
	if clip(atk) != "":
		var strike := maxf(0.05, float(clip_meta(atk, "strike", windup)))
		play_action(atk, float(clip_meta(atk, "lock", 0.75)) * windup / strike, strike / windup, 0.1, kdef.get("color", Color(1.0, 0.45, 0.25)))
	elif ranged:
		play_anim("Spellcast_Shoot", 0.1, 1.0, 0.75)
	else:
		play_anim("1H_Melee_Attack_Chop", 0.1, 1.1, 0.75)
	# Annonce lisible de l'attaque : éclat rouge + lueur, pour pouvoir esquiver.
	hit_flash(Color(1.0, 0.25, 0.05), 0.45)
	Fx.flash(global_position + forward() * 0.5 + Vector3(0, 1.6 * model_scale, 0), Color(1.0, 0.3, 0.1), 0.9, windup * 0.6)
	var t := get_tree().create_timer(windup, false)
	t.timeout.connect(func():
		var target: Actor = tref.get_ref()
		if serial != _attack_serial:
			return  # attaque interrompue (l'ennemi a titubé)
		if not alive or not can_act() or target == null or not target.alive:
			return
		if ranged:
			var to := target.global_position - global_position
			Projectile.spawn(self, global_position, to, 1.0, {"speed": 13.0, "range": attack_range + 4.0,
				"color": kdef.get("color", Color(0.4, 1.0, 0.6)), "size": 0.25})
		else:
			Fx.slash(global_position, forward(), attack_range, 90.0, Color(0.85, 0.85, 1.0), randf() < 0.5)
			if Combat.flat_dist(target.global_position, global_position) <= attack_range + target.body_radius + 0.6:
				Combat.hit(self, target, 1.0, {"fx_color": Color(1, 0.3, 0.2)}))


func on_damaged(_amount: float, source: Actor) -> void:
	if _returning:
		return
	if not aggro:
		aggro = true
		if source:
			_target = source
	if is_boss or dummy:
		if dummy and play_action(hit_clip(source), 0.2, 1.0, 0.02):
			return
		if dummy and anim:
			current_anim = ""
			play_anim("Hit_A", 0.03, 1.6, 0.2)
		return
	# Titube : interrompt l'attaque en cours (les élites ont un peu de « poise »).
	if is_elite:
		_poise += _amount
		if _poise < max_hp * 0.12:
			return
		_poise = 0.0
	_attack_serial += 1
	_attack_cd = maxf(_attack_cd, 0.35)
	if _airborne:
		return
	if trail:
		trail.stop()
	if play_action(hit_clip(source), 0.22, 1.0, 0.02):
		return
	if anim:
		current_anim = ""
		play_anim("Hit_A" if randf() < 0.5 or not anim.has_animation("Hit_B") else "Hit_B", 0.03, 1.7, 0.22)
	else:
		action_lock = 0.22


func die(killer: Actor) -> void:
	if not alive:
		return
	super.die(killer)
	if dummy:
		return
	# Éjection du corps dans le sens du coup + petit gel sur le coup fatal.
	if killer and is_instance_valid(killer) and not heavy:
		var away := global_position - killer.global_position
		away.y = 0
		if away.length() > 0.01:
			knock_velocity = away.normalized() * maxf(knock_velocity.length(), 11.0)
		if killer is Player:
			Fx.hitstop(0.05)
	if is_boss:
		Fx.hitstop(0.7, 0.2)
	Fx.flash(global_position + Vector3(0, 1.0, 0), Color(0.6, 1.0, 0.8), 2.5, 0.3, "soft")
	Fx.embers(global_position + Vector3(0, 0.8, 0), Color(0.4, 1.0, 0.7), 12, 0.5)
	if is_elite or is_boss:
		Fx.explosion(global_position, 2.0 if is_elite else 4.0, Color(1.0, 0.5, 0.15), 1.2)
	var tw := create_tween()
	tw.tween_interval(1.7 if is_boss and anim_set != "" else 0.9)
	tw.tween_callback(func():
		Fx.bones_burst(global_position, model_scale)
		if model:
			model.visible = false)
	tw.tween_interval(0.3)
	tw.tween_callback(queue_free)
