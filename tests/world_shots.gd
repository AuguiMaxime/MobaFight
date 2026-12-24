extends Node
## Captures du monde ouvert (xvfb-run ... --rendering-driver opengl3 res://tests/world_shots.tscn)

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
	get_viewport().get_texture().get_image().save_png("user://shots/world_%s.png" % name)
	print("shot ", name)


func _run() -> void:
	GameState.delete_character()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(10)
	main.class_select.chosen.emit("warrior")
	await _frames(30)
	var t: Town = main.current_world
	main.player.global_position = t.gates["west"]["pos"] + Vector3(6, 0.5, 0)
	main.cam.snap()
	await _frames(30)
	await _shot("1_capital_gate")
	main.go_zone("bois_cendres", "capital")
	await _frames(40)
	main.player.invuln_time = 9999.0
	await _shot("2_bois_arrivee")
	var r: Region = main.current_world
	main.player.global_position = r.camps[2]["pos"] + Vector3(0, 0.5, 9)
	main.cam.snap()
	await _frames(25)
	await _shot("3_camp")
	main.player.global_position = r.dungeon_pos + Vector3(0, 0.5, 6)
	main.cam.snap()
	await _frames(25)
	await _shot("4_donjon")
	main.player.attack_held = true
	main.player.global_position = r.camps[2]["pos"] + Vector3(0, 0.5, 4)
	main.cam.snap()
	await _frames(70)
	await _shot("5_combat")
	main.player.attack_held = false
	main.player.global_position = r.outpost_pos + Vector3(0, 0.5, 8)
	main.cam.snap()
	await _frames(30)
	await _shot("8_avant_poste")
	var n: Dictionary = r.nodes[1]
	main.player.global_position = n["pos"] + Vector3(0.0, 0.5, 3.5)
	main.cam.snap()
	await _frames(20)
	print("noeud ", n["kind"], " ", n["pos"], " joueur ", main.player.global_position, " visible ", (n["node"] as Node3D).visible)
	await _shot("9_recolte")
	main.player.global_position = r.boss_pos + Vector3(0, 0.5, 12)
	main.cam.snap()
	await _frames(30)
	await _shot("10_boss_monde")
	main.hud.open_station("forge")
	await _frames(10)
	await _shot("11_forge")
	main.hud.close_panel()
	main.go_zone("marches_braise", "bois_cendres")
	await _frames(40)
	await _shot("6_marches")
	main.cam.cam.position = main.cam.offset * 3.2
	await _frames(5)
	await _shot("7_vue_large")
