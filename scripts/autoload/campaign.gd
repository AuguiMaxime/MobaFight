extends Node
## Progression de la campagne : quêtes principales et secondaires, drapeaux de choix, récompenses,
## file d'attente des dialogues. Les données sont dans Story, les objets du monde dans QuestLayer.
## L'état vit dans GameState.campaign (sauvegardé avec le profil).

signal changed
signal quest_finished(quest_id: String)
signal dungeon_requested(quest_id: String, pos: Vector3)

const XP_SHARE := 0.8          # part de l'XP du niveau suivant donnée par la quête principale
const SIDE_XP_SHARE := 0.45

var auto_skip := false          # tests : passe les dialogues sans interface
var auto_choice := 0            # tests : choix pris quand auto_skip est actif
var ui: Node                    # Hud : affiche dialogues et écrans d'histoire
var layer: QuestLayer           # objets de quête du monde chargé
var zone_id := ""               # zone chargée ("" dans un donjon)
var intro_seen := {}            # combats de boss dont l'introduction a déjà été jouée
var _queue: Array = []
var _busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.camp_cleared.connect(_on_camp_cleared)


static func fresh_state() -> Dictionary:
	return {"main": 0, "progress": {}, "side_done": [], "flags": [], "tracked": "", "started": false, "act": 0}


## Remet les types d'origine après un aller-retour JSON (les entiers deviennent des flottants).
static func sanitize(raw) -> Dictionary:
	var s := fresh_state()
	if typeof(raw) != TYPE_DICTIONARY:
		return s
	var d: Dictionary = raw
	s["main"] = clampi(int(d.get("main", 0)), 0, Story.MAIN.size())
	s["act"] = int(d.get("act", 0))
	s["started"] = bool(d.get("started", false))
	s["tracked"] = str(d.get("tracked", ""))
	for f in d.get("flags", []):
		s["flags"].append(str(f))
	for q in d.get("side_done", []):
		s["side_done"].append(str(q))
	var pr = d.get("progress", {})
	if typeof(pr) == TYPE_DICTIONARY:
		for q in pr:
			var quest := Story.quest(str(q))
			if quest.is_empty():
				continue
			var spots: Array = []
			for n in pr[q].get("spots", []):
				spots.append(int(n))
			s["progress"][str(q)] = {"step": clampi(int(pr[q].get("step", 0)), 0, quest["steps"].size()),
				"count": int(pr[q].get("count", 0)), "spots": spots}
	return s


func state() -> Dictionary:
	return GameState.campaign


func reset_session() -> void:
	_queue.clear()
	_busy = false
	intro_seen.clear()
	layer = null


# ------------------------------------------------------------------ Lecture de l'état
func main_index() -> int:
	return int(state()["main"])


func finished() -> bool:
	return main_index() >= Story.MAIN.size()


func main_quest() -> Dictionary:
	return {} if finished() else Story.MAIN[main_index()]


## Vrai si la campagne a atteint cette quête principale ("" = toujours).
func reached(quest_id: String) -> bool:
	return quest_id == "" or main_index() >= Story.index_of(quest_id)


func has_flag(f: String) -> bool:
	return state()["flags"].has(f)


func set_flag(f: String) -> void:
	if not has_flag(f):
		state()["flags"].append(f)


## Avancement d'une quête, en lecture (début de quête si elle n'est pas commencée).
func progress(quest_id: String) -> Dictionary:
	return state()["progress"].get(quest_id, {"step": 0, "count": 0, "spots": []})


## Avancement modifiable : crée l'entrée au besoin.
func _open_progress(quest_id: String) -> Dictionary:
	if not state()["progress"].has(quest_id):
		state()["progress"][quest_id] = progress(quest_id)
	return state()["progress"][quest_id]


func side_active(quest_id: String) -> bool:
	return state()["progress"].has(quest_id) and not state()["side_done"].has(quest_id)


func side_done(quest_id: String) -> bool:
	return state()["side_done"].has(quest_id)


## Quêtes en cours : la principale d'abord, puis les secondaires acceptées.
func active_quests() -> Array:
	var out: Array = []
	if not finished():
		out.append(main_quest())
	for q in Story.SIDE:
		if side_active(q["id"]):
			out.append(q)
	return out


func is_main(quest_id: String) -> bool:
	return Story.index_of(quest_id) >= 0


## Étape en cours ; pour une quête secondaire terminée : retour chez le donneur.
func current_step(q: Dictionary) -> Dictionary:
	if q.is_empty():
		return {}
	var i: int = progress(q["id"])["step"]
	if i < q["steps"].size():
		return q["steps"][i]
	if q.has("giver"):
		return {"type": "return", "zone": q["zone"], "npc": q["giver"], "text": "Retourner voir %s" % Story.speaker_name(q["giver"])}
	return {}


static func need(step: Dictionary) -> int:
	return int(step.get("n", 1)) if step.get("type", "") in ["kill", "camps", "pickup", "use"] else 1


func step_text(q: Dictionary) -> String:
	var st := current_step(q)
	if st.is_empty():
		return ""
	var n := need(st)
	var t: String = st["text"]
	if n > 1:
		t += "  (%d/%d)" % [mini(int(progress(q["id"])["count"]), n), n]
	return t


func tracked_quest() -> Dictionary:
	var id: String = state()["tracked"]
	if id != "" and side_active(id):
		return Story.quest(id)
	if not finished():
		return main_quest()
	var act := active_quests()
	return act[0] if not act.is_empty() else {}


func track(quest_id: String) -> void:
	state()["tracked"] = "" if is_main(quest_id) else quest_id
	GameState.save_game()
	changed.emit()


# ------------------------------------------------------------------ Démarrage
## Appelé après chaque chargement de monde.
func world_loaded(world: Node3D, zone: String, dungeon_quest := "") -> void:
	zone_id = zone
	layer = QuestLayer.new()
	layer.zone_id = zone
	layer.dungeon_quest = dungeon_quest
	world.add_child(layer)
	var s := state()
	if not s["started"]:
		s["started"] = true
		_enqueue({"kind": "screen", "pages": Story.PROLOGUE, "title": Story.TITLE})
	# Si le jeu a été fermé pendant le choix du duel, Kaël est épargné.
	if (reached("m11") or (reached("m10") and int(progress("m10")["step"]) > 0)) and not has_flag("kael_mort"):
		set_flag("kael_epargne")
	_announce_act()
	changed.emit()


func _announce_act() -> void:
	if finished():
		return
	var act: int = main_quest()["act"]
	if int(state()["act"]) >= act:
		return
	state()["act"] = act
	var a: Dictionary = Story.ACTS[act]
	_enqueue({"kind": "screen", "pages": [a["text"]], "title": "Acte %s" % ["", "I", "II", "III", "IV", "V", "VI"][act], "sub": a["name"]})


# ------------------------------------------------------------------ File de dialogues
## delay : secondes à attendre avant l'affichage (laisse voir la mort d'un boss, par exemple).
func play(lines: Array, on_done := Callable(), delay := 0.0) -> void:
	_enqueue({"kind": "dialogue", "lines": lines, "cb": on_done, "at": Time.get_ticks_msec() + int(delay * 1000.0)})


func busy() -> bool:
	return _busy or not _queue.is_empty()


func _enqueue(item: Dictionary) -> void:
	_queue.append(item)
	if auto_skip:
		_pump()


func _process(_delta: float) -> void:
	_pump()


func _pump() -> void:
	if _busy or _queue.is_empty():
		return
	if not auto_skip and (ui == null or not is_instance_valid(ui) or not ui.can_show_story()):
		return
	if not auto_skip and int(_queue[0].get("at", 0)) > Time.get_ticks_msec():
		return
	var it: Dictionary = _queue.pop_front()
	_busy = true
	if auto_skip:
		var flag := ""
		for l in it.get("lines", []):
			if l is Dictionary:
				flag = l["choice"][mini(auto_choice, l["choice"].size() - 1)][1]
				_choose(flag)
		_finish_item(it, flag)
	elif it["kind"] == "dialogue":
		ui.show_dialogue(it["lines"], func(flag: String): _finish_item(it, flag))
	else:
		ui.show_screen(it, func(): _finish_item(it, ""))


func _finish_item(it: Dictionary, flag: String) -> void:
	_busy = false
	var cb: Callable = it.get("cb", Callable())
	if cb.is_valid():
		cb.call(flag)


## Drapeau d'un choix ; ceux qui commencent par « _ » ne sont pas gardés.
func _choose(flag: String) -> void:
	if not flag.begins_with("_"):
		set_flag(flag)
		GameState.save_game()


## Une réplique est-elle visible avec les choix faits jusqu'ici ?
func line_visible(line) -> bool:
	if line is Dictionary or line.size() < 3:
		return true
	var c: String = line[2]
	return not has_flag(c.substr(1)) if c.begins_with("!") else has_flag(c)


# ------------------------------------------------------------------ Avancement
## Ajoute du progrès à l'étape en cours. spot = objet de quête utilisé (pour ne pas le compter deux fois).
func add_progress(quest_id: String, amount := 1, spot := -1) -> void:
	var q := Story.quest(quest_id)
	var st := current_step(q)
	if st.is_empty() or st["type"] == "return":
		return
	var p := _open_progress(quest_id)
	if spot >= 0:
		if p["spots"].has(spot):
			return
		p["spots"].append(spot)
	p["count"] = int(p["count"]) + amount
	if int(p["count"]) >= need(st):
		complete_step(quest_id)
	else:
		GameState.save_game()
		changed.emit()


## Termine l'étape en cours. Le dialogue de fin d'une étape de combat se joue après coup.
func complete_step(quest_id: String) -> void:
	var q := Story.quest(quest_id)
	var st := current_step(q)
	if st.is_empty():
		return
	var p := _open_progress(quest_id)
	p["step"] = int(p["step"]) + 1
	p["count"] = 0
	p["spots"] = []
	if st["type"] != "talk" and st.has("say"):
		play(st["say"], Callable(), 1.5)
	if int(p["step"]) >= q["steps"].size() and is_main(quest_id):
		_finish_main(q)
	else:
		if current_step(q)["type"] == "return":
			Events.notify("Objectif atteint : %s" % current_step(q)["text"].to_lower(), Color(1, 0.85, 0.4))
		else:
			Events.notify("Objectif : %s" % current_step(q)["text"], Color(1, 0.85, 0.5))
	GameState.save_game()
	changed.emit()


func _finish_main(q: Dictionary) -> void:
	state()["main"] = main_index() + 1
	state()["progress"].erase(q["id"])
	_reward(q)
	if finished():
		_epilogue()
	else:
		_announce_act()


func _epilogue() -> void:
	GameState.max_difficulty = maxi(GameState.max_difficulty, 1)
	var end_flag := "fin_nuit" if has_flag("fin_nuit") else "fin_flamme"
	var kael := "kael_mort" if has_flag("kael_mort") else "kael_epargne"
	_enqueue({"kind": "screen", "title": "Épilogue", "pages": [Story.EPILOGUE_COMMON, Story.EPILOGUE[end_flag],
		Story.EPILOGUE[kael], Story.EPILOGUE["end"]]})


func quest_xp(q: Dictionary) -> int:
	var lvl: int = q["level"]
	var i := Story.index_of(q["id"])
	if i < 0:
		return int(GameData.xp_for_level(lvl) * SIDE_XP_SHARE)
	# De quoi passer du niveau de cette quête à celui de la suivante, les combats font le reste.
	var next: int = Story.MAIN[i + 1]["level"] if i + 1 < Story.MAIN.size() else lvl + 1
	var total := 0
	for l in range(lvl, next):
		total += GameData.xp_for_level(l)
	return int(maxf(total, GameData.xp_for_level(lvl) * 0.5) * XP_SHARE)


func _reward(q: Dictionary) -> void:
	var r: Dictionary = q["reward"]
	var parts := ["+%d XP" % quest_xp(q)]
	if r.has("gold"):
		GameState.add_gold(int(r["gold"]))
		parts.append("+%d or" % int(r["gold"]))
	if r.has("potions"):
		GameState.potions = mini(GameData.POTION_MAX, GameState.potions + int(r["potions"]))
		parts.append("+%d potions" % int(r["potions"]))
	for k in r.get("resources", {}):
		GameState.add_resource(k, int(r["resources"][k]))
		parts.append("+%d %s" % [int(r["resources"][k]), String(GameData.RESOURCES[k]["name"]).to_lower()])
	Events.quest_completed.emit(q["name"])
	Events.notify("Quête accomplie : %s  (%s)" % [q["name"], ", ".join(parts)], Color(1, 0.85, 0.4))
	if r.has("item"):
		var it: Dictionary = r["item"]
		var item := ItemFactory.create_item(maxi(GameState.level, int(q["level"])) + 1, int(it["rarity"]), it["slot"])
		if it.has("name"):
			item["name"] = it["name"]
		# Sac plein : l'objet attend dans le coffre, il n'est jamais perdu.
		if GameState.inventory.size() < GameData.INVENTORY_SIZE:
			GameState.add_item(item)
			Events.notify("Reçu : %s" % item["name"], ItemFactory.rarity_color(item))
		else:
			GameState.stash.append(item)
			Events.notify("Sac plein : %s envoyé au coffre" % item["name"], ItemFactory.rarity_color(item))
	GameState.add_xp(quest_xp(q))
	quest_finished.emit(q["id"])


# ------------------------------------------------------------------ Événements du monde
func _on_enemy_killed(e: Enemy) -> void:
	var here := zone_id
	for q in active_quests():
		var st := current_step(q)
		if st.get("zone", "") != here:
			continue
		match st["type"]:
			"kill":
				if not st.has("faction") or e.kdef.get("faction", "") == st["faction"]:
					add_progress(q["id"])
			"world_boss":
				if e.is_boss and e.kind == GameData.zone_def(here).get("world_boss", ""):
					add_progress(q["id"])


func _on_camp_cleared(zone: String) -> void:
	for q in active_quests():
		var st := current_step(q)
		if st.get("zone", "") == zone and st["type"] == "camps":
			add_progress(q["id"])


# ------------------------------------------------------------------ Personnages
## Quête secondaire proposée ou suivie par ce personnage dans cette zone.
func _side_of(npc: String, zone: String) -> Dictionary:
	for q in Story.SIDE:
		if q["giver"] == npc and q["zone"] == zone:
			return q
	return {}


func _talk_quest(npc: String, zone: String) -> Dictionary:
	for q in active_quests():
		var st := current_step(q)
		if st.get("type", "") == "talk" and st["npc"] == npc and st["zone"] == zone:
			return q
	return {}


## Symbole au-dessus d'un personnage : "!" (à voir), "?" (récompense), "+" (quête secondaire), "" (rien).
func npc_marker(npc: String, zone: String) -> String:
	if not _talk_quest(npc, zone).is_empty():
		return "!"
	var side := _side_of(npc, zone)
	if side.is_empty() or side_done(side["id"]):
		return ""
	if not side_active(side["id"]):
		return "+"
	return "?" if current_step(side)["type"] == "return" else ""


func talk(npc: String, zone: String) -> void:
	if busy():
		return
	var tq := _talk_quest(npc, zone)
	if not tq.is_empty():
		play(tq["steps"][int(progress(tq["id"])["step"])]["say"], func(_f: String): complete_step(tq["id"]))
		return
	var side := _side_of(npc, zone)
	if not side.is_empty() and not side_done(side["id"]):
		if not side_active(side["id"]):
			var lines: Array = side["offer"].duplicate()
			lines.append({"choice": [["J'accepte", "_oui"], ["Plus tard", "_non"]]})
			play(lines, func(f: String):
				if f == "_oui":
					accept(side["id"]))
			return
		if current_step(side)["type"] == "return":
			play(side["done"], func(_f: String): _finish_side(side))
			return
	play([[npc, idle_line(npc, zone)]])


func idle_line(npc: String, zone: String) -> String:
	var text := ""
	for pl in Story.PLACES:
		if pl["npc"] == npc and pl["zone"] == zone:
			for l in pl.get("idle", []):
				if reached(l[1]):
					text = l[0]
	if text == "":
		text = Story.GIVER_IDLE.get(npc, "…")
	return text


func accept(quest_id: String) -> void:
	_open_progress(quest_id)
	var q := Story.quest(quest_id)
	Events.notify("Nouvelle quête : %s" % q["name"], Color(0.6, 0.85, 1.0))
	GameState.save_game()
	changed.emit()


func _finish_side(q: Dictionary) -> void:
	state()["side_done"].append(q["id"])
	state()["progress"].erase(q["id"])
	if state()["tracked"] == q["id"]:
		state()["tracked"] = ""
	_reward(q)
	GameState.save_game()
	changed.emit()


# ------------------------------------------------------------------ Guidage
## Première zone à traverser pour aller de from à to (chemin le plus court sur la carte).
func next_hop(from: String, to: String) -> String:
	if from == to or not GameData.ZONES.has(from):
		return ""
	var prev := {from: ""}
	var todo := [from]
	while not todo.is_empty():
		var cur: String = todo.pop_front()
		if cur == to:
			while prev[cur] != from:
				cur = prev[cur]
			return cur
		for d in GameData.ZONES[cur]["links"]:
			var o: String = GameData.ZONES[cur]["links"][d]
			if not prev.has(o):
				prev[o] = cur
				todo.append(o)
	return ""


## Où aller pour la quête suivie : {pos, label} dans le monde chargé, ou {} s'il n'y a rien à montrer.
func guide() -> Dictionary:
	var q := tracked_quest()
	if q.is_empty() or layer == null or not is_instance_valid(layer):
		return {}
	if zone_id == "":
		return {}
	var st := current_step(q)
	if st.is_empty():
		return {}
	if st["zone"] == zone_id:
		var pos := layer.target_pos(q["id"], st)
		return {} if pos == Vector3.INF else {"pos": pos, "label": ""}
	var hop := next_hop(zone_id, st["zone"])
	var gates: Dictionary = layer.get_parent().get("gates")
	for dir in gates:
		if gates[dir]["zone"] == hop:
			return {"pos": gates[dir]["pos"], "label": GameData.zone_def(hop)["name"]}
	return {}
