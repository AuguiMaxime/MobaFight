class_name Npc
extends Node3D
## Personnage de l'histoire : modèle, nom, symbole de quête, regarde le joueur quand il approche.

const TALK_RANGE := 2.8

var id := ""
var zone := ""
var look_at_pos := Vector3.INF     # direction du regard au repos
var _marker: Label3D
var _anim: AnimationPlayer
var _model: Node3D
var _t := 0.0


## Modèle d'un personnage (aussi utilisé pour les portraits de dialogue). null = pas de corps (voix, narrateur).
static func build_model(speaker: String) -> Node3D:
	if speaker == "hero":
		if GameState.class_id == "":
			return null
		var cdef := GameData.class_def(GameState.class_id)
		var hero := ModelUtil.instance(GameData.HERO_DIR + cdef["model"])
		ModelUtil.show_only_weapons(hero, GameData.weapon_def(GameState.class_id)["nodes"])
		ModelUtil.tint(hero, cdef["tint"])
		return hero
	var d: Dictionary = Story.SPEAKERS.get(speaker, {})
	var m: Node3D = null
	if d.has("skeleton"):
		m = ModelUtil.instance(GameData.SKELETON_DIR + d["skeleton"])
	elif d.has("model"):
		m = ModelUtil.instance(GameData.HERO_DIR + d["model"])
		ModelUtil.show_only_weapons(m, d.get("nodes", []))
		hide_parts(m, d.get("hide", []))
	if m:
		ModelUtil.tint(m, d.get("tint", Color.WHITE))
	return m


static func hide_parts(m: Node, parts: Array) -> void:
	for p in parts:
		var n := m.find_child(p, true, false)
		if n is Node3D:
			(n as Node3D).visible = false


func _ready() -> void:
	UiKit.fonts()
	var d: Dictionary = Story.SPEAKERS[id]
	_model = build_model(id)
	if _model:
		add_child(_model)
		_anim = ModelUtil.find_anim_player(_model)
		if _anim:
			_anim.play("Idle")
			_anim.seek(randf() * 1.5)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.45
	cyl.height = 1.8
	cs.shape = cyl
	cs.position.y = 0.9
	body.add_child(cs)
	add_child(body)
	_label(String(d["name"]), 42, d["color"], 2.95)
	if d.has("title"):
		_label(String(d["title"]), 26, Color(0.92, 0.88, 0.8), 2.4)
	_marker = _label("", 110, UiKit.GOLD, 3.75)
	if look_at_pos != Vector3.INF:
		_face(look_at_pos, 1.0)
	refresh()


func _label(text: String, size: int, color: Color, y: float) -> Label3D:
	var l := Label3D.new()
	l.font = UiKit.title_bold
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = size
	l.outline_size = 12
	l.pixel_size = 0.008
	l.modulate = color
	l.position.y = y
	add_child(l)
	return l


func refresh() -> void:
	var m := Campaign.npc_marker(id, zone)
	_marker.text = "!" if m == "+" else m
	_marker.modulate = Color(0.5, 0.8, 1.0) if m == "+" else UiKit.GOLD
	_marker.visible = m != ""


func _face(p: Vector3, weight: float) -> void:
	var to := p - global_position
	if Vector2(to.x, to.z).length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), weight)


func _process(delta: float) -> void:
	_t += delta
	_marker.position.y = 3.5 + sin(_t * 3.0) * 0.12
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var pp: Vector3 = players[0].global_position
	if Combat.flat_dist(pp, global_position) < 5.0:
		_face(pp, clampf(delta * 6.0, 0.0, 1.0))
	elif look_at_pos != Vector3.INF:
		_face(look_at_pos, clampf(delta * 3.0, 0.0, 1.0))
