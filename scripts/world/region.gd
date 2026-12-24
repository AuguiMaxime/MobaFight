class_name Region
extends Node3D
## Zone du monde ouvert (façon Albion) : routes, forêts, camps d'ennemis qui réapparaissent,
## coffres, entrée de donjon et sorties vers les zones voisines. Disposition fixe par zone (graine).

signal station_entered(kind: String)
signal travel_requested(zone_id: String)
signal hud_banner(text: String)
signal rift_entered(pos: Vector3)

const HALF := 70.0              # la zone fait 140 m de côté
const ROAD_WIDTH := 3.6
const CAMP_RESPAWN := 75.0      # secondes avant le retour d'un camp vidé
const CAMP_RESPAWN_DIST := 28.0 # ne réapparaît pas sous les yeux du joueur
const ACTIVE_DIST := 42.0       # au-delà, les ennemis dorment (perf mobile)
const LEASH := 20.0

var zone_id := ""
var zdef: Dictionary
var arrive_from := ""
var player_start := Vector3.ZERO
var gates := {}                 # dir -> {pos, zone, trigger}
var dungeon_pos := Vector3.INF
var roads: Array = []           # [[Vector3, Vector3], ...] segments
var camps: Array = []           # {pos, level, enemies, respawn, cleared}
var chests: Array = []          # {pos, opened}
var outpost_pos := Vector3.INF
var teleport_pos := Vector3.INF
var steward_pos := Vector3.INF
var nodes: Array = []           # ressources : {pos, kind, ready, respawn, node, progress}
var boss_pos := Vector3.INF
var boss: Boss
var _boss_respawn := 0.0
var _gather_ring: MeshInstance3D
var quest_spots: Array = []       # points réservés aux quêtes (0-5 principales, 6-9 secondaires)
var quest_arena := Vector3.INF    # clairière des boss et des donjons de l'histoire
var arrive_pos := Vector3.INF     # retour d'une faille instable
# Événements limités et failles (portails de donjon temporaires)
var event: Dictionary = {}        # {type, pos, time, started, wave, enemies, nodes}
var rift: Dictionary = {}         # {pos, time, label}
var _event_t := 40.0
var _rift_t := 75.0
const EVENT_LIFETIME := 150.0
const HORDE_WAVES := 3
const RIFT_LIFETIME := 150.0
static var safe_zones: Array = []   # [[centre, rayon]] : les ennemis n'y attaquent pas
const SAFE_RADIUS := 12.0
const GATHER_TIME := 1.1
var _rng := RandomNumberGenerator.new()
var _body: StaticBody3D
var _pois: Array = []           # [pos, rayon] zones réservées
var _inside := {}
var _sleep_t := 0.0
var _gate_armed := false        # évite de repartir aussitôt arrivé


func _init(p_zone := "bois_cendres", p_from := "") -> void:
	zone_id = p_zone
	arrive_from = p_from
	zdef = GameData.zone_def(zone_id)


static func is_safe(p: Vector3) -> bool:
	for s in safe_zones:
		if Combat.flat_dist(p, s[0]) < float(s[1]):
			return true
	return false


func _exit_tree() -> void:
	safe_zones.clear()


func _ready() -> void:
	safe_zones.clear()
	UiKit.fonts()
	_rng.seed = int(zdef.get("seed", 1))
	_build_ground()
	_layout_pois()
	_build_roads()
	_build_border()
	_build_gates()
	_build_dungeon_entrance()
	_build_camps()
	_build_chests()
	_build_outpost()
	_build_resources()
	_build_boss_arena()
	_build_forest()
	_pick_start()
	get_tree().create_timer(1.0, false).timeout.connect(func(): _gate_armed = true)


# ------------------------------------------------------------------ Sol
func _build_ground() -> void:
	var ground := StaticBody3D.new()
	ground.collision_layer = 1
	var gcs := CollisionShape3D.new()
	var gbox := BoxShape3D.new()
	gbox.size = Vector3(HALF * 2.0 + 80.0, 1, HALF * 2.0 + 80.0)
	gcs.shape = gbox
	gcs.position = Vector3(0, -0.5, 0)
	ground.add_child(gcs)
	add_child(ground)
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	add_child(_body)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(HALF * 2.0 + 80.0, HALF * 2.0 + 80.0)
	mi.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = _ground_shader()
	var cols: Array = zdef.get("ground", [Color(0.4, 0.3, 0.15), Color(0.5, 0.35, 0.15), Color(0.3, 0.22, 0.14)])
	sm.set_shader_parameter("col_a", cols[0])
	sm.set_shader_parameter("col_b", cols[1])
	sm.set_shader_parameter("col_c", cols[2])
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


static var _gshader: Shader
static var _fshader: Shader

static func _foliage_shader() -> Shader:
	if _fshader:
		return _fshader
	_fshader = Shader.new()
	_fshader.code = """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec4 leaf : source_color;
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float green = clamp((c.g - max(c.r, c.b)) * 5.0, 0.0, 1.0);
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	vec3 autumn = leaf.rgb * (0.45 + lum * 1.2);
	ALBEDO = mix(c, autumn, green);
	ROUGHNESS = 1.0;
}
"""
	return _fshader

static func _ground_shader() -> Shader:
	if _gshader:
		return _gshader
	_gshader = Shader.new()
	_gshader.code = """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform vec4 col_a : source_color;
uniform vec4 col_b : source_color;
uniform vec4 col_c : source_color;
varying vec3 wp;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float big = n(wp.xz * 0.045) * 0.65 + n(wp.xz * 0.11) * 0.35;
	float small = n(wp.xz * 0.9) * 0.5 + n(wp.xz * 2.3) * 0.5;
	vec3 c = mix(col_a.rgb, col_b.rgb, smoothstep(0.35, 0.75, big));
	c = mix(c, col_c.rgb, smoothstep(0.55, 0.85, n(wp.xz * 0.07 + 13.0)) * 0.7);
	c *= 0.85 + small * 0.3;
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
"""
	return _gshader


# ------------------------------------------------------------------ Points d'intérêt
func _gate_pos(dir: String) -> Vector3:
	var e := HALF - 4.0
	match dir:
		"north":
			return Vector3(0, 0, -e)
		"south":
			return Vector3(0, 0, e)
		"east":
			return Vector3(e, 0, 0)
		_:
			return Vector3(-e, 0, 0)


func _free_spot(min_gap: float, margin := 12.0) -> Vector3:
	for attempt in 200:
		var p := Vector3(_rng.randf_range(-HALF + margin, HALF - margin), 0, _rng.randf_range(-HALF + margin, HALF - margin))
		var ok := true
		for poi in _pois:
			if Combat.flat_dist(p, poi[0]) < min_gap + float(poi[1]):
				ok = false
				break
		if ok:
			return p
	return Vector3(_rng.randf_range(-30, 30), 0, _rng.randf_range(-30, 30))


func _layout_pois() -> void:
	var links: Dictionary = zdef["links"]
	for dir in links:
		var p := _gate_pos(dir)
		gates[dir] = {"pos": p, "zone": links[dir]}
		_pois.append([p, 10.0])
	if zdef.has("outpost"):
		# L'avant-poste est au carrefour des routes.
		outpost_pos = Vector3(_rng.randf_range(-8, 8), 0, _rng.randf_range(-8, 8))
		_pois.append([outpost_pos, 14.0])
		safe_zones.append([outpost_pos, SAFE_RADIUS])
	else:
		_pois.append([Vector3.ZERO, 6.0])
	if zdef.has("world_boss"):
		boss_pos = _free_spot(22.0, 18.0)
		_pois.append([boss_pos, 12.0])
	if zdef.has("dungeon"):
		# Entrée de donjon : loin des sorties, pour donner envie d'explorer.
		dungeon_pos = _free_spot(26.0, 16.0)
		_pois.append([dungeon_pos, 8.0])
	for i in int(zdef.get("camps", 6)):
		var p := _free_spot(16.0, 10.0)
		_pois.append([p, 7.0])
		camps.append({"pos": p, "enemies": [], "respawn": 0.0, "cleared": false})
	for i in int(zdef.get("chests", 3)):
		var p := _free_spot(10.0, 8.0)
		_pois.append([p, 2.0])
		chests.append({"pos": p, "opened": false})
	var res: Dictionary = zdef.get("resources", {})
	for k in res:
		for i in int(res[k]):
			var p := _free_spot(5.0, 8.0)
			_pois.append([p, 2.5])
			nodes.append({"pos": p, "kind": k, "ready": true, "respawn": 0.0, "progress": 0.0})
	_layout_quests()


## Lieux des quêtes : un tirage à part, pour ne pas déplacer le reste de la zone.
func _layout_quests() -> void:
	var saved := _rng
	_rng = RandomNumberGenerator.new()
	_rng.seed = int(zdef.get("seed", 1)) + 77
	quest_arena = _best_spot(20.0, 10.0)
	_pois.append([quest_arena, 11.0])
	for i in 10:
		var p := _best_spot(9.0, 3.5)
		_pois.append([p, 3.5])
		quest_spots.append(p)
	_rng = saved


## Endroit le plus dégagé parmi un échantillon (contrairement à _free_spot, ne renonce jamais).
func _best_spot(margin: float, radius: float) -> Vector3:
	var best := Vector3.ZERO
	var best_gap := -INF
	for attempt in 120:
		var p := Vector3(_rng.randf_range(-HALF + margin, HALF - margin), 0, _rng.randf_range(-HALF + margin, HALF - margin))
		var gap := INF
		for poi in _pois:
			gap = minf(gap, Combat.flat_dist(p, poi[0]) - float(poi[1]) - radius)
		if gap > best_gap:
			best_gap = gap
			best = p
		if gap > 6.0:
			break
	return best


# ------------------------------------------------------------------ Routes
func _build_roads() -> void:
	var hub := outpost_pos if outpost_pos != Vector3.INF else Vector3(_rng.randf_range(-6, 6), 0, _rng.randf_range(-6, 6))
	for dir in gates:
		_road(hub, gates[dir]["pos"] * 1.08)
	if dungeon_pos != Vector3.INF:
		_road(hub, dungeon_pos)
	if boss_pos != Vector3.INF:
		_road(_nearest_road_point(boss_pos), boss_pos, ROAD_WIDTH * 0.7)
	_road(_nearest_road_point(quest_arena), quest_arena, ROAD_WIDTH * 0.7)
	# Sentiers secondaires vers la moitié des camps.
	for i in camps.size():
		if i % 2 == 0:
			_road(hub if i % 4 == 0 else _nearest_road_point(camps[i]["pos"]), camps[i]["pos"], ROAD_WIDTH * 0.6)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(zdef.get("ground", [Color(0.4, 0.3, 0.2)])[2]).lerp(Color(0.62, 0.5, 0.36), 0.55)
	mat.roughness = 1.0
	for s in roads:
		var a: Vector3 = s[0]
		var b: Vector3 = s[1]
		var w: float = s[2]
		var seg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w, 0.04, a.distance_to(b) + w * 0.3)
		seg.mesh = bm
		seg.material_override = mat
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		seg.position = (a + b) * 0.5 + Vector3(0, 0.02, 0)
		seg.rotation.y = atan2(b.x - a.x, b.z - a.z)
		add_child(seg)
		var j := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = w * 0.5
		cm.bottom_radius = w * 0.5
		cm.height = 0.04
		cm.radial_segments = 12
		j.mesh = cm
		j.material_override = mat
		j.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		j.position = b + Vector3(0, 0.021, 0)
		add_child(j)


func _road(a: Vector3, b: Vector3, width := ROAD_WIDTH) -> void:
	# Route sinueuse : quelques points intermédiaires décalés.
	var pts := [a]
	var steps := maxi(2, int(a.distance_to(b) / 12.0))
	var side := Vector3(-(b.z - a.z), 0, b.x - a.x).normalized()
	for i in range(1, steps):
		var t := float(i) / steps
		pts.append(a.lerp(b, t) + side * _rng.randf_range(-4.0, 4.0))
	pts.append(b)
	for i in pts.size() - 1:
		roads.append([pts[i], pts[i + 1], width])


func _nearest_road_point(p: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var bd := INF
	for s in roads:
		var q := Geometry3D.get_closest_point_to_segment(p, s[0], s[1])
		var d := q.distance_to(p)
		if d < bd:
			bd = d
			best = q
	return best


func road_dist(p: Vector3) -> float:
	var bd := INF
	for s in roads:
		var q := Geometry3D.get_closest_point_to_segment(Vector3(p.x, 0, p.z), s[0], s[1])
		bd = minf(bd, q.distance_to(Vector3(p.x, 0, p.z)) - float(s[2]) * 0.5)
	return bd


# ------------------------------------------------------------------ Bordure : montagnes + murs invisibles
func _build_border() -> void:
	var mountains := ["mountain_A_grass_trees.gltf", "mountain_B_grass_trees.gltf", "mountain_C_grass_trees.gltf",
		"mountain_A_grass.gltf", "mountain_B.gltf", "hills_A_trees.gltf", "hills_B_trees.gltf"]
	var batches := {}
	var e := HALF + 3.0
	var step := 9.0
	var t := -e
	while t <= e:
		for side in 4:
			var p: Vector3
			var dir := ""
			match side:
				0:
					p = Vector3(t, 0, -e)
					dir = "north"
				1:
					p = Vector3(t, 0, e)
					dir = "south"
				2:
					p = Vector3(e, 0, t)
					dir = "east"
				_:
					p = Vector3(-e, 0, t)
					dir = "west"
			if gates.has(dir) and absf(t) < 9.0:
				continue   # passage de la sortie
			# Côté caméra (sud) : collines basses pour ne pas boucher la vue.
			var file: String = "hills_C_trees.gltf" if dir == "south" else mountains[_rng.randi() % mountains.size()]
			var sc := _rng.randf_range(5.0, 6.5) if dir == "south" else _rng.randf_range(7.0, 9.5)
			p += Vector3(_rng.randf_range(-2, 2), 0, _rng.randf_range(-2, 2))
			_batch_add(batches, file, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sc), p))
		t += step
	_flush_batches(batches, Color(zdef.get("tree_tint", Color(0.9, 0.5, 0.2))).darkened(0.15))
	for s in [[Vector3(0, 2, -HALF - 1), Vector3(HALF * 2 + 4, 4, 2)], [Vector3(0, 2, HALF + 1), Vector3(HALF * 2 + 4, 4, 2)],
			[Vector3(-HALF - 1, 2, 0), Vector3(2, 4, HALF * 2 + 4)], [Vector3(HALF + 1, 2, 0), Vector3(2, 4, HALF * 2 + 4)]]:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = s[1]
		cs.shape = b
		cs.position = s[0]
		_body.add_child(cs)


# ------------------------------------------------------------------ Sorties vers les autres zones
func _build_gates() -> void:
	for dir in gates:
		var g: Dictionary = gates[dir]
		var p: Vector3 = g["pos"]
		var target: String = g["zone"]
		var inward := -p.normalized()
		var rot := atan2(inward.x, inward.z)
		var arch := Props.model("arch_gate.gltf")
		if arch:
			arch.position = p - inward * 1.5
			arch.rotation.y = rot
			arch.scale = Vector3.ONE * 1.2
			add_child(arch)
		var side := Vector3(inward.z, 0, -inward.x)
		for sx in [-1.0, 1.0]:
			var post := Props.model("post_lantern.gltf")
			if post:
				post.position = p + side * 3.6 * sx + inward * 1.0
				post.rotation.y = rot
				add_child(post)
				Props.fire_light(post, Vector3(0, 2.6, 1.1), Color(1.0, 0.65, 0.3), 1.2, 7.0)
		var dg := GameData.zone_danger(target, GameState.level)
		var tz := GameData.zone_def(target)
		var disc := Fx.disc(2.4, dg["color"], 0.35)
		disc.position = p + Vector3(0, 0.07, 0)
		add_child(disc)
		var lbl := _label("→ " + String(tz["name"]), 52, dg["color"])
		lbl.position = p + Vector3(0, 4.2, 0)
		add_child(lbl)
		var sub := ("Niv. %d-%d · %s" % [int(tz["level"]), int(tz["max_level"]), dg["name"]]) if tz["kind"] != "town" else "Capitale · zone sûre"
		var l2 := _label(sub, 36, Color(dg["color"]).lerp(Color(1, 0.95, 0.85), 0.4))
		l2.position = p + Vector3(0, 3.4, 0)
		add_child(l2)
		g["trigger"] = p - inward * 0.5


func _build_dungeon_entrance() -> void:
	if dungeon_pos == Vector3.INF:
		return
	var p := dungeon_pos
	var arch := Props.model("arch_gate.gltf")
	if arch:
		arch.position = p + Vector3(0, 0, -0.6)
		arch.scale = Vector3.ONE * 1.25
		add_child(arch)
	_solid(p + Vector3(-2.4, 0, -0.6), 0.5)
	_solid(p + Vector3(2.4, 0, -0.6), 0.5)
	for off in [Vector3(-3.5, 0, -2.5), Vector3(3.8, 0, -2.0), Vector3(-4.5, 0, 1.0)]:
		var r := _hex("rock_single_C.gltf")
		if r:
			r.position = p + off
			r.scale = Vector3.ONE * 6.0
			r.rotation.y = _rng.randf() * TAU
			add_child(r)
	for s in [Vector3(-2.0, 0, 1.6), Vector3(2.2, 0, 1.4)]:
		var sk := Props.model("skull.gltf" if s.x < 0 else "ribcage.gltf")
		if sk:
			sk.position = p + s
			add_child(sk)
	var d := Fx.disc(2.0, Color(0.65, 0.3, 1.0), 0.55)
	d.position = p + Vector3(0, 0.08, 0)
	add_child(d)
	var vortex := Fx.particles(p + Vector3(0, 2.2, -0.6), {"one_shot": false, "attach": true, "amount": 40, "life": 1.2,
		"speed": 0.6, "speed_min": 0.1, "tex": "soft", "color": Color(0.7, 0.35, 1.0), "size": 0.6, "size_min": 0.2,
		"gravity": Vector3(0, 0.4, 0), "explosive": 0.0, "box": Vector3(1.4, 1.8, 0.15), "damping": 0.5, "end_scale": 0.2})
	vortex.position = p + Vector3(0, 2.2, -0.6)
	add_child(vortex)
	var pl := OmniLight3D.new()
	pl.light_color = Color(0.65, 0.4, 1.0)
	pl.light_energy = 2.5
	pl.omni_range = 9.0
	pl.position = p + Vector3(0, 2.0, 0.6)
	add_child(pl)
	var lbl := _label(String(zdef["dungeon"]), 50, Color(0.85, 0.65, 1.0))
	lbl.position = p + Vector3(0, 4.4, 0)
	add_child(lbl)
	var l2 := _label("Entrée de donjon", 34, Color(0.9, 0.85, 1.0))
	l2.position = p + Vector3(0, 3.6, 0)
	add_child(l2)


# ------------------------------------------------------------------ Camps
func _build_camps() -> void:
	var lo: int = zdef["level"]
	var hi: int = zdef["max_level"]
	var entry := _gate_pos(_entry_dir_for_levels())
	for c in camps:
		var p: Vector3 = c["pos"]
		# Plus on s'éloigne de l'entrée « facile », plus les camps sont forts.
		var t := clampf(Combat.flat_dist(p, entry) / (HALF * 1.6), 0.0, 1.0)
		c["level"] = clampi(int(round(lerpf(lo, hi, t))) + _rng.randi_range(-1, 0), lo, hi)
		_decorate_camp(p)
		_spawn_camp(c)


## La sortie vers la zone la plus facile sert de référence (les camps proches sont faibles).
func _entry_dir_for_levels() -> String:
	var best := ""
	var best_lvl := 999
	for dir in gates:
		var lvl: int = GameData.zone_def(gates[dir]["zone"])["level"]
		if lvl < best_lvl:
			best_lvl = lvl
			best = dir
	return best if best != "" else "south"


func _decorate_camp(p: Vector3) -> void:
	Props.flame(self, p + Vector3(0, 0.15, 0), 0.8)
	for i in 7:
		var a := TAU * i / 7.0
		var r := _hex("rock_single_A.gltf" if i % 2 == 0 else "rock_single_B.gltf")
		if r:
			r.position = p + Vector3(cos(a), 0, sin(a)) * 0.9
			r.scale = Vector3.ONE * 3.0
			r.rotation.y = a
			add_child(r)
	var na := 2 + _rng.randi() % 2
	for i in na:
		var a := _rng.randf() * TAU
		var tp := p + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(4.0, 5.5)
		var tent := _hex("tent.gltf")
		if tent:
			tent.position = tp
			tent.scale = Vector3.ONE * 4.0
			tent.rotation.y = atan2(p.x - tp.x, p.z - tp.z)
			add_child(tent)
			_solid(tp, 1.1)
	for f in ["crate_A_big.gltf", "barrel.gltf", "sack.gltf", "weaponrack.gltf"]:
		if _rng.randf() < 0.65:
			var a := _rng.randf() * TAU
			var cp := p + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(3.0, 5.0)
			var n := _hex(f)
			if n:
				n.position = cp
				n.scale = Vector3.ONE * 3.2
				n.rotation.y = _rng.randf() * TAU
				add_child(n)
	var flag := _hex("flag_red.gltf")
	if flag:
		flag.position = p + Vector3(2.2, 0, -2.2)
		flag.scale = Vector3.ONE * 4.0
		add_child(flag)


func _spawn_camp(c: Dictionary) -> void:
	c["enemies"] = []
	c["cleared"] = false
	var count := 3 + _rng.randi() % 3
	var elite_idx := _rng.randi() % count if _rng.randf() < float(zdef.get("elite_chance", 0.15)) else -1
	var p: Vector3 = c["pos"]
	for i in count:
		var a := TAU * i / count + _rng.randf_range(-0.3, 0.3)
		var pos := p + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(2.0, 3.5) + Vector3(0, 0.5, 0)
		var kind := _pick_enemy()
		var e := SpecialEnemy.make(kind)
		e.setup(kind, int(c["level"]), 0, i == elite_idx)
		e.position = pos
		e.rotation.y = _rng.randf() * TAU
		e.home = p
		e.leash = LEASH
		add_child(e)
		e.died.connect(_on_enemy_died)
		c["enemies"].append(e)


func _pick_enemy() -> String:
	var w: Dictionary = zdef.get("enemies", {"minion": 1.0})
	var total := 0.0
	for k in w:
		total += float(w[k])
	var x := _rng.randf() * total
	for k in w:
		x -= float(w[k])
		if x <= 0.0:
			return k
	return "minion"


func _on_enemy_died(a: Actor) -> void:
	var e := a as Enemy
	if e == null:
		return
	Events.enemy_killed.emit(e)
	# Moins d'XP sur les monstres bien plus faibles que le joueur.
	var gap := GameState.level - e.level
	var xp_mult := 1.0 if gap <= 2 else maxf(0.15, 1.0 - 0.25 * (gap - 2))
	GameState.add_xp(int(e.xp_value * xp_mult))
	var pos := e.global_position
	pos.y = 0.0
	if randf() < 0.55 or e.is_elite:
		var g := int((3 + e.level * 2) * randf_range(0.7, 1.3) * (4.0 if e.is_elite else 1.0))
		LootDrop.drop_gold(self, pos, g)
	if e is StoryBoss:
		LootDrop.drop_gold(self, pos, int((40 + e.level * 12) * randf_range(0.9, 1.2)))
		for i in 3:
			LootDrop.drop_item(self, pos, ItemFactory.random_item(e.level + 1, 2.5, 2 if i == 0 else 1))
		return
	if e.is_boss:
		# Boss du monde : gros butin, ressources, et retour dans 5 minutes.
		LootDrop.drop_gold(self, pos, int((40 + e.level * 12) * randf_range(0.9, 1.2)))
		for i in 4:
			LootDrop.drop_item(self, pos, ItemFactory.random_item(e.level + 1, 3.0, 2 if i == 0 else 1))
		for k in GameData.RESOURCES:
			GameState.add_resource(k, 4 + _rng.randi() % 4)
		Events.notify("Boss du monde vaincu ! Ressources récupérées.", Color(1, 0.75, 0.3))
		_boss_respawn = GameData.WORLD_BOSS_RESPAWN
		return
	var drops := 2 if e.is_elite else (1 if randf() < 0.18 else 0)
	for i in drops:
		LootDrop.drop_item(self, pos, ItemFactory.random_item(e.level, 2.0 if e.is_elite else 1.0, 1 if (e.is_elite and i == 0) else 0))


# ------------------------------------------------------------------ Avant-poste (zone sûre)
func _build_outpost() -> void:
	if outpost_pos == Vector3.INF:
		return
	var o := outpost_pos
	# Tour de guet, maisons, tentes, drapeaux : lisible de loin.
	var tower := _hex("building_tower_A_red.gltf")
	if tower:
		tower.position = o + Vector3(-7.5, 0, -6.0)
		tower.scale = Vector3.ONE * 3.2
		add_child(tower)
		_solid(o + Vector3(-7.5, 0, -6.0), 2.2)
	var home := _hex("building_home_B_red.gltf")
	if home:
		home.position = o + Vector3(7.5, 0, -6.5)
		home.scale = Vector3.ONE * 4.2
		home.rotation.y = -0.4
		add_child(home)
		_solid(o + Vector3(7.5, 0, -6.5), 1.8)
	for tp in [Vector3(-8.5, 0, 4.5), Vector3(8.0, 0, 5.0)]:
		var tent := _hex("tent.gltf")
		if tent:
			tent.position = o + tp
			tent.scale = Vector3.ONE * 4.0
			tent.rotation.y = atan2(-tp.x, -tp.z)
			add_child(tent)
			_solid(o + tp, 1.1)
	for fp in [Vector3(-4, 0, -9), Vector3(4, 0, -9), Vector3(-10, 0, 0), Vector3(10, 0, 0)]:
		var fl := _hex("flag_blue.gltf")
		if fl:
			fl.position = o + fp
			fl.scale = Vector3.ONE * 4.5
			add_child(fl)
	Props.brazier(self, o + Vector3(0, 0, 1.5), 1.2)
	for lp in [Vector3(-5, 0, 6), Vector3(5, 0, 6)]:
		var post := Props.model("post_lantern.gltf")
		if post:
			post.position = o + lp
			add_child(post)
			Props.fire_light(post, Vector3(0, 2.6, 1.1), Color(1.0, 0.65, 0.3), 1.3, 7.0)
	# Intendant : marchand, potions, réparation.
	steward_pos = o + Vector3(4.5, 0, -3.0)
	var table := ModelUtil.instance(GameData.DUNGEON_DIR + "table_medium.glb")
	if table:
		table.position = steward_pos
		add_child(table)
	for cf in ["crate_A_big.gltf", "barrel.gltf", "sack.gltf"]:
		var n := _hex(cf)
		if n:
			n.position = steward_pos + Vector3(_rng.randf_range(-2.5, 2.5), 0, -1.6)
			n.scale = Vector3.ONE * 3.0
			add_child(n)
	_solid(steward_pos, 1.0)
	var sl := _label("Intendant", 46, Color(1, 0.9, 0.6))
	sl.position = steward_pos + Vector3(0, 2.8, 0)
	add_child(sl)
	var sr := Fx.disc(1.4, Color(1, 0.85, 0.4), 0.18)
	sr.position = steward_pos + Vector3(0, 0.06, 2.0)
	add_child(sr)
	# Téléporteur : pierre de passage bleue.
	teleport_pos = o + Vector3(-4.0, 0, -3.0)
	build_waystone(self, teleport_pos)
	var name_lbl := _label(String(zdef["outpost"]), 54, Color(0.6, 0.85, 1.0))
	name_lbl.position = o + Vector3(0, 6.5, -6.0)
	add_child(name_lbl)
	var safe := _label("Zone sûre", 34, Color(0.6, 0.85, 1.0))
	safe.position = o + Vector3(0, 5.7, -6.0)
	add_child(safe)
	var ring := Fx.ground_quad(SAFE_RADIUS, Color(0.4, 0.7, 1.0), "ring", false)
	(ring.material_override as StandardMaterial3D).albedo_color = Color(0.4, 0.7, 1.0, 0.25)
	ring.position = o + Vector3(0, 0.05, 0)
	add_child(ring)


## Pierre de téléportation (partagée avec la capitale).
static func build_waystone(parent: Node3D, p: Vector3) -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.32, 0.3, 0.36)
	stone.roughness = 0.9
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 1.0
	bm.bottom_radius = 1.25
	bm.height = 0.35
	bm.radial_segments = 8
	base.mesh = bm
	base.material_override = stone
	base.position = p + Vector3(0, 0.17, 0)
	parent.add_child(base)
	var crystal := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.8, 2.6, 0.8)
	crystal.mesh = pm
	crystal.material_override = Fx.mat(Color(0.35, 0.7, 1.0), true, 0.9)
	crystal.position = p + Vector3(0, 1.8, 0)
	parent.add_child(crystal)
	var tw := crystal.create_tween().set_loops()
	tw.tween_property(crystal, "position:y", p.y + 2.1, 1.4).set_trans(Tween.TRANS_SINE)
	tw.tween_property(crystal, "position:y", p.y + 1.8, 1.4).set_trans(Tween.TRANS_SINE)
	var sp := Fx.particles(p + Vector3(0, 1.0, 0), {"one_shot": false, "attach": true, "amount": 24, "life": 1.6,
		"speed": 1.0, "speed_min": 0.3, "tex": "spark", "color": Color(0.5, 0.85, 1.0), "size": 0.12, "size_min": 0.05,
		"gravity": Vector3(0, 0.9, 0), "explosive": 0.0, "ring": 1.0, "damping": 0.2})
	sp.position = p + Vector3(0, 0.4, 0)
	parent.add_child(sp)
	var l := OmniLight3D.new()
	l.light_color = Color(0.4, 0.7, 1.0)
	l.light_energy = 2.0
	l.omni_range = 7.0
	l.position = p + Vector3(0, 2.2, 0)
	parent.add_child(l)
	var d := Fx.disc(1.5, Color(0.4, 0.75, 1.0), 0.35)
	d.position = p + Vector3(0, 0.06, 2.0)
	parent.add_child(d)
	var lbl := Label3D.new()
	lbl.font = UiKit.title_bold
	lbl.text = "Téléporteur"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 46
	lbl.outline_size = 12
	lbl.pixel_size = 0.008
	lbl.modulate = Color(0.6, 0.85, 1.0)
	lbl.position = p + Vector3(0, 4.0, 0)
	parent.add_child(lbl)


# ------------------------------------------------------------------ Ressources
func _build_resources() -> void:
	for n in nodes:
		var root := Node3D.new()
		root.position = n["pos"]
		add_child(root)
		n["node"] = root
		match String(n["kind"]):
			"wood":
				var logs := _hex("resource_lumber.gltf")
				if logs:
					logs.scale = Vector3.ONE * 4.0
					logs.rotation.y = _rng.randf() * TAU
					root.add_child(logs)
				var stump := _hex("tree_single_A_cut.gltf")
				if stump:
					stump.scale = Vector3.ONE * 3.5
					stump.position = Vector3(1.4, 0, -0.8)
					root.add_child(stump)
			"ore":
				var rock := _hex("resource_stone.gltf")
				if rock:
					rock.scale = Vector3.ONE * 4.5
					rock.rotation.y = _rng.randf() * TAU
					root.add_child(rock)
				for i in 3:
					var cr := MeshInstance3D.new()
					var pm := PrismMesh.new()
					pm.size = Vector3(0.3, 0.9, 0.3)
					cr.mesh = pm
					cr.material_override = Fx.mat(Color(0.45, 0.85, 1.0), true, 0.95)
					cr.position = Vector3(cos(i * 2.1) * 0.5, 0.6, sin(i * 2.1) * 0.5)
					cr.rotation = Vector3(0.3 * cos(i * 2.1), 0, 0.3 * sin(i * 2.1))
					root.add_child(cr)
			_:
				for i in 5:
					var a := TAU * i / 5.0
					var leaf := MeshInstance3D.new()
					var sm := SphereMesh.new()
					sm.radius = 0.28
					sm.height = 0.5
					leaf.mesh = sm
					leaf.material_override = Fx.mat(Color(0.35, 0.8, 0.3), false)
					leaf.position = Vector3(cos(a) * 0.4, 0.25, sin(a) * 0.4)
					root.add_child(leaf)
				var flower := MeshInstance3D.new()
				var fm := SphereMesh.new()
				fm.radius = 0.18
				fm.height = 0.36
				flower.mesh = fm
				flower.material_override = Fx.mat(Color(0.8, 1.0, 0.45), true)
				flower.position = Vector3(0, 0.6, 0)
				root.add_child(flower)
		var col: Color = GameData.RESOURCES[n["kind"]]["color"]
		var glow := Fx.particles(Vector3.ZERO, {"one_shot": false, "attach": true, "amount": 6, "life": 1.5,
			"speed": 0.4, "tex": "spark", "color": col, "size": 0.1, "size_min": 0.05,
			"gravity": Vector3(0, 0.7, 0), "explosive": 0.0, "radius": 0.7})
		glow.position = Vector3(0, 0.6, 0)
		root.add_child(glow)
		var lbl := _label(String(GameData.RESOURCES[n["kind"]]["name"]), 46, col)
		lbl.position = Vector3(0, 2.0, 0)
		root.add_child(lbl)
	_gather_ring = Fx.disc(1.0, Color(1, 1, 1), 0.4)
	_gather_ring.visible = false
	add_child(_gather_ring)


func _gather(p: Player, delta: float) -> void:
	var active: Dictionary = {}
	for n in nodes:
		if n["ready"] and Combat.flat_dist(p.global_position, n["pos"]) < 2.3:
			active = n
			break
	for n in nodes:
		if not is_same(n, active):
			n["progress"] = 0.0
		if not n["ready"] and not n.get("temp", false):
			n["respawn"] -= delta
			if n["respawn"] <= 0.0:
				n["ready"] = true
				(n["node"] as Node3D).visible = true
	if active.is_empty():
		_gather_ring.visible = false
		return
	# Récolte automatique en restant à côté (le joueur peut combattre en même temps).
	active["progress"] += delta
	var t: float = active["progress"] / GATHER_TIME
	var col: Color = GameData.RESOURCES[active["kind"]]["color"]
	_gather_ring.visible = true
	_gather_ring.global_position = Vector3(active["pos"].x, 0.07, active["pos"].z)
	_gather_ring.scale = Vector3.ONE * lerpf(0.3, 1.8, t)
	(_gather_ring.material_override as StandardMaterial3D).albedo_color = Color(col.r, col.g, col.b, 0.45)
	if t >= 1.0:
		var amount := (2 + _rng.randi() % 3 + int(zdef["level"]) / 4) * (2 if active.get("double", false) else 1)
		GameState.add_resource(active["kind"], amount)
		active["ready"] = false
		active["progress"] = 0.0
		active["respawn"] = GameData.RESOURCE_RESPAWN
		(active["node"] as Node3D).visible = false
		_gather_ring.visible = false
		var pos: Vector3 = active["pos"]
		Fx.text(pos + Vector3(0, 2.2, 0), "+%d %s" % [amount, GameData.RESOURCES[active["kind"]]["name"]], col)
		Fx.embers(pos + Vector3(0, 0.6, 0), col, 14, 0.7)
		Fx.ring(pos + Vector3(0, 0.1, 0), 1.6, col, 0.35)


# ------------------------------------------------------------------ Boss du monde
func _build_boss_arena() -> void:
	if boss_pos == Vector3.INF:
		return
	for i in 8:
		var a := TAU * i / 8.0
		var r := _hex("rock_single_D.gltf" if i % 2 == 0 else "rock_single_E.gltf")
		if r:
			r.position = boss_pos + Vector3(cos(a), 0, sin(a)) * 9.5
			r.scale = Vector3.ONE * 5.5
			r.rotation.y = a
			add_child(r)
	for i in 4:
		var a2 := TAU * i / 4.0 + 0.4
		Props.brazier(self, boss_pos + Vector3(cos(a2), 0, sin(a2)) * 8.0, 1.2, Color(1.0, 0.3, 0.1))
	var sk := Props.model("ribcage.gltf")
	if sk:
		sk.position = boss_pos + Vector3(2.5, 0, 3.0)
		add_child(sk)
	var lbl := _label("Antre de " + String(GameData.ENEMIES[zdef["world_boss"]]["name"]), 48, Color(1.0, 0.45, 0.3))
	lbl.position = boss_pos + Vector3(0, 6.0, -8.0)
	add_child(lbl)
	_spawn_boss()


func _spawn_boss() -> void:
	boss = Boss.new()
	boss.setup(zdef["world_boss"], int(zdef["max_level"]) + 1, 0, false)
	boss.position = boss_pos + Vector3(0, 0.5, 0)
	boss.home = boss_pos
	boss.leash = 24.0
	add_child(boss)
	boss.died.connect(_on_enemy_died)


## Utilisé par le boss pour invoquer des serviteurs.
func spawn_enemy(kind: String, pos: Vector3, elite: bool) -> Enemy:
	var e := SpecialEnemy.make(kind)
	e.setup(kind, int(zdef["level"]) + 2, 0, elite)
	e.position = pos
	add_child(e)
	e.died.connect(_on_enemy_died)
	return e


func boss_alive() -> bool:
	return is_instance_valid(boss) and boss.alive


# ------------------------------------------------------------------ Coffres
func _build_chests() -> void:
	for c in chests:
		var p: Vector3 = c["pos"]
		var n := ModelUtil.instance(GameData.DUNGEON_DIR + "chest.glb")
		if n:
			n.position = p
			n.rotation.y = _rng.randf() * TAU
			add_child(n)
			c["node"] = n
		var glow := Fx.particles(p + Vector3(0, 0.8, 0), {"one_shot": false, "attach": true, "amount": 8, "life": 1.4,
			"speed": 0.5, "tex": "spark", "color": Color(1, 0.85, 0.35), "size": 0.12, "size_min": 0.05,
			"gravity": Vector3(0, 0.8, 0), "explosive": 0.0, "radius": 0.6})
		glow.position = p + Vector3(0, 0.8, 0)
		add_child(glow)
		c["glow"] = glow


func _open_chest(c: Dictionary) -> void:
	c["opened"] = true
	var p: Vector3 = c["pos"]
	var lvl := int((int(zdef["level"]) + int(zdef["max_level"])) / 2.0)
	for i in 2:
		LootDrop.drop_item(self, p + Vector3(0, 0, 1.5), ItemFactory.random_item(lvl, 2.0, 1 if i == 0 else 0))
	LootDrop.drop_gold(self, p + Vector3(0, 0, 1.5), 15 + lvl * 6)
	Fx.flash(p + Vector3(0, 1.0, 0), Color(1, 0.85, 0.35), 3.0, 0.3)
	Fx.embers(p + Vector3(0, 0.6, 0), Color(1, 0.8, 0.3), 16, 0.6)
	if is_instance_valid(c.get("glow")):
		(c["glow"] as Node).queue_free()
	Events.notify("Coffre caché !", Color(1, 0.85, 0.2))


# ------------------------------------------------------------------ Forêt (MultiMesh : léger sur mobile)
func _build_forest() -> void:
	var trees := ["trees_A_large.gltf", "trees_B_large.gltf", "trees_A_medium.gltf", "trees_B_medium.gltf",
		"tree_single_A.gltf", "tree_single_B.gltf"]
	var pines := ["tree_pine_orange_large.gltf", "tree_pine_yellow_large.gltf", "tree_pine_orange_medium.gltf", "tree_dead_large.gltf"]
	var small := ["rock_single_D.gltf", "rock_single_E.gltf", "hill_single_A.gltf", "hill_single_B.gltf", "trees_A_small.gltf",
		"trees_B_small.gltf", "tree_single_A_cut.gltf", "trees_A_cut.gltf"]
	var batches := {}
	var noise := FastNoiseLite.new()
	noise.seed = int(zdef.get("seed", 1))
	noise.frequency = 0.035
	var use_pines: bool = ["autumn", "ember"].has(String(zdef.get("biome", "autumn")))
	var cell := 6.0
	var x := -HALF + 3.0
	while x < HALF - 3.0:
		var z := -HALF + 3.0
		while z < HALF - 3.0:
			var p := Vector3(x + _rng.randf_range(-2.4, 2.4), 0, z + _rng.randf_range(-2.4, 2.4))
			z += cell
			var dense := (noise.get_noise_2d(p.x, p.z) * 0.5 + 0.5) * float(zdef.get("density", 1.0))
			var rock_rate: float = zdef.get("rocks", 0.12)
			if _rng.randf() > dense * 1.15 + rock_rate * 0.5:
				continue
			if road_dist(p) < 3.0 or _near_poi(p, 3.5):
				continue
			if zdef.get("bones", false) and _rng.randf() < 0.15:
				var bn := Props.model(["skull.gltf", "ribcage.gltf", "bone_A.gltf", "bone_B.gltf"][_rng.randi() % 4])
				if bn:
					bn.position = p
					bn.rotation.y = _rng.randf() * TAU
					bn.scale = Vector3.ONE * _rng.randf_range(1.0, 1.8)
					add_child(bn)
			var roll := _rng.randf()
			if roll < 0.12 + rock_rate:
				var f: String = small[_rng.randi() % small.size()]
				var sc := _rng.randf_range(3.5, 5.0)
				_batch_add(batches, f, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sc), p))
				continue
			if _rng.randf() < float(zdef.get("dead", 0.1)):
				var sc4 := _rng.randf_range(0.9, 1.4)
				_batch_add(batches, "tree_dead_large.gltf", Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sc4), p), true)
				_solid(p, 0.4)
				continue
			if roll < 0.45 and use_pines:
				var f2: String = pines[_rng.randi() % pines.size()]
				var sc2 := _rng.randf_range(0.9, 1.35)
				_batch_add(batches, f2, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sc2), p), true)
				_solid(p, 0.45)
			else:
				var f3: String = trees[_rng.randi() % trees.size()]
				var sc3 := _rng.randf_range(3.6, 4.6)
				_batch_add(batches, f3, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sc3), p))
				_solid(p, 1.6 if f3.begins_with("trees_") else 0.6)
		x += cell
	_flush_batches(batches, zdef.get("tree_tint", Color(0.9, 0.5, 0.2)))


func _near_poi(p: Vector3, extra: float) -> bool:
	for poi in _pois:
		if Combat.flat_dist(p, poi[0]) < float(poi[1]) + extra:
			return true
	return false


## Regroupe les décors identiques en un MultiMesh par maillage.
func _batch_add(batches: Dictionary, file: String, xf: Transform3D, halloween := false) -> void:
	var key := ("H:" if halloween else "X:") + file
	if not batches.has(key):
		batches[key] = []
	batches[key].append(xf)


func _flush_batches(batches: Dictionary, tint: Color) -> void:
	for key in batches:
		var halloween: bool = String(key).begins_with("H:")
		var file := String(key).substr(2)
		var src := Props.model(file) if halloween else _hex(file)
		if src == null:
			continue
		var xfs: Array = batches[key]
		for node in src.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = node
			if mi.mesh == null:
				continue
			var local := _local_xf(mi, src)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mi.mesh
			mm.instance_count = xfs.size()
			for i in xfs.size():
				mm.set_instance_transform(i, (xfs[i] as Transform3D) * local)
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			if not halloween:
				# Feuillage vert du pack -> couleurs d'automne de la zone.
				var mat := mi.get_active_material(0)
				if mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture:
					var sm := ShaderMaterial.new()
					sm.shader = _foliage_shader()
					sm.set_shader_parameter("tex", (mat as BaseMaterial3D).albedo_texture)
					sm.set_shader_parameter("leaf", tint)
					mmi.material_override = sm
			add_child(mmi)
		src.free()


static func _local_xf(n: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


# ------------------------------------------------------------------ Utilitaires
func _hex(file: String) -> Node3D:
	return ModelUtil.instance(GameData.HEX_DIR + file)


func _solid(pos: Vector3, radius: float) -> void:
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = 3.0
	cs.shape = c
	cs.position = Vector3(pos.x, 1.5, pos.z)
	_body.add_child(cs)


func _label(text: String, size: int, color: Color) -> Label3D:
	var l := Label3D.new()
	l.font = UiKit.title_bold
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = size
	l.outline_size = 12
	l.pixel_size = 0.008
	l.modulate = color
	return l


func _pick_start() -> void:
	if arrive_pos != Vector3.INF:
		player_start = arrive_pos + Vector3(0, 0.5, 2.5)
		return
	if arrive_from == "tp" and teleport_pos != Vector3.INF:
		player_start = teleport_pos + Vector3(0, 0.5, 4.5)
		return
	if arrive_from == "dungeon" and dungeon_pos != Vector3.INF:
		player_start = dungeon_pos + Vector3(0, 0.5, 3.0)
		return
	for dir in gates:
		if gates[dir]["zone"] == arrive_from:
			var p: Vector3 = gates[dir]["pos"]
			player_start = p - p.normalized() * 5.0 + Vector3(0, 0.5, 0)
			return
	var first: Vector3 = gates[gates.keys()[0]]["pos"] if not gates.is_empty() else Vector3.ZERO
	player_start = first - first.normalized() * 5.0 + Vector3(0, 0.5, 0)


# ------------------------------------------------------------------ Boucle
func _process(delta: float) -> void:
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var p: Player = players[0]
	if not p.alive:
		return
	var pp := p.global_position
	# Sorties
	if _gate_armed:
		for dir in gates:
			if Combat.flat_dist(pp, gates[dir]["trigger"]) < 2.4:
				_gate_armed = false
				travel_requested.emit(gates[dir]["zone"])
				return
	# Entrée du donjon
	if dungeon_pos != Vector3.INF:
		var near := _gate_armed and Combat.flat_dist(pp, dungeon_pos) < 1.8
		if near and not _inside.get("portal", false):
			station_entered.emit("portal")
		_inside["portal"] = near
	# Avant-poste : découverte, téléporteur, intendant
	if outpost_pos != Vector3.INF:
		if Combat.flat_dist(pp, outpost_pos) < SAFE_RADIUS and GameState.discover(zone_id):
			Events.notify("Avant-poste découvert : téléporteur activé !", Color(0.55, 0.85, 1.0))
			hud_banner.emit(String(zdef["outpost"]).to_upper())
		for st in [["teleport", teleport_pos], ["outpost", steward_pos]]:
			var near2 := _gate_armed and Combat.flat_dist(pp, st[1] + Vector3(0, 0, 2.0)) < 1.5
			if near2 and not _inside.get(st[0], false):
				station_entered.emit(st[0])
			_inside[st[0]] = near2
	_gather(p, delta)
	# Boss du monde
	if boss_pos != Vector3.INF and not boss_alive():
		_boss_respawn -= delta
		if _boss_respawn <= 0.0 and Combat.flat_dist(pp, boss_pos) > 30.0:
			_spawn_boss()
			Events.notify("%s est de retour dans %s !" % [boss.display_name, zdef["name"]], Color(1, 0.45, 0.3))
	_tick_events(delta, pp)
	_tick_rift(delta, pp)
	# Coffres
	for c in chests:
		if not c["opened"] and Combat.flat_dist(pp, c["pos"]) < 2.2:
			_open_chest(c)
	# Camps : réapparition + mise en veille des ennemis lointains
	_sleep_t -= delta
	var tick := _sleep_t <= 0.0
	if tick:
		_sleep_t = 0.5
	for c in camps:
		var alive_n := 0
		for e in c["enemies"]:
			if is_instance_valid(e) and (e as Enemy).alive:
				alive_n += 1
				if tick:
					var far := Combat.flat_dist(pp, (e as Enemy).global_position) > ACTIVE_DIST
					(e as Enemy).set_physics_process(not far)
		if alive_n == 0 and not c["cleared"]:
			c["cleared"] = true
			c["respawn"] = CAMP_RESPAWN
			Events.camp_cleared.emit(zone_id)
			Events.notify("Camp nettoyé", Color(1, 0.8, 0.4))
		if c["cleared"]:
			c["respawn"] -= delta
			if c["respawn"] <= 0.0 and Combat.flat_dist(pp, c["pos"]) > CAMP_RESPAWN_DIST:
				_spawn_camp(c)


## Résumé pour la mini-carte.
func camp_alive(c: Dictionary) -> bool:
	return not c["cleared"]


# ------------------------------------------------------------------ Événements limités
## Point sur une route, loin de l'avant-poste (lieu d'un événement ou d'une faille).
func _event_spot() -> Vector3:
	for attempt in 40:
		var seg: Array = roads[_rng.randi() % roads.size()]
		var p: Vector3 = (seg[0] as Vector3).lerp(seg[1], _rng.randf())
		p += Vector3(_rng.randf_range(-5, 5), 0, _rng.randf_range(-5, 5))
		if absf(p.x) > HALF - 10.0 or absf(p.z) > HALF - 10.0:
			continue
		if outpost_pos != Vector3.INF and Combat.flat_dist(p, outpost_pos) < 25.0:
			continue
		if not rift.is_empty() and Combat.flat_dist(p, rift["pos"]) < 15.0:
			continue
		return p
	return Vector3(_rng.randf_range(-30, 30), 0, _rng.randf_range(-30, 30))


func _tick_events(delta: float, pp: Vector3) -> void:
	if event.is_empty():
		_event_t -= delta
		if _event_t <= 0.0:
			_start_event("horde" if _rng.randf() < 0.6 else "crystals")
		return
	event["time"] -= delta
	if event["type"] == "horde":
		_tick_horde(pp)
	if not event.is_empty() and event["time"] <= 0.0:
		_end_event(false)


func _start_event(kind: String) -> void:
	var p := _event_spot()
	event = {"type": kind, "pos": p, "time": EVENT_LIFETIME, "started": false, "wave": 0, "enemies": [], "nodes": []}
	var root := Node3D.new()
	root.position = p
	add_child(root)
	event["root"] = root
	var col := Color(1.0, 0.3, 0.15) if kind == "horde" else Color(0.5, 0.9, 1.0)
	# Colonne de lumière visible de loin + cercle au sol.
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.6
	cm.bottom_radius = 1.0
	cm.height = 22.0
	beam.mesh = cm
	beam.material_override = Fx.mat(col, true, 0.22)
	beam.position = Vector3(0, 11, 0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beam)
	var ring := Fx.ground_quad(9.0, col, "ring", false)
	(ring.material_override as StandardMaterial3D).albedo_color = Color(col.r, col.g, col.b, 0.5)
	ring.position = Vector3(0, 0.06, 0)
	root.add_child(ring)
	var lbl := _label("Horde d'invasion" if kind == "horde" else "Pluie de cristaux", 56, col)
	lbl.position = Vector3(0, 4.5, 0)
	root.add_child(lbl)
	if kind == "horde":
		Events.notify("Événement : une horde envahit %s ! Repoussez-la pour un trésor." % zdef["name"], col)
	else:
		Events.notify("Événement : une pluie de cristaux tombe sur %s ! Récolte double." % zdef["name"], col)
		for i in 6:
			var a := TAU * i / 6.0 + _rng.randf_range(-0.3, 0.3)
			var np := p + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(2.5, 7.0)
			var n := {"pos": np, "kind": "ore" if i % 2 == 0 else "herb", "ready": true, "respawn": 0.0, "progress": 0.0,
				"temp": true, "double": true}
			nodes.append(n)
			event["nodes"].append(n)
			var nroot := Node3D.new()
			nroot.position = np
			add_child(nroot)
			n["node"] = nroot
			var cr := MeshInstance3D.new()
			var pm := PrismMesh.new()
			pm.size = Vector3(0.6, 1.6, 0.6)
			cr.mesh = pm
			cr.material_override = Fx.mat(GameData.RESOURCES[n["kind"]]["color"], true, 0.95)
			cr.position = Vector3(0, 0.8, 0)
			nroot.add_child(cr)
			Fx.falling(np, Fx.fire_orb(col, 0.6), 0.5 + i * 0.12, func(): Fx.explosion(np, 1.2, col, 0.5))


func _tick_horde(pp: Vector3) -> void:
	var p: Vector3 = event["pos"]
	if not event["started"]:
		if Combat.flat_dist(pp, p) < 12.0:
			event["started"] = true
			event["time"] = 100.0
			_horde_wave()
		return
	var alive_n := 0
	for e in event["enemies"]:
		if is_instance_valid(e) and (e as Enemy).alive:
			alive_n += 1
	if alive_n == 0:
		if event["wave"] >= HORDE_WAVES:
			_end_event(true)
		else:
			_horde_wave()


func _horde_wave() -> void:
	event["wave"] += 1
	var w: int = event["wave"]
	var p: Vector3 = event["pos"]
	Events.notify("Vague %d / %d" % [w, HORDE_WAVES], Color(1, 0.5, 0.3))
	event["enemies"] = []
	var count := 3 + w * 2
	for i in count:
		var a := TAU * i / count
		var sp := p + Vector3(cos(a), 0, sin(a)) * 8.0 + Vector3(0, 0.5, 0)
		var kind := _pick_enemy()
		var e := SpecialEnemy.make(kind)
		var lvl := int(round(lerpf(zdef["level"], zdef["max_level"], 0.6)))
		e.setup(kind, lvl, 0, w == HORDE_WAVES and i == 0)
		e.position = sp
		e.aggro = true
		e.home = p
		e.leash = 26.0
		add_child(e)
		e.died.connect(_on_enemy_died)
		event["enemies"].append(e)
		Fx.ring(sp, 1.4, Color(1, 0.35, 0.15), 0.5)


func _end_event(success: bool) -> void:
	var p: Vector3 = event["pos"]
	if event["type"] == "horde":
		if success:
			Events.notify("Horde repoussée ! Trésor obtenu.", Color(1, 0.85, 0.3))
			var lvl := int(zdef["max_level"])
			for i in 3:
				LootDrop.drop_item(self, p, ItemFactory.random_item(lvl, 2.5, 1 if i > 0 else 2))
			LootDrop.drop_gold(self, p, 30 + lvl * 10)
			for k in GameData.RESOURCES:
				GameState.add_resource(k, 3)
			Fx.explosion(p, 3.0, Color(1, 0.8, 0.3), 1.0)
		else:
			Events.notify("La horde s'est dispersée.", Color(0.8, 0.7, 0.6))
			for e in event["enemies"]:
				if is_instance_valid(e) and (e as Enemy).alive:
					(e as Enemy).queue_free()
	else:
		for n in event["nodes"]:
			nodes.erase(n)
			if is_instance_valid(n.get("node")):
				(n["node"] as Node).queue_free()
		Events.notify("La pluie de cristaux s'est dissipée.", Color(0.6, 0.85, 1.0))
	if is_instance_valid(event.get("root")):
		(event["root"] as Node).queue_free()
	event = {}
	_event_t = _rng.randf_range(150.0, 210.0)


# ------------------------------------------------------------------ Failles (portails de donjon temporaires)
func _tick_rift(delta: float, pp: Vector3) -> void:
	if rift.is_empty():
		_rift_t -= delta
		if _rift_t <= 0.0:
			if _rng.randf() < 0.7:
				_open_rift()
			else:
				_rift_t = 60.0
		return
	rift["time"] -= delta
	var lbl: Label3D = rift["label"]
	if is_instance_valid(lbl):
		var t := int(maxf(rift["time"], 0.0))
		lbl.text = "Faille instable  %d:%02d" % [t / 60, t % 60]
	if rift["time"] <= 0.0:
		_close_rift()
		Events.notify("La faille instable s'est refermée.", Color(0.8, 0.6, 1.0))
		return
	if _gate_armed and Combat.flat_dist(pp, rift["pos"]) < 1.8:
		var pos: Vector3 = rift["pos"]
		_close_rift()
		rift_entered.emit(pos)


func _open_rift() -> void:
	var p := _event_spot()
	var root := Node3D.new()
	root.position = p
	add_child(root)
	var col := Color(0.85, 0.25, 1.0)
	var d := Fx.disc(2.0, col, 0.6)
	d.position = Vector3(0, 0.08, 0)
	root.add_child(d)
	var swirl := Fx.particles(Vector3.ZERO, {"one_shot": false, "attach": true, "amount": 60, "life": 1.2,
		"speed": 2.0, "speed_min": 0.6, "tex": "soft", "color": col, "size": 0.7, "size_min": 0.25,
		"dir": Vector3.UP, "spread": 15.0, "gravity": Vector3(0, 1.5, 0), "explosive": 0.0, "ring": 1.5, "damping": 0.3})
	swirl.position = Vector3(0, 0.2, 0)
	root.add_child(swirl)
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.9
	sm.height = 1.8
	core.mesh = sm
	core.material_override = Fx.mat(Color(0.6, 0.15, 0.9), true, 0.8)
	core.position = Vector3(0, 2.0, 0)
	root.add_child(core)
	var tw := core.create_tween().set_loops()
	tw.tween_property(core, "scale", Vector3.ONE * 1.25, 0.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(core, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_SINE)
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 3.0
	l.omni_range = 10.0
	l.position = Vector3(0, 2.0, 0)
	root.add_child(l)
	var lbl := _label("Faille instable", 52, Color(0.9, 0.6, 1.0))
	lbl.position = Vector3(0, 4.4, 0)
	root.add_child(lbl)
	var sub := _label("Donjon éphémère · butin doublé", 34, Color(0.95, 0.85, 1.0))
	sub.position = Vector3(0, 3.7, 0)
	root.add_child(sub)
	rift = {"pos": p, "time": RIFT_LIFETIME, "label": lbl, "root": root}
	Fx.explosion(p, 2.5, col, 1.0)
	Events.notify("Une faille instable s'est ouverte dans %s ! (2 min 30)" % zdef["name"], col)


func _close_rift() -> void:
	if is_instance_valid(rift.get("root")):
		(rift["root"] as Node).queue_free()
	rift = {}
	_rift_t = _rng.randf_range(180.0, 260.0)
