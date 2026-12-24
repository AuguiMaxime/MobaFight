class_name WeaponTrail
extends MeshInstance3D
## Ruban lumineux qui suit la vraie trajectoire de la lame pendant la frappe.

## La courbe est lue dans le clip lui-même : elle reste lisse même à 30 images par seconde.

const LIFE := 0.11             # longueur du ruban, en secondes de clip
const STEP := 1.0 / 120.0

var _actor: Actor
var _sk: Skeleton3D
var _slot := -1
var _tip := 1.0
var _im := ImmediateMesh.new()
var _curve: Array = []         # positions de la main (repère du squelette), une tous les STEP
var _from := 0.0
var _to := 0.0
var _speed := 1.0
var _t := 0.0                  # temps du clip ; continue après la frappe pour l'effacement
var _loop := 0.0
var _color := Color.WHITE

static var _mat: StandardMaterial3D
static var _curves := {}       # clip -> courbe


static func attach(actor: Actor, model: Node) -> WeaponTrail:
	var hand: BoneAttachment3D = null
	var tip := 0.0
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var p: Node = mi.get_parent()
		while p and p != model and not (p is BoneAttachment3D):
			p = p.get_parent()
		if p is BoneAttachment3D and ModelUtil.RIGHT_HAND.has((p as BoneAttachment3D).bone_name) and (mi as MeshInstance3D).visible:
			var bb: AABB = (mi as MeshInstance3D).get_aabb()
			if bb.end.y > tip:
				tip = bb.end.y
				hand = p
	if hand == null or tip < 0.6:
		return null    # mains nues ou arbalète : pas de traînée
	var t := WeaponTrail.new()
	t._actor = actor
	t._sk = hand.get_parent()
	t._slot = t._sk.find_bone(hand.bone_name)
	t._tip = tip
	t.mesh = t._im
	t.top_level = true
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	t.process_priority = 100
	t.set_process(false)
	actor.add_child(t)
	return t


func watch(a: Animation, speed: float, color: Color) -> void:
	var window: Array = a.get_meta("trail", [])
	stop()
	if window.size() != 2:
		return
	_from = window[0]
	_to = window[1]
	_speed = speed
	_t = 0.0
	_loop = a.length if a.loop_mode != Animation.LOOP_NONE else 0.0
	_color = color.lightened(0.25)
	if not _curves.has(a):
		_curves[a] = _build_curve(a, _from, minf(_to, a.length))
	_curve = _curves[a]
	visible = true
	set_process(true)


func stop() -> void:
	_curve = []
	_im.clear_surfaces()
	set_process(false)


## Remonte la chaîne d'os jusqu'à la main à chaque pas de temps.
func _build_curve(a: Animation, from: float, to: float) -> Array:
	var chain: Array = []
	var b := _slot
	var prefix := String(a.track_get_path(0)).get_slice(":", 0)
	while b >= 0:
		var path := NodePath("%s:%s" % [prefix, _sk.get_bone_name(b)])
		chain.push_front([_sk.get_bone_rest(b), a.find_track(path, Animation.TYPE_ROTATION_3D), a.find_track(path, Animation.TYPE_POSITION_3D)])
		b = _sk.get_bone_parent(b)
	var out: Array = []
	for i in int(ceilf((to - from) / STEP)) + 1:
		var t := minf(from + i * STEP, to)
		var x := Transform3D.IDENTITY
		for c in chain:
			var l: Transform3D = c[0]
			if c[1] >= 0:
				l.basis = Basis(a.rotation_track_interpolate(c[1], t))
			if c[2] >= 0:
				l.origin = a.position_track_interpolate(c[2], t)
			x = x * l
		out.append(x)
	return out


func _process(delta: float) -> void:
	_t += delta * _speed
	if _loop > 0.0:
		if _actor.current_anim != _actor._action_anim:
			stop()
			return
	elif _t > _to + LIFE or _curve.is_empty():
		stop()
		return
	global_transform = _sk.global_transform
	_im.clear_surfaces()
	if _t <= _from:
		return
	var n := _curve.size()
	var head := (minf(_t, _to) - _from) / STEP
	var first := (_t - LIFE - _from) / STEP
	if _loop <= 0.0:
		first = maxf(first, 0.0)
	var steps := int(ceilf(head - first))
	if steps < 2:
		return
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.vertex_color_use_as_albedo = true
	# Deux bandes : dégradé doux côté manche, bord vif puis estompé côté pointe.
	for band in [[0.3, 0.86, 0.0, 0.8], [0.86, 1.03, 0.8, 0.0]]:
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _mat)
		for i in steps + 1:
			var f := lerpf(first, head, float(i) / steps)
			var i0 := int(floorf(f))
			var x: Transform3D
			if _loop > 0.0:
				x = _curve[posmod(i0, n - 1)]
			else:
				x = (_curve[clampi(i0, 0, n - 1)] as Transform3D).interpolate_with(_curve[clampi(i0 + 1, 0, n - 1)], f - i0)
			var age := 1.0 - (_t - (_from + f * STEP)) / LIFE
			var c := _color
			c.a = clampf(age, 0.0, 1.0)
			c.a = c.a * c.a
			var ca := c
			ca.a *= band[2]
			c.a *= band[3]
			_im.surface_set_color(ca)
			_im.surface_add_vertex(x * Vector3(0, _tip * band[0], 0))
			_im.surface_set_color(c)
			_im.surface_add_vertex(x * Vector3(0, _tip * band[1], 0))
		_im.surface_end()
