extends Node
## Animations de combat : tous les clips existent, l'impact reste rapide, les gestes s'annulent.
## godot --headless --path . res://tests/anim_test.tscn

const COMMON := ["idle", "run", "ride", "hit_f", "hit_b", "hit_l", "hit_r", "stun", "air", "getup", "death1", "death2", "death3"]
const MAX_ATTACK := 0.15      # réactivité v0.4 : une attaque de base touche en moins de 0,15 s
const MAX_SKILL := 0.16
const MAX_ULT := 0.24

var fails := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("ÉCHEC : ", what)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _strike(lib: AnimationLibrary, c: String) -> float:
	return float(lib.get_animation(c).get_meta("strike", 99.0)) if lib.has_animation(c) else 99.0


func _ready() -> void:
	_check_libraries()
	await _check_in_game()
	print("ANIM TEST OK" if fails == 0 else "ANIM TEST : %d échec(s)" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func _check_libraries() -> void:
	for cid in GameData.CLASS_ORDER:
		var lib: AnimationLibrary = load("res://assets/anims/%s.res" % cid)
		for c in COMMON + ["dash", "ready", "atk1", "atk2", "atk3", "dash_atk"]:
			_check(lib.has_animation(c), "%s/%s absent" % [cid, c])
		for c in ["atk1", "atk2", "atk3", "dash_atk"]:
			_check(_strike(lib, c) <= MAX_ATTACK, "%s/%s trop lent" % [cid, c])
		for sid in GameData.weapon_def(cid)["skills"]:
			_check(_strike(lib, sid) <= MAX_SKILL, "%s/%s absent ou trop lent" % [cid, sid])
		var ult: String = GameData.class_def(cid)["ultimate"]
		_check(_strike(lib, ult) <= MAX_ULT, "%s/%s absent ou trop lent" % [cid, ult])
	for f in ["blade", "rogue", "axe", "staff"]:
		var lib: AnimationLibrary = load("res://assets/anims/%s.res" % f)
		for c in COMMON + ["walk", "atk1", "atk2"]:
			_check(lib.has_animation(c), "%s/%s absent" % [f, c])
	for f in ["boss", "boss_swift", "boss_witch"]:
		var lib: AnimationLibrary = load("res://assets/anims/%s.res" % f)
		for c in ["idle", "run", "walk", "swing1", "swing2", "slam", "spin", "roar", "summon", "stun", "death1"]:
			_check(lib.has_animation(c), "%s/%s absent" % [f, c])
		_check(is_equal_approx(_strike(lib, "swing1"), 0.7) and is_equal_approx(_strike(lib, "swing2"), 0.7) and is_equal_approx(_strike(lib, "slam"), 1.2),
			"%s : impacts décalés des dégâts" % f)
	print("bibliothèques vérifiées")


func _check_in_game() -> void:
	for cid in GameData.CLASS_ORDER:
		GameState.delete_character()
		var main: Node = load("res://scenes/main.tscn").instantiate()
		add_child(main)
		await _frames(3)
		main.class_select.chosen.emit(cid)
		await _frames(5)
		main.go_dungeon(0)
		await _frames(8)
		var p: Player = main.player
		for e in get_tree().get_nodes_in_group("enemy_team"):
			e.queue_free()
		await _frames(2)
		p.max_hp = 99999.0
		p.hp = p.max_hp
		_check(p.current_anim == cid + "/idle", "%s : garde non jouée (%s)" % [cid, p.current_anim])
		# Délai réel entre l'appui et le premier dégât, au corps à corps.
		var e: Enemy = main.current_world.spawn_enemy("warrior", p.global_position + p.forward() * 1.7, false)
		e.max_hp = 99999.0
		e.hp = e.max_hp
		e.dummy = true
		await _frames(3)
		var hp0 := e.hp
		p.attack_held = true
		var n := 0
		while e.hp >= hp0 and n < 60:
			await _frames(1)
			n += 1
		p.attack_held = false
		_check(n <= 14, "%s : %d images avant l'impact" % [cid, n])
		_check(e.current_anim.begins_with("axe/hit_"), "%s : l'ennemi ne réagit pas (%s)" % [cid, e.current_anim])
		# Bouger juste après l'impact : les jambes repartent, le bras finit son geste.
		p.set_meta("touch_move", true)
		p.input_move = Vector2(0, -1)
		await _frames(4)
		_check(p.current_anim == cid + "/run", "%s : ne repart pas en courant (%s)" % [cid, p.current_anim])
		_check(p.upper != null and p.upper.is_playing(), "%s : geste coupé net" % cid)
		p.request_dash()
		await _frames(2)
		_check(p.current_anim == cid + "/dash" and not p.upper.is_playing(), "%s : dash" % cid)
		p.input_move = Vector2.ZERO
		await _frames(50)
		_check(p.current_anim == cid + "/idle", "%s : pas de retour en garde (%s)" % [cid, p.current_anim])
		for slot in [1, 2, 3, 4]:
			p.mana = p.max_mana
			p.cooldowns.clear()
			p.request_skill(slot, null)
			await _frames(3)
			_check(p.current_anim == cid + "/" + String(p.slots[slot]), "%s : sort %s joue %s" % [cid, p.slots[slot], p.current_anim])
			await _frames(75 if p.slots[slot] != "whirlwind" else 200)
		p.invuln_time = 0.0
		p.take_damage(1e9, e)
		_check(p.current_anim.begins_with(cid + "/death"), "%s : mort" % cid)
		print("%s : impact en %d images" % [cid, n])
		main.queue_free()
		await _frames(3)
