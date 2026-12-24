class_name Icons
extends RefCounted
## Icônes vectorielles dessinées en code (aucune image nécessaire).

const SKILL_ICONS := {
	"axe_swing": "axe", "sword_slash": "sword", "fire_bolt": "orb", "bolt_shot": "bolt", "quick_bolt": "bolt",
	"shadow_bolt": "orb", "charge": "charge", "shatter": "quake", "war_cry": "cry", "shield_bash": "shield",
	"holy_hammer": "hammer", "healing_aura": "heal", "fireball": "fireball", "flame_wall": "flames",
	"frost_nova": "snow", "piercing_shot": "pierce", "volley": "volley", "backflip": "back", "bear_trap": "trap",
	"sic_em": "paw", "explosive_bolt": "burst", "summon_imps": "horns", "life_drain": "drop", "corruption": "skull",
	"whirlwind": "spiral", "consecration": "sun", "meteor": "comet", "arrow_rain": "rain", "pack_frenzy": "wolf",
	"infernal_golem": "fist",
}


static func for_skill(skill_id: String) -> String:
	return SKILL_ICONS.get(skill_id, "orb")


static func _poly(ci: CanvasItem, pts: Array, color: Color) -> void:
	var p := PackedVector2Array(pts)
	ci.draw_colored_polygon(p, color)


static func _line(ci: CanvasItem, a: Vector2, b: Vector2, color: Color, w: float) -> void:
	ci.draw_line(a, b, color, w, true)


static func _arrow(ci: CanvasItem, from: Vector2, to: Vector2, color: Color, w: float, head: float) -> void:
	_line(ci, from, to, color, w)
	var d := (to - from).normalized()
	var n := Vector2(-d.y, d.x)
	_poly(ci, [to + d * head * 0.6, to - d * head * 0.6 + n * head * 0.6, to - d * head * 0.6 - n * head * 0.6], color)


## Dessine l'icône `kind` centrée en c, de rayon r.
static func draw(ci: CanvasItem, kind: String, c: Vector2, r: float, color := Color(1, 0.95, 0.85)) -> void:
	var w := maxf(2.0, r * 0.13)
	var shadow := Color(0, 0, 0, 0.45)
	# Ombre portée légère
	if kind != "none":
		_draw_shape(ci, kind, c + Vector2(1.5, 2), r, shadow, w)
	_draw_shape(ci, kind, c, r, color, w)


static func _draw_shape(ci: CanvasItem, kind: String, c: Vector2, r: float, col: Color, w: float) -> void:
	match kind:
		"sword":
			_line(ci, c + Vector2(-0.6, 0.6) * r, c + Vector2(0.65, -0.65) * r, col, w * 1.3)
			_line(ci, c + Vector2(-0.55, 0.15) * r, c + Vector2(-0.15, 0.55) * r, col, w)
			_line(ci, c + Vector2(-0.6, 0.6) * r, c + Vector2(-0.8, 0.8) * r, col, w * 1.5)
		"axe":
			_line(ci, c + Vector2(-0.6, 0.7) * r, c + Vector2(0.4, -0.5) * r, col, w)
			_poly(ci, [c + Vector2(0.1, -0.75) * r, c + Vector2(0.75, -0.3) * r, c + Vector2(0.5, 0.05) * r, c + Vector2(0.2, -0.3) * r], col)
			_poly(ci, [c + Vector2(0.15, -0.8) * r, c + Vector2(-0.25, -0.65) * r, c + Vector2(0.0, -0.35) * r], col)
		"orb":
			ci.draw_circle(c, r * 0.42, col)
			ci.draw_arc(c, r * 0.62, -0.5, 1.8, 16, col, w * 0.7, true)
			ci.draw_arc(c, r * 0.62, 2.6, 4.6, 16, col, w * 0.7, true)
		"bolt":
			_arrow(ci, c + Vector2(-0.7, 0.7) * r, c + Vector2(0.55, -0.55) * r, col, w, r * 0.5)
			_line(ci, c + Vector2(-0.7, 0.7) * r, c + Vector2(-0.85, 0.45) * r, col, w * 0.8)
			_line(ci, c + Vector2(-0.7, 0.7) * r, c + Vector2(-0.45, 0.85) * r, col, w * 0.8)
		"charge":
			for i in 3:
				var x := (-0.55 + i * 0.4) * r
				_line(ci, c + Vector2(x, -0.5 * r), c + Vector2(x + 0.35 * r, 0), col, w)
				_line(ci, c + Vector2(x + 0.35 * r, 0), c + Vector2(x, 0.5 * r), col, w)
		"quake":
			_line(ci, c + Vector2(-0.8, 0.5) * r, c + Vector2(0.8, 0.5) * r, col, w)
			var pts := [Vector2(0, 0.5), Vector2(-0.15, 0.1), Vector2(0.15, -0.15), Vector2(-0.1, -0.6)]
			for i in pts.size() - 1:
				_line(ci, c + pts[i] * r, c + pts[i + 1] * r, col, w)
			ci.draw_arc(c + Vector2(0, 0.5 * r), r * 0.7, PI + 0.4, TAU - 0.4, 12, col, w * 0.6, true)
		"cry":
			_poly(ci, [c + Vector2(-0.7, -0.25) * r, c + Vector2(-0.3, -0.25) * r, c + Vector2(0.05, -0.6) * r, c + Vector2(0.05, 0.6) * r, c + Vector2(-0.3, 0.25) * r, c + Vector2(-0.7, 0.25) * r], col)
			ci.draw_arc(c + Vector2(0.05, 0), r * 0.45, -0.8, 0.8, 10, col, w * 0.7, true)
			ci.draw_arc(c + Vector2(0.05, 0), r * 0.75, -0.8, 0.8, 10, col, w * 0.7, true)
		"shield":
			_poly(ci, [c + Vector2(-0.6, -0.7) * r, c + Vector2(0.6, -0.7) * r, c + Vector2(0.6, 0.0) * r, c + Vector2(0, 0.8) * r, c + Vector2(-0.6, 0.0) * r], col)
			_poly(ci, [c + Vector2(-0.12, -0.5) * r, c + Vector2(0.12, -0.5) * r, c + Vector2(0.12, 0.45) * r, c + Vector2(-0.12, 0.45) * r], Color(0, 0, 0, 0.35))
		"hammer":
			_line(ci, c + Vector2(-0.55, 0.7) * r, c + Vector2(0.25, -0.1) * r, col, w)
			_poly(ci, [c + Vector2(-0.05, -0.75) * r, c + Vector2(0.75, 0.05) * r, c + Vector2(0.45, 0.35) * r, c + Vector2(-0.35, -0.45) * r], col)
		"heal":
			_poly(ci, [c + Vector2(-0.2, -0.7) * r, c + Vector2(0.2, -0.7) * r, c + Vector2(0.2, -0.2) * r, c + Vector2(0.7, -0.2) * r, c + Vector2(0.7, 0.2) * r, c + Vector2(0.2, 0.2) * r, c + Vector2(0.2, 0.7) * r, c + Vector2(-0.2, 0.7) * r, c + Vector2(-0.2, 0.2) * r, c + Vector2(-0.7, 0.2) * r, c + Vector2(-0.7, -0.2) * r, c + Vector2(-0.2, -0.2) * r], col)
		"fireball":
			ci.draw_circle(c + Vector2(0.2, -0.2) * r, r * 0.38, col)
			_poly(ci, [c + Vector2(-0.05, -0.45) * r, c + Vector2(-0.8, 0.75) * r, c + Vector2(0.45, 0.05) * r], col)
		"flames":
			for i in 3:
				var x := (-0.5 + i * 0.5) * r
				var h := r * (0.9 if i == 1 else 0.65)
				_poly(ci, [c + Vector2(x - 0.22 * r, 0.6 * r), c + Vector2(x, 0.6 * r - h), c + Vector2(x + 0.22 * r, 0.6 * r)], col)
			_line(ci, c + Vector2(-0.8, 0.65) * r, c + Vector2(0.8, 0.65) * r, col, w)
		"snow":
			for i in 3:
				var a := i * PI / 3.0
				var d := Vector2(cos(a), sin(a)) * r * 0.75
				_line(ci, c - d, c + d, col, w)
				for s: float in [-1.0, 1.0]:
					var tip: Vector2 = c + d * s * 0.6
					var n := d.normalized().rotated(PI / 4.0) * r * 0.2
					var n2 := d.normalized().rotated(-PI / 4.0) * r * 0.2
					_line(ci, tip, tip + n * s, col, w * 0.7)
					_line(ci, tip, tip + n2 * s, col, w * 0.7)
		"pierce":
			_arrow(ci, c + Vector2(-0.8, 0), c + Vector2(0.65, 0), col, w, r * 0.45)
			ci.draw_arc(c + Vector2(-0.1, 0) * r, r * 0.35, PI * 0.5, PI * 1.5, 10, col, w * 0.7, true)
		"volley":
			for a in [-0.5, 0.0, 0.5]:
				var d := Vector2(0, -1).rotated(a)
				_arrow(ci, c + Vector2(0, 0.7 * r), c + Vector2(0, 0.7 * r) + d * r * 1.25, col, w * 0.8, r * 0.35)
		"back":
			ci.draw_arc(c, r * 0.55, PI * 0.2, PI * 1.4, 16, col, w, true)
			var tip := c + Vector2(cos(PI * 1.4), sin(PI * 1.4)) * r * 0.55
			_poly(ci, [tip + Vector2(-0.35, 0.05) * r, tip + Vector2(0.15, -0.3) * r, tip + Vector2(0.2, 0.25) * r], col)
		"trap":
			ci.draw_arc(c, r * 0.65, PI, TAU, 16, col, w, true)
			ci.draw_arc(c, r * 0.65, 0, PI, 16, col, w, true)
			for i in 5:
				var x := (-0.5 + i * 0.25) * r
				_poly(ci, [c + Vector2(x - 0.1 * r, -0.05 * r), c + Vector2(x, -0.4 * r), c + Vector2(x + 0.1 * r, -0.05 * r)], col)
				_poly(ci, [c + Vector2(x - 0.1 * r, 0.05 * r), c + Vector2(x, 0.4 * r), c + Vector2(x + 0.1 * r, 0.05 * r)], col)
		"paw":
			ci.draw_circle(c + Vector2(0, 0.25) * r, r * 0.33, col)
			for p in [Vector2(-0.45, -0.2), Vector2(-0.15, -0.5), Vector2(0.15, -0.5), Vector2(0.45, -0.2)]:
				ci.draw_circle(c + p * r, r * 0.15, col)
		"burst":
			var pts: Array = []
			for i in 16:
				var rr := r * (0.85 if i % 2 == 0 else 0.4)
				var a := i * TAU / 16.0
				pts.append(c + Vector2(cos(a), sin(a)) * rr)
			_poly(ci, pts, col)
		"horns":
			ci.draw_circle(c + Vector2(0, 0.15) * r, r * 0.42, col)
			_poly(ci, [c + Vector2(-0.35, -0.1) * r, c + Vector2(-0.75, -0.8) * r, c + Vector2(-0.1, -0.25) * r], col)
			_poly(ci, [c + Vector2(0.35, -0.1) * r, c + Vector2(0.75, -0.8) * r, c + Vector2(0.1, -0.25) * r], col)
			ci.draw_circle(c + Vector2(-0.15, 0.1) * r, r * 0.08, Color(0, 0, 0, 0.6))
			ci.draw_circle(c + Vector2(0.15, 0.1) * r, r * 0.08, Color(0, 0, 0, 0.6))
		"drop":
			ci.draw_circle(c + Vector2(0, 0.2) * r, r * 0.45, col)
			_poly(ci, [c + Vector2(-0.4, 0.05) * r, c + Vector2(0, -0.8) * r, c + Vector2(0.4, 0.05) * r], col)
		"skull":
			ci.draw_circle(c + Vector2(0, -0.1) * r, r * 0.55, col)
			_poly(ci, [c + Vector2(-0.3, 0.3) * r, c + Vector2(0.3, 0.3) * r, c + Vector2(0.25, 0.7) * r, c + Vector2(-0.25, 0.7) * r], col)
			ci.draw_circle(c + Vector2(-0.22, -0.1) * r, r * 0.15, Color(0, 0, 0, 0.7))
			ci.draw_circle(c + Vector2(0.22, -0.1) * r, r * 0.15, Color(0, 0, 0, 0.7))
		"spiral":
			var prev := c
			for i in 40:
				var t := float(i) / 39.0
				var a := t * TAU * 1.6
				var p := c + Vector2(cos(a), sin(a)) * r * 0.8 * t
				if i > 0:
					_line(ci, prev, p, col, w)
				prev = p
		"sun":
			ci.draw_circle(c, r * 0.32, col)
			for i in 8:
				var a := i * TAU / 8.0
				_line(ci, c + Vector2(cos(a), sin(a)) * r * 0.48, c + Vector2(cos(a), sin(a)) * r * 0.8, col, w)
		"comet":
			ci.draw_circle(c + Vector2(0.35, 0.35) * r, r * 0.32, col)
			for o in [-0.18, 0.0, 0.18]:
				_line(ci, c + Vector2(0.2 + o, 0.2 - o) * r, c + Vector2(-0.7 + o, -0.7 - o) * r, col, w * 0.8)
		"rain":
			for x in [-0.5, 0.0, 0.5]:
				_arrow(ci, c + Vector2(x * r, -0.8 * r), c + Vector2(x * r, 0.55 * r + (0.15 * r if x == 0.0 else 0.0)), col, w * 0.75, r * 0.3)
		"wolf":
			_poly(ci, [c + Vector2(-0.6, -0.7) * r, c + Vector2(-0.25, -0.3) * r, c + Vector2(0.25, -0.3) * r, c + Vector2(0.6, -0.7) * r, c + Vector2(0.55, 0.1) * r, c + Vector2(0, 0.75) * r, c + Vector2(-0.55, 0.1) * r], col)
			ci.draw_circle(c + Vector2(-0.22, -0.05) * r, r * 0.09, Color(0, 0, 0, 0.6))
			ci.draw_circle(c + Vector2(0.22, -0.05) * r, r * 0.09, Color(0, 0, 0, 0.6))
		"fist":
			_poly(ci, [c + Vector2(-0.55, -0.45) * r, c + Vector2(0.55, -0.45) * r, c + Vector2(0.6, 0.3) * r, c + Vector2(0.2, 0.75) * r, c + Vector2(-0.4, 0.75) * r, c + Vector2(-0.6, 0.3) * r], col)
			for i in 3:
				_line(ci, c + Vector2(-0.2 + i * 0.27, -0.45) * r, c + Vector2(-0.2 + i * 0.27, -0.05) * r, Color(0, 0, 0, 0.4), w * 0.6)
		"dash":
			for i in 3:
				var y := (-0.4 + i * 0.4) * r
				_line(ci, c + Vector2(-0.7 * r + i * 0.1 * r, y), c + Vector2(0.3 * r, y), col, w * 0.8)
			_arrow(ci, c + Vector2(0.0, 0.0), c + Vector2(0.75, 0) * r, col, w, r * 0.4)
		"potion":
			ci.draw_circle(c + Vector2(0, 0.25) * r, r * 0.5, col)
			_poly(ci, [c + Vector2(-0.15, -0.3) * r, c + Vector2(0.15, -0.3) * r, c + Vector2(0.15, -0.7) * r, c + Vector2(-0.15, -0.7) * r], col)
			ci.draw_circle(c + Vector2(-0.15, 0.15) * r, r * 0.12, Color(1, 1, 1, 0.5))
		"bag":
			ci.draw_circle(c + Vector2(0, 0.2) * r, r * 0.55, col)
			_poly(ci, [c + Vector2(-0.3, -0.3) * r, c + Vector2(0.3, -0.3) * r, c + Vector2(0.15, -0.6) * r, c + Vector2(-0.15, -0.6) * r], col)
			_line(ci, c + Vector2(-0.35, -0.3) * r, c + Vector2(0.35, -0.3) * r, Color(0, 0, 0, 0.5), w * 0.6)
		"star":
			var pts: Array = []
			for i in 10:
				var rr := r * (0.8 if i % 2 == 0 else 0.35)
				var a := -PI / 2.0 + i * TAU / 10.0
				pts.append(c + Vector2(cos(a), sin(a)) * rr)
			_poly(ci, pts, col)
		"gear":
			ci.draw_circle(c, r * 0.5, col)
			for i in 8:
				var a := i * TAU / 8.0
				var d := Vector2(cos(a), sin(a))
				var n := Vector2(-d.y, d.x)
				_poly(ci, [c + d * r * 0.45 + n * r * 0.13, c + d * r * 0.8 + n * r * 0.1, c + d * r * 0.8 - n * r * 0.1, c + d * r * 0.45 - n * r * 0.13], col)
			ci.draw_circle(c, r * 0.2, Color(0.15, 0.08, 0.04))
		"coin":
			ci.draw_circle(c, r * 0.75, col)
			ci.draw_arc(c, r * 0.5, 0, TAU, 16, col.darkened(0.35), w * 0.6, true)
		"crystal":
			_poly(ci, [c + Vector2(0, -0.8) * r, c + Vector2(0.5, -0.1) * r, c + Vector2(0, 0.8) * r, c + Vector2(-0.5, -0.1) * r], col)
			_line(ci, c + Vector2(0, -0.8) * r, c + Vector2(0, 0.8) * r, Color(1, 1, 1, 0.35), w * 0.5)
		"helm":
			_poly(ci, [c + Vector2(-0.65, 0.35) * r, c + Vector2(-0.6, -0.2) * r, c + Vector2(-0.3, -0.6) * r, c + Vector2(0.3, -0.6) * r, c + Vector2(0.6, -0.2) * r, c + Vector2(0.65, 0.35) * r, c + Vector2(0.2, 0.35) * r, c + Vector2(0.2, 0.0) * r, c + Vector2(-0.2, 0.0) * r, c + Vector2(-0.2, 0.35) * r], col)
			_line(ci, c + Vector2(0, -0.6) * r, c + Vector2(0, -0.85) * r, col, w)
		"chest":
			_poly(ci, [c + Vector2(-0.75, -0.45) * r, c + Vector2(-0.3, -0.7) * r, c + Vector2(0, -0.5) * r, c + Vector2(0.3, -0.7) * r, c + Vector2(0.75, -0.45) * r, c + Vector2(0.5, -0.1) * r, c + Vector2(0.45, 0.75) * r, c + Vector2(-0.45, 0.75) * r, c + Vector2(-0.5, -0.1) * r], col)
			_line(ci, c + Vector2(0, -0.45) * r, c + Vector2(0, 0.7) * r, Color(0, 0, 0, 0.35), w * 0.6)
		"gloves":
			_poly(ci, [c + Vector2(-0.45, 0.8) * r, c + Vector2(-0.5, -0.1) * r, c + Vector2(-0.4, -0.65) * r, c + Vector2(0.4, -0.65) * r, c + Vector2(0.55, -0.1) * r, c + Vector2(0.8, -0.3) * r, c + Vector2(0.75, 0.15) * r, c + Vector2(0.45, 0.45) * r, c + Vector2(0.4, 0.8) * r], col)
		"boots":
			_poly(ci, [c + Vector2(-0.35, -0.75) * r, c + Vector2(0.2, -0.75) * r, c + Vector2(0.2, 0.2) * r, c + Vector2(0.75, 0.4) * r, c + Vector2(0.75, 0.75) * r, c + Vector2(-0.35, 0.75) * r], col)
		"ring":
			ci.draw_arc(c + Vector2(0, 0.15) * r, r * 0.5, 0, TAU, 24, col, w * 1.2, true)
			_poly(ci, [c + Vector2(0, -0.8) * r, c + Vector2(0.25, -0.5) * r, c + Vector2(0, -0.3) * r, c + Vector2(-0.25, -0.5) * r], col)
		"amulet":
			ci.draw_arc(c + Vector2(0, -0.35) * r, r * 0.55, 0.2, PI - 0.2, 16, col, w * 0.7, true)
			_poly(ci, [c + Vector2(0, 0.05) * r, c + Vector2(0.35, 0.4) * r, c + Vector2(0, 0.85) * r, c + Vector2(-0.35, 0.4) * r], col)
		"log":
			for i in 3:
				var y := (0.45 - i * 0.42) * r
				var x0 := (-0.1 if i == 1 else 0.0) * r
				_poly(ci, [c + Vector2(-0.75 * r + x0, y - 0.18 * r), c + Vector2(0.6 * r + x0, y - 0.18 * r), c + Vector2(0.6 * r + x0, y + 0.18 * r), c + Vector2(-0.75 * r + x0, y + 0.18 * r)], col)
				ci.draw_circle(c + Vector2(0.6 * r + x0, y), r * 0.2, col.lightened(0.3))
		"ore":
			_poly(ci, [c + Vector2(-0.8, 0.7) * r, c + Vector2(-0.5, -0.1) * r, c + Vector2(0.0, -0.45) * r, c + Vector2(0.55, -0.2) * r, c + Vector2(0.8, 0.7) * r], col.darkened(0.35))
			_poly(ci, [c + Vector2(-0.1, -0.85) * r, c + Vector2(0.15, -0.2) * r, c + Vector2(-0.1, 0.3) * r, c + Vector2(-0.35, -0.2) * r], col)
			_poly(ci, [c + Vector2(0.35, -0.55) * r, c + Vector2(0.55, -0.05) * r, c + Vector2(0.3, 0.3) * r, c + Vector2(0.15, -0.05) * r], col)
		"herb":
			_line(ci, c + Vector2(0, 0.8) * r, c + Vector2(0, -0.3) * r, col, w)
			_poly(ci, [c + Vector2(0, 0.1) * r, c + Vector2(-0.7, -0.2) * r, c + Vector2(-0.45, 0.35) * r], col)
			_poly(ci, [c + Vector2(0, -0.1) * r, c + Vector2(0.7, -0.45) * r, c + Vector2(0.5, 0.15) * r], col)
			ci.draw_circle(c + Vector2(0, -0.5) * r, r * 0.25, col.lightened(0.35))
		"scroll":
			_poly(ci, [c + Vector2(-0.5, -0.65) * r, c + Vector2(0.5, -0.65) * r, c + Vector2(0.5, 0.65) * r, c + Vector2(-0.5, 0.65) * r], col)
			_line(ci, c + Vector2(-0.7, -0.7) * r, c + Vector2(0.7, -0.7) * r, col.lightened(0.2), w * 1.8)
			_line(ci, c + Vector2(-0.7, 0.7) * r, c + Vector2(0.7, 0.7) * r, col.lightened(0.2), w * 1.8)
			for i in 3:
				_line(ci, c + Vector2(-0.3, -0.3 + i * 0.3) * r, c + Vector2(0.3, -0.3 + i * 0.3) * r, Color(0.2, 0.1, 0.05, 0.75), w * 0.6)
		"close":
			_line(ci, c + Vector2(-0.55, -0.55) * r, c + Vector2(0.55, 0.55) * r, col, w * 1.4)
			_line(ci, c + Vector2(0.55, -0.55) * r, c + Vector2(-0.55, 0.55) * r, col, w * 1.4)
