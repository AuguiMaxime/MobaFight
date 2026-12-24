extends Node
## Bus de signaux global + configuration des touches (PC) pour les tests.

signal player_stats_changed
signal inventory_changed
signal xp_changed
signal level_up(level: int)
signal toast(text: String, color: Color)
signal boss_health(current: float, maximum: float, boss_name: String)
signal boss_defeated
signal player_died
signal dungeon_exit_reached
signal gold_changed
signal screen_flash(color: Color)
signal enemy_killed(enemy: Enemy)
signal camp_cleared(zone_id: String)
signal quest_completed(quest_name: String)


func _ready() -> void:
	_setup_input()


func _add_key(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _setup_input() -> void:
	# Touches physiques : WASD sur QWERTY = ZQSD sur AZERTY.
	_add_key("move_up", [KEY_W, KEY_UP])
	_add_key("move_down", [KEY_S, KEY_DOWN])
	_add_key("move_left", [KEY_A, KEY_LEFT])
	_add_key("move_right", [KEY_D, KEY_RIGHT])
	_add_key("attack", [KEY_J, KEY_ENTER])
	_add_key("skill_1", [KEY_1, KEY_U])
	_add_key("skill_2", [KEY_2, KEY_I])
	_add_key("skill_3", [KEY_3, KEY_O])
	_add_key("ultimate", [KEY_R, KEY_4])
	_add_key("dash", [KEY_SPACE])
	_add_key("potion", [KEY_E, KEY_5])
	_add_key("inventory", [KEY_TAB, KEY_C])
	_add_key("mount", [KEY_F, KEY_6])
	_add_key("interact", [KEY_G, KEY_7])
	_add_key("journal", [KEY_L])
	_add_key("map", [KEY_M])


func notify(text: String, color: Color = Color.WHITE) -> void:
	toast.emit(text, color)
