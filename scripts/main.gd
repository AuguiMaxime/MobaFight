extends Node
## Point d'entrée : enchaîne choix de classe, ville et donjons.

var current_world: Node3D
var cam: CameraRig
var hud: Hud
var player: Player
var class_select: ClassSelect
var sun: DirectionalLight3D
var env: Environment
var _dungeon_difficulty := 0
var current_zone := GameData.CAPITAL   # zone du monde ouvert où se trouve le joueur
var _dungeon_from := ""                # zone d'où l'on est entré dans le donjon
var _rift_pos := Vector3.INF           # faille ou donjon de l'histoire : point de retour
var _rift := false
var _story_quest := ""                 # donjon de la campagne : quête en cours


func _ready() -> void:
	_setup_environment()
	cam = CameraRig.new()
	add_child(cam)
	hud = Hud.new()
	add_child(hud)
	hud.go_town.connect(go_town)
	hud.go_dungeon.connect(go_dungeon)
	hud.new_character.connect(_on_new_character)
	hud.teleport.connect(func(z: String): go_zone(z, "tp"))
	Campaign.ui = hud
	Campaign.dungeon_requested.connect(go_story)
	Events.player_died.connect(_on_player_died)
	Events.dungeon_exit_reached.connect(_on_dungeon_exit)
	if GameState.has_character():
		go_town()
	else:
		_show_class_select()


func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.035, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.7, 0.8)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_strength = 1.0
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.95
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_enabled = true
	env.fog_light_color = Color(0.12, 0.06, 0.04)
	env.fog_density = 0.012
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.06
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 35.0
	add_child(sun)


func _show_class_select() -> void:
	hud.visible = false
	class_select = ClassSelect.new()
	add_child(class_select)
	class_select.chosen.connect(func(cid: String):
		GameState.new_character(cid)
		class_select.queue_free()
		class_select = null
		hud.visible = true
		go_town())


func go_town(from := "") -> void:
	current_zone = GameData.CAPITAL
	_load_world.call_deferred("town", 0, from)


## Voyage vers une zone du monde ouvert (ou la capitale).
func go_zone(zone_id: String, from := "") -> void:
	if GameData.zone_def(zone_id)["kind"] == "town":
		go_town(from)
		return
	current_zone = zone_id
	_load_world.call_deferred("zone", 0, from)


## Faille instable : petit donjon éphémère au butin doublé.
func go_rift(pos: Vector3) -> void:
	_dungeon_from = current_zone
	_rift_pos = pos
	_rift = true
	_story_quest = ""
	_load_world.call_deferred("dungeon", mini(GameState.max_difficulty, 1), "")


## Donjon de la campagne : même générateur, avec l'ambiance et le boss de l'étape en cours.
func go_story(quest_id: String, pos: Vector3) -> void:
	_dungeon_from = current_zone
	_rift = false
	_rift_pos = pos
	_story_quest = quest_id
	_load_world.call_deferred("dungeon", 0, "")


func go_dungeon(difficulty: int) -> void:
	_rift = false
	_story_quest = ""
	_rift_pos = Vector3.INF
	_dungeon_from = current_zone
	_load_world.call_deferred("dungeon", difficulty, "")


func _travel(zone_id: String) -> void:
	go_zone(zone_id, current_zone)


func _load_world(kind: String, difficulty: int, from := "") -> void:
	hud.close_panel()
	get_tree().paused = false
	if current_world:
		current_world.free()
	player = null
	hud.reset_boss()
	var start := Vector3.ZERO
	if kind == "town":
		var t := Town.new()
		t.arrive_from = from
		current_world = t
		add_child(t)
		t.station_entered.connect(hud.open_station)
		t.travel_requested.connect(_travel)
		start = t.player_start
		if GameState.potions < 3:
			GameState.potions = 3
		sun.light_energy = 0.62
		sun.light_color = Color(1.0, 0.64, 0.4)
		sun.rotation_degrees = Vector3(-38, -55, 0)
		env.ambient_light_color = Color(0.5, 0.42, 0.62)
		env.ambient_light_energy = 0.32
		env.background_color = Color(0.09, 0.05, 0.06)
		env.fog_light_color = Color(0.35, 0.18, 0.12)
		env.fog_density = 0.008
	elif kind == "zone":
		var r := Region.new(current_zone, from)
		if from == "rift":
			r.arrive_pos = _rift_pos
		current_world = r
		add_child(r)
		r.station_entered.connect(hud.open_station)
		r.travel_requested.connect(_travel)
		r.rift_entered.connect(go_rift)
		r.hud_banner.connect(func(t: String): hud.show_banner(t, Color(0.55, 0.85, 1.0)))
		start = r.player_start
		sun.light_energy = 0.75
		sun.light_color = Color(1.0, 0.72, 0.5)
		sun.rotation_degrees = Vector3(-45, -40, 0)
		env.ambient_light_color = Color(0.6, 0.5, 0.6)
		env.ambient_light_energy = 0.4
		env.background_color = Color(0.12, 0.07, 0.06)
		env.fog_light_color = Color(0.4, 0.22, 0.14)
		env.fog_density = 0.006
	else:
		_dungeon_difficulty = difficulty
		var d := Dungeon.new(randi(), difficulty)
		var zl: int = GameData.zone_def(_dungeon_from)["level"] if _dungeon_from != "" else 1
		d.base_level = zl
		if _rift:
			d.bonus_loot = 2.0
			d.room_bonus = -2
			d.title = "Faille instable"
		if _story_quest != "":
			var q := Story.quest(_story_quest)
			d.story = Campaign.current_step(q)
			d.title = d.story["title"]
			d.base_level = q["level"]
		current_world = d
		add_child(d)
		start = d.player_start
		sun.light_energy = 0.12
		sun.light_color = Color(0.7, 0.6, 0.8)
		sun.rotation_degrees = Vector3(-55, -35, 0)
		env.ambient_light_color = Color(0.55, 0.42, 0.45)
		env.ambient_light_energy = 0.28
		env.background_color = Color(0.02, 0.012, 0.012)
		env.fog_light_color = Color(0.08, 0.04, 0.03)
		env.fog_density = 0.014
		if not d.theme.is_empty():
			env.background_color = d.theme["bg"]
			env.fog_light_color = d.theme["fog"]
			env.ambient_light_color = Color(0.55, 0.5, 0.5).lerp(d.theme["light"], 0.35)
		Events.notify(d.title if _story_quest != "" else "%s - %s" % [GameData.DIFFICULTIES[difficulty]["name"], d.title], GameData.DIFFICULTIES[difficulty]["color"])
	Fx.world = current_world
	player = Player.new()
	player.in_town = kind == "town"
	player.position = start
	current_world.add_child(player)
	var pl := OmniLight3D.new()
	pl.light_color = Color(1.0, 0.85, 0.7)
	pl.light_energy = 1.2
	pl.omni_range = 9.0
	pl.position = Vector3(0, 3.5, 0)
	player.add_child(pl)
	if kind != "dungeon":
		pl.light_energy = 0.6
	cam.target = player
	cam.snap()
	hud.set_player(player, kind == "town")
	if current_world is Dungeon:
		hud.set_dungeon((current_world as Dungeon).gen, (current_world as Dungeon).title)
	else:
		hud.set_zone(current_zone, current_world as Region)
		var z := GameData.zone_def(current_zone)
		var dg := GameData.zone_danger(current_zone, GameState.level)
		if from != "" and from != "dungeon" and from != "tp" and from != "rift":
			hud.show_banner(String(z["name"]).to_upper(), dg["color"])
		if z["kind"] != "town":
			Events.notify("%s · Niv. %d-%d · %s" % [z["name"], int(z["level"]), int(z["max_level"]), dg["name"]], dg["color"])
	Campaign.world_loaded(current_world, "" if kind == "dungeon" else current_zone, _story_quest if kind == "dungeon" else "")
	GameState.save_game()


func _on_player_died() -> void:
	var penalty := GameState.apply_death_penalty()
	var t := get_tree().create_timer(1.5)
	t.timeout.connect(func(): hud.show_death(penalty))


func _on_dungeon_exit() -> void:
	GameState.dungeons_cleared += 1
	var bonus := 30 + GameState.level * 10 * (1 + _dungeon_difficulty)
	GameState.add_gold(bonus)
	GameState.add_xp(50 * (1 + _dungeon_difficulty) * GameState.level)
	if _story_quest == "" and _dungeon_difficulty == GameState.max_difficulty and GameState.max_difficulty < GameData.DIFFICULTIES.size() - 1:
		GameState.max_difficulty += 1
		Events.notify("Difficulté %s débloquée !" % GameData.DIFFICULTIES[GameState.max_difficulty]["name"], Color(1, 0.6, 0.2))
	Events.notify("Donjon terminé ! +%d or" % bonus, Color(1, 0.85, 0.3))
	# Retour à l'entrée du donjon dans le monde ouvert (ou en ville si on venait de là).
	if (_rift or _story_quest != "") and _dungeon_from != "" and _dungeon_from != GameData.CAPITAL:
		_rift = false
		_story_quest = ""
		go_zone(_dungeon_from, "rift")
	elif _dungeon_from != "" and _dungeon_from != GameData.CAPITAL:
		go_zone(_dungeon_from, "dungeon")
	else:
		go_town()


func _on_new_character() -> void:
	if current_world:
		current_world.queue_free()
		current_world = null
	player = null
	GameState.delete_character()
	Campaign.reset_session()
	_show_class_select()
