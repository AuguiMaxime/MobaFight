class_name Minimap
extends Control
## Mini-carte du donjon : salles visitées, couloirs, boss, joueur.

var gen: DungeonGenerator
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
