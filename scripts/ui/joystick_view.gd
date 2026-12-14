class_name JoystickView
extends Control
## Affichage du joystick virtuel flottant.

var active := false
var origin := Vector2.ZERO
var knob := Vector2.ZERO
var radius := 90.0
var rest := Vector2(170, 0)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _draw() -> void:
	var o := origin if active else rest
	draw_circle(o, radius, Color(0, 0, 0, 0.25 if active else 0.12))
	draw_arc(o, radius, 0.0, TAU, 48, Color(1, 1, 1, 0.35 if active else 0.15), 3.0, true)
	draw_circle(o + (knob * radius if active else Vector2.ZERO), radius * 0.42, Color(1, 1, 1, 0.45 if active else 0.2))
