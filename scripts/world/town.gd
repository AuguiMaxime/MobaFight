class_name Town
extends Node3D
## Ville (hub) : marchand, forgeron, coffre, portail des donjons, mannequin d'entraînement.

signal station_entered(kind: String)
signal travel_requested(zone_id: String)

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
var arrive_from := ""
var gates := {}                           # dir -> {pos, zone} : sorties vers le monde ouvert
const GATE_DIRS := {"west": Vector3(-1, 0, 0), "east": Vector3(1, 0, 0), "south": Vector3(0, 0, 1), "north": Vector3(0, 0, -1)}
var _gate_armed := false
var teleport_pos := Vector3(-4.5, 0, 10.5)
# Maisons de la capitale, hors de l'enceinte du hub.
const HOUSES := [["building_castle_red.gltf", Vector3(0, 0, -30), 3.2, 0.0], ["building_tavern_red.gltf", Vector3(-19, 0, -21), 4.2, 0.6],
	["building_market_red.gltf", Vector3(18, 0, -21), 4.2, -0.5], ["building_church_red.gltf", Vector3(-27, 0, -9), 4.0, 1.2],
	["building_home_A_red.gltf", Vector3(25, 0, -6), 4.6, -1.3], ["building_home_B_red.gltf", Vector3(-25, 0, 10), 4.6, 1.6],
	["building_windmill_red.gltf", Vector3(26, 0, 12), 4.0, -1.8], ["building_blacksmith_red.gltf", Vector3(10, 0, -27), 4.0, 0.2],
	["building_home_A_red.gltf", Vector3(-10, 0, -27), 4.6, 0.1], ["building_well_red.gltf", Vector3(-20, 0, 18), 4.0, 0.0]]


func _ready() -> void:
	UiKit.fonts()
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

	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	# Sol : terre battue, place pavée au centre et chemin vers le portail.
	for x in range(-6, 7):
		for z in range(-6, 7):
			var paved := (absi(x) <= 1 and absi(z) <= 1) or (x == 0 and z < 0 and z >= -3)
			var tile_file := "floor_tile_large.glb" if paved else "floor_dirt_large.glb"
			var tile := _place(tile_file, Vector3(x * 4, 0, z * 4), 0.0)
			if tile:
				ModelUtil.tint_shared(tile, tile_file, Color(0.62, 0.5, 0.45) if not paved else Color(0.75, 0.66, 0.62))
	for i in 14:
		var path := Props.model("path_A.gltf" if i % 2 == 0 else "path_B.gltf")
		if path:
			path.position = Vector3(rng.randf_range(-1.2, 1.2) + (-9.0 if i < 7 else 9.0), 0.01, -4.0 + (i % 7) * 1.9 - 6.0)
			path.rotation.y = rng.randf() * TAU
			add_child(path)
	# Clôtures (limite jouable) + collisions invisibles.
	var lim := 15.0
	var links: Dictionary = GameData.zone_def(GameData.CAPITAL)["links"]
	for dir in links:
		gates[dir] = {"pos": GATE_DIRS[dir] * (lim + 2.5), "zone": links[dir]}
	for i in range(-3, 4):
		var t := i * 4.0
		if not (i == 0 and gates.has("north")):
			_deco("fence.gltf", Vector3(t, 0, -lim), 0.0)
		if not (i == 0 and gates.has("west")):
			_deco("fence.gltf", Vector3(-lim, 0, t), PI * 0.5)
		if not (i == 0 and gates.has("east")):
			_deco("fence.gltf", Vector3(lim, 0, t), PI * 0.5)
		if absi(i) >= 1:
			var low := _deco("fence.gltf", Vector3(t, 0, lim), 0.0)
			if low:
				low.scale = Vector3(1, 0.45, 1)
	for c in [Vector3(-lim, 0, -lim), Vector3(lim, 0, -lim), Vector3(-lim, 0, lim), Vector3(lim, 0, lim)]:
		_deco("fence_pillar.gltf", c, 0.0)
	# Murs invisibles : un côté plein, ou deux segments + couloir là où il y a une sortie.
	for dir in GATE_DIRS:
		var n: Vector3 = GATE_DIRS[dir]
		var side := Vector3(absf(n.z), 0, absf(n.x))
		var boxes := []
		if gates.has(dir):
			boxes.append([n * (lim + 0.6) + side * 11.25, side * 17.5 + n.abs() * 1.0])
			boxes.append([n * (lim + 0.6) - side * 11.25, side * 17.5 + n.abs() * 1.0])
			boxes.append([n * (lim + 4.0) + side * 2.6, n.abs() * 7.0 + side * 0.6])
			boxes.append([n * (lim + 4.0) - side * 2.6, n.abs() * 7.0 + side * 0.6])
			boxes.append([n * (lim + 7.6), side * 6.0 + n.abs() * 0.6])
		else:
			boxes.append([n * (lim + 0.6), side * 40.0 + n.abs() * 1.0])
		for bx in boxes:
			var cs := CollisionShape3D.new()
			var b := BoxShape3D.new()
			b.size = Vector3(maxf(bx[1].x, 0.6), 4, maxf(bx[1].z, 0.6))
			cs.shape = b
			cs.position = bx[0] + Vector3(0, 2, 0)
			_body.add_child(cs)
	# Forêt d'automne tout autour.
	var trees := ["tree_pine_orange_large.gltf", "tree_pine_orange_medium.gltf", "tree_pine_yellow_large.gltf",
		"tree_pine_orange_medium.gltf", "tree_dead_large.gltf"]
	for h in HOUSES:
		var hn := ModelUtil.instance(GameData.HEX_DIR + String(h[0]))
		if hn:
			hn.position = h[1]
			hn.scale = Vector3.ONE * float(h[2])
			hn.rotation.y = h[3]
			add_child(hn)
	for i in 70:
		var a := rng.randf() * TAU
		var r := rng.randf_range(18.0, 27.0)
		var pos := Vector3(cos(a) * r, 0, sin(a) * r)
		if pos.z > 16.0 and absf(pos.x) < 10.0:
			continue   # garder la vue dégagée côté caméra
		var on_road := false
		for dir in gates:
			var gn: Vector3 = GATE_DIRS[dir]
			if pos.dot(gn) > 12.0 and (pos - gn * pos.dot(gn)).length() < 6.0:
				on_road = true
		if on_road:
			continue   # route d'une sortie
		var near_house := false
		for h in HOUSES:
			if Combat.flat_dist(pos, h[1]) < 6.5:
				near_house = true
		if near_house:
			continue
		var tr := _deco(trees[rng.randi() % trees.size()], pos, rng.randf() * TAU)
		if tr:
			tr.scale = Vector3.ONE * rng.randf_range(0.85, 1.3)
	for i in 6:
		_deco("gravestone.gltf", Vector3(rng.randf_range(10, 13.5), 0, rng.randf_range(9, 13.5)), rng.randf_range(-0.3, 0.3))
	_deco("tree_dead_large.gltf", Vector3(12.5, 0, 12.5), 0.6)
	# Lanternes de la place.
	for c in [Vector3(-5.5, 0, -5.5), Vector3(5.5, 0, -5.5), Vector3(-5.5, 0, 5.5), Vector3(5.5, 0, 5.5)]:
		var lp := _deco("post_lantern.gltf", c, (PI if c.z > 0 else 0.0) + (PI * 0.5 if c.x > 0 else -PI * 0.5) * 0.0)
		if lp:
			Props.fire_light(lp, Vector3(0, 2.6, 1.1), Color(1.0, 0.65, 0.3), 1.6, 8.0)
			var gl := Fx.fire_emitter(lp, Color(1.0, 0.75, 0.35), 6, 0.18, 0.3, 0.05)
			gl.position = Vector3(0, 2.55, 1.1)
		_solid(c, 0.35)
	Props.brazier(self, Vector3(0, 0, 2.5), 1.25)

	# Marchand
	var m: Vector3 = stations["merchant"]["pos"]
	_place("table_medium.glb", m, 0.0)
	_prop("barrel_large.glb", m + Vector3(-2.5, 0, -1.5))
	_prop("barrel_large.glb", m + Vector3(2.5, 0, -1.5))
	var ml := _deco("lantern_standing.gltf", m + Vector3(1.0, 1.0, 0.2), 0.0)
	if ml:
		Props.fire_light(ml, Vector3(0, 0.7, 0), Color(1.0, 0.7, 0.35), 1.2, 6.0)
	_place("banner_red.glb", m + Vector3(0, 0, -2.2), 0.0)
	# Forgeron : brasero de forge + colonne
	var f: Vector3 = stations["forge"]["pos"]
	_prop("crates_stacked.glb", f + Vector3(2.5, 0, -1.5))
	_prop("box_large.glb", f + Vector3(-2.8, 0, -1.2))
	Props.brazier(self, f + Vector3(0, 0, -0.5), 1.35, Color(1.0, 0.45, 0.1))
	_place("banner_red.glb", f + Vector3(0, 0, -2.6), 0.0)
	# Coffre
	_place("chest.glb", stations["stash"]["pos"], 0.0)
	_prop("crates_stacked.glb", stations["stash"]["pos"] + Vector3(-2.4, 0, -1.0))
	var sl := _deco("lantern_standing.gltf", stations["stash"]["pos"] + Vector3(1.8, 0, -0.6), 0.0)
	if sl:
		Props.fire_light(sl, Vector3(0, 0.7, 0), Color(1.0, 0.7, 0.35), 1.2, 6.0)
	# Portail : arche de pierre et vortex
	var p: Vector3 = stations["portal"]["pos"]
	var arch := _deco("arch_gate.gltf", p + Vector3(0, 0, -0.6), 0.0)
	if arch:
		arch.scale = Vector3.ONE * 1.15
	_solid(p + Vector3(-2.3, 0, -0.6), 0.45)
	_solid(p + Vector3(2.3, 0, -0.6), 0.45)
	var d := Fx.disc(2.0, Color(0.65, 0.3, 1.0), 0.55)
	d.position = p + Vector3(0, 0.08, 0)
	add_child(d)
	var vortex := Node3D.new()
	vortex.position = p + Vector3(0, 2.2, -0.6)
	add_child(vortex)
	var swirl := Fx.particles(Vector3.ZERO, {"one_shot": false, "attach": true, "amount": 50, "life": 1.2, "speed": 0.6,
		"speed_min": 0.1, "tex": "soft", "color": Color(0.7, 0.35, 1.0), "size": 0.6, "size_min": 0.2,
		"gravity": Vector3(0, 0.4, 0), "explosive": 0.0, "box": Vector3(1.4, 1.8, 0.15), "damping": 0.5, "end_scale": 0.2})
	vortex.add_child(swirl)
	var sparks := Fx.particles(Vector3.ZERO, {"one_shot": false, "attach": true, "amount": 24, "life": 1.5, "speed": 1.4,
		"speed_min": 0.4, "tex": "spark", "color": Color(1.0, 0.6, 0.25), "size": 0.12, "size_min": 0.05,
		"gravity": Vector3(0, 0.6, 0), "explosive": 0.0, "box": Vector3(1.5, 2.0, 0.2), "damping": 0.3})
	vortex.add_child(sparks)
	var pl := OmniLight3D.new()
	pl.light_color = Color(0.65, 0.4, 1.0)
	pl.light_energy = 2.5
	pl.omni_range = 8.0
	pl.position = p + Vector3(0, 2, 0.5)
	add_child(pl)
	for bx in [-4.5, 4.5]:
		Props.brazier(self, p + Vector3(bx, 0, 0.2), 1.0, Color(0.75, 0.4, 1.0))

	for k in stations:
		var lbl := Label3D.new()
		lbl.font = UiKit.title_bold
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

	# Sorties vers le monde ouvert
	for dir in gates:
		var gn: Vector3 = GATE_DIRS[dir]
		var gp: Vector3 = gates[dir]["pos"]
		var gzone: String = gates[dir]["zone"]
		var garch := _deco("arch_gate.gltf", gn * (lim + 0.2), PI * 0.5 if absf(gn.x) > 0.5 else 0.0)
		if garch:
			garch.scale = Vector3.ONE * 1.1
		for i in 4:
			var path := Props.model("path_A.gltf" if i % 2 == 0 else "path_B.gltf")
			if path:
				path.position = gn * (lim - 1.5 + i * 1.9) + Vector3(0, 0.01, 0)
				path.rotation.y = rng.randf() * TAU
				add_child(path)
		var dg := GameData.zone_danger(gzone, GameState.level)
		var tz := GameData.zone_def(gzone)
		var gd := Fx.disc(2.2, dg["color"], 0.35)
		gd.position = gp + Vector3(0, 0.07, 0)
		add_child(gd)
		for txt in [["→ " + String(tz["name"]), 52, 4.0, dg["color"]],
				["Niv. %d-%d · %s" % [int(tz["level"]), int(tz["max_level"]), dg["name"]], 36, 3.3, Color(dg["color"]).lerp(Color(1, 0.95, 0.85), 0.4)]]:
			var gl := Label3D.new()
			gl.font = UiKit.title_bold
			gl.text = txt[0]
			gl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			gl.font_size = txt[1]
			gl.outline_size = 12
			gl.pixel_size = 0.008
			gl.modulate = txt[3]
			gl.position = gn * (lim + 1.0) + Vector3(0, txt[2], 0)
			add_child(gl)
		if arrive_from == gzone:
			player_start = gn * (lim - 3.0) + Vector3(0, 0.5, 0)
	Region.build_waystone(self, teleport_pos)
	if arrive_from == "tp":
		player_start = teleport_pos + Vector3(2.5, 0.5, 4.0)
	get_tree().create_timer(1.0, false).timeout.connect(func(): _gate_armed = true)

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
	dl.font = UiKit.title_bold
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


func _deco(file: String, pos: Vector3, rot: float) -> Node3D:
	var n := Props.model(file)
	if n == null:
		return null
	n.position = pos
	n.rotation.y = rot
	add_child(n)
	return n


func _solid(pos: Vector3, radius: float) -> void:
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = 2.0
	cs.shape = c
	cs.position = pos + Vector3(0, 1, 0)
	_body.add_child(cs)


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
	if _gate_armed:
		for dir in gates:
			if Combat.flat_dist(p.global_position, gates[dir]["pos"]) < 2.0:
				_gate_armed = false
				travel_requested.emit(gates[dir]["zone"])
				return
	var near_tp := _gate_armed and Combat.flat_dist(p.global_position, teleport_pos + Vector3(0, 0, 2.0)) < 1.5
	if near_tp and not _inside.get("teleport", false):
		station_entered.emit("teleport")
	_inside["teleport"] = near_tp
	for k in stations:
		var near := Combat.flat_dist(p.global_position, stations[k]["trigger"]) < 1.6
		if near and not _inside.get(k, false):
			station_entered.emit(k)
		_inside[k] = near
