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

## Tester sur PC

1. Ouvrir Godot 4.7.2 → *Importer* → choisir `project.godot`.
2. Attendre la fin de l'import des modèles (première ouverture seulement).
3. Appuyer sur **F5**.

La souris simule le doigt (joystick et boutons). Clavier : ZQSD/WASD déplacement, J attaque, 1-2-3 sorts, R ultime, Espace roulade, E potion, Tab sac.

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
scripts/autoload/         GameData (catalogues), GameState (profil), SaveService, Events
scripts/core/             Combat (dégâts), ItemFactory (loot), ModelUtil, Fx (effets)
scripts/entities/         Actor, Player, Enemy, Boss, Summon
scripts/skills/           Skills (exécution des sorts), Projectile, Zone
scripts/world/            Dungeon, DungeonGenerator, Town, LootDrop, CameraRig
scripts/ui/               Hud (contrôles tactiles + panneaux), ClassSelect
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
godot --headless --path . res://tests/anim_test.tscn    # animations : clips présents, impact en moins de 0,15 s, annulations, réactions
godot --headless --path . res://tests/world_test.tscn   # monde ouvert : 12 zones, camps, coffres, donjons, mort, avant-postes, téléporteurs, récolte, boss du monde, événements, failles, monture
```

## Animations de combat

Les animations du jeu sont fabriquées sur mesure pour les squelettes KayKit : une famille par classe (`warrior`, `paladin`, `mage`, `archer`, `hunter`, `warlock`), par type d'ennemi (`blade`, `rogue`, `axe`, `staff`) et par style de boss (`boss`, `boss_swift`, `boss_witch`).

1. Les poses clés sont écrites dans `tools/anim_recipes.gd` (format expliqué en tête de `tools/bake_anims.gd`).
2. `godot --headless --path . -s res://tools/bake_anims.gd` fabrique `assets/anims/*.res`. À relancer après chaque changement de pose.
3. `tests/anim_sheet.tscn` dessine une planche de contrôle, `tests/anim_demo.tscn` filme un combat (commandes en tête des scripts).

Dans le code : `play_action("atk1")` joue un clip de la famille du personnage. Le repère `strike` du clip donne l'instant de l'impact, `trail` la traînée de l'arme et `lock` la durée d'engagement. Un ennemi choisit sa famille d'après son arme, ou avec la clé `anims` dans `GameData.ENEMIES`.

## Crédits

Modèles 3D : packs **KayKit** par Kay Lousberg ([kaylousberg.com](https://kaylousberg.com)), licence **CC0** :
Adventurers 1.0, Skeletons 1.0, Dungeon Remastered 1.0, Halloween Bits 1.0, Medieval Hexagon 1.0 (bâtiments, arbres, montagnes, camps). Les fichiers de licence sont dans `assets/kaykit/*/LICENSE.txt`.

Animations de combat : créées pour le jeu (`tools/anim_recipes.gd`). Seul le mouvement des jambes en marche et en course vient des packs KayKit (CC0).

Polices : **Cinzel** (Natanael Gama) et **Alegreya Sans** (Huerta Tipográfica), licence **SIL Open Font License** (fichiers OFL dans `assets/fonts/`).

Textures d'interface (bois, boutons) et d'effets (flammes, étincelles, ondes de choc) : générées en Python par `tools/gen_textures.py` (`pip install numpy pillow`), libres de droits.
