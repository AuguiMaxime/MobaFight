class_name QuestProps
extends RefCounted
## Décors et objets de quête : ce que le joueur ramasse, allume, brise ou lit.


static func build(kind: String, parent: Node3D, pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var col := UiKit.GOLD
	match kind:
		"brasero":
			_hex(root, "rock_single_C.gltf", 3.5, Vector3(0.9, 0, -0.5))
			var bowl := _cyl(root, 0.62, 0.35, 0.9, Vector3(0, 0.45, 0), Color(0.24, 0.21, 0.2))
			bowl.name = "Bowl"
			_cyl(root, 0.55, 0.55, 0.04, Vector3(0, 0.92, 0), Color(0.08, 0.07, 0.07))
			_lumber(root)
		"totem":
			col = Color(0.6, 1.0, 0.45)
			var y := 0.0
			for i in 4:
				var sk := Props.model("skull.gltf")
				if sk:
					sk.scale = Vector3.ONE * (2.0 - i * 0.25)
					sk.position = Vector3(0, y, 0)
					sk.rotation.y = i * 0.5
					root.add_child(sk)
				y += 0.75 - i * 0.08
			for i in 4:
				var b := Props.model("bone_A.gltf")
				if b:
					b.position = Vector3(cos(i * 1.57), 0.05, sin(i * 1.57)) * 0.9
					b.rotation = Vector3(0, i * 1.57, 0.5)
					b.scale = Vector3.ONE * 1.6
					root.add_child(b)
			Fx.fire_emitter(root, col, 16, 0.5, 1.6, 0.4).position = Vector3(0, 0.3, 0)
		"cage":
			col = Color(0.75, 0.85, 1.0)
			for i in 10:
				var a := TAU * i / 10.0
				_cyl(root, 0.06, 0.06, 2.3, Vector3(cos(a) * 1.0, 1.15, sin(a) * 1.0), Color(0.2, 0.19, 0.2)).name = "Bar%d" % i
			_cyl(root, 1.12, 1.12, 0.12, Vector3(0, 2.32, 0), Color(0.24, 0.2, 0.18)).name = "Roof"
			_cyl(root, 1.12, 1.12, 0.1, Vector3(0, 0.05, 0), Color(0.3, 0.22, 0.16))
			var g := Npc.build_model("garde")
			if g:
				g.name = "Prisoner"
				g.scale = Vector3.ONE * 0.9
				ModelUtil.show_only_weapons(g, [])
				root.add_child(g)
				var ap := ModelUtil.find_anim_player(g)
				if ap:
					ap.play("Sit_Floor_Idle")
		"stele":
			col = Color(0.8, 0.75, 1.0)
			_box(root, Vector3(1.3, 2.5, 0.35), Vector3(0, 1.25, 0), Color(0.4, 0.37, 0.44))
			_box(root, Vector3(1.7, 0.3, 0.8), Vector3(0, 0.15, 0), Color(0.33, 0.31, 0.36))
			for i in 5:
				_box(root, Vector3(0.9 - (i % 2) * 0.25, 0.07, 0.04), Vector3(-(i % 2) * 0.12, 2.1 - i * 0.3, 0.19), col, true)
		"obelisque":
			col = Color(1.0, 0.35, 0.15)
			_box(root, Vector3(1.6, 0.4, 1.6), Vector3(0, 0.2, 0), Color(0.16, 0.11, 0.11))
			var sp := MeshInstance3D.new()
			var pm := PrismMesh.new()
			pm.size = Vector3(1.1, 3.6, 0.9)
			sp.mesh = pm
			sp.material_override = _mat(Color(0.18, 0.1, 0.1))
			sp.position.y = 2.2
			root.add_child(sp)
			_box(root, Vector3(0.14, 1.6, 0.95), Vector3(0, 1.5, 0), col, true)
			Fx.fire_emitter(root, col, 20, 0.6, 2.2, 0.6).position = Vector3(0, 0.5, 0)
		"sac":
			_hex(root, "sack.gltf", 5.0, Vector3.ZERO)
		"caisse":
			_hex(root, "crate_A_big.gltf", 4.0, Vector3.ZERO)
		"lys":
			col = Color(0.6, 1.0, 0.7)
			_flower(root, Color(0.75, 1.0, 0.8), Color(0.2, 0.5, 0.25), 0.32)
		"champignon":
			col = Color(0.65, 0.8, 1.0)
			for i in 3:
				var o := Vector3(cos(i * 2.1) * 0.35, 0, sin(i * 2.1) * 0.35)
				var h := 0.4 + i * 0.12
				_cyl(root, 0.07, 0.1, h, o + Vector3(0, h * 0.5, 0), Color(0.9, 0.88, 0.8))
				_cyl(root, 0.05, 0.28, 0.2, o + Vector3(0, h + 0.05, 0), col, true)
		"minerai":
			col = Color(0.7, 0.85, 1.0)
			_hex(root, "resource_stone.gltf", 3.5, Vector3.ZERO)
			_crystals(root, col)
		"larme":
			col = Color(0.6, 0.9, 1.0)
			_crystals(root, col)
		"sceau":
			_cyl(root, 0.45, 0.45, 0.12, Vector3(0, 1.0, 0), col, true).rotation.x = PI * 0.5
	glow(root, col)
	return root


## Étincelles + fin faisceau : l'objet se voit de loin.
static func glow(root: Node3D, col: Color) -> void:
	var sp := Fx.particles(Vector3.ZERO, {"one_shot": false, "attach": true, "amount": 12, "life": 1.5, "speed": 0.6,
		"tex": "spark", "color": col, "size": 0.14, "size_min": 0.06, "gravity": Vector3(0, 0.9, 0), "explosive": 0.0, "radius": 0.8})
	sp.name = "Glow"
	sp.position = Vector3(0, 0.6, 0)
	root.add_child(sp)
	_beam(root, col, 0.12, 0.35).name = "Beam"


static func _beam(root: Node3D, col: Color, radius: float, alpha: float) -> MeshInstance3D:
	var b := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius * 0.4
	cm.bottom_radius = radius
	cm.height = 12.0
	b.mesh = cm
	b.material_override = Fx.mat(col, true, alpha)
	b.position = Vector3(0, 6.5, 0)
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(b)
	return b


## Transformation visuelle une fois l'objet utilisé.
static func used(kind: String, node: Node3D, world: Node3D) -> void:
	var pos := node.global_position
	match kind:
		"brasero":
			# Le feu reste allumé jusqu'à la fin de la visite.
			Props.flame(world, pos + Vector3(0, 0.95, 0), 1.3)
			Fx.explosion(pos, 1.6, Color(1.0, 0.55, 0.15), 0.6)
			_keep(node, world)
		"cage":
			Fx.sparks(pos + Vector3(0, 1.2, 0), Color(0.9, 0.9, 1.0), 20, 7.0)
			Fx.text(pos + Vector3(0, 2.6, 0), "Libre !", Color(0.75, 0.85, 1.0))
			for n in node.get_children():
				if n.name.begins_with("Bar") or n.name == "Roof":
					n.queue_free()
			var g := node.get_node_or_null("Prisoner")
			if g:
				var ap := ModelUtil.find_anim_player(g)
				if ap:
					ap.play("Cheer")
			_keep(node, world)
		"stele":
			Fx.flash(pos + Vector3(0, 1.5, 0), Color(0.8, 0.75, 1.0), 3.0, 0.4)
			_keep(node, world)
		"totem", "obelisque":
			Fx.explosion(pos, 2.6, Color(1.0, 0.4, 0.2) if kind == "obelisque" else Color(0.6, 1.0, 0.45), 1.2)
			Fx.bones_burst(pos, 1.4)
			Fx.shake(0.3)
			node.queue_free()
		_:
			node.queue_free()


static func _keep(node: Node3D, world: Node3D) -> void:
	for n in ["Glow", "Beam"]:
		var c := node.get_node_or_null(n)
		if c:
			c.queue_free()
	node.reparent(world)


static func beacon(root: Node3D, pos: Vector3, col: Color, text: String, radius: float) -> void:
	var b := Node3D.new()
	b.position = pos
	root.add_child(b)
	_beam(b, col, 0.8, 0.22)
	var ring := Fx.ground_quad(radius, col, "ring", false)
	(ring.material_override as StandardMaterial3D).albedo_color = Color(col.r, col.g, col.b, 0.5)
	ring.position = Vector3(0, 0.06, 0)
	b.add_child(ring)
	_text(b, text, 48, col, 4.2)


static func arena(root: Node3D, pos: Vector3) -> void:
	for i in 6:
		var a := TAU * i / 6.0
		Props.brazier(root, pos + Vector3(cos(a), 0, sin(a)) * 9.0, 1.1, Color(1.0, 0.35, 0.15))
	var ring := Fx.ground_quad(9.5, Color(1.0, 0.35, 0.15), "ring", false)
	(ring.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.35, 0.15, 0.3)
	ring.position = pos + Vector3(0, 0.05, 0)
	root.add_child(ring)


## Entrée d'un donjon de l'histoire : arche et vortex de braise.
static func story_portal(root: Node3D, pos: Vector3, title: String) -> void:
	var p := Node3D.new()
	p.position = pos
	root.add_child(p)
	var col := Color(1.0, 0.5, 0.15)
	var arch := Props.model("arch_gate.gltf")
	if arch:
		arch.position = Vector3(0, 0, -0.6)
		arch.scale = Vector3.ONE * 1.25
		p.add_child(arch)
	var d := Fx.disc(2.0, col, 0.55)
	d.position = Vector3(0, 0.08, 0)
	p.add_child(d)
	var vortex := Fx.particles(Vector3.ZERO, {"one_shot": false, "attach": true, "amount": 45, "life": 1.2, "speed": 0.6,
		"speed_min": 0.1, "tex": "flame", "color": col, "size": 0.7, "size_min": 0.25, "gravity": Vector3(0, 0.6, 0),
		"explosive": 0.0, "box": Vector3(1.4, 1.8, 0.15), "damping": 0.5, "end_scale": 0.2})
	vortex.position = Vector3(0, 2.2, -0.6)
	p.add_child(vortex)
	for x in [-3.6, 3.6]:
		Props.brazier(p, Vector3(x, 0, 0.2), 1.0, col)
	_beam(p, col, 0.3, 0.3)
	_text(p, title, 50, Color(1.0, 0.75, 0.4), 4.6)
	_text(p, "Donjon de la campagne", 32, Color(1.0, 0.9, 0.75), 3.9)


# ------------------------------------------------------------------ Formes de base
static func _mat(col: Color, bright := false) -> StandardMaterial3D:
	if bright:
		return Fx.mat(col, true, 1.0)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.9
	return m


static func _mesh(root: Node3D, mesh: Mesh, pos: Vector3, col: Color, bright: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(col, bright)
	mi.position = pos
	root.add_child(mi)
	return mi


static func _box(root: Node3D, size: Vector3, pos: Vector3, col: Color, bright := false) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _mesh(root, bm, pos, col, bright)


static func _cyl(root: Node3D, top: float, bottom: float, h: float, pos: Vector3, col: Color, bright := false) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = top
	cm.bottom_radius = bottom
	cm.height = h
	cm.radial_segments = 10
	return _mesh(root, cm, pos, col, bright)


static func _hex(root: Node3D, file: String, s: float, pos: Vector3) -> void:
	var n := ModelUtil.instance(GameData.HEX_DIR + file)
	if n:
		n.scale = Vector3.ONE * s
		n.position = pos
		root.add_child(n)


static func _lumber(root: Node3D) -> void:
	_hex(root, "resource_lumber.gltf", 2.2, Vector3(-1.1, 0, 0.3))


static func _crystals(root: Node3D, col: Color) -> void:
	for i in 4:
		var pm := PrismMesh.new()
		pm.size = Vector3(0.32, 1.1 - i * 0.15, 0.32)
		var cr := _mesh(root, pm, Vector3(cos(i * 1.7) * 0.35, 0.5, sin(i * 1.7) * 0.35), col, true)
		cr.rotation = Vector3(0.3 * cos(i * 1.7), 0, 0.3 * sin(i * 1.7))


static func _flower(root: Node3D, petal: Color, leaf: Color, size: float) -> void:
	_cyl(root, 0.04, 0.05, 0.9, Vector3(0, 0.45, 0), leaf)
	for i in 5:
		var a := TAU * i / 5.0
		var sm := SphereMesh.new()
		sm.radius = size * 0.55
		sm.height = size
		_mesh(root, sm, Vector3(cos(a) * size * 0.7, 0.95, sin(a) * size * 0.7), petal, true)


static func _text(root: Node3D, text: String, size: int, col: Color, y: float) -> void:
	UiKit.fonts()
	var l := Label3D.new()
	l.font = UiKit.title_bold
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = size
	l.outline_size = 12
	l.pixel_size = 0.008
	l.modulate = col
	l.position.y = y
	root.add_child(l)
