class_name Hud
extends CanvasLayer
## Interface en jeu : barres, joystick, boutons de sorts façon Wild Rift, panneaux.

signal go_town
signal go_dungeon(difficulty: int)
signal new_character

const JOY_RADIUS := 90.0
const AIM_DRAG := 140.0       # glisser de 140 px = portée max
const AIM_DEADZONE := 22.0

var player: Player
var in_town := true

var root: Control
var hp_bar: ProgressBar
var mana_bar: ProgressBar
var xp_bar: ProgressBar
var hp_lbl: Label
var level_lbl: Label
var gold_lbl: Label
var boss_box: VBoxContainer
var boss_bar: ProgressBar
var boss_lbl: Label
var toasts: VBoxContainer
var joy: JoystickView
var cancel_zone: ActionButton
var buttons := {}            # id -> ActionButton
var menu_buttons: Array = []
var panel_layer: Control
var current_panel: Control

var _joy_index := -1
var _btn_touch := {}         # index -> {id, start, pos, aiming, cancel}
var _selected: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.theme()
	add_child(root)
	_build_status()
	_build_controls()
	_build_menu_buttons()
	toasts = UiKit.vbox(4)
	toasts.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toasts.position = Vector2(-300, 150)
	toasts.custom_minimum_size = Vector2(600, 0)
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toasts)
	panel_layer = Control.new()
	panel_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	panel_layer.visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel_layer.add_child(dim)
	root.add_child(panel_layer)
	Events.toast.connect(_toast)
	Events.boss_health.connect(_on_boss_health)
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
		buttons[ids[i]].text = GameData.skill(sid).get("name", sid)
	buttons["attack"].text = "Attaque"
	_layout()


# ------------------------------------------------------------------ Construction
func _build_status() -> void:
	var box := UiKit.vbox(4)
	box.position = Vector2(16, 12)
	box.custom_minimum_size = Vector2(330, 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	var top := UiKit.hbox(12)
	level_lbl = UiKit.label("Niv. 1", 24, UiKit.GOLD)
	gold_lbl = UiKit.label("0 or", 20, Color(1, 0.85, 0.3))
	top.add_child(level_lbl)
	top.add_child(gold_lbl)
	box.add_child(top)
	hp_bar = UiKit.bar(Color(0.8, 0.15, 0.15))
	hp_bar.custom_minimum_size = Vector2(330, 24)
	hp_lbl = UiKit.label("", 16)
	hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_bar.add_child(hp_lbl)
	box.add_child(hp_bar)
	mana_bar = UiKit.bar(Color(0.2, 0.4, 0.95))
	mana_bar.custom_minimum_size = Vector2(330, 14)
	box.add_child(mana_bar)
	xp_bar = UiKit.bar(Color(0.75, 0.6, 0.15))
	xp_bar.custom_minimum_size = Vector2(330, 8)
	box.add_child(xp_bar)

	boss_box = UiKit.vbox(2)
	boss_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_box.custom_minimum_size = Vector2(520, 0)
	boss_box.position = Vector2(-260, 12)
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_lbl = UiKit.label("", 22, Color(1, 0.5, 0.4))
	boss_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_box.add_child(boss_lbl)
	boss_bar = UiKit.bar(Color(0.7, 0.1, 0.1))
	boss_bar.custom_minimum_size = Vector2(520, 22)
	boss_box.add_child(boss_bar)
	boss_box.visible = false
	root.add_child(boss_box)


func _build_controls() -> void:
	joy = JoystickView.new()
	root.add_child(joy)
	var defs := [
		["attack", Color(0.55, 0.2, 0.15)], ["s1", Color(0.25, 0.22, 0.35)], ["s2", Color(0.25, 0.22, 0.35)],
		["s3", Color(0.25, 0.22, 0.35)], ["ult", Color(0.5, 0.35, 0.1)], ["dash", Color(0.15, 0.3, 0.25)],
		["potion", Color(0.45, 0.1, 0.15)],
	]
	for d in defs:
		var b := ActionButton.new()
		b.id = d[0]
		b.color = d[1]
		root.add_child(b)
		buttons[d[0]] = b
	buttons["dash"].text = "Roulade"
	buttons["potion"].text = "Potion"
	cancel_zone = ActionButton.new()
	cancel_zone.text = "Annuler"
	cancel_zone.color = Color(0.5, 0.1, 0.1)
	cancel_zone.visible = false
	root.add_child(cancel_zone)


func _build_menu_buttons() -> void:
	var h := UiKit.hbox(8)
	h.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	h.position = Vector2(-420, 12)
	h.custom_minimum_size = Vector2(400, 0)
	h.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(h)
	for d in [["Sac", _open_inventory], ["Talents", _open_talents], ["Menu", _open_menu]]:
		var b := UiKit.button(d[0], d[1], 54)
		b.custom_minimum_size = Vector2(110, 54)
		h.add_child(b)
		menu_buttons.append(b)


func _layout() -> void:
	if root == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var c := Vector2(vp.x - 130, vp.y - 125)
	buttons["attack"].place(c, 72)
	buttons["s1"].place(c + Vector2(-172, 30), 46)
	buttons["s2"].place(c + Vector2(-150, -105), 46)
	buttons["s3"].place(c + Vector2(-40, -178), 46)
	buttons["ult"].place(c + Vector2(80, -190), 42)
	buttons["dash"].place(c + Vector2(-290, 52), 40)
	buttons["potion"].place(c + Vector2(-292, -60), 34)
	cancel_zone.place(Vector2(vp.x - 330, 150), 48)
	joy.rest = Vector2(190, vp.y - 170)
	joy.queue_redraw()


# ------------------------------------------------------------------ Entrées tactiles
func _input(event: InputEvent) -> void:
	if player == null or current_panel != null:
		return
	if event is InputEventScreenTouch:
		var e: InputEventScreenTouch = event
		if e.pressed:
			for b in menu_buttons:
				if (b as Control).get_global_rect().has_point(e.position):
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
	hp_bar.value = player.hp / maxf(player.max_hp, 1.0)
	hp_lbl.text = "%d / %d" % [int(player.hp), int(player.max_hp)]
	mana_bar.value = player.mana / maxf(player.max_mana, 1.0)
	level_lbl.text = "%s niv. %d" % [player.display_name, GameState.level]
	gold_lbl.text = "%d or   %d frag." % [GameState.gold, GameState.fragments]
	var need := GameData.xp_for_level(GameState.level)
	xp_bar.value = float(GameState.xp) / float(need) if GameState.level < GameData.MAX_LEVEL else 1.0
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
	db.cd_ratio = player.dash_cd / Player.DASH_CD if player.dash_cd > 0.0 else 0.0
	db.cd_text = str(int(ceil(player.dash_cd)))
	db.queue_redraw()
	var pb: ActionButton = buttons["potion"]
	pb.corner_text = str(GameState.potions)
	pb.unusable = GameState.potions <= 0
	pb.queue_redraw()
	cancel_zone.queue_redraw()
	# Prévisualisation de visée.
	var aiming := false
	for k in _btn_touch:
		var t: Dictionary = _btn_touch[k]
		if t["aiming"]:
			aiming = true
			player.show_aim(_slot_of(t["id"]), _aim_vec(t), t["cancel"])
	if not aiming:
		player.hide_aim()


func reset_boss() -> void:
	boss_box.visible = false


func _toast(text: String, color: Color) -> void:
	var l := UiKit.label(text, 26, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(600, 0)
	toasts.add_child(l)
	while toasts.get_child_count() > 4:
		toasts.get_child(0).free()
	var tw := l.create_tween()
	tw.tween_interval(2.2)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)


func _on_boss_health(cur: float, mx: float, boss_name: String) -> void:
	boss_box.visible = cur > 0.0
	boss_bar.value = cur / maxf(mx, 1.0)
	boss_lbl.text = boss_name


# ------------------------------------------------------------------ Panneaux
func _open(panel: Control) -> void:
	close_panel()
	_end_joystick()
	for k in _btn_touch:
		buttons[_btn_touch[k]["id"]].held = false
	_btn_touch.clear()
	if player:
		player.attack_held = false
		player.hide_aim()
	cancel_zone.visible = false
	current_panel = panel
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.add_child(panel)
	panel_layer.add_child(cc)
	panel.tree_exited.connect(cc.queue_free)
	panel_layer.visible = true
	get_tree().paused = true


func close_panel() -> void:
	if current_panel:
		current_panel.queue_free()
		current_panel = null
	panel_layer.visible = false
	get_tree().paused = false


func _frame(title: String, min_size := Vector2(1000, 600)) -> Array:
	# Renvoie [panneau, conteneur de contenu]
	var pc := PanelContainer.new()
	var vp := get_viewport().get_visible_rect().size
	pc.custom_minimum_size = Vector2(minf(min_size.x, vp.x - 40), minf(min_size.y, vp.y - 40))
	var v := UiKit.vbox(10)
	pc.add_child(v)
	var head := UiKit.hbox()
	var t := UiKit.label(title, 30, UiKit.GOLD)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var close := UiKit.button("Fermer", close_panel, 50)
	close.custom_minimum_size = Vector2(120, 50)
	head.add_child(close)
	v.add_child(head)
	var content := VBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(content)
	pc.set_meta("content", content)
	return [pc, content]


func _refresh_panel() -> void:
	if current_panel and current_panel.has_meta("refresh"):
		var cb: Callable = current_panel.get_meta("refresh")
		cb.call()


# --- Inventaire -------------------------------------------------------------
func _open_inventory() -> void:
	var f := _frame("Sac et équipement", Vector2(1200, 660))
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
	content.add_child(UiKit.label("PV %d   Mana %d   Puissance %d   Armure %d   Critique %d %%   Or %d   Fragments %d   Potions %d" % [
		s["hp"], s["mana"], s["power"], s["armor"], s["crit"], GameState.gold, GameState.fragments, GameState.potions], 20))
	var row := UiKit.hbox(16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(row)
	# Équipement
	var eq := UiKit.vbox(6)
	eq.custom_minimum_size = Vector2(330, 0)
	eq.add_child(UiKit.label("Équipé", 22, UiKit.GOLD))
	for slot in GameData.SLOTS:
		var it = GameState.equipment.get(slot)
		var txt: String = GameData.SLOT_NAMES[slot] + " : " + (ItemFactory.display_name(it) if it else "-")
		var b := UiKit.button(txt, func(): _select_maybe(it, content), 46)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		if it:
			b.add_theme_color_override("font_color", ItemFactory.rarity_color(it))
		eq.add_child(b)
	row.add_child(eq)
	# Sac
	var bag := UiKit.vbox(6)
	bag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag.add_child(UiKit.label("Sac (%d/%d)" % [GameState.inventory.size(), GameData.INVENTORY_SIZE], 22, UiKit.GOLD))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for it in GameState.inventory:
		var item: Dictionary = it
		var better := ""
		var cur = GameState.equipment.get(item["slot"])
		if cur == null or ItemFactory.score(item) > ItemFactory.score(cur):
			better = " ▲"
		var b := UiKit.button(ItemFactory.display_name(item) + better, func(): _select(item, content), 44)
		b.add_theme_color_override("font_color", ItemFactory.rarity_color(item))
		b.add_theme_font_size_override("font_size", 18)
		b.clip_text = true
		b.custom_minimum_size = Vector2(250, 44)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)
	bag.add_child(UiKit.scroll(grid, Vector2(0, 360)))
	row.add_child(bag)
	# Détails
	var det := UiKit.vbox(6)
	det.custom_minimum_size = Vector2(330, 0)
	row.add_child(det)
	if _selected.is_empty():
		det.add_child(UiKit.label("Touchez un objet\npour voir ses stats.\n\n▲ = meilleur que\nl'équipé (estimation)", 20, Color(0.8, 0.8, 0.8)))
		return
	var sel := _selected
	det.add_child(UiKit.label(ItemFactory.display_name(sel), 22, ItemFactory.rarity_color(sel)))
	det.add_child(UiKit.label(ItemFactory.describe(sel), 18))
	var equipped := GameState.equipment.values().has(sel)
	if not equipped:
		var cur = GameState.equipment.get(sel["slot"])
		if cur:
			det.add_child(UiKit.label("Équipé actuellement :", 16, Color(0.7, 0.7, 0.7)))
			det.add_child(UiKit.label(ItemFactory.describe(cur), 16, Color(0.7, 0.7, 0.7)))
		det.add_child(UiKit.button("Équiper", func():
			GameState.equip(sel)
			_selected = {}, 50))
		det.add_child(UiKit.button("Recycler (+%d frag.)" % (int(GameData.RARITIES[int(sel["rarity"])]["frag"]) * (1 + int(sel.get("upgrade", 0)))), func():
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
	var f := _frame("Talents", Vector2(1200, 660))
	var pc: Control = f[0]
	var content: VBoxContainer = f[1]
	var refresh := func(): _fill_talents(content)
	pc.set_meta("refresh", refresh)
	_open(pc)
	refresh.call()


func _fill_talents(content: VBoxContainer) -> void:
	UiKit.clear(content)
	var row := UiKit.hbox(20)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(row)
	var cdef := GameData.class_def(GameState.class_id)
	var cols := [
		["%s - %s" % [cdef["name"], cdef["spec"]], GameData.talents_for(GameState.class_id), false,
			GameState.class_points_total() - GameState.class_points_spent()],
		["Arbre commun", GameData.COMMON_TALENTS, true,
			GameState.common_points_total() - GameState.common_points_spent()],
	]
	for col in cols:
		var v := UiKit.vbox(6)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UiKit.label(col[0], 24, UiKit.GOLD))
		v.add_child(UiKit.label("Points disponibles : %d" % col[3], 20))
		for t in col[1]:
			var tal: Dictionary = t
			var common: bool = col[2]
			var r := int(GameState.talents.get(tal["id"], 0))
			var h := UiKit.hbox()
			var info := UiKit.label("%s  %d/%d\n%s" % [tal["name"], r, GameData.TALENT_MAX_RANK, tal["desc"]], 18)
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(info)
			var plus := UiKit.button("+", func(): GameState.rank_up(tal["id"], common), 50)
			plus.custom_minimum_size = Vector2(60, 50)
			plus.disabled = not GameState.can_rank_up(tal["id"], common)
			h.add_child(plus)
			v.add_child(h)
		row.add_child(v)
	var note := "Passif : " + String(cdef["passive_desc"])
	content.add_child(UiKit.label(note, 18, Color(0.85, 0.85, 1.0)))
	content.add_child(UiKit.label("1 point de classe par niveau, 1 point commun tous les %d niveaux." % GameData.COMMON_POINT_EVERY, 16, Color(0.7, 0.7, 0.7)))
	if in_town:
		content.add_child(UiKit.button("Réinitialiser les talents (%d or)" % GameState.reset_talents_cost(), func():
			if not GameState.reset_talents():
				Events.notify("Pas assez d'or", Color(1, 0.4, 0.4)), 48))


# --- Menu --------------------------------------------------------------------
func _open_menu() -> void:
	var f := _frame("Menu", Vector2(560, 520))
	var content: VBoxContainer = f[1]
	content.add_child(UiKit.button("Reprendre", close_panel))
	if not in_town:
		content.add_child(UiKit.button("Abandonner le donjon (garder le loot)", func():
			close_panel()
			go_town.emit()))
	content.add_child(UiKit.button("Sauvegarder", func():
		GameState.save_game()
		Events.notify("Partie sauvegardée", Color(0.6, 1, 0.6))))
	content.add_child(UiKit.button("Nouveau personnage (efface la sauvegarde)", func(): _confirm_new()))
	content.add_child(UiKit.label("PC : ZQSD/WASD, J attaque, 1-2-3 sorts, R ultime,\nEspace roulade, E potion, Tab sac", 16, Color(0.7, 0.7, 0.7)))
	_open(f[0])


func _confirm_new() -> void:
	var f := _frame("Effacer le personnage ?", Vector2(560, 300))
	var content: VBoxContainer = f[1]
	content.add_child(UiKit.label("Toute la progression sera perdue.", 22))
	content.add_child(UiKit.button("Oui, recommencer", func():
		close_panel()
		new_character.emit()))
	content.add_child(UiKit.button("Non", close_panel))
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


func _open_merchant() -> void:
	var f := _frame("Marchand", Vector2(1000, 640))
	var pc: Control = f[0]
	var content: VBoxContainer = f[1]
	var refresh := func():
		UiKit.clear(content)
		content.add_child(UiKit.label("Or : %d   Potions : %d/%d" % [GameState.gold, GameState.potions, GameData.POTION_MAX], 22))
		content.add_child(UiKit.button("Acheter une potion (%d or)" % GameData.POTION_PRICE, func():
			if not GameState.buy_potion():
				Events.notify("Impossible (or ou maximum)", Color(1, 0.4, 0.4))
			_refresh_panel()))
		content.add_child(UiKit.button("Vendre tous les objets communs", func():
			for it in GameState.inventory.duplicate():
				if int(it["rarity"]) == 0:
					GameState.sell(it)))
		var list := UiKit.vbox(6)
		for it in GameState.inventory:
			var item: Dictionary = it
			var b := UiKit.button("Vendre %s  (+%d or)" % [ItemFactory.display_name(item), ItemFactory.sell_price(item)], func(): GameState.sell(item), 44)
			b.add_theme_color_override("font_color", ItemFactory.rarity_color(item))
			b.add_theme_font_size_override("font_size", 18)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			list.add_child(b)
		content.add_child(UiKit.scroll(list, Vector2(0, 330)))
	pc.set_meta("refresh", refresh)
	_open(pc)
	refresh.call()


func _open_forge() -> void:
	var f := _frame("Forgeron", Vector2(1100, 640))
	var pc: Control = f[0]
	var content: VBoxContainer = f[1]
	var refresh := func():
		UiKit.clear(content)
		content.add_child(UiKit.label("Or : %d   Fragments : %d   (+%d %% de stats par amélioration, max +%d)" % [
			GameState.gold, GameState.fragments, int(GameData.UPGRADE_BONUS * 100), GameData.UPGRADE_MAX], 20))
		var h := UiKit.hbox()
		h.add_child(UiKit.button("Recycler les communs", func():
			var g := GameState.salvage_below(0)
			Events.notify("+%d fragments" % g, Color(0.7, 0.9, 1.0))))
		h.add_child(UiKit.button("Recycler communs + magiques", func():
			var g := GameState.salvage_below(1)
			Events.notify("+%d fragments" % g, Color(0.7, 0.9, 1.0))))
		content.add_child(h)
		content.add_child(UiKit.label("Améliorer l'équipement porté :", 20, UiKit.GOLD))
		var list := UiKit.vbox(6)
		for slot in GameData.SLOTS:
			var it = GameState.equipment.get(slot)
			if it == null:
				continue
			var item: Dictionary = it
			var cost := GameState.upgrade_cost(item)
			var txt := "%s  ->  +%d   (%d or, %d frag.)" % [ItemFactory.display_name(item), int(item["upgrade"]) + 1, cost["gold"], cost["fragments"]]
			if int(item["upgrade"]) >= GameData.UPGRADE_MAX:
				txt = ItemFactory.display_name(item) + "  (maximum)"
			var b := UiKit.button(txt, func():
				if GameState.upgrade(item):
					Events.notify("Amélioration réussie !", Color(0.6, 1, 0.6))
				else:
					Events.notify("Pas assez de ressources", Color(1, 0.4, 0.4)), 46)
			b.add_theme_color_override("font_color", ItemFactory.rarity_color(item))
			b.add_theme_font_size_override("font_size", 19)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			list.add_child(b)
		content.add_child(UiKit.scroll(list, Vector2(0, 340)))
		content.add_child(UiKit.label("Bientôt : gemmes, fabrication, relance d'affixes.", 16, Color(0.7, 0.7, 0.7)))
	pc.set_meta("refresh", refresh)
	_open(pc)
	refresh.call()


func _open_stash() -> void:
	var f := _frame("Coffre", Vector2(1150, 640))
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
			v.add_child(UiKit.label("%s (%d)" % [side[0], side[1].size()], 22, UiKit.GOLD))
			var list := UiKit.vbox(6)
			for it in side[1]:
				var item: Dictionary = it
				var to_stash: bool = side[2]
				var b := UiKit.button(("→ " if to_stash else "← ") + ItemFactory.display_name(item), func():
					if to_stash:
						GameState.to_stash(item)
					else:
						GameState.from_stash(item), 44)
				b.add_theme_color_override("font_color", ItemFactory.rarity_color(item))
				b.add_theme_font_size_override("font_size", 18)
				b.alignment = HORIZONTAL_ALIGNMENT_LEFT
				list.add_child(b)
			v.add_child(UiKit.scroll(list, Vector2(0, 420)))
			row.add_child(v)
	pc.set_meta("refresh", refresh)
	_open(pc)
	refresh.call()


func _open_portal() -> void:
	var f := _frame("Portail des donjons", Vector2(700, 560))
	var content: VBoxContainer = f[1]
	content.add_child(UiKit.label("Crypte du Roi squelette", 26))
	content.add_child(UiKit.label("Choisissez la difficulté. Battez le boss pour débloquer la suivante.", 18, Color(0.8, 0.8, 0.8)))
	for i in GameData.DIFFICULTIES.size():
		var d: Dictionary = GameData.DIFFICULTIES[i]
		var idx := i
		var b := UiKit.button("%s   (PV x%.1f, butin x%.1f)" % [d["name"], d["hp"], d["loot"]], func():
			close_panel()
			go_dungeon.emit(idx), 60)
		b.add_theme_color_override("font_color", d["color"])
		b.disabled = i > GameState.max_difficulty
		content.add_child(b)
	_open(f[0])


func show_death() -> void:
	var f := _frame("Vous êtes mort", Vector2(560, 300))
	var content: VBoxContainer = f[1]
	content.add_child(UiKit.label("Vous gardez l'or et les objets ramassés.", 22))
	content.add_child(UiKit.button("Retour en ville", func():
		close_panel()
		go_town.emit(), 60))
	var pc: Control = f[0]
	# Pas de bouton Fermer utile ici : on le masque.
	var head: Control = pc.get_child(0).get_child(0)
	head.get_child(1).visible = false
	_open(pc)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		if current_panel:
			close_panel()
		else:
			_open_inventory()
