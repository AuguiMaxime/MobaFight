extends Node
## Captures de la campagne : écrans d'histoire, dialogues, quêtes, boss, journal et carte.
## xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/campaign_shots.tscn -- part=1   (1, 2 ou 3)

var main: Node
var part := "1"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="):
			part = a.substr(5)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://shots"))
	seed(5)
	GameState.delete_character()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(5)
	await call("_part_" + part)
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://shots/v08_%s.png" % name)
	print("shot ", name)


## Place l'histoire au début de la quête (étape choisie), au niveau prévu.
func _jump(quest: String, step := 0) -> void:
	var q := Story.quest(quest)
	GameState.level = maxi(GameState.level, int(q["level"]))
	if q.has("act"):
		GameState.campaign["main"] = Story.index_of(quest)
	Campaign._open_progress(quest)["step"] = step
	Campaign.changed.emit()


func _go(zone: String) -> void:
	main.go_zone(zone, "tp")
	await _frames(12)
	main.player.invuln_time = 99999.0


func _at(pos: Vector3, off := Vector3(0, 0, 2)) -> void:
	main.player.global_position = Vector3(pos.x, 0.5, pos.z) + off
	main.cam.snap()
	await _frames(12)


func _part_1() -> void:
	main.class_select.chosen.emit("paladin")
	await get_tree().create_timer(2.5).timeout
	await _shot("prologue")
	while not main.hud.story_screen._title.text.begins_with("ACTE"):
		if main.hud.story_screen.modulate.a >= 1.0:
			main.hud.story_screen._ready_t = 9.0
			main.hud.story_screen.advance()
		await _frames(2)
	await get_tree().create_timer(2.5).timeout
	await _shot("acte1")
	Campaign.auto_skip = true
	while main.hud.story_open():
		if main.hud.story_screen.modulate.a >= 1.0:
			main.hud.story_screen._ready_t = 9.0
			main.hud.story_screen.advance()
		await _frames(2)
	main.player.invuln_time = 99999.0
	await _frames(10)
	await _shot("ville_depart")
	var q := Campaign.main_quest()
	await _at(Campaign.layer.target_pos(q["id"], Campaign.current_step(q)), Vector3(0, 0, 1.8))
	await _shot("ville_pnj")
	Campaign.auto_skip = false
	main.hud.tracker.trigger()
	await get_tree().create_timer(1.8).timeout
	await _shot("dialogue")
	Campaign.auto_skip = true
	main.hud.dialogue._end()
	_jump("m12")
	await _frames(5)
	main.hud._open_journal()
	await _frames(5)
	await _shot("journal")
	main.hud._open_journal(true)
	await _frames(5)
	await _shot("carte")


func _show_step(quest: String, name: String, off := Vector3(0, 0, 4), wait := 12) -> void:
	var q := Story.quest(quest)
	for i in q["steps"].size():
		var st: Dictionary = q["steps"][i]
		if st["type"] not in ["talk", "return"]:
			_jump(quest, i)
			await _go(st["zone"])
			await _at(Campaign.layer.target_pos(quest, st), off)
			await _frames(wait)
			await _shot("%s_%s_%s" % [quest, name, st["type"]])


func _part_2() -> void:
	Campaign.auto_skip = true
	main.class_select.chosen.emit("mage")
	await _frames(10)
	for quest in ["m02", "m03", "m09", "m15"]:
		await _show_step(quest, "etape")


func _part_3() -> void:
	Campaign.auto_skip = true
	main.class_select.chosen.emit("warrior")
	await _frames(10)
	for q in Story.MAIN:
		for i in q["steps"].size():
			var st: Dictionary = q["steps"][i]
			if st["type"] == "boss" and q["id"] in ["m06", "m10", "m21"]:
				_jump(q["id"], i)
				await _go(st["zone"])
				await _at(Campaign.layer.target_pos(q["id"], st), Vector3(0, 0, 6))
				await get_tree().create_timer(4.0).timeout
				await _shot("boss_" + st["boss"])
			elif st["type"] == "dungeon" and q["id"] in ["m08", "m18", "m26"]:
				_jump(q["id"], i)
				await _go(st["zone"])
				await _at(Campaign.layer.target_pos(q["id"], st), Vector3(0, 0, 2.5))
				await _shot("portail_" + q["id"])
				main.hud.tracker.trigger()
				await _frames(15)
				main.player.invuln_time = 99999.0
				await _shot("donjon_" + q["id"])
