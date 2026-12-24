extends Node
## Test de fumée : lance chaque classe en ville et en donjon, utilise tous les sorts,
## tue le boss, ouvre tous les panneaux. Lancer :
## godot --headless --path . res://tests/smoke_test.tscn

var main: Node


func _ready() -> void:
	Campaign.auto_skip = true
	await _run()
	print("SMOKE TEST OK")
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _run() -> void:
	GameState.delete_character()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(5)
	for cid in GameData.CLASS_ORDER:
		print("--- classe ", cid)
		if main.class_select:
			main.class_select.chosen.emit(cid)
		await _frames(10)
		var p: Player = main.player
		assert(p != null)
		# Ville : sorts sur le mannequin
		for slot in [1, 2, 3, 4]:
			p.request_skill(slot, null)
			await _frames(40)
		p.attack_held = true
		await _frames(60)
		p.attack_held = false
		p.request_dash()
		p.use_potion()
		# Panneaux
		for k in ["merchant", "forge", "stash", "portal"]:
			main.hud.open_station(k)
			await _frames(2)
			main.hud.close_panel()
		main.hud._open_inventory()
		await _frames(2)
		main.hud.close_panel()
		main.hud._open_talents()
		await _frames(2)
		main.hud.close_panel()
		main.hud._open_menu()
		await _frames(2)
		main.hud.close_panel()
		# Donjon
		main.go_dungeon(0)
		await _frames(10)
		p = main.player
		p.invuln_time = 9999.0
		var d: Dungeon = main.current_world
		print("salles: ", d.gen.rooms.size(), " ennemis: ", get_tree().get_nodes_in_group("enemy_team").size())
		# Téléporte près d'un ennemi et se bat
		var enemies := get_tree().get_nodes_in_group("enemy_team")
		var target: Node3D = null
		for e in enemies:
			if not (e is Boss):
				target = e
				break
		if target:
			p.global_position = target.global_position + Vector3(2, 0.5, 0)
		p.attack_held = true
		for slot in [1, 2, 3, 4]:
			p.cooldowns.clear()
			p.mana = p.max_mana
			p.request_skill(slot, Vector2(0.5, -0.5))
			await _frames(45)
		await _frames(120)
		p.attack_held = false
		p.hp = p.max_hp
		# Boss
		var boss: Boss = d.boss
		p.global_position = boss.global_position + Vector3(3, 0.5, 0)
		p.attack_held = true
		await _frames(200)
		boss.take_damage(boss.hp * 0.5, p)
		await _frames(120)
		boss.take_damage(boss.hp * 0.6, p)
		await _frames(200)
		p.hp = p.max_hp
		boss.take_damage(99999, p)
		await _frames(30)
		p.attack_held = false
		# Ramasse le loot
		for l in d.get_children():
			if is_instance_valid(l) and l is LootDrop:
				p.global_position = l.global_position + Vector3(0, 0.5, 0)
				await _frames(30)
		print("timescale ", Engine.time_scale, " loot ", d.get_children().filter(func(c): return c is LootDrop).size())
		print("vivant: ", p.alive, " boss mort: ", not boss.alive if is_instance_valid(boss) else true)
		print("inventaire: ", GameState.inventory.size(), " or: ", GameState.gold, " niveau: ", GameState.level)
		if not GameState.inventory.is_empty():
			GameState.equip(GameState.inventory[0])
		GameState.upgrade(GameState.equipment["weapon"])
		p.global_position = d.exit_pos + Vector3(0, 0.5, 0)
		await _frames(20)
		# Retour en ville via le portail
		await _frames(10)
		print("difficulté max: ", GameState.max_difficulty)
		# Mort
		main.player.invuln_time = 0.0
		main.player.take_damage(999999, null)
		await _frames(120)
		main.hud.close_panel()
		main._on_new_character()
		await _frames(5)
