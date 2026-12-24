# MobaFight

ARPG mobile (Android) en 3D low-poly isométrique, inspiré de Diablo, Albion Online et League of Legends: Wild Rift.
Moteur : **Godot 4.7.2**, GDScript, rendu *Compatibility* (OpenGL ES 3).

Document de conception : voir le lien partagé dans le projet Claude.

## Version 0.1 : ce qui est jouable

- 6 classes avec 1 spécialisation : Guerrier (Berserker), Paladin (Vindicte), Mage (Feu), Archer (Tireur d'élite), Chasseur (Maître des bêtes + loup), Démoniste (Invocateur).
- L'arme donne l'attaque de base et 3 sorts (style Albion) ; la classe donne la passive et l'ultime.
- Contrôles façon Wild Rift : joystick flottant à gauche, attaque maintenue, 3 sorts + ultime (tap = auto-visée, glisser = visée manuelle, glisser sur « Annuler » = annuler), roulade, potion.
- Mana pour toutes les classes, recharges, étourdissements, ralentissements, brûlures, invocations.
- Ville : marchand (potions, vente), forgeron (amélioration +1 à +10, recyclage en fragments), coffre, portail, mannequin d'entraînement.
- Donjon généré aléatoirement (7 à 9 salles), 4 types de squelettes, élites, salle au trésor, boss « Roi squelette » en 3 phases.
- 3 difficultés (Normal, Cauchemar, Enfer) qui se débloquent en battant le boss.
- XP et niveaux (max 30), talents de classe et talents communs.
- Loot à 5 raretés avec stats aléatoires, équipement sur 7 emplacements.
- Sauvegarde locale automatique.

## Version 0.8 : la campagne « La Dernière Braise »

- 6 actes, 27 quêtes principales (niveaux 1 à 29) à travers la capitale et les 12 zones, et 12 quêtes secondaires, une par avant-poste.
- Personnages avec dialogues et portraits, deux choix qui changent la suite, deux fins.
- 13 boss d'histoire avec leurs propres attaques et phases, 9 donjons d'histoire en 8 ambiances.
- 9 nouveaux ennemis (archer, brute, chaman, spectre, Éteigneurs…), aussi présents dans les zones.
- Suivi de quête à l'écran, flèche de direction, journal et carte du monde.

Tout le texte de l'histoire est dans `scripts/campaign/story.gd`.

## Tester sur PC

1. Ouvrir Godot 4.7.2 → *Importer* → choisir `project.godot`.
2. Attendre la fin de l'import des modèles (première ouverture seulement).
3. Appuyer sur **F5**.

La souris simule le doigt (joystick et boutons). Clavier : ZQSD/WASD déplacement, J attaque, 1-2-3 sorts, R ultime, Espace roulade, E potion, F monture, Tab sac, G parler ou utiliser, L journal, M carte du monde.

## Tester sur un téléphone Android

Première fois seulement :
1. Dans Godot : *Éditeur → Gérer les modèles d'exportation → Télécharger et installer*.
2. Installer Android Studio (ou seulement le SDK Android + OpenJDK 17), puis dans *Éditeur → Paramètres de l'éditeur → Export → Android* renseigner le chemin du SDK Android et du JDK. Godot crée lui-même une clé de debug.
3. Sur le téléphone : activer les *Options pour les développeurs* et le *Débogage USB*, brancher le câble.

Ensuite :
- Bouton **Android** (icône de déploiement en un clic, en haut à droite de l'éditeur) : le jeu s'installe et se lance sur le téléphone.
- Ou *Projet → Exporter → Android → Exporter le projet* pour obtenir `build/MobaFight.apk` à copier sur le téléphone.

Pour Google Play plus tard, il faudra un export **AAB** signé avec une clé de release (activer *Gradle build*).

## Structure

```
scenes/main.tscn          scène de départ
scripts/autoload/         GameData (catalogues), GameState (profil), Campaign (avancement de l'histoire), SaveService, Events
scripts/campaign/         Story (textes et quêtes), QuestLayer (quêtes dans le monde), Npc
scripts/core/             Combat (dégâts), ItemFactory (loot), ModelUtil, Fx (effets)
scripts/entities/         Actor, Player, Enemy, SpecialEnemy, Boss, StoryBoss, Summon
scripts/skills/           Skills (exécution des sorts), Projectile, Zone
scripts/world/            Dungeon, DungeonGenerator, Town, LootDrop, CameraRig
scripts/ui/               Hud (contrôles tactiles + panneaux), ClassSelect, DialogueBox, QuestTracker, WorldMap
assets/kaykit/            modèles 3D CC0
assets/fonts/             polices Cinzel et Alegreya Sans (OFL)
assets/ui/, assets/vfx/   textures d'interface et d'effets générées par tools/gen_textures.py
tests/                    tests automatiques
```

Ajouter une arme, un sort, une classe, un ennemi ou un talent = ajouter une entrée dans `scripts/autoload/game_data.gd`.

## Tests automatiques

```
godot --headless --path . res://tests/smoke_test.tscn   # les 6 classes : ville, donjon, sorts, boss, loot, panneaux
godot --headless --path . res://tests/touch_test.tscn   # joystick, tap, glisser-viser, annulation
godot --headless --path . res://tests/combat_test.tscn  # dash à charges, invincibilité, annulations, titube, écrasement
godot --headless --path . res://tests/world_test.tscn   # monde ouvert : 12 zones, camps, coffres, donjons, mort, avant-postes, téléporteurs, récolte, boss du monde, événements, failles, monture
godot --headless --path . res://tests/campaign_test.tscn  # toute la campagne et les quêtes secondaires (-- choice=1 pour l'autre fin)
godot --headless --fixed-fps 60 --path . res://tests/boss_balance.tscn -- class=mage  # durée des combats de boss (mesure)
```

## Crédits

Modèles 3D : packs **KayKit** par Kay Lousberg ([kaylousberg.com](https://kaylousberg.com)), licence **CC0** :
Adventurers 1.0, Skeletons 1.0, Dungeon Remastered 1.0, Halloween Bits 1.0, Medieval Hexagon 1.0 (bâtiments, arbres, montagnes, camps). Les fichiers de licence sont dans `assets/kaykit/*/LICENSE.txt`.

Polices : **Cinzel** (Natanael Gama) et **Alegreya Sans** (Huerta Tipográfica), licence **SIL Open Font License** (fichiers OFL dans `assets/fonts/`).

Textures d'interface (bois, boutons) et d'effets (flammes, étincelles, ondes de choc) : générées en Python par `tools/gen_textures.py` (`pip install numpy pillow`), libres de droits.
