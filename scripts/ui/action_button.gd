class_name ActionButton
extends Control
## Bouton rond façon Wild Rift : anneau or/braise, dégradé de couleur, icône, recharge en balayage.

var id := ""
var text := ""
var icon := "orb"
var radius := 45.0
var color := Color(0.3, 0.25, 0.2)
var cd_ratio := 0.0
var cd_text := ""
var unusable := false
var held := false
var corner_text := ""
var big := false
var _ready_flash := 0.0
var _was_cd := false
var _pulse := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func place(center: Vector2, r: float) -> void:
	radius = r
	size = Vector2(r * 2.0, r * 2.0)
	position = center - Vector2(r, r)
	pivot_offset = size * 0.5
	queue_redraw()


func center_global() -> Vector2:
	return global_position + Vector2(radius, radius)


func hit(p: Vector2) -> bool:
	return p.distance_to(center_global()) <= radius * 1.15


func _process(delta: float) -> void:
	var on_cd := cd_ratio > 0.0
	if _was_cd and not on_cd:
		_ready_flash = 1.0
	_was_cd = on_cd
	_ready_flash = maxf(0.0, _ready_flash - delta * 2.5)
	_pulse += delta
	var target_scale := 0.9 if held else 1.0
	scale = scale.lerp(Vector2.ONE * target_scale, clampf(delta * 20.0, 0.0, 1.0))
	queue_redraw()


func _draw() -> void:
	var c := Vector2(radius, radius)
	var r := radius
	# Halo de braise
	var glow_a := 0.22 + 0.1 * sin(_pulse * 3.0) if big else 0.15
	for i in 4:
		draw_circle(c, r + 3.0 + i * 3.0, Color(1.0, 0.45, 0.1, glow_a * (0.5 - i * 0.11)))
	draw_circle(c + Vector2(0, 4), r, Color(0, 0, 0, 0.5))
	# Anneau extérieur fer + or
	draw_circle(c, r, Color(0.12, 0.07, 0.04))
	draw_arc(c, r - 2.0, 0.0, TAU, 64, Color(0.85, 0.6, 0.25), 3.0, true)
	draw_arc(c, r - 5.0, PI * 1.05, PI * 1.95, 32, Color(1.0, 0.85, 0.5, 0.8), 2.0, true)
	# Disque intérieur en dégradé radial
	var base := color
	if unusable:
		base = Color(0.2, 0.25, 0.45)
	if held:
		base = base.lightened(0.2)
	var inner := r - 7.0
	var steps := 7
	for i in steps:
		var t := float(i) / steps
		draw_circle(c - Vector2(0, inner * 0.18 * t), inner * (1.0 - t * 0.55), base.lerp(base.lightened(0.45), t))
	# Reflet
	draw_arc(c, inner - 3.0, PI * 1.15, PI * 1.85, 24, Color(1, 1, 1, 0.25), 3.0, true)
	# Icône
	var ic_col := Color(1, 0.96, 0.88) if not unusable else Color(0.7, 0.75, 0.9)
	Icons.draw(self, icon, c, inner * 0.62, ic_col)
	# Recharge : balayage sombre
	if cd_ratio > 0.0:
		var pts := PackedVector2Array([c])
		var seg := 40
		var start := -PI * 0.5
		var span := TAU * cd_ratio
		for i in seg + 1:
			var a := start + span * float(i) / seg
			pts.append(c + Vector2(cos(a), sin(a)) * inner)
		draw_colored_polygon(pts, Color(0.02, 0.01, 0.0, 0.72))
		draw_arc(c, inner + 1.0, start, start + span, 40, Color(1.0, 0.55, 0.15), 3.0, true)
		var font := UiKit.title_bold if UiKit.title_bold else get_theme_default_font()
		var fs := int(clampf(r * 0.55, 16.0, 34.0))
		draw_string_outline(font, Vector2(0, c.y + fs * 0.35), cd_text, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, 6, Color(0, 0, 0))
		draw_string(font, Vector2(0, c.y + fs * 0.35), cd_text, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, Color(1, 0.95, 0.85))
	# Flash « prêt »
	if _ready_flash > 0.0:
		draw_arc(c, r + 4.0 + (1.0 - _ready_flash) * 10.0, 0, TAU, 48, Color(1, 0.85, 0.4, _ready_flash), 4.0, true)
		draw_circle(c, inner, Color(1, 0.9, 0.6, _ready_flash * 0.35))
	if corner_text != "":
		var cc := c + Vector2(r * 0.72, -r * 0.72)
		draw_circle(cc, 14.0, Color(0.1, 0.05, 0.03))
		draw_arc(cc, 14.0, 0, TAU, 24, Color(0.9, 0.65, 0.3), 2.0, true)
		var f2 := UiKit.body_bold if UiKit.body_bold else get_theme_default_font()
		draw_string(f2, cc + Vector2(-14, 6), corner_text, HORIZONTAL_ALIGNMENT_CENTER, 28, 18, Color(1, 0.95, 0.85))
	if text != "" and big:
		var f3 := UiKit.title_bold if UiKit.title_bold else get_theme_default_font()
		draw_string_outline(f3, Vector2(c.x - r - 30, c.y + r * 0.72), text, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0 + 60, 13, 5, Color(0, 0, 0))
		draw_string(f3, Vector2(c.x - r - 30, c.y + r * 0.72), text, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0 + 60, 13, Color(1, 0.9, 0.7))
