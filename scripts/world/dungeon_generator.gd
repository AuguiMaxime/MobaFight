class_name DungeonGenerator
extends RefCounted
## Génère un plan de donjon : salles sur une grille reliées par des couloirs.
## Même graine = même donjon (utile pour la coop plus tard).

const GRID := 5
const ROOM_TILES := 5      # une salle = 5x5 dalles de 4 m
const CELL_TILES := 7      # salle + couloir de 2 dalles
const TILE := 4.0

var rng := RandomNumberGenerator.new()
var rooms: Array = []        # Array[Vector2i]
var edges: Array = []        # Array[[Vector2i, Vector2i]]
var start_room := Vector2i(2, 2)
var boss_room := Vector2i(2, 2)
var treasure_room := Vector2i(-1, -1)
var floor_tiles := {}        # Vector2i -> type ("room", "corridor")
var room_of_tile := {}       # Vector2i -> Vector2i (salle)


func generate(p_seed: int, room_count: int) -> void:
	rng.seed = p_seed
	rooms = [start_room]
	edges = []
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var guard := 0
	while rooms.size() < room_count and guard < 1000:
		guard += 1
		var from: Vector2i = rooms[rng.randi() % rooms.size()]
		var d: Vector2i = dirs[rng.randi() % 4]
		var to: Vector2i = from + d
		if to.x < 0 or to.y < 0 or to.x >= GRID or to.y >= GRID or rooms.has(to):
			continue
		rooms.append(to)
		edges.append([from, to])
	# Salle du boss = la plus éloignée du départ.
	var dist := _bfs(start_room)
	var best := -1
	for r in rooms:
		if dist.get(r, 0) > best:
			best = dist[r]
			boss_room = r
	# Salle au trésor : un cul-de-sac qui n'est ni le départ ni le boss.
	for r in rooms:
		if r != start_room and r != boss_room and _degree(r) == 1:
			treasure_room = r
			break
	_build_tiles()


func _neighbors(r: Vector2i) -> Array:
	var out: Array = []
	for e in edges:
		if e[0] == r:
			out.append(e[1])
		elif e[1] == r:
			out.append(e[0])
	return out


func _degree(r: Vector2i) -> int:
	return _neighbors(r).size()


func _bfs(src: Vector2i) -> Dictionary:
	var dist := {src: 0}
	var queue: Array = [src]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for n in _neighbors(c):
			if not dist.has(n):
				dist[n] = dist[c] + 1
				queue.append(n)
	return dist


func _build_tiles() -> void:
	floor_tiles.clear()
	room_of_tile.clear()
	for r in rooms:
		var o := Vector2i(r.x * CELL_TILES, r.y * CELL_TILES)
		for x in ROOM_TILES:
			for y in ROOM_TILES:
				var t := o + Vector2i(x, y)
				floor_tiles[t] = "room"
				room_of_tile[t] = r
	var mid := ROOM_TILES / 2
	for e in edges:
		var a: Vector2i = e[0]
		var b: Vector2i = e[1]
		var lo := Vector2i(mini(a.x, b.x), mini(a.y, b.y))
		if a.y == b.y:
			for i in range(ROOM_TILES, CELL_TILES):
				floor_tiles[Vector2i(lo.x * CELL_TILES + i, lo.y * CELL_TILES + mid)] = "corridor"
		else:
			for i in range(ROOM_TILES, CELL_TILES):
				floor_tiles[Vector2i(lo.x * CELL_TILES + mid, lo.y * CELL_TILES + i)] = "corridor"


func room_center(r: Vector2i) -> Vector3:
	var c := float(r.x * CELL_TILES) + (ROOM_TILES - 1) * 0.5
	var d := float(r.y * CELL_TILES) + (ROOM_TILES - 1) * 0.5
	return Vector3(c * TILE, 0, d * TILE)


func tile_pos(t: Vector2i) -> Vector3:
	return Vector3(t.x * TILE, 0, t.y * TILE)
