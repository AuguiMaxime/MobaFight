extends Node
## Profil du joueur : classe, niveau, inventaire, équipement, talents, économie.
## Toute modification passe par ici (pratique pour le cloud et les achats plus tard).

var class_id: String = ""
var level: int = 1
var xp: int = 0
var gold: int = 0
var fragments: int = 0
var potions: int = 3
var inventory: Array = []          # Array[Dictionary] (objets)
var equipment: Dictionary = {}     # slot -> objet
var stash: Array = []              # coffre en ville
var talents: Dictionary = {}       # talent id -> rang
var max_difficulty: int = 0        # index de la difficulté max débloquée
var dungeons_cleared: int = 0
var next_item_id: int = 1
var resources: Dictionary = {"wood": 0, "ore": 0, "herb": 0}
var discovered: Array = []          # zones dont l'avant-poste (téléporteur) est découvert
var campaign: Dictionary = {}       # avancement de l'histoire (géré par Campaign)


func _ready() -> void:
	campaign = Campaign.fresh_state()
	load_game()


func has_character() -> bool:
	return class_id != ""


func new_character(cid: String) -> void:
	class_id = cid
	level = 1
	xp = 0
	gold = 50
	fragments = 0
	potions = 3
	inventory = []
	equipment = {}
	stash = []
	talents = {}
	max_difficulty = 0
	dungeons_cleared = 0
	next_item_id = 1
	resources = {"wood": 0, "ore": 0, "herb": 0}
	discovered = []
	campaign = Campaign.fresh_state()
	Campaign.reset_session()
	# Arme de départ
	var weapon := ItemFactory.create_item(1, 0, "weapon")
	equipment["weapon"] = weapon
	save_game()
	Events.player_stats_changed.emit()


# ---------------------------------------------------------------- Stats
func compute_stats() -> Dictionary:
	var cdef: Dictionary = GameData.class_def(class_id)
	var s := {"hp": 0.0, "mana": 0.0, "power": 0.0, "armor": 0.0, "crit": 0.0, "aspd": 0.0, "speed": 0.0,
		"mana_regen": 0.0, "gold_find": 0.0, "xp_bonus": 0.0, "cdr": 0.0, "ult_dmg": 0.0, "pet_pct": 0.0}
	for k in cdef["base"]:
		s[k] += float(cdef["base"][k])
	for k in cdef["growth"]:
		s[k] += float(cdef["growth"][k]) * float(level - 1)
	# Équipement
	for slot in equipment:
		var item: Dictionary = equipment[slot]
		var istats := ItemFactory.item_stats(item)
		for k in istats:
			s[k] = s.get(k, 0.0) + istats[k]
	# Talents
	var pct := {"hp_pct": 0.0, "mana_pct": 0.0, "power_pct": 0.0, "armor_pct": 0.0}
	for t in GameData.talents_for(class_id) + GameData.COMMON_TALENTS:
		var r: int = int(talents.get(t["id"], 0))
		if r <= 0:
			continue
		var v: float = float(t["per_rank"]) * r
		var st: String = t["stat"]
		if pct.has(st):
			pct[st] += v
		else:
			s[st] = s.get(st, 0.0) + v
	s["hp"] *= 1.0 + pct["hp_pct"] / 100.0
	s["mana"] *= 1.0 + pct["mana_pct"] / 100.0
	s["power"] *= 1.0 + pct["power_pct"] / 100.0
	s["armor"] *= 1.0 + pct["armor_pct"] / 100.0
	s["crit"] = minf(s["crit"], 75.0)
	s["cdr"] = minf(s["cdr"], 40.0)
	return s


# ---------------------------------------------------------------- XP
func add_xp(amount: int) -> void:
	if level >= GameData.MAX_LEVEL:
		return
	var bonus: float = compute_stats()["xp_bonus"]
	xp += int(round(amount * (1.0 + bonus / 100.0)))
	while level < GameData.MAX_LEVEL and xp >= GameData.xp_for_level(level):
		xp -= GameData.xp_for_level(level)
		level += 1
		Events.level_up.emit(level)
		Events.notify("Niveau %d !" % level, Color(1, 0.9, 0.3))
	if level >= GameData.MAX_LEVEL:
		xp = 0
	Events.xp_changed.emit()
	Events.player_stats_changed.emit()


# ---------------------------------------------------------------- Talents
func class_points_total() -> int:
	return level - 1


func common_points_total() -> int:
	return int(level / GameData.COMMON_POINT_EVERY)


func class_points_spent() -> int:
	var n := 0
	for t in GameData.talents_for(class_id):
		n += int(talents.get(t["id"], 0))
	return n


func common_points_spent() -> int:
	var n := 0
	for t in GameData.COMMON_TALENTS:
		n += int(talents.get(t["id"], 0))
	return n


func can_rank_up(talent_id: String, common: bool) -> bool:
	if int(talents.get(talent_id, 0)) >= GameData.TALENT_MAX_RANK:
		return false
	if common:
		return common_points_spent() < common_points_total()
	return class_points_spent() < class_points_total()


func rank_up(talent_id: String, common: bool) -> void:
	if not can_rank_up(talent_id, common):
		return
	talents[talent_id] = int(talents.get(talent_id, 0)) + 1
	save_game()
	Events.player_stats_changed.emit()


func reset_talents_cost() -> int:
	return 20 * level


func reset_talents() -> bool:
	var cost := reset_talents_cost()
	if gold < cost:
		return false
	gold -= cost
	talents = {}
	save_game()
	Events.gold_changed.emit()
	Events.player_stats_changed.emit()
	return true


# ---------------------------------------------------------------- Inventaire
func add_item(item: Dictionary) -> bool:
	if inventory.size() >= GameData.INVENTORY_SIZE:
		Events.notify("Inventaire plein !", Color(1, 0.4, 0.4))
		return false
	inventory.append(item)
	Events.inventory_changed.emit()
	return true


func equip(item: Dictionary) -> void:
	var idx := inventory.find(item)
	if idx == -1:
		return
	inventory.remove_at(idx)
	var slot: String = item["slot"]
	if equipment.has(slot):
		inventory.append(equipment[slot])
	equipment[slot] = item
	save_game()
	Events.inventory_changed.emit()
	Events.player_stats_changed.emit()


func salvage(item: Dictionary) -> int:
	var idx := inventory.find(item)
	if idx == -1:
		return 0
	inventory.remove_at(idx)
	var gain: int = int(GameData.RARITIES[int(item["rarity"])]["frag"]) * (1 + int(item.get("upgrade", 0)))
	fragments += gain
	save_game()
	Events.inventory_changed.emit()
	return gain


func salvage_below(rarity: int) -> int:
	var total := 0
	for item in inventory.duplicate():
		if int(item["rarity"]) <= rarity:
			total += salvage(item)
	return total


func sell(item: Dictionary) -> int:
	var idx := inventory.find(item)
	if idx == -1:
		return 0
	inventory.remove_at(idx)
	var price := ItemFactory.sell_price(item)
	gold += price
	save_game()
	Events.inventory_changed.emit()
	Events.gold_changed.emit()
	return price


func upgrade_cost(item: Dictionary) -> Dictionary:
	var u: int = int(item.get("upgrade", 0))
	return {"gold": 30 * (u + 1) * (u + 1) + int(item["ilvl"]) * 5, "fragments": 2 * (u + 1) + int(item["rarity"]) * 2}


func upgrade(item: Dictionary) -> bool:
	var u: int = int(item.get("upgrade", 0))
	if u >= GameData.UPGRADE_MAX:
		return false
	var cost := upgrade_cost(item)
	if gold < cost["gold"] or fragments < cost["fragments"]:
		return false
	gold -= cost["gold"]
	fragments -= cost["fragments"]
	item["upgrade"] = u + 1
	save_game()
	Events.gold_changed.emit()
	Events.inventory_changed.emit()
	Events.player_stats_changed.emit()
	return true


func to_stash(item: Dictionary) -> bool:
	var idx := inventory.find(item)
	if idx == -1 or stash.size() >= GameData.INVENTORY_SIZE * 2:
		return false
	inventory.remove_at(idx)
	stash.append(item)
	save_game()
	Events.inventory_changed.emit()
	return true


func from_stash(item: Dictionary) -> bool:
	var idx := stash.find(item)
	if idx == -1 or inventory.size() >= GameData.INVENTORY_SIZE:
		return false
	stash.remove_at(idx)
	inventory.append(item)
	save_game()
	Events.inventory_changed.emit()
	return true


func add_gold(amount: int) -> void:
	gold += amount
	Events.gold_changed.emit()


func buy_potion() -> bool:
	if gold < GameData.POTION_PRICE or potions >= GameData.POTION_MAX:
		return false
	gold -= GameData.POTION_PRICE
	potions += 1
	save_game()
	Events.gold_changed.emit()
	return true


# ---------------------------------------------------------------- Mort & usure
## Pénalité de mort : perte d'une part de l'or et usure de l'équipement porté.
func apply_death_penalty() -> Dictionary:
	var lost := int(gold * GameData.DEATH_GOLD_LOSS)
	gold -= lost
	var broken := 0
	for slot in equipment:
		var it: Dictionary = equipment[slot]
		var before := float(it.get("dur", 100.0))
		it["dur"] = maxf(0.0, before - GameData.DEATH_WEAR)
		if before > 0.0 and it["dur"] <= 0.0:
			broken += 1
	save_game()
	Events.gold_changed.emit()
	Events.player_stats_changed.emit()
	return {"gold": lost, "broken": broken}


func repair_cost() -> int:
	var c := 0.0
	for slot in equipment:
		var it: Dictionary = equipment[slot]
		c += (100.0 - float(it.get("dur", 100.0))) * float(it["ilvl"]) * GameData.REPAIR_COST_PER_POINT
	return int(ceil(c))


func average_durability() -> float:
	if equipment.is_empty():
		return 100.0
	var t := 0.0
	for slot in equipment:
		t += float(equipment[slot].get("dur", 100.0))
	return t / equipment.size()


func repair_all() -> bool:
	var c := repair_cost()
	if c <= 0 or gold < c:
		return false
	gold -= c
	for slot in equipment:
		equipment[slot]["dur"] = 100.0
	save_game()
	Events.gold_changed.emit()
	Events.player_stats_changed.emit()
	return true


# ---------------------------------------------------------------- Ressources & artisanat
func add_resource(kind: String, amount: int) -> void:
	resources[kind] = int(resources.get(kind, 0)) + amount
	Events.gold_changed.emit()


func discover(zone_id: String) -> bool:
	if discovered.has(zone_id):
		return false
	discovered.append(zone_id)
	save_game()
	return true


func can_pay(cost: Dictionary, gold_cost: int) -> bool:
	if gold < gold_cost:
		return false
	for k in cost:
		if int(resources.get(k, 0)) < int(cost[k]):
			return false
	return true


func craft(recipe: Dictionary) -> Dictionary:
	if inventory.size() >= GameData.INVENTORY_SIZE or not can_pay(recipe["cost"], int(recipe["gold"])):
		return {}
	gold -= int(recipe["gold"])
	for k in recipe["cost"]:
		resources[k] = int(resources[k]) - int(recipe["cost"][k])
	var slot: String = recipe["slot"]
	if slot == "armor":
		slot = ["helm", "chest", "gloves", "boots"][randi() % 4]
	elif slot == "jewel":
		slot = ["ring", "amulet"][randi() % 2]
	# Artisanat : au moins magique, bonne chance de rare.
	var item := ItemFactory.create_item(level + 1, ItemFactory.roll_rarity(2.5, 1), slot)
	add_item(item)
	save_game()
	Events.gold_changed.emit()
	return item


func brew_potion() -> bool:
	if potions >= GameData.POTION_MAX or int(resources.get("herb", 0)) < GameData.POTION_HERBS:
		return false
	resources["herb"] = int(resources["herb"]) - GameData.POTION_HERBS
	potions += 1
	save_game()
	Events.gold_changed.emit()
	return true


func new_item_id() -> int:
	next_item_id += 1
	return next_item_id


# ---------------------------------------------------------------- Sauvegarde
func to_dict() -> Dictionary:
	return {"class_id": class_id, "level": level, "xp": xp, "gold": gold, "fragments": fragments,
		"potions": potions, "inventory": inventory, "equipment": equipment, "stash": stash, "talents": talents,
		"max_difficulty": max_difficulty, "dungeons_cleared": dungeons_cleared, "next_item_id": next_item_id,
		"resources": resources, "discovered": discovered, "campaign": campaign}


func save_game() -> void:
	if class_id == "":
		return
	SaveService.save_profile(to_dict())


func load_game() -> void:
	var d := SaveService.load_profile()
	if d.is_empty():
		return
	class_id = str(d.get("class_id", ""))
	if not GameData.CLASSES.has(class_id):
		class_id = ""
		return
	level = int(d.get("level", 1))
	xp = int(d.get("xp", 0))
	gold = int(d.get("gold", 0))
	fragments = int(d.get("fragments", 0))
	potions = int(d.get("potions", 3))
	inventory = []
	for it in d.get("inventory", []):
		inventory.append(ItemFactory.sanitize(it))
	stash = []
	for it in d.get("stash", []):
		stash.append(ItemFactory.sanitize(it))
	equipment = {}
	var eq: Dictionary = d.get("equipment", {})
	for slot in eq:
		equipment[slot] = ItemFactory.sanitize(eq[slot])
	talents = {}
	var tl: Dictionary = d.get("talents", {})
	for k in tl:
		talents[k] = int(tl[k])
	max_difficulty = int(d.get("max_difficulty", 0))
	dungeons_cleared = int(d.get("dungeons_cleared", 0))
	next_item_id = int(d.get("next_item_id", 1))
	resources = {"wood": 0, "ore": 0, "herb": 0}
	var rs: Dictionary = d.get("resources", {})
	for k in rs:
		resources[k] = int(rs[k])
	discovered = []
	for z in d.get("discovered", []):
		if GameData.ZONES.has(str(z)):
			discovered.append(str(z))
	campaign = Campaign.sanitize(d.get("campaign"))


func delete_character() -> void:
	SaveService.delete_save()
	class_id = ""
	inventory = []
	equipment = {}
	talents = {}
