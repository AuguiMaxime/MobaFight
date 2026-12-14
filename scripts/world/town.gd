class_name Town
extends Node3D
## Ville (hub) : marchand, forgeron, coffre, portail des donjons, mannequin d'entraînement.

signal station_entered(kind: String)

const SIZE := 7   # dalles de 4 m
var player_start := Vector3(0, 0.5, 6)
var stations := {
	"merchant": {"pos": Vector3(-9, 0, -6), "label": "Marchand"},
	"forge": {"pos": Vector3(9, 0, -6), "label": "Forgeron"},
	"stash": {"pos": Vector3(-9, 0, 6), "label": "Coffre"},
	"portal": {"pos": Vector3(0, 0, -10), "label": "Portail des donjons"},
}
var _inside := {}
var _body: StaticBody3D


func _ready() -> void:
	var ground := StaticBody3D.new()
	ground.collision_layer = 1
	var gcs := CollisionShape3D.new()
	var gbox := BoxShape3D.new()
	gbox.size = Vector3(200, 1, 200)
	gcs.shape = gbox
	gcs.position = Vector3(0, -0.5, 0)
	ground.add_child(gcs)
	add_child(ground)
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	add_child(_body)

	var half := SIZE / 2
	for x in range(-half, half + 1):
		for z in range(-half, half + 1):
			var edge := absi(x) == half or absi(z) == half
			_place("floor_dirt_large.glb" if edge else "floor_tile_large.glb", Vector3(x * 4, 0, z * 4), 0.0)
			if z == -half:
				_wall(Vector3(x * 4, 0, z * 4 - 2), 0.0, false)
			if z == half:
				_wall(Vector3(x * 4, 0, z * 4 + 2), 0.0, true)
			if x == -half:
				_wall(Vector3(x * 4 - 2, 0, z * 4), PI * 0.5, false)
			if x == half:
				_wall(Vector3(x * 4 + 2, 0, z * 4), PI * 0.5, false)

	# Marchand
	var m: Vector3 = stations["merchant"]["pos"]
	_place("table_medium.glb", m, 0.0)
	_prop("barrel_large.glb", m + Vector3(-2.5, 0, -1.5))
	_prop("barrel_large.glb", m + Vector3(2.5, 0, -1.5))
	# Forgeron
	var f: Vector3 = stations["forge"]["pos"]
	_prop("crates_stacked.glb", f + Vector3(2.5, 0, -1.5))
	_prop("box_large.glb", f + Vector3(-2.5, 0, -1.5))
	_place("column.glb", f, 0.0)
	var fire := OmniLight3D.new()
	fire.light_color = Color(1.0, 0.5, 0.2)
	fire.light_energy = 2.0
	fire.omni_range = 6.0
	fire.position = f + Vector3(0, 1.5, 0)
	add_child(fire)
	# Coffre
	_place("chest.glb", stations["stash"]["pos"], 0.0)
	# Portail
	var p: Vector3 = stations["portal"]["pos"]
	_prop("pillar.glb", p + Vector3(-3, 0, 0))
	_prop("pillar.glb", p + Vector3(3, 0, 0))
	var d := Fx.disc(2.0, Color(0.5, 0.3, 1.0), 0.6)
	d.position = p + Vector3(0, 0.08, 0)
	add_child(d)
	var pl := OmniLight3D.new()
	pl.light_color = Color(0.6, 0.4, 1.0)
	pl.light_energy = 2.5
	pl.omni_range = 7.0
	pl.position = p + Vector3(0, 2, 0)
	add_child(pl)
	# Bannières
	for bx in [-6, 6]:
		_place("banner_red.glb", Vector3(bx, 0, -SIZE * 2 - 1.5), 0.0)

	for k in stations:
		var lbl := Label3D.new()
		lbl.text = stations[k]["label"]
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 56
		lbl.outline_size = 14
		lbl.pixel_size = 0.008
		lbl.modulate = Color(1, 0.9, 0.6)
		lbl.position = stations[k]["pos"] + Vector3(0, 3.0, 0)
		add_child(lbl)
		var ring := Fx.disc(1.6, Color(1, 0.85, 0.4), 0.18)
		ring.position = stations[k]["pos"] + Vector3(0, 0.06, 2.2)
		add_child(ring)
		stations[k]["trigger"] = stations[k]["pos"] + Vector3(0, 0, 2.2)

	# Mannequin d'entraînement
	var dummy := Enemy.new()
	dummy.setup("warrior", 1, 0)
	dummy.dummy = true
	dummy.max_hp = 5000
	dummy.hp = 5000
	dummy.display_name = "Mannequin"
	dummy.position = Vector3(8, 0.5, 5)
	add_child(dummy)
	var dl := Label3D.new()
	dl.text = "Mannequin"
	dl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	dl.font_size = 40
	dl.outline_size = 10
	dl.pixel_size = 0.008
	dl.position = Vector3(8, 3.2, 5)
	add_child(dl)



func _place(file: String, pos: Vector3, rot: float) -> Node3D:
	var path := GameData.DUNGEON_DIR + file
	if not ResourceLoader.exists(path):
		return null
	var n: Node3D = (load(path) as PackedScene).instantiate()
	n.position = pos
	n.rotation.y = rot
	add_child(n)
	return n


func _prop(file: String, pos: Vector3) -> void:
	_place(file, pos, randf() * TAU)
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = 0.9
	c.height = 2.0
	cs.shape = c
	cs.position = pos + Vector3(0, 1, 0)
	_body.add_child(cs)


func _wall(pos: Vector3, rot: float, low: bool) -> void:
	var w := _place("wall.glb", pos, rot)
	if w and low:
		w.scale = Vector3(1, 0.25, 1)
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(4, 4, 1)
	cs.shape = b
	cs.position = pos + Vector3(0, 2, 0)
	cs.rotation.y = rot
	_body.add_child(cs)


func _process(_delta: float) -> void:
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var p: Node3D = players[0]
	for k in stations:
		var near := Combat.flat_dist(p.global_position, stations[k]["trigger"]) < 1.6
		if near and not _inside.get(k, false):
			station_entered.emit(k)
		_inside[k] = near
