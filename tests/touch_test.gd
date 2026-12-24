extends Node
## Vérifie les contrôles tactiles : joystick, tap sur un sort, glisser-viser, annulation.

var main: Node


func _ready() -> void:
	Campaign.auto_skip = true
	GameState.delete_character()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(5)
	main.class_select.chosen.emit("mage")
	await _frames(20)
	var p: Player = main.player
	var hud: Hud = main.hud
	var start := p.global_position
	# Joystick : appui à gauche puis glisser vers la droite.
	_touch(0, Vector2(200, 500), true)
	await _frames(2)
	_drag(0, Vector2(290, 500))
	await _frames(3)
	print("joy idx ", hud._joy_index, " move ", p.input_move, " vp ", get_viewport().get_visible_rect().size, " meta ", p.get_meta("touch_move", false))
	await _frames(40)
	_touch(0, Vector2(290, 500), false)
	print("déplacement x: ", snappedf(p.global_position.x - start.x, 0.1))
	assert(p.global_position.x - start.x > 1.0)
	# Tap sur le sort 1 (auto-visée)
	var b1: ActionButton = hud.buttons["s1"]
	_touch(1, b1.center_global(), true)
	await _frames(2)
	_touch(1, b1.center_global(), false)
	await _frames(30)
	print("recharge sort 1: ", p.cooldowns.get(p.slots[1], 0.0))
	assert(p.cooldowns.get(p.slots[1], 0.0) > 0.0)
	# Glisser-viser le sort 2 puis relâcher
	var b2: ActionButton = hud.buttons["s2"]
	_touch(2, b2.center_global(), true)
	await _frames(2)
	_drag(2, b2.center_global() + Vector2(-100, -60))
	await _frames(5)
	print("indicateur visible: ", p.aim_indicator.visible)
	assert(p.aim_indicator.visible)
	_touch(2, b2.center_global() + Vector2(-100, -60), false)
	await _frames(30)
	print("recharge sort 2: ", p.cooldowns.get(p.slots[2], 0.0))
	assert(p.cooldowns.get(p.slots[2], 0.0) > 0.0)
	# Glisser vers la zone Annuler : pas de lancement
	var b3: ActionButton = hud.buttons["s3"]
	_touch(3, b3.center_global(), true)
	await _frames(2)
	_drag(3, hud.cancel_zone.center_global())
	await _frames(3)
	_touch(3, hud.cancel_zone.center_global(), false)
	await _frames(20)
	print("sort 3 annulé: ", p.cooldowns.get(p.slots[3], 0.0) == 0.0)
	assert(p.cooldowns.get(p.slots[3], 0.0) == 0.0)
	print("TOUCH TEST OK")
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _touch(idx: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = pos
	e.pressed = pressed
	get_viewport().push_input(e, true)


func _drag(idx: int, pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = idx
	e.position = pos
	get_viewport().push_input(e, true)
