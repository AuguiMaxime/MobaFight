class_name Props
extends RefCounted
## Décors d'ambiance partagés : braseros, torches, lanternes, débris d'os.

const HALLOWEEN := "res://assets/kaykit/halloween/"


static func model(file: String) -> Node3D:
	if file.ends_with(".glb"):
		return ModelUtil.instance(GameData.DUNGEON_DIR + file)
	return ModelUtil.instance(HALLOWEEN + file)


## Lumière de feu qui vacille.
static func fire_light(parent: Node3D, pos: Vector3, color := Color(1.0, 0.55, 0.2), energy := 1.8, light_range := 7.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	l.omni_attenuation = 1.4
	l.position = pos
	l.set_script(FireLight)
	parent.add_child(l)
	return l


## Flammes + braises + lumière à une position.
static func flame(parent: Node3D, pos: Vector3, size := 1.0, color := Color(1.0, 0.55, 0.15), with_light := true) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var outer := Fx.fire_emitter(root, color.darkened(0.15), int(10 + 8 * size), 0.38 * size, 1.4 * size, 0.16 * size)
	outer.lifetime = 0.6
	var core := Fx.fire_emitter(root, Color(1.0, 0.62, 0.22), int(4 + 3 * size), 0.2 * size, 0.8 * size, 0.06 * size)
	core.lifetime = 0.3
	var embers := Fx.particles(Vector3.ZERO, {"one_shot": false, "attach": true, "amount": int(6 * size), "life": 1.6,
		"speed": 1.6 * size, "speed_min": 0.6, "tex": "spark", "color": Color(1.0, 0.6, 0.2), "size": 0.07, "size_min": 0.03,
		"gravity": Vector3(0, 0.8, 0), "explosive": 0.0, "spread": 35.0, "radius": 0.15 * size, "damping": 0.3, "end_scale": 0.4})
	root.add_child(embers)
	if with_light:
		fire_light(root, Vector3(0, 0.5, 0), color, 1.6 * size + 0.4, 5.5 + 2.5 * size)
	return root


## Brasero : pied en pierre, coupe en fer, feu.
static func brazier(parent: Node3D, pos: Vector3, scale_f := 1.0, color := Color(1.0, 0.5, 0.15)) -> Node3D:
	var b := Node3D.new()
	b.position = pos
	b.scale = Vector3.ONE * scale_f
	parent.add_child(b)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.26, 0.22, 0.2)
	stone.roughness = 0.95
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.13, 0.1, 0.09)
	iron.metallic = 0.6
	iron.roughness = 0.5
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.28
	bm.bottom_radius = 0.45
	bm.height = 0.8
	bm.radial_segments = 8
	base.mesh = bm
	base.position.y = 0.4
	base.material_override = stone
	b.add_child(base)
	var bowl := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.62
	cm.bottom_radius = 0.3
	cm.height = 0.35
	cm.radial_segments = 10
	bowl.mesh = cm
	bowl.position.y = 0.95
	bowl.material_override = iron
	b.add_child(bowl)
	var coals := MeshInstance3D.new()
	var cc := CylinderMesh.new()
	cc.top_radius = 0.55
	cc.bottom_radius = 0.55
	cc.height = 0.02
	coals.mesh = cc
	coals.position.y = 1.12
	coals.material_override = Fx.mat(Color(1.0, 0.42, 0.08))
	b.add_child(coals)
	flame(b, Vector3(0, 1.15, 0), 1.0, color)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.55
	shape.height = 1.2
	cs.shape = shape
	cs.position.y = 0.6
	body.add_child(cs)
	b.add_child(body)
	return b


## Débris d'os et bougies éparpillés (sans collision).
static func debris(parent: Node3D, center: Vector3, count: int, spread: float, rng: RandomNumberGenerator) -> void:
	var pool := ["bone_A.gltf", "bone_B.gltf", "bone_C.gltf", "skull.gltf", "ribcage.gltf", "candle_triple.gltf"]
	for i in count:
		var f: String = pool[rng.randi() % pool.size()]
		var n := model(f)
		if n == null:
			continue
		n.position = center + Vector3(rng.randf_range(-spread, spread), 0, rng.randf_range(-spread, spread))
		n.rotation.y = rng.randf() * TAU
		n.scale = Vector3.ONE * rng.randf_range(0.8, 1.2)
		parent.add_child(n)
		if f == "candle_triple.gltf":
			var fl := Fx.fire_emitter(n, Color(1.0, 0.7, 0.3), 6, 0.12, 0.5, 0.15)
			fl.position = Vector3(0, 0.55, 0)
			fire_light(n, Vector3(0, 0.8, 0), Color(1.0, 0.65, 0.3), 0.7, 3.5)
