class_name ActionButton
extends Control
## Bouton rond dessiné (attaque, sorts, dash, potion) avec recharge.

var id := ""
var text := ""
var radius := 45.0
var color := Color(0.3, 0.25, 0.2)
var ring_color := Color(0.85, 0.7, 0.4)
var cd_ratio := 0.0
var cd_text := ""
var unusable := false
var held := false
var corner_text := ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func place(center: Vector2, r: float) -> void:
	radius = r
	size = Vector2(r * 2.0, r * 2.0)
	position = center - Vector2(r, r)
	queue_redraw()


func center_global() -> Vector2:
	return global_position + Vector2(radius, radius)


func hit(p: Vector2) -> bool:
	return p.distance_to(center_global()) <= radius * 1.1


func _draw() -> void:
	var c := Vector2(radius, radius)
	var base := color.darkened(0.3) if unusable else color
	if held:
		base = base.lightened(0.25)
	draw_circle(c, radius, Color(0, 0, 0, 0.45))
	draw_circle(c, radius - 3.0, base)
	draw_arc(c, radius - 2.0, 0.0, TAU, 48, ring_color, 3.0, true)
	var font := get_theme_default_font()
	var fs := int(clampf(radius * 0.32, 13.0, 22.0))
	var words := text.split(" ")
	var lines: Array = []
	var cur := ""
	for w in words:
		if cur == "":
			cur = w
		elif (cur + " " + w).length() <= 9:
			cur += " " + w
		else:
			lines.append(cur)
			cur = w
	if cur != "":
		lines.append(cur)
	var total_h := lines.size() * fs
	for i in lines.size():
		var y := c.y - total_h * 0.5 + fs * (i + 0.85)
		draw_string(font, Vector2(0, y), lines[i], HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, fs, Color(1, 0.97, 0.9))
	if cd_ratio > 0.0:
		draw_circle(c, radius - 3.0, Color(0, 0, 0, 0.55))
		draw_arc(c, radius - 6.0, -PI * 0.5, -PI * 0.5 + TAU * cd_ratio, 40, Color(1, 1, 1, 0.85), 5.0, true)
		draw_string(font, Vector2(0, c.y + fs * 0.4), cd_text, HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, fs + 4, Color(1, 1, 1))
	if corner_text != "":
		draw_circle(c + Vector2(radius * 0.7, -radius * 0.7), 13.0, Color(0.1, 0.1, 0.1, 0.9))
		draw_string(font, c + Vector2(radius * 0.7 - 13, -radius * 0.7 + 6), corner_text, HORIZONTAL_ALIGNMENT_CENTER, 26, 16, Color(1, 1, 1))
