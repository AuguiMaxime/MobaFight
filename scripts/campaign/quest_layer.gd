class_name QuestLayer
extends Node3D
## Tout ce que la campagne pose dans le monde chargé : personnages, objets à ramasser ou à utiliser,
## patrouilles, défenses, boss de l'histoire et entrées des donjons de l'histoire.

const INTERACT_RANGE := 2.6
const DEFEND_START := 8.0
const DEFEND_LEAVE := 30.0
const WAKE_DIST := 38.0            # au-delà, les gardes dorment
const PATROL_RESPAWN := 10.0
const BOSS_INTRO_DIST := 11.0

var zone_id := ""                  # "" dans un donjon
var dungeon_quest := ""            # quête dont ce donjon est l'étape
var npcs: Array = []
var focus: Dictionary = {}         # action proposée au joueur : {text, cb}
var _steps := {}                   # quest_id -> {key, root, step, objects, groups, defend, boss, entry}
var _sleep_t := 0.0
var _channel: Dictionary = {}      # utilisation en cours : {obj, t}
var _ring: MeshInstance3D
var _gate_boss: Boss               # boss qui attend la fin de son introduction
var _gate_step: Dictionary = {}
var _gate_key := ""


func _ready() -> void:
	Campaign.changed.connect(refresh)
	_ring = Fx.disc(1.0, UiKit.GOLD, 0.45)
	_ring.visible = false
	add_child(_ring)
	if dungeon_quest != "":
		_setup_dungeon()


func world() -> Node3D:
	return get_parent()


# ------------------------------------------------------------------ Lieux
func place(at: String) -> Vector3:
	var w := world()
	if w is Region:
		var r := w as Region
		if at.begins_with("spot:"):
			return r.quest_spots[int(at.substr(5)) % r.quest_spots.size()]
		if at == "outpost":
			return r.outpost_pos + Vector3(-2.5, 0, 5.0)
		return r.quest_arena
	return Story.TOWN_SPOTS["dungeon"]


func npc_pos(npc: String) -> Vector3:
	for n in npcs:
		if is_instance_valid(n) and n.id == npc:
			return n.global_position
	return Vector3.INF


# ------------------------------------------------------------------ Mise à jour selon l'avancement
func refresh() -> void:
	if zone_id == "" or not is_inside_tree():
		return
	_refresh_steps()
	_refresh_npcs()


func _refresh_npcs() -> void:
	var want := {}
	for pl in Story.PLACES:
		if pl["zone"] != zone_id:
			continue
		if not Campaign.reached(pl.get("from", "")):
			continue
		if pl.has("until") and Campaign.reached(pl["until"]):
			continue
		if pl.has("flag") and not Campaign.has_flag(pl["flag"]):
			continue
		var base := Vector3.ZERO
		if world() is Region:
			base = (world() as Region).outpost_pos
		want[pl["npc"]] = {"pos": base + pl["pos"], "face": pl.get("face", base)}
	for q in Story.SIDE:
		if q["zone"] == zone_id and world() is Region:
			var o := (world() as Region).outpost_pos
			want[q["giver"]] = {"pos": o + Story.GIVER_POS, "face": o}
	for q in Campaign.active_quests():
		var st := Campaign.current_step(q)
		if st.get("type", "") == "talk" and st["zone"] == zone_id and not want.has(st["npc"]):
			want[st["npc"]] = {"pos": place(st.get("at", "outpost")), "face": Vector3.INF}
	for n in npcs.duplicate():
		if want.has(n.id):
			want.erase(n.id)
			n.refresh()
		elif _keep_npc(n):
			n.refresh()
		else:
			npcs.erase(n)
			n.queue_free()
	for id in want:
		var n := Npc.new()
		n.id = id
		n.zone = zone_id
		n.position = want[id]["pos"]
		n.look_at_pos = want[id]["face"]
		add_child(n)
		npcs.append(n)


## Un personnage venu pour une conversation reste sur place jusqu'au prochain chargement de la zone.
func _keep_npc(n: Npc) -> bool:
	for pl in Story.PLACES:
		if pl["npc"] == n.id and pl["zone"] == zone_id:
			return false
	return true


func _refresh_steps() -> void:
	var alive_keys := {}
	for q in Campaign.active_quests():
		var st := Campaign.current_step(q)
		if st.is_empty() or st.get("zone", "") != zone_id:
			continue
		var key := "%s:%d" % [q["id"], int(Campaign.progress(q["id"])["step"])]
		alive_keys[q["id"]] = key
		if not _steps.has(q["id"]) or _steps[q["id"]]["key"] != key:
			_drop_step(q["id"])
			_build_step(q, st, key)
	for id in _steps.keys():
		if not alive_keys.has(id):
			_drop_step(id)


func _drop_step(quest_id: String) -> void:
	if not _steps.has(quest_id):
		return
	var s: Dictionary = _steps[quest_id]
	if not _channel.is_empty() and _channel["quest"] == quest_id:
		_channel = {}
	_steps.erase(quest_id)
	(s["root"] as Node).queue_free()


func _build_step(q: Dictionary, st: Dictionary, key: String) -> void:
	var root := Node3D.new()
	add_child(root)
	var s := {"key": key, "quest": q["id"], "root": root, "step": st, "objects": [], "groups": [], "level": _level(q)}
	_steps[q["id"]] = s
	var used: Array = Campaign.progress(q["id"])["spots"]
	match st["type"]:
		"pickup", "use":
			for i in int(st["n"]):
				var spot := int(st.get("from", 0)) + i
				if used.has(i):
					continue
				var pos := place("spot:%d" % spot)
				var o := {"i": i, "pos": pos, "node": QuestProps.build(st["object"], root, pos), "group": null}
				if st.has("guards"):
					o["group"] = _spawn_group(s, pos, st["guards"], bool(st.get("elite", false)))
				if st.get("elite", false):
					(o["node"] as Node3D).visible = false
				s["objects"].append(o)
		"kill":
			if st.has("mobs"):
				for i in 3:
					_spawn_group(s, place("spot:%d" % (int(st.get("from", 0)) + i)), st["mobs"] + [st["mobs"][0]], false)
		"defend":
			s["defend"] = {"pos": place(st["at"]), "wave": 0, "on": false, "enemies": []}
			QuestProps.beacon(root, s["defend"]["pos"], Color(1.0, 0.55, 0.2), "Tenir la position", DEFEND_START)
		"boss":
			var pos := place("arena")
			QuestProps.arena(root, pos)
			_spawn_region_boss(s, q, st, pos)
		"dungeon":
			var pos := place("arena")
			s["entry"] = pos
			QuestProps.story_portal(root, pos, st["title"])


## Niveau des ennemis de quête : celui de la quête, sans jamais être trivial pour le héros.
func _level(q: Dictionary) -> int:
	var lvl: int = q["level"]
	return clampi(GameState.level, lvl, lvl + 3)


# ------------------------------------------------------------------ Ennemis de quête
func _spawn_enemy(kind: String, lvl: int, pos: Vector3, home: Vector3, elite := false, leash := Region.LEASH) -> Enemy:
	var e := SpecialEnemy.make(kind)
	e.setup(kind, lvl, 0, elite)
	e.position = pos + Vector3(0, 0.5, 0)
	e.rotation.y = randf() * TAU
	e.home = home
	e.leash = leash
	world().add_child(e)
	e.died.connect(world()._on_enemy_died)
	return e


func _spawn_group(s: Dictionary, pos: Vector3, kinds: Array, elite_first: bool) -> Dictionary:
	var g := {"pos": pos, "kinds": kinds, "elite": elite_first, "enemies": [], "respawn": PATROL_RESPAWN}
	for i in kinds.size():
		var a := TAU * i / kinds.size() + 0.6
		g["enemies"].append(_spawn_enemy(kinds[i], s["level"], pos + Vector3(cos(a), 0, sin(a)) * 2.6, pos, elite_first and i == 0))
	s["groups"].append(g)
	return g


static func alive_count(list: Array) -> int:
	var n := 0
	for e in list:
		if is_instance_valid(e) and (e as Enemy).alive:
			n += 1
	return n


# ------------------------------------------------------------------ Boss
func _hold_boss(b: Boss, step: Dictionary, key: String) -> void:
	_gate_boss = b
	_gate_step = step
	_gate_key = key
	b.targetable = false
	b.set_physics_process(false)


func _spawn_region_boss(s: Dictionary, q: Dictionary, st: Dictionary, pos: Vector3) -> void:
	var b := StoryBoss.new()
	b.setup(st["boss"], s["level"], 0, false)
	b.position = pos + Vector3(0, 0.5, 0)
	b.home = pos
	b.leash = 28.0
	world().add_child(b)
	b.died.connect(world()._on_enemy_died)
	b.died.connect(func(_a): Campaign.complete_step(q["id"]))
	s["boss"] = b
	_hold_boss(b, st, s["key"])


func _setup_dungeon() -> void:
	var d := world() as Dungeon
	if d == null or d.boss == null:
		return
	var q := Story.quest(dungeon_quest)
	var st := Campaign.current_step(q)
	d.boss.died.connect(func(_a): Campaign.complete_step(dungeon_quest))
	_hold_boss(d.boss, st, dungeon_quest + st.get("boss", ""))


func _tick_boss_gate(pp: Vector3) -> void:
	if _gate_boss == null:
		return
	if not is_instance_valid(_gate_boss):
		_gate_boss = null
		return
	if Combat.flat_dist(pp, _gate_boss.global_position) > BOSS_INTRO_DIST:
		return
	var b := _gate_boss
	_gate_boss = null
	b.face_dir(pp - b.global_position)
	var wake := func(_f: String):
		if is_instance_valid(b):
			b.targetable = true
			b.aggro = true
			b.set_physics_process(true)
	if Campaign.intro_seen.has(_gate_key) or not _gate_step.has("intro"):
		wake.call("")
	else:
		Campaign.intro_seen[_gate_key] = true
		Campaign.play(_gate_step["intro"], wake)


# ------------------------------------------------------------------ Boucle
func _process(delta: float) -> void:
	focus = {}
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var p: Player = players[0]
	if not p.alive:
		_ring.visible = false
		return
	var pp := p.global_position
	_tick_boss_gate(pp)
	_sleep_t -= delta
	var tick := _sleep_t <= 0.0
	if tick:
		_sleep_t = 0.5
	# Copie : terminer une étape modifie _steps pendant la boucle.
	for id in _steps.keys():
		if _steps.has(id):
			_tick_step(_steps[id], delta, pp, tick)
	_tick_channel(delta, p)
	if focus.is_empty():
		var best := Npc.TALK_RANGE
		for n in npcs:
			var d := Combat.flat_dist(pp, n.global_position)
			if d < best:
				best = d
				var npc: Npc = n
				focus = {"text": "Parler à %s" % Story.speaker_name(npc.id), "cb": func(): Campaign.talk(npc.id, zone_id)}


func _tick_step(s: Dictionary, delta: float, pp: Vector3, tick: bool) -> void:
	var st: Dictionary = s["step"]
	if tick:
		for g in s["groups"]:
			for e in g["enemies"]:
				if is_instance_valid(e) and (e as Enemy).alive:
					(e as Enemy).set_physics_process(Combat.flat_dist(pp, (e as Enemy).global_position) < WAKE_DIST)
	match st["type"]:
		"kill":
			for g in s["groups"]:
				if alive_count(g["enemies"]) == 0:
					g["respawn"] -= delta
					if g["respawn"] <= 0.0 and Combat.flat_dist(pp, g["pos"]) > 14.0:
						s["groups"].erase(g)
						_spawn_group(s, g["pos"], g["kinds"], g["elite"])
						return
		"pickup":
			for o in s["objects"]:
				if not (o["node"] as Node3D).visible:
					if alive_count(o["group"]["enemies"]) == 0:
						(o["node"] as Node3D).visible = true
						Fx.flash(o["pos"] + Vector3(0, 1, 0), UiKit.GOLD, 2.5, 0.3)
					continue
				if Combat.flat_dist(pp, o["pos"]) < 1.8:
					s["objects"].erase(o)
					(o["node"] as Node).queue_free()
					Fx.text(o["pos"] + Vector3(0, 2.2, 0), "+1 %s" % st["item"], UiKit.GOLD)
					Fx.embers(o["pos"] + Vector3(0, 0.6, 0), UiKit.GOLD, 14, 0.7)
					Campaign.add_progress(s["quest"], 1, o["i"])
					return
		"use":
			for o in s["objects"]:
				if Combat.flat_dist(pp, o["pos"]) < INTERACT_RANGE and _channel.is_empty():
					if o["group"] != null and alive_count(o["group"]["enemies"]) > 0:
						focus = {"text": "Gardes à éliminer : %d" % alive_count(o["group"]["enemies"]), "cb": Callable()}
					else:
						var obj: Dictionary = o
						var quest: String = s["quest"]
						focus = {"text": st["verb"], "cb": func(): _channel = {"obj": obj, "quest": quest, "t": 0.0}}
					return
		"dungeon":
			if Combat.flat_dist(pp, s["entry"]) < 3.2:
				var quest: String = s["quest"]
				var pos: Vector3 = s["entry"]
				focus = {"text": "Entrer : %s" % st["title"], "cb": func(): Campaign.dungeon_requested.emit(quest, pos)}
		"defend":
			_tick_defend(s, pp)


## Utiliser un objet : rester à côté une seconde.
func _tick_channel(delta: float, p: Player) -> void:
	if _channel.is_empty():
		_ring.visible = false
		return
	var o: Dictionary = _channel["obj"]
	if Combat.flat_dist(p.global_position, o["pos"]) > INTERACT_RANGE + 0.6 or not _steps.has(_channel["quest"]):
		_channel = {}
		return
	_channel["t"] += delta
	_ring.visible = true
	_ring.global_position = o["pos"] + Vector3(0, 0.08, 0)
	_ring.scale = Vector3.ONE * lerpf(0.4, 2.2, _channel["t"])
	if _channel["t"] < 1.0:
		return
	var s: Dictionary = _steps[_channel["quest"]]
	var st: Dictionary = s["step"]
	_channel = {}
	s["objects"].erase(o)
	QuestProps.used(st["object"], o["node"], world())
	# « each » : une réplique par objet, dans l'ordre où on les utilise.
	var idx := int(Campaign.progress(s["quest"])["count"])
	if st.has("each") and idx < st["each"].size():
		Campaign.play(st["each"][idx])
	Campaign.add_progress(s["quest"], 1, o["i"])


func _tick_defend(s: Dictionary, pp: Vector3) -> void:
	var d: Dictionary = s["defend"]
	var st: Dictionary = s["step"]
	var pos: Vector3 = d["pos"]
	var dist := Combat.flat_dist(pp, pos)
	if not d["on"]:
		if dist < DEFEND_START:
			d["on"] = true
			d["wave"] = 0
			_next_wave(s)
		return
	if dist > DEFEND_LEAVE:
		d["on"] = false
		for e in d["enemies"]:
			if is_instance_valid(e):
				(e as Node).queue_free()
		d["enemies"] = []
		Events.notify("Position abandonnée : revenez la défendre", Color(1, 0.5, 0.4))
		return
	if alive_count(d["enemies"]) > 0:
		return
	if d["wave"] >= int(st["waves"]):
		Fx.explosion(pos, 3.0, UiKit.FLAME, 1.0)
		Campaign.complete_step(s["quest"])
	else:
		_next_wave(s)


func _next_wave(s: Dictionary) -> void:
	var d: Dictionary = s["defend"]
	var st: Dictionary = s["step"]
	d["wave"] += 1
	d["enemies"] = []
	var last: bool = d["wave"] >= int(st["waves"])
	Events.notify("Dernière vague !" if last else "Vague %d / %d" % [d["wave"], int(st["waves"])], Color(1, 0.55, 0.3))
	var mobs: Array = st["mobs"]
	var count := mini(3 + int(d["wave"]), 7)
	for i in count:
		var a := TAU * i / count + randf_range(-0.2, 0.2)
		var sp: Vector3 = d["pos"] + Vector3(cos(a), 0, sin(a)) * 9.0
		var e := _spawn_enemy(mobs[i % mobs.size()], s["level"], sp, d["pos"], last and i == 0, DEFEND_LEAVE)
		e.aggro = true
		d["enemies"].append(e)
		Fx.ring(sp, 1.4, Color(1, 0.35, 0.15), 0.5)


# ------------------------------------------------------------------ Guidage
## Position de l'objectif le plus proche du joueur pour cette étape (INF si aucun).
func target_pos(quest_id: String, st: Dictionary) -> Vector3:
	var players := get_tree().get_nodes_in_group("player")
	var pp: Vector3 = players[0].global_position if not players.is_empty() else Vector3.ZERO
	var list: Array = []
	var s: Dictionary = _steps.get(quest_id, {})
	match st["type"]:
		"talk", "return":
			return npc_pos(st["npc"])
		"pickup", "use":
			for o in s.get("objects", []):
				list.append(o["pos"])
		"kill", "camps":
			for g in s.get("groups", []):
				if alive_count(g["enemies"]) > 0:
					list.append(g["pos"])
			if not st.has("mobs") and world() is Region:
				for c in (world() as Region).camps:
					if not c["cleared"]:
						list.append(c["pos"])
		"defend":
			if s.has("defend"):
				list.append(s["defend"]["pos"])
		"world_boss":
			if world() is Region:
				list.append((world() as Region).boss_pos)
		_:
			list.append(place("arena"))
	var best := Vector3.INF
	for p in list:
		if best == Vector3.INF or Combat.flat_dist(pp, p) < Combat.flat_dist(pp, best):
			best = p
	return best
