extends Node
## Équilibrage des boss de la campagne : un robot sans esquive attaque chaque boss au niveau conseillé.
## Affiche la durée du combat et les dégâts subis (en barres de vie). Pas de réussite ni d'échec.
## godot --headless --fixed-fps 60 --path . res://tests/boss_balance.tscn -- class=mage

const TIMEOUT := 150.0
var cid := "paladin"


func _ready() -> void:
	Campaign.auto_skip = true
	seed(7)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("class="):
			cid = a.substr(6)
	for q in Story.MAIN:
		for st in q["steps"]:
			if st.has("boss"):
				await _fight(st["boss"], int(q["level"]))
	get_tree().quit()


func _equip(lvl: int) -> void:
	GameState.new_character(cid)
	GameState.level = lvl
	GameState.equipment = {}
	for s in GameData.SLOTS:
		GameState.equipment[s] = ItemFactory.create_item(lvl, 2 if s in ["weapon", "chest"] else 1, s)
	var pts := lvl - 1
	for t in GameData.talents_for(cid):
		var r := mini(3, pts)
		GameState.talents[t["id"]] = r
		pts -= r


func _fight(kind: String, lvl: int) -> void:
	_equip(lvl)
	var w := Node3D.new()
	add_child(w)
	Fx.world = w
	var ground := StaticBody3D.new()
	ground.collision_layer = 1
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	ground.add_child(cs)
	w.add_child(ground)
	var p := Player.new()
	p.position = Vector3(0, 0.5, 7)
	w.add_child(p)
	var b := StoryBoss.new()
	b.setup(kind, lvl + 1, 0, false)
	b.position = Vector3(0, 0.5, 0)
	b.home = Vector3.ZERO
	b.aggro = true
	w.add_child(b)
	var t := 0.0
	var taken := 0.0
	p.attack_held = true
	while b.alive and t < TIMEOUT:
		Engine.time_scale = 1.0
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if not is_instance_valid(b) or not b.alive:
			break
		taken += p.max_hp - p.hp
		p.hp = p.max_hp
		# Avance vers la cible la plus proche (les balises comptent) si elle est hors de portée.
		var foe := Combat.nearest(p.team, p.global_position, 40.0)
		if foe == null:
			foe = b
		var reach := 2.0 if p.cdef["melee"] else 8.0
		p.set_meta("touch_move", true)
		p.input_move = Vector2.ZERO
		if foe and Combat.flat_dist(foe.global_position, p.global_position) - foe.body_radius > reach:
			var to := foe.global_position - p.global_position
			p.input_move = Vector2(to.x, to.z).normalized()
		p.attack_held = p.input_move == Vector2.ZERO
		for s in [1, 2, 3, 4]:
			if p.skill_ready(s) and p._queued.is_empty() and Engine.get_physics_frames() % 20 == 0:
				p.request_skill(s, null)
				break
	if t >= TIMEOUT and is_instance_valid(b):
		print("  temps écoulé : PV %.0f %%, distance %.0f m, visable %s, verrou %.1f, serviteurs %d" % [100.0 * b.hp / b.max_hp,
			Combat.flat_dist(p.global_position, b.global_position), b.targetable, b.action_lock, Combat.foes_of(p.team).size() - 1])
	print("%-9s %-16s niv %2d  durée %5.1f s  dégâts subis %4.1f barres" % [cid, kind, lvl, t, taken / p.max_hp])
	w.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
