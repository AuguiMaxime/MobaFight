class_name WorldMap
extends Control
## Carte du monde : zones, liaisons, danger, position du héros et objectif de la quête suivie.

const CELL := Vector2(186, 88)
const GAP := Vector2(22, 20)

var here := ""


func _init() -> void:
	custom_minimum_size = Vector2(1040, 430)


func _draw() -> void:
	var lo := Vector2i(99, 99)
	var hi := Vector2i(-99, -99)
	for g in GameData.GRID:
		lo = Vector2i(mini(lo.x, g.x), mini(lo.y, g.y))
		hi = Vector2i(maxi(hi.x, g.x), maxi(hi.y, g.y))
	var step := CELL + GAP
	var total := Vector2(hi - lo + Vector2i.ONE) * step - GAP
	var org := (size - total) * 0.5
	var center := func(id: String) -> Vector2:
		return org + Vector2(GameData.ZONES[id]["grid"] - lo) * step + CELL * 0.5
	for id in GameData.ZONES:
		for d in GameData.ZONES[id]["links"]:
			draw_line(center.call(id), center.call(GameData.ZONES[id]["links"][d]), Color(0.75, 0.55, 0.3, 0.8), 6.0)
	var goals := {}
	for q in Campaign.active_quests():
		var st := Campaign.current_step(q)
		if not goals.has(st["zone"]) or Campaign.is_main(q["id"]):
			goals[st["zone"]] = Campaign.is_main(q["id"])
	for id in GameData.ZONES:
		var z: Dictionary = GameData.ZONES[id]
		var r := Rect2(center.call(id) - CELL * 0.5, CELL)
		var dg := GameData.zone_danger(id, GameState.level)
		var ground: Color = z["ground"][0] if z.has("ground") else Color(0.3, 0.22, 0.16)
		draw_rect(r, ground.darkened(0.45))
		draw_rect(r, UiKit.FLAME if id == here else Color(dg["color"]).darkened(0.25), false, 4.0 if id == here else 2.0)
		draw_string(UiKit.title_bold, r.position + Vector2(4, 32), z["name"], HORIZONTAL_ALIGNMENT_CENTER, CELL.x - 8, 14, UiKit.PARCHMENT)
		var sub := "Capitale" if z["kind"] == "town" else "Niv. %d-%d" % [int(z["level"]), int(z["max_level"])]
		draw_string(UiKit.body_bold, r.position + Vector2(4, 53), sub, HORIZONTAL_ALIGNMENT_CENTER, CELL.x - 8, 15, dg["color"])
		if GameState.discovered.has(id):
			Icons.draw(self, "crystal", r.position + Vector2(18, CELL.y - 17), 9.0, Color(0.5, 0.85, 1.0))
		if id == here:
			draw_string(UiKit.body_bold, r.position + Vector2(4, CELL.y - 11), "Vous êtes ici", HORIZONTAL_ALIGNMENT_CENTER, CELL.x - 8, 14, UiKit.FLAME)
		if goals.has(id):
			var c := r.position + Vector2(CELL.x - 18, CELL.y - 18)
			draw_circle(c, 14.0, Color(0.08, 0.04, 0.02))
			Icons.draw(self, "star", c, 12.0, UiKit.GOLD if goals[id] else Color(0.55, 0.8, 1.0))
