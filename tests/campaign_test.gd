extends Node
## Test de la campagne : joue les 27 quêtes principales et les 12 secondaires de bout en bout,
## vérifie que chaque étape est atteignable et avance, la sauvegarde, les choix et l'épilogue.
## godot --headless --path . res://tests/campaign_test.tscn            (choix 0)
## godot --headless --path . res://tests/campaign_test.tscn -- choice=1

var main: Node
var fails := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("choice="):
			Campaign.auto_choice = int(a.substr(7))
	Campaign.auto_skip = true
	_check_data()
	await _run()
	print("CAMPAIGN TEST OK" if fails == 0 else "CAMPAIGN TEST FAILED (%d)" % fails)
	get_tree().quit(0 if fails == 0 else 1)


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		printerr("ÉCHEC : ", msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Cohérence des données : personnages, zones, boss, objets, niveaux croissants.
func _check_data() -> void:
	var last := 0
	for q in Story.MAIN + Story.SIDE:
		if q.has("act"):
			_check(int(q["level"]) >= last, "niveau décroissant : " + q["id"])
			last = q["level"]
		for st in q["steps"]:
			_check(GameData.ZONES.has(st["zone"]), "zone inconnue : " + q["id"])
			for key in ["say", "intro"]:
				_check_lines(st.get(key, []), q["id"])
			for l in st.get("each", []):
				_check_lines(l, q["id"])
			if st.has("boss"):
				_check(GameData.ENEMIES[st["boss"]].has("patterns"), "boss sans attaques : " + st["boss"])
			for k in st.get("mobs", []) + st.get("guards", []):
				_check(GameData.ENEMIES.has(k), "ennemi inconnu : " + k)
	for k in GameData.ENEMIES:
		for p in GameData.ENEMIES[k].get("patterns", []) + GameData.ENEMIES[k].get("on_phase", {}).values():
			_check(StoryBoss.new().has_method("_do_" + p["id"]), "attaque inconnue : " + p["id"])


func _check_lines(lines: Array, id: String) -> void:
	for l in lines:
		if l is Array:
			_check(Story.SPEAKERS.has(l[0]), "personnage inconnu : %s (%s)" % [l[0], id])


func _wait_load() -> void:
	await _frames(4)
	main.player.invuln_time = 99999.0


func _goto_zone(z: String) -> void:
	if main.current_world is Dungeon or main.current_zone != z:
		main.go_zone(z, "tp")
		await _wait_load()


func _teleport(p: Vector3) -> void:
	main.player.global_position = Vector3(p.x, 0.5, p.z)


func _kill_all(list: Array) -> void:
	for e in list:
		if is_instance_valid(e) and (e as Enemy).alive:
			(e as Enemy).take_damage(1e9, main.player)


func _use_focus() -> bool:
	return main.hud.tracker.trigger()


func _do_step(q: Dictionary) -> void:
	var st := Campaign.current_step(q)
	await _goto_zone(st["zone"])
	var layer := Campaign.layer
	var target := layer.target_pos(q["id"], st)
	_check(target != Vector3.INF, "pas de cible : %s (%s)" % [q["id"], st["type"]])
	match st["type"]:
		"talk", "return":
			_teleport(target + Vector3(0, 0, 1.6))
			await _frames(3)
			_check(_use_focus(), "personnage injoignable : " + q["id"])
		"kill":
			for s in layer._steps[q["id"]]["groups"].duplicate():
				_kill_all(s["enemies"])
			for c in (main.current_world as Region).camps if not st.has("mobs") else []:
				if Campaign.current_step(q) == st:
					_kill_all(c["enemies"])
			if Campaign.current_step(q) == st:
				# Patrouilles : attendre leur retour, loin d'elles.
				_teleport((main.current_world as Region).outpost_pos)
				Engine.time_scale = 6.0
				await _frames(int(QuestLayer.PATROL_RESPAWN * 60 / 6.0) + 20)
				Engine.time_scale = 1.0
		"camps":
			for c in (main.current_world as Region).camps:
				if Campaign.current_step(q) == st:
					_kill_all(c["enemies"])
					await _frames(3)
		"pickup", "use":
			var o: Dictionary = layer._steps[q["id"]]["objects"][0]
			if o["group"]:
				_kill_all(o["group"]["enemies"])
			_teleport(o["pos"] + Vector3(0.9, 0, 0.9))
			await _frames(4)
			if st["type"] == "use":
				_check(_use_focus(), "objet inutilisable : %s, distance %.1f, action %s" % [q["id"], Combat.flat_dist(main.player.global_position, o["pos"]), layer.focus.get("text", "aucune")])
				# Durée variable : les arrêts sur image des coups ralentissent le temps du jeu.
				for i in 600:
					if layer._channel.is_empty():
						break
					await _frames(1)
		"defend":
			_teleport(target)
			await _frames(4)
			for w in int(st["waves"]) + 1:
				if layer._steps.has(q["id"]) and layer._steps[q["id"]].has("defend"):
					_kill_all(layer._steps[q["id"]]["defend"]["enemies"])
				await _frames(3)
		"boss":
			_teleport(target + Vector3(0, 0, 6))
			await _frames(4)
			var b: Enemy = layer._steps[q["id"]]["boss"]
			_check(b.targetable, "boss jamais réveillé : " + st["boss"])
			b.take_damage(1e9, main.player)
			await _frames(3)
		"world_boss":
			(main.current_world as Region).boss.take_damage(1e9, main.player)
			await _frames(3)
		"dungeon":
			_teleport(target + Vector3(0, 0, 2))
			await _frames(4)
			_check(_use_focus(), "donjon fermé : " + q["id"])
			await _wait_load()
			_check(main.current_world is Dungeon, "pas entré dans le donjon : " + q["id"])
			var d: Dungeon = main.current_world
			_check(d.boss is StoryBoss and d.boss.kind == st["boss"], "mauvais boss : " + q["id"])
			_teleport(d.boss.global_position + Vector3(0, 0, 6))
			await _frames(4)
			_check(d.boss.targetable, "boss de donjon jamais réveillé : " + st["boss"])
			d.boss.take_damage(1e9, main.player)
			await _frames(5)
			_check(d.exit_pos != Vector3.INF, "pas de sortie : " + q["id"])
			_teleport(d.exit_pos)
			await _wait_load()
			_check(not (main.current_world is Dungeon), "sortie bloquée : " + q["id"])


func _run() -> void:
	GameState.delete_character()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(5)
	main.class_select.chosen.emit("paladin")
	await _wait_load()
	_check(GameState.campaign["started"], "campagne non démarrée")
	# Toutes les places de quête sont dégagées et loin des avant-postes.
	for id in GameData.ZONES:
		if GameData.ZONES[id]["kind"] != "wild":
			continue
		main.go_zone(id, "tp")
		await _wait_load()
		var r: Region = main.current_world
		_check(r.quest_spots.size() == 10, "points de quête : " + id)
		for p in r.quest_spots + [r.quest_arena]:
			_check(Combat.flat_dist(p, r.outpost_pos) > Region.SAFE_RADIUS, "point de quête dans l'avant-poste : " + id)
	var guard := 0
	while not Campaign.finished() and guard < 400:
		var q := Campaign.main_quest()
		var step0: int = Campaign.progress(q["id"])["step"]
		if step0 == 0 and int(Campaign.progress(q["id"])["count"]) == 0:
			print("%s niv. quête %d, héros %d  %s" % [q["id"], int(q["level"]), GameState.level, q["name"]])
			_check(absi(GameState.level - int(q["level"])) <= 4, "progression décalée : " + q["id"])
		var before := str(GameState.campaign)
		await _do_step(q)
		guard = guard + 1 if str(GameState.campaign) == before else 0
		if guard > 8:
			_check(false, "bloqué sur %s étape %d (%s)" % [q["id"], step0, Campaign.current_step(q)])
			return
		# Aller-retour de sauvegarde au milieu de chaque quête.
		var saved := str(GameState.campaign)
		GameState.save_game()
		GameState.load_game()
		_check(str(GameState.campaign) == saved, "sauvegarde différente : %s\n%s\n%s" % [q["id"], saved, GameState.campaign])
		if fails > 10:
			return
	_check(Campaign.has_flag("kael_epargne") != Campaign.has_flag("kael_mort"), "choix de Kaël")
	_check(Campaign.has_flag("fin_flamme") != Campaign.has_flag("fin_nuit"), "choix final")
	print("campagne terminée, héros niveau ", GameState.level, " drapeaux ", GameState.campaign["flags"])
	# Quêtes secondaires
	Campaign.auto_choice = 0
	for q in Story.SIDE:
		await _goto_zone(q["zone"])
		_check(Campaign.npc_marker(q["giver"], q["zone"]) == "+", "quête non proposée : " + q["id"])
		Campaign.talk(q["giver"], q["zone"])
		_check(Campaign.side_active(q["id"]), "quête non acceptée : " + q["id"])
		var tries := 0
		while Campaign.side_active(q["id"]) and tries < 20:
			tries += 1
			await _do_step(q)
		_check(Campaign.side_done(q["id"]), "quête secondaire bloquée : " + q["id"])
	print("quêtes secondaires : ", GameState.campaign["side_done"].size())
	# Interface : journal, carte, vrai dialogue avec choix
	main.hud._open_journal(false)
	await _frames(3)
	main.hud._open_journal(true)
	await _frames(3)
	main.hud.close_panel()
	Campaign.auto_skip = false
	var got := [""]
	Campaign.play([["maelle", "Test."], ["narr", "Test."], ["hero", "Test."], ["vorhal", "Test."],
		{"choice": [["A", "_a"], ["B", "_b"]]}], func(f: String): got[0] = f)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(main.hud.dialogue.visible and get_tree().paused, "dialogue non affiché")
	main.hud.dialogue._on_skip()
	_check(main.hud.dialogue.visible, "« Passer » a sauté un choix")
	main.hud.dialogue._pick("_b")
	_check(got[0] == "_b" and not get_tree().paused, "choix non renvoyé")
