extends Node
## Captures d'écran automatiques (pour vérifier le rendu). Sortie : user://shots/

var main: Node
var cls := "mage"


func _ready() -> void:
	Campaign.auto_skip = true
	Campaign.auto_skip = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("class="):
			cls = a.substr(6)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://shots"))
	await _run()
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://shots/%s_%s.png" % [cls, name])
	print("shot ", name)


func _run() -> void:
	GameState.delete_character()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(20)
	await _shot("0_select")
	main.class_select.chosen.emit(cls)
	await _frames(30)
	await _shot("1_town")
	for i in 9:
		GameState.inventory.append(ItemFactory.random_item(5, 3.0))
	main.hud._open_inventory()
	await _frames(10)
	await _shot("2_inventory")
	main.hud.close_panel()
	GameState.add_xp(400)
	main.hud._open_talents()
	await _frames(10)
	await _shot("2b_talents")
	main.hud.close_panel()
	main.hud.open_station("portal")
	await _frames(10)
	await _shot("2c_portal")
	main.hud.close_panel()
	main.go_dungeon(0)
	await _frames(20)
	var p: Player = main.player
	p.invuln_time = 9999.0
	await _shot("3_dungeon_start")
	var target: Node3D
	for e in get_tree().get_nodes_in_group("enemy_team"):
		if not (e is Boss):
			target = e
			break
	p.global_position = target.global_position + Vector3(4, 0.5, 2)
	await _frames(30)
	p.request_skill(1, null)
	await _frames(12)
	await _shot("4_fight")
	p.request_skill(4, null)
	await _frames(25)
	await _shot("5_ult")
	var boss: Boss = main.current_world.boss
	p.global_position = boss.global_position + Vector3(0, 0.5, 6)
	await _frames(60)
	await _shot("6_boss")
