class_name Combat
extends RefCounted
## Toutes les interactions de dégâts passent par ici (point unique à rendre réseau pour la coop).

const TEAM_PLAYER := 0
const TEAM_ENEMY := 1
const WORLD_LAYER := 1


static func group_of(team: int) -> String:
	return "player_team" if team == TEAM_PLAYER else "enemy_team"


static func foes_of(team: int) -> Array:
	var out: Array = []
	var tree := Engine.get_main_loop() as SceneTree
	for n in tree.get_nodes_in_group(group_of(1 - team)):
		if n is Actor and n.alive and n.targetable:
			out.append(n)
	return out


static func allies_of(team: int) -> Array:
	var out: Array = []
	var tree := Engine.get_main_loop() as SceneTree
	for n in tree.get_nodes_in_group(group_of(team)):
		if n is Actor and n.alive:
			out.append(n)
	return out


static func flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func in_radius(team: int, center: Vector3, radius: float) -> Array:
	var out: Array = []
	for a in foes_of(team):
		if flat_dist(a.global_position, center) <= radius + a.body_radius:
			out.append(a)
	return out


static func in_cone(team: int, origin: Vector3, dir: Vector3, length: float, angle_deg: float) -> Array:
	var out: Array = []
	var d := Vector3(dir.x, 0, dir.z).normalized()
	var cos_half := cos(deg_to_rad(angle_deg * 0.5))
	for a in foes_of(team):
		var to: Vector3 = a.global_position - origin
		to.y = 0
		var dist := to.length()
		if dist > length + a.body_radius:
			continue
		if dist < a.body_radius + 0.6 or to.normalized().dot(d) >= cos_half:
			out.append(a)
	return out


## Ennemis dans un rectangle partant de origin dans la direction dir.
static func in_line(team: int, origin: Vector3, dir: Vector3, length: float, width: float) -> Array:
	var out: Array = []
	var d := Vector3(dir.x, 0, dir.z).normalized()
	for a in foes_of(team):
		var to: Vector3 = a.global_position - origin
		to.y = 0
		var along := to.dot(d)
		if along < -a.body_radius or along > length + a.body_radius:
			continue
		var side := (to - d * along).length()
		if side <= width * 0.5 + a.body_radius:
			out.append(a)
	return out


static func nearest(team: int, pos: Vector3, max_range: float, need_los := false) -> Actor:
	var best: Actor = null
	var best_score := INF
	for a in foes_of(team):
		var d := flat_dist(a.global_position, pos)
		if d > max_range + a.body_radius:
			continue
		if need_los and not has_los(pos, a.global_position):
			continue
		# Priorité au boss, puis élites, puis le plus proche.
		var score := d
		if a.is_boss:
			score -= 6.0
		elif a.is_elite:
			score -= 2.0
		if score < best_score:
			best_score = score
			best = a
	return best


static func has_los(from: Vector3, to: Vector3) -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var w := tree.root.get_world_3d()
	if w == null:
		return true
	var q := PhysicsRayQueryParameters3D.create(from + Vector3(0, 1.0, 0), to + Vector3(0, 1.0, 0), WORLD_LAYER)
	var hit := w.direct_space_state.intersect_ray(q)
	return hit.is_empty()


## Inflige des dégâts. mult = multiplicateur de la puissance de la source.
## opts : stun, slow, slow_time, root, burn, drain, power, crit, no_passive
static func hit(source: Actor, target: Actor, mult: float, opts: Dictionary = {}) -> float:
	if target == null or not is_instance_valid(target) or not target.alive:
		return 0.0
	var src_ok := source != null and is_instance_valid(source)
	var power: float = float(opts.get("power", 10.0))
	var crit_c: float = float(opts.get("crit", 0.0))
	if src_ok:
		power = source.get_power()
		crit_c = source.crit_chance(target)
	var dmg := power * mult * randf_range(0.9, 1.1)
	var is_crit := randf() * 100.0 < crit_c
	if is_crit:
		dmg *= 1.6
	var dealt := target.take_damage(dmg, source if src_ok else null, is_crit)
	var fx_col: Color = opts.get("fx_color", Color(1.0, 0.7, 0.35))
	Fx.impact(target.global_position, fx_col, is_crit or mult >= 1.5)
	if opts.has("knock") and src_ok:
		target.knockback(target.global_position - source.global_position, float(opts["knock"]))
	if src_ok and source.team == TEAM_PLAYER and source is Player:
		if is_crit:
			Fx.hitstop(0.06)
			Fx.shake(0.18)
		elif mult >= 1.5:
			Fx.shake(0.12)
	elif target is Player:
		Fx.shake(0.22 if dealt > target.max_hp * 0.1 else 0.1)
	if opts.has("stun"):
		target.apply_stun(float(opts["stun"]))
	if opts.has("root"):
		target.apply_root(float(opts["root"]))
	if opts.has("slow"):
		target.apply_slow(float(opts["slow"]), float(opts.get("slow_time", 2.0)))
	if opts.has("burn"):
		target.add_dot(dmg * float(opts["burn"]), 3.0)
	if src_ok:
		if opts.has("drain"):
			source.heal(dealt * float(opts["drain"]))
		source.on_damage_dealt(target, dealt, opts)
	return dealt
