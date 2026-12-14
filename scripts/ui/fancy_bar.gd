class_name FancyBar
extends Control
## Barre arrondie avec dégradé, reflet et « traînée » de dégâts qui rattrape la valeur.

var value := 1.0
var trail := 1.0
var color_a := Color(0.85, 0.12, 0.1)
var color_b := Color(1.0, 0.45, 0.2)
var label := ""
var font_size := 16
var _hold := 0.0
var segments := 0          # graduations (ex. phases du boss)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_value(v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	if v < value:
		_hold = 0.35
	value = v
	if trail < value:
		trail = value


func _process(delta: float) -> void:
	_hold -= delta
	if _hold <= 0.0 and trail > value:
		trail = maxf(value, trail - delta * 0.8)
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var rad := size.y * 0.5
	_round(r.grow(2), rad + 2, Color(0.9, 0.62, 0.25, 0.9))
	_round(r, rad, Color(0.06, 0.03, 0.02, 0.92))
	var inner := r.grow(-2)
	if trail > value:
		_round(Rect2(inner.position, Vector2(inner.size.x * trail, inner.size.y)), rad - 2, Color(1, 0.92, 0.75, 0.85))
	if value > 0.0:
		var fill := Rect2(inner.position, Vector2(maxf(inner.size.x * value, inner.size.y), inner.size.y))
		# Dégradé vertical simulé par bandes
		var bands := 4
		for i in bands:
			var t := float(i) / bands
			var h := fill.size.y / bands
			var c := color_b.lerp(color_a, t)
			var band := Rect2(fill.position + Vector2(0, h * i), Vector2(fill.size.x, h + 0.5))
			draw_rect(band, c)
		# Reflet
		draw_rect(Rect2(fill.position + Vector2(rad * 0.5, 1), Vector2(maxf(fill.size.x - rad, 0), fill.size.y * 0.22)), Color(1, 1, 1, 0.22))
		# Arrondi des extrémités : on masque les coins avec la couleur du fond
		_corner_mask(inner, rad - 2)
	for i in range(1, segments):
		var x := inner.position.x + inner.size.x * float(i) / segments
		draw_line(Vector2(x, inner.position.y), Vector2(x, inner.end.y), Color(0, 0, 0, 0.6), 2.0)
	if label != "":
		var f := UiKit.body_bold if UiKit.body_bold else get_theme_default_font()
		var y := size.y * 0.5 + font_size * 0.36
		draw_string_outline(f, Vector2(0, y), label, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, 5, Color(0, 0, 0, 0.9))
		draw_string(f, Vector2(0, y), label, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, Color(1, 0.97, 0.9))


func _round(r: Rect2, rad: float, c: Color) -> void:
	rad = minf(rad, r.size.y * 0.5)
	draw_rect(Rect2(r.position + Vector2(rad, 0), Vector2(maxf(r.size.x - rad * 2.0, 0.0), r.size.y)), c)
	draw_circle(r.position + Vector2(rad, rad), rad, c)
	draw_circle(Vector2(r.end.x - rad, r.position.y + rad), rad, c)


func _corner_mask(r: Rect2, rad: float) -> void:
	# Petits coins sombres pour arrondir visuellement le remplissage.
	var bg := Color(0.06, 0.03, 0.02)
	for corner in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
		var sx := 1.0 if corner.x == r.position.x else -1.0
		var sy := 1.0 if corner.y == r.position.y else -1.0
		var pts := PackedVector2Array()
		pts.append(corner)
		for i in 7:
			var a := float(i) / 6.0 * PI * 0.5
			pts.append(corner + Vector2(sx * (rad - cos(a) * rad), sy * (rad - sin(a) * rad)))
		draw_colored_polygon(pts, bg)
