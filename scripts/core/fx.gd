class_name Fx
extends RefCounted
## Effets visuels simples (aucune texture nécessaire).

static var world: Node3D
static var _mats := {}


static func mat(color: Color, emissive := true, alpha := 1.0) -> StandardMaterial3D:
	var key := "%s_%s_%s" % [color.to_html(), emissive, alpha]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m


static func _add(node: Node3D, pos: Vector3) -> void:
	if world == null or not is_instance_valid(world):
		node.queue_free()
		return
	node.position = pos
	world.add_child(node)


static func disc(radius: float, color: Color, alpha: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.04
	cm.radial_segments = 32
	cm.rings = 1
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func ring(pos: Vector3, radius: float, color: Color, duration := 0.35) -> void:
	var d := disc(radius, color, 0.6)
	_add(d, pos + Vector3(0, 0.08, 0))
	if not d.is_inside_tree():
		return
	d.scale = Vector3(0.2, 1, 0.2)
	var tw := d.create_tween()
	tw.set_parallel(true)
	tw.tween_property(d, "scale", Vector3(1, 1, 1), duration)
	tw.tween_property(d.material_override, "albedo_color:a", 0.0, duration)
	tw.chain().tween_callback(d.queue_free)


static func burst(pos: Vector3, radius: float, color: Color, duration := 0.3) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, 0.7)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(mi, pos)
	if not mi.is_inside_tree():
		return
	mi.scale = Vector3.ONE * 0.3
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE, duration)
	tw.tween_property(m, "albedo_color:a", 0.0, duration)
	tw.chain().tween_callback(mi.queue_free)


static func telegraph(pos: Vector3, radius: float, color: Color, duration: float) -> void:
	# Cercle d'avertissement qui se remplit jusqu'à l'impact.
	var outer := disc(radius, color, 0.25)
	_add(outer, pos + Vector3(0, 0.06, 0))
	if not outer.is_inside_tree():
		return
	var inner := disc(radius, color, 0.45)
	outer.add_child(inner)
	inner.position = Vector3(0, 0.01, 0)
	inner.scale = Vector3(0.05, 1, 0.05)
	var tw := outer.create_tween()
	tw.tween_property(inner, "scale", Vector3(1, 1, 1), duration)
	tw.tween_callback(outer.queue_free)


static func cone_flash(pos: Vector3, dir: Vector3, length: float, angle_deg: float, color: Color) -> void:
	# Arc de frappe au sol (approximation : disque partiel).
	var mi := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	mi.mesh = im
	var m := mat(color, true, 0.5)
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, m)
	var steps := 12
	var half := deg_to_rad(angle_deg) * 0.5
	var base_angle := atan2(dir.x, dir.z)
	for i in steps:
		var a0 := base_angle - half + (2.0 * half) * float(i) / steps
		var a1 := base_angle - half + (2.0 * half) * float(i + 1) / steps
		im.surface_add_vertex(Vector3.ZERO)
		im.surface_add_vertex(Vector3(sin(a0), 0, cos(a0)) * length)
		im.surface_add_vertex(Vector3(sin(a1), 0, cos(a1)) * length)
	im.surface_end()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(mi, pos + Vector3(0, 0.1, 0))
	if not mi.is_inside_tree():
		return
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(1.05, 1, 1.05), 0.18)
	tw.tween_callback(mi.queue_free)


static func number(pos: Vector3, value: float, color: Color, crit := false) -> void:
	var l := Label3D.new()
	l.text = str(int(round(value)))
	if crit:
		l.text += " !"
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 64 if crit else 44
	l.outline_size = 12
	l.modulate = color
	l.pixel_size = 0.006
	_add(l, pos + Vector3(randf_range(-0.4, 0.4), 2.2, 0))
	if not l.is_inside_tree():
		return
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + 1.2, 0.8)
	tw.tween_property(l, "modulate:a", 0.0, 0.8).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)


static func text(pos: Vector3, txt: String, color: Color) -> void:
	var l := Label3D.new()
	l.text = txt
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 48
	l.outline_size = 12
	l.modulate = color
	l.pixel_size = 0.006
	_add(l, pos + Vector3(0, 2.6, 0))
	if not l.is_inside_tree():
		return
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y + 1.0, 1.0)
	tw.tween_callback(l.queue_free)
