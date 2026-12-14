class_name IconButton
extends Button
## Bouton rond en bois avec une icône dessinée.

var icon_kind := "bag"
var badge := false


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	flat = true
	custom_minimum_size = Vector2(64, 64)


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 2.0
	draw_circle(c + Vector2(0, 3), r, Color(0, 0, 0, 0.45))
	draw_circle(c, r, Color(0.16, 0.09, 0.05))
	var base := Color(0.42, 0.25, 0.12)
	if is_hovered():
		base = base.lightened(0.15)
	if button_pressed or (get_draw_mode() == DRAW_PRESSED):
		base = base.darkened(0.2)
	for i in 5:
		var t := float(i) / 5.0
		draw_circle(c - Vector2(0, r * 0.12 * t), (r - 4.0) * (1.0 - t * 0.5), base.lerp(base.lightened(0.35), t))
	draw_arc(c, r - 1.5, 0, TAU, 48, Color(0.9, 0.62, 0.25), 2.5, true)
	Icons.draw(self, icon_kind, c, r * 0.55, Color(1, 0.93, 0.8))
	if badge:
		draw_circle(c + Vector2(r * 0.7, -r * 0.7), 7.0, Color(1, 0.45, 0.1))
		draw_arc(c + Vector2(r * 0.7, -r * 0.7), 7.0, 0, TAU, 16, Color(1, 0.9, 0.6), 1.5, true)
