class_name Minimap
extends Control
## Mini-carte du donjon : salles visitées, couloirs, boss, joueur.

var gen: DungeonGenerator
var region: Region
const REGION_SCALE := 1.25   # pixels par mètre en monde ouvert
var player: Node3D
var visited := {}
var boss_alive := true
const CELL := 22.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _process(_delta: float) -> void:
	if gen and is_instance_valid(player):
		var room := _room_at(player.global_position)
		if room != Vector2i(-99, -99):
			visited[room] = true
	queue_redraw()


func _room_at(p: Vector3) -> Vector2i:
	var t := Vector2i(int(round(p.x / DungeonGenerator.TILE)), int(round(p.z / DungeonGenerator.TILE)))
	return gen.room_of_tile.get(t, Vector2i(-99, -99))


func _map(p: Vector3) -> Vector2:
	var k := float(DungeonGenerator.CELL_TILES)
	var mid := float(DungeonGenerator.ROOM_TILES - 1) * 0.5
	return (Vector2(p.x, p.z) / DungeonGenerator.TILE - Vector2(mid, mid)) / k * CELL + Vector2(CELL, CELL) * 0.5


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(0.05, 0.03, 0.02, 0.72))
	if is_instance_valid(region):
		_draw_region(r)
		return
	if gen == null:
		return
	var off := size * 0.5 - Vector2(2.5, 2.5) * CELL
	if is_instance_valid(player):
		off = size * 0.5 - _map(player.global_position)
	for e in gen.edges:
		if not (visited.has(e[0]) or visited.has(e[1])):
			continue
		var a: Vector2 = off + Vector2(e[0]) * CELL + Vector2(CELL, CELL) * 0.5
		var b: Vector2 = off + Vector2(e[1]) * CELL + Vector2(CELL, CELL) * 0.5
		draw_line(a, b, Color(0.75, 0.55, 0.3, 0.9), 3.0)
	for room in gen.rooms:
		var known := visited.has(room)
		var adjacent := false
		for e in gen.edges:
			if (e[0] == room and visited.has(e[1])) or (e[1] == room and visited.has(e[0])):
				adjacent = true
		if not known and not adjacent:
			continue
		var rr := Rect2(off + Vector2(room) * CELL + Vector2(3, 3), Vector2(CELL - 6, CELL - 6))
		if not r.grow(-2).intersects(rr):
			continue
		var col := Color(0.55, 0.38, 0.22, 0.95) if known else Color(0.3, 0.2, 0.12, 0.7)
		draw_rect(rr, col)
		draw_rect(rr, Color(1, 0.8, 0.45, 0.6), false, 1.0)
		if room == gen.boss_room and boss_alive:
			Icons.draw(self, "skull", rr.get_center(), 7.0, Color(1, 0.35, 0.2))
		elif room == gen.treasure_room:
			Icons.draw(self, "coin", rr.get_center(), 6.0, Color(1, 0.85, 0.3))
	if is_instance_valid(player):
		var pp := size * 0.5
		var fwd := Vector2(sin(player.rotation.y), cos(player.rotation.y))
		var n := Vector2(-fwd.y, fwd.x)
		draw_colored_polygon(PackedVector2Array([pp + fwd * 7, pp - fwd * 4 + n * 4.5, pp - fwd * 4 - n * 4.5]), Color(1, 0.9, 0.4))
	draw_rect(r, Color(0.85, 0.6, 0.25, 0.9), false, 2.0)


func _draw_region(r: Rect2) -> void:
	var center := Vector3.ZERO
	if is_instance_valid(player):
		center = player.global_position
	var to_map := func(p: Vector3) -> Vector2:
		return size * 0.5 + Vector2(p.x - center.x, p.z - center.z) * REGION_SCALE
	var h := Region.HALF
	var tl: Vector2 = to_map.call(Vector3(-h, 0, -h))
	draw_rect(Rect2(tl, Vector2(h * 2.0, h * 2.0) * REGION_SCALE), Color(0.22, 0.15, 0.08, 0.6))
	for s in region.roads:
		draw_line(to_map.call(s[0]), to_map.call(s[1]), Color(0.85, 0.68, 0.42, 0.9), maxf(2.0, float(s[2]) * REGION_SCALE * 0.6))
	for dir in region.gates:
		var g: Dictionary = region.gates[dir]
		var dg := GameData.zone_danger(g["zone"], GameState.level)
		var gp: Vector2 = to_map.call(g["pos"])
		gp = gp.clamp(Vector2(6, 6), size - Vector2(6, 6))
		draw_circle(gp, 5.5, Color(0.05, 0.03, 0.02))
		draw_circle(gp, 4.0, dg["color"])
	if region.outpost_pos != Vector3.INF:
		var op: Vector2 = to_map.call(region.outpost_pos)
		draw_circle(op, Region.SAFE_RADIUS * REGION_SCALE, Color(0.4, 0.7, 1.0, 0.18))
		if r.grow(-4).has_point(op):
			Icons.draw(self, "crystal", op, 6.5, Color(0.5, 0.85, 1.0))
	for n in region.nodes:
		if not n["ready"] or Combat.flat_dist(center, n["pos"]) > 35.0:
			continue
		var np: Vector2 = to_map.call(n["pos"])
		if r.grow(-3).has_point(np):
			draw_circle(np, 2.8, GameData.RESOURCES[n["kind"]]["color"])
	if region.boss_pos != Vector3.INF and region.boss_alive():
		var bp: Vector2 = to_map.call(region.boss_pos)
		bp = bp.clamp(Vector2(8, 8), size - Vector2(8, 8))
		draw_circle(bp, 8.0, Color(0.3, 0.02, 0.0, 0.8))
		Icons.draw(self, "skull", bp, 7.5, Color(1, 0.5, 0.15))
	if not region.event.is_empty():
		var ep: Vector2 = (to_map.call(region.event["pos"]) as Vector2).clamp(Vector2(8, 8), size - Vector2(8, 8))
		var ec := Color(1, 0.4, 0.2) if region.event["type"] == "horde" else Color(0.5, 0.9, 1.0)
		draw_circle(ep, 8.5, Color(0, 0, 0, 0.6))
		Icons.draw(self, "star", ep, 7.5, ec)
	if not region.rift.is_empty():
		var rp: Vector2 = (to_map.call(region.rift["pos"]) as Vector2).clamp(Vector2(8, 8), size - Vector2(8, 8))
		draw_circle(rp, 8.5, Color(0, 0, 0, 0.6))
		Icons.draw(self, "spiral", rp, 7.5, Color(0.9, 0.35, 1.0))
	if region.dungeon_pos != Vector3.INF:
		var dp: Vector2 = to_map.call(region.dungeon_pos)
		if r.grow(-4).has_point(dp):
			Icons.draw(self, "spiral", dp, 7.0, Color(0.8, 0.5, 1.0))
	for c in region.camps:
		var cp: Vector2 = to_map.call(c["pos"])
		if not r.grow(-4).has_point(cp):
			continue
		if region.camp_alive(c):
			Icons.draw(self, "skull", cp, 5.5, Color(1, 0.35, 0.2))
		else:
			draw_circle(cp, 2.5, Color(0.5, 0.45, 0.4, 0.8))
	for c in region.chests:
		if c["opened"]:
			continue
		var kp: Vector2 = to_map.call(c["pos"])
		if r.grow(-4).has_point(kp) and Combat.flat_dist(center, c["pos"]) < 30.0:
			Icons.draw(self, "coin", kp, 4.5, Color(1, 0.85, 0.3))
	# Objectif de la quête suivie
	var goal := Campaign.guide()
	if not goal.is_empty():
		var qp: Vector2 = (to_map.call(goal["pos"]) as Vector2).clamp(Vector2(9, 9), size - Vector2(9, 9))
		draw_circle(qp, 9.0, Color(0.05, 0.03, 0.02, 0.9))
		Icons.draw(self, "star", qp, 9.0, Color(1.0, 0.82, 0.35))
	if is_instance_valid(player):
		var pp := size * 0.5
		var fwd := Vector2(sin(player.rotation.y), cos(player.rotation.y))
		var n := Vector2(-fwd.y, fwd.x)
		draw_colored_polygon(PackedVector2Array([pp + fwd * 7, pp - fwd * 4 + n * 4.5, pp - fwd * 4 - n * 4.5]), Color(1, 0.9, 0.4))
	draw_rect(r, Color(0.85, 0.6, 0.25, 0.9), false, 2.0)
