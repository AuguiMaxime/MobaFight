class_name UiKit
extends RefCounted
## Petits utilitaires pour construire l'interface en code (pas d'assets nécessaires).

const GOLD := Color(1.0, 0.85, 0.45)
const BG := Color(0.07, 0.06, 0.09, 0.95)

static var _theme: Theme


static func box(bg: Color, border: Color, radius := 10, border_w := 2, margin := 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	return sb


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font_size = 24
	t.set_stylebox("panel", "PanelContainer", box(BG, Color(0.55, 0.45, 0.25), 12, 2, 18))
	t.set_stylebox("panel", "Panel", box(BG, Color(0.55, 0.45, 0.25), 12, 2, 18))
	t.set_stylebox("normal", "Button", box(Color(0.2, 0.17, 0.14), Color(0.6, 0.5, 0.3), 8, 2, 10))
	t.set_stylebox("hover", "Button", box(Color(0.28, 0.23, 0.18), Color(0.85, 0.7, 0.4), 8, 2, 10))
	t.set_stylebox("pressed", "Button", box(Color(0.4, 0.32, 0.2), Color(1, 0.85, 0.5), 8, 2, 10))
	t.set_stylebox("disabled", "Button", box(Color(0.12, 0.12, 0.12), Color(0.3, 0.3, 0.3), 8, 2, 10))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", Color(1, 0.95, 0.85))
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.5, 0.5))
	t.set_stylebox("background", "ProgressBar", box(Color(0, 0, 0, 0.7), Color(0.3, 0.3, 0.3), 6, 1, 0))
	t.set_stylebox("fill", "ProgressBar", box(Color(0.8, 0.2, 0.2), Color(0, 0, 0, 0), 6, 0, 0))
	t.set_font_size("font_size", "ProgressBar", 16)
	t.set_constant("separation", "VBoxContainer", 8)
	t.set_constant("separation", "HBoxContainer", 8)
	_theme = t
	return t


static func button(text: String, cb: Callable, min_h := 56.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, min_h)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b


static func label(text: String, size := 24, color := Color(1, 0.95, 0.85)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 4)
	return l


static func bar(color: Color, show_text := false) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = show_text
	p.add_theme_stylebox_override("fill", box(color, Color(0, 0, 0, 0), 6, 0, 0))
	p.min_value = 0.0
	p.max_value = 1.0
	return p


static func vbox(sep := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func scroll(child: Control, min_size := Vector2(0, 300)) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.custom_minimum_size = min_size
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(child)
	return s


static func clear(n: Node) -> void:
	for c in n.get_children():
		c.queue_free()
