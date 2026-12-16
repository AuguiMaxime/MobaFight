class_name ItemFactory
extends RefCounted
## Génération des objets : rareté, base, affixes aléatoires.


static func roll_rarity(loot_mult: float = 1.0, min_rarity: int = 0) -> int:
	var weights: Array = []
	var total := 0.0
	for i in GameData.RARITIES.size():
		var w: float = GameData.RARITIES[i]["weight"]
		if i > 0:
			w *= loot_mult
		if i < min_rarity:
			w = 0.0
		weights.append(w)
		total += w
	var r := randf() * total
	for i in weights.size():
		r -= weights[i]
		if r <= 0.0:
			return i
	return min_rarity


static func random_item(ilvl: int, loot_mult: float = 1.0, min_rarity: int = 0) -> Dictionary:
	var slot: String = GameData.SLOTS[randi() % GameData.SLOTS.size()]
	return create_item(ilvl, roll_rarity(loot_mult, min_rarity), slot)


static func create_item(ilvl: int, rarity: int, slot: String) -> Dictionary:
	ilvl = maxi(ilvl, 1)
	var item := {"uid": GameState.new_item_id(), "slot": slot, "rarity": rarity, "ilvl": ilvl, "upgrade": 0,
		"base": {}, "affixes": [], "dur": 100.0}
	# Base
	var base_def: Dictionary = GameData.SLOT_BASE_STATS[slot]
	for stat in base_def:
		var v: float = base_def[stat][0] + base_def[stat][1] * float(ilvl - 1)
		item["base"][stat] = snappedf(v * randf_range(0.9, 1.1), 0.1)
	# Affixes
	var range_aff: Array = GameData.RARITIES[rarity]["affixes"]
	var n: int = randi_range(range_aff[0], range_aff[1])
	var pool: Array = GameData.AFFIXES.keys()
	pool.shuffle()
	for i in mini(n, pool.size()):
		var stat: String = pool[i]
		var a: Dictionary = GameData.AFFIXES[stat]
		var v: float = randf_range(a["min"], a["max"]) + a["per_ilvl"] * float(ilvl - 1)
		v *= 1.0 + 0.1 * rarity
		item["affixes"].append({"stat": stat, "value": snappedf(v, 0.1)})
	item["name"] = _make_name(slot, rarity)
	return item


static func _make_name(slot: String, rarity: int) -> String:
	var base := ""
	if slot == "weapon":
		var cid: String = GameState.class_id if GameState.class_id != "" else "warrior"
		base = GameData.weapon_def(cid)["name"]
	else:
		var names: Array = GameData.SLOT_BASE_NAMES[slot]
		base = names[randi() % names.size()]
	if rarity >= 2:
		base += " " + GameData.NAME_SUFFIXES[randi() % GameData.NAME_SUFFIXES.size()]
	return base


static func item_stats(item: Dictionary) -> Dictionary:
	var out := {}
	var mult := 1.0 + GameData.UPGRADE_BONUS * float(item.get("upgrade", 0))
	if float(item.get("dur", 100.0)) <= 0.0:
		mult = 0.0   # objet cassé : plus aucune stat tant qu'il n'est pas réparé
	var base: Dictionary = item.get("base", {})
	for k in base:
		out[k] = out.get(k, 0.0) + float(base[k]) * mult
	for a in item.get("affixes", []):
		out[a["stat"]] = out.get(a["stat"], 0.0) + float(a["value"]) * mult
	return out


static func score(item: Dictionary) -> float:
	# Indice grossier pour comparer deux objets.
	var s := 0.0
	var st := item_stats(item)
	var w := {"power": 3.0, "hp": 0.25, "armor": 0.6, "crit": 2.0, "aspd": 1.5, "speed": 1.0, "mana": 0.2,
		"mana_regen": 2.0, "gold_find": 0.3, "xp_bonus": 0.5, "cdr": 2.0}
	for k in st:
		s += st[k] * w.get(k, 0.5)
	return s


static func sell_price(item: Dictionary) -> int:
	return int(3 + int(item["ilvl"]) * (1 + int(item["rarity"]) * 2) + int(item.get("upgrade", 0)) * 10)


static func rarity_color(item: Dictionary) -> Color:
	return GameData.RARITIES[int(item["rarity"])]["color"]


static func display_name(item: Dictionary) -> String:
	var n: String = item["name"]
	var u: int = int(item.get("upgrade", 0))
	if u > 0:
		n += " +%d" % u
	return n


static func describe(item: Dictionary) -> String:
	var lines: Array = []
	lines.append("%s - %s (niv. %d)" % [GameData.RARITIES[int(item["rarity"])]["name"],
		GameData.SLOT_NAMES[item["slot"]], int(item["ilvl"])])
	var mult := 1.0 + GameData.UPGRADE_BONUS * float(item.get("upgrade", 0))
	for k in item["base"]:
		lines.append("%s : %s" % [GameData.STAT_NAMES.get(k, k), _fmt(float(item["base"][k]) * mult)])
	for a in item["affixes"]:
		lines.append("+%s %s" % [_fmt(float(a["value"]) * mult), GameData.STAT_NAMES.get(a["stat"], a["stat"])])
	return "\n".join(lines)


static func _fmt(v: float) -> String:
	if absf(v - round(v)) < 0.05:
		return str(int(round(v)))
	return "%.1f" % v


static func sanitize(raw) -> Dictionary:
	# Après un aller-retour JSON, les entiers deviennent des flottants.
	var d: Dictionary = raw
	d["uid"] = int(d.get("uid", 0))
	d["rarity"] = clampi(int(d.get("rarity", 0)), 0, GameData.RARITIES.size() - 1)
	d["ilvl"] = int(d.get("ilvl", 1))
	d["upgrade"] = int(d.get("upgrade", 0))
	d["dur"] = clampf(float(d.get("dur", 100.0)), 0.0, 100.0)
	if not d.has("base"):
		d["base"] = {}
	if not d.has("affixes"):
		d["affixes"] = []
	if not GameData.SLOTS.has(d.get("slot", "")):
		d["slot"] = "ring"
	if not d.has("name"):
		d["name"] = "Objet"
	return d
