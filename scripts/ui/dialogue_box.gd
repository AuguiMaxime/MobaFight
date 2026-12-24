class_name DialogueBox
extends Control
## Dialogue : portrait 3D du personnage, texte qui s'écrit, choix. Toucher pour avancer.

signal finished(flag: String)

const CHARS_PER_SEC := 55.0
const PORTRAIT := Vector2i(230, 250)

var _lines: Array = []
var _i := -1
var _flag := ""
var _shown := 0.0
var _portrait_box: Control
var _viewport: SubViewport
var _stage: Node3D
var _model: Node3D
var _flame: Control
var _panel: PanelContainer
var _name_lbl: Label
var _title_lbl: Label
var _text_lbl: Label
var _hint: Label
var _choices: HBoxContainer
var _skip: Button
var _speaker := ""


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func _ready() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.01, 0.0, 0.42)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_portrait_box = Control.new()
	_portrait_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_portrait_box)
	var h := UiKit.hbox(0)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(h)
	var gap := Control.new()
	gap.name = "Gap"
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.custom_minimum_size = Vector2(PORTRAIT.x + 6, 0)
	h.add_child(gap)
	var v := UiKit.vbox(4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var head := UiKit.hbox(12)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)
	_name_lbl = UiKit.title("", 26, UiKit.GOLD)
	head.add_child(_name_lbl)
	_title_lbl = UiKit.label("", 18, UiKit.ASH)
	_title_lbl.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(_title_lbl)
	_text_lbl = UiKit.label("", 24, UiKit.PARCHMENT)
	_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text_lbl.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	v.add_child(_text_lbl)
	_choices = UiKit.hbox(14)
	_choices.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_choices)
	_hint = UiKit.label("Toucher pour continuer  ▸", 16, UiKit.ASH)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_hint)
	_build_portrait()
	_skip = UiKit.button("Passer  »", _on_skip, 46)
	_skip.add_theme_font_size_override("font_size", 17)
	add_child(_skip)
	resized.connect(_layout)
	_layout()


func _build_portrait() -> void:
	var svc := SubViewportContainer.new()
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	svc.size = PORTRAIT
	_portrait_box.add_child(svc)
	_viewport = SubViewport.new()
	_viewport.size = PORTRAIT
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	svc.add_child(_viewport)
	_stage = Node3D.new()
	_viewport.add_child(_stage)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.62, 0.58)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	_stage.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-30, 35, 0)
	key.light_color = Color(1.0, 0.86, 0.68)
	key.light_energy = 1.2
	_stage.add_child(key)
	var rim := OmniLight3D.new()
	rim.light_color = Color(1.0, 0.45, 0.15)
	rim.light_energy = 2.5
	rim.position = Vector3(-1.4, 2.2, -1.0)
	_stage.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 30.0
	_stage.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 1.75, 3.7), Vector3(0, 1.45, 0), Vector3.UP)
	# Voix sans corps : une flamme dessinée à la place du portrait.
	_flame = Control.new()
	_flame.size = PORTRAIT
	_flame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flame.draw.connect(_draw_flame)
	_portrait_box.add_child(_flame)


func _draw_flame() -> void:
	var c := Vector2(PORTRAIT.x * 0.5, PORTRAIT.y * 0.62)
	var t := Time.get_ticks_msec() * 0.001
	var col: Color = Story.SPEAKERS.get(_speaker, {}).get("color", UiKit.EMBER)
	for i in 6:
		_flame.draw_circle(c, 104.0 - i * 13.0, Color(col.r, col.g, col.b, 0.07))
	for layer in [[1.0, col.darkened(0.2)], [0.7, col.lightened(0.2)], [0.4, Color(1.0, 0.92, 0.7)]]:
		var pts := PackedVector2Array()
		var k: float = layer[0]
		for i in 25:
			var a := TAU * i / 24.0
			var up := maxf(0.0, -sin(a))
			var r := 52.0 * k * (1.0 + 0.05 * sin(t * 6.0 + i * 1.3))
			pts.append(c + Vector2(cos(a) * r * (1.0 - up * 0.45) + sin(t * 4.0 + k * 3.0) * 9.0 * up, sin(a) * r - pow(up, 3.0) * 75.0 * k))
		_flame.draw_colored_polygon(pts, layer[1])


func _layout() -> void:
	var w := minf(size.x - 40.0, 1180.0)
	_panel.position = Vector2((size.x - w) * 0.5, size.y - 262.0)
	_panel.size = Vector2(w, 242.0)
	_portrait_box.position = _panel.position + Vector2(18, -26)
	_skip.position = Vector2(_panel.position.x + w - 150.0, _panel.position.y - 54.0)
	_skip.size = Vector2(150, 46)


# ------------------------------------------------------------------ Déroulé
func start(lines: Array) -> void:
	_lines = lines
	_i = -1
	_flag = ""
	_speaker = ""
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
	_layout()
	_next()


func _next() -> void:
	_i += 1
	while _i < _lines.size() and not Campaign.line_visible(_lines[_i]):
		_i += 1
	if _i >= _lines.size():
		_end()
		return
	var l = _lines[_i]
	UiKit.clear(_choices)
	if l is Dictionary:
		_hint.visible = false
		_skip.visible = false
		for c in l["choice"]:
			var flag: String = c[1]
			var b := UiKit.button(c[0], func(): _pick(flag), 56, true)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_choices.add_child(b)
		return
	_hint.visible = true
	_skip.visible = true
	_set_speaker(l[0])
	_text_lbl.text = l[1]
	_text_lbl.visible_characters = 0
	_shown = 0.0


func _set_speaker(id: String) -> void:
	if id == _speaker:
		return
	_speaker = id
	var d: Dictionary = Story.SPEAKERS[id]
	var narr := id == "narr"
	_name_lbl.text = d["name"]
	_name_lbl.visible = not narr
	_name_lbl.add_theme_color_override("font_color", d["color"])
	_title_lbl.text = String(d.get("title", ""))
	_title_lbl.visible = d.has("title")
	_text_lbl.add_theme_color_override("font_color", d["color"] if narr else UiKit.PARCHMENT)
	if _model:
		_model.queue_free()
		_model = null
	_flame.visible = d.get("flame", false)
	(_panel.find_child("Gap", true, false) as Control).visible = not narr
	_model = Npc.build_model(id)
	if _model:
		_model.rotation.y = 0.35
		_stage.add_child(_model)
		var ap := ModelUtil.find_anim_player(_model)
		if ap:
			ap.play("Idle")
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _model else SubViewport.UPDATE_DISABLED
	(_viewport.get_parent() as Control).visible = _model != null


func _process(delta: float) -> void:
	if not visible:
		return
	if _flame.visible:
		_flame.queue_redraw()
	if not _typed():
		_shown += delta * CHARS_PER_SEC
		_text_lbl.visible_characters = int(_shown)


func _typed() -> bool:
	return _text_lbl.visible_characters < 0 or _text_lbl.visible_characters >= _text_lbl.get_total_character_count()


func _on_choice() -> bool:
	return _i >= 0 and _i < _lines.size() and _lines[_i] is Dictionary


func advance() -> void:
	if not visible or _on_choice():
		return
	if _typed():
		_next()
	else:
		_text_lbl.visible_characters = -1


func _pick(flag: String) -> void:
	_flag = flag
	Campaign._choose(flag)
	_next()


## Passe jusqu'au prochain choix (jamais au-delà : il compte pour l'histoire).
func _on_skip() -> void:
	while visible and not _on_choice():
		_next()


func _end() -> void:
	visible = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _model:
		_model.queue_free()
		_model = null
	finished.emit(_flag)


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
