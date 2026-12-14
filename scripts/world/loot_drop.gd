class_name LootDrop
extends Node3D
## Objet ou or au sol : ramassé automatiquement en marchant dessus.

var item: Dictionary = {}
var gold := 0
var _t := 0.0
var _beam: MeshInstance3D


static func drop_item(world: Node3D, pos: Vector3, p_item: Dictionary) -> LootDrop:
	var l := LootDrop.new()
	l.item = p_item
	l.position = pos + Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.2, 1.2))
	world.add_child(l)
	return l


static func drop_gold(world: Node3D, pos: Vector3, amount: int) -> LootDrop:
	var l := LootDrop.new()
	l.gold = amount
	l.position = pos + Vector3(randf_range(-1.0, 1.0), 0, randf_range(-1.0, 1.0))
	world.add_child(l)
	return l


func _ready() -> void:
	if gold > 0:
		var coin := ModelUtil.instance(GameData.DUNGEON_DIR + "coin_stack_small.glb")
		if coin:
			coin.scale = Vector3.ONE * 1.3
			add_child(coin)
		return
	var color := ItemFactory.rarity_color(item)
	var rarity: int = int(item["rarity"])
	# Faisceau de lumière vertical, plus haut selon la rareté.
	_beam = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = 0.18
	cm.height = 1.5 + rarity * 1.0
	cm.radial_segments = 8
	_beam.mesh = cm
	_beam.material_override = Fx.mat(color, true, 0.55)
	_beam.position = Vector3(0, cm.height * 0.5, 0)
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)
	var gem := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.35, 0.35, 0.35)
	gem.mesh = bm
	gem.material_override = Fx.mat(color)
	gem.position = Vector3(0, 0.35, 0)
	gem.rotation = Vector3(0.6, 0.0, 0.6)
	add_child(gem)
	if rarity >= 1:
		var lbl := Label3D.new()
		lbl.text = ItemFactory.display_name(item)
		lbl.modulate = color
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 36
		lbl.outline_size = 10
		lbl.pixel_size = 0.006
		lbl.position = Vector3(0, 0.9, 0)
		add_child(lbl)
	if rarity >= 3:
		Events.notify("%s : %s" % [GameData.RARITIES[rarity]["name"], item["name"]], color)


func _process(delta: float) -> void:
	_t += delta
	if _beam:
		_beam.rotation.y += delta * 2.0
	if _t < 0.4:
		return
	for p in get_tree().get_nodes_in_group("player"):
		if p is Player and p.alive and Combat.flat_dist(p.global_position, global_position) < 1.7:
			_pickup()
			return


func _pickup() -> void:
	if gold > 0:
		var mult: float = 1.0 + GameState.compute_stats()["gold_find"] / 100.0
		var amount := int(round(gold * mult))
		GameState.add_gold(amount)
		Fx.text(global_position, "+%d or" % amount, Color(1, 0.85, 0.2))
		queue_free()
		return
	if GameState.add_item(item):
		Fx.text(global_position, item["name"], ItemFactory.rarity_color(item))
		queue_free()
	else:
		_t = -2.0   # inventaire plein : on réessaie plus tard
