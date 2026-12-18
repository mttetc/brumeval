# Moteur de personnages et d'armes

Les personnages sont des marionnettes 3D (formes SDF) rendues en pixel art indexé par
`tools/spritegen`, puis superposées en couches dans le jeu. On ne dessine rien image par
image : on décrit un corps, une arme, des gestes, et le moteur produit les planches des huit
directions.

Tout ce qui se décrit par des données est dans `content/`, lu à la fois par le générateur
(Python) et par le jeu (Godot). Une seule source de vérité, aucune liste en double dans le
code.

## Ce qu'on ajoute, et où

| On ajoute | Données | Code |
|---|---|---|
| Une arme (sabre, katana, étoile du matin...) | une entrée dans `content/weapons.json` | rien |
| Une famille d'armes (dague, lance, livre...) | une entrée dans `content/weapon_families.json` | rien si ses gestes et son modèle existent |
| Un geste (estoc de lance, coup de livre...) | une entrée dans `content/moves.json` | une fonction de pose dans `tools/spritegen/anims.py` (`POSES`) |
| Un type de modèle (fléau, katar, livre...) | — | une classe `WeaponModel` dans `tools/spritegen/weapons.py` (`MODELS`) |
| Un emplacement de rangement (cuisse, dos en croix...) | — | une ligne de `SLOTS` dans `weapons.py` |
| Une prise en main (deux mains, deux armes...) | — | une ligne de `GRIPS` dans `anims.py` |
| Un projectile (kunaï, shuriken, fléchette...) | une entrée dans `content/projectiles.json` | rien si son `kind` existe |
| Une matière touchée (glace, chair...) | une entrée dans `content/surfaces.json` | rien |
| Une mécanique de classe | — | un kit, enregistré dans `KitRegistry` |

Le générateur vérifie au lancement que chaque geste du contenu a ses poses et que chaque
arme a un modèle et un emplacement connus (`anims.check`, `weapons.check`). Le jeu vérifie
le reste (`JsonContentCatalog.validate`, lancé par les tests) :
- une classe a des gestes pour toutes ses attaques, dans chacune de ses familles ;
- chaque famille ne renvoie qu'à des gestes connus ;
- chaque arme appartient à une famille connue ;
- chaque projectile cité existe.

## Familles, rôles et gestes

Une attaque ne nomme pas une animation, elle nomme un **rôle** : `strike_1`, `strike_2`,
`strike_3`, `heavy`, `spin`, `lunge`, `cast`, `bolt`, `area`, `shoot`, `shoot_up`. La liste
complète est dans `weapon_families.json`.

Chaque **famille d'armes** traduit chaque rôle en **geste**. Pour la masse, `strike_1` est
le coup d'assommoir `mace_a` ; pour l'épée à une main, c'est la taille `slash_a`. La même
compétence se joue donc avec les gestes de l'arme tenue. Une famille dit aussi :
- **sa prise en main** (`grip`) : la pose des mains au repos et pendant les pas ;
- **son emplacement une fois rangée** (`sheath`) ;
- **son type de dégâts** (`damage_type`), qui compte pour les faiblesses ;
- **son impact** (`blade`, `blunt`, `pierce`) ;
- **sa traînée** (`bright`, `dull`, `none`) ;
- **ses sons** (souffle, impact, dégainer, ranger).

Un **geste** (`moves.json`) donne :
- son nombre d'images et sa cadence ;
- l'image tenue pendant l'armé d'un coup chargé (`windup`) ;
- la forme de la traînée (`arc_right`, `arc_left`, `overhead`, `thrust`, `spin`) ;
- le type de son (`swing`, `cast`, `shoot`).

Une classe manie une ou plusieurs familles (`weapon_families` dans `jobs.json`). Sa planche
de corps contient les gestes de chacune.

## Les couches

| Couche | Planche |
|---|---|
| Corps (tenue, cheveux) | `assets/sprites/heroes/<classe>_<carrure>_<coiffure>` |
| Arme tenue | `assets/sprites/weapons/<arme>_<carrure>` |
| Arme au sol (butin) | `assets/sprites/loot/<arme>` |

Noms d'animation, les mêmes dans le corps et dans l'arme :
- `<famille>/<rôle>` : l'arme en main, par exemple `mace/strike_1` ;
- `sheathed/<rôle>` : l'arme rangée, hors combat et à la nage.

Chaque pixel d'une planche porte trois informations :
- **le rouge** : le matériau × 16 + le ton (la palette donne la couleur) ;
- **le vert** : la profondeur vue de la caméra ;
- **l'alpha** : la couverture.

Le shader du sprite lit le corps et l'arme à la même image, et garde pixel par pixel la
couche la plus proche. Une masse armée dans le dos passe ainsi derrière la tête, puis devant
le corps quand elle frappe.

## Le dessin

Les marionnettes se mesurent en unités de modèle : 32 unités par mètre. La caméra de rendu
les dessine à une densité de 1,5 pixel par unité, soit 48 pixels par mètre : un héros fait
environ 70 pixels de haut, comme un personnage de terrain d'OT2. Chaque planche indique sa
densité (`pixels_per_meter`), et le jeu en déduit la taille du sprite dans le monde.

Ce qui donne le grain du dessin, dans `render.py` :
- **le contour** est le ton le plus sombre de la matière voisine, presque noir et teinté
  (`color.py`, `LINE_DEPTH`) ;
- **les traits intérieurs** séparent deux matières (cheveux et visage, écharpe et robe) et
  deux plans (un bras devant le torse) ;
- **les mèches et les plis** (`SURFACE`) assombrissent d'un ton des bandes ondulées qui
  suivent la forme : fines et serrées pour les cheveux, plus larges et seulement sous la
  taille pour les robes ;
- **l'ombre portée** (`CAST_SHADOW`) : la frange assombrit le front d'un pixel ;
- **les yeux** font deux pixels sur trois, avec un reflet.

## En jeu

- `Player.anim_for(rôle)` donne l'animation à jouer :
  - hors combat, la version rangée ;
  - sinon, celle de la famille tenue.
- `Player.move_for(rôle)` donne le geste : image d'armé, traînée, son.
- **Dégainer et ranger** : le héros dégaine dès qu'un ennemi approche, qu'il attaque ou
  qu'il est touché. Il range son arme quelques secondes après le dernier combat.
- **Équiper** : `HeroService.pick_up_weapon` et `HeroService.equip_weapon`. L'arme se voit
  aussitôt, sa famille donne les gestes.
- **Butin** : chaque ennemi a une chance de lâcher une arme (`weapon_drop` dans
  `enemies.json`), parmi celles que la classe manie et que le héros n'a pas encore.

## Vérifier

- `uv run tools/spritegen/build.py heroes weapons` regénère les planches.
- `tests/unit/test_weapons.gd` vérifie que chaque arme a, pour chaque rôle, la même animation
  que le corps qui la tient.
- Pour tester une arme en jeu : `-- --play --job=clerc --weapon=etoile_du_matin`.
  Ajouter `--loot` pour que chaque ennemi vaincu lâche une arme.
