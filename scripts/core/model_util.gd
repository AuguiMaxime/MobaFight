class_name ModelUtil
extends RefCounted
## Chargement des modèles KayKit : animations en boucle, armes, teinte.

const LOOPING := ["Idle", "Idle_B", "Idle_Combat", "Unarmed_Idle", "2H_Melee_Idle", "Running_A", "Running_B",
	"Running_C", "Walking_A", "Walking_B", "Walking_C", "Walking_D_Skeletons", "Spellcasting",
	"2H_Melee_Attack_Spinning", "Blocking", "2H_Ranged_Aiming", "1H_Ranged_Aiming", "Lie_Idle", "Sit_Floor_Idle"]
const RIGHT_HAND := ["handslot.r", "handslot_r"]
const LEFT_HAND := ["handslot.l", "handslot_l"]

static var _cache := {}


static func instance(path: String) -> Node3D:
	var ps: PackedScene = _cache.get(path)
	if ps == null:
		if not ResourceLoader.exists(path):
			push_warning("Modèle introuvable : " + path)
			return null
		ps = load(path) as PackedScene
		if ps == null:
			return null
		_cache[path] = ps
	return ps.instantiate() as Node3D


static func find_anim_player(root: Node) -> AnimationPlayer:
	if root == null:
		return null
	var arr := root.find_children("*", "AnimationPlayer", true, false)
	if arr.is_empty():
		return null
	var ap: AnimationPlayer = arr[0]
	for n in LOOPING:
		if ap.has_animation(n):
			ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	return ap


## Ajoute une famille d'animations de combat (assets/anims/<famille>.res, voir tools/anim_recipes.gd).
## Les clips se jouent ensuite sous le nom « famille/clip ».
static func add_anim_set(ap: AnimationPlayer, family: String) -> bool:
	if ap == null or family == "":
		return false
	if ap.has_animation_library(family):
		return true
	var path := "res://assets/anims/%s.res" % family
	if not ResourceLoader.exists(path):
		push_warning("Animations introuvables : " + path)
		return false
	return ap.add_animation_library(family, load(path)) == OK


static func show_only_weapons(root: Node, keep: Array) -> void:
	for n in root.find_children("*", "Node3D", true, false):
		var nm := String(n.name)
		if GameData.HERO_WEAPON_NODES.has(nm):
			(n as Node3D).visible = keep.has(nm)


static func tint(root: Node, color: Color) -> void:
	if color.is_equal_approx(Color(1, 1, 1)):
		return
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(i)
			if mat is StandardMaterial3D:
				var dup: StandardMaterial3D = mat.duplicate()
				dup.albedo_color = dup.albedo_color * color
				mi.set_surface_override_material(i, dup)


static func attach(root: Node, bones: Array, path: String) -> Node3D:
	var skels := root.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return null
	var sk: Skeleton3D = skels[0]
	for b in bones:
		if sk.find_bone(b) != -1:
			var ba := BoneAttachment3D.new()
			ba.bone_name = b
			sk.add_child(ba)
			var w := instance(path)
			if w != null:
				ba.add_child(w)
			return ba
	return null


static func make_wolf(color: Color) -> Node3D:
	# Pas de loup dans les packs KayKit : un loup low-poly en blocs.
	# Loup spectral : matière lumineuse semi-transparente (masque l'aspect « blocs »).
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, 0.75)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.9
	mat.rim_enabled = true
	mat.rim = 1.0
	var dark := mat.duplicate()
	dark.albedo_color = Color(color.r * 0.7, color.g * 0.7, color.b * 0.8, 0.85)
	var parts := [
		[Vector3(0, 0.65, 0), Vector3(0.45, 0.4, 1.0), mat],        # corps
		[Vector3(0, 0.85, 0.6), Vector3(0.38, 0.35, 0.4), mat],     # tête
		[Vector3(0, 0.78, 0.9), Vector3(0.2, 0.18, 0.25), dark],    # museau
		[Vector3(-0.12, 1.08, 0.55), Vector3(0.1, 0.16, 0.08), dark], # oreilles
		[Vector3(0.12, 1.08, 0.55), Vector3(0.1, 0.16, 0.08), dark],
		[Vector3(0, 0.75, -0.6), Vector3(0.12, 0.12, 0.4), dark],    # queue
	]
	for p in parts:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = p[1]
		mi.mesh = bm
		mi.material_override = p[2]
		mi.position = p[0]
		root.add_child(mi)
	var eye_mat := StandardMaterial3D.new()
	eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_mat.albedo_color = Color(1.0, 0.9, 0.4)
	for ex in [-0.1, 0.1]:
		var eye := MeshInstance3D.new()
		var em := BoxMesh.new()
		em.size = Vector3(0.07, 0.05, 0.03)
		eye.mesh = em
		eye.material_override = eye_mat
		eye.position = Vector3(ex, 0.92, 0.81)
		root.add_child(eye)
	for x in [-0.15, 0.15]:
		for z in [-0.35, 0.35]:
			var leg := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(0.12, 0.5, 0.12)
			leg.mesh = lm
			leg.material_override = dark
			leg.position = Vector3(x, 0.25, z)
			leg.name = "Leg"
			root.add_child(leg)
	return root


static var _shared_tints := {}


## Teinte partagée (un seul matériau par fichier + couleur) : idéal pour les dalles répétées.
static func tint_shared(root: Node, key: String, color: Color) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var k := "%s_%d_%s" % [key, i, color.to_html()]
			var dup: Material = _shared_tints.get(k)
			if dup == null:
				var mat := mi.get_active_material(i)
				if not (mat is StandardMaterial3D):
					continue
				var sm: StandardMaterial3D = mat.duplicate()
				sm.albedo_color = sm.albedo_color * color
				dup = sm
				_shared_tints[k] = dup
			mi.set_surface_override_material(i, dup)
