extends Node
## Capture chaque sort de chaque classe en plein effet. Sortie : user://spells/

var main: Node
var classes: Array = []
var shoot := true


func _ready() -> void:
	Campaign.auto_skip = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("class="):
			classes = [a.substr(6)]
		if a == "noshots":
			shoot = false
	if classes.is_empty():
		classes = GameData.CLASS_ORDER.duplicate()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://spells"))
	await _run()
	print("SPELL TEST OK")
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	if not shoot:
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://spells/%s.png" % name)


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(3)
	for cls in classes:
		GameState.delete_character()
		GameState.new_character(cls)
		if main.class_select:
			main.class_select.queue_free()
			main.class_select = null
		main.hud.visible = true
		main.go_dungeon(0)
		await _frames(15)
		var p: Player = main.player
		p.invuln_time = 9999.0
		for slot in [1, 2, 3, 4]:
			# Se placer près d'un groupe d'ennemis vivants.
			var target: Node3D = null
			for e in get_tree().get_nodes_in_group("enemy_team"):
				if not (e is Boss) and e.alive:
					target = e
					break
			if target:
				p.global_position = target.global_position + Vector3(3.5, 0.5, 2.5)
			await _frames(5)
			p.mana = p.max_mana
			p.cooldowns.clear()
			p.action_lock = 0.0
			p.stun_time = 0.0
			p.request_skill(slot, null)
			var marks := [0.15, 0.4, 0.9] if slot != 4 else [0.3, 1.0, 2.0]
			var done := 0.0
			for m in marks:
				await get_tree().create_timer(m - done).timeout
				done = m
				await _shot("%s_%d_%s_%d" % [cls, slot, p.slots[slot], int(m * 100)])
			await get_tree().create_timer(1.5).timeout
			print("ok ", cls, " ", p.slots[slot])
		main.go_town()
		await _frames(10)
