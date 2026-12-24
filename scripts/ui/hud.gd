class_name Hud
extends CanvasLayer
## Interface en jeu : portrait, barres, joystick, boutons de sorts façon Wild Rift, mini-carte, panneaux.

signal go_town
signal teleport(zone_id: String)
signal go_dungeon(difficulty: int)
signal new_character

const JOY_RADIUS := 90.0
const AIM_DRAG := 140.0       # glisser de 140 px = portée max
const AIM_DEADZONE := 22.0

var player: Player
var in_town := true

var root: Control
var portrait: Control
var hp_bar: FancyBar
var mana_bar: FancyBar
var xp_bar: FancyBar
var name_lbl: Label
var level_lbl: Label
var gold_lbl: Label
var frag_lbl: Label
var boss_box: Control
var boss_bar: FancyBar
var boss_lbl: Label
var toasts: VBoxContainer
var banner: Label
var zone_lbl: Label
var zone_sub: Label
var skill_name_lbl: Label
var joy: JoystickView
var cancel_zone: ActionButton
var buttons := {}            # id -> ActionButton
var menu_buttons: Array = []
var talent_btn: IconButton
var minimap: Minimap
var screen_fx: ScreenFx
var panel_layer: Control
var current_panel: Control
var tracker: QuestTracker
var dialogue: DialogueBox
var story_screen: StoryScreen

var _joy_index := -1
var _btn_touch := {}         # index -> {id, start, pos, aiming, cancel}
var _selected: Dictionary = {}
var _boss_max := 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	screen_fx = ScreenFx.new()
	add_child(screen_fx)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.theme()
	add_child(root)
	tracker = QuestTracker.new()
	root.add_child(tracker)
	_build_status()
	_build_controls()
	_build_menu_buttons()
	toasts = UiKit.vbox(6)
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toasts)
	banner = UiKit.title("", 64, UiKit.GOLD)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.modulate.a = 0.0
	root.add_child(banner)
	skill_name_lbl = UiKit.title("", 26, UiKit.FLAME)
	skill_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	skill_name_lbl.visible = false
	root.add_child(skill_name_lbl)
	panel_layer = Control.new()
	panel_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	panel_layer.visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.015, 0.0, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel_layer.add_child(dim)
	root.add_child(panel_layer)
	dialogue = DialogueBox.new()
	root.add_child(dialogue)
	story_screen = StoryScreen.new()
	root.add_child(story_screen)
	Events.quest_completed.connect(func(n: String): show_banner(n.to_upper(), UiKit.GOLD))
	Events.toast.connect(_toast)
	Events.boss_health.connect(_on_boss_health)
	Events.level_up.connect(_on_level_up)
	Events.inventory_changed.connect(_refresh_panel)
	Events.gold_changed.connect(_refresh_panel)
	Events.player_stats_changed.connect(_refresh_panel)
	get_viewport().size_changed.connect(_layout)
	_layout()


func set_player(p: Player, town: bool) -> void:
	player = p
	in_town = town
	_joy_index = -1
	_btn_touch.clear()
	joy.active = false
	var ids := ["attack", "s1", "s2", "s3", "ult"]
	for i in ids.size():
		var sid: String = p.slots[i]
		var def: Dictionary = GameData.skill(sid)
		var b: ActionButton = buttons[ids[i]]
		var nm: String = def.get("name", sid)
		if nm.length() > 11:
			nm = nm.split(" ")[0]
		b.text = nm
		b.icon = Icons.for_skill(sid)
		if i > 0:
			var c: Color = def.get("color", Color(0.5, 0.4, 0.3))
			b.color = c.darkened(0.45)
	buttons["attack"].text = ""
	var cdef := GameData.class_def(GameState.class_id)
	name_lbl.text = String(cdef["name"]).to_upper()
	portrait.queue_redraw()
	minimap.visible = not town
	minimap.player = p
	tracker.player = p
	minimap.visited.clear()
	minimap.boss_alive = true
	screen_fx.set_ambient(true, 0.55 if town else 0.8)
	_layout()


func set_dungeon(gen: DungeonGenerator, title := "Crypte du Roi squelette") -> void:
	minimap.gen = gen
	minimap.region = null
	zone_lbl.text = title
	zone_lbl.add_theme_color_override("font_color", UiKit.PARCHMENT)
	zone_sub.text = "Donjon"
	zone_sub.add_theme_color_override("font_color", UiKit.ASH)
	_layout()


## Zone du monde ouvert (ou capitale) : nom, niveaux, danger coloré, carte.
func set_zone(zone_id: String, region: Region) -> void:
	var z := GameData.zone_def(zone_id)
	var dg := GameData.zone_danger(zone_id, GameState.level)
	minimap.gen = null
	minimap.region = region
	minimap.visible = region != null
	zone_lbl.text = String(z["name"])
	zone_lbl.add_theme_color_override("font_color", dg["color"])
	if z["kind"] == "town":
		zone_sub.text = "Capitale · zone sûre"
	else:
		zone_sub.text = "Niv. %d-%d · %s" % [int(z["level"]), int(z["max_level"]), dg["name"]]
	zone_sub.add_theme_color_override("font_color", Color(dg["color"]).lerp(UiKit.PARCHMENT, 0.35))
	_layout()


# ------------------------------------------------------------------ Construction
func _build_status() -> void:
	portrait = Control.new()
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.custom_minimum_size = Vector2(96, 96)
	portrait.size = Vector2(96, 96)
	portrait.position = Vector2(18, 14)
	portrait.draw.connect(_draw_portrait)
	root.add_child(portrait)
	name_lbl = UiKit.title("", 20, UiKit.GOLD)
	name_lbl.position = Vector2(124, 12)
	root.add_child(name_lbl)
	hp_bar = FancyBar.new()
	hp_bar.position = Vector2(122, 42)
	hp_bar.size = Vector2(300, 26)
	root.add_child(hp_bar)
	mana_bar = FancyBar.new()
	mana_bar.color_a = Color(0.1, 0.25, 0.85)
	mana_bar.color_b = Color(0.35, 0.6, 1.0)
	mana_bar.position = Vector2(122, 72)
	mana_bar.size = Vector2(250, 16)
	mana_bar.font_size = 12
	root.add_child(mana_bar)
	xp_bar = FancyBar.new()
	xp_bar.color_a = Color(0.75, 0.5, 0.1)
	xp_bar.color_b = Color(1.0, 0.85, 0.35)
	xp_bar.position = Vector2(18, 118)
	xp_bar.size = Vector2(354, 9)
	root.add_child(xp_bar)
	var res := UiKit.hbox(6)
	res.position = Vector2(20, 132)
	res.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var coin := _icon_ctrl("coin", Color(1, 0.8, 0.3), 22)
	res.add_child(coin)
	gold_lbl = UiKit.label("0", 20, Color(1, 0.86, 0.45))
	gold_lbl.add_theme_font_override("font", UiKit.body_bold)
	res.add_child(gold_lbl)
	res.add_child(_spacer(10))
	res.add_child(_icon_ctrl("crystal", Color(0.55, 0.85, 1.0), 22))
	frag_lbl = UiKit.label("0", 20, Color(0.7, 0.9, 1.0))
	frag_lbl.add_theme_font_override("font", UiKit.body_bold)
	res.add_child(frag_lbl)
	root.add_child(res)

	boss_box = Control.new()
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_box.size = Vector2(460, 70)
	boss_lbl = UiKit.title("", 24, Color(1, 0.55, 0.4))
	boss_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_lbl.size = Vector2(460, 30)
	boss_box.add_child(boss_lbl)
	boss_bar = FancyBar.new()
	boss_bar.color_a = Color(0.55, 0.03, 0.02)
	boss_bar.color_b = Color(0.95, 0.2, 0.08)
	boss_bar.position = Vector2(0, 34)
	boss_bar.size = Vector2(460, 24)
	boss_bar.segments = 3
	boss_box.add_child(boss_bar)
	var skull := _icon_ctrl("skull", Color(1, 0.85, 0.7), 34)
	skull.position = Vector2(-40, 28)
	boss_box.add_child(skull)
	boss_box.visible = false
	root.add_child(boss_box)


func _icon_ctrl(kind: String, color: Color, s: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(s, s)
	c.size = Vector2(s, s)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func(): Icons.draw(c, kind, Vector2(s, s) * 0.5, s * 0.5, color))
	return c


func _spacer(w: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, 1)
	return c


func _draw_portrait() -> void:
	var c := portrait.size * 0.5
	var r := 46.0
	var cdef := GameData.class_def(GameState.class_id) if GameState.class_id != "" else {}
	var cls_col: Color = GameData.SKILLS.get(cdef.get("ultimate", ""), {}).get("color", Color(1, 0.5, 0.2))
	for i in 4:
		portrait.draw_circle(c, r + 4 + i * 3, Color(1, 0.45, 0.1, 0.12 - i * 0.025))
	portrait.draw_circle(c + Vector2(0, 3), r, Color(0, 0, 0, 0.5))
	portrait.draw_circle(c, r, Color(0.12, 0.07, 0.04))
	for i in 6:
		var t := float(i) / 6.0
		portrait.draw_circle(c - Vector2(0, r * 0.15 * t), (r - 5) * (1.0 - t * 0.5), cls_col.darkened(0.6).lerp(cls_col.darkened(0.1), t))
	portrait.draw_arc(c, r - 1.5, 0, TAU, 64, Color(0.9, 0.62, 0.25), 3.0, true)
	portrait.draw_arc(c, r - 5.0, PI * 1.05, PI * 1.95, 32, Color(1, 0.85, 0.5, 0.7), 2.0, true)
	if not cdef.is_empty():
		Icons.draw(portrait, Icons.for_skill(cdef["ultimate"]), c, 24.0, Color(1, 0.95, 0.85))
	# Pastille de niveau
	var lc := c + Vector2(r * 0.68, r * 0.68)
	portrait.draw_circle(lc, 17, Color(0.1, 0.05, 0.03))
	portrait.draw_circle(lc, 14, Color(0.75, 0.35, 0.08))
	portrait.draw_arc(lc, 16, 0, TAU, 24, Color(1, 0.8, 0.4), 2.0, true)
	var f := UiKit.title_bold
	portrait.draw_string_outline(f, lc + Vector2(-17, 7), str(GameState.level), HORIZONTAL_ALIGNMENT_CENTER, 34, 18, 4, Color(0, 0, 0))
	portrait.draw_string(f, lc + Vector2(-17, 7), str(GameState.level), HORIZONTAL_ALIGNMENT_CENTER, 34, 18, Color(1, 0.95, 0.85))


func _build_controls() -> void:
	joy = JoystickView.new()
	root.add_child(joy)
	var defs := [
		["attack", Color(0.55, 0.16, 0.06)], ["s1", Color(0.25, 0.22, 0.35)], ["s2", Color(0.25, 0.22, 0.35)],
		["s3", Color(0.25, 0.22, 0.35)], ["ult", Color(0.55, 0.3, 0.05)], ["dash", Color(0.12, 0.3, 0.28)],
		["potion", Color(0.5, 0.06, 0.1)], ["mount", Color(0.35, 0.18, 0.06)],
	]
	for d in defs:
		var b := ActionButton.new()
		b.id = d[0]
		b.color = d[1]
		root.add_child(b)
		buttons[d[0]] = b
	buttons["attack"].big = true
	buttons["ult"].big = true
	buttons["dash"].icon = "dash"
	buttons["potion"].icon = "potion"
	buttons["mount"].icon = "wolf"
	cancel_zone = ActionButton.new()
	cancel_zone.icon = "back"
	cancel_zone.text = "Annuler"
	cancel_zone.big = true
	cancel_zone.color = Color(0.5, 0.08, 0.05)
	cancel_zone.visible = false
	root.add_child(cancel_zone)


func _build_menu_buttons() -> void:
	minimap = Minimap.new()
	minimap.size = Vector2(170, 130)
	root.add_child(minimap)
	zone_lbl = UiKit.title("", 20, UiKit.PARCHMENT)
	zone_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	zone_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zone_lbl.add_theme_constant_override("outline_size", 6)
	zone_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.01))
	root.add_child(zone_lbl)
	zone_sub = UiKit.label("", 15, UiKit.ASH)
	zone_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	zone_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zone_sub.add_theme_constant_override("outline_size", 5)
	zone_sub.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.01))
	root.add_child(zone_sub)
	var h := UiKit.hbox(10)
	h.name = "MenuButtons"
	root.add_child(h)
	for d in [["scroll", _open_journal], ["bag", _open_inventory], ["star", _open_talents], ["gear", _open_menu]]:
		var b := IconButton.new()
		b.icon_kind = d[0]
		b.pressed.connect(d[1])
		h.add_child(b)
		menu_buttons.append(b)
		if d[0] == "star":
			talent_btn = b


func _layout() -> void:
	if root == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var c := Vector2(vp.x - 130, vp.y - 125)
	buttons["attack"].place(c, 74)
	buttons["s1"].place(c + Vector2(-178, 32), 47)
	buttons["s2"].place(c + Vector2(-155, -108), 47)
	buttons["s3"].place(c + Vector2(-40, -182), 47)
	buttons["ult"].place(c + Vector2(62, -196), 43)
	buttons["dash"].place(c + Vector2(-298, 54), 40)
	buttons["potion"].place(c + Vector2(-300, -58), 34)
	buttons["mount"].place(c + Vector2(-292, -150), 32)
	cancel_zone.place(Vector2(vp.x - 340, 160), 50)
	joy.rest = Vector2(190, vp.y - 170)
	joy.queue_redraw()
	var mb: Control = root.get_node("MenuButtons")
	mb.position = Vector2(vp.x - menu_buttons.size() * 74 + 10 - 18, 14)
	minimap.position = Vector2(vp.x - 170 - 18, 90)
	var zy := 90.0 + (136.0 if minimap.visible else 0.0)
	zone_lbl.position = Vector2(vp.x - 18 - 400, zy)
	zone_lbl.size = Vector2(400, 26)
	zone_sub.position = Vector2(vp.x - 18 - 400, zy + 25)
	zone_sub.size = Vector2(400, 20)
	boss_box.position = Vector2(clampf(vp.x * 0.5 - 230, 474, vp.x - menu_buttons.size() * 74 - 490), 14)
	toasts.position = Vector2(vp.x * 0.5 - 320, 110)
	toasts.size = Vector2(640, 0)
	banner.position = Vector2(0, vp.y * 0.28)
	banner.size = Vector2(vp.x, 90)
	skill_name_lbl.position = Vector2(vp.x - 520, vp.y - 360)
	skill_name_lbl.size = Vector2(360, 40)


# ------------------------------------------------------------------ Entrées tactiles
func _input(event: InputEvent) -> void:
	if player == null or current_panel != null or story_open():
		return
	if event is InputEventScreenTouch:
		var e: InputEventScreenTouch = event
		if e.pressed:
			for b in menu_buttons:
				if (b as Control).get_global_rect().has_point(e.position):
					return
			if tracker.action_rect().has_point(e.position):
				tracker.trigger()
				get_viewport().set_input_as_handled()
				return
			if tracker.tracker_rect().has_point(e.position):
				_open_journal()
				get_viewport().set_input_as_handled()
				return
			var id := _button_at(e.position)
			if id != "":
				_btn_touch[e.index] = {"id": id, "start": e.position, "pos": e.position, "aiming": false, "cancel": false}
				_button_down(id)
				get_viewport().set_input_as_handled()
				return
			var vp := get_viewport().get_visible_rect().size
			if e.position.x < vp.x * 0.5 and _joy_index == -1:
				_joy_index = e.index
				joy.active = true
				joy.origin = e.position
				joy.knob = Vector2.ZERO
				player.set_meta("touch_move", true)
				joy.queue_redraw()
				get_viewport().set_input_as_handled()
		else:
			if e.index == _joy_index:
				_end_joystick()
			elif _btn_touch.has(e.index):
				var t: Dictionary = _btn_touch[e.index]
				_btn_touch.erase(e.index)
				_button_up(t)
	elif event is InputEventScreenDrag:
		var e: InputEventScreenDrag = event
		if e.index == _joy_index:
			var v := (e.position - joy.origin) / JOY_RADIUS
			if v.length() > 1.0:
				# Le joystick suit le doigt s'il dépasse.
				joy.origin = e.position - v.normalized() * JOY_RADIUS
				v = v.normalized()
			joy.knob = v
			player.input_move = v
			joy.queue_redraw()
		elif _btn_touch.has(e.index):
			var t: Dictionary = _btn_touch[e.index]
			t["pos"] = e.position
			if not t["aiming"] and (e.position - t["start"]).length() > AIM_DEADZONE and t["id"] in ["s1", "s2", "s3", "ult"]:
				t["aiming"] = true
				cancel_zone.visible = true
			if t["aiming"]:
				t["cancel"] = cancel_zone.hit(e.position)


func _end_joystick() -> void:
	_joy_index = -1
	joy.active = false
	joy.queue_redraw()
	if player:
		player.input_move = Vector2.ZERO
		player.set_meta("touch_move", false)


func _button_at(p: Vector2) -> String:
	for id in buttons:
		var b: ActionButton = buttons[id]
		if b.visible and b.hit(p):
			return id
	return ""


func _slot_of(id: String) -> int:
	return {"s1": 1, "s2": 2, "s3": 3, "ult": 4}.get(id, 0)


func _button_down(id: String) -> void:
	buttons[id].held = true
	match id:
		"attack":
			player.attack_held = true
		"dash":
			player.request_dash()
		"mount":
			player.request_mount()
		"potion":
			player.use_potion()


func _button_up(t: Dictionary) -> void:
	var id: String = t["id"]
	buttons[id].held = false
	cancel_zone.visible = false
	for k in _btn_touch:
		if _btn_touch[k]["aiming"]:
			cancel_zone.visible = true
	match id:
		"attack":
			player.attack_held = false
		"s1", "s2", "s3", "ult":
			player.hide_aim()
			if t["aiming"]:
				if not t["cancel"]:
					player.request_skill(_slot_of(id), _aim_vec(t))
			else:
				player.request_skill(_slot_of(id), null)


func _aim_vec(t: Dictionary) -> Vector2:
	var v: Vector2 = (t["pos"] - t["start"]) / AIM_DRAG
	if v.length() > 1.0:
		v = v.normalized()
	return v


# ------------------------------------------------------------------ Mise à jour
func _process(_delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var hp_ratio := player.hp / maxf(player.max_hp, 1.0)
	hp_bar.set_value(hp_ratio)
	hp_bar.label = "%d / %d" % [int(player.hp), int(player.max_hp)]
	mana_bar.set_value(player.mana / maxf(player.max_mana, 1.0))
	mana_bar.label = "%d" % int(player.mana)
	var need := GameData.xp_for_level(GameState.level)
	xp_bar.set_value(float(GameState.xp) / float(need) if GameState.level < GameData.MAX_LEVEL else 1.0)
	gold_lbl.text = str(GameState.gold)
	frag_lbl.text = str(GameState.fragments)
	screen_fx.low_hp = clampf((0.35 - hp_ratio) / 0.35, 0.0, 1.0) if player.hp > 0.0 else 0.0
	var pts := (GameState.class_points_total() - GameState.class_points_spent()) + (GameState.common_points_total() - GameState.common_points_spent())
	if talent_btn.badge != (pts > 0):
		talent_btn.badge = pts > 0
		talent_btn.queue_redraw()
	var ids := ["attack", "s1", "s2", "s3", "ult"]
	for i in ids.size():
		var b: ActionButton = buttons[ids[i]]
		if i == 0:
			b.queue_redraw()
			continue
		var sid: String = player.slots[i]
		var cd: float = player.cooldowns.get(sid, 0.0)
		var tot: float = player.cd_totals.get(sid, 1.0)
		b.cd_ratio = cd / maxf(tot, 0.01) if cd > 0.0 else 0.0
		b.cd_text = str(int(ceil(cd)))
		b.unusable = player.mana < float(GameData.skill(sid).get("mana", 0.0))
		b.queue_redraw()
	var db: ActionButton = buttons["dash"]
	# Dash à charges : balayage seulement quand plus aucune charge, compteur sinon.
	db.cd_ratio = player.dash_cd / Player.DASH_RECHARGE if player.dash_charges <= 0 else 0.0
	db.cd_text = ""
	db.corner_text = str(player.dash_charges) if Player.DASH_CHARGES > 1 else ""
	db.queue_redraw()
	var mb: ActionButton = buttons["mount"]
	mb.visible = not (get_parent() and get_parent().get("current_world") is Dungeon)
	mb.cd_ratio = player.mount_cast / Player.MOUNT_CAST if player.mount_cast > 0.0 else 0.0
	mb.corner_text = ""
	mb.held = player.mounted
	mb.queue_redraw()
	var pb: ActionButton = buttons["potion"]
	pb.corner_text = str(GameState.potions)
	pb.unusable = GameState.potions <= 0
	pb.queue_redraw()
	cancel_zone.queue_redraw()
	# Prévisualisation de visée + nom du sort.
	var aiming := false
	for k in _btn_touch:
		var t: Dictionary = _btn_touch[k]
		if t["aiming"]:
			aiming = true
			player.show_aim(_slot_of(t["id"]), _aim_vec(t), t["cancel"])
			var sid: String = player.slots[_slot_of(t["id"])]
			skill_name_lbl.text = "Annuler" if t["cancel"] else String(GameData.skill(sid).get("name", ""))
			skill_name_lbl.add_theme_color_override("font_color", Color(1, 0.4, 0.3) if t["cancel"] else UiKit.FLAME)
	skill_name_lbl.visible = aiming
	if not aiming:
		player.hide_aim()


func reset_boss() -> void:
	boss_box.visible = false


func _toast(text: String, color: Color) -> void:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiKit.glow_box(Color(0.06, 0.03, 0.015, 0.82), Color(color.r, color.g, color.b, 0.55), Color(color.r, color.g * 0.6, 0.05, 0.25), 18)
	sb.set_content_margin_all(8)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var l := UiKit.label(text, 24, color)
	l.add_theme_font_override("font", UiKit.body_bold)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	toasts.add_child(p)
	while toasts.get_child_count() > 4:
		toasts.get_child(0).free()
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.15)
	tw.tween_interval(2.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)


func show_banner(text: String, color := UiKit.GOLD, sub_flash := Color(1, 0.6, 0.2, 0.25)) -> void:
	banner.text = text
	banner.add_theme_color_override("font_color", color)
	banner.pivot_offset = banner.size * 0.5
	banner.scale = Vector2(1.6, 1.6)
	banner.modulate.a = 0.0
	var tw := banner.create_tween()
	tw.set_parallel(true)
	tw.tween_property(banner, "modulate:a", 1.0, 0.15)
	tw.tween_property(banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(1.4)
	tw.chain().tween_property(banner, "modulate:a", 0.0, 0.6)
	screen_fx.do_flash(sub_flash)


func _on_level_up(level: int) -> void:
	show_banner("NIVEAU %d" % level, UiKit.GOLD)
	portrait.queue_redraw()


func _on_boss_health(cur: float, mx: float, boss_name: String) -> void:
	var was := boss_box.visible
	boss_box.visible = cur > 0.0
	if boss_box.visible and not was:
		boss_bar.value = 1.0
		boss_bar.trail = 1.0
		show_banner(boss_name.to_upper(), Color(1, 0.45, 0.3), Color(0.8, 0.1, 0.0, 0.3))
	boss_bar.set_value(cur / maxf(mx, 1.0))
	boss_lbl.text = boss_name
	if cur <= 0.0:
		minimap.boss_alive = false
		show_banner("VICTOIRE", UiKit.FLAME)


# ------------------------------------------------------------------ Panneaux
const SLOT_ICONS := {"weapon": "sword", "helm": "helm", "chest": "chest", "gloves": "gloves",
	"boots": "boots", "ring": "ring", "amulet": "amulet"}


## Relâche joystick et boutons (avant d'ouvrir un panneau ou un dialogue).
func _release_inputs() -> void:
	_end_joystick()
	for k in _btn_touch:
		buttons[_btn_touch[k]["id"]].held = false
	_btn_touch.clear()
	if player:
		player.attack_held = false
		player.hide_aim()
	cancel_zone.visible = false
	skill_name_lbl.visible = false


# --- Histoire (appelé par Campaign) -------------------------------------------
func story_open() -> bool:
	return dialogue.visible or story_screen.visible


func can_show_story() -> bool:
	return visible and current_panel == null and not story_open() and player != null and is_instance_valid(player)


func show_dialogue(lines: Array, on_done: Callable) -> void:
	_release_inputs()
	get_tree().paused = true
	dialogue.finished.connect(func(flag: String):
		get_tree().paused = false
		on_done.call(flag), CONNECT_ONE_SHOT)
	dialogue.start(lines)


func show_screen(item: Dictionary, on_done: Callable) -> void:
	_release_inputs()
	get_tree().paused = true
	story_screen.finished.connect(func():
		get_tree().paused = false
		on_done.call(), CONNECT_ONE_SHOT)
	story_screen.start(item)


func _open(panel: Control) -> void:
	close_panel()
	_release_inputs()
	current_panel = panel
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.add_child(panel)
	panel_layer.add_child(cc)
	panel.tree_exited.connect(cc.queue_free)
	panel_layer.visible = true
	panel_layer.modulate.a = 0.0
	panel_layer.create_tween().tween_property(panel_layer, "modulate:a", 1.0, 0.15)
	get_tree().paused = true
	await get_tree().process_frame
	if is_instance_valid(panel):
		UiKit.pop_in(panel)


func close_panel() -> void:
	if current_panel:
		current_panel.queue_free()
		current_panel = null
	panel_layer.visible = false
	get_tree().paused = false


func _frame(title: String, min_size := Vector2(1000, 600), closable := true) -> Array:
	# Renvoie [panneau, conteneur de contenu]
	var pc := PanelContainer.new()
	var vp := get_viewport().get_visible_rect().size
	pc.custom_minimum_size = Vector2(minf(min_size.x, vp.x - 40), minf(min_size.y, vp.y - 30))
	var v := UiKit.vbox(10)
	pc.add_child(v)
	var head := UiKit.hbox(12)
	var t := UiKit.title(title.to_upper(), 32, UiKit.GOLD)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	if closable:
		var close := IconButton.new()
		close.icon_kind = "close"
		close.custom_minimum_size = Vector2(54, 54)
		close.pressed.connect(close_panel)
		head.add_child(close)
	v.add_child(head)
	v.add_child(_divider())
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(content)
	pc.set_meta("content", content)
	return [pc, content]


func _divider() -> Control:
	var d := Control.new()
	d.custom_minimum_size = Vector2(0, 8)
	d.draw.connect(func():
		var w := d.size.x
		var y := d.size.y * 0.5
		d.draw_line(Vector2(0, y), Vector2(w, y), Color(0.9, 0.55, 0.2, 0.0), 1.0)
		for i in 24:
			var t0 := float(i) / 24.0
			var t1 := float(i + 1) / 24.0
			var a := 1.0 - absf(t0 - 0.5) * 2.0
			d.draw_line(Vector2(w * t0, y), Vector2(w * t1, y), Color(1.0, 0.6, 0.2, a * 0.8), 2.0)
		d.draw_colored_polygon(PackedVector2Array([Vector2(w * 0.5, y - 4), Vector2(w * 0.5 + 5, y), Vector2(w * 0.5, y + 4), Vector2(w * 0.5 - 5, y)]), UiKit.FLAME))
	return d


func _section(text: String) -> Label:
	var l := UiKit.title(text, 20, UiKit.FLAME)
	l.add_theme_constant_override("shadow_outline_size", 6)
	return l


func _card_style(col: Color, glow: float, selected := false) -> StyleBoxFlat:
	var sb := UiKit.glow_box(Color(0.09, 0.05, 0.03, 0.95), col.darkened(0.15) if not selected else UiKit.FLAME,
		Color(col.r, col.g, col.b, glow), 10)
	sb.set_border_width_all(3 if selected else 2)
	sb.shadow_size = int(6 + glow * 20)
	sb.set_content_margin_all(6)
	return sb


## Carte d'objet : cadre coloré selon la rareté, icône d'emplacement, nom.
func _item_card(item, slot: String, cb: Callable, tile := false, extra := "") -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.clip_contents = true
	var col := Color(0.45, 0.35, 0.25)
	var glow := 0.0
	if item != null:
		col = ItemFactory.rarity_color(item)
		glow = 0.08 + 0.07 * int(item["rarity"])
	var sel: bool = item != null and not _selected.is_empty() and _selected.get("uid", -1) == item.get("uid", -2)
	var sb := _card_style(col, glow, sel)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", _card_style(col.lightened(0.2), glow + 0.1, sel))
	b.add_theme_stylebox_override("pressed", _card_style(UiKit.FLAME, glow + 0.2, true))
	b.add_theme_stylebox_override("hover_pressed", _card_style(UiKit.FLAME, glow + 0.2, true))
	b.pressed.connect(cb)
	var kind: String = SLOT_ICONS.get(slot, "bag")
	if item != null and slot == "weapon":
		kind = Icons.for_skill(GameData.weapon_def(GameState.class_id)["attack"]) if GameState.class_id != "" else "sword"
	var icol := col if item != null else Color(0.5, 0.42, 0.35, 0.6)
	if tile:
		b.custom_minimum_size = Vector2(84, 84)
		var ic := _icon_ctrl(kind, icol, 50)
		ic.position = Vector2(17, 15)
		b.add_child(ic)
		if item != null and int(item.get("upgrade", 0)) > 0:
			var u := UiKit.label("+%d" % int(item["upgrade"]), 16, UiKit.GOLD)
			u.add_theme_font_override("font", UiKit.body_bold)
			u.position = Vector2(6, 58)
			b.add_child(u)
		if extra != "":
			var e := Control.new()
			e.position = Vector2(62, 6)
			e.size = Vector2(16, 14)
			e.draw.connect(func():
				e.draw_colored_polygon(PackedVector2Array([Vector2(8, 0), Vector2(16, 13), Vector2(0, 13)]), Color(0.1, 0.05, 0.0))
				e.draw_colored_polygon(PackedVector2Array([Vector2(8, 2), Vector2(14, 12), Vector2(2, 12)]), Color(0.45, 1.0, 0.4)))
			b.add_child(e)
	else:
		b.custom_minimum_size = Vector2(0, 58)
		var h := UiKit.hbox(8)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 8
		h.offset_right = -6
		h.add_child(_icon_ctrl(kind, icol, 40))
		var v := UiKit.vbox(0)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var top := UiKit.label(GameData.SLOT_NAMES.get(slot, slot) if slot != "" else "", 13, UiKit.ASH)
		if item != null and float(item.get("dur", 100.0)) < 100.0:
			var dur := float(item["dur"])
			top.text += "   ·   " + ("CASSÉ" if dur <= 0.0 else "usure %d %%" % int(100.0 - dur))
			if dur <= 0.0:
				top.add_theme_color_override("font_color", Color(1, 0.35, 0.3))
		var name := UiKit.label(ItemFactory.display_name(item) if item != null else "Vide", 18, col if item != null else UiKit.ASH)
		name.add_theme_font_override("font", UiKit.body_bold)
		name.clip_text = true
		name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if extra != "":
			name.text = extra + "  " + name.text
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(top)
		v.add_child(name)
		h.add_child(v)
		b.add_child(h)
	for ch in b.get_children():
		if ch is Control:
			(ch as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _chip(kind: String, value: String, col: Color) -> Control:
	var p := PanelContainer.new()
	var sb := UiKit.box(Color(0.05, 0.025, 0.01, 0.7), Color(col.r, col.g, col.b, 0.4), 16, 1, 4)
	sb.content_margin_left = 10
	sb.content_margin_right = 12
	p.add_theme_stylebox_override("panel", sb)
	var h := UiKit.hbox(6)
	h.add_child(_icon_ctrl(kind, col, 20))
	var l := UiKit.label(value, 18, UiKit.PARCHMENT)
	l.add_theme_font_override("font", UiKit.body_bold)
	h.add_child(l)
	p.add_child(h)
	return p


func _refresh_panel() -> void:
	if current_panel and current_panel.has_meta("refresh"):
		var cb: Callable = current_panel.get_meta("refresh")
		cb.call()


# --- Inventaire -------------------------------------------------------------
func _open_inventory() -> void:
	var f := _frame("Sac et équipement", Vector2(1220, 680))
	var pc: Control = f[0]
	var content: VBoxContainer = f[1]
	_selected = {}
	var refresh := func(): _fill_inventory(content)
	pc.set_meta("refresh", refresh)
	_open(pc)
	refresh.call()


func _fill_inventory(content: VBoxContainer) -> void:
	UiKit.clear(content)
	var s := GameState.compute_stats()
	var chips := UiKit.hbox(8)
	chips.add_child(_chip("heal", "%d PV" % s["hp"], Color(1, 0.4, 0.35)))
	chips.add_child(_chip("orb", "%d Mana" % s["mana"], Color(0.45, 0.65, 1)))
	chips.add_child(_chip("sword", "%d Puissance" % s["power"], UiKit.FLAME))
	chips.add_child(_chip("shield", "%d Armure" % s["armor"], Color(0.8, 0.8, 0.85)))
	chips.add_child(_chip("star", "%d %% Crit." % s["crit"], UiKit.GOLD))
	chips.add_child(_chip("potion", "%d" % GameState.potions, Color(1, 0.35, 0.4)))
	content.add_child(chips)
	var row := UiKit.hbox(18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(row)
	# Équipement
	var eq := UiKit.vbox(6)
	eq.custom_minimum_size = Vector2(300, 0)
	eq.add_child(_section("Équipé"))
	for slot in GameData.SLOTS:
		var it = GameState.equipment.get(slot)
		eq.add_child(_item_card(it, slot, func(): _select_maybe(it, content)))
	row.add_child(eq)
	# Sac
	var bag := UiKit.vbox(6)
	bag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag.add_child(_section("Sac  %d / %d" % [GameState.inventory.size(), GameData.INVENTORY_SIZE]))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for it in GameState.inventory:
		var item: Dictionary = it
		var better := ""
		var cur = GameState.equipment.get(item["slot"])
		if cur == null or ItemFactory.score(item) > ItemFactory.score(cur):
			better = "▲"
		grid.add_child(_item_card(item, item["slot"], func(): _select(item, content), true, better))
	for i in maxi(0, 15 - GameState.inventory.size()):
		var empty := Panel.new()
		empty.custom_minimum_size = Vector2(84, 84)
		empty.add_theme_stylebox_override("panel", UiKit.box(Color(0.04, 0.02, 0.01, 0.5), Color(0.35, 0.22, 0.12, 0.5), 10, 1, 0))
		grid.add_child(empty)
	bag.add_child(UiKit.scroll(grid, Vector2(470, 400)))
	row.add_child(bag)
	# Détails
	var det := PanelContainer.new()
	det.add_theme_stylebox_override("panel", UiKit.box(Color(0.03, 0.015, 0.008, 0.6), Color(0.6, 0.38, 0.18, 0.5), 12, 1, 14))
	det.custom_minimum_size = Vector2(320, 0)
	var dv := UiKit.vbox(8)
	det.add_child(dv)
	row.add_child(det)
	if _selected.is_empty():
		dv.add_child(UiKit.label("Touchez un objet\npour voir ses stats.", 20, UiKit.ASH))
		dv.add_child(UiKit.label("Flèche verte : meilleur que l'équipé", 17, Color(0.5, 1.0, 0.45)))
		return
	var sel := _selected
	var rcol := ItemFactory.rarity_color(sel)
	var nm := UiKit.title(ItemFactory.display_name(sel), 22, rcol)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size = Vector2(290, 0)
	dv.add_child(nm)
	var desc := UiKit.label(ItemFactory.describe(sel), 18)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(desc)
	var equipped := GameState.equipment.values().has(sel)
	if not equipped:
		var cur = GameState.equipment.get(sel["slot"])
		if cur:
			dv.add_child(UiKit.label("Porté : " + ItemFactory.display_name(cur), 15, UiKit.ASH))
		var sp := Control.new()
		sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		dv.add_child(sp)
		dv.add_child(UiKit.button("Équiper", func():
			GameState.equip(sel)
			_selected = {}, 54, true))
		dv.add_child(UiKit.button("Recycler  +%d" % (int(GameData.RARITIES[int(sel["rarity"])]["frag"]) * (1 + int(sel.get("upgrade", 0)))), func():
			GameState.salvage(sel)
			_selected = {}
			_fill_inventory(content), 50))


func _select_maybe(item, content: VBoxContainer) -> void:
	if item != null:
		_select(item, content)


func _select(item: Dictionary, content: VBoxContainer) -> void:
	_selected = item
	_fill_inventory(content)


# --- Talents ---------------------------------------------------------------
func _open_talents() -> void:
	var f := _frame("Talents", Vector2(1220, 680))
	var pc: Control = f[0]
	var content: VBoxContainer = f[1]
	var refresh := func(): _fill_talents(content)
	pc.set_meta("refresh", refresh)
	_open(pc)
	refresh.call()


func _talent_card(tal: Dictionary, common: bool, accent: Color) -> Control:
	var r := int(GameState.talents.get(tal["id"], 0))
	var can := GameState.can_rank_up(tal["id"], common)
	var p := PanelContainer.new()
	var lit := r > 0
	var sb := UiKit.glow_box(Color(0.08, 0.045, 0.025, 0.92), accent if lit else Color(0.4, 0.28, 0.16),
		Color(accent.r, accent.g, accent.b, 0.22 if lit else 0.0), 10)
	sb.set_content_margin_all(8)
	p.add_theme_stylebox_override("panel", sb)
	var h := UiKit.hbox(10)
	p.add_child(h)
	var info := UiKit.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := UiKit.hbox(8)
	var nm := UiKit.label(tal["name"], 20, UiKit.GOLD if lit else UiKit.PARCHMENT)
	nm.add_theme_font_override("font", UiKit.body_bold)
	top.add_child(nm)
	# Pips de rang
	var pips := Control.new()
	pips.custom_minimum_size = Vector2(GameData.TALENT_MAX_RANK * 14, 20)
	pips.draw.connect(func():
		for i in GameData.TALENT_MAX_RANK:
			var c := Vector2(7 + i * 14, 11)
			pips.draw_circle(c, 5, Color(0.1, 0.05, 0.02))
			if i < r:
				pips.draw_circle(c, 4, accent)
			pips.draw_arc(c, 5, 0, TAU, 12, Color(0.8, 0.55, 0.25), 1.2, true))
	top.add_child(pips)
	info.add_child(top)
	var d := UiKit.label(tal["desc"], 16, UiKit.ASH)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(d)
	h.add_child(info)
	var plus := UiKit.button("+", func(): GameState.rank_up(tal["id"], common), 52, can)
	plus.add_theme_font_size_override("font_size", 30)
	plus.custom_minimum_size = Vector2(56, 52)
	plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plus.disabled = not can
	h.add_child(plus)
	return p


func _fill_talents(content: VBoxContainer) -> void:
	UiKit.clear(content)
	var row := UiKit.hbox(20)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(row)
	var cdef := GameData.class_def(GameState.class_id)
	var cls_col: Color = GameData.SKILLS.get(cdef.get("ultimate", ""), {}).get("color", UiKit.EMBER)
	var cols := [
		["%s · %s" % [cdef["name"], cdef["spec"]], GameData.talents_for(GameState.class_id), false,
			GameState.class_points_total() - GameState.class_points_spent(), cls_col.lightened(0.2)],
		["Arbre commun", GameData.COMMON_TALENTS, true,
			GameState.common_points_total() - GameState.common_points_spent(), UiKit.GOLD],
	]
	for col in cols:
		var v := UiKit.vbox(8)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var head := UiKit.hbox(10)
		var t := _section(col[0])
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(t)
		head.add_child(_chip("star", "%d point%s" % [col[3], "s" if int(col[3]) > 1 else ""], UiKit.GOLD if int(col[3]) > 0 else UiKit.ASH))
		v.add_child(head)
		var list := UiKit.vbox(8)
		for tdef in col[1]:
			list.add_child(_talent_card(tdef, col[2], col[4]))
		v.add_child(UiKit.scroll(list, Vector2(0, 420)))
		row.add_child(v)
	var note := UiKit.label("Passif : " + String(cdef["passive_desc"]), 17, Color(0.85, 0.85, 1.0))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(note)
	var foot := UiKit.hbox(12)
	var info := UiKit.label("1 point de classe par niveau, 1 point commun tous les %d niveaux." % GameData.COMMON_POINT_EVERY, 15, UiKit.ASH)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(info)
	if in_town:
		foot.add_child(UiKit.button("Réinitialiser (%d or)" % GameState.reset_talents_cost(), func():
			if not GameState.reset_talents():
				Events.notify("Pas assez d'or", Color(1, 0.4, 0.4)), 46))
	content.add_child(foot)


# --- Journal et carte ---------------------------------------------------------
func _open_journal(map := false) -> void:
	var f := _frame("Carte du monde" if map else "Journal", Vector2(1180, 640))
	var content: VBoxContainer = f[1]
	var tabs := UiKit.hbox(10)
	content.add_child(tabs)
	for t in [["Quêtes", false], ["Carte du monde", true]]:
		var to_map: bool = t[1]
		var b := UiKit.button(t[0], func(): _open_journal(to_map), 48, to_map == map)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
	if map:
		var m := WorldMap.new()
		m.here = Campaign.zone_id
		m.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_child(m)
		content.add_child(UiKit.label("Étoile dorée : quête principale. Étoile bleue : quête secondaire. Cristal : téléporteur découvert.", 16, UiKit.ASH))
	else:
		var list := UiKit.vbox(10)
		if Campaign.finished():
			list.add_child(UiKit.title("« %s » : campagne terminée" % Story.TITLE, 24, UiKit.GOLD))
		var active := Campaign.active_quests()
		for q in active:
			list.add_child(_quest_card(q))
		if active.is_empty():
			list.add_child(UiKit.label("Aucune quête en cours. Des habitants ont besoin d'aide dans les avant-postes.", 19, UiKit.PARCHMENT))
		var done := Campaign.state()["side_done"].size() as int
		list.add_child(UiKit.label("Quêtes principales : %d / %d   ·   Quêtes secondaires : %d / %d" % [Campaign.main_index(), Story.MAIN.size(), done, Story.SIDE.size()], 17, UiKit.ASH))
		content.add_child(UiKit.scroll(list, Vector2(0, 430)))
	_open(f[0])


func _quest_card(q: Dictionary) -> Control:
	var main := Campaign.is_main(q["id"])
	var col := UiKit.GOLD if main else Color(0.6, 0.85, 1.0)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UiKit.glow_box(Color(0.08, 0.045, 0.025, 0.92), col.darkened(0.3), Color(col.r, col.g, col.b, 0.1), 10))
	var v := UiKit.vbox(4)
	pc.add_child(v)
	var head := UiKit.hbox(12)
	v.add_child(head)
	var t := UiKit.title(q["name"], 24, col)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var kind := "Acte %d · %s" % [int(q["act"]), Story.ACTS[int(q["act"])]["name"]] if main else "Quête secondaire"
	head.add_child(UiKit.label("%s · Niv. %d" % [kind, int(q["level"])], 17, UiKit.ASH))
	var d := UiKit.label(q["desc"], 19, UiKit.PARCHMENT)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(d)
	var step: int = Campaign.progress(q["id"])["step"]
	for i in mini(step + 1, q["steps"].size() + 1):
		if i < step:
			v.add_child(UiKit.label("✓  %s" % q["steps"][i]["text"], 17, UiKit.ASH))
		else:
			v.add_child(UiKit.label("▸  %s   (%s)" % [Campaign.step_text(q), GameData.zone_def(Campaign.current_step(q)["zone"])["name"]], 19, UiKit.FLAME))
	if Campaign.tracked_quest().get("id", "") != q["id"]:
		v.add_child(UiKit.button("Suivre cette quête", func():
			Campaign.track(q["id"])
			_open_journal(), 46))
	return pc


# --- Menu --------------------------------------------------------------------
func _open_menu() -> void:
	var f := _frame("Pause", Vector2(560, 520))
	var content: VBoxContainer = f[1]
	content.add_child(UiKit.button("Reprendre", close_panel, 62, true))
	if not in_town:
		content.add_child(UiKit.button("Quitter le donjon", func():
			close_panel()
			go_town.emit()))
	content.add_child(UiKit.button("Sauvegarder", func():
		GameState.save_game()
		Events.notify("Partie sauvegardée", Color(0.6, 1, 0.6))))
	content.add_child(UiKit.button("Nouveau personnage", func(): _confirm_new()))
	var help := UiKit.label("PC : ZQSD/WASD, J attaque, 1-2-3 sorts, R ultime,\nEspace roulade, E potion, Tab sac,\nG parler / utiliser, L journal, M carte, F monture", 15, UiKit.ASH)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(help)
	_open(f[0])


func _confirm_new() -> void:
	var f := _frame("Effacer le héros ?", Vector2(560, 320))
	var content: VBoxContainer = f[1]
	content.add_child(UiKit.label("Toute la progression sera perdue.", 22))
	var h := UiKit.hbox(12)
	var yes := UiKit.button("Recommencer", func():
		close_panel()
		new_character.emit(), 58, true)
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var no := UiKit.button("Annuler", close_panel)
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(no)
	h.add_child(yes)
	content.add_child(h)
	_open(f[0])


# --- Stations de la ville ------------------------------------------------------
func open_station(kind: String) -> void:
	match kind:
		"merchant":
			_open_merchant()
		"forge":
			_open_forge()
		"stash":
			_open_stash()
		"portal":
			_open_portal()
		"teleport":
			_open_teleport()
		"outpost":
			_open_merchant("Intendant de l'avant-poste")


func _res_chips() -> HBoxContainer:
	var h := UiKit.hbox(8)
	h.add_child(_chip("coin", str(GameState.gold), Color(1, 0.8, 0.3)))
	h.add_child(_chip("crystal", str(GameState.fragments), Color(0.55, 0.85, 1.0)))
	h.add_child(_chip("potion", "%d/%d" % [GameState.potions, GameData.POTION_MAX], Color(1, 0.35, 0.4)))
	for k in GameData.RESOURCES:
		var rd: Dictionary = GameData.RESOURCES[k]
		h.add_child(_chip(rd["icon"], str(int(GameState.resources.get(k, 0))), rd["color"]))
	return h


func _open_merchant(title := "Marchand") -> void:
	var f := _frame(title, Vector2(1100, 700))
	var pc: Control = f[0]
	var content: VBoxContainer = f[1]
	var refresh := func():
		UiKit.clear(content)
		content.add_child(_res_chips())
		var h := UiKit.hbox(10)
		var b1 := UiKit.button("Acheter une potion  (%d or)" % GameData.POTION_PRICE, func():
			if not GameState.buy_potion():
				Events.notify("Impossible (or ou maximum)", Color(1, 0.4, 0.4))
			_refresh_panel(), 56, true)
		b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b1)
		var b2 := UiKit.button("Vendre les communs", func():
			for it in GameState.inventory.duplicate():
				if int(it["rarity"]) == 0:
					GameState.sell(it))
		b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b2)
		content.add_child(h)
		var h2 := UiKit.hbox(10)
		var b3 := UiKit.button("Préparer une potion  (%d herbes)" % GameData.POTION_HERBS, func():
			if GameState.brew_potion():
				Events.notify("Potion préparée", Color(0.6, 1, 0.6))
			else:
				Events.notify("Pas assez d'herbes (ou maximum)", Color(1, 0.4, 0.4))
			_refresh_panel(), 56, false)
		b3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h2.add_child(b3)
		var rc := GameState.repair_cost()
		var b4 := UiKit.button("Réparer  (%d or)" % rc if rc > 0 else "Équipement intact", func():
			if GameState.repair_all():
				Events.notify("Équipement réparé", Color(0.6, 1, 0.6))
			else:
				Events.notify("Pas assez d'or", Color(1, 0.4, 0.4))
			_refresh_panel(), 56, false)
		b4.disabled = rc <= 0
		b4.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h2.add_child(b4)
		content.add_child(h2)
		content.add_child(_section("Vendre"))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		for it in GameState.inventory:
			var item: Dictionary = it
			var c := _item_card(item, item["slot"], func(): GameState.sell(item), false, "+%d or" % ItemFactory.sell_price(item))
			c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(c)
		content.add_child(UiKit.scroll(grid, Vector2(0, 330)))
	pc.set_meta("refresh", refresh)
	_open(pc)
	refresh.call()


func _open_forge() -> void:
	var f := _frame("Forge", Vector2(1100, 660))
	var pc: Control = f[0]
	var content: VBoxContainer = f[1]
	var refresh := func():
		UiKit.clear(content)
		var top := UiKit.hbox(10)
		top.add_child(_res_chips())
		var info := UiKit.label("+%d %% de stats par amélioration, max +%d" % [int(GameData.UPGRADE_BONUS * 100), GameData.UPGRADE_MAX], 16, UiKit.ASH)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		top.add_child(info)
		content.add_child(top)
		var h := UiKit.hbox(10)
		var r1 := UiKit.button("Recycler les communs", func():
			var g := GameState.salvage_below(0)
			Events.notify("+%d fragments" % g, Color(0.7, 0.9, 1.0)))
		r1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(r1)
		var r2 := UiKit.button("Recycler communs + magiques", func():
			var g := GameState.salvage_below(1)
			Events.notify("+%d fragments" % g, Color(0.7, 0.9, 1.0)))
		r2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(r2)
		content.add_child(h)
		var rc := GameState.repair_cost()
		var rep := UiKit.button("Réparer l'équipement (usure %d %%)   %d or" % [int(100.0 - GameState.average_durability()), rc] if rc > 0 else "Équipement en parfait état", func():
			if GameState.repair_all():
				Events.notify("Équipement réparé", Color(0.6, 1, 0.6))
			else:
				Events.notify("Pas assez d'or", Color(1, 0.4, 0.4)), 54, rc > 0)
		rep.disabled = rc <= 0
		content.add_child(rep)
		content.add_child(_section("Artisanat (ressources récoltées dans le monde)"))
		var ch := UiKit.hbox(10)
		for rcp in GameData.CRAFT_RECIPES:
			var recipe: Dictionary = rcp
			var parts := []
			for k in recipe["cost"]:
				parts.append("%d %s" % [int(recipe["cost"][k]), String(GameData.RESOURCES[k]["name"]).to_lower()])
			var ok := GameState.can_pay(recipe["cost"], int(recipe["gold"]))
			var cb := UiKit.button("%s\n%s · %d or" % [recipe["name"], ", ".join(parts), int(recipe["gold"])], func():
				var it := GameState.craft(recipe)
				if it.is_empty():
					Events.notify("Ressources ou place insuffisantes", Color(1, 0.4, 0.4))
				else:
					Events.notify("Fabriqué : %s" % ItemFactory.display_name(it), GameData.RARITIES[int(it["rarity"])]["color"])
				_refresh_panel(), 70, ok)
			cb.add_theme_font_size_override("font_size", 15)
			cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ch.add_child(cb)
		content.add_child(ch)
		content.add_child(_section("Améliorer l'équipement porté"))
		var list := UiKit.vbox(8)
		for slot in GameData.SLOTS:
			var it = GameState.equipment.get(slot)
			if it == null:
				continue
			var item: Dictionary = it
			var line := UiKit.hbox(10)
			var card := _item_card(item, slot, func(): pass)
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(card)
			var cost := GameState.upgrade_cost(item)
			var maxed := int(item["upgrade"]) >= GameData.UPGRADE_MAX
			var txt := "MAX" if maxed else "+%d   %d or · %d frag." % [int(item["upgrade"]) + 1, cost["gold"], cost["fragments"]]
			var up := UiKit.button(txt, func():
				if GameState.upgrade(item):
					Events.notify("Amélioration réussie !", Color(0.6, 1, 0.6))
					if player:
						Fx.light_flash(player.global_position + Vector3(0, 1.5, 0), UiKit.FLAME, 6.0, 8.0, 0.3)
				else:
					Events.notify("Pas assez de ressources", Color(1, 0.4, 0.4)), 58, not maxed)
			up.custom_minimum_size = Vector2(300, 58)
			up.add_theme_font_size_override("font_size", 18)
			up.disabled = maxed
			line.add_child(up)
			list.add_child(line)
		content.add_child(UiKit.scroll(list, Vector2(0, 340)))
		content.add_child(UiKit.label("Bientôt : gemmes, fabrication, relance d'affixes.", 15, UiKit.ASH))
	pc.set_meta("refresh", refresh)
	_open(pc)
	refresh.call()


func _open_stash() -> void:
	var f := _frame("Coffre", Vector2(1150, 660))
	var pc: Control = f[0]
	var content: VBoxContainer = f[1]
	var refresh := func():
		UiKit.clear(content)
		var row := UiKit.hbox(16)
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_child(row)
		for side in [["Sac", GameState.inventory, true], ["Coffre", GameState.stash, false]]:
			var v := UiKit.vbox(6)
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.add_child(_section("%s  (%d)" % [side[0], side[1].size()]))
			var list := UiKit.vbox(6)
			for it in side[1]:
				var item: Dictionary = it
				var to_stash: bool = side[2]
				list.add_child(_item_card(item, item["slot"], func():
					if to_stash:
						GameState.to_stash(item)
					else:
						GameState.from_stash(item), false, "→" if to_stash else "←"))
			v.add_child(UiKit.scroll(list, Vector2(0, 440)))
			row.add_child(v)
	pc.set_meta("refresh", refresh)
	_open(pc)
	refresh.call()


func _open_portal() -> void:
	var f := _frame("Portail des donjons", Vector2(760, 580))
	var content: VBoxContainer = f[1]
	content.add_child(UiKit.title("Crypte du Roi squelette", 26, UiKit.PARCHMENT))
	var sub := UiKit.label("Battez le boss pour débloquer la difficulté suivante.", 18, UiKit.ASH)
	content.add_child(sub)
	for i in GameData.DIFFICULTIES.size():
		var d: Dictionary = GameData.DIFFICULTIES[i]
		var idx := i
		var locked := i > GameState.max_difficulty
		var b := UiKit.button("", func():
			close_panel()
			go_dungeon.emit(idx), 84, i == GameState.max_difficulty)
		b.disabled = locked
		var h := UiKit.hbox(14)
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 20
		h.offset_right = -20
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := _icon_ctrl("skull" if i == 2 else ("flames" if i == 1 else "sword"), d["color"] if not locked else UiKit.ASH, 44)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
		var tv := UiKit.vbox(0)
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm := UiKit.title(String(d["name"]).to_upper() + ("   (verrouillé)" if locked else ""), 24, d["color"] if not locked else UiKit.ASH)
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(nm)
		var st := UiKit.label("Ennemis PV ×%.1f · dégâts ×%.1f · butin ×%.1f" % [d["hp"], d["dmg"], d["loot"]], 16, UiKit.PARCHMENT)
		st.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(st)
		h.add_child(tv)
		b.add_child(h)
		content.add_child(b)
	_open(f[0])


## Téléporteur : capitale (gratuit) et avant-postes découverts.
func _open_teleport() -> void:
	var f := _frame("Téléporteur", Vector2(760, 600))
	var content: VBoxContainer = f[1]
	content.add_child(UiKit.label("Voyagez vers la capitale ou un avant-poste déjà découvert.", 18, UiKit.ASH))
	var here := str(get_parent().get("current_zone")) if get_parent() else ""
	var dests: Array = [GameData.CAPITAL] + GameState.discovered
	var any := false
	for z in dests:
		var zid: String = z
		if zid == here:
			continue
		any = true
		var zd := GameData.zone_def(zid)
		var dg := GameData.zone_danger(zid, GameState.level)
		var cost := 0 if zid == GameData.CAPITAL else GameData.TELEPORT_COST
		var place: String = zd["name"] if zd["kind"] == "town" else "%s (%s)" % [zd.get("outpost", "Avant-poste"), zd["name"]]
		var b := UiKit.button("%s   ·   %s" % [place, "gratuit" if cost == 0 else "%d or" % cost], func():
			if GameState.gold < cost:
				Events.notify("Pas assez d'or", Color(1, 0.4, 0.4))
				return
			GameState.gold -= cost
			Events.gold_changed.emit()
			close_panel()
			teleport.emit(zid), 64, false)
		b.add_theme_color_override("font_color", dg["color"])
		content.add_child(b)
	if not any:
		content.add_child(UiKit.label("Aucune autre destination : explorez le monde pour découvrir des avant-postes.", 18, UiKit.PARCHMENT))
	_open(f[0])


func show_death(penalty: Dictionary = {}) -> void:
	var f := _frame("Vous êtes tombé", Vector2(640, 380), false)
	var content: VBoxContainer = f[1]
	var txt := "Vous perdez %d or. Votre équipement s'use (-%d %%)." % [int(penalty.get("gold", 0)), int(GameData.DEATH_WEAR)]
	if int(penalty.get("broken", 0)) > 0:
		txt += "\n%d objet(s) cassé(s) : faites-les réparer à la forge." % int(penalty["broken"])
	var l := UiKit.label(txt, 22)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(l)
	content.add_child(UiKit.button("Retour à %s" % GameData.zone_def(GameData.CAPITAL)["name"], func():
		close_panel()
		go_town.emit(), 64, true))
	screen_fx.do_flash(Color(0.6, 0.0, 0.0, 0.5))
	_open(f[0])


func _unhandled_input(event: InputEvent) -> void:
	if story_open():
		return
	if current_panel == null and event.is_action_pressed("interact"):
		tracker.trigger()
	for a in [["journal", false], ["map", true]]:
		if event.is_action_pressed(a[0]):
			if current_panel:
				close_panel()
			else:
				_open_journal(a[1])
	if event.is_action_pressed("inventory"):
		if current_panel:
			close_panel()
		else:
			_open_inventory()
