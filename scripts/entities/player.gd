class_name Player
extends Actor
## Héros contrôlé par le joueur (joystick virtuel + boutons, ou clavier).

signal cooldowns_changed

const BASE_SPEED := 5.5
# Dash façon Hades : court, rapide, invincible, à charges.
const DASH_CHARGES := 2
const DASH_RECHARGE := 1.1      # secondes pour recharger une charge
const DASH_DIST := 4.4
const DASH_TIME := 0.17
const DASH_IFRAMES := 0.24
const DASH_STRIKE_WINDOW := 0.3 # attaque juste après un dash = frappe éclair
const ATTACK_BUFFER := 0.28     # mémorise un appui d'attaque un peu en avance
const AIM_ASSIST_DEG := 55.0    # cône d'aide à la visée autour du joystick
# Monture (loup de braise) : hors combat, hors donjon.
const MOUNT_CAST := 0.9
const MOUNT_SPEED := 1.75
const COMBAT_LOCK := 3.0        # secondes sans combat avant de pouvoir monter
const POTION_CD := 1.0

var class_id := ""
var cdef: Dictionary
var wdef: Dictionary
var stats: Dictionary
var slots: Array = []           # [attaque, sort1, sort2, sort3, ultime]
var cooldowns := {}             # skill id -> temps restant
var cd_totals := {}             # skill id -> durée de recharge totale
var dash_cd := 0.0              # temps avant la prochaine charge de dash
var dash_charges := DASH_CHARGES
var potion_cd := 0.0

# Entrées (remplies par le HUD tactile ou le clavier)
var input_move := Vector2.ZERO
var attack_held := false
var _queued: Array = []         # [{slot, aim}] demandes de sorts
var _attack_timer := 0.0
var _pending_skill := ""        # pour l'animation en cours
var _combo := 0
var _combo_timer := 0.0
var _attack_buffer := 0.0
var _attack_was_held := false
var _action_serial := 0         # invalide la frappe en attente si l'action est annulée
var _action_kind := ""          # "attack" ou "skill" : action en cours
var _cancelable := false        # la frappe est partie : la fin d'animation peut être annulée
var _commit_t := 0.0            # saut ou salto en cours : le mouvement ne coupe pas le geste
var _flinch_cd := 0.0
var _since_dash := 99.0
var _trail_t := 0.0
var _dodge_text_cd := 0.0
var mounted := false
var mount_cast := 0.0
var _mount: Node3D
var _combat_t := 0.0

var aim_indicator: Node3D
var _aim_line: MeshInstance3D
var _aim_circle: MeshInstance3D
var _aim_range: MeshInstance3D

var pet_respawn := 0.0
var in_town := false


func _ready() -> void:
	team = Combat.TEAM_PLAYER
	add_to_group("player_team")
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1 | 4
	setup_body(0.45, 1.8)
	class_id = GameState.class_id
	cdef = GameData.class_def(class_id)
	wdef = GameData.weapon_def(class_id)
	display_name = cdef["name"]
	var m := ModelUtil.instance(GameData.HERO_DIR + cdef["model"])
	if m:
		ModelUtil.show_only_weapons(m, wdef["nodes"])
		ModelUtil.tint(m, cdef["tint"])
	idle_anim = wdef.get("idle", "Idle")
	anim_set = class_id
	set_model(m, 1.0)
	slots = [wdef["attack"]] + wdef["skills"] + [cdef["ultimate"]]
	refresh_stats(true)
	_build_aim_indicator()
	Events.player_stats_changed.connect(func(): refresh_stats(false))
	Events.level_up.connect(_on_level_up)
	if cdef["passive"] == "companion":
		call_deferred("_spawn_pet")


func refresh_stats(full_heal: bool) -> void:
	stats = GameState.compute_stats()
	var hp_ratio := 1.0 if full_heal or max_hp <= 0.0 else hp / max_hp
	var mana_ratio := 1.0 if full_heal or max_mana <= 0.0 else mana / max_mana
	max_hp = stats["hp"]
	max_mana = stats["mana"]
	hp = max_hp * hp_ratio
	mana = max_mana * mana_ratio
	mana_regen = stats["mana_regen"]
	power = stats["power"]
	armor = stats["armor"]
	crit = stats["crit"]
	move_speed = BASE_SPEED * (1.0 + stats["speed"] / 100.0)
	health_changed.emit(hp, max_hp)


# ------------------------------------------------------------------ Stats & passifs
func get_power() -> float:
	var p := super.get_power()
	if cdef.get("passive", "") == "berserk":
		p *= 1.0 + 0.5 * (1.0 - clampf(hp / max_hp, 0.0, 1.0))
	return p


func crit_chance(target: Actor) -> float:
	var c := crit
	if cdef.get("passive", "") == "sniper" and target and Combat.flat_dist(global_position, target.global_position) > 7.0:
		c += 20.0
	return c


func on_damage_dealt(_target: Actor, _amount: float, opts: Dictionary) -> void:
	_combat_t = COMBAT_LOCK
	match cdef.get("passive", ""):
		"holy_strikes":
			heal(max_hp * 0.01)
		"ignite":
			if not opts.has("burn") and randf() < 0.25 and is_instance_valid(_target) and _target.alive:
				_target.add_dot(_amount * 0.4, 3.0)


# ------------------------------------------------------------------ Monture
func request_mount() -> void:
	if not alive:
		return
	if mounted:
		dismount()
		return
	if mount_cast > 0.0:
		return
	if get_parent() is Dungeon:
		Events.notify("Pas de monture dans les donjons", Color(1, 0.6, 0.4))
		return
	if _combat_t > 0.0:
		Events.notify("Impossible en combat", Color(1, 0.5, 0.4))
		return
	mount_cast = MOUNT_CAST
	Fx.magic_circle(global_position, 1.6, Color(1.0, 0.55, 0.2), MOUNT_CAST)


func _tick_mount(delta: float) -> void:
	if mount_cast > 0.0:
		# Invocation : interrompue si on bouge ou si on combat.
		if input_move.length() > 0.3 or _combat_t > 0.0:
			mount_cast = 0.0
			return
		mount_cast -= delta
		if mount_cast <= 0.0:
			mount_cast = 0.0
			_mount_up()
	if mounted and _mount and model:
		var moving := Vector2(velocity.x, velocity.z).length() > 0.5
		_mount.rotation.x = sin(Time.get_ticks_msec() * 0.018) * 0.06 if moving else 0.0
		model.position.y = 0.55 + (absf(sin(Time.get_ticks_msec() * 0.018)) * 0.08 if moving else 0.0)


func _mount_up() -> void:
	mounted = true
	_mount = ModelUtil.make_wolf(Color(1.0, 0.45, 0.12))
	_mount.scale = Vector3.ONE * 2.1
	_mount.position = Vector3(0, -0.35, 0)
	add_child(_mount)
	var fire := Fx.particles(Vector3.ZERO, {"one_shot": false, "attach": true, "amount": 16, "life": 0.6,
		"speed": 0.8, "tex": "flame", "color": Color(1.0, 0.5, 0.15), "size": 0.45, "size_min": 0.2,
		"gravity": Vector3(0, 2.0, 0), "explosive": 0.0, "box": Vector3(0.4, 0.2, 0.9)})
	fire.position = Vector3(0, 0.9, 0)
	_mount.add_child(fire)
	if model:
		model.position.y = 0.55
	current_anim = ""
	play_anim(clip("ride", idle_anim))
	Fx.flash(global_position + Vector3(0, 1.0, 0), Color(1.0, 0.6, 0.25), 2.5, 0.25)
	Fx.smoke(global_position, 6, 0.8, Color(0.5, 0.4, 0.35))


func dismount() -> void:
	mount_cast = 0.0
	if not mounted:
		return
	mounted = false
	if is_instance_valid(_mount):
		_mount.queue_free()
	_mount = null
	if model:
		model.position.y = 0.0
	Fx.smoke(global_position, 5, 0.7, Color(0.5, 0.4, 0.35))


func update_locomotion_anim(moving: bool) -> void:
	if mounted:
		play_anim(clip("ride", idle_anim))
		return
	super.update_locomotion_anim(moving)


func on_damaged(_amount: float, source: Actor) -> void:
	_combat_t = COMBAT_LOCK
	if mounted:
		dismount()
		Events.notify("Désarçonné !", Color(1, 0.5, 0.3))
	# Tressaille dans le sens du coup, sans jamais bloquer les commandes.
	var busy := current_anim == _action_anim and anim != null and anim.is_playing() and not _action_anim.contains("/hit_")
	if action_lock <= 0.0 and alive and _flinch_cd <= 0.0 and not busy and not (upper and upper.is_playing()):
		_flinch_cd = 0.25
		var c := hit_clip(source)
		if Vector2(velocity.x, velocity.z).length() > 0.5:
			if upper and clip(c) != "":
				upper.play(anim.get_animation(clip(c)), 0.0, 1.0, 0.16)
		else:
			play_action(c)


func _on_level_up(_lvl: int) -> void:
	if not is_inside_tree():
		return
	Fx.shockwave(global_position, 5.0, Color(1, 0.8, 0.3), 0.6)
	Fx.flash(global_position + Vector3(0, 2, 0), Color(1, 0.8, 0.4), 6.0, 0.5)
	Fx.particles(global_position, {"amount": 50, "life": 1.4, "speed": 7.0, "speed_min": 3.0, "tex": "flare",
		"color": Color(1, 0.85, 0.4), "size": 0.5, "size_min": 0.2, "gravity": Vector3(0, 1.0, 0), "ring": 1.0,
		"spread": 5.0, "damping": 1.0})
	heal(max_hp)
	mana = max_mana


func pet_mult() -> float:
	return 1.0 + float(stats.get("pet_pct", 0.0)) / 100.0


func summon_duration_mult() -> float:
	return 1.5 if cdef.get("passive", "") == "dark_pact" else 1.0


func _spawn_pet() -> void:
	if not alive:
		return
	var s := Summon.create(self, "wolf", -1.0, global_position + Vector3(1.5, 0, 0), 1.0)
	if s:
		s.add_to_group("player_pets")


# ------------------------------------------------------------------ Boucle
func _physics_process(delta: float) -> void:
	tick_status(delta)
	if not alive:
		apply_movement(Vector3.ZERO, delta)
		return
	_tick_cooldowns(delta)
	_read_keyboard()
	_combat_t = maxf(0.0, _combat_t - delta)
	_tick_mount(delta)
	var move := Vector3(input_move.x, 0, input_move.y)
	if move.length() > 1.0:
		move = move.normalized()

	# Entrée d'attaque : maintien = enchaînement continu, appui bref mémorisé (buffer).
	var held := attack_held or Input.is_action_pressed("attack")
	if held and not _attack_was_held:
		_attack_buffer = ATTACK_BUFFER
	_attack_was_held = held
	_attack_buffer = maxf(0.0, _attack_buffer - delta)
	_since_dash += delta
	_commit_t = maxf(0.0, _commit_t - delta)
	_flinch_cd = maxf(0.0, _flinch_cd - delta)
	var wants_attack := held or _attack_buffer > 0.0
	if mounted and (wants_attack or not _queued.is_empty()):
		dismount()

	# Annulation d'animation : une fois la frappe partie, bouger ou lancer un sort coupe la fin.
	if _cancelable and _commit_t <= 0.0 and action_lock > 0.0 and (move.length() > 0.3 or not _queued.is_empty()) and _pending_skill != "whirlwind":
		carry_action()   # le bras finit son geste pendant que les jambes repartent
		action_lock = 0.0
		_cancelable = false

	var desired := Vector3.ZERO
	var attack_def: Dictionary = GameData.skill(slots[0])
	var interval: float = float(attack_def.get("interval", 1.0)) / (1.0 + stats.get("aspd", 0.0) / 100.0)
	_attack_timer = maxf(0.0, _attack_timer - delta)
	var attacking_now := false
	if wants_attack and can_act() and dash_time <= 0.0:
		var rng: float = attack_def.get("range", 2.5)
		var stick := move.length() > 0.25
		var aim_dir := _attack_aim(move if stick else Vector3.ZERO, rng)
		var target: Actor = aim_dir.get("target")
		if not stick and target and _since_dash > DASH_STRIKE_WINDOW:
			# Joystick au repos : on avance vers la cible auto si elle est hors de portée.
			var dist := Combat.flat_dist(global_position, target.global_position) - target.body_radius
			if dist > rng * 0.9 and action_lock <= 0.0:
				var to := target.global_position - global_position
				to.y = 0
				desired = to.normalized() * move_speed * speed_mult()
				face_dir(to)
				attacking_now = true
		if not attacking_now and _attack_timer <= 0.0 and (action_lock <= 0.0 or _cancelable):
			_attack_timer = interval
			_attack_buffer = 0.0
			_cast(slots[0], aim_dir["dir"], interval)
			attacking_now = true

	# Sorts en attente : un sort coupe une attaque de base (même pendant l'élan).
	if not _queued.is_empty() and can_act() and (action_lock <= 0.05 or _action_kind == "attack" or _cancelable):
		var q: Dictionary = _queued.pop_front()
		_try_cast_slot(q["slot"], q["aim"])

	if move.length() > 0.1 and can_move() and not attacking_now:
		var whirling := _pending_skill == "whirlwind"
		var lock_slow := 0.0 if (action_lock > 0.0 and not whirling) else 1.0
		desired = move * move_speed * speed_mult() * lock_slow * (MOUNT_SPEED if mounted else 1.0)
		if action_lock <= 0.0 or whirling:
			face_dir(move)
	if not can_move():
		desired = Vector3.ZERO
	apply_movement(desired, delta)
	update_locomotion_anim(Vector2(velocity.x, velocity.z).length() > 0.5)
	_dash_trail(delta)
	_dodge_text_cd = maxf(0.0, _dodge_text_cd - delta)

	if pet_respawn > 0.0:
		pet_respawn -= delta
		if pet_respawn <= 0.0:
			_spawn_pet()


func _read_keyboard() -> void:
	var k := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if k.length() > 0.1:
		input_move = k
	elif not get_meta("touch_move", false):
		input_move = Vector2.ZERO
	if Input.is_action_just_pressed("skill_1"):
		request_skill(1, null)
	if Input.is_action_just_pressed("skill_2"):
		request_skill(2, null)
	if Input.is_action_just_pressed("skill_3"):
		request_skill(3, null)
	if Input.is_action_just_pressed("ultimate"):
		request_skill(4, null)
	if Input.is_action_just_pressed("dash"):
		request_dash()
	if Input.is_action_just_pressed("potion"):
		use_potion()
	if Input.is_action_just_pressed("mount"):
		request_mount()


func _tick_cooldowns(delta: float) -> void:
	for k in cooldowns.keys():
		cooldowns[k] = maxf(0.0, cooldowns[k] - delta)
	if dash_charges < DASH_CHARGES:
		dash_cd = maxf(0.0, dash_cd - delta)
		if dash_cd <= 0.0:
			dash_charges += 1
			if dash_charges < DASH_CHARGES:
				dash_cd = DASH_RECHARGE
			cooldowns_changed.emit()
	_combo_timer = maxf(0.0, _combo_timer - delta)
	potion_cd = maxf(0.0, potion_cd - delta)


# ------------------------------------------------------------------ Sorts
## slot 1..4 ; aim = null (auto) ou Vector2 (-1..1, haut de l'écran = nord)
func request_skill(slot: int, aim) -> void:
	_queued.append({"slot": slot, "aim": aim})
	if _queued.size() > 2:
		_queued.pop_front()


func skill_ready(slot: int) -> bool:
	var sid: String = slots[slot]
	var def: Dictionary = GameData.skill(sid)
	return cooldowns.get(sid, 0.0) <= 0.0 and mana >= float(def.get("mana", 0.0))


func _try_cast_slot(slot: int, aim) -> void:
	var sid: String = slots[slot]
	var def: Dictionary = GameData.skill(sid)
	if cooldowns.get(sid, 0.0) > 0.0:
		return
	var cost: float = def.get("mana", 0.0)
	if mana < cost:
		Events.notify("Pas assez de mana", Color(0.4, 0.6, 1.0))
		return
	if def["type"] == "pet_command" and get_tree().get_nodes_in_group("player_pets").is_empty():
		Events.notify("Pas de compagnon", Color(1, 0.6, 0.4))
		return
	mana -= cost
	var cd: float = float(def.get("cd", 0.0)) * (1.0 - stats.get("cdr", 0.0) / 100.0)
	cooldowns[sid] = cd
	cd_totals[sid] = cd
	_cast(sid, aim, 0.6)
	cooldowns_changed.emit()


func _cast(sid: String, aim, anim_time: float) -> void:
	var def: Dictionary = GameData.skill(sid)
	var dir: Vector3
	var point: Vector3
	if aim is Vector3:
		dir = aim
		point = global_position + dir * float(def.get("range", 2.5))
	elif aim == null:
		var auto := Skills.auto_aim(self, def)
		dir = auto["dir"]
		point = auto["point"]
	else:
		var v: Vector2 = aim
		dir = Vector3(v.x, 0, v.y)
		if dir.length() < 0.05:
			dir = forward()
		var rng: float = def.get("range", 6.0)
		point = global_position + dir.normalized() * rng * clampf(v.length(), 0.0, 1.0)
		dir = dir.normalized()
	if def.get("aim", "") != "self" and def["type"] != "leap_back":
		face_dir(dir)
	elif def["type"] == "leap_back":
		face_dir(dir)
	var bonus := 1.0
	if sid == cdef["ultimate"]:
		bonus += float(stats.get("ult_dmg", 0.0)) / 100.0
	if def["type"] == "summon":
		bonus *= pet_mult()
	var hit_delay: float = def.get("hit_delay", 0.15)
	var anim_name: String = def.get("anim", "")
	var extra := {}
	var is_attack: bool = sid == slots[0]
	var action_clip := sid
	if is_attack:
		# Combo en 3 coups : le 3e frappe plus fort et repousse.
		if _combo_timer <= 0.0:
			_combo = 0
		var combo: Array = wdef.get("combo", [])
		if not combo.is_empty():
			anim_name = combo[_combo % combo.size()]
		extra["flip"] = _combo % 3 == 1
		action_clip = "atk%d" % (_combo % 3 + 1)
		extra["overhead"] = _combo % 3 == 2   # 3e coup : frappe de haut en bas
		if _combo % 3 == 2:
			bonus *= 1.5
			extra["finisher"] = true
			extra["knock"] = 11.0
		if _since_dash <= DASH_STRIKE_WINDOW:
			# Frappe éclair : attaque enchaînée juste après un dash.
			action_clip = "dash_atk"
			extra["overhead"] = false
			bonus *= 1.4
			extra["finisher"] = true
			extra["knock"] = maxf(float(extra.get("knock", 0.0)), 9.0)
			_since_dash = 99.0
			Fx.flash(global_position + dir * 1.2 + Vector3(0, 1.0, 0), Color(1, 0.85, 0.5), 2.2, 0.14)
		_combo += 1
		_combo_timer = anim_time + 0.6
		if cdef.get("melee", false):
			# Petit pas en avant à chaque coup (élan), plus grand si la cible est un peu loin.
			var tgt := Combat.nearest(team, global_position, 3.8)
			var gap := Combat.flat_dist(tgt.global_position, global_position) - tgt.body_radius - 0.9 if tgt else 0.6
			if gap > 0.15:
				start_dash(dir, clampf(gap, 0.2, 1.4), 0.09)
		else:
			# Recul de tir : léger, pour la sensation de puissance.
			knockback(-dir, 1.5)
	else:
		if not cdef.get("melee", false) or def["type"] in ["buff", "heal", "summon", "area"]:
			Fx.magic_circle(global_position, 1.8, def.get("color", Color(1, 0.6, 0.2)), 0.7)
		if sid == cdef["ultimate"]:
			Fx.flash(global_position + Vector3(0, 1.5, 0), def.get("color", Color(1, 0.6, 0.2)), 6.0, 0.4)
			Fx.shake(0.3)
			if Fx.camera:
				Fx.camera.punch_zoom(0.85, 0.35)
			Events.screen_flash.emit(def.get("color", Color(1, 0.6, 0.2)))
	if is_attack:
		# Élan raccourci : la frappe part plus tôt, la fin reste annulable.
		hit_delay *= 0.75
	var lock := maxf(hit_delay + 0.1, minf(anim_time, 0.7))
	if def.has("duration") and def["type"] == "self_area":
		lock = float(def["duration"])
	var spd := 1.0
	if anim and anim.has_animation(anim_name):
		var length := anim.get_animation(anim_name).length
		spd = clampf(length / maxf(lock, 0.2), 1.0, 3.0)
	_pending_skill = sid
	_action_serial += 1
	var serial := _action_serial
	_action_kind = "attack" if is_attack else "skill"
	_cancelable = false
	_commit_t = 0.0
	if clip(action_clip) != "":
		# Geste sur mesure : les dégâts partent exactement à l'image de l'impact.
		spd = maxf(1.0, float(def.get("interval", 1.0)) / maxf(anim_time, 0.1)) if is_attack else 1.0
		hit_delay = float(clip_meta(action_clip, "strike", hit_delay))
		if not (def.has("duration") and def["type"] == "self_area"):
			lock = float(clip_meta(action_clip, "lock", lock)) / spd
		_commit_t = float(clip_meta(action_clip, "commit", 0.0)) / spd
		play_action(action_clip, lock, spd, 0.03, def.get("color", Color(1.0, 0.85, 0.6)))
	else:
		current_anim = ""   # force la relance de l'animation (enchaînement du combo)
		play_anim(anim_name, 0.05, spd, lock)
	if hit_delay > 0.0:
		var t := get_tree().create_timer(hit_delay / spd * 1.0, false)
		t.timeout.connect(func():
			# Une attaque de base annulée (dash, sort) ne frappe pas ; un sort payé part toujours.
			if is_attack and serial != _action_serial:
				return
			if alive and can_act():
				Skills.execute(self, sid, dir, point, bonus, extra)
				_after_cast(def, serial))
	else:
		Skills.execute(self, sid, dir, point, bonus, extra)
		_after_cast(def, serial)


func _after_cast(def: Dictionary, serial := -1) -> void:
	if serial == _action_serial:
		_cancelable = true
		_action_kind = ""
	if def.has("mana_gain"):
		mana = minf(max_mana, mana + float(def["mana_gain"]))
	if def.get("type", "") == "self_area" and def.has("duration"):
		var t := get_tree().create_timer(float(def["duration"]), false)
		t.timeout.connect(func(): _pending_skill = "")
	else:
		_pending_skill = ""


func request_dash() -> void:
	if dash_charges <= 0 or not can_act():
		return
	if mounted:
		dismount()
	if dash_charges == DASH_CHARGES:
		dash_cd = DASH_RECHARGE
	dash_charges -= 1
	var dir := Vector3(input_move.x, 0, input_move.y)
	if dir.length() < 0.2:
		dir = forward()
	face_dir(dir)
	root_time = 0.0
	# Le dash annule tout : élan d'attaque, fin d'animation, recul subi.
	if _action_kind == "attack":
		_action_serial += 1
	_action_kind = ""
	_cancelable = false
	action_lock = 0.0
	knock_velocity = Vector3.ZERO
	if _pending_skill == "whirlwind":
		_pending_skill = ""
	start_dash(dir, DASH_DIST, DASH_TIME, false)
	invuln_time = maxf(invuln_time, DASH_IFRAMES)
	_since_dash = -DASH_TIME
	_commit_t = 0.0
	if not play_action("dash", DASH_TIME, 1.0, 0.03):
		current_anim = ""
		play_anim("Dodge_Forward", 0.03, 2.0, DASH_TIME)
	jump_arc(0.18, DASH_TIME)
	Fx.smoke(global_position, 4, 0.4, Color(0.55, 0.5, 0.45))
	Fx.particles(global_position + Vector3(0, 0.6, 0), {"amount": 14, "life": 0.3, "speed": 1.0, "tex": "soft",
		"color": Color(1, 0.7, 0.4), "size": 0.5, "gravity": Vector3.ZERO, "explosive": 0.3})
	Fx.ring(global_position + Vector3(0, 0.1, 0), 1.2, Color(1, 0.8, 0.5), 0.25)
	cooldowns_changed.emit()


## Traînée lumineuse pendant le dash (feedback d'invincibilité).
func _dash_trail(delta: float) -> void:
	if dash_time <= 0.0 or invuln_time <= 0.0:
		return
	_trail_t -= delta
	if _trail_t > 0.0:
		return
	_trail_t = 0.025
	Fx.particles(global_position + Vector3(0, 0.9, 0), {"amount": 3, "life": 0.22, "speed": 0.2, "tex": "soft",
		"color": Color(1.0, 0.85, 0.55, 0.8), "size": 0.9, "size_min": 0.6, "gravity": Vector3.ZERO, "explosive": 0.9})


## Direction d'attaque : joystick + aide à la visée, ou cible automatique.
func _attack_aim(stick: Vector3, rng: float) -> Dictionary:
	var reach := rng + 2.0
	if stick.length() > 0.1:
		var sd := stick.normalized()
		var best: Actor = null
		var best_score := INF
		for a in Combat.foes_of(team):
			var to: Vector3 = a.global_position - global_position
			to.y = 0
			var dist := to.length()
			if dist > reach + a.body_radius or dist < 0.01:
				continue
			var ang := rad_to_deg(acos(clampf(to.normalized().dot(sd), -1.0, 1.0)))
			if ang > AIM_ASSIST_DEG:
				continue
			var score := dist + ang * 0.05
			if score < best_score:
				best_score = score
				best = a
		if best:
			var d := best.global_position - global_position
			d.y = 0
			return {"dir": d.normalized(), "target": best}
		return {"dir": sd, "target": null}
	var t := Combat.nearest(team, global_position, maxf(rng, 7.0) + 2.0, true)
	if t:
		var d2 := t.global_position - global_position
		d2.y = 0
		if d2.length() > 0.01:
			return {"dir": d2.normalized(), "target": t}
	return {"dir": forward(), "target": null}


## Coup encaissé pendant l'invincibilité du dash.
func on_dodged(_source: Actor) -> void:
	if _dodge_text_cd > 0.0:
		return
	_dodge_text_cd = 0.6
	Fx.text(global_position + Vector3(0, 2.2, 0), "Esquive !", Color(0.6, 0.95, 1.0))


func on_hurt_feedback(dmg: float) -> void:
	var heavy_hit := dmg > max_hp * 0.08
	Fx.hitstop(0.07 if heavy_hit else 0.04, 0.1)
	Events.screen_flash.emit(Color(0.8, 0.05, 0.02, 0.35 if heavy_hit else 0.2))


func use_potion() -> void:
	if potion_cd > 0.0 or not alive:
		return
	if GameState.potions <= 0:
		Events.notify("Plus de potions", Color(1, 0.4, 0.4))
		return
	if hp >= max_hp:
		return
	GameState.potions -= 1
	potion_cd = POTION_CD
	heal(max_hp * GameData.POTION_HEAL)
	Fx.shockwave(global_position, 2.0, Color(1, 0.25, 0.3), 0.4)
	Fx.particles(global_position + Vector3(0, 0.4, 0), {"amount": 20, "life": 0.9, "speed": 2.0, "tex": "flare",
		"color": Color(1, 0.35, 0.4), "size": 0.35, "gravity": Vector3(0, 2.5, 0), "radius": 0.5, "spread": 25.0})
	Events.gold_changed.emit()


# ------------------------------------------------------------------ Indicateur de visée
func _build_aim_indicator() -> void:
	aim_indicator = Node3D.new()
	aim_indicator.top_level = true
	add_child(aim_indicator)
	_aim_line = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.9, 0.02, 1.0)
	_aim_line.mesh = bm
	_aim_line.material_override = Fx.mat(Color(0.4, 0.8, 1.0), true, 0.35)
	aim_indicator.add_child(_aim_line)
	_aim_circle = Fx.disc(1.0, Color(0.4, 0.8, 1.0), 0.35)
	aim_indicator.add_child(_aim_circle)
	_aim_range = Fx.disc(1.0, Color(1, 1, 1), 0.08)
	aim_indicator.add_child(_aim_range)
	aim_indicator.visible = false


## Appelé par le HUD pendant qu'on glisse un bouton de sort.
func show_aim(slot: int, aim: Vector2, cancel: bool) -> void:
	var def: Dictionary = GameData.skill(slots[slot])
	if def.get("aim", "") == "self":
		aim_indicator.visible = true
		aim_indicator.global_position = Vector3(global_position.x, 0.08, global_position.z)
		_aim_line.visible = false
		_aim_range.visible = false
		_aim_circle.visible = true
		var r: float = def.get("radius", 2.0)
		_aim_circle.scale = Vector3(r, 1, r)
		_color_aim(cancel)
		return
	aim_indicator.visible = true
	var rng: float = def.get("range", 6.0)
	var dir := Vector3(aim.x, 0, aim.y)
	if dir.length() < 0.01:
		dir = forward()
	var n := dir.normalized()
	aim_indicator.global_position = Vector3(global_position.x, 0.08, global_position.z)
	_aim_range.visible = true
	_aim_range.scale = Vector3(rng, 1, rng)
	if def.get("aim", "") == "area" or def["type"] == "trap":
		_aim_line.visible = false
		_aim_circle.visible = true
		var r: float = def.get("radius", 2.0)
		_aim_circle.scale = Vector3(r, 1, r)
		_aim_circle.position = n * rng * clampf(aim.length(), 0.0, 1.0)
	else:
		_aim_circle.visible = false
		_aim_line.visible = true
		var length := rng
		if def["type"] == "leap_back":
			n = -n
			length = rng
		_aim_line.scale = Vector3(1, 1, length)
		_aim_line.position = n * length * 0.5
		_aim_line.rotation = Vector3(0, atan2(n.x, n.z), 0)
	_color_aim(cancel)


func _color_aim(cancel: bool) -> void:
	var c := Color(1, 0.3, 0.3) if cancel else Color(0.4, 0.8, 1.0)
	_aim_line.material_override = Fx.mat(c, true, 0.35)
	(_aim_circle.material_override as StandardMaterial3D).albedo_color = Color(c.r, c.g, c.b, 0.35)


func hide_aim() -> void:
	if aim_indicator:
		aim_indicator.visible = false


func die(killer: Actor) -> void:
	super.die(killer)
	hide_aim()
	Events.player_died.emit()
