class_name StoryScreen
extends Control
## Écran plein noir : prologue, titres d'actes et épilogue.

signal finished

var _pages: Array = []
var _i := 0
var _title: Label
var _sub: Label
var _text: Label
var _hint: Label
var _embers: CPUParticles2D
var _ready_t := 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.025, 0.012, 0.008, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_embers = CPUParticles2D.new()
	_embers.amount = 60
	_embers.lifetime = 6.0
	_embers.preprocess = 4.0
	_embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_embers.direction = Vector2(0, -1)
	_embers.spread = 25.0
	_embers.gravity = Vector2(0, -12)
	_embers.initial_velocity_min = 30.0
	_embers.initial_velocity_max = 100.0
	_embers.scale_amount_min = 1.5
	_embers.scale_amount_max = 4.0
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 0.7, 0.3, 0.0))
	grad.add_point(0.2, Color(1, 0.55, 0.15, 0.9))
	grad.set_color(grad.get_point_count() - 1, Color(1, 0.25, 0.05, 0.0))
	_embers.color_ramp = grad
	add_child(_embers)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	var v := UiKit.vbox(18)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(v)
	_title = UiKit.title("", 60, UiKit.FLAME)
	_sub = UiKit.title("", 34, UiKit.GOLD)
	_text = UiKit.label("", 27, UiKit.PARCHMENT)
	_text.custom_minimum_size = Vector2(860, 0)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for l in [_title, _sub, _text]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	_hint = UiKit.label("Toucher pour continuer", 18, UiKit.ASH)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_hint)
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	_embers.position = Vector2(size.x * 0.5, size.y + 10.0)
	_embers.emission_rect_extents = Vector2(size.x * 0.55, 8)
	_hint.position = Vector2(0, size.y - 60.0)
	_hint.size = Vector2(size.x, 30)


## item : {title, sub?, pages}
func start(item: Dictionary) -> void:
	_pages = item["pages"]
	_i = 0
	_title.text = String(item.get("title", "")).to_upper()
	_sub.text = item.get("sub", "")
	_sub.visible = _sub.text != ""
	visible = true
	modulate.a = 1.0
	_layout()
	_show_page()


func _show_page() -> void:
	_text.text = _pages[_i]
	_title.visible = _i == 0 or _pages.size() == 1
	_text.modulate.a = 0.0
	_hint.modulate.a = 0.0
	_ready_t = 0.0
	var tw := create_tween()
	tw.tween_property(_text, "modulate:a", 1.0, 0.9)
	tw.tween_property(_hint, "modulate:a", 1.0, 0.4)


func _process(delta: float) -> void:
	_ready_t += delta


func advance() -> void:
	# Petit délai : évite de passer une page avec un appui destiné au combat.
	if not visible or _ready_t < 0.5:
		return
	_i += 1
	if _i < _pages.size():
		_show_page()
		return
	_ready_t = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func():
		visible = false
		finished.emit())


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance()
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	if event.is_action("interact") or event.is_action("dash") or event.is_action("attack"):
		advance()
		get_viewport().set_input_as_handled()
