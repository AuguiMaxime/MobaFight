extends Node3D
## Planche de contrôle des animations : une ligne par animation, une colonne par instant.
## xvfb-run godot --path . --rendering-driver opengl3 res://tests/anim_sheet.tscn -- model=heroes/Barbarian \
##   weapons=2H_Axe clips=warrior/atk1,warrior/atk2 frames=10 yaw=-50 out=user://sheet.png

const CW := 3.0
const CH := 2.7


func _ready() -> void:
	var o := {"model": "heroes/Barbarian", "weapons": "2H_Axe", "clips": "Idle", "frames": "10", "yaw": "-50", "from": "0", "to": "99",
		"pitch": "18", "out": "user://sheet.png", "right": "", "left": "", "px": "150"}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			o[kv[0]] = kv[1]
	var clips: PackedStringArray = String(o["clips"]).split(",")
	var n := int(o["frames"])
	var px := int(o["px"])
	var size := Vector2i(n * px, int(clips.size() * px * CH / CW))
	var vp := SubViewport.new()
	vp.size = size
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.32, 0.34, 0.38)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.75)
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = clips.size() * CH
	cam.position = Vector3(0, 0, 60)
	cam.far = 200.0
	vp.add_child(cam)
	var view := Basis.from_euler(Vector3(deg_to_rad(float(o["pitch"])), 0, 0)) * Basis.from_euler(Vector3(0, deg_to_rad(float(o["yaw"])), 0))
	for r in clips.size():
		for c in n:
			var m := ModelUtil.instance("res://assets/kaykit/%s.glb" % o["model"])
			ModelUtil.show_only_weapons(m, String(o["weapons"]).split(","))
			if o["right"] != "":
				ModelUtil.attach(m, ModelUtil.RIGHT_HAND, GameData.SKELETON_DIR + String(o["right"]))
			if o["left"] != "":
				ModelUtil.attach(m, ModelUtil.LEFT_HAND, GameData.SKELETON_DIR + String(o["left"]))
			var pivot := Node3D.new()
			pivot.basis = view
			pivot.position = Vector3((c - (n - 1) * 0.5) * CW, ((clips.size() - 1) * 0.5 - r) * CH - 1.0, 0)
			vp.add_child(pivot)
			pivot.add_child(m)
			var floor_mi := Fx.disc(0.9, Color(0, 0, 0), 0.25)
			pivot.add_child(floor_mi)
			var ap := ModelUtil.find_anim_player(m)
			if clips[r].contains("/"):
				ModelUtil.add_anim_set(ap, clips[r].get_slice("/", 0))
			if not ap.has_animation(clips[r]):
				push_error("animation absente : " + clips[r])
				continue
			ap.play(clips[r])
			var t1 := minf(ap.get_animation(clips[r]).length - 0.001, float(o["to"]))
			ap.seek(lerpf(float(o["from"]), t1, c / maxf(n - 1, 1)), true)
			ap.pause()
			var l := Label3D.new()
			l.text = "%s %.2f" % [clips[r] if c == 0 else "", ap.current_animation_position]
			l.font_size = 40
			l.pixel_size = 0.005
			l.no_depth_test = true
			l.position = pivot.position + Vector3(0.6 if c == 0 else 0.0, -0.25, 8)
			vp.add_child(l)
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(o["out"])
	print("planche : ", ProjectSettings.globalize_path(o["out"]))
	get_tree().quit()
