extends Node
## Catalogues du jeu : classes, armes, sorts, ennemis, objets, talents.
## Ajouter une classe, une arme ou un sort = ajouter une entrée ici.

const HERO_DIR := "res://assets/kaykit/heroes/"
const SKELETON_DIR := "res://assets/kaykit/skeletons/"
const DUNGEON_DIR := "res://assets/kaykit/dungeon/"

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
	"charge": {"name": "Charge", "type": "dash_strike", "aim": "direction", "range": 9.0, "dmg": 1.5, "stun": 0.6,
		"radius": 2.2, "cd": 7.0, "mana": 20.0, "anim": "2H_Melee_Attack_Chop", "color": Color(1, 0.8, 0.3),
		"desc": "Fonce en ligne droite et frappe autour de soi à l'arrivée."},
	"shatter": {"name": "Fracas", "type": "melee_arc", "aim": "direction", "range": 4.5, "angle": 70.0, "dmg": 2.0,
		"stun": 1.2, "cd": 9.0, "mana": 30.0, "anim": "2H_Melee_Attack_Chop", "hit_delay": 0.35, "color": Color(1, 0.7, 0.3),
		"desc": "Frappe le sol en cône et étourdit."},
	"war_cry": {"name": "Cri de guerre", "type": "buff", "aim": "self", "stat": "power", "mult": 1.4, "duration": 6.0,
		"cd": 15.0, "mana": 25.0, "anim": "Cheer", "color": Color(1, 0.3, 0.2), "desc": "+40 % de puissance pendant 6 s."},
	# --- Épée et bouclier
	"shield_bash": {"name": "Coup de bouclier", "type": "melee_arc", "aim": "direction", "range": 2.6, "angle": 90.0,
		"dmg": 1.2, "stun": 1.5, "cd": 6.0, "mana": 15.0, "anim": "Block_Attack", "hit_delay": 0.2, "color": Color(0.9, 0.9, 1.0),
		"desc": "Étourdit les ennemis devant soi 1,5 s."},
	"holy_hammer": {"name": "Marteau béni", "type": "projectile", "aim": "direction", "range": 12.0, "speed": 16.0,
		"dmg": 1.6, "explode": 2.5, "cd": 5.0, "mana": 20.0, "color": Color(1.0, 0.9, 0.3), "size": 0.3,
		"anim": "1H_Melee_Attack_Chop", "hit_delay": 0.25, "desc": "Projectile sacré qui explose à l'impact."},
	"healing_aura": {"name": "Aura de soin", "type": "heal", "aim": "self", "heal": 0.3, "duration": 5.0,
		"cd": 16.0, "mana": 30.0, "anim": "Spellcast_Raise", "color": Color(1, 1, 0.5),
		"desc": "Rend 30 % des PV max (alliés proches inclus) en 5 s."},
	# --- Bâton de feu
	"fireball": {"name": "Boule de feu", "type": "projectile", "aim": "direction", "range": 14.0, "speed": 18.0,
		"dmg": 1.8, "explode": 3.0, "cd": 4.0, "mana": 20.0, "color": Color(1.0, 0.4, 0.05), "size": 0.35,
		"anim": "Spellcast_Shoot", "hit_delay": 0.25, "desc": "Explose à l'impact."},
	"flame_wall": {"name": "Mur de flammes", "type": "area", "style": "fire", "aim": "area", "range": 10.0, "radius": 3.0,
		"dmg": 0.35, "tick": 0.5, "duration": 4.0, "cd": 10.0, "mana": 35.0, "color": Color(1.0, 0.35, 0.05),
		"anim": "Spellcast_Long", "desc": "Zone de feu qui brûle pendant 4 s."},
	"frost_nova": {"name": "Nova de givre", "type": "self_area", "aim": "self", "radius": 5.0, "dmg": 1.0,
		"slow": 0.5, "slow_time": 3.0, "cd": 8.0, "mana": 25.0, "color": Color(0.5, 0.85, 1.0),
		"anim": "Spellcast_Raise", "desc": "Blesse et ralentit de 50 % autour de soi."},
	# --- Arbalète lourde
	"piercing_shot": {"name": "Tir perçant", "type": "projectile", "aim": "direction", "range": 20.0, "speed": 36.0,
		"dmg": 2.2, "pierce": true, "cd": 6.0, "mana": 20.0, "color": Color(0.6, 1.0, 0.9), "size": 0.18,
		"anim": "2H_Ranged_Shoot", "hit_delay": 0.15, "desc": "Traverse tous les ennemis en ligne."},
	"volley": {"name": "Volée", "type": "projectile", "aim": "direction", "range": 13.0, "speed": 26.0,
		"dmg": 0.8, "count": 5, "spread": 50.0, "cd": 7.0, "mana": 25.0, "color": Color(0.9, 0.85, 0.6), "size": 0.1,
		"anim": "2H_Ranged_Shoot", "hit_delay": 0.15, "desc": "5 carreaux en éventail."},
	"backflip": {"name": "Bond arrière", "type": "leap_back", "aim": "direction", "range": 6.0, "cd": 8.0, "mana": 10.0,
		"anim": "Dodge_Backward", "desc": "Saute en arrière, à l'opposé de la visée."},
	# --- Arbalète de poing
	"bear_trap": {"name": "Piège à ours", "type": "trap", "aim": "area", "range": 8.0, "radius": 1.6, "dmg": 1.0,
		"root": 2.5, "duration": 20.0, "cd": 9.0, "mana": 15.0, "color": Color(0.7, 0.7, 0.7), "anim": "Throw",
		"desc": "Piège qui immobilise le premier ennemi 2,5 s."},
	"sic_em": {"name": "Ordre d'attaque", "type": "pet_command", "aim": "direction", "range": 12.0, "dmg": 2.0,
		"stun": 1.0, "cd": 8.0, "mana": 15.0, "anim": "Interact", "color": Color(0.8, 0.8, 0.8),
		"desc": "Le loup bondit sur la cible et l'étourdit."},
	"explosive_bolt": {"name": "Carreau explosif", "type": "projectile", "aim": "direction", "range": 14.0, "speed": 24.0,
		"dmg": 1.7, "explode": 3.0, "cd": 6.0, "mana": 20.0, "color": Color(1.0, 0.6, 0.2), "size": 0.18,
		"anim": "1H_Ranged_Shoot", "hit_delay": 0.12, "desc": "Explose à l'impact."},
	# --- Grimoire démoniaque
	"summon_imps": {"name": "Diablotins", "type": "summon", "aim": "self", "summon": "imp", "count": 2,
		"duration": 15.0, "cd": 12.0, "mana": 35.0, "anim": "Spellcast_Raise", "color": Color(1, 0.3, 0.2),
		"desc": "Invoque 2 diablotins qui lancent des flammes."},
	"life_drain": {"name": "Drain de vie", "type": "projectile", "aim": "direction", "range": 13.0, "speed": 16.0,
		"dmg": 1.4, "drain": 0.6, "cd": 5.0, "mana": 20.0, "color": Color(0.3, 1.0, 0.4), "size": 0.25,
		"anim": "Spellcast_Shoot", "hit_delay": 0.25, "desc": "Blesse et rend 60 % des dégâts en PV."},
	"corruption": {"name": "Corruption", "type": "area", "style": "shadow", "aim": "area", "range": 10.0, "radius": 4.0,
		"dmg": 0.4, "tick": 0.5, "duration": 3.0, "slow": 0.35, "slow_time": 1.0, "cd": 10.0, "mana": 30.0,
		"color": Color(0.5, 0.1, 0.8), "anim": "Spellcast_Long", "desc": "Zone qui ronge et ralentit."},

	# --- Ultimes
	"whirlwind": {"name": "Tourbillon", "type": "self_area", "style": "spin", "aim": "self", "radius": 3.5, "dmg": 0.6, "tick": 0.3,
		"duration": 3.0, "cd": 40.0, "mana": 50.0, "anim": "2H_Melee_Attack_Spinning", "color": Color(1, 0.5, 0.2),
		"desc": "Tourne 3 s en frappant tout autour (on peut bouger)."},
	"consecration": {"name": "Consécration", "type": "area", "style": "holy", "aim": "self", "radius": 6.0, "dmg": 0.45, "tick": 0.5,
		"duration": 6.0, "heal_tick": 0.025, "cd": 45.0, "mana": 50.0, "color": Color(1, 0.9, 0.4),
		"anim": "Spellcast_Long", "desc": "Sol sacré : blesse les ennemis, soigne les alliés."},
	"meteor": {"name": "Météore", "type": "area", "style": "meteor", "aim": "area", "range": 12.0, "radius": 5.0, "dmg": 5.0,
		"delay": 1.0, "stun": 1.0, "cd": 40.0, "mana": 60.0, "color": Color(1, 0.3, 0.0),
		"anim": "Spellcast_Long", "desc": "Un météore s'écrase après 1 s."},
	"arrow_rain": {"name": "Pluie de flèches", "type": "area", "style": "arrows", "aim": "area", "range": 14.0, "radius": 5.0,
		"dmg": 0.45, "tick": 0.3, "duration": 3.0, "cd": 40.0, "mana": 50.0, "color": Color(0.9, 0.9, 0.6),
		"anim": "2H_Ranged_Aiming", "desc": "Zone criblée de flèches pendant 3 s."},
	"pack_frenzy": {"name": "Frénésie de la meute", "type": "summon", "aim": "self", "summon": "wolf", "count": 2,
		"duration": 12.0, "cd": 45.0, "mana": 50.0, "anim": "Cheer", "color": Color(1, 0.6, 0.2),
		"desc": "Appelle 2 loups pour 12 s."},
	"infernal_golem": {"name": "Golem infernal", "type": "summon", "aim": "self", "summon": "golem", "count": 1,
		"duration": 15.0, "cd": 50.0, "mana": 60.0, "anim": "Spellcast_Raise", "color": Color(1, 0.3, 0.1),
		"desc": "Invoque un colosse de feu pour 15 s."},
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
	"skeleton_king": {"name": "Roi squelette", "model": "Skeleton_Warrior.glb", "weapon": "Skeleton_Axe.gltf",
		"hp": 950.0, "dmg": 20.0, "speed": 3.8, "range": 3.4, "interval": 2.0, "xp": 220, "scale": 2.2,
		"tint": Color(1.0, 0.85, 0.6), "boss": true},
}

const DIFFICULTIES := [
	{"name": "Normal", "hp": 1.0, "dmg": 1.0, "loot": 1.0, "ilvl": 0, "color": Color(0.8, 0.8, 0.8)},
	{"name": "Cauchemar", "hp": 2.2, "dmg": 1.6, "loot": 1.6, "ilvl": 3, "color": Color(0.9, 0.6, 0.2)},
	{"name": "Enfer", "hp": 4.5, "dmg": 2.4, "loot": 2.4, "ilvl": 6, "color": Color(1.0, 0.25, 0.2)},
]

# --------------------------------------------------------------------------
# Objets
# --------------------------------------------------------------------------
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
