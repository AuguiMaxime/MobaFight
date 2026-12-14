class_name FireLight
extends OmniLight3D
## Lumière de flamme qui vacille doucement.

var _base := -1.0
var _t := 0.0
var _speed := 1.0


func _ready() -> void:
	_base = light_energy
	_t = randf() * 100.0
	_speed = randf_range(0.8, 1.3)


func _process(delta: float) -> void:
	_t += delta * _speed
	var f := 0.82 + 0.1 * sin(_t * 9.0) + 0.06 * sin(_t * 23.0 + 1.3) + 0.04 * sin(_t * 41.0)
	light_energy = _base * f
