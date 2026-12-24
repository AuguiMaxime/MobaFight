class_name ClassSelect
extends CanvasLayer
## Écran titre + choix de classe : aperçu 3D du héros sur un autel enflammé.

signal chosen(class_id: String)

var root: Control
var selected := ""
var tabs := {}                # class_id -> Button
var viewport: SubViewport
var stage: Node3D
var hero_pivot: Node3D
var hero: Node3D
var hero_anim: AnimationPlayer
var info_box: VBoxContainer
var accent_light: OmniLight3D
var _rot := 0.0


func _ready() -> void:
	layer = 20
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiKit.theme()
	add_child(root)
	_build_background()
	_build_stage()
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	root.add_child(margin)
	var v := UiKit.vbox(6)
	margin.add_child(v)
	var title := UiKit.title("MOBAFIGHT", 64, UiKit.FLAME)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_constant_override("shadow_outline_size", 22)
	title.add_theme_color_override("font_shadow_color", Color(1.0, 0.3, 0.0, 0.65))
	v.add_child(title)
	var sub := UiKit.label("Choisissez votre héros", 22, UiKit.PARCHMENT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var row := UiKit.hbox(16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(row)
	# Colonne des classes
	var list := UiKit.vbox(8)
	list.custom_minimum_size = Vector2(270, 0)
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	for cid in GameData.CLASS_ORDER:
		var id: String = cid
		var c: Dictionary = GameData.CLASSES[cid]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(260, 66)
		b.pressed.connect(func(): _select(id))
		var h := UiKit.hbox(10)
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 12
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var col: Color = GameData.SKILLS[c["ultimate"]].get("color", UiKit.EMBER)
		var ic := _icon(Icons.for_skill(c["ultimate"]), col.lightened(0.3), 40)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
		var tv := UiKit.vbox(0)
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var n := UiKit.title(String(c["name"]).to_upper(), 20, UiKit.GOLD)
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(n)
		var s := UiKit.label(c["spec"], 15, UiKit.ASH)
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(s)
		h.add_child(tv)
		b.add_child(h)
		list.add_child(b)
		tabs[id] = b
	row.add_child(list)
	# Espace central : l'aperçu 3D est dessiné derrière.
	var center := Control.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(center)
	# Panneau d'info
	var info := PanelContainer.new()
	info.custom_minimum_size = Vector2(400, 0)
	info_box = UiKit.vbox(8)
	info.add_child(info_box)
	row.add_child(info)
	var credit := UiKit.label("Modèles KayKit (Kay Lousberg, CC0) · Polices Cinzel & Alegreya Sans (OFL)", 13, Color(0.6, 0.5, 0.42))
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(credit)
	_select(GameData.CLASS_ORDER[0])
	root.modulate.a = 0.0
	root.create_tween().tween_property(root, "modulate:a", 1.0, 0.5)


func _icon(kind: String, color: Color, s: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(s, s)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func(): Icons.draw(c, kind, Vector2(s, s) * 0.5, s * 0.5, color))
	return c


func _build_background() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float t = 0.0;
void fragment() {
	vec2 uv = UV;
	float d = distance(uv, vec2(0.5, 0.78));
	vec3 top = vec3(0.035, 0.02, 0.018);
	vec3 glow = vec3(0.55, 0.16, 0.03);
	float g = smoothstep(0.75, 0.0, d) * (0.85 + 0.15 * sin(TIME * 1.7));
	vec3 col = mix(top, glow, g * 0.75);
	col += vec3(0.25, 0.06, 0.0) * smoothstep(0.55, 1.0, uv.y) * 0.6;
	float vig = smoothstep(1.05, 0.35, distance(uv, vec2(0.5)));
	COLOR = vec4(col * vig, 1.0);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	bg.material = m
	root.add_child(bg)
	# Vue 3D
	var svc := SubViewportContainer.new()
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport = SubViewport.new()
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_2X
	svc.add_child(viewport)
	root.add_child(svc)
	# Braises qui montent
	var e := CPUParticles2D.new()
	e.amount = 70
	e.lifetime = 5.0
	e.preprocess = 5.0
	e.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	e.emission_rect_extents = Vector2(700, 10)
	e.position = Vector2(640, 740)
	e.direction = Vector2(0, -1)
	e.spread = 25.0
	e.gravity = Vector2(0, -15)
	e.initial_velocity_min = 40.0
	e.initial_velocity_max = 110.0
	e.scale_amount_min = 1.5
	e.scale_amount_max = 4.0
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 0.7, 0.3, 0.0))
	grad.add_point(0.15, Color(1, 0.6, 0.2, 1.0))
	grad.set_color(grad.get_point_count() - 1, Color(1, 0.25, 0.05, 0.0))
	e.color_ramp = grad
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	e.material = mat
	root.add_child(e)
	root.resized.connect(func():
		e.position = Vector2(root.size.x * 0.5, root.size.y + 20)
		e.emission_rect_extents = Vector2(root.size.x * 0.55, 10))


func _build_stage() -> void:
	stage = Node3D.new()
	viewport.add_child(stage)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.55, 0.5)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	stage.add_child(we)
	var cam := Camera3D.new()
	cam.position = Vector3(0.55, 1.9, 10.0)
	cam.fov = 30.0
	stage.add_child(cam)
	cam.look_at(Vector3(0.55, 1.0, 0))
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 30, 0)
	key.light_energy = 0.9
	key.light_color = Color(1.0, 0.85, 0.7)
	stage.add_child(key)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-1.5, 2.2, -1.8)
	rim.light_color = Color(1.0, 0.45, 0.1)
	rim.light_energy = 3.0
	rim.omni_range = 6.0
	stage.add_child(rim)
	accent_light = OmniLight3D.new()
	accent_light.position = Vector3(1.6, 0.6, 1.2)
	accent_light.light_energy = 2.0
	accent_light.omni_range = 5.0
	stage.add_child(accent_light)
	# Autel en pierre
	var plat := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.35
	cyl.bottom_radius = 1.5
	cyl.height = 0.3
	plat.mesh = cyl
	plat.position.y = -0.15
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.22, 0.17, 0.14)
	pm.roughness = 0.9
	plat.material_override = pm
	stage.add_child(plat)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.3
	tm.outer_radius = 1.38
	ring.mesh = tm
	ring.position.y = 0.01
	ring.material_override = Fx.mat(Color(1.0, 0.5, 0.12))
	stage.add_child(ring)
	# Braseros de chaque côté
	for x in [-1.75, 1.75]:
		Props.brazier(stage, Vector3(x, 0, -1.4), 0.6)
	var floor_fire := Node3D.new()
	stage.add_child(floor_fire)
	Fx.fire_emitter(floor_fire, Color(0.9, 0.35, 0.08), 16, 0.18, 0.6, 1.3)
	hero_pivot = Node3D.new()
	stage.add_child(hero_pivot)


func _select(cid: String) -> void:
	if cid == selected:
		return
	selected = cid
	var c: Dictionary = GameData.CLASSES[cid]
	var w: Dictionary = GameData.WEAPONS[c["weapon"]]
	var col: Color = GameData.SKILLS[c["ultimate"]].get("color", UiKit.EMBER)
	for k in tabs:
		var b: Button = tabs[k]
		if k == cid:
			b.add_theme_stylebox_override("normal", UiKit.tex_box("res://assets/ui/button_fire.png", 18, 12))
			b.add_theme_stylebox_override("hover", UiKit.tex_box("res://assets/ui/button_fire.png", 18, 12))
		else:
			b.remove_theme_stylebox_override("normal")
			b.remove_theme_stylebox_override("hover")
	# Héros
	if hero:
		hero.queue_free()
	hero = ModelUtil.instance(GameData.HERO_DIR + c["model"])
	hero_anim = null
	if hero:
		ModelUtil.show_only_weapons(hero, w["nodes"])
		ModelUtil.tint(hero, c["tint"])
		hero.scale = Vector3.ONE * 1.05
		hero_pivot.add_child(hero)
		hero_anim = ModelUtil.find_anim_player(hero)
		if hero_anim:
			var idle: String = w.get("idle", "Idle")
			if ModelUtil.add_anim_set(hero_anim, cid):
				idle = cid + "/idle"
				hero_anim.play(cid + "/ready", 0.1)
			else:
				for a in ["Cheer", "Spellcast_Raise", "Idle"]:
					if hero_anim.has_animation(a):
						hero_anim.play(a, 0.1)
						break
			if hero_anim.has_animation(idle):
				hero_anim.queue(idle)
		hero.scale = Vector3.ONE * 0.6
		hero.create_tween().tween_property(hero, "scale", Vector3.ONE * 1.05, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_rot = 0.0
	accent_light.light_color = col.lightened(0.2)
	var burst := Fx.particles(Vector3(0, 0.3, 0), {"amount": 40, "life": 0.8, "speed": 3.5, "speed_min": 1.2,
		"tex": "spark", "color": col.lightened(0.3), "size": 0.18, "dir": Vector3.UP, "spread": 70.0, "gravity": Vector3(0, -3, 0),
		"radius": 0.6, "attach": true})
	if burst:
		burst.position = Vector3(0, 0.3, 0)
		stage.add_child(burst)
	# Infos
	UiKit.clear(info_box)
	var name := UiKit.title(String(c["name"]).to_upper(), 40, UiKit.GOLD)
	info_box.add_child(name)
	info_box.add_child(UiKit.label("%s  ·  %s" % [c["spec"], w["name"]], 19, col.lightened(0.45)))
	var d := UiKit.label(c["desc"], 17)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_box.add_child(d)
	var skills_row := UiKit.hbox(6)
	for sid in [w["attack"]] + w["skills"] + [c["ultimate"]]:
		var sdef: Dictionary = GameData.SKILLS[sid]
		var sc: Color = sdef.get("color", Color(0.9, 0.7, 0.4))
		var slot := Panel.new()
		slot.custom_minimum_size = Vector2(56, 56)
		slot.add_theme_stylebox_override("panel", UiKit.glow_box(Color(0.08, 0.04, 0.02), sc.darkened(0.1), Color(sc.r, sc.g, sc.b, 0.25), 28))
		var ic := _icon(Icons.for_skill(sid), Color(1, 0.95, 0.85), 34)
		ic.position = Vector2(11, 11)
		slot.add_child(ic)
		slot.tooltip_text = sdef.get("name", sid)
		skills_row.add_child(slot)
	info_box.add_child(skills_row)
	var sk := UiKit.label("Ultime : " + String(GameData.SKILLS[c["ultimate"]]["name"]), 17, UiKit.FLAME)
	info_box.add_child(sk)
	var p := UiKit.label("Passif : " + String(c["passive_desc"]), 16, UiKit.ASH)
	p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_box.add_child(p)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_box.add_child(sp)
	var id := cid
	info_box.add_child(UiKit.button("JOUER", func(): chosen.emit(id), 68, true))


func _process(delta: float) -> void:
	_rot += delta
	if hero_pivot:
		hero_pivot.rotation.y = sin(_rot * 0.5) * 0.45
