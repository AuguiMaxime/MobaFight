extends Node
## Catalogues du jeu : classes, armes, sorts, ennemis, objets, talents.
## Ajouter une classe, une arme ou un sort = ajouter une entrée ici.

const HERO_DIR := "res://assets/kaykit/heroes/"
const SKELETON_DIR := "res://assets/kaykit/skeletons/"
const DUNGEON_DIR := "res://assets/kaykit/dungeon/"
const HEX_DIR := "res://assets/kaykit/hexagon/"

const MAX_LEVEL := 30
const INVENTORY_SIZE := 40

# --------------------------------------------------------------------------
# Classes
# --------------------------------------------------------------------------
const CLASSES := {
	"warrior": {
		"name": "Guerrier", "spec": "Berserker", "model": "Barbarian.glb",
		"tint": Color(1, 1, 1), "weapon": "greataxe", "ultimate": "whirlwind",
		"passive": "berserk", "melee": true,
		"passive_desc": "Plus il perd de PV, plus il frappe fort (jusqu'à +50 %).",
		"desc": "Combattant au corps à corps, résistant et brutal.",
		"base": {"hp": 230.0, "mana": 100.0, "power": 14.0, "armor": 12.0, "crit": 5.0, "mana_regen": 4.0},
		"growth": {"hp": 24.0, "power": 2.2, "armor": 1.6, "mana": 2.0},
	},
	"paladin": {
		"name": "Paladin", "spec": "Vindicte", "model": "Knight.glb",
		"tint": Color(1, 1, 1), "weapon": "sword_shield", "ultimate": "consecration",
		"passive": "holy_strikes", "melee": true,
		"passive_desc": "Chaque coup donné le soigne de 1 % de ses PV max.",
		"desc": "Chevalier sacré : soins, étourdissements, très solide.",
		"base": {"hp": 250.0, "mana": 110.0, "power": 12.0, "armor": 16.0, "crit": 5.0, "mana_regen": 4.0},
		"growth": {"hp": 26.0, "power": 1.9, "armor": 1.9, "mana": 2.5},
	},
	"mage": {
		"name": "Mage", "spec": "Feu", "model": "Mage.glb",
		"tint": Color(1, 1, 1), "weapon": "fire_staff", "ultimate": "meteor",
		"passive": "ignite", "melee": false,
		"passive_desc": "Ses sorts ont 25 % de chances d'enflammer la cible.",
		"desc": "Lanceur de sorts à distance, énormes dégâts de zone.",
		"base": {"hp": 150.0, "mana": 150.0, "power": 17.0, "armor": 6.0, "crit": 6.0, "mana_regen": 6.0},
		"growth": {"hp": 15.0, "power": 2.6, "armor": 0.8, "mana": 5.0},
	},
	"archer": {
		"name": "Archer", "spec": "Tireur d'élite", "model": "Rogue.glb",
		"tint": Color(1, 1, 1), "weapon": "heavy_crossbow", "ultimate": "arrow_rain",
		"passive": "sniper", "melee": false,
		"passive_desc": "+20 % de chances de critique sur les cibles à plus de 7 m.",
		"desc": "Tireur à distance précis et mobile.",
		"base": {"hp": 165.0, "mana": 110.0, "power": 15.0, "armor": 8.0, "crit": 10.0, "mana_regen": 5.0},
		"growth": {"hp": 17.0, "power": 2.4, "armor": 1.0, "mana": 3.0},
	},
	"hunter": {
		"name": "Chasseur", "spec": "Maître des bêtes", "model": "Rogue_Hooded.glb",
		"tint": Color(0.85, 1.0, 0.85), "weapon": "hand_crossbow", "ultimate": "pack_frenzy",
		"passive": "companion", "melee": false,
		"passive_desc": "Un loup compagnon combat à ses côtés (réapparaît après 15 s).",
		"desc": "Chasseur à distance accompagné de son loup.",
		"base": {"hp": 180.0, "mana": 110.0, "power": 13.0, "armor": 9.0, "crit": 7.0, "mana_regen": 5.0},
		"growth": {"hp": 19.0, "power": 2.0, "armor": 1.2, "mana": 3.0},
	},
	"warlock": {
		"name": "Démoniste", "spec": "Invocateur", "model": "Mage.glb",
		"tint": Color(0.75, 0.55, 1.0), "weapon": "grimoire", "ultimate": "infernal_golem",
		"passive": "dark_pact", "melee": false,
		"passive_desc": "Ses invocations durent 50 % plus longtemps et ont +20 % de PV.",
		"desc": "Mage noir qui invoque des démons et draine la vie.",
		"base": {"hp": 165.0, "mana": 150.0, "power": 14.0, "armor": 7.0, "crit": 5.0, "mana_regen": 6.0},
		"growth": {"hp": 17.0, "power": 2.2, "armor": 0.9, "mana": 5.0},
	},
}

const CLASS_ORDER := ["warrior", "paladin", "mage", "archer", "hunter", "warlock"]

# Noeuds d'armes présents dans les modèles KayKit (on masque ceux non utilisés)
const HERO_WEAPON_NODES := [
	"1H_Sword_Offhand", "Badge_Shield", "Rectangle_Shield", "Round_Shield", "Spike_Shield",
	"1H_Sword", "2H_Sword", "1H_Axe_Offhand", "Barbarian_Round_Shield", "1H_Axe", "2H_Axe",
	"Mug", "Spellbook", "Spellbook_open", "1H_Wand", "2H_Staff", "Knife_Offhand",
	"1H_Crossbow", "2H_Crossbow", "Knife", "Throwable",
]

# --------------------------------------------------------------------------
# Armes (style Albion : l'arme donne l'attaque de base et les 3 sorts)
# --------------------------------------------------------------------------
const WEAPONS := {
	"greataxe": {"name": "Hache à deux mains", "nodes": ["2H_Axe"], "attack": "axe_swing",
		"skills": ["charge", "shatter", "war_cry"], "idle": "2H_Melee_Idle",
		"combo": ["2H_Melee_Attack_Slice", "2H_Melee_Attack_Chop", "2H_Melee_Attack_Spin"]},
	"sword_shield": {"name": "Épée et bouclier", "nodes": ["1H_Sword", "Badge_Shield"], "attack": "sword_slash",
		"skills": ["shield_bash", "holy_hammer", "healing_aura"], "idle": "Idle",
		"combo": ["1H_Melee_Attack_Slice_Diagonal", "1H_Melee_Attack_Slice_Horizontal", "1H_Melee_Attack_Chop"]},
	"fire_staff": {"name": "Bâton de feu", "nodes": ["2H_Staff"], "attack": "fire_bolt",
		"skills": ["fireball", "flame_wall", "frost_nova"], "idle": "Idle"},
	"heavy_crossbow": {"name": "Arbalète lourde", "nodes": ["2H_Crossbow"], "attack": "bolt_shot",
		"skills": ["piercing_shot", "volley", "backflip"], "idle": "Idle"},
	"hand_crossbow": {"name": "Arbalète de poing", "nodes": ["1H_Crossbow", "Knife_Offhand"], "attack": "quick_bolt",
		"skills": ["bear_trap", "sic_em", "explosive_bolt"], "idle": "Idle"},
	"grimoire": {"name": "Grimoire démoniaque", "nodes": ["Spellbook_open", "1H_Wand"], "attack": "shadow_bolt",
		"skills": ["summon_imps", "life_drain", "corruption"], "idle": "Idle"},
}

# --------------------------------------------------------------------------
# Sorts
#  type   : melee_arc, projectile, area, self_area, dash_strike, leap_back,
#           buff, heal, summon, trap, pet_command
#  aim    : "direction", "area" (point au sol), "self"
#  dmg    : multiplicateur de la puissance
# --------------------------------------------------------------------------
const SKILLS := {
	# --- Attaques de base (interval = temps entre deux attaques)
	"axe_swing": {"name": "Coup de hache", "type": "melee_arc", "aim": "direction", "range": 2.8, "angle": 130.0,
		"dmg": 1.0, "interval": 1.0, "mana_gain": 5.0, "anim": "2H_Melee_Attack_Slice", "hit_delay": 0.3},
	"sword_slash": {"name": "Coup d'épée", "type": "melee_arc", "aim": "direction", "range": 2.5, "angle": 110.0,
		"dmg": 0.9, "interval": 0.8, "mana_gain": 4.0, "anim": "1H_Melee_Attack_Slice_Diagonal", "hit_delay": 0.25},
	"fire_bolt": {"name": "Trait de feu", "type": "projectile", "aim": "direction", "range": 14.0, "speed": 20.0,
		"dmg": 0.9, "interval": 0.9, "mana_gain": 3.0, "color": Color(1.0, 0.5, 0.1), "anim": "Spellcast_Shoot", "hit_delay": 0.25},
	"bolt_shot": {"name": "Carreau", "type": "projectile", "aim": "direction", "range": 16.0, "speed": 28.0,
		"dmg": 1.0, "interval": 1.0, "mana_gain": 3.0, "color": Color(0.9, 0.85, 0.6), "size": 0.12, "anim": "2H_Ranged_Shoot", "hit_delay": 0.15},
	"quick_bolt": {"name": "Carreau rapide", "type": "projectile", "aim": "direction", "range": 13.0, "speed": 26.0,
		"dmg": 0.7, "interval": 0.7, "mana_gain": 3.0, "color": Color(0.9, 0.85, 0.6), "size": 0.1, "anim": "1H_Ranged_Shoot", "hit_delay": 0.12},
	"shadow_bolt": {"name": "Trait d'ombre", "type": "projectile", "aim": "direction", "range": 13.0, "speed": 17.0,
		"dmg": 0.85, "interval": 0.9, "mana_gain": 3.0, "color": Color(0.6, 0.2, 1.0), "anim": "Spellcast_Shoot", "hit_delay": 0.25},

	# --- Hache à deux mains
	"charge": {"name": "Bond fracassant", "type": "leap", "aim": "area", "range": 8.0, "radius": 3.2, "dmg": 1.6,
		"stun": 0.9, "cd": 7.0, "mana": 20.0, "anim": "Jump_Full_Short", "hit_delay": 0.05, "color": Color(1, 0.55, 0.2),
		"desc": "Bondit jusqu'à la zone visée et l'écrase : dégâts et projection en l'air."},
	"shatter": {"name": "Fissure", "type": "fissure", "aim": "direction", "range": 10.0, "width": 2.6, "count": 8,
		"dmg": 1.8, "stun": 1.0, "cd": 9.0, "mana": 30.0, "anim": "2H_Melee_Attack_Chop", "hit_delay": 0.35,
		"color": Color(1, 0.45, 0.12), "desc": "Fend le sol : une ligne de pics de roche projette les ennemis en l'air."},
	"war_cry": {"name": "Rugissement sanglant", "type": "buff", "aim": "self", "stat": "power", "mult": 1.4, "duration": 6.0,
		"radius": 5.0, "dmg": 0.8, "slow": 0.4, "slow_time": 2.5, "cd": 14.0, "mana": 25.0, "anim": "Cheer",
		"color": Color(1, 0.2, 0.12), "desc": "Onde de choc qui blesse et ralentit, puis +40 % de puissance pendant 6 s."},
	# --- Épée et bouclier
	"shield_bash": {"name": "Bouclier vengeur", "type": "chain", "style": "shield", "aim": "direction", "range": 10.0,
		"bounces": 4, "bounce_range": 6.5, "falloff": 0.85, "dmg": 1.4, "stun": 0.6, "cd": 6.0, "mana": 15.0,
		"anim": "1H_Melee_Attack_Stab", "hit_delay": 0.2, "color": Color(1.0, 0.85, 0.35),
		"desc": "Lance le bouclier, qui rebondit sur 4 ennemis et les étourdit."},
	"holy_hammer": {"name": "Jugement", "type": "sky_strike", "style": "hammer", "aim": "area", "range": 10.0, "radius": 3.0,
		"delay": 0.55, "dmg": 2.4, "stun": 1.2, "cd": 8.0, "mana": 25.0, "color": Color(1.0, 0.85, 0.3),
		"anim": "Spellcast_Shoot", "hit_delay": 0.2, "desc": "Un marteau de lumière géant s'abat sur la zone."},
	"healing_aura": {"name": "Lumière sacrée", "type": "heal", "aim": "self", "heal": 0.3, "duration": 5.0, "radius": 5.0,
		"dmg": 1.0, "cd": 16.0, "mana": 30.0, "anim": "Spellcast_Raise", "color": Color(1, 0.95, 0.55),
		"desc": "Colonne de lumière : soigne 30 % des PV et brûle les ennemis proches."},
	# --- Bâton de feu
	"fireball": {"name": "Boule de feu", "type": "projectile", "aim": "direction", "range": 14.0, "speed": 18.0,
		"dmg": 1.8, "explode": 3.0, "burn_zone": 2.5, "cd": 4.0, "mana": 20.0, "color": Color(1.0, 0.4, 0.05), "size": 0.45,
		"anim": "Spellcast_Shoot", "hit_delay": 0.25, "desc": "Explose et laisse le sol en flammes."},
	"flame_wall": {"name": "Mur de flammes", "type": "wall", "aim": "area", "range": 10.0, "radius": 1.5, "length": 8.0,
		"width": 1.6, "dmg": 0.4, "tick": 0.35, "duration": 4.5, "burn": 0.3, "cd": 10.0, "mana": 35.0,
		"color": Color(1.0, 0.38, 0.06), "anim": "Spellcast_Long", "desc": "Dresse un mur de feu qui brûle tout ce qui le traverse."},
	"frost_nova": {"name": "Nova de givre", "type": "self_area", "style": "ice", "aim": "self", "radius": 5.5, "dmg": 1.0,
		"freeze": 1.2, "slow": 0.5, "slow_time": 3.5, "cd": 9.0, "mana": 25.0, "color": Color(0.5, 0.85, 1.0),
		"anim": "Spellcast_Raise", "desc": "Gèle sur place les ennemis proches 1,2 s puis les ralentit."},
	# --- Arbalète lourde
	"piercing_shot": {"name": "Carreau foudroyant", "type": "beam", "aim": "direction", "range": 20.0, "width": 1.5,
		"charge": 0.25, "dmg": 2.6, "knock": 10.0, "cd": 6.0, "mana": 20.0, "color": Color(0.55, 1.0, 0.95),
		"anim": "2H_Ranged_Shoot", "hit_delay": 0.05, "desc": "Charge puis tire un trait d'énergie qui traverse tout."},
	"volley": {"name": "Bombe à fragmentation", "type": "cluster", "aim": "area", "range": 11.0, "radius": 2.6, "count": 6,
		"dmg": 1.5, "cd": 8.0, "mana": 25.0, "color": Color(1.0, 0.6, 0.2), "anim": "Throw", "hit_delay": 0.2,
		"desc": "Bombe qui explose puis se disperse en 6 petites charges."},
	"backflip": {"name": "Salto tactique", "type": "vault", "aim": "direction", "range": 6.0, "shots": 3, "dmg": 0.9,
		"cd": 8.0, "mana": 10.0, "color": Color(0.9, 0.9, 0.7), "anim": "Dodge_Backward", "hit_delay": 0.02,
		"desc": "Saute en arrière en semant des chausse-trapes et riposte avec 3 carreaux."},
	# --- Arbalète de poing
	"bear_trap": {"name": "Piège explosif", "type": "trap", "aim": "area", "range": 8.0, "radius": 1.6, "explode": 3.0,
		"dmg": 1.6, "root": 2.5, "duration": 20.0, "cd": 9.0, "mana": 15.0, "color": Color(1.0, 0.55, 0.2), "anim": "Throw",
		"desc": "Piège qui explose au contact et immobilise tous les ennemis proches."},
	"sic_em": {"name": "Ruée spectrale", "type": "spirit_rush", "aim": "direction", "range": 12.0, "width": 2.4, "dmg": 1.8,
		"stun": 1.0, "cd": 8.0, "mana": 15.0, "anim": "Interact", "hit_delay": 0.1, "color": Color(0.45, 0.8, 1.0),
		"desc": "Un loup spectral géant charge en ligne et renverse tout ; ton loup attaque."},
	"explosive_bolt": {"name": "Carreau tempête", "type": "chain", "style": "lightning", "aim": "direction", "range": 13.0,
		"bounces": 5, "bounce_range": 6.0, "falloff": 0.9, "explode": 1.6, "dmg": 1.4, "slow": 0.3, "slow_time": 1.5,
		"cd": 6.0, "mana": 20.0, "color": Color(0.6, 0.8, 1.0), "anim": "1H_Ranged_Shoot", "hit_delay": 0.12,
		"desc": "Carreau chargé d'éclairs qui rebondit sur 5 ennemis."},
	# --- Grimoire démoniaque
	"summon_imps": {"name": "Diablotins", "type": "summon", "aim": "self", "summon": "imp", "count": 3,
		"duration": 15.0, "cd": 12.0, "mana": 35.0, "anim": "Spellcast_Raise", "color": Color(1, 0.35, 0.15),
		"desc": "Ouvre des failles d'où jaillissent 3 diablotins."},
	"life_drain": {"name": "Drain de vie", "type": "tether", "aim": "direction", "range": 10.0, "duration": 2.5,
		"dmg": 2.6, "drain": 0.6, "slow": 0.3, "slow_time": 0.5, "cd": 7.0, "mana": 20.0, "color": Color(0.35, 1.0, 0.45),
		"anim": "Spellcast_Shoot", "hit_delay": 0.15, "desc": "Lien canalisé 2,5 s : vole la vie de la cible (60 % rendus)."},
	"corruption": {"name": "Faille du néant", "type": "rift", "aim": "area", "range": 10.0, "radius": 4.0, "pull": 5.0,
		"duration": 1.6, "dmg": 2.2, "stun": 1.0, "cd": 10.0, "mana": 30.0, "color": Color(0.6, 0.15, 1.0),
		"anim": "Spellcast_Long", "desc": "Ouvre une faille qui aspire les ennemis puis explose."},

	# --- Ultimes
	"whirlwind": {"name": "Cyclone d'acier", "type": "self_area", "style": "spin", "aim": "self", "radius": 4.0, "dmg": 0.6,
		"tick": 0.25, "duration": 3.0, "pull": 3.5, "end_blast": 2.5, "knockup": 1.0, "cd": 40.0, "mana": 50.0,
		"anim": "2H_Melee_Attack_Spinning", "color": Color(1, 0.45, 0.15),
		"desc": "Tornade d'acier qui aspire les ennemis 3 s puis explose (on peut bouger)."},
	"consecration": {"name": "Courroux céleste", "type": "area", "style": "holy", "aim": "self", "radius": 7.0, "dmg": 0.2,
		"tick": 0.4, "duration": 6.0, "heal_tick": 0.02, "strikes": 3, "strike_dmg": 1.3, "cd": 45.0, "mana": 50.0,
		"color": Color(1, 0.88, 0.4), "anim": "Spellcast_Long",
		"desc": "Sol sacré 6 s : des colonnes de lumière frappent les ennemis, les alliés sont soignés."},
	"meteor": {"name": "Pluie de météores", "type": "sky_strike", "style": "meteor", "aim": "area", "range": 12.0,
		"radius": 2.6, "spread": 4.5, "count": 7, "interval": 0.22, "delay": 0.8, "dmg": 1.6, "stun": 0.8,
		"burn_zone": 2.0, "cd": 40.0, "mana": 60.0, "color": Color(1, 0.32, 0.0), "anim": "Spellcast_Long",
		"desc": "Six météores s'abattent sur la zone, puis un dernier, énorme."},
	"arrow_rain": {"name": "Barrage", "type": "area", "style": "arrows", "aim": "area", "range": 14.0, "radius": 5.0,
		"dmg": 0.45, "tick": 0.2, "duration": 3.0, "slow": 0.35, "slow_time": 0.5, "cd": 40.0, "mana": 50.0,
		"color": Color(1.0, 0.9, 0.6), "anim": "2H_Ranged_Aiming", "desc": "Des centaines de carreaux criblent la zone pendant 3 s."},
	"pack_frenzy": {"name": "Frénésie de la meute", "type": "summon", "aim": "self", "summon": "wolf", "count": 3,
		"howl": 1.25, "duration": 12.0, "cd": 45.0, "mana": 50.0, "anim": "Cheer", "color": Color(0.45, 0.8, 1.0),
		"desc": "Hurlement : 3 loups spectraux surgissent et tu gagnes +25 % de puissance pendant 12 s."},
	"infernal_golem": {"name": "Golem infernal", "type": "sky_strike", "style": "meteor", "aim": "area", "range": 9.0,
		"radius": 4.0, "count": 1, "delay": 0.9, "dmg": 2.5, "stun": 1.2, "summon": "golem", "duration": 15.0,
		"cd": 50.0, "mana": 60.0, "color": Color(1, 0.3, 0.05), "anim": "Spellcast_Raise",
		"desc": "Un colosse de feu s'écrase sur la zone et combat pour toi 15 s."},
}

# --------------------------------------------------------------------------
# Invocations
# --------------------------------------------------------------------------
const SUMMONS := {
	"wolf": {"name": "Loup spectral", "model": "", "hp": 0.55, "dmg": 0.55, "speed": 7.5, "range": 1.8, "interval": 1.0,
		"scale": 1.1, "tint": Color(0.45, 0.8, 1.0), "fx": Color(0.4, 0.8, 1.0)},
	"imp": {"name": "Diablotin", "model": "Skeleton_Minion.glb", "hp": 0.25, "dmg": 0.35, "speed": 6.0,
		"range": 8.0, "interval": 1.3, "ranged": true, "scale": 0.55, "tint": Color(1.0, 0.35, 0.25), "fx": Color(1.0, 0.4, 0.1)},
	"golem": {"name": "Golem infernal", "model": "Skeleton_Warrior.glb", "weapon": "Skeleton_Axe.gltf", "hp": 1.6,
		"dmg": 1.3, "speed": 5.0, "range": 2.6, "interval": 1.2, "scale": 1.6, "tint": Color(1.0, 0.45, 0.2), "fx": Color(1.0, 0.35, 0.05)},
}

# --------------------------------------------------------------------------
# Ennemis
# --------------------------------------------------------------------------
const ENEMIES := {
	"minion": {"name": "Sbire squelette", "model": "Skeleton_Minion.glb", "weapon": "Skeleton_Blade.gltf",
		"hp": 45.0, "dmg": 6.0, "speed": 4.2, "range": 1.8, "interval": 1.4, "xp": 8, "scale": 1.0},
	"warrior": {"name": "Guerrier squelette", "model": "Skeleton_Warrior.glb", "weapon": "Skeleton_Axe.gltf",
		"offhand": "Skeleton_Shield_Small_A.gltf", "hp": 95.0, "dmg": 11.0, "speed": 3.4, "range": 2.1,
		"interval": 1.7, "xp": 18, "scale": 1.05},
	"rogue": {"name": "Voleur squelette", "model": "Skeleton_Rogue.glb", "weapon": "Skeleton_Blade.gltf",
		"hp": 50.0, "dmg": 8.0, "speed": 5.8, "range": 1.8, "interval": 1.0, "xp": 12, "scale": 1.0},
	"mage": {"name": "Mage squelette", "model": "Skeleton_Mage.glb", "weapon": "Skeleton_Staff.gltf",
		"hp": 42.0, "dmg": 10.0, "speed": 3.2, "range": 10.0, "interval": 2.2, "xp": 14, "ranged": true,
		"color": Color(0.4, 1.0, 0.6), "scale": 1.0},
	# Ennemis à comportement propre (voir SpecialEnemy).
	"archer": {"name": "Archer squelette", "model": "Skeleton_Rogue.glb", "weapon": "Skeleton_Crossbow.gltf",
		"hp": 40.0, "dmg": 9.0, "speed": 3.6, "range": 11.0, "interval": 2.0, "xp": 14, "ranged": true,
		"behavior": "archer", "color": Color(1.0, 0.85, 0.5), "tint": Color(0.95, 0.9, 0.7), "scale": 1.0},
	"brute": {"name": "Brute d'os", "model": "Skeleton_Warrior.glb", "weapon": "Skeleton_Axe.gltf",
		"hp": 190.0, "dmg": 16.0, "speed": 2.9, "range": 2.6, "interval": 2.4, "xp": 34,
		"behavior": "slam", "color": Color(1.0, 0.5, 0.2), "tint": Color(0.8, 0.62, 0.5), "scale": 1.45},
	"exploder": {"name": "Braise-mort", "model": "Skeleton_Minion.glb",
		"hp": 32.0, "dmg": 13.0, "speed": 5.6, "range": 1.9, "interval": 1.5, "xp": 12,
		"behavior": "explode", "color": Color(1.0, 0.4, 0.1), "tint": Color(1.0, 0.45, 0.25), "scale": 0.95},
	"shaman": {"name": "Chaman d'os", "model": "Skeleton_Mage.glb", "weapon": "Skeleton_Staff.gltf",
		"hp": 70.0, "dmg": 8.0, "speed": 3.0, "range": 9.0, "interval": 2.6, "xp": 28, "ranged": true,
		"behavior": "shaman", "color": Color(0.75, 0.4, 1.0), "tint": Color(0.8, 0.55, 1.0), "scale": 1.15},
	"wraith": {"name": "Spectre", "model": "Skeleton_Rogue.glb", "weapon": "Skeleton_Blade.gltf",
		"hp": 60.0, "dmg": 11.0, "speed": 4.6, "range": 1.9, "interval": 1.3, "xp": 22,
		"behavior": "blink", "color": Color(0.45, 0.75, 1.0), "tint": Color(0.45, 0.65, 1.0), "scale": 1.05},
	"ward": {"name": "Balise", "model": "", "hp": 110.0, "dmg": 0.0, "speed": 0.0, "range": 1.0, "interval": 9.0, "xp": 0,
		"behavior": "ward", "color": Color(0.5, 0.85, 1.0), "scale": 1.0},
	# Les Éteigneurs (humains)
	"cultist": {"name": "Éteigneur", "anims": "rogue", "hero": "Rogue_Hooded.glb", "nodes": ["Knife"], "faction": "cult",
		"hp": 62.0, "dmg": 9.0, "speed": 4.8, "range": 1.8, "interval": 1.2, "xp": 15,
		"tint": Color(0.55, 0.55, 0.62), "scale": 1.0},
	"cult_priest": {"name": "Prêtre du Voile", "anims": "staff", "hero": "Mage.glb", "nodes": ["1H_Wand"], "faction": "cult",
		"hp": 50.0, "dmg": 11.0, "speed": 3.4, "range": 10.0, "interval": 2.1, "xp": 18, "ranged": true,
		"color": Color(0.7, 0.8, 1.0), "tint": Color(0.55, 0.55, 0.65), "scale": 1.0},
	"cult_knight": {"name": "Chevalier du Voile", "anims": "blade", "hero": "Knight.glb", "nodes": ["1H_Sword", "Spike_Shield"], "faction": "cult",
		"hp": 130.0, "dmg": 13.0, "speed": 3.6, "range": 2.1, "interval": 1.7, "xp": 28,
		"behavior": "charge", "color": Color(0.7, 0.8, 1.0), "tint": Color(0.5, 0.5, 0.58), "scale": 1.1},
	# Boss du monde (apparaissent dans le monde ouvert, réapparaissent toutes les 5 min).
	"ash_lord": {"name": "Seigneur des Cendres", "model": "Skeleton_Warrior.glb", "weapon": "Skeleton_Axe.gltf",
		"hp": 700.0, "dmg": 16.0, "speed": 3.6, "range": 3.2, "interval": 2.0, "xp": 160, "scale": 2.0,
		"tint": Color(1.0, 0.55, 0.3), "boss": true},
	"ember_warden": {"name": "Gardienne de Braise", "model": "Skeleton_Rogue.glb", "weapon": "Skeleton_Blade.gltf",
		"hp": 800.0, "dmg": 18.0, "speed": 4.4, "range": 3.0, "interval": 1.7, "xp": 200, "scale": 2.0,
		"tint": Color(1.0, 0.35, 0.25), "boss": true},
	"bone_colossus": {"name": "Colosse d'os", "model": "Skeleton_Minion.glb", "weapon": "Skeleton_Axe.gltf",
		"hp": 900.0, "dmg": 15.0, "speed": 3.2, "range": 3.4, "interval": 2.2, "xp": 180, "scale": 2.5,
		"tint": Color(0.95, 0.9, 0.75), "boss": true},
	"grave_witch": {"name": "Sorcière des Tombes", "model": "Skeleton_Mage.glb", "weapon": "Skeleton_Staff.gltf",
		"hp": 650.0, "dmg": 19.0, "speed": 4.0, "range": 3.0, "interval": 1.8, "xp": 190, "scale": 2.1,
		"tint": Color(0.7, 0.45, 1.0), "boss": true},
	"iron_reaver": {"name": "Faucheur de Fer", "model": "Skeleton_Warrior.glb", "weapon": "Skeleton_Axe.gltf",
		"offhand": "Skeleton_Shield_Small_A.gltf", "hp": 850.0, "dmg": 17.0, "speed": 3.8, "range": 3.2,
		"interval": 1.9, "xp": 200, "scale": 2.1, "tint": Color(0.6, 0.75, 0.95), "boss": true},
	"skeleton_king": {"name": "Roi squelette", "model": "Skeleton_Warrior.glb", "weapon": "Skeleton_Axe.gltf",
		"hp": 950.0, "dmg": 20.0, "speed": 3.8, "range": 3.4, "interval": 2.0, "xp": 220, "scale": 2.2,
		"tint": Color(1.0, 0.85, 0.6), "boss": true},
	# Boss de la campagne (voir StoryBoss) : attaques, phases et répliques.
	"garrec": {"name": "Garrec le Fossoyeur", "anims": "boss", "model": "Skeleton_Warrior.glb", "weapon": "Skeleton_Axe.gltf",
		"hp": 2700.0, "dmg": 21.0, "speed": 3.4, "range": 3.0, "interval": 2.0, "xp": 120, "scale": 1.9,
		"tint": Color(0.75, 0.65, 0.5), "color": Color(0.95, 0.65, 0.3), "boss": true, "phases": [0.6],
		"barks": ["Levez-vous, mes petits. On a de la visite."], "on_phase": {1: {"id": "summon", "kinds": ["minion", "minion", "minion"]}},
		"patterns": [{"id": "slam", "cd": 9.0, "max": 5.0}, {"id": "spikes", "cd": 8.0, "lines": 1}]},
	"morvan": {"name": "Morvan, Lame du Voile", "anims": "boss_swift", "hero": "Rogue_Hooded.glb", "nodes": ["Knife", "Knife_Offhand"], "faction": "cult",
		"hp": 2900.0, "dmg": 21.0, "speed": 5.0, "range": 2.4, "interval": 1.4, "xp": 150, "scale": 1.35,
		"tint": Color(0.45, 0.45, 0.5), "color": Color(0.7, 0.78, 1.0), "boss": true, "phases": [0.5],
		"barks": ["Tu n'écoutes pas. Personne n'écoute !"],
		"patterns": [{"id": "blink", "cd": 7.0}, {"id": "fan", "cd": 8.0, "n": 5, "volleys": 1, "min": 3.0}, {"id": "charge", "cd": 9.0, "phase": 1, "times": 2}]},
	"mere_vase": {"name": "Mère Vase", "anims": "boss_witch", "model": "Skeleton_Mage.glb", "weapon": "Skeleton_Staff.gltf", "caster": true,
		"hp": 3400.0, "dmg": 21.0, "speed": 3.0, "range": 9.0, "interval": 2.0, "xp": 180, "scale": 2.1,
		"tint": Color(0.45, 0.8, 0.45), "color": Color(0.5, 1.0, 0.35), "boss": true, "phases": [0.66, 0.33],
		"barks": ["Mes enfants… mes petites bulles…", "Elles crient ! Tu ne les entends pas ?"],
		"on_phase": {1: {"id": "summon", "kinds": ["exploder", "exploder", "exploder"]}, 2: {"id": "summon", "kinds": ["exploder", "minion", "exploder", "minion"]}},
		"patterns": [{"id": "pools", "cd": 8.0, "n": 3, "dark": true}, {"id": "fan", "cd": 7.0, "n": 5, "volleys": 2}, {"id": "nova", "cd": 11.0, "phase": 1, "n": 12, "rings": 2}]},
	"kael": {"name": "Kaël le Renégat", "anims": "boss", "hero": "Knight.glb", "nodes": ["2H_Sword"], "faction": "cult",
		"hp": 3900.0, "dmg": 24.0, "speed": 4.6, "range": 2.8, "interval": 1.6, "xp": 220, "scale": 1.45,
		"tint": Color(0.5, 0.42, 0.5), "color": Color(0.9, 0.45, 0.9), "boss": true, "phases": [0.6, 0.3],
		"barks": ["Roderic m'a appris celle-là.", "Et celle-ci, c'était pour lui."],
		"patterns": [{"id": "charge", "cd": 7.0, "times": 1, "min": 2.5}, {"id": "slam", "cd": 9.0, "radius": 5.0, "max": 5.0}, {"id": "whirl", "cd": 13.0, "phase": 1, "max": 6.0}, {"id": "spikes", "cd": 9.0, "phase": 2, "lines": 3}]},
	"contremaitre": {"name": "Le Contremaître", "anims": "boss", "model": "Skeleton_Warrior.glb", "weapon": "Skeleton_Axe.gltf", "offhand": "Skeleton_Shield_Small_A.gltf",
		"hp": 4200.0, "dmg": 26.0, "speed": 3.0, "range": 3.4, "interval": 2.1, "xp": 260, "scale": 2.4,
		"tint": Color(0.55, 0.62, 0.75), "color": Color(1.0, 0.55, 0.15), "flames": Color(1.0, 0.45, 0.1), "boss": true, "phases": [0.66, 0.33],
		"barks": ["SÉCURITÉ ENCLENCHÉE.", "CADENCE MAXIMALE."],
		"on_phase": {1: {"id": "wards", "n": 3}, 2: {"id": "summon", "kinds": ["warrior", "exploder", "exploder"]}},
		"patterns": [{"id": "slam", "cd": 8.0, "max": 5.5}, {"id": "rain", "cd": 10.0, "n": 7}, {"id": "pools", "cd": 11.0, "phase": 1, "n": 3}]},
	"sentinelle": {"name": "Sentinelle pétrifiée", "anims": "boss", "model": "Skeleton_Minion.glb", "weapon": "Skeleton_Axe.gltf",
		"hp": 4800.0, "dmg": 27.0, "speed": 3.0, "range": 3.6, "interval": 2.1, "xp": 280, "scale": 2.7,
		"tint": Color(0.6, 0.57, 0.63), "color": Color(0.8, 0.7, 1.0), "spike": Color(0.5, 0.46, 0.55), "boss": true, "phases": [0.66, 0.33],
		"barks": ["…", "Qui… va… là…"],
		"patterns": [{"id": "spikes", "cd": 7.0, "lines": 3}, {"id": "slam", "cd": 9.0, "radius": 6.0, "max": 6.0}, {"id": "donut", "cd": 14.0, "phase": 1}]},
	"capitaine_noye": {"name": "Capitaine Hale", "anims": "boss_swift", "model": "Skeleton_Rogue.glb", "weapon": "Skeleton_Blade.gltf",
		"hp": 4800.0, "dmg": 27.0, "speed": 4.4, "range": 3.0, "interval": 1.6, "xp": 300, "scale": 2.0,
		"tint": Color(0.4, 0.65, 0.85), "color": Color(0.35, 0.75, 1.0), "boss": true, "phases": [0.66, 0.33],
		"barks": ["Tous sur le pont !", "Le fond… nous rappelle…"],
		"on_phase": {1: {"id": "summon", "kinds": ["archer", "archer", "rogue"]}, 2: {"id": "summon", "kinds": ["wraith", "wraith"]}},
		"patterns": [{"id": "vortex", "cd": 10.0}, {"id": "charge", "cd": 8.0, "times": 2}, {"id": "fan", "cd": 9.0, "phase": 1, "n": 7, "volleys": 2}]},
	"aldric": {"name": "Aldric, premier roi", "anims": "boss", "model": "Skeleton_Warrior.glb", "weapon": "Skeleton_Axe.gltf",
		"hp": 5600.0, "dmg": 29.0, "speed": 4.0, "range": 3.4, "interval": 1.9, "xp": 380, "scale": 2.4,
		"tint": Color(1.0, 0.85, 0.55), "color": Color(1.0, 0.75, 0.25), "boss": true, "phases": [0.7, 0.35],
		"barks": ["Ma garde ! À moi ! Non… non, pas eux…", "FRAPPE ! Je le tiens !"],
		"on_phase": {1: {"id": "summon", "kinds": ["warrior", "warrior", "archer"]}},
		"patterns": [{"id": "slam", "cd": 8.0, "max": 5.5}, {"id": "charge", "cd": 9.0, "times": 2}, {"id": "nova", "cd": 11.0, "n": 16, "rings": 2}, {"id": "beams", "cd": 13.0, "phase": 1}, {"id": "donut", "cd": 16.0, "phase": 2}]},
	"ombre": {"name": "Ombre du Porte-Braise", "anims": "boss_swift", "hero": "Rogue_Hooded.glb", "nodes": ["Knife"], "caster": true,
		"hp": 5000.0, "dmg": 24.0, "speed": 4.6, "range": 8.0, "interval": 1.5, "xp": 380, "scale": 1.6,
		"tint": Color(0.25, 0.1, 0.12), "color": Color(1.0, 0.2, 0.15), "flames": Color(0.9, 0.15, 0.1), "boss": true, "phases": [0.6, 0.3],
		"barks": ["Je frappe comme toi. Je pense comme toi.", "Qui de nous deux est l'ombre ?"],
		"on_phase": {2: {"id": "wards", "n": 2}},
		"patterns": [{"id": "blink", "cd": 7.0, "times": 2}, {"id": "fan", "cd": 7.0, "n": 7, "volleys": 2}, {"id": "nova", "cd": 11.0, "phase": 1, "n": 16, "rings": 2}]},
	"ysolde": {"name": "Ysolde, la Veuve grise", "anims": "boss_swift", "hero": "Rogue_Hooded.glb", "nodes": ["Knife", "Knife_Offhand"],
		"hp": 5200.0, "dmg": 29.0, "speed": 5.2, "range": 2.5, "interval": 1.3, "xp": 420, "scale": 1.4,
		"tint": Color(0.68, 0.7, 0.85), "color": Color(0.75, 0.85, 1.0), "boss": true, "phases": [0.66, 0.33],
		"barks": ["Mieux. Encore.", "Ne me ménage pas !"],
		"patterns": [{"id": "blink", "cd": 7.0, "times": 3}, {"id": "charge", "cd": 9.0, "times": 3}, {"id": "fan", "cd": 8.0, "n": 7, "volleys": 2, "min": 3.0}, {"id": "vortex", "cd": 14.0, "phase": 1}]},
	"gardienne_hiver": {"name": "La Gardienne d'Hiver", "anims": "boss_witch", "model": "Skeleton_Mage.glb", "weapon": "Skeleton_Staff.gltf", "caster": true,
		"hp": 5800.0, "dmg": 29.0, "speed": 3.6, "range": 9.0, "interval": 1.8, "xp": 480, "scale": 2.3,
		"tint": Color(0.65, 0.85, 1.0), "color": Color(0.55, 0.85, 1.0), "spike": Color(0.65, 0.88, 1.0), "boss": true, "phases": [0.7, 0.35],
		"barks": ["L'hiver aussi a ses veilleuses.", "Montre-moi que tu sais avoir froid."],
		"on_phase": {1: {"id": "wards", "n": 4}, 2: {"id": "summon", "kinds": ["wraith", "wraith", "wraith"]}},
		"patterns": [{"id": "spikes", "cd": 7.0, "lines": 6, "cross": true}, {"id": "rain", "cd": 9.0, "n": 9}, {"id": "nova", "cd": 10.0, "n": 16, "rings": 3, "phase": 1}, {"id": "donut", "cd": 15.0, "phase": 1}]},
	"odran": {"name": "Odran, voix de Vorhal", "anims": "boss_witch", "hero": "Mage.glb", "nodes": ["2H_Staff"], "caster": true, "faction": "cult",
		"hp": 5800.0, "dmg": 30.0, "speed": 3.8, "range": 9.0, "interval": 1.6, "xp": 600, "scale": 1.9,
		"tint": Color(0.7, 0.3, 0.28), "color": Color(1.0, 0.3, 0.12), "flames": Color(1.0, 0.25, 0.05), "boss": true, "phases": [0.75, 0.5, 0.25],
		"barks": ["Vous ne savez pas ce que c'est, de perdre !", "Il rit ! Je l'entends rire !", "Non… non, ne pleure pas…"],
		"on_phase": {1: {"id": "wards", "n": 3}, 2: {"id": "summon", "kinds": ["cult_knight", "cult_priest", "exploder", "exploder"]}, 3: {"id": "wards", "n": 4}},
		"patterns": [{"id": "beams", "cd": 10.0, "arms": 4}, {"id": "rain", "cd": 9.0, "n": 9}, {"id": "blink", "cd": 9.0, "times": 1}, {"id": "pools", "cd": 11.0, "phase": 1, "n": 4}, {"id": "nova", "cd": 11.0, "phase": 2, "n": 18, "rings": 3}]},
	"vorhal": {"name": "Vorhal, la Première Flamme", "anims": "boss", "model": "Skeleton_Warrior.glb", "weapon": "Skeleton_Axe.gltf",
		"hp": 7800.0, "dmg": 34.0, "speed": 3.8, "range": 4.2, "interval": 1.9, "xp": 900, "scale": 3.1,
		"tint": Color(1.0, 0.32, 0.12), "color": Color(1.0, 0.38, 0.05), "flames": Color(1.0, 0.4, 0.05), "spike": Color(0.9, 0.3, 0.08), "boss": true, "phases": [0.75, 0.5, 0.25],
		"barks": ["Je t'ai regardé grandir.", "Venez, mes affamés !", "J'AI FAIM !"],
		"on_phase": {1: {"id": "wards", "n": 4}, 2: {"id": "summon", "kinds": ["brute", "exploder", "exploder", "wraith"]}, 3: {"id": "donut"}},
		"patterns": [{"id": "slam", "cd": 8.0, "radius": 6.5, "max": 6.5}, {"id": "rain", "cd": 9.0, "n": 10}, {"id": "beams", "cd": 12.0, "arms": 5, "volleys": 3}, {"id": "charge", "cd": 10.0, "times": 2, "phase": 1}, {"id": "spikes", "cd": 10.0, "lines": 8, "cross": true, "phase": 2}, {"id": "donut", "cd": 16.0, "phase": 2}]},
}

const DIFFICULTIES := [
	{"name": "Normal", "hp": 1.0, "dmg": 1.0, "loot": 1.0, "ilvl": 0, "color": Color(0.8, 0.8, 0.8)},
	{"name": "Cauchemar", "hp": 2.2, "dmg": 1.6, "loot": 1.6, "ilvl": 3, "color": Color(0.9, 0.6, 0.2)},
	{"name": "Enfer", "hp": 4.5, "dmg": 2.4, "loot": 2.4, "ilvl": 6, "color": Color(1.0, 0.25, 0.2)},
]

# --------------------------------------------------------------------------
# Objets
# --------------------------------------------------------------------------
# --------------------------------------------------------------------------
# Monde ouvert (façon Albion) : zones reliées par des routes, danger selon le niveau.
#  links : direction de la sortie -> zone voisine (la zone voisine a la sortie inverse)
const CAPITAL := "capital"
# Carte du monde : une grille de zones ; les zones voisines sont reliées automatiquement.
# [id, nom, case (x vers l'est, y vers le sud), niv. min, niv. max, biome, avant-poste, donjon ?, boss du monde]
const WORLD := [
	["bois_cendres", "Bois des Cendres", Vector2i(-1, 0), 1, 6, "autumn", "Avant-poste de la Clairière", true, "ash_lord"],
	["prairies_ambre", "Prairies d'Ambre", Vector2i(1, 0), 1, 5, "meadow", "Avant-poste du Moulin", false, "bone_colossus"],
	["marais_brumes", "Marais des Brumes", Vector2i(0, 1), 3, 8, "swamp", "Avant-poste des Pilotis", true, "grave_witch"],
	["collines_rouillees", "Collines Rouillées", Vector2i(0, -1), 5, 10, "rocky", "Avant-poste de la Mine", false, "iron_reaver"],
	["marches_braise", "Marches de Braise", Vector2i(-1, -1), 6, 12, "ember", "Avant-poste du Col ardent", true, "ember_warden"],
	["gorges_fer", "Gorges de Fer", Vector2i(1, -1), 9, 14, "rocky", "Avant-poste du Pont suspendu", true, "iron_reaver"],
	["foret_petrifiee", "Forêt Pétrifiée", Vector2i(-2, -1), 10, 15, "petrified", "Avant-poste des Sentinelles", false, "grave_witch"],
	["rives_noires", "Rives Noires", Vector2i(1, 1), 12, 17, "swamp", "Avant-poste du Phare", true, "bone_colossus"],
	["plateau_ossements", "Plateau des Ossements", Vector2i(-1, -2), 14, 19, "bone", "Avant-poste de l'Ossuaire", true, "bone_colossus"],
	["desert_cendre", "Désert de Cendre", Vector2i(2, 0), 16, 21, "ash", "Avant-poste de l'Oasis", false, "ember_warden"],
	["cimes_grises", "Cimes Grises", Vector2i(0, -2), 20, 25, "frost", "Avant-poste du Glacier", true, "iron_reaver"],
	["faille_volcan", "Faille du Volcan", Vector2i(-2, -2), 25, 30, "volcano", "Avant-poste de la Forge noire", true, "ash_lord"],
]
const CAPITAL_GRID := Vector2i(0, 0)
const CAPITAL_BLOCKED := ["north"]   # le château ferme la capitale au nord
const BIOMES := {
	"autumn": {"ground": [Color(0.34, 0.31, 0.17), Color(0.44, 0.33, 0.17), Color(0.28, 0.23, 0.16)], "tree_tint": Color(0.95, 0.5, 0.14), "density": 1.0, "dead": 0.1},
	"meadow": {"ground": [Color(0.36, 0.38, 0.18), Color(0.46, 0.42, 0.2), Color(0.32, 0.3, 0.17)], "tree_tint": Color(0.9, 0.68, 0.18), "density": 0.55, "dead": 0.05},
	"swamp": {"ground": [Color(0.2, 0.24, 0.18), Color(0.26, 0.28, 0.2), Color(0.15, 0.17, 0.14)], "tree_tint": Color(0.45, 0.55, 0.25), "density": 0.9, "dead": 0.35},
	"rocky": {"ground": [Color(0.36, 0.33, 0.3), Color(0.42, 0.38, 0.32), Color(0.28, 0.26, 0.24)], "tree_tint": Color(0.75, 0.45, 0.2), "density": 0.45, "dead": 0.2, "rocks": 0.35},
	"ember": {"ground": [Color(0.3, 0.22, 0.16), Color(0.38, 0.2, 0.13), Color(0.22, 0.17, 0.14)], "tree_tint": Color(0.78, 0.2, 0.1), "density": 0.85, "dead": 0.25},
	"petrified": {"ground": [Color(0.38, 0.34, 0.36), Color(0.46, 0.4, 0.42), Color(0.3, 0.27, 0.3)], "tree_tint": Color(0.62, 0.55, 0.6), "density": 0.8, "dead": 0.3, "rocks": 0.15},
	"bone": {"ground": [Color(0.4, 0.36, 0.3), Color(0.5, 0.45, 0.36), Color(0.3, 0.27, 0.22)], "tree_tint": Color(0.75, 0.7, 0.55), "density": 0.4, "dead": 0.5, "bones": true},
	"ash": {"ground": [Color(0.5, 0.42, 0.3), Color(0.58, 0.48, 0.32), Color(0.42, 0.34, 0.26)], "tree_tint": Color(0.6, 0.5, 0.3), "density": 0.22, "dead": 0.6, "rocks": 0.3},
	"frost": {"ground": [Color(0.5, 0.52, 0.55), Color(0.6, 0.62, 0.66), Color(0.42, 0.44, 0.48)], "tree_tint": Color(0.55, 0.72, 0.85), "density": 0.6, "dead": 0.15, "rocks": 0.2},
	"volcano": {"ground": [Color(0.22, 0.14, 0.12), Color(0.32, 0.12, 0.08), Color(0.15, 0.1, 0.1)], "tree_tint": Color(0.6, 0.12, 0.06), "density": 0.35, "dead": 0.7, "rocks": 0.3},
}
var ZONES := {}
var GRID := {}   # Vector2i -> zone id

# Ressources récoltables (monde ouvert) et artisanat.
const RESOURCES := {
	"wood": {"name": "Bois", "icon": "log", "color": Color(0.85, 0.6, 0.35)},
	"ore": {"name": "Minerai", "icon": "ore", "color": Color(0.55, 0.85, 0.95)},
	"herb": {"name": "Herbes", "icon": "herb", "color": Color(0.55, 0.95, 0.45)},
}
const RESOURCE_RESPAWN := 90.0
const TELEPORT_COST := 15           # or (gratuit vers la capitale)
const WORLD_BOSS_RESPAWN := 300.0   # 5 min
const POTION_HERBS := 3             # herbes pour préparer une potion
const CRAFT_RECIPES := [
	{"id": "weapon", "name": "Forger une arme", "slot": "weapon", "cost": {"ore": 12, "wood": 6}, "gold": 60},
	{"id": "armor", "name": "Forger une pièce d'armure", "slot": "armor", "cost": {"ore": 8, "wood": 8}, "gold": 50},
	{"id": "jewel", "name": "Façonner un bijou", "slot": "jewel", "cost": {"ore": 10, "herb": 6}, "gold": 70},
]
const OPPOSITE_DIR := {"north": "south", "south": "north", "east": "west", "west": "east"}
const DEATH_GOLD_LOSS := 0.1     # 10 % de l'or porté
const DEATH_WEAR := 12.0         # points d'usure par mort (sur 100)
const REPAIR_COST_PER_POINT := 0.25  # or par point d'usure et par niveau d'objet

const SLOTS := ["weapon", "helm", "chest", "gloves", "boots", "ring", "amulet"]
const SLOT_NAMES := {"weapon": "Arme", "helm": "Casque", "chest": "Torse", "gloves": "Gants",
	"boots": "Bottes", "ring": "Anneau", "amulet": "Amulette"}
const SLOT_BASE_NAMES := {
	"helm": ["Capuche", "Heaume", "Casque", "Couronne"],
	"chest": ["Tunique", "Cuirasse", "Robe", "Brigandine"],
	"gloves": ["Gants", "Gantelets", "Mitaines"],
	"boots": ["Bottes", "Jambières", "Sandales"],
	"ring": ["Anneau", "Bague", "Chevalière"],
	"amulet": ["Amulette", "Talisman", "Pendentif"],
}
const NAME_SUFFIXES := ["du Loup", "de l'Ours", "du Phénix", "des Ombres", "de la Tempête", "du Roi",
	"de l'Aube", "du Dragon", "des Anciens", "de Givre", "de Braise", "du Sanglier"]

const RARITIES := [
	{"name": "Commun", "color": Color(0.85, 0.85, 0.85), "affixes": [0, 0], "weight": 70.0, "frag": 1},
	{"name": "Magique", "color": Color(0.35, 0.55, 1.0), "affixes": [1, 2], "weight": 22.0, "frag": 3},
	{"name": "Rare", "color": Color(1.0, 0.85, 0.2), "affixes": [3, 4], "weight": 6.5, "frag": 8},
	{"name": "Épique", "color": Color(0.7, 0.3, 1.0), "affixes": [4, 5], "weight": 1.4, "frag": 20},
	{"name": "Légendaire", "color": Color(1.0, 0.5, 0.1), "affixes": [5, 5], "weight": 0.1, "frag": 50},
]

const STAT_NAMES := {
	"hp": "PV", "mana": "Mana", "power": "Puissance", "armor": "Armure", "crit": "Critique %",
	"aspd": "Vitesse d'attaque %", "speed": "Vitesse %", "mana_regen": "Régén. mana", "gold_find": "Or trouvé %",
	"xp_bonus": "XP %", "cdr": "Recharge réduite %",
}

# Base fixe par emplacement : stat -> [valeur de base, gain par niveau d'objet]
const SLOT_BASE_STATS := {
	"weapon": {"power": [4.0, 1.4]},
	"helm": {"armor": [3.0, 0.8], "hp": [10.0, 3.0]},
	"chest": {"armor": [6.0, 1.4], "hp": [15.0, 4.0]},
	"gloves": {"armor": [2.0, 0.6], "aspd": [3.0, 0.1]},
	"boots": {"armor": [2.0, 0.6], "speed": [4.0, 0.05]},
	"ring": {"crit": [2.0, 0.1]},
	"amulet": {"power": [2.0, 0.7]},
}

# Affixes aléatoires : stat -> [min, max] à l'ilvl 1, et gain par ilvl
const AFFIXES := {
	"hp": {"min": 8.0, "max": 16.0, "per_ilvl": 3.0},
	"mana": {"min": 6.0, "max": 12.0, "per_ilvl": 2.0},
	"power": {"min": 1.5, "max": 3.0, "per_ilvl": 0.8},
	"armor": {"min": 2.0, "max": 5.0, "per_ilvl": 1.0},
	"crit": {"min": 1.5, "max": 4.0, "per_ilvl": 0.1},
	"aspd": {"min": 3.0, "max": 7.0, "per_ilvl": 0.15},
	"speed": {"min": 2.0, "max": 5.0, "per_ilvl": 0.05},
	"mana_regen": {"min": 0.8, "max": 1.6, "per_ilvl": 0.15},
	"gold_find": {"min": 5.0, "max": 12.0, "per_ilvl": 0.3},
	"xp_bonus": {"min": 2.0, "max": 6.0, "per_ilvl": 0.1},
	"cdr": {"min": 2.0, "max": 5.0, "per_ilvl": 0.05},
}

const UPGRADE_MAX := 10
const UPGRADE_BONUS := 0.08   # +8 % des stats par rang

# --------------------------------------------------------------------------
# Talents (v1 : 5 talents de classe + 5 talents communs, 3 rangs chacun)
# --------------------------------------------------------------------------
const CLASS_TALENTS := {
	"warrior": [
		{"id": "w_fury", "name": "Fureur", "stat": "power_pct", "per_rank": 6.0, "desc": "+6 % puissance par rang"},
		{"id": "w_hide", "name": "Peau épaisse", "stat": "hp_pct", "per_rank": 8.0, "desc": "+8 % PV par rang"},
		{"id": "w_blood", "name": "Soif de sang", "stat": "crit", "per_rank": 3.0, "desc": "+3 % critique par rang"},
		{"id": "w_rage", "name": "Rage", "stat": "mana_regen", "per_rank": 1.5, "desc": "+1,5 régén. mana par rang"},
		{"id": "w_ult", "name": "Tempête d'acier", "stat": "ult_dmg", "per_rank": 15.0, "desc": "+15 % dégâts de l'ultime par rang"},
	],
	"paladin": [
		{"id": "p_zeal", "name": "Zèle", "stat": "power_pct", "per_rank": 6.0, "desc": "+6 % puissance par rang"},
		{"id": "p_bulwark", "name": "Rempart", "stat": "armor_pct", "per_rank": 10.0, "desc": "+10 % armure par rang"},
		{"id": "p_faith", "name": "Foi", "stat": "hp_pct", "per_rank": 8.0, "desc": "+8 % PV par rang"},
		{"id": "p_grace", "name": "Grâce", "stat": "cdr", "per_rank": 4.0, "desc": "-4 % de recharge par rang"},
		{"id": "p_ult", "name": "Terre sainte", "stat": "ult_dmg", "per_rank": 15.0, "desc": "+15 % dégâts de l'ultime par rang"},
	],
	"mage": [
		{"id": "m_pyro", "name": "Pyromanie", "stat": "power_pct", "per_rank": 7.0, "desc": "+7 % puissance par rang"},
		{"id": "m_focus", "name": "Concentration", "stat": "mana_pct", "per_rank": 10.0, "desc": "+10 % mana par rang"},
		{"id": "m_flux", "name": "Flux arcanique", "stat": "cdr", "per_rank": 4.0, "desc": "-4 % de recharge par rang"},
		{"id": "m_shield", "name": "Barrière de givre", "stat": "hp_pct", "per_rank": 8.0, "desc": "+8 % PV par rang"},
		{"id": "m_ult", "name": "Apocalypse", "stat": "ult_dmg", "per_rank": 15.0, "desc": "+15 % dégâts de l'ultime par rang"},
	],
	"archer": [
		{"id": "a_aim", "name": "Visée", "stat": "crit", "per_rank": 3.0, "desc": "+3 % critique par rang"},
		{"id": "a_power", "name": "Tension", "stat": "power_pct", "per_rank": 6.0, "desc": "+6 % puissance par rang"},
		{"id": "a_swift", "name": "Pieds légers", "stat": "speed", "per_rank": 4.0, "desc": "+4 % vitesse par rang"},
		{"id": "a_rapid", "name": "Tir rapide", "stat": "aspd", "per_rank": 6.0, "desc": "+6 % vitesse d'attaque par rang"},
		{"id": "a_ult", "name": "Déluge", "stat": "ult_dmg", "per_rank": 15.0, "desc": "+15 % dégâts de l'ultime par rang"},
	],
	"hunter": [
		{"id": "h_bond", "name": "Lien sauvage", "stat": "pet_pct", "per_rank": 15.0, "desc": "+15 % puissance des bêtes par rang"},
		{"id": "h_power", "name": "Prédateur", "stat": "power_pct", "per_rank": 6.0, "desc": "+6 % puissance par rang"},
		{"id": "h_hide", "name": "Cuir tanné", "stat": "hp_pct", "per_rank": 8.0, "desc": "+8 % PV par rang"},
		{"id": "h_rapid", "name": "Réflexes", "stat": "aspd", "per_rank": 6.0, "desc": "+6 % vitesse d'attaque par rang"},
		{"id": "h_ult", "name": "Chef de meute", "stat": "ult_dmg", "per_rank": 15.0, "desc": "+15 % puissance de l'ultime par rang"},
	],
	"warlock": [
		{"id": "k_dark", "name": "Ténèbres", "stat": "power_pct", "per_rank": 6.0, "desc": "+6 % puissance par rang"},
		{"id": "k_pact", "name": "Pacte", "stat": "pet_pct", "per_rank": 15.0, "desc": "+15 % puissance des invocations par rang"},
		{"id": "k_soul", "name": "Âme vorace", "stat": "mana_pct", "per_rank": 10.0, "desc": "+10 % mana par rang"},
		{"id": "k_flesh", "name": "Chair démoniaque", "stat": "hp_pct", "per_rank": 8.0, "desc": "+8 % PV par rang"},
		{"id": "k_ult", "name": "Seigneur infernal", "stat": "ult_dmg", "per_rank": 15.0, "desc": "+15 % puissance de l'ultime par rang"},
	],
}

const COMMON_TALENTS := [
	{"id": "c_vitality", "name": "Vitalité", "stat": "hp_pct", "per_rank": 5.0, "desc": "+5 % PV par rang"},
	{"id": "c_wisdom", "name": "Sagesse", "stat": "mana_regen", "per_rank": 1.0, "desc": "+1 régén. mana par rang"},
	{"id": "c_fortune", "name": "Fortune", "stat": "gold_find", "per_rank": 10.0, "desc": "+10 % or trouvé par rang"},
	{"id": "c_haste", "name": "Célérité", "stat": "speed", "per_rank": 3.0, "desc": "+3 % vitesse par rang"},
	{"id": "c_lore", "name": "Érudition", "stat": "xp_bonus", "per_rank": 5.0, "desc": "+5 % XP par rang"},
]
const TALENT_MAX_RANK := 3
const COMMON_POINT_EVERY := 5   # v1 : 1 point commun tous les 5 niveaux

# --------------------------------------------------------------------------
# Économie
# --------------------------------------------------------------------------
const POTION_PRICE := 25
const POTION_MAX := 10
const POTION_HEAL := 0.4


func _init() -> void:
	_build_world()


## Construit les zones et leurs liaisons à partir de la grille WORLD.
func _build_world() -> void:
	ZONES = {CAPITAL: {"name": "Braiseval", "kind": "town", "level": 1, "max_level": 1, "links": {}, "grid": CAPITAL_GRID}}
	GRID = {CAPITAL_GRID: CAPITAL}
	for w in WORLD:
		var b: Dictionary = BIOMES[w[5]]
		var lvl: int = w[3]
		var enemies := {"minion": 45.0, "warrior": 25.0, "rogue": 20.0, "mage": 10.0}
		if lvl >= 5:
			enemies = {"minion": 22.0, "warrior": 25.0, "rogue": 20.0, "mage": 13.0, "archer": 12.0, "exploder": 8.0}
		if lvl >= 9:
			enemies = {"minion": 14.0, "warrior": 24.0, "rogue": 18.0, "mage": 13.0, "archer": 13.0, "exploder": 8.0, "brute": 10.0}
		if lvl >= 14:
			enemies = {"minion": 8.0, "warrior": 24.0, "rogue": 16.0, "mage": 12.0, "archer": 12.0, "exploder": 8.0,
				"brute": 10.0, "wraith": 6.0, "shaman": 4.0}
		var z := {"name": w[1], "kind": "wild", "level": lvl, "max_level": w[4], "grid": w[2], "biome": w[5],
			"seed": String(w[0]).hash() % 100000, "links": {}, "camps": 7 + int(lvl / 8), "chests": 4,
			"elite_chance": 0.12 + lvl * 0.01, "enemies": enemies, "ground": b["ground"], "tree_tint": b["tree_tint"],
			"density": b.get("density", 1.0), "dead": b.get("dead", 0.1), "rocks": b.get("rocks", 0.12),
			"bones": b.get("bones", false), "outpost": w[6], "world_boss": w[8],
			"resources": {"wood": 3 + int(b.get("density", 1.0) * 3), "ore": 3 + int(b.get("rocks", 0.12) * 10), "herb": 4}}
		if w[7]:
			z["dungeon"] = "Crypte du Roi squelette"
		ZONES[w[0]] = z
		GRID[w[2]] = w[0]
	var dirs := {"north": Vector2i(0, -1), "south": Vector2i(0, 1), "east": Vector2i(1, 0), "west": Vector2i(-1, 0)}
	for id in ZONES:
		var g: Vector2i = ZONES[id]["grid"]
		for d in dirs:
			if id == CAPITAL and CAPITAL_BLOCKED.has(d):
				continue
			var other = GRID.get(g + dirs[d])
			if other == null:
				continue
			if other == CAPITAL and CAPITAL_BLOCKED.has(OPPOSITE_DIR[d]):
				continue
			ZONES[id]["links"][d] = other


func zone_def(zone_id: String) -> Dictionary:
	return ZONES.get(zone_id, ZONES[CAPITAL])


## Danger d'une zone pour un niveau de joueur : vert (facile), jaune (adapté), rouge (dangereux).
func zone_danger(zone_id: String, player_level: int) -> Dictionary:
	var z := zone_def(zone_id)
	if z["kind"] == "town":
		return {"name": "Zone sûre", "color": Color(0.45, 0.75, 1.0)}
	var lo: int = z["level"]
	var hi: int = z["max_level"]
	if player_level >= int((lo + hi) / 2.0 + 0.5):
		return {"name": "Facile", "color": Color(0.45, 0.95, 0.4)}
	if player_level >= lo - 1:
		return {"name": "Adapté", "color": Color(1.0, 0.85, 0.25)}
	return {"name": "Dangereux", "color": Color(1.0, 0.3, 0.22)}


func xp_for_level(level: int) -> int:
	return int(100.0 * pow(float(level), 1.5))


func class_def(class_id: String) -> Dictionary:
	return CLASSES.get(class_id, CLASSES["warrior"])


func weapon_def(class_id: String) -> Dictionary:
	return WEAPONS[class_def(class_id)["weapon"]]


func skill(skill_id: String) -> Dictionary:
	return SKILLS.get(skill_id, {})


func talents_for(class_id: String) -> Array:
	return CLASS_TALENTS.get(class_id, [])
