extends Node
## Test du monde ouvert : capitale -> Bois des Cendres -> Marches de Braise, camps, coffres,
## donjon depuis la zone, mort (or + usure) et réparation.
## godot --headless --path . res://tests/world_test.tscn

var main: Node


func _ready() -> void:
	await _run()
	await _run_v06()
	print("WORLD TEST OK")
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _run() -> void:
	GameState.delete_character()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(5)
	main.class_select.chosen.emit("mage")
	await _frames(10)
	assert(main.current_world is Town)
	# Sortie ouest de la capitale
	var p: Player = main.player
	await _frames(70)
	p.global_position = (main.current_world as Town).gate_pos + Vector3(0, 0.5, 0)
	await _frames(10)
	assert(main.current_world is Region)
	var r: Region = main.current_world
	assert(r.zone_id == "bois_cendres")
	print("zone ", r.zone_id, " camps ", r.camps.size(), " coffres ", r.chests.size(), " ennemis ", get_tree().get_nodes_in_group("enemy_team").size())
	print("départ ", r.player_start, " donjon ", r.dungeon_pos)
	# Nettoyer un camp
	p = main.player
	p.invuln_time = 9999.0
	var c: Dictionary = r.camps[0]
	for e in c["enemies"]:
		(e as Enemy).take_damage(99999.0, p)
	await _frames(40)
	assert(c["cleared"])
	print("camp nettoyé OK")
	# Coffre
	p.global_position = r.chests[0]["pos"] + Vector3(0, 0.5, 0.5)
	await _frames(5)
	assert(r.chests[0]["opened"])
	print("coffre OK")
	# Laisse ennemi poursuivre puis rentrer (laisse)
	var e2: Enemy = r.camps[1]["enemies"][0]
	p.global_position = e2.home + Vector3(Region.LEASH + 6.0, 0.5, 0)
	await _frames(40)
	e2.global_position = e2.home + Vector3(Region.LEASH + 3.0, 0.5, 0)
	await _frames(5)
	assert(e2._returning)
	print("laisse OK")
	# Vers les Marches de Braise
	await _frames(70)
	p.global_position = r.gates["north"]["trigger"] + Vector3(0, 0.5, 0)
	await _frames(10)
	r = main.current_world
	assert(r.zone_id == "marches_braise")
	print("zone 2 OK, danger: ", GameData.zone_danger("marches_braise", GameState.level)["name"])
	# Donjon depuis la zone, puis sortie -> retour à l'entrée
	main.go_dungeon(0)
	await _frames(10)
	assert(main.current_world is Dungeon)
	Events.dungeon_exit_reached.emit()
	await _frames(10)
	assert(main.current_world is Region and (main.current_world as Region).zone_id == "marches_braise")
	r = main.current_world
	assert(Combat.flat_dist(main.player.global_position, r.dungeon_pos) < 5.0)
	print("retour de donjon OK")
	# Mort : or + usure
	GameState.gold = 1000
	p = main.player
	p.take_damage(999999.0, null)
	await _frames(5)
	assert(GameState.gold == 900)
	var w: Dictionary = GameState.equipment["weapon"]
	assert(float(w["dur"]) < 100.0)
	print("mort: or ", GameState.gold, " usure arme ", w["dur"], " réparation ", GameState.repair_cost())
	assert(GameState.repair_all())
	assert(float(w["dur"]) == 100.0)
	print("réparation OK")
	await _frames(100)
	main.hud.close_panel()
	main.go_town()
	await _frames(10)
	assert(main.current_world is Town)


## v0.6 : avant-postes, téléporteurs, récolte, artisanat, boss du monde.
func _run_v06() -> void:
	main.go_zone("bois_cendres", "capital")
	await _frames(10)
	var r: Region = main.current_world
	var p: Player = main.player
	p.invuln_time = 9999.0
	assert(r.outpost_pos != Vector3.INF)
	assert(Region.is_safe(r.outpost_pos))
	# Découverte de l'avant-poste
	await _frames(70)
	p.global_position = r.outpost_pos + Vector3(0, 0.5, 4)
	await _frames(5)
	assert(GameState.discovered.has("bois_cendres"))
	print("avant-poste découvert OK")
	# Récolte
	var n: Dictionary = r.nodes[0]
	var before := int(GameState.resources[n["kind"]])
	p.global_position = n["pos"] + Vector3(0.8, 0.5, 0.8)
	await _frames(90)
	assert(int(GameState.resources[n["kind"]]) > before and not n["ready"])
	print("récolte OK : ", GameState.resources)
	# Artisanat + potion
	GameState.resources = {"wood": 50, "ore": 50, "herb": 50}
	GameState.gold = 1000
	var it := GameState.craft(GameData.CRAFT_RECIPES[0])
	assert(not it.is_empty() and int(it["rarity"]) >= 1)
	GameState.potions = 0
	assert(GameState.brew_potion() and GameState.potions == 1)
	print("artisanat OK : ", ItemFactory.display_name(it))
	# Boss du monde
	assert(r.boss_alive())
	var b := r.boss
	print("boss du monde : ", b.display_name, " niv ", b.level)
	b.take_damage(9999999.0, p)
	await _frames(10)
	assert(not r.boss_alive())
	print("boss du monde vaincu OK")
	# Téléporteur vers la capitale puis vers l'avant-poste
	main.hud._open_teleport()
	await _frames(2)
	main.hud.close_panel()
	main.go_zone("capital", "tp")
	await _frames(10)
	assert(main.current_world is Town)
	main.go_zone("bois_cendres", "tp")
	await _frames(10)
	r = main.current_world
	assert(Combat.flat_dist(main.player.global_position, r.teleport_pos) < 5.0)
	print("téléporteur OK")
	# Panneaux
	for k in ["outpost", "teleport", "forge", "merchant"]:
		main.hud.open_station(k)
		await _frames(2)
		main.hud.close_panel()
