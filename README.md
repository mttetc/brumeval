# Les Cendres de Brumeval

Action JRPG en HD-2D : pixel art japonais dans des décors 3D éclairés, combat en temps réel
dans l'esprit de Trial of Mana et Sword of Mana. Fait avec [Godot 4.8](https://godotengine.org).

Statut : démo jouable 0.1.0. Un village, une forêt, deux intérieurs, quatre classes, un boss.

## Contenu de la démo

- **Créateur de personnage** : nom, classe (Lame errante, Arcaniste, Chasseur, Clerc), carrure, coiffure, couleurs.
- **Combat d'action** : attaque de base en combo, attaque lourde, compétences, esquive.
  Chaque ennemi a un bouclier et des faiblesses ; frapper une faiblesse use le bouclier,
  à zéro il est **brisé** et encaisse double. La jauge d'**Élan** renforce le coup suivant.
- **Brumeval** et le **Bois de la Brume** : rivière, ponts, moulin, cascade, place du marché.
  Au fond du bois, le **Gardien moussu**.
- **Intérieurs** : l'auberge du Héron Gris et la maison d'Aubin.
- **Villageois avec un emploi du temps** : ils travaillent, se promènent, rentrent chez eux,
  passent la soirée à l'auberge.
- **Jour, nuit et météo** : une minute de jeu par seconde, lampadaires et fenêtres allumés le
  soir, pluie certains après-midi, feuilles en forêt, lucioles la nuit.
- **Butin** à six raretés (jusqu'au rouge Mythique), affixes, armes enchantées, faisceau de couleur au sol, sac et comparaison.
- **Sphérier** commun à toutes les classes (472 sphères, clés de voûte, chemin le plus court), montée de niveau, sauvegarde.
- **Musique** originale, **bruitages** montés à partir de vraies prises de son libres.

## Commandes

| Action | Clavier / souris | Manette |
|---|---|---|
| Se déplacer (8 directions) | ZQSD / WASD, flèches | Stick gauche, croix |
| Courir (maintenir) | Maj | L3 |
| Attaque (enchaînement) | J, clic gauche | X / □ |
| Coup chargé (maintenir l'attaque) | J, clic gauche | X / □ |
| Esquive, geste de classe | K, clic droit | B / ○ |
| Compétences 1 à 4 | 1 2 3 4 ou U I O P | LB, RB, LT, Y / △ |
| Élan (avant un coup) | R, L | RT |
| Parler, entrer | E, Entrée | A / ✕ |
| Menu | Échap, Tab | Start |

Ciblage automatique : coups et sorts partent vers l'ennemi marqué d'un anneau doré au sol
(le plus proche par défaut ; le plus loin ou le moins de PV dans Menu › Commandes). Viser
franchement ailleurs change de cible ou libère la visée.

## Installer une version

Les versions se trouvent dans `build/` après `./tools/export.sh` :

- **macOS** (Apple Silicon et Intel, macOS 11+) : `Les-Cendres-de-Brumeval-<version>.dmg`.
  L'application n'est pas notariée : au premier lancement, clic droit → *Ouvrir*, ou
  *Réglages Système → Confidentialité et sécurité → Ouvrir quand même*.
- **Windows** (64 bits) : `Les-Cendres-de-Brumeval-<version>.exe`, un seul fichier. SmartScreen
  peut afficher « Windows a protégé votre ordinateur » : *Informations complémentaires →
  Exécuter quand même*.

## Développer

```sh
godot --path .                 # jouer
godot --path . -e              # ouvrir l'éditeur
./tools/test.sh                # tests unitaires (GUT)
./tools/check.sh               # analyse de tous les scripts + lancement à blanc
./tools/export.sh              # build/…dmg et build/…exe
```

Options de développement, après `--` : `--play` (saute le titre), `--map=inn`,
`--at=x,z`, `--hour=21`, `--rain=1`, `--job=arcaniste`, `--screen=creator|pause`,
`--capture=fichier.png`, `--bot`.

### Générer les ressources

Tout le visuel et le son sortent de scripts Python (lancés avec [uv](https://docs.astral.sh/uv/)) :

```sh
uv run tools/spritegen/build.py        # héros, PNJ, créatures : 8 directions, sprites indexés
uv run tools/spritegen/props.py        # arbres, rochers, mobilier…
uv run tools/spritegen/texgen.py       # textures 64 px sans raccord
uv run tools/spritegen/mapgen.py       # relief, chemins et décor des cartes de content/maps
uv run tools/audiogen/audiogen.py      # musiques générées et bruitages
uv run --script tools/audiogen/import_music.py <morceau> <piste>   # importe une musique (forest, forest_2…)
```

Les sprites sont stockés en **indices de matériau** (peau, cheveux, métal…) ; la couleur vient
d'une palette au rendu, ce qui permet au créateur de personnage de tout recolorer sans
regénérer d'image.

## Organisation

Architecture hexagonale, détaillée dans [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md). Le kit
d'interface, ses données et le générateur d'icônes sont décrits dans [docs/INTERFACE.md](docs/INTERFACE.md).

| Dossier | Rôle |
|---|---|
| `src/domain` | Règles du jeu, pures : stats, combat, bouclier, sphérier, heure, routines |
| `src/application` | Cas d'usage et ports (interfaces) |
| `src/adapters` | Implémentations des ports : contenu JSON, sauvegardes |
| `src/presentation` | Scènes Godot : acteurs, monde, effets, interface, son |
| `src/main` | Racine de composition (autoload `App`) |
| `content` | Données du jeu en JSON : jobs, attaques, sphérier, ennemis, PNJ |
| `assets` | Sprites, textures, musique, polices (générés par `tools/`) |
| `tools` | Générateurs de sprites et de musique, scripts de test et d'export |
| `tests` | Tests unitaires GUT, dont un test qui fait respecter l'architecture |

## Crédits

- Moteur : [Godot Engine](https://godotengine.org) (MIT).
- Tests : [GUT](https://github.com/bitwes/Gut) (MIT), dans `addons/gut`.
- Polices : [Cinzel](https://github.com/NDISCOVER/Cinzel),
  [Alegreya Sans](https://github.com/huertatipografica/Alegreya-Sans) et
  [Pixelify Sans](https://github.com/eifetx/Pixelify-Sans), sous licence SIL Open Font License
  (textes dans `assets/fonts`).
- Icônes : dessins de [game-icons.net](https://game-icons.net) (Lorc, Delapouite, Sbed et
  d'autres auteurs), sous licence CC BY 3.0, mis en forme par `tools/icongen/build.py`. Le détail,
  auteur par auteur, est dans `assets/ui/CREDITS.md`.
- Sprites, textures et cartes : générés par les scripts de `tools/`.
- Musiques : le village (« Felt Motif in the Pines ») et la forêt (« Shadowed Introspection »), deux
  versions chacune, sont des compositions originales du projet, importées par
  `tools/audiogen/import_music.py` ; l'auberge, le combat de boss et l'écran titre sont générés par
  `tools/audiogen/audiogen.py`.
- Bruitages : montés par `tools/audiogen/sfxbank.py` à partir de prises de son en CC0 :
  [Kenney](https://kenney.nl) (Impact Sounds, RPG Audio, Interface Sounds, Music Jingles) et
  [lentikula](https://lentikula.itch.io) (Basic, Druid et Healing Spell Impacts). Le détail,
  fichier par fichier, est dans `assets/audio/sfx/CREDITS.md`.
