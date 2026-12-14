class_name CameraRig
extends Node3D
## Caméra isométrique fixe qui suit le joueur.

var target: Node3D
var offset := Vector3(0, 16.5, 11.5)
var cam: Camera3D


func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 45.0
	cam.far = 200.0
	add_child(cam)
	cam.position = offset
	cam.look_at_from_position(offset, Vector3.ZERO, Vector3.UP)
	cam.current = true


func snap() -> void:
	if is_instance_valid(target):
		global_position = target.global_position


func _process(delta: float) -> void:
	if is_instance_valid(target):
		var goal := target.global_position
		goal.y = 0.0
		global_position = global_position.lerp(goal, clampf(delta * 8.0, 0.0, 1.0))
