class_name Story
extends RefCounted
## Campagne « La Dernière Braise » : personnages, actes, quêtes et dialogues.
## Tout le contenu narratif est ici ; la logique est dans Campaign (autoload) et QuestLayer.
##
## Réplique   : [personnage, texte] ou [personnage, texte, condition] (condition = drapeau, "!drapeau" = inverse).
## Choix      : {"choice": [[texte du bouton, drapeau posé], ...]}
## Étapes     : type = talk, reach, kill, camps, pickup, use, defend, boss, dungeon
##   zone     : zone où se passe l'étape ("capital" = la ville)
##   at       : lieu dans la zone : "outpost", "arena", "dungeon", "spot:N" (N de 0 à 9)
##   say      : dialogue joué quand l'étape se termine (ou la conversation d'une étape talk)
##   intro    : dialogue joué juste avant un combat de boss
## Points 0 à 5 : quêtes principales ; points 6 à 9 : quêtes secondaires.

const TITLE := "La Dernière Braise"

# --------------------------------------------------------------------------
# Personnages. hide = pièces du modèle masquées, nodes = armes visibles.
# --------------------------------------------------------------------------
const SPEAKERS := {
	"narr": {"name": "", "color": Color(0.85, 0.78, 0.68)},
	"hero": {"name": "Porte-Braise", "color": Color(1.0, 0.82, 0.48)},
	"braise": {"name": "La voix dans la Braise", "color": Color(1.0, 0.5, 0.15), "flame": true},
	"maelle": {"name": "Maëlle", "title": "Gardienne du Brasier", "model": "Mage.glb", "nodes": ["2H_Staff"],
		"hide": ["Mage_Hat"], "tint": Color(1.0, 0.92, 0.8), "color": Color(1.0, 0.86, 0.5)},
	"odran": {"name": "Odran", "title": "Chancelier de Braiseval", "model": "Mage.glb", "nodes": ["Spellbook"],
		"tint": Color(0.75, 0.45, 0.4), "color": Color(0.95, 0.5, 0.4)},
	"roderic": {"name": "Roderic", "title": "Capitaine de la garde", "model": "Knight.glb", "nodes": ["1H_Sword", "Badge_Shield"],
		"hide": ["Knight_Helmet"], "tint": Color(1, 1, 1), "color": Color(0.7, 0.8, 1.0)},
	"torvald": {"name": "Torvald", "title": "Forgeron", "model": "Barbarian.glb", "nodes": ["1H_Axe"],
		"tint": Color(1.0, 0.85, 0.75), "color": Color(1.0, 0.65, 0.35)},
	"isaure": {"name": "Isaure", "title": "Éclaireuse", "model": "Rogue.glb", "nodes": ["1H_Crossbow"],
		"tint": Color(1, 1, 1), "color": Color(0.6, 0.95, 0.6)},
	"ewen": {"name": "Ewen", "title": "Ermite des brumes", "model": "Mage.glb", "nodes": ["2H_Staff"],
		"tint": Color(0.6, 0.85, 0.6), "color": Color(0.6, 0.9, 0.6)},
	"kael": {"name": "Kaël", "title": "Chevalier renégat", "model": "Knight.glb", "nodes": ["2H_Sword"],
		"tint": Color(0.5, 0.42, 0.5), "color": Color(0.8, 0.6, 0.8)},
	"ysolde": {"name": "Ysolde", "title": "La Veuve grise", "model": "Rogue_Hooded.glb", "nodes": ["Knife", "Knife_Offhand"],
		"tint": Color(0.68, 0.7, 0.85), "color": Color(0.75, 0.8, 1.0)},
	"aldric": {"name": "Aldric", "title": "Premier roi de Braiseval", "skeleton": "Skeleton_Warrior.glb",
		"tint": Color(1.0, 0.85, 0.55), "color": Color(1.0, 0.85, 0.45)},
	"garrec": {"name": "Garrec", "title": "Le Fossoyeur", "skeleton": "Skeleton_Warrior.glb",
		"tint": Color(0.75, 0.65, 0.5), "color": Color(0.85, 0.75, 0.55)},
	"morvan": {"name": "Morvan", "title": "Lame du Voile", "model": "Rogue_Hooded.glb", "nodes": ["Knife"],
		"tint": Color(0.45, 0.45, 0.5), "color": Color(0.7, 0.72, 0.8)},
	"vase": {"name": "Mère Vase", "title": "Celle qui dort dessous", "skeleton": "Skeleton_Mage.glb",
		"tint": Color(0.45, 0.8, 0.45), "color": Color(0.55, 0.9, 0.5)},
	"contremaitre": {"name": "Le Contremaître", "title": "Cœur des Forges", "skeleton": "Skeleton_Warrior.glb",
		"tint": Color(0.6, 0.65, 0.75), "color": Color(0.7, 0.8, 0.95)},
	"noye": {"name": "Capitaine Hale", "title": "Le Noyé", "skeleton": "Skeleton_Rogue.glb",
		"tint": Color(0.4, 0.65, 0.85), "color": Color(0.5, 0.8, 1.0)},
	"givre": {"name": "La Gardienne d'Hiver", "title": "Première des Gardiennes", "skeleton": "Skeleton_Mage.glb",
		"tint": Color(0.65, 0.85, 1.0), "color": Color(0.7, 0.9, 1.0)},
	"vorhal": {"name": "Vorhal", "title": "La Première Flamme", "color": Color(1.0, 0.35, 0.1), "flame": true},
	# Habitants et donneurs de quêtes secondaires
	"berthe": {"name": "Berthe", "title": "Marchande", "model": "Rogue.glb", "nodes": [], "tint": Color(1.0, 0.8, 0.7), "color": Color(1.0, 0.8, 0.6)},
	"garde": {"name": "Garde", "title": "Garde de Braiseval", "model": "Knight.glb", "nodes": ["1H_Sword", "Round_Shield"], "tint": Color(0.85, 0.8, 0.8), "color": Color(0.8, 0.82, 0.9)},
	"mireille": {"name": "Mireille", "title": "Herboriste", "model": "Mage.glb", "nodes": [], "hide": ["Mage_Hat"], "tint": Color(0.75, 0.95, 0.7), "color": Color(0.7, 0.95, 0.6)},
	"anselme": {"name": "Anselme", "title": "Meunier", "model": "Barbarian.glb", "nodes": ["Mug"], "tint": Color(1.0, 0.95, 0.85), "color": Color(0.95, 0.85, 0.65)},
	"lucette": {"name": "Lucette", "title": "Passeuse", "model": "Rogue_Hooded.glb", "nodes": [], "tint": Color(0.7, 0.85, 0.7), "color": Color(0.65, 0.85, 0.7)},
	"brann": {"name": "Brann", "title": "Maître mineur", "model": "Barbarian.glb", "nodes": ["2H_Axe"], "tint": Color(0.8, 0.75, 0.75), "color": Color(0.85, 0.75, 0.65)},
	"sigrid": {"name": "Sigrid", "title": "Sentinelle du Col", "model": "Knight.glb", "nodes": ["2H_Sword"], "hide": ["Knight_Helmet"], "tint": Color(1.0, 0.75, 0.65), "color": Color(1.0, 0.7, 0.55)},
	"hugon": {"name": "Hugon", "title": "Péager du pont", "model": "Rogue.glb", "nodes": ["Knife"], "tint": Color(0.75, 0.75, 0.85), "color": Color(0.75, 0.78, 0.9)},
	"oriane": {"name": "Oriane", "title": "Sculptrice", "model": "Mage.glb", "nodes": [], "tint": Color(0.8, 0.75, 0.85), "color": Color(0.85, 0.78, 0.95)},
	"yann": {"name": "Yann", "title": "Gardien du phare", "model": "Barbarian.glb", "nodes": ["Mug"], "tint": Color(0.7, 0.8, 0.95), "color": Color(0.65, 0.82, 1.0)},
	"perrin": {"name": "Frère Perrin", "title": "Ossuariste", "model": "Mage.glb", "nodes": ["Spellbook_open"], "tint": Color(0.9, 0.85, 0.7), "color": Color(0.95, 0.88, 0.7)},
	"zahra": {"name": "Zahra", "title": "Caravanière", "model": "Rogue_Hooded.glb", "nodes": ["1H_Crossbow"], "tint": Color(1.0, 0.85, 0.6), "color": Color(1.0, 0.85, 0.5)},
	"halvard": {"name": "Halvard", "title": "Guide des cimes", "model": "Barbarian.glb", "nodes": ["2H_Axe"], "tint": Color(0.8, 0.9, 1.0), "color": Color(0.75, 0.9, 1.0)},
	"nerea": {"name": "Néréa", "title": "Dernière veilleuse", "model": "Knight.glb", "nodes": ["1H_Sword", "Spike_Shield"], "tint": Color(0.8, 0.55, 0.5), "color": Color(1.0, 0.6, 0.45)},
}

const PROLOGUE := [
	"Il y a trois cents ans, les morts se relevèrent et le monde faillit finir.",
	"Alors le roi Aldric alluma un feu qui ne s'éteint pas. Autour de ce feu, on bâtit une ville : Braiseval.\n\n« Tant que le Grand Brasier brûle, les morts dorment. »",
	"Cette nuit, pour la première fois, la flamme a vacillé.\n\nEt dans les bois, quelque chose a ouvert les yeux.",
]

const ACTS := {
	1: {"name": "La nuit des cendres", "text": "Le Grand Brasier faiblit et les morts marchent."},
	2: {"name": "Les brumes mentent", "text": "Une secte veut éteindre la flamme. Elle prétend avoir ses raisons."},
	3: {"name": "Le fer et la pierre", "text": "La dernière braise-mère dort sous les montagnes."},
	4: {"name": "La vérité des os", "text": "Pour savoir ce que cache le Brasier, il faut le demander à celui qui l'a allumé."},
	5: {"name": "La trahison", "text": "Le feu de Braiseval ne protège plus personne."},
	6: {"name": "La dernière braise", "text": "Au fond du volcan, la Première Flamme a faim."},
}

# Ambiance des donjons de l'histoire : teintes, lumières et ennemis.
const THEMES := {
	"crypte": {"tile": Color(0.72, 0.64, 0.62), "light": Color(0.85, 0.55, 0.4), "fire": Color(1.0, 0.55, 0.15),
		"bg": Color(0.02, 0.012, 0.012), "fog": Color(0.08, 0.04, 0.03),
		"enemies": {"minion": 45.0, "warrior": 25.0, "rogue": 15.0, "archer": 15.0}},
	"temple": {"tile": Color(0.5, 0.68, 0.52), "light": Color(0.45, 0.85, 0.5), "fire": Color(0.5, 1.0, 0.45),
		"bg": Color(0.01, 0.025, 0.015), "fog": Color(0.04, 0.1, 0.06),
		"enemies": {"minion": 30.0, "rogue": 20.0, "mage": 20.0, "exploder": 15.0, "shaman": 10.0}},
	"forge": {"tile": Color(0.66, 0.5, 0.42), "light": Color(1.0, 0.5, 0.2), "fire": Color(1.0, 0.45, 0.1),
		"bg": Color(0.03, 0.012, 0.005), "fog": Color(0.14, 0.05, 0.02),
		"enemies": {"warrior": 35.0, "brute": 18.0, "archer": 22.0, "exploder": 15.0, "minion": 10.0}},
	"cale": {"tile": Color(0.48, 0.58, 0.72), "light": Color(0.4, 0.65, 1.0), "fire": Color(0.4, 0.75, 1.0),
		"bg": Color(0.008, 0.015, 0.03), "fog": Color(0.03, 0.07, 0.12),
		"enemies": {"rogue": 30.0, "archer": 25.0, "warrior": 20.0, "wraith": 15.0, "shaman": 10.0}},
	"tombeau": {"tile": Color(0.85, 0.75, 0.55), "light": Color(1.0, 0.8, 0.45), "fire": Color(1.0, 0.8, 0.3),
		"bg": Color(0.025, 0.018, 0.008), "fog": Color(0.12, 0.09, 0.04),
		"enemies": {"warrior": 30.0, "brute": 18.0, "archer": 20.0, "mage": 15.0, "wraith": 17.0}},
	"sanctuaire": {"tile": Color(0.8, 0.62, 0.55), "light": Color(1.0, 0.45, 0.25), "fire": Color(1.0, 0.25, 0.1),
		"bg": Color(0.03, 0.008, 0.008), "fog": Color(0.14, 0.03, 0.02),
		"enemies": {"exploder": 30.0, "wraith": 25.0, "mage": 20.0, "warrior": 25.0}},
	"glace": {"tile": Color(0.68, 0.82, 0.95), "light": Color(0.6, 0.85, 1.0), "fire": Color(0.55, 0.85, 1.0),
		"bg": Color(0.02, 0.03, 0.045), "fog": Color(0.1, 0.15, 0.2),
		"enemies": {"warrior": 25.0, "wraith": 25.0, "mage": 20.0, "brute": 18.0, "shaman": 12.0}},
	"volcan": {"tile": Color(0.5, 0.32, 0.3), "light": Color(1.0, 0.3, 0.12), "fire": Color(1.0, 0.3, 0.05),
		"bg": Color(0.04, 0.008, 0.0), "fog": Color(0.2, 0.05, 0.01),
		"enemies": {"brute": 22.0, "exploder": 20.0, "cult_knight": 18.0, "cult_priest": 15.0, "wraith": 15.0, "warrior": 10.0}},
}

# --------------------------------------------------------------------------
# Quêtes principales (dans l'ordre)
# --------------------------------------------------------------------------
const MAIN := [
	# ==================================================================== ACTE I
	{"id": "m01", "act": 1, "level": 1, "name": "L'étincelle",
		"desc": "Le Grand Brasier de Braiseval a vacillé. Sa gardienne cherche de l'aide parmi les voyageurs.",
		"steps": [
			{"type": "talk", "zone": "capital", "npc": "maelle", "text": "Parler à Maëlle, près du Brasier", "say": [
				["maelle", "Recule du feu, voyageur ! Il n'est plus lui-même ce soir."],
				["narr", "Une braise jaillit du Brasier. Elle flotte un instant, puis se pose dans ta paume. Elle ne brûle pas."],
				["maelle", "Par la Flamme… Elle t'a choisi. Trois cents ans que ce n'était plus arrivé."],
				["hero", "Qu'est-ce que c'est ?"],
				["maelle", "Un éclat du Grand Brasier. Celui ou celle qui le porte s'appelle un Porte-Braise. Et si nous en avons un, c'est que nous allons en avoir besoin."],
				["braise", "…enfin. Une main chaude."],
				["hero", "Tu as entendu ça ?"],
				["maelle", "Entendu quoi ? Va voir le capitaine Roderic. Ses hommes disent que les tombes du bois se sont ouvertes."],
			]},
			{"type": "talk", "zone": "capital", "npc": "roderic", "text": "Parler au capitaine Roderic", "say": [
				["roderic", "Un Porte-Braise. Mon grand-père en parlait comme d'une légende. J'espérais quelqu'un de plus… grand."],
				["hero", "La légende fait ce qu'elle peut."],
				["roderic", "Ha ! Bien. Mon éclaireuse, Isaure, tient l'avant-poste du Bois des Cendres, à l'ouest. Elle est seule contre tout un cimetière."],
				["roderic", "Rejoins-la avant qu'elle ne fasse une bêtise héroïque. Elle adore ça."],
			]},
		], "reward": {"gold": 30, "potions": 2}},
	{"id": "m02", "act": 1, "level": 1, "name": "Les morts marchent",
		"desc": "Isaure, l'éclaireuse, tient seule l'avant-poste de la Clairière dans le Bois des Cendres, à l'ouest de la capitale.",
		"steps": [
			{"type": "talk", "zone": "bois_cendres", "npc": "isaure", "at": "outpost", "text": "Rejoindre Isaure à l'avant-poste de la Clairière", "say": [
				["isaure", "Une personne vivante ! Attends, tu respires ? Oui. Parfait, c'est mon seul critère."],
				["isaure", "Moi c'est Isaure. Les tombes se vident depuis hier soir. Ils ne sont pas malins, mais ils sont nombreux et très ponctuels."],
				["isaure", "Fais de la place autour de l'avant-poste. Moi, je couvre tes arrières. De loin. De très loin."],
			]},
			{"type": "kill", "zone": "bois_cendres", "n": 8, "text": "Vaincre des morts-vivants dans le Bois des Cendres"},
			{"type": "camps", "zone": "bois_cendres", "n": 1, "text": "Nettoyer un camp de squelettes"},
			{"type": "talk", "zone": "bois_cendres", "npc": "isaure", "at": "outpost", "text": "Retourner voir Isaure", "say": [
				["isaure", "J'ai compté. Pas mal du tout. Le dernier, je crois qu'il s'est excusé."],
				["isaure", "Quelque chose cloche, par contre. Ils ne rôdent pas au hasard : ils cherchent. Ils creusent autour des vieux feux de guet."],
				["braise", "Les feux… Rallume-les. Je t'aiderai."],
				["hero", "Et si on rallumait ces feux ?"],
				["isaure", "Avec quoi ? Ils sont morts depuis un siècle… Oh. Avec ta main qui brille. D'accord."],
			]},
		], "reward": {"gold": 40, "item": {"slot": "boots", "rarity": 1, "name": "Bottes de l'Éclaireuse"}}},
	{"id": "m03", "act": 1, "level": 2, "name": "Les feux de guet",
		"desc": "Trois anciens feux de guet entourent le Bois des Cendres. La braise que tu portes peut les rallumer.",
		"steps": [
			{"type": "use", "zone": "bois_cendres", "n": 3, "object": "brasero", "text": "Rallumer les feux de guet", "verb": "Allumer",
				"guards": ["minion", "minion", "archer"]},
			{"type": "defend", "zone": "bois_cendres", "at": "spot:3", "waves": 3, "mobs": ["minion", "minion", "rogue", "archer"],
				"text": "Tenir le dernier feu contre l'assaut", "say": [
				["narr", "Les trois feux brûlent. Au loin, sous la terre, une cloche fêlée répond."],
				["isaure", "Ça, c'est la cloche du caveau. Garrec, le fossoyeur, la sonnait à chaque enterrement."],
				["hero", "Où est-il maintenant ?"],
				["isaure", "On l'a enterré il y a quarante ans."],
			]},
		], "reward": {"gold": 60}},
	{"id": "m04", "act": 1, "level": 3, "name": "Le Fossoyeur",
		"desc": "La cloche du vieux caveau sonne sous le Bois des Cendres. Garrec, mort depuis quarante ans, y rassemble les siens.",
		"steps": [
			{"type": "dungeon", "zone": "bois_cendres", "title": "Caveau des Fossoyeurs", "boss": "garrec", "rooms": 5, "theme": "crypte",
				"text": "Vaincre Garrec dans le Caveau des Fossoyeurs", "intro": [
				["garrec", "Quarante ans que je creuse. Quarante ans que je couche les gens de Braiseval dans la bonne terre."],
				["garrec", "Ils ne dorment pas, tu entends ? Ils n'ont JAMAIS dormi. Ils brûlent !"],
				["braise", "Il délire. Prends ce qu'il garde."],
			], "say": [
				["garrec", "Ah… Il fait froid. Enfin… il fait froid."],
				["narr", "Dans la poitrine du fossoyeur luit un tison gros comme le poing. Il rejoint la braise dans ta main."],
				["braise", "Une braise-mère. Il y en a trois. Avec elles, le Grand Brasier brûlera comme au premier jour."],
			]},
			{"type": "talk", "zone": "capital", "npc": "odran", "text": "Rapporter la braise-mère au chancelier Odran", "say": [
				["odran", "Une braise-mère. Je n'en avais vu que dans les livres. Permettez que je… Merci."],
				["maelle", "Chancelier, c'est à la Gardienne de la recevoir."],
				["odran", "Et vous la recevrez, ma chère, dès que les trois seront réunies. En attendant, elle sera au coffre."],
				["hero", "Garrec a dit que les morts ne dormaient pas. Qu'ils brûlaient."],
				["odran", "Les morts disent beaucoup de choses. C'est même là tout notre problème."],
				["odran", "Le blé des Prairies d'Ambre n'arrive plus. Voyez ce qui s'y passe. Une ville qui a faim cesse vite de croire aux légendes."],
			]},
		], "reward": {"gold": 90, "item": {"slot": "amulet", "rarity": 2, "name": "Clochette du Fossoyeur"}}},
	{"id": "m05", "act": 1, "level": 4, "name": "Le grain et la peur",
		"desc": "Les Prairies d'Ambre nourrissent la capitale. Plus aucun chariot n'en revient.",
		"steps": [
			{"type": "talk", "zone": "prairies_ambre", "npc": "anselme", "at": "outpost", "text": "Parler à Anselme, le meunier", "say": [
				["anselme", "Des squelettes ? Non non. Des gens. Des gens bien vivants, avec des capuches grises."],
				["anselme", "Ils n'ont pas volé le grain pour le manger. Ils l'ont pris pour que Braiseval ait faim. C'est pire, non ?"],
				["anselme", "Ils ont laissé des sacs un peu partout en fuyant ma fourche. Si tu pouvais…"],
			]},
			{"type": "pickup", "zone": "prairies_ambre", "n": 5, "object": "sac", "item": "Sac de grain", "text": "Récupérer les sacs de grain volés",
				"guards": ["cultist"]},
			{"type": "defend", "zone": "prairies_ambre", "at": "spot:5", "waves": 3, "mobs": ["cultist", "cultist", "cult_priest"],
				"text": "Protéger le chariot de grain", "say": [
				["narr", "Le dernier assaillant porte au cou un médaillon : une flamme barrée d'un trait."],
				["anselme", "Les Éteigneurs. Je croyais que c'était une histoire pour faire peur aux enfants."],
				["anselme", "Ils veulent éteindre le Grand Brasier. Quel genre de fou voudrait ça ?"],
			]},
		], "reward": {"gold": 110, "item": {"slot": "gloves", "rarity": 1, "name": "Mitaines du Meunier"}}},
	{"id": "m06", "act": 1, "level": 5, "name": "Le masque gris",
		"desc": "Un lieutenant des Éteigneurs, Morvan, a installé son camp dans les Prairies d'Ambre.",
		"steps": [
			{"type": "kill", "zone": "prairies_ambre", "n": 9, "mobs": ["cultist", "cultist", "cult_priest"], "faction": "cult",
				"text": "Démanteler les patrouilles des Éteigneurs"},
			{"type": "boss", "zone": "prairies_ambre", "boss": "morvan", "text": "Affronter Morvan, la Lame du Voile", "intro": [
				["morvan", "Porte-Braise. Tu sais au moins ce que tu tiens dans la main ?"],
				["hero", "De quoi t'éclairer le visage."],
				["morvan", "Tu tiens le bûcher de tes pères. Et tu en es fier."],
			], "say": [
				["morvan", "Regarde… dans la flamme. Regarde vraiment. Il y a… des visages…"],
				["braise", "Ne l'écoute pas. Les fous voient des visages partout."],
				["narr", "Tu regardes la braise malgré toi. Elle n'est que lumière. Presque trop vite."],
			]},
			{"type": "talk", "zone": "capital", "npc": "maelle", "text": "Raconter tout cela à Maëlle", "say": [
				["maelle", "Des visages dans la flamme ? Ysolde disait la même chose."],
				["hero", "Ysolde ?"],
				["maelle", "Ma sœur. Gardienne avant moi. Un matin, elle a voulu noyer le Brasier sous la neige de tout un hiver. On l'a bannie."],
				["maelle", "On l'appelle la Veuve grise, à présent. C'est elle qui mène les Éteigneurs."],
				["maelle", "Une braise-mère est enfouie dans le Marais des Brumes, au sud. Trouve-la avant elle. S'il te plaît."],
			]},
		], "reward": {"gold": 150, "item": {"slot": "weapon", "rarity": 2}}},
	# ==================================================================== ACTE II
	{"id": "m07", "act": 2, "level": 6, "name": "Les lys-lanternes",
		"desc": "Nul ne traverse les brumes du marais sans lumière. Un ermite nommé Ewen saurait comment les lever.",
		"steps": [
			{"type": "talk", "zone": "marais_brumes", "npc": "ewen", "at": "spot:0", "text": "Trouver Ewen l'ermite dans le marais", "say": [
				["ewen", "Chut. Elle dort."],
				["hero", "Qui ça ?"],
				["ewen", "La vase. Elle a un prénom, mais il est très long et surtout fait de bulles."],
				["ewen", "Tu veux passer les brumes ? Il me faut des lys-lanternes. Quatre. Ils poussent là où quelqu'un s'est noyé en paix."],
				["ewen", "Il y en a de moins en moins."],
			]},
			{"type": "pickup", "zone": "marais_brumes", "n": 4, "from": 1, "object": "lys", "item": "Lys-lanterne", "text": "Cueillir des lys-lanternes",
				"guards": ["exploder", "minion"]},
			{"type": "talk", "zone": "marais_brumes", "npc": "ewen", "at": "spot:0", "text": "Rapporter les lys à Ewen", "say": [
				["narr", "L'ermite souffle sur les fleurs. Une clarté verte repousse la brume, et des silhouettes d'os apparaissent au loin."],
				["ewen", "Des totems. Ce n'est pas elle qui les a plantés. Ce sont des gens en gris. Ils la gardent endormie."],
				["hero", "Pourquoi ?"],
				["ewen", "Parce qu'elle a avalé une étoile. Et que l'étoile veut sortir."],
			]},
		], "reward": {"gold": 160, "potions": 2}},
	{"id": "m08", "act": 2, "level": 7, "name": "Celle qui dort dessous",
		"desc": "Trois totems scellent le Temple englouti. La seconde braise-mère est à l'intérieur, avec ce qui l'a avalée.",
		"steps": [
			{"type": "use", "zone": "marais_brumes", "n": 3, "from": 1, "object": "totem", "text": "Briser les totems d'os", "verb": "Briser",
				"guards": ["cultist", "cult_priest", "shaman"]},
			{"type": "dungeon", "zone": "marais_brumes", "title": "Temple englouti", "boss": "mere_vase", "rooms": 6, "theme": "temple",
				"text": "Vaincre Mère Vase dans le Temple englouti", "intro": [
				["vase", "Petite lumière… petite lumière… tu viens me reprendre la mienne ?"],
				["vase", "Je l'ai prise pour qu'elle se taise. Elle pleurait, au fond. Elle pleurait avec mille voix."],
				["braise", "Tue-la. Tue-la vite."],
			], "say": [
				["vase", "Alors porte-les… toi. Moi, je veux… dormir…"],
				["narr", "La deuxième braise-mère se pose dans ta paume. Elle est plus lourde que la première."],
				["hero", "Tu m'as pressé de la tuer."],
				["braise", "Elle souffrait. N'est-ce pas ce que fait un héros ? Abréger."],
			]},
		], "reward": {"gold": 200, "item": {"slot": "ring", "rarity": 2, "name": "Anneau des Noyés"}}},
	{"id": "m09", "act": 2, "level": 8, "name": "Le col ardent",
		"desc": "Les Éteigneurs ont pris le col des Marches de Braise, au nord du Bois des Cendres. Des gardes y sont prisonniers.",
		"steps": [
			{"type": "talk", "zone": "capital", "npc": "roderic", "text": "Faire le point avec le capitaine Roderic", "say": [
				["roderic", "Deux sur trois. Tu avances plus vite que mes rapports."],
				["roderic", "Moi, je recule. J'ai perdu le col ardent, dans les Marches de Braise. Une patrouille entière, prise vivante."],
				["roderic", "Celui qui les a pris connaît nos tours de garde. Nos signaux. Mes ordres."],
				["hero", "Un ancien garde ?"],
				["roderic", "Mon frère."],
			]},
			{"type": "use", "zone": "marches_braise", "n": 3, "object": "cage", "text": "Libérer les gardes prisonniers", "verb": "Ouvrir",
				"guards": ["cultist", "cult_knight", "cult_priest"]},
			{"type": "kill", "zone": "marches_braise", "n": 10, "from": 3, "mobs": ["cultist", "cult_knight", "cult_priest"], "faction": "cult",
				"text": "Chasser les Éteigneurs du col"},
		], "reward": {"gold": 220, "item": {"slot": "helm", "rarity": 2, "name": "Heaume du Col ardent"}}},
	{"id": "m10", "act": 2, "level": 9, "name": "Le frère du capitaine",
		"desc": "Kaël, le frère de Roderic, a rejoint les Éteigneurs. Il t'attend, seul, au milieu des Marches de Braise.",
		"steps": [
			{"type": "boss", "zone": "marches_braise", "boss": "kael", "text": "Affronter Kaël le renégat", "intro": [
				["kael", "Je t'attendais. J'ai renvoyé les autres : je ne voulais pas qu'ils meurent pour ma dispute."],
				["hero", "Ton frère te croit fou."],
				["kael", "J'étais de garde au Brasier, la nuit où notre mère est morte. Je l'ai vue y entrer. Pas son corps. Elle."],
				["kael", "Elle a crié jusqu'au matin. En garde, Porte-Braise."],
			], "say": [
				["narr", "Kaël tombe à genoux. Sa lame est brisée."],
				["kael", "Finis, ou laisse-moi partir. Mais arrête de leur apporter du bois."],
				{"choice": [["L'épargner", "kael_epargne"], ["En finir", "kael_mort"]]},
				["kael", "…Merci. Il y a des stèles dans la Forêt Pétrifiée. Lis-les avant de rapporter la troisième. Dis à Roderic… non. Ne lui dis rien.", "kael_epargne"],
				["kael", "Bien. Je saurai bientôt… si j'avais raison.", "kael_mort"],
				["narr", "Une petite lueur quitte son corps et file vers le sud-est. Vers Braiseval. Vers le Brasier.", "kael_mort"],
			]},
			{"type": "talk", "zone": "capital", "npc": "roderic", "text": "Parler à Roderic", "say": [
				["roderic", "Alors ?"],
				["hero", "Il est vivant. Il est parti.", "kael_epargne"],
				["roderic", "Vivant. Bien. C'est… Bien. Je n'ai rien entendu, et toi tu n'as rien dit.", "kael_epargne"],
				["hero", "Il s'est battu avec honneur.", "kael_mort"],
				["roderic", "Il était le meilleur de nous deux. Il l'a toujours été. Laisse-moi un moment.", "kael_mort"],
				["roderic", "Torvald te cherche, à la forge. Il parle de la troisième braise. Et de son fils."],
			]},
		], "reward": {"gold": 260, "item": {"slot": "chest", "rarity": 2, "name": "Cuirasse du Renégat"}}},
	# ==================================================================== ACTE III
	{"id": "m11", "act": 3, "level": 9, "name": "Le fils du forgeron",
		"desc": "Le fils de Torvald travaillait dans les mines des Collines Rouillées. Elles ne répondent plus.",
		"steps": [
			{"type": "talk", "zone": "capital", "npc": "torvald", "text": "Parler à Torvald, à la forge", "say": [
				["torvald", "Mon garçon, Joren. Il est mineur aux Collines Rouillées. Vingt-deux ans, têtu comme une enclume."],
				["torvald", "La mine a ouvert une galerie sur quelque chose de vieux. Des forges d'avant la ville. Et depuis, plus de lettre."],
				["torvald", "Pour descendre là-dedans, il te faut une clé en fer d'étoile. Rapporte du minerai à Brann, là-bas. Il saura la couler."],
				["torvald", "Et si tu vois mon fils… dis-lui que la soupe l'attend. Il comprendra."],
			]},
			{"type": "talk", "zone": "collines_rouillees", "npc": "brann", "at": "outpost", "text": "Parler à Brann, à l'avant-poste de la Mine", "say": [
				["brann", "Joren ? Il est descendu le premier. Il descend toujours le premier, cet idiot. Quarante gars l'ont suivi."],
				["brann", "Le fer d'étoile affleure un peu partout. Rapporte-m'en cinq morceaux et je te fais ta clé avant la nuit."],
			]},
			{"type": "pickup", "zone": "collines_rouillees", "n": 5, "object": "minerai", "item": "Fer d'étoile", "text": "Ramasser du fer d'étoile",
				"guards": ["warrior", "archer"]},
			{"type": "camps", "zone": "collines_rouillees", "n": 2, "text": "Dégager la route de la mine (camps)"},
			{"type": "talk", "zone": "collines_rouillees", "npc": "brann", "at": "outpost", "text": "Donner le fer d'étoile à Brann", "say": [
				["brann", "Et voilà. La clé des Forges englouties. L'entrée est plus à l'est, dans les Gorges de Fer."],
				["brann", "La nuit, on entend des marteaux. Quarante marteaux. Bien en rythme."],
				["hero", "Combien de mineurs sont descendus, déjà ?"],
				["brann", "…Quarante et un, avec Joren."],
			]},
		], "reward": {"gold": 280, "item": {"slot": "gloves", "rarity": 2, "name": "Gantelets de Fer d'étoile"}}},
	{"id": "m12", "act": 3, "level": 11, "name": "Quarante marteaux",
		"desc": "Au fond des Gorges de Fer, les Forges englouties se sont remises à battre.",
		"steps": [
			{"type": "dungeon", "zone": "gorges_fer", "title": "Forges englouties", "boss": "contremaitre", "rooms": 7, "theme": "forge",
				"text": "Arrêter le Contremaître des Forges englouties", "intro": [
				["contremaitre", "RETARD. QUARANTE ET UN À L'APPEL. IL EN MANQUE UN AU POSTE."],
				["narr", "Derrière la machine, un jeune homme est debout devant une enclume. Il tient son marteau en l'air. Il ne l'abat pas."],
				["hero", "Joren ! La soupe t'attend !"],
				["narr", "Le jeune homme cligne des yeux, lâche le marteau et court."],
				["contremaitre", "PRODUCTION INTERROMPUE. ON VA T'EMBAUCHER."],
			], "say": [
				["contremaitre", "FIN… DE… JOURNÉE."],
				["narr", "Le foyer de la machine s'ouvre. La troisième braise-mère s'y consume, et tes trois éclats se mettent à chanter."],
				["braise", "Toutes. Tu les as toutes. Rapporte-les. Rapporte-les-moi."],
				["hero", "« Moi » ?"],
				["braise", "…Au Brasier. J'ai dit : au Brasier."],
			]},
		], "reward": {"gold": 340, "item": {"slot": "weapon", "rarity": 3, "name": "Œuvre du Contremaître"}}},
	{"id": "m13", "act": 3, "level": 12, "name": "Ce que disent les stèles",
		"desc": "La voix de la braise a glissé. Des stèles, dans la Forêt Pétrifiée, racontent ce qui s'est passé avant Braiseval.",
		"steps": [
			{"type": "use", "zone": "foret_petrifiee", "n": 3, "object": "stele", "text": "Lire les stèles anciennes", "verb": "Lire",
				"guards": ["wraith", "warrior", "shaman"], "each": [
				[["narr", "« Il y avait une flamme sous la montagne, avant les hommes. Elle s'appelait Vorhal, et elle avait faim. »"]],
				[["narr", "« Les morts se levaient pour la fuir. Le roi Aldric descendit lui parler. Il revint avec un feu dans une coupe. »"]],
				[["narr", "« Il ne dit à personne ce qu'il avait promis en échange. Mais ceux de la forêt l'avaient entendu. »"],
					["narr", "La fin de la stèle est couverte de mains de pierre. De vraies mains."]],
			]},
			{"type": "defend", "zone": "foret_petrifiee", "at": "spot:4", "waves": 4, "mobs": ["wraith", "warrior", "rogue", "brute"],
				"text": "Survivre au réveil de la forêt", "say": [
				["narr", "Les derniers arbres cessent de craquer. Au centre de la forêt, une forme immense s'est tournée vers toi."],
				["braise", "Partons. Il n'y a rien à apprendre ici."],
				["hero", "C'est la première fois que tu as peur."],
			]},
		], "reward": {"gold": 360, "potions": 3}},
	{"id": "m14", "act": 3, "level": 13, "name": "La dernière sentinelle",
		"desc": "Le gardien des stèles est encore debout. Il garde un nom que Braiseval a oublié.",
		"steps": [
			{"type": "boss", "zone": "foret_petrifiee", "boss": "sentinelle", "text": "Vaincre la Sentinelle pétrifiée", "intro": [
				["narr", "La Sentinelle ne parle pas. Elle désigne la braise dans ta main, puis lève son arme."],
			], "say": [
				["narr", "La pierre se fend. À l'intérieur, une voix d'homme, très vieille et très calme :"],
				["aldric", "Trois cents ans… Dis-leur que je regrette. Non. Viens. Je le leur dirai moi-même."],
				["aldric", "Mon tombeau est sur le Plateau des Ossements. Apporte les sceaux de ma garde, ou la porte te tuera."],
			]},
			{"type": "talk", "zone": "capital", "npc": "maelle", "text": "Demander conseil à Maëlle", "say": [
				["maelle", "Le roi Aldric t'a parlé. Le vrai Aldric."],
				["hero", "Et la braise parle aussi. Elle a dit « rapporte-les-moi »."],
				["maelle", "Montre-moi tes mains. Tu trembles… Écoute. Garde les trois braises sur toi. Ne dis rien à Odran."],
				["maelle", "Isaure est partie vers les Rives Noires chercher une barque pour le Plateau. Elle devait revenir hier."],
			]},
		], "reward": {"gold": 400, "item": {"slot": "chest", "rarity": 3, "name": "Écorce de Pierre"}}},
	# ==================================================================== ACTE IV
	{"id": "m15", "act": 4, "level": 14, "name": "Le phare éteint",
		"desc": "Isaure a disparu près du phare des Rives Noires, à l'est du marais.",
		"steps": [
			{"type": "talk", "zone": "rives_noires", "npc": "yann", "at": "outpost", "text": "Interroger Yann, le gardien du phare", "say": [
				["yann", "Une fille avec une arbalète et trop d'humour ? Oui. Elle m'a gagné ma pipe aux dés."],
				["yann", "Un navire est entré dans la brume sans voiles et sans vent. Elle a voulu « juste jeter un œil »."],
				["yann", "Rallume les balises de la côte. Si le navire voit la lumière, il viendra. Ils viennent toujours, les noyés."],
			]},
			{"type": "use", "zone": "rives_noires", "n": 4, "object": "brasero", "text": "Rallumer les balises de la côte", "verb": "Allumer",
				"guards": ["rogue", "archer", "wraith"]},
			{"type": "defend", "zone": "rives_noires", "at": "spot:4", "waves": 4, "mobs": ["rogue", "archer", "wraith", "brute"],
				"text": "Repousser l'équipage des noyés", "say": [
				["narr", "La brume s'ouvre. Une coque noire s'est échouée sur la grève, son flanc béant comme une porte."],
				["yann", "Le Sans-Retour. J'avais vingt ans quand il a coulé. Mon père était à bord."],
			]},
		], "reward": {"gold": 430, "item": {"slot": "boots", "rarity": 3, "name": "Bottes de Marée"}}},
	{"id": "m16", "act": 4, "level": 15, "name": "Le Sans-Retour",
		"desc": "Isaure est prisonnière dans la cale du navire des noyés.",
		"steps": [
			{"type": "dungeon", "zone": "rives_noires", "title": "Cale du Sans-Retour", "boss": "capitaine_noye", "rooms": 7, "theme": "cale",
				"text": "Sauver Isaure du Capitaine Hale", "intro": [
				["isaure", "Ah, te voilà ! Je te présente le capitaine Hale. Il me demande depuis deux jours où est le nord."],
				["noye", "Le feu, sur la côte. On nous a dit : suivez le feu. On l'a suivi. Il nous a tirés au fond."],
				["noye", "Tu portes le même. JE CONNAIS CETTE LUMIÈRE."],
			], "say": [
				["noye", "Le nord… il est là. Merci, petite."],
				["isaure", "De rien, capitaine."],
				["isaure", "Il n'était pas méchant. Il avait juste très froid et très tort."],
				["isaure", "J'ai fouillé son journal. Tous les naufrages de cette côte ont eu lieu les nuits où le Brasier brûlait le plus fort. Tous."],
				["braise", "Coïncidence."],
				["hero", "Tais-toi."],
			]},
		], "reward": {"gold": 470, "item": {"slot": "ring", "rarity": 3, "name": "Boussole de Hale"}}},
	{"id": "m17", "act": 4, "level": 16, "name": "La garde du roi",
		"desc": "La porte du tombeau d'Aldric ne s'ouvre qu'avec les sceaux de sa garde, dispersés sur le Plateau des Ossements.",
		"steps": [
			{"type": "talk", "zone": "plateau_ossements", "npc": "perrin", "at": "outpost", "text": "Parler à Frère Perrin, à l'Ossuaire", "say": [
				["perrin", "Bienvenue à l'Ossuaire. Ne marchez pas sur Bernard. Ni sur… bon, faites au mieux."],
				["perrin", "Les sceaux ? Quatre capitaines les portent encore. Ils n'ont jamais quitté leur poste, même après qu'on les y eut enterrés."],
				["perrin", "Vous savez ce qui me trouble ? J'ai compté tous les os du plateau. Il y a les corps. Mais quand je prie, personne ne répond."],
				["perrin", "C'est comme une maison dont on aurait volé les habitants."],
			]},
			{"type": "pickup", "zone": "plateau_ossements", "n": 4, "object": "sceau", "item": "Sceau royal", "text": "Reprendre les sceaux aux capitaines",
				"guards": ["warrior", "archer", "brute"], "elite": true},
			{"type": "camps", "zone": "plateau_ossements", "n": 2, "text": "Briser le siège du tombeau (camps)"},
		], "reward": {"gold": 500, "item": {"slot": "helm", "rarity": 3, "name": "Casque de la Garde royale"}}},
	{"id": "m18", "act": 4, "level": 17, "name": "Le roi sous la montagne",
		"desc": "Aldric attend dans son tombeau. Il a promis la vérité, mais Vorhal tient encore ses os.",
		"steps": [
			{"type": "dungeon", "zone": "plateau_ossements", "title": "Tombeau du roi Aldric", "boss": "aldric", "rooms": 8, "theme": "tombeau",
				"text": "Affronter le roi Aldric", "intro": [
				["aldric", "Tu es venu. Bien. Écoute vite, car il me tient par les os et il n'aime pas qu'on parle."],
				["aldric", "Le Brasier n'endort pas les morts. Il les MANGE. Chaque âme de Braiseval, depuis trois cents ans. C'était le prix."],
				["aldric", "Vorhal m'a donné un feu contre la peur, et j'ai payé avec… avec… AH ! Lève ton arme, enfant ! LÈVE-LA !"],
			], "say": [
				["aldric", "Voilà. Le silence. Merci."],
				["aldric", "Les morts se relèvent parce que Vorhal n'a plus assez à manger et tire trop fort. Il les arrache à la terre."],
				["aldric", "Les trois braises-mères sont ses dents. Je les avais dispersées. Quelqu'un te les a fait rassembler."],
				["hero", "La voix dans la braise."],
				["braise", "…"],
				["braise", "Trois cents ans que j'attendais des mains aussi dociles."],
				["hero", "Vorhal."],
				["vorhal", "Rentre à la maison, Porte-Braise. Odran a mis la table."],
			]},
		], "reward": {"gold": 600, "item": {"slot": "amulet", "rarity": 3, "name": "Larme d'Aldric"}}},
	# ==================================================================== ACTE V
	{"id": "m19", "act": 5, "level": 18, "name": "La table est mise",
		"desc": "Odran sert Vorhal. Il est seul avec le Grand Brasier, et Braiseval ne se doute de rien.",
		"steps": [
			{"type": "talk", "zone": "capital", "npc": "maelle", "text": "Prévenir Maëlle, vite", "say": [
				["maelle", "Tu es là ! Odran s'est enfermé dans le sanctuaire, sous le Brasier. La flamme est devenue rouge."],
				["hero", "Le Brasier mange les morts, Maëlle. Depuis toujours. Ysolde avait raison."],
				["maelle", "…"],
				["maelle", "J'ai chanté devant ce feu tous les matins de ma vie."],
				["maelle", "Ouvre cette porte. Je veux qu'il me le dise en face."],
			]},
			{"type": "dungeon", "zone": "capital", "title": "Sanctuaire du Grand Brasier", "boss": "ombre", "rooms": 5, "theme": "sanctuaire",
				"text": "Entrer dans le sanctuaire sous le Brasier", "intro": [
				["odran", "Ah, les trois. Vous les avez même gardées au chaud. Je n'en demandais pas tant."],
				["maelle", "Odran. Combien d'âmes ?"],
				["odran", "Toutes, ma chère. Vos parents. Les miens. Qu'importe ? En échange, nul n'a eu peur du noir pendant trois siècles."],
				["odran", "J'ai à faire au volcan. Je vous laisse avec votre ombre. Le feu en jette toujours une."],
			], "say": [
				["narr", "L'ombre se dissipe, mais tes mains sont vides. Les trois braises-mères ont disparu avec Odran."],
				["maelle", "Il va les rendre à Vorhal. S'il retrouve ses dents, il n'aura plus besoin d'attendre que nous mourions."],
				["hero", "Qui sait comment on combat ce feu ?"],
				["maelle", "Une seule personne l'a étudié pour l'éteindre. Et je l'ai fait bannir."],
				["maelle", "Ysolde se cache dans le Désert de Cendre, derrière les Prairies. Dis-lui… dis-lui que je la crois."],
			]},
		], "reward": {"gold": 650, "potions": 4}},
	{"id": "m20", "act": 5, "level": 19, "name": "La Veuve grise",
		"desc": "Ysolde mène les Éteigneurs depuis le Désert de Cendre, à l'est des Prairies d'Ambre.",
		"steps": [
			{"type": "talk", "zone": "desert_cendre", "npc": "ysolde", "at": "spot:0", "text": "Trouver Ysolde dans le Désert de Cendre", "say": [
				["ysolde", "Porte-Braise. J'ai enterré onze des miens à cause de toi."],
				["hero", "Maëlle te croit."],
				["ysolde", "…Répète."],
				["hero", "Elle a dit : « Dis-lui que je la crois. »"],
				["ysolde", "Six ans. Il lui a fallu six ans et la fin du monde. C'est bien elle."],
				["ysolde", "Odran a planté des obélisques dans le désert. Ils tirent les âmes des vivants, maintenant. Brise-les, et nous parlerons."],
			]},
			{"type": "use", "zone": "desert_cendre", "n": 4, "from": 1, "object": "obelisque", "text": "Briser les obélisques de Vorhal", "verb": "Briser",
				"guards": ["exploder", "brute", "mage", "exploder"]},
			{"type": "kill", "zone": "desert_cendre", "n": 15, "text": "Libérer le désert des morts affamés"},
		], "reward": {"gold": 700, "item": {"slot": "gloves", "rarity": 3, "name": "Poignes de Cendre"}}},
	{"id": "m21", "act": 5, "level": 20, "name": "Le duel des Gardiennes",
		"desc": "Ysolde ne confiera pas le sort des morts à quelqu'un qu'elle n'a pas éprouvé.",
		"steps": [
			{"type": "boss", "zone": "desert_cendre", "boss": "ysolde", "text": "Se mesurer à Ysolde", "intro": [
				["ysolde", "Vorhal lira en toi comme dans un livre. Il connaît ta façon de frapper : c'est lui qui a tenu ta main."],
				["ysolde", "Alors on va te désapprendre. Attaque-moi. Pour de vrai."],
			], "say": [
				["ysolde", "Assez ! Assez. J'ai vu ce que je voulais voir."],
				["ysolde", "Tu hésites avant de donner le coup de grâce. Vorhal n'a jamais compris ça. C'est par là qu'il tombera."],
				["ysolde", "On n'éteint pas la Première Flamme avec de l'eau. Il faut un froid plus vieux qu'elle : le Cœur d'Hiver, au sommet des Cimes Grises."],
				["ysolde", "Je pars pour Braiseval. J'ai une sœur à engueuler."],
			]},
		], "reward": {"gold": 760, "item": {"slot": "weapon", "rarity": 3, "name": "Leçon d'Ysolde"}}},
	{"id": "m22", "act": 5, "level": 22, "name": "Plus vieux que le feu",
		"desc": "Le Cœur d'Hiver repose dans les Cimes Grises. Pour l'approcher sans mourir de froid, il faut des larmes de glacier.",
		"steps": [
			{"type": "talk", "zone": "cimes_grises", "npc": "halvard", "at": "outpost", "text": "Parler à Halvard, à l'avant-poste du Glacier", "say": [
				["halvard", "Tu viens pour la Couronne de glace. Tout le monde vient pour elle. J'ai une corde pour chacun, et j'en récupère peu."],
				["halvard", "Il te faut cinq larmes de glacier. Tu les avales, et le froid te prend pour un cousin."],
				["hero", "Et ça marche ?"],
				["halvard", "Ça a marché une fois. Pour moi. C'est une bonne moyenne."],
			]},
			{"type": "pickup", "zone": "cimes_grises", "n": 5, "object": "larme", "item": "Larme de glacier", "text": "Récolter des larmes de glacier",
				"guards": ["wraith", "warrior", "mage"]},
			{"type": "camps", "zone": "cimes_grises", "n": 2, "text": "Ouvrir le chemin du sommet (camps)"},
		], "reward": {"gold": 820, "item": {"slot": "boots", "rarity": 3, "name": "Crampons d'Halvard"}}},
	{"id": "m23", "act": 5, "level": 23, "name": "Le Cœur d'Hiver",
		"desc": "La première Gardienne veille sur le Cœur d'Hiver, dans la Couronne de glace. Elle l'a juré à Aldric.",
		"steps": [
			{"type": "dungeon", "zone": "cimes_grises", "title": "Couronne de glace", "boss": "gardienne_hiver", "rooms": 8, "theme": "glace",
				"text": "Obtenir le Cœur d'Hiver", "intro": [
				["givre", "J'ai allumé le premier feu de Braiseval de ces mains. Aldric m'a menti, et je l'ai aimé quand même."],
				["givre", "J'ai emporté ici la seule chose qui puisse défaire notre faute. Depuis, j'attends quelqu'un qui la mérite."],
				["givre", "Ne le prends pas mal. Ils ont tous dit qu'ils la méritaient."],
			], "say": [
				["givre", "Tu n'as rien dit, toi. Prends-le."],
				["narr", "Le Cœur d'Hiver tient dans ta main libre. Le froid et la braise se regardent à travers toi."],
				["givre", "Le jour venu, il faudra choisir ce que devient le feu. Moi, je n'ai pas osé."],
				["vorhal", "Porte-Braise. Tu m'apportes de la glace ? Comme c'est… mignon."],
			]},
			{"type": "talk", "zone": "capital", "npc": "ysolde", "text": "Rejoindre Ysolde et Maëlle à Braiseval", "say": [
				["ysolde", "Tu l'as. Je n'y croyais pas. Enfin, si. Mais je n'aurais pas parié."],
				["maelle", "Nous avons parlé, ma sœur et moi. Crié, surtout."],
				["roderic", "La garde marche sur la Faille du Volcan. Tous ceux qui tiennent debout."],
				["roderic", "Et un volontaire que je n'attendais pas. Il dit que tu lui as laissé la vie.", "kael_epargne"],
				["isaure", "J'ai pris de la soupe. Torvald a insisté."],
				["hero", "Alors allons éteindre un dieu."],
			]},
		], "reward": {"gold": 900, "item": {"slot": "amulet", "rarity": 4, "name": "Cœur d'Hiver"}}},
	# ==================================================================== ACTE VI
	{"id": "m24", "act": 6, "level": 25, "name": "La marche des vivants",
		"desc": "La Faille du Volcan s'ouvre au nord-ouest du monde, au-delà de la Forêt Pétrifiée et du Plateau. Odran y a dressé quatre sceaux.",
		"steps": [
			{"type": "talk", "zone": "faille_volcan", "npc": "roderic", "at": "outpost", "text": "Rejoindre la garde à la Faille du Volcan", "say": [
				["roderic", "On tient l'avant-poste. À peine. Odran a fermé la Forge noire avec quatre sceaux de feu."],
				["kael", "On prend la gauche, mon frère et moi. Comme avant.", "kael_epargne"],
				["roderic", "Comme avant. Sauf que cette fois, tu gardes ton bouclier levé.", "kael_epargne"],
				["roderic", "J'aurais aimé que Kaël voie ça. Il aurait dit « je te l'avais dit ». Il aurait eu raison.", "kael_mort"],
				["roderic", "Brise les sceaux. On fera assez de bruit pour qu'ils regardent ailleurs."],
			]},
			{"type": "use", "zone": "faille_volcan", "n": 4, "object": "obelisque", "text": "Briser les sceaux de feu", "verb": "Briser",
				"guards": ["cult_knight", "cult_priest", "brute", "exploder"]},
			{"type": "defend", "zone": "faille_volcan", "at": "spot:5", "waves": 5, "mobs": ["cult_knight", "brute", "wraith", "exploder", "shaman"],
				"text": "Tenir la brèche avec la garde", "say": [
				["narr", "Quand la dernière vague se brise, on n'entend plus que le volcan."],
				["roderic", "La porte est ouverte. C'est ton tour, Porte-Braise. Nous, on garde ton dos."],
			]},
		], "reward": {"gold": 1000, "item": {"slot": "helm", "rarity": 3, "name": "Diadème de la Brèche"}}},
	{"id": "m25", "act": 6, "level": 27, "name": "La voix de Vorhal",
		"desc": "Odran attend dans la Forge noire. Il n'a plus grand-chose d'un homme.",
		"steps": [
			{"type": "dungeon", "zone": "faille_volcan", "title": "La Forge noire", "boss": "odran", "rooms": 8, "theme": "volcan",
				"text": "Vaincre Odran dans la Forge noire", "intro": [
				["odran", "Mon fils avait quatre ans. La fièvre. J'ai demandé au feu de me le rendre, et le feu a répondu."],
				["odran", "Je l'entends, vous savez. Là-dedans. Il rit. Si vous éteignez la flamme, vous le tuerez une seconde fois."],
				["hero", "Il ne rit pas, Odran. Écoute mieux."],
				["odran", "TAISEZ-VOUS !"],
			], "say": [
				["odran", "Il… il pleure. Il pleurait, tout ce temps."],
				["odran", "Finissez. Je vous en prie. Laissez-le sortir."],
				["narr", "Derrière lui, le sol s'ouvre sur une lumière sans ombre."],
			]},
		], "reward": {"gold": 1200, "item": {"slot": "ring", "rarity": 4, "name": "Alliance du Chancelier"}}},
	{"id": "m26", "act": 6, "level": 28, "name": "La Première Flamme",
		"desc": "Vorhal est au Cœur du Volcan. Trois siècles de morts brûlent en lui.",
		"steps": [
			{"type": "dungeon", "zone": "faille_volcan", "title": "Cœur du Volcan", "boss": "vorhal", "rooms": 4, "theme": "volcan",
				"text": "Éteindre Vorhal", "intro": [
				["vorhal", "Voilà mes mains. Voilà mes petites mains qui rentrent."],
				["vorhal", "Qui t'a appris à te battre ? Qui t'a dit où aller, qui tuer ? Tu es ma plus belle phrase, Porte-Braise."],
				["hero", "Alors voici le point final."],
			], "say": [
				["vorhal", "Il fera… noir… Tu n'as pas… peur du noir ?"],
				["hero", "Si. Comme tout le monde."],
				["narr", "La Première Flamme se replie sur elle-même jusqu'à n'être plus qu'une étincelle. Des milliers de voix passent près de toi, comme un vent tiède."],
				["narr", "Il ne reste au monde qu'une seule braise : la tienne."],
			]},
		], "reward": {"gold": 1500, "item": {"slot": "weapon", "rarity": 4, "name": "Point final"}}},
	{"id": "m27", "act": 6, "level": 29, "name": "La dernière braise",
		"desc": "Le Grand Brasier de Braiseval est froid. Tout le monde t'attend autour de lui.",
		"steps": [
			{"type": "talk", "zone": "capital", "npc": "maelle", "text": "Revenir auprès du Grand Brasier", "say": [
				["maelle", "Il est froid. Je n'avais jamais touché cette pierre. Elle est douce."],
				["ysolde", "Ta braise est la dernière. Sans Vorhal, elle ne mange plus personne. C'est juste un feu."],
				["maelle", "On pourrait le rallumer. Un vrai feu, cette fois, que nous nourrirons nous-mêmes, avec du bois et des nuits de veille."],
				["ysolde", "Ou le laisser s'éteindre. Et apprendre à vivre avec la nuit, comme le reste du monde."],
				["roderic", "C'est toi qui l'as portée jusqu'ici. À toi de dire."],
				{"choice": [["Rallumer le Brasier", "fin_flamme"], ["Laisser la braise s'éteindre", "fin_nuit"]]},
				["narr", "Tu poses la braise au creux de la pierre. Maëlle ajoute une branche. Puis Roderic. Puis toute la ville.", "fin_flamme"],
				["maelle", "Regarde. Il n'y a pas de visages. Seulement du feu.", "fin_flamme"],
				["narr", "Tu ouvres la main. La braise pâlit, rougeoie une dernière fois et s'éteint sans bruit.", "fin_nuit"],
				["ysolde", "Lève la tête. On n'avait jamais vu les étoiles, d'ici.", "fin_nuit"],
				["isaure", "Bon. Je suis la seule à avoir faim ?"],
			]},
		], "reward": {"gold": 2000, "item": {"slot": "chest", "rarity": 4, "name": "Manteau du Porte-Braise"}}},
]

const EPILOGUE_COMMON := "Les morts de Braiseval ne se relevèrent plus. Au printemps, Frère Perrin pria sur le Plateau, et pour la première fois quelque chose répondit : un silence paisible."
const EPILOGUE := {
	"fin_flamme": "Le Brasier brûle toujours. Il s'éteint parfois, quand quelqu'un s'endort à son tour de garde. Alors on se lève, on râle un peu, et on le rallume ensemble.",
	"fin_nuit": "La ville garda le nom de Braiseval, par habitude. Les enfants y apprennent les constellations avant l'alphabet, et plus personne n'y a peur du noir. Enfin, presque.",
	"kael_epargne": "Kaël et Roderic partagent la garde du col ardent. Ils se disputent à chaque relève.",
	"kael_mort": "Sur le col ardent, Roderic a planté une épée brisée. Il y porte une lanterne, les soirs de relève.",
	"end": "Quant au Porte-Braise… il reste des routes, des failles et des seigneurs d'os. Et une légende fait ce qu'elle peut.\n\nFIN\n\nMerci d'avoir joué à « La Dernière Braise ».",
}

# --------------------------------------------------------------------------
# Quêtes secondaires : une par avant-poste, données par un habitant.
# --------------------------------------------------------------------------
const SIDE := [
	{"id": "s_bois", "zone": "bois_cendres", "giver": "mireille", "level": 2, "name": "Remèdes pour la ville",
		"desc": "Mireille, l'herboriste, manque de champignons-lune pour soigner les blessés.",
		"offer": [["mireille", "Les blessés arrivent plus vite que mes tisanes. Il me faudrait des champignons-lune, mais ils poussent près des morts."],
			["mireille", "Trois suffiraient. Et si les morts protestent, protestez plus fort."]],
		"steps": [{"type": "pickup", "zone": "bois_cendres", "n": 3, "from": 6, "object": "champignon", "item": "Champignon-lune", "text": "Cueillir des champignons-lune", "guards": ["minion", "minion"]}],
		"done": [["mireille", "Parfaits ! Ne les léchez pas. Vous ne les avez pas léchés ? Bien."]],
		"reward": {"gold": 60, "potions": 3}},
	{"id": "s_prairies", "zone": "prairies_ambre", "giver": "anselme", "level": 4, "name": "Le Colosse du moulin",
		"desc": "Un géant d'os piétine les récoltes des Prairies d'Ambre.",
		"offer": [["anselme", "Il y a un colosse dans mon champ. Haut comme mon moulin. Il ne fait rien de mal, il marche. Mais il marche SUR MON BLÉ."],
			["anselme", "Prends des forces avant d'y aller. Mon cousin y est allé sans forces. On l'appelle « Jambe-Unique », maintenant."]],
		"steps": [{"type": "world_boss", "zone": "prairies_ambre", "text": "Abattre le Colosse d'os"}],
		"done": [["anselme", "J'ai senti le sol trembler, puis plus rien. J'ai pleuré un peu. Le blé aussi, je crois."]],
		"reward": {"gold": 140, "item": {"slot": "ring", "rarity": 2, "name": "Anneau du Moulin"}}},
	{"id": "s_marais", "zone": "marais_brumes", "giver": "lucette", "level": 6, "name": "Les lanternes des passeurs",
		"desc": "Les lanternes qui guidaient les barques du marais se sont éteintes.",
		"offer": [["lucette", "Avant, le marais avait des lanternes. On payait le passage avec une chanson. Maintenant, on n'arrive plus."],
			["lucette", "Rallume-les et je te chanterai quelque chose. Ou je me tairai, si tu préfères. J'ai les deux."]],
		"steps": [{"type": "use", "zone": "marais_brumes", "n": 3, "from": 6, "object": "brasero", "text": "Rallumer les lanternes des passeurs", "verb": "Allumer", "guards": ["rogue", "exploder"]}],
		"done": [["lucette", "La première barque est rentrée ce matin. Avec quelqu'un dedans ! Tiens, c'est pour toi."]],
		"reward": {"gold": 150, "item": {"slot": "boots", "rarity": 2, "name": "Bottes de Passeuse"}}},
	{"id": "s_collines", "zone": "collines_rouillees", "giver": "brann", "level": 8, "name": "Heures supplémentaires",
		"desc": "Brann veut récupérer les outils abandonnés par ses mineurs.",
		"offer": [["brann", "Mes gars ont fui en laissant leurs caisses d'outils. Des outils de famille ! Un marteau, ça se transmet."],
			["brann", "Rapporte-m'en quatre. Le reste, je le pleurerai."]],
		"steps": [{"type": "pickup", "zone": "collines_rouillees", "n": 4, "from": 6, "object": "caisse", "item": "Caisse d'outils", "text": "Retrouver les caisses d'outils", "guards": ["warrior", "rogue"]}],
		"done": [["brann", "Le marteau de ma grand-mère ! Elle a assommé un ours avec. Un petit ours. Mais quand même."]],
		"reward": {"gold": 180, "resources": {"ore": 15, "wood": 10}}},
	{"id": "s_marches", "zone": "marches_braise", "giver": "sigrid", "level": 9, "name": "Tenir le col",
		"desc": "Sigrid garde le col ardent avec trois hommes. Il lui faudrait de l'air.",
		"offer": [["sigrid", "Nous sommes quatre pour garder un col fait pour quarante. L'un de nous est un épouvantail. C'est le plus efficace."],
			["sigrid", "Vide trois de leurs camps. Ça nous laissera une nuit de sommeil."]],
		"steps": [{"type": "camps", "zone": "marches_braise", "n": 3, "text": "Vider des camps ennemis des Marches"}],
		"done": [["sigrid", "J'ai dormi six heures. SIX. L'épouvantail a pris mon tour."]],
		"reward": {"gold": 220, "item": {"slot": "chest", "rarity": 2, "name": "Brigandine du Col"}}},
	{"id": "s_gorges", "zone": "gorges_fer", "giver": "hugon", "level": 11, "name": "Le péage du pont",
		"desc": "Hugon taxe les voyageurs. Le Faucheur de Fer aussi, mais en têtes.",
		"offer": [["hugon", "Le passage du pont, c'est deux pièces. Le Faucheur de Fer, lui, prend une tête. C'est de la concurrence déloyale."],
			["hugon", "Règle-moi ça et tu passes gratuitement. À vie. La tienne, s'entend."]],
		"steps": [{"type": "world_boss", "zone": "gorges_fer", "text": "Vaincre le Faucheur de Fer"}],
		"done": [["hugon", "Voilà un client de moins pour lui, et un pont de plus pour moi. Un plaisir."]],
		"reward": {"gold": 380, "item": {"slot": "weapon", "rarity": 2, "name": "Dernier Péage"}}},
	{"id": "s_foret", "zone": "foret_petrifiee", "giver": "oriane", "level": 12, "name": "Des visages connus",
		"desc": "Oriane grave le nom des habitants pétrifiés, pour qu'on ne les confonde plus avec des arbres.",
		"offer": [["oriane", "On me croit sculptrice. Je n'ai rien sculpté, ici. Je mets seulement des noms."],
			["oriane", "Il reste trois statues que je n'ose pas approcher. Pose cette plaque à leur pied. Dis-leur bonjour de ma part."]],
		"steps": [{"type": "use", "zone": "foret_petrifiee", "n": 3, "from": 6, "object": "stele", "text": "Honorer les statues oubliées", "verb": "Honorer", "guards": ["wraith", "archer"]}],
		"done": [["oriane", "Il y en avait une qui souriait ? C'est Tomas. Il souriait toujours. Merci."]],
		"reward": {"gold": 300, "item": {"slot": "amulet", "rarity": 2, "name": "Plaque de Tomas"}}},
	{"id": "s_rives", "zone": "rives_noires", "giver": "yann", "level": 14, "name": "Ce que rend la mer",
		"desc": "Le père de Yann a sombré avec le Sans-Retour. La mer rend parfois des choses.",
		"offer": [["yann", "Mon père écrivait à ma mère à chaque escale. La dernière lettre n'est jamais arrivée."],
			["yann", "Il y a des coffrets échoués le long de la grève. Peut-être que…"]],
		"steps": [{"type": "pickup", "zone": "rives_noires", "n": 4, "from": 6, "object": "caisse", "item": "Coffret échoué", "text": "Fouiller les coffrets échoués", "guards": ["rogue", "wraith"]}],
		"done": [["yann", "« Le petit doit savoir nager avant l'été. » C'est tout ce qu'il a écrit. C'est… c'est bien lui, ça."], ["yann", "Je ne sais toujours pas nager."]],
		"reward": {"gold": 380, "item": {"slot": "ring", "rarity": 3, "name": "Lettre scellée"}}},
	{"id": "s_plateau", "zone": "plateau_ossements", "giver": "perrin", "level": 16, "name": "Le repos de Bernard",
		"desc": "Les morts du plateau s'agitent et Frère Perrin perd le compte de ses os.",
		"offer": [["perrin", "Bernard s'est relevé. Et Huguette. Et les trois Philippe. C'est très impoli, et c'est surtout très triste."],
			["perrin", "Recouchez-en vingt, voulez-vous ? Avec respect. Enfin, avec le respect que permet une hache."]],
		"steps": [{"type": "kill", "zone": "plateau_ossements", "n": 20, "text": "Recoucher les morts du plateau"}],
		"done": [["perrin", "Vingt. Je les ai remis dans l'ordre. Sauf un tibia. Nous vivrons avec."]],
		"reward": {"gold": 420, "item": {"slot": "gloves", "rarity": 3, "name": "Gants de l'Ossuariste"}}},
	{"id": "s_desert", "zone": "desert_cendre", "giver": "zahra", "level": 19, "name": "La caravane perdue",
		"desc": "Zahra a perdu sa caravane dans une embuscade.",
		"offer": [["zahra", "Douze chariots de soie. Mes chameaux sont revenus sans moi. C'est vexant."],
			["zahra", "Garde la soie. Je veux mon livre de comptes. Il est avec les ballots. Je sais qui me doit de l'argent, et eux espèrent que non."]],
		"steps": [{"type": "defend", "zone": "desert_cendre", "at": "spot:6", "waves": 4, "mobs": ["brute", "exploder", "archer", "exploder"], "text": "Reprendre la caravane aux pillards"}],
		"done": [["zahra", "Mon livre ! Oh, tu es dedans, maintenant. Du bon côté."]],
		"reward": {"gold": 900}},
	{"id": "s_cimes", "zone": "cimes_grises", "giver": "halvard", "level": 22, "name": "Les cordées disparues",
		"desc": "Halvard veut retrouver les cordes des grimpeurs qu'il a guidés.",
		"offer": [["halvard", "J'ai donné une corde à chacun. Je voudrais les ravoir. Pas pour la corde."],
			["halvard", "Quatre sacs, là-haut. Si tu vois un bonnet rouge, laisse-le. Il lui allait bien."]],
		"steps": [{"type": "pickup", "zone": "cimes_grises", "n": 4, "from": 6, "object": "sac", "item": "Sac de grimpeur", "text": "Retrouver les sacs des grimpeurs", "guards": ["wraith", "brute"]}],
		"done": [["halvard", "Je les rendrai aux familles. Et j'irai voir la mer. J'ai assez vu la neige."]],
		"reward": {"gold": 800, "item": {"slot": "helm", "rarity": 3, "name": "Bonnet rouge"}}},
	{"id": "s_faille", "zone": "faille_volcan", "giver": "nerea", "level": 26, "name": "La dernière veilleuse",
		"desc": "Néréa surveille le Seigneur des Cendres depuis dix ans. Elle aimerait rentrer chez elle.",
		"offer": [["nerea", "On m'a dit : « Surveille-le jusqu'à la relève. » C'était il y a dix ans. Je crois qu'ils ont oublié la relève."],
			["nerea", "Si le Seigneur des Cendres tombait, il n'y aurait plus rien à surveiller. C'est de la logique militaire."]],
		"steps": [{"type": "world_boss", "zone": "faille_volcan", "text": "Vaincre le Seigneur des Cendres du volcan"}],
		"done": [["nerea", "C'est fini ? Vraiment ? Je… je ne sais plus par où c'est, chez moi. Je vais commencer par le sud."]],
		"reward": {"gold": 1500, "item": {"slot": "weapon", "rarity": 4, "name": "La Relève"}}},
]

# --------------------------------------------------------------------------
# Personnages placés en permanence.
#  pos  : position en ville, ou décalage par rapport au centre de l'avant-poste
#  from / until : identifiants de quêtes principales (présent à partir de / jusqu'au début de)
#  idle : répliques d'ambiance [texte, à partir de quelle quête]
# --------------------------------------------------------------------------
const PLACES := [
	{"npc": "maelle", "zone": "capital", "pos": Vector3(2.4, 0, 0.4), "face": Vector3(0, 0, 2.5), "idle": [
		["Tant que le Brasier brûle, les morts dorment. C'est ce qu'on m'a appris.", ""],
		["Les flammes sont plus hautes depuis ton retour. Je devrais m'en réjouir.", "m05"],
		["Je relis les vieux registres. Il y manque des pages. Toujours les mêmes.", "m10"],
		["Reviens entier, d'accord ? C'est un ordre de Gardienne.", "m15"],
		["Je ne chante plus le matin. Je m'excuse auprès d'eux, à la place.", "m20"]]},
	{"npc": "odran", "zone": "capital", "pos": Vector3(4.6, 0, -8.0), "face": Vector3(0, 0, 0), "until": "m19", "idle": [
		["La ville compte sur vous. Moi, je compte la ville.", ""],
		["Trois braises. Trois. Ne traînez pas en route.", "m07"]]},
	{"npc": "roderic", "zone": "capital", "pos": Vector3(-3.6, 0, 8.6), "face": Vector3(0, 0, 6), "until": "m24", "idle": [
		["Garde ton arme propre et tes bottes sèches. Le reste, c'est de la littérature.", ""],
		["Un frère, ça ne s'enlève pas comme une armure.", "m09"]]},
	{"npc": "torvald", "zone": "capital", "pos": Vector3(11.2, 0, -4.2), "face": Vector3(9, 0, -2), "idle": [
		["Une bonne lame, c'est du feu, du temps et des jurons.", ""],
		["Joren dort seize heures par jour. Il a repris deux fois de la soupe. Je te dois une vie.", "m13"]]},
	{"npc": "berthe", "zone": "capital", "pos": Vector3(-9, 0, -7.4), "face": Vector3(-9, 0, 0), "idle": [
		["Potions fraîches ! Enfin, tièdes. Mais rouges !", ""]]},
	{"npc": "garde", "zone": "capital", "pos": Vector3(-13.2, 0, 2.6), "face": Vector3(0, 0, 2), "idle": [
		["À l'ouest, le Bois des Cendres. À l'est, les Prairies. Au sud, le Marais. Au nord, le château, et on n'entre pas.", ""]]},
	{"npc": "isaure", "zone": "capital", "pos": Vector3(4.4, 0, 8.4), "face": Vector3(0, 0, 6), "from": "m17", "idle": [
		["Les dés de Yann étaient pipés. Les miens aussi. Le plus honnête a perdu.", ""],
		["J'ai jamais éteint de dieu. Tu crois qu'il y a une prime ?", "m23"]]},
	{"npc": "ysolde", "zone": "capital", "pos": Vector3(-2.8, 0, -0.6), "face": Vector3(0, 0, 2.5), "from": "m23", "idle": [
		["Six ans d'exil, et elle n'a même pas changé les rideaux.", ""]]},
	{"npc": "isaure", "zone": "bois_cendres", "pos": Vector3(-2.5, 0, 5.0), "until": "m14", "idle": [
		["Si tu entends siffler, c'est moi. Si tu entends claquer des dents, cours.", ""]]},
	{"npc": "kael", "zone": "faille_volcan", "pos": Vector3(-4.2, 0, 4.6), "from": "m24", "flag": "kael_epargne", "idle": [
		["Tu m'as laissé une chance. Je compte bien la dépenser jusqu'au dernier sou.", ""]]},
	{"npc": "roderic", "zone": "faille_volcan", "pos": Vector3(-2.5, 0, 5.4), "from": "m24", "until": "m27", "idle": [
		["On tient. Va.", ""]]},
	{"npc": "roderic", "zone": "capital", "pos": Vector3(-3.6, 0, 8.6), "face": Vector3(0, 0, 6), "from": "m27", "idle": [
		["Les nuits sont calmes. Je ne m'y fais pas.", ""]]},
]
# Les donneurs de quêtes secondaires se tiennent ici, dans chaque avant-poste.
const GIVER_POS := Vector3(3.2, 0, 4.6)
const GIVER_IDLE := {
	"mireille": "Mangez quelque chose de vert. C'est l'herboriste qui parle.",
	"anselme": "Le vent tourne, les ailes tournent. Tant que ça tourne, ça va.",
	"lucette": "Un pied devant l'autre. Et jamais le même deux fois au même endroit.",
	"brann": "La montagne parle. Il suffit d'être assez poli pour l'écouter.",
	"sigrid": "Le col tient. Moi aussi. L'épouvantail, on verra.",
	"hugon": "Regarder le pont, c'est gratuit. Pour l'instant.",
	"oriane": "Celui-ci, c'est un vrai arbre. Je crois.",
	"yann": "La mer est basse. Les ennuis aussi.",
	"perrin": "Attention à la marche. C'est Bernard.",
	"zahra": "Tout s'achète. Sauf l'eau, ici : tout le monde en veut et personne n'en vend.",
	"halvard": "Le sommet, ce n'est que la moitié du chemin.",
	"nerea": "Rien à signaler. C'est mon rapport depuis dix ans.",
}

# Portrait et aperçu : lieux des points d'intérêt en ville.
const TOWN_SPOTS := {"dungeon": Vector3(0, 0, -4.2)}


static func index_of(quest_id: String) -> int:
	for i in MAIN.size():
		if MAIN[i]["id"] == quest_id:
			return i
	return -1


static func quest(quest_id: String) -> Dictionary:
	for q in MAIN:
		if q["id"] == quest_id:
			return q
	for q in SIDE:
		if q["id"] == quest_id:
			return q
	return {}


static func speaker_name(id: String) -> String:
	return String(SPEAKERS.get(id, {}).get("name", ""))
