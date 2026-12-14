class_name UiKit
extends RefCounted
## Style « boisé enflammé » : bois sombre, liserés or et braise, polices Cinzel / Alegreya Sans.

const GOLD := Color(1.0, 0.82, 0.48)
const EMBER := Color(1.0, 0.48, 0.12)
const FLAME := Color(1.0, 0.7, 0.3)
const PARCHMENT := Color(0.97, 0.91, 0.79)
const ASH := Color(0.62, 0.56, 0.5)
const BG := Color(0.07, 0.045, 0.03, 0.96)

static var _theme: Theme
static var title_font: Font
static var title_bold: Font
static var body_font: Font
static var body_bold: Font


static func fonts() -> void:
	if title_font:
		return
	var cinzel: FontFile = load("res://assets/fonts/Cinzel.ttf")
	title_font = cinzel
	var fv := FontVariation.new()
	fv.base_font = cinzel
	fv.variation_opentype = {"wght": 800}
	title_bold = fv
	body_font = load("res://assets/fonts/AlegreyaSans-Regular.ttf")
	body_bold = load("res://assets/fonts/AlegreyaSans-Bold.ttf")


static func tex_box(path: String, margin: int, content: int) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = load(path)
	sb.texture_margin_left = margin
	sb.texture_margin_right = margin
	sb.texture_margin_top = margin
	sb.texture_margin_bottom = margin
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	sb.set_content_margin_all(content)
	return sb


static func box(bg: Color, border: Color, radius := 10, border_w := 2, margin := 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	sb.anti_aliasing = true
	return sb


static func glow_box(bg: Color, border: Color, glow: Color, radius := 14) -> StyleBoxFlat:
	var sb := box(bg, border, radius, 2, 12)
	sb.shadow_color = glow
	sb.shadow_size = 14
	return sb


static func theme() -> Theme:
	if _theme:
		return _theme
	fonts()
	var t := Theme.new()
	t.default_font = body_font
	t.default_font_size = 24
	var panel := tex_box("res://assets/ui/panel_wood.png", 30, 26)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "Panel", panel)
	t.set_stylebox("normal", "Button", tex_box("res://assets/ui/button_wood.png", 18, 12))
	t.set_stylebox("hover", "Button", tex_box("res://assets/ui/button_wood_hover.png", 18, 12))
	t.set_stylebox("pressed", "Button", tex_box("res://assets/ui/button_wood_pressed.png", 18, 12))
	t.set_stylebox("disabled", "Button", tex_box("res://assets/ui/button_disabled.png", 18, 12))
	t.set_stylebox("hover_pressed", "Button", tex_box("res://assets/ui/button_wood_pressed.png", 18, 12))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_font("font", "Button", title_bold)
	t.set_font_size("font_size", "Button", 22)
	t.set_color("font_color", "Button", PARCHMENT)
	t.set_color("font_hover_color", "Button", Color(1, 0.95, 0.8))
	t.set_color("font_pressed_color", "Button", FLAME)
	t.set_color("font_disabled_color", "Button", Color(0.55, 0.5, 0.45))
	t.set_color("font_outline_color", "Button", Color(0.08, 0.04, 0.02))
	t.set_constant("outline_size", "Button", 5)
	t.set_color("font_color", "Label", PARCHMENT)
	t.set_color("font_outline_color", "Label", Color(0.06, 0.03, 0.01))
	t.set_constant("outline_size", "Label", 5)
	t.set_stylebox("background", "ProgressBar", box(Color(0, 0, 0, 0.7), Color(0.3, 0.2, 0.12), 6, 1, 0))
	t.set_stylebox("fill", "ProgressBar", box(EMBER, Color(0, 0, 0, 0), 6, 0, 0))
	t.set_constant("separation", "VBoxContainer", 8)
	t.set_constant("separation", "HBoxContainer", 8)
	# Barres de défilement fines et chaudes
	var grab := box(Color(0.75, 0.45, 0.18), Color(0, 0, 0, 0), 6, 0, 4)
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", box(FLAME, Color(0, 0, 0, 0), 6, 0, 4))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(FLAME, Color(0, 0, 0, 0), 6, 0, 4))
	t.set_stylebox("scroll", "VScrollBar", box(Color(0, 0, 0, 0.35), Color(0, 0, 0, 0), 6, 0, 4))
	_theme = t
	return t


static func button(text: String, cb: Callable, min_h := 58.0, fire := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, min_h)
	b.focus_mode = Control.FOCUS_NONE
	if fire:
		b.add_theme_stylebox_override("normal", tex_box("res://assets/ui/button_fire.png", 18, 12))
		b.add_theme_stylebox_override("hover", tex_box("res://assets/ui/button_fire.png", 18, 12))
	b.pressed.connect(cb)
	b.button_down.connect(func():
		b.pivot_offset = b.size * 0.5
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(0.95, 0.95), 0.05)
		tw.tween_property(b, "scale", Vector2.ONE, 0.12))
	return b


static func label(text: String, size := 24, color := PARCHMENT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func title(text: String, size := 34, color := GOLD) -> Label:
	fonts()
	var l := label(text, size, color)
	l.add_theme_font_override("font", title_bold)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_shadow_color", Color(1.0, 0.35, 0.05, 0.45))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 12)
	return l


static func bar(color: Color, show_text := false) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = show_text
	p.add_theme_stylebox_override("fill", box(color, Color(0, 0, 0, 0), 6, 0, 0))
	p.min_value = 0.0
	p.max_value = 1.0
	return p


static func slot_box() -> StyleBoxTexture:
	return tex_box("res://assets/ui/slot_dark.png", 14, 10)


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


static func pop_in(c: Control) -> void:
	c.pivot_offset = c.size * 0.5
	c.modulate.a = 0.0
	c.scale = Vector2(0.92, 0.92)
	var tw := c.create_tween()
	tw.set_parallel(true)
	tw.tween_property(c, "modulate:a", 1.0, 0.18)
	tw.tween_property(c, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
