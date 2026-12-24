extends Node
## Captures v0.7 : biomes, événements, faille, monture.

var main: Node


func _ready() -> void:
	Campaign.auto_skip = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://shots"))
	await _run()
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://shots/v07_%s.png" % name)
	print("shot ", name)


func _run() -> void:
	GameState.delete_character()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(10)
	main.class_select.chosen.emit("paladin")
	await _frames(20)
	for z in ["prairies_ambre", "marais_brumes", "cimes_grises", "faille_volcan"]:
		main.go_zone(z, "tp")
		await _frames(30)
		main.player.invuln_time = 9999.0
		await _shot("biome_" + z)
	var r: Region = main.current_world
	r._start_event("horde")
	main.player.global_position = r.event["pos"] + Vector3(0, 0.5, 6)
	main.cam.snap()
	await _frames(60)
	await _shot("horde")
	r._end_event(false)
	r._open_rift()
	main.player.global_position = r.rift["pos"] + Vector3(0, 0.5, 6)
	main.cam.snap()
	await _frames(30)
	await _shot("faille")
	main.player._mount_up()
	main.player.global_position = r.outpost_pos + Vector3(0, 0.5, 5)
	main.cam.snap()
	await _frames(20)
	await _shot("monture")
