class_name Actor
extends CharacterBody3D
## Base commune : joueur, ennemis, invocations.

signal died(actor: Actor)
signal health_changed(current: float, maximum: float)

const GRAVITY := 20.0

var team := Combat.TEAM_PLAYER
var display_name := ""
var alive := true
var targetable := true
var is_boss := false
var is_elite := false
var body_radius := 0.5

var max_hp := 100.0
var hp := 100.0
var max_mana := 0.0
var mana := 0.0
var mana_regen := 0.0
var power := 10.0
var armor := 0.0
var crit := 5.0
var move_speed := 5.0

# États
var stun_time := 0.0
var root_time := 0.0
var slow_time := 0.0
var slow_amount := 0.0
var invuln_time := 0.0
var action_lock := 0.0
var dots: Array = []    # {dps, time}
var buffs: Array = []   # {stat, mult, time}

# Dash / déplacement forcé
var dash_time := 0.0
var dash_velocity := Vector3.ZERO
var dash_end_cb: Callable

# Visuel
var model: Node3D
var anim: AnimationPlayer
var current_anim := ""
var idle_anim := "Idle"
var run_anim := "Running_A"
var hp_bar_fg: MeshInstance3D
var hp_bar_width := 1.2
var model_scale := 1.0
var _flash_time := 0.0
var _overlay: StandardMaterial3D
var knock_velocity := Vector3.ZERO
var _airborne := false
var heavy := false        # résiste au recul (boss, golem)
var last_attacker: Actor  # pour créditer un écrasement contre un mur
# Animations de combat (assets/anims, voir tools/anim_recipes.gd)
var anim_set := ""        # famille : « warrior », « blade », « boss »...
var upper: UpperBody      # finit un geste du haut du corps pendant la course
var trail: WeaponTrail
var _hard_hit := false    # dernier coup reçu : critique ou très gros
var _action_anim := ""    # geste en cours, rendu à la garde quand il se termine
const KNOCK_DECAY := 28.0
const WALL_SLAM_SPEED := 6.5


func _init() -> void:
	collision_layer = 0
	collision_mask = 1


func setup_body(radius: float, height: float) -> void:
	body_radius = radius
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = maxf(height, radius * 2.0)
	cs.shape = cap
	cs.position = Vector3(0, height * 0.5, 0)
	add_child(cs)


func set_model(m: Node3D, scale_factor := 1.0) -> void:
	model = m
	model_scale = scale_factor
	if m == null:
		return
	m.scale = Vector3.ONE * scale_factor
	add_child(m)
	anim = ModelUtil.find_anim_player(m)
	if anim_set != "":
		if ModelUtil.add_anim_set(anim, anim_set):
			upper = UpperBody.attach(m)
			trail = WeaponTrail.attach(self, m)
			idle_anim = clip("idle", idle_anim)
			run_anim = clip("run", run_anim)
		else:
			anim_set = ""
	play_anim(idle_anim)
	_overlay = StandardMaterial3D.new()
	_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_overlay.albedo_color = Color(1, 1, 1, 0)
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = _overlay


func add_hp_bar(width := 1.2, height_y := 2.4, color := Color(0.9, 0.15, 0.15)) -> void:
	hp_bar_width = width
	var bg := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(width + 0.06, 0.16)
	bg.mesh = q
	var mbg := StandardMaterial3D.new()
	mbg.albedo_color = Color(0, 0, 0, 0.75)
	mbg.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mbg.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mbg.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mbg.no_depth_test = true
	mbg.render_priority = 1
	bg.material_override = mbg
	bg.position = Vector3(0, height_y, 0)
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bg)
	hp_bar_fg = MeshInstance3D.new()
	var q2 := QuadMesh.new()
	q2.size = Vector2(width, 0.1)
	hp_bar_fg.mesh = q2
	var mfg := StandardMaterial3D.new()
	mfg.albedo_color = color
	mfg.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mfg.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mfg.no_depth_test = true
	mfg.render_priority = 2
	hp_bar_fg.material_override = mfg
	hp_bar_fg.position = Vector3(0, height_y, 0.01)
	hp_bar_fg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hp_bar_fg)
	bg.visible = false
	hp_bar_fg.visible = false
	hp_bar_fg.set_meta("bg", bg)


func _update_hp_bar() -> void:
	if hp_bar_fg == null:
		return
	var r := clampf(hp / max_hp, 0.0, 1.0)
	var vis := alive and r < 0.999
	hp_bar_fg.visible = vis
	(hp_bar_fg.get_meta("bg") as Node3D).visible = vis
	hp_bar_fg.scale.x = maxf(r, 0.001)
	hp_bar_fg.position.x = -(1.0 - r) * hp_bar_width * 0.5


# ------------------------------------------------------------------ Animation
func play_anim(anim_name: String, blend := 0.15, speed := 1.0, lock := 0.0) -> void:
	if lock > 0.0:
		action_lock = lock
	if anim == null or not anim.has_animation(anim_name):
		return
	if current_anim == anim_name and anim.is_playing() and lock <= 0.0:
		return
	current_anim = anim_name
	anim.play(anim_name, blend, speed)


## Nom complet d'un clip de la famille du personnage, ou fallback s'il n'existe pas.
func clip(clip_name: String, fallback := "") -> String:
	var full := anim_set + "/" + clip_name
	return full if anim_set != "" and anim and anim.has_animation(full) else fallback


func clip_meta(clip_name: String, key: String, default_value: Variant) -> Variant:
	var full := clip(clip_name)
	return anim.get_animation(full).get_meta(key, default_value) if full != "" else default_value


## Joue un geste (attaque, sort, coup reçu...) avec sa traînée d'arme. Renvoie false si le clip manque.
func play_action(clip_name: String, lock := 0.0, speed := 1.0, blend := 0.04, color := Color(1.0, 0.85, 0.6)) -> bool:
	var full := clip(clip_name)
	if full == "":
		return false
	if upper:
		upper.stop()
	if trail:
		trail.stop()
	current_anim = ""
	play_anim(full, blend, speed, lock)
	anim.seek(0.0)
	_action_anim = full
	if trail:
		trail.watch(anim.get_animation(full), speed, color)
	return true


## Le corps part courir, le haut du corps termine le geste commencé.
func carry_action() -> void:
	if upper and anim and _action_anim != "" and current_anim == _action_anim and anim.is_playing():
		var a := anim.get_animation(_action_anim)
		upper.play(a, anim.current_animation_position, anim.get_playing_speed(), float(a.get_meta("lock", a.length * 0.6)))


## Réaction à un coup selon sa provenance (devant, derrière, gauche, droite).
func hit_clip(source: Actor) -> String:
	if source == null or not is_instance_valid(source):
		return "hit_f"
	var to := (source.global_position - global_position).rotated(Vector3.UP, -rotation.y)
	if absf(to.x) > absf(to.z) * 1.2:
		return "hit_l" if to.x > 0.0 else "hit_r"
	return "hit_f" if to.z >= 0.0 else "hit_b"


func update_locomotion_anim(moving: bool) -> void:
	if action_lock > 0.0 or not alive:
		return
	if _airborne and anim_set != "":
		return
	if stun_time > 0.0:
		if anim_set != "":
			if stun_time > 0.15 or current_anim != _action_anim:
				play_anim(clip("stun", idle_anim), 0.12)
		else:
			play_anim("Hit_B" if anim and anim.has_animation("Hit_B") else idle_anim)
		return
	if not moving and _action_anim != "" and current_anim == _action_anim and anim.is_playing():
		return   # immobile : le geste va jusqu'au retour en garde
	if moving and current_anim == _action_anim:
		carry_action()
	var spd := 1.0
	if moving and anim_set != "":
		var v := Vector2(velocity.x, velocity.z).length() / maxf(model_scale, 0.5)
		spd = clampf(v / 5.0, 0.8, 1.6) if run_anim.ends_with("/run") else clampf(v / 2.6, 0.8, 1.8)
	play_anim(run_anim if moving else idle_anim, 0.12 if moving else 0.18, spd)


func face_dir(dir: Vector3) -> void:
	dir.y = 0
	if dir.length_squared() < 0.0001:
		return
	rotation.y = atan2(dir.x, dir.z)


func forward() -> Vector3:
	return Vector3(sin(rotation.y), 0, cos(rotation.y))


# ------------------------------------------------------------------ Stats
func get_power() -> float:
	var p := power
	for b in buffs:
		if b["stat"] == "power":
			p *= float(b["mult"])
	return p


func crit_chance(_target: Actor) -> float:
	return crit


func speed_mult() -> float:
	var m := 1.0
	if slow_time > 0.0:
		m *= 1.0 - slow_amount
	for b in buffs:
		if b["stat"] == "speed":
			m *= float(b["mult"])
	return m


func can_act() -> bool:
	return alive and stun_time <= 0.0


func can_move() -> bool:
	return can_act() and root_time <= 0.0


# ------------------------------------------------------------------ Dégâts
func take_damage(amount: float, source: Actor, is_crit := false) -> float:
	if not alive:
		return 0.0
	if invuln_time > 0.0:
		if source != null:
			on_dodged(source)
		return 0.0
	if source != null and is_instance_valid(source):
		last_attacker = source
	var dmg := amount * 100.0 / (100.0 + maxf(armor, 0.0))
	hp -= dmg
	_hard_hit = is_crit or dmg > max_hp * 0.35
	_flash_time = 0.12
	var col := Color(1, 0.95, 0.85) if team == Combat.TEAM_ENEMY else Color(1, 0.3, 0.25)
	if is_crit:
		col = Color(1, 0.62, 0.1)
	Fx.number(global_position, dmg, col, is_crit)
	hit_flash(Color(1, 1, 1) if team == Combat.TEAM_ENEMY else Color(1, 0.2, 0.1))
	health_changed.emit(hp, max_hp)
	_update_hp_bar()
	on_damaged(dmg, source)
	on_hurt_feedback(dmg)
	if hp <= 0.0:
		hp = 0.0
		die(source)
	return dmg


func hit_flash(color: Color, strength := 0.85) -> void:
	if _overlay == null:
		return
	_overlay.albedo_color = Color(color.r, color.g, color.b, strength)
	var tw := create_tween()
	tw.tween_property(_overlay, "albedo_color:a", 0.0, 0.14)


func knockback(dir: Vector3, force: float) -> void:
	if not alive or heavy:
		return
	dir.y = 0
	if dir.length_squared() < 0.001:
		return
	knock_velocity += dir.normalized() * force


## Projette la cible en l'air (visuel) et l'étourdit.
func knockup(height := 1.3, duration := 0.55) -> void:
	if not alive:
		return
	apply_stun(duration)
	if heavy or model == null:
		return
	if _airborne:
		return
	_airborne = true
	play_action("air", 0.0, 1.0, 0.05)
	var tw := create_tween()
	tw.tween_property(model, "position:y", height, duration * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(model, "position:y", 0.0, duration * 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		_airborne = false
		if alive:
			play_action("getup", 0.3, 1.5, 0.03))


## Arc de saut du modèle (le déplacement horizontal est fait par start_dash).
func jump_arc(height: float, duration: float) -> void:
	if model == null:
		return
	var tw := create_tween()
	tw.tween_property(model, "position:y", height, duration * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(model, "position:y", 0.0, duration * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## Projeté contre un mur : dégâts bonus, étourdissement, gros feedback (façon Hades).
func _wall_slam(speed: float) -> void:
	knock_velocity = Vector3.ZERO
	var src: Actor = last_attacker if is_instance_valid(last_attacker) else null
	var p := global_position + Vector3(0, 0.9, 0)
	Fx.impact(p, Color(1.0, 0.8, 0.5), true)
	Fx.smoke(global_position, 5, 0.6, Color(0.5, 0.45, 0.4))
	Fx.shake(0.15)
	Fx.hitstop(0.05)
	Fx.text(global_position + Vector3(0, 2.0, 0), "Écrasé !", Color(1.0, 0.75, 0.35))
	apply_stun(0.6)
	take_damage(max_hp * 0.06 + speed * (src.get_power() * 0.15 if src else 1.5), src)


func heal(amount: float) -> void:
	if not alive or amount <= 0.0:
		return
	hp = minf(max_hp, hp + amount)
	health_changed.emit(hp, max_hp)
	_update_hp_bar()


func on_damaged(_amount: float, _source: Actor) -> void:
	pass


func on_dodged(_source: Actor) -> void:
	pass


func on_hurt_feedback(_dmg: float) -> void:
	pass


func on_damage_dealt(_target: Actor, _amount: float, _opts: Dictionary) -> void:
	pass


func apply_stun(t: float) -> void:
	if is_boss:
		t *= 0.3
	stun_time = maxf(stun_time, t)


func apply_root(t: float) -> void:
	if is_boss:
		t *= 0.3
	root_time = maxf(root_time, t)


func apply_slow(amount: float, t: float) -> void:
	slow_amount = maxf(slow_amount if slow_time > 0.0 else 0.0, amount)
	slow_time = maxf(slow_time, t)


func add_dot(total: float, duration: float) -> void:
	dots.append({"dps": total / duration, "time": duration, "acc": 0.0})


func add_buff(stat: String, mult: float, duration: float) -> void:
	buffs.append({"stat": stat, "mult": mult, "time": duration})


func die(_killer: Actor) -> void:
	if not alive:
		return
	alive = false
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 1
	remove_from_group(Combat.group_of(team))
	_update_hp_bar()
	action_lock = 0.0
	if trail:
		trail.stop()
	if upper:
		upper.stop()
	if anim_set != "":
		_play_death(_killer)
	elif anim and anim.has_animation("Death_A"):
		current_anim = ""
		play_anim("Death_A", 0.1)
	died.emit(self)


## Trois chutes : projeté sur le dos, à genoux puis face contre terre, ou vrillé par un gros coup.
func _play_death(killer: Actor) -> void:
	var c := "death1"
	if killer and is_instance_valid(killer) and not is_boss:
		c = ["death3", "death1"].pick_random() if _hard_hit else ["death1", "death2"].pick_random()
		if c != "death2":
			face_dir(killer.global_position - global_position)   # tombe à la renverse, à l'opposé du coup
	play_action(c, 0.0, 1.0, 0.05)


# ------------------------------------------------------------------ Mouvement
func start_dash(dir: Vector3, distance: float, duration: float, invulnerable := false, on_end := Callable()) -> void:
	dir.y = 0
	if dir.length_squared() < 0.001:
		dir = forward()
	dir = dir.normalized()
	dash_velocity = dir * (distance / duration)
	dash_time = duration
	dash_end_cb = on_end
	if invulnerable:
		invuln_time = maxf(invuln_time, duration)


## À appeler dans _physics_process des sous-classes.
func tick_status(delta: float) -> void:
	stun_time = maxf(0.0, stun_time - delta)
	root_time = maxf(0.0, root_time - delta)
	slow_time = maxf(0.0, slow_time - delta)
	invuln_time = maxf(0.0, invuln_time - delta)
	action_lock = maxf(0.0, action_lock - delta)
	if alive and max_mana > 0.0:
		mana = minf(max_mana, mana + mana_regen * delta)
	for i in range(dots.size() - 1, -1, -1):
		var d: Dictionary = dots[i]
		d["time"] -= delta
		d["acc"] += d["dps"] * delta
		if d["acc"] >= 1.0 or d["time"] <= 0.0:
			if alive and d["acc"] > 0.0:
				var amt: float = d["acc"]
				d["acc"] = 0.0
				hp -= amt
				health_changed.emit(hp, max_hp)
				_update_hp_bar()
				if hp <= 0.0:
					hp = 0.0
					die(null)
		if d["time"] <= 0.0:
			dots.remove_at(i)
	for i in range(buffs.size() - 1, -1, -1):
		buffs[i]["time"] -= delta
		if buffs[i]["time"] <= 0.0:
			buffs.remove_at(i)
	if _flash_time > 0.0:
		_flash_time -= delta
		if model:
			model.scale = Vector3.ONE * model_scale * (1.0 + 0.06 * (_flash_time / 0.12))
		if _flash_time <= 0.0 and model:
			model.scale = Vector3.ONE * model_scale


## Applique gravité + dash + vitesse désirée, puis move_and_slide.
func apply_movement(desired: Vector3, delta: float) -> void:
	if dash_time > 0.0:
		dash_time -= delta
		velocity.x = dash_velocity.x
		velocity.z = dash_velocity.z
		if dash_time <= 0.0:
			dash_velocity = Vector3.ZERO
			if dash_end_cb.is_valid():
				var cb := dash_end_cb
				dash_end_cb = Callable()
				cb.call()
	else:
		velocity.x = desired.x + knock_velocity.x
		velocity.z = desired.z + knock_velocity.z
	var knock_speed := knock_velocity.length()
	knock_velocity = knock_velocity.move_toward(Vector3.ZERO, delta * KNOCK_DECAY)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.5
	move_and_slide()
	if alive and team == Combat.TEAM_ENEMY and knock_speed > WALL_SLAM_SPEED and dash_time <= 0.0 and is_on_wall():
		for i in get_slide_collision_count():
			if not (get_slide_collision(i).get_collider() is Actor):
				_wall_slam(knock_speed)
				break
	if global_position.y < -10.0:
		global_position.y = 1.0
