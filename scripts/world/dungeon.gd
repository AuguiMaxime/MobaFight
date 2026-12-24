class_name Dungeon
extends Node3D
## Construit le donjon à partir du générateur, fait apparaître les monstres, gère le loot.

const ENEMY_WEIGHTS := {"minion": 40.0, "warrior": 25.0, "rogue": 20.0, "mage": 15.0}

var difficulty := 0
var dungeon_seed := 0
var gen := DungeonGenerator.new()
var player_start := Vector3.ZERO
var boss: Boss
var exit_pos := Vector3.INF
var _exit_open := false
var _chest_pos := Vector3.INF
var _chest_opened := false
var _rng := RandomNumberGenerator.new()
var _walls_body: StaticBody3D
var base_level := 0          # niveau minimal (donjon d'une zone de haut niveau)
var bonus_loot := 1.0        # donjon instable : meilleur butin
var title := "Crypte du Roi squelette"
var room_bonus := 0
var story: Dictionary = {}   # étape de campagne : boss, nombre de salles, ambiance
var theme: Dictionary = {}   # teintes et ennemis (Story.THEMES)


func level() -> int:
	return maxi(GameState.level, base_level)


func _init(p_seed: int = 0, p_difficulty: int = 0) -> void:
	dungeon_seed = p_seed if p_seed != 0 else randi()
	difficulty = p_difficulty


func _ready() -> void:
	_rng.seed = dungeon_seed
	theme = Story.THEMES[story.get("theme", "crypte")] if not story.is_empty() else {}
	var room_count := int(story["rooms"]) if not story.is_empty() else 7 + difficulty + room_bonus
	gen.generate(dungeon_seed, room_count)
	_build_geometry()
	_populate()
	player_start = gen.room_center(gen.start_room) + Vector3(0, 0.5, 0)
	Events.boss_defeated.connect(_on_boss_defeated)


# ------------------------------------------------------------------ Géométrie
func _build_geometry() -> void:
	# Sol de collision unique.
	var ground := StaticBody3D.new()
	ground.collision_layer = 1
	var gcs := CollisionShape3D.new()
	var gbox := BoxShape3D.new()
	gbox.size = Vector3(400, 1, 400)
	gcs.shape = gbox
	gcs.position = Vector3(60, -0.5, 60)
	ground.add_child(gcs)
	add_child(ground)

	_walls_body = StaticBody3D.new()
	_walls_body.collision_layer = 1
	add_child(_walls_body)

	var floor_scene := _scene("floor_tile_large.glb")
	var dirt_scene := _scene("floor_dirt_large.glb")
	var wall_scene := _scene("wall.glb")
	var torch_scene := _scene("torch_mounted.glb")
	for t in gen.floor_tiles:
		var tile: Vector2i = t
		var pos := gen.tile_pos(tile)
		var use_dirt: bool = gen.floor_tiles[tile] == "corridor" or _rng.randf() < 0.12
		var ft := _place(dirt_scene if use_dirt else floor_scene, pos, 0.0)
		if ft:
			ModelUtil.tint_shared(ft, "dirt" if use_dirt else "tile", theme.get("tile", Color(0.72, 0.64, 0.62)))
		# Murs sur les bords sans voisin.
		var sides := [[Vector2i(0, -1), Vector3(0, 0, -2), 0.0, true],
			[Vector2i(0, 1), Vector3(0, 0, 2), 0.0, false],
			[Vector2i(-1, 0), Vector3(-2, 0, 0), PI * 0.5, true],
			[Vector2i(1, 0), Vector3(2, 0, 0), PI * 0.5, true]]
		for s in sides:
			if gen.floor_tiles.has(tile + s[0]):
				continue
			var wpos: Vector3 = pos + s[1]
			var w := _place(wall_scene, wpos, s[2])
			if w and not theme.is_empty():
				ModelUtil.tint_shared(w, "wall", Color(theme["tile"]).lerp(Color.WHITE, 0.35))
			if w and not s[3]:
				# Murs côté caméra abaissés pour garder la vue dégagée.
				w.scale = Vector3(1, 0.25, 1)
			_add_wall_collision(wpos, s[2])
			if s[0] == Vector2i(0, -1) and gen.floor_tiles[tile] == "room" and _rng.randf() < 0.3:
				_place(torch_scene, wpos + Vector3(0, 2.2, 0.5), 0.0)
				Props.flame(self, wpos + Vector3(0, 3.05, 0.75), 0.55, theme.get("fire", Color(1.0, 0.55, 0.15)), true)
	# Lumière d'ambiance par salle (faible) + braseros.
	for r in gen.rooms:
		var center := gen.room_center(r)
		var l := OmniLight3D.new()
		l.light_color = theme.get("light", Color(0.85, 0.55, 0.4)) if r != gen.boss_room else Color(0.9, 0.3, 0.25)
		l.light_energy = 0.7
		l.omni_range = 15.0
		l.position = center + Vector3(0, 7, 0)
		add_child(l)
		if r == gen.boss_room:
			for p in [Vector3(-4, 0, -4), Vector3(4, 0, -4), Vector3(-4, 0, 4), Vector3(4, 0, 4)]:
				Props.brazier(self, center + p, 1.15, Color(1.0, 0.35, 0.1))
		else:
			var side := 1.0 if _rng.randf() < 0.5 else -1.0
			Props.brazier(self, center + Vector3(5.0 * side, 0, -5.0), 1.0, theme.get("fire", Color(1.0, 0.5, 0.15)))
			if _rng.randf() < 0.6:
				Props.brazier(self, center + Vector3(-5.0 * side, 0, 5.0), 1.0, theme.get("fire", Color(1.0, 0.5, 0.15)))


func _scene(file: String) -> PackedScene:
	var path := GameData.DUNGEON_DIR + file
	if ResourceLoader.exists(path):
		return load(path)
	return null


func _place(ps: PackedScene, pos: Vector3, rot_y: float) -> Node3D:
	if ps == null:
		return null
	var n: Node3D = ps.instantiate()
	n.position = pos
	n.rotation.y = rot_y
	add_child(n)
	return n


func _add_wall_collision(pos: Vector3, rot_y: float) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(4.0, 4.0, 1.0)
	cs.shape = b
	cs.position = pos + Vector3(0, 2, 0)
	cs.rotation.y = rot_y
	_walls_body.add_child(cs)


func _add_prop(file: String, pos: Vector3, radius: float) -> void:
	var n := _place(_scene(file), pos, _rng.randf() * TAU)
	if n == null:
		return
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = 2.0
	cs.shape = c
	cs.position = pos + Vector3(0, 1, 0)
	_walls_body.add_child(cs)


# ------------------------------------------------------------------ Contenu
func _populate() -> void:
	var lvl := level()
	for r in gen.rooms:
		var center := gen.room_center(r)
		# Décor dans les coins.
		for corner in [Vector3(-7, 0, -7), Vector3(7, 0, -7), Vector3(-7, 0, 7), Vector3(7, 0, 7)]:
			if _rng.randf() < 0.45:
				var props := ["barrel_large.glb", "crates_stacked.glb", "box_large.glb", "rubble_large.glb"]
				_add_prop(props[_rng.randi() % props.size()], center + corner, 0.9)
		Props.debris(self, center, _rng.randi_range(3, 7), 7.5, _rng)
		if r == gen.start_room:
			continue
		if r == gen.boss_room:
			boss = StoryBoss.new() if not story.is_empty() else Boss.new()
			boss.setup(story.get("boss", "skeleton_king"), lvl + 1, difficulty)
			boss.position = center + Vector3(0, 0.5, 0)
			add_child(boss)
			boss.died.connect(_on_enemy_died)
			for p in [Vector3(-6, 0, -6), Vector3(6, 0, -6), Vector3(-6, 0, 6), Vector3(6, 0, 6)]:
				_add_prop("pillar.glb", center + p, 0.8)
			var shrine := Props.model("shrine_candles.gltf")
			if shrine:
				shrine.position = center + Vector3(0, 0, -7.5)
				shrine.scale = Vector3.ONE * 1.4
				add_child(shrine)
			for x in [-2.5, 2.5]:
				var cof := Props.model("coffin_decorated.gltf")
				if cof:
					cof.position = center + Vector3(x, 0, -7.0)
					cof.rotation.y = 0.2 * signf(x)
					add_child(cof)
			continue
		if r == gen.treasure_room:
			_chest_pos = center
			_place(_scene("chest_gold.glb"), center, 0.0)
			for i in 2:
				spawn_enemy(_pick_enemy(), center + Vector3(_rng.randf_range(-5, 5), 0.5, _rng.randf_range(-5, 5)), false)
			continue
		var count := 3 + difficulty + _rng.randi_range(0, 3)
		var elite_idx := _rng.randi_range(0, count - 1) if _rng.randf() < 0.3 + 0.1 * difficulty else -1
		for i in count:
			var off := Vector3(_rng.randf_range(-6, 6), 0.5, _rng.randf_range(-6, 6))
			spawn_enemy(_pick_enemy(), center + off, i == elite_idx)


func _pick_enemy() -> String:
	var weights: Dictionary = theme.get("enemies", ENEMY_WEIGHTS)
	var total := 0.0
	for k in weights:
		total += weights[k]
	var x := _rng.randf() * total
	for k in weights:
		x -= weights[k]
		if x <= 0.0:
			return k
	return "minion"


func spawn_enemy(kind: String, pos: Vector3, elite: bool) -> Enemy:
	var e := SpecialEnemy.make(kind)
	e.setup(kind, level(), difficulty, elite)
	e.position = pos
	e.rotation.y = randf() * TAU
	add_child(e)
	e.died.connect(_on_enemy_died)
	return e


func _on_enemy_died(a: Actor) -> void:
	var e := a as Enemy
	if e == null:
		return
	Events.enemy_killed.emit(e)
	GameState.add_xp(e.xp_value)
	var diff: Dictionary = GameData.DIFFICULTIES[difficulty]
	var loot_mult: float = float(diff["loot"]) * bonus_loot
	var ilvl: int = level() + int(diff["ilvl"]) + (2 if e.is_boss else 0)
	var pos := e.global_position
	pos.y = 0.0
	# Or
	if randf() < 0.6 or e.is_elite or e.is_boss:
		var g := int((3 + e.level * 2) * randf_range(0.7, 1.3) * (4.0 if e.is_elite else 1.0) * (15.0 if e.is_boss else 1.0))
		LootDrop.drop_gold(self, pos, g)
	# Objets
	var drops := 0
	var min_r := 0
	if e.is_boss:
		drops = 4
		min_r = 2
	elif e.is_elite:
		drops = 2
		min_r = 1
	elif randf() < 0.22:
		drops = 1
	for i in drops:
		var r := min_r if i == 0 else 0
		LootDrop.drop_item(self, pos, ItemFactory.random_item(ilvl, loot_mult * (2.0 if e.is_elite or e.is_boss else 1.0), r))
	if e.is_boss and difficulty >= 2 and randf() < 0.5:
		LootDrop.drop_item(self, pos, ItemFactory.random_item(ilvl, loot_mult, 4))


func _on_boss_defeated() -> void:
	exit_pos = gen.room_center(gen.boss_room) + Vector3(0, 0, -4)
	_exit_open = true
	var portal := Node3D.new()
	portal.position = exit_pos
	add_child(portal)
	var d := Fx.disc(1.8, Color(0.3, 0.7, 1.0), 0.6)
	d.position = Vector3(0, 0.08, 0)
	portal.add_child(d)
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.6
	cm.bottom_radius = 1.8
	cm.height = 5.0
	beam.mesh = cm
	beam.material_override = Fx.mat(Color(0.3, 0.7, 1.0), true, 0.25)
	beam.position = Vector3(0, 2.5, 0)
	portal.add_child(beam)
	var swirl := Fx.particles(Vector3.ZERO, {"one_shot": false, "attach": true, "amount": 40, "life": 1.4, "speed": 2.2,
		"speed_min": 0.8, "tex": "spark", "color": Color(0.5, 0.85, 1.0), "size": 0.16, "dir": Vector3.UP, "spread": 10.0,
		"gravity": Vector3(0, 1.0, 0), "explosive": 0.0, "ring": 1.6, "damping": 0.2})
	portal.add_child(swirl)
	var pl := OmniLight3D.new()
	pl.light_color = Color(0.4, 0.75, 1.0)
	pl.light_energy = 2.5
	pl.omni_range = 8.0
	pl.position = Vector3(0, 2, 0)
	portal.add_child(pl)
	var lbl := Label3D.new()
	lbl.font = UiKit.title_bold
	lbl.text = "Sortie"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 48
	lbl.outline_size = 12
	lbl.pixel_size = 0.008
	lbl.position = Vector3(0, 3.2, 0)
	portal.add_child(lbl)
	Events.notify("%s : vaincu ! Un portail s'ouvre." % boss.display_name, Color(0.5, 0.9, 1.0))


func _process(_delta: float) -> void:
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var p: Player = players[0]
	if not p.alive:
		return
	if _chest_pos != Vector3.INF and not _chest_opened and Combat.flat_dist(p.global_position, _chest_pos) < 2.5:
		_chest_opened = true
		var diff: Dictionary = GameData.DIFFICULTIES[difficulty]
		for i in 3:
			LootDrop.drop_item(self, _chest_pos + Vector3(0, 0, 2), ItemFactory.random_item(level() + int(diff["ilvl"]), diff["loot"] * 2.0, 1 if i == 0 else 0))
		LootDrop.drop_gold(self, _chest_pos + Vector3(0, 0, 2), 20 + level() * 8)
		Events.notify("Coffre au trésor !", Color(1, 0.85, 0.2))
	if _exit_open and Combat.flat_dist(p.global_position, exit_pos) < 1.8:
		_exit_open = false
		Events.dungeon_exit_reached.emit()
