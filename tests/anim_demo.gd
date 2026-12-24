extends Node
## Démo filmée des animations de combat, en jeu.
## xvfb-run godot --path . --rendering-driver opengl3 --resolution 960x540 --fixed-fps 30 \
##   --write-movie /tmp/demo.avi res://tests/anim_demo.tscn -- class=warrior [boss=skeleton_king]

var main: Node
var p: Player


func _ready() -> void:
	var cls := "warrior"
	var boss := ""
	var part := "all"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("class="):
			cls = a.substr(6)
		if a.begins_with("boss="):
			boss = a.substr(5)
		if a.begins_with("part="):
			part = a.substr(5)
	seed(7)
	GameState.delete_character()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _wait(0.1)
	GameState.new_character(cls)
	if main.class_select:
		main.class_select.queue_free()
		main.class_select = null
	main.hud.visible = false
	main.go_dungeon(0)
	await _wait(0.3)
	p = main.player
	p.max_hp = 99999.0
	p.hp = 99999.0
	for e in get_tree().get_nodes_in_group("enemy_team"):
		e.queue_free()
	await _wait(0.3)
	if Fx.camera:
		Fx.camera.offset = Vector3(0, 8.0, 7.5)
		Fx.camera.cam.position = Fx.camera.offset
		Fx.camera.cam.look_at_from_position(Fx.camera.offset, Vector3(0, 0.8, 0), Vector3.UP)
		Fx.camera.snap()
	if boss != "":
		await _boss(boss)
	else:
		if part != "skills":
			await _attacks()
		if part != "attacks":
			await _skills()
	print("DEMO OK")
	get_tree().quit()


func _wait(t: float) -> void:
	await get_tree().create_timer(t, false).timeout


func _spawn(kinds: Array, dist := 2.4) -> void:
	for i in kinds.size():
		var a := (i - (kinds.size() - 1) * 0.5) * 0.7
		var off := Vector3(-cos(a), 0, sin(a)) * dist
		var e: Enemy = main.current_world.spawn_enemy(kinds[i], p.global_position + off, false)
		e.max_hp *= 6.0
		e.hp = e.max_hp


func _attacks() -> void:
	_spawn(["minion", "warrior", "rogue"], 2.2 if p.cdef["melee"] else 5.0)
	await _wait(0.2)
	p.attack_held = true
	await _wait(3.4)
	p.attack_held = false
	p.input_move = Vector2(-1, 0.2)
	p.set_meta("touch_move", true)
	p.request_dash()
	await _wait(0.45)
	p.input_move = Vector2(1, 0)
	p.request_dash()
	await _wait(0.2)
	p.attack_held = true
	await _wait(1.6)
	p.input_move = Vector2.ZERO
	await _wait(1.2)
	p.attack_held = false


func _skills() -> void:
	for slot in [1, 2, 3, 4]:
		for e in get_tree().get_nodes_in_group("enemy_team"):
			e.queue_free()
		_spawn(["minion", "minion", "warrior"], 3.5)
		await _wait(0.3)
		p.mana = p.max_mana
		p.cooldowns.clear()
		p.request_skill(slot, null)
		await _wait(1.7 if slot < 4 else 3.4)


func _boss(kind: String) -> void:
	var b := Boss.new()
	b.setup(kind, 1, 0, false)
	b.position = p.global_position + Vector3(-3.5, 0, 0)
	main.current_world.add_child(b)
	b.max_hp *= 3.0
	b.hp = b.max_hp
	b.aggro = true
	p.power = 0.1
	await _wait(5.0)
	b._slam_cd = 0.0
	await _wait(3.0)
	b.hp = b.max_hp * 0.3
	b._summoned = false
	await _wait(5.5)
	b.die(p)
	await _wait(2.5)
