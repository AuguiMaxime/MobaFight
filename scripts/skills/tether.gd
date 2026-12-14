class_name Tether
extends Node3D
## Lien canalisé entre le lanceur et une cible : draine la vie à chaque tick.

var source: Actor
var target: Actor
var mult := 1.0          # dégâts totaux (multiplicateur de puissance)
var duration := 2.5
var tick := 0.25
var max_range := 12.0
var drain := 0.6
var color := Color(0.3, 1.0, 0.4)
var opts := {}

var _t := 0.0
var _acc := 0.0
var _mesh: MeshInstance3D
var _im: ImmediateMesh
var _mat: StandardMaterial3D


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	_im = ImmediateMesh.new()
	_mesh.mesh = _im
	_mat = Fx.mat(color, true, 1.0, "", true).duplicate()
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	Fx.flash(_tgt_pos(), color, 2.5, 0.25)


func _src_pos() -> Vector3:
	return source.global_position + Vector3(0, 1.2, 0) + source.forward() * 0.5


func _tgt_pos() -> Vector3:
	return target.global_position + Vector3(0, 1.0, 0)


func _process(delta: float) -> void:
	if not is_instance_valid(source) or not source.alive or not is_instance_valid(target) or not target.alive \
			or Combat.flat_dist(source.global_position, target.global_position) > max_range:
		_finish()
		return
	_t += delta
	var a := _src_pos()
	var b := _tgt_pos()
	# Rayon ondulant redessiné chaque image (deux brins torsadés).
	_im.clear_surfaces()
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _mat)
	var d := b - a
	var side := d.cross(Vector3.UP).normalized()
	var segs := 16
	for strand in 2:
		var ph := _t * 14.0 + strand * PI
		var w := 0.16 if strand == 0 else 0.08
		for i in segs:
			var t0 := float(i) / segs
			var t1 := float(i + 1) / segs
			var o0 := side * sin(t0 * 9.0 + ph) * 0.18 * sin(t0 * PI) + Vector3(0, cos(t0 * 7.0 + ph) * 0.12 * sin(t0 * PI), 0)
			var o1 := side * sin(t1 * 9.0 + ph) * 0.18 * sin(t1 * PI) + Vector3(0, cos(t1 * 7.0 + ph) * 0.12 * sin(t1 * PI), 0)
			var p0 := a + d * t0 + o0
			var p1 := a + d * t1 + o1
			var up := Vector3(0, w, 0)
			_im.surface_add_vertex(p0 - up)
			_im.surface_add_vertex(p0 + up)
			_im.surface_add_vertex(p1 + up)
			_im.surface_add_vertex(p0 - up)
			_im.surface_add_vertex(p1 + up)
			_im.surface_add_vertex(p1 - up)
	_im.surface_end()
	_acc += delta
	if _acc >= tick:
		_acc -= tick
		var per := mult * tick / duration
		Combat.hit(source, target, per, opts)
		# Âmes qui remontent le lien vers le lanceur
		Fx.particles(b, {"amount": 6, "life": 0.35, "speed": d.length() * 2.6, "speed_min": d.length() * 2.0, "tex": "soft",
			"color": color, "size": 0.45, "size_min": 0.2, "dir": -d.normalized(), "spread": 6.0, "gravity": Vector3.ZERO, "damping": 0.0})
		Fx.flash(a, color, 1.0, 0.12)
	if _t >= duration:
		_finish()


func _finish() -> void:
	if is_instance_valid(target):
		Fx.burst(_tgt_pos(), 0.8, color)
	queue_free()
