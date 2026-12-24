class_name QuestTracker
extends Control
## Quête suivie (à gauche), flèche vers l'objectif autour du héros et bouton d'action (parler, ouvrir…).

const ARROW_HIDE_DIST := 10.0

var player: Player
var _box: PanelContainer
var _title: Label
var _step: Label
var _where: Label
var _action: PanelContainer
var _action_lbl: Label
var _guide: Dictionary = {}
var _t := 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_box = PanelContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.position = Vector2(18, 166)
	_box.custom_minimum_size = Vector2(330, 0)
	_box.add_theme_stylebox_override("panel", UiKit.box(Color(0.05, 0.025, 0.01, 0.62), Color(0.85, 0.55, 0.2, 0.4), 10, 1, 10))
	add_child(_box)
	var v := UiKit.vbox(2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(v)
	_title = UiKit.title("", 18, UiKit.GOLD)
	_step = UiKit.label("", 18, UiKit.PARCHMENT)
	_where = UiKit.label("", 15, UiKit.ASH)
	for l in [_title, _step, _where]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(308, 0)
		v.add_child(l)
	_action = PanelContainer.new()
	_action.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action.add_theme_stylebox_override("panel", UiKit.tex_box("res://assets/ui/button_fire.png", 18, 14))
	_action_lbl = UiKit.title("", 22, Color(1, 0.96, 0.88))
	_action.add_child(_action_lbl)
	_action.visible = false
	add_child(_action)
	Campaign.changed.connect(refresh)
	Events.level_up.connect(func(_l): refresh())
	refresh()


func refresh() -> void:
	var q := Campaign.tracked_quest() if GameState.has_character() else {}
	_box.visible = not q.is_empty()
	if q.is_empty():
		return
	_title.text = q["name"]
	_title.add_theme_color_override("font_color", UiKit.GOLD if Campaign.is_main(q["id"]) else Color(0.6, 0.85, 1.0))
	_step.text = Campaign.step_text(q)
	var st := Campaign.current_step(q)
	var z := GameData.zone_def(st["zone"])
	var parts: Array = []
	if Campaign.zone_id != "" and st["zone"] != Campaign.zone_id:
		parts.append("Lieu : %s" % z["name"])
	if GameState.level < int(q["level"]) - 1:
		parts.append("niveau conseillé %d" % int(q["level"]))
	_where.text = " · ".join(parts)
	_where.visible = not parts.is_empty()
	_where.add_theme_color_override("font_color", Color(1, 0.5, 0.35) if GameState.level < int(q["level"]) - 1 else UiKit.ASH)
	_box.reset_size()


func tracker_rect() -> Rect2:
	return _box.get_global_rect() if _box.visible else Rect2()


func action_rect() -> Rect2:
	return _action.get_global_rect().grow(8.0) if _action.visible else Rect2()


func _focus() -> Dictionary:
	if Campaign.layer == null or not is_instance_valid(Campaign.layer):
		return {}
	return Campaign.layer.focus


func trigger() -> bool:
	var f := _focus()
	if f.is_empty() or not (f["cb"] as Callable).is_valid():
		return false
	(f["cb"] as Callable).call()
	return true


func _process(delta: float) -> void:
	_t += delta
	var f := _focus()
	_action.visible = not f.is_empty()
	if _action.visible:
		var active: bool = (f["cb"] as Callable).is_valid()
		_action_lbl.text = f["text"]
		_action.modulate = Color.WHITE if active else Color(0.7, 0.6, 0.6, 0.85)
		_action.reset_size()
		_action.position = Vector2(minf((size.x - _action.size.x) * 0.5, size.x - 490.0 - _action.size.x), size.y - 150.0 + (sin(_t * 4.0) * 3.0 if active else 0.0))
	_guide = Campaign.guide()
	queue_redraw()


func _draw() -> void:
	if _guide.is_empty() or player == null or not is_instance_valid(player):
		return
	var to: Vector3 = _guide["pos"] - player.global_position
	var dist := Vector2(to.x, to.z).length()
	if dist < ARROW_HIDE_DIST:
		return
	var dir := Vector2(to.x, to.z).normalized()
	var p := size * 0.5 + dir * Vector2(210, 165) + dir * sin(_t * 5.0) * 4.0
	var n := Vector2(-dir.y, dir.x)
	var col := UiKit.GOLD
	draw_colored_polygon(PackedVector2Array([p + dir * 24, p - dir * 9 + n * 16, p - dir * 2, p - dir * 9 - n * 16]), Color(0, 0, 0, 0.5))
	draw_colored_polygon(PackedVector2Array([p + dir * 20, p - dir * 7 + n * 13, p - dir * 1, p - dir * 7 - n * 13]), col)
	var txt := "%d m" % int(dist)
	if _guide["label"] != "":
		txt = "%s · %s" % [_guide["label"], txt]
	var tp := p - dir * 30.0 + Vector2(-150, 6)
	draw_string_outline(UiKit.body_bold, tp, txt, HORIZONTAL_ALIGNMENT_CENTER, 300, 17, 6, Color(0.05, 0.02, 0.01))
	draw_string(UiKit.body_bold, tp, txt, HORIZONTAL_ALIGNMENT_CENTER, 300, 17, UiKit.PARCHMENT)
