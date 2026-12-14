class_name Fx
extends RefCounted
## Effets visuels : particules additives, flashs, ondes de choc, traînées de coups,
## tremblement de caméra et hit-stop. Textures procédurales dans assets/vfx.

static var world: Node3D
static var camera: Node   # CameraRig
static var _mats := {}
static var _tex := {}
static var _quad: QuadMesh
static var _hitstop_until := 0
static var damage_font: Font


static func tex(n: String) -> Texture2D:
	if not _tex.has(n):
		_tex[n] = load("res://assets/vfx/%s.png" % n)
	return _tex[n]


static func quad() -> QuadMesh:
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE
	return _quad


## Matériau unlit (option additive / texture / billboard).
static func mat(color: Color, emissive := true, alpha := 1.0, texture_name := "", additive := false, billboard := 0) -> StandardMaterial3D:
	var key := "%s_%s_%s_%s_%s_%s" % [color.to_html(), emissive, alpha, texture_name, additive, billboard]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if alpha < 1.0 or texture_name != "" or additive:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if texture_name != "":
		m.albedo_texture = tex(texture_name)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = billboard
	m.disable_receive_shadows = true
	_mats[key] = m
	return m


static func particle_mat(texture_name: String, additive := true) -> StandardMaterial3D:
	var key := "p_%s_%s" % [texture_name, additive]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex(texture_name)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.disable_receive_shadows = true
	_mats[key] = m
	return m


static func _add(node: Node3D, pos: Vector3) -> bool:
	if world == null or not is_instance_valid(world):
		node.queue_free()
		return false
	node.position = pos
	world.add_child(node)
	return true


static func _fade_ramp(c: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, Color(c.r, c.g, c.b, 1.0))
	g.set_color(1, Color(c.r * 0.6, c.g * 0.3, c.b * 0.2, 0.0))
	return g


## Gerbe de particules ponctuelle (se détruit seule).
static func particles(pos: Vector3, o: Dictionary) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = bool(o.get("one_shot", true))
	p.emitting = true
	p.amount = int(o.get("amount", 16))
	p.lifetime = float(o.get("life", 0.6))
	p.explosiveness = float(o.get("explosive", 0.95))
	p.randomness = 0.5
	p.mesh = quad()
	p.material_override = particle_mat(o.get("tex", "spark"), o.get("additive", true))
	p.direction = o.get("dir", Vector3.UP)
	p.spread = float(o.get("spread", 180.0))
	p.initial_velocity_min = float(o.get("speed_min", 2.0))
	p.initial_velocity_max = float(o.get("speed", 7.0))
	p.gravity = o.get("gravity", Vector3(0, -9.0, 0))
	p.damping_min = float(o.get("damping", 2.0))
	p.damping_max = float(o.get("damping", 2.0)) * 1.5
	p.scale_amount_min = float(o.get("size_min", 0.15))
	p.scale_amount_max = float(o.get("size", 0.4))
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, float(o.get("end_scale", 0.1))))
	p.scale_amount_curve = curve
	p.color = Color(1, 1, 1)
	p.color_ramp = o.get("ramp", _fade_ramp(o.get("color", Color(1, 0.6, 0.2))))
	if o.has("box"):
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = o["box"]
	elif o.has("radius"):
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = o["radius"]
	if o.has("ring"):
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		p.emission_ring_axis = Vector3.UP
		p.emission_ring_radius = o["ring"]
		p.emission_ring_inner_radius = float(o["ring"]) * 0.8
		p.emission_ring_height = 0.1
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.local_coords = bool(o.get("local", false))
	if not o.get("attach", false):
		if not _add(p, pos):
			return null
	if p.one_shot:
		p.finished.connect(p.queue_free)
	return p


static func sparks(pos: Vector3, color: Color, count := 14, speed := 8.0) -> void:
	particles(pos, {"amount": count, "life": 0.45, "speed": speed, "speed_min": speed * 0.4, "tex": "spark",
		"color": color, "size": 0.32, "size_min": 0.12, "gravity": Vector3(0, -14, 0), "damping": 3.0})


static func embers(pos: Vector3, color: Color, count := 10, radius := 0.6) -> void:
	particles(pos, {"amount": count, "life": 1.2, "speed": 2.5, "speed_min": 0.5, "tex": "soft", "color": color,
		"size": 0.22, "size_min": 0.08, "gravity": Vector3(0, 2.5, 0), "radius": radius, "explosive": 0.7,
		"spread": 60.0})


static func smoke(pos: Vector3, count := 8, radius := 1.0, color := Color(0.25, 0.2, 0.18)) -> void:
	var g := Gradient.new()
	g.set_color(0, Color(color.r, color.g, color.b, 0.55))
	g.set_color(1, Color(color.r, color.g, color.b, 0.0))
	particles(pos, {"amount": count, "life": 1.3, "speed": 1.6, "speed_min": 0.4, "tex": "smoke", "additive": false,
		"ramp": g, "size": 2.2, "size_min": 1.2, "end_scale": 1.6, "gravity": Vector3(0, 1.0, 0), "radius": radius,
		"explosive": 0.9})


static func flash(pos: Vector3, color: Color, size := 2.0, duration := 0.18, texture_name := "flare") -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = quad()
	var m: StandardMaterial3D = mat(color, true, 1.0, texture_name, true, BaseMaterial3D.BILLBOARD_ENABLED).duplicate()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _add(mi, pos):
		return
	mi.scale = Vector3.ONE * size * 0.4
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * size, duration).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, duration)
	tw.chain().tween_callback(mi.queue_free)


static func light_flash(pos: Vector3, color: Color, energy := 4.0, light_range := 8.0, duration := 0.25) -> void:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	if not _add(l, pos + Vector3(0, 1.5, 0)):
		return
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, duration)
	tw.tween_callback(l.queue_free)


static func ground_quad(radius: float, color: Color, texture_name: String, additive := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(radius * 2.0, radius * 2.0)
	mi.mesh = pm
	mi.material_override = mat(color, true, 1.0, texture_name, additive).duplicate()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func shockwave(pos: Vector3, radius: float, color: Color, duration := 0.4) -> void:
	var mi := ground_quad(radius, color, "shockwave")
	if not _add(mi, Vector3(pos.x, 0.12, pos.z)):
		return
	mi.scale = Vector3(0.15, 1, 0.15)
	var m: StandardMaterial3D = mi.material_override
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(1.15, 1, 1.15), duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, duration).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)


## Compatibilité avec l'ancien code : anneau au sol.
static func ring(pos: Vector3, radius: float, color: Color, duration := 0.35) -> void:
	shockwave(pos, radius, color, duration)


static func burst(pos: Vector3, radius: float, color: Color, duration := 0.3) -> void:
	flash(pos, color, radius * 2.2, duration, "soft")
	sparks(pos, color, 10, 5.0 + radius * 2.0)


static func explosion(pos: Vector3, radius: float, color: Color, power := 1.0) -> void:
	var p := Vector3(pos.x, maxf(pos.y, 0.6), pos.z)
	flash(p, Color(1, 0.95, 0.8), radius * 2.4, 0.22, "soft")
	flash(p, color, radius * 3.2, 0.35, "flare")
	shockwave(pos, radius * 1.3, color, 0.45)
	particles(p, {"amount": int(20 * power), "life": 0.55, "speed": 6.0 + radius * 3.0, "speed_min": 2.0, "tex": "flame",
		"color": color, "size": 1.3 * radius * 0.4 + 0.4, "size_min": 0.4, "gravity": Vector3(0, 2, 0), "damping": 6.0,
		"radius": radius * 0.3})
	sparks(p, color.lightened(0.3), int(18 * power), 10.0 + radius * 2.0)
	embers(p, color, int(10 * power), radius * 0.6)
	smoke(p, 6, radius * 0.5)
	light_flash(p, color, 6.0 * power, radius * 3.5, 0.35)
	shake(0.25 * power + radius * 0.04)


static func impact(pos: Vector3, color: Color, strong := false) -> void:
	var p := pos + Vector3(0, 1.1, 0)
	flash(p, color.lightened(0.4), 1.6 if strong else 1.0, 0.12)
	sparks(p, color, 16 if strong else 8, 9.0 if strong else 6.0)


## Traînée de coup en croissant (arme au corps à corps).
static func slash(pos: Vector3, dir: Vector3, radius: float, angle_deg: float, color: Color, flip := false, height := 1.0) -> void:
	var mi := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	mi.mesh = im
	var m: StandardMaterial3D = mat(color, true, 1.0, "slash", true).duplicate()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, m)
	var steps := 18
	var half := deg_to_rad(angle_deg) * 0.5
	var base := atan2(dir.x, dir.z)
	var r_in := radius * 0.35
	for i in steps:
		var t0 := float(i) / steps
		var t1 := float(i + 1) / steps
		var u0 := 1.0 - t0 if flip else t0
		var u1 := 1.0 - t1 if flip else t1
		var a0 := base - half + 2.0 * half * t0
		var a1 := base - half + 2.0 * half * t1
		var o0 := Vector3(sin(a0), 0, cos(a0))
		var o1 := Vector3(sin(a1), 0, cos(a1))
		var dy0 := sin(t0 * PI) * 0.25
		var dy1 := sin(t1 * PI) * 0.25
		var pi0 := o0 * r_in + Vector3(0, dy0, 0)
		var po0 := o0 * radius + Vector3(0, dy0, 0)
		var pi1 := o1 * r_in + Vector3(0, dy1, 0)
		var po1 := o1 * radius + Vector3(0, dy1, 0)
		im.surface_set_uv(Vector2(u0, 0.0)); im.surface_add_vertex(pi0)
		im.surface_set_uv(Vector2(u0, 1.0)); im.surface_add_vertex(po0)
		im.surface_set_uv(Vector2(u1, 1.0)); im.surface_add_vertex(po1)
		im.surface_set_uv(Vector2(u0, 0.0)); im.surface_add_vertex(pi0)
		im.surface_set_uv(Vector2(u1, 1.0)); im.surface_add_vertex(po1)
		im.surface_set_uv(Vector2(u1, 0.0)); im.surface_add_vertex(pi1)
	im.surface_end()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _add(mi, pos + Vector3(0, height, 0)):
		return
	var sweep := 0.35 * (-1.0 if flip else 1.0)
	mi.rotation.y = -sweep
	mi.scale = Vector3(0.85, 1, 0.85)
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "rotation:y", sweep * 0.3, 0.16).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "scale", Vector3(1.08, 1, 1.08), 0.16)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.22).set_delay(0.06)
	tw.chain().tween_callback(mi.queue_free)


## Compatibilité : ancien arc de frappe.
static func cone_flash(pos: Vector3, dir: Vector3, length: float, angle_deg: float, color: Color) -> void:
	slash(pos, dir, length, angle_deg, color, randf() < 0.5)


static func disc(radius: float, color: Color, alpha: float) -> MeshInstance3D:
	var mi := ground_quad(radius, color, "ring")
	var m: StandardMaterial3D = mi.material_override
	m.albedo_color = Color(color.r, color.g, color.b, clampf(alpha * 2.2, 0.0, 1.0))
	var fill := ground_quad(radius * 0.95, color, "soft")
	(fill.material_override as StandardMaterial3D).albedo_color = Color(color.r, color.g, color.b, alpha * 0.9)
	fill.position = Vector3(0, -0.005, 0)
	mi.add_child(fill)
	return mi


static func telegraph(pos: Vector3, radius: float, color: Color, duration: float) -> void:
	var outer := ground_quad(radius, color, "ring", false)
	(outer.material_override as StandardMaterial3D).albedo_color = Color(color.r, color.g, color.b, 0.9)
	if not _add(outer, pos + Vector3(0, 0.07, 0)):
		return
	var inner := ground_quad(radius, color, "soft", false)
	(inner.material_override as StandardMaterial3D).albedo_color = Color(color.r, color.g, color.b, 0.55)
	outer.add_child(inner)
	inner.position = Vector3(0, 0.01, 0)
	inner.scale = Vector3(0.05, 1, 0.05)
	var tw := outer.create_tween()
	tw.tween_property(inner, "scale", Vector3(1, 1, 1), duration)
	tw.tween_callback(outer.queue_free)


static func magic_circle(pos: Vector3, radius: float, color: Color, duration := 0.6) -> void:
	var mi := ground_quad(radius, color, "magic_circle")
	if not _add(mi, Vector3(pos.x, 0.09, pos.z)):
		return
	var m: StandardMaterial3D = mi.material_override
	mi.scale = Vector3(0.6, 1, 0.6)
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "rotation:y", 1.2, duration)
	tw.tween_property(m, "albedo_color:a", 0.0, duration * 0.5).set_delay(duration * 0.5)
	tw.chain().tween_callback(mi.queue_free)


## Émetteur continu attaché (feu de projectile, torche, brasier).
static func fire_emitter(parent: Node3D, color: Color, amount := 24, size := 0.5, rise := 1.5, spread_radius := 0.15) -> CPUParticles3D:
	var p := particles(Vector3.ZERO, {"one_shot": false, "attach": true, "amount": amount, "life": 0.55, "speed": rise,
		"speed_min": rise * 0.4, "tex": "flame", "color": color, "size": size, "size_min": size * 0.4,
		"gravity": Vector3(0, rise * 1.5, 0), "explosive": 0.0, "spread": 25.0, "radius": spread_radius, "damping": 1.0})
	parent.add_child(p)
	return p


static func bones_burst(pos: Vector3, scale_f := 1.0) -> void:
	var parts := ["bone_A", "bone_B", "bone_C", "skull", "bone_A"]
	for i in parts.size():
		var n := ModelUtil.instance("res://assets/kaykit/halloween/%s.gltf" % parts[i])
		if n == null:
			continue
		n.scale = Vector3.ONE * scale_f
		if not _add(n, pos + Vector3(0, 1.0, 0)):
			return
		var dir := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(1.0, 2.4)
		var end := pos + dir
		end.y = 0.1
		var tw := n.create_tween()
		tw.set_parallel(true)
		tw.tween_property(n, "position:x", end.x, 0.55)
		tw.tween_property(n, "position:z", end.z, 0.55)
		tw.tween_property(n, "position:y", 1.9, 0.22).set_ease(Tween.EASE_OUT)
		tw.tween_property(n, "position:y", end.y, 0.33).set_delay(0.22).set_ease(Tween.EASE_IN)
		tw.tween_property(n, "rotation", Vector3(randf() * 6, randf() * 6, randf() * 6), 0.55)
		tw.chain().tween_interval(2.0)
		tw.chain().tween_property(n, "scale", Vector3.ZERO, 0.4)
		tw.chain().tween_callback(n.queue_free)
	smoke(pos + Vector3(0, 0.5, 0), 4, 0.5, Color(0.6, 0.58, 0.55))


# ------------------------------------------------------------------ Juice
static func shake(amount: float) -> void:
	if camera and is_instance_valid(camera):
		camera.add_trauma(amount)


static func hitstop(duration := 0.05, scale_t := 0.05) -> void:
	var until := Time.get_ticks_msec() + int(duration * 1000.0)
	if until <= _hitstop_until:
		return
	_hitstop_until = until
	Engine.time_scale = scale_t


## Appelé à chaque image (CameraRig) : rétablit la vitesse normale après un hit-stop.
static func update_hitstop() -> void:
	if Engine.time_scale < 1.0 and Time.get_ticks_msec() >= _hitstop_until:
		Engine.time_scale = 1.0


static func number(pos: Vector3, value: float, color: Color, crit := false) -> void:
	if damage_font == null:
		UiKit.fonts()
		damage_font = UiKit.title_bold
	var l := Label3D.new()
	l.text = str(int(round(value)))
	l.font = damage_font
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 74 if crit else 50
	l.outline_size = 16
	l.outline_modulate = Color(0.15, 0.04, 0.0) if crit else Color(0.05, 0.03, 0.02)
	l.modulate = color
	l.pixel_size = 0.006
	l.render_priority = 5
	l.outline_render_priority = 4
	if not _add(l, pos + Vector3(randf_range(-0.5, 0.5), 2.3, randf_range(-0.2, 0.2))):
		return
	l.scale = Vector3.ONE * (2.0 if crit else 1.5)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + 1.3, 0.75).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.45)
	tw.chain().tween_callback(l.queue_free)


static func text(pos: Vector3, txt: String, color: Color) -> void:
	if damage_font == null:
		UiKit.fonts()
		damage_font = UiKit.title_bold
	var l := Label3D.new()
	l.text = txt
	l.font = damage_font
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 44
	l.outline_size = 12
	l.modulate = color
	l.pixel_size = 0.006
	if not _add(l, pos + Vector3(0, 2.7, 0)):
		return
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y + 1.0, 1.0)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.4).set_delay(0.6)
	tw.tween_callback(l.queue_free)


# ------------------------------------------------------------------ Effets de sorts avancés
## Rayon lumineux droit (tir chargé, rayon sacré horizontal).
static func beam(from: Vector3, to: Vector3, color: Color, width := 0.6, duration := 0.35) -> void:
	var d := to - from
	var length := d.length()
	if length < 0.05:
		return
	var root := Node3D.new()
	if not _add(root, from):
		return
	root.look_at_from_position(from, to, Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT)
	for layer in [[width, color, 0.8], [width * 0.35, Color(1, 1, 1).lerp(color, 0.25), 1.0]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(layer[0], layer[0] * 0.6, length)
		mi.mesh = bm
		var m: StandardMaterial3D = mat(layer[1], true, layer[2], "", true).duplicate()
		mi.material_override = m
		mi.position = Vector3(0, 0, -length * 0.5)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		var tw := mi.create_tween()
		tw.set_parallel(true)
		tw.tween_property(mi, "scale", Vector3(0.05, 0.05, 1), duration).set_ease(Tween.EASE_IN)
		tw.tween_property(m, "albedo_color:a", 0.0, duration)
	var t2 := root.create_tween()
	t2.tween_interval(duration + 0.05)
	t2.tween_callback(root.queue_free)


## Éclair zigzag entre deux points.
static func lightning(from: Vector3, to: Vector3, color: Color, duration := 0.22, width := 0.12) -> void:
	var pts: Array = [from]
	var segs := maxi(4, int(from.distance_to(to) / 0.9))
	var d := to - from
	var side := d.cross(Vector3.UP).normalized()
	for i in range(1, segs):
		var t := float(i) / segs
		var jitter := side * randf_range(-0.45, 0.45) + Vector3(0, randf_range(-0.3, 0.3), 0)
		pts.append(from + d * t + jitter)
	pts.append(to)
	for i in pts.size() - 1:
		beam(pts[i], pts[i + 1], color, width * 2.2, duration)
	flash(to, color, 1.4, 0.15)


## Colonne de lumière ou de feu qui jaillit du sol.
static func pillar(pos: Vector3, color: Color, radius := 0.8, height := 9.0, duration := 0.5) -> void:
	var root := Node3D.new()
	if not _add(root, Vector3(pos.x, 0, pos.z)):
		return
	for layer in [[radius, color, 0.55], [radius * 0.4, Color(1, 1, 0.95), 0.9]]:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = layer[0] * 0.7
		cm.bottom_radius = layer[0]
		cm.height = height
		cm.radial_segments = 12
		cm.cap_top = false
		cm.cap_bottom = false
		mi.mesh = cm
		var m: StandardMaterial3D = mat(layer[1], true, layer[2], "", true).duplicate()
		mi.material_override = m
		mi.position.y = height * 0.5
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		mi.scale = Vector3(0.2, 1, 0.2)
		var tw := mi.create_tween()
		tw.tween_property(mi, "scale", Vector3(1, 1, 1), 0.08)
		tw.tween_property(mi, "scale", Vector3(0.05, 1, 0.05), duration).set_ease(Tween.EASE_IN)
		var tw2 := mi.create_tween()
		tw2.tween_interval(0.08 + duration * 0.4)
		tw2.tween_property(m, "albedo_color:a", 0.0, duration * 0.6)
	shockwave(pos, radius * 2.5, color, 0.35)
	particles(Vector3(pos.x, 0.3, pos.z), {"amount": 16, "life": 0.6, "speed": 7.0, "speed_min": 3.0, "tex": "spark",
		"color": color, "size": 0.25, "dir": Vector3.UP, "spread": 25.0, "gravity": Vector3(0, -4, 0), "radius": radius * 0.6})
	light_flash(pos, color, 5.0, 7.0, duration)
	var t := root.create_tween()
	t.tween_interval(duration + 0.2)
	t.tween_callback(root.queue_free)


## Pics (roche, glace, os) qui surgissent du sol puis se retirent.
static func spikes(pos: Vector3, color: Color, count := 5, radius := 1.2, height := 1.6, hold := 0.5, glow := false) -> void:
	var root := Node3D.new()
	if not _add(root, Vector3(pos.x, 0, pos.z)):
		return
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.6
	if glow:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 0.8
	for i in count:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = randf_range(0.18, 0.32) * (height / 1.6)
		var h := height * randf_range(0.6, 1.15)
		cm.height = h
		cm.radial_segments = 5
		cm.rings = 1
		mi.mesh = cm
		mi.material_override = m
		var a := randf() * TAU
		var r := radius * sqrt(randf())
		mi.position = Vector3(cos(a) * r, -h * 0.5, sin(a) * r)
		mi.rotation = Vector3(randf_range(-0.35, 0.35), randf() * TAU, randf_range(-0.35, 0.35))
		root.add_child(mi)
		var tw := mi.create_tween()
		tw.tween_property(mi, "position:y", h * 0.42, 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(hold)
		tw.tween_property(mi, "position:y", -h * 0.6, 0.3).set_ease(Tween.EASE_IN)
	smoke(Vector3(pos.x, 0.3, pos.z), 3, radius * 0.7, Color(0.3, 0.26, 0.22))
	var t := root.create_tween()
	t.tween_interval(hold + 0.5)
	t.tween_callback(root.queue_free)


## Fissure lumineuse au sol (impact lourd).
static func ground_crack(pos: Vector3, radius: float, color: Color, duration := 1.2) -> void:
	var mi := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	mi.mesh = im
	var m: StandardMaterial3D = mat(color, true, 1.0, "", true).duplicate()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, m)
	var branches := 7
	for b in branches:
		var a := TAU * b / branches + randf_range(-0.3, 0.3)
		var p := Vector3.ZERO
		var w := 0.16
		var steps := 4
		for s in steps:
			var a2 := a + randf_range(-0.5, 0.5)
			var nxt := p + Vector3(cos(a2), 0, sin(a2)) * radius / steps
			var side := Vector3(-sin(a2), 0, cos(a2)) * w
			im.surface_add_vertex(p + side)
			im.surface_add_vertex(p - side)
			im.surface_add_vertex(nxt)
			p = nxt
			w *= 0.7
	im.surface_end()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _add(mi, Vector3(pos.x, 0.1, pos.z)):
		return
	var tw := mi.create_tween()
	tw.tween_interval(duration * 0.5)
	tw.tween_property(m, "albedo_color:a", 0.0, duration * 0.5)
	tw.tween_callback(mi.queue_free)


## Objet qui tombe du ciel sur pos (météore, marteau, golem) puis appelle on_land.
static func falling(pos: Vector3, node: Node3D, duration: float, on_land: Callable, from_offset := Vector3(4, 16, -4)) -> void:
	if not _add(node, pos + from_offset):
		return
	var tw := node.create_tween()
	tw.tween_property(node, "position", pos + Vector3(0, 0.4, 0), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		on_land.call()
		node.queue_free())


## Boule de feu volumineuse (noyau + halo + traînée) à faire tomber ou voler.
static func fire_orb(color: Color, size := 1.0) -> Node3D:
	var m := Node3D.new()
	var core := MeshInstance3D.new()
	core.mesh = quad()
	core.material_override = mat(Color(1, 0.9, 0.6), true, 1.0, "soft", true, BaseMaterial3D.BILLBOARD_ENABLED)
	core.scale = Vector3.ONE * 1.4 * size
	m.add_child(core)
	var halo := MeshInstance3D.new()
	halo.mesh = quad()
	halo.material_override = mat(color, true, 1.0, "flare", true, BaseMaterial3D.BILLBOARD_ENABLED)
	halo.scale = Vector3.ONE * 3.2 * size
	m.add_child(halo)
	fire_emitter(m, color, int(40 * size), 1.3 * size, 2.0, 0.4 * size)
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = 3.0
	l.omni_range = 8.0 * size
	m.add_child(l)
	return m


## Tir en cloche d'un objet de a vers b.
static func lob(node: Node3D, a: Vector3, b: Vector3, height: float, duration: float, on_land: Callable) -> void:
	if not _add(node, a):
		return
	var tw := node.create_tween()
	tw.tween_method(func(t: float):
		if is_instance_valid(node):
			node.position = a.lerp(b, t) + Vector3(0, sin(t * PI) * height, 0)
			node.rotation.x += 0.25, 0.0, 1.0, duration)
	tw.tween_callback(func():
		on_land.call()
		node.queue_free())
