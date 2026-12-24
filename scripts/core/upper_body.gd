class_name UpperBody
extends SkeletonModifier3D
## Superpose le haut du corps d'un geste à la course : on repart en courant pendant que la hache finit son arc.

const FIRST_BONE := 2      # spine
const LAST_BONE := 14      # head
const FADE := 0.16

var _anim: Animation
var _t := 0.0
var _speed := 1.0
var _hold := 0.0           # instant du clip où le geste commence à s'effacer
var _tracks := PackedInt32Array()


static func attach(model: Node) -> UpperBody:
	var skels := model.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty() or (skels[0] as Skeleton3D).get_bone_count() <= LAST_BONE:
		return null
	var u := UpperBody.new()
	u.active = false
	skels[0].add_child(u)
	return u


func play(a: Animation, from: float, speed := 1.0, hold := 0.3) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	_anim = a
	_t = from
	_speed = maxf(speed, 0.1)
	_hold = maxf(hold, from + 0.05)
	_tracks.resize(LAST_BONE + 1)
	var prefix := String(a.track_get_path(0)).get_slice(":", 0)
	for b in LAST_BONE + 1:
		_tracks[b] = a.find_track(NodePath("%s:%s" % [prefix, sk.get_bone_name(b)]), Animation.TYPE_ROTATION_3D)
	active = true


func stop() -> void:
	active = false
	_anim = null


func is_playing() -> bool:
	return active and _anim != null


func position_in_clip() -> float:
	return _t


func _process_modification_with_delta(delta: float) -> void:
	if _anim == null:
		return
	_t += delta * _speed
	var w := 1.0 - clampf((_t - _hold) / (FADE * _speed), 0.0, 1.0)
	if w <= 0.0 or _t >= _anim.length:
		stop.call_deferred()
		return
	w = w * w * (3.0 - 2.0 * w)
	var sk := get_skeleton()
	for b in range(FIRST_BONE, LAST_BONE + 1):
		if _tracks[b] < 0:
			continue
		var q := _anim.rotation_track_interpolate(_tracks[b], _t)
		if b == FIRST_BONE and _tracks[0] >= 0 and _tracks[1] >= 0:
			# Le buste garde l'orientation du geste malgré le bassin de la course.
			var act := _anim.rotation_track_interpolate(_tracks[0], _t) * _anim.rotation_track_interpolate(_tracks[1], _t)
			var cur := sk.get_bone_pose_rotation(0) * sk.get_bone_pose_rotation(1)
			q = cur.inverse() * act * q
		sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b).slerp(q, w))
