class_name CameraRig
extends Node3D
## Caméra isométrique fixe qui suit le joueur, avec tremblement (trauma) et zoom d'impact.

var target: Node3D
var offset := Vector3(0, 16.5, 11.5)
var cam: Camera3D
var trauma := 0.0
var zoom := 1.0
var _zoom_goal := 1.0
var _t := 0.0
var _noise := FastNoiseLite.new()
var _lead := Vector3.ZERO        # anticipation : la caméra regarde un peu devant le héros
const LEAD_AMOUNT := 0.32
const LEAD_MAX := 2.2


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	cam = Camera3D.new()
	cam.fov = 45.0
	cam.far = 200.0
	add_child(cam)
	cam.position = offset
	cam.look_at_from_position(offset, Vector3.ZERO, Vector3.UP)
	cam.current = true
	_noise.frequency = 2.5
	Fx.camera = self


func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func punch_zoom(amount := 0.88, hold := 0.25) -> void:
	_zoom_goal = amount
	get_tree().create_timer(hold, true, false, true).timeout.connect(func(): _zoom_goal = 1.0)


func snap() -> void:
	if is_instance_valid(target):
		global_position = target.global_position
		_lead = Vector3.ZERO


func _process(delta: float) -> void:
	Fx.update_hitstop()
	var real_dt := delta / maxf(Engine.time_scale, 0.01)
	_t += real_dt
	if is_instance_valid(target):
		var goal := target.global_position
		goal.y = 0.0
		var lead_goal := Vector3.ZERO
		if target is CharacterBody3D:
			var v: Vector3 = (target as CharacterBody3D).velocity
			v.y = 0.0
			lead_goal = (v * LEAD_AMOUNT).limit_length(LEAD_MAX)
		_lead = _lead.lerp(lead_goal, clampf(real_dt * 2.5, 0.0, 1.0))
		global_position = global_position.lerp(goal + _lead, clampf(real_dt * 9.0, 0.0, 1.0))
	zoom = lerpf(zoom, _zoom_goal, clampf(real_dt * 10.0, 0.0, 1.0))
	trauma = maxf(0.0, trauma - real_dt * 1.6)
	var s := trauma * trauma
	var shake := Vector3(_noise.get_noise_2d(_t * 30.0, 0.0), _noise.get_noise_2d(0.0, _t * 30.0), 0.0) * s * 0.9
	cam.position = offset * zoom + shake
	cam.rotation.z = _noise.get_noise_2d(_t * 25.0, 50.0) * s * 0.04
