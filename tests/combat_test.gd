extends Node
## Test du ressenti combat (v0.4) : dash à charges, invincibilité, annulation, titube, écrasement.
## godot --headless --path . res://tests/combat_test.tscn

var main: Node


func _ready() -> void:
	await _run()
	print("COMBAT TEST OK")
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _run() -> void:
	GameState.delete_character()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(5)
	main.class_select.chosen.emit("warrior")
	await _frames(10)
	main.go_dungeon(0)
	await _frames(10)
	var p: Player = main.player
	# Dash à charges
	assert(p.dash_charges == Player.DASH_CHARGES)
	p.request_dash()
	assert(p.invuln_time > 0.0)
	await _frames(2)
	p.request_dash()
	assert(p.dash_charges == 0)
	p.request_dash()   # refusé : plus de charge
	assert(p.dash_charges == 0)
	await _frames(int(Player.DASH_RECHARGE * 60.0) + 5)
	assert(p.dash_charges >= 1)
	print("dash charges OK")
	# Invincibilité : aucun dégât pendant le dash
	var e: Enemy = null
	for n in get_tree().get_nodes_in_group("enemy_team"):
		if n is Enemy and not (n is Boss):
			e = n
			break
	assert(e != null)
	p.request_dash()
	var hp0 := p.hp
	p.take_damage(50.0, e)
	assert(p.hp == hp0)
	print("i-frames OK")
	await _frames(30)
	# Attaque : le dash annule l'élan (pas de frappe) ; un sort coupe l'attaque.
	e.global_position = p.global_position + Vector3(1.5, 0, 0)
	e.aggro = true
	await _frames(2)
	p.attack_held = true
	await _frames(2)
	p.attack_held = false
	assert(p._action_kind == "attack")
	var serial: int = p._action_serial
	p.dash_charges = Player.DASH_CHARGES
	p.request_dash()
	assert(p._action_serial != serial and p._action_kind == "")
	print("annulation par dash OK")
	await _frames(40)
	p.cooldowns.clear()
	p.mana = p.max_mana
	p.attack_held = true
	await _frames(3)
	p.attack_held = false
	p.request_skill(1, null)
	await _frames(2)
	assert(p._queued.is_empty())
	print("annulation par sort OK")
	await _frames(60)
	# Titube : une frappe interrompt l'attaque ennemie
	if e.alive:
		e.is_elite = false   # une élite encaisse sans tituber
		e._start_attack()
		var s0: int = e._attack_serial
		e.take_damage(1.0, p)
		assert(e._attack_serial != s0)
		print("titube OK")
	# Écrasement contre un mur : recul fort vers un mur
	var hp_before := e.hp
	if e.alive:
		var q := PhysicsRayQueryParameters3D.create(e.global_position + Vector3(0, 1, 0), e.global_position + Vector3(30, 1, 0), 1)
		var hit := get_viewport().world_3d.direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			e.global_position = Vector3(hit["position"].x - 1.0, e.global_position.y, e.global_position.z)
			await _frames(2)
			e.knockback(Vector3(1, 0, 0), 14.0)
			await _frames(20)
			print("écrasé: ", e.hp < hp_before)
	print("timescale ", Engine.time_scale)
